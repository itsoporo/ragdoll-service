"""Dimensions for Blender and construction drawings of the fixed assemblies on plates 05-07.

Run python tools/blender/decor_plates.py [--draw] before build_decor_05_07.py.
Uses the same offline Python environment as design/art/decor_v2.py.
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "design/png/decor_05_07"
DRAFT = HERE / "_out/decor_05_07.json"
sys.path.insert(0, str(ROOT / "design/art"))
import decor_v2 as art
from salon_plates import Study, PAINT, draw_view, projection

PINE, HONEY, PAPER, RULE = "#0D4138", "#FFCC54", "#FFFAEF", "#DFD3BA"


class Plan:
    """Take measurements from the approved drawing instructions, before illustration tessellation."""

    finish = None

    def __init__(self):
        self.parts = {"body": []}

    def __getattr__(self, method):
        def record(*args, **kwargs):
            self.parts["body"].append((method, args, kwargs, self.finish))

        return record


def plans():
    for row in art.CAT["items"][40:70]:
        i, category = row["row"] - 1, row["category"]
        name, mount, _, _, *args = art.original.COLLECTIONS[category][0][i]
        assert not row["animated"] and not row["joints"] and name == row["name"]
        item = name.lower().replace(" ", "_")
        assert "stamp_" + item == row["id"]
        d = Plan()
        draw = {"plants": art.plant, "prints": art.poster, "lamps": art.lamp}[category]
        draw(d, i, mount, *args)
        yield dict(row, id=item, calls=d.parts["body"])


def board(w, h, label, legend):
    img = Image.new("RGB", (w, h), PAPER)
    g = ImageDraw.Draw(img)
    g.rectangle((0, 0, w, 72), PINE)
    g.text((24, 34), label, fill=PAPER, font=font(28, "georgiab"), anchor="lm")
    g.text((w - 24, 35), legend, fill=HONEY, font=font(17, "consolab"), anchor="rm")
    return img, g


def font(size, name="segoeuib"):
    return ImageFont.truetype(name + ".ttf", size)


def palette():
    groups = [
        ("Clay, foliage & timber", "clay copper oak tape cocoa A66538 shadow stone leaf lime moss jade spruce"),
        ("Paper, blooms & enamel", "cream white lemon cherry fuchsia pink coral iris lilac blue teal pool mint"),
        ("Turned stock & fittings", "gold brass steel slate ink night amber"),
        ("Lamp gradients & glass", "pearl FFD365 FFDDD3 A1FFFF B5FFFC A9FFD2 FFC185 FFAA1A FFFF94"),
    ]
    img, g = board(
        1440, 776, "05 / 06 / 07    Salon finishes", "DISPLAY RGB    /    VALUE STRIP BELOW EACH SWATCH"
    )
    for j, (title, names) in enumerate(groups):
        y = 92 + 171 * j
        g.text((26, y), title, fill=PINE, font=font(20))
        for k, key in enumerate(names.split()):
            x = 25 + k * 107
            value = "#" + PAINT.get(key, key)
            g.rectangle((x, y + 35, x + 95, y + 92), value)
            gray = Image.new("RGB", (1, 1), value).convert("L").getpixel((0, 0))
            g.rectangle((x, y + 93, x + 95, y + 108), (gray,) * 3)
            g.text((x, y + 114), key if key in PAINT else "blend", fill=PINE, font=font(15))
            g.text((x, y + 135), value, fill=PINE, font=font(16, "consola"))
    img.save(OUT / "palette.png")


def seam(row):
    """First command on the fixed insert, after the mounting group."""
    i = row["row"] - 1
    if row["category"] == "prints":
        return 4, "Back + hanger", "Print"
    if row["category"] == "plants":
        return (
            next(j for j, (m, a, _, _) in enumerate(row["calls"]) if m == "lathe") + 9 - (i == 0),
            "Planter",
            "Plant",
        )
    return [4, 4, 4, 3, 2, 4, 2, 4, 4, 2][i], "Support", "Light"


def study(row):
    split, left, right = seam(row)
    d = Study()
    calls = row["calls"]
    if row["id"] == "prickle_pal":
        # The patch and hairline crack stay on the planter.
        calls = calls[:split] + calls[-2:] + calls[split:-2]
        split += 2
    for k, (method, args, kwargs, finish) in enumerate(calls):
        if k == split:
            cut = sum(len(part[0]) for part in d.parts["body"])
        d.finish = finish
        getattr(d, method)(*args, **kwargs)
    full = art.fit(d, row, 1)[0]
    return full, (tuple(a[:cut] for a in full), tuple(a[cut:] for a in full)), (left, right)


def drawings(rows):
    # Two halves slide apart along the page. The thin rules align their fixed contact surfaces.
    img, g = board(
        2270,
        2320,
        "Fixed assemblies",
        "BODY   /   ASSEMBLED      +      MOUNTING GROUP      +      INSERT      /      NO JOINTS",
    )
    poses = []
    for k, row in enumerate(rows):
        full, parts, labels = study(row)
        angle = (29, 14)
        x, y = 10 + 750 * (k // 10), 80 + 224 * (k % 10)
        g.line((x, y, x + 735, y), RULE, 2)
        g.text((x + 10, y + 6), row["name"], fill=PINE, font=font(19, "georgiab"))
        for pos, text in zip((265, 525), labels):
            g.text((x + pos, y + 6), text, fill=PINE, font=font(17))
        scale = 150 / np.ptp(full[0] @ projection(angle).T, axis=(0, 1))[:2].max()
        draw_view(img, full, (x + 4, y + 34, 205, 177), angle, scale)
        g.line((x + 211, y + 28, x + 211, y + 208), RULE, 1)
        g.line((x + 347, y + 126, x + 607, y + 126), "#AD7735", 2)
        for offset, part in zip((235, 495), parts):
            draw_view(img, part, (x + offset, y + 37, 224, 177), angle, scale)
        poses.append((row, full))
    img.save(OUT / "assembly.jpg", quality=92, subsampling=0)
    img, g = board(
        2700,
        1910,
        "Silhouettes at rest",
        "FRONT    /    LEFT    /    BACK    /    RIGHT    /    THREE-QUARTER     •     SCALE HELD WITHIN EACH ROW",
    )
    for k, (row, full) in enumerate(poses):
        x, y = 12 + (k // 10) * 900, 80 + (k % 10) * 182
        angles = [(0, 0), (-90, 0), (180, 0), (90, 0), (24, -12 if row["placement"] == "ceiling" else 12)]
        scale = 132 / max(np.ptp(full[0] @ projection(a).T, axis=(0, 1))[:2].max() for a in angles)
        g.line((x, y + 161, x + 875, y + 161), RULE)
        g.text((x + 14, y), row["name"] + "   /   " + row["placement"], fill=PINE, font=font(17))
        for j, angle in enumerate(angles):
            draw_view(img, full, (x + 175 * j, y + 19, 172, 153), angle, scale)
    img.save(OUT / "views.jpg", quality=92, subsampling=0)


if __name__ == "__main__":
    rows = list(plans())
    DRAFT.parent.mkdir(exist_ok=True)
    DRAFT.write_text(json.dumps(dict(colors=PAINT, items=rows), default=lambda v: v.tolist()), encoding="utf8")
    if "--draw" in sys.argv:
        OUT.mkdir(parents=True, exist_ok=True)
        palette()
        drawings(rows)
