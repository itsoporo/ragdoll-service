"""Design sheets of the supply truck: python design/art/truck/sheet.py  -> 01_palette, 02_turnaround, 03_exploded, 04_keyposes (.png beside it).

Drawn before the mesh, as plain volumes, from the measurements at the top of tools/blender/supply_truck.py.
"""
import math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "tools/blender"))
import supply_truck as st  # noqa: E402

SS, INK, PAPER, CARD, GREY, RED = 2, "#2A2140", "#FAF8F4", "#FFFFFF", "#6B6580", "#C62B55"
rgb = lambda h: np.array(st.mk.hex_rgb(st.PALETTE.get(h, h)), float) / 255
unit = lambda v: np.asarray(v, float) / max(np.linalg.norm(v), 1e-12)


# --------------------------------------------------------------------------------------- volumes: (points, faces, colour, part)
def rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def ears(Q):
    """Triangles of a simple outline, any winding."""
    Q = np.asarray(Q, float)
    cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    ix = list(range(len(Q)))
    if sum(Q[i - 1][0] * Q[i][1] - Q[i][0] * Q[i - 1][1] for i in ix) < 0:
        ix.reverse()
    out = []
    while len(ix) > 2:
        for k in range(len(ix)):
            a, b, c = ix[k - 1], ix[k], ix[(k + 1) % len(ix)]
            if cr(Q[a], Q[b], Q[c]) > -1e-12 and not any(min(cr(Q[a], Q[b], Q[p]), cr(Q[b], Q[c], Q[p]), cr(Q[c], Q[a], Q[p])) > 1e-9 for p in ix if p not in (a, b, c)):
                out.append((a, b, c))
                ix.pop(k)
                break
        else:
            break
    return out


def prism(Q, z0, z1, col, part):
    n = len(Q)
    P = np.array([(x, y, z) for z in (z0, z1) for x, y in Q], float)
    T = ears(Q)
    F = T + [(a + n, b + n, c + n) for a, b, c in T]
    for i in range(n):
        j = (i + 1) % n
        F += [(i, j, j + n), (i, j + n, i + n)]
    return P, F, col, part


def box(x0, x1, y0, y1, z0, z1, col, part):
    return prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z0, z1, col, part)


def cyl(c, r, h, axis, col, part, n=28):
    P, F, _, _ = prism([(r * math.cos(a), r * math.sin(a)) for a in np.arange(n) * 2 * math.pi / n], -h / 2, h / 2, col, part)
    return P[:, dict(z=[0, 1, 2], x=[2, 0, 1], y=[1, 2, 0])[axis]] + c, F, col, part


def turn(s, M, o=(0, 0, 0), about=(0, 0, 0)):
    return (s[0] - about) @ np.asarray(M).T + about + np.asarray(o, float), *s[1:]


arch = lambda cx: [(cx + 1.9 * math.cos(a), 1.5 + 1.9 * math.sin(a)) for a in np.linspace(math.pi + .1, -.1, 13)]


