"""Concept sheets for the four shop buildings (drawn before the meshes; tools/blender/build_shop.py follows them).

    python design/gen_maps.py   -> design/maps/t<N>_<id>_plan.png (floor plan + two elevations, to scale)
                                   design/maps/t<N>_<id>_look.png (key view, signature pieces, palette)

Coordinates are Roblox studs, copied from Config.luau / Kit.luau. Props are dashed boxes from maps/placeholders.json.
"""
import json, math, os, random, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "maps")
PH = json.load(open(os.path.join(OUT, "placeholders.json"), encoding="utf-8"))
INK, PAPER = "#2A2140", "#F7F4EC"
BAYS = (0, -20, 20)
W, H = 1600, 1200

TIERS = [
    dict(id="dump", name="The Dump", line="A one-car garage with a salon licence taped over the oil stain.",
         mood="Every chair is parked in a parking bay. Nothing matches, everything was free.",
         pal=[("concrete", "#A39C8C"), ("block paint", "#8E9A7C"), ("nicotine plaster", "#D2BF8E"), ("old brick", "#A8604A"),
              ("plywood", "#C49C66"), ("rust", "#8F5A3C"), ("bay-line yellow", "#E0B23C")],
         light="sick green tubes + one bare bulb, dusty sun", wall="#D2BF8E", low="#8E9A7C", floor="#A39C8C", part="#C49C66", trim="#8F5A3C",
         sig=[("Parking bays", "worn yellow lines box every chair"), ("Roll-up garage door", "stuck half open over the entrance"),
              ("Fallen plaster", "brick and block show through"), ("Pegboard partition", "tool outlines, no tools")]),
    dict(id="clean", name="Corner Shop", line="The friendly barber on the corner: mint, white tile, candy stripes.",
         mood="Everything is round-cornered, freshly wiped and a little proud of itself.",
         pal=[("mint", "#A9DCCB"), ("mint deep", "#5FB3A1"), ("tile white", "#F7F6F1"), ("oak", "#D9AE7C"),
              ("barber red", "#D6404B"), ("sky", "#A9DCFF"), ("chrome", "#CDD5DC")],
         light="bright noon through clean windows", wall="#A9DCCB", low="#F7F6F1", floor="#D9AE7C", part="#F7F6F1", trim="#D6404B",
         sig=[("Candy-stripe awnings", "over each mirror and the door"), ("Tile wainscot", "bevelled metro tile, red bullnose"),
              ("Checker mats", "mint and cream under each chair"), ("Streamline partition", "rounded end, oak cap, red rail")]),
    dict(id="stylish", name="Studio Salon", line="Terracotta arches at golden hour. The plants have a skincare routine.",
         mood="One shape everywhere: the arch. Warm plaster, fluted walnut, thin brass.",
         pal=[("terracotta", "#C8745A"), ("terracotta deep", "#A6573F"), ("cream plaster", "#F2E8DA"), ("walnut", "#6B4630"),
              ("brass", "#C9A05C"), ("black steel", "#2C2826"), ("sunset", "#FFC79A")],
         light="2700K pendants + pink neon, low sun", wall="#C8745A", low="#6B4630", floor="#E8DECB", part="#6B4630", trim="#C9A05C",
         sig=[("Arched alcoves", "stepped rings, the mirror sits inside"), ("Fluted walnut", "wainscot, partitions and counter"),
              ("Arched steel windows", "sunset skyline behind"), ("Terrazzo + brass seams", "big chips, thin gold lines")]),
    dict(id="luxury", name="Floppy Grand Spa", line="A Roman bath that won the lottery.",
         mood="Too much gold, exactly enough marble. Every line ends in a shell, a scroll or an orb.",
         pal=[("marble", "#EDE7DC"), ("marble vein", "#CFC6B8"), ("emerald", "#1C5742"), ("emerald deep", "#103528"),
              ("gold", "#D9AC50"), ("black marble", "#26242B"), ("aqua", "#5CC6DC")],
         light="chandeliers, aquarium cyan, warm shafts", wall="#EDE7DC", low="#1C5742", floor="#EDE7DC", part="#EDE7DC", trim="#D9AC50",
         sig=[("Shell-crowned mirror", "gold scallop over tufted velvet"), ("Fluted columns", "gold capitals either side of every mirror"),
              ("Aquarium partition", "marble tank with gold frame"), ("Marble medallion", "inlaid star under each chair")]),
]


def mix(a, b, t):
    a, b = a.lstrip("#"), b.lstrip("#")
    return "#" + "".join("%02X" % round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (0, 2, 4))


# ------------------------------------------------------------------ projections: (x, y, z) -> page
class Flat:
    """Orthographic elevation. u = +1: page right is +X (looking at the front wall); -1: mirror wall as the player sees it."""
    def __init__(s, ox, oy, k, u): s.ox, s.oy, s.k, s.u = ox, oy, k, u
    def p(s, x, y, z): return s.ox + s.u * x * s.k, s.oy - y * s.k


