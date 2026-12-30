"""Arcade furniture, hardware and games. Drawings in design/art/decor_more/gaming.py.
Run in Blender with -P tools/blender/decor_more/gaming.py to refresh decor_screens.json.
"""
import json
import sys
from math import cos, sin
from pathlib import Path

from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import PI, ROOT, Piece, arc, key, mix, np, paint, rot, swept

DEG = PI / 180
UP = (-PI / 2, 0, 0)
SIDES = (-1, 1)


def block(g, w, h, d, x, y, z, lo, hi, b, r=(0, 0, 0)):
    start = g.mark()
    g.box(w, h, d, x, y, z, lo, b=b, r=r)
    g.shade(start, lo, hi)


def star(r, x=0, y=0):
    return [(x + k * r * sin(-i * PI / 5), y + k * r * cos(i * PI / 5))
            for i, k in enumerate([1, .52] * 5)]


def rect(x, y, w, h, a=0):
    return [(x + u * cos(a) - v * sin(a), y + v * cos(a) + u * sin(a))
            for u, v in ((-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2))]


def oval(x, y, rx, ry=None, a=0, n=20):
    return [(x + u * cos(a) - v * sin(a), y + v * cos(a) + u * sin(a))
            for u, v in arc(0, 0, rx, 0, 2 * PI, n, ry)[:-1]]


def screen(g, w, h, sky, layers, mat="glow"):
    """Cut every colour into the same plane. Later polygons win; no stacked decals or z-fighting."""
    A, center = g.stack[-1]
    if not hasattr(g, "screens"):
        g.screens = []
    g.screens.append((center, w, h, A[:, 2], A[:, 1]))
    points, faces, colors = [], [], []
    for color, poly in [(sky, rect(0, 0, w, h)), *layers]:
        faces.append(list(range(len(points), len(points) + len(poly))))
        points.extend(Vector(p) for p in poly)
        colors.append(color)
    verts, _, tris, _, _, ids = delaunay_2d_cdt(points, [], faces, 1, .0001)
    P = np.array([(v.x, v.y, 0) for v in verts])
    for i, col in enumerate(colors):
        T = [t for t, regions in zip(tris, ids) if 0 in regions and max(regions) == i]
        if not T:
            continue
        if isinstance(col, tuple):
            col = mix(paint(col[0]), paint(col[1]), P[:, 1:2] / h + .5)
        g.add(P, [(0, 0, 1)] * len(P), T, col, mat)


def controls(g, stick=False, cheap=False):
    for i, c in enumerate(("coral", "lemon", "mint", "blue")):
        x, y = .34 + .099 * cos(PI * i / 2), .099 * sin(PI * i / 2)
        g.disc(.058, .067, x, y, .027, c, seg=7 if cheap else 10, b=0 if cheap else .014)
    g.ext([(-.135, -.05), (-.05, -.05), (-.05, -.135), (.05, -.135), (.05, -.05), (.135, -.05),
           (.135, .05), (.05, .05), (.05, .135), (-.05, .135), (-.05, .05), (-.135, .05)],
          .073, -.34, 0, .028, "night", b=0 if cheap else .008)
    if stick:
        g.disc(.093, .132, -.104, -.04, .063, "charcoal", seg=9, b=.023)
        g.disc(.089, .045, -.104, -.04, .141, "slate", seg=9, b=.01)


def pad(g, x, y, z, c, angle, scale=1, wall=False, stick=False, cheap=False):
    # Grip lobes and centre bridge share one outline.
    half = [(0, -.21), (.232, -.21), (.349, -.316), (.481, -.309), (.572, -.215),
            (.596, -.038), (.553, .155), (.439, .234), (0, .245)]
    outline = half + [(-u, v) for u, v in half[-2:0:-1]]
    with g.at(x, y, z, (0, 0, angle * DEG) if wall else (0, angle * DEG, 0), scale):
        with g.at(r=(0, 0, 0) if wall else UP):
            g.ext(outline, .184, col=c, b=.034)
            with g.at(z=.092):
                controls(g, stick, cheap)


