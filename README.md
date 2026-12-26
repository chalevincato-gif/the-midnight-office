# The Midnight Office

An after-hours detective game built in Godot. A telephone rings in an empty office. Downstairs the maintenance gauges have moved. Your job is to work out which details belong, file five reports and get back to the desk before the shift ends.

![The office telephone](docs/screenshots/refinement-3.3/office-phone.png)

## Play a shift

Read the briefing at **Detective Office (G)**. Take the service lift to **Yellow Halls (01)**, **Maintenance (02)** and **Platform 0 (P0)** as assigned. Check familiar objects from different angles, aim at a suspicious detail and press **E** within reach. A duplicate report counts as a mistake. Once you have five, return to G to file the shift.

| Input | Action |
| --- | --- |
| WASD, mouse, Shift | Move, look, run |
| E | Report an anomaly |
| F | Use a nearby amenity |
| V | Switch between first and third person |
| Esc | Pause or go back |

Standard Shift gives you 270 seconds and three strikes. Full Circuit includes all four locations. Precision raises the cost of mistakes and ends on the second strike. Extended gives you seven minutes. Daily Challenge repeats the day's assignment. Office Shift keeps the investigation on G. Settings supports English and Simplified Chinese.

![Yellow Halls](docs/screenshots/refinement-3.3/yellow-halls.png)
![Station platform](docs/screenshots/refinement-3.3/station-en.png)

## Run locally

Import `project.godot` in **Godot 4.7.2 Standard**, wait for the first import and press **F5**. The entry scene is `scenes/game/MidnightOffice.tscn`. The exported GLBs are included. Blender is only needed to edit the models. The earlier CASE 001–003 investigations remain in the source.

Guest play saves locally. Signed-in play queues shift receipts during outages, keeps them across restarts and retries when the server comes back. Keep the same account to recover server statistics. Guest history stays local.

### Optional account server

Install Java 21 and sbt. From PowerShell at the project root, configure a local PostgreSQL database using the included Compose file.

```powershell
cd backend
Copy-Item .env.example .env
notepad .env
docker compose up -d
.\start.ps1
```

Choose a local password before starting Compose. For a native installation, create a database owned by the configured role and match the port in `.env`. Startup initializes the tables. Check `http://127.0.0.1:8084/health`, then use the game's account panel. See [backend setup](backend/README.md) for native PostgreSQL and verification.

## How a shift reaches the database

Godot scenes and GDScript handle investigation, movement, the lift, UI and local state. The shift rules live in [shift.gd](scripts/midnight/shift.gd). [backend_client.gd](scripts/backend/backend_client.gd) sends JSON and the session token. The Scala 3 server runs three modules in one process.

| Module | Responsibility |
| --- | --- |
| identity | Accounts, password verification, session tokens and revocation |
| progress | Letters, items, play time, shift receipts and player statistics |
| system | API registration, configuration and PostgreSQL transactions |

`POST /api/recordshift` resolves the account from the session. `RecordShiftMessage.plan` checks the contract and calls `ShiftEventsTable.insert`. A unique pair of account and event IDs prevents retries from inflating statistics. Cats Effect IO sequences the write and statistics query in one transaction. [API contracts](docs/API_CONTRACTS.md) · [Database schema](docs/DATABASE_SCHEMA.md)

## Art, sound and compatibility

Editable Blender scenes and exported models share the same room layouts. Godot combines spatial ambience, prerecorded surveillance clips and bilingual announcements. The project uses generated character and prop models, voice lines and music alongside authored assets. [Asset sources](docs/ASSET_SOURCES.md) · [CCTV credits](docs/CCTV_RECORDING_CREDITS.md) · [Font license](assets/fonts/OFL-NotoSansSC.txt)

The Windows build uses Godot's Compatibility renderer. A rendered patrol completed at 960 × 540 on Intel UHD 620. The first camera change and lift transitions can hitch. Automated exits sometimes report retained objects. Account sync targets a local server, and the server validates score ranges from summaries.

## Showcase

The three-minute narrated patrol follows a full shift from briefing to filing. The video and Windows package are separate release assets. Keep the executable and PCK together.
