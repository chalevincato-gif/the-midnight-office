"""Stage the academic Windows submission without editing the development tree."""
import argparse
import hashlib
import shutil
import subprocess
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / ".godot" / "release-kit"
OUTPUT = ROOT / "build" / "Casework-1.0.0"
ZIP_PATH = OUTPUT.parent / "Detective-Casework-1.0.0-submission.zip"
SOURCE_FOLDERS = ("assets", "scenes", "scripts", "resources", "ui", "localization", "tests")
DOCUMENTS = ("README.md", "docs/PASS_18_RELEASE.md", "docs/KNOWN_ISSUES.md",
             "docs/ASSET_SOURCES.md", "docs/CCTV_RECORDING_CREDITS.md", "docs/TERMINOLOGY_ZH_CN.md",
             "docs/PASS_14_PASSAGE_LEDGER.md", "docs/PASS_15_PLATFORM_ZERO.md",
             "docs/PASS_16_OFFICE_HUB.md", "docs/PASS_17_WORLD_POLISH.md")
START_HERE = """DETECTIVE: CASEWORK 1.0.0 · Windows x86-64

Extract the entire ZIP. Launch Windows/Casework.exe.
Keep Windows/Casework.pck next to the executable.

WASD to move, E to interact, V to change perspective, and Esc for settings.
To play in Simplified Chinese, choose 简体中文 under Language in Office settings.

Open Source/project.godot with Godot 4.7.2 Standard to inspect the source.
See Documentation/README.md for controls and Documentation/PASS_18_RELEASE.md for verification.
"""


def included(path):
    relative = path.relative_to(ROOT).as_posix()
    parts = path.relative_to(ROOT).parts
    return not (
        any(part in (".godot", ".git", "__pycache__", ".venv", ".aws", ".codex") for part in parts)
        or relative.startswith("assets/characters/detective/source/")
        or path.name in (".gitkeep", ".env")
        or path.suffix.lower() in (".log", ".pem", ".key", ".tmp", ".bak", ".pyc")
    )


def source_files():
    for filename in ("project.godot", "export_presets.cfg", ".gitignore", *DOCUMENTS):
        if (ROOT / filename).is_file():
            yield ROOT / filename
    for folder in SOURCE_FOLDERS:
        for path in sorted((ROOT / folder).rglob("*")):
            if path.is_file() and included(path):
                yield path


def build(engine):
    template = WORK / "windows_release_x86_64.exe"
    if not template.is_file():
        raise SystemExit("The official Godot 4.7.2 Windows release template is required.")
    project = WORK / "export-project"
    project.mkdir(parents=True, exist_ok=True)
    for source in source_files():
        if source.parts[len(ROOT.parts)] in ("tests", "docs"):
            continue
        if source.relative_to(ROOT).as_posix().startswith("assets/blender/"):
            continue
        target = project / source.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
    preset = (project / "export_presets.cfg").read_text(encoding="utf-8")
    preset = preset.replace('custom_template/release=""', f'custom_template/release="{template.as_posix()}"')
    (project / "export_presets.cfg").write_text(preset, encoding="utf-8")
    executable = OUTPUT / "Windows" / "Casework.exe"
    executable.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([engine, "--headless", "--path", str(project), "--editor", "--import", "--quit",
                    "--log-file", str(WORK / "export-import.log")], check=True)
    subprocess.run([engine, "--headless", "--path", str(project), "--export-release", "Windows Desktop",
                    str(executable), "--log-file", str(WORK / "export-release.log")], check=True)
    if not executable.is_file() or not executable.with_suffix(".pck").is_file():
        raise SystemExit("The Windows export did not produce both executable and PCK.")
    print(executable)


def archive():
    windows = OUTPUT / "Windows"
    build_files = [windows / name for name in ("Casework.exe", "Casework.pck")]
    notices = [WORK / "Godot-LICENSE.txt", WORK / "Godot-COPYRIGHT.txt", ROOT / "assets/fonts/OFL-NotoSansSC.txt"]
    required = build_files + notices + [ROOT / name for name in DOCUMENTS]
    if any(not path.is_file() for path in required):
        raise SystemExit("Build, document or license missing. Complete staging before archiving.")
    gallery = ROOT / "docs" / "screenshots" / "final-release-18"
    captures = sorted(gallery.glob("*.png"))
    if not captures:
        raise SystemExit("The release gallery has no rendered screenshots.")
    windows_assets = [(path, f"Windows/{path.name}") for path in build_files]
    windows_assets += [(path, f"Windows/Licences/{path.name}") for path in notices]
    windows_assets += [(ROOT / "docs/ASSET_SOURCES.md", "Windows/Licences/Asset-Credits.md")]
    documents = [(ROOT / name, f"Documentation/{Path(name).name}") for name in DOCUMENTS]
    screenshots = [(path, f"Screenshots/{path.name}") for path in captures]
    source = [(path, f"Source/{path.relative_to(ROOT).as_posix()}") for path in source_files()]
    source.append((ROOT / "docs/localization-inventory.tsv", "Source/docs/localization-inventory.tsv"))
    entries = windows_assets + documents + screenshots + source
    sizes = []
    with ZipFile(ZIP_PATH, "w", compression=ZIP_DEFLATED, compresslevel=3) as bundle:
        bundle.writestr("START-HERE.txt", START_HERE)
        sizes.append(("START-HERE.txt", len(START_HERE.encode("utf-8"))))
        for path, name in entries:
            mode = ZIP_STORED if path.suffix in (".jpg", ".png") else ZIP_DEFLATED
            if name.endswith("PASS_18_RELEASE.md"):
                prefix = "../../" if name.startswith("Source/") else "../"
                contents = path.read_text(encoding="utf-8").replace("screenshots/final-release-18/", prefix + "Screenshots/")
                bundle.writestr(name, contents)
                sizes.append((name, len(contents.encode("utf-8"))))
            elif name == "Documentation/README.md":
                contents = path.read_text(encoding="utf-8").replace("](docs/", "](")
                bundle.writestr(name, contents)
                sizes.append((name, len(contents.encode("utf-8"))))
            elif name == "Windows/Licences/Asset-Credits.md":
                contents = path.read_text(encoding="utf-8").replace("](PASS_15_PLATFORM_ZERO.md)", "](../../Documentation/PASS_15_PLATFORM_ZERO.md)")
                bundle.writestr(name, contents)
                sizes.append((name, len(contents.encode("utf-8"))))
            else:
                bundle.write(path, name, compress_type=mode)
                sizes.append((name, path.stat().st_size))
        manifest = "\n".join(f"{size:>10}  {name}" for name, size in sizes)
        manifest = "Bytes       Path\n" + manifest + "\n"
        bundle.writestr("SUBMISSION-FILES.txt", manifest)
    with ZipFile(ZIP_PATH) as bundle:
        invalid = bundle.testzip()
        if invalid:
            raise SystemExit("ZIP integrity failure at " + invalid)
    (OUTPUT / "SUBMISSION-FILES.txt").write_text(manifest, encoding="utf-8")
    with ZIP_PATH.open("rb") as handle:
        checksum = hashlib.file_digest(handle, "sha256").hexdigest()
    ZIP_PATH.with_suffix(".sha256").write_text(f"{checksum}  {ZIP_PATH.name}\n", encoding="ascii")
    print(f"{ZIP_PATH} ({len(sizes)+1} entries, {ZIP_PATH.stat().st_size:,} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=("build", "archive"))
    parser.add_argument("--engine", default="godot")
    args = parser.parse_args()
    if args.operation == "build":
        build(args.engine)
    else:
        archive()