def body():
    B, z, out = "body", st.Z, []
    low = [(-11.5, 1.3), *arch(-7.2), *arch(7.4), (11.5, 1.3), (11.5, 5.3), (10.8, 6.2), (10, 6.4), (5.2, 6.4), (4, st.SILL), (-11.5, st.SILL)]
    up = [(3.2, st.SILL), (4, st.SILL), (5.2, 6.4), (10, 6.4), (8.9, 11.2), (8.3, 12), (3.2, 12)]
    w0, w1 = st.WIN
    out += [prism(low, -z, z, "violet", B), prism(up, -z, z, "cream", B), box(-11.5, 3.2, st.SILL, 12, -z, st.BACK, "cream", B), box(-11.5, w0, st.SILL, 12, st.BACK, z, "cream", B), box(w0, w1, st.HEAD, 12, st.BACK, z, "cream", B)]
    out += [box(w0, w1, st.SILL, st.HEAD, st.BACK, st.BACK + .1, "honey", B), box(-11.55, 4, 4.3, 4.6, -z - .06, z + .06, "brass", B)]
    for y in (6.8, 8.6):                                                    # stock on the shelves behind
        out += [box(w0, w1, y - .12, y, st.BACK + .1, st.BACK + 1.3, "wood", B)]
        for i in range(8):
            c, h = ("coral", "cream", "blue", "violet", "steel")[(i * 3 + int(y)) % 5], .7 + .5 * ((i * 7 + int(y)) % 3) / 2
            out += [box(w0 + .7 + i * 1.55, w0 + 1.6 + i * 1.55, y, y + h, st.BACK + .3, st.BACK + 1.1, c, B)]
    for s in (-1, 1):
        out += [box(MIDX(s) - .13, MIDX(s) + .13, st.SILL, st.DRUM, 4.4, 4.8, "iron", B)]                # guide rails
    for i in range(8):                                                      # valance
        x = w0 + (i + .5) * 13.2 / 8
        c = "coral" if i % 2 == 0 else "cream"
        P = np.array([(x + a, y, q) for a in (-.825, .825) for y, q in ((11.55, 4.45), (11.7, 4.45), (10.95, 6.4), (10.8, 6.4))])
        F = [(a, b, d) for a, b, d in ((0, 1, 2), (0, 2, 3), (4, 5, 6), (4, 6, 7))] + [t for k in range(4) for t in ((k, (k + 1) % 4, (k + 1) % 4 + 4), (k, (k + 1) % 4 + 4, k + 4))]
        out += [(P, F, c, B), prism([(x + .825 * math.cos(a), 10.85 + .5 * math.sin(a)) for a in np.linspace(math.pi, 2 * math.pi, 9)], 6.36, 6.44, c, B)]
    for s in (-1, 1):
        side = sorted((s * z, s * (z + .07)))
        out += [prism([(5.7, 6.9), (9.4, 6.9), (8.55, 10.6), (5.7, 10.6)], *side, "glass", B), box(5.6, 6.5, 5.6, 5.85, *sorted((s * z, s * (z + .2))), "brass", B)]
        out += [box(8.9, 9.7, 7, 8.6, *sorted((s * (z + .3), s * (z + .9))), "plum", B)]                  # mirror
        out += [cyl((11.55, 4.1, s * 3.1), .95, .3, "x", "cream", B), box(11.4, 11.6, 5.35, 5.7, *sorted((s * 2.5, s * 3.7)), "coral", B)]
        for cx in st.AXLES:
            Q = [(cx + r * math.cos(a), 1.5 + r * math.sin(a)) for r, w in ((2.2, np.linspace(math.pi, 0, 13)), (1.88, np.linspace(0, math.pi, 13))) for a in w]
            out += [prism(Q, *sorted((s * z, s * (z + .25))), "plum", B)]
    # windscreen, visor, grille, moustache bumper
    n = unit([4.8, 1.1, 0])
    w = lambda a, b, d: [(10 - .055 * 0 + (8.9 - 10) * (y - 6.4) / 4.8 + n[0] * o, y + n[1] * o) for y, o in ((a, 0), (b, 0), (b, d), (a, d))]
    out += [prism(w(6.8, 10.4, .08), -3.9, 3.9, "glass", B), prism([(9.0, 10.7), (10.3, 10.5), (10.3, 10.75), (8.9, 11.4)], -4.3, 4.3, "coral", B)]
    out += [box(11.4, 11.58, 2.9, 5.0, -1.9, 1.9, "tyre", B)] + [box(11.5, 11.68, y, y + .16, -1.8, 1.8, "brass", B) for y in (3.6, 4.1, 4.6)]
    out += moustache()
    # comb sign on the roof, barber-pole chimney, roof hatch
    out += [box(MID - 6, MID + 6, 12.35, 14, 2.6, 3, "coral", B)] + [box(MID - 6 + k * .5, MID - 5.72 + k * .5, 14, 15.1, 2.65, 2.95, "coral", B) for k in range(24)]
    out += [box(MID + s * 4 - .15, MID + s * 4 + .15, 12, 12.4, 2.6, 3, "iron", B) for s in (-1, 1)]
    out += [cyl((5.6, 12.1 + i * .3, -2.6), .42, .3, "y", ("cream", "red", "cream", "blue")[i % 4], B) for i in range(8)] + [cyl((5.6, 14.55, -2.6), .52, .2, "y", "brass", B)]
    # the far side: scissors on a coral disc; the back: two doors
    out += [cyl((MID, 8.3, -4.52), 2.5, .1, "z", "coral", B)]
    for s in (-1, 1):
        out += [turn(prism([(-.2, -.5), (.2, -.5), (.22, 1.2), (0, 2.1), (-.22, 1.2)], -4.72, -4.6, "cream", B), rz(s * .38), (MID, 8.4, 0)), cyl((MID + s * .62, 7.1, -4.66), .55, .12, "z", "cream", B), cyl((MID + s * .62, 7.1, -4.7), .3, .12, "z", "coral", B)]
        out += [box(-11.6, -11.45, 1.9, 11.3, *sorted((s * .08, s * 4)), "cream", B), box(-11.75, -11.5, 6, 7.2, *sorted((s * .3, s * .55)), "brass", B), box(-11.7, -11.5, 2.4, 3.4, *sorted((s * 4.05, s * 4.4)), "red", B)]
    out += [box(-12, -11.4, 1.1, 1.7, -4.3, 4.3, "iron", B)]
    return out


