# Implementation plan - Final office direction

Documentation baseline, 2026-11-23. Future implementation schedule only.

## Priorities

P0: one office, first-person movement, five stations, three simulated CCTV feeds,
one complete Broken Display investigation, eight evidence entries, phone dialogue
with transcript, three deductions, report, result, credits/reputation, basic save/load,
restart, and Windows delivery. Text substitutes for recorded voice where necessary.

P1: optional hints, rain/audio polish, enhanced materials, accessibility refinements.
P2: more cases/profiles/media, equipment upgrades, career unlocks, voices, validated
AI-assisted authoring. No exterior environments, complex manipulation, combat,
advanced NPC AI, runtime provider dependencies, or procedural generator.

## Seven-day schedule

| Day | Deliverable / proposed files or systems | Acceptance | Verification | Risk / response |
|---|---|---|---|---|
| 1 | Graybox office and player; scenes/office, player scripts | Reach five station positions, collide, pause/resume | Manual movement/focus run; identify packaging prerequisites | Layout cost: one small room, no exterior |
| 2 | Five station entry paths and shared panels; UI/station scripts | Open/close each; movement blocked; readable placeholders | Entry/exit, Escape, mouse capture matrix | UI scope: reuse panels, no freeform props |
| 3 | Case Resource, three timed still feeds, evidence state | Seek/pause/bookmark; eight authored sources mapped; no auto-discovery | Media boundary/window checks and manual timeline review | Media production: storyboard first, limited keyframes |
| 4 | Phone, files/photos, evidence board, recipes | Follow-up reachable; transcript parity; three deductions | Prerequisite tests and fresh-player partial solve | Narrative unfairness: revise footage/text before polish |
| 5 | Report, deterministic scoring, rewards, save/load | Full solve and weak report; reload; reward once across restart | Rule/save tests and complete playthrough | Persistence: validated snapshots and assignment receipts |
| 6 | Selective noir art/audio; VISUAL_BIBLE asset list | P0 complete; clear evidence; target-laptop sustained run | Fresh-player solve, readability and frame-time observations | Realism cost: prioritize desk/stations, simplify rain/materials |
| 7 | Regression, docs, Windows package | Fresh launch, full solve, weak report, reload/restart all pass | Exported-build manual matrix and final rule checks | Missing export prerequisites: resolve separately with authorization; disclose unresolved delivery issues |

Keep a playable office scene every day. Preserve EnvironmentCheck. Create only
files with implemented responsibilities; no empty architecture hierarchy. Future
project entry changes belong to implementation, not this update. If behind, cut P1,
voices, decorative props, and UI animation before touching the complete case loop.

## Verification plan and actual status

Automate IDs, condition reachability, feed/frame bounds, bookmark eligibility,
accepted/rejected links, report weights/support, reward thresholds/receipts, allowed
transitions, save round-trip, corrupt input, and revision mismatch. Use dependency-free
headless GDScript checks for important rules.

Manually test movement, station detection, focus, readable documents, synchronized
CCTV seeking, recording transcripts, dialogue cancellation/replay, full and partial
reports, repeated transitions, restart/load, and audio cleanup. A fresh player must
be able to solve without developer explanation. Record confusion and completion time.
Measure sustained performance at existing 960x540 on UHD 620 with CCTV/UI active;
target stable 30 FPS, not a verified result. No engine/environment verification,
gameplay tests, asset generation, or performance measurements were run for this update.

## Course compliance and risks

Retain Godot 4.7.2 Standard/GDScript, Blender 5.2.4 LTS, Compatibility renderer,
existing setup records, and architecture principles: cohesion, low coupling, typed
states, composition, explicit side effects, and testable calculations. No new dependencies.

Previously reviewed README, setup, decisions, project configuration, and technical
scene remain the evidence base. rules.txt, software_project_architecture_playbook.md,
lec2-5.pptx, and sample.zip were unavailable during repository inspection. Do not invent
their requirements. Course compliance remains provisional; no reviewed requirement
mandates Scala, React, PostgreSQL, APIMessage, IO, or a backend.

Main risks: realistic art exceeding integrated-GPU budget; footage failing to prove
claims; clock ambiguity; inaccessible small monitor text; modal input/audio leaks;
save/reward duplication; unavailable export templates. Mitigate through authored
stills, explicit clock metadata, enlarged station panels, central ownership, receipt
tests, and early packaging planning. Exact shot framing, asset sourcing, and UI text
size require implementation-time review. See VISUAL_BIBLE.md for production order.

No gameplay source, project.godot, or EnvironmentCheck changes are part of this task.
No installation, API calls, backend, generator, deletion, or commits. Stop after the
final documentation report for approval before implementation.

## Milestone delivered

The first playable office foundation now exists in `scenes/game/DetectiveOffice.tscn`
with `scripts/detective_office.gd` and `scripts/detective_player.gd`. It includes
procedural office geometry, first-person movement, collision, camera ray interaction,
five station panels, CASE 001 evidence progression, deductions, and report result.
The scene can be run with F6 while the development fixture remains the F5 entry point.