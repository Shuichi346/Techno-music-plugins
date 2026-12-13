#import "Document.h"
#import "Editor.h"
#import "MCPLink.h"
#import "MusicTools.h"

using namespace acid;

namespace {

// One MIDI client and one output for the app. Stop the callback before
// switching documents so it never borrows a closed document's instrument.
struct Playback {
    MidiInput midi;
    AudioOutput output;
    Standalone* current = nullptr;

    void stop() {
        if (!current) return;
        output.stop();
        current->instrument.previewing = false;
        current->instrument.reset();
        current = nullptr;
    }

    bool select(Standalone& session, ACIDCircuitPanel* editor) {
        if (current == &session) return true;
        stop();
        if (!midi.start())
            [editor message:@"MIDI input unavailable. LOOP and SONG are still available."];
        midi.drain(session.instrument.engine, false);
        current = &session;
        if (!output.start(this, [](void* context, float* left, float* right, int frames) {
            auto& player = *static_cast<Playback*>(context);
            player.current->render(player.midi, left, right, frames);
        })) {
            current = nullptr;
            [editor message:@"Audio output unavailable. Check your Mac’s sound output and press PLAY to retry."];
            return false;
        }
        return true;
    }
};

Playback playback;

} // namespace

// Keep the panel's drawing and hit testing in the same logical coordinates.
@interface ACIDCanvas : NSView
@end

@implementation ACIDCanvas
- (void)layout {
    [super layout];
    const NSRect bounds = self.bounds;
    const double scale = std::min(NSWidth(bounds) / editorWidth, NSHeight(bounds) / editorHeight);
    NSView* editor = self.subviews.firstObject;
    editor.frame = NSMakeRect(NSMidX(bounds) - editorWidth * scale / 2,
                              NSMidY(bounds) - editorHeight * scale / 2,
                              editorWidth * scale, editorHeight * scale);
    editor.bounds = NSMakeRect(0, 0, editorWidth, editorHeight);
}
@end

@implementation ACIDDocument {
    Standalone session;
    ACIDCircuitPanel* editor;
    ACIDMCPLink* link;
    NSString* editToken;
}

- (Standalone&)session { return session; }

- (void)musicChanged {
    if (link) editToken = NSUUID.UUID.UUIDString;
    [self updateChangeCount:NSChangeDone];
}

- (void)makeWindowControllers {
    __weak ACIDDocument* document = self;
    auto changed = [document] { [document musicChanged]; };
    session.instrument.projectEdited = changed;
    session.instrument.parameterEdited = [changed](int, float) { changed(); };

    NSRect frame = NSMakeRect(0, 0, editorWidth, editorHeight);
    auto style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                 NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow* window = [[NSWindow alloc] initWithContentRect:frame styleMask:style
                                                   backing:NSBackingStoreBuffered defer:NO];
    window.delegate = self;
    window.releasedWhenClosed = NO;
    window.contentAspectRatio = frame.size;
    window.contentMinSize = NSMakeSize(editorWidth * .65, editorHeight * .65);
    window.backgroundColor = NSColor.blackColor;
    NSView* canvas = [[ACIDCanvas alloc] initWithFrame:frame];
    editor = [[ACIDCircuitPanel alloc] initWithInstrument:&session.instrument standalone:YES];
    [canvas addSubview:editor];
    window.contentView = canvas;
    window.initialFirstResponder = editor;

    const auto available = [window contentRectForFrameRect:NSScreen.mainScreen.visibleFrame].size;
    const double scale = std::min({1., available.width / editorWidth, available.height / editorHeight});
    [window setContentSize:NSMakeSize(editorWidth * scale, editorHeight * scale)];
    [window center];
    [self addWindowController:[[NSWindowController alloc] initWithWindow:window]];
}

- (void)windowDidBecomeMain:(NSNotification*)notification {
    if (!playback.select(session, editor)) {
        __weak ACIDDocument* document = self;
        editor.retryAudio = ^BOOL {
            ACIDDocument* owner = document;
            return owner && playback.select(owner->session, owner->editor);
        };
    }
}

- (void)close {
    [link invalidate];
    link = nil;
    if (playback.current == &session) playback.stop();
    [editor detach];
    [super close];
}

- (NSString*)mcpIdentifier { return link.identifier; }

- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item {
    if (item.action == @selector(toggleMCP:)) {
        if ([(id)item isKindOfClass:NSMenuItem.class])
            [(NSMenuItem*)item setState:link ? NSControlStateValueOn : NSControlStateValueOff];
        return YES;
    }
    if (item.action == @selector(copyMCPID:)) return link != nil;
    return [super validateUserInterfaceItem:item];
}

