# Changelog

## 2026-12-12

### Added

- Created Acid Circuit, an MIT-licensed VST3 instrument for Apple Silicon on macOS 26 and later. The build used VST3 SDK 3.8.0 build 66 and ad-hoc signing.
- Added a TB-303-inspired bass synth with accents and slides, 16 synthesized TR-808-style drum voices, and a WAV/AIFF sampler with pitch, start, decay and reverse controls.
- Added eight 16-step patterns, a 16-section song arranger and a 112-bar factory song at 138 BPM. The editor supported host sync, local preview, MIDI input and project recall with embedded sample audio.
- Added full-song export to 48 kHz, 24-bit stereo WAV and a Japanese [user guide](AcidCircuit/README.md).
- Added [English](README.md) and [Japanese](README_ja.md) READMEs with a SoundCraft editor screenshot and a 35-second excerpt from *Alloy 138*.
- Documented the [SoundCraft 0.21.0 recall issue](NOTES.md#soundcraft-0210-session-recall), stopped-playback limitations and priorities for further work.

### Changed

- Excluded the repository's `/build/` directory from Git to keep downloaded SDK files, binaries, test output and release archives out of source control.
