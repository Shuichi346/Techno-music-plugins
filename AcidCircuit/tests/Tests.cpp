#include "Export.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>

using namespace acid;

namespace {

void check(bool ok, const char* what) {
    if (!ok) {
        std::cerr << "Failed: " << what << '\n';
        std::exit(1);
    }
}

double listen(Engine& engine, int frames) {
    double power = 0;
    for (int frame = 0; frame < frames; ++frame) {
        for (float sample : engine.tick()) {
            check(std::isfinite(sample) && std::abs(sample) < 1, "finite output / headroom");
            power += sample * sample;
        }
    }
    return std::sqrt(power / (2 * frames));
}

void testArrangement() {
    auto seq = factorySequence();
    check(seq.valid() && seq.length() == 112, "factory arrangement");
    check(seq.sceneAt(-1) == -1 && seq.sceneAt(0) == 0 && seq.sceneAt(7) == 0
          && seq.sceneAt(8) == 1 && seq.sceneAt(112) == -1, "scene transitions");
    seq.scenes[0].bars = 0;
    check(seq.sceneAt(0) == 1, "skip");
    auto& p = seq.patterns[3];
    auto kit = p.hits;
    for (int i = 1; i <= 100; ++i) {
        generateBass(p, i);
        check(seq.valid() && p.notes[0] && kit == p.hits, "randomize bass without changing kit");
    }
    p.notes[15] = 255;
    check(!seq.valid(), "invalid note rejected");
}

void testClock(const Sample& sample) {
    Engine engine;
    engine.prepare(48000);
    auto seq = factorySequence();
    Values p = defaults();
    p[Swing] = 1;
    engine.begin(seq, sample, p, {true, 120, 0});
    listen(engine, 7400);
    check(engine.head.step == 0, "swing delays offbeat");
    listen(engine, 610);
    check(engine.head.step == 1, "offbeat");
    listen(engine, 4000);
    check(engine.head.step == 2, "swing keeps quarter note timing");
    engine.begin(seq, sample, p, {true, 120, 32});
    listen(engine, 64);
    check(engine.head.bank == 1 && engine.head.scene == 1 && engine.head.step == 0, "seek to B");
    engine.begin(seq, sample, p, {true, 120, 4 * 112});
    check(listen(engine, 512) == 0 && engine.head.ended, "one-shot song end");
    seq.mode = PatternLoop;
    seq.selected = 6;
    engine.begin(seq, sample, p, {true, 120, 4 * 112});
    check(listen(engine, 512) > .01 && engine.head.bank == 6, "loop bank");
    engine.begin(seq, sample, p, {false, 120});
    check(listen(engine, 512) == 0, "stop clears delay");
    seq.mode = Live;
    engine.begin(seq, sample, p, {true, 138, 0});
    check(listen(engine, 2000) == 0, "live mode waits for MIDI");
    engine.note(0, 45, .85f);
    check(listen(engine, 4000) > .01, "MIDI bass");
    engine.note(0, 45, 0);
    listen(engine, 48000);
    engine.note(9, 36, 1);
    check(listen(engine, 4000) > .05, "MIDI drum");
}

void testLanes(const Sample& sample) {
    for (int sampleRate : {44100, 48000, 96000}) {
        Engine engine;
        engine.prepare(sampleRate);
        for (int track = 0; track < tracks; ++track) {
            Sequence seq;
            seq.mode = PatternLoop;
            seq.selected = 0;
            auto& p = seq.patterns.front();
            if (!track) p.notes[0] = 33;
            else p.hits[track - 1][0] = 2;
            auto settings = defaults();
            settings[Echo] = 0;
            engine.reset();
            engine.begin(seq, sample, settings, {true, 138, 0});
            check(listen(engine, sampleRate / 10) > .002, trackNames[track]);
            seq.mute[track] = 1;
            engine.reset();
            engine.begin(seq, sample, settings, {true, 138, 0});
            check(listen(engine, sampleRate / 10) == 0, "isolated track mute");
        }
        auto seq = factorySequence();
        Values max {};
        max.fill(1);
        engine.begin(seq, sample, max, {true, 180, 0});
        check(listen(engine, sampleRate * 2) > .04, "high drive and resonance");
    }
}

void testRender(const Sample& sample) {
    auto seq = factorySequence();
    seq.scenes = {};
    check(renderSong(seq, sample, defaults()).empty(), "empty arrangement");
    seq.scenes[3] = {2, 1};
    auto params = defaults();
    params[Tempo] = .30f;
    auto wav = renderSong(seq, sample, params);
    check(wav.size() == 44 + (2 + 3) * 48000 * 6, "WAV duration");
    const auto path = std::filesystem::current_path() / "round-trip.wav";
    std::ofstream(path, std::ios::binary).write(reinterpret_cast<char*>(wav.data()), wav.size());
    std::string error;
    auto clip = loadSample(path.string(), error);
    check(clip && clip->sampleRate == 48000 && clip->left.size() == 240000, "import rendered 24-bit WAV");
    check(clip->left != clip->right, "stereo signal");
    Sampler sampler;
    sampler.prepare(48000);
    sampler.trigger(1, 0, true);
    for (int i = 0; i < 240000; ++i) {
        auto out = sampler.tick(*clip, .5f, 1);
        if (i > 48 && i < 239952)
            check(std::abs(out[0] - clip->left[239999 - i]) < .00001, "reverse position");
    }
    sampler.trigger(1, 0, true);
    double peak = 0;
    for (int i = 0; i < 120000; ++i) {
        auto out = sampler.tick(*clip, .75f, 1);
        peak = std::max(peak, std::abs(double(out[0])));
    }
    check(peak > .1 && sampler.tick(*clip, .75f, 1)[0] == 0, "octave up halves duration");
}

} // namespace

int main(int argc, char** argv) {
    const auto sample = factorySample();
    if (argc == 2) {
        auto bytes = renderSong(factorySequence(), *sample, defaults());
        std::ofstream file(argv[1], std::ios::binary);
        file.write(reinterpret_cast<char*>(bytes.data()), bytes.size());
        check(file.good(), "write demo");
        std::cout << bytes.size() << " bytes\n";
        return 0;
    }
    testArrangement();
    testClock(*sample);
    testLanes(*sample);
    testRender(*sample);
    std::cout << "Clock, voices, mutes, MIDI and sampler round trip passed.\n";
}
