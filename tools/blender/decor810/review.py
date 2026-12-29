"""Decode the shipped modules in Luau, verify the full sweep, then draw the comparison in the plate light."""
import io
import json
from math import pi
from pathlib import Path
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
TEMP = HERE.parent / "_out/decor810"
OUT = ROOT / "design/png/decor"
MODULES = ROOT / "src/shared/meshes/decor"
sys.path.insert(0, str(ROOT / "design/art"))
from salon_plates import draw_view, projection
from plates import turn

CATEGORIES = ("tanks", "trophies", "clocks")
ITEMS = [r for r in json.loads((ROOT / "design/art/decor.json").read_text(encoding="utf8"))["items"]
         if r["category"] in CATEGORIES]


def decode():
    tools = ROOT / "tools/analysis"
    cli = tools / "bin/luau.exe"
    shims = (tools / "selftest.luau").read_text(encoding="utf8").split("-- CFrame (position")[0]
    source = (ROOT / "src/shared/MeshData.luau").read_text(encoding="utf8")
    ids = [row["name"].lower().replace(" ", "_") for row in ITEMS]
    assert len(set(ids)) == 30
    lines = [shims, "local Vector3, Vector2, Color3 = V3, V2, C3",
             "local MeshData = (function()", source, "end)()", "local items = {}",
             "local ids = {" + ", ".join(json.dumps(key) for key in ids) + "}"]
    for key in ids:
        lines += [f"items.{key} = (function()", (MODULES / (key + ".luau")).read_text(), "end)()"]
    lines.append((HERE / "decode.luau").read_text())
    TEMP.mkdir(exist_ok=True, parents=True)
    runner = TEMP / "check.gen.luau"
    runner.write_text("\n".join(lines), encoding="utf8")
    text = subprocess.check_output([cli if cli.exists() else shutil.which("luau"), runner], text=True)
    stream = io.StringIO(text)
    for key, row in zip(ids, ITEMS):
        found, vertices, triangles = stream.readline().split()
        assert key == found
        header = stream.readline().split()
        motion = None
        if header != ["fixed"]:
            speed, amplitude, slide, *vectors = map(float, header[2:])
            axis, pivot = np.reshape(vectors, (2, 3))
            joint, = row["joints"]
            assert header[0] == joint["name"] and abs(speed*joint["seconds"] - 2*pi) < 1e-8, key
            assert np.allclose(pivot, np.array(joint["pivot"]) * [-1, 1, -1]), key
            assert bool(slide) == (joint["motion"] == "slide"), key
            spin = joint["motion"] == "spin"
            assert header[1] == ("spin" if spin else "swing"), key
            assert np.array_equal(axis, [-1, 0, 0] if slide else [0, 0, 1 if spin else -1]), key
            if not spin:
                assert np.isclose(amplitude, joint["amplitude"] * (1 if slide else pi/180)), key
            motion = (axis, pivot, spin, slide, amplitude)
        assert bool(motion) == row["animated"], key
        v = np.loadtxt(stream, max_rows=int(vertices))
        t = np.loadtxt(stream, max_rows=int(triangles), dtype=int)
        yield key, row, v, t, motion
    assert not stream.read().strip()


def pose(v, motion, phase):
    p, normals = v[:, :3].copy(), v[:, 3:6].copy()
    if motion:
        axis, pivot, spin, slide, amplitude = motion
        moving = v[:, 9] == 2
        angle = 2*pi*phase if spin else np.sin(2*pi*phase)*amplitude
        if slide:
            p[moving] += axis * angle
        else:
            r = turn(np.degrees(angle)*axis[2])
            p[moving] = (p[moving] - pivot) @ r.T + pivot
            normals[moving] = normals[moving] @ r.T
    return p, normals


def check(key, row, v, t, motion):
    size = np.array(row["sizeStuds"])
    low, high = -size/2, size/2
    wall = row["placement"] == "wall"
    if wall:
        low[2], high[2] = -size[2], 0
    else:
        low[1], high[1] = 0, size[1]
    tol = .00008  # half a quantization step plus float rounding
    fixed = v[v[:, 9] == 1, :3]
    assert abs(fixed[:, 2].max() if wall else fixed[:, 1].min()) < tol, key
    poses = []
    for phase in np.linspace(0, 1, 121 if motion else 1):
        p, _ = pose(v, motion, phase)
        gap = np.minimum(p.min(0)-low, high-p.max(0))
        assert gap.min() > -tol, (key, phase, gap)
        if motion:
            poses.append(p[v[:, 9] == 2])
    assert np.allclose(p, v[:, :3]), key
    if motion:
        # Conservative test: even the bounding box of the entire stroke clears each fixed triangle.
        points = np.vstack(poses)
        body = v[t[v[t[:, 0], 9] == 1], :3]
        overlap = (body.max(1) >= points.min(0)) & (body.min(1) <= points.max(0))
        assert not overlap.all(1).any(), key + " has an obstructed motion envelope"
    print(f"{key:20} {len(t):4} tris   {len(v):4} vertices   {(MODULES / (key + '.luau')).stat().st_size:5} bytes")