class Persp:
    """Looking +Z from (0, 7, -10.5), a touch down."""
    def __init__(s, cx, cy, f, eye=(0, 7.2, -9.5), pitch=-0.16): s.cx, s.cy, s.f, s.eye, s.a = cx, cy, f, eye, pitch
    def p(s, x, y, z):
        dx, dy, dz = x - s.eye[0], y - s.eye[1], z - s.eye[2]
        c, n = math.cos(s.a), math.sin(s.a)
        up, dep = dy * c - dz * n, max(0.6, dz * c + dy * n)
        return s.cx - dx / dep * s.f, s.cy - up / dep * s.f


class Art:
    def __init__(s, cam): s.o, s.cam, s.at = [], cam, lambda x, y: (x, y, 10)
    def poly(s, pts, fill, sw=0, op=1, stroke=INK):
        q = " ".join("%.1f,%.1f" % s.cam.p(*(p if len(p) == 3 else s.at(*p))) for p in pts)
        s.o.append(f'<polygon points="{q}" fill="{fill}" stroke="{stroke if sw else "none"}" stroke-width="{sw}" stroke-linejoin="round" opacity="{op}"/>')
    def rect(s, x0, y0, x1, y1, fill, sw=0, op=1): s.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], fill, sw, op)
    def disc(s, x, y, r, fill, sw=0, a0=0, a1=360, op=1):
        n = 40
        s.poly([(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)], fill, sw, op)
    def arch(s, x, y0, ys, r, fill, sw=0):
        s.poly([(x - r, y0), (x + r, y0)] + [(x + r * math.cos(math.pi * i / 24), ys + r * math.sin(math.pi * i / 24)) for i in range(25)], fill, sw)
    def pill(s, x, y0, y1, r, fill, sw=0):
        a = [math.pi * i / 16 for i in range(17)]
        s.poly([(x + r * math.cos(t), y1 - r + r * math.sin(t)) for t in a] + [(x - r * math.cos(t), y0 + r - r * math.sin(t)) for t in a], fill, sw)


GLASS, SHINE = "#8FB0BE", "#DCEBF0"


def shine(a, x, y, s):
    for dx, w in ((0.9, .32), (0.2, .16)):
        a.poly([(x + dx * s, y - 1.2 * s), (x + (dx + w) * s, y - 1.2 * s), (x + (dx + w - 1.5) * s, y + 1.2 * s), (x + (dx - 1.5) * s, y + 1.2 * s)], SHINE, 0, .7)