MID = st.MID
MIDX = lambda s: MID + s * 6.47


def moustache():
    out = []
    for s in (-1, 1):
        t = np.linspace(0, 1, 9)
        c = np.stack([11.75 + 0 * t, 2.25 - .35 * np.sin(t * 2.6) + 1.1 * t ** 4, s * 4.1 * t], 1)
        r = .5 * (1 - t) ** .6 * (1 + 1.1 * t) + .1
        Q = np.r_[np.c_[c[:, 2], c[:, 1] + r], np.c_[c[::-1, 2], c[::-1, 1] - r[::-1]]]
        P, F, col, B = prism(Q, 11.45, 12.05, "cream", "body")
        out.append((P[:, [2, 1, 0]], F, col, B))
    return out


def lights():
    return [cyl((11.7, 4.1, s * 3.1), .68, .2, "x", "light", "lights") for s in (-1, 1)] + [box(MID - 5.6, MID + 5.6, 10.45, 10.65, 2.2, 2.5, "light", "lights")]


def wheel(spin, k):
    P = f"wheel {k}"
    out = [cyl((0, 0, 0), 1.5, 1.1, "z", "tyre", P)]
    for s in (-1, 1):
        out += [cyl((0, 0, s * .54), .95, .1, "z", "cream", P), cyl((0, 0, s * .62), .32, .12, "z", "brass", P)]
        out += [cyl((.62 * math.cos(a), .62 * math.sin(a), s * .6), .17, .06, "z", "coral", P, 12) for a in np.arange(5) * 2 * math.pi / 5]
    return [turn(q, rz(-spin)) for q in out]


def shutter(up):
    out = []
    for i in range(1, st.N + 1):
        (y, z), a = st.slat(i, up)
        out.append(turn(box(MID - 6.35, MID + 6.35, -st.PITCH + .03, 0, -.07, .07, "steel" if i % 2 else "#A6AFBD", f"slat {i}"), rx(a), (0, y, z)))
    y = st.TOP + up * st.TRAVEL
    return out + [box(MID - 6.35, MID + 6.35, y, y + st.BAR, 4.43, 4.72, "iron", "bar"), box(MID - .8, MID + .8, y + .08, y + .25, 4.7, 4.9, "brass", "bar")]


