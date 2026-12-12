#pragma once

#include <AudioToolbox/AudioToolbox.h>

namespace acid {

class AudioOutput {
public:
    static constexpr double sampleRate = 48000.0;
    using Render = void (*)(void* context, float* left, float* right, int frames);

    AudioOutput() = default;
    AudioOutput(const AudioOutput&) = delete;
    AudioOutput& operator=(const AudioOutput&) = delete;
    ~AudioOutput() { stop(); }

    // Start and stop on the main thread. Keep the render context alive until stop returns.
    bool start(void* context, Render render);
    void stop();

private:
    AudioUnit unit = nullptr;
    void* context = nullptr;
    Render render = nullptr;
};

} // namespace acid
