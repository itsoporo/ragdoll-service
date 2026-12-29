"""Build the first four decor_v2 plates. Run with desktop Python (the plate dependencies).

python tools/blender/decor_01_04.py studies    # finish key, joints, pose targets
python tools/blender/decor_01_04.py build      # read the design, then run Blender 4.4
python tools/blender/decor_01_04.py check      # decode the shipped files in Luau
python tools/blender/decor_01_04.py render     # check and photograph the decoded meshes
"""

import json
import os
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from luau_body import dump

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORK = HERE / "_out/air"
OUT = ROOT / "design/png/decor/01_04"
MESH = ROOT / "src/shared/meshes/decor"
BLENDER = os.getenv("BLENDER", "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe")
sys.path.insert(0, str(ROOT / "design/art"))
import decor_v2 as art  # noqa: E402
from salon_plates import PAINT, projection  # noqa: E402

ROWS = art.CAT["items"][:40]
SAMPLES = (0, 10, 18, 26, 30)


def label(im, x, y, s, n=19, color=art.PINE, face="mono", anchor="lm"):
    ImageDraw.Draw(im).text((x, y), s, font=art.font(n, face), anchor=anchor, fill=color)


def board(w, h, title, sub):
    im = Image.new("RGB", (w, h), art.PAPER)
    ImageDraw.Draw(im).rectangle((0, 0, w, 98), art.PINE)
    label(im, 30, 33, title, 32, art.MILK, "serif")
    label(im, 31, 73, sub, 19, art.GILT)
    return im


def studies():
    # The full turnarounds and separated assemblies for all 40 are on the art plates.
    # Supplement them with finish chips and registered extremes for each mechanism.
    im = board(
        1260, 700, "01–04   /   Salon finishes", "Display sRGB    •    grayscale strips against the plate ground"
    )
    groups = [
        ("Enamel   /   shells, cages, stands", "ink slate night teal jade blue leaf clay cherry pink iris spruce"),
        ("Wax, petals and porcelain", "cream white mint coral pool lemon lilac lime fuchsia"),
        ("Turned metal, wood and repairs", "steel gold brass copper oak cocoa shadow tape stone"),
        (
            "Light   /   screen skies and flame",
            "254299 2188E9 37A3D7 FF6C70 4173DD C435CF 44229E FF8B1F FFFFCE pearl",
        ),
    ]
    for j, (name, names) in enumerate(groups):
        top = 123 + j * 145
        label(im, 32, top, name, 21, face="bold")
        for i, key in enumerate(names.split()):
            x, col = 32 + 100 * i, "#" + PAINT.get(key, key)
            swatch = Image.new("RGB", (93, 45), col)
            im.paste(swatch, (x, top + 21))
            im.paste(swatch.convert("L").resize((93, 10)), (x, top + 66))
            label(im, x, top + 90, key if key in PAINT else "gradient", 16)
            label(im, x, top + 110, col, 17, art.MUTED)
    im.save(OUT / "palette.png")

    examples = []
    for num in range(1, 5):
        for row, angle, _, data in art.studies(num):
            if ROWS.index(row) in SAMPLES:
                examples.append((row, angle, data))
    joints = board(
        1330,
        1350,
        "Rigid assemblies",
        "BODY is the mount root    •    red crosses mark the shared pivot    •    axes in shop space",
    )
    draw = ImageDraw.Draw(joints)
    for i, (row, angle, (full, body, child, pivot)) in enumerate(examples):
        j = row["joints"][0]
        y = 110 + 246 * i
        label(joints, 28, y + 46, row["name"], 23, face="serif")
        label(joints, 28, y + 88, "body  /  " + row["placement"], 18)
        axis = {"X": "−X", "Y": "+Y", "Z": "−Z"}[j["axis"]]
        label(joints, 28, y + 126, "└ " + j["name"] + "   " + axis, 21, "#AA4438")
        label(joints, 28, y + 164, j["motion"].upper() + f"   {j['seconds']} s", 18, art.MUTED)
        art.draw_view(joints, full, (280, y + 13, 245, 215), angle)
        k = 195 / np.ptp(full[0] @ projection(angle).T, axis=(0, 1))[:2].max()
        a, b = [
            art.draw_view(joints, part, (x, y + 13, 285, 215), angle, k, point=pivot)
            for x, part in ((575, body), (1000, child))
        ]
        for t in np.arange(0, 1, 0.04):
            draw.line([tuple(a + u * np.subtract(b, a)) for u in (t, t + 0.022)], "#B24632", 2)
        for x, v in (a, b):
            for col, width in ((art.PAPER, 6), ("#B24632", 3)):
                draw.line((x - 9, v, x + 9, v), col, width)
                draw.line((x, v - 9, x, v + 9), col, width)
        if j["motion"] == "slide":
            draw.line((892, y + 70, 960, y + 70), art.BRONZE, 3)
        else:
            draw.arc((894, y + 35, 964, y + 105), 166, 360, art.BRONZE, 3)
        draw.polygon([(956, y + 63), (969, y + 70), (956, y + 77)], art.BRONZE)
        draw.line((28, y + 243, 1300, y + 243), art.RULE, 1)
    joints.save(OUT / "joints.png")

    poses = board(
        1640,
        1310,
        "Motion targets",
        "Fixed scale in each row    •    quarter turns for fans    •    left, rest, right for oscillation and travel",
    )
    for i, txt in enumerate(["FRONT", "LEFT", "BACK", "RIGHT", "ASSEMBLED", "A", "B", "C"]):
        label(poses, 120 + 200 * i, 132, txt, 18, anchor="mm")
    for i, (row, angle, (full, body, child, pivot)) in enumerate(examples):
        y = 160 + 228 * i
        j = row["joints"][0]
        axis = "XYZ".index(j["axis"])
        seq = [(a, 0) for a in [(0, 0), (-90, 0), (180, 0), (90, 0), angle]]
        seq += [(angle, t) for t in ([0, 0.25, 0.5] if j["motion"] == "spin" else [-1, 0, 1])]
        scale = 153 / max(row["sizeStuds"])
        for col, (view, step) in enumerate(seq):
            amount = step * j["amplitude"]
            p, n, c, m = child
            if j["motion"] == "slide":
                p = p + np.eye(3)[axis] * amount
            else:
                r = art.turn(amount, axis)
                p, n = (p - pivot) @ r.T + pivot, n @ r.T
            data = tuple(np.concatenate((a, b)) for a, b in zip(body, (p, n, c, m)))
            x = 20 + col * 200
            ImageDraw.Draw(poses).line((x, y + 178, x + 190, y + 178), art.RULE)
            art.draw_view(poses, data, (x, y, 190, 178), view, scale)
        label(poses, 27, y + 198, row["name"] + "    /    " + j["name"].upper(), 19)
    poses.save(OUT / "poses.png")


