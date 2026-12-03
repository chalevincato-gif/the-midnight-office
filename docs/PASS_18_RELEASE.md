# CASEWORK 1.0.0 · Release and submission

CASEWORK is an atmospheric detective game in which three investigations
connect a private office to an unusual set of lift landings. Compare records
in the archive, examine surveillance illustrations, question a witness,
and file conclusions before following the next lead. Players can return to
file optional field copies and review the Passage File after the main cases.

## Build and submission

Godot 4.7.2 Standard, Windows x86-64, OpenGL 3.3 Compatibility,
960 × 540. Extract the submission and run `Windows/Casework.exe`
beside its `Casework.pck`. Open `Source/project.godot` with Godot 4.7.2
to inspect or run the complete source project. The Windows build
uses the official 4.7.2 release template. The submission includes
source, executable and PCK, documentation and licence notices,
screenshots, a file manifest, and a separate SHA-256 digest.

The workspace provides the project brief and earlier pass reports.
No separate assignment rubric or portal instructions were present in
the project. The archive uses the standard local submission structure.

## Translation review

Simplified Chinese is available from **Escape → Office settings → Language**.
The release uses the bundled Noto Sans SC font under SIL OFL 1.1 and returns
to English for fresh profiles. Profile version 5 adds volume preferences
to the existing dual-slot save and accepts versions 1–4. The controls and
credits page is accessible from Office settings.

The named UI and case catalogues are fully populated. The display
catalogue covers player-facing interface copy, deductions, reports,
CASE 002 survey notes, field records, runtime signs and staff dialogue.
Seventeen localized book textures retain the original physical book
controls and page-turn animation. Case copy, save IDs, evidence relations
and accepted solutions remain stable. The catalogue validator checks
blank or duplicate entries, format arguments and plot identifiers.
[Terminology](TERMINOLOGY_ZH_CN.md) · [Known issues](KNOWN_ISSUES.md)

| Catalogue | Translated entries | Scope |
| --- | ---: | --- |
| `localization/ui.csv` | 46 | Settings, navigation, help and office interaction keys |
| `localization/case_copy.csv` | 69 | Keyed case material and timed telephone subtitles |
| `localization/display.csv` | 907 | Remaining dynamic interface, evidence and environmental copy |

The review combined a catalogue audit with fresh-process readback, visual inspection of
rendered labels, and representative viewport-fit assertions. It was an internal review.
Small English lettering remains in some existing artwork. The report heading and Chinese
library signs were corrected during the walkthrough after checking the rendered views.

## Gameplay verification

The three original cases reached accepted reports in the existing fixtures. They exercise
the office ray targets, lift travel and return, all required observations and deductions,
the final reports, and repeat submissions. The cross-case suite checks clues in their
original files, correct and incorrect comparison pairs, and duplicate reward prevention.

| Suite | Result |
| --- | --- |
| CASE 001 rules / headless office / rendered office | 92 / 91 / 91 assertions passed |
| CASE 002 headless / rendered | 68 / 89 assertions passed |
| CASE 003 headless / rendered | 72 / 81 assertions passed |
| Office hub and migration from profile versions 1–4 | 46 assertions passed |
| Pass 17 office and world activities, NPCs, collection | 59 assertions passed |
| Bilingual headless checks | 41 assertions passed |
| Bilingual rendered walkthrough | 63 assertions passed, 22 captures saved and exit 0 in the final run. Frame synchronization resolved an earlier teardown failure in the capture fixture. |
| Fresh-process profile restore | 6 assertions passed. Restored both language and audio, three reports, both threads, the optional sleeve, and 525 XP. |
| Fresh Windows release launch | Exit 0 with a fresh English profile and in a separate process with a Chinese profile. The latter loaded the packaged Chinese book bindings. |
| Desk, cozy office, archive, office walking layout, dedicated CCTV, physical books, environment integration, character fixture | Passed in Compatibility |
| Older office fixture | 30 failures at superseded stations and movement assumptions |
| Perspective stress fixture | Both perspectives completed the interaction checks. First-person minimum over one second reached 28.89 FPS, and its planted-ankle drift check failed. |

