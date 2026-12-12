# AGENTS.md

These instructions apply to Acid Circuit in `AcidCircuit/`. Run the following commands from the repository root.

## Build and verify

Run `./script/build.sh` to build, ad-hoc sign and test both formats. Use `./script/build.sh app` or `./script/build.sh vst3` for a single format. The equivalent full build commands are below.

```sh
cmake -S AcidCircuit -B build/release -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64
cmake --build build/release --parallel 6
ctest --test-dir build/release --output-on-failure
```

- Keep generated files and fetched SDK sources under the ignored `/build/` directory. The full build produces `build/release/AcidCircuit.app` and `build/release/AcidCircuit.vst3` without installing either.
- Preserve both MIT license notices in each bundle's `Contents/Resources`. Apply the final ad-hoc signature after copying all resources and, for VST3, generating `moduleinfo.json`.

## Compatibility

- Preserve the VST3 class ID in `AcidCircuit/src/Plugin.cpp` and existing parameter IDs in `AcidCircuit/src/Sequence.h`. Standalone `.acidcircuit` files and VST3 state share the stream in `AcidCircuit/src/Instrument.cpp`. When changing its layout, version the stream and test restoration of existing projects in `AcidCircuit/tests/Standalone.mm` and `AcidCircuit/tests/Host.mm`.
- For [standalone recall](NOTES.md#standalone-project-recall), compare edited controls and internal WAV exports before saving, after reopening and after starting playback in both SONG and LOOP.
- When checking DAW session recall after parameter or state changes, compare edited controls and internal WAV exports before closing, after reopening and after starting host playback. See the [SoundCraft recall case](NOTES.md#soundcraft-0210-session-recall).
- Keep sample decoding, allocation and destruction off the audio thread. Use the existing `Snapshots` handoff for project edits.

## Standalone MCP

- Keep `--mcp` independent of AppKit startup and audio devices. Reserve stdout for newline-delimited JSON-RPC. Preserve the MCP 2026-07-28 discovery and cache fields covered by [the stdio test](AcidCircuit/tests/MCP.py).
- Keep file operations within the configured music directory and create new files without overwriting existing ones. Validate the complete edit before changing the instrument.
- Apply live edits on the main thread only to the document that granted access. Require its current revision. Keep the ID valid across server restarts and invalidate it when the user disables sharing or closes the window. See [live editing and verification](NOTES.md#standalone-mcp).
