#pragma once

#include <array>
#include <cstdint>

namespace acid {

struct BassTone {
    float cutoff, resonance, envMod, decay, accent, drive;
    bool square;
};

class Bass {
public:
    void prepare(double sampleRate);
    void reset();
    void trigger(int midiNote, bool accent, bool legato);
    void release();
    float tick(const BassTone& tone);

private:
    float dt = 1.f / 48000.f;
    float phase = 0.f, pitch = 0.f, targetPitch = 0.f;
    float amplitude = 0.f, envelope = 0.f;
    float accentPulse = 0.f, accentSweep = 0.f;
    bool gate = false, accented = false;
    std::array<float, 4> ladder{};
    float dc = 0.f, previous = 0.f;
};

inline constexpr int drumCount = 16;

class Drums {
public:
    void prepare(double sampleRate);
    void reset();
    void trigger(int lane, float velocity);
    std::array<float, drumCount> tick(float kickTune, float kickDecay, float snappy, float hatDecay);

private:
    struct BandPass {
        void prepare(float dt, float frequency, float quality);
        float tick(float input);
        float gain = 0.f, a1 = 0.f, a2 = 0.f;
        float z1 = 0.f, z2 = 0.f;
    };

    struct Hit {
        float level = 0.f;
        float time = 0.f;
        float phase = 0.f;
        float residual = 0.f;
    };

    float dt = 1.f / 48000.f;
    std::array<Hit, drumCount> hits{};
    std::array<float, drumCount> last{};
    std::array<float, 6> metalPhase{};
    std::uint32_t noiseState = 1;
    float noiseGain = 1.f;
    BandPass wires, hands, hats, shine, bell, cymbalBody, shaker;
};

} // namespace acid
