"""Design sheets of the second decoration collection, drawn BEFORE any mesh: palette, all-side turnaround, numbered part breakdown.

    python design/art/decor_more/sheet.py trees            (one plate; the drawings are in design/art/decor_more/trees.py)

A drawing is a function named like the piece's id: `def coconut_shy(s): ...` with s = Sketch. Studs, X right, Y up, Z toward the viewer.
Floor and counter pieces stand on y = 0, ceiling pieces hang from y = 0, wall pieces have their back on z = 0.
s.part("trunk") starts a part; everything after it belongs to it. The mesh keeps the same axes, names and colours (tools/blender/decor_more)."""
import importlib, json, re, sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path[:0] = [str(HERE), str(HERE.parent)]
import salon_plates as sp
from decor_v2 import ANGLES, BRONZE, DEEP, GILT, LABELS, MUTED, PINE, RULE, Plate
from palette import PAINT

sp.PAINT.update(PAINT)
sp.color.cache_clear()
U = 20              # drawing units in a stud
OUT = ROOT / "design/png/art/decor_more"
BOOK = json.loads((HERE.parent / "decor_more.json").read_text(encoding="utf8"))["items"]


def key(name):
    return re.sub("[^a-z0-9]+", "_", name.lower()).strip("_")


def turned(rx=0, ry=0, rz=0):
    """Degrees, about X then Y then Z."""
    return sp.turn(rz, 2) @ sp.turn(ry, 1) @ sp.turn(rx, 0)


def curve(pts, n=5):
    """Catmull-Rom through the points."""
    P = np.asarray(pts, float)
    if len(P) < 3:
        return P
    g = lambda i: P[min(max(i, 0), len(P) - 1)]
    out = [0.5 * (2 * g(i) + (g(i + 1) - g(i - 1)) * t + (2 * g(i - 1) - 5 * g(i) + 4 * g(i + 1) - g(i + 2)) * t * t
                  + (3 * g(i) - g(i - 1) - 3 * g(i + 1) + g(i + 2)) * t ** 3) for i in range(len(P) - 1) for t in np.arange(n) / n]
    return np.array(out + [P[-1]])


class Sketch:
    """Colours are names of palette.py, or a pair (bottom, top). a = degrees about Z, or turned(rx, ry, rz)."""

    def __init__(self):
        self.d, self.names, self.used = sp.Study(), [], []
        self.part("body")

    def part(self, name):
        self.d.group = name
        self.d.parts.setdefault(name, [])

    def ink(self, c):
        for k in c if isinstance(c, tuple) else (c,):
            if k not in self.used:
                self.used.append(k)
        return c

    def glow(self, on=True):
        self.d.finish = sp.LIGHT if on else None

    def box(self, c, x, y, z, w, h, d, a=0, cut=.09):
        self.d.box(self.ink(c), x * U, y * U, z * U, w * U, h * U, d * U, a, cut)

    def ball(self, c, x, y, z, w, h=None, d=None, a=0):
        self.d.oval(self.ink(c), x * U, y * U, z * U, w * U, (h or w) * U, (d or w) * U, a)

    def lathe(self, c, x, y, z, prof, a=0):
        """prof = [(radius, height), ...] from the bottom up, round the Y axis."""
        self.d.lathe(self.ink(c), x * U, y * U, z * U, [(max(r, .002) * U, h * U) for r, h in prof], a=a)

    def cyl(self, c, x, y, z, r1, r2, h, a=0):
        b = min(r1, r2, h) * .2
        self.lathe(c, x, y, z, [(r1 - b, 0), (r1, b), (r2, h - b), (r2 - b, h)], a)

    def ring(self, c, x, y, z, r, t, a=0):
        self.d.ring(self.ink(c), x * U, y * U, z * U, r * U, t * U, a=a)

    def slab(self, c, x, y, z, outline, depth, a=0):
        """An outline in X, Y with a depth in Z."""
        self.d.solid([[(u * U, v * U, w * U) for u, v in outline] for w in (-depth / 2, depth / 2)], self.ink(c), (x * U, y * U, z * U), a)

    def tube(self, c, pts, r, r2=None, n=5, sides=10):
        P = curve(pts, n) * U
        T = np.gradient(P, axis=0)
        T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
        up = np.array([0, 0, 1.]) if abs(T[0][2]) < .9 else np.array([1., 0, 0])
        rings, ns = [], []
        for i, (p, t) in enumerate(zip(P, T)):
            up = up - t * (up @ t)
            up /= np.linalg.norm(up)
            q = np.array([up * cos(k * 2 * pi / sides) + np.cross(t, up) * sin(k * 2 * pi / sides) for k in range(sides)])
            ns.append(q)
            rings.append(p + q * U * (r + ((r if r2 is None else r2) - r) * i / (len(P) - 1)))
        self.d.solid(rings, self.ink(c), (0, 0, 0), 0, ns)

    def leaf(self, c, base, way, length, width, droop=.25, shape=((0, 0), (.18, .72), (.45, 1), (.75, .72), (1, 0)), fold=.2):
        """A creased leaf along `way` that falls by droop. shape = (how far along, how wide) of its outline."""
        lo, hi = c if isinstance(c, tuple) else (c, c)
        self.ink(c)
        lo, hi = sp.color(lo), sp.color(hi)
        way = np.asarray(way, float) / np.linalg.norm(way)
        side = np.cross(way, [0, 1, 0]) if abs(way[1]) < .97 else np.array([1., 0, 0])
        side /= np.linalg.norm(side)
        rows, paint = [], []
        for t, w in shape:
            p = np.asarray(base, float) + way * length * t - np.array([0, 1, 0]) * droop * length * t * t
            tan = way - np.array([0, 2, 0]) * droop * t
            n = np.cross(side, tan / np.linalg.norm(tan))
            rows.append([p - side * w * width / 2 + n * fold * w * width / 2, p, p + side * w * width / 2 + n * fold * w * width / 2])
            paint.append([lo + (hi - lo) * t] * 3)
        P, C = np.array(rows) * U, np.array(paint)
        quad = lambda A: np.concatenate([np.stack(f, 2).reshape(-1, 3, 3) for f in (
            (A[:-1, :-1], A[1:, :-1], A[:-1, 1:]), (A[1:, :-1], A[1:, 1:], A[:-1, 1:]))])
        t, col = quad(P), quad(C)
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        good = np.linalg.norm(n, axis=1) > 1e-6
        t, col, n = t[good], col[good], n[good]
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        self.d.parts[self.d.group].append((t, np.repeat(n[:, None], 3, 1), col, sp.PLASTIC))


