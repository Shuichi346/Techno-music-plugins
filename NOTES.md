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

### SoundCraft 0.21.0 session recall

In the SoundCraft macOS GUI, one Acid Circuit instrument track played the 80-bar *Alloy 138* arrangement at 138 BPM without MIDI clips. The [demo](githubreadme/alloy-138.mp3) covers bars 21–40 of the original internal WAV export, with short fades and 192 kbps MP3 encoding. The [editor screenshot](githubreadme/acid-circuit-pattern-g.jpg) shows pattern G after reopening, before DAW playback.

**Observed.** After saving, closing and reopening the session, the internal WAV export matched the original byte for byte. Starting DAW playback reset 12 parameters, including cutoff (34 → 42), resonance (85 → 78) and drive (47 → 32). The patterns, song order and embedded sample survived. The reset occurred in both LOOP and SONG. The track had no automation.

**Evidence for a host-side issue.** The saved plug-in state contained the edits, while SoundCraft's separate `instrument.params` map retained defaults. In a test copy with those 12 entries aligned to the embedded state, the controls held through playback. Comparing each post-playback export with the original WAV gave an RMS difference of −13.24 dBFS for the saved session and −147.58 dBFS for the adjusted copy.

SoundCraft 0.21.0 [skips individual instrument edits when storing editor changes](https://github.com/storytold/soundcraft/blob/v0.21.0/crates/ui-egui/src/app/plugins.rs#L89-L128) and [applies stored parameters before instrument processing](https://github.com/storytold/soundcraft/blob/v0.21.0/crates/mix/src/strip.rs#L339-L348). This could overwrite restored values. Confirm the first parameter changes received by `Plugin::process` in `AcidCircuit/src/Plugin.cpp` and compare another host before assigning the root cause. Further edits and saves on the adjusted copy remain untested.

**Stopped transport.** PREVIEW switched to STOP but produced silence for about five seconds with no playhead movement. In a separate stop test, SYNC, the bar counter and the meter retained their last readings. Host suspension could account for these symptoms. DAW playback worked.

### Improvement priorities

1. Check recall through the first playback in another VST3 host. Make stale transport readings clear when audio processing stops.
2. Capture cutoff, drive and echo movements per section for playback and internal export. Support multi-step undo and direct pitch entry.
3. Add drum solo and pan, independent kick and bass EQ, and stem export. The dense sections of *Alloy 138* made it difficult to isolate the low end.
