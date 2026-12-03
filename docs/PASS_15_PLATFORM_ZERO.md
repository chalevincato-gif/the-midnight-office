# Pass 15 · The Unlisted Platform

Lift 04 lists **Platform 0** after the CASE 002 report is filed. The lift opens
into Marrow Fen’s ticket hall. A doorway leads out under the platform canopy,
and the far end of the platform leads into the signal room. The same lift
returns to the office.

## Casework

In **CASE 003 — The Last Departure**, the stamped departure, stopped clock,
official plan, passenger ticket, signal register, and dispatch ledger are six
physical sources. Inspect a source and press **File evidence** to log it.
The signal register provides the key to the locked dispatch cabinet.

At the office, open **Case ledger → CASE 003 → Compare station records**.
Select the records and their relationship for each deduction. The existing
`InvestigationSession` validates the recipes and collects the evidence IDs
behind the filed report. Use the closed case tab to review that report.

New CASE 002 deductions require all four citations. The version 2 profile
also reads version 1 saves. Earlier accepted reports retain closure and XP,
and their wording follows the three citations previously required. The same
two-slot profile stores CASE 003, the new landing, and its repeatable cabinet
state. A full CASE 003 investigation awards 165 XP.

## Asset sources

- Kenney’s Train Kit 1.1 supplied `train-locomotive-passenger-b.glb` and
  `railroad-straight.glb`. The station export rescales the geometry,
  recolours it, and adds carriage details. The original assets, colour
  atlas, and CC0 1.0 notice are in
  `assets/blender/expedition_sources/platform_0_inputs/`. [Kenney Train Kit](https://kenney.nl/assets/train-kit) · [Kenney’s OpenGameArt upload](https://opengameart.org/content/train-kit)
- The signal writing desk reuses the existing Poly Haven Wooden Table 02
  from the office archive. Existing walnut, plaster, leather, paper and
  concrete textures supply the station finishes. The existing lift, rain,
  duct ambience and concrete footsteps are shared. [Wooden Table 02](https://polyhaven.com/a/wooden_table_02) · [Poly Haven CC0 licence](https://polyhaven.com/license)
- The station shell, fitted furniture, signs, brick texture and evidence
  were authored for CASEWORK. The editable station is
  `assets/blender/expedition_sources/platform_zero.blend`. Blender’s
  `assets/blender/build_platform_zero.py` exports
  `assets/expedition/platform_zero.glb`, batching static objects by room and
  material.
- Reodesuxz’s station pack was reviewed. Its flat-shaded models and
  terms against redistribution made Kenney’s CC0 source a better fit for
  the editable project. [Low Poly Train Station Pack](https://reodesuxz.itch.io/low-poly-train-station-pack)

The station uses records placed where staff would have worked, small familiar
details like a stopped clock, and a visible route from hall to platform to
signal room. [Dark Fall: The Journal](https://store.steampowered.com/app/260690/) · [The Exit 8](https://store.steampowered.com/app/2653790/) · [The Painscreek Killings](https://store.steampowered.com/app/624270/) · [Blue Prince](https://www.playstation.com/en-us/games/blue-prince/)

## Verification

Godot 4.7.2 Standard ran at 960 × 540 using OpenGL 3.3 Compatibility on
Intel UHD Graphics 620, driver 27.20.100.8729. Each uncapped sample used a
240-frame camera sweep with VSync disabled.

| Area | Mean FPS | P95 frame time |
|---|---:|---:|
| Ticket hall | 185.05 | 6.37 ms |
| Platform 0 trackside | 206.01 | 6.00 ms |
| Signal room | 199.07 | 6.36 ms |

The rendered office review averaged 59.99 FPS in first person and 59.98 FPS
in third person at its 60 FPS cap.

| Test run | Result |
|---|---|
| CASE 001 rules and playthrough | 92 rules checks and 91 playthrough checks passed |
| CASE 002 expedition | 68 headless and 89 rendered checks passed, including the missing-drawer rejection and four-citation report |
| CASE 003 playthrough | 72 headless and 81 rendered checks passed, including physical movement, collision, inspection, evidence recipes, report, and revisits |
| Fresh Godot process | 7 checks passed for case closure, exact XP, the discovered station, and the restored cabinet |
| Profile migration | Loaded a version 1 save with a filed CASE 002 report and wrote version 2 with the original citations, closure, and XP |
| Office perspective review | 54 rendered checks passed |
| Editor launch | F5 opened the configured main game |

The station run captured all eight requested views.
[Platform 0 workflow screenshots](screenshots/platform-zero-15/)

Some headless runs emit resource warnings as Godot exits, as in Pass 14.
The earlier legacy fixture findings remain recorded in the Pass 14 report.

## Files changed

- `scenes/expedition/PlatformZero.tscn`,
  `scripts/expedition/platform_zero.gd`, and the asset files listed above
  including their import sidecars.
- `scripts/expedition/expedition_landing.gd`,
  `scripts/expedition/expedition_level.gd`,
  `scripts/expedition/expedition_flow.gd`, and
  `scripts/expedition/destinations.gd` for shared travel.
- `resources/cases/last_departure.tres`,
  `scripts/casework/investigation_session.gd`,
  `scripts/casework/detective_profile.gd`, and
  `scripts/expedition/survey_records.gd` for case rules and progress.
- Integration in `scripts/detective_office.gd`, `scripts/office_audio.gd`,
  and `ui/passage_ledger.gd`.
- Regression coverage in `tests/platform_zero_playthrough.gd` and
  `tests/expedition_playthrough.gd`, plus README, asset notes, the Pass 14
  evidence note, and screenshots.
