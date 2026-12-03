"""Original print stock and equipment labels for the surveillance bay."""
from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".godot/cctv_art_sources"
OUT.mkdir(parents=True, exist_ok=True)
FONT = Path("C:/Windows/Fonts")
RNG = random.Random(94)
ATLAS = Image.new("RGB", (1024, 1024), (47, 47, 41))
MONO = "consola.ttf"
SERIF = "georgia.ttf"
HAND = "segoepr.ttf"


def font(name, size):
    return ImageFont.truetype(str(FONT / name), size)


def stock(x, y, w, h, color):
    paper = Image.new("RGB", (w, h))
    paper.putdata([
        tuple(max(0, min(255, c + value)) for c in color)
        for value in RNG.choices(range(-5, 6), k=w*h)
    ])
    ATLAS.paste(paper, (x, y))
    return ImageDraw.Draw(ATLAS)


cream = (218, 202, 161)
brass = (192, 169, 119)
ink = (42, 47, 44)
red = (116, 52, 42)
d = stock(0, 0, 1008, 148, (42, 46, 43))
d.rectangle((12, 13, 996, 133), outline=(104, 95, 74), width=3)
d.text((27, 23), "PRIVATE OFFICE     /     SECURITY & RECORDS", font=font(MONO,30), fill=brass)
d.text((30, 72), "SURVEILLANCE", font=font(SERIF,52), fill=(223, 217, 196))
d.text((811, 87), "BAY 01", font=font(MONO,33), fill=brass)

d = stock(0, 168, 480, 398, cream)
d.text((22, 185), "CASE 001   /   WORKSHOP EXPORT", font=font(MONO, 22), fill=ink)
d.line((22, 224, 457, 224), fill=(152, 133, 100), width=2)
d.text((22, 243), "Export register", font=font(SERIF, 39), fill=ink)
d.text((22, 305), "CAM 01   Display area", font=font(MONO,25), fill=ink)
d.text((22, 341), "CAM 02   Service corridor", font=font(MONO,25), fill=ink)
d.text((22, 377), "CAM 03   Repair bay", font=font(MONO,25), fill=ink)
for y,line in [(451, "Use the common clock."), (495,"Mark gaps in coverage.")]:
    d.text((29,y),line,font=font(HAND,29),fill=(48,64,71))
d.rectangle((18,170,462,553),outline=(175,154,113), width=1)

d = stock(496, 168, 512, 398, (193, 186, 156))
d.text((519,186),"OFFICE CAMERAS",font=font(SERIF, 44),fill=ink)
d.text((519,245),"LIVE INPUTS / CLOSED CIRCUIT",font=font(MONO,24),fill=red)
d.rectangle((532, 325, 780, 450),outline=ink,width=4)
d.rectangle((780, 296, 977, 502),outline=ink,width=4)
d.rectangle((583, 450, 675, 508),outline=ink,width=4)
for x,y,label in [(624,464,"01"),(559,344,"02"),(842,456,"03")]:
    d.ellipse((x-16,y-15,x+16,y+16),fill=(109,67,44))
    d.text((x-9,y-10),label,font=font(MONO,15),fill=(236,223,184))
d.text((519,530), "01 Entry     02 Desk     03 Archive",font=font(MONO,22),fill=ink)

for x,y,w,h,label,sub in [
    (0,584,320,127,"PATCH BAY","AUX / OFFICE"),
    (340,584,320,127,"VIDEO 01","WORKSHOP COPY"),
    (680,584,328,127,"SERVICE","COAX & ADAPTERS"),
    (0,729,320,123,"REVIEW","CASE 001"),
    (340,729,320,123,"TAPE 03","SOURCE COPY"),
    (680,729,328,123,"MONITOR MIX","THREE INPUTS"),
]:
    d=stock(x,y,w,h,(174,160,126))
    d.rectangle((x+6,y+6,x+w-6,y+h-6),outline=(115,98,71),width=2)
    d.text((x+12,y+16),label,font=font(MONO,32),fill=ink)
    d.text((x+13,y+76),sub,font=font(MONO,22),fill=red)

d=stock(0,872,1008,128,(43,46,43))
for x,name in [(59,"INPUT 01"),(252,"INPUT 02"),(446,"INPUT 03"),(669,"JOG / SHUTTLE")]:
    d.text((x,885),name,font=font(MONO,30),fill=(217,202,166))
d.text((61,944),"REVIEW CONSOLE",font=font(MONO,27),fill=brass)
ATLAS.save(OUT/"cctv_bay_prints.jpg",quality=94,subsampling=0)
