# Phase 1 office reconstruction

## CASE 001 implementation baseline

The preflight scene and script are the authoritative specification for the
playable CASE 001 during Phase 1. GAME_DESIGN.md and CASE_DATA_DESIGN.md describe
the intended investigation for later phases. Preserve the title, culprit,
prototype relocation, and staged theft established in both versions.

| Area | Phase 1 baseline | Design target for Phase 2 |
|---|---|---|
| Stations | Main desk handles briefing and report. Dedicated CCTV, telephone, archive, and board remain separate. | Reconcile the design document's computer and desk-review split with these five office anchors. |
| Surveillance | One clue for text describing four events across three feeds. | Synchronized timed stills with timed evidence bookmarks, distinct observations, and stated coverage. |
| Collection and telephone | Opening stations auto-records four clue IDs total. The admission is available immediately. | Eight explicit evidence discoveries and a follow-up unlocked by the relocation and damage observations. |
| Deductions | Three deductions are derived automatically from individual discoveries. The board displays progress. | Explicit evidence combinations and feedback for supported and unsupported links. |
| Report | One-click result awards 40 + 6 per clue + 7 per deduction, capped at 100, plus $100 base payment and fixed +2 reputation. | Structured answers, evidence support, timeline scoring, and explained feedback. |
| State | Scene-owned, in-memory state. | Definition/session separation when completing gameplay. Save/load and durable reward receipts are Phase 4. |

Preflight had no Git commits. The working files were copied into the local,
ignored `.godot/phase1/preflight/` folder before editing. The development fixture
remains available as a separate scene. F5 now opens the playable office.

## Office integration

The room is 8.4 by 6.6 metres inside its walls. The window desk and telephone are
on the left. The board and three framed CRTs face the main aisle from the back
wall. The filing cabinets and lounge occupy the right side. The left bookcase sits
beside the entrance. The center rug defines the open walking route.

The world scene instances the GLB and collision layout independently. The floor,
four wall sides, glazing, closed door, and ceiling enclose the capsule. Furniture
uses simple boxes sized to its silhouette. The interaction ray checks layer 1
occluders and layer 2 station areas and excludes the player's capsule. The five
station IDs are `main_desk`, `telephone`, `evidence_board`, `cctv`, and `archive`.

The scene uses Compatibility with one shadowed pendant spotlight, additional
unshadowed local lights, and packed opaque materials. The rain effect is a static
texture. The archive photos, plans, CCTV monitor inserts, and paper props are
room dressing. Their inclusion does not change case evidence.

## Verification on Windows

Godot 4.7.2 Standard imported the GLB and launched the default scene with no
resource, scene, or GDScript errors. A cache-free checkout also imported and
launched during validation. The final Blender file reopened successfully and
exported 12 mesh groups, 44,624 triangles, 84 material surfaces, and 22 packed
textures. The GLB is approximately 4.7 MB.

The graphical smoke test passed with zero failures. It sent WASD, mouse, E, and
Escape input, walked an uninterrupted route between all five stations, tested
focus and prompts, confirmed the movement lock and mouse recapture, revisited
the desk, and produced the existing 85/100 result with four clues and three
deductions. Holding forward at the closed entrance remained on the floor and
inside the room. All 1,094 perimeter, floor, and ceiling ray probes hit
collision. These were automated input tests. A hands-on playtest is pending.

[See the eight captured gameplay views](screenshots/phase1_review.jpg).
The frames were inspected in addition to the automated checks.

### Frame times

Intel UHD Graphics 620, driver 27.20.100.8729, Intel Core i5-8265U, and 16 GB RAM.
Godot Compatibility used OpenGL 3.3 in a 960 x 540 window with 60 Hz VSync.
The benchmark spent eight measured seconds at each of eight views. The camera
panned in seven views and the CCTV panel stayed open in the eighth. Per-view
warm-up and capture time are excluded from the measured intervals.

| Sample | Time | Frames | Average | Lowest 1-second interval | p95 frame | p99 frame | Slowest frame |
|---|---:|---:|---:|---:|---:|---:|---:|
| All views | 64.06 s | 3,858 | 60.23 FPS | 59.85 FPS | 17.40 ms | 17.99 ms | 28.30 ms |

Zero measured frames exceeded the 33.33 ms budget for 30 FPS.

### Reproduce

From the project root, use the Godot 4.7.2 Standard console executable.

```powershell
$godot = 'D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --editor --import --quit
& $godot --headless --path . --quit-after 120
& $godot --path . --resolution 960x540 --script res://tests/office_phase_one.gd
& $godot --path . --resolution 960x540 --script res://tests/office_phase_one.gd -- --render
```

The benchmark writes gameplay captures under `.godot/phase1/` and emits frame
timings to the console. Use `-- --render --capture-only` to capture the views
without running the timed segment. Restricted Windows execution reported a
root certificate store diagnostic. Blender also reported a thumbnail-cache
write diagnostic during saving. Both completed the working file and import
operations.

## Phase 2 after visual approval

Finish CASE 001 with synchronized CCTV observations, explicit evidence
collection, a conditional telephone follow-up, validated deduction
combinations, and a structured report with explained scoring. Phase 1 ends
with the office ready for review.
