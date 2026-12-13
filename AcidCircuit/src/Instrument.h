#pragma once

#include "Engine.h"

#include <algorithm>
#include <atomic>
#include <cmath>
#include <functional>

namespace acid {

struct Project {
    Sequence sequence;
    std::shared_ptr<const Sample> sample;
    uint64_t revision = 0;
};

// A producer and consumer each own one slot. The third is either free or
// carries the latest edit. Only the UI thread releases old sample storage.
class Snapshots {
public:
    void publish(const Project& project) {
        buffer[writer] = project;
        writer = shared.exchange(writer | dirty) & ~dirty;
    }
    const Project& read() {
        if (shared.load() & dirty)
            reader = shared.exchange(reader) & ~dirty;
        return buffer[reader];
    }
private:
    static constexpr int dirty = 4;
    Project buffer[3];
    std::atomic<int> shared {2};
    int reader = 0, writer = 1;
};

// The editor and transport are shared. Only the plug-in forwards edits to a host.
class Instrument {
public:
    explicit Instrument(double sampleRate);
    void prepare(double sampleRate);
    void reset();
    Values values() const;
    void setValue(int id, float value);
    void edit(int id, float value);
    void publish();
    bool save(const std::function<bool(const void*, int32_t)>& write) const;
    bool load(const std::function<bool(void*, int32_t)>& read);

    std::function<void(int)> beginEdit = [](int) {};
    std::function<void(int)> endEdit = [](int) {};
    std::function<void(int, float)> parameterEdited = [](int, float) {};
    std::function<void()> projectEdited = [] {};

    Project project;
    std::atomic<bool> previewing {false};
    std::atomic<int> strike {-1}, hostTempo {0}, playingStep {-1};
    std::atomic<float> peak {0};

    // Audio thread only. Consume one snapshot per block, then apply timed events
    // before synthesizing their frames. The standalone has no host timeline.
    Engine engine;
    const Sequence& beginBlock(Transport host = {});
    float render(float* left, float* right, int frames, auto&& beforeFrame) {
        float level = 0;
        for (int frame = 0; frame < frames; ++frame) {
            beforeFrame(frame);
            const Stereo out = engine.tick();
            left[frame] = out[0];
            right[frame] = out[1];
            level = std::max({level, std::abs(out[0]), std::abs(out[1])});
        }
        finishBlock(level, frames);
        return level;
    }

private:
    void finishBlock(float level, int frames);
    Snapshots snapshots;
    std::array<std::atomic<float>, ParamCount> normalized {};
    double rate;
    uint64_t revision = 0;
    bool hostWasPlaying = false;
};

} // namespace acid
