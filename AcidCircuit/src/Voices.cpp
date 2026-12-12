#include "Voices.h"

#include <algorithm>
#include <cmath>
#include <numbers>

namespace acid {
namespace {

constexpr float pi = std::numbers::pi_v<float>;

float saturate(float input) {
    return input / std::sqrt(1.f + input * input);
}

float cycle(float phase) {
    return phase - std::floor(phase);
}

// Polynomial step correction on both sides of the oscillator discontinuity.
float saw(float phase, float increment) {
    float value = 2.f * phase - 1.f;
    if (phase < increment) {
        const float edge = 1.f - phase / increment;
        value += edge * edge;
    } else if (phase > 1.f - increment) {
        const float edge = 1.f + (phase - 1.f) / increment;
        value -= edge * edge;
    }
    return value;
}

// The first capacitor is half-sized and adjacent stages load each other.
// Eliminate the four trapezoidal integrators from the output backwards, so
// resonance can feed back without inserting a sample of delay in the loop.
struct DiodeLadder {
    explicit DiodeLadder(float g) {
        const float diagonal = 1.f + 2.f * g;
        scale[3] = 1.f / diagonal;
        link[3] = g * scale[3];
        for (int i = 2; i >= 0; --i) {
            const float step = i == 0 ? 2.f * g : g;
            scale[i] = 1.f / (diagonal - step * link[i + 1]);
            link[i] = step * scale[i];
        }
        feedthrough = link[0] * link[1] * link[2] * link[3];
    }

    float tick(float input, float feedback, std::array<float, 4>& state) const {
        float offset[4];
        offset[3] = scale[3] * state[3];
        for (int i = 2; i >= 0; --i)
            offset[i] = scale[i] * state[i] + link[i] * offset[i + 1];

        float memory = offset[0];
        for (int i = 1; i < 4; ++i)
            memory = link[i] * memory + offset[i];

        float value = saturate((input - feedback * memory) / (1.f + feedback * feedthrough));
        for (int i = 0; i < 4; ++i) {
            value = link[i] * value + offset[i];
            state[i] = 2.f * value - state[i];
        }
        return value;
    }

