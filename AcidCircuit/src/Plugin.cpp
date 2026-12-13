#include "Plugin.h"

#include "pluginterfaces/base/ibstream.h"
#include "pluginterfaces/base/ustring.h"
#include "pluginterfaces/vst/ivstevents.h"
#include "pluginterfaces/vst/ivstparameterchanges.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "public.sdk/source/main/pluginfactory.h"

#include <algorithm>
#include <cmath>

using namespace Steinberg;
using namespace Steinberg::Vst;

namespace acid {

Plugin::Plugin() : instrument(processSetup.sampleRate) {
    instrument.beginEdit = [this](int id) { beginEdit(id); };
    instrument.endEdit = [this](int id) { endEdit(id); };
    instrument.parameterEdited = [this](int id, float value) {
        SingleComponentEffect::setParamNormalized(id, value);
        performEdit(id, value);
    };
    instrument.projectEdited = [this] { setDirty(true); };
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
        instrument.prepare(setup.sampleRate);
    return result;
}

uint32 PLUGIN_API Plugin::getTailSamples() {
    return static_cast<uint32>(processSetup.sampleRate * 3.);
}

tresult PLUGIN_API Plugin::setProcessing(TBool active) {
    instrument.reset();
    if (!active)
        instrument.previewing = false;
    return kResultOk;
}

tresult PLUGIN_API Plugin::setParamNormalized(ParamID id, double value) {
    if (id >= ParamCount || !std::isfinite(value))
        return kInvalidArgument;
    value = std::clamp(value, 0., 1.);
    instrument.setValue(id, static_cast<float>(value));
    return SingleComponentEffect::setParamNormalized(id, value);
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
                instrument.setValue(id, curve.value);
                instrument.engine.change(id, curve.value);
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

    if (nextChange <= 0)
        apply(0);
    const auto* context = data.processContext;
    Transport host {bool(context && (context->state & ProcessContext::kPlaying)), 0};
    if (host.playing && (context->state & ProcessContext::kTempoValid) && std::isfinite(context->tempo))
        host.bpm = std::clamp(context->tempo, 30., 360.);
    if (host.playing && (context->state & ProcessContext::kProjectTimeMusicValid))
        host.beats = context->projectTimeMusic;
    instrument.beginBlock(host);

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
    const float level = instrument.render(channels[0], channels[1], data.numSamples, [&](int frame) {
        if (frame >= nextChange)
            apply(frame);
        while (eventAt <= frame) {
            if (event.type == Event::kNoteOnEvent)
                instrument.engine.note(event.noteOn.channel, event.noteOn.pitch, event.noteOn.velocity);
            if (event.type == Event::kNoteOffEvent)
                instrument.engine.note(event.noteOff.channel, event.noteOff.pitch, 0);
            eventAt = nextEvent();
        }
    });
    data.outputs[0].silenceFlags = level == 0 ? 3 : 0;
    return kResultOk;
}

tresult PLUGIN_API Plugin::getState(IBStream* stream) {
    return instrument.save([&](const void* data, int32 size) {
        int32 written = 0;
        return stream && stream->write(const_cast<void*>(data), size, &written) == kResultOk && written == size;
    }) ? kResultOk : kResultFalse;
}

tresult PLUGIN_API Plugin::setState(IBStream* stream) {
    const bool loaded = instrument.load([&](void* data, int32 size) {
        int32 count = 0;
        return stream && stream->read(data, size, &count) == kResultOk && count == size;
    });
    if (!loaded)
        return kResultFalse;
    const auto params = instrument.values();
    for (int id = 0; id < ParamCount; ++id)
        SingleComponentEffect::setParamNormalized(id, params[id]);
    return kResultOk;
}

} // namespace acid

BEGIN_FACTORY_DEF("Acid Circuit", "", "")
    DEF_CLASS2(INLINE_UID(0xA39A58EE, 0x7C7649EA, 0xA92459E5, 0x03E5062F),
               PClassInfo::kManyInstances, kVstAudioEffectClass, "Acid Circuit", 0,
               "Instrument|Synth|Drum", ACID_VERSION, kVstVersionString, acid::Plugin::make)
END_FACTORY
