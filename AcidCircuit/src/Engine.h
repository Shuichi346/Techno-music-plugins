#pragma once

#include "Sampler.h"
#include "Sequence.h"
#include "Voices.h"

#include <limits>

namespace acid {

struct Transport {
    bool playing = false;
    double bpm = 138;
    double beats = std::numeric_limits<double>::quiet_NaN(); // Host PPQ, if available
};

struct Playhead {
    int bar = -1, step = -1, scene = -1, bank = -1;
    bool ended = false;
};

using Stereo = std::array<float, 2>;

class Engine {
public:
    void prepare(double rate);
    void reset();
    void begin(const Sequence& sequence, const Sample& sample, const Values& values, Transport transport);
    void change(int id, float value);
    void note(int channel, int pitch, float velocity);
    void preview(int track, int pitch = 33);
    Stereo tick();
    Playhead head;

private:
    void advance();
    void strike(int index, float velocity);
    void clearVoices();

    Bass bass;
    Drums drums;
    Sampler sampler;
    const Sequence* seq = nullptr;
    const Sample* clip = nullptr;
    Values current = defaults(), target = defaults();
    double rate = 48000, position = 0, increment = 0, releaseAt = 0;
    double delayLength = 0, delayTarget = 0;
    bool running = false, first = true, glide = false;
    int mode = -1, lastStep = -1, midiNote = -1, previewGate = 0, songSteps = 0;
    float smoothing = 0, motion = 0, duck = 0, recovery = 0;
    std::vector<Stereo> delay;
    int write = 0, filled = 0;
    unsigned modulationCounter = 0;
    Stereo filtered {};
};

} // namespace acid