class Pattern:
    """Read dimensions and paint calls only. Blender creates its own production topology."""

    joint = art.Drawing.joint
    edge = art.Study.edge

    def __init__(self):
        self.group, self.parts, self.joints, self.finish = "body", {"body": []}, [], None

    def __getattr__(self, op):
        if op not in ("box", "oval", "lathe", "pot", "disc", "rod", "path", "ring", "flat", "solid", "flatten"):
            raise AttributeError(op)

        def record(*args, **kw):
            self.parts[self.group].append((op, self.finish, args, kw))

        return record


def patterns():
    for index, row in enumerate(ROWS):
        category, i = divmod(index, 10)
        name, mount, _, _, *args = art.original.COLLECTIONS[row["category"]][0][i]
        assert name == row["name"] and mount == row["placement"]
        pat = Pattern()
        art.DRAW[category](pat, i, mount, *args)
        assert list(pat.parts) == ["body"] + [j["name"] for j in row["joints"]]
        yield dict(row=row, parts=pat.parts, socket=pat.joints[0]["pivot"] if pat.joints else None)


def build():
    doc = dict(palette=PAINT, patterns=list(patterns()))
    (WORK / "drawings.json").write_text(json.dumps(doc, default=lambda x: x.tolist()))
    subprocess.run(
        [BLENDER, "-b", "--factory-startup", "--python-exit-code", "1", "-P", HERE / "build_decor_01_04.py"],
        cwd=ROOT,
        check=True,
    )


def decode():
    ids = [r["name"].lower().replace(" ", "_") for r in ROWS]
    assert len(set(ids)) == 40
    return dump(
        "local ids = {"
        + ", ".join(map(json.dumps, ids))
        + "}\n"
        + """
local decoder = load("shared/MeshData")
for _, id in ids do
    local data = load("shared/meshes/decor/" .. id)
    local d = decoder.decode(data)
    assert(#d.positions == data.n and #d.tris == data.t, id)
    assert(#d.bones == 1 and d.bones[1].name == "body", id)
    local p = {}
    for k, v in d.positions do
        assert(d.colors[k] and d.tags[k] and d.skin[k].ids[1] == 1 and d.skin[k].weights[1] == 1, id)
        p[k] = {v.X, v.Y, v.Z}
    end
    for _, t in d.tris do
        assert(d.tags[t[1]] == d.tags[t[2]] and d.tags[t[1]] == d.tags[t[3]], id)
    end
    emit({id=id, p=p, n=d.normals, c=d.colors, tags=d.tags, t=d.tris, motion=data.motion})
end
"""
    )


