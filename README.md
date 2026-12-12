<table>
  <thead>
    <tr>
      <th style="text-align:center"><a href="README_ja.md">日本語</a></th>
      <th style="text-align:center"><a href="README.md">English</a></th>
    </tr>
  </thead>
</table>

# Acid Circuit

Acid Circuit is an acid techno instrument for Apple Silicon Macs. Use it as a **standalone app** or a **VST3 plug-in** in a DAW. Both share a C++ engine and editor with a TB-303-inspired bass synth, 16 TR-808-style drum voices and a one-shot sampler. Arrange eight 16-step patterns across 16 song sections and export a stereo WAV.

**[Read the user guide](AcidCircuit/docs/USER_GUIDE.md)** for step-by-step instructions, from playing the factory song to building an eight-bar track, saving projects and exporting audio.

**[Listen to Alloy 138 · MP3, 35 seconds, 817 KiB](githubreadme/alloy-138.mp3?raw=true)**

This excerpt covers bars 21–40 of an 80-bar track made with one instance in SoundCraft at 138 BPM. The kick drops out around **0:10**, leaving a metallic sample and its echoes. The four-on-the-floor kick returns with pattern G at **0:21**.

<a href="githubreadme/acid-circuit-pattern-g.jpg"><img src="githubreadme/acid-circuit-pattern-g.jpg" alt="Acid Circuit in SoundCraft showing pattern G, bass slides, drum hits, the Alloy-A sample and the 80-bar arrangement" width="480"></a>

*Pattern G from Alloy 138 in the VST3 editor. Click the image for the full-size view.*

## Build and install

You need an Apple Silicon Mac running **macOS 26 or later**, Xcode Command Line Tools, CMake 3.28 or later, Ninja and Git. The first build downloads Steinberg VST3 SDK 3.8.0 build 66, even when building only the app.

Run this command from the repository root to build and test both formats.

```sh
./script/build.sh
```

| Format | Build and test separately | Where to find it |
| --- | --- | --- |
| Standalone app | `./script/build.sh app` | Open `build/release/AcidCircuit.app` directly. No DAW is required. |
| VST3 plug-in | `./script/build.sh vst3` | Copy `build/release/AcidCircuit.vst3` to `~/Library/Audio/Plug-Ins/VST3/` and rescan plug-ins in your DAW. |

To build, test and launch the app in one step, run `./script/build_and_run.sh`. The build applies and verifies ad-hoc signatures. It does not install either bundle or submit it for Apple notarization.

## Project recall

- **Standalone app** — In the [Alloy 138 recall test](NOTES.md#standalone-project-recall), all 24 parameters kept their saved values after reopening and starting playback in both SONG and LOOP. WAV exports matched the original byte for byte.
- **VST3 in SoundCraft 0.21.0** — [Starting DAW playback reset 12 controls](NOTES.md#soundcraft-0210-session-recall) after reopening. The issue remains unresolved. Keep a WAV of the intended mix before closing the session. We have not confirmed this behavior in other DAWs.

See the [changelog](CHANGELOG.md) and [improvement priorities](NOTES.md#improvement-priorities) for project updates.

## License

The [source code](AcidCircuit/LICENSE) is MIT-licensed. Keep both the Acid Circuit and Steinberg SDK license notices in `Contents/Resources` when distributing either bundle.
