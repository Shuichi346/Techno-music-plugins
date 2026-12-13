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

// Start a fresh MCP subprocess for each request. A live document ID and
// revision must work across processes, without retaining a stdio session.
static NSDictionary* call(NSString* app, NSString* name, NSDictionary* args, bool expectError = false) {
    NSDictionary* meta = @{@"io.modelcontextprotocol/protocolVersion": @"2026-07-28",
                           @"io.modelcontextprotocol/clientCapabilities": @{}};
    NSDictionary* request = @{@"jsonrpc": @"2.0", @"id": @"test", @"method": @"tools/call",
        @"params": @{@"_meta": meta, @"name": name, @"arguments": args}};
    NSTask* task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:app];
    task.arguments = @[@"--mcp", NSFileManager.defaultManager.currentDirectoryPath];
    NSPipe* input = [NSPipe pipe];
    NSPipe* output = [NSPipe pipe];
    task.standardInput = input;
    task.standardOutput = output;
    require([task launchAndReturnError:nil], "start MCP subprocess");
    [input.fileHandleForWriting writeData:[NSJSONSerialization dataWithJSONObject:request options:0 error:nil]];
    [input.fileHandleForWriting writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
    [input.fileHandleForWriting closeFile];
    while (task.running)
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, .01, true);
    NSData* data = [output.fileHandleForReading readDataToEndOfFile];
    NSDictionary* response = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    NSDictionary* result = response[@"result"];
    require(task.terminationStatus == 0 && result && [result[@"isError"] boolValue] == expectError,
            name.UTF8String);
    return result[@"structuredContent"];
}

static void checkEditor(NSString* app) {
    ACIDDocument* doc = [[ACIDDocument alloc] init];
    [doc makeWindowControllers];
    NSWindow* window = doc.windowControllers.firstObject.window;
    NSView* panel = window.contentView.subviews.firstObject;
    auto& synth = [doc session].instrument;
    require(!doc.mcpIdentifier, "MCP off by default");
    [doc toggleMCP:nil];
    NSString* target = doc.mcpIdentifier;
    require(target && window.subtitle.length, "MCP opt-in and indicator");
    NSDictionary* state = call(app, @"inspect_project", @{@"project": target});
    require([state[@"bars"] intValue] == 112 && !doc.isDocumentEdited, "inspect shared window");
    const auto original = projectData(synth);
    NSDictionary* edit = @{@"reset": @YES, @"bpm": @126,
        @"controls": @{@"cutoff": @0.25, @"square": @1},
        @"patterns": @[@{@"bank": @"A", @"hits": @{@"kick": @"X...X...X...X..."}}],
        @"arrangement": @[@{@"bank": @"A", @"bars": @1}]};
    NSDictionary* args = @{@"name": target, @"revision": state[@"revision"], @"edit": edit};
    call(app, @"compose_project", @{@"name": target, @"revision": state[@"revision"],
        @"edit": @{@"reset": @YES, @"bpm": @125, @"patterns": @[@{@"bank": @"A"}, @{@"bank": @"A"}]}}, true);
    require([original isEqualToData:projectData(synth)] && !doc.isDocumentEdited, "reject invalid edit intact");
    NSDictionary* changed = call(app, @"compose_project", args);
    require(doc.isDocumentEdited && synth.values()[Cutoff] == .25f && synth.beginBlock().length() == 1,
            "live edit reaches audio and marks document changed");
    call(app, @"compose_project", args, true);
    synth.edit(Resonance, .83f);
    call(app, @"compose_project", @{@"name": target, @"revision": changed[@"revision"],
        @"edit": @{@"bpm": @110}}, true);
    require(previewBpm(synth.values()) == 126 && synth.values()[Resonance] == .83f, "protect intervening user edit");
    synth.previewing = true;
    call(app, @"set_playback", @{@"editor": target, @"playing": @NO});
    require(!synth.previewing, "stop transport");

    MidiInput midi;
    std::array<float, 512> left {}, right {};
    for (NSString* mode in @[@"song", @"loop"]) {
        if ([mode isEqual:@"loop"]) {
            call(app, @"compose_project", @{@"name": target, @"revision": changed[@"revision"],
                @"edit": @{@"mode": mode}});
        }
        const auto values = synth.values();
        const auto wave = exportWav(synth);
        NSString* name = [NSUUID.UUID.UUIDString stringByAppendingString:@".acidcircuit"];
        NSDictionary* copy = call(app, @"save_copy", @{@"editor": target, @"name": name});
        NSData* saved = [NSData dataWithContentsOfFile:copy[@"path"]];
        require([saved isEqualToData:projectData(synth)], "save shared snapshot including sample");
        ACIDDocument* reopened = [[ACIDDocument alloc] init];
        require([reopened readFromData:saved ofType:@"org.acidcircuit.project" error:nil], "open shared copy");
        auto& restored = [reopened session].instrument;
        require(restored.values() == values && exportWav(restored) == wave, "shared controls and WAV on reload");
        restored.previewing = true;
        [reopened session].render(midi, left.data(), right.data(), left.size());
        require(restored.playingStep == 0 && restored.values() == values && exportWav(restored) == wave,
                "shared controls and WAV through playback");
        [reopened close];
        [NSFileManager.defaultManager removeItemAtPath:copy[@"path"] error:nil];
        if ([mode isEqual:@"song"]) {
            click(panel, NSMakePoint(1050, 232));
            require([projectData(synth) isEqualToData:original], "undo live notes and parameters");
            state = call(app, @"inspect_project", @{@"project": target});
            changed = call(app, @"compose_project", @{@"name": target, @"revision": state[@"revision"],
                @"edit": edit});
        }
    }
    [doc toggleMCP:nil];
    call(app, @"inspect_project", @{@"project": target}, true);
    [doc toggleMCP:nil];
    require(doc.mcpIdentifier && ![doc.mcpIdentifier isEqual:target], "new ID after re-enabling");
    target = doc.mcpIdentifier;
    [doc close];
    call(app, @"inspect_project", @{@"project": target}, true);
}

int main(int argc, char* argv[]) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        if (argc == 2) {
            checkEditor(@(argv[1]));
            return 0;
        }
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
