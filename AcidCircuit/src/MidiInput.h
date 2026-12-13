#pragma once

#include <CoreMIDI/MIDIServices.h>

#include <array>
#include <atomic>
#include <memory>
#include <vector>

namespace acid {

class Engine;

// Core MIDI writes on its receive thread. Only the audio thread reads the notes.
class MidiQueue {
public:
    void receive(const MIDIEventList* events) noexcept;
    void reset() noexcept { discard = true; }
    void drain(Engine& engine, bool enabled) noexcept;

private:
    struct Note { int channel, pitch, velocity; };
    std::array<Note, 256> notes {};
    std::atomic<unsigned> read {0}, write {0};
    std::atomic<bool> discard {false};
    int heldPitch = -1;
};

class MidiInput {
public:
    MidiInput() = default;
    MidiInput(const MidiInput&) = delete;
    MidiInput& operator=(const MidiInput&) = delete;
    ~MidiInput();

    bool start();
    void drain(Engine& engine, bool enabled) noexcept { queue->drain(engine, enabled); }

private:
    void updateSources();
    MIDIClientRef client = 0;
    MIDIPortRef port = 0;
    std::vector<MIDIEndpointRef> sources;
    std::shared_ptr<MidiQueue> queue = std::make_shared<MidiQueue>();
};

} // namespace acid