def render(page, rect, row, v, t, motion, phase=0, angle=None):
    if angle is None:
        angle = (15, 9) if row["category"] == "tanks" else (20, 12)
    p, normals = pose(v, motion, phase)
    p, normals = p * [-1, 1, -1], normals * [-1, 1, -1]
    # Respect one-sided faces. No geometry, colour or material comes from the input drawings.
    a, b, c = p[t].transpose(1, 0, 2)
    front = (np.cross(b-a, c-a) @ projection(angle)[2]) > 0
    f = t[front]
    data = p[f], normals[f], v[f, 6:9]*255, np.zeros(len(f), dtype=int)
    draw_view(page, data, rect, angle, shadow=row["placement"])


def sheet(rows):
    ink, pine, paper = "#142E2C", "#0D4138", "#FFFAEF"
    page = Image.new("RGB", (2400, 3660), paper)
    g = ImageDraw.Draw(page)
    def label(x, y, text, size=23, color=ink, face="consola.ttf"):
        g.text((x, y), text, color, ImageFont.truetype(face, size), anchor="lm")
    g.rectangle((0, 0, 2400, 154), pine)
    label(36, 47, "Salon collection    /    08 – 10", 38, paper, "georgiab.ttf")
    label(1210, 47, "Design and decoded MeshData   ·   30 objects   /   20 moving groups", 27, "#F5C765")
    for k, title in enumerate(("Aquariums", "Trophies", "Clocks")):
        x = 800*k
        label(x+36, 112, f"{8+k:02}   {title.upper()}", 26, paper)
        label(x+417, 112, "DESIGN   /   EXPORT", 24, "#F5C765")
        ref = Image.open(ROOT / f"design/png/art/decor_v2/{k+8:02}_{CATEGORIES[k]}.png").convert("RGB")
        for i in range(10):
            _, row, v, t, motion = rows[k*10 + i]
            y, sy = 155 + i*350, 298 + i*468
            label(x+35, y+29, row["name"], 26, ink, "georgiab.ttf")
            label(x+475, y+29, f"{len(t):,} tris  /  {row['placement']}", 22)
            g.rectangle((x+20, y+55, x+779, y+341), "#F9E9CC")
            mid = 1514 if k == 1 else 1226
            tile = ref.crop((mid-282, sy+3, mid+282, sy+451))
            tile.thumbnail((358, 281), Image.Resampling.LANCZOS)
            page.paste(tile, (x+210-tile.width//2, y+198-tile.height//2))
            render(page, (x+426, y+71, 328, 254), row, v, t, motion)
            g.line((x+400, y+68, x+400, y+328), "#D6BD90", 2)
    OUT.mkdir(exist_ok=True, parents=True)
    page.save(OUT / "08-10_comparison.jpg", quality=94, subsampling=0)


def inspections(rows):
    """Small-size and reverse views of the decoded pieces. Inspect clockwise and both swing extremes."""
    for k, category in enumerate(CATEGORIES):
        page = Image.new("RGB", (1150, 10 * 142 + 57), "#FFF6E3")
        g = ImageDraw.Draw(page)
        font = ImageFont.truetype("consola.ttf", 18)
        headings = ["AT REST", "QUARTER", "3/4 CYCLE", "SIDE", "BACK", "64 PX"]
        angles = [(0, 0), (0, 0), (0, 0), (86, 5), (160, 10), (16, 10)]
        if category == "trophies":
            headings[1:3] = ["TOP", "REVERSE 3/4"]
            angles[1:3] = [(0, 80), (-35, 7)]
        for j, label in enumerate(headings):
            g.text((255+154*j, 24), label, "#0D4138", font, anchor="mm")
        for i, (_, row, v, t, motion) in enumerate(rows[k*10:k*10+10]):
            y = 50 + 142*i
            g.line((15, y, 1135, y), "#E2C994")
            g.text((14, y+69), row["name"], "#142E2C", font, anchor="lm")
            for j, angle in enumerate(angles):
                w, h = (76, 78) if j == 5 else (148, 130)
                render(page, (255+154*j-w//2, y+69-h//2, w, h), row, v, t, motion,
                       (.0, .25, .75, .0, .0, .0)[j], angle)
        page.save(TEMP / (category + "_views.jpg"), quality=92)


if __name__ == "__main__":
    rows = list(decode())
    for args in rows:
        check(*args)
    assert len(rows) == 30 and sum(bool(row[-1]) for row in rows) == 20
    print("All 30 modules passed decode, winding, tag, joint and swept mount checks")
    if "--check" not in sys.argv:
        sheet(rows)
        inspections(rows)