def drum(up):
    q = [cyl((0, 0, 0), .62, 12.7, "x", "iron", "drum")] + [cyl((MIDX(s) - MID, 0, 0), .68, .16, "x", "brass", "drum") for s in (-1, 1)]
    q += [box(-6.2, 6.2, .5, .68, -.12, .12, "coral", "drum")]
    return [turn(s, rx(st.drum_turn(up)), (MID, st.DRUM, st.TRACKZ - st.R)) for s in q]


def counter(out_=1.0, goods=False):
    o = (0, 0, st.COUNTER["tuck"] * (1 - out_))
    z0, z1 = st.COUNTER["z"]
    q = [box(MID - 6.3, MID + 6.3, 4.72, st.TOP, z0, z1, "wood", "counter"), box(MID - 6.3, MID + 6.3, 4.5, 5.15, z1, z1 + .14, "coral", "counter")]
    for x, y, z in st.SLOTS:
        q += [box(x - .95, x + .95, y, y + .06, z - .7, z + .7, "cream", "counter"), box(x - .45, x + .45, 4.55, 5.1, z1 + .14, z1 + .2, "cream", "counter")]
        if goods:
            i = round((x - st.SLOTS[0][0]) / 2.08)
            h = (1.7, 2.4, 1.3, 2.9, 1.6, 2.1)[i]
            q += [box(x - .65, x + .65, y + .06, y + h, z - .5, z + .5, ("wood", "blue", "steel", "violet", "red", "brass")[i], f"goods {i}")]
    return [turn(s, np.eye(3), o) for s in q]


def truck(up=0, spin=0, out_=0, pitch=0, lift=0, goods=False, explode=0, shift=0):
    e = explode
    hull = body() + lights()
    hull += [turn(s, np.eye(3), (0, 1.6 * e + .0, 2.2 * e * 2)) for s in drum(up)]
    S = shutter(up)
    if e:                                                                       # one after another out of the window
        S = [turn(s, np.eye(3), (0, -.55 * k * 0 + .28 * (k - 5), 6.2 + .55 * (k if k < 10 else 9))) for k, s in enumerate(S)]
    hull += S + [turn(s, np.eye(3), (0, -1.5 * e, 14 * e)) for s in counter(1 if e else out_, goods)]
    hull = [turn(s, rz(pitch), (0, lift, 0), (0, 2.5, 0)) for s in hull]
    for k, (n, x, s) in enumerate((n, x, s) for n, x in zip("RF", st.AXLES) for s in (-1, 1)):
        hull += [turn(q, np.eye(3), (x, 1.5, s * (st.TRACK + 4 * e))) for q in wheel(spin, n + ("L" if s < 0 else "R"))]
    return [turn(s, np.eye(3), (shift, 0, 0)) for s in hull]


def figure(x, z, h, col):
    """A stand-in for scale."""
    k = h / 8.4
    q = [cyl((x, (h - 1.1 * k), z), 1.0 * k, 1.5 * k, "z", col, "who"), box(x - .95 * k, x + .95 * k, 3.9 * k, 6.5 * k, z - .5 * k, z + .5 * k, col, "who")]
    q += [box(x + s * .5 * k - .36 * k, x + s * .5 * k + .36 * k, 0, 3.9 * k, z - .4 * k, z + .4 * k, col, "who") for s in (-1, 1)]
    return q + [box(x + s * 1.25 * k - .25 * k, x + s * 1.25 * k + .25 * k, 3.6 * k, 6.4 * k, z - .3 * k, z + .3 * k, col, "who") for s in (-1, 1)]


