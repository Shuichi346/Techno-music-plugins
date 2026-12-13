#pragma once

#import <AppKit/AppKit.h>

#include "AudioOutput.h"
#include "Instrument.h"
#include "MidiInput.h"

namespace acid {

NSData* projectData(const Instrument& instrument);
bool readProject(Instrument& instrument, NSData* data);

struct Standalone {
    Instrument instrument {AudioOutput::sampleRate};

    void render(MidiInput& midi, float* left, float* right, int frames) {
        const auto& sequence = instrument.beginBlock();
        midi.drain(instrument.engine, sequence.mode == Live);
        instrument.render(left, right, frames, [](int) {});
    }
};

} // namespace acid

@interface ACIDDocument : NSDocument <NSWindowDelegate>
- (acid::Standalone&)session;
- (IBAction)toggleMCP:(id)sender;
- (IBAction)copyMCPID:(id)sender;
@property (readonly) NSString* mcpIdentifier;
@end
