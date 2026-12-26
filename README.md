<div align="center">

# THE MIDNIGHT OFFICE

*The last train left at 02:17. Someone is still stamping tickets.*

Investigate four floors after hours. Find five anomalies, ride Lift 04 back to the detective office, and file your report before time runs out.

![Godot 4.7](https://img.shields.io/badge/Godot-4.7-584032?style=flat-square)
![GDScript](https://img.shields.io/badge/GDScript-292829?style=flat-square)
![Scala 3](https://img.shields.io/badge/Scala-3-584032?style=flat-square)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-B69862?style=flat-square&logoColor=black)

![The telephone on the detective’s desk in the Detective Office](docs/images/readme/office.png)

**Detective Office · G** &nbsp; / &nbsp; The shift begins and ends here.

</div>

## Taking the night shift

Read the briefing, learn the rooms, then look for the detail that changed. Switch to **first person** to inspect an object or pull back to **third person** to check the space around it. Get close before reporting. A second report on the same anomaly costs a strike.

| Yellow Halls · 01 | Maintenance · 02 |
| --- | --- |
| ![The corridors of Yellow Halls](docs/images/readme/halls.png) | ![The equipment room on the Maintenance floor](docs/images/readme/maintenance.png) |
| **Marrow Fen Station · Platform 0** | **Investigation · Wrong turn** |
| ![Marrow Fen railway station](docs/images/readme/station.png) | ![First-person view of the wrong-turn anomaly in Yellow Halls](docs/images/readme/anomaly.png) |
| **Lift 04 · Between floors** | **Shift results · Back at the desk** |
| ![Inside the service lift](docs/images/readme/lift.png) | ![The filed shift report and final score](docs/images/readme/results.png) |

The catalogue contains **27 anomalies**. Talk to staff, listen for the machinery in Maintenance and follow the train sounds across the platform. Spatial audio changes with your position. Switch between English and Simplified Chinese in Settings.

### Five shift contracts

| Contract | Assignment |
| --- | --- |
| Standard Shift | Find five anomalies in 4½ minutes. Three strikes end the shift. |
| Full Circuit | Investigate all four floors in one run. |
| Precision | Gain more per discovery and lose more per mistake. Two strikes end the shift. |
| Extended | Take seven minutes to investigate. |
| Daily Challenge | Replay the same assignment throughout the day. |

**Office Shift** keeps the investigation on G. The earlier CASE 001–003 investigations also remain in the source.

**Controls** · WASD to move, mouse to look, Shift to run, **E** to report, **F** to use an amenity, **V** to change perspective and **Esc** to pause.

## Three-minute gameplay presentation

The narrated patrol follows one assignment from the briefing through the lift journeys to the final report. The video is held separately from the source while redistribution rights are reviewed.

## How a shift survives a lost connection

Godot runs the patrol locally. [Shift rules](scripts/midnight/shift.gd) determine the assignment, timing and scoring. Guest history stays on the device. For signed-in players, a pending report survives a restart and retries when the server returns.

The [Godot client](scripts/backend/backend_client.gd) sends JSON and a session token to a single Scala 3 application. Three service modules share a PostgreSQL database.

| Module | Responsibility |
| --- | --- |
| Identity | Verify passwords, issue and revoke sessions, resolve the player from a token |
| Progress | Record letters, items, play time and shifts, then aggregate player statistics |
| System | Register API operations, configure connections and manage transactions |

For example, **POST /api/recordshift** authenticates the session before the router builds [RecordShiftMessage](backend/src/main/scala/services/progress/api/RecordShiftMessage.scala). Its `plan` method checks the reported score against the contract. Cats Effect sequences the insert and statistics query in one transaction. A unique player and event ID pair prevents a retry from counting the same shift twice.

## Project layout

```text
project.godot          Godot entry point
scenes/                Playable scenes and character composition
scripts/               Gameplay, anomaly schedules, lift travel and account sync
ui/                    Briefings, settings, account panel and results
localization/          English and Simplified Chinese text
resources/             Case data
assets/                Font and shaders in this checkout
backend/src/main/scala/
    routes/            HTTP dispatch and health check
    services/          identity, progress and system
tests/                 Godot gameplay and persistence checks
```

## Run locally

**Source preview.** This checkout omits runtime models, textures, sound and video pending clearance. Playing requires the complete asset set. The optional account server runs independently.

With the assets in place, import `project.godot` in **Godot 4.7.2 Standard**, let the initial import finish and press **F5**. The main scene is `scenes/game/MidnightOffice.tscn`. Blender is needed only to edit the original models. Keep the Windows executable and PCK together when running an exported build.

### Optional account server

Install Java 21 and sbt. From PowerShell at the project root, configure a local PostgreSQL database using the included Compose file.

```powershell
cd backend
Copy-Item .env.example .env
notepad .env
docker compose up -d
.\start.ps1
```

Set a local password in the editor, save and close it before starting Compose. For a native installation, create a database owned by the configured role and match the port in `.env`. Startup initializes the tables. Check `http://127.0.0.1:8084/health`, then use the game's account panel. See [backend setup](backend/README.md) for native PostgreSQL and verification.

### Compatibility

The Windows build uses Godot's Compatibility renderer. A rendered patrol completed at 960 Ã— 540 on Intel UHD 620. The first camera change and lift transitions can hitch. Automated exits sometimes report retained objects. Account sync targets a local server, and the server validates score ranges from summaries.

## Credits and licensing

The office combines authored Blender environments with generated characters and props. The sound design uses spatial ambience, generated voice lines and music, bilingual announcements and prerecorded CCTV footage. The [asset credits](docs/ASSET_SOURCES.md) describe the full development project, including material withheld from this checkout.

The [Noto Sans SC license](assets/fonts/OFL-NotoSansSC.txt) accompanies the font. The original project retains separate CCTV recording credits. Redistribution of the game media and showcase remains under review.