def player_one(g):
    block(g, 2.12, .3, 1.06, 0, .15, -.23, "night", "teal", .095)
    block(g, 2.19, .29, 1.07, 0, .416, -.23, "birch", "white", .084)
    for i in range(6):
        g.box(.36, .014, .046, .74, .565, -.59 + i * .096, "night", b=0)
    for x, c in ((.5, "mint"), (.72, "coral")):
        g.ball(.139, .1, .04, x, .408, .302, c, "glow")
    g.box(.19, .07, .34, -.85, .578, -.15, "coral", b=.014)
    g.box(1.18, .06, .33, -.15, .57, -.43, "night", b=.012)
    block(g, 1.02, .45, .209, -.15, .775, -.43, "clay", "coral", .048)
    g.box(.8, .29, .024, -.15, .775, -.32, "night", b=.011)
    g.ext(star(.132), .018, -.15, .78, -.304, "mustard", b=0)
    pad(g, .286, .083, .55, "teal", 8, .9, stick=True)
    g.tube([(-.59, .22, .26), (-.66, .07, .53), (-.96, .042, .56), (-.83, .04, .81),
            (-.46, .052, .69), (-.25, .09, .424), (.31, .092, .412)], .031, "ink", seg=6, sub=4)


def pocket_money(g):
    block(g, 1.29, .284, .96, 0, .142, 0, "night", "iris", .09)
    g.box(.28, .05, .022, 0, .15, .485, "lemon", b=.005)
    with g.at(y=.804, r=(-13 * DEG, 0, 0)):
        block(g, 1.17, 1.373, .44, 0, 0, 0, "cherry", "coral", .105)
        g.box(1.033, .731, .09, 0, .258, .224, "ink", b=.04)
        with g.at(0, .259, .278):
            screen(g, .89, .59, ("neon_pink", "iris"), [
                ("lemon", oval(.18, .129, .112)),
                ("velvet", [(-.445, -.295), (.445, -.295), (.445, -.049), (.21, -.109),
                            (-.194, .037), (-.445, -.139)]),
                ("lime", rect(0, -.256, .89, .078)), ("lemon", rect(-.1, -.139, .128, .155))])
        with g.at(0, -.286, .22, s=.973):
            controls(g)
        for k in SIDES:
            g.box(.106, .047, .059, .076 * k, -.426, .231, "cream", b=.009)


def cartridge_club(g):
    block(g, 3.14, 1.61, .172, 0, 1.6, .086, "denim_lo", "denim", .057)
    for j in range(2):
        y = .9 + j * .732
        g.box(3.2, .139, .776, 0, y, .388, "birch", b=.018)
        for i in range(5):
            x = (i - 2) * .592
            c = ("teal", "rose", "mustard", "iris", "coral")[(i + j * 2) % 5]
            g.box(.523, .619, .269, x, y + .379, .362, c, b=.044)
            g.quad([(u, v, .5) for u, v in rect(x, y + .37, .401, .386)], "cream")
            if (i + j) % 2:
                badge = star(.156)
                for k, p in enumerate(badge):
                    q = badge[k - 1]
                    g.quad([(x, y + .37, .507), (x + q[0], y + .37 + q[1], .507),
                            (x + p[0], y + .37 + p[1], .507)], "cherry")
            else:
                g.quad([(u, v, .507) for u, v in oval(x, y + .37, .123, n=12)], "pool")
    for k in SIDES:
        x = .771 * k
        g.disc(.079, .16, x, .79, .403, "gold", seg=8, b=.02)
        g.tube([(x, .779, .4), (x + k * .13, .68, .415), (x, .55, .426)], .029, "night", seg=5, sub=3)
        pad(g, x, .36, .418, "teal" if k < 0 else "coral", -6 * k, .96, wall=True, stick=k > 0, cheap=True)


