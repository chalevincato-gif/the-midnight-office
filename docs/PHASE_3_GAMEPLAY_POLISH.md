# Phase 3 gameplay polish

CASE 001, *The Broken Display*, is the playable scope. The player now opens and handles the case file, compares workshop records, operates three linked CCTV feeds, interviews Vale on the workshop line, and ties together filed clues.

## Baseline and design

At the start of the milestone, each station used the same framed panel. The desk and archive presented document lists, surveillance hid its cameras in a selector, the telephone showed a list beside a transcript, and the board represented clues as checkboxes. The Phase 2 rules and graphical playthrough passed before changes. The repeated 960 × 540 benchmark averaged 59.97 FPS with a lowest one-second interval of 58.78 FPS, p95 of 17.21 ms, p99 of 18.26 ms, and one frame over 33.33 ms. [Baseline captures](screenshots/phase3/baseline/)

- Use anticipatory motion, short sounds, and legible state changes to connect input to physical actions. [Designing Game Feel](https://researcher.itu.dk/p/en/research-outputs/designing-game-feel-a-survey) · [Designing Game Controls](https://www.gamedeveloper.com/design/designing-game-controls)
- Let props and their placement suggest how to use a station. Separate observation from filing so players can inspect and compare the sources themselves. [What Happened Here?](https://www.gdcvault.com/play/1012647) · [Return of the Obra Dinn](https://store.steampowered.com/app/653530/Return_of_the_Obra_Dinn/)
- Let the player propose the relationship. Established threads record which clues the player actually used, including valid alternate recipes. [The Case of the Golden Idol interview](https://www.gamedeveloper.com/design/case-of-the-golden-idol) · [The Case of the Golden Idol](https://store.steampowered.com/app/1677770/The_Case_of_the_Golden_Idol/)

## Interaction changes

| Station | What the player does | Design intent |
|---|---|---|
| Case folder | Open the desk folder, read the assignment, lift the client's print, zoom and pan, mark the latch, then file it. Write or review the report from the folder. | The briefing and enclosure are visibly different objects. The player can inspect the aligned paint stripe before deciding to record the photo. |
| Workshop archive | Pull an upper drawer, choose a tab, and read or compare the two dated records. | A side-by-side spread lets the player compare the 20:45 repair request and the 21:10 incident account without memorizing either. |
| Surveillance | Aim at a physical CRT, switch among three previews, play or scrub the shared clock, and bookmark observations. | The CRT selector, timecode, export index, recorded segments, gaps, and filed markers stay in one equipment view. The selected in-room CRT also changes illumination. |
| Telephone | Lift the receiver, hear the connection, ask a question, read the paced exchange, and explicitly file the admission. Hang up with Escape. | Speaker labels and a single active exchange focus attention on what Vale says. The existing evidence gates determine which follow-ups are available. |
| Evidence wall | Select pinned notes and photo excerpts, choose a relationship, and tie the thread. Read deduction slips and reopen the field notes. | Tentative and established threads show what the player connected. A rejected proposal gives a hint and leaves the selection available to revise. |

The office uses a short camera-lens tween at each station. The center dot gains size and warmth when the nearest unobstructed hit is an interactable within 2.15 m. Because the interaction ray is evaluated on the physics tick that consumes the input, a stale prompt cannot open a station after the player looks away. The existing WASD controller uses short acceleration and braking. Footstep cues are driven by actual travel.

The approved Blender scene, GLB, Godot room scenes and collision layout have the same hashes as Phase 2. The scene extracts only the animated folder cover, receiver and drawer face as local meshes when it loads. One drawn rain surface reuses the existing window opening. Added Foley is played through local reusable voices. The investigation definitions, CASE 001 IDs, camera timeline, witness prerequisites, deduction recipes, scoring, and report revision still use the existing rules.

## Controls

| Input | Action |
|---|---|
| WASD, mouse | Walk and look. |
| E | Use the prop under the crosshair. |
| Mouse, Tab / Shift+Tab | Select controls. Enter or Space activates the focused button. |
| Wheel, on-screen + / −, drag | Zoom and pan the lifted photograph. When the photograph is focused, arrow keys pan it and Enter or Space marks its detail. |
| Arrow keys | Move a focused timeline slider or navigate a choice menu. |
| Escape | Close a choice menu, leave the station, or open the office audio controls. Escape, Resume, or clicking the office resumes movement. |
| Case notes | Revisit filed evidence, its source, available image, time and related deductions. Return to the prior station activity from the same control. |

The office audio panel controls Master, Rain and Effects for the current run.

## Assets

- `client_latch.png` is an original case photograph rendered with Blender 5.2.4 from `assets/blender/render_latch_photo.py`. The Phase 2 latch illustration and CCTV stills remain in the project.
- The original cork texture is reused on the focused evidence wall. The glass rain effect uses one low-opacity native spatial shader.
- The twelve WAV files under `assets/audio/` were generated for this project by `synthesize_office.py` using only the Python standard library. They include rain and line loops, footsteps and distinct interaction cues. [Asset sources](ASSET_SOURCES.md)

## Verification

Godot 4.7.2 Standard, Intel UHD Graphics 620, Compatibility, 960 × 540. Use the installed executable from the project root.

```powershell
$godot = 'D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --editor --import --quit
& $godot --headless --path . --quit-after 120
& $godot --headless --path . --script res://tests/case_001_rules.gd
& $godot --path . --resolution 960x540 --script res://tests/office_phase_one.gd
& $godot --path . --resolution 960x540 --script res://tests/case_001_playthrough.gd -- --capture --benchmark
```

The graphical playthrough starts each station via its world ray. It checks explicit filing, photo zoom and marking, archive comparison, the CCTV clock and gaps, the telephone gates and replay, mouse selection and a rejected board proposal, all three deductions, and the evidence notebook. It submits a report with the wrong suspect for 83/100, revises it to 100/100, then reopens it at the desk.

Editor import, headless startup, case rules, the walking and collision regression, and the graphical playthrough passed. The walking pass verified the five approaches, Escape, 1,094 room boundary probes, and interaction rejection at excessive range, after a change of aim, and through a wall. The familiar Windows certificate-store diagnostic appeared in the engine logs.

The final five-station benchmark rendered 3,600 frames over 60.02 seconds. It averaged 59.98 FPS, with a lowest one-second interval of 59.90 FPS, p95 of 17.18 ms, and p99 of 17.61 ms. Its longest frame took 18.21 ms.

### In-engine screenshots

1. [Office exploration](screenshots/phase3/01-office.png)
2. [Case folder](screenshots/phase3/02-case-file.png)
3. [Photograph inspection](screenshots/phase3/03-photograph.png)
4. [Archive comparison](screenshots/phase3/04-archive.png)
5. [Surveillance workstation](screenshots/phase3/05-cctv.png)
6. [Telephone interview](screenshots/phase3/06-telephone.png)
7. [Connected evidence wall](screenshots/phase3/07-evidence-wall.png)
8. [Final investigation report](screenshots/phase3/08-final-report.png)

## First-time manual playtest

Start a clean run at 960 × 540 with sound on. Give the participant the game window and observe without explaining controls or pointing out clues. Keep the solution and the complete checklist out of sight.

1. Note whether the player understands the starting instruction, finds the folder and understands the crosshair and E prompt. Watch approaches to the desk chair, archive and monitor bank. Try Escape and returning to movement.
2. Observe whether they lift, zoom and pan the print, notice the paint stripe, and understand the difference between examining and filing. Watch how they use archive tabs and compare the two records.
3. Observe feed selection, the relationship between the preview screens and clock, and whether a gap reads as missing footage. Check that they can scrub, play, bookmark and reopen a filed still.
4. Observe a call before and after new evidence is filed. Check whether speaker identity, locked follow-up hints, admission filing and hang-up are clear. Listen for the receiver, line noise and the stop on hang-up.
5. Observe whether they select clue notes directly, understand thread selection and relationship choice, recover from a rejected proposal and read the resulting deduction. Repeat the board interaction with Tab and Enter.
6. Let them submit, read and revise a report. Ask the player to reconstruct the incident in their own words and describe which sources convinced them. Record where they hesitated, asked for help, repeated an action, or found it satisfying or tedious. Capture the elapsed time, clues and deductions filed, and initial and revised scores.

## Remaining checks

An isolated cold launch followed by immediate entry into CCTV measured one 56.21 ms frame, then returned to roughly 16.7 ms per frame. The case now retains the authored images and reuses the surveillance controls across station visits. The first-entry spike is still observable in that isolated check.

The graphical playthrough is scripted. Fresh-player playtesting and a human listening pass are pending. CCTV uses the authored timed stills and the witness speaks through on-screen text. Investigation state and audio levels are held for the current run.
