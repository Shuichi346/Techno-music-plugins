# AGENTS.md

These instructions apply to Acid Circuit in `AcidCircuit/`. Run the following commands from the repository root.

## Build and verify

```sh
cmake -S AcidCircuit -B build/release -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64
cmake --build build/release --parallel 6
ctest --test-dir build/release --output-on-failure
```

- Keep generated files and fetched SDK sources under the ignored `/build/` directory. The build produces `build/release/AcidCircuit.vst3` without installing it.
- Preserve both MIT license notices in `Contents/Resources`. Apply the final ad-hoc signature after generating `moduleinfo.json` and copying all resources.

## Compatibility

- Preserve the VST3 class ID in `AcidCircuit/src/Plugin.cpp` and existing parameter IDs in `AcidCircuit/src/Sequence.h`. When changing the serialized layout, version the stream and test restoration of existing sessions in `AcidCircuit/tests/Host.mm`.
- When checking DAW session recall after parameter or state changes, compare edited controls and internal WAV exports before closing, after reopening and after starting host playback. See the [SoundCraft recall case](NOTES.md#soundcraft-0210-session-recall).
- Keep sample decoding, allocation and destruction off the audio thread. Use the existing `Snapshots` handoff for project edits.