def puff(g, x, y, z, w, h, d, col, n=6):
    """Small round details. Two staggered latitude rings and two poles."""
    P = [(0, -1, 0), (0, 1, 0)]
    T = []
    for j in range(2):
        for i in range(n):
            a = (i + j * .5) * 2 * PI / n
            P.append((.895 * cos(a), .447 * (2 * j - 1), .895 * sin(a)))
            u, v = 2 + i + j * n, 2 + (i + 1) % n + j * n
            T.extend([(j, u, v), (u, v, (u + n if not j else v - n))])
    with g.at(x, y, z, s=(w / 2, h / 2, d / 2)):
        g.add(P, P, T, col)


def couch_co_op(g):
    for y in (.29, 1.27):
        block(g, 4.59, .21, 1.49, 0, y, -.35, "walnut", "tan", .025)
    for x in (-2.106, .72, 2.106):
        g.box(.211, 1.302, 1.33, x, .651, -.35, "cocoa", b=0)
    g.box(1.92, .388, 1.113, -.704, .596, -.25, "teal", b=0)
    g.box(1.934, .182, 1.14, -.704, .766, -.25, "cream", b=0)
    for i, c in enumerate(("denim", "rose", "amber", "teal", "wine")):
        g.box(.186, .707, .857, .978 + .201 * i, .749, -.235, c, b=0)

    block(g, 3.384, 2.112, 1.29, -.45, 2.43, -.354, "clay", "coral", .205)
    g.box(2.699, 1.915, .269, -.707, 2.44, .29, "ink", b=.11)
    for y in (2.66, 3.09):
        g.disc(.164, .177, .89, y, .35, "cream", seg=9, b=.032)
    picture = [("ink", rect(0, 0, .03, 1.62))]
    for k in SIDES:
        x = k * .604
        picture += [("lemon", oval(x + k * .22, .44, .162, n=14)),
                    ("screen", [(x - .57, -.81), (x + .57, -.81), (x + k * .19 + .14, .17), (x + k * .19 - .14, .17)]),
                    ("mint" if k > 0 else "mustard", [(x + a, b - .47) for a, b in
                        [(-.3, -.09), (-.22, -.16), (.22, -.16), (.3, -.09), (.3, .09), (.21, .17), (-.21, .17), (-.3, .09)]]),
                    ("ink", rect(x, -.4, .367, .1))]
        for i in range(3):
            picture.append(("paper", rect(x + k * i * .078, -.205 + i * .139, .032, .083, -19 * DEG * k)))
        tip = (-.64 + k * .69, 4.124, -.23)
        g.rod((-.617, 3.438, -.23), tip, .044, "ink", seg=5)
        puff(g, *tip, .135, .135, .135, "gold", 5)
        pad(g, k * 1.21, .082, .722, "coral" if k < 0 else "teal", -12 * k, .89, cheap=True)
        g.tube([(-.704 + k * .445, .6, .28), (-.57 + .43 * k, .19, .482), (-.21 + .427 * k, .071, .536),
                (.053 + .354 * k, .045, .799), (.146 + .587 * k, .047, .943), (.073 + .76 * k, .068, .777),
                (k * .925, .084, .572)], .034, "ink", seg=5, sub=3)
    with g.at(-.707, 2.43, .435):
        screen(g, 2.4, 1.62, ("neon_pink", "screen_hi"), picture)
    g.cyl(.28, .68, 1.76, 1.712, -.26, "cherry", seg=10, b=0, r2=.466)
    for i in range(9):
        puff(g, 1.76 + .307 * cos(i * 2.4), 2.044 + .046 * (i % 3), -.26 + .307 * sin(i * 2.4),
             .309, .31, .321, "cream", 5)
    puff(g, 1.76, 2.133, -.26, .49, .37, .47, "paper")


