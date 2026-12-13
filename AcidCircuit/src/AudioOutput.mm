#include "AudioOutput.h"

namespace acid {

bool AudioOutput::start(void* owner, Render callback) {
    if (unit || !callback)
        return false;
    const AudioComponentDescription description {
        kAudioUnitType_Output, kAudioUnitSubType_DefaultOutput, kAudioUnitManufacturer_Apple, 0, 0
    };
    auto component = AudioComponentFindNext(nullptr, &description);
    if (!component || AudioComponentInstanceNew(component, &unit) != noErr)
        return false;

    context = owner;
    render = callback;
    AURenderCallbackStruct input {};
    input.inputProcRefCon = this;
    input.inputProc = [](void* ref, AudioUnitRenderActionFlags*, const AudioTimeStamp*, UInt32,
                         UInt32 frames, AudioBufferList* buffers) -> OSStatus {
        if (!buffers || buffers->mNumberBuffers != 2)
            return kAudio_ParamError;
        for (UInt32 channel = 0; channel < 2; ++channel) {
            const auto& buffer = buffers->mBuffers[channel];
            if (!buffer.mData || buffer.mDataByteSize < frames * sizeof(float))
                return kAudio_ParamError;
        }
        auto* output = static_cast<AudioOutput*>(ref);
        output->render(output->context, static_cast<float*>(buffers->mBuffers[0].mData),
                       static_cast<float*>(buffers->mBuffers[1].mData), static_cast<int>(frames));
        return noErr;
    };

    // The output unit tracks the system default device and converts our stereo stream.
    AudioStreamBasicDescription format {};
    FillOutASBDForLPCM(format, sampleRate, 2, 32, 32, true, false, true);
    if (AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0,
                             &format, sizeof(format)) != noErr ||
        AudioUnitSetProperty(unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0,
                             &input, sizeof(input)) != noErr ||
        AudioUnitInitialize(unit) != noErr || AudioOutputUnitStart(unit) != noErr) {
        stop();
        return false;
    }
    return true;
}

void AudioOutput::stop() {
    if (!unit)
        return;
    AudioOutputUnitStop(unit);
    AudioUnitUninitialize(unit);
    AudioComponentInstanceDispose(unit);
    unit = nullptr;
}

} // namespace acid
