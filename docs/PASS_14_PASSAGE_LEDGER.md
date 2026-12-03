# Pass 14 · The Passage Ledger

Pass 15 requires the Familiar drawer citation in new CASE 002 reports.
[Current CASE 002 evidence rules](PASS_15_PLATFORM_ZERO.md)

Open **Case ledger** from the case folder, workshop archive, evidence wall,
or closed-records drawer. The ledger lists both investigations with their
status and shows detective XP, rank, and achievements. Closed cases retain
their accepted reports for review. CASE 001 can still submit revisions through
the original case folder.

CASE 002 starts with three physical observations in Yellow Halls. Filed
return notes identify the Maintenance landing. Closing R–04 restores the
return circuit. In the office, compare the plate, carbon copy, and relay
before filing the report. The matching drawer corroborates the office
connection and remains in the case record.

## Destinations and saves

`scripts/expedition/destinations.gd` defines landing IDs, floor labels,
scenes, routes, case associations, and evidence requirements. The existing
expedition controller validates the current route for each travel request.
A future door or passage can expose an interactable with station ID
`passage` and a `destination` metadata value. Author a connection to its
landing in the same registry to use the existing transition. The lift has
its own list of served stops.

The office root restores the existing CASE 001 session and CASE 002 survey
state before building the station UI. The versioned JSON profile alternates
between `user://detective-profile.json` and its `.backup` companion. Each
write verifies a temporary file before replacing the older slot. Launch
starts in the office with the newest valid snapshot. Evidence, deductions,
accepted reports, and discovered landings carry across launches.

First-time evidence is worth 10 XP. Each CASE 001 deduction, filed CASE 002
finding, and the confirmed CASE 002 deduction is worth 15 XP. Each closed
case is worth 60 XP. XP, completed cases, and achievements are calculated
from canonical progress, so replaying an interaction cannot claim them again.
The office exposes adjustable thresholds, which default to 0, 60, 140, 260,
and 420 XP.

## Design references

- Lift choices show where the player can go and why another route is locked.
  The floor plan is authored and the lift markings make the impossible
  connection legible. [Blue Prince](https://www.playstation.com/en-us/games/blue-prince/) · [Control](https://www.remedygames.com/games/control)
- The office is where the player reviews physical discoveries and decides
  where to go next. [Strange Horticulture](https://www.strangehorticulture.com/) · [The Painscreek Killings](https://store.steampowered.com/app/624270/The_Painscreek_Killings/)
- The filed deduction requires the player to connect independent records and
  observations. [Return of the Obra Dinn](https://obradinn.com/) · [Shadows of Doubt](https://store.steampowered.com/app/986130/Shadows_of_Doubt/)

## Verification

Godot 4.7.2 Standard ran at 960 × 540 using OpenGL 3.3 Compatibility on
Intel UHD Graphics 620, driver 27.20.100.8729.

| Area | View | Mean FPS | P95 frame time |
|---|---|---:|---:|
| Detective Office | First person | 111.60 | 10.46 ms |
| Yellow Halls | First person | 210.44 | 6.10 ms |
| Maintenance | Third person | 209.19 | 5.88 ms |

Each uncapped sample used a 240-frame camera sweep with VSync disabled.
The separate nine-second capped office samples averaged 59.98 FPS in each
perspective. The cozy-office check measured 59.98 FPS with live surveillance
active and 59.99 FPS while exploring.

| Test run | Result |
|---|---|
| CASE 001 rules | 92 checks passed |
| CASE 001 office playthrough | 91 checks passed, including the eight clues, three deductions, 83-to-100 report revision, and accepted report review |
| CASE 002 expedition playthrough | 66 headless checks passed, 87 rendered checks passed, and 12 screenshots captured |
| Restart in new Godot processes | CASE 001 and CASE 002 reopened with the expected evidence, deductions, reports, XP, and destinations |
| Profile fault checks | Recovered after a damaged slot, preserved an unsupported newer format, and retained live progress after a write failure |
| Rendered office perspective review | 54 checks passed, including collision, camera, seated CCTV, and physical interactions |
| Rendered character review | 20 checks passed |
| Project launch | Default launch opened the configured office main scene with exit code 0. F5 launched the running game from the Godot editor. |

Three older checks still report failures. The phase-one fixture reports 24
route and input failures. The desk-art review reports two seated-handset
failures. The cozy-office review reports one seated body-and-mug visibility
failure. The same failing assertions appeared in the headless pre-edit
baseline. The current office perspective review and both case playthroughs
passed their corresponding interaction checks.

See [the rendered workflow captures](screenshots/passage-ledger-14/).

## Changed files

- Case state and profile in `scripts/casework/investigation_session.gd` and
  `scripts/casework/detective_profile.gd`.
- Destination metadata and travel in `scripts/expedition/destinations.gd`,
  `scripts/expedition/expedition_flow.gd`, and
  `scripts/expedition/survey_records.gd`.
- Office integration in `scripts/detective_office.gd` and `scripts/office_audio.gd`.
- Ledger and station UI in `ui/passage_ledger.gd`, `ui/investigation_panel.gd`,
  `ui/office_reader.gd`, and `ui/case_objective_hud.gd`.
- Automation in `tests/case_001_playthrough.gd` and `tests/expedition_playthrough.gd`.
- Soundtrack and import settings in `assets/audio/expedition/`, Godot UID
  sidecars, screenshots, `README.md`, and `docs/ASSET_SOURCES.md`.
