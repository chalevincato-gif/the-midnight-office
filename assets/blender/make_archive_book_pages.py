"""Typeset the three archive books into static textures for their 3D leaves."""
from pathlib import Path
from textwrap import wrap

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/textures/archive_books"
FONTS = Path("C:/Windows/Fonts")
W, H = 500, 656
INK, RUBRIC = "#312820", "#783e37"

BOOKS = {
    "ledger": ("PRIVATE CASE|RECORDS", "CLOSED CORRESPONDENCE", "#432525", [
        ("The register", "PRIVATE OFFICE • NOVEMBER", [
            ("03 NOV  /  L–014", "Key inventory\nSigned and filed  •  p. 04"),
            ("08 NOV  /  I–027", "Claim photographs\nReceipt filed  •  p. 05"),
            ("12 NOV  /  C–032", "Address confirmation\nClosed  •  p. 06"),
        ], "Check the drawer for originals."),
        ("Filing conventions", "OFFICE PRACTICE", [
            ("Originals", "Keep the signed receipt or letter with the material it describes."),
            ("Working copies", "Mark the source, date, and reason for the copy so it can be found again."),
        ], "Dates before theories."),
        ("Key inventory", "03 NOV • CLOSED FILE L–014", [
            ("Assignment", "Count the duplicate keys against the landlord’s list."),
            ("Disposition", "The landlord signed for the keys. The signed inventory went in the same envelope."),
            ("Cross-reference", "Closed records drawer, 03 Nov."),
        ], "Who received it is not who used it."),
        ("Claim photographs", "08 NOV • CLOSED FILE I–027", [
            ("Assignment", "Return the insurer’s original negatives and retain a record of the handover."),
            ("Disposition", "Returned by hand. The signed receipt and contact sheet were filed together."),
            ("Cross-reference", "Closed records drawer, 08 Nov."),
        ], "Describe what the angle shows."),
        ("Address confirmation", "12 NOV • CLOSED FILE C–032", [
            ("Assignment", "Check the address in the directory and follow up in writing."),
            ("Disposition", "The written reply confirmed the address. Filed the reply with the directory reference."),
            ("Cross-reference", "Closed records drawer, 12 Nov."),
        ], "File the source with the reply."),
        ("Current docket", "CASE 001 • OPEN", [
            ("The Broken Display", "A client requests an account of the missing workshop prototype, BD-17."),
            ("Sources requested", "Workshop records, the client’s photograph, camera exports, and the caretaker’s account."),
        ], "Keep this file open."),
    ]),
    "maintenance": ("WORKSHOP|MAINTENANCE", "REFERENCE HANDBOOK", "#333d38", [
        ("Display fittings", "01 • COMPONENTS", [
            ("Latch", "The catch keeps the door shut. A key can retract the catch without leaving a pry mark."),
            ("Bracket", "A fixed support inside the cabinet. A bent bracket and a damaged latch are separate observations."),
        ], "Use the correct part name."),
        ("Inspection order", "02 • CONDITION CHECK", [
            ("Before adjustment", "Record the time and photograph the affected part from the front and from one side."),
            ("After adjustment", "Record the work performed, who performed it, and which measurements changed."),
        ], "Photograph first, adjust second."),
        ("Equipment movement", "03 • HANDOVER", [
            ("Asset tag", "Copy the whole identifier. The inventory number identifies the item across work areas."),
            ("Trolley", "Log the trolley identifier and intended destination on the transfer sheet."),
        ], "Keep the tag in the frame."),
        ("Work requests", "04 • MAINTENANCE RECORDS", [
            ("Requested", "Record the proposed work and the reason for it."),
            ("Approved or deferred", "Retain the supervisor’s response with the original request. Log any work performed separately."),
        ], "A request is not a completion."),
    ]),
    "investigation": ("PRIVATE|INVESTIGATION", "FIELD HANDBOOK", "#303749", [
        ("Observation first", "01 • FIELD NOTEBOOK", [
            ("Record", "Write what you saw before writing why it matters. Include the date, angle, source, and names."),
            ("Check", "When a witness names a damaged part, compare the wording with the photograph."),
        ], "Keep the source attached."),
        ("Working with footage", "02 • SURVEILLANCE", [
            ("One clock", "Use the same clock across camera exports. Mark coverage gaps in the notes."),
            ("One object", "Match unique markings before linking footage from different locations."),
        ], "Note camera, time, and action."),
        ("An interview", "03 • WITNESS NOTES", [
            ("Start open", "Ask for the witness’s account and record the exact terms they choose."),
            ("Follow up", "Use a specific record or observation to ask one question at a time."),
        ], "Separate what they saw from what they inferred."),
        ("Supporting a finding", "04 • EVIDENCE FILE", [
            ("Compare", "Read related records together and note where they agree or differ."),
            ("Cite", "Give each conclusion a source that someone else can find and review."),
        ], "Leave uncertainty in the file."),
    ]),
}


