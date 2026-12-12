#include "Instrument.h"

#include <bit>

namespace acid {

Instrument::Instrument(double sampleRate) : project {factorySequence(), factorySample()} {
    for (int id = 0; id < ParamCount; ++id)
        normalized[id] = controls[id].initial;
    snapshots.publish(project);
    prepare(sampleRate);
}

void Instrument::prepare(double sampleRate) {
    rate = sampleRate;
    engine.prepare(rate);
}

void Instrument::reset() {
    engine.reset();
    hostWasPlaying = false;
    hostTempo = 0;
    playingStep = -1;
    peak = 0;
}

Values Instrument::values() const {
    Values result {};
    for (int id = 0; id < ParamCount; ++id)
        result[id] = normalized[id].load(std::memory_order_relaxed);
    return result;
}

void Instrument::setValue(int id, float value) {
    normalized[id].store(value, std::memory_order_relaxed);
}

void Instrument::edit(int id, float value) {
    value = std::clamp(value, 0.f, 1.f);
    setValue(id, value);
    parameterEdited(id, value);
}

void Instrument::publish() {
    snapshots.publish(project);
    projectEdited();
}

const Sequence& Instrument::beginBlock(Transport host) {
    const auto& snapshot = snapshots.read();
    if (host.playing)
        previewing = false;
    if (hostWasPlaying != host.playing || revision != snapshot.revision) {
        engine.reset();
        revision = snapshot.revision;
        hostWasPlaying = host.playing;
    }
    const auto settings = values();
    if (!host.playing || host.bpm <= 0)
        host.bpm = previewBpm(settings);
    hostTempo = host.playing ? int(std::round(host.bpm)) : 0;
    host.playing = host.playing || previewing.load();
    engine.begin(snapshot.sequence, *snapshot.sample, settings, host);
    const int pad = strike.exchange(-1);
    if (pad >= 0)
        engine.preview(pad % tracks, pad / tracks);
    return snapshot.sequence;
}

void Instrument::finishBlock(float level, int frames) {
    peak.store(std::max(level, peak.load() * float(std::exp(-frames / (.17 * rate)))));
    const auto& head = engine.head;
    playingStep = head.step < 0 ? -1 : (head.bar % 10000) * steps + head.step;
    if (head.ended && !hostWasPlaying)
        previewing = false;
}

// The versioned stream uses fixed-size little-endian fields on Apple Silicon.
// Only the byte-valued, padding-free pattern data is stored as one record.
static_assert(std::endian::native == std::endian::little);
static_assert(sizeof(Sequence) == 8 * 20 * 16 + 16 * 2 + 18 + 16 + 2);
static constexpr uint32_t stateTag = 0x01434341;

bool Instrument::save(const std::function<bool(const void*, int32_t)>& write) const {
    const auto params = values();
    const auto& sample = *project.sample;
    const uint32_t length = static_cast<uint32_t>(sample.name.size());
    const uint32_t frames = static_cast<uint32_t>(sample.left.size());
    return write(&stateTag, 4) && write(params.data(), sizeof(params))
        && write(&project.sequence, sizeof(Sequence)) && write(&length, 4) && write(sample.name.data(), length)
        && write(&sample.sampleRate, 8) && write(&frames, 4)
        && write(sample.left.data(), frames * 4) && write(sample.right.data(), frames * 4);
}

bool Instrument::load(const std::function<bool(void*, int32_t)>& read) {
    Values params {};
    Sequence sequence;
    uint32_t tag, length, frames;
    auto sample = std::make_shared<Sample>();
    if (!read(&tag, 4) || tag != stateTag || !read(params.data(), sizeof(params))
        || !read(&sequence, sizeof(sequence)) || !sequence.valid()
        || !read(&length, 4) || length > 4096 || !length)
        return false;
    for (auto value : params)
        if (!(value >= 0 && value <= 1))
            return false;
    sample->name.resize(length);
    if (!read(sample->name.data(), length) || !read(&sample->sampleRate, 8)
        || !(sample->sampleRate >= 8000 && sample->sampleRate <= 384000)
        || !read(&frames, 4) || !frames || frames > maxSampleFrames)
        return false;
    for (auto* channel : {&sample->left, &sample->right}) {
        channel->resize(frames);
        if (!read(channel->data(), frames * 4))
            return false;
        for (auto value : *channel)
            if (!(value >= -1 && value <= 1))
                return false;
    }
    project = {sequence, sample, project.revision + 1};
    previewing = false;
    for (int id = 0; id < ParamCount; ++id)
        setValue(id, params[id]);
    snapshots.publish(project);
    return true;
}

} // namespace acid
