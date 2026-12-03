"""Render original CASE 001 print dressing with system fonts and the existing latch photo."""
from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageEnhance, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".godot/desk_art_sources"
OUT.mkdir(parents=True, exist_ok=True)
RNG = random.Random(143)
FONT_DIR = Path("C:/Windows/Fonts")
INK = (48, 46, 37)
BLUE = (45, 62, 76)
RED = (126, 49, 42)
PAPER = (221, 207, 166)


def font(name, size):
    return ImageFont.truetype(str(FONT_DIR / name), size)


def stock(w, h, base):
    im = Image.new("RGB", (w, h))
    im.putdata([
        tuple(max(0, min(255, shade + n)) for shade in base)
        for n in (RNG.choices(range(-9, 10), weights=[2, 2, 4, 5, 6, 7, 8, 9, 15, 23, 15, 9, 8, 7, 6, 5, 4, 2, 2], k=w*h))
    ])
    return im


def image_region(atlas, at, size, base=PAPER):
    paper = stock(*size, base)
    atlas.paste(paper, at)
    return ImageDraw.Draw(atlas)


def rules(draw, x0, x1, y0, y1, spacing=25):
    for y in range(y0, y1, spacing):
        draw.line((x0, y, x1, y), fill=(165, 165, 143), width=1)


atlas = Image.new("RGB", (1024, 1024), (210, 192, 153))
d = image_region(atlas, (0, 0), (496, 302))
d.rectangle((12, 10, 481, 287), outline=(167, 141, 103), width=2)
d.text((27, 23), "CASEWORK  /  CLIENT FILE", font=font("consola.ttf", 20), fill=INK)
d.line((27, 53, 466, 53), fill=(112, 96, 71), width=2)
d.text((26, 73), "The Broken Display", font=font("georgia.ttf", 37), fill=INK)
d.text((27, 137), "CASE 001", font=font("georgia.ttf", 43), fill=RED)
d.text((28, 206), "BD-17  /  WORKSHOP DISPLAY", font=font("consola.ttf", 21), fill=INK)
d.text((29, 250), "CLIENT ENCLOSURE", font=font("consola.ttf", 18), fill=BLUE)

d = image_region(atlas, (512, 0), (496, 302), (231, 220, 181))
d.text((535, 23), "PRIVATE OFFICE   /   WORKING BOARD", font=font("consola.ttf", 19), fill=INK)
d.line((535, 57, 988, 57), fill=(108, 91, 65), width=2)
d.text((535, 75), "THE BROKEN", font=font("georgia.ttf", 42), fill=INK)
d.text((535, 126), "DISPLAY", font=font("georgia.ttf", 50), fill=INK)
d.rectangle((538, 217, 688, 260), outline=RED, width=3)
d.text((548, 224), "CASE 001", font=font("consola.ttf", 27), fill=RED)

notebook = [
    ("Workshop", ["BD-17 / client enclosure", "Keep original print.", "", "Check the latch against", "the written account."]),
    ("Next steps", ["Pull the incident file.", "Review camera clocks.", "", "Vale / workshop line", "Note exact wording."])
]
for i, (title, lines) in enumerate(notebook):
    x = i * 256
    d = image_region(atlas, (x, 320), (240, 334), (226, 219, 187))
    d.line((x+20, 329, x+20, 646), fill=(178, 123, 112), width=2)
    rules(d, x+9, x+234, 358, 648, 28)
    d.text((x+30, 328), title, font=font("segoepr.ttf", 30), fill=BLUE)
    for line_no, line in enumerate(lines):
        d.text((x+29, 380+28*line_no), line, font=font("segoepr.ttf", 18), fill=BLUE)

for i, (title, body) in enumerate([
    ("Client copy", ["Keep print with file.", "Check hardware and", "bracket separately."]),
    ("ARCHIVE", ["Incident report", "Repair request", "Pull original forms."]),
    ("WORKSHOP LINE", ["Rowan Vale", "Record time of call.", "Confirm wording."]),
    ("TIMELINE", ["Use the camera clock.", "Mark gaps in footage.", "Keep notes by camera."]),
]):
    x = 512 + (i % 2)*252
    y = 320 + (i//2)*175
    d = image_region(atlas, (x, y), (237, 160), (223-i*3, 207+i*2, 156+i*6))
    d.text((x+12, y+12), title, font=font("consola.ttf", 23), fill=RED if i == 0 else INK)
    d.line((x+12,y+42,x+220,y+42), fill=(154, 138, 108), width=2)
    for line_no, line in enumerate(body):
        d.text((x+12,y+52+27*line_no), line, font=font("segoepr.ttf", 19), fill=BLUE)

photo = Image.open(ROOT / "assets/textures/broken_display/client_latch.png").convert("RGB")
for i, cut in enumerate([photo, photo.crop((169, 78, 585, 346))]):
    x = i*512
    d = image_region(atlas, (x, 688), (492, 304), (225, 210, 175))
    image = ImageOps.fit(cut, (462, 240))
    image = Image.blend(image, ImageOps.grayscale(image).convert("RGB"), 0.28 if i == 0 else 0.62)
    atlas.paste(image, (x+15, 702))
    d.text((x+16, 951), "WORKSHOP  /  CLIENT PRINT" if i == 0 else "LATCH  /  CONTACT DETAIL", font=font("consola.ttf", 19), fill=INK)
ImageEnhance.Brightness(atlas).enhance(0.92).save(OUT / "casework_desk_prints.jpg", quality=94, subsampling=0)

wood = Image.open(OUT / "dark_wood/dark_wood_diff.jpg").convert("RGB")
wood = ImageEnhance.Color(wood).enhance(0.80)
ImageEnhance.Brightness(wood).enhance(0.72).save(OUT / "desk_mahogany.jpg", quality=95, subsampling=0)
