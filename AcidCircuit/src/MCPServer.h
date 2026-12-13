#pragma once

#import <Foundation/Foundation.h>

namespace acid::mcp {

// Return a JSON object, or nil with an explanation the agent can act on.
using ToolCall = NSDictionary* (^)(NSDictionary* tool, NSDictionary* arguments, NSString** error);

// Run synchronously in the stdio subprocess until its client closes stdin.
int serve(NSArray<NSDictionary*>* tools, ToolCall call);

} // namespace acid::mcp
