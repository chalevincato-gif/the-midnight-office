# Architecture decisions

## Accepted for Phase 0
- Godot 4.7.2 Standard and GDScript: small native engine workflow without .NET dependencies.
- Compatibility renderer: conservative support for integrated graphics.
- Windows desktop first, modest resizable window: low initial rendering cost.
- One self-contained development scene: verify rendering without implying game design.
- Blender available for external creation; source files belong in assets/blender.
- Git tracks scenes, scripts, source Blender files, exported game assets and documentation.
  Only generated caches, backup files and temporary output directories are ignored.
- Use high cohesion, low coupling, clear script responsibilities and composition.
  Prefer typed GDScript; avoid duplicated logic, unnecessary inheritance, global singletons
  and premature abstractions. Keep configuration separate from gameplay logic.
- Descriptive file names and organized assets. No third-party addons or dependencies.
- Scala, React, backend services and databases have no current requirement.

## Postponed at the end of Phase 0
Game genre, concept, story, mechanics, gameplay architecture, camera perspective,
visual direction and final asset pipeline remain undecided.
The verification camera is only a technical fixture.
Future requirements will determine scene ownership, UI, input, asset exchange formats,
naming refinements, testing strategy and export packaging.

## Phase 1 design baseline — 2026-11-23

The following supersede the relevant Phase 0 postponements as design decisions;
they do not indicate implemented gameplay.

- First-person case-based detective career simulator: DETECTIVE: CASEWORK.
- First playable: The Broken Display, one workshop, seven controlled interactions,
  two simple tools, one portrait witness, deductions, report, and reward demonstration.
- Prefer constrained manipulation over freeform physics for reliability and scope.
- One session owns mutable progress and transitions; begin without global autoloads.
- Trusted authored case definitions use typed Godot Resources; mutable session state
  is separate. Stable IDs bind content to scene interactions.
- JSON snapshots handle persistence; external generated drafts remain untrusted.
- Deterministic rule calculations validate evidence relationships and evaluate reports.
- Offline packaged content is authoritative. Future provider integration belongs at
  an authoring adapter/protected backend boundary, with no client credentials.
- Stylized realistic modular assets; Blender sources and GLB exports tracked together.
- Target stable 30 FPS at 960×540 on UHD 620, pending actual measurement.
- Preserve EnvironmentCheck as a fixture and retain the installed stack/renderer.
- Full course compliance remains provisional because requested rules, slides,
  playbook, and sample archive were not present.

See GAME_DESIGN.md, GAMEPLAY_ARCHITECTURE.md, CASE_DATA_DESIGN.md, and
IMPLEMENTATION_PLAN.md for rationale, scope, validation, risks, and deferred work.

## Final direction update - 2026-11-23

This section supersedes conflicting Phase 1 baseline choices above; earlier entries
are retained as decision history, not active scope.

- Cinematic realistic noir replaces stylized realism. One detective office replaces
  the playable workshop; no external MVP environments.
- Five stations: computer, telephone, filing cabinet, desk review, evidence board.
  Limited first-person walking connects information-driven investigation activities.
- Remove freeform/inspection prop manipulation and flashlight/evidence-camera tools
  from MVP scope. Station panels handle photographs, files, and evidence collection.
- The Broken Display remains the fictional first case, revised for three synchronized
  simulated CCTV feeds, documents, supplied photos, and authored telephone dialogue.
- Use timed 2D still sequences with explicit bookmark windows rather than live 3D
  surveillance or a new video pipeline. Eight evidence entries and three deductions.
- Retain session ownership, no initial autoloads, typed Resource definitions, JSON
  snapshots, pure validation/evaluation, explicit side effects, and offline content.
- Expand case definitions with feed timelines, coverage/clock metadata, recordings,
  transcripts, contact availability, and source-specific evidence discovery rules.
- Persistent assignment receipts prevent duplicate rewards across restart/revision.
- Concentrate asset detail on desk and stations; amber interior/cool blue window
  lighting and inexpensive rain treatment must respect UHD 620/Compatibility limits.
- Future AI remains a validated authoring/provider/backend boundary without runtime
  dependency or client credentials. No backend or API work for the first playable.
- Existing stack, project.godot, EnvironmentCheck, and setup evidence remain unchanged.
  Missing course references and unmeasured performance remain documented limitations.

Current specifications: GAME_DESIGN.md, GAMEPLAY_ARCHITECTURE.md,
CASE_DATA_DESIGN.md, IMPLEMENTATION_PLAN.md, and VISUAL_BIBLE.md. Implementation
awaits approval after this documentation update.

## First playable office milestone - 2026-11-23

- Added `scenes/game/DetectiveOffice.tscn` as a separate gameplay scene. The configured
  `project.godot` entry point and `scenes/dev/EnvironmentCheck.tscn` remain intact.
- Added typed player and office scripts using procedural geometry to establish a full
  connected office quickly. Five stations use camera ray detection and stable IDs.
- Movement reads WASD directly so this milestone does not require project configuration
  changes. Escape releases or closes the current interaction and left click recaptures.
- Station panels provide CASE 001 briefing, archive documents, CCTV event review,
  telephone transcript, evidence summary, deductions, and a report result.
- The first headless scene launch completed without script or parse errors. Godot still
  reports its known certificate-store and user-log directory warnings in the restricted
  execution environment. Visual quality, input feel, and sustained FPS remain manual
  checks on the target laptop.
## Milestone 3 decisions - 2026-11-23

- Preserve the procedural office layout and gameplay ownership while replacing the
  most visible furniture silhouettes with a Blender-authored GLB hero pack.
- Keep collision bodies in Godot so visual re-export cannot break station targeting.
- Use an ambient-plus-fill lighting budget compatible with Intel UHD 620 rather than
  relying on a single local lamp or expensive volumetric effects.
- Close the front boundary structurally and add a below-floor spawn recovery guard.
- Treat OpenGL frame captures as visual evidence. Sustained target-laptop FPS and
  manual movement feel still require a longer interactive test.