# --------------------------------------------------------------------------------------- ink and flat colour
class View:
    def __init__(self, w, h, yaw, pitch, scale, look):
        """yaw 0 = seen from +Z, 90 = from +X."""
        self.w, self.h, self.s, self.look = w * SS, h * SS, scale * SS, np.asarray(look, float)
        a, e = math.radians(yaw), math.radians(pitch)
        f = np.array([math.sin(a), 0, math.cos(a)])
        r = np.array([math.cos(a), 0, -math.sin(a)])
        d = f * math.cos(e) + np.array([0, math.sin(e), 0])
        self.A = np.stack([r, np.cross(d, r), d])
        self.z, self.id, self.rgb, self.n = np.full((self.h, self.w), -1e9), np.zeros((self.h, self.w), int), np.zeros((self.h, self.w, 3)), 0

    def px(self, P):
        q = (np.asarray(P, float) - self.look) @ self.A.T
        return np.stack([self.w / 2 + q[..., 0] * self.s, self.h / 2 - q[..., 1] * self.s, q[..., 2]], -1)

    def at(self, p):
        return tuple(self.px(p)[:2] / SS)

    def draw(self, shapes):
        for P, F, col, _ in shapes:
            self.n += 1
            q, c = self.px(P), rgb(col)
            for t in F:
                a, b, d = q[list(t)]
                g = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
                det = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0])
                if abs(det) < 1e-6 or np.linalg.norm(g) < 1e-9:
                    continue
                x0, x1, y0, y1 = max(int(min(a[0], b[0], d[0])), 0), min(int(max(a[0], b[0], d[0])) + 2, self.w), max(int(min(a[1], b[1], d[1])), 0), min(int(max(a[1], b[1], d[1])) + 2, self.h)
                if x0 >= x1 or y0 >= y1:
                    continue
                g = unit(g)
                g = g if g @ self.A[2] > 0 else -g                      # what is seen faces the viewer
                tone = 1.05 if g[1] > .6 else (.74 if g[1] < -.5 else 1.0 if abs(g[2]) > .7 else .86)
                XX, YY = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
                v = ((XX - a[0]) * (d[1] - a[1]) - (YY - a[1]) * (d[0] - a[0])) / det
                w = ((b[0] - a[0]) * (YY - a[1]) - (b[1] - a[1]) * (XX - a[0])) / det
                z = a[2] + v * (b[2] - a[2]) + w * (d[2] - a[2])
                B = np.s_[y0:y1, x0:x1]
                ok = (v >= -1e-6) & (w >= -1e-6) & (v + w <= 1 + 1e-6) & (z > self.z[B] + 1e-4)
                self.z[B][ok], self.id[B][ok], self.rgb[B][ok] = z[ok], self.n, np.clip(c * tone, 0, 1)
        return self

    def image(self):
        e = np.zeros_like(self.id, bool)
        for ax in (0, 1):
            d = (np.diff(self.id, axis=ax) != 0) | (np.abs(np.diff(self.rgb.sum(2), axis=ax)) > .05)
            e[:-1, :] |= d if ax == 0 else False
            if ax == 1:
                e[:, :-1] |= d
        fat = e | np.roll(e, 1, 0) | np.roll(e, 1, 1) | np.roll(e, (1, 1), (0, 1))
        a = (self.id > 0) | fat
        out = np.where(fat[..., None], rgb(INK), self.rgb)
        return Image.fromarray((np.dstack([out, a]) * 255).astype(np.uint8), "RGBA")


class Page:
    def __init__(self, w, h, title, sub):
        self.w, self.h = w, h
        self.im = Image.new("RGB", (w * SS, h * SS), PAPER)
        self.d = ImageDraw.Draw(self.im)
        self.text(40, 58, title, 36, True)
        self.text(40, 88, sub, 17, fill=GREY)

    def text(self, x, y, s, size=17, bold=False, fill=INK, anchor="ls"):
        self.d.text((x * SS, y * SS), s, font=ImageFont.truetype("segoeuib.ttf" if bold else "segoeui.ttf", size * SS), fill=fill, anchor=anchor)

    def card(self, x, y, w, h, label=None):
        self.d.rounded_rectangle([x * SS, y * SS, (x + w) * SS, (y + h) * SS], 12 * SS, fill=CARD, outline="#E6DFCF", width=SS)
        if label:
            self.text(x + 14, y + h - 14, label, 16, True)

    def paste(self, v, x, y):
        im = v.image()
        self.im.paste(im, (x * SS, y * SS), im)

    def line(self, a, b, fill=RED, width=2, dash=0, head=0):
        a, b = np.array(a, float) * SS, np.array(b, float) * SS
        n = np.linalg.norm(b - a)
        d = (b - a) / max(n, 1e-9)
        for t in np.arange(0, n, 2 * dash * SS) if dash else [0]:
            self.d.line([tuple(a + d * t), tuple(a + d * min(n, t + (dash * SS if dash else n)))], fill=fill, width=width * SS)
        if head:
            m = np.array([-d[1], d[0]])
            self.d.polygon([tuple(b), tuple(b - d * head * SS + m * head * .55 * SS), tuple(b - d * head * SS - m * head * .55 * SS)], fill=fill)

    def save(self, name):
        self.im.resize((self.w, self.h), Image.LANCZOS).save(HERE / name, optimize=True)
        print(HERE / name)


