#include "Export.h"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <random>

namespace acid {

std::vector<uint8_t> renderSong(Sequence sequence, const Sample& sample, const Values& values) {
    if (!sequence.valid() || !sequence.length())
        return {};
    constexpr int rate = 48000;
    constexpr int bytesPerFrame = 6;
    const double tempo = previewBpm(values);
    const int bars = sequence.length();
    const int songFrames = static_cast<int>(std::ceil(bars * 240. * rate / tempo));
    const int frames = songFrames + rate * 3;
    const int size = frames * bytesPerFrame;
    std::vector<uint8_t> wave(44 + size);
    auto cursor = wave.data();
    auto tag = [&](const char* text) {
        std::memcpy(cursor, text, 4);
        cursor += 4;
    };
    auto number = [&](uint32_t value, int bytes) {
        for (int i = 0; i < bytes; ++i)
            *cursor++ = static_cast<uint8_t>(value >> (8 * i));
    };
    tag("RIFF");
    number(size + 36, 4);
    tag("WAVE");
    tag("fmt ");
    number(16, 4);
    number(1, 2);
    number(2, 2);
    number(rate, 4);
    number(rate * bytesPerFrame, 4);
    number(bytesPerFrame, 2);
    number(24, 2);
    tag("data");
    number(size, 4);

    sequence.mode = Song;
    Engine engine;
    engine.prepare(rate);
    engine.begin(sequence, sample, values, {true, tempo, 0});
    std::minstd_rand random(1788);
    for (int i = 0; i < frames; ++i) {
        const auto stereo = engine.tick();
        const float fade = std::min(1.f, float(frames - 1 - i) / rate);
        for (float channel : stereo) {
            float dither = float(int(random()) - int(random())) / static_cast<float>(random.max());
            number(static_cast<int32_t>(std::lrint(channel * fade * 8388607.f + dither)), 3);
        }
    }
    return wave;
}

} // namespace acid