def font(size, family="georgia.ttf"):
    return ImageFont.truetype(str(FONTS / family), size)


def stock(color):
    noise = Image.effect_noise((W, H), 17)
    patina = ImageOps.colorize(noise, "#2f211a", "#f0dfb8")
    return Image.blend(Image.new("RGB", (W, H), color), patina, .12)


def print_page(number, title, rubric, sections, note, edition):
    page = stock("#ecddba")
    d = ImageDraw.Draw(page)
    for i in range(23):
        shade = 227 - int(19 * (1 - i / 23) ** 2)
        d.line((i, 0, i, H), fill=(shade, shade-16, shade-54))
    d.text((35, 37), rubric, font=font(21, "consola.ttf"), fill=RUBRIC)
    d.text((35, 77), title, font=font(33, "georgiab.ttf"), fill=INK)
    d.line((36, 123, 464, 123), fill="#af9570", width=2)
    y = 144
    for heading, content in sections:
        d.text((36, y), heading, font=font(25, "georgiab.ttf"), fill=INK)
        y += 32
        for paragraph in content.splitlines():
            lines = wrap(paragraph, width=35, break_long_words=False)
            for line in lines:
                d.text((36, y), line, font=font(26), fill=INK)
                y += 32
        y += 17
    if edition == "ledger" and number == 3:
        survey = Image.open(ROOT/"assets/models/cozy_office_Downtown survey.png")
        preview = ImageOps.colorize(ImageOps.fit(ImageOps.grayscale(survey), (144,73)), "#504537", "#cebb8e")
        page.paste(preview,(40,429))
        d.rectangle((39,428,185,503),outline="#aa9268")
        d.text((198,462),"Survey print",font=font(19),fill=INK)
        d.text((198,485),"Sample file copy",font=font(17),fill=RUBRIC)
    if edition == "ledger" and number == 5:
        d.rounded_rectangle((319,502,459,531), radius=4, outline="#9b6253", width=2)
        d.text((389,516),"FILED  08 NOV",font=font(18,"consola.ttf"),fill="#9b6253",anchor="mm")
    d.line((36, 541, 464, 541), fill="#beaa89")
    for idx, line in enumerate(wrap(note, 36)):
        d.text((46, 551 + idx * 28), line, font=font(24, "segoepr.ttf"), fill="#40566a")
    d.text((250, 637), f"— {number:02d} —", font=font(20), fill=RUBRIC, anchor="mm")
    return page


def cover(title, mark, color):
    page = stock(color)
    shade = ImageOps.colorize(Image.effect_noise((W,H), 29), "#1c1413", color)
    page = Image.blend(page, shade, .54)
    d = ImageDraw.Draw(page)
    for inset, tint in ((14,"#715048"), (22,"#9b794e"), (28,"#594137")):
        d.rounded_rectangle((inset,inset,W-inset,H-inset), radius=17, outline=tint, width=2)
    for i,line in enumerate(title.split("|")):
        y = 251+i*61
        d.text((251,y+3),line,font=font(42,"georgiab.ttf"),fill="#281e16",anchor="mm")
        d.text((250,y),line,font=font(42,"georgiab.ttf"),fill="#e3c180",anchor="mm")
    d.text((250,398),mark,font=font(24,"consola.ttf"),fill="#c69e61",anchor="mm")
    d.line((170,443,330,443),fill="#956e43",width=2)
    return page


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for key,(title, mark, color, pages) in BOOKS.items():
        cover(title, mark, color).save(OUT / f"{key}_cover.jpg", quality=94)
        for i, entry in enumerate(pages):
            print_page(i + 2, *entry, key).save(OUT / f"{key}_{i:02d}.jpg", quality=94, subsampling=0)
    edge = Image.new("RGB", (256, 128))
    d = ImageDraw.Draw(edge)
    for y in range(128):
        shade = 206 + (17 * y % 19) - (24 if y % 5 == 0 else 0)
        d.line((0,y,256,y), fill=(shade, shade-19, shade-48))
    edge.save(OUT / "page_edges.jpg", quality=95)


if __name__ == "__main__":
    main()