def plate(category):
    module = importlib.import_module(category)
    rows = [i for i in BOOK if i["category"] == category and hasattr(module, key(i["name"]))]
    missing = [i["name"] for i in BOOK if i["category"] == category and i not in rows]
    H, TOP = 560, 298
    b = Plate(3210, TOP + H * len(rows) + 80)
    g = b.g
    b.header("SECOND COLLECTION", category.title(), "Width × height × depth in studs", "Drawn before the mesh. Six views share a scale; parts are pulled out from the middle.")
    x1, x2, x3 = 560, 1130, 2210
    for x, label in ((60, "DESIGN  /  PALETTE"), ((x1 + x2) // 2, "ASSEMBLED"), ((x2 + x3) // 2, "SIX VIEWS"), ((x3 + 3154) // 2, "PARTS")):
        b.text(x, 260, label, 27, PINE if x != 60 else MUTED, "mono", "lm" if x == 60 else "mm")
    for j, row in enumerate(rows):
        s = Sketch()
        getattr(module, key(row["name"]))(s)
        parts = {k: v for k, v in s.d.parts.items() if v}
        s.d.parts = parts
        whole = sp.collect(s.d)
        whole = (*whole[0], whole[1])
        size = np.ptp(whole[0], axis=(0, 1)) / U
        y = TOP + j * H
        g.rectangle((x1, y, x2, y + H - 1), "#F9E9CC")
        g.rectangle((x3, y, 3155, y + H - 1), "#EAF1E7")
        g.line((54, y, 3156, y), RULE, 2)
        b.grade(75, y + 40, row, 25)
        b.text(61, y + 95, row["name"], 44, DEEP, "serif", width=470)
        b.text(62, y + 145, f"{row['placement'].upper()}   {size[0]:.1f} × {size[1]:.1f} × {size[2]:.1f}", 26, PINE, "mono")
        b.note(62, y + 190, row["detail"], 470)
        for k, name in enumerate(s.used[:15]):
            u, v = 62 + k % 5 * 98, y + 345 + k // 5 * 70
            g.rectangle((u, v, u + 88, v + 36), "#" + PAINT.get(name, name), RULE)
            b.text(u, v + 48, name[:10], 17, MUTED, "mono")
        angle = (24, -14) if row["placement"] == "ceiling" else (24, 14)
        sp.draw_view(b.img, whole, (x1 + 20, y + 20, x2 - x1 - 40, H - 60), angle, shadow=row["placement"])
        cw, scale = (x3 - x2) // 3, 225 / np.ptp(whole[0], axis=(0, 1)).max()
        for k, rot in enumerate(ANGLES):
            u, v = x2 + cw * (k % 3), y + k // 3 * (H // 2)
            sp.draw_view(b.img, whole, (u + 8, v + 10, cw - 16, 240), rot, scale)
            b.text(u + cw // 2, v + H // 2 - 14, LABELS[k], 20, MUTED, "mono", "mm")
        # the parts, pushed away from the middle; a number on each and its name at the side
        mid = (whole[0].min((0, 1)) + whole[0].max((0, 1))) / 2
        bits, at = [], {}
        for name, value in parts.items():
            data, mats = sp.collect(s.d, name)
            p, n, c = data
            c0 = (p.min((0, 1)) + p.max((0, 1))) / 2
            push = (c0 - mid) * .75
            bits.append((p + push, n, c, mats))
            at[name] = c0 + push
        blown = tuple(np.concatenate(q) for q in zip(*bits))
        box = (x3 + 10, y + 15, 660, H - 30)
        spots = []
        for k, (name, p) in enumerate(at.items()):
            spots.append((sp.draw_view(b.img if not k else b.img.copy(), blown, box, angle, point=p), name))
        for k, ((u, v), name) in enumerate(spots):
            g.ellipse((u - 15, v - 15, u + 15, v + 15), PINE, "white", 2)
            b.text(u, v, str(k + 1), 19, "white", "bold", "mm")
            b.text(x3 + 690, y + 40 + k * 34, f"{k + 1}  {name}", 22, DEEP, "mono", width=250)
    b.footer("Shared palette: design/art/decor_more/palette.py")
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / (category + ".png")
    b.img.save(path, compress_level=5)
    print(path, "" if not missing else "not drawn yet: " + ", ".join(missing))


if __name__ == "__main__":
    for name in sys.argv[1:]:
        plate(name)
