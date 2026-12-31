"""Lay out the ten decoded-mesh portraits. Run with system Python and Pillow."""

import re
import sys
from PIL import Image, ImageDraw, ImageFont

from kit import ART, HEIGHTS, HERE, OUT

if "check" in sys.argv:
    directory = HERE / "__pycache__"
    page = Image.new("RGB", (4 * 206, 10 * 190), "#fff8ed")
    for i, name in enumerate(HEIGHTS):
        for j, key in enumerate(["front", "left", "walk", "back"]):
            image = Image.open(directory / f"{name}_{key}.png").resize((190, 190), Image.Resampling.LANCZOS)
            page.paste(image, (j * 206, i * 190), image)
    page.save(directory / "poses.png")
    sys.exit()

paper, ink, teal, accent = "#FFFEFA", "#213537", "#006E70", "#C44C31"
page = Image.new("RGB", (2250, 1250), paper)
d = ImageDraw.Draw(page)


def label(x, y, text, font, size, color=ink, anchor="ls"):
    d.text((x, y), text, font=ImageFont.truetype(font + ".ttf", size), fill=color, anchor=anchor)


d.rectangle((0, 0, 2250, 12), fill=ink)
label(65, 57, "RAGDOLL SERVICE    /    CHARACTER MODELS", "consolab", 22, teal)
label(60, 144, "Salon pets", "georgiab", 83)
label(2180, 139, "RIGGED MESHES    /    10 PETS    /    INDIVIDUAL SCALE", "consolab", 22, teal, "rs")
d.line((65, 173, 2185, 173), fill=ink, width=3)
for j, tier in enumerate(["Common", "Uncommon", "Rare", "Epic", "Legendary"]):
    cx = 277 + j * 424
    d.rectangle((cx - 201, 194, cx + 201, 234), fill=["#E2EAEA", "#D6EDE6", "#E2E3F4", "#F6E3E4", "#F7E9C5"][j])
    label(cx, 221, tier.upper(), "consolab", 21, ink, "ms")
for i, (name, height) in enumerate(HEIGHTS.items()):
    cx, y = 277 + (i % 5) * 424, 252 + (i // 5) * 490
    raw = (OUT / (name + ".luau")).read_text()
    count = int(re.search(r" t = (\d+)", raw)[1])
    image = Image.open(ART / "portraits" / (name + ".png"))
    image.thumbnail((390, 373), Image.Resampling.LANCZOS)
    page.paste(image, (cx - image.width // 2, y + 350 - image.getbbox()[3]), image)
    d.line((cx - 185, y + 361, cx + 185, y + 361), fill="#B7C4BF", width=2)
    label(cx, y + 404, name.capitalize(), "georgiab", 36, ink, "ms")
    label(cx, y + 442, f"{height:.2f} STUDS   /   {count:,} TRIS", "consolab", 20, teal, "ms")
d.line((65, 1218, 2185, 1218), fill=ink, width=3)
page.save(ART / "models.png")
