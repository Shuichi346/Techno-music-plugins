#include "Engine.h"
#include "MidiInput.h"

#include <CoreMIDI/MIDIMessages.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>

using namespace acid;

static void require(bool ok, const char* name) {
    if (!ok) {
        std::fprintf(stderr, "Failed: %s\n", name);
        std::exit(1);
    }
}

int main() {
    MidiQueue queue;
    Engine engine;
    engine.prepare(48000);
    auto sample = factorySample();
    Sequence sequence;
    sequence.mode = Live;
    auto params = defaults();
    params[Echo] = 0;
    engine.begin(sequence, *sample, params, {});

    auto send = [&](UInt32 word) {
        MIDIEventList events {};
        auto* packet = MIDIEventListInit(&events, kMIDIProtocol_1_0);
        require(MIDIEventListAdd(&events, sizeof(events), packet, 0, 1, &word), "build MIDI packet");
        queue.receive(&events);
    };
    auto peak = [&] {
        queue.drain(engine, true);
        float level = 0;
        for (int i = 0; i < 1024; ++i)
            level = std::max(level, std::abs(engine.tick()[0]));
        return level;
    };
    auto released = [&] {
        for (int i = 0; i < 8; ++i) peak();
        return peak() == 0;
    };
    const auto on = MIDI1UPNoteOn(0, 0, 45, 120);
    send(on);
    queue.drain(engine, false);
    require(peak() == 0, "ignore notes outside MIDI mode");
    send(on);
    require(peak() > .01f, "bass note");
    send(MIDI1UPNoteOff(0, 0, 45, 96));
    require(released(), "note-off with release velocity");
    send(on);
    peak();
    send(MIDI1UPNoteOn(0, 0, 45, 0));
    require(released(), "zero-velocity note-on");
    send(on);
    peak();
    queue.reset();
    require(released(), "source disconnected");
    send(on);
    peak();
    for (int i = 0; i < 1024; ++i) send(on);
    require(released(), "queue overflow releases held notes");
    params[BassLevel] = 0;
    engine.begin(sequence, *sample, params, {});
    send(MIDI1UPNoteOn(0, 9, 36, 127));
    require(peak() > .1f, "channel ten kick after overflow");
}
