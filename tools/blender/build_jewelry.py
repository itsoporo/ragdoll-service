"""The 50 pieces of hand jewellery (design/art/ACCESSORIES.md, accessories.json, design/png/art/accessories).

    blender --background --factory-startup --python tools/blender/build_jewelry.py [-- id or number ...]

Writes src/shared/meshes/jewelry/<id>.luau (one mesh each, decode with Shared.MeshData, worn by client/Jewelry) and, without arguments,
src/shared/JewelryList.luau (names, prices, places). Right hand, rest pose, skinned to the glove's own bones: a rigid piece to one bone.
Triangles tagged "metal" come first, then "soft" (stones, pearls, dials, leather, cloth). The shapes are those of the sheets with few
triangles (MAX; the triMax of accessories.json is met by most); see jewelkit.py for the units and the baked metal.
"""
import json, os, sys
from math import atan2, ceil, cos, hypot, pi, sin, tau
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jewelkit import *

OUT = os.path.join(hr.SRC, "shared", "meshes", "jewelry")
ITEMS = json.load(open(os.path.join(hr.ROOT, "design", "art", "accessories.json"), encoding="utf-8"))["accessories"]
IVORY, EMERALD, CITRINE = "#FFFAF0", "#0D8862", "#FCB73C"
SHEET = A([[1, 0, 0], [0, 0, 1], [0, -1, 0]])                       # ring axes -> game axes: (x, z, -y)
FIT = {"Thumb": .65, "Index": .62, "Middle": .62, "Ring": .62}      # along the segment: the glove stays inside a rigid ring in all 22 poses there
MAX = {1: 1900, 2: 3200}                                             # triangles by places taken: two full hands stay under 6,400, less than the two gloves
RADIUS = {"Thumb2": .120, "Index2": .103}                          # other rings .111
WRIST = 1.03                                                        # the glove's wrist is 0.176 at rest, up to 0.185 when it bends

GLOVE = hr.glove()
GP, GT = GLOVE["P"], GLOVE["T"][GLOVE["tag"][GLOVE["T"][:, 0]] == 0]
FLESH = BVHTree.FromPolygons([Vector(p) for p in GP], [tuple(int(x) for x in t) for t in GT])
GW = np.zeros((len(GP), len(hr.NAMES)))
for col in range(4):
    np.add.at(GW, (np.arange(len(GP)), [hr.NAMES.index(GLOVE["bones"][b]) for b in GLOVE["ids"][:, col]]), GLOVE["w"][:, col])


# ------------------------------------------------------------------------------------------------- wrist
def clasp(m, y=0, lobster=False):
    k = len(G)
    if lobster:
        halo(.055, 0, .012, .135, .07, .028, m, n=8, m=3)
        box(-.09, 0, -.015, .16, .1, .075, m)
        halo(-.2, 0, .02, .06, .06, .02, m, n=6, m=3)
    else:
        box(0, 0, -.03, .39, .2, .10, m)
        box(-.02, 0, .065, .25, .13, .02, m)
        box(.1, 0, .066, .014, .13, .021, "o", bev=0)
    place(k, pi, 1, y)


def chain(m, count=22, w=.027, y=0, style="cable", steps=8, sides=3):
    """Links round the wrist with a gap for the clasp underneath. Neighbours stand in turned planes and pass through each other."""
    step, t = (tau - .37) / count, angles(steps)
    for j in range(count):
        a, k = -pi + .185 + step * (j + .5), len(G)
        if style == "curb":
            X, Y, Z = step * .95 * np.cos(t), .125 * np.sin(t), .06 * np.sin(2 * t)
        else:
            u = (1 if j % 2 == 0 else -1) * .73
            X = (step * .5 + .05) * np.cos(t)
            if style == "long" or (style == "fig" and j % 4 == 0):
                X = X + .029 * np.tanh(np.cos(t) * 9)
            if style == "fig":                                         # one long link, three short
                X = X * (1.28 if j % 4 == 0 else .81)
                a += step * [.12, .31, .12, -.06][j % 4]
            Y, Z = .08 * np.sin(t) * cos(u), .08 * np.sin(t) * sin(u)
        tube(np.c_[X, Y, Z], w, m, n=sides)
        place(k, a, 1, y)
    clasp(m, y, style != "curb")


def rope(m, a0, a1, seg=80, r=.075, wire=.028, sides=6):
    """Twisted cable in one tube: ridges and grooves run along the diagonals of its grid."""
    a, q = np.linspace(a0, a1, seg + 1)[:, None], angles(sides)[None]
    ridge = (np.arange(seg + 1)[:, None] + np.arange(sides)[None]) % 2 == 0
    k = r + wire * np.where(ridge, .5, -.5)
    v = np.stack([np.sin(a) * (1 + k * np.cos(q)), k * np.sin(q), Shape.f * np.cos(a) * (1 + k * np.cos(q))], -1)
    skin(v, m)
    G[-1]["tone"] = np.where(ridge, .3, -.75).ravel()


def strap(c, ribbed=False):
    band(0, .352, c, 1, .075, n=30, inner=True, bev=.02, tone=0)
    for a in np.linspace(.5, 2.7, 13) if ribbed else ():
        for j in (-1, 1):
            patch(j * a - .035, j * a + .035, -.15, .15, "#34343A", 1.004)
    for a in np.linspace(.42, tau - .42, 36) if not ribbed else ():
        if abs(a - pi) > .26:
            for l in (-1, 1):
                patch(a - .034, a + .034, l * .147 - .0065, l * .147 + .0065, "#E3CA9E", 1.004)