def rage_quit(g):
    for i in range(5):
        x, z = 1.213 * cos(2 * PI * i / 5), 1.26 * sin(2 * PI * i / 5)
        g.ball(.36, .36, .36, x, .18, z, "charcoal")
        g.rod((x, .3, z), (0, .49, 0), .095, "denim_lo", seg=7, r2=.173)
    g.cyl(.214, .97, 0, .843, 0, "night", seg=10, r2=.144, b=.025)
    g.cushion(2.252, .591, 2.056, 0, 1.567, 0, "night", "denim", n=4, e=5, dent=.052)
    tilt = (-9 * DEG, 0, 0)
    block(g, 1.666, 3.435, .482, 0, 3.078, -.927, "denim_lo", "blue", .175, tilt)
    for k in SIDES:
        g.box(.142, 2.84, .104, k * .661, 3.211, -.657, "mustard", b=0, r=tilt)
        g.cushion(.59, 2.56, .69, k * .85, 3.077, -.603, "denim_lo", "blue",
                  r=(-9 * DEG, -23 * k * DEG, -5 * k * DEG), e=5)
        g.box(.694, .649, .52, k * .962, 3.63, -.452, "amber", b=.134,
              r=(-9 * DEG, -23 * k * DEG, 28 * k * DEG))
        g.cushion(.34, .325, 1.53, k * .898, 1.81, .075, "amber", "mustard", n=3)
        g.box(.142, .964, .241, k * 1.187, 1.823, .178, "night", b=.018)
        g.box(.374, .208, 1.13, k * 1.189, 2.288, .201, "denim_lo", b=.066)
    for y, z, w in ((2.159, -.199, 1.576), (4.141, -.628, 1.2)):
        g.cushion(w, .568, .52, 0, y, z, "mustard", "lemon", r=tilt)


def stick(g, x, y, z, c="coral", r=.14):
    g.cyl(r, r * .59, x, y + r * .28, z, "night", r2=r * .5, seg=8, b=0)
    g.cyl(r * .32, r * 2.64, x, y + r * 1.32, z, "steel", seg=7, b=0)
    g.ball(r * 2, x=x, y=y + r * 2.62, z=z, col=c)


def coin(g, y, z):
    g.box(.725, .921, .127, 0, y, z, "ink", b=.037)
    for k in SIDES:
        g.box(.196, .238, .039, k * .143, y + .202, z + .072, "coral", b=.009)
        g.box(.042, .174, .028, k * .143, y + .202, z + .098, "ink", b=0)
    g.box(.464, .216, .038, 0, y - .212, z + .074, "slate", b=.01)


def button_masher(g):
    profile = [(-1.43, 0), (1, 0), (1, 2.32), (1.44, 2.9), (1.44, 3.215), (.755, 3.27),
               (.4, 5.16), (.882, 5.481), (.73, 6.186), (-1.43, 6.186)]
    for k in SIDES:
        g.ext(profile, .174, k * 1.239, 0, 0, "iris", b=.028, r=(0, -PI / 2, 0))
        for i, c in enumerate(("coral", "lemon", "pool")):
            z = -1.3 + i * .205
            x = 1.332 * k
            g.quad([(x, .39, z - .095), (x, .39, z + .095), (x, 4.13, .024 + .127 * i),
                    (x, 4.13, -.105 + .127 * i)][::-k], c)
        g.ext(star(.521), .018, 1.339 * k, 4.12, .049, "lemon", b=0, r=(0, -PI / 2, 0))
    g.box(2.409, 3.07, 2.289, 0, 1.535, -.157, "night", b=.07)
    g.box(2.401, 3.001, 1.701, 0, 4.569, -.52, "night", b=.06)
    with g.at(0, 4.218, .433, (-10 * DEG, 0, 0)):
        g.box(2.337, 2.017, .304, col="ink", b=.095)
        with g.at(z=.165):
            screen(g, 2.043, 1.615, ("iris", "screen"), [
                ("neon_pink", oval(-.453, .208, .316)), ("mustard", oval(-.446, .201, .5, .064, 26 * DEG)),
                ("mint", star(.168, .553, .338)), ("pool", [(-.107, -.486), (.473, -.486), (.183, -.115)])])
    g.box(2.407, .813, .684, 0, 5.758, .548, "plum_lo", b=.035)
    g.ext(star(.374), .04, 0, 5.751, .907, "lemon", "glow", b=0)
    for k in SIDES:
        for i in (-1, 0, 1):
            g.box(.741, .093, .036, k * .724, 5.751 + .188 * i, .905, "neon_pink" if i else "pool",
                  "glow", b=0, r=(0, 0, k * 11 * DEG * i))
    g.box(2.411, .308, 1.021, 0, 3.064, .904, "pool", b=.039)
    stick(g, -.67, 3.215, 1.021)
    for j in range(6):
        g.cyl(.12, .081, .161 + j % 3 * .319, 3.251, .902 + j // 3 * .286,
              ("coral", "mint", "lemon")[j % 3], seg=9, r2=.109, b=.015)
    coin(g, 1.323, .987)


