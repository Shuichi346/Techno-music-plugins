# Notes

## 2026-12-12

### Acid Circuit playback and export

The DAW supplies tempo and musical position during playback. Song mode starts at the project origin and plays the arrangement once. Loop mode repeats the selected pattern. MIDI mode disables the sequencer. Some hosts suspend processing when stopped, which can prevent local preview.

`AcidCircuit/src/Export.cpp` renders the entire arrangement with the current settings and preview BPM, even when the editor is in Loop or MIDI mode. It adds three seconds for the tail. Use the DAW's bounce function to capture host tempo changes, automation, external MIDI or downstream effects.

### Project recall and audio processing

`AcidCircuit/src/Plugin.cpp` stores normalized parameters in ID order, the fixed-size sequence and both sample channels. Embedding the audio keeps sessions playable after the original file moves. The loader validates the complete stream before replacing the project. `Snapshots` in `Plugin.h` passes edits to the audio thread and leaves sample destruction to the UI thread.

### Verification and limits

The clean arm64 build passed all four CTest checks, including 47 Steinberg Validator tests. `AcidCircuit/tests/Host.mm` exercised the signed bundle, editor, transport, MIDI timing and state restoration, including rejection of truncated sample data. `AcidCircuit/tests/Tests.cpp` covered sequencing, individual voices, mutes and WAV round trips. The factory render lasted 197.78 seconds.

The installed and unpacked bundles passed signature verification. Commercial DAW compatibility and sound matching against physical hardware remain unverified. The ad-hoc build has no Developer ID signature or Apple notarization.
