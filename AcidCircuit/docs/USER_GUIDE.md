[日本語](USER_GUIDE_ja.md) · [English](USER_GUIDE.md) | [Back to README](../../README.md)

# Acid Circuit user guide

Start by playing the factory song in the standalone app or the VST® 3 plug-in. Then make an eight-bar track using the same sequencer and sound controls in either format. If you still need to set up Acid Circuit, see [Build and install](../../README.md#build-and-install).

- [Play the factory song](#play-the-factory-song) · [Compose with AI](#compose-with-ai) · [Make an eight-bar track](#make-an-eight-bar-track)
- [Patterns and song order](#patterns-and-song-order) · [Enter steps](#enter-steps) · [Shape the sound and mix](#shape-the-sound-and-mix)
- [Use a sample](#use-a-sample) · [Play via MIDI](#play-via-midi)
- [Save and reopen a project](#save-and-reopen-a-project) · [Export a WAV](#export-a-wav) · [Troubleshooting](#troubleshooting)

## Play the factory song

The factory song runs for 112 bars in A minor at 138 BPM in 4/4 time. Turn down your listening volume before you start. The editor initially shows pattern C. Playing SONG from the beginning starts with A.

### Standalone app

1. Open `build/release/AcidCircuit.app` in Finder. Audio plays in stereo through your Mac’s default output.
2. Select **SONG** at the top and click **PLAY** or press Space. The **BAR** display shows the current bar and step.
3. Click **STOP** or press Space again. The next playback starts from the beginning.
4. Drag the **BPM** number up or down to change the playback and WAV export tempo from 90 to 190 BPM. Double-click to return to 138.

### VST3 plug-in

1. Insert **Acid Circuit** on an instrument track in your DAW and open its editor. The built-in sequencer works without a MIDI clip.
2. Set your DAW to 138 BPM and 4/4 time. Select **SONG** in Acid Circuit and start playback at the beginning of the DAW project.
3. When you see **HOST** and **SYNC**, Acid Circuit follows the DAW’s tempo and position. Use the DAW to play, stop and return to the start.
4. With the DAW stopped, click **PREVIEW** to listen from the beginning and **STOP** to finish. Some DAWs suspend plug-in processing while stopped. In that case, use DAW playback.

<a href="../../githubreadme/acid-circuit-pattern-g.jpg"><img src="../../githubreadme/acid-circuit-pattern-g.jpg" width="480" alt="Acid Circuit VST3 editor with transport and sound controls at the top, pattern G in the step grid, the sampler waveform and the song order below"></a>

*Click to enlarge. The editor shows pattern G from the 80-bar demo track Alloy 138. The factory song has a different arrangement.*

## Compose with AI

Build the standalone app, open the repository root as a trusted project in Codex and start a new chat. The [project configuration](../../.codex/config.toml) registers `acid_circuit`. Use `/mcp` in Codex to check the connection.

### Make a new track

You can start with the app closed. Try this prompt.

> Use Acid Circuit to make 16 bars of acid techno in A minor at 136 BPM. Add slides to a short bass riff, drop the kick for bars 9–12 and bring back four-on-the-floor kicks for the last four bars. Save the project and WAV as Night Loop and open it in the editor.

The first save creates **`~/Music/Acid Circuit/`**. Press **⇧⌘G** in Finder to open that path. The agent can use a project in this folder as a starting point or embed a WAV or AIFF sample from the same folder. It leaves existing files intact. Try asking it to save a new mix based on Night Loop with sparser hats as Night Loop 2.

### Edit an open window

1. In the target window, turn on **File → Allow MCP Control**. The title shows **MCP enabled**.
2. Choose **File → Copy MCP ID**. Paste the ID into a trusted local agent with a request such as “Change just the bass in B. Slide between the last two notes and play B in LOOP.” Check your listening volume first.
3. Check the changes in the editor. Click **UNDO** immediately to restore the previous notes and sound controls. If you changed the song while the agent was working, ask it to inspect the project again before retrying.
4. Use **⌘S** to save the document. You can also ask the agent to save a separate copy or export a WAV. Turn off **Allow MCP Control** when finished.

Local programs with the ID can read, edit, play, stop, copy and export that document, including its sample. Each window starts with sharing off. Closing the window or turning sharing off invalidates the ID. To play, bring the target document to the front in Acid Circuit and select SONG or LOOP. Use **LOAD…** in the editor to replace a live sample.

### Connect another agent

Use an [MCP 2026-07-28 stdio](https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/stdio) client. Set its command to the absolute path of `AcidCircuit.app/Contents/MacOS/AcidCircuit` and pass `--mcp` as the first argument. An optional second argument sets the music directory by absolute path. Legacy clients that require `initialize` are unsupported. MCP is available only in the standalone app.

## Make an eight-bar track

Repeat pattern A for four bars. In the second four bars, add an octave slide to the bass and a sample hit at the end of each bar.

**This exercise replaces pattern B and the song order.** Press **⌘N** in the app or insert a fresh instance of Acid Circuit in a practice DAW project. All eight factory patterns already contain music.

### Copy the first bar and make a variation

1. Stop playback. Drag **BPM** down to **120** in Acid Circuit. If you are using VST3, set your DAW to 120 BPM as well.
2. Click **LOOP** → **A** → **COPY** → **B** → **PASTE**. B now contains a copy of A.
3. Click **PLAY** or **PREVIEW** to loop B. Click the empty cell at step **02** in the **BASS** row to add **A1**. Step **03** already contains **A2**.
4. Turn on **SLIDE** at **02** and **ACCENT** at **03**. Listen for the octave slide up from 02 to 03 and the emphasis on the higher note.
5. Click **16** in the **SAMPLE** row to add the built-in Orbit Am sound at the end of the bar. Stop playback when you can hear the change.

### Arrange the two patterns and listen

1. Switch to **SONG**. Click the leftmost slot at the bottom and select **Pattern A**. Click the same slot again and choose **4 bars**.
2. Set the second slot to **Pattern B** and **4 bars**. Choose **Skip** for each of slots 3 through 16.
3. Check for **8 BARS** at the lower left and **A ×4** and **B ×4** in the first two slots.
4. Play from the beginning. At **BAR 005**, the song switches to B. You should hear the slide and sample only in the second half.
5. [Save the project](#save-and-reopen-a-project). Click **EXPORT WAV**, check that the dialog shows **120 BPM** and click **Export**. The eight bars take 16 seconds. The stereo WAV lasts about 19 seconds including the tail.

## Patterns and song order

One pattern is one bar of 4/4. Each column from **01 to 16** represents a sixteenth note. The four beats start on **01, 05, 09 and 13**. Move the pointer over the editor to see tips at the bottom.

| Mode | What plays |
| --- | --- |
| LOOP | The displayed pattern repeats. Click A–H to switch patterns. |
| SONG | The 16 slots at the bottom play once from left to right. Each slot specifies a pattern and a bar count. |
| MIDI | The sequencer stops so you can play incoming MIDI notes. |

**Choose what to edit.** The green button marks the pattern you are editing. The underline marks the pattern you hear. In SONG, turn on **FOLLOW** to display the playing pattern. Clicking A–H turns off FOLLOW so you can edit another pattern as the song plays. Turn FOLLOW back on or click **SONG** again to resume following.

**Change the arrangement.** Click a slot at the bottom to change its pattern or length. Selecting A–H above the grid leaves the song order intact. Choose 1, 2, 4, 8 or 16 bars per slot, up to 256 bars in total. **Skip** bypasses a slot without adding silence. Choosing a pattern for a skipped slot reactivates it for one bar.

**Every slot using a pattern shares its edits.** To change just one section, select the source pattern and click **COPY**. Select a different pattern you can overwrite and click **PASTE**. Assign the copy to the desired slot, then edit the copy.

| Button | Scope and limits |
| --- | --- |
| NEW BASS | Generates a new A minor bass line with rests, accents and slides in the displayed pattern. Drum and sample steps stay in place. |
| COPY / PASTE | Copies one pattern within this editor and replaces the entire destination pattern, including bass, DRUMS, PERC and SAMPLE steps. |
| CLEAR | Erases all steps in the displayed pattern. The loaded audio, sound settings and song order remain available. |
| UNDO | Reverses one sequence edit, including step changes, generation, paste, clear, mutes, individual drum levels and song slots. Knobs, BPM, waveform selection, REVERSE and sample replacement are outside its scope. |

## Enter steps

### Bass

- Click an empty **BASS** cell to add A1. Click an existing note to turn it into a rest. The ACCENT and SLIDE marks remain until you clear them in their rows.
- Drag a **BASS** cell vertically to change pitch in semitones from C1 to C5. When playback is stopped, you can hear the pitches as you drag.
- Mark notes in **ACCENT** for extra emphasis. You can also Shift-click, Control-click or right-click a BASS cell to toggle its accent. On an empty cell this also adds A1.
- Turn on **SLIDE** under the starting note. Place another note on the very next step to glide into it. A rest breaks the slide.
- Drag horizontally within ACCENT or SLIDE to turn a run of steps on or off.

### Drums and sample

1. Switch between **DRUMS** and **PERC** to see eight voices at a time. All 16 voices play together. The **SAMPLE** row is available on both pages.
2. Click an empty cell to add a hit. Click again to erase it. Drag along a row to apply the state of the first cell to the following cells.
3. Shift-click, Control-click or right-click for an accented hit, marked with a horizontal dash. Repeat the same gesture to return it to normal strength.
4. For a four-on-the-floor beat, turn on **KICK** at 01, 05, 09 and 13. Add **OPEN HH** on the offbeats at 03, 07, 11 and 15. A **CLOSED HH** hit cuts off the open hat.

Click a voice name to audition it. The **M** button mutes that voice across all patterns. Drag a drum name vertically to change its individual level from 0 to 100. The default is 80.

## Shape the sound and mix

Drag a knob up to increase its value or down to decrease it. Hold Shift while dragging for fine adjustments. Double-click to restore the default. These gestures also work on BPM. Sound and mix settings apply to all patterns.

### BASS SYNTH

Loop a bar and turn **MOTION** down to 0. Slowly move **CUTOFF** up and down. When you like the brightness, raise **RESO** to bring out the filter peak. Try **ENV MOD** and **DECAY** to change how each note evolves after the attack.

| Control | Default | Effect |
| --- | ---: | --- |
| SAW / SQR | SAW | Select a sawtooth or square wave. |
| CUTOFF | 42 | Open or close the filter to change the brightness. |
| RESO | 78 | Emphasize frequencies near the cutoff. |
| ENV MOD | 66 | Set how far the envelope moves the filter on each note. |
| DECAY | 43 | Adjust how long the filter takes to close on unaccented notes. |
| ACCENT | 72 | Increase the volume and filter emphasis on marked notes. |
| DRIVE | 32 | Add distortion. |
| LEVEL | 72 | Set the bass volume. |

### DRUM MACHINE

| Control | Default | Effect |
| --- | ---: | --- |
| TUNE | 45 | Change the pitch of the kick. |
| DECAY | 50 | Adjust the length of the kick. |
| SNAP | 56 | Adjust the noise component of the snare. |
| HATS | 45 | Set the decay of the hi-hats and cymbal. |
| LEVEL | 80 | Set the volume of all 16 drum voices together. |

The [TB-303 controls](https://cdn.roland.com/assets/media/pdf/TB-303_OM.pdf#page=34) and [16 TR-808 voices](https://support.roland.com/hc/en-us/articles/201963539-TR-808-Technical-Specifications) inspired the original synth models. The bass oscillator, diode ladder filter and drive run at twice the sample rate. The drums use oscillators, noise and filters. The models use no hardware recordings or manufacturer presets.

### MIX / FX

| Control | Default | Effect |
| --- | ---: | --- |
| SWING | 14 | Delay even-numbered steps such as 02 and 04 to add swing. |
| MOTION | 46 | Move the bass filter over an eight-bar cycle during sequencer playback. Set to 0 to stop the movement. |
| ECHO | 36 | Set the level of the dotted-eighth (3/16) stereo delay on bass and sample. |
| FDBK | 45 | Control how strongly the delay repeats. |
| MASTER | 79 | Adjust overall output volume. Check the meter at the top right. |

Drums bypass the delay. Each kick briefly lowers the bass and sample levels.

## Use a sample

1. **SAMPLER** shares one audio clip across all patterns. Save a copy of the project first if you want to keep the original sound. UNDO cannot restore a replaced sample.
2. Click **LOAD…** and choose a mono or stereo WAV or AIFF file. Supported rates range from 8 to 384 kHz. The limit is 1,440,000 source frames, or 30 seconds at 48 kHz and 15 seconds at 96 kHz.
3. The clip plays when loaded. Click the waveform to audition it again. Option-click the waveform to replace the current clip with the built-in Orbit Am sound.
4. Click steps in the **SAMPLE** row to trigger the clip. Each hit restarts playback from the chosen start point, even if the previous hit is still sounding.

| Control | Default | Effect |
| --- | ---: | --- |
| START | 0 | Skip part of the clip in the playback direction. The white line marks where the next hit starts. |
| REVERSE | Off | Play the clip backwards. START now measures from the end. |
| PITCH | 0 | Change pitch and speed by up to 24 semitones in either direction. At +12, pitch rises one octave and the duration halves. |
| DECAY | 100 | Play to the end at 100. Lower the value to fade out earlier. |
| LEVEL | 54 | Set the sample volume. |

## Play via MIDI

- **Standalone app** — Connect your controller to the Mac and select **MIDI**. The app receives notes from available Core MIDI inputs. Play the keys or pads directly without pressing PLAY. Return to LOOP or SONG to hear the sequencer.
- **VST3 plug-in** — Route MIDI to the instrument track in your DAW. The plug-in also receives notes in LOOP and SONG. Select **MIDI** to hear the external performance on its own.

Every channel except 10 plays the monophonic bass. Hold one note while playing the next to slide between them. Velocities 100–127 add an accent. Playing notes does not record steps in the grid.

**Channel 10 note numbers** trigger the drums and sampler. Use the numbers when mapping a controller because octave labels can vary between devices.

| DRUMS | Note | PERC | Note |
| --- | ---: | --- | ---: |
| KICK | 36 | MID TOM | 47 |
| SNARE | 38 | HIGH TOM | 50 |
| CLAP | 39 | LOW CONGA | 64 |
| CLOSED HH | 42 | MID CONGA | 63 |
| OPEN HH | 46 | HI CONGA | 62 |
| LOW TOM | 41 | CLAVES | 75 |
| RIM | 37 | MARACAS | 70 |
| COWBELL | 56 | CYMBAL | 49 |
| SAMPLE | 60 | | |

## Save and reopen a project

Save a project to keep editing later. [Export a WAV](#export-a-wav) when you want to listen to the finished mix or share it.

**Standalone app** — Use the File menu to save an editable `.acidcircuit` project. If you open several songs, bringing another song window to the front stops playback of the previous one.

| File menu | Shortcut | Action |
| --- | --- | --- |
| New | ⌘N | Start a new project with the factory song. |
| Open… | ⌘O | Open a saved song. |
| Save… | ⌘S | Choose a name and location on the first save. Subsequent saves update the same file. |
| Save As… | ⇧⌘S | Save under a new name and keep the original file. |
| Close | ⌘W | Close the song window. |

**VST3 plug-in** — Save and reopen your DAW project. Both formats store sound settings, mode, selected pattern, all steps, song order, mutes, individual drum levels and the sample audio. Moving the original audio file leaves the embedded sample intact.

**To check recall**, compare the controls and internal WAV exports at three points. Check before closing, immediately after reopening and again after starting playback.

- In the [standalone Alloy 138 test](../../NOTES.md#standalone-project-recall), all 24 parameters kept their saved values through 10.24 seconds of playback in both SONG and LOOP. Full-song WAV exports matched the original byte for byte.
- In **SoundCraft 0.21.0**, [12 VST3 controls reverted to defaults](../../NOTES.md#soundcraft-0210-session-recall) when DAW playback started after reopening. CUTOFF went from 34 to 42 and RESO from 85 to 78. This remains unresolved. Keep a WAV of the intended mix before closing the session. We have not confirmed this behavior in other DAWs.

## Export a WAV

1. Check the song slots and mutes. **EXPORT WAV** renders the **entire SONG** even in LOOP or MIDI mode. At least one slot must be active.
2. Set **BPM** at the top. In VST3, stop the DAW to set the preview BPM. The export uses this value independently of the HOST tempo shown during DAW playback.
3. Click **EXPORT WAV**. Check the BPM in the save dialog, choose a location and filename, then click **Export**.
4. When **RENDERING…** clears, look for **Saved** and the filename at the bottom. The 48 kHz, 24-bit stereo WAV includes a three-second tail with a fade over the final second. The factory song lasts about 3 minutes 18 seconds.

To export just one bar, make a copy of the project. Set one slot to the desired pattern and **1 bar**, then set every other slot to **Skip**. The three-second tail still applies.

Use your DAW’s bounce or export function to include tempo changes, automation, live MIDI, effects later in the signal chain or other tracks. The plug-in supplies one 32-bit floating-point stereo output.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| PLAY is silent | Try pattern A in LOOP. Check the Mac output, MASTER, each LEVEL and the M buttons. MIDI mode needs incoming notes. |
| The song does not start in the DAW | Check whether the playhead is past the end of the song. Start at the beginning of the DAW project. Use DAW playback if PREVIEW is silent. |
| The displayed pattern changes while editing | Turn off FOLLOW or click the pattern you want to edit in A–H. |
| A sample will not load | Check the WAV or AIFF format, channel count, sample rate and [length limit](#use-a-sample). |
| The WAV has a different order or tempo | Check the SONG slots and the BPM in the [export dialog](#export-a-wav). |
| The sound changes when playback starts after reopening | Check the [recall results](#save-and-reopen-a-project) and compare with a WAV made before closing. |

## Trademarks

VST is a registered trademark of Steinberg Media Technologies GmbH.
