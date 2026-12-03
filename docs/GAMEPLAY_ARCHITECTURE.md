# Gameplay architecture

## The Midnight Office 1.0

- `MidnightOffice.tscn` inherits the existing office layout, art, lights and player. Its mode controller runs the briefing, practice, shift, pause and results. The previous Casework scene retains its own controller.
- `scripts/midnight/shift.gd` owns the clock, score, streak, outcome and seeded schedule. The schedule selects one variant per physical prop. Higher levels increase the number of simultaneous changes and delay room hints.
- `scripts/midnight/anomalies.gd` binds the 14 stable IDs to predefined alternate transforms, visibility, lights and prop overlays. It snapshots rest state once, uses a nearby camera ray for reporting, and restores properties on report, completion or return to the menu.
- The menu, HUD and shift receipts reuse the language selector and fonts. Settings and totals use the existing alternating-slot local storage. Account shift receipts join the existing per-account retry queue. A cached signed-in account can queue shifts during an outage. The server validates the bearer token when a receipt is sent.
- The progress service owns `midnight_shift_events`. Its additive table initializer runs at startup. `RecordShiftMessage.plan` validates one receipt and inserts it idempotently by authenticated user and UUID. Statistics are derived from receipts in PostgreSQL. Legacy account, playtime and collection tables are preserved.

## Casework reference

The implemented Phase 2 case architecture and responsibilities are recorded in [Phase 2 Investigation](PHASE_2_INVESTIGATION.md).

## Phase 3 implementation

- `DetectiveOffice` owns the active station, camera lens transition, player control,
  and the physics ray that authorizes interaction on key press. It binds local
  motion and audio nodes to station and presenter signals.
- `OfficeStationMotion` separates the moving triangles of the approved imported
  furniture into local meshes at load. It drives prop tweens, CRT materials and
  the rain overlay. The room scene and collision resources are retained.
- `InvestigationPanel` handles station lifetime, Case Notes and reporting. Native
  station presenters own their temporary document, call, timeline, and board
  controls. Case Notes parks the current presenter and restores it on return.
  The panel retains the authored image resources for the active case so the
  station presenters share Godot's resource cache. It prepares the surveillance
  view at startup, pauses it when parked, and resets the transport on entry.
- `InvestigationSession` stores the exact clue IDs behind each established
  deduction. The board and its notebook references read those IDs. Recipe matching
  and scoring still use the existing session and evaluation entry points.

Current controls, verification and playtest instructions are in [Phase 3 Gameplay Polish](PHASE_3_GAMEPLAY_POLISH.md).

## Phase 1 design notes

Implementation milestone, 2026-11-23. Preserve Godot 4.7.2 Standard, typed GDScript,
Compatibility rendering, and the verified EnvironmentCheck fixture.

## Ownership and composition

GameRoot owns one office, player, CaseSession, UI, and local audio. CaseSession owns
mutable discoveries, dialogue, deductions, report, and career outcome. Definitions
are read-only. Office stations request actions through explicit references; UI
renders state and sends commands. Local signals announce changes. No autoload,
generic event bus, backend, or plugin is initially necessary.

Calculations/validation consume IDs, enums, numbers, and collections without scene
traversal. Loading, input, audio, rendering, and file writes are explicit side effects.
Reuse the office between cases; replace data and media rather than rebuilding rooms.

## Responsibilities and proposed interfaces

