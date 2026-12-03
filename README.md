# THE MIDNIGHT OFFICE 1.0

The office is open. It should be empty. Spend a night shift looking for things that have changed, from a misplaced handbook to a coffee cup with ambitions.

## Play

Open `TheMidnightOffice.exe` in `submission/The-Midnight-Office-1.0-Windows`. Keep `TheMidnightOffice.pck` beside it. The game opens at 960 × 540 using Godot’s Compatibility renderer. Start a shift from the menu to see the briefing and practice on the floating mug.

- **WASD** moves, **mouse** looks and **Shift** moves faster.
- Aim at a reachable object and press **E** to report it. The reticle changes when an object is in range. An empty-air report prompts you to move closer.
- Find five anomalies in 4½ minutes. Each correct report earns 100 points plus up to 30 for speed and another 15 per consecutive correct report after the first. A false report costs 30 points. Three false reports end the shift.
- **Esc** pauses. Use **Settings** to change volume, mouse sensitivity or language. The results sheet offers an immediate replay. Cleared shifts increase difficulty by delaying room hints and allowing more active anomalies.

Statistics and settings save locally. For optional cloud-free account sync with a local PostgreSQL server, open **Settings → Account**. A signed-in account queues completed shifts during an outage and sends them when the backend is reachable. Guest shifts remain in this device’s totals.

简体中文可在 **设置** 中切换。使用 **WASD** 移动、鼠标观察、**Shift** 快走、**E** 上报、**Esc** 暂停。在四分半钟内上报五处异常。误报三次即结束值班。无需登录即可游玩，成绩保存在本机。

## Open the source

1. Open `project.godot` in **Godot 4.7.2 Standard** and let it finish importing. Press **F5**.
2. For an optional local account server, use **Java 21**, **sbt** and **PostgreSQL**. Follow the backend README and create your local environment file from `backend/.env.example`. [Backend setup](backend/README.md)
3. The source includes the office and rig Blender files and their exported runtime models. The original Casework scene remains available in the editor by opening `scenes/game/DetectiveOffice.tscn` and pressing **F6**. [Asset credits](docs/ASSET_SOURCES.md) · [Font licence](assets/fonts/OFL-NotoSansSC.txt)

To reproduce an anomaly order, launch the game with `-- --seed=19151`. A replay advances the seed. The release uses a standard Windows Desktop preset and Godot 4.7.2 Windows release export templates.

## Verify

```powershell
& $godot --headless --path . --script res://tests/midnight_playthrough.gd
& $godot --headless --path . --script res://tests/midnight_account_sync.gd
& $godot --path . --resolution 960x540 --script res://tests/midnight_performance.gd
```

Set `$godot` to the Godot console executable. The account test needs the local backend running. From `backend`, run `sbt compile test` and the PostgreSQL integration test in `tests/verify_backend.py` against a disposable database. See the release verification report for measured results. [Architecture](docs/GAMEPLAY_ARCHITECTURE.md) · [TokenHub audit](docs/TENCENT_USAGE_AUDIT.md)

## GitHub source backup

Release packages and gameplay videos in submission/ stay local and are excluded from Git. Build outputs, editor caches, and local secrets are also excluded. Open project.godot to run the source; prebuilt executables can be uploaded separately as GitHub Release assets.

