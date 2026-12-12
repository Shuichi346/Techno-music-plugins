#pragma once

// The SDK's combined component header must precede its controller headers.
#include "public.sdk/source/vst/vstsinglecomponenteffect.h"
#include "Engine.h"

#include <atomic>

namespace acid {

struct Project {
    Sequence sequence;
    std::shared_ptr<const Sample> sample;
    uint64_t revision = 0;
};

// A producer and consumer each own one slot. The third is either free or
// carries the latest edit. Only the UI thread releases old sample storage.
class Snapshots {
public:
    void publish(const Project& project) {
        buffer[writer] = project;
        writer = shared.exchange(writer | dirty) & ~dirty;
    }
    const Project& read() {
        if (shared.load() & dirty)
            reader = shared.exchange(reader) & ~dirty;
        return buffer[reader];
    }
private:
    static constexpr int dirty = 4;
    Project buffer[3];
    std::atomic<int> shared {2};
    int reader = 0, writer = 1;
};

class Plugin final : public Steinberg::Vst::SingleComponentEffect {
public:
    Plugin();
    static Steinberg::FUnknown* make(void*);
    Steinberg::tresult PLUGIN_API initialize(Steinberg::FUnknown* context) override;
    Steinberg::tresult PLUGIN_API setBusArrangements(Steinberg::Vst::SpeakerArrangement*, Steinberg::int32,
        Steinberg::Vst::SpeakerArrangement* outputs, Steinberg::int32) override;
    Steinberg::tresult PLUGIN_API setupProcessing(Steinberg::Vst::ProcessSetup& setup) override;
    Steinberg::tresult PLUGIN_API setProcessing(Steinberg::TBool active) override;
    Steinberg::tresult PLUGIN_API process(Steinberg::Vst::ProcessData& data) override;
    Steinberg::tresult PLUGIN_API setState(Steinberg::IBStream* stream) override;
    Steinberg::tresult PLUGIN_API getState(Steinberg::IBStream* stream) override;
    Steinberg::tresult PLUGIN_API setParamNormalized(Steinberg::Vst::ParamID id, double value) override;
    Steinberg::uint32 PLUGIN_API getTailSamples() override;
    Steinberg::IPlugView* PLUGIN_API createView(Steinberg::FIDString name) override;

    Values values() const;
    void edit(int id, float value);
    void publish();
    Project project;
    std::atomic<bool> previewing {false};
    std::atomic<int> strike {-1}, hostTempo {0}, playingStep {-1};
    std::atomic<float> peak {0};

private:
    Engine engine;
    Snapshots snapshots;
    std::array<std::atomic<float>, ParamCount> normalized {};
    uint64_t revision = 0;
    bool hostWasPlaying = false;
};

} // namespace acid
