#include "Plugin.h"

#include "pluginterfaces/base/ibstream.h"
#include "pluginterfaces/base/ustring.h"
#include "pluginterfaces/vst/ivstevents.h"
#include "pluginterfaces/vst/ivstparameterchanges.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "public.sdk/source/main/pluginfactory.h"

#include <algorithm>
#include <bit>
#include <cmath>

using namespace Steinberg;
using namespace Steinberg::Vst;

namespace acid {

Plugin::Plugin() : project {factorySequence(), factorySample()} {
    for (int id = 0; id < ParamCount; ++id)
        normalized[id] = controls[id].initial;
    snapshots.publish(project);
    engine.prepare(44100);
}

FUnknown* Plugin::make(void*) {
    return static_cast<IAudioProcessor*>(new Plugin);
}

tresult PLUGIN_API Plugin::initialize(FUnknown* context) {
    auto result = SingleComponentEffect::initialize(context);
    if (result != kResultTrue)
        return result;
    addAudioOutput(STR16("Stereo"), SpeakerArr::kStereo);
    addEventInput(STR16("MIDI"), 16);
    processContextRequirements.needTransportState().needTempo().needProjectTimeMusic();
    for (int id = 0; id < ParamCount; ++id) {
        String128 name {};
        UString(name, 128).fromAscii(controls[id].name);
        if (id == Square || id == Reverse) {
            auto* menu = new StringListParameter(name, id);
            menu->appendString(id == Square ? STR16("Saw") : STR16("Forward"));
            menu->appendString(id == Square ? STR16("Square") : STR16("Reverse"));
            parameters.addParameter(menu);
        } else {
            double low = id == Tempo ? 90 : id == Tune ? -24 : 0;
            double high = id == Tempo ? 190 : id == Tune ? 24 : 100;
            auto* control = new RangeParameter(name, id,
                id == Tempo ? STR16("BPM") : id == Tune ? STR16("st") : STR16("%"),
                low, high, std::lerp(low, high, double(controls[id].initial)), id == Tempo ? 100 : 0);
            control->setPrecision(id == Tune ? 1 : 0);
            parameters.addParameter(control);
        }
    }
    return kResultOk;
}

tresult PLUGIN_API Plugin::setBusArrangements(SpeakerArrangement*, int32 inputs,
                                             SpeakerArrangement* out, int32 outputs) {
    return inputs == 0 && outputs == 1 && out && *out == SpeakerArr::kStereo ? kResultTrue : kResultFalse;
}

tresult PLUGIN_API Plugin::setupProcessing(ProcessSetup& setup) {
    if (!std::isfinite(setup.sampleRate) || setup.sampleRate < 8000 || setup.sampleRate > 768000)
        return kResultFalse;
    auto result = SingleComponentEffect::setupProcessing(setup);
    if (result == kResultOk)
        engine.prepare(setup.sampleRate);
    return result;
}

uint32 PLUGIN_API Plugin::getTailSamples() {
    return static_cast<uint32>(processSetup.sampleRate * 3.);
}

tresult PLUGIN_API Plugin::setProcessing(TBool active) {
    engine.reset();
    hostWasPlaying = false;
    hostTempo = 0;
    playingStep = -1;
    peak = 0;
    if (!active)
        previewing = false;
    return kResultOk;
}

Values Plugin::values() const {
    Values result {};
    for (int id = 0; id < ParamCount; ++id)
        result[id] = normalized[id].load(std::memory_order_relaxed);
    return result;
}

tresult PLUGIN_API Plugin::setParamNormalized(ParamID id, double value) {
    if (id >= ParamCount || !std::isfinite(value))
        return kInvalidArgument;
    value = std::clamp(value, 0., 1.);
    normalized[id] = static_cast<float>(value);
    return SingleComponentEffect::setParamNormalized(id, value);
}

void Plugin::edit(int id, float value) {
    value = std::clamp(value, 0.f, 1.f);
    setParamNormalized(id, value);
    performEdit(id, value);
}

void Plugin::publish() {
    snapshots.publish(project);
    setDirty(true);
}

namespace {

struct Automation {
    IParamValueQueue* queue = nullptr;
    int index = 0;
    int offset = INT32_MAX;
    double value = 0;

