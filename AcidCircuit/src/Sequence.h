#pragma once

#include "Voices.h"

#include <array>
#include <cstdint>
#include <string_view>

namespace acid {

enum Param : int {
    Cutoff, Resonance, EnvMod, Decay, Accent, Drive, BassLevel,
    KickTune, KickDecay, Snappy, HatDecay, DrumLevel,
    Start, Tune, Tail, SampleLevel, Swing, Motion, Echo, Feedback, Volume,
    Square, Reverse, Tempo, ParamCount
};

struct Control {
    const char* name;
    const char* label;
    float initial;
};

inline constexpr std::array<Control, ParamCount> controls {{
    {"Filter Cutoff", "CUTOFF", .42f}, {"Resonance", "RESO", .78f},
    {"Envelope Mod", "ENV MOD", .66f}, {"Bass Decay", "DECAY", .43f},
    {"Accent", "ACCENT", .72f}, {"Bass Drive", "DRIVE", .32f},
    {"Bass Level", "LEVEL", .72f}, {"Kick Tune", "TUNE", .45f},
    {"Kick Decay", "DECAY", .50f}, {"Snare Snap", "SNAP", .56f},
    {"Hat Decay", "HATS", .45f}, {"Drums Level", "LEVEL", .80f},
    {"Sample Start", "START", 0}, {"Sample Pitch", "PITCH", .5f},
    {"Sample Decay", "DECAY", 1}, {"Sample Level", "LEVEL", .54f},
    {"Swing", "SWING", .14f}, {"Filter Motion", "MOTION", .46f},
    {"Delay Mix", "ECHO", .36f}, {"Delay Feedback", "FDBK", .45f},
    {"Master Level", "MASTER", .79f}, {"Square Wave", "SQR", 0},
    {"Reverse Sample", "REV", 0}, {"Preview Tempo", "BPM", .48f}
}};

using Values = std::array<float, ParamCount>;
constexpr Values defaults() {
    Values values {};
    for (int id = 0; id < ParamCount; ++id)
        values[id] = controls[id].initial;
    return values;
}

constexpr int steps = 16;
constexpr int banks = 8;
constexpr int slots = 16;
constexpr int tracks = drumCount + 2; // Bass and sampler surround the drum lanes
inline constexpr std::array<const char*, tracks> trackNames {
    "BASS", "KICK", "SNARE", "CLAP", "CLOSED HH", "OPEN HH", "LOW TOM", "RIM", "COWBELL",
    "MID TOM", "HIGH TOM", "LOW CONGA", "MID CONGA", "HI CONGA", "CLAVES", "MARACAS", "CYMBAL", "SAMPLE"
};

struct Pattern {
    std::array<uint8_t, steps> notes {}; // MIDI 24..72 or zero for rest
    std::array<uint8_t, steps> accents {};
    std::array<uint8_t, steps> slides {}; // Glide into the next note
    std::array<std::array<uint8_t, steps>, tracks - 1> hits {}; // 0 off, 1 normal, 2 accent
    bool operator==(const Pattern&) const = default;
};

struct Scene {
    uint8_t bank = 0;
    uint8_t bars = 0;
    bool operator==(const Scene&) const = default;
};

enum Mode : uint8_t { PatternLoop, Song, Live };

struct Sequence {
    std::array<Pattern, banks> patterns {};
    std::array<Scene, slots> scenes {};
    std::array<uint8_t, tracks> mute {};
    std::array<uint8_t, drumCount> levels = [] {
        std::array<uint8_t, drumCount> result {};
        result.fill(80);
        return result;
    }();
    uint8_t selected = 2;
    uint8_t mode = Song;

    int length() const;
    int sceneAt(int bar) const;
    bool valid() const;
    bool operator==(const Sequence&) const = default;
};
Sequence factorySequence();
void generateBass(Pattern& pattern, uint32_t seed);
int previewBpm(const Values& values);

} // namespace acid
