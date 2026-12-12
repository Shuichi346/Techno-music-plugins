#include "Engine.h"

#include <algorithm>
#include <cmath>
#include <numbers>

namespace acid {

void Engine::prepare(double sampleRate) {
    rate = sampleRate;
    bass.prepare(rate);
    drums.prepare(rate);
    sampler.prepare(rate);
    smoothing = 1.f - std::exp(-1.f / (.005f * rate));
    recovery = std::exp(-1.f / (.065f * rate));
    delay.resize(static_cast<size_t>(rate * 1.5) + 2);
    reset();
}

void Engine::clearVoices() {
    bass.reset();
    drums.reset();
    sampler.reset();
    glide = false;
    midiNote = -1;
    previewGate = 0;
    lastStep = -1;
    duck = 0;
    filtered = {};
    write = filled = modulationCounter = 0;
    head = {};
}

void Engine::reset() {
    clearVoices();
    position = 0;
    running = false;
    mode = -1;
    first = true;
    clip = nullptr;
}

void Engine::begin(const Sequence& sequence, const Sample& sample, const Values& values, Transport t) {
    seq = &sequence;
    if (clip != &sample)
        sampler.reset();
    clip = &sample;
    target = values;
    songSteps = seq->length() * steps;
    const double bpm = std::clamp(t.bpm, 30., 360.);
    increment = bpm / (15. * rate);
    delayTarget = 3. / increment; // Dotted eighth
    const bool play = t.playing && seq->mode != Live;
    const bool hasTime = std::isfinite(t.beats) && std::abs(t.beats) < 1.e8;
    const double hostStep = hasTime ? 4 * t.beats : 0;
    const bool seek = play && hasTime && std::abs(position - hostStep) > 2. * increment;
    if (play != running || seek || mode != seq->mode || first) {
        clearVoices();
        position = play ? hostStep : 0.;
        delayLength = delayTarget;
        current = values;
        first = false;
    } else if (play && hasTime) {
        position = hostStep;
    }
    mode = seq->mode;
    running = play;
}

void Engine::change(int id, float value) {
    target[id] = value;
}

void Engine::strike(int index, float velocity) {
    if (seq->mute[index])
        return;
    if (index == tracks - 1)
        sampler.trigger(velocity, target[Start], target[Reverse] >= .5f);
    else {
        drums.trigger(index - 1, velocity);
        if (index == 1)
            duck = velocity;
    }
}

void Engine::note(int channel, int pitch, float velocity) {
    if (!std::isfinite(velocity)) return;
    velocity = std::clamp(velocity, 0.f, 1.f);
    if (channel == 9) {
        constexpr int keys[] = {36, 38, 39, 42, 46, 41, 37, 56, 47, 50, 64, 63, 62, 75, 70, 49, 60};
        static_assert(std::size(keys) == tracks - 1);
        for (int i = 0; i < tracks - 1; ++i)
            if (pitch == keys[i] && velocity > 0)
                strike(i + 1, velocity);
    } else if (velocity > 0) {
        bass.trigger(pitch, velocity > .78f, midiNote >= 0);
        midiNote = pitch;
        previewGate = 0;
    } else if (midiNote == pitch) {
        bass.release();
        midiNote = -1;
    }
}

void Engine::preview(int track, int pitch) {
    if (track > 0)
        strike(track, 1);
    else {
        bass.trigger(pitch, false, false);
        previewGate = static_cast<int>(rate * .17);
    }
}

void Engine::advance() {
    if (position < 0.)
        return;
    if (mode == Song && position >= songSteps) {
        if (!head.ended) {
            head = {};
            head.ended = true;
            bass.release();
            glide = false;
        }
        return;
    }

    // Delay alternate sixteenths without changing the duration of a beat.
    const int pair = 2 * static_cast<int>(position * .5);
    const double split = pair + 1. + .32 * current[Swing];
    const int step = pair + (position >= split);
    if (step > lastStep) {
        lastStep = step;
        int bar = step / steps;
        int scene = mode == Song ? seq->sceneAt(bar) : -1;
        int bank = scene < 0 ? seq->selected : seq->scenes[scene].bank;
        const int i = step % steps;
        head = {bar, i, scene, bank, false};
        auto& pattern = seq->patterns[bank];
        if (pattern.notes[i] && !seq->mute[0]) {
            bass.trigger(pattern.notes[i], pattern.accents[i], glide);
            glide = pattern.slides[i];
            const double start = step % 2 ? split : pair;
            const double end = step % 2 ? pair + 2. : split;
            releaseAt = glide ? end : start + .64 * (end - start);
        } else {
            glide = false;
            if (midiNote < 0)
                bass.release();
        }
        for (int t = 1; t < tracks; ++t) {
            const auto hit = pattern.hits[t - 1][i];
            if (hit)
                strike(t, hit == 2 ? 1.f : .70f);
        }
    }
    if (!glide && position >= releaseAt && midiNote < 0 && previewGate == 0)
        bass.release();
}

Stereo Engine::tick() {
    for (int i = 0; i < ParamCount; ++i)
        current[i] += smoothing * (target[i] - current[i]);
    if (running) {
        advance();
        if ((modulationCounter++ & 31) == 0) {
            const double phase = position * (2. * std::numbers::pi / (8 * steps));
            motion = static_cast<float>(-.28 * std::cos(phase) + .08 * std::sin(phase * 4.));
        }
        position += increment;
    } else {
        motion = 0;
    }
    if (previewGate && --previewGate == 0)
        bass.release();

    const auto& p = current;
    const float cutoff = std::clamp(p[Cutoff] + motion * p[Motion], 0.f, 1.f);
    const BassTone tone {cutoff, p[Resonance], p[EnvMod], p[Decay], p[Accent], p[Drive],
                         target[Square] >= .5f};
    duck = duck > 1.e-7f ? duck * recovery : 0.f;
    const float acid = bass.tick(tone) * (seq->mute[0] ? 0.f : p[BassLevel] * .84f) * (1.f - .46f * duck);
    const auto kit = drums.tick(p[KickTune], p[KickDecay], p[Snappy], p[HatDecay]);
    constexpr float level[] = {1, .53f, .55f, .42f, .48f, .58f, .51f, .37f,
                               .48f, .44f, .4f, .39f, .35f, .28f, .35f, .30f};
    constexpr float pan[] = {0, -.04f, .10f, -.21f, .18f, -.12f, .26f, -.28f,
                             .09f, .22f, -.21f, .08f, .27f, -.28f, .23f, -.11f};
    static_assert(std::size(level) == drumCount && std::size(pan) == drumCount);
    Stereo percussion {};
    for (int t = 0; t < drumCount; ++t) {
        if (seq->mute[t + 1])
            continue;
        const float amount = kit[t] * level[t] * p[DrumLevel] * (seq->levels[t] / 80.f);
        percussion[0] += amount * (1.f - pan[t]);
        percussion[1] += amount * (1.f + pan[t]);
    }
    Stereo clipOut = sampler.tick(*clip, p[Tune], p[Tail]);

    delayLength += (delayTarget - delayLength) * smoothing * .1;
    int length = static_cast<int>(delayLength);
    const int capacity = static_cast<int>(delay.size());
    const int tap = (write + capacity - length) % capacity;
    const int next = (tap + capacity - 1) % capacity;
    for (int c = 0; c < 2; ++c) {
        float wet = filled > length ? std::lerp(delay[tap][c], delay[next][c],
                                                static_cast<float>(delayLength - length)) : 0.f;
        filtered[c] += .37f * (wet - filtered[c]);
    }
    Stereo out;
    for (int c = 0; c < 2; ++c) {
        const float stab = seq->mute[tracks - 1] ? 0.f : clipOut[c] * p[SampleLevel] * (1.f - .35f * duck);
        const float send = (acid * .62f + stab) * (c ? .24f : 1.f);
        delay[write][c] = send + filtered[1 - c] * p[Feedback] * .84f;
        const float mix = percussion[c] + acid + stab + p[Echo] * filtered[c];
        out[c] = .965f * std::tanh(mix * 1.40f) * p[Volume];
    }
    write = (write + 1) % capacity;
    filled = std::min(filled + 1, capacity);
    return out;
}

} // namespace acid