    void advance() {
        while (index < queue->getPointCount()) {
            if (queue->getPoint(index++, offset, value) == kResultOk && std::isfinite(value)) {
                value = std::clamp(value, 0., 1.);
                return;
            }
        }
        offset = INT32_MAX;
    }
};

} // namespace

tresult PLUGIN_API Plugin::process(ProcessData& data) {
    std::array<Automation, ParamCount> curves {};
    int nextChange = INT32_MAX;
    if (auto* changes = data.inputParameterChanges) {
        for (int i = 0; i < changes->getParameterCount(); ++i) {
            auto* queue = changes->getParameterData(i);
            if (!queue || queue->getParameterId() >= ParamCount)
                continue;
            auto& curve = curves[queue->getParameterId()];
            curve.queue = queue;
            curve.advance();
            nextChange = std::min(curve.offset, nextChange);
        }
    }
    auto apply = [&](int frame) {
        nextChange = INT32_MAX;
        for (int id = 0; id < ParamCount; ++id) {
            auto& curve = curves[id];
            while (curve.offset != INT32_MAX && curve.offset <= frame) {
                normalized[id].store(curve.value, std::memory_order_relaxed);
                engine.change(id, curve.value);
                curve.advance();
            }
            nextChange = std::min(nextChange, curve.offset);
        }
    };
    if (!data.numOutputs || data.numSamples <= 0) {
        apply(INT32_MAX);
        return kResultOk;
    }
    if (data.symbolicSampleSize != kSample32 || !data.outputs || data.outputs[0].numChannels != 2)
        return kResultFalse;
    auto** channels = data.outputs[0].channelBuffers32;
    if (!channels || !channels[0] || !channels[1])
        return kResultFalse;

    const auto& snapshot = snapshots.read();
    const auto* context = data.processContext;
    const bool host = context && (context->state & ProcessContext::kPlaying);
    if (host)
        previewing = false;
    if (hostWasPlaying != host || revision != snapshot.revision) {
        engine.reset();
        revision = snapshot.revision;
        hostWasPlaying = host;
    }
    if (nextChange <= 0)
        apply(0);
    auto settings = values();
    Transport t {host || previewing.load(), double(previewBpm(settings))};
    if (host && (context->state & ProcessContext::kTempoValid) && std::isfinite(context->tempo))
        t.bpm = std::clamp(context->tempo, 30., 360.);
    if (host && (context->state & ProcessContext::kProjectTimeMusicValid))
        t.beats = context->projectTimeMusic;
    hostTempo = host ? int(std::round(t.bpm)) : 0;
    engine.begin(snapshot.sequence, *snapshot.sample, settings, t);
    const int pad = strike.exchange(-1);
    if (pad >= 0)
        engine.preview(pad % tracks, pad / tracks);

    int eventIndex = 0;
    int eventCount = data.inputEvents ? data.inputEvents->getEventCount() : 0;
    Event event {};
    auto nextEvent = [&] {
        while (eventIndex < eventCount)
            if (data.inputEvents->getEvent(eventIndex++, event) == kResultOk)
                return event.sampleOffset;
        return INT32_MAX;
    };
    int eventAt = nextEvent();
    float level = 0;
    for (int frame = 0; frame < data.numSamples; ++frame) {
        if (frame >= nextChange)
            apply(frame);
        while (eventAt <= frame) {
            if (event.type == Event::kNoteOnEvent)
                engine.note(event.noteOn.channel, event.noteOn.pitch, event.noteOn.velocity);
            if (event.type == Event::kNoteOffEvent)
                engine.note(event.noteOff.channel, event.noteOff.pitch, 0);
            eventAt = nextEvent();
        }
        Stereo out = engine.tick();
        channels[0][frame] = out[0];
        channels[1][frame] = out[1];
        level = std::max({level, std::abs(out[0]), std::abs(out[1])});
    }
    peak.store(std::max(level, peak.load() * float(std::exp(-data.numSamples / (.17 * processSetup.sampleRate)))));
    data.outputs[0].silenceFlags = level == 0 ? 3 : 0;
    const auto& head = engine.head;
    playingStep = head.step < 0 ? -1 : (head.bar % 10000) * steps + head.step;
    if (head.ended && !host)
        previewing = false;
    return kResultOk;
}

// The versioned stream uses fixed-size little-endian fields on Apple Silicon.
// Only the byte-valued, padding-free pattern data is stored as one record.
static_assert(std::endian::native == std::endian::little);
static_assert(sizeof(Sequence) == 8 * 20 * 16 + 16 * 2 + 18 + 16 + 2);
static constexpr uint32_t stateTag = 0x01434341;

tresult PLUGIN_API Plugin::getState(IBStream* stream) {
    auto write = [&](const void* data, int32 size) {
        int32 written = 0;
        return stream && stream->write(const_cast<void*>(data), size, &written) == kResultOk && written == size;
    };
    const auto params = values();
    const auto& sample = *project.sample;
    const uint32_t length = static_cast<uint32_t>(sample.name.size());
    const uint32_t frames = static_cast<uint32_t>(sample.left.size());
    bool ok = write(&stateTag, 4) && write(params.data(), sizeof(params))
        && write(&project.sequence, sizeof(Sequence)) && write(&length, 4) && write(sample.name.data(), length)
        && write(&sample.sampleRate, 8) && write(&frames, 4)
        && write(sample.left.data(), frames * 4) && write(sample.right.data(), frames * 4);
    return ok ? kResultOk : kResultFalse;
}

tresult PLUGIN_API Plugin::setState(IBStream* stream) {
    auto read = [&](void* data, int32 size) {
        int32 count = 0;
        return stream && stream->read(data, size, &count) == kResultOk && count == size;
    };
    Values params {};
    Sequence sequence;
    uint32_t tag, length, frames;
    auto sample = std::make_shared<Sample>();
    if (!read(&tag, 4) || tag != stateTag || !read(params.data(), sizeof(params))
        || !read(&sequence, sizeof(sequence)) || !sequence.valid()
        || !read(&length, 4) || length > 4096 || !length)
        return kResultFalse;
    for (auto value : params)
        if (!(value >= 0 && value <= 1))
            return kResultFalse;
    sample->name.resize(length);
    if (!read(sample->name.data(), length) || !read(&sample->sampleRate, 8)
        || !(sample->sampleRate >= 8000 && sample->sampleRate <= 384000)
        || !read(&frames, 4) || !frames || frames > maxSampleFrames)
        return kResultFalse;
    for (auto* channel : {&sample->left, &sample->right}) {
        channel->resize(frames);
        if (!read(channel->data(), frames * 4))
            return kResultFalse;
        for (auto value : *channel)
            if (!(value >= -1 && value <= 1))
                return kResultFalse;
    }
    project = {sequence, sample, project.revision + 1};
    previewing = false;
    for (int id = 0; id < ParamCount; ++id)
        setParamNormalized(id, params[id]);
    snapshots.publish(project);
    return kResultOk;
}

} // namespace acid

BEGIN_FACTORY_DEF("Acid Circuit", "", "")
    DEF_CLASS2(INLINE_UID(0xA39A58EE, 0x7C7649EA, 0xA92459E5, 0x03E5062F),
               PClassInfo::kManyInstances, kVstAudioEffectClass, "Acid Circuit", 0,
               "Instrument|Synth|Drum", ACID_VERSION, kVstVersionString, acid::Plugin::make)
END_FACTORY