# ------------------------------------------------------------------ mirror wall, one 20-stud bay round x = c
def bay(a, t, c):
    i, X0, X1 = TIERS.index(t), c - 10, c + 10
    a.rect(X0, 4, X1, 15, t["wall"]); a.rect(X0, 0, X1, 4, t["low"])
    if i == 0:
        for r in range(4):
            for k in range(11):
                x = X0 + k * 2 - (r % 2)
                if x < X1: a.rect(max(X0, x + .05), r + .05, min(X1, x + 1.95), r + .95, mix(t["low"], "#5D664F", .12 * ((k * 7 + r * 3) % 4)))
        a.poly([(c - 9.6, 4.2), (c - 4.6, 4.2), (c - 4.9, 6), (c - 6, 7.2), (c - 7.4, 6.6), (c - 9, 8.2), (c - 9.6, 7.6)], "#A8604A", 2)
        for r in range(4):
            for k in range(4): a.rect(c - 9.4 + k * 1.1 + .5 * (r % 2), 4.5 + r * .55, c - 8.5 + k * 1.1 + .5 * (r % 2), 4.9 + r * .55, "#C27A60")
        a.poly([(c + 5.2, 9), (c + 9, 8.6), (c + 9.4, 11.4), (c + 6.4, 11.8)], "#A8604A", 2)
        a.poly([(c + 3.3, 4.3), (c + 3.9, 5.6), (c + 3.5, 6.4), (c + 4.4, 8), (c + 3.6, 6.4), (c + 4, 5.6)], INK)
        a.rect(X0, 3.85, X1, 4.2, "#7F6A4C", 1.5)
        a.poly([(c - 3.3, 3.7), (c + 3.3, 3.6), (c + 3.35, 10.5), (c - 3.35, 10.3)], "#9C8A62", 2.5)
        a.rect(c - 2.7, 4, c + 2.7, 10, "#A9B9A9", 2)
        for ang in range(0, 360, 40):
            q = math.radians(ang); a.poly([(c + 1.2, 8.1), (c + 1.2 + 1.9 * math.cos(q), 8.1 + 1.9 * math.sin(q)), (c + 1.24 + 1.9 * math.cos(q), 8.14 + 1.9 * math.sin(q))], INK, .8)
    elif i == 1:
        for r in range(4):
            for k in range(9):
                x = X0 + k * 2.5 - 1.25 * (r % 2)
                if x < X1: a.rect(max(X0, x + .05), .7 + r * .8 + .04, min(X1, x + 2.45), .7 + r * .8 + .76, mix(t["low"], "#CFE6DE", .5 * ((k + r) % 3 == 0)), .8)
        a.rect(X0, 0, X1, .65, "#5FB3A1", 1); a.rect(X0, 3.9, X1, 4.25, t["trim"], 1.5); a.rect(X0, 11.1, X1, 11.35, t["trim"])
        a.rect(c - 3.35, 3.7, c + 3.35, 10.35, "#FFFFFF", 2.5); a.rect(c - 3, 4, c + 3, 10, "#D6404B"); a.rect(c - 2.8, 4.1, c + 2.8, 9.9, GLASS, 1.5); shine(a, c, 7, 1.6)
        a.rect(c - 3.9, 3.35, c + 3.9, 3.75, "#D9AE7C", 2)
        for k in range(8):
            x = c - 4 + k; col = "#FFFFFF" if k % 2 else t["trim"]
            a.rect(x, 10.6, x + 1, 12.2, col, 1); a.disc(x + .5, 10.6, .5, col, 1, 180, 360)
    elif i == 2:
        for k in range(25): a.rect(X0 + k * .8 + .06, .6, X0 + k * .8 + .7, 3.9, "#7D5439"); a.rect(X0 + k * .8 + .5, .6, X0 + k * .8 + .7, 3.9, "#553626")
        a.rect(X0, 0, X1, .6, "#2C2826"); a.rect(X0, 3.9, X1, 4.1, t["trim"], 1)
        a.arch(c, 4.1, 8.25, 4.4, "#D98B70", 2); a.arch(c, 4.1, 8.25, 3.9, "#F2E8DA", 2); a.arch(c, 4.1, 8.25, 3.35, "#A6573F", 2)
        a.pill(c, 3.75 + .55, 10.85, 2.6, t["trim"], 2); a.pill(c, 4.55, 10.55, 2.3, GLASS, 1.5); shine(a, c, 7.6, 1.4)
        a.rect(c - 3.7, 3.75, c + 3.7, 4.2, "#F2E8DA", 2)
    else:
        a.rect(X0, 0, X1, .65, "#26242B")
        for k in range(4):
            x = X0 + .6 + k * 4.85; a.rect(x, 1, x + 4.25, 3.6, t["trim"], 1); a.rect(x + .2, 1.2, x + 4.05, 3.4, "#17493A")
        a.rect(X0, 3.85, X1, 4.2, t["trim"], 1.5)
        for k, (x, y) in enumerate([(-9, 6), (6.4, 9), (-7.6, 11)]): a.poly([(c + x, y), (c + x + 1.6, y + 1.8), (c + x + 1.3, y + 3), (c + x + 1.75, y + 1.7), (c + x + .1, y - .1)], "#CFC6B8")
        a.rect(c - 3.5, 4.2, c + 3.5, 14, "#1C5742", 2)
        for r in range(8):
            for k in range(7): 
                x, y = c - 3 + k + .5 * (r % 2) - .25, 4.9 + r * 1.2
                a.poly([(x, y - .6), (x + .5, y), (x, y + .6), (x - .5, y)], "#23694F")
        a.pill(c, 2.9 + 1.3, 11.9, 2.8, t["trim"], 2.5); a.pill(c, 4.5, 11.6, 2.5, GLASS, 1.5); shine(a, c, 8, 1.5)
        for k in range(7):
            q = math.radians(30 + k * 20); a.poly([(c, 11.6), (c + 2.1 * math.cos(q - .15), 11.6 + 2.1 * math.sin(q - .15)), (c + 2.3 * math.cos(q), 11.6 + 2.3 * math.sin(q)), (c + 2.1 * math.cos(q + .15), 11.6 + 2.1 * math.sin(q + .15))], "#EBC878", 1.5)
        for s in (-1, 1):
            x = c + s * 4.2
            a.rect(x - .75, 4.2, x + .75, 4.7, t["trim"], 1.5); a.rect(x - .55, 4.7, x + .55, 13.6, t["wall"], 1.5)
            for k in range(3): a.rect(x - .32 + k * .26, 4.9, x - .24 + k * .26, 13.4, "#B8AD9C")
            a.rect(x - .8, 13.5, x + .8, 14.2, t["trim"], 1.5); a.disc(x - .7, 13.6, .3, t["trim"], 1.2); a.disc(x + .7, 13.6, .3, t["trim"], 1.2)
    a.rect(X0, 14.4, X1, 15, {0: "#8B8268", 1: "#FFFFFF", 2: "#F2E8DA", 3: t["trim"]}[i], 1.5)


