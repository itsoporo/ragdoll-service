"""Read the salon art outside Blender (same requirements as design/art/decor_v2.py).

    python tools/blender/decor810/prepare.py
    blender -b -t 4 --factory-startup --python-exit-code 1 -P tools/blender/decor810/build.py
    python tools/blender/decor810/review.py

Keep the drawings' proportions and pivot-aware fit. Only dimensions, outlines, colour IDs and
construction commands pass to Blender. The illustrator's dense triangles are never exported.
"""
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
TEMP = ROOT / "tools/blender/_out/decor810"
sys.path.insert(0, str(ROOT / "design/art"))
import decor_v2 as art
from salon_plates import PAINT, draw_view


class Plan:
    """Intercept the design's construction calls before Study tessellates curves."""
    def __init__(self):
        self.group = "body"
        self.ops = []

    def joint(self, name, *args):
        self.group = name

    def __getattr__(self, method):
        def record(*args, **kwargs):
            self.ops.append((self.group, method, args, kwargs))
        return record


def measure(num, index):
    row = art.CAT["items"][(num - 1) * 10 + index]
    entries, _ = art.original.COLLECTIONS[row["category"]]
    name, mount, scale, _, *style = entries[index]
    assert name == row["name"] and mount == row["placement"]
    plan, drawing = Plan(), art.Study()
    for target in (plan, drawing):
        art.DRAW[num - 1](target, index, mount, *style)
    src = art.geometry(drawing)[0].reshape(-1, 3)
    full, fixed, moving, point = art.fit(drawing, row, scale / 100)
    dest = full[0].reshape(-1, 3)
    # The wall/floor side of the socket can be scaled independently to meet the mount.
    src0 = np.asarray(drawing.joints[0]["pivot"]) if moving else src.mean(0)
    dest0 = point if moving else (dest.max(0) - dest.min(0)) * (
        (src0 - src.min(0)) / np.ptp(src, axis=0)) + dest.min(0)
    neg = (dest.min(0) - dest0) / (src.min(0) - src0)
    pos = (dest.max(0) - dest0) / (src.max(0) - src0)
    size = np.where(src < src0, neg, pos)
    if moving:
        size[-moving[0].size // 3:] = pos
    assert np.allclose((src - src0) * size + dest0, dest), name
    key = name.lower().replace(" ", "_")
    assert "stamp_" + key == row["id"]
    return dict(id=key, spec=row, fit=[src0, dest0, neg, pos], ops=plan.ops), (full, fixed, moving, point)


def palette():
    groups = [
        ("Cases & plinths  /  dry enamel", "ink slate cocoa oak jade spruce iris teal cherry pink coral"),
        ("Trim & accents  /  brushed or polished", "gold brass steel copper cream white pearl stone tape shadow"),
        ("Fish, foliage & details  /  satin", "lemon amber mint leaf lime moss fuchsia clay pool"),
        ("Water  /  painted gradients", "24BCD9 1B7FC6 2271CD 142469 62B8CE B3EDFA"),
    ]
    page = Image.new("RGB", (1240, 610), "#FFF9EB")
    d = ImageDraw.Draw(page)
    font = ImageFont.truetype("consola.ttf", 18)
    for i, (title, colors) in enumerate(groups):
        y = i * 150 + 15
        d.text((22, y), title, "#0D4138", font)
        for j, name in enumerate(colors.split()):
            x = j * 109 + 22
            hexcode = "#" + PAINT.get(name, name)
            d.rectangle((x, y + 28, x + 102, y + 80), hexcode)
            d.rectangle((x, y + 72, x + 102, y + 80), Image.new("RGB", (1, 1), hexcode).convert("L").convert("RGB").getpixel((0, 0)))
            d.text((x, y + 85), name + "\n" + hexcode, "#142E2C", font)
    page.save(TEMP / "palette.png")


def beats(plans, studies):
    """Add registered action thumbnails to the six views and exploded rigs on plates 08 and 10."""
    page = Image.new("RGB", (968, 20 * 127 + 45), "#F9E9CC")
    d = ImageDraw.Draw(page)
    font = ImageFont.truetype("consola.ttf", 16)
    for j, label in enumerate(("BIND", "QUARTER", "HALF", "THREE QUARTERS")):
        d.text((265 + j * 192, 14), label, "#0D4138", font, anchor="mt")
    i = 0
    for plan, (full, fixed, moving, pivot) in zip(plans, studies):
        if moving is None:
            continue
        row = plan["spec"]
        joint = row["joints"][0]
        y = 42 + i * 127
        i += 1
        d.text((16, y + 38), f"{row['name']}\n{joint['name']} / {joint['seconds']} s", "#0D4138", font)
        d.line((10, y + 125, 958, y + 125), "#E2C994")
        scale = min(168 / row["sizeStuds"][0], 110 / row["sizeStuds"][1])
        for j in range(4):
            swing = (0, 1, 0, -1)[j] * joint["amplitude"]
            if joint["motion"] == "slide":
                pts = moving[0] + [swing, 0, 0]
                ns = moving[1]
            else:
                rot = art.turn(-j * 90 if joint["motion"] == "spin" else swing)
                pts = (moving[0] - pivot) @ rot.T + pivot
                ns = moving[1] @ rot.T
            data = tuple(np.concatenate(pair) for pair in zip(fixed, (pts, ns, *moving[2:])))
            draw_view(page, data, (174 + j * 192, y + 2, 182, 120), (0, 0), scale)
    page.save(TEMP / "beats.jpg", quality=93)


if __name__ == "__main__":
    TEMP.mkdir(parents=True, exist_ok=True)
    palette()
    plans, studies = zip(*(measure(n, i) for n in (8, 9, 10) for i in range(10)))
    beats(plans, studies)
    (TEMP / "plans.json").write_text(json.dumps(dict(plans=plans, paint=PAINT),
                                                default=lambda arr: arr.tolist()), encoding="utf8")
    print(f"{len(plans)} measured designs in {TEMP}")
