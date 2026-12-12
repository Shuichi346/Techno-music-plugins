// Exercise the signed bundle through its public ABI without opening a DAW.
#import <AppKit/AppKit.h>

#include "pluginterfaces/gui/iplugview.h"
#include "pluginterfaces/vst/ivstaudioprocessor.h"
#include "pluginterfaces/vst/ivsteditcontroller.h"
#include "pluginterfaces/vst/ivstprocesscontext.h"
#include "public.sdk/source/common/memorystream.h"
#include "public.sdk/source/vst/hosting/eventlist.h"
#include "public.sdk/source/vst/hosting/hostclasses.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <cstring>

using namespace Steinberg;
using namespace Steinberg::Vst;

static void require(bool ok, const char* name) {
    if (!ok) {
        std::fprintf(stderr, "Failed: %s\n", name);
        std::exit(1);
    }
}

static void click(NSView* view, NSPoint point) {
    NSPoint position = [view convertPoint:point toView:nil];
    for (auto type : {NSEventTypeLeftMouseDown, NSEventTypeLeftMouseUp}) {
        auto* event = [NSEvent mouseEventWithType:type location:position modifierFlags:0 timestamp:0
                                   windowNumber:view.window.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
        if (type == NSEventTypeLeftMouseDown) [view mouseDown:event];
        else [view mouseUp:event];
    }
}

int main(int argc, char** argv) {
    @autoreleasepool {
        require(argc >= 2, "provide plug-in path");
        [NSApplication sharedApplication];
        NSURL* url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]] isDirectory:YES];
        auto bundle = CFBundleCreate(nullptr, (__bridge CFURLRef)url);
        require(bundle && CFBundleLoadExecutable(bundle), "load VST3");
        auto symbol = [&](CFStringRef name) { return CFBundleGetFunctionPointerForName(bundle, name); };
        auto enter = reinterpret_cast<bool(*)(CFBundleRef)>(symbol(CFSTR("bundleEntry")));
        auto leave = reinterpret_cast<bool(*)()>(symbol(CFSTR("bundleExit")));
        auto factoryFn = reinterpret_cast<IPluginFactory*(*)()>(symbol(CFSTR("GetPluginFactory")));
        require(enter && leave && factoryFn && enter(bundle), "bundle exports");
        IPluginFactory* factory = factoryFn();
        PClassInfo info {};
        require(factory && factory->getClassInfo(0, &info) == kResultOk, "class info");
        IComponent* component = nullptr;
        require(factory->createInstance(info.cid, IComponent::iid, (void**)&component) == kResultOk, "instantiate");
        auto* host = new HostApplication();
        require(component->initialize(host) == kResultOk, "initialize");
        IEditController* controller = nullptr;
        IAudioProcessor* processor = nullptr;
        require(component->queryInterface(IEditController::iid, (void**)&controller) == kResultOk, "controller");
        require(component->queryInterface(IAudioProcessor::iid, (void**)&processor) == kResultOk, "processor");
        ProcessSetup setup {kRealtime, kSample32, 512, 48000.};
        require(processor->setupProcessing(setup) == kResultOk && component->setActive(true) == kResultOk
                && processor->setProcessing(true) == kResultOk, "activate");
        std::array<float, 512> left {}, right {};
        float* channels[] = {left.data(), right.data()};
        AudioBusBuffers bus;
        bus.numChannels = 2;
        bus.channelBuffers32 = channels;
        ProcessContext context {};
        context.sampleRate = setup.sampleRate;
        context.tempo = 138.;
        context.state = ProcessContext::kTempoValid | ProcessContext::kProjectTimeMusicValid;
        ProcessData data;
        data.numOutputs = 1;
        data.outputs = &bus;
        data.numSamples = 512;
        data.processContext = &context;
        auto process = [&] {
            require(processor->process(data) == kResultOk, "process");
            float peak = 0;
            for (float value : left) {
                require(std::isfinite(value) && std::abs(value) < 1, "output bounds");
                peak = std::max(peak, std::abs(value));
            }
            return peak;
        };
        require(process() == 0 && bus.silenceFlags == 3, "stopped transport");
        context.state |= ProcessContext::kPlaying;
        require(process() > .1f, "start without MIDI clip");
        context.projectTimeMusic = 4 * 32;
        require(process() > .1f, "seek into song");
        context.projectTimeMusic = 4 * 300;
        require(process() == 0, "seek beyond song end");
        context.state &= ~ProcessContext::kPlaying;
        process();

        IPlugView* editor = controller->createView(ViewType::kEditor);
        ViewRect size;
        require(editor && editor->getSize(&size) == kResultOk, "create editor");
        NSRect frame = NSMakeRect(0, 0, size.getWidth(), size.getHeight());
        NSWindow* window = [[NSWindow alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless
            backing:NSBackingStoreBuffered defer:NO];
        auto* parent = window.contentView;
        require(editor->attached((__bridge void*)parent, kPlatformTypeNSView) == kResultOk, "attach");
        NSView* view = parent.subviews.firstObject;
        require(view != nil, "editor content");
        if (argc > 2) {
            auto* bitmap = [view bitmapImageRepForCachingDisplayInRect:frame];
            [view cacheDisplayInRect:frame toBitmapImageRep:bitmap];
            NSData* png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            require([png writeToFile:[NSString stringWithUTF8String:argv[2]] atomically:YES], "editor render");
        }
        click(view, NSMakePoint(393, 31));
        require(process() > .1f, "preview");
        click(view, NSMakePoint(393, 31));
        require(process() == 0, "stop preview");

        click(view, NSMakePoint(625, 31)); // MIDI mode.
        EventList events;
        Steinberg::Vst::Event kick {};
        kick.type = Steinberg::Vst::Event::kNoteOnEvent;
        kick.noteOn.channel = 9;
        kick.noteOn.pitch = 36;
        kick.noteOn.velocity = 1.f;
        kick.sampleOffset = 201;
        events.addEvent(kick);
        data.inputEvents = &events;
        require(process() > .1f && std::all_of(left.begin(), left.begin() + 201,
                [](float sample) { return sample == 0; }), "MIDI timing inside a block");
        data.inputEvents = nullptr;
        click(view, NSMakePoint(565, 31)); // Song mode.
        require(process() == 0, "silence after mode switch");
        click(view, NSMakePoint(660, 230));  // Percussion page.
        click(view, NSMakePoint(55, 528));   // Audition cymbal.
        require(process() > .005f, "second percussion page");

        MemoryStream before, edited, restored;
        require(component->getState(&before) == kResultOk && before.getSize() > 260000, "sample in state");
        click(view, NSMakePoint(180, 287)); // Toggle note one.
        MemoryStream patternEdit;
        require(component->getState(&patternEdit) == kResultOk && before.getSize() == patternEdit.getSize()
                && std::memcmp(before.getData(), patternEdit.getData(), before.getSize()) != 0,
                "pattern edit saved independently");
        click(view, NSMakePoint(403, 95));  // Select square.
        require(component->getState(&edited) == kResultOk, "capture edits");
        require(patternEdit.getSize() == edited.getSize()
                && std::memcmp(patternEdit.getData(), edited.getData(), edited.getSize()) != 0, "waveform edit saved");
        before.seek(0, IBStream::kIBSeekSet, nullptr);
        require(component->setState(&before) == kResultOk, "restore");
        MemoryStream truncated(edited.getData(), edited.getSize() - 1);
        require(component->setState(&truncated) != kResultOk, "reject truncated sample");
        require(component->getState(&restored) == kResultOk && before.getSize() == restored.getSize()
                && std::memcmp(before.getData(), restored.getData(), before.getSize()) == 0, "lossless round trip");
        editor->removed();
        editor->release();
        processor->setProcessing(false);
        component->setActive(false);
        processor->release();
        controller->release();
        component->terminate();
        component->release();
        factory->release();
        host->release();
        require(leave(), "bundle exit");
        CFRelease(bundle);
    }
    return 0;
}