# ------------------------------------------------------------------ front wall with the door
def front(a, t):
    i = TIERS.index(t)
    base = t["wall"] if i != 2 else "#F2E8DA"
    a.rect(-34, 4, 34, 15, base); a.rect(-34, 0, 34, 4, t["low"])
    if i == 0:
        for r in range(4):
            for k in range(35):
                x = -34 + k * 2 - (r % 2); 
                if x < 34: a.rect(max(-34, x + .05), r + .05, min(34, x + 1.95), r + .95, mix(t["low"], "#5D664F", .12 * ((k * 7 + r * 3) % 4)))
        a.poly([(-29, 5), (-24, 4.6), (-23, 7.4), (-26, 9), (-30, 8)], "#A8604A", 2); a.poly([(20, 8), (26, 7), (28, 11), (22, 12)], "#A8604A", 2)
        a.rect(-3, 0, 3, 9.9, "#7E8A74", 2)
        for k in range(6): a.rect(-3, 7.6 + k * .42, 3, 7.95 + k * .42, "#A9ADA6", 1)
        for s in (-1, 1):
            a.rect(s * 3.4 - .4, 0, s * 3.4 + .4, 10, "#8F5A3C", 2)
            for k in range(5): a.poly([(s * 3.4 - .4, k * 1 + .2), (s * 3.4 + .4, k * 1 + .7), (s * 3.4 + .4, k + 1.1), (s * 3.4 - .4, k + .6)], "#E0B23C")
        a.rect(-4.6, 9.9, 4.6, 10.9, "#8F5A3C", 2)
    elif i == 1:
        for r in range(4):
            for k in range(28):
                x = -34 + k * 2.5 - 1.25 * (r % 2)
                if x < 34: a.rect(max(-34, x + .05), .7 + r * .8 + .04, min(34, x + 2.45), .7 + r * .8 + .76, mix(t["low"], "#CFE6DE", .5 * ((k + r) % 3 == 0)), .5)
        a.rect(-34, 0, 34, .65, "#5FB3A1"); a.rect(-34, 3.9, 34, 4.25, t["trim"], 1); a.rect(-34, 11.1, 34, 11.35, t["trim"])
        a.rect(-3.8, 0, 3.8, 10.8, "#FFFFFF", 2)
        for s in (-1, 1): a.rect(s * 1.5 - 1.3, .3, s * 1.5 + 1.3, 9.6, "#A9DCFF", 2); a.rect(s * 1.5 - 1.3, .3, s * 1.5 + 1.3, 2.6, "#5FB3A1", 1.5)
        for k in range(8):
            x = -3.8 + k * .95; col = "#FFFFFF" if k % 2 else t["trim"]
            a.rect(x, 9.4, x + .95, 10.6, col, 1); a.disc(x + .475, 9.4, .47, col, 1, 180, 360)
    elif i == 2:
        for k in range(85): a.rect(-34 + k * .8 + .06, .6, -34 + k * .8 + .6, 3.9, "#7D5439")
        a.rect(-34, 0, 34, .6, "#2C2826"); a.rect(-34, 3.9, 34, 4.1, t["trim"], 1)
        a.arch(0, 0, 6.9, 4.1, "#C8745A", 2); a.arch(0, 0, 6.9, 3.6, "#F2E8DA", 2); a.arch(0, 0, 6.9, 3, "#FFC79A", 2)
        for x in (-3, -1.5, 0, 1.5): a.rect(x - .07, 0, x + .07, 6.9, "#2C2826")
        for y in (2.4, 4.6, 6.9): a.rect(-3, y - .07, 3, y + .07, "#2C2826")
        a.rect(-.1, 0, .1, 9.9, "#2C2826")
    else:
        a.rect(-34, 0, 34, .65, "#26242B"); a.rect(-34, 3.85, 34, 4.2, t["trim"], 1)
        for k in range(14):
            x = -33.4 + k * 4.85
            if abs(x + 2.1) > 6: a.rect(x, 1, x + 4.25, 3.6, t["trim"], 1); a.rect(x + .2, 1.2, x + 4.05, 3.4, "#17493A")
        a.rect(-3, 0, 3, 9.9, "#FFE6C8", 2)
        for s in (-1, 1):
            a.rect(s * 1.5 - 1.4, .2, s * 1.5 + 1.4, 9.7, "#DDEFE9", 2); a.disc(s * 1.5, 5.4, 1.1, "none", 0); a.rect(s * 1.5 - 1.4, 5.2, s * 1.5 + 1.4, 5.5, t["trim"])
            a.rect(s * 3.9 - .5, 0, s * 3.9 + .5, 9.6, t["wall"], 2); a.rect(s * 3.9 - .7, 9.2, s * 3.9 + .7, 9.9, t["trim"], 2); a.rect(s * 3.9 - .7, 0, s * 3.9 + .7, .5, t["trim"], 2)
        a.poly([(-5, 9.9), (5, 9.9), (0, 11.4)], t["trim"], 2); a.poly([(-3.6, 10.1), (3.6, 10.1), (0, 11.1)], "#1C5742", 1)
    a.rect(-34, 14.4, 34, 15, {0: "#8B8268", 1: "#FFFFFF", 2: "#F2E8DA", 3: t["trim"]}[i], 1)


