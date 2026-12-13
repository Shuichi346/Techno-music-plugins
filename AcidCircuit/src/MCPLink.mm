#import "MCPLink.h"

namespace {

constexpr CFTimeInterval replyTimeout = 5;

NSString* portName(NSString* identifier) {
    return [@"org.acidcircuit.mcp." stringByAppendingString:identifier];
}

CFDataRef receive(CFMessagePortRef, SInt32, CFDataRef data, void* context) {
    @autoreleasepool {
        if (!data || CFDataGetLength(data) > 1024 * 1024) return nullptr;
        NSDictionary* request = [NSJSONSerialization JSONObjectWithData:(__bridge NSData*)data options:0 error:nil];
        if (![request isKindOfClass:NSDictionary.class]) return nullptr;
        // A modal dialog may keep a message queued past the client's timeout.
        // Do not apply a late edit or start audio once the caller has given up.
        NSNumber* deadline = request[@"deadline"];
        if (![deadline isKindOfClass:NSNumber.class] || deadline.doubleValue <= NSProcessInfo.processInfo.systemUptime)
            return nullptr;
        auto handler = (__bridge NSDictionary* (^)(NSDictionary*))context;
        NSDictionary* response = handler(request);
        if (!response) return nullptr;
        // Binary property lists can carry an embedded sample without encoding
        // it as JSON or exposing the audio in the agent's context.
        NSData* result = [NSPropertyListSerialization dataWithPropertyList:response
            format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        return (__bridge_retained CFDataRef)result;
    }
}

} // namespace

@implementation ACIDMCPLink {
    CFMessagePortRef port;
    NSDictionary* (^callback)(NSDictionary*);
}

- (instancetype)initWithHandler:(NSDictionary* (^)(NSDictionary*))handler {
    if ((self = [super init])) {
        // The ID is a local capability. Never persist or reuse it after disconnect.
        _identifier = [NSString stringWithFormat:@"live-%08x%08x", arc4random(), arc4random()];
        callback = [handler copy];
        CFMessagePortContext context = {0, (__bridge void*)callback, nullptr, nullptr, nullptr};
        Boolean reused = false;
        port = CFMessagePortCreateLocal(nullptr, (__bridge CFStringRef)portName(_identifier),
                                        receive, &context, &reused);
        if (!port || reused) {
            if (port) CFRelease(port);
            port = nullptr;
            return nil;
        }
        // Run on the editor thread, outside modal sheets and mouse tracking.
        auto source = CFMessagePortCreateRunLoopSource(nullptr, port, 0);
        if (!source) return nil;
        CFRunLoopAddSource(CFRunLoopGetMain(), source, kCFRunLoopDefaultMode);
        CFRelease(source);
    }
    return self;
}

- (void)invalidate {
    if (port) {
        CFMessagePortInvalidate(port);
        CFRelease(port);
        port = nullptr;
    }
}
- (void)dealloc { [self invalidate]; }
@end

namespace acid::mcp {

bool isEditorID(id value) {
    if (![value isKindOfClass:NSString.class] || [value length] != 21) return false;
    return [value rangeOfString:@"^live-[0-9a-f]{16}$" options:NSRegularExpressionSearch].location == 0;
}

NSDictionary* sendToEditor(NSString* identifier, NSDictionary* request, NSString** error) {
    if (!isEditorID(identifier)) {
        *error = @"Use the live ID from File > Copy MCP ID.";
        return nil;
    }
    auto remote = CFMessagePortCreateRemote(nullptr, (__bridge CFStringRef)portName(identifier));
    if (!remote) {
        *error = @"Editor unavailable. Enable File > Allow MCP Control and use Copy MCP ID in the target window.";
        return nil;
    }
    NSMutableDictionary* message = [request mutableCopy];
    message[@"deadline"] = @(NSProcessInfo.processInfo.systemUptime + replyTimeout);
    NSData* data = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
    CFDataRef bytes = nullptr;
    auto status = CFMessagePortSendRequest(remote, 1, (__bridge CFDataRef)data, 2, replyTimeout,
                                            kCFRunLoopDefaultMode, &bytes);
    CFRelease(remote);
    NSData* reply = CFBridgingRelease(bytes);
    NSDictionary* result = reply ? [NSPropertyListSerialization propertyListWithData:reply
        options:NSPropertyListImmutable format:nil error:nil] : nil;
    if (status != kCFMessagePortSuccess || ![result isKindOfClass:NSDictionary.class]) {
        *error = @"No reply from the editor. Close any dialog and inspect the project before retrying.";
        return nil;
    }
    if (result[@"error"]) {
        *error = result[@"error"];
        return nil;
    }
    return result;
}

} // namespace acid::mcp
