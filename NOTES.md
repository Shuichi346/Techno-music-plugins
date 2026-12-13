# Notes

## 2026-12-12

### Acid Circuit playback and export

The standalone app uses the editor BPM and the default macOS output. In VST3 mode the DAW supplies tempo and musical position during playback. Song mode starts at the project origin and plays the arrangement once. Loop mode repeats the selected pattern. MIDI mode disables the sequencer. Some hosts suspend processing when stopped, which can prevent local preview.

`AcidCircuit/src/Export.cpp` renders the entire arrangement with the current settings and preview BPM, even when the editor is in Loop or MIDI mode. It adds three seconds for the tail. Use the DAW's bounce function to capture host tempo changes, automation, external MIDI or downstream effects.

### Project recall and audio processing

The app’s `.acidcircuit` files and VST3 state share the same stream. `AcidCircuit/src/Instrument.cpp` stores normalized parameters in ID order, the fixed-size sequence and both sample channels. Embedding the audio keeps sessions playable after the original file moves. The loader validates the complete stream before replacing the project. `Snapshots` in `Instrument.h` passes edits to the audio thread and leaves sample destruction to the UI thread.

### Standalone MCP

The standalone executable handles `--mcp` before starting the GUI. [MCPServer.mm](AcidCircuit/src/MCPServer.mm) uses MCP 2026-07-28 only. Codex recognized the tools once both `server/discover` and `tools/list` returned the required [cache fields](https://modelcontextprotocol.io/specification/2026-07-28/server/utilities/caching) (`ttlMs` and `cacheScope`). The desktop client (0.177.1) created a 16-bar project and the CLI (0.177.3) reopened it and exported a WAV.

Project operations identify their target by filename or window ID. [MCPLink.mm](AcidCircuit/src/MCPLink.mm) gives each shared document a temporary local ID that also grants access to the embedded sample. [Document.mm](AcidCircuit/src/Document.mm) checks the revision to protect intervening edits. A deadline prevents queued commands from changing the song or starting playback after a timeout. The server renders from a copy so the editor stays responsive.

### Verification and limits

The initial arm64 app and plug-in build passed seven CTest checks, including 47 Steinberg Validator tests. `AcidCircuit/tests/Standalone.mm` exercised playback and compared WAV exports before saving, after restoring a project and after starting playback. `AcidCircuit/tests/MidiInput.mm` exercised Core MIDI note handling and recovery from queue overflow. `AcidCircuit/tests/Host.mm` exercised the signed bundle, editor, transport, MIDI timing and state restoration, including rejection of truncated sample data. `AcidCircuit/tests/Tests.cpp` covered sequencing, individual voices, mutes and WAV round trips. The factory render lasted 197.78 seconds.

All nine checks passed after adding MCP. `mcp` ([MCP.py](AcidCircuit/tests/MCP.py)) covers discovery, validation, file protection and rendering across server restarts. `mcp_editor` ([Standalone.mm](AcidCircuit/tests/Standalone.mm)) checks stale edits, undo, disconnection and matching controls and WAVs in SONG and LOOP. The sandbox blocked local port registration during one run. The same test passed in a regular macOS session.

The app and plug-in in `build/release` passed signature verification. Commercial DAW compatibility and sound matching against physical hardware remain unverified. The ad-hoc build has no Developer ID signature or Apple notarization.

### Standalone project recall

A separate check used the instrument state extracted from the original *Alloy 138* SoundCraft session. The standalone document code saved and reopened a separate `.acidcircuit` file for each mode. In both SONG and LOOP, all 24 parameters retained their full-precision values through 10.24 seconds of playback. Full-song WAV exports before saving, after reopening, after the first audio block and at 10.24 seconds each matched the original WAV byte for byte.

These seven controls illustrate the difference from the earlier SoundCraft test. Values are rounded as displayed in the editor.

| Control | Saved | Standalone after PLAY | SoundCraft 0.21.0 after host playback started |
| --- | ---: | ---: | ---: |
| CUTOFF | 34 | 34 | 42 |
| RESO | 85 | 85 | 78 |
| ENV MOD | 76 | 76 | 66 |
| DRIVE | 47 | 47 | 32 |
| SWING | 20 | 20 | 14 |
| ECHO | 43 | 43 | 36 |
| MASTER | 74 | 74 | 79 |

`Standalone::render` in `AcidCircuit/src/Document.h` starts each block with the instrument's current values. Only the VST3 path processes parameter changes from a DAW. The [SoundCraft recall issue](#soundcraft-0210-session-recall) remains unresolved.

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