# ------------------------------------------------------------------ floor pattern (polys on y = 0)
def floor(a, t, x0=-34, x1=34, z0=-20, z1=10):
    i = TIERS.index(t)
    def q(xa, za, xb, zb, f, op=1):
        xa, xb, za, zb = max(x0, xa), min(x1, xb), max(z0, za), min(z1, zb)
        if xa < xb and za < zb: a.poly([(xa, 0, za), (xb, 0, za), (xb, 0, zb), (xa, 0, zb)], f, 0, op)
    q(x0, z0, x1, z1, t["floor"])
    if i == 0:
        for ix in range(8):
            for iz in range(4): q(-34 + ix * 8.5 + .08, -20 + iz * 7.5 + .08, -34 + ix * 8.5 + 8.42, -20 + iz * 7.5 + 7.42, mix("#A39C8C", "#857E70", ((ix * 5 + iz * 3) % 4) * .16))
        for c in BAYS:
            for s in (-1, 1): q(c + s * 8.4 - .2, -8.5, c + s * 8.4 + .2, 9.4, "#E0B23C")
            q(c - 8.4, 9, c + 8.4, 9.4, "#E0B23C")
            a.poly([(c + 2.4 + 1.7 * math.cos(k * .5), 0, 5 + 1.1 * math.sin(k * .5)) for k in range(13)], "#5E584E")
        for k in range(5): q(-2 + k * .9, -13, -1.5 + k * .9, -11, "#4F4B45")
    elif i == 1:
        for ix in range(34):
            for iz in range(4):
                off = (ix * 37 % 11) * .6
                q(-34 + ix * 2 + .04, -20 + iz * 10 - off, -34 + ix * 2 + 1.96, -20 + iz * 10 - off + 9.9, mix("#D9AE7C", "#BE8F5C", ((ix * 7 + iz * 5) % 5) * .14))
        for c in BAYS:
            for ix in range(7):
                for iz in range(8): q(c - 7 + ix * 2, -7 + iz * 2, c - 5 + ix * 2, -5 + iz * 2, "#F4F1E6" if (ix + iz) % 2 else "#8CCDBB")
    elif i == 2:
        for k in range(1, 8): q(-34 + k * 8.5 - .06, z0, -34 + k * 8.5 + .06, z1, "#C9A05C")
        for k in range(1, 4): q(x0, -20 + k * 7.5 - .06, x1, -20 + k * 7.5 + .06, "#C9A05C")
        rng = random.Random(4)
        for k in range(420):
            x, z, s = rng.uniform(-33.5, 33.5), rng.uniform(-19.6, 9.6), rng.uniform(.15, .42)
            if x0 < x < x1 and z0 < z < z1: a.poly([(x - s, 0, z), (x, 0, z - s * .8), (x + s, 0, z + .1), (x + .1, 0, z + s)], ["#C8745A", "#7E9478", "#5A5048", "#FFFFFF", "#D69696"][k % 5])
    else:
        for ix in range(20):
            for iz in range(9): q(-34 + ix * 3.4, -20 + iz * 3.3333, -30.6 + ix * 3.4, -16.6667 + iz * 3.3333, "#2B2930" if (ix + iz) % 2 else "#EDE7DC")
        for c in BAYS:
            for r, f in ((3.6, "#D9AC50"), (3.4, "#EDE7DC")): a.poly([(c + r * math.cos(k * math.pi / 18), 0, r * math.sin(k * math.pi / 18)) for k in range(36)], f)
            a.poly([(c + (3.2 if k % 2 == 0 else 1.5) * math.cos(k * math.pi / 8), 0, (3.2 if k % 2 == 0 else 1.5) * math.sin(k * math.pi / 8)) for k in range(16)], "#1C5742")


