#import "Editor.h"
#import "Document.h"
#import "MCPTools.h"

#include <cstring>

static NSMenu* addMenu(NSString* title) {
    NSMenuItem* item = [NSApp.mainMenu addItemWithTitle:title action:nullptr keyEquivalent:@""];
    item.submenu = [[NSMenu alloc] initWithTitle:title];
    return item.submenu;
}

static void createMenus() {
    NSApp.mainMenu = [[NSMenu alloc] init];
    NSMenu* app = addMenu(@"Acid Circuit");
    [app addItemWithTitle:@"About Acid Circuit" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
    [app addItem:NSMenuItem.separatorItem];
    [app addItemWithTitle:@"Hide Acid Circuit" action:@selector(hide:) keyEquivalent:@"h"];
    [app addItemWithTitle:@"Quit Acid Circuit" action:@selector(terminate:) keyEquivalent:@"q"];

    NSMenu* file = addMenu(@"File");
    [file addItemWithTitle:@"New" action:@selector(newDocument:) keyEquivalent:@"n"];
    [file addItemWithTitle:@"Open…" action:@selector(openDocument:) keyEquivalent:@"o"];
    [file addItem:NSMenuItem.separatorItem];
    [file addItemWithTitle:@"Close" action:@selector(performClose:) keyEquivalent:@"w"];
    [file addItemWithTitle:@"Save…" action:@selector(saveDocument:) keyEquivalent:@"s"];
    [file addItemWithTitle:@"Save As…" action:@selector(saveDocumentAs:) keyEquivalent:@"S"];
    [file addItem:NSMenuItem.separatorItem];
    [file addItemWithTitle:@"Allow MCP Control" action:@selector(toggleMCP:) keyEquivalent:@""];
    [file addItemWithTitle:@"Copy MCP ID" action:@selector(copyMCPID:) keyEquivalent:@""];

    NSMenu* edit = addMenu(@"Edit");
    [edit addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
    [edit addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
    [edit addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
    [edit addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"];

    NSMenu* window = addMenu(@"Window");
    [window addItemWithTitle:@"Minimize" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    [window addItemWithTitle:@"Zoom" action:@selector(performZoom:) keyEquivalent:@""];
    NSApp.windowsMenu = window;
}

@interface ACIDApplicationDelegate : NSObject <NSApplicationDelegate>
@end

@implementation ACIDApplicationDelegate
- (void)applicationDidFinishLaunching:(NSNotification*)notification {
    [NSApp activate];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)sender {
    return YES;
}
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)sender {
    // A WAV export can outlive its document window.
    if (dispatch_group_wait(ACIDCircuitPanel.exports, DISPATCH_TIME_NOW) == 0)
        return NSTerminateNow;
    dispatch_group_notify(ACIDCircuitPanel.exports, dispatch_get_main_queue(), ^{
        [sender replyToApplicationShouldTerminate:YES];
    });
    return NSTerminateLater;
}
@end

int main(int argc, char* argv[]) {
    @autoreleasepool {
        // A stdio client starts a separate process. Don't open a window,
        // claim the audio device or restore the user's documents here.
        if (argc > 1 && std::strcmp(argv[1], "--mcp") == 0)
            return acid::mcp::runServer(argc, argv);

        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        __attribute__((objc_precise_lifetime)) ACIDApplicationDelegate* delegate = [[ACIDApplicationDelegate alloc] init];
        NSApp.delegate = delegate;
        [NSDocumentController sharedDocumentController];
        createMenus();
        [NSApp run];
        NSApp.delegate = nil;
    }
    return 0;
}