The render run uses the game viewport and the existing office and destination scenes.
It checks both camera modes, the recessed lift, the archive approach, Yellow Halls and
its return lift, both Maintenance approaches, the Marrow Fen ticket hall, platform
threshold, open platform and signal room. The render fixture switches English to Chinese
and back inside one process before filing the remaining cases with Chinese displayed.

## Performance

Measured on Intel UHD Graphics 620 with OpenGL 3.3 Compatibility at 960 × 540.
Each scene sample used a 240-frame camera sweep with the frame cap and VSync disabled.
The table shows mean FPS and the 95th percentile frame time. The 30 FPS frame budget is
33.3 ms.

| Area | Mean FPS | p95 frame time |
| --- | ---: | ---: |
| Detective Office | 45.42 | 35.81 ms |
| Private Archive | 47.82 | 35.49 ms |
| Foyer and Lift 04 | 43.30 | 36.75 ms |
| Yellow Halls | 77.47 | 32.06 ms |
| Maintenance | 91.40 | 29.02 ms |
| Marrow Fen ticket hall | 69.65 | 32.58 ms |
| Platform 0 | 74.03 | 32.14 ms |
| Signal room | 74.08 | 32.16 ms |

The office loaded in 1.83 s from the fixture's scene-change request. Lift transitions,
including their animation, took 0.93–1.27 s. Godot reported 129.27 MB of tracked allocations
in the warm office and 125.06 MB after returning from a repeat station visit. These figures
exclude driver allocations and total system memory. The office averaged above 30 FPS, with
short dips below that threshold confirmed in the first-person route and upper frame-time
percentiles.

## Implementation files

| Area | Files |
| --- | --- |
| Language switching and presenters | `ui/game_locale.gd`, `ui/investigation_widgets.gd` and the existing office, case, ledger and field presenters |
| Case copy, books and signs | `resources/cases/`, `localization/`, `scripts/archive_book.gd`, `scripts/office_architecture.gd`, `assets/textures/archive_books/zh_CN/` |
| Font and profile | `assets/fonts/`, `project.godot`, `scripts/casework/detective_profile.gd`, `scripts/detective_office.gd` |
| Release QA and packaging | `tests/localization_release.gd`, `tests/office_hub_playthrough.gd`, `export_presets.cfg`, `scripts/release_submission.py`, `docs/` |

Pass 18 reused the existing scenes, geometry, textures, case logic and audio. New assets
are the bundled CJK font and original typesetting for seventeen archive images. No paid
asset generation was used in this pass.

## Screenshots

- [Chinese settings](screenshots/final-release-18/01-zh-settings.png)
- [English case folder](screenshots/final-release-18/03-en-case-folder.png)
- [Detective office](screenshots/final-release-18/04-office.png)
- [Private archive](screenshots/final-release-18/05-private-archive.png)
- [Foyer and Lift 04](screenshots/final-release-18/07-foyer-lift.png)
- [Third-person office](screenshots/final-release-18/08-office-third-person.png)
- [Yellow Halls](screenshots/final-release-18/09-yellow-halls.png)
- [Maintenance](screenshots/final-release-18/11-maintenance-relay.png)
- [Marrow Fen ticket hall](screenshots/final-release-18/13-marrow-fen-ticket-hall.png)
- [Platform 0](screenshots/final-release-18/15-platform-zero.png)
- [Signal room](screenshots/final-release-18/16-signal-room.png)
- [Chinese station record](screenshots/final-release-18/17-zh-station-record.png)
- [Chinese Passage Atlas](screenshots/final-release-18/18-zh-atlas.png)
- [Chinese evidence comparison](screenshots/final-release-18/19-zh-evidence-wall.png)
- [Chinese Passage File](screenshots/final-release-18/20-zh-passage-file.png)
- [Chinese detective progression](screenshots/final-release-18/21-zh-progression.png)
- [Chinese filed report](screenshots/final-release-18/22-zh-filed-report.png)