# --------------------------------------------------------------------------------------- the four sheets
ROLE = dict(violet="lower body, cab (dominant)", cream="upper body, moustache bumper, hubs", coral="comb sign, valance, counter edge (accent)", plum="wheel arches, mirrors", steel="shutter slats, metal",
            iron="bottom bar, rails, drum", brass="belt line, handles, hub caps", glass="windows, opaque", tyre="tyres, grille", wood="counter top, shelves", honey="inside walls, warm",
            light="headlamps, inside lamp (Neon)", red="tail lamps, pole", blue="pole, stock")


def palette():
    p = Page(1500, 700, "Supply truck  /  1 palette", "sRGB vertex colours on SmoothPlastic, one Neon piece, no textures. Small square = the same colour in greyscale. Right: against the four shop fronts it stops at.")
    for i, (k, h) in enumerate(st.PALETTE.items()):
        x, y = 40 + i % 3 * 300, 120 + i // 3 * 108
        p.card(x, y, 288, 96)
        g = int(rgb(k) @ [.299, .587, .114] * 255)
        p.d.rounded_rectangle([(x + 14) * SS, (y + 14) * SS, (x + 82) * SS, (y + 82) * SS], 9 * SS, fill=h, outline=INK, width=2 * SS)
        p.d.rectangle([(x + 90) * SS, (y + 60) * SS, (x + 112) * SS, (y + 82) * SS], fill=(g, g, g), outline=INK, width=SS)
        p.text(x + 122, y + 34, k, 18, True)
        p.text(x + 122, y + 54, h, 15, fill=GREY)
        a, _, b = ROLE[k].partition(", ")
        p.text(x + 122, y + 72, a, 12, fill=GREY)
        p.text(x + 122, y + 87, b, 12, fill=GREY)
    v = View(260, 190, 28, 12, 7.6, (0, 7, 0)).draw(truck(1, out_=1, goods=True))
    for i, (n, c) in enumerate((("Dump", "#D6BE84"), ("Clean", "#E8EEEA"), ("Stylish", "#ECC8BC"), ("Luxury", "#265C4E"))):
        x, y = 950 + i % 2 * 270, 120 + i // 2 * 250
        p.d.rounded_rectangle([x * SS, y * SS, (x + 260) * SS, (y + 210) * SS], 12 * SS, fill=c)
        p.paste(v, x, y + 4)
        p.text(x + 12, y + 202, n, 15, True, "#FFFFFF" if i == 3 else INK)
    p.save("01_palette.png")


