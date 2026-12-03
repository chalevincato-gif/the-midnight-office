# Visual bible and asset production list

Final direction, 2026-11-23. Production specification and first playable implementation record.

## Look and readability

Cinematic realistic noir with believable scale and selected detailed props.
Charcoal walls (#242527), dark brown wood (#38291F), amber desk accents (#D49A54),
and cool blue window accents (#526D8A) guide the palette, not final calibrated values.
Use dark wood, leather, glass, and restrained metal. Roughness variation supplies
realism; avoid uniformly glossy surfaces. Warm task lighting frames the desk while
cool exterior light silhouettes the office. Rainy windows suggest an unseen city.

Concentrate geometry/texture detail on desk, monitor, telephone, files, and board.
Background furniture stays simple. Keep walking routes clear. No pitch-black clues,
mandatory flicker, motion blur, or color-only evidence distinctions. Offer enlarged
station panels; cinematic framing must not make documents or CCTV unreadable.
UI uses restrained typography, thin dividers, neutral labels, and amber selection.

## Rendering and production constraints

Compatibility/UHD 620 baseline: start with simple lights and few materials; introduce
limited shadows only after profiling. Suggest rain with a small window overlay or
animated texture and sound; avoid volumetric fog, heavy transparency, live 3D CCTV,
and costly reflections. Use approximate glass/metal finishes where sufficient.
Target stable 30 FPS at existing 960x540, pending actual measurement.

Model in Blender with consistent scale, applied transforms, named objects, useful
pivots, and simple collision proxies. Keep .blend in assets/blender, GLB in
assets/models, and wrap imports in gameplay scenes. Use snake_case asset names and
stable evidence IDs independent of paths. Check scale, collision, material import,
and clue readability after export. Begin with modest shared texture sets; increase
resolution only for visible close-up benefit.

Record every acquired/generated asset's source, creator, license, attribution,
modification, and AI provenance in a future ASSET_SOURCES.md. Select consistent
licensed references; selective AI portraits/photos are optional, never authoritative
story logic. Do not generate assets during the documentation phase.

## Asset production list

| Priority | Asset group | Minimum production scope / acceptance |
|---|---|---|
| P0 | Office shell | One floor/wall/ceiling kit, door and rainy window; clear five-station route |
| P0 | Desk/computer | One desk, monitor, keyboard/mouse, chair; screen opens readable UI |
| P0 | Telephone | One recognizable desk phone; incoming/outbound interaction prompt |
| P0 | Storage | One filing cabinet and case-folder prop; no simulated paper physics |
| P0 | Evidence board | One board frame/backing; UI cards/links rather than individual physics pins |
| P0 | Desk review set | Folder, photograph/paper surfaces, warm lamp; selectable review station |
| P0 | CCTV pack | Three distinct viewpoints; budget 9-12 stills including four key action beats, coverage labels, shared timestamps; no exterior playable scene |
| P0 | Case evidence | Incident report, latch photo, repair request, eight journal cards/thumbnails, witness profile and transcript |
| P0 | UI pack | Briefing, file/photo viewer, CCTV controls, call panel, board, report/results, pause/save feedback; shared typography/icons |
| P0 | Audio cues | Phone ring, confirm/click, low room/rain loop; transcript supports unvoiced witness |
| P0 | Materials | Reusable charcoal paint, dark wood, leather, metal, glass, paper |
| P1 | Atmosphere | Subtle rain animation, richer room tone, restrained light/shadow refinement |
| P1 | Dressing | A few books, blinds, clock, and office accessories consistent with palette |
| P2 | Expansion | Additional portraits, footage packs, voice acting, upgrade props |

Production order: graybox stations and readable UI -> evidence storyboard and case
media -> hero desk/phone/board -> materials/lighting -> optional dressing/atmosphere.
Reuse camera compositions and frames; every key action must visibly prove its claim.
No requirement to model surveillance locations: stills can be composed from coherent
licensed imagery or later minimal offline staging, without adding playable scenes.

## First playable implementation

The first milestone uses procedural BoxMesh geometry and shared StandardMaterial3D
materials for the office shell, desk, monitor, phone, board, cabinets, bookshelves,
sofa, coffee table, window, door, and lighting. This gives the layout and station
composition immediate reviewability while preserving a path to selected Blender
hero assets. No external geometry or paid generated assets were added.
## Milestone 3 implementation record

- Added a continuous front boundary so the original entrance gap cannot become an
  escape route. Existing floor and perimeter bodies remain aligned to the visible room.
- Added player recovery when the body drops below y = -2.0, returning to the office spawn.
  This is a last-resort recovery layer behind the corrected wall/floor collision.
- Rebalanced Compatibility lighting with higher ambient energy, Filmic tonemapping,
  four low-cost fill lights, warm desk light, and cool window light. Wall materials
  receive a small emission response so darker corners remain readable.
- Generated `assets/models/office_hero_props.glb` from the Blender source script and
  integrated it into the existing scene. Procedural collision bodies and station IDs
  remain owned by the Godot office script.
- Captured OpenGL output at the required viewpoints under `docs/screenshots/`.
  Captures are evidence of the renderer output, not a substitute for a target-laptop
  visual playtest.
