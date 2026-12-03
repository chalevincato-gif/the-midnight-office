# The Midnight Office 1.3 development review

## Rendered shift review

The before and after runs used seed 7 at 960 × 540 on Godot 4.7.2 Compatibility with Intel UHD Graphics 620. A guided input replay used the game’s normal mouse, movement, lift controls and E key. It walked from G through 01, 02 and P0, then returned to G to file the shift. Both runs finished with five reports and zero strikes. The original run scored 702 and the final run scored 700 with slightly slower input timings. The replay used a known route, so its search time is unrepresentative of a new player.

- Maintenance advertised **NO POWER** beside the functioning shift lift. The lift now shows its floor, opens and closes before the scene swap, and displays its destination in transit. Maintenance’s return signs are distinct from the isolated relay at the workbench.
- The Yellow Halls anomaly looked like a purple board suspended below the lamp. It now changes the existing diffuser inside its frame.
- The Maintenance return flow looked like cyan blocks attached to the pipe. Small moving chevrons now give the flow a visible direction.
- The floating station ticket appeared nearly edge-on. It now rises forward and tilts into view.
- The report prompt still appeared after a floor was cleared. The HUD now directs the player to Lift 04 when a floor is clear, and explicitly calls for a return to G after the fifth report.
- Comparing individual variants exposed a shifted mug hanging off the coffee table and very small text in the CRT memo and relay card. The mug now moves along the tabletop, and both messages have clearer lettering. The archive shelf label gives players a reference when the handbook disappears.
- The longer Chinese briefing ran past the bottom of the viewport. The shorter briefing has room for the practice completion message.

## Anomaly quality

Each row was inspected at normal and active states with the report target in view. The rendered test uses E on each variant and checks points and restoration. The schedule regression also checks shared-target exclusion across 256 seeds.

| Floor | Anomaly | Cue and review |
| --- | --- | --- |
| G | `chair_turn` | The backrest swings across the normal desk-facing pose. |
| G | `supply_drawer` | The desk drawer protrudes and exposes its contents. |
| G | `mug_float` | The mug bobs well above the table. Shares the mug with the slide. |
| G | `mug_slide` | Corrected the landing point to the clear strip of tabletop. Shares the mug with the float. |
| G | `folder_float` | The tilted file separates from the desktop and casts a distinct silhouette. |
| G | `archive_drawer` | Papers and the open drawer break the cabinet’s flat front. |
| G | `book_missing` | The labelled handbook slot gives the absence a specific target. Shares the shelf target with the copy. |
| G | `book_double` | Two matching covers are visible in the labelled slot. Shares the shelf target with the missing variant. |
| G | `screen_memo` | Brighter, larger text separates the memo from the CRT feed. Shares channel 02 with the inverted feed. |
| G | `phone_hover` | The receiver lifts independently of the phone base. |
| G | `lamp_breathe` | The violet spill pulses on the lounge wall. |
| G | `board_memo` | A large new memo covers the centre of the existing board. |
| G | `review_giant` | The chair’s enlarged silhouette fills the surveillance aisle. |
| G | `archive_clerk` | The upside-down figure hangs visibly in front of the shelves. |
| G | `clock_reverse` | The second hand runs backwards. The clue rewards watching the dial for a moment. |
| G | `crt_inverted` | The upside-down red feed is distinct from its neighbouring screens. Shares channel 02 with the memo. |
| G | `rain_upward` | Brighter streaks rise across the window. Shares the window with the city pattern. |
| G | `city_pattern` | Magenta patterns replace the ordinary warm city windows. Shares the window with reversed rain. |
| 01 | `hall_wrong_turn` | The corridor plaque changes colour and shows an impossible B1 direction. |
| 01 | `hall_second_lift` | The extra doorway emerges from a blank wall and accepts an anomaly report. |
| 01 | `hall_violet_light` | The built-in diffuser turns violet and restores its original material after reporting. |
| 02 | `maintenance_return_flow` | Cyan chevrons move along the existing return conduit and establish the direction. |
| 02 | `maintenance_live_relay` | The lever throws and the isolated card becomes a larger two-line warning. |
| 02 | `maintenance_cart_float` | A visible gap opens below the trolley and its wheels bob. |
| P0 | `station_departures` | A full-board burgundy notice replaces the normal departure rows. |
| P0 | `station_ticket_float` | The paper rises away from the wall and bench with its face in view. |
| P0 | `station_open_dispatch` | The locked door swings away from the cabinet, making the change visible from the aisle. |

## Genuine in-game stills