def turnaround():
    p = Page(1900, 1500, "Supply truck  /  2 all sides", "One scale, one ground line. 23 long x 9 wide x 12 to the roof, 15.1 to the comb's teeth. Cross = origin, on the ground under the middle. The window looks along +Z, it drives along +X. The comb says FLOPPY GOODS towards +Z.")
    cells = (("Serving side (+Z), shut", 0, 0, {}, 0), ("Serving side (+Z), open", 0, 0, dict(up=1, out_=1), 0), ("Far side (-Z)", 180, 0, {}, 0),
             ("Front (+X)", 90, 0, {}, 0), ("Back (-X)", -90, 0, {}, 0), ("From above, open", 0, 89.9, dict(up=1, out_=1), 0),
             ("Three-quarter, front", 38, 14, {}, 0), ("Three-quarter, open", -28, 14, dict(up=1, out_=1), 0), ("Three-quarter, far side", 218, 14, {}, 0))
    for i, (n, yaw, pit, kw, _) in enumerate(cells):
        x, y = 40 + i % 3 * 610, 115 + i // 3 * 455
        p.card(x, y, 598, 443, n)
        v = View(598, 410, yaw, pit, 21, (0, 6.6, 0) if pit < 80 else (0, 0, 1)).draw(truck(**kw))
        if i in (0, 1):
            v.draw(figure(8.2, 7, 8.4, "#C9C2DA") + figure(5, 7, 5.5, "#E3DDEE"))
        o = v.at((0, 0, 0))
        p.paste(v, x, y + 6)
        a, b = x + o[0], y + 6 + o[1]
        p.line((a - 9, b), (a + 9, b), "#9A7BFF", 3)
        p.line((a, b - 9), (a, b + 9), "#9A7BFF", 3)
    p.text(60, 145, "figures: a customer, 8.4 studs, and a Roblox avatar, 5.5", 15, fill=GREY)
    p.save("02_turnaround.png")


def exploded():
    p = Page(1900, 1250, "Supply truck  /  3 the moving pieces", "Pulled apart in the same view as the small one. Dashed = back to its place. Red = the axis it turns about or slides along. Everything hangs on 'body' except the wheels, which stay on the road.")
    p.card(40, 110, 1300, 1110)
    v = View(1300, 1110, 32, 24, 30, (1.5, 4.5, 7)).draw(truck(explode=1))
    p.paste(v, 40, 110)
    P = lambda q: (40 + v.at(q)[0], 110 + v.at(q)[1])
    zc = st.TRACKZ - st.R
    for x in st.AXLES:
        for s in (1,):
            p.line(P((x, 1.5, s * 4.6)), P((x, 1.5, s * 10.5)), dash=7)
    p.line(P((MID + 6.3, st.DRUM, zc)), P((MID + 6.3, st.DRUM + 1.6, zc + 4.4)), dash=7)
    p.line(P((MID + 6.3, 5, 4.55)), P((MID + 6.3, 3.6, 10.8)), dash=7)
    p.line(P((MID + 6.3, 5, 6.1)), P((MID + 6.3, 3.5, 18.3)), dash=7)
    names = (("body + lights", (-9, 12, 4.5), (60, 190)), ("drum", (MID - 6.3, st.DRUM + 1.6, zc + 4.4), (60, 420)), ("slat 10 (top) .. slat 1", (MID - 6.3, 7, 11), (60, 640)),
             ("bar", (MID - 6.3, 5.9, 15.8), (60, 740)), ("counter, 6 slots", (MID - 6.3, 3.5, 19), (60, 960)), ("wheel FR", (7.4, 1.5, 8.5), (1140, 1060)), ("wheel RR", (-7.2, .2, 8.5), (300, 1060)))
    for n, at, (x, y) in names:
        p.text(x, y, n, 20, True)
        p.line((x - 8, y - 7) if x > 1000 else (x + len(n) * 11 + 10, y - 7), P(at), INK, 1)
    p.card(1360, 110, 500, 330, "Assembled")
    p.paste(View(500, 300, 32, 24, 15, (0, 6, 0)).draw(truck()), 1360, 112)
    p.card(1360, 455, 500, 470, "Shutter's way, cut across (from -X)")
    ox, oy, k = 1560, 850, 62
    q = lambda y, z: (ox + (z - 4) * k, oy - (y - 5) * k)
    for up, col in ((0, "#B4BCC8"), (1, "#EC6A55")):
        for i in range(1, st.N + 1):
            (y, z), a = st.slat(i, up)
            b = (y - st.PITCH * math.cos(a), z - st.PITCH * math.sin(a))
            p.line(q(y, z), q(*b), INK, 7)
            p.line(q(y, z), q(*b), col, 4)
    p.d.ellipse([c * SS for c in (*np.subtract(q(st.DRUM, zc), .6 * k), *np.add(q(st.DRUM, zc), .6 * k))], outline=INK, width=2 * SS)
    p.line(np.subtract(q(st.DRUM, zc), (8, 0)), np.add(q(st.DRUM, zc), (8, 0)))
    p.line(np.subtract(q(st.DRUM, zc), (0, 8)), np.add(q(st.DRUM, zc), (0, 8)))
    p.line(q(5, 3.6), q(5, 6.1), "#C98A52", 6)
    p.text(1640, 600, "grey: shut", 16, True, "#79839A")
    p.text(1640, 622, "coral: open, one", 16, True, "#EC6A55")
    p.text(1640, 642, "turn on the drum", 16, True, "#EC6A55")
    p.text(1690, 836, "counter top y = 5", 14, fill=GREY)
    p.card(1360, 940, 500, 280)
    for i, s in enumerate(("wheel x4: turns about Z through its middle (y 1.5)", "slat x10: hinge = its top edge; all alike, 0.47 high", "bar: rides below slat 1, goes up 4.45, never bends", "drum: turns about X, y 9.75, z 3.77, as the slats go up",
                           "counter: slides 1.8 in Z; in while driving, behind the", "   shutter; out once the shutter is up", "body: rocks on its springs, wheels do not", "fixed: comb sign, valance, moustache bumper, lamps")):
        p.text(1380, 972 + i * 31, s, 17)
    p.save("03_exploded.png")


