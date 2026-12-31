"""Design sheet of the "lost property" surprise: python design/art/surprises/lostproperty/sheet.py  -> sheet.png beside it.

The items are drawn from the curves of tools/blender/lost_property.py at DETAIL 3, customer and glove from design/rig.json (poses, volumes),
so drawing, mesh and rig cannot drift apart. Everything goes through one small ink-and-flat-colour rasteriser: Scene.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path[:0] = [str(ROOT / "tools/blender"), str(ROOT / "design")]
import gen_sheets as gs  # noqa: E402
import lost_property as lp  # noqa: E402

lp.DETAIL = 3
SS = 2
INK, PAPER, CARD, GREY, RED = "#2A2140", "#FAF8F4", "#FFFFFF", "#6B6580", "#C62B55"
rgb = lambda h: np.array(lp.mk.hex_rgb(h), float) / 255
unit = lp.unit


class Draw:
    """Collects what an item's builder adds (the part of propkit.Geo they use). Every colour of an item gets its own ink line."""

    def __init__(self):
        self.parts, self.stack = [], [(np.ones(3), np.zeros(3))]

    @contextmanager
    def at(self, x=0, y=0, z=0, s=(1, 1, 1)):
        k, o = self.stack[-1]
        self.stack.append((k * s, o + k * [x, y, z]))
        yield
        self.stack.pop()

    def add(self, P, N, T, c):
        c = np.broadcast_to(np.asarray(c, float), (len(P), 3))
        k, o = self.stack[-1]
        self.parts.append((np.asarray(P, float) * k + o, unit(np.asarray(N, float) / k), np.asarray(T, int), c))


def item(name):
    g = Draw()
    lp.build(g, name)
    keys = {}
    out = []
    for P, N, T, c in g.parts:
        k = keys.setdefault(tuple(np.round(c.mean(0), 1)), len(keys))
        out.append((P, N, T, c, k))
    return out


ITEM = {n: item(n) for n in lp.ITEMS}
BALL = None


def ball():
    global BALL
    if BALL is None:
        a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 25)[:-1], np.linspace(0, np.pi, 13), indexing="ij")
        P = np.stack([np.cos(a) * np.sin(b), np.cos(b), np.sin(a) * np.sin(b)], -1).reshape(-1, 3)
        i, j = np.meshgrid(np.arange(24), np.arange(12), indexing="ij")
        q = lambda x, y: ((x % 24) * 13 + y).ravel()
        BALL = P, np.r_[np.c_[q(i, j), q(i + 1, j), q(i + 1, j + 1)], np.c_[q(i, j), q(i + 1, j + 1), q(i, j + 1)]]
    return BALL


