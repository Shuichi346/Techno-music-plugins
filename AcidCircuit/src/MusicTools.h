#pragma once

#import <Foundation/Foundation.h>

namespace acid {
class Instrument;

namespace mcp {

NSDictionary* editSchema();
NSString* validateArguments(NSDictionary* arguments, NSDictionary* schema);
NSDictionary* describeMusic(const Instrument& instrument);

// Call on the instrument's editing thread. Invalid edits return an error
// without changing playback, parameters or sequence data.
NSString* applyEdit(Instrument& instrument, NSDictionary* edit);

} // namespace mcp
} // namespace acid