    float scale[4], link[4], feedthrough;
};

enum Lane { kick, snare, clap, closedHat, openHat, lowTom, rim, cowbell,
            midTom, highTom, lowConga, midConga, highConga, claves, maracas, cymbal };
static_assert(cymbal + 1 == drumCount);

float sine(float cycles) {
    return std::sin(2.f * pi * cycles);
}

} // namespace

void Bass::prepare(double sampleRate) {
    dt = 1.f / static_cast<float>(sampleRate);
    reset();
}

void Bass::reset() {
    phase = pitch = targetPitch = 0.f;
    amplitude = envelope = accentPulse = accentSweep = 0.f;
    gate = accented = false;
    ladder = {};
    dc = previous = 0.f;
}

void Bass::trigger(int midiNote, bool accent, bool legato) {
    targetPitch = static_cast<float>(std::clamp(midiNote, 0, 127) - 69) / 12.f;
    if (!legato || !gate) {
        pitch = targetPitch;
        envelope = 1.f;
    }
    if (accent)
        accentPulse = 1.f;
    accented = accent;
    gate = true;
}

void Bass::release() {
    gate = false;
}

float Bass::tick(const BassTone& tone) {
    if (!gate && amplitude < 1.e-6f) {
        if (amplitude != 0.f)
            reset();
        return 0.f;
    }

    // Glide the oscillator in octaves while the filter envelope keeps running.
    pitch += (targetPitch - pitch) * (dt / 0.021f);
    const float increment = std::min(0.23f, 220.f * dt * std::exp2(pitch));
    amplitude += gate ? (1.f - amplitude) * (dt / 0.0012f) : -amplitude * (dt / 0.010f);
    const float decay = accented ? 0.028f : 0.018f + 0.24f * tone.decay * tone.decay;
    envelope = envelope > 1.e-8f ? envelope * (1.f - dt / decay) : 0.f;
    accentPulse = accentPulse > 1.e-8f ? accentPulse * (1.f - dt / 0.050f) : 0.f;
    const float sweepTime = 0.002f + 0.017f * tone.resonance;
    accentSweep += (accentPulse - accentSweep) * (dt / sweepTime);
    if (accentSweep < 1.e-8f)
        accentSweep = 0.f;

    const float octaves = 5.5f * tone.cutoff + tone.envMod * (4.6f * envelope - 0.85f)
                          + 2.5f * tone.accent * accentSweep;
    const float frequency = std::min(65.f * std::exp2(octaves), 0.32f / dt);
    const DiodeLadder filter(std::tan(0.5f * pi * frequency * dt) / std::numbers::sqrt2_v<float>);
    // For this ladder the linear oscillation threshold is a loop gain of 17.
    const float feedback = 16.95f * tone.resonance * (1.65f - 0.65f * tone.resonance);
    const float gain = (1.f + 0.58f * feedback) * (6.f + 14.f * tone.drive);
    const float level = amplitude * (0.66f + 0.33f * tone.accent * accentPulse);

    // Run oscillator, ladder and drive at double rate and low-pass on decimation.
    float result = previous;
    for (int i = 0; i < 2; ++i) {
        phase = cycle(phase + increment);
        float wave = saw(phase, increment);
        if (tone.square)
            wave = 0.78f * wave - 0.62f * saw(cycle(phase + 0.44f), increment);
        const float filtered = filter.tick(0.105f * wave, feedback, ladder);
        const float driven = saturate(gain * filtered);
        dc += (driven - dc) * (pi * 23.f * dt);
        previous = driven - dc;
        result += (i == 0 ? 2.f : 1.f) * previous;
    }
    return level * 0.25f * result;
}

void Drums::BandPass::prepare(float dt, float frequency, float quality) {
    const float angle = 2.f * pi * std::min(frequency * dt, 0.42f);
    const float alpha = std::sin(angle) / (2.f * quality);
    gain = alpha / (1.f + alpha);
    a1 = -2.f * std::cos(angle) / (1.f + alpha);
    a2 = (1.f - alpha) / (1.f + alpha);
    z1 = z2 = 0.f;
}

float Drums::BandPass::tick(float input) {
    const float output = gain * input + z1;
    z1 = z2 - a1 * output;
    z2 = -gain * input - a2 * output;
    return output;
}

void Drums::prepare(double sampleRate) {
    dt = 1.f / static_cast<float>(sampleRate);
    noiseGain = std::sqrt(static_cast<float>(sampleRate) / 48000.f);
    reset();
}

void Drums::reset() {
    hits = {};
    last = {};
    metalPhase = {0.f, 0.28f, 0.43f, 0.59f, 0.76f, 0.94f};
    noiseState = 0x4318263d;
    wires.prepare(dt, 4900.f, 0.66f);
    hands.prepare(dt, 1150.f, 1.05f);
    hats.prepare(dt, 8350.f, 1.55f);
    shine.prepare(dt, 10200.f, 0.8f);
    bell.prepare(dt, 760.f, 0.85f);
    cymbalBody.prepare(dt, 3460.f, 1.15f);
    shaker.prepare(dt, 8250.f, 1.9f);
}

void Drums::trigger(int lane, float velocity) {
    if (lane < 0 || lane >= static_cast<int>(hits.size()) || velocity <= 0.f)
        return;
    if (lane == closedHat)
        hits[openHat] = {};
    if (lane == openHat) {
        // A simultaneous closed hit wins regardless of lane traversal order.
        if (hits[closedHat].level > 0.f && hits[closedHat].time == 0.f)
            return;
        hits[closedHat] = {};
    }
    hits[lane] = {std::min(velocity, 1.f), 0.f, 0.f, last[lane]};
}

std::array<float, drumCount> Drums::tick(float kickTune, float kickDecay, float snappy, float hatDecay) {
    // A continuous metal source feeds both hats and the two-tone cowbell.
    constexpr float frequencies[] = {205.3f, 369.6f, 304.4f, 522.7f, 800.f, 540.f};
    float metal = 0.f, pair = 0.f;
    for (std::size_t i = 0; i < metalPhase.size(); ++i) {
        const float step = dt * frequencies[i];
        metalPhase[i] = cycle(metalPhase[i] + step);
        const float pulse = saw(metalPhase[i], step) - saw(cycle(metalPhase[i] + 0.48f), step);
        metal += pulse;
        if (i >= 4)
            pair += pulse;
    }

    noiseState ^= noiseState << 13;
    noiseState ^= noiseState >> 17;
    noiseState ^= noiseState << 5;
    const float noise = static_cast<float>(noiseState) * 0x1p-31f - 1.f;
    const float sizzle = shine.tick(hats.tick(metal + 0.26f * noise * noiseGain));
    const float ring = bell.tick(pair);
    const float wash = cymbalBody.tick(metal);
    const float grain = shaker.tick(noise * noiseGain);
    const float wireNoise = wires.tick(noise * noiseGain);
    const float clapNoise = hands.tick(noise * noiseGain);

    std::array<float, drumCount> output{};
    for (std::size_t i = 0; i < hits.size(); ++i) {
        Hit& hit = hits[i];
        if (hit.level < 1.e-6f)
            continue;

        const float t = hit.time;
        float sound = 0.f, decay = 0.f;
        switch (i) {
            case kick: {
                const float pitch = 37.f * std::exp2(kickTune) + 92.f * std::exp(-t / 0.006f);
                hit.phase = cycle(hit.phase + dt * pitch);
                const float click = (0.22f * noise + 0.24f) * std::exp(-t / 0.0011f);
                sound = 1.12f * saturate(1.45f * sine(hit.phase) + click);
                decay = 0.045f + 0.30f * kickDecay * kickDecay;
                break;
            }
            case snare:
                sound = saturate(0.44f * sine(180.f * t)
                                 + 0.25f * sine(330.f * t) * std::exp(-t / 0.055f)
                                 + (0.20f + 1.52f * snappy) * wireNoise);
                decay = 0.065f;
                break;
            case clap: {
                // Three close bursts excite a longer filtered noise tail.
                const float age = t < 0.033f ? std::fmod(t, 0.011f) : t - 0.033f;
                const float burst = std::exp(-age / 0.0034f);
                sound = saturate(4.8f * clapNoise) * (burst + (t >= 0.033f ? 0.53f : 0.f));
                decay = 0.080f;
                break;
            }
            case closedHat:
            case openHat:
                sound = saturate(1.7f * sizzle);
                decay = i == closedHat ? 0.007f + 0.031f * hatDecay
                                       : 0.045f + 0.24f * hatDecay * hatDecay;
                break;
            case lowTom:
            case midTom:
            case highTom: {
                const float hz = i == lowTom ? 97.f : i == midTom ? 137.f : 195.f;
                hit.phase = cycle(hit.phase + dt * hz * (1.f + .24f * std::exp(-t / .026f)));
                sound = .74f * sine(hit.phase) + .13f * clapNoise * std::exp(-t / .038f);
                decay = .11f;
                break;
            }
            case lowConga:
            case midConga:
            case highConga: {
                const float hz = i == lowConga ? 165.f : i == midConga ? 223.f : 322.f;
                hit.phase = cycle(hit.phase + dt * hz * (1.f + .13f * std::exp(-t / .008f)));
                sound = .83f * sine(hit.phase) + .21f * sine(1.59f * hz * t) * std::exp(-t / .022f);
                decay = i == highConga ? .052f : .080f;
                break;
            }
            case claves:
                sound = .84f * sine(2480.f * t) + .10f * wireNoise * std::exp(-t / .001f);
                decay = .017f;
                break;
            case maracas:
                sound = saturate(2.7f * grain) * (1.f - std::exp(-t / .0025f));
                decay = .023f;
                break;
            case cymbal:
                sound = saturate(.68f * wash * std::exp(-t / .12f) + 1.2f * sizzle + .13f * grain);
                decay = .24f + .56f * hatDecay;
                break;
            case rim:
                sound = 0.45f * sine(480.f * t) + 0.31f * sine(830.f * t)
                        + 0.22f * sine(1660.f * t) + 0.32f * wireNoise * std::exp(-t / 0.002f);
                decay = 0.012f;
                break;
            case cowbell:
                sound = saturate(0.84f * ring) * (0.52f + 0.48f * std::exp(-t / 0.018f));
                decay = 0.096f;
                break;
        }

        output[i] = sound * hit.level;
        // Bridge the phase reset without adding energy on rapid retriggers.
        if ((i == kick || i == lowTom || (i >= midTom && i <= highConga)) && t < 0.0004f)
            output[i] = std::lerp(hit.residual, output[i], std::min(1.f, (t + dt) / 0.0004f));
        hit.level -= hit.level * (dt / decay);
        hit.time += dt;
    }
    last = output;
    return output;
}

} // namespace acid