class Scene:
    def __init__(self, w, h, yaw=0, pitch=0, scale=100, look=(0, 0, 0), light=(.5, .75, .75)):
        self.w, self.h, self.s = w * SS, h * SS, scale * SS
        a, e = math.radians(yaw), math.radians(pitch)
        front = np.array([math.sin(a), 0, -math.cos(a)])
        self.r, self.d = np.array([-math.cos(a), 0, -math.sin(a)]), front * math.cos(e) + np.array([0, math.sin(e), 0])
        self.u = np.array([0, math.cos(e), 0]) - front * math.sin(e)
        self.A = np.stack([self.r, self.u, self.d])
        self.look = np.asarray(look, float)
        self.light = unit(np.asarray(light, float))
        self.z = np.full((self.h, self.w), -1e9)
        self.id = np.zeros((self.h, self.w), int)
        self.rgb = np.zeros((self.h, self.w, 3))
        self.n, self.over = 0, []

    def px(self, P):
        q = (np.asarray(P, float) - self.look) @ self.A.T
        return np.stack([self.w / 2 + q[..., 0] * self.s, self.h / 2 - q[..., 1] * self.s, q[..., 2]], -1)

    def tris(self, P, N, T, C, id):
        q, n = self.px(P), np.asarray(N) @ self.A.T
        C = np.broadcast_to(C, (len(q), 3))
        for t in T:
            a, b, c = q[t]
            det = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(det) < 1e-9:
                continue
            x0, x1 = max(int(min(a[0], b[0], c[0])), 0), min(int(max(a[0], b[0], c[0])) + 2, self.w)
            y0, y1 = max(int(min(a[1], b[1], c[1])), 0), min(int(max(a[1], b[1], c[1])) + 2, self.h)
            if x0 >= x1 or y0 >= y1:
                continue
            X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
            v = ((X - a[0]) * (c[1] - a[1]) - (Y - a[1]) * (c[0] - a[0])) / det
            w = ((b[0] - a[0]) * (Y - a[1]) - (b[1] - a[1]) * (X - a[0])) / det
            z = a[2] + v * (b[2] - a[2]) + w * (c[2] - a[2])
            box = np.s_[y0:y1, x0:x1]
            ok = (v >= -1e-6) & (w >= -1e-6) & (v + w <= 1 + 1e-6) & (z > self.z[box])
            if not ok.any():
                continue
            v, w = v[ok][:, None], w[ok][:, None]
            m = unit(n[t[0]] * (1 - v - w) + n[t[1]] * v + n[t[2]] * w)
            lit = m @ self.light
            tone = np.where(lit > .86, 1.07, np.where(lit > .22, 1.0, .8))[:, None]        # three flat tones
            self.z[box][ok], self.id[box][ok] = z[ok], id
            self.rgb[box][ok] = np.clip((C[t[0]] * (1 - v - w) + C[t[1]] * v + C[t[2]] * w) * tone, 0, 1)

    def item(self, name, R=np.eye(3), at=(0, 0, 0), s=1.0):
        for P, N, T, C, k in ITEM[name]:
            self.tris(P * s @ R.T + at, N @ R.T, T, C, self.n + k + 1)
        self.n += 30

    def blob(self, c, M, color, id=None):
        """Ellipsoid c + M u."""
        P, T = ball()
        M = np.asarray(M, float)
        self.n += 1
        self.tris(P @ M.T + c, unit(P @ np.linalg.inv(M)), T, rgb(color) if isinstance(color, str) else color, id or self.n)

    def tube(self, pts, r, colors, id):
        pts = np.asarray(pts, float)
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            y = unit(b - a)
            x = unit(np.cross(y, [.3, .2, .9]))
            M = np.stack([x * r, (b - a) * 1.6, np.cross(x, y) * r], 1)
            self.blob((a + b) / 2, M, colors[i // 7 % len(colors)], id)

    def image(self, width=2.2):
        """Flat colours with an ink line wherever one thing ends and another begins."""
        w = int(round(width * SS / 2))
        edge = np.zeros_like(self.id, bool)
        for ax in (0, 1):
            a, b = [np.take(self.id, range(k, self.id.shape[ax] - 1 + k), ax) for k in (0, 1)]
            za, zb = [np.take(self.z, range(k, self.id.shape[ax] - 1 + k), ax) for k in (0, 1)]
            d = (a != b) | ((np.abs(za - zb) > .14) & (a > 0) & (b > 0))
            for k in (0, 1):
                np.logical_or.at(edge, tuple(np.array(np.where(d)) + np.array([[k * (ax == 0)], [k * (ax == 1)]])), True)
        Y, X = np.mgrid[-w:w + 1, -w:w + 1]
        fat = np.zeros_like(edge)
        for y, x in zip(Y[X * X + Y * Y <= w * w + .5], X[X * X + Y * Y <= w * w + .5]):
            fat |= np.roll(edge, (y, x), (0, 1))
        a = (self.id > 0) | fat
        out = np.where(fat[..., None], rgb(INK), self.rgb)
        im = Image.fromarray((np.dstack([out, a]) * 255).astype(np.uint8), "RGBA")
        D = ImageDraw.Draw(im)
        for f in self.over:
            f(D, im)
        return im


# ------------------------------------------------------------------------------------------- customer, glove
def frame(y, z):
    """Axes with +Y along y and -Z as near to -z as it goes."""
    y = unit(y)
    x = unit(np.cross(y, z))
    return np.stack([x, y, np.cross(x, y)], 1)


HEAD0 = np.array([0, 3.25, .12])


def customer(sc, pose, spot, pull=0.0, tuft=True, more=None):
    """The rig's customer; the hair near `spot` = (place, way out) is dragged along by `pull` studs."""
    pose = {k: dict(v) for k, v in gs.CP[pose]["bones"].items()}
    for k, v in (more or {}).items():
        pose[k] = {**pose.get(k, {}), **v}
    W, bones = gs.solve(gs.CUST, pose)
    A = np.array(W["Head"][1])
    head = lambda p: np.array(gs.to_world(W, bones, "Head", list(p)))
    ids = {}
    for p in gs.CUST["parts"]:
        if p["type"] == "mouth" or p["id"].startswith(("Tooth", "Tongue", "Hair")):
            continue
        c, M = gs.part_world(p, W, bones)
        merge = {"Head": "skin", "JawSkin": "skin", "NeckSkin": "skin", "CheekL": "skin", "CheekR": "skin", "CapeTorso": "cape", "CapeShoulderL": "cape", "CapeShoulderR": "cape"}.get(p["id"])
        if p["group"].startswith("Blush") or "Blush" in p["id"]:
            merge = "skin"
        sc.n += 1
        sc.blob(np.array(c), np.array(M), gs.COL[p["color"]]["hex"], ids.setdefault(merge, sc.n) if merge else None)
    # the hair: rows of thick locks, as the game's own
    rng = np.random.default_rng(4)
    place, way = (np.array(v, float) for v in spot)
    hair = gs.COL["hair"]["hex"]
    c, M = head((0, 3.3, .2)), A @ np.diag([1.1, .98, .98])
    sc.blob(c, M, rgb(hair) * .72)
    for row, (el, count) in enumerate(((80, 5), (62, 11), (44, 15), (26, 18), (8, 18), (-12, 15))):
        for k in range(count):
            az = 2 * math.pi * (k + .5 * (row % 2)) / count + rng.uniform(-.06, .06)
            e = math.radians(el + rng.uniform(-4, 4))
            d = np.array([math.sin(az) * math.cos(e), math.sin(e), math.cos(az) * math.cos(e)])
            if d[2] < -.52 and el < 40 or (d[2] < -.05 and el < 10):       # the face stays free
                continue
            p = np.array([0, 3.3, .2]) + d * [1.12, 1.0, 1.0]
            down = unit(np.array([d[0] * .5, -1, d[2] * .5 - .1]) - d * (np.array([d[0] * .5, -1, d[2] * .5]) @ d))
            if tuft and np.linalg.norm(p + down * .1 - place) < .3:      # the item stands here
                continue
            near = math.exp(-(np.linalg.norm(p - place) / .42) ** 2)
            p = p + way * pull * near
            along = unit(down * (1 - min(1, near * 1.6 * min(1, pull * 3))) + way * near * min(1, pull * 3) * -1.3 + d * .12)
            across = unit(np.cross(along, d))
            L = .27 + .12 * near * min(1, pull * 3)
            Q = np.stack([across * .185, along * L, np.cross(across, along) * .1], 1)
            sc.blob(head(p + down * .1), A @ Q, rgb(hair) * rng.uniform(.93, 1.1))
    m = next(p for p in gs.CUST["parts"] if p["type"] == "mouth")
    a, up, b, lo = [sc.px(gs.to_world(W, bones, n, bones[n]["head"]))[:2] for n in m["points"]]

    def mouth(D, im):
        q = lambda c: [tuple(a * (1 - t) ** 2 + (2 * c - (a + b) / 2) * 2 * t * (1 - t) + b * t * t) for t in np.linspace(0, 1, 24)]
        top, low = q(up), q(lo)
        ring = top + low[::-1]
        mask = Image.new("L", im.size)
        ImageDraw.Draw(mask).polygon(ring, fill=255)
        inside = Image.new("RGBA", im.size, gs.COL["mouth"]["hex"])
        E = ImageDraw.Draw(inside)
        gap = np.linalg.norm(np.array(up) - lo)
        E.polygon(top + [(x, y + gap * .24) for x, y in top[::-1]], fill=gs.COL["teeth"]["hex"], outline=INK, width=SS)
        t = np.array(low[12])
        E.ellipse([t[0] - gap * .4, t[1] - gap * .32, t[0] + gap * .4, t[1] + gap * .3], fill=gs.COL["tongue"]["hex"])
        im.paste(inside, (0, 0), mask)
        D.line(ring + ring[:2], fill=INK, width=int(.1 * sc.s), joint="curve")
        D.line(ring + ring[:2], fill=gs.COL["lips"]["hex"], width=int(.055 * sc.s), joint="curve")
    sc.over.append(mouth)
    return head, A


def glove(sc, pose, tip, toward, back, shoulder, size=1.0, left=False):
    """A glove whose fingertips are at `tip`, fingers pointing `toward`, back of the hand to `back`."""
    asset, bones_ = (gs.HAND_L, gs.mirror_pose(gs.HP[pose]["bones"])) if left else (gs.HAND, gs.HP[pose]["bones"])
    W, bones = gs.solve(asset, bones_)
    ends = [np.array(gs.to_world(W, bones, b, bones[b]["tail"])) for b in ("Thumb3", "Index3")]
    z = -unit(np.array(toward, float))
    y = unit(np.array(back, float) - z * (np.array(back, float) @ z))
    R = np.stack([np.cross(y, z), y, z], 1) * size
    at = np.array(tip, float) - R @ np.mean(ends, 0)
    groups = {}
    for p in asset["parts"]:
        c, M = gs.part_world(p, W, bones)
        sc.n += 1
        far = .86 if any(k in p["id"] for k in ("Ring", "Pinky", "Middle")) else 1
        sc.blob(at + R @ np.array(c), R @ np.array(M), rgb(gs.COL[p["color"]]["hex"]) * far, groups.setdefault(p["group"], sc.n))
    s, w = np.array(shoulder, float), at + R @ np.array([0, 0, .3])
    e = w + R @ np.array([0, 0, 1.5])
    t = np.linspace(0, 1, 71)[:, None]
    sc.n += 1
    sc.tube(w * (1 - t) ** 2 + e * 2 * t * (1 - t) + s * t * t, .2 * size, [rgb("#1F84AC"), rgb("#8FD0DE")], sc.n)


def scissors(sc, tip, way, side, gap):
    way, side = unit(np.array(way, float)), unit(np.array(side, float))
    for s in (-1, 1):
        d = unit(way + side * s * gap)
        n = np.cross(d, side)
        w = np.cross(n, d)
        root = np.array(tip, float) - way * .75
        sc.n += 1
        sc.blob(root + d * .4, np.stack([w * .06, d * .42, n * .02], 1), "#C9D2DC")
        sc.blob(root - d * .3 + side * -s * .1, np.stack([w * .05, d * .3, n * .04], 1), "#FF7A59")
    sc.blob(root, np.eye(3) * .06, "#3B3F55")


def burst(at, r0, r1, n, color, width=5, spread=(0, 360)):
    def f(D, im):
        for k in range(n):
            a = math.radians(spread[0] + (spread[1] - spread[0]) * (k + .5) / n)
            v = np.array([math.cos(a), -math.sin(a)])
            D.line([tuple(np.array(at) * SS + v * r * SS) for r in (r0, r1 * (1 if k % 2 else .8))], fill=INK, width=(width + 4) * SS // 2 * 2)
        for k in range(n):
            a = math.radians(spread[0] + (spread[1] - spread[0]) * (k + .5) / n)
            v = np.array([math.cos(a), -math.sin(a)])
            D.line([tuple(np.array(at) * SS + v * r * SS) for r in (r0 + 1, r1 * (1 if k % 2 else .8) - 1)], fill=color, width=width * SS // 2 * 2)
    return f


def arrow(a, b, color=RED, width=6):
    def f(D, im):
        p, q = np.array(a, float) * SS, np.array(b, float) * SS
        d = (q - p) / np.linalg.norm(q - p)
        n = np.array([-d[1], d[0]])
        D.line([tuple(p), tuple(q - d * 12 * SS)], fill=color, width=width * SS)
        D.polygon([tuple(q), tuple(q - d * 20 * SS + n * 11 * SS), tuple(q - d * 20 * SS - n * 11 * SS)], fill=color)
    return f


# ------------------------------------------------------------------------------------------- the page
W, H = 2360, 3070
page = Image.new("RGB", (W * SS, H * SS), PAPER)
D = ImageDraw.Draw(page)
fonts = {}


def text(x, y, s, size=17, bold=False, fill=INK, anchor="ls"):
    f = fonts.setdefault((size, bold), ImageFont.truetype("segoeuib.ttf" if bold else "segoeui.ttf", size * SS))
    D.text((x * SS, y * SS), s, font=f, fill=fill, anchor=anchor)


def card(x, y, w, h):
    D.rounded_rectangle([x * SS, y * SS, (x + w) * SS, (y + h) * SS], 12 * SS, fill=CARD, outline="#E6DFCF", width=SS)


def paste(sc, x, y, width=2.2):
    im = sc.image(width)
    page.paste(im, (x * SS, y * SS), im)


NAMES = dict(remote="TV remote", sandwich="Half a sandwich", shoe="Tiny shoe")
ROLE = {
    "remote": dict(shell="shell, d-pad", face="face plate", power="power, 1st colour key", key="number keys, name plate", green="colour key", yellow="colour key", blue="colour key", window="infrared window", tape="tape: the battery lid is gone"),
    "sandwich": dict(bread="crumb", crust="crust", cheese="cheese, flopped corner", ham="ham", lettuce="lettuce frill", tomato="tomato"),
    "shoe": dict(canvas="canvas", rubber="sole, toe cap", stripe="sole line, heel tab", star="star, both sides", lace="laces, bow", lining="lining", tread="tread"),
}


def palette(y):
    text(40, y, "1  Palette", 26, True)
    text(190, y, "sRGB, all SmoothPlastic. Each item has one cream part and one loud part, so it shows on dark, blonde and candy-coloured hair. Small square = the same colour in greyscale.", 16, fill=GREY)
    for c, name in enumerate(lp.ITEMS):
        x = 40 + c * 765
        card(x, y + 18, 750, 250)
        text(x + 18, y + 48, NAMES[name], 19, True)
        for i, (k, h) in enumerate(lp.PALETTE[name].items()):
            px, py = x + 18 + i % 3 * 244, y + 64 + i // 3 * 66
            D.rounded_rectangle([px * SS, py * SS, (px + 46) * SS, (py + 46) * SS], 8 * SS, fill=h, outline=INK, width=2 * SS)
            g = int(rgb(h) @ (.299, .587, .114) * 255)
            D.rectangle([(px + 50) * SS, (py + 28) * SS, (px + 68) * SS, (py + 46) * SS], fill=(g, g, g), outline=INK, width=SS)
            text(px + 76, py + 17, h, 16, True)
            text(px + 76, py + 38, ROLE[name][k], 13, fill=GREY)


VIEWS = [("Front (-Z), to the player", 0, 0), ("Left (-X)", -90, 0), ("Back (+Z)", 180, 0), ("Right (+X)", 90, 0), ("Top (+Y), the grip end", 0, 89.9), ("Underside (-Y)", 0, -89.9), ("Three-quarter", 32, 22), ("Three-quarter, behind", 145, 18)]


def turnaround(y):
    text(40, y, "2  All sides", 26, True)
    text(200, y, "One scale for all three: a customer's head is 2.1 studs wide. Cross = origin, where the fingers pinch. Dashes = where the hair closes round it while it is stuck.", 16, fill=GREY)
    w, h, s = 277, 262, 165
    for r, name in enumerate(lp.ITEMS):
        P = np.concatenate([p[0] for p in ITEM[name]])
        lo, hi = P.min(0), P.max(0)
        yy = y + 18 + r * (h + 44)
        text(40, yy + 24, NAMES[name], 19, True)
        size = hi - lo
        text(40 + {"remote": 110, "sandwich": 170, "shoe": 100}[name], yy + 24, "%.2f wide x %.2f long x %.2f thick" % tuple(size), 15, fill=GREY)
        for i, (label, yaw, pitch) in enumerate(VIEWS):
            x = 40 + i * (w + 9.2)
            x = int(x)
            card(x, yy + 32, w, h)
            sc = Scene(w, h, yaw, pitch, s, (lo + hi) / 2 - [0, .03, 0])
            sc.item(name)
            paste(sc, x, yy + 32)
            o = sc.px((0, 0, 0))[:2] / SS + (x, yy + 32)
            if i < 4:
                f = sc.px((0, lp.SPEC[name]["found"], 0))[1] / SS + yy + 32
                for k in range(int(x) + 14, int(x) + w - 14, 14):
                    D.line([k * SS, f * SS, (k + 7) * SS, f * SS], fill=RED, width=2 * SS)
            if i in (0, 1, 2, 3, 4):
                for d in ((9, 0), (0, 9)):
                    D.line([(o[0] - d[0]) * SS, (o[1] - d[1]) * SS, (o[0] + d[0]) * SS, (o[1] + d[1]) * SS], fill="#9A7BFF", width=3 * SS)
            text(x + 10, yy + 32 + h - 10, label, 13, True)


SPOT = (np.array([-.55, 4.08, -.38]), unit([-.42, 1.0, -.12]))        # on the crown, at the player's right
RIGHT = np.array([-4.2, 1.6, -2.2])                                     # the player's right arm comes in from here


def pose(name, beat, x, y, w, h):
    """One key pose. beat: clunk, peek, grab, pull, pop, show."""
    card(x, y, w, h)
    place, way = SPOT
    sc = Scene(w, h, 8, 6, 82, (-.35, 3.42, 0) if h > 350 else (-.35, 3.72, 0))
    found, top = lp.SPEC[name]["found"], 0
    R = frame(way, (-.15, 0, 1))
    grip = lambda out: place + way * out
    face = dict(clunk="surprised", peek="surprised", grab="neutral_idle", pull="pop_wince", pop="mouth_wide_open", show="surprised")[beat]
    tilt = dict(clunk=(0, 0, 0), peek=(4, 0, -5), grab=(-2, 0, 3), pull=(-4, 0, 14), pop=(6, 0, -10), show=(0, 12, -3))[beat]
    more = {"Head": {"rot": list(tilt)}, **({"EyeL": {"rot": [0, 26, 0]}, "EyeR": {"rot": [0, 26, 0]}} if beat == "show" else {})}
    up = {"pull": .3, "pop": .10, "clunk": .13, "peek": .08, "grab": .1}.get(beat, 0)
    head, A = customer(sc, face, SPOT, up, beat in ("peek", "grab", "pull"), more)
    if beat in ("clunk", "peek", "grab", "pull"):
        out = {"clunk": found + .02, "peek": -found, "grab": -found + .03, "pull": -found + .5}[beat]
        if beat == "clunk":
            out = -.12
        base, d = head(grip(out)), A @ way
        sc.item(name, A @ R, base)
        if beat in ("grab", "pull"):
            glove(sc, "pinch", base + A @ R @ np.array([-.02, .02, -.02]), A @ way * -.55 + np.array([.9, -.1, .2]), (-.2, .6, -.9), RIGHT)
    if beat == "clunk":
        t = head(place + way * .22 + [-.1, .0, -.16])
        scissors(sc, t, (.75, -.42, .3), (.4, .8, -.1), .2)
        glove(sc, "grip_scissors", t - unit(np.array([.75, -.42, .3])) * .98, (.75, -.42, .3), (-.1, .9, -.3), RIGHT)
        p = sc.px(t)[:2] / SS
        sc.over.append(burst(p, 20, 42, 9, "#FFC93C"))
    if beat == "peek":
        p = sc.px(head(place + way * .15))[:2] / SS
        sc.over.append(burst(p, 46, 62, 7, "#FFC93C", 4, (-30, 190)))
    if beat == "pop":
        at = np.array([-1.35, 5.0, -1.0])
        Rp = frame(unit([-.3, 1, 0]), (-.25, .1, 1))
        p = sc.px(head(place))[:2] / SS
        sc.over.append(burst(p, 30, 54, 9, "#FFC93C", 5, (30, 210)))
        sc.item(name, Rp, at)
        glove(sc, "pinch", at + [-.02, .02, -.02], (.75, -.75, .2), (-.4, .4, -.9), RIGHT)
    if beat == "show":
        at = np.array([-1.55, 3.75, -1.3])
        sc.item(name, frame(unit([.1, 1, 0]), (-.2, .05, 1)), at)
        glove(sc, "pinch", at + [-.02, .02, -.02], (.8, -.6, .1), (-.4, .5, -.9), RIGHT)
        gone = sc.px((-.95, 4.95, -1))[:2] / SS
        sc.over.append(lambda D, im: D.text((gone[0] * SS - 6 * SS, gone[1] * SS), "+$5", font=ImageFont.truetype("segoeuib.ttf", 34 * SS), fill="#3FA35B", stroke_width=3 * SS, stroke_fill=INK, anchor="mm"))
    if beat == "pull":
        a, b = (sc.px(head(place + way * k))[:2] / SS + (-52, 0) for k in (.15, .95))
        sc.over.append(arrow(a, b))
    im = sc.image(1.2)
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).rounded_rectangle([2 * SS, 2 * SS, im.width - 2 * SS, im.height - 2 * SS], 11 * SS, fill=255)
    a = np.minimum(np.array(im)[..., 3], np.array(mask))
    page.paste(im, (x * SS, y * SS), Image.fromarray(a))


BEATS = [("clunk", "1  Clunk", "0.0 s. Blades stop dead on something hard.", "Hit-stop, hair bulges, eyes wide."),
         ("peek", "2  Found", "0.2 s, then holds. One end pops up and", "wiggles every 1.6 s until it is touched."),
         ("grab", "3  Grab", "Tool put down first. Thumb and finger", "pinch the end; the hair closes round it."),
         ("pull", "4  Pull", "Item follows the hand at half speed. Hair", "stretches, the head tips after it, eyes shut."),
         ("pop", "5  Pop!", "Past 0.55 studs: out in 0.12 s, Back Out.", "Hair springs down, mouth drops open."),
         ("show", "6  Oh. That.", "Held up 1 s so everybody sees it, then", "it hops into the tip: 15% of the price.")]


def keyposes(y):
    text(40, y, "3  Key poses", 26, True)
    text(225, y, "The remote plays every beat. Times are for the still beats; grab and pull last as long as the player takes.", 16, fill=GREY)
    w, h = 372, 390
    for i, (beat, title, a, b) in enumerate(BEATS):
        x = 40 + int(i * (w + 9.6))
        pose("remote", beat, x, y + 18, w, h)
        text(x + 6, y + 18 + h + 26, title, 19, True)
        text(x + 6, y + 18 + h + 48, a, 14, fill=GREY)
        text(x + 6, y + 18 + h + 67, b, 14, fill=GREY)
    y += h + 118
    for r, name in enumerate(("sandwich", "shoe")):
        for i, (beat, label) in enumerate((("peek", "found"), ("pull", "pulled"), ("pop", "popped out"))):
            x = 40 + int((r * 3 + i) * (w + 9.6))
            pose(name, beat, x, y, w, 330)
            text(x + 6, y + 354, NAMES[name] + ", " + label, 16, True)


text(40, 58, "Lost property", 40, True)
text(312, 58, "haircut surprise  /  design sheet", 24, fill=GREY)
text(40, 90, "The scissors hit something hard in the hair. Put them down, pinch the thing, pull it out. Drawn before the mesh, from the same curves.", 17, fill=GREY)
palette(138)
turnaround(450)
keyposes(1415)
page = page.crop((0, 0, W * SS, 2320 * SS)).resize((W, 2320), Image.LANCZOS)
page.save(HERE / "sheet.png", optimize=True)
print(HERE / "sheet.png")
