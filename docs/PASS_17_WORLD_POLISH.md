# Pass 17 · Complete game polish

## Completed

- The archive return now meets the north pier at full height with continuous
  backing, matching trim and a solid collider. The old upper partition gap
  is capped. The sorting counter gives the archive face a practical purpose.
- Lift 04 occupies the foyer’s side wall, with a shallow reveal, floor
  indicator, brass trim and its existing call controls. The entry door now
  reads as the office’s private entrance. The former mirror frame holds a
  functional notice board.
- The desk light has a switch, the radio plays a quiet spatial instrumental,
  and the kettle prepares the existing mug for tea. The original books,
  chairs, drawers, phone, surveillance and case stations remain available.
- Arthur Bell works the archive counter. Mr. Marsh checks Maintenance on
  powered revisits. Each has a bounded work path, standing and inspection
  animation, and optional conversation. Bell’s dialogue responds to filed
  reports and discoveries.
- Yellow Halls has corner guards and service signs. Maintenance has tagged
  feed conduits, a stores notice and a work cart. Marrow Fen has booking and
  parcel notices, new platform prints and crates. Each landing has its own
  atmospheric sound layer.
- Players can bring back three optional field copies, inspect them and
  sleeve them at the sorting counter. Copies and sleeves persist alongside
  the case profile and award zero XP. Case photography appears when its
  established source is available. The archive service record uses canonical
  rank, and sleeved records add physical folders to the counter.

## Localization groundwork

The English and Simplified Chinese interface catalogue has stable keys and
context notes. The language picker previews translated settings, prompts,
Atlas navigation and collection controls. It saves the selection in profile
version 4. That profile also reads versions 1–3. The interface falls back to
English where a translation or suitable installed Chinese font is unavailable.

Evidence and timed telephone subtitles have a separate case CSV with IDs
tied to records and interview beats. English case copy and scoring data were
preserved. The Chinese case column is ready for translation. The text
inventory lists remaining presenter strings, CASE 002 and other authored
copy for review. [Interface catalogue](../localization/ui.csv) ·
[Case catalogue](../localization/case_copy.csv) ·
[Remaining source copy inventory](localization-inventory.tsv) ·
[Godot translation format](https://docs.godotengine.org/en/stable/tutorials/i18n/localization_using_spreadsheets.html)

## Before and after

| View | Before | After |
|---|---|---|
| Foyer | [Before](screenshots/world-polish-17/before-foyer.png) | [After](screenshots/world-polish-17/after-foyer.png) · [Lift reveal](screenshots/world-polish-17/after-lift-alcove.png) |
| Foyer wall | [Mirror](screenshots/world-polish-17/before-mirror.png) | [Notice board](screenshots/world-polish-17/after-mirror.png) |
| Archive wall | [Before](screenshots/world-polish-17/before-archive-wall.png) | [Counter](screenshots/world-polish-17/after-archive-wall.png) · [Sealed join](screenshots/world-polish-17/after-archive-join.png) |
| Library | [Before](screenshots/world-polish-17/before-library.png) | [After](screenshots/world-polish-17/after-library.png) |
| Office | [Before](screenshots/world-polish-17/before-office.png) | [After](screenshots/world-polish-17/after-office.png) |
| Yellow Halls | [Before](screenshots/world-polish-17/before-yellow-halls.png) | [After](screenshots/world-polish-17/after-yellow-halls.png) |
| Maintenance | [Before](screenshots/world-polish-17/before-maintenance.png) | [After](screenshots/world-polish-17/after-maintenance.png) |
| Marrow Fen | [Before](screenshots/world-polish-17/before-marrow-fen.png) | [After](screenshots/world-polish-17/after-marrow-fen.png) |

[Office notices](screenshots/world-polish-17/activity-office-notices.png) ·
[Archive attendant](screenshots/world-polish-17/activity-archive-attendant.png) ·
[Maintenance porter](screenshots/world-polish-17/activity-maintenance-porter.png) ·
[Field collection](screenshots/world-polish-17/activity-field-collection.png) ·
[Chinese settings](screenshots/world-polish-17/activity-chinese-settings.png)

## Verification

Godot 4.7.2 Standard, OpenGL 3.3 Compatibility, Intel UHD 620 driver
27.20.100.8729 at 960 × 540. The 240-frame uncapped sweeps covered the
photographed positions. The office view includes the desk, lounge and CCTV.

| View | Mean FPS | P95 frame time |
|---|---:|---:|
| Office | 130.85 | 8.96 ms |
| Yellow Halls | 253.58 | 5.11 ms |
| Maintenance | 433.46 | 3.08 ms |
| Marrow Fen | 202.99 | 6.14 ms |

Nine-second capped sweeps averaged 59.98 FPS in first person and 59.99 FPS
in third person. The slowest one-second sample was 59.96 FPS. One rendered
run initialized the office scene in 852 ms. Godot reported 115.73 MB in
static allocations after the landings had loaded, and 115.73 MB after
another trip to Marrow Fen and back. This sample covers one repeat visit.
It excludes GPU memory and lacks a comparable pre-pass loading measurement.

| Suite | Passing checks |
|---|---:|
| CASE 001 rules | 92 |
| CASE 001 office playthrough | 91 |
| CASE 002, headless / rendered | 68 / 89 |
| CASE 003, headless / rendered | 72 / 81 |
| Pass 16 hub checks | 44 |
| Pass 17 world workflow, headless / rendered | 59 / 64 |
| Fresh-process collection and language restore | 3 |
| Rendered camera and office perspective | 54 |
| Rendered desk and cozy office fixtures | Passed |

The new workflow checks the archive collider, physical lift, office
amenities, collection records, both staff interactions and language
switching. It verifies Chinese glyph availability and the separate
caption and selector rows at 960 × 540.

The desk fixture now checks the live handset grip and waits for its return
tween. The cozy fixture samples the next frames after changing seated
pitch. Both rendered fixtures pass, including the seated mug and live
surveillance, which averaged 59.99 FPS.

## Partially completed and remaining opportunities

- The Chinese selection is a UI preview. Report prose, remaining case
  presenters, ambient dialogue, world signs and baked documents still need
  final extraction and translation. The preview currently uses installed
  fonts and was tested on Windows.
- Both staff reuse one source rig with clothing and accessory variants.
  Bespoke character art and richer filing or reading gestures are optional
  future polish.
- The first production sweep focused on the photographed routes, the
  archive seam and collision-sensitive interactions. Stray mesh intersections
  in outlying views still warrant a dedicated visual playtest.

## Known issues

- The obsolete phase-one fixture uses earlier office waypoints and interaction
  placements. Its route still fails, while the current office, perspective
  and story walkthroughs pass.
- The legacy live CCTV image checks require the rendered fixture.

## Implementation map

- The main scene and station ray still live in `DetectiveOffice.tscn` and
  `scripts/detective_office.gd`. The new office components are
  `office_architecture.gd`, `office_amenities.gd` and `amenity_staff.gd`.
- `scripts/expedition/` integrates the existing lift with the new landing
  dressing. `scripts/casework/field_collection.gd` owns optional archive
  records. `detective_profile.gd` stores the collection and language.
- `ui/office_reader.gd` presents notices, photographs and staff dialogue.
  `ui/game_locale.gd` supplies the translation keys and font selection.
  `tests/world_polish_playthrough.gd` covers the new gameplay.
