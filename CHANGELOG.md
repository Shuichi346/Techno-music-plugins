# Changelog

## 2026-12-12

### Added

- Added an MCP 2026-07-28 stdio server to the standalone app and registered `acid_circuit` in the [project’s Codex configuration](.codex/config.toml). Agents gained tools to compose and arrange tracks, embed samples, save new projects and export WAVs without overwriting files.
- Added **File → Allow MCP Control** and **Copy MCP ID** for temporary editing and playback access to a single window. Extended **UNDO** to restore notes and sound controls together after a live MCP edit.
- Added a standalone macOS app sharing the C++ engine and editor with the VST3. It plays through the default audio output, accepts Core MIDI notes and saves projects with embedded samples in `.acidcircuit` files.
- Added `script/build.sh` to build, ad-hoc sign and test either format or both, and `script/build_and_run.sh` to launch the app.
- Created Acid Circuit, an MIT-licensed VST3 instrument for Apple Silicon on macOS 26 and later. The build used VST3 SDK 3.8.0 build 66 and ad-hoc signing.
- Added a TB-303-inspired bass synth with accents and slides, 16 synthesized TR-808-style drum voices, and a WAV/AIFF sampler with pitch, start, decay and reverse controls.
- Added eight 16-step patterns, a 16-section song arranger and a 112-bar factory song at 138 BPM. The editor supported host sync, local preview, MIDI input and project recall with embedded sample audio.
- Added full-song export to 48 kHz, 24-bit stereo WAV and a Japanese [user guide](AcidCircuit/README.md).
- Added [English](README.md) and [Japanese](README_ja.md) READMEs with a SoundCraft editor screenshot and a 35-second excerpt from *Alloy 138*.
- Documented the [SoundCraft 0.21.0 recall issue](NOTES.md#soundcraft-0210-session-recall), stopped-playback limitations and priorities for further work.

### Changed

- Excluded the repository's `/build/` directory from Git to keep downloaded SDK files, binaries, test output and release archives out of source control.
- Shared project storage and playback between the app and plug-in while preserving the VST3 class ID, all 24 parameter IDs and the existing state format.
- Made the standalone app wait for pending WAV exports before quitting.
- Moved operating instructions into [English](AcidCircuit/docs/USER_GUIDE.md) and [Japanese](AcidCircuit/docs/USER_GUIDE_ja.md) guides covering both formats, with an eight-bar example and steps for checking project recall.
