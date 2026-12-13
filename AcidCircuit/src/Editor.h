#pragma once

#import <AppKit/AppKit.h>

#include "Instrument.h"

namespace acid {
inline constexpr int editorWidth = 1120, editorHeight = 754;
}

@interface ACIDCircuitPanel : NSView
@property (copy) BOOL (^retryAudio)(void);
+ (dispatch_group_t)exports;
- (instancetype)initWithInstrument:(acid::Instrument*)owner standalone:(BOOL)isStandalone;
- (void)detach;
- (void)message:(NSString*)message;
- (BOOL)isEditing;
- (void)rememberSequence:(const acid::Sequence&)sequence controls:(const acid::Values&)controls;
@end
