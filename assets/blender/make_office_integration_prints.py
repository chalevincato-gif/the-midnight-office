"""Original office ephemera and runner woven to match the existing rugs."""
from pathlib import Path
import math

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / ".godot/office_integration_sources"
FONTS = Path("C:/Windows/Fonts")
TILES = {
    "transom": (0, 0, 1024, 120),
    "directory": (0, 132, 532, 184),
    "clock": (553, 131, 216, 216),
    "file": (780, 132, 234, 193),
    "news": (0, 368, 455, 632),
    "street": (471, 368, 542, 295),
    "survey": (471, 680, 542, 320),
}


def font(size, family="georgia.ttf"):
    from PIL import ImageFont
    return ImageFont.truetype(str(FONTS / family), size)


def stock(atlas, key, color):
    from PIL import Image, ImageDraw, ImageOps
    x, y, w, h = TILES[key]
    tone = ImageOps.colorize(Image.effect_noise((w,h), 17), "#24202a", "#c1a88a")
    atlas.paste(Image.blend(Image.new("RGB", tone.size, color), tone, .13), (x,y))
    return ImageDraw.Draw(atlas), x, y, w, h


def make_runner():
    from PIL import Image, ImageDraw
    cloth = Image.new("RGB", (1024,256), "#373a36")
    draw = ImageDraw.Draw(cloth)
    tones = [(9,"#795e49",5),(18,"#152825",3),(25,"#9a7553",2),(35,"#654343",12),
             (49,"#a6825d",3),(55,"#293d38",3)]
    for inset, color, width in tones:
        draw.rectangle((inset,inset,1023-inset,255-inset), outline=color, width=width)
    for x in range(61,989,37):
        for sign in (1,-1):
            y = 36 if sign > 0 else 219
            draw.polygon([(x-9,y), (x,y+sign*6), (x+8,y), (x,y-sign*5)], fill="#ac8864")
    for x in range(126,919,145):
        for width, height, color in [(44,51,"#91765b"), (39,46,"#513a3b"), (32,37,"#445249"), (19,23,"#8d7655")]:
            draw.polygon([(x-width,128),(x,128-height),(x+width,128),(x,128+height)], fill=color)
        draw.line((x-12,128,x+12,128),fill="#363d34",width=4)
        draw.line((x,116,x,140),fill="#363d34",width=4)
    pixels = cloth.load()
    grain = Image.effect_noise(cloth.size, 14).load()
    for y in range(cloth.height):
        for x in range(cloth.width):
            fade = (grain[x,y]-127)*.30 + (2.0 if x%2==0 else -2.0) + (2.3 if y%3==0 else -1.5)
            fade += 8*math.exp(-((x-488)/340)**2-((y-129)/41)**2)
            pixels[x,y] = tuple(int(max(0,min(255,c+fade))) for c in pixels[x,y])
    cloth.save(OUT/"annex_runner.jpg", quality=92)


def workshop_plan():
    from PIL import Image, ImageDraw, ImageOps

    sheet = Image.new("RGB", (720,475), "#d5c7a8")
    grain = ImageOps.colorize(Image.effect_noise(sheet.size,10), "#433c35", "#f0dfb5")
    sheet = Image.blend(sheet, grain, .16)
    draw = ImageDraw.Draw(sheet)
    ink = "#444739"
    draw.rectangle((18,18,701,456), outline="#9c8c6d", width=2)
    draw.text((35,30), "PRIVATE WORKSHOP", font=font(33), fill=ink)
    draw.text((37,74), "CASE 001   /   CAMERA COVERAGE SKETCH", font=font(19,"consola.ttf"), fill="#685348")
    for x in range(42,695,24):
        draw.line((x,116,x,402), fill="#c2b798")
    for y in range(116,403,24):
        draw.line((32,y,688,y), fill="#c2b798")
    for at, title in [((49,138,241,306), "Display area"), ((473,138,662,306), "Repair bay")]:
        x0,y0,x1,y1 = at
        draw.rectangle(at, outline=ink, width=4)
        draw.text(((x0+x1)/2,y0+37),title,font=font(25),anchor="mm",fill=ink)
    draw.rectangle((185,311,527,394), outline=ink, width=4)
    draw.text((355,363), "Service corridor", font=font(24), anchor="mm", fill=ink)
    for x in (211,502):
        draw.line((x,304,x,326), fill=ink, width=3)
    for x,y,number in [(143,241,"01"),(349,330,"02"),(562,241,"03")]:
        draw.ellipse((x-20,y-15,x+20,y+15), fill="#566b61")
        draw.text((x,y),number,font=font(19,"consola.ttf"),anchor="mm",fill="#f3e4be")
    draw.text((36,422), "Numbers refer to the security exports. Sketch for reference only.",
              font=font(17,"consola.ttf"), fill=ink)
    sheet.save(ROOT/"assets/textures/workshop_route_plan.png")