# ------------------------------------------------------------------ partition face in the key view (x = +-9.5)
def partition(a, t, s):
    i, x = TIERS.index(t), s * 9.5
    P = lambda z, y: (x, y, z)
    R = lambda za, ya, zb, yb, f, sw=0, op=1: a.poly([P(za, ya), P(zb, ya), P(zb, yb), P(za, yb)], f, sw, op)
    if i == 2: a.poly([P(10, 0), P(-9, 0), P(-9, 4.6)] + [P(-6.6 - 2.4 * math.cos(k * math.pi / 16), 4.6 + 2.4 * math.sin(k * math.pi / 16)) for k in range(9)] + [P(10, 7)], t["part"], 2.5)
    else: R(-9, 0, 10, 7, t["part"], 2.5)
    if i == 0:
        for z in (-4.2, 1, 5.6): R(z - .05, 0, z + .05, 7, INK)
        R(-3.6, 3.9, .4, 6.4, "#D9BE8E", 1.5)
        for k in range(40): R(-3.3 + (k % 8) * .5, 4.2 + k // 8 * .5, -3.2 + (k % 8) * .5, 4.3 + k // 8 * .5, INK)
        R(-9, 7, 10, 7.35, "#8C7350", 2)
    elif i == 1:
        R(-9, 0, 10, 3.35, "#5FB3A1", 1.5); R(-9, 3.35, 10, 3.6, t["trim"], 1); R(-9, 7, 10, 7.35, "#D9AE7C", 2)
    elif i == 2:
        for k in range(23): R(-8.7 + k * .8, .2, -8.3 + k * .8, 4.5 if k < 2 else 6.7, "#8A5D40")
        R(.2, 2.6, 3.8, 6.8, "#6B4630")
    else:
        R(-9, 0, 10, .6, "#26242B"); R(-1.7, 1.8, 5.7, 6.5, t["trim"], 2); R(-1.5, 2, 5.5, 6.3, "#5CC6DC", 1.5); R(-1.5, 2, 5.5, 2.4, "#E8D4A5")
        for k, c in enumerate(["#FF8C28", "#FFD73C", "#FFFFFF", "#FF5A5A"]): a.poly([P(-.6 + k * 1.6 + .4 * math.cos(q * .6), 3.4 + (k * 7 % 3) * .8 + .25 * math.sin(q * .6)) for q in range(11)], c, 1)
        R(-9, 7, 10, 7.35, t["trim"], 2)


def text(x, y, s, size=14, w=400, fill=INK, anchor="start"):
    s = s.replace("&", "&amp;")
    return f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{w}" fill="{fill}" text-anchor="{anchor}">{s}</text>'


def page(name, body, head, sub):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" font-family="Segoe UI,Arial,sans-serif"><rect width="{W}" height="{H}" fill="{PAPER}"/>'
           + text(40, 56, head, 32, 700) + text(40, 84, sub, 16, 400, "#5B5470") + "".join(body) + "</svg>")
    path = os.path.join(OUT, name)
    tmp = path + ".svg"
    open(tmp, "w", encoding="utf8").write(svg)
    exe = shutil.which("msedge") or r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
    subprocess.run([exe, "--headless=new", "--disable-gpu", f"--window-size={W},{H}", "--hide-scrollbars", "--screenshot=" + path + ".png",
                    "file:///" + tmp.replace("\\", "/")], check=True, capture_output=True)
    os.remove(tmp)
    print("wrote", path + ".png")


def boxes(i):
    for group, lst in (("fixed", PH["common"]), ("prop", PH["tiers"][i]), ("decor", PH["decor"])):
        for b in lst:
            for c in (BAYS if b.get("bay") else (0,)):
                yield group, b["id"], b["at"][0] + c, b["at"][1], b["at"][2], b["size"], c


