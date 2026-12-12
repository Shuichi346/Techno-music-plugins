#pragma once

#include <array>
#include <memory>
#include <string>
#include <vector>

namespace acid {

inline constexpr int maxSampleFrames = 1'440'000;

struct Sample {
    std::string name;
    double sampleRate = 48000.0;
    std::vector<float> left, right;
};

// Decode and generate on a non-audio thread. Both channels have the same length.
std::unique_ptr<Sample> loadSample(const std::string& utf8Path, std::string& error);
std::unique_ptr<Sample> factorySample();

class Sampler {
public:
    void prepare(double sampleRate);
    void reset();
    // Start is measured from the playback edge, including when playing backwards.
    void trigger(float velocity, float start, bool reverse);
    std::array<float, 2> tick(const Sample& sample, float tune, float decay);

private:
    double outputRate = 48000.0;
    double position = 0.0;
    double envelope = 0.0;
    float offset = 0.0f;
    float attack = 0.0f;
    bool backwards = false;
    bool starting = false;
    std::array<float, 2> previous{};
    std::array<float, 2> tail{};
};

} // namespace acid
