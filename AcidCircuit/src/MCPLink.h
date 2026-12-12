#pragma once

#import <Foundation/Foundation.h>

// One local port per explicitly shared document. Only the UI process
// owns the instrument. The stdio process owns file access and rendering.
@interface ACIDMCPLink : NSObject
@property (readonly) NSString* identifier;
- (instancetype)initWithHandler:(NSDictionary* (^)(NSDictionary*))handler;
- (void)invalidate;
@end

namespace acid::mcp {
bool isEditorID(id value);
NSDictionary* sendToEditor(NSString* identifier, NSDictionary* request, NSString** error);
} // namespace acid::mcp