SHOP = np.array([-1, 1, -1])


def posed(item, phase):
    """Shop-space rigid motion at a phase in turns."""
    p, n, c, t = [np.asarray(item[k]) for k in ("p", "n", "c", "t")]
    if "motion" in item:
        m = item["motion"]
        mask = np.array(item["tags"]) == m["piece"]
        a = np.asarray(m["axis"])
        pivot = np.asarray(m["pivot"])
        amount = phase * 2 * np.pi if m["kind"] == "spin" else m["amplitude"] * np.sin(2 * np.pi * phase)
        if m.get("slide"):
            p[mask] += amount * a
        else:
            r = art.turn(np.degrees(amount) * a.sum(), np.argmax(abs(a)))
            p[mask] = (p[mask] - pivot) @ r.T + pivot
            n[mask] = n[mask] @ r.T
    return p, n, c, t - 1


def validate(row, item):
    key = item["id"]
    assert "stamp_" + key == row["id"]
    p, n, c, t = posed(item, 0)
    assert len(p) == len(n) == len(c) and 0 < len(t) <= 1500, key
    assert np.array_equal(np.unique(t), np.arange(len(p))), key
    assert np.allclose(np.linalg.norm(n, axis=1), 1, atol=0.00002), key
    assert (c >= 0).all() and (c <= 1).all(), key
    a, b, d = p[t].transpose(1, 0, 2)
    face = np.cross(b - a, d - a)
    front = (face * n[t].mean(axis=1)).sum(1)
    assert (front > 0).all(), (key, "folded, reversed or degenerate faces", np.flatnonzero(front <= 0))
    m = item.get("motion")
    assert bool(m) == row["animated"]
    assert set(item["tags"]) == {"body"} | {j["name"] for j in row["joints"]}, key
    if m:
        j = row["joints"][0]
        assert (m["piece"], m["kind"]) == (
            j["name"],
            dict(rotor="spin", show="screen", meter="swing", flame="flicker")[j["name"]],
        )
        assert np.allclose(m["pivot"], j["pivot"] * SHOP) and np.allclose(
            m["axis"], np.eye(3)["XYZ".index(j["axis"])] * SHOP
        ), key
        assert np.isclose(m["speed"] * j["seconds"], 2 * np.pi)
        slide = j["motion"] == "slide"
        assert bool(m.get("slide")) == slide
        assert np.isclose(m["amplitude"], j["amplitude"] if slide else np.radians(j["amplitude"]))
        assert np.allclose(posed(item, 1)[0], p)
    dims = np.array(row["sizeStuds"])
    lo = -dims / 2
    axis = 2 if row["placement"] == "wall" else 1
    ceiling = row["placement"] == "ceiling"
    lo[axis] = -dims[axis] if ceiling else 0
    hi = lo + dims
    # Allow for half a 16-bit position step on the largest item.
    eps = 0.00006
    fixed = (p * SHOP)[np.asarray(item["tags"]) == "body", axis]
    assert abs(fixed.max() if ceiling else fixed.min()) < eps, key
    for s in np.arange(64 if m else 1) / 64:
        pos = posed(item, s)[0] * SHOP
        assert np.all(pos >= lo - eps) and np.all(pos <= hi + eps), (key, s)


def check():
    items = decode()
    assert len(items) == 40
    for row, item in zip(ROWS, items):
        validate(row, item)
    counts = [len(item["t"]) for item in items]
    source = sum((MESH / (item["id"] + ".luau")).stat().st_size for item in items)
    vertices = sum(len(item["p"]) for item in items)
    print(f"Decoded {len(items)} models, {sum('motion' in x for x in items)} movers, {vertices} vertices.")
    print(
        f"{sum(counts)} triangles ({min(counts)}-{max(counts)}), {source} source bytes, {22 * vertices + 6 * sum(counts)} packed."
    )
    return items


def camera_mesh(item, view, phase=0):
    # Use the plate camera and its matte lighting on the decoded geometry. Cull
    # backfaces explicitly. No design surfaces, material IDs, or glow overlays.
    p, n, c, t = posed(item, phase)
    p *= SHOP
    n *= SHOP
    a, b, d = p[t].transpose(1, 0, 2)
    visible = t[np.cross(b - a, d - a) @ projection(view)[2] > 0]
    return p[visible], n[visible], c[visible] * 255, np.zeros(len(visible), np.int32)