def watch(i, A1, B, C):
    """Returns where the case begins: it is scaled apart from its strap. The seconds hand gets a bone of its own."""
    if i in (0, 2, 3):
        strap(C, i == 3)
        for l in (-1, 1):                                              # tang buckle
            tile(pi, l * .204, .31, .044, A1, .985, .06)
            tile(pi + l * .149, 0, .048, .43, A1, .985, .06)
        tile(pi, 0, .217, .026, A1, 1.03, .045, bev=0)
        for a in (2.29, 2.48):
            patch(a - .02, a + .02, -.02, .02, "#140F10", 1.004)
    else:
        band(0, .36, "s", .965, .03, n=22, inner=True, bev=0, tone=-.7)   # three rows of links on a lining
        for a in angles(26):
            if min(a, tau - a) < .33 or abs(a - pi) < .2:
                continue
            k = len(G)
            for l in (-1, 1):
                tile(a, .148 * l, .215, .118, "s", .95, .085, bev=0)
            tile(a + .11, 0, .205, .165, A1, .955, .10, bev=0)
            for n, g in enumerate(G[k:]):                              # each link brushed a little differently
                g["tone"] = g["tone"] + .22 * sin(a * 9.7 + n // 2)
        tile(pi, 0, .5, .4, "s", .94, .09)
        tile(pi, 0, .3, .15, A1, 1.03, .02)
    at = len(G)
    for j in (-1, 1):                                                  # lugs
        for l in (-1, 1):
            box(j * .33, l * .172, .844, .237, .071, .136, A1, -j * l * .19)
    rect = i == 2

    def outline(k):
        if not rect:
            return xy(angles(26) + pi / 26) * k
        w, q = k * .825, k * .13
        return A([[w - q, k], [q - w, k], [-w, k - q], [-w, q - k], [q - w, -k], [w - q, -k], [w, q - k], [w, k - q]])
    z = lambda p, h: np.c_[p, np.full(len(p), h)]
    walls = [(.40, .80, 0), (.427, .83, -.5), (.427, .955, 0), (.405, 1.0, .5), (.405, 1.025, -.35), (.372, 1.045, .5), (.365, 1.026, -.4)]
    v = A([z(outline(k), h) for k, h, _ in walls])
    skin(v, A1, along=1, smooth=not rect, tone=np.repeat([w[2] for w in walls[1:]], 2 * v.shape[1]))
    if i in (1, 3):                                                    # fluted or scalloped bezel
        q = angles(60 if i == 1 else 44)
        hi = np.arange(len(q)) % 2 == 0
        skin([z(xy(q) * np.where(hi, a, b)[:, None], h) for a, b, h in ((.436, .421, .95), (.430, .413, 1.028), (.385, .385, 1.05))], A1, along=1, smooth=False)
    flat(z(outline(.367), 1.027), B, [0, 0, 0], mat="soft")

    def mark(x, y, w, h, c, a=0, up=1.030):
        flat(z(A([[1, 1], [-1, 1], [-1, -1], [1, -1]]) * [w / 2, h / 2] @ rz(a)[:2, :2] + [x, y], up), c, [x, y, 0], mat="soft")
    gilt = "#C99A3E" if i in (0, 4) else "#C4785F" if rect else "#DDE3EA"
    for j, a in enumerate(angles(60)):
        v = xy(a) * (.92 / max(abs(cos(a)) / .81, abs(sin(a))) if rect else 1)
        if j % 5 == 0 and i == 3:
            flat(z(xy(angles(6)) * .03 + v * .3, 1.031), IVORY, [*v * .3, 0], mat="soft")
        elif j % 5 == 0:
            mark(*v * .3, .082, .024, gilt, a)
        elif i != 3 or j % 5 in (2, 3):
            s = xy(a + pi / 2) * .006
            flat(z(A([v * .335 + s, v * .335 - s, v * .303]), 1.030), "#3A3C46" if i in (0, 2) else "#AEB8C4", [*v * .32, 0], mat="soft")
    if i == 4:                                                         # two registers
        for j in (-1, 1):
            flat(z(xy(angles(12)) * .098 + [j * .155, -.046], 1.0315), A1, [j * .155, -.046, 0])
            flat(z(xy(angles(12)) * .083 + [j * .155, -.046], 1.0335), "#4B4B55", [j * .155, -.046, 0], mat="soft")
            mark(j * .173, -.02, .062, .012, gilt, 1.2 * j, 1.0345)
    if i == 1:                                                         # date
        mark(.222, 0, .075, .06, IVORY, 0, 1.032)
        mark(.222, 0, .012, .036, "#33333B", 0, 1.033)
    k = len(G)                                                         # crown
    cone(.052, .052, 0, .07, A1, 8, smooth=False)
    move(k, A([[0, 0, -1], [0, 1, 0], [1, 0, 0]]), [.345 if rect else .415, 0, .905])
    for a, l, w in ((2.56, .20, .042), (.636, .29, .028)):              # ten past ten
        poly([[-.03, -w * .5], [l * .8, -w * .5], [l, 0], [l * .8, w * .5], [-.03, w * .5]], 0, 0, 1.045 + .008 * (l > .25), .008, "#30323C" if i in (0, 2) else A1, a, bev=0)
        G[-1]["tone"] = G[-1]["tone"] + .35
    disk(0, 0, 1.03, .024, .047, A1, 8, bev=0)
    k = len(G)                                                         # the seconds hand, pointing at twelve
    rod(0, -.085, 0, .30, 1.079, .011, .008, "#C8391F" if i in (0, 1, 3) else A1, bev=0)
    disk(0, 0, 1.089, .03, .018, A1, 6, bev=0)
    for g in G[k:]:
        g["bone"] = "Sweep"
    return at


def dents(rows, c, rng, lo, hi, n):
    """A hammered hoop: rows (y, radius, jitter), every flat struck a little lighter or darker."""
    t = angles(n)
    j = lambda s: rng.uniform(-s, s, n)
    v = []
    for y, r, s in rows:
        k = r + j(s)
        v.append(np.c_[np.sin(t) * k, y + j(s * .4), Shape.f * np.cos(t) * k])
    skin(v + v[:1], c, along=1, smooth=False)
    G[-1]["tone"] = G[-1]["tone"] + np.repeat(rng.uniform(lo, hi, len(G[-1]["T"]) // 2 + 1), 6)[:len(G[-1]["P"])]


def cuff(i, A1, B, C):
    if i == 5:
        chain("g", 22, .046, style="curb", steps=10, sides=4)
    elif i == 6:
        chain("s", 24, .034, style="fig", steps=10)
    elif i in (7, 8):
        chain(A1, 16, .027, style="long", steps=12, sides=4 if i == 7 else 3)
        if i == 8:                                                     # padlock, paved
            halo(0, -.096, .955, .079, .106, .021, A1, n=10)
            box(0, -.223, .925, .239, .2, .075, A1)
            for x in (-.072, 0, .072):
                for y in (-.283, -.223, -.163):
                    gem(x, y, 1.0, .034, .029, B, 5)
    elif i == 9:
        chain("s", 17, .025, -.095)
        chain("g", 17, .025, .095)
    elif i == 10:
        dents([(-.07, .955, 0), (-.068, .995, .004), (-.03, 1.012, .011), (.034, 1.01, .011), (.068, .993, .004), (.07, .955, 0)], "g", np.random.default_rng(85), -.28, .34, 44)
    elif i in (11, 12):
        rope(A1, .30, tau - .30)
        for j in (-1, 1):
            for k in range(3):
                tile(j * (.285 + k * .045), 0, .036, .20, C, .915, .165 if k % 2 == 0 else .185)
            k = len(G)
            setting(0, 0, 0, .108, .118, B, C, 8)
            place(k, j * .185)
    elif i in (13, 14):
        band(0, .40, B, 1, .08, n=26, inner=True, bev=0, tone=0)
        for j in (-1, 1):
            band(j * .2, .034, "#141418", 1.012, .05, n=26, bev=0, tone=0)
            for a in angles(26):
                if abs(a - pi) > .25:
                    patch(a - .05, a + .05, .166 * j - .006, .166 * j + .006, "#A68A77", 1.004)
        for a in angles(18 if i == 13 else 15):
            if abs(pi - a) < .26:
                continue
            for y in (-.083, .083) if i == 13 else (0,):
                k = len(G)
                if i == 13:
                    cone(.108, .02, 0, .085, "s", 4, pi / 4, smooth=False)
                else:
                    cone(.112, .098, 0, .034, "o", 8, tip=False)
                    cone(.09, 0, .03, .175, "s", 8, tip=False)
                place(k, a, 1, y)
        for j in (-1, 1):
            if i == 13:
                tile(pi, .085 * j, .13, .13, "s", 1, .041, 8)
            else:
                tile(pi + .15 * j, 0, .04, .462, "s", .99, .06)
                tile(pi, .217 * j, .332, .039, "s", .99, .06)
        if i == 14:
            tile(pi, 0, .245, .027, "s", 1.05, .025, bev=0)
    elif i == 15:                                                      # tennis bracelet
        band(0, .085, "s", .975, .05, n=28, inner=True, bev=0)
        for a in angles(28):
            if abs(a - pi) < .2:
                continue
            k = len(G)
            cone(.062, .1, 0, .055, "s", 6, tip=False)
            gem(0, 0, .035, .096, .096, B, 6)
            for x, y in xy(angles(4) + pi / 4) * .1:
                soup([[x * 1.12, y * 1.12, .03], [x * .8 - y * .2, y * .8 + x * .2, .085], [x * .8 + y * .2, y * .8 - x * .2, .085]], [(0, 1, 2)], "s", [0, 0, 0], smooth=False, tone=.8)
            place(k, a, .968)
        clasp("s")
    elif i == 16:
        chain("g", 24, .021)
        for j, a in enumerate(angles(9)):
            k = len(G)
            setting(0, 0, -.02, .088, .092, [B, C, EMERALD, CITRINE][j % 4], "g", 8)
            place(k, a, 1.029)
    elif i == 17:                                                      # pearls, larger on top
        for a in angles(24):
            if abs(a - pi) < .2:
                continue
            k = len(G)
            ball(0, 0, 0, .098 + .024 * max(cos(a), 0), B, n=7, m=5)
            place(k, a)
            k = len(G)
            ball(0, 0, 0, .036, "g", n=3, m=3)
            place(k, a + .131)
        for a in np.linspace(pi - .19, pi + .19, 5):
            tile(a, 0, .07, .15, "g", .93, .13)
    elif i == 18:
        band(0, .17, "r", .985, .085, n=26, inner=True, bev=.02)
        for a in angles(26):
            if abs(a - pi) < .21:
                continue
            k = len(G)
            v = A([A([[1, 1], [-1, 1], [-1, -1], [1, -1]]) * [w, h] for w, h in ((.105, .0675), (.06, .04))])
            facets(np.concatenate([v, np.broadcast_to(A([0, .045])[:, None, None], (2, 4, 1))], -1), .02, B, 0, 0, 0, 0, [.5, .5, -.3, -.3, -.45, -.45, .15, .15])
            place(k, a, .985)
        clasp("r")
    elif i == 19:
        t = angles(26)
        for j in (-1, 1):
            tube(np.c_[np.sin(t), np.full(26, j * .142), Shape.f * np.cos(t)], .024, "g", n=3)
            for a in np.linspace(-1.85, 1.85, 14):
                k = len(G)
                ball(0, 0, .012, .054, C, n=5, m=4)
                place(k, a + .06 * j, 1, j * .142)
        band(0, .07, "g", 1.005, .06, n=26, inner=True)
        setting(0, 0, .896, .216, .145, B, "g", 10)


def smith(i, A1, B, C):
    if i == 40:                                                        # a planished wave with a dark channel
        n, rng = 40, np.random.default_rng(190)
        dents([(y, r, s) for y, r, s in ((-.098, .95, 0), (-.1, .99, 0), (-.084, 1.008, .009), (-.03, 1.012, .009), (-.02, .985, 0), (.02, .985, 0),
                                         (.03, 1.012, .009), (.084, 1.008, .009), (.1, .99, 0), (.098, .95, 0))], "s", rng, -.2, .3, n)
        g = G.pop()
        g["P"][:, 1] += .053 * np.sin(np.arctan2(g["P"][:, 0], g["P"][:, 2] / Shape.f) * 5 + .3)
        cut = 6 * n
        for r in range(10):                                            # row by row: the channel is oxidised, its lips burnished
            s = slice(r * cut, (r + 1) * cut)
            G.append(dict(g, P=g["P"][s], N=g["N"][s], T=np.arange(cut).reshape(-1, 3), tone=g["tone"][s] + (-.5 if r == 4 else .45 if r in (3, 5) else -.3 if r == 9 else 0), c="o" if r == 4 else "s"))
    elif i == 41:                                                      # mariner links
        step, t = (tau - .37) / 14, angles(12)
        for j in range(14):
            k = len(G)
            tube(np.c_[.225 * np.cos(t) + .045 * np.tanh(4 * np.cos(t)), .125 * np.sin(t), .045 * np.sin(2 * t)], .042, "g", n=4, a0=pi / 4)
            rod(0, -.1, 0, .1, -.035, .06, .07, "g")
            place(k, -pi + .185 + step * (j + .5), 1.008)
        clasp("g")
    elif i == 42:                                                      # malachite in gold frames
        band(0, .27, "g", .99, .07, n=30, inner=True, bev=0)
        for j in (-1, 1):
            band(.132 * j, .036, "g", 1.022, .04, n=36, bev=0)
        t, w = np.linspace(-.235, .235, 11), .03
        for m, a in enumerate(angles(12) + pi / 12):                   # slanted grain, cut off square at the frame
            for q in range(10):
                x = np.clip([t[q] - w, t[q + 1] - w, t[q + 1] + w, t[q] + w], -.235, .235)
                x[[0, 3]] = -.235 if q == 0 else x[[0, 3]]
                x[[1, 2]] = .235 if q == 9 else x[[1, 2]]
                flat([[sin(a + u) * 1.008, y, Shape.f * cos(a + u) * 1.008] for u, y in zip(x, (-.116, -.116, .116, .116))], [B, C, "#084031", B, "#1E7A5F"][(q + m) % 5], [0, 0, 0], mat="soft")
            tile(a + pi / 12, 0, .04, .255, "g", .988, .042, bev=0)
        clasp("g")
    elif i == 43:                                                      # bypass with two pearls
        a = np.linspace(-.02, tau + .02, 45)
        tube(np.c_[np.sin(a), .162 * (1 - 2 * (a + .02) / (tau + .04)), Shape.f * np.cos(a)], .048, "r", False, n=6)
        for j in (-1, 1):
            for k in range(3):
                at = len(G)
                halo(0, 0, 0, .082 - .010 * k, .082 - .010 * k, .024, "r", n=10, m=3)
                move(at, A([[0, 0, -1], [0, 1, 0], [1, 0, 0]]), 0)
                place(at, (.125 + .055 * k) * j, 1, .16 * j)
            ball(-.02 * j, .162 * j, .915, .148, B, n=12, m=8)
    elif i == 44:                                                      # open cuff with turquoise
        a = np.linspace(-2.65, 2.65, 34)
        for j in (-1, 1):
            tube(np.c_[np.sin(a), j * (.067 + .125 * np.exp(-(a / .49) ** 2)), Shape.f * np.cos(a)], .032, "s", False)
        tube(np.c_[np.sin(a), 0 * a, Shape.f * np.cos(a)], .034, "o", False, n=3)
        for j in (-1, 1):
            for k in range(5):
                tile(j * (.62 + k * .40), 0, .16, .19, "s", .97, .079, 4, bev=0)
                tile(j * (.62 + k * .40), 0, .085, .11, "o", 1.049, .006, 4, bev=0)
            tile(j * 2.637, 0, .08, .209, "s", .949, .094)
            for l in range(-2, 3):                                     # fan stamps
                rod(.235 * j, .056 * l, .415 * j, .085 * l, .878, .034, .05, "s", bev=0)
        disk(0, 0, .839, .285, .119, "o", 16, h=.284, bev=0)
        q, hi = angles(32), np.arange(32) % 2 == 0                     # twisted wire bezel
        skin([np.c_[xy(q) * k, z + np.where(hi, .012, -.012)] for k, z in ((.274, .945), (.25, .985), (.215, .975))], "s", along=1, smooth=False)
        G[-1]["tone"] = np.repeat(np.where(np.arange(len(G[-1]["T"])) // 2 % 2, .35, -.45), 3)
        ball(0, 0, .955, .215, B, d=.115, n=14, m=8)


# ------------------------------------------------------------------------------------------------- fingers
def ring(i, A1, B, C, digit, seg):
    if i == 25:
        band(0, .368, "g", 1, .118, n=48, bev=.045)
    elif i == 26:                                                      # hammered between polished bevels
        rng, n = np.random.default_rng(11), 24
        rows = [(-.30, .90, 0), (-.30, .98, 0), (-.25, 1.0, 0), *((y, 1.007, .022) for y in (-.125, 0, .125)), (.25, 1.0, 0), (.30, .98, 0), (.30, .90, 0)]
        v = [np.c_[np.sin(t) * k, np.full(n, y), np.cos(t) * k] for r, (y, m, j) in enumerate(rows) for t, k in [(angles(n) + .13 * (r % 2), m + rng.uniform(-j, j, n))]]
        skin(v, "s", along=1, smooth=False)
        row = np.repeat(np.arange(8), 2 * n)
        G[-1]["tone"] = np.repeat(np.where((row > 1) & (row < 6), rng.uniform(-.45, .45, len(row)), .3), 3)
    elif i == 27:                                                      # two wires, twisted
        t = angles(48)
        for q, c in ((8 * t, B), (8 * t + pi, A1)):
            tube(np.c_[np.sin(t) * (.955 + .066 * np.sin(q)), .076 * np.cos(q), np.cos(t) * (.955 + .066 * np.sin(q))], .074, c, n=3)
    elif i == 28:
        t = np.linspace(.212, tau - .212, 37)
        tube(np.c_[.959 * np.sin(t), np.linspace(-.142, .142, 37), .959 * np.cos(t)], .071, "s", False, n=5)
        for j in (-1, 1):
            setting(j * .211, -j * .143, .93, .165, .165, B, "s", 8)
    elif i == 29:                                                      # a figure eight of wire
        band(0, .129, "g", .967, .089, n=24)
        t = angles(36)
        tube(np.c_[.70 * np.sin(t), .2 * np.sin(2 * t), .965 + .085 * np.cos(t) - .19 * np.sin(t) ** 2], .055, "g", n=4)
    elif i == 30:                                                      # open heart
        band(0, .14, "r", .976, .094, n=28)
        t = angles(28)
        tube(np.c_[.47 * np.sin(t) ** 3, .029 * (13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)) + .07, 1.03 - .1 * np.sin(t) ** 6], .06, "r", n=5)
    elif i == 31:                                                      # signet
        band(0, .56, "g", 1, .15, n=28, bev=.04)
        disk(0, 0, .80, .608, .265, "g", 8, pi / 8, .524)
        disk(0, 0, 1.055, .486, .03, B, 8, pi / 8, .414, bev=0)
    elif i == 32:                                                      # high six-prong solitaire
        band(0, .161, "s", 1, .11, n=26)
        cone(.13, .33, .93, 1.13, "s", 12, tip=False)
        gem(0, 0, 1.11, .40, .40, B, 10, deep=True)
        for x, y in xy(angles(6)):
            tube([[x * .16, y * .16, .93], [x * .40, y * .40, 1.12], [x * .345, y * .345, 1.235]], [.036, .04, .03], "s", False)
    elif i == 33:
        t = angles(24)
        for j in (-1, 0, 1):
            tube(np.c_[np.sin(t) * .955, np.full(24, j * .187), np.cos(t) * .955], .058, "g")
        setting(0, 0, .97, .22, .411, B, "g", 8)
        for j in (-1, 1):
            setting(j * .34, 0, .94, .115, .115, C, "s", 6)
    elif i == 34:                                                      # one hand, four rings
        beaded = digit in ("Ring", "Middle")
        band(0, .39 if beaded else .153, "r", .985 if beaded else 1, .09, n=18, bev=.03)
        for a in np.linspace(-1.35, 1.35, 9) if beaded else ():
            for j in (-1, 1):
                k = len(G)
                cone(.072, 0, -.03, .055, "r", 4, pi / 4, tip=False, smooth=False)
                place(k, a, .985, j * .165)
        if digit == "Ring":
            ball(0, 0, 1.1, .235, B, n=8, m=6)
        for t in np.linspace(-.8, .8, 6) if digit in ("Index", "Middle") else ():
            k = len(G)
            gem(0, 0, 0, .125, .125, C, 5)
            place(k, t)
    elif i == 35:                                                      # garnet in a rope bezel, open scrolls
        band(0, .50, "o", 1, .117, n=22, bev=.04)
        setting(0, 0, .93, .38, .51, B, "s", 10)
        for x, y in xy(angles(18)) * [.46, .60]:
            k = len(G)
            cone(.08, 0, -.04, .07, "s", 5, tip=False)
            move(k, np.eye(3), [x, y, 1.03])
        a = np.linspace(-.3, 1.6 * pi, 9)
        for j in (-1, 1):
            q = j * (.59 + np.cos(a) * .17)
            for l in (-1, 1):
                tube(np.c_[q, l * (.16 + .11 * np.sin(a)), np.sqrt(np.maximum(1.06 - q ** 2, .02))], .04, "s", False, n=3)
    elif i == 36:                                                      # shield
        band(0, .5, "o", 1, .132, n=22, bev=.04)
        shield = A([[0, .72], [.478, .293], [.451, -.201], [0, -.603], [-.451, -.201], [-.478, .293]])
        for m, z, d, c in ((1, .874, .17, "s"), (.82, 1.03, .06, "o"), (.665, 1.05, .1, "s")):
            poly(shield * m, 0, 0, z, d, c, bev=.3)
        gem(0, .05, 1.14, .20, .42, B, 4)
        for j in (-1, 1):
            for k in range(3):
                tile(j * (.56 + k * .155), 0, .115, .72 - k * .13, "s", .97, .11, bev=.3)
    elif i == 37:                                                      # plates over two segments, bent to the finger
        band(0, .62, "o", 1, .112, n=20, bev=.03)
        w, l = (.74, 1.15) if seg == 1 else (.70, .82)
        plate = A([[-1, -.544], [-.78, .356], [0, .742], [.78, .356], [1, -.544], [0, -.298]]) * [w, l]
        n, arch = len(plate), lambda q, z: np.c_[q, z - .62 * q[:, 0] ** 2]
        P = np.r_[arch(plate, .98), arch(plate, 1.1), arch(plate * .93 + [0, .01], 1.155), arch(A([[0, .30 * l]]), 1.175)]
        _, _, T = grid(3, n, True)
        soup(P, np.r_[T, [(3 * n, 2 * n + j, 2 * n + (j + 1) % n) for j in range(n)]], "s", [0, 0, .7], smooth=False, tone=[-.2] * (2 * n) + [.6] * (2 * n) + [.05] * n)
        for j in (-1, 1):
            for y0, y1, x1, wd in ((.56, .20, .55, .08), (.33, -.02, .52, .067)):
                flat(arch(A([[0, y0], [j * x1, y1], [j * x1, y1 - wd], [0, y0 - wd]]) * [1, l], 1.186), "o", [0, 0, 0], tone=-.4)
            ball(.80 * j, -.10, .70, .09, "s", n=6, m=4)
        if seg == 1:
            setting(0, -.10, 1.10, .17, .17, C, "o", 8)
    elif i == 38:                                                      # tapered crest
        band(0, .426, "o", 1, .106, n=24, bev=.035)
        crest = A([[-.602, -.46], [0, -.264], [.602, -.46], [.497, .36], [.132, .74], [-.132, .74], [-.497, .36]])
        for k, c in enumerate("sos"):
            poly(crest * [1 - k * .27, 1 - k * .074], 0, 0, .80 + .10 * k, .14, c, bev=.3)
    elif i == 39:                                                      # four heavy rings
        band(0, .46 if digit == "Thumb" else .52, "o", .985, .12, n=16, bev=.04)
        for a in np.linspace(-1.5, 1.5, 7) if digit == "Index" else ():
            k = len(G)
            halo(0, 0, 0, .27, .125, .055, "s", .44, n=6, m=3)
            place(k, a)
        if digit == "Middle":
            setting(0, 0, .85, .46, .46, B, "s", 8, pi / 8)
        if digit == "Ring":
            disk(0, 0, .86, .54, .17, "s", 6, pi / 2, bev=.25)
            disk(0, 0, 1.032, .40, .008, "o", 6, pi / 2, bev=0)
            for x in (-.175, 0, .175):
                box(x, 0, 1.04, .055, .46 if x == 0 else .32, .045, "s", bev=0)
        for a in angles(14) if digit == "Thumb" else ():
            tile(a, 0, .17, .50, "s", .965, .07, bev=0)
    elif i == 45:                                                      # two chevrons
        a = angles(28)
        dip = lambda t: -.337 * np.maximum(0, 1 - abs(t) / .939)
        for s in (-1, 1):
            tube(np.c_[.95 * np.sin(a), .19 * s + dip((a + pi) % tau - pi), .95 * np.cos(a)], .068, "r")
        for t in np.linspace(-.44, .44, 5):
            k = len(G)
            cone(.07, .115, -.02, .06, "r", 5, tip=False)
            gem(0, 0, .035, .105, .105, B, 5)
            place(k, t, 1.003, .19 + dip(t))
    elif i == 46:                                                      # split shank, step-cut stone
        a = angles(22)
        for j in (-1, 1):
            tube(np.c_[.934 * np.sin(a), .154 * j * np.maximum(0, np.cos(a)) ** 2, .934 * np.cos(a)], .069, "g")
        stepcut(0, 0, .884, .531, .26, "g", B)
        for j in (-1, 1):
            for l in range(3):
                ball(j * (.635 + .06 * l), 0, .80 - .055 * l, .067, "g", n=5, m=4)
    elif i == 47:                                                      # two leaves pass each other
        a = np.linspace(.355, tau - .355, 27)
        tube(np.c_[.948 * np.sin(a), -.149 * np.cos(a * .5), .948 * np.cos(a)], .078, "s", False)
        m = 9
        x = np.linspace(-.555, .385, m)
        w = .165 * np.sin(np.linspace(.12, pi - .02, m)) ** .8
        for j in (-1, 1):
            mid = np.c_[j * x, j * (.18 + .152 * (x + .085)), 1.06 - .52 * x ** 2]
            for s in (-1, 1):                                          # rib raised, halves dished and cut by veins
                edge = mid + np.c_[np.zeros(m), s * w, -.075 - .15 * w]
                tone = [t for q in range(m - 1) for t in ((.45, .35) if q % 2 else (.2, -.25))] + [.4] * (2 * m - 2)
                soup(np.r_[mid, edge, edge - [0, 0, .05]], grid(3, m, False)[2], "s", mid.mean(0) - [0, 0, .5], smooth=False, tone=tone)
            tube(mid[::2] + [0, 0, .008], .017, "o", False, n=3)
    elif i == 48:                                                      # a pear and a round, side by side
        t = np.linspace(.238, tau - .238, 29)
        tube(np.c_[.94 * np.sin(t), .097 * np.cos(t / 2), .94 * np.cos(t)], .076, "g", False)
        setting(-.269, -.084, .92, .243, .243, C, "g", 8)
        t = angles(12)
        pear = np.c_[.234 * np.cos(t) * (1 - .56 * np.sin(t)), .427 * np.sin(t)] @ rz(-.29)[:2, :2]
        poly(pear * 1.13, .248, .055, .90, .17, "g", bev=.25)
        crown = [q for j in range(12) for q in ((.4, -.1) if j % 2 else (-.3, .2))]
        crown[8] = 1.
        facets(A([np.c_[pear * b, np.full(12, h)] for b, h in ((1, 0), (.56, .13))]), .05, B, .248, .055, 1.055, 0, crown)
        for x, y in np.r_[xy(angles(3) + 1.2) * .25 - [.269, .084], pear[[3, 7, 10]] * 1.05 + [.248, .055]]:
            ball(x, y, 1.06, .042, "g", n=4, m=3)
    elif i == 49:                                                      # sapphire between baguettes
        band(0, .32, "s", .982, .125, n=24, bev=.03)
        for j in (-1, 1):
            for k in range(3):
                tile(j * (.52 + k * .165), 0, .15, .69 - .11 * k, "s", .875, .16, bev=0)
                tile(j * (.52 + k * .165), 0, .115, .58 - .11 * k, C, 1.03, .05, bev=0, stone=True)
            for l in (-1, 1):
                box(j * .339, l * .416, .934, .134, .14, .17, "s")
        stepcut(0, 0, .891, .324, .452, "s", B)


# ------------------------------------------------------------------------------------------------- on the hand
def anchor(name, at=None):
    """Centre and turn of a ring on a finger segment, in ring axes."""
    p, q = hr.HEAD[name] @ SHEET, hr.TAIL[name] @ SHEET
    d = q - p
    return p + (FIT[name[:-1]] if at is None else at) * d, rz(atan2(-d[0], d[1]))


def to_game(k, bone):
    move(k, SHEET.T, 0)
    for g in G[k:]:
        g["bone"] = g["bone"] or bone


def on_wrist(height=.228, case=None):
    for n, g in enumerate(G):
        s = A([.281, .281, .219]) if case is not None and n >= case else A([.196 * WRIST, height, .217 * WRIST])
        g["P"], g["N"] = g["P"] * s + [0, -.105, 0], unit(g["N"] / s)
    to_game(0, "Forearm")


def surface(p):
    """The nearest spot of the glove: point, normal, bone weights. What takes its weights from there moves with the skin."""
    at, _, f, _ = FLESH.find_nearest(Vector(p))
    a, b, c = GP[GT[f]]
    m = np.linalg.lstsq(np.c_[b - a, c - a], A(at) - a, rcond=None)[0]
    w = np.clip([1 - m.sum(), *m], 0, 1)
    w /= w.sum()
    return A(at), unit(w @ GLOVE["N"][GT[f]]), w @ GW[GT[f]]


def back(x, z):
    """The back of the hand at x, z: point and normal."""
    hit = FLESH.ray_cast(Vector((x, .6, z)), Vector((0, -1, 0)))[0]
    return surface(hit if hit else (x, .2, z))[:2]


def drape(a, b, c, size, first=None, last=None, lift=.007):
    """Fine chain over the back of the hand from a to b (x, z), link by link on the skin; first, last: hang it there instead."""
    a, b = A(a, float), A(b, float)
    n = max(2, round(np.linalg.norm(b - a) / size))
    pts = [back(*(a + (b - a) * t)) for t in np.linspace(0, 1, 2 * n + 1)]
    P, N = A([p + v * lift for p, v in pts]), A([v for _, v in pts])
    if first is not None:
        P[0] = first
    if last is not None:
        P[-1] = last
    t = angles(5)[:, None]
    for j in range(n):
        d = P[2 * j + 2] - P[2 * j]
        v, up = unit(d), N[2 * j + 1]
        side = unit(np.cross(v, up)) * .8 + up * .6 * (-1) ** j
        tube((P[2 * j] + P[2 * j + 2]) / 2 * .5 + P[2 * j + 1] * .5 + np.linalg.norm(d) * .62 * np.cos(t) * v + size * .34 * np.sin(t) * side, .0046, c, n=3)
        G[-1]["bone"] = "surface"


def stand(k, x, z):
    """Puts what was modelled on +Z (fingers +Y, real size) on the back of the hand."""
    p, up = back(x, z)
    y = unit(A([0, 0, -1]) + up * up[2])
    R = A([np.cross(y, up), y, up])
    for g in G[k:]:
        g["P"], g["N"], g["bone"] = g["P"] @ R + p, g["N"] @ R, "Palm"


def bridge(i, A1, B, C, bones):
    chain(A1, 16, .026, steps=7)
    on_wrist()
    m, size, hub = METAL[A1], {20: .036, 21: .052, 22: .042}[i], (0, -.282)
    for name in bones:
        k = len(G)
        band(0, .2, A1, 1, .108, n=18)
        if i == 21:
            band(.14, .063, C, 1.02, .03, n=18, bev=0, tone=.3)
        halo(0, -.16, 1.03, .055, .12, .036, A1, n=6, m=3)
        at, R = anchor(name)
        move(k, R, at, .111)
        to_game(k, name)
        loop = (A([0, -.27, 1.05]) @ R * .111 + at) @ SHEET.T
        x = hr.HEAD[name][0] * .42
        drape((x, .10), (x, -.06), m, size, first=[x, .2 - abs(x) * .08, .10])
        drape((x, -.06), hub, m, size)
        drape(hub, (loop[0], loop[2]), m, size, last=loop)
    if i == 22:
        for x, r in ((0, .053), (-.072, .023), (.072, .023)):
            k = len(G)
            ball(0, 0, r * .8, r, B, n=10 if x == 0 else 7, m=7 if x == 0 else 4)
            cone(r * .75, r * .95, -.004, r * .45, A1, 8, tip=False)
            stand(k, x, -.282)
    else:
        for x, z, w, h, n in ((0, -.282, .045, .045, 8), (0, -.128, .023, .023, 6), (0, -.435, .023, .023, 6)) if i == 20 else ((0, -.282, .064, .10, 6), (-.088, -.282, .022, .031, 6), (.088, -.282, .022, .031, 6)):
            k = len(G)
            setting(0, 0, -.004, w, h, B, "g" if i == 20 else "s", n)
            stand(k, x, z)


def cut_glove(hems):
    """The part of the glove a fingerless mitt covers: points, normals, weights, triangles."""
    val = GP[:, 2] - .140                                              # below 0 inside: down to the wristband, up to the hem of the finger it is on
    for bone, (at, R) in hems:
        mine = GW[:, [j for j, n in enumerate(hr.NAMES) if n[:-1] == bone[:-1] and n >= bone]].sum(1)
        val = np.maximum(val, np.minimum(((GP @ SHEET - at) @ R.T)[:, 1], (mine - .3) * .2))
    rows, tris, cache = [], [], {}

    def vert(a, b, t):
        if (a, b) not in cache:
            cache[a, b] = len(rows)
            rows.append([x[a] + (x[b] - x[a]) * t for x in (GP, GLOVE["N"], GW)])
        return cache[a, b]
    for t in GT:
        out = []
        for a, b in zip(t, np.roll(t, -1)):
            if val[a] <= 0:
                out.append(vert(int(a), int(a), 0))
            if val[a] * val[b] < 0:
                lo, hi = sorted((int(a), int(b)))
                out.append(vert(lo, hi, val[lo] / (val[lo] - val[hi])))
        tris += [(out[0], out[j], out[j + 1]) for j in range(1, len(out) - 1)]
    P, N, W = [A(x) for x in zip(*rows)]
    return P, unit(N), W, A(tris)


def mitt(knit, B, bones):
    band(0, .44, B, 1.03, .10, n=26, inner=True, bev=.03, tone=0)
    for j in (-1, 1):
        band(j * .2, .04, "#836E5A" if knit else "#17151B", 1.05, .06, n=26, bev=.015, tone=0)
    if knit:
        for j, a in enumerate(angles(26)):
            patch(a - .05, a + .05, -.17, .17, "#A48D78" if j % 2 else "#94806C", 1.034)
        for a in (-.14, .14):
            tile(a, 0, .15, .15, "s", 1.03, .04, 8)
    else:
        for a in angles(18):
            tile(a, 0, .12, .13, "s", 1.02, .06, 4, pi / 4, bev=.35)
    on_wrist(.25)
    hems = [(bone, anchor(bone, .06 if bone == "Thumb2" else .5)) for bone in bones]
    P, N, W, T = cut_glove(hems)
    if knit:                                                           # the glove's own triangles a hair outside it: they can never cross
        G.append(dict(P=P + N * .0055, N=N, T=T, tone=np.zeros(len(P)), c=B, mat="soft", stone=False, bone="own", W=W, cloth=True))
    else:
        net(P, N, W, T, B)
    for _, (at, R) in hems:
        k = len(G)
        band(0, .36, B, 1.0, .12, n=16, bev=.04, tone=0)
        reach = [FLESH.ray_cast(Vector(at @ SHEET.T), Vector(A([sin(a), 0, cos(a)]) @ R @ SHEET.T), .15)[3] or .11 for a in angles(16)]
        P = G[-1]["P"]                                                 # as wide as the glove is there, all round
        r = np.interp(np.arctan2(P[:, 0], P[:, 2]) % tau, np.r_[angles(16), tau], reach + reach[:1]) + .013
        P *= np.c_[r, np.full(len(P), .115), r]
        move(k, R, at)
        to_game(k, "surface")


def net(P, N, W, T, c, gap=.07, width=.009, lift=.008):
    """Fishnet: flat threads where slanted planes cut the glove, thinned to what the curve needs."""
    def thin(p, a, b, keep):
        if b - a < 2:
            return
        ab = p[b] - p[a]
        u = np.clip((p[a + 1:b] - p[a]) @ ab / max(ab @ ab, 1e-12), 0, 1)
        off = np.linalg.norm(p[a + 1:b] - p[a] - u[:, None] * ab, axis=1)
        if off.max() > .004 or np.linalg.norm(ab) > .16:
            m = a + 1 + int(off.argmax())
            keep.add(m)
            thin(p, a, m, keep)
            thin(p, m, b, keep)
    _, first, same = np.unique(np.round(P * 1e4), axis=0, return_index=True, return_inverse=True)      # a thread runs on over the seams of the glove
    T = first[same.ravel()][T]
    for s in (-1, 1):
        d = (P[:, 0] + s * P[:, 2]) / 2 ** .5
        for level in np.arange(ceil(d.min() / gap), d.max() / gap) * gap + .0007:
            near, spots = {}, {}
            for t in T:
                ends = []
                for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
                    a, b = min(a, b), max(a, b)
                    if (d[a] < level) != (d[b] < level):
                        u = (level - d[a]) / (d[b] - d[a])
                        spots[a, b] = [x[a] + (x[b] - x[a]) * u for x in (P, N, W)]
                        ends.append((a, b))
                if len(ends) == 2:
                    near.setdefault(ends[0], []).append(ends[1])
                    near.setdefault(ends[1], []).append(ends[0])
            while near:                                                # walk each thread from an end, or from anywhere if it closes
                here = next((k for k in near if len(near[k]) == 1), next(iter(near)))
                line = [here]
                while near.get(here):
                    nxt = near[here].pop()
                    near[nxt].remove(here)
                    here = nxt
                    line.append(here)
                near = {k: v for k, v in near.items() if v}
                p = A([spots[k][0] for k in line])
                if np.linalg.norm(np.diff(p, axis=0), axis=1).sum() < .03:
                    continue
                keep = {0, len(line) - 1, len(line) // 2}
                thin(p, 0, len(line) // 2, keep)
                thin(p, len(line) // 2, len(line) - 1, keep)
                Q, M, V = [A([spots[line[k]][x] for k in sorted(keep)]) for x in range(3)]
                M = unit(M)
                side = unit(np.cross(unit(np.gradient(Q, axis=0)), M)) * width / 2
                n = len(Q)
                _, _, tri = grid(2, n, False)
                both = np.r_[Q - side, Q + side] + np.r_[M, M] * lift
                turned = (np.cross(both[tri[:, 1]] - both[tri[:, 0]], both[tri[:, 2]] - both[tri[:, 0]]) * np.r_[M, M][tri[:, 0]]).sum(1) < 0
                tri[turned] = tri[turned][:, [0, 2, 1]]
                G.append(dict(P=both, N=np.r_[M, M], T=tri, tone=np.zeros(2 * n), c=c, mat="soft", stone=False, bone="own", W=np.r_[V, V]))


def design(i):
    item = ITEMS[i]
    G.clear()
    Shape.f = 1. if item["mount"] == "digit" else .9
    look = item["colors"]
    if i < 5:
        case = watch(i, *look)
        on_wrist(.25, case)
    elif i < 20 or 40 <= i < 45:
        (cuff if i < 20 else smith)(i, *look)
        on_wrist()
    elif i < 23:
        bridge(i, *look, item["bones"][3:])
    elif i < 25:
        mitt(i == 23, look[1], item["bones"][3:])
    else:
        for bone in item["bones"]:
            k = len(G)
            ring(i, *look, bone[:-1], int(bone[-1]))
            at, R = anchor(bone, .45 if bone == "Index2" else None)
            move(k, R, at, RADIUS.get(bone, .111))
            to_game(k, bone)
    return finish(FLESH, lambda p: surface(p)[2], item["mount"] == "digit", (0, .219, .105) if i < 5 else None)


def listing():
    """src/shared/JewelryList.luau: what MetaConfig sells."""
    q = lambda s: json.dumps(s, ensure_ascii=False)
    rows = ["\t{ id = %s, slot = %s, name = %s, kind = %s, occupies = { %s }, rarity = %s, price = %d, served = %d, rgb = { %d, %d, %d }, about = %s }," % (
        q(it["id"]), q(it["slot"]), q(it["name"]), q(it["kind"]), ", ".join(map(q, it["occupies"])), q(it["rarity"]), it["price"], it["earn"]["served"],
        *(rgb(it["colors"][it["kind"] == "mitt"]) * 255).round().astype(int), q(it["design"])) for it in ITEMS]
    with open(os.path.join(hr.SRC, "shared", "JewelryList.luau"), "w", encoding="utf-8", newline="\n") as f:
        f.write("-- GENERATED by tools/blender/build_jewelry.py from design/art/accessories.json. Do not edit.\n"
                "-- slot = where it is listed; occupies = the places it takes on a hand; served = customers before it is for sale.\nreturn {\n" + "\n".join(rows) + "\n}\n")


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    over, tris, verts = [], 0, 0
    for i, item in enumerate(ITEMS):
        if want and item["id"] not in want and str(i + 1) not in want:
            continue
        mesh = design(i)
        size, _ = mk.write_luau(OUT, item["id"], mesh, "build_jewelry.py")
        n, t = len(mesh["positions"]), len(mesh["tris"])
        tris, verts = tris + t, verts + n
        soft = int((mesh["tag"][mesh["tris"][:, 0]] == 1).sum())
        print("JEWEL %2d %-26s tris %4d (design %4d)  metal %4d soft %4d  verts %4d  colours %3d  %3d KB" % (i + 1, item["id"], t, item["triMax"], t - soft, soft, n, len(mesh["colors"]), size // 1024), flush=True)
        over += [item["id"]] * (t > MAX[len(item["occupies"])])
    if not want:
        listing()
    print("JEWEL total tris %d verts %d, over budget: %s" % (tris, verts, over))
    sys.exit(1 if over else 0)


if __name__ == "__main__":
    main()