| Component | Responsibility / data | Dependencies and interface | Verification |
|---|---|---|---|
| Player | Limited walking, look, collision, sensitivity | Engine input map, character body; set_control_enabled | Manual walls, focus, mouse capture |
| Interaction detector | Reachable unobstructed station prompt | Camera ray/masks; get_target | Range and occlusion |
| Station component | Station ID/type and entry prompt | Session; open_station(id) | All five entry/exit paths |
| CaseSession | Lifecycle, active station, discovery ownership | Definition, state, presenters; start_case, record_evidence, submit_report | Invalid transitions, duplicates, full lifecycle |
| Media presenter | Three feeds, common timeline, play/pause/scrub/bookmark | Authored frame/time data; seek, bookmark | Boundary timestamps, seeking, capture eligibility |
| Desk/file presenter | Select case documents/photos; zoom/read | Case assets; open_document | Legibility, correct IDs, no accidental discovery |
| Telephone presenter | Incoming/outbound authored branches and transcripts | Statements/conditions; call_contact, choose_response | Unlocks, replay, cancel, transcript parity |
| Investigation rules | Conditions, connections, scoring, rewards | Definitions/snapshots; validate_connection, evaluate_report | Pure rule checks |
| Evidence board UI | Entries, relations, deductions | Session; connect_entries | Accepted/rejected recipes and focus |
| Report/UI | Briefing, report, results, pause, accessible panels | Session commands/notifications | Citation handling, movement suppression |
| Audio | Rain/room tone, phone, UI feedback | Local players; play/stop | No overlapping calls or leaked audio |
| Save service | Validated JSON snapshots under user:// | File boundary; save/load result | Round-trip, invalid input, failed writes |
| Career state | Balance, reputation, completion receipts | Pure reward function and persisted assignment ID | Thresholds and reward once |

These are responsibilities, not one mandatory script each. Share simple document
panels and station entry behavior. Do not build a media plugin framework, freeform
object inspector, or generic simulation system.

## Finite states and playback

Session phase enum: BRIEFING, INVESTIGATING, REPORTING, RESULTS.
Player mode enum: EXPLORE, STATION, MENU; active station uses a finite station enum.
Only the session authorizes changes. Pause is an overlay. One station is active at a
time; station mode releases mouse capture and blocks world movement/interactions.
Exiting or switching pauses footage/call playback and clears temporary UI focus.
Incoming calls are queued notifications, not timed mandatory interruptions.

All CCTV uses one case clock independent of wall time. Each feed maps timeline
positions to authored stills. A bookmark records evidence only inside its authored
observation window and on the matching feed. Seeking past a window never collects
it automatically. Playback completion alone is not evidence. Telephone discoveries
occur at explicit dialogue beats; replay is idempotent. No required event can be missed.

## Persistence and transitions

Save schema/case revision, discoveries, statement progress, deductions, hints, report
draft, optional feed cursor positions, player transform, phase, career, and completion
receipts. Reopen loaded investigations in safe exploration mode with playback paused;
never serialize Nodes or temporary panel state. Validate IDs, ranges, finite numbers,
and cross-references before applying. Explain malformed/incompatible saves and offer
restart without silently destroying a recoverable save.

Write and verify a temporary snapshot before replacing the active one; retain a prior
copy where feasible. Save reward and completion receipt together. Receipt keyed by
assignment ID persists across reloads, practice revisions, and case restarts. A future
repeat assignment needs a newly issued assignment ID, not a UI-generated reset.
Test failed writes and interruptions before claiming robust persistence.

## Reuse and testing

Reusable: office, player, station entry, media/document/phone presenters, evidence
board, conditions, evaluation, save format. Case-specific: media, profiles, statements,
truth, chronology, evidence windows, recipes, hints, and scoring criteria. New media
packs should require data/assets; genuinely new mechanics can require code.

Automate rules, IDs, media bounds, bookmark windows, prerequisites, scoring,
transitions, reward receipts, and save validation. Manually verify movement, station
focus, text/footage readability, timeline seeking, phone cancellation, transcripts,
full solve, weak report, restart/reload, and scene/audio cleanup. Fresh-player testing
checks fairness. Sustained laptop testing checks performance with a station open.
Target stable 30 FPS at existing 960x540 on UHD 620; not yet measured. Headless
checks cannot establish visual quality or GPU performance. No engine verification
or gameplay testing was repeated during this documentation update.