def thumbnails(items):
    """Lock framing to the whole range of motion. Each cell is 64 physical pixels."""
    from salon_plates import raster

    im = board(
        1320,
        1270,
        "Decoded motion   /   64 px",
        "Fans advance by a third of the blade spacing    •    rest and both extremes    •    three views for fixed pieces",
    )
    for i, (row, item) in enumerate(zip(ROWS, items)):
        x, y = 22 + (i // 10) * 325, 110 + (i % 10) * 115
        label(im, x, y + 14, f"{i // 10 + 1:02}.{i % 10 + 1:02}   {row['name']}", 17)
        shots = []
        phases = (0, 0.25, 0.75)
        if row["category"] == "fans":
            # Quarter turns look stationary on four- and eight-bladed fans.
            blades = art.original.COLLECTIONS["fans"][0][row["row"] - 1][-1]
            phases = (0, 1 / (3 * blades), 2 / (3 * blades))
        for k, phase in enumerate(phases):
            view = (26, -31) if row["placement"] == "ceiling" else (8, 6)
            if not row["animated"]:
                view = (90 * k, 7)
            R = projection(view)
            p, n, c, m = camera_mesh(item, view, phase)
            shots.append((p @ R.T, n @ R.T, c, m))
        points = np.concatenate([shot[0] for shot in shots]).reshape(-1, 3)
        center = (points.max(0) + points.min(0)) / 2
        scale = 120 / np.ptp(points[:, :2], axis=0).max()
        for k, (p, n, c, m) in enumerate(shots):
            pos = (p - center) * [scale, -scale, scale] + [64, 64, 0]
            rgba, _ = raster(pos, n, c, m, 128, 128, 120)
            tile = Image.fromarray(rgba).resize((64, 64), Image.Resampling.LANCZOS)
            im.paste(tile, (x + 10 + 96 * k, y + 34), tile)
        ImageDraw.Draw(im).line((x, y + 109, x + 295, y + 109), art.RULE)
    im.save(OUT / "motion.png")


def render(items):
    cols, rows = 4, 10
    w, h = 736, 350
    im = board(
        cols * w + 40,
        rows * h + 200,
        "Salon collection    /    01–04",
        "DESIGN  /  DECODED MESH     •     40 items at rest     •     one matte finish on the export     •     triangle counts include moving pieces",
    )
    g = ImageDraw.Draw(im)
    for i, cat in enumerate(art.CAT["categories"][:cols]):
        plate = Image.open(art.OUT / Path(cat["sheet"]).name).convert("RGB")
        x = 20 + i * w
        label(im, x + 15, 129, f"{i + 1:02}   /   {cat['name'].split('   /   ')[1]}", 24, face="serif")
        label(im, x + 16, 164, "DESIGN", 18, art.BRONZE)
        label(im, x + w // 2, 164, "DECODED MESH", 18)
        for j in range(rows):
            y = 185 + j * h
            row, item = ROWS[i * rows + j], items[i * rows + j]
            top = 298 + 468 * j
            ref = plate.crop((939, top + 2, 1513, top + 466)).resize((350, 283), Image.Resampling.LANCZOS)
            im.paste(ref, (x + 9, y))
            g.rectangle((x + w // 2, y, x + w - 10, y + 282), "#F9E9CC")
            angle = (26, -31) if row["placement"] == "ceiling" else (20, 12)
            art.draw_view(
                im, camera_mesh(item, angle), (x + w // 2 + 14, y + 13, 332, 252), angle, shadow=row["placement"]
            )
            label(im, x + 10, y + 312, f"{j + 1:02}", 20, art.BRONZE)
            label(im, x + 54, y + 312, row["name"], 24, face="serif")
            label(
                im,
                x + w - 12,
                y + 312,
                f"{row['placement'].upper()}    {len(item['t']):,} TRI",
                20,
                art.MUTED,
                anchor="rm",
            )
            g.line((x + 8, y + 338, x + w - 11, y + 338), art.RULE, 2)
        im.crop((x, 100, x + w, rows * h + 190)).resize((482, 2350)).save(WORK / (cat["id"] + ".png"))
    im.save(OUT / "contact.jpg", quality=94, subsampling=0)


if __name__ == "__main__":
    WORK.mkdir(exist_ok=True, parents=True)
    OUT.mkdir(exist_ok=True, parents=True)
    if sys.argv[1] == "studies":
        studies()
    elif sys.argv[1] == "build":
        build()
    elif sys.argv[1] == "check":
        check()
    elif sys.argv[1] == "render":
        items = check()
        render(items)
        thumbnails(items)