| View | Before | After |
| --- | --- | --- |
| G · Detective Office | [Office](screenshots/refinement-1.3/before/01-G.png) | [Office](screenshots/refinement-1.3/after/01-G.png) |
| 01 · Yellow Halls | [Landing](screenshots/refinement-1.3/before/02-arrival-yellow.png) | [Landing](screenshots/refinement-1.3/after/02-arrival-yellow.png) |
| 02 · Maintenance | [Landing](screenshots/refinement-1.3/before/02-arrival-utility.png) | [Landing](screenshots/refinement-1.3/after/02-arrival-utility.png) |
| P0 · Marrow Fen Station | [Booking hall](screenshots/refinement-1.3/before/02-arrival-platform_0.png) | [Booking hall](screenshots/refinement-1.3/after/02-arrival-platform_0.png) |
| Lift sign and controls | [Maintenance controls](screenshots/refinement-1.3/before/05-lift-utility.png) | [Maintenance controls](screenshots/refinement-1.3/after/05-lift-utility.png) |
| Violet fixture | [Floating panel](screenshots/refinement-1.3/before/03-anomaly-hall_violet_light.png) | [Built-in diffuser](screenshots/refinement-1.3/after/03-anomaly-hall_violet_light.png) |
| Station ticket | [Ticket](screenshots/refinement-1.3/before/03-anomaly-station_ticket_float.png) | [Ticket](screenshots/refinement-1.3/after/03-anomaly-station_ticket_float.png) |
| Floor clear | [Report receipt](screenshots/refinement-1.3/before/04-receipt-hall_violet_light.png) | [Report receipt](screenshots/refinement-1.3/after/04-receipt-hall_violet_light.png) |
| Shift results | [Results](screenshots/refinement-1.3/before/06-results.png) | [Results](screenshots/refinement-1.3/after/06-results.png) |

Additional views

- [Lift opening](screenshots/refinement-1.3/after/lift-opening.png)
- [Destination in transit](screenshots/refinement-1.3/after/lift-in-transit.png)
- [Chinese briefing after practice](screenshots/refinement-1.3/after/zh_CN-TUTORIAL.png)
- [Chinese results layout](screenshots/refinement-1.3/after/zh_CN-RESULTS.png)
- [Corrected mug position](screenshots/refinement-1.3/after/mug_slide-active.png)
- [CRT memo lettering](screenshots/refinement-1.3/after/screen_memo-active.png)
- [Relay warning lettering](screenshots/refinement-1.3/after/maintenance_live_relay-active.png)
- [Empty handbook slot](screenshots/refinement-1.3/after/book_missing-active.png)

## Performance

Each sample measured three seconds after warm-up at the corresponding floor view, with VSync requested off. The two playable shifts were separate from these frame-time samples.

| Floor | Before mean FPS | Before p95 | Final mean FPS | Final p95 |
| --- | ---: | ---: | ---: | ---: |
| G | 85.9 | 14.7 ms | 145.3 | 8.6 ms |
| 01 | 145.5 | 8.3 ms | 145.3 | 8.7 ms |
| 02 | 145.5 | 8.2 ms | 145.5 | 8.4 ms |
| P0 | 145.6 | 8.1 ms | 145.5 | 8.1 ms |

The office view varied between rendered passes, including an intermediate 55.2 FPS sample. The final first landing produced a 51.0 ms frame during loading, under the transit screen. The headless travel regression kept one field scene resident at a time and observed the same audio and landing node counts on revisits. Godot’s static memory monitor on four returns to G ranged from 191,085,126 to 191,088,586 bytes.

## Verification

| Run | Result |
| --- | --- |
| Full rendered before and after route | Five correct reports, zero strikes and a physical return to G in both runs |
| Rendered anomaly and layout review | All 27 variants aimed at, reported with E, scored and reset. English and Chinese sheets fit at 960 × 540, including the briefing after practice. |
| Headless office and multi-location playthroughs | Office shift and practice, optional F interactions, 14 lift trips, 256 seeds, duplicate and false reports, three strikes, timeout, restart and offline saves |
| Original CASE 001 | Rules and playable flow reported zero failures |
| Original CASE 002 and CASE 003 | 68 and 72 checks passed respectively |
| Office hub and world polish | 46 and 59 checks passed respectively |
| Local Scala and PostgreSQL | Godot registration, offline restart, queued reports, reconnection, logout and login passed. Existing HTTP and persistence checks passed against the isolated database. |
| Existing release | Four existing artifact SHA-256 hashes still match their manifest |

The lift uses the existing drawer, connection and pin audio with different pitches. Shift ambience uses the existing office rain and room tone, corridor creaks, maintenance ventilation and transformer, and station track. The regression covers audio-node reuse and existing ambience routing. Perceptual listening and long rendered soak testing remain unmeasured. Some existing headless suites emit Windows root-certificate and shutdown resource diagnostics.

## Development files

- Lift and wayfinding across `scripts/expedition/service_lift.gd`, `scripts/expedition/expedition_flow.gd` and `scripts/expedition/expedition_level.gd`.
- Anomaly presentation and office interactions in `scripts/midnight/anomalies.gd`, `scripts/midnight/field_anomalies.gd`, `scripts/midnight/office.gd` and `scripts/midnight/office_dressing.gd`.
- Audio and bilingual UI in `scripts/office_audio.gd`, `ui/midnight_desk.gd` and `localization/midnight.csv`, with Godot’s regenerated `midnight.zh_CN.translation`.
- Coverage in `tests/midnight_multilocation.gd` and `tests/midnight_refinement_visual.gd` with its Godot UID.
- This review and the screenshots under `docs/screenshots/refinement-1.3`.

## Run the development build

Open the project in Godot 4.7.2 and press F5. Choose **Start Shift**, check the assigned floors at the top left, and aim at Lift 04 and press **E**. Walk with **WASD**, hold **Shift** to move faster, and aim and press **E** to report. After the fifth report, take Lift 04 back to G. **F** operates the office radio, kettle and handover note. Switch languages from **Settings**.

To repeat the rendered checks, run from the project root in PowerShell.

```powershell
$godot = 'D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --path . --resolution 960x540 --disable-vsync --script res://tests/midnight_refinement_visual.gd
& $godot --headless --path . --script res://tests/midnight_multilocation.gd
```
