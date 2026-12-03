# Project setup

Verified 2026-11-23 in D:/GameDev/Projects/game-prototype.
The directory was empty; no existing files or Git history were overwritten.

## Software
- Godot: 4.7.2.stable.official.ed1daf0bf, Standard build (version has no mono marker).
- Executable: D:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe
- Blender: D:/Blender/blender.exe, 5.2.4 LTS, cd5dc428cce1.
- Git: 2.55.0.windows.3; existing user.name and user.email are configured.
- Godot and Blender were located outside PATH. No PATH or global configuration changes made.
- Requested Godot version was 4.x; installed 4.7.2 satisfies it. No upgrades performed.

## Configuration
Game Prototype; main scene res://scenes/dev/EnvironmentCheck.tscn.
Compatibility/OpenGL renderer; 960 x 540 window, default resizable windowed behavior.
3D primitive meshes, simple rough materials, one light without shadows.
No textures, scripts, autoloads, plugins, physics bodies or gameplay.
Designed conservatively for the specified 16 GB RAM laptop; graphics runtime identified Intel UHD Graphics 620.
No export presets or export templates configured yet.

## Verification
Commands used with the actual executable above:
- --version
- --headless --path . --editor --import --quit
- --headless --path . --quit-after 10
- --path . --quit-after 60
Also: git --version, git status --short, git config --get user.name,
git config --get user.email, git check-ignore .godot/verification/probe.

Initial import exposed a UTF-8 BOM scene parse error; files were rewritten without BOM.
Final import and headless startup exited 0 with no scene/resource/script errors.
Graphics startup initialized OpenGL 3.3 Compatibility on Intel UHD Graphics 620.
No GDScript exists, so script compilation has no source to check.

## Limitations
Restricted execution initially prevented normal user cache/settings writes.
For final checks only, process-local APPDATA and LOCALAPPDATA were redirected under
.godot/verification (ignored). Windows environment settings were not changed.
Godot still reports Failed to read the root certificate store. This is unrelated to
scene parsing but means checks are not entirely diagnostic-free.
Visual composition, material appearance, interactive Editor use and sustained FPS
have not been manually verified. Run F5 on the laptop to complete those checks.
No testing framework, software installation, assets or Blender models were added.