def keyposes():
    p = Page(1900, 1330, "Supply truck  /  4 key poses", "Read left to right. Times and easing are a first suggestion for whoever animates it.")
    beats = (("1  Driving in", "0.0 - 1.4 s. Rolls in along +X, body leaning back 1.5 degrees,", "wheels turn 1 rad per 1.5 studs. Shutter shut, counter in.", dict(pitch=.026, lift=.05, spin=.5, shift=-2)),
             ("2  Stopped", "1.4 - 1.9 s. Quad Out to a halt, then the nose dips 2.5 degrees", "and settles (Back Out). Wheels still. A hiss, a horn.", dict(pitch=-.044, lift=-.12, spin=1.1)),
             ("3  Shutter half up", "2.0 - 2.9 s. A short tug down first, then the slats run up", "and wind on the drum. Light spills out under the bar.", dict(up=.5, spin=1.1)),
             ("4  Open", "2.9 - 3.3 s. The bar bumps the stop, the counter slides out", "(Back Out), goods pop up slot by slot, left to right.", dict(up=1, out_=1, goods=True, spin=1.1)))
    for i, (n, a, b, kw) in enumerate(beats):
        x, y = 40 + i % 2 * 915, 110 + i // 2 * 605
        p.card(x, y, 900, 590)
        v = View(900, 490, 20, 9, 27.5, (0, 7.6, 0)).draw(truck(**kw))
        g = v.at((0, 0, 0))[1]
        p.line((x + 20, y + g + 20), (x + 880, y + g + 20), "#D8D0C0", 3)
        p.paste(v, x, y)
        if i == 0:
            for k in range(5):
                p.line((x + 14, y + 150 + k * 62), (x + 55 + 14 * (k % 2), y + 150 + k * 62), "#B9B0CC", 4)
            p.line((x + 770, y + 70), (x + 865, y + 70), RED, 5, head=18)
        if i in (2, 3):
            c = v.at((MID, 7.4, 5))
            p.line((x + 40, y + c[1] + 60), (x + 40, y + c[1] - 60), RED, 5, head=18)
        p.text(x + 20, y + 522, n, 22, True)
        p.text(x + 20, y + 548, a, 16, fill=GREY)
        p.text(x + 20, y + 570, b, 16, fill=GREY)
    p.save("04_keyposes.png")


if __name__ == "__main__":
    for f in (palette, turnaround, exploded, keyposes):
        if len(sys.argv) < 2 or f.__name__ in sys.argv:
            f()
