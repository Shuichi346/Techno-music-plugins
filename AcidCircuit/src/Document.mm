#import "Document.h"
#import "Editor.h"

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
}

- (Standalone&)session { return session; }

- (void)makeWindowControllers {
    __weak ACIDDocument* document = self;
    auto changed = [document] { [document updateChangeCount:NSChangeDone]; };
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
    if (playback.current == &session) playback.stop();
    [editor detach];
    [super close];
}

- (NSData*)dataOfType:(NSString*)type error:(NSError**)error {
    NSMutableData* data = [NSMutableData data];
    session.instrument.save([&](const void* bytes, int32_t count) {
        [data appendBytes:bytes length:count];
        return true;
    });
    return data;
}

- (BOOL)readFromData:(NSData*)data ofType:(NSString*)type error:(NSError**)error {
    NSUInteger offset = 0;
    const bool ok = session.instrument.load([&](void* bytes, int32_t count) {
        if (static_cast<NSUInteger>(count) > data.length - offset) return false;
        [data getBytes:bytes range:NSMakeRange(offset, count)];
        offset += count;
        return true;
    });
    if (!ok && error)
        *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadCorruptFileError userInfo:nil];
    return ok;
}
@end
