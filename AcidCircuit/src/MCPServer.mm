#import "MCPServer.h"

#include <cmath>
#include <cstdio>
#include <string>

namespace acid::mcp {
namespace {

NSDictionary* failure(id requestID, int code, NSString* message, NSDictionary* data = nil) {
    NSMutableDictionary* error = [@{@"code": @(code), @"message": message} mutableCopy];
    if (data) error[@"data"] = data;
    return @{@"jsonrpc": @"2.0", @"id": requestID ?: NSNull.null, @"error": error};
}

NSData* encode(NSDictionary* object) {
    return [NSJSONSerialization dataWithJSONObject:object
        options:NSJSONWritingSortedKeys | NSJSONWritingWithoutEscapingSlashes error:nil];
}

bool validID(id value) {
    if ([value isKindOfClass:NSString.class]) return true;
    if (![value isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) return false;
    double number = [value doubleValue];
    return std::isfinite(number) && std::trunc(number) == number;
}

bool validClient(NSDictionary* info) {
    return [info isKindOfClass:NSDictionary.class] &&
           [info[@"name"] isKindOfClass:NSString.class] && [info[@"version"] isKindOfClass:NSString.class];
}

struct Server {
    NSArray<NSDictionary*>* tools;
    ToolCall call;
    NSDictionary* info = @{@"name": @"acid-circuit", @"version": @ACID_VERSION};
    NSString* version = @"2026-07-28";

    NSDictionary* complete(id requestID, NSDictionary* content) const {
        NSMutableDictionary* result = [content mutableCopy];
        result[@"resultType"] = @"complete";
        result[@"_meta"] = @{@"io.modelcontextprotocol/serverInfo": info};
        return @{@"jsonrpc": @"2.0", @"id": requestID, @"result": result};
    }

    NSDictionary* callTool(id requestID, NSDictionary* params) const {
        NSString* name = params[@"name"];
        NSDictionary* arguments = params[@"arguments"] ?: @{};
        if (![name isKindOfClass:NSString.class] || ![arguments isKindOfClass:NSDictionary.class])
            return failure(requestID, -32602, @"Expected a tool name and optional arguments object");
        NSDictionary* tool = nil;
        for (NSDictionary* candidate in tools) {
            if ([name isEqual:candidate[@"name"]]) {
                tool = candidate;
                break;
            }
        }
        if (!tool)
            return failure(requestID, -32602, @"Unknown tool. Use tools/list to see available tools.");

        NSString* message = nil;
        NSDictionary* output = call(tool, arguments, &message);
        NSMutableDictionary* result = [NSMutableDictionary dictionary];
        if (output) {
            if (![NSJSONSerialization isValidJSONObject:output])
                return failure(requestID, -32603, @"Invalid tool output");
            result[@"structuredContent"] = output;
            message = [[NSString alloc] initWithData:encode(output) encoding:NSUTF8StringEncoding];
        }
        result[@"content"] = @[@{@"type": @"text", @"text": message ?: @"Tool failed"}];
        result[@"isError"] = @(!output);
        return complete(requestID, result);
    }

    NSDictionary* respond(NSData* line) const {
        NSDictionary* request = [NSJSONSerialization JSONObjectWithData:line
            options:NSJSONReadingFragmentsAllowed error:nil];
        if (!request)
            return failure(nil, -32700, @"Parse error");
        if (![request isKindOfClass:NSDictionary.class])
            return failure(nil, -32600, @"Invalid request");
        id requestID = request[@"id"];
        if (requestID && !validID(requestID))
            return failure(nil, -32600, @"Expected a string or integer request ID");
        NSString* method = request[@"method"];
        if (![request[@"jsonrpc"] isEqual:@"2.0"] || ![method isKindOfClass:NSString.class])
            return failure(requestID, -32600, @"Invalid request");
        // Notifications have no response and never execute tools. By the time
        // the next line is read, any previous synchronous call has completed.
        if (!requestID) return nil;
        if ([method isEqual:@"initialize"])
            return failure(requestID, -32601, [NSString stringWithFormat:
                @"Acid Circuit requires MCP %@. Use server/discover instead of initialize.", version]);
        NSDictionary* params = request[@"params"] ?: @{};
        if (![params isKindOfClass:NSDictionary.class])
            return failure(requestID, -32602, @"Expected a params object");
        NSDictionary* meta = params[@"_meta"] ?: @{};
        if (![meta isKindOfClass:NSDictionary.class])
            return failure(requestID, -32602, @"Expected a _meta object");

        NSString* requested = meta[@"io.modelcontextprotocol/protocolVersion"];
        NSDictionary* client = meta[@"io.modelcontextprotocol/clientInfo"];
        NSDictionary* features = meta[@"io.modelcontextprotocol/clientCapabilities"];
        if (![requested isKindOfClass:NSString.class] || ![features isKindOfClass:NSDictionary.class] ||
            (client && !validClient(client)))
            return failure(requestID, -32602, @"Supply protocolVersion and clientCapabilities in "
                @"params._meta using the io.modelcontextprotocol/ prefix");
        if (![requested isEqual:version])
            return failure(requestID, -32022, @"Unsupported protocol version",
                @{@"requested": requested, @"supported": @[version]});

        if ([method isEqual:@"server/discover"])
            return complete(requestID, @{
                @"capabilities": @{@"tools": @{}}, @"supportedVersions": @[version],
                @"ttlMs": @0, @"cacheScope": @"public",
                @"instructions": @"Compose original techno with compose_project. Use file names in "
                    @"list_music’s directory, include an arrangement, then export_wav. To revise a file "
                    @"supply source and a new name. Only use live IDs supplied by the user. Inspect first "
                    @"and send its revision with live edits."
            });
        if ([method isEqual:@"ping"])
            return complete(requestID, @{});
        if ([method isEqual:@"tools/list"]) {
            if (params[@"cursor"])
                return failure(requestID, -32602, @"No more tools. Omit cursor for the complete list.");
            return complete(requestID, @{@"tools": tools, @"ttlMs": @0, @"cacheScope": @"public"});
        }
        if ([method isEqual:@"tools/call"])
            return callTool(requestID, params);
        return failure(requestID, -32601, @"Method not found");
    }
};

} // namespace

int serve(NSArray<NSDictionary*>* tools, ToolCall call) {
    Server server {tools, call};
    constexpr size_t maxBytes = 1024 * 1024;
    std::string line;
    for (;;) {
        // Run only one tool at a time. The client cannot queue unbounded
        // work, and oversized frames are drained up to the next newline.
        line.clear();
        int c;
        while ((c = std::getchar()) != EOF && c != '\n')
            if (line.size() <= maxBytes) line.push_back(static_cast<char>(c));
        if (c == EOF && line.empty()) return std::ferror(stdin) ? 1 : 0;

        @autoreleasepool {
            NSDictionary* response = line.size() > maxBytes
                ? failure(nil, -32700, @"Request exceeds 1 MiB")
                : server.respond([NSData dataWithBytes:line.data() length:line.size()]);
            if (!response) continue;
            NSData* data = encode(response);
            if (!data || std::fwrite(data.bytes, 1, data.length, stdout) != data.length ||
                std::putchar('\n') == EOF || std::fflush(stdout) != 0)
                return 1;
        }
    }
}

} // namespace acid::mcp
