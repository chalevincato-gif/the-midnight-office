# Midnight Office environment pass

## Audit

The repository contains 13 editable Blender files, 18 GLBs, 180 raster textures, 13 SVGs, 23 WAVs, two MP3s and 12 Godot scenes. The launch scene inherits the original office shell, simple collision shapes, five furniture and environment exports, and first-person player. The desk, chair, mug, cabinet drawers, handset, archive book and CRT retain their existing anomaly anchors.

| Asset group | Findings and reuse |
| --- | --- |
| Office shell and finishes | The cozy office and integration GLBs provide the room, timber, plaster, rugs, fitted cabinets and skyline. Their editable Blender sources remain paired with the exports. The older office shell, hero-props export and axis fixture remain available as references. |
| Furniture and paper | The desk, CCTV and archive packs combine existing project artwork with credited CC0 Poly Haven models and textures. The new table note, calendar, key hook, cabinet tabs, lamp hardware and cloth shapes are editable Godot geometry. |
| Character and audio | The local detective rig derives from the existing Tencent HY-3D model. The original case uses the rig for the player and staff. The late-night radio reuses the existing Tencent MiniMax Music instrumental. The archived Tencent speech clip belongs to the Maintenance PA. The rain, room tone, kettle, clock and exterior rumble reuse the bundled locally synthesized sounds. |
| Lighting and camera | Before screenshots used the existing player camera in the reception, investigation, monitoring, lounge, archive and two window views. The baseline showed blank CRTs, a window view dominated by close building faces, and dark transitions between strong task lights. |

See [asset provenance](ASSET_SOURCES.md) and the [TokenHub audit](TENCENT_USAGE_AUDIT.md). The prior issuance record did not establish coverage for an environment model. This pass made no Tencent API requests and consumed no new class allocation.

## Changes

- The reception has a brass night-office plaque and a spare key. The investigation area has a calendar, a handover note on the working folio, and warmer desk lighting. The lounge has a folded throw and a kettle on its existing table.
- The monitoring bay uses three phosphor-tinted standby pictures from the bundled surveillance artwork. A wall slate identifies the channels. The CRT anomaly still replaces the center screen and restores it afterward.
- The archive has labeled filing sections, a sorted stack on the reading table, and an advancing clock built around the existing bezel.
- The window now looks out across a wet street, lit storefronts and apartments, rooftop setbacks, and the existing skyline at a greater distance. Rain, the original timber sill and a pair of pleated curtains frame the view. A passing vehicle and two light pools use small meshes and shaders.
- **F** operates the radio, warms and pours the kettle, or reads the handover note when aimed at it. **E** still reports anomalies. The master-volume slider now changes the sound mix using the existing saved value.
- Small lighting adjustments lift dark transitions and preserve the warm task lights against the cooler street. The office uses 2× MSAA. The pass adds no shadow-casting lights, reflection passes, city collision, or surveillance viewports.

## In-engine comparison

Captured at 960 × 540 in Compatibility with the same player-camera poses for the comparison pairs.

| View | Before | After |
| --- | --- | --- |
| Reception | [Before](screenshots/midnight-environment/before/01-reception.png) | [After](screenshots/midnight-environment/after/01-reception.png) |
| Investigation | [Before](screenshots/midnight-environment/before/02-investigation.png) | [After](screenshots/midnight-environment/after/02-investigation.png) |
| Monitoring | [Before](screenshots/midnight-environment/before/03-monitoring.png) | [After](screenshots/midnight-environment/after/03-monitoring.png) |
| Lounge | [Before](screenshots/midnight-environment/before/04-lounge.png) | [After](screenshots/midnight-environment/after/04-lounge.png) |
| Archive | [Before](screenshots/midnight-environment/before/05-archive.png) | [After](screenshots/midnight-environment/after/05-archive.png) |
| City window | [Before](screenshots/midnight-environment/before/06-window.png) | [After](screenshots/midnight-environment/after/06-window.png) |
| Angled window | [Before](screenshots/midnight-environment/before/07-window-angled.png) | [After](screenshots/midnight-environment/after/07-window-angled.png) |

[Archive clock close-up](screenshots/midnight-environment/after/08-archive-clock.png) · [Passing headlights](screenshots/midnight-environment/after/09-passing-lights.png)

## Verification

Intel UHD 620, Godot 4.7.2, Compatibility, 960 × 540. Each benchmark samples three seconds after a warm-up with VSync requested off and three anomalies active. These are short view samples on this machine.

| View | Before mean FPS | After mean FPS | After p95 frame time |
| --- | ---: | ---: | ---: |
| Main office | 106.1 | 143.9 | 7.9 ms |
| Lounge and desk | 140.0 | 144.9 | 7.6 ms |
| Archive | 145.0 | 144.9 | 7.7 ms |
| City window | — | 144.9 | 7.7 ms |

- The Godot shift playthrough passed all 14 anomaly variants, reach and restore checks, five deterministic seeds, practice, movement, scoring, penalties, pause, replay, offline persistence and both languages. It also exercised the new interactions with the F key, checked the moving clock, and verified the master-volume setting.
- The Godot account test passed registration, offline receipt persistence and reconnect, logout, and login. The HTTP and PostgreSQL suite passed identity, expiry, revocation, account isolation, collections, time and idempotent shift receipts against the isolated local fixture.
- The legacy CASE 001 rules and UI playthrough reported zero failures. The sandboxed headless engine emitted its root-certificate-store warning.
- The existing Windows EXE, PCK, source archive and demo still match their prior SHA-256 digests.

The CRT pictures are fixed standby images. Some inherited wall prints remain soft at close range. The existing courtyard walls still frame the view tightly from oblique angles.

## Files

- `scripts/midnight/office.gd`, `office_dressing.gd` and `courtyard.gd` compose the room, ambience, and exterior.
- `scripts/office_amenities.gd` and `scripts/office_audio.gd` expose the existing radio, kettle and audio cues to this mode.
- `assets/materials/midnight_facade.gdshader`, `midnight_courtyard_surface.gdshader` and `midnight_street_glow.gdshader` supply storefronts, street, sky and reflections.
- `ui/midnight_desk.gd` and `localization/midnight.*` provide localized instructions and prompts.
- `tests/midnight_playthrough.gd` covers the additions, and `tests/midnight_performance.gd` includes the city-window view.
