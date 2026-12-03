# Living Office 1.1

`MidnightOffice.tscn` still inherits the detective office scene. The office controller composes the existing prop motion, dressing, courtyard, anomaly catalogue, and HUD. The shift still draws five reports, uses the existing score and streak rules, and saves through the current offline and account paths.

## What changed

- The window's existing shader now draws two layers of rain. Nearby buildings occasionally switch individual windows on and off, and moving headlights and taillights leave small pools of color on the wet street. The existing surveillance images get a slow, subtle raster sweep.
- The archive clock ticks forward from shortly before midnight. The surveillance shelf light occasionally dips softly. It is separate from the reportable lounge lamp.
- **F** turns the radio needle with a click, starts the kettle and its three steam wisps, and briefly lifts the handover note. The reticle and receipt distinguish an optional interaction from an anomaly finding. **E** and the rest of the controls retain their roles.

## New anomalies

| ID | What to look for |
| --- | --- |
| `clock_reverse` | The archive clock runs counterclockwise at twelve times its normal rate. |
| `crt_inverted` | Channel 02 flips its picture upside down, turns red, and develops a displaced scan band. |
| `rain_upward` | Brighter rain streaks climb the window toward the sky. |
| `city_pattern` | Nearby windows switch together between violet checkerboard patterns. |

The original 14 variants are still available. Selection now draws uniformly among distinct report targets, then selects a variant for each drawn target. This keeps a target with two variants from getting twice the opportunity of a single-variant target. The CRT variants share a target, as do both window variants. The seed determines the schedule. The animated clock reversal follows shift time and restores the advancing clock when reported or reset.

## Rendered inspection

[Normal CRT](screenshots/living-office/01-crt-standby.png) · [Inverted CRT](screenshots/living-office/02-crt-inverted.png) · [Normal rain](screenshots/living-office/03-rain-normal.png) · [Upward rain](screenshots/living-office/04-rain-upward.png) · [Synchronized city lights](screenshots/living-office/05-city-synchronized.png) · [Clock frame one](screenshots/living-office/06-clock-reverse-a.png) · [Clock frame two](screenshots/living-office/07-clock-reverse-b.png) · [Kettle steam](screenshots/living-office/08-kettle-steam.png)

The CRTs animate existing still artwork. The glass shader depicts the rain in two layers, and the city pattern affects the nearby façades. This keeps the new effects visible through the window while limiting the rendering work.

## Verification

- The Godot playthrough passed all 18 variants, E reporting and reset for the four new effects, restart and conflict checks, 256 seeded schedules, scoring, streaks, practice, replay, both languages, local save reload, and the new F feedback.
- The Godot account test passed registration, offline receipt persistence through restart, reconnect and sync, logout, and login. The existing HTTP and PostgreSQL integration tests passed against the isolated fixture.
- The legacy CASE 001 rules and playthrough reported zero failures. The existing scripted walkthrough also completed two shifts in headless mode. The legacy scene and the walkthrough emitted Godot resource warnings at shutdown.
- The final rendered game produced no shader or script errors during the visual inspection or benchmark.

The benchmark used the same eight poses and the same three original active anomalies before and after. It sampled three seconds per view after a warm-up at 960 × 540 in Compatibility on Intel UHD Graphics 620. The clustering around 145 FPS limits conclusions about maximum throughput.

| View | Before mean FPS | Final mean FPS | Final p95 frame time |
| --- | ---: | ---: | ---: |
| Reception | 83.6 | 145.0 | 7.5 ms |
| Investigation | 97.2 | 144.9 | 7.7 ms |
| Surveillance | 95.7 | 144.9 | 7.7 ms |
| Lounge | 83.3 | 144.9 | 7.7 ms |
| Archive | 144.9 | 144.9 | 8.1 ms |
| City window | 144.9 | 145.0 | 7.9 ms |
| Angled window | 144.9 | 144.9 | 8.1 ms |
| Archive clock | 145.0 | 145.0 | 7.8 ms |

## Files modified

- `scripts/midnight/office.gd`, `anomalies.gd`, `shift.gd`, `office_dressing.gd`, and `courtyard.gd` integrate ambient effects, report targets and selection.
- `scripts/office_station_motion.gd` exposes the existing glass mesh. `scripts/office_amenities.gd` adds the radio needle for Midnight Office.
- `assets/materials/window_rain.gdshader`, `cctv_raster.gdshader`, and `midnight_facade.gdshader` render the rain, display and city effects.
- `ui/midnight_desk.gd` and `localization/midnight.csv` with its Godot translation resource cover prompts and report feedback.
- `tests/midnight_playthrough.gd`, `tests/midnight_performance.gd`, and `tests/record_midnight_demo.gd` exercise the larger catalogue, measure eight camera views, and retain the existing scripted walkthrough route.

The pass uses the existing Blender exports, scenes, textures, and audio. The new effects are authored with shaders and small meshes. Tencent API requests and paid asset usage were both zero.
