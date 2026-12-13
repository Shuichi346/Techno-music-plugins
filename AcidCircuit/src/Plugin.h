#pragma once

// The SDK's combined component header must precede its controller headers.
#include "public.sdk/source/vst/vstsinglecomponenteffect.h"
#include "Instrument.h"

namespace acid {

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

    Instrument instrument;
};

} // namespace acid