- (IBAction)toggleMCP:(id)sender {
    if (link) {
        [link invalidate];
        link = nil;
        editor.window.subtitle = @"";
        [editor message:@"MCP access disabled."];
        return;
    }
    __weak ACIDDocument* document = self;
    link = [[ACIDMCPLink alloc] initWithHandler:^NSDictionary*(NSDictionary* request) {
        return [document handleMCP:request];
    }];
    if (!link) {
        [editor message:@"Unable to enable local MCP control."];
        return;
    }
    editToken = NSUUID.UUID.UUIDString;
    editor.window.subtitle = @"MCP enabled  ·  File → Copy MCP ID";
    [editor message:@"Only share the ID with trusted local agents. It grants read, edit, playback and export access."];
}

- (IBAction)copyMCPID:(id)sender {
    if (!link) return;
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard setString:link.identifier forType:NSPasteboardTypeString];
    [editor message:@"MCP ID copied. Paste it with your instructions in a trusted local agent."];
}

- (NSDictionary*)handleMCP:(NSDictionary*)request {
    if (!link) return nil;
    Instrument& synth = session.instrument;
    NSString* action = request[@"action"];
    if ([action isEqual:@"inspect"]) {
        NSMutableDictionary* state = [mcp::describeMusic(synth) mutableCopy];
        state[@"revision"] = editToken;
        state[@"playing"] = @(synth.previewing.load());
        [editor message:@"MCP read this project."];
        return state;
    }
    if ([action isEqual:@"snapshot"]) {
        [editor message:@"MCP requested a copy for saving or export."];
        return @{@"data": [self dataOfType:@"org.acidcircuit.project" error:nil]};
    }
    if ([action isEqual:@"playback"]) {
        NSNumber* playing = request[@"playing"];
        if (!playing || CFGetTypeID((__bridge CFTypeRef)playing) != CFBooleanGetTypeID())
            return @{@"error": @"Expected playing to be a boolean."};
        if (playing.boolValue) {
            const auto& seq = synth.project.sequence;
            if (seq.mode == Live || (seq.mode == Song && !seq.length()))
                return @{@"error": @"Select loop or a non-empty song before playing."};
            if (playback.current != &session)
                return @{@"error": @"Bring the shared window to the front and check the audio output."};
        }
        synth.previewing = playing.boolValue;
        [editor message:synth.previewing ? @"MCP started playback." : @"MCP stopped playback."];
    } else if ([action isEqual:@"edit"]) {
        if (![editToken isEqual:request[@"revision"]])
            return @{@"error": @"The song changed. Inspect the project again before editing."};
        if (editor.isEditing)
            return @{@"error": @"Finish the current edit or close the sheet before editing."};
        const Sequence before = synth.project.sequence;
        const Values values = synth.values();
        if (NSString* error = mcp::applyEdit(synth, request[@"edit"]))
            return @{@"error": error};
        if (before != synth.project.sequence || values != synth.values()) {
            [editor rememberSequence:before controls:values];
            [editor message:@"MCP edited the project. Click UNDO to restore the previous settings and notes."];
        }
    } else return @{@"error": @"Unknown editor action."};
    return @{@"revision": editToken, @"playing": @(synth.previewing.load()),
             @"bars": @(synth.project.sequence.length()), @"bpm": @(previewBpm(synth.values()))};
}

- (NSData*)dataOfType:(NSString*)type error:(NSError**)error {
    return projectData(session.instrument);
}

- (BOOL)readFromData:(NSData*)data ofType:(NSString*)type error:(NSError**)error {
    const bool ok = readProject(session.instrument, data);
    if (ok && link) editToken = NSUUID.UUID.UUIDString;
    if (!ok && error)
        *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadCorruptFileError userInfo:nil];
    return ok;
}
@end

NSData* acid::projectData(const Instrument& instrument) {
    NSMutableData* data = [NSMutableData data];
    instrument.save([&](const void* bytes, int32_t count) {
        [data appendBytes:bytes length:count];
        return true;
    });
    return data;
}

bool acid::readProject(Instrument& instrument, NSData* data) {
    NSUInteger offset = 0;
    return instrument.load([&](void* bytes, int32_t count) {
        if (static_cast<NSUInteger>(count) > data.length - offset) return false;
        [data getBytes:bytes range:NSMakeRange(offset, count)];
        offset += count;
        return true;
    });
}