def cocktail_hour(g):
    g.box(2.644, .288, 2.172, 0, .144, 0, "night", b=.036)
    block(g, 2.319, 1.66, 1.996, 0, 1.01, 0, "denim_lo", "teal", .083)
    g.box(3.59, .347, 2.8, 0, 1.861, 0, "tan", b=.088)
    g.box(3.496, .108, 2.644, 0, 2.037, 0, "night", b=.025)
    bricks = [(("mint", "neon_pink", "lemon")[i % 3], rect(.349 * (i % 4 - 1.5), .172 * (1 - i // 4), .305, .11))
              for i in range(12)]
    for k in SIDES:
        bricks.append(("mint", rect(.779 * k, -.231 * k, .113, .433)))
        stick(g, k * 1.374, 2.091, -.438 * k, r=.122)
        for i, c in enumerate(("lemon", "pool", "coral")):
            g.cyl(.106, .088, k * 1.373, 2.134, k * (.14 + i * .26), c, seg=11, b=.019)
    with g.at(0, 2.102, 0, UP):
        screen(g, 1.961, 2.137, "screen_hi", bricks)
    g.cyl(.142, .378, -1.422, 2.279, -1.011, "coral", r2=.191, b=.013)
    g.cyl(.205, .06, -1.422, 2.498, -1.011, "cream", r2=.178, b=.012)
    g.tube([(-1.42, 2.52, -1), (-1.37, 2.649, -1), (-1.261, 2.667, -1)], .024, "mint", sub=3)
    coin(g, 1, 1.006)


def silver_ball(g):
    for k in SIDES:
        for j in SIDES:
            g.rod((k * 1.32, .053, j * 2.271), (k * 1.147, 2.617, j * 2.01), .088, "steel", seg=9, r2=.128)
    slope = (6 * DEG, 0, 0)
    with g.at(y=2.721, r=slope):
        block(g, 2.82, .936, 5.13, 0, 0, 0, "plum_lo", "iris", .07)
        g.box(2.577, .08, 5.017, 0, .47, 0, "screen", b=.014)
        # Both paddles kick on one transverse axle through their round heels.
        for k in SIDES:
            g.box(.138, .232, 5.078, k * 1.324, .57, 0, "steel", b=.026)
            g.cyl(.152, .139, k * .81, .579, 1.29, "mustard", seg=10, b=.019)
            g.rod((k * .81, .66, 1.29), (k * .14, .66, 1.675), .131, "coral", "metal", seg=10, r2=.075)
            g.ball(.261, .261, .261, k * .81, .66, 1.29, "coral", "metal")
        g.box(.063, .178, 4.381, 1.012, .577, .283, "mustard", b=.013)
        for x, z in ((-.6, -.753), (.414, -.642), (-.139, .086)):
            g.cyl(.28, .27, x, .64, z, "teal", seg=11, r2=.25, b=.031)
            g.cyl(.22, .06, x, .797, z, "lemon", seg=11, b=.015)
        g.tube([(-.98, .49, .857), (-.96, .75, -.802), (-.664, .819, -1.231),
                (.645, .74, -1.276), (.802, .48, .584)], .081, "pool", seg=6, sub=4)
        g.ball(.237, x=.389, y=.628, z=.635, col="white", n=3)
    pivot = rot(*slope) @ [0, .66, 1.29] + [0, 2.721, 0]
    g.motion = dict(kind="swing", axis=(1, 0, 0), pivot=pivot, seconds=1.47, amplitude=.182)
    g.box(2.893, 2.601, .862, 0, 4.673, -2.123, "night", b=.121)
    # The second mesh tag belongs to the paddles. Keep the static print under the lit overlay.
    with g.at(0, 4.699, -1.682):
        screen(g, 2.583, 2.201, ("iris", "screen"), [
            ("coral", oval(-.132, .075, .763, n=28)), ("lemon", oval(-.132, .03, 1.23, .121, 23 * DEG, 24)),
            ("pool", star(.21, -.913, .661)), ("pool", star(.21, .913, -.619))], mat="matte")


def rim(g, x, y, z, radius, width, col, n=14, mat="glow"):
    """Flat annulus on the XY face."""
    pts = [(r * cos(a), r * sin(a), 0) for a in np.arange(n) * 2 * PI / n for r in (radius - width, radius)]
    T = [(i, (i + 1) % (2 * n), (i + 2) % (2 * n)) for i in range(2 * n)]
    with g.at(x, y, z):
        g.add(pts, [(0, 0, 1)] * (2 * n), T, col, mat)


def battle_station(g):
    start = g.mark()
    g.ext([(-2.9, 1.3), (-2.9, -.94), (-2.633, -1.3), (-1.811, -1.3), (-1.393, -.993),
           (1.292, -.993), (1.76, -1.3), (2.67, -1.3), (2.9, -.95), (2.9, 1.3)],
          .248, 0, 2.426, 0, "night", b=.021, r=UP)
    g.shade(start, "night", "denim_lo")
    for k in SIDES:
        x = k * 2.402
        g.box(.459, .17, 2.139, x, .085, 0, "slate", b=.02)
        g.box(.317, 2.296, .492, x, 1.216, -.179, "night", b=.025, r=(-12 * DEG, 0, 0))
        g.rod((x, .424, -.21), (-x, 2.197, -.549), .077, "teal", seg=6)
    g.box(.253, 1, .233, -.39, 3.021, -.888, "ink", b=.021)
    for i in (-1, 0, 1):
        with g.at(-.388 + 1.147 * i, 4.071, -.773 + abs(i) * .12, (0, -12 * DEG * i, 0)):
            g.box(1.174, 1.638, .173, col="ink", b=.031)
            with g.at(z=.096):
                sun = [] if i else [("lemon", oval(.023, .157, .469))]
                screen(g, 1.125, 1.482, ("neon_pink", "screen_hi"), sun)

    g.box(1.149, 2.144, 1.881, 2.161, 3.621, -.122, "charcoal", b=.068)
    for y in (3.163, 4.098):
        rim(g, 2.16, y, .828, .461, .164, "pool", n=18)
        with g.at(1.579, y, -.313, (0, -PI / 2, 0)):
            rim(g, 0, 0, 0, .449, .132, "neon_pink", n=18)
    g.box(3.111, .05, .939, -.104, 2.576, .458, "ink", b=0)
    for j in range(4):
        for i, c in enumerate(("iris", "neon_pink", "mint", "pool", "denim")):
            g.box(.373, .091, .123, -1.322 + i * .398, 2.642, .202 + j * .15, c, b=0)
    g.ball(.374, .232, .558, 1.011, 2.69, .45, "paper")
    g.rod((-2.18, 2.544, .282), (-2.18, 3.902, .356), .047, "steel")
    g.tube([(-2.58, 3.208, .39), (-2.611, 3.694, .39), (-2.182, 3.916, .39),
            (-1.751, 3.694, .39), (-1.77, 3.208, .39)], .068, "pool", sub=3)
    for x in (-2.58, -1.77):
        g.ball(.312, .537, .366, x, 3.188, .393, "iris")
    g.cyl(.156, .343, -2.59, 2.722, -.673, "cream", seg=9, r2=.224, b=.016)
    for i in range(6):
        g.leaf((-2.59, 2.882, -.673), (cos(i), 1.8, sin(i)), .555, .215, .14,
               "pine_lo", "lime", shape="lance", thin=True)
    g.cyl(.144, .516, -1.648, 2.808, .994, "coral", seg=11, b=.025)


def claw_and_order(g):
    block(g, 3.425, 2.488, 2.831, 0, 1.244, -.146, "wine", "blossom_lo", .104)
    g.box(3.551, .223, 2.944, 0, 2.493, -.137, "cream", b=0)
    block(g, 3.416, 3.72, .189, 0, 4.421, -1.446, "plum_lo", "lilac", 0)
    for k in SIDES:
        for z in (-1.427, 1.203):
            g.box(.162, 3.744, .161, k * 1.621, 4.408, z, "coral", b=0)
    g.box(3.599, .711, 3.023, 0, 6.393, -.074, "blossom_lo", b=.109)
    scallop = [(-.245, .291), (-.245, -.088), (-.17, -.247), (0, -.309),
               (.17, -.247), (.245, -.088), (.245, .291)]
    for i in range(7):
        x = (i - 3) * .501
        g.ext(scallop, .232, x, 6.16, 1.417, "pink" if i % 2 else "cream", b=0)
        if i != 3:
            puff(g, x, 6.521, 1.477, .191, .191, .191, "lemon", 5)
    g.ext(star(.643), .268, 0, 6.557, 1.493, "lemon", b=0)
    g.box(2.66, .112, .212, 0, 5.997, .361, "charcoal", b=0)
    # The carriage and cable move with all three fingers. Keep the full sweep inside the posts.
    g.box(.424, .205, .334, 0, 5.938, .361, "brass", "metal", b=0)
    g.rod((0, 5.96, .361), (0, 5.316, .361), .061, "ink", "metal", seg=5)
    g.cyl(.239, .321, 0, 5.272, .361, "gold", "metal", seg=8, r2=.186, b=0)
    for i in range(3):
        dx, dz = cos(i * 2.094 + .448), sin(i * 2.094 + .448)
        g.tube([(0, 5.209, .361), (.512 * dx, 4.854, .361 + .512 * dz),
                (.297 * dx, 4.451, .361 + .297 * dz)], .094, "steel", "metal", seg=5, sub=2, r2=.043)
    g.motion = dict(kind="slide", axis=(1, 0, 0), pivot=(0, 5.938, .361), seconds=4.7, amplitude=.956)

    for x, y, z, c in ((-1, 3.1, -.688, "lilac"), (.033, 3.09, -.634, "teal"),
                       (.973, 3.19, -.733, "pink"), (-.922, 3.054, .753, "mustard")):
        g.ball(1.072, 1, 1.039, x, y, z, c)
        for k in SIDES:
            puff(g, x + k * .351, y + .354, z, .427, .427, .427, c, 5)
            g.quad([(u, v, z + .466) for u, v in oval(x + k * .164, y, .049, n=7)], "night")
    g.ball(1.312, .879, .988, .28, 3.026, .761, "pool")
    g.ball(.851, .393, .136, .294, 2.894, 1.172, "cream")
    g.ball(.54, .262, .326, .988, 3.233, .757, "pool", r=(0, 0, 42 * DEG))
    puff(g, .071, 3.113, 1.213, .101, .101, .101, "night", 5)
    g.ext(star(.572), .26, 1.067, 3.633, .857, "lemon", b=0)
    g.cyl(.277, .463, -.413, 3.485, -.251, "cream", seg=8, r2=.216, b=0)
    g.ball(1.11, .693, .974, -.413, 3.847, -.251, "coral")
    for x in (-.39, 1.04):
        g.box(1.36, .109, .055, x, .345, 1.28, "cream", b=0)
    g.box(1.677, 1.122, .173, -.539, 1.078, 1.309, "gold", b=.069)
    g.box(1.415, .883, .131, -.539, 1.078, 1.399, "plum_lo", b=.058)
    g.box(3.402, .284, .784, 0, 2.198, 1.28, "teal", b=0)
    stick(g, -.817, 2.337, 1.473, "lemon", .156)
    g.cyl(.207, .119, .921, 2.395, 1.451, "coral", seg=9, b=.024)


def dance_off(g):
    block(g, 3.972, .404, 4.995, 0, .202, 0, "plum_lo", "iris", .041)
    g.box(3.171, 5.732, 1.064, 0, 3.064, -1.903, "night", b=.146)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            x, z = i * 1.126, .619 + j * 1.139
            g.box(1.093, .083, 1.104, x, .434, z, "screen_hi" if i * j else "plum_lo", b=0)
            with g.at(x, .485, z, UP):
                if abs(i) + abs(j) == 1:
                    c = "pool" if i else "neon_pink"
                    a = -i * PI / 2 if i else (j + 1) * PI / 2
                    with g.at(r=(0, 0, a)):
                        g.quad([(-.441, .021, 0), (.441, .021, 0), (0, .471, 0)], c, "glow")
                        g.quad([(u, v, 0) for u, v in rect(0, -.18, .336, .402)], c, "glow")
                elif i == j == 0:
                    g.ext(star(.46), .023, col="lemon", mat="glow", b=0)
    g.tube([(-1.364, .373, 2.32), (-1.364, 2.51, 2.32), (-1.27, 2.71, 2.32), (-1.077, 2.831, 2.32),
            (1.077, 2.831, 2.32), (1.27, 2.71, 2.32), (1.364, 2.51, 2.32), (1.364, .373, 2.32)],
           .109, "coral", seg=8)
    for k in SIDES:
        g.box(1.005, 5.211, 1.348, k * 1.791, 2.606, -1.813, "iris", b=.046)
        for i in range(4):
            x, y = k * 1.803, 1.032 + i * 1.092
            g.lathe([(.444, 0), (.41, .095), (0, .106)], x, y, -1.143, "night", seg=12, r=(PI / 2, 0, 0), b=0)
            rim(g, x, y, -1.026, .471, .118, "pool" if i % 2 else "neon_pink", n=14)
            puff(g, x, y, -1.041, .36, .331, .213, "lilac", 5)
    with g.at(0, 3.959, -1.355):
        bars = [(("pool", "neon_pink", "lemon")[i % 3], rect(.23 * (i - 4), -.846, .124, .468 + i % 4 * .266))
                for i in range(9)]
        screen(g, 2.434, 3.184, ("iris", "screen"), bars + [("lemon", star(.782, 0, .46))])
    for i in range(4):
        g.box(.271, .271, .064, (i - 1.5) * .484, 1.494, -1.365, "pool", b=0, r=(0, 0, PI / 4))
    for i in range(-3, 4):
        g.box(.25, 1.781, .344, i * .349, 5.899 - .063 * i**2, -1.569,
              "mustard" if i % 2 else "neon_pink", b=0, r=(0, 0, -i * 23 * DEG))
    g.ext(star(.955), .47, 0, 6.045, -1.274, "lemon", b=0)
    g.ext(star(.59), .229, 0, 6.045, -.978, "coral", b=0)


def write_screens():
    """Use the same post-cull bounds and axis change as kit.export. All displays stand on the floor or a counter."""
    out = {}
    for item in json.loads((ROOT / "design/art/decor_more.json").read_text(encoding="utf8"))["items"]:
        if item["category"] != "gaming":
            continue
        name = key(item["name"])
        g = Piece(name)
        globals()[name](g)
        out[name] = []
        if not hasattr(g, "screens"):
            continue
        assert item["placement"] in ("floor", "counter")
        mesh = g.finish(ao=g.ao, floor=True)
        p = swept(mesh["P"], mesh["M"] != 0, g.motion)
        origin = (p.min(0) + p.max(0)) * .5
        origin[1] = p[:, 1].min()

        def roblox(v):
            return (np.round(v * [-1, 1, -1], 7) + 0.).tolist()

        for center, w, h, normal, up in g.screens:
            out[name].append(dict(center=roblox(center - origin), width=w, height=h, normal=roblox(normal), up=roblox(up)))
    (ROOT / "design/art/decor_screens.json").write_text(json.dumps(out, indent=2) + "\n", encoding="utf8")


if __name__ == "__main__":
    write_screens()