def plan(i, t):
    o, k = [], 15.2
    ox, oz = W / 2, 728
    # elevations
    for title, cam, y in (("Mirror wall (front view, as the player sees it)", Flat(405, 325, 10.6, -1), 135), ("Front wall with the door (back view)", Flat(1195, 325, 10.6, 1), 135)):
        a = Art(cam)
        if cam.u < 0:
            for c in BAYS: bay(a, t, c)
            for s in (-34, 34): a.rect(min(s, s * 30 / 34), 0, max(s, s * 30 / 34), 15, mix(t["wall"], t["low"], .25), 1)
            for s in (-10, 10): a.rect(s - .5, 0, s + .5, 7, t["part"], 1.5)
        else:
            a.at = lambda x, y: (x, y, -20)
            front(a, t)
        for g, n, x, by, z, sz, c in boxes(i):
            if (z > 9 if cam.u < 0 else z < -14 and by < 12) and n not in ("tank life", "red carpet"):
                (px, py), (qx, qy) = cam.p(x - sz[0] / 2, by, 0), cam.p(x + sz[0] / 2, by + sz[1], 0)
                o_ = "#7A5CFF" if g == "prop" else "#D6404B"
                a.o.append(f'<rect x="{min(px, qx):.1f}" y="{qy:.1f}" width="{abs(qx - px):.1f}" height="{py - qy:.1f}" fill="{o_}" fill-opacity=".10" stroke="{o_}" stroke-dasharray="5 4" stroke-width="1.4"/>')
        a.rect(-34, 0, 34, 15, "none", 3)
        o += [text(cam.ox, y + 12, title, 17, 700, INK, "middle")] + a.o
    # plan
    class Top:  # +X right, +Z down the page
        def p(s, x, y, z): return ox + x * k, oz - 65 + (z + 5) * k
    a = Art(Top())
    a.poly([(-35, 0, -21), (35, 0, -21), (35, 0, 11), (-35, 0, 11)], INK)
    floor(a, t)
    P = a.cam.p
    for px in (-10, 10): a.poly([(px - .5, 0, -9), (px + .5, 0, -9), (px + .5, 0, 10), (px - .5, 0, 10)], t["part"], 2)
    for s in (-1, 1):
        for z in (-12, 2): a.poly([(s * 34, 0, z - 3), (s * 35, 0, z - 3), (s * 35, 0, z + 3), (s * 34, 0, z + 3)], "#BFE8FF", 2)
    a.poly([(-3, 0, -21), (3, 0, -21), (3, 0, -20), (-3, 0, -20)], "#BFE8FF", 2)
    if i: a.poly([(11.8, 0, -18.3), (18.2, 0, -18.3), (18.2, 0, -16), (11.8, 0, -16)], t["trim"], 2)
    for c in BAYS:
        a.poly([(c - 3, 0, 10), (c + 3, 0, 10), (c + 3, 0, 9.6), (c - 3, 0, 9.6)], GLASS, 2)
        for bx, bz, bw, bd in ((3.7, -3.2, 2.4, 7.6), (-3.7, -3.2, 2.4, 7.6), (0, -6.9, 7.6, 2.4)):
            a.poly([(c + bx - bw / 2, 0, bz - bd / 2), (c + bx + bw / 2, 0, bz - bd / 2), (c + bx + bw / 2, 0, bz + bd / 2), (c + bx - bw / 2, 0, bz + bd / 2)], mix(t["trim"], "#FFFFFF", .55), 2)
        side = -1 if c > 0 else 1
        pts = [P(*q) for q in ((0, 0, -17), (c + side * 6.5, 0, -11), (c + side * 6.5, 0, 3.5), (c, 0, 3.5), (c, 0, 1.2))]
        a.o.append('<polyline points="%s" fill="none" stroke="#fff" stroke-width="5" opacity=".8"/>' % " ".join("%.1f,%.1f" % q for q in pts))
        a.o.append('<polyline points="%s" fill="none" stroke="#1E88E5" stroke-width="2.5" stroke-dasharray="8 5"/>' % " ".join("%.1f,%.1f" % q for q in pts))
    for g, n, x, by, z, sz, c in boxes(i):
        if by > 5 and n not in ("chandelier",): continue
        (px, py), (qx, qy) = P(x - sz[0] / 2, 0, z - sz[2] / 2), P(x + sz[0] / 2, 0, z + sz[2] / 2)
        col = {"prop": "#7A5CFF", "decor": "#D6404B", "fixed": INK}[g]
        a.o.append(f'<rect x="{px:.1f}" y="{min(py, qy):.1f}" width="{qx - px:.1f}" height="{abs(qy - py):.1f}" fill="#fff" fill-opacity=".45" stroke="{col}" stroke-dasharray="5 4" stroke-width="1.8"/>')
        if sz[0] > 1.7 and (not c or n == "chair"):
            a.o.append(f'<text x="{(px + qx) / 2:.1f}" y="{(py + qy) / 2 + 4:.1f}" font-size="11" font-weight="600" text-anchor="middle" fill="{INK}" stroke="#fff" stroke-width="3" paint-order="stroke">{n}</text>')
    for c in BAYS:
        x, y = P(c, 0, -3.2); a.o.append(f'<circle cx="{x}" cy="{y}" r="7" fill="#7A5CFF" stroke="{INK}" stroke-width="2"/>')
    o += [text(W / 2, 378, "Floor plan, 68 x 30 studs (mirror wall at the bottom, door at the top)", 17, 700, INK, "middle")] + a.o
    y = 1030
    for n, (col, s) in enumerate([("#7A5CFF", "dashed violet: props (placeholder)"), ("#D6404B", "dashed red: buyable decor"), ("#1E88E5", "customer walk line, keep clear"), (INK, "dashed ink: chair, lamp (fixed)")]):
        o.append(f'<rect x="{60 + n * 330}" y="{y}" width="22" height="14" fill="{col}" rx="3"/>' + text(90 + n * 330, y + 12, s, 14))
    o.append(text(60, y + 44, "Violet dot = the stylist's camera. Benches stand 3.7 studs left, right and behind it, tops at 3.8. Chairs, benches, tool pads, camera and walk lines are exactly Config.luau.", 14, 400, "#5B5470"))
    page(f"t{i + 1}_{t['id']}_plan", o, f"Tier {i + 1} · {t['name']} · plan and elevations", t["line"])


