# Pass 16 · The Detective’s Office

Press **E** at the framed Passage Atlas above the surveillance shelf. The Atlas
plots the office and landings visited in the saved profile. Dashed lines
mark routes still being investigated. Solid lines follow accepted survey
findings, a tested return circuit or a filed station report. Each landing
shows its case status, discovered records and open questions. Selecting a
record opens it on the evidence wall.

At the physical evidence wall, choose **Compare case records**. Pin two
sources from different cases, read the original text and enter the shared
marking to tie a thread. Two authored links are available across the three
cases. The board rejects unsupported combinations and keeps accepted
threads for later review alongside the existing case deductions.

**The Passage File** opens when the CASE 003 report is accepted. It collects
observations and confirmed threads while leaving the origins of the network
and the fate of the people and objects it carried open. The office gains
photos, survey notes, a timetable and an archive folder as cases close.
Rank adds desk reference books, survey equipment, Atlas annotations and
field binders. The case ledger opens the service record and shows which
rewards have been issued.

## Implementation

- `scripts/detective_office.gd`, `scripts/office_progress.gd`,
  `ui/office_casework.gd`, `ui/passage_atlas.gd`, `ui/investigation_panel.gd`
  and `ui/passage_ledger.gd` integrate the Atlas, evidence wall, archive and
  visible office upgrades.
- `scripts/expedition/destinations.gd` projects the existing destination
  registry. `scripts/expedition/expedition_flow.gd` plays a filing cue on first arrival.
- `scripts/casework/passage_file.gd`, `investigation_session.gd` and
  `detective_profile.gd` validate and persist authored links using existing
  evidence IDs and the deduction recipe matcher. Version 3 adds thread IDs to
  the existing dual-slot save. Versions 1 and 2 restore with empty threads.
  XP comes from the existing case progress.
- `tests/office_hub_playthrough.gd` exercises the hub workflow and captures.
  `tests/office_perspective_review.gd` uses an in-memory test profile.
  `tests/platform_zero_playthrough.gd` accepts a capture directory for reruns.
  `tests/expedition_playthrough.gd` keeps synthetic movement held through
  desktop focus changes during waypoint checks.

## References and assets

Blue Prince informed how the Atlas makes spatial discoveries visible.
Strange Horticulture informed the office-to-field rhythm. The source-first
comparison and private folio draw from Return of the Obra Dinn’s investigator
framing and The Case of the Golden Idol’s use of observed facts to support
conclusions. The interface art was authored for this project.
[Blue Prince](https://www.blueprincegame.com/) · [Strange Horticulture](https://www.strangehorticulture.com/) · [Return of the Obra Dinn](https://obradinn.com/) · [The Case of the Golden Idol](https://store.steampowered.com/app/1677770/The_Case_of_the_Golden_Idol/)

The existing office GLBs, furniture, cork texture, room tone and interaction
audio supply the hub. The two new station prints use crops of the project’s
Marrow Fen captures. The Atlas and office props use native Godot drawing
and geometry. [Asset provenance](ASSET_SOURCES.md)

Tencent TokenHub reference pricing was ¥0.15 per 1K Hy-Image-3.5-preview image,
¥1 per MiniMax Music v3.0 track and ¥1.80–¥7.20 per HY-3D-3.1 generation.
Pass 16 submitted zero requests and spent ¥0.
[Tencent TokenHub pricing](https://cloud.tencent.com/document/product/1823/130055/)

## Captures

1. [Updated office](screenshots/office-hub-16/01-updated-office.png)
2. [Passage Atlas](screenshots/office-hub-16/02-passage-atlas.png)
3. [Discovered destination network](screenshots/office-hub-16/03-discovered-network.png)
4. [Evidence board](screenshots/office-hub-16/04-evidence-board.png)
5. [Cross-case comparison](screenshots/office-hub-16/05-cross-case-comparison.png)
6. [The Passage File](screenshots/office-hub-16/06-passage-file.png)
7. [Detective progression](screenshots/office-hub-16/07-detective-progression.png)
8. [Office after CASE 003](screenshots/office-hub-16/08-office-after-case-003.png)

## Verification

Godot 4.7.2 Standard, Compatibility/OpenGL 3.3, Intel UHD Graphics 620,
driver 27.20.100.8729 at 960 × 540. The Atlas and completed office each ran
an uncapped 240-frame camera sweep with VSync disabled.

| Area | Mean FPS | P95 frame time |
|---|---:|---:|
| Passage Atlas | 152.06 | 7.48 ms |
| Completed detective office | 135.86 | 8.70 ms |

Nine-second capped perspective samples averaged 59.98 FPS in first and
third person. Their slowest one-second sample was 59.96 FPS.

| Suite | Passed |
|---|---:|
| CASE 001 rules | 92 |
| CASE 001 office playthrough | 91 |
| CASE 002 expedition, headless / rendered | 68 / 89 |
| CASE 003 Platform 0, headless / rendered | 72 / 81 |
| Hub workflow, headless / rendered | 44 / 52 |
| Fresh-process restore | 4 |
| Rendered office perspective review | 54 |
| Rendered character review | 20 |

The original phase-one walking and desk-art seated handset fixtures repeated
their baseline failures. The cozy office fixture reproduced its seated mug
visibility failure, and its headless run cannot inspect rendered security
feeds. A baseline Platform 0 run missed one walking waypoint tolerance.
Earlier rendered CASE 002 runs lost synthetic movement during desktop focus
changes. The final rendered destination suites passed all checks.

The initial rendered regressions refreshed the existing Pass 14, Pass 15
and character screenshots through their capture fixtures.
