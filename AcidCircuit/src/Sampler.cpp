#include "Sampler.h"

#include <AudioToolbox/AudioToolbox.h>
#include <CoreFoundation/CoreFoundation.h>

#include <algorithm>
#include <cmath>
#include <numbers>

namespace acid {
namespace {

bool validRate(double rate) {
    return rate >= 8000.0 && rate <= 384000.0;
}

// A short windowed sinc interpolates fractional positions. Widen the kernel
// when pitching up to suppress aliases, with a bounded cost at extreme ratios.
constexpr int lobes = 6;
constexpr int resolution = 512;
const auto kernel = [] {
    std::array<float, lobes * resolution + 1> table{};
    table[0] = 1.0f;
    for (std::size_t i = 1; i < lobes * resolution; ++i) {
        const double x = std::numbers::pi * static_cast<double>(i) / resolution;
        const double window = 0.5 * (1.0 + std::cos(x / lobes));
        table[i] = static_cast<float>(window * std::sin(x) / x);
    }
    return table;
}();

std::array<float, 2> interpolate(const Sample& sample, double frame, double step) {
    const double width = std::clamp(step, 1.0, 8.0);
    const auto firstTap = static_cast<std::size_t>(std::max(0.0, std::ceil(frame - lobes * width)));
    const auto lastTap = std::min(sample.left.size() - 1, static_cast<std::size_t>(frame + lobes * width));
    const double scale = resolution / width;
    float left = 0.0f, right = 0.0f;
    for (auto i = firstTap; i <= lastTap; ++i) {
        const double distance = std::abs(static_cast<double>(i) - frame);
        const auto index = static_cast<std::size_t>(distance * scale + 0.5);
        const float weight = kernel[index];
        left += weight * sample.left[i];
        right += weight * sample.right[i];
    }
    return {static_cast<float>(left / width), static_cast<float>(right / width)};
}

} // namespace

std::unique_ptr<Sample> loadSample(const std::string& utf8Path, std::string& error) {
    error.clear();
    const auto fail = [&](const char* message) -> std::unique_ptr<Sample> {
        error = message;
        return nullptr;
    };
    if (utf8Path.empty() || utf8Path.find('\0') != std::string::npos)
        return fail("Invalid sample path.");

    CFURLRef url = CFURLCreateFromFileSystemRepresentation(
        nullptr, reinterpret_cast<const UInt8*>(utf8Path.data()),
        static_cast<CFIndex>(utf8Path.size()), false);
    if (!url)
        return fail("Invalid sample path.");

    ExtAudioFileRef source = nullptr;
    const OSStatus status = ExtAudioFileOpenURL(url, &source);
    CFRelease(url);
    std::unique_ptr<OpaqueExtAudioFile, decltype(&ExtAudioFileDispose)> file(
        source, ExtAudioFileDispose);
    if (status != noErr || !source)
        return fail("Cannot open this audio file.");

    AudioStreamBasicDescription format{};
    UInt32 size = sizeof(format);
    if (ExtAudioFileGetProperty(source, kExtAudioFileProperty_FileDataFormat,
                                &size, &format) != noErr)
        return fail("Cannot read the audio format.");
    const UInt32 channels = format.mChannelsPerFrame;
    if (channels != 1 && channels != 2)
        return fail("Choose a mono or stereo file.");
    if (!validRate(format.mSampleRate))
        return fail("Choose a sample rate from 8 to 384 kHz.");

    SInt64 length = 0;
    size = sizeof(length);
    if (ExtAudioFileGetProperty(source, kExtAudioFileProperty_FileLengthFrames,
                                &size, &length) != noErr || length <= 0)
        return fail("Cannot determine the sample length.");
    constexpr auto tooLong = "Sample exceeds 1,440,000 frames (30 s at 48 kHz).";
    if (length > maxSampleFrames)
        return fail(tooLong);

    AudioStreamBasicDescription pcm{};
    pcm.mSampleRate = format.mSampleRate;
    pcm.mFormatID = kAudioFormatLinearPCM;
    pcm.mFormatFlags = kAudioFormatFlagsNativeFloatPacked;
    pcm.mFramesPerPacket = 1;
    pcm.mChannelsPerFrame = channels;
    pcm.mBytesPerFrame = pcm.mBytesPerPacket = channels * sizeof(float);
    pcm.mBitsPerChannel = 32;
    if (ExtAudioFileSetProperty(source, kExtAudioFileProperty_ClientDataFormat,
                                sizeof(pcm), &pcm) != noErr)
        return fail("Unsupported sample encoding.");

    auto result = std::make_unique<Sample>();
    result->name = utf8Path.substr(utf8Path.find_last_of('/') + 1);
    result->sampleRate = pcm.mSampleRate;
    result->left.reserve(static_cast<std::size_t>(length));
    result->right.reserve(static_cast<std::size_t>(length));
    constexpr UInt32 blockFrames = 4096;
    std::array<float, blockFrames * 2> buffer;
    for (;;) {
        UInt32 count = blockFrames;
        AudioBufferList list{};
        list.mNumberBuffers = 1;
        list.mBuffers[0] = {channels, count * pcm.mBytesPerFrame, buffer.data()};
        if (ExtAudioFileRead(source, &count, &list) != noErr || count > blockFrames)
            return fail("Could not decode the sample.");
        if (count == 0)
            break;
        if (result->left.size() + count > maxSampleFrames)
            return fail(tooLong);
        for (UInt32 i = 0; i < count; ++i) {
            const float left = buffer[i * channels];
            const float right = buffer[(i + 1) * channels - 1];
            if (!std::isfinite(left) || !std::isfinite(right))
                return fail("Sample contains invalid audio data.");
            result->left.push_back(std::clamp(left, -1.0f, 1.0f));
            result->right.push_back(std::clamp(right, -1.0f, 1.0f));
        }
    }
    if (result->left.empty())
        return fail("The sample is empty.");
    return result;
}

std::unique_ptr<Sample> factorySample() {
    auto sample = std::make_unique<Sample>();
    sample->name = "Orbit Am";
    sample->sampleRate = 48000.0;
    constexpr int frames = 33600;
    sample->left.resize(frames);
    sample->right.resize(frames);

    // A minor triad with a glassy FM transient and cross-fed early reflections.
    for (std::size_t i = 0; i < frames; ++i) {
        const double time = static_cast<double>(i) / sample->sampleRate;
        const double brightness = 1.9 * std::exp(-time * 32.0);
        const double gain = (1.0 - std::exp(-time * 850.0)) * std::exp(-time * 12.5);
        const auto note = [&](double hz) {
            const double phase = 2.0 * std::numbers::pi * hz * time;
            return gain * std::sin(phase + brightness * std::sin(phase * 2.003));
        };
        const double a = note(220.0), c = note(261.626), e = note(329.628);
        const float echoL = i >= 2927 ? sample->right[i - 2927] * 0.29f : 0.0f;
        const float echoR = i >= 3793 ? sample->left[i - 3793] * 0.29f : 0.0f;
        sample->left[i] = static_cast<float>(0.34 * a + 0.37 * c + 0.21 * e) + echoL;
        sample->right[i] = static_cast<float>(0.34 * a + 0.21 * c + 0.37 * e) + echoR;
    }
    return sample;
}

void Sampler::prepare(double sampleRate) {
    outputRate = std::isfinite(sampleRate) && sampleRate > 0.0 ? sampleRate : 48000.0;
    reset();
}

void Sampler::reset() {
    starting = false;
    envelope = 0.0;
    previous = {};
    tail = {};
}

void Sampler::trigger(float velocity, float start, bool reverse) {
    tail = previous;
    attack = 0.0f;
    envelope = std::clamp(velocity, 0.0f, 1.0f);
    offset = std::clamp(start, 0.0f, 1.0f);
    backwards = reverse;
    starting = true;
}

std::array<float, 2> Sampler::tick(const Sample& sample, float tune, float decay) {
    const auto frames = sample.left.size();
    if (!(envelope > 0.00001) || frames == 0 || frames > maxSampleFrames ||
        frames != sample.right.size() || !validRate(sample.sampleRate) ||
        !std::isfinite(tune) || !std::isfinite(decay)) {
        reset();
        return {};
    }
    const double last = static_cast<double>(frames - 1);
    if (starting) {
        position = offset * last;
        starting = false;
    }
    if (!(position <= last)) {
        reset();
        return {};
    }

    const double step = sample.sampleRate / outputRate * std::exp2(4.0 * std::clamp(tune, 0.f, 1.f) - 2.0);
    const auto stereo = interpolate(sample, backwards ? last - position : position, step);
    // Crossfade retriggers and soften abrupt cuts at both ends of imported audio.
    const double fadeFrames = 0.001 * outputRate;
    attack = std::min(1.0f, attack + static_cast<float>(1.0 / fadeFrames));
    const double remaining = (last - position) / step + 1.0;
    const float gain = static_cast<float>(attack * envelope * std::min(1.0, remaining / fadeFrames));
    for (std::size_t channel = 0; channel < 2; ++channel)
        previous[channel] = stereo[channel] * gain + (1.0f - attack) * tail[channel];

    position += step;
    decay = std::clamp(decay, 0.f, 1.f);
    const double time = 0.008 + 0.3 * decay * decay * decay;
    envelope *= std::exp(-(1.0 - decay) / (time * outputRate));
    return previous;
}

} // namespace acid
