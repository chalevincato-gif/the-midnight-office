"""Build the source-only course attachment from the existing project."""
import argparse
import hashlib
import json
import struct
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "submission" / "Detective-Casework-Source.zip"
DIRECTORIES = ("assets", "localization", "resources", "scenes", "scripts", "tests", "ui")
BACKEND_FILES = (".gdignore", ".gitignore", ".env.example", "README.md", "build.sbt",
                 "docker-compose.yml", "start.ps1", "project/build.properties")
SKIPPED_ASSETS = ("assets/blender/", "assets/characters/detective/source/")


def gltf_extractions():
    """Identify textures Godot regenerates byte-for-byte from embedded GLB images."""
    references = {
        path.read_text(encoding="utf-8")
        for folder in ("scenes", "resources", "scripts", "tests", "ui")
        for path in (ROOT / folder).rglob("*")
        if path.suffix in (".gd", ".tscn", ".tres")
    }
    references = "\n".join(references)
    for model in (ROOT / "assets").rglob("*.glb"):
        settings = model.with_suffix(".glb.import")
        if not settings.is_file() or "gltf/embedded_image_handling=1" not in settings.read_text(encoding="utf-8"):
            continue
        with model.open("rb") as source:
            source.seek(12)
            size, kind = struct.unpack("<II", source.read(8))
            if kind != 0x4E4F534A:
                continue
            metadata = json.loads(source.read(size))
            header = source.read(8)
            if len(header) != 8:
                continue
            size, kind = struct.unpack("<II", header)
            if kind != 0x004E4942:
                continue
            binary = source.read(size)
        digests = set()
        for image in metadata.get("images", []):
            if "bufferView" in image:
                view = metadata["bufferViews"][image["bufferView"]]
                start = view.get("byteOffset", 0)
                digests.add(hashlib.sha256(binary[start:start + view["byteLength"]]).digest())
        for texture in model.parent.glob(f"{model.stem}_*"):
            if texture.suffix.lower() not in (".jpg", ".jpeg", ".png", ".webp"):
                continue
            relative = "res://" + texture.relative_to(ROOT).as_posix()
            if relative not in references and hashlib.sha256(texture.read_bytes()).digest() in digests:
                yield texture


def game_source(include_blender=False):
    yield from (ROOT / name for name in ("project.godot", ".gitignore", "README.md", "export_presets.cfg"))
    yield from (ROOT / "docs").glob("*.md")
    yield ROOT / "docs/localization-inventory.tsv"
    regenerated = set(gltf_extractions())
    for directory in DIRECTORIES:
        for path in sorted((ROOT / directory).rglob("*")):
            if not path.is_file():
                continue
            relative = path.relative_to(ROOT).as_posix()
            if path in regenerated:
                continue
            if not include_blender and relative.startswith(SKIPPED_ASSETS):
                continue
            if relative.startswith("assets/characters/detective/source/") and path.name not in (
                ".gdignore", "detective-rig.blend", "detective-hy3d-original.glb"
            ):
                continue
            if path.name != ".env" and "__pycache__" not in path.parts and path.suffix not in (".tmp", ".log", ".pyc", ".blend1", ".key", ".pem"):
                yield path


def backend_source():
    yield from (ROOT / "backend" / name for name in BACKEND_FILES)
    yield from sorted((ROOT / "backend/src").rglob("*.scala"))
    yield from sorted((ROOT / "backend/tests").rglob("*.py"))


def package(output=OUTPUT, include_blender=False):
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise SystemExit(f"Output already exists: {output}")
    temporary = output.with_suffix(".zip.tmp")
    with ZipFile(temporary, "w", compression=ZIP_DEFLATED, compresslevel=9) as bundle:
        for path in (*game_source(include_blender), *backend_source()):
            bundle.write(path, path.relative_to(ROOT).as_posix())
    with ZipFile(temporary) as bundle:
        invalid = bundle.testzip()
        if invalid is not None:
            raise SystemExit(f"CRC verification failed for {invalid}")
        entries = bundle.namelist()
        required = {"project.godot", "backend/build.sbt", "backend/.env.example",
                    "backend/src/main/scala/Main.scala", "scenes/game/DetectiveOffice.tscn",
                    "assets/fonts/NotoSansSC.ttf", "assets/fonts/OFL-NotoSansSC.txt",
                    "docs/ACCOUNT_BACKEND_REPORT.md", "tests/account_playthrough.gd"}
        if include_blender:
            required.update({"assets/blender/cozy_office.blend", "assets/characters/detective/source/detective-rig.blend",
                             "scenes/game/MidnightOffice.tscn", "docs/TENCENT_USAGE_AUDIT.md", "tests/midnight_playthrough.gd"})
        if not required.issubset(entries) or len(entries) != len(set(entries)):
            raise SystemExit("The ZIP has missing source files or duplicate names.")
        largest = sorted(bundle.infolist(), key=lambda item: item.compress_size, reverse=True)[:6]
    temporary.replace(output)
    print(f"{output} — {output.stat().st_size:,} bytes, {len(entries)} entries")
    if output.stat().st_size >= 100_000_000:
        for item in largest:
            print(f"{item.compress_size:>12,}  {item.filename}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--include-blender", action="store_true")
    options = parser.parse_args()
    package(options.output, options.include_blender)
