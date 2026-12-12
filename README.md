<table>
  <thead>
    <tr>
      <th style="text-align:center"><a href="README_ja.md">日本語</a></th>
      <th style="text-align:center"><a href="README.md">English</a></th>
    </tr>
  </thead>
</table>

# Acid Circuit

Acid Circuit is a VST3 instrument for making acid techno on Apple Silicon Macs. Sequence a TB-303-inspired bass synth, 16 TR-808-style drum voices and a one-shot sample together, arrange the patterns into a song and export a stereo WAV from the plug-in.

**[Listen to Alloy 138 · MP3, 35 seconds, 817 KiB](githubreadme/alloy-138.mp3?raw=true)**

This excerpt covers bars 21–40 of an 80-bar track made with one instance in SoundCraft at 138 BPM. The kick drops out around **0:10**, leaving a metallic sample and its echoes. The four-on-the-floor kick returns with pattern G at **0:21**.

<a href="githubreadme/acid-circuit-pattern-g.jpg"><img src="githubreadme/acid-circuit-pattern-g.jpg" alt="Acid Circuit in SoundCraft showing pattern G, bass slides, drum hits, the Alloy-A sample and the 80-bar arrangement" width="480"></a>

*Pattern G from Alloy 138. Select the image to see the full-size editor.*

## Build and install

Use an Apple Silicon Mac running macOS 26 or later, a VST3 host, Xcode Command Line Tools, CMake 3.28 or later, Ninja and Git. The first configure step downloads the pinned Steinberg VST3 SDK 3.8.0 build 66. Run these commands from the repository root.

```sh
cmake -S AcidCircuit -B build/release -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64
cmake --build build/release --parallel 6
ctest --test-dir build/release --output-on-failure
```

Copy `build/release/AcidCircuit.vst3` to `~/Library/Audio/Plug-Ins/VST3/` and rescan plug-ins in your DAW. The local build uses ad-hoc signing and has no Apple notarization.

## Make a first variation

1. Load **Acid Circuit** on an instrument track. Set the DAW to **138 BPM** and **4/4**. Leave **SONG** selected and play from bar 1. The factory song runs for 112 bars in A minor without a MIDI clip.
2. Select **LOOP** and pattern **A**. Drag a **BASS** note vertically to change its pitch. Turn on **SLIDE** under the first of two adjacent notes and **ACCENT** under the second. Raise **CUTOFF** slowly to hear the filter open.
3. Edit the kick and hats on **DRUMS**. Switch to **PERC** for the other eight voices. Choose **LOAD** to import a WAV or AIFF one-shot, then click the **SAMPLE** row to place it.
4. Use **COPY**, select a pattern you can overwrite and choose **PASTE**. Edit the copy, then click a section in the **SONG** row to set the pattern and bar count. The arranger has 16 sections and eight 16-step patterns.
5. Stop the DAW and check the preview BPM. **EXPORT WAV** renders the entire arrangement at that tempo in 48 kHz, 24-bit stereo. Use the DAW's bounce function for host automation, tempo changes, external MIDI or effects on the track.

## SoundCraft 0.21.0 compatibility

**Keep a WAV of the intended mix before closing the session.** In our test, the plug-in exported an identical WAV immediately after reopening. Starting DAW playback then reset 12 controls, including cutoff, drive and swing. Patterns, song order and the sample survived.

The DAW may be sending stale parameter values back to the instrument. Matching those values to the plug-in state in a test copy prevented the reset. We have not verified this behavior in other hosts. If **PREVIEW** is silent while the DAW is stopped, use the DAW's transport. See the [recall test and source references](NOTES.md#soundcraft-0210-session-recall).

## Improvement priorities

1. **Session recall** — Reproduce the first-playback test in another VST3 host and trace which values the DAW sends. Clear stale sync and meter readings when processing stops.
2. **Arrangement** — Record cutoff, drive and echo changes per section and include them in WAV export. Add multi-step undo and direct note entry.
3. **Mixing** — Add per-voice solo and pan, separate EQ for kick and bass, and stem export.

## License

The [source code](AcidCircuit/LICENSE) is MIT-licensed. Keep both the Acid Circuit and Steinberg SDK license notices in `Contents/Resources` when distributing the bundle.
