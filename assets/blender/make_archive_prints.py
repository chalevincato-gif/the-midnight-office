"""Paint archive paper labels and color variants for the scanned leather bindings."""
from pathlib import Path
import random

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".godot/archive_art_sources"
FONT = Path("C:/Windows/Fonts")
RNG = random.Random(103)
INK = "#382e25"

TILES = {
    "frieze": (0, 0, 1024, 138), "ledger": (0, 148, 480, 272),
    "observation": (495, 148, 242, 272), "footage": (752, 148, 256, 272),
    "index": (0, 430, 500, 397), "memo": (515, 430, 493, 397),
}
LABELS = ("WORKSHOP 001", "CLOSED RECORDS", "CORRESPONDENCE", "PROPERTY",
          "PHOTOGRAPHS", "MAPS & PLANS", "REFERENCE", "OFFICE REGISTER")
for i, title in enumerate(LABELS):
    TILES[title] = (256 * (i % 4), 840 + 86 * (i // 4), 247, 78)


def face(size, mono=False):
    from PIL import ImageFont
    return ImageFont.truetype(str(FONT / ("consola.ttf" if mono else "georgia.ttf")), size)


def print_stock(atlas, key, background, line):
    from PIL import Image, ImageDraw, ImageOps
    x, y, width, height = TILES[key]
    noise = Image.effect_noise((width, height), 11)
    shading = ImageOps.colorize(noise, "#282424", "#c9b6a1")
    field = Image.blend(Image.new("RGB", noise.size, background), shading, 0.16)
    atlas.paste(field, (x, y))
    draw = ImageDraw.Draw(atlas)
    draw.rectangle((x + 8, y + 8, x + width - 9, y + height - 9), outline=line, width=2)
    return draw, x, y


def main():
    from PIL import Image, ImageOps
    atlas = Image.new("RGB", (1024, 1024), "#5a4937")
    draw, x, y = print_stock(atlas, "frieze", "#2c3931", "#8f7e51")
    draw.text((512, y + 58), "PRIVATE ARCHIVE", font=face(59), fill="#f5dfaa", anchor="mm")
    draw.text((512, y + 105), "REFERENCE    /    CORRESPONDENCE    /    FIELD RECORDS",
              font=face(25, True), fill="#d7bd83", anchor="mm")
    for key, heading, sub in [
        ("ledger", "PAST CASES", "OFFICE LEDGER"),
        ("observation", "FIELD NOTES", "OBSERVATION"),
        ("footage", "CCTV LOG", "REFERENCE"),
    ]:
        draw, x, y = print_stock(atlas, key, "#b69965", "#776348")
        width = TILES[key][2]
        draw.rectangle((x + 16, y + 16, x + width - 17, y + 254), outline="#786241", width=1)
        draw.text((x + width/2, y+104), heading, fill=INK, font=face(27), anchor="mm")
        draw.text((x + width/2, y+157), sub, fill=INK, font=face(24, True), anchor="mm")
    for key, title, text in [
        ("index", "REGISTER", ["PRIVATE OFFICE", "03 NOV   KEY INVENTORY", "08 NOV   CLAIM PHOTOGRAPHS", "12 NOV   ADDRESS CHECK", "CASE 001   WORKSHOP FILE"]),
        ("memo", "WORKSHOP", ["ARCHIVE COPY   /   001", "Incident report", "Repair request", "Scan dates before filing"]),
    ]:
        draw, x, y = print_stock(atlas, key, "#ded0a9", "#aa9273")
        draw.text((x+28, y+27), title, fill=INK, font=face(44))
        for i, line in enumerate(text):
            row = y + 105 + 42 * i
            draw.line((x+26, row+30, x+466, row+30), fill="#bca98a", width=1)
            draw.text((x+29+RNG.randint(0, 6), row), line, fill=INK, font=face(24, True))
    for title in LABELS:
        draw, x, y = print_stock(atlas, title, "#cbb88c", "#94805c")
        draw.text((x+123, y+39), title, fill=INK, font=face(22, True), anchor="mm")
    atlas.save(OUT / "archive_print_stock.jpg", quality=94, subsampling=0)

    cover = next((OUT / "book_encyclopedia_set_01/textures").glob("*cover_diff*"))
    tones = {
        "Claret": ("#332125", "#9c4d4d", "#ddd0a7"),
        "Loden": ("#252a25", "#52674d", "#e3d0a1"),
        "Midnight": ("#222a32", "#465b78", "#e3d3ac"),
        "Tan": ("#3e3025", "#a18352", "#eee1b8"),
    }
    gray = ImageOps.grayscale(Image.open(cover)).resize((512, 512))
    for name, (dark, center, light) in tones.items():
        ImageOps.colorize(gray, dark, light, center, midpoint=105).save(
            OUT / f"binding_{name.lower()}.jpg", quality=92)
    shelf = next((OUT / "wooden_bookshelf_worn/textures").glob("*diff*"))
    grain = Image.open(shelf).convert("RGB")
    darkened = ImageOps.colorize(ImageOps.grayscale(grain), "#3a2419", "#b79c73", "#775638", midpoint=128)
    Image.blend(grain, darkened, 0.90).save(OUT / "stained_shelves.jpg", quality=94)


if __name__ == "__main__":
    main()