def look(i, t):
    o = []
    o.append(f'<defs><clipPath id="k"><rect x="40" y="110" width="1040" height="640" rx="14"/></clipPath></defs><g clip-path="url(#k)">')
    a = Art(Persp(560, 395, 560))
    floor(a, t, -9.5, 9.5, -8.8, 10)
    for c in (-20, 20, 0): bay(a, t, c)
    for s in (-1, 1): partition(a, t, s)
    # chair stand-in + bench tops, only to show scale
    a.poly([(-1.5, 2.2, .2), (1.5, 2.2, .2), (1.5, 4.3, .8), (-1.5, 4.3, .8)], "#7A5CFF", 2, .35)
    for s in (-1, 1): a.poly([(s * 2.5, 3.8, -7), (s * 4.9, 3.8, -7), (s * 4.9, 3.8, .6), (s * 2.5, 3.8, .6)], mix(t["trim"], "#FFFFFF", .5), 2)
    o += a.o + ["</g>", f'<rect x="40" y="110" width="1040" height="640" rx="14" fill="none" stroke="{INK}" stroke-width="3"/>', text(56, 740, "Key view: one bay, walls and floor only. Violet = chair placeholder.", 13, 600)]
    # palette
    for n, (nm, c) in enumerate(t["pal"]):
        y = 110 + n * 72
        g = round(sum(int(c[1 + 2 * j:3 + 2 * j], 16) * w for j, w in enumerate((.3, .59, .11))))
        o.append(f'<rect x="1110" y="{y}" width="120" height="60" rx="8" fill="{c}" stroke="{INK}" stroke-width="2.5"/><rect x="1238" y="{y}" width="26" height="60" rx="5" fill="rgb({g},{g},{g})"/>')
        o += [text(1278, y + 26, nm, 17, 700), text(1278, y + 48, c, 14, 400, "#5B5470")]
    o += [text(1110, 640, "Mood", 17, 700)]
    words, line, y = t["mood"].split(), "", 664
    for w in words + [None]:
        if w is None or len(line) + len(w) > 54: o.append(text(1110, y, line, 15)); line, y = "", y + 21
        line += (w or "") + " "
    o += [text(1110, y + 10, "Light: " + t["light"], 14, 600, "#5B5470")]
    # signature crops of the same drawing
    views = {0: [("floor", 0), ("front", (0, 8.4, 3.4)), ("bay", (-7, 6.6, 3.2)), ("part", 0)], 1: [("bay", (0, 11.4, 3)), ("bay", (-7, 2.4, 2.4)), ("floor", 0), ("part", 0)],
             2: [("bay", (0, 8, 5)), ("bay", (-6.4, 2.4, 2.4)), ("win", 0), ("floor", 0)], 3: [("bay", (0, 11.6, 3.2)), ("bay", (4.2, 12.4, 2.4)), ("part", 0), ("floor", 0)]}[i]
    for n, ((kind, v), (nm, d)) in enumerate(zip(views, t["sig"])):
        x, y, w, h = 40 + n * 385, 790, 365, 270
        o.append(f'<defs><clipPath id="c{n}"><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="12"/></clipPath></defs><g clip-path="url(#c{n})"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{mix(t["wall"], "#FFFFFF", .3)}"/>')
        if kind in ("bay", "front"):
            s = h / (2 * v[2]); u = -1 if kind == "bay" else 1
            a = Art(Flat(x + w / 2 - u * v[0] * s, y + h / 2 + v[1] * s, s, u)); bay(a, t, 0) if kind == "bay" else front(a, t)
        elif kind == "floor":
            a = Art(Persp(x + w / 2, y + 60, 190, (0, 11, -10), -.75)); floor(a, t, -13, 13, -9, 10)
        elif kind == "part":
            a = Art(Persp(x + w / 2 + 330, y + h / 2 - 40, 330, (0, 6.5, -13), -.12)); floor(a, t, 0, 9.5, -12, 10); partition(a, t, 1)
        else:
            a = Art(Flat(x + w / 2, y + h - 10, 40, 1)); a.arch(0, .5, 3, 3.3, "#C8745A", 2); a.arch(0, .5, 3, 3, "#FFC79A", 2)
            a.disc(1, 2.4, .7, "#FFF0C8"); [a.rect(-3 + j * .75, .5, -2.3 + j * .75, 1.2 + (j * 5 % 4) * .4, "#B8705E") for j in range(8)]
            [a.rect(xx - .06, .5, xx + .06, 5.8 if xx == 0 else 5.4, "#2C2826") for xx in (-1.5, 0, 1.5)]; [a.rect(-3, yy - .06, 3, yy + .06, "#2C2826") for yy in (1.8, 3.1)]; a.rect(-3.5, .1, 3.5, .5, "#F2E8DA", 2)
        o += a.o + ["</g>", f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="12" fill="none" stroke="{INK}" stroke-width="2.5"/>', text(x + 4, y + h + 28, nm, 19, 700), text(x + 4, y + h + 50, d, 14, 400, "#5B5470")]
    page(f"t{i + 1}_{t['id']}_look", o, f"Tier {i + 1} · {t['name']} · look", t["line"])


for n, t in enumerate(TIERS):
    if len(sys.argv) < 2 or str(n + 1) in sys.argv[1:]:
        plan(n, t)
        look(n, t)