def main():
    from PIL import Image, ImageDraw, ImageOps
    OUT.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGB", (1024,1024), "#625141")
    for key, text in [("transom", "PRIVATE ARCHIVE"), ("directory", "")]:
        draw, x,y,w,h = stock(atlas,key,"#303b35")
        draw.rectangle((x+7,y+7,x+w-8,y+h-8), outline="#92764e", width=3)
        if text:
            draw.text((x+w/2,y+h/2), text, fill="#dfc58e", font=font(53), anchor="mm")
        else:
            draw.text((x+w/2,y+52), "ARCHIVE  →", fill="#dfc58e", font=font(36), anchor="mm")
            draw.line((x+39,y+90,x+w-39,y+90), fill="#8d7954", width=2)
            draw.text((x+w/2,y+127), "RETURN VIA PASSAGE", fill="#dfc58e", font=font(32), anchor="mm")

    draw,x,y,w,h = stock(atlas,"clock","#d4c5a0")
    cx,cy = x+w/2,y+h/2
    for minute in range(60):
        angle = minute*math.tau/60
        dx,dy = math.sin(angle),-math.cos(angle)
        r = 83 if minute%5==0 else 91
        draw.line((cx+dx*r,cy+dy*r,cx+dx*97,cy+dy*97), fill="#3f372c", width=3 if minute%5==0 else 1)
    for i in range(1,13):
        angle=i*math.tau/12
        draw.text((cx+math.sin(angle)*68,cy-math.cos(angle)*68),str(i),fill="#3e3428",font=font(26),anchor="mm")
    for minute,r,width in [(51,79,4),(49,46,7)]:
        angle=minute*math.tau/60
        draw.line((cx,cy,cx+math.sin(angle)*r,cy-math.cos(angle)*r),fill="#332b23",width=width)
    draw.ellipse((cx-5,cy-5,cx+5,cy+5),fill="#6b5031")

    draw,x,y,w,h = stock(atlas,"file","#bc9e70")
    draw.text((x+17,y+26),"TO FILE",fill="#514031",font=font(30))
    draw.text((x+17,y+74),"Private correspondence",fill="#514031",font=font(15))
    for line in (110,138,164):
        draw.line((x+17,y+line,x+w-17,y+line),fill="#8b7457",width=1)

    draw,x,y,w,h = stock(atlas,"news","#ccb88d")
    draw.text((x+19,y+13),"THE DISTRICT POST",fill="#43382c",font=font(32))
    draw.line((x+18,y+62,x+w-18,y+62),fill="#615740",width=2)
    draw.text((x+21,y+72),"LOCAL HISTORY  /  EVENING EDITION",fill="#574734",font=font(19,"consola.ttf"))
    draw.text((x+21,y+114),"Old foundry records",fill="#30271f",font=font(40))
    draw.text((x+21,y+164),"go on public display",fill="#30271f",font=font(40))
    photo = Image.open(ROOT/"docs/screenshots/cozy-office/03-city-window.png")
    photo = photo.crop((417,63,646,493))
    photo = ImageOps.fit(ImageOps.grayscale(photo),(w-42,205),centering=(.5,.35))
    sepia = ImageOps.colorize(photo,"#443a30","#b6a17a")
    atlas.paste(sepia,(x+21,y+232))
    strings = ["Waterfront workers kept the", "ledgers through a century of", "renovations. Volunteers have",
               "begun cataloguing the photographs", "and plans for the reading room."]
    for row, line in enumerate(strings):
        draw.text((x+21,y+456+28*row),line,fill="#524333",font=font(22))

    for tile, source, crop, text in [
        ("street", ROOT/"docs/screenshots/cozy-office/03-city-window.png", (141,62,700,489), "WEST COURT · WINTER"),
        ("survey", ROOT/"assets/models/cozy_office_Downtown survey.png", None, "DISTRICT SURVEY · FILE COPY"),
    ]:
        draw,x,y,w,h = stock(atlas,tile,"#beb297")
        picture = Image.open(source)
        if crop:
            picture = picture.crop(crop)
        picture = ImageOps.fit(ImageOps.grayscale(picture), (w-41,h-58), centering=(.5,.35))
        picture = ImageOps.colorize(picture,"#353430","#c8b799")
        atlas.paste(picture,(x+20,y+17))
        draw.text((x+25,y+h-31),text,fill="#5c5144",font=font(16,"consola.ttf"))
    atlas.save(OUT/"office_ephemera.jpg",quality=94,subsampling=0)
    make_runner()
    workshop_plan()


if __name__ == "__main__":
    main()
