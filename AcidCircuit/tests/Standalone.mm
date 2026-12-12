// Exercise the standalone document, editor and render callback without audio hardware.
#import "Document.h"
#import "Editor.h"
#include "Export.h"

#include <cstdio>
#include <cstdlib>

using namespace acid;

static void require(bool ok, const char* name) {
    if (!ok) {
        std::fprintf(stderr, "Failed: %s\n", name);
        std::exit(1);
    }
}

static void click(NSView* editor, NSPoint point) {
    NSPoint position = [editor convertPoint:point toView:nil];
    for (auto type : {NSEventTypeLeftMouseDown, NSEventTypeLeftMouseUp}) {
        auto* event = [NSEvent mouseEventWithType:type location:position modifierFlags:0 timestamp:0
            windowNumber:editor.window.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
        if (type == NSEventTypeLeftMouseDown) [editor mouseDown:event];
        else [editor mouseUp:event];
    }
}

static auto exportWav(Instrument& instrument) {
    const auto& project = instrument.project;
    return renderSong(project.sequence, *project.sample, instrument.values());
}

int main() {
    @autoreleasepool {
        [NSApplication sharedApplication];
        ACIDDocument* document = [[ACIDDocument alloc] init];
        [document makeWindowControllers];
        NSWindow* window = document.windowControllers.firstObject.window;
        [window setContentSize:NSMakeSize(editorWidth * .8, editorHeight * .8)];
        [window.contentView layoutSubtreeIfNeeded];
        NSView* panel = window.contentView.subviews.firstObject;
        require(panel && NSWidth(panel.bounds) == editorWidth && NSWidth(panel.frame) < editorWidth,
                "scaled editor");

        MidiInput input;
        std::array<float, 512> left {}, right {};
        auto render = [&](Standalone& session) {
            session.render(input, left.data(), right.data(), left.size());
            return *std::max_element(left.begin(), left.end());
        };
        auto& session = [document session];
        auto& synth = session.instrument;
        require(render(session) == 0, "silent on launch");
        click(panel, NSMakePoint(393, 31));
        require(render(session) > .1f && synth.playingStep == 0 && !synth.hostTempo, "play without a DAW");
        [panel keyDown:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0
            timestamp:0 windowNumber:window.windowNumber context:nil characters:@" " charactersIgnoringModifiers:@" "
            isARepeat:NO keyCode:49]];
        require(!synth.previewing && render(session) == 0 && !document.isDocumentEdited, "space stops without edits");

        click(panel, NSMakePoint(403, 95));
        require(document.isDocumentEdited && synth.values()[Square] == 1, "synth edit marks project dirty");
        [document updateChangeCount:NSChangeCleared];
        click(panel, NSMakePoint(180, 287));
        require(document.isDocumentEdited, "step edit marks project dirty");
        synth.edit(Tempo, .30f);
        synth.project.sequence.scenes = {};
        synth.project.sequence.scenes[0] = {2, 1};
        auto sample = factorySample();
        sample->name = "Embedded";
        sample->left[42] = .125f;
        synth.project.sample = std::move(sample);
        synth.publish();

        NSString* type = @"org.acidcircuit.project";
        NSData* saved = [document dataOfType:type error:nil];
        const auto wave = exportWav(synth);
        require(wave.size() == 44 + 5 * 48000 * 6, "one bar at 120 BPM plus tail");
        [document close];

        ACIDDocument* reopened = [[ACIDDocument alloc] init];
        require([reopened readFromData:saved ofType:type error:nil], "open project");
        auto& restored = [reopened session].instrument;
        require(restored.project.sample->name == "Embedded" && restored.project.sample->left[42] == .125f
                && restored.values()[Square] == 1 && exportWav(restored) == wave, "restore settings, sample and WAV");
        NSData* truncated = [saved subdataWithRange:NSMakeRange(0, saved.length - 1)];
        NSError* error = nil;
        require(![reopened readFromData:truncated ofType:type error:&error] && error
                && [[reopened dataOfType:type error:nil] isEqualToData:saved], "reject partial project intact");
        restored.previewing = true;
        require(render([reopened session]) > .1f && exportWav(restored) == wave, "recall through first playback");
        for (int i = 1; i < 188; ++i) render([reopened session]);
        require(!restored.previewing && restored.playingStep == -1, "song stops after one bar");
        [reopened close];
    }
}
