#include "MidiInput.h"
#include "Engine.h"

#include <CoreMIDI/MIDIMessages.h>

#include <algorithm>

namespace acid {

void MidiQueue::receive(const MIDIEventList* events) noexcept {
    MIDIEventListForEachEvent(events, [](void* context, MIDITimeStamp, MIDIUniversalMessage message) {
        if (message.type != kMIDIMessageTypeChannelVoice1) return;
        auto& queue = *static_cast<MidiQueue*>(context);
        const auto& voice = message.channelVoice1;
        if (voice.status == kMIDICVStatusControlChange) {
            // All Sound Off and All Notes Off.
            if (voice.controlChange.index == 120 || voice.controlChange.index == 123)
                queue.reset();
            return;
        }
        if (voice.status != kMIDICVStatusNoteOn && voice.status != kMIDICVStatusNoteOff) return;
        const unsigned index = queue.write.load(std::memory_order_relaxed);
        const unsigned next = (index + 1) % queue.notes.size();
        if (next == queue.read.load(std::memory_order_acquire)) {
            // A dropped note-off could otherwise leave the bass playing indefinitely.
            queue.reset();
            return;
        }
        queue.notes[index] = {voice.channel, voice.note.number,
                              voice.status == kMIDICVStatusNoteOn ? voice.note.velocity : 0};
        queue.write.store(next, std::memory_order_release);
    }, this);
}

void MidiQueue::drain(Engine& engine, bool enabled) noexcept {
    const bool flush = discard.exchange(false) || !enabled;
    const unsigned end = write.load(std::memory_order_acquire);
    if (flush) {
        if (heldPitch >= 0) engine.note(0, heldPitch, 0);
        heldPitch = -1;
    } else {
        for (unsigned i = read.load(std::memory_order_relaxed); i != end; i = (i + 1) % notes.size()) {
            const auto& note = notes[i];
            engine.note(note.channel, note.pitch, note.velocity / 127.f);
            if (note.channel != 9 && (note.velocity || note.pitch == heldPitch))
                heldPitch = note.velocity ? note.pitch : -1;
        }
    }
    read.store(end, std::memory_order_release);
}

MidiInput::~MidiInput() {
    if (client) MIDIClientDispose(client);
}

bool MidiInput::start() {
    // The C notification callback runs on the run loop that creates the client.
    auto notify = [](const MIDINotification* change, void* context) {
        if (change->messageID == kMIDIMsgSetupChanged)
            static_cast<MidiInput*>(context)->updateSources();
    };
    if (!client && MIDIClientCreate(CFSTR("Acid Circuit"), notify, this, &client) != noErr)
        return false;
    if (port) return true;
    // A receive callback in flight at shutdown retains only its queue.
    const auto pending = queue;
    if (MIDIInputPortCreateWithProtocol(client, CFSTR("Notes"), kMIDIProtocol_1_0, &port,
            ^(const MIDIEventList* events, void*) { pending->receive(events); }) != noErr)
        return false;
    updateSources();
    return true;
}

void MidiInput::updateSources() {
    if (!port) return;
    std::vector<MIDIEndpointRef> connected;
    const auto count = MIDIGetNumberOfSources();
    for (ItemCount i = 0; i < count; ++i) {
        const auto source = MIDIGetSource(i);
        if (!source) continue;
        SInt32 offline = 0;
        MIDIObjectGetIntegerProperty(source, kMIDIPropertyOffline, &offline);
        if (offline) continue;
        if (std::erase(sources, source) || MIDIPortConnectSource(port, source, nullptr) == noErr)
            connected.push_back(source);
    }
    for (auto source : sources)
        MIDIPortDisconnectSource(port, source);
    if (!sources.empty()) queue->reset();
    sources = std::move(connected);
}

} // namespace acid
