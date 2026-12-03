# Phase 2 investigation

## Ownership

`DetectiveOffice` resolves targets and owns the office/player interaction mode.
Its exported `case_definition` defaults to `resources/cases/broken_display.tres`.
Each launch creates an `InvestigationSession` with its own evidence, heard responses,
deductions, draft, and latest result. The definition is a read-only authored
Resource during play. `InvestigationScoring` computes result snapshots from the
definition and the session's answers, sequence, evidence, deductions, and citations.

The station panel owns document, journal, telephone, and board views. Surveillance
owns camera selection, minute, transport timer, and frame display. The report view
edits the draft and displays the result. The office freezes movement while a station
is open. The existing station IDs are `main_desk`, `archive`, `cctv`, `telephone`,
and `evidence_board`.

## Case content contract

| Section | Authoring contract |
|---|---|
| Identity | Display case number, title, briefing, starting clock minute, and duration |
| Evidence | Stable string keys, name, description, station, location, source, and significance. Set `time` in case minutes when known. Documents can have an optional frame. |
| CCTV | Feed ID, camera name, location, stated coverage, and ordered, disjoint event windows. Each event has an inclusive `start`, exclusive `end`, description, frame resource path, and optional bookmark evidence ID. Outside authored windows the screen shows no coverage. Playback advances one case minute per second. |
| Witness | Contact metadata, selectable questions, required clue IDs, transcript, a locked hint, and an optional testimony evidence ID. Filing testimony requires hearing its response first. |
| Deductions | Stable deduction IDs, a relationship ID, one or more exact clue sets, reasoning, and a hint. Recipes match regardless of selection order. |
| Solution | The `outcome`, `person`, and `method` questions have stable answer keys and one correct key. Supply timeline events with timestamped evidence sources, their canonical order, a solution summary, and accepted support sets by question. |
| Scoring | Evidence, deductions, timeline, person, and support category totals, plus the outcome, method, and per-support-criterion point values. Keep category totals at 100. |

All times share one clock. CASE 001 begins at 20:50 and ends at 21:12. The
deferred repair request at 20:45 precedes that review window. The recorded events
occur at 20:52, 20:55, 20:57, and 21:04. The incident report was filed at 21:10.
CASE 001 uses two archive documents, one desk photograph, four CCTV observations,
and one telephone admission. The confrontation unlocks after the corridor, bench,
and later damage observations are filed.

### Scoring out of 100

| Category | Points | Rule |
|---|---:|---|
| Evidence collected | 25 | Proportional to unique filed clues, rounded to the nearest point |
| Deductions | 30 | 10 per established deduction |
| Timeline | 20 | 5 per correct slot |
| Responsible person | 15 | Awarded for the correct person |
| Explanation and citations | 10 | 2 for the correct outcome, 2 for the correct method, and 2 for each of three correct conclusions supported by an accepted set of filed citations |

A submitted report needs three answers and one instance of each timeline event.
Players can submit with any amount of evidence. The result shows missing evidence,
correct and incorrect answers, the actual sequence, and hints for unsupported
conclusions. The last result stays available at the desk until a new submission.
The case remains open for further investigation.

## Add a future CASE 002

1. Create a new `InvestigationCase` Resource under `resources/cases/` using the
   contract above. Assign stable IDs within the case and reference the five
   existing stations. Author the chronology and solution before deriving clues.
2. Supply distinct, lightweight media beneath `assets/textures/`. Keep evidence
   timestamps, windows, report order, and witness prerequisites aligned. Include
   the case's texture folder when making a resource-filtered export because frame
   paths are resolved when viewed.
3. Assign the Resource to the office root's **Case Definition** property in Godot,
   then play the same stations with the new data. Update or add a case-specific test
   fixture to verify reachability, timestamp agreement, recipes, and scoring.

The current build selects its case from the scene property. External content
validation and a case-selection or distribution interface are future work.

## Manual playtest checklist

1. Start with F5. Walk the office and open all five stations. Check Tab focus,
   mouse controls, and Escape's return to the room.
2. Inspect the desk photograph and two archive records. Confirm counts increase
   only when filed. Reopen the evidence file at another station.
3. Switch among the three cameras, use Play, scrub into a gap, and bookmark four
   relevant observations. Try revisiting a filed observation.
4. Call before and after collecting the transfer and damage clues. Read and
   explicitly file the follow-up admission, then replay it.
5. Try a wrong relationship on the board and retry. Establish three deductions,
   then fill the report. Submit an incorrect conclusion and revise it using the
   explanations. Check that the latest score and evidence can still be reviewed.

## Verification commands

Run from the project root with Godot 4.7.2 Standard.

```powershell
$godot = 'D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --editor --import --quit
& $godot --headless --path . --quit-after 120
& $godot --headless --path . --script res://tests/case_001_rules.gd
& $godot --path . --resolution 960x540 --script res://tests/office_phase_one.gd
& $godot --path . --resolution 960x540 --script res://tests/case_001_playthrough.gd -- --capture --benchmark
```

The last command exercises station controls with scripted actions, captures frames
under `.godot/phase2/`, and times five open stations. `--benchmark` and `--capture`
can be enabled independently.

## Verification results

The editor import, default scene startup, existing office regression, case rules,
and graphical playthrough all passed. The rules exercised both zero-score and
full-score reports, rejected invalid or duplicate discoveries, and verified the
three-camera clock, unlock conditions, deduction recipes, and citation scoring.
The graphical run filed all eight clues and established all three deductions.
It revised an 83/100 report to 100/100 and reopened the latest result at the desk.
All five station panels fit the viewport. The office regression hit all 1,094
boundary probes and kept the original movement and interaction routes working.

Intel UHD Graphics 620, Core i5-8265U, and 16 GB RAM. At 960 x 540 in Compatibility,
the five-station run measured 3,599 frames over 60.02 seconds. The average was
59.97 FPS, the lowest one-second interval was 59.89 FPS, and p95 and p99 frame times
were 17.32 ms and 17.95 ms. One frame exceeded the 33.33 ms target at 43.73 ms.

The checks used scripted inputs and inspections of in-engine captures. A live
end-to-end manual playtest is pending. The existing Windows certificate-store
diagnostic appeared during startup. The verification logs had no scene or
GDScript errors. CCTV playback uses timed stills and the phone uses on-screen
transcripts. Evidence, drafts, and results last for the current game run.
