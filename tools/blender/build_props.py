"""Furniture, signs, lamps, plants and buyable decor of the salon, dump to grand spa.

    blender --background --factory-startup --python tools/blender/build_props.py [-- --render] [--only=Stool,Sofa]

Writes src/shared/meshes/PropData<Set>.luau (one MeshData mesh per set, many pieces in each) and PropData.luau (the
catalogue: which triangles are which piece, where it stands, which Parts it replaces; the contract is in its header).
--render also writes design/maps/props.png. --only builds and renders those pieces into tools/blender/_out, writes no data.

Pieces are modelled in the frame of the Parts they replace (src/server/World.luau, ShopTiers.luau, Decor.luau): wall
pieces face -Z with the wall behind them at +Z, floor pieces stand on y = 0. Bench top (y = 0) and riser top (0.7)
carry the tools, so they are exact. The customer's chair is not here: it belongs to the body model.
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
from propkit import Geo, MATS, PI, WHITE, BLACK, rgb, mix, lighter, darker, arc, unit, rot

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = next((a[7:].split(",") for a in ARGV if a.startswith("--only=")), None)
MESHES = os.path.join(mk.ROOT, "src", "shared", "meshes")
OUT = os.path.join(mk.ROOT, "tools", "blender", "_out")

TIERS = ["dump", "clean", "stylish", "luxury"]              # Config.SHOP_TIERS ids
CHAIRS = [0, -20, 20]                                       # Config.CHAIRS x, in chair order
PIECES = {}                                                 # name -> dict, in build order

GOLD, MARBLE, EMERALD, VELVET = rgb(212, 170, 80), rgb(236, 231, 223), rgb(28, 84, 64), rgb(170, 20, 35)
CHROME, STEEL, RUST = rgb(210, 215, 220), rgb(150, 152, 155), rgb(140, 92, 62)
RED, MINT, OAK, CARDBOARD = rgb(205, 45, 55), rgb(110, 190, 175), rgb(214, 175, 130), rgb(178, 138, 90)
BRASS, WALNUT, SLAT = rgb(196, 152, 86), rgb(78, 52, 36), rgb(120, 80, 52)
ROSE, SAGE, CREAM, TERRA = rgb(214, 150, 150), rgb(126, 148, 120), rgb(240, 230, 210), rgb(196, 110, 84)
TAPE, STUFF, INK = rgb(178, 178, 172), rgb(245, 240, 225), rgb(36, 33, 38)
MIRROR, SHINE = rgb(118, 142, 158), rgb(196, 214, 224)
WARM, SOIL, WATER = rgb(255, 222, 180), rgb(70, 50, 35), rgb(120, 190, 225)
LEAF, LEAF2 = rgb(70, 150, 75), rgb(150, 200, 100)

STYLE = {                                                   # colours of ShopTiers' style tables
    "dump": dict(metal=rgb(128, 100, 82), frame=rgb(130, 120, 95), shade=None,
                 bulb=rgb(255, 228, 170), left=rgb(170, 160, 125), right=rgb(158, 148, 116), back=rgb(176, 165, 130),
                 top=rgb(205, 195, 160), kick=rgb(80, 70, 60), knob=rgb(150, 140, 120), riser=rgb(190, 180, 150),
                 cooler=rgb(200, 195, 175), register=rgb(110, 110, 105), screen=rgb(90, 160, 90), sign=rgb(240, 235, 210)),
    "clean": dict(metal=CHROME, frame=WHITE, bulb=rgb(255, 245, 230),
                  left=MINT, right=rgb(245, 245, 240), back=rgb(220, 85, 85), top=rgb(215, 175, 130), kick=rgb(200, 200, 200),
                  knob=CHROME, riser=rgb(235, 235, 230), cooler=rgb(240, 240, 240), register=rgb(230, 230, 235),
                  screen=rgb(120, 220, 170), sign=WHITE),
    "stylish": dict(metal=BRASS, frame=BRASS, bulb=rgb(255, 214, 170), left=SAGE, right=ROSE,
                    back=rgb(96, 62, 42), top=rgb(232, 225, 212), kick=rgb(40, 36, 34), knob=BRASS, riser=rgb(230, 222, 210),
                    cooler=rgb(235, 228, 215), register=rgb(45, 42, 40), screen=rgb(255, 170, 130), sign=rgb(40, 36, 34)),
    "luxury": dict(metal=GOLD, frame=GOLD, bulb=rgb(255, 220, 170), left=EMERALD, right=EMERALD,
                   back=EMERALD, top=rgb(238, 234, 226), kick=GOLD, knob=GOLD, riser=rgb(238, 234, 226), cooler=rgb(240, 236, 228),
                   register=GOLD, screen=rgb(255, 230, 170), sign=EMERALD),
}


# ------------------------------------------------------------------------------------ placement (mirrors Kit.luau)
def mirror(x, y, out=0.0):
    return [x, y, 10 - out]


def front(x, y, out=0.0):
    return [x, y, -20 + out, 180]


def side(i, d, z, y, out=0.0):
    """Kit.sideCF: the surface chair i (0-based) sees toward +X (d = 1) or -X."""
    face = {(0, 1): 9.5, (0, -1): -9.5, (1, 1): -10.5, (1, -1): -34, (2, 1): 34, (2, -1): 10.5}[i, d]
    return [face - d * out, y, z, 90 * d]


def bench(i, view):
    yaw = {"left": -90, "right": 90, "back": 0}[view]          # stylist faces +Z (180) and turns
    a = math.radians(yaw)
    return [CHAIRS[i] - 3.6 * math.sin(a), 3.8, -3.2 - 3.6 * math.cos(a), yaw]


def on(base, x, y, z, yaw=0):
    a = math.radians(base[3] if len(base) > 3 else 0)
    return [base[0] + x * math.cos(a) + z * math.sin(a), base[1] + y, base[2] - x * math.sin(a) + z * math.cos(a),
            (base[3] if len(base) > 3 else 0) + yaw]


def piece(name, tiers, into, at, hides="", text="", floor=False, wall=None, decor=None, new=False, ao=0.5):
    """Register a piece. name = <Id>_<variant>. tiers: ids it is shown at. into: child of workspace.Salon that holds the
    Parts it replaces (Chair / Station = that model of bay k for the k-th placement)."""
    def deco(f):
        g = Geo()
        PIECES[name] = dict(build=lambda: (f(g), g.finish(floor, wall, ao))[1], tiers=[TIERS.index(t) + 1 for t in tiers],
                            into=into, at=at, hides=hides.split(), text=text.split(), decor=decor, new=new)
        return f
    return deco


# --------------------------------------------------------------------------------------------- shared details
def tape(g, x, y, z, w, h=0.28, r=(0, 0, 0), d=0.03):
    g.box(w, h, d, x, y, z, TAPE, b=0, r=r)


def bottle(g, x, y, z, kind, col, s=1.0, cap=INK, metal=False):
    """Four product silhouettes: bottle, pump, jar, round perfume."""
    cm = "metal" if metal else "matte"
    with g.at(x, y, z, s=s):
        if kind == "jar":
            g.cyl(.24, .34, 0, .17, 0, col, seg=8)
            g.cyl(.26, .15, 0, .41, 0, cap, cm, 8)
        elif kind == "round":
            g.ball(.56, .56, .34, 0, .28, 0, col)
            g.cyl(.09, .12, 0, .6, 0, cap, cm, 6)
            g.ball(.2, .2, .2, 0, .74, 0, cap, cm, 1)
        else:
            tall = kind == "bottle"
            g.lathe([(0, 0), (.21, 0), (.21, .5), (.09, .68), (.09, .76)] if tall else [(0, 0), (.24, 0), (.24, .52), (.12, .6)], col=col, seg=8)
            g.box(.24, .22, .02, 0, .27, -.2 if tall else -.23, lighter(col, .65), b=0)
            if tall:
                g.cyl(.12, .2, 0, .84, 0, cap, cm, 6)
            else:
                g.cyl(.07, .22, 0, .7, 0, cap, cm, 6)
                g.box(.12, .1, .34, 0, .84, -.08, cap, cm, .03)


def rolled_towel(g, x, y, z, w, col):
    g.cyl(.24, w, x, y, z, col, seg=8, r=(0, 0, PI / 2), b=.05)
    g.cyl(.12, w + .02, x, y, z, darker(col, .14), seg=6, r=(0, 0, PI / 2), b=.01)


def bush(g, y, s, rng, col=LEAF, n=11):
    """Rounded clump of chunky leaves on a dark core."""
    g.ball(1.3 * s, 1.1 * s, 1.3 * s, 0, y + .5 * s, 0, darker(col, .25))
    for k in range(n):
        a = k * 2.4
        up = .25 + 1.1 * (k / n)
        g.leaf((math.cos(a) * .25 * s, y + (.15 + .6 * k / n) * s, math.sin(a) * .25 * s), (math.cos(a), up, math.sin(a)),
               1.15 * s, .75 * s, .35, mix(col, LEAF2, rng.uniform(0, .45)), k=3)


def pot(g, r, h, col, rim=None, mat="matte", rimmat=None, seg=12):
    g.lathe([(0, 0), (r * .72, 0), (r, h * .8), (r * 1.14, h * .8), (r * 1.14, h), (r * .92, h), (r * .92, h * .9), (0, h * .9)], col=col, mat=mat, seg=seg)
    if rim is not None:
        g.ring(r * 1.13, .06, y=h * .97, col=rim, mat=rimmat or mat, seg=seg, side=5, r=(PI / 2, 0, 0))
    g.cyl(r * .9, .06, y=h * .91, col=SOIL, seg=seg, b=.01)


def crack(g, x, y, z, a, n, step, rng, col=darker(rgb(120, 100, 80), .4), w=.05):
    """Zigzag crack in the XY plane."""
    for _ in range(n):
        x2, y2 = x + math.cos(a) * step, y + math.sin(a) * step
        g.box(step * 1.08, w, .02, (x + x2) / 2, (y + y2) / 2, z, col, b=0, r=(0, 0, a))
        x, y, a = x2, y2, a + rng.uniform(-.9, .9)


def flute(g, x0, x1, y, h, z, n, col, r=.16):
    for k in range(n):
        g.cyl(r, h, x0 + (x1 - x0) * k / (n - 1), y, z, col, seg=8, b=.04)


def moulding(g, w, h, x, y, z, col=GOLD, bar=.09):
    g.frame(w - bar * 2, h - bar * 2, bar, .06, x, y, z, col, "metal", .02)


def candle(g, x, y, z, s=1.0, metal=GOLD):
    g.lathe([(0, 0), (.08 * s, 0), (.24 * s, .1 * s), (.24 * s, .16 * s), (0, .16 * s)], x, y, z, metal, "metal", 8, b=.02)
    g.cyl(.11 * s, .5 * s, x, y + .4 * s, z, rgb(252, 248, 238), seg=6)
    g.ball(.16 * s, .34 * s, .16 * s, x, y + .82 * s, z, rgb(255, 215, 150), "glow", 1)


def crystal(g, x, y, z, s=1.0):
    g.lathe([(0, -.3 * s), (.11 * s, 0), (0, .16 * s)], x, y, z, rgb(214, 234, 250), "mirror", 6)


# --------------------------------------------------------------------------------------------- per bay
def stool(g, v, S):
    """Stylist's stool, seat top 2.1."""
    if v == "dump":
        wood = rgb(166, 128, 84)
        for k in range(3):
            a = k * 2 * PI / 3 + .4
            g.rod((math.cos(a) * .75, 0, math.sin(a) * .75), (math.cos(a) * .4, 1.75, math.sin(a) * .4), .13, darker(wood, .06 * k), seg=6)
        g.ring(.56, .06, y=.75, col=darker(wood, .2), seg=9, side=5, r=(PI / 2, 0, 0))
        g.cyl(.8, .26, y=1.8, col=wood, seg=12, r=(.04, 0, .03))
        g.pil(1.3, .28, 1.2, .03, 2.0, 0, rgb(96, 108, 120), r=(.03, .4, .04))
        tape(g, 0, 2.15, 0, 1.2, .26, (PI / 2, 0, .6))
        return
    m = S["metal"]
    if v == "clean":
        g.lathe([(0, 0), (.85, 0), (.85, .1), (.3, .26), (.16, .4), (.16, 1.6), (0, 1.6)], col=m, mat="metal", seg=14)
        g.ring(.5, .06, y=.85, col=m, mat="metal", seg=14, side=5, r=(PI / 2, 0, 0))
        g.cyl(.76, .16, y=1.66, col=m, mat="metal", seg=14)
        g.pil(1.6, .46, 1.6, 0, 1.88, 0, RED, n=4, e=2.6)
    elif v == "stylish":
        g.cyl(.72, .14, y=.07, col=m, mat="metal", seg=14)
        g.lathe([(0, .12), (.74, .12), (.86, .5), (.86, 1.5), (.7, 1.75), (0, 1.75)], col=ROSE, seg=14)
        g.pil(1.7, .5, 1.7, 0, 1.86, 0, lighter(ROSE, .1), n=4, e=2.8)
        g.ring(.87, .06, y=1.5, col=m, mat="metal", seg=14, side=5, r=(PI / 2, 0, 0))
    else:
        for k in range(4):
            a = k * PI / 2 + PI / 4
            c, s = math.cos(a), math.sin(a)
            g.tube([(c * .6, 1.45, s * .6), (c * .85, 1.0, s * .85), (c * .55, .5, s * .55), (c * .8, .1, s * .8)], .11, GOLD, "metal", sub=4, r2=.08)
            g.ball(.26, .22, .26, c * .8, .11, s * .8, GOLD, "metal", 1)
        g.cyl(.82, .22, y=1.5, col=GOLD, mat="metal", seg=14)
        g.pil(1.76, .62, 1.76, 0, 1.8, 0, EMERALD, n=4, e=2.8)
        for k in range(5):
            a = k * 2 * PI / 5
            g.ball(.14, .1, .14, math.cos(a) * .42, 2.05, math.sin(a) * .42, GOLD, "metal", 1)


def sink(g, v, S):
    """Wash basin; rim at y = 3.2, wall at z = +0.95, front -Z."""
    wall = .95
    bowl = [(0, 2.35), (.7, 2.35), (1.0, 2.75), (1.08, 3.15), (1.0, 3.2), (.9, 3.1), (.78, 2.75), (0, 2.6)]
    if v == "dump":
        tub = rgb(196, 190, 168)
        for x, z in ((-.8, -.6), (.8, -.6), (-.8, .6), (.8, .6)):
            g.box(.2, 2.3, .2, x, 1.15, z, RUST, r=(0, 0, x * .03))
        for s in (-1, 1):
            g.box(2.3, .85, .16, 0, 2.75, s * .77, tub)
            g.box(.16, .85, 1.6, s * 1.07, 2.75, 0, tub)
        g.box(2.2, .14, 1.6, 0, 2.4, 0, darker(tub, .2))
        g.box(2.0, .03, 1.4, 0, 2.86, 0, rgb(128, 146, 120), "glass", 0)
        g.box(2.4, 1.1, .1, 0, 3.75, wall - .05, rgb(168, 172, 160), b=.02)       # chipped splashback
        crack(g, -.6, 4.2, wall - .11, -1.1, 4, .28, np.random.default_rng(3))
        pipe = [(.1, 3.5, wall - .1), (.1, 3.75, .55), (.1, 3.7, .2), (.1, 3.4, .12)]
        g.tube(pipe, .1, RUST, "metal", sub=3)
        g.ring(.13, .05, .1, 3.62, .38, TAPE, "matte", 8, 5, (0, 0, 0))
        g.ball(.13, .2, .13, .1, 3.2, .12, WATER, "glass", 1)
        g.cyl(.17, .1, .55, 3.6, .8, rgb(196, 70, 60), seg=6, r=(PI / 2, 0, 0))
        g.tube([(.3, 2.3, 0), (.3, 1.6, 0), (.1, 1.4, .3), (.1, 1.1, wall - .05)], .13, darker(RUST, .15), sub=2)
        g.lathe([(0, 0), (.42, 0), (.55, .75), (.48, .75), (.4, .15), (0, .15)], -.15, 0, -.1, rgb(92, 128, 160), seg=10, b=.03)
        tape(g, .3, 1.75, -.14, .34, .3)
        return
    if v == "clean":
        g.lathe([(0, 0), (.62, 0), (.62, .14), (.4, .4), (.34, 1.4), (.5, 2.1), (.75, 2.4)], z=.2, col=WHITE, seg=14)
        g.lathe(bowl, col=WHITE, seg=16)
        g.box(2.0, .3, .8, 0, 3.05, .55, WHITE, b=.1)
        g.cyl(.8, .03, y=2.9, col=WATER, mat="glass", seg=14, b=0)
        g.box(2.4, 1.5, .1, 0, 4.0, wall - .05, WHITE, b=.03)
        for k in range(6):                                   # mint tile band
            g.box(.36, .34, .06, -1.0 + k * .4, 4.45, wall - .12, MINT if k % 2 else lighter(MINT, .5), b=.02)
        tapc, body = CHROME, 3.2
    elif v == "stylish":
        g.box(2.4, 2.5, 1.7, 0, 1.45, .08, WALNUT, b=.06)
        g.box(2.1, .2, 1.4, 0, .1, .1, INK, b=.02)
        flute(g, -1.05, 1.05, 1.5, 2.3, -.78, 8, SLAT, .15)
        g.box(2.6, .2, 1.85, 0, 2.75, .03, rgb(232, 225, 212))
        g.lathe([(0, 2.82), (.55, 2.82), (.95, 3.1), (1.0, 3.3), (.9, 3.32), (.8, 3.1), (0, 2.95)], z=-.05, col=rgb(220, 206, 184), seg=16)
        g.cyl(.84, .03, y=3.12, z=-.05, col=WATER, mat="glass", seg=14, b=0)
        bottle(g, 1.05, 2.85, .5, "pump", rgb(190, 115, 45), .8, INK)
        tapc, body = BRASS, 2.85
    else:
        g.lathe([(0, 0), (.8, 0), (.8, .18), (.6, .3), (.42, .5), (.42, 1.7), (.6, 2.0), (.8, 2.35)], z=.1, col=MARBLE, seg=14)
        for y, r in ((.24, .78), (.52, .47), (1.72, .47)):
            g.ring(r, .07, y=y, z=.1, col=GOLD, mat="metal", seg=14, side=5, r=(PI / 2, 0, 0))
        g.lathe(bowl, col=MARBLE, seg=16)
        for k in range(9):                                   # shell fluting under the rim
            a = PI + k * PI / 8
            g.tube([(math.cos(a) * .62, 2.32, math.sin(a) * .62), (math.cos(a) * 1.02, 2.72, math.sin(a) * 1.02), (math.cos(a) * 1.1, 3.1, math.sin(a) * 1.1)], .1, lighter(MARBLE, .4), sub=1, seg=5)
        g.ring(1.06, .08, y=3.2, col=GOLD, mat="metal", seg=16, side=5, r=(PI / 2, 0, 0))
        g.cyl(.82, .03, y=2.95, col=WATER, mat="glass", seg=14, b=0)
        g.box(2.0, .26, .7, 0, 3.05, .6, MARBLE, b=.08)
        g.ext(arc(0, 0, 1.25, 0, PI, 12), .14, 0, 3.2, wall - .07, MARBLE, b=.03)
        g.ring(1.22, .08, 0, 3.2, wall - .14, GOLD, "metal", 12, 5, a0=0, a1=PI)
        tapc, body = GOLD, 3.18
    z = .6
    g.cyl(.17, .14, 0, body + .05, z, tapc, "metal", 10)
    g.tube([(0, body, z), (0, body + .7, z), (0, body + .95, z - .25), (0, body + .85, z - .65), (0, body + .6, z - .72)], .09, tapc, "metal", sub=3)
    for s in (-1, 1):
        g.cyl(.08, .24, s * .5, body + .1, z, tapc, "metal", 8)
        g.box(.36, .1, .1, s * .5, body + .26, z, tapc, "metal", .03, (0, .5 * s, 0))


def work_light(g, v, S):
    """Lamp over the customer. Pivot at y = 11, ceiling at +4."""
    if v == "dump":
        g.tube([(0, .5, 0), (.06, 1.6, .03), (-.05, 2.8, 0), (0, 4, 0)], .05, INK, sub=2, seg=5)
        g.box(.22, .3, .22, .03, 1.9, .02, TAPE, b=.04)
        g.lathe([(0, .08), (.24, .1), (.24, .4), (.14, .56), (0, .58)], col=rgb(60, 55, 50), seg=8, b=.03)
        g.lathe([(0, -.52), (.17, -.47), (.29, -.27), (.26, -.05), (.16, .12)], col=S["bulb"], mat="glow", seg=10)
        return
    g.rod((0, .5, 0), (0, 4, 0), .05, INK if v != "luxury" else GOLD, "matte" if v != "luxury" else "metal", 5)
    if v == "clean":
        g.lathe([(1.26, -.2), (1.3, -.12), (1.12, .3), (.7, .68), (.25, .84), (.2, 1.02), (0, 1.02)], col=WHITE, seg=16)
        g.lathe([(1.26, -.2), (1.02, .24), (.6, .58), (0, .7)][::-1], col=lighter(MINT, .55), seg=16)
        g.ring(1.27, .06, y=-.17, col=MINT, seg=16, side=5, r=(PI / 2, 0, 0))
        g.cyl(.24, .2, y=1.05, col=CHROME, mat="metal", seg=8)
    elif v == "stylish":
        g.lathe([(1.36, -.38), (1.34, -.28), (.42, .74), (.3, .9), (0, .9)], col=rgb(35, 33, 32), seg=16)
        g.lathe([(1.36, -.38), (.4, .66), (0, .7)][::-1], col=BRASS, mat="metal", seg=16)
        g.ring(1.36, .06, y=-.36, col=BRASS, mat="metal", seg=16, side=5, r=(PI / 2, 0, 0))
        g.cyl(.2, .22, y=.95, col=BRASS, mat="metal", seg=8)
    else:
        g.ring(1.15, .12, y=.3, col=GOLD, mat="metal", seg=16, side=6, r=(PI / 2, 0, 0))
        g.ball(.44, .5, .44, 0, 1.35, 0, GOLD, "metal")
        g.cyl(.6, .1, y=3.93, col=GOLD, mat="metal", seg=12)
        for k in range(8):
            a = k * PI / 4
            c, s = math.cos(a), math.sin(a)
            if k % 2 == 0:
                g.tube([(c * 1.12, .35, s * 1.12), (c * .5, .75, s * .5), (0, 1.3, 0)], .05, GOLD, "metal", sub=2, seg=5)
            crystal(g, c * 1.15, -.05 - (k % 2) * .2, s * 1.15, 1.1)
            g.ball(.16, .16, .16, c * 1.15, .3, s * 1.15, lighter(GOLD), "metal", 1)
    g.ball(.7, .7, .7, 0, -.3 if v != "stylish" else -.15, 0, S["bulb"], "glow", 3)


def shine(g, s, x=0, y=0, z=-.075):
    """Two diagonal highlight streaks, the cartoon cue for mirror."""
    for dx, dy, l, w in ((-.9, .7, 2.4, .3), (-.15, .3, 1.3, .15)):
        g.box(w * s, l * s, .02, x - dx * s, y + dy * s, z, SHINE, "mirror", 0, (0, 0, .65))


def mirror_piece(g, v, S):
    """Wall mirror over the chair; glass front at z = -0.05, wall at +0.25."""
    c = S["frame"]
    if v in ("dump", "clean"):
        w, h = 5.4, 6
        g.box(w + .3, h + .3, .2, 0, 0, .14, rgb(105, 85, 65) if v == "dump" else WHITE, b=.03)
        if v == "clean":
            g.box(w, h, .1, col=MIRROR, mat="mirror", b=0)
            g.frame(w - .1, h - .1, .38, .34, 0, 0, .06, c, b=.12)
            g.frame(w - .3, h - .3, .1, .1, 0, 0, -.08, RED, b=.03)
            shine(g, 1)
            return
        # cracked glass with a missing corner; the outline is cut, the backing board shows
        g.ext([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2 + 1.3, h / 2), (-w / 2 + .9, h / 2 - .7), (-w / 2 + .3, h / 2 - .8), (-w / 2, h / 2 - 1.4)],
              .08, 0, 0, 0, rgb(160, 172, 160), "mirror", .01)
        rng = np.random.default_rng(3)
        for k in range(7):
            crack(g, -1.0, 1.0, -.05, k * 2 * PI / 7 + rng.uniform(-.2, .2), 3, rng.uniform(.3, .5), rng, rgb(66, 66, 60))
        g.ball(.24, .24, .04, -1.0, 1.0, -.05, rgb(66, 66, 60), n=1)
        plank = [rgb(142, 126, 96), rgb(126, 112, 84), rgb(150, 134, 102)]
        g.box(w + .9, .42, .3, .05, h / 2 + .12, .08, plank[0], b=.06, r=(0, 0, .015))
        g.box(w + .7, .42, .3, -.05, -h / 2 - .12, .08, plank[1], b=.06, r=(0, 0, -.02))
        g.box(.42, h + .3, .27, w / 2 + .1, 0, .08, plank[2], b=.06, r=(0, 0, .012))
        g.box(.42, h + .1, .27, -w / 2 - .1, 0, .08, plank[1], b=.06)
        for a in (.7, -.7):
            tape(g, 2.0, -2.2, -.06, 2.4, .36, (0, 0, a))
        for x, y in ((2.8, 3.1), (-2.8, 3.1), (2.8, -3.1), (-2.8, -3.1)):
            g.cyl(.08, .04, x, y, -.08, STEEL, "metal", 6, (PI / 2, 0, 0), .01)
        return
    if v == "stylish":
        w, y0, y1 = 4.6, -3.25, 1.25
        shape = lambda k: [(-w / 2 - k, y0 - k), (w / 2 + k, y0 - k)] + arc(0, y1, w / 2 + k, 0, PI, 14)
        g.ext(shape(.1), .2, 0, 0, .14, darker(c, .2), "metal", .02)
        g.ext(shape(0), .1, 0, 0, 0, MIRROR, "mirror", .01)
        g.tube([(x, y, .02) for x, y in shape(.1)] + [(-w / 2 - .1, y0 - .1, .02)], .19, c, "metal", 6)
        g.box(w + 1.4, .2, .85, 0, y0 - .45, -.18, WALNUT, b=.06)
        for s in (-1, 1):
            g.box(.16, .34, .5, s * 2.2, y0 - .68, -.02, c, "metal", .04)
        bottle(g, 2.35, y0 - .35, -.25, "pump", SAGE, .75, c, True)
        bottle(g, 1.9, y0 - .35, -.2, "jar", CREAM, .7, c, True)
        bottle(g, -2.3, y0 - .35, -.22, "bottle", rgb(190, 115, 45), .75, INK)
        shine(g, .85, 0, -.4)
        return
    w, y0, y1 = 5.0, -1.45, 2.05
    shape = lambda k: arc(0, y1, w / 2 + k, 0, PI, 12) + arc(0, y0, w / 2 + k, PI, 2 * PI, 12)
    g.ext(shape(.12), .2, 0, 0, .14, darker(c, .2), "metal", .02)
    g.ext(shape(0), .1, 0, 0, 0, MIRROR, "mirror", .01)
    g.tube([(x, y, .02) for x, y in shape(.12)], .2, c, "metal", 6, closed=True)
    g.tube([(x, y, -.07) for x, y in shape(-.12)], .05, lighter(c, .3), "metal", 5, closed=True)
    g.ext([(0, -.2)] + arc(0, 0, 1.25, .12 * PI, .88 * PI, 8), .2, 0, 4.72, .1, c, "metal", .05)
    for k in range(-3, 4):
        a = k * .37
        g.tube([(math.sin(a) * .3, 4.9, -.03), (math.sin(a) * 1.15, 4.72 + math.cos(a) * 1.15, -.03)], .07, lighter(c, .2), "metal", 5)
        g.ball(.28, .28, .28, math.sin(a) * 1.28, 4.72 + math.cos(a) * 1.28, 0, c, "metal", 1)
    g.ball(.55, .55, .5, 0, 6.35, 0, EMERALD, n=3)
    g.ring(.3, .07, 0, 6.35, 0, c, "metal", 12, 5)
    for s in (-1, 1):                                        # acanthus scrolls at the shoulders and foot
        g.tube([(s * 1.2, 4.7, 0), (s * 1.9, 4.75, 0), (s * 2.35, 4.35, 0), (s * 2.1, 4.0, 0), (s * 1.85, 4.2, 0)], .12, c, "metal", 5, sub=2, r2=.07)
        g.tube([(s * .3, -4.2, 0), (s * .9, -4.35, 0), (s * 1.35, -4.05, 0), (s * 1.1, -3.8, 0)], .11, c, "metal", 5, sub=2, r2=.06)
    g.ball(.5, .55, .4, 0, -4.4, .02, c, "metal", 2)
    shine(g, .85, 0, .6)


# ------------------------------------------------------------------------------------ tool benches, per bay and view
def bench_piece(g, v, S, view):
    """Pivot: centre of the top surface (y = 0), floor at -3.8, stylist at +Z. Tools stand on it, so the top stays flat."""
    body, top, H = S[view], S["top"], 3.8
    met = "matte" if v == "dump" else "metal"
    # carcass and top
    if v == "dump":
        for k in range(4):
            g.box(1.82, 3.3, 2.06, -2.7 + k * 1.8, -2.05, -.15, [body, darker(body, .1), lighter(body, .08), darker(body, .05)][k], b=.04)
        g.box(7.6, .33, 2.36, 0, -.18, -.1, top, b=.07)
        for x, z, a in ((-3.3, 1.07, .3), (.7, 1.09, 0), (3.0, 1.08, -.2)):       # chipped edge
            g.box(.4, .2, .06, x, -.1, z, darker(top, .3), b=0, r=(0, 0, a))
        g.box(.9, .22, .9, -3.1, -3.7, .3, rgb(160, 84, 64), b=.04, r=(0, .3, 0))
        g.box(.9, .22, .9, 3.1, -3.69, .2, CARDBOARD, b=.03, r=(0, -.2, 0))
        g.box(6.6, .3, 1.9, 0, -3.6, -.2, S["kick"], b=.03)
    else:
        g.box(7.2, 3.1, 2.1, 0, -1.87, -.15, body, b=.08)
        g.box(6.9, .45, 1.9, 0, -3.57, -.2, S["kick"], met if v == "luxury" else "matte", b=.03)
        g.box(7.6, .35, 2.4, 0, -.175, -.1, top, b=.1)
        if v == "luxury":
            g.box(7.36, .1, 2.24, 0, -.42, -.12, GOLD, "metal", .03)
            for x in (-3.3, 3.3):
                g.ball(.5, .5, .5, x, -3.55, .75, GOLD, "metal", 2)
        if v == "stylish":
            g.box(7.3, .08, 2.2, 0, -.39, -.13, BRASS, "metal", .02)
    # drawers, clear of the corners where benches meet; front plane z = 0.92
    face = lighter(body, .25) if v != "luxury" else lighter(body, .08)
    for k in (-1, 1):
        x, y = k * 1.3, -1.3
        if v == "dump" and view == "right" and k == 1:       # hangs open
            with g.at(x, y, 1.38, (0, 0, .06)):
                g.box(2.3, 1.5, .14, 0, 0, 0, face, b=.04)
                g.box(2.05, .1, 1.0, 0, -.5, -.5, darker(body, .3), b=0)
                for s in (-1, 1):
                    g.box(.1, 1.1, 1.0, s * 1.0, 0, -.5, darker(body, .25), b=0)
                g.box(1.5, .5, .5, -.1, -.1, -.45, rgb(200, 120, 130), b=.12, r=(.2, .3, .3))   # a rag
                g.ball(.3, .3, .2, 0, .3, .1, S["knob"])
            continue
        g.box(2.3, 1.6, .12, x, y, .9, face, b=.05, r=(0, 0, .03 if v == "dump" and k == 1 else 0))
        if v == "luxury":
            moulding(g, 2.0, 1.3, x, y, .97, GOLD, .07)
        if v == "clean":
            g.box(1.9, .06, .04, x, y - .1, .965, darker(face, .12), b=0)
        if v == "stylish":
            g.tube([(x - .55, y + .3, .95), (x - .5, y + .3, 1.1), (x + .5, y + .3, 1.1), (x + .55, y + .3, .95)], .06, BRASS, "metal", 5)
        elif not (v == "dump" and view == "left" and k == -1):   # the dump lost a knob
            g.ball(.32, .32, .26, x, y + .3, 1.04, S["knob"], met, 2)
        else:
            g.ball(.12, .12, .04, x, y + .3, .97, INK, n=1)
        low = darker(body, .06) if v != "luxury" else body
        g.box(2.3, 1.0, .1, x, -2.72, .9, low, b=.04)         # cupboard door below
        if v == "luxury":
            moulding(g, 2.0, .75, x, -2.72, .96, GOLD, .06)
    if v == "dump":
        tape(g, -2.75, -2.0, .905, .9, .28, (0, 0, .9))
        crack(g, 2.9, -2.4, .9, 1.2, 4, .3, np.random.default_rng(5 + len(view)))
    if view == "right":                                      # second row of tools
        g.box(7.2, .7, .8, 0, .35, -.65, S["riser"], b=.08)
        if v == "luxury":
            g.box(7.0, .08, .04, 0, .12, -.24, GOLD, "metal", 0)
    if view == "back":
        cooler(g, v, S)
        register(g, v, S)
        # glass and frame sit just behind the old Mirror and Poster fronts (z = -0.95): the poster's text stays
        c = S["frame"]
        g.frame(2.0, 2.4, .26, .2, .2, 1.6, -1.05, c, met if v != "clean" else "matte", .07)
        g.box(2.1, 2.5, .06, .2, 1.6, -1.0, MIRROR if v != "dump" else rgb(160, 172, 160), "mirror", 0)
        with g.at(.2, 1.6, -1.0, (0, PI, 0)):
            shine(g, .4, z=-.05)
        g.box(2.36, .62, .12, .2, 3.3, -1.03, S["sign"], b=.05, r=(0, 0, .03 if v == "dump" else 0))
        g.box(.9, .2, .5, .2, .1, -1.02, c, met if v != "clean" else "matte", .05)


def cooler(g, v, S):
    c = S["cooler"]
    with g.at(-2.75, 0, -.3):
        g.box(1.34, 1.2, 1.24, 0, .6, 0, c, b=.14)
        g.box(.95, .5, .06, 0, .38, .62, darker(c, .35), b=.02)
        g.box(1.0, .12, .3, 0, .1, .7, STEEL if v != "luxury" else GOLD, "metal", .03)
        for x, k in ((-.25, rgb(240, 70, 70)), (.25, rgb(70, 140, 240))):
            g.box(.2, .16, .26, x, .8, .68, k, b=.04)
        if v == "luxury":
            g.ring(.5, .07, y=1.2, col=GOLD, mat="metal", seg=12, side=5, r=(PI / 2, 0, 0))
        if v == "dump":
            tape(g, .35, 1.0, .63, .7, .2, (0, 0, .5))
        water = rgb(120, 190, 255) if v != "dump" else rgb(140, 176, 150)
        g.cyl(.3, .22, y=1.26, col=water, mat="glass", seg=10)
        g.lathe([(.28, 1.3), (.55, 1.5), (.55, 1.8), (.5, 1.86), (.55, 1.92), (.55, 2.5), (.42, 2.68), (0, 2.7)], col=water, mat="glass", seg=12, r=(0, 0, .05 if v == "dump" else 0))


def register(g, v, S):
    c, m = S["register"], "metal" if v in ("stylish", "luxury") else "matte"
    with g.at(2.5, 0, -.2):
        g.box(1.8, .42, 1.4, 0, .21, 0, c, m, .06)
        g.box(1.3, .08, .05, 0, .2, .71, darker(c, .35), b=0)
        g.box(1.7, .5, .95, 0, .56, -.18, c, m, .1, (.0, 0, 0), top=(1, .72))
        keys = [WHITE, rgb(255, 214, 90), rgb(240, 110, 90)]
        for r_ in range(2):
            for k in range(4):
                if not (v == "dump" and r_ == 0 and k == 2):
                    g.box(.24, .12, .2, -.48 + k * .32, .5 + r_ * .13, .5 - r_ * .24, keys[(k + r_) % 3], b=.03)
        with g.at(0, 1.18, -.3, (-.26, 0, 0)):
            g.box(1.36, .86, .22, 0, 0, -.06, darker(c, .2) if v != "clean" else CHROME, m, .08)
            g.box(1.14, .64, .04, 0, 0, .06, S["screen"], "glow", .01)
        if v == "luxury":
            g.ball(.3, .3, .3, 0, 1.72, -.42, GOLD, "metal", 2)
        if v == "dump":
            tape(g, .55, 1.5, -.2, .6, .2, (-.26, 0, .7))


for v in TIERS:
    S = STYLE[v]
    piece("Mirror_" + v, [v], "Chair", [mirror(x, 7, .25) for x in CHAIRS], "Mirror MirrorFrame MirrorShine MirrorShelf Crack MissingShard Tape Crest Bead CrestOrb Finial",
          wall=.24)(lambda g, v=v, S=S: mirror_piece(g, v, S))
    piece("WorkLight_" + v, [v], "Chair", [[x, 11, -1.6] for x in CHAIRS], "LampCord Socket Bulb LampShade LampRim LampRing Chain Crystal",
          ao=.35)(lambda g, v=v, S=S: work_light(g, v, S))
    for view in ("left", "right", "back"):
        piece("Bench%s_%s" % (view.title(), v), [v], "Station", [bench(i, view) for i in range(3)],
              "BenchTop Bench Kick Drawer DrawerBox Knob Riser" + (" CoolerBase CoolerJug CoolerTapHot CoolerTapCold Register RegisterScreen MirrorFrame Mirror MirrorShine Poster" if view == "back" else ""),
              "Poster" if view == "back" else "", floor=True)(lambda g, v=v, S=S, view=view: bench_piece(g, v, S, view))
    piece("Stool_" + v, [v], "Dressing", [[x - 8.4, 0, 6.6] for x in CHAIRS], floor=True, new=True)(lambda g, v=v, S=S: stool(g, v, S))
    piece("WashSink_" + v, [v], "Dressing", [[x + 7.9, 0, 9.05] for x in CHAIRS], floor=True, wall=.95, new=True)(lambda g, v=v, S=S: sink(g, v, S))


# ----------------------------------------------------------------------------------- shelves with bottles, per tier
@piece("BottleShelf_dump", ["dump"], "Dressing", [mirror(x + 6.3, 9.2, .45) for x in CHAIRS], wall=.44, new=True)
def _(g):
    wood = rgb(150, 122, 84)
    g.box(3.0, .16, .85, 0, 0, 0, wood, b=.04, r=(0, 0, .06))
    for x in (-1.0, 1.0):
        g.box(.14, .55, .14, x, -.32, .36, STEEL, "metal", .03)
        g.box(.14, .14, .7, x, -.12, .08, STEEL, "metal", .03, (-.3, 0, 0))
    bottle(g, -1.05, .02, 0, "bottle", rgb(128, 150, 92), .95, rgb(90, 80, 70))
    bottle(g, -.45, .05, .05, "jar", rgb(190, 170, 130), .9, rgb(120, 60, 50))
    with g.at(.2, .27, 0, (0, .3, -PI / 2 + .06)):            # one gave up
        bottle(g, 0, 0, 0, "bottle", rgb(196, 110, 90), .9, rgb(90, 80, 70))
    g.pil(.5, .06, .34, 1.1, .13, -.05, rgb(140, 160, 90))    # spill
    bottle(g, 1.25, .15, .1, "pump", rgb(214, 206, 180), .85, rgb(90, 80, 70))


@piece("BottleShelf_clean", ["clean"], "Dressing", [mirror(x - 5.8, 6.5, .4) for x in CHAIRS], "Shelf Bottle Cap Towel Pot PotRim Soil Leaves", wall=.39)
def _(g):
    rng = np.random.default_rng(4)
    for y in (0, 1.9):
        g.box(2.9, .18, .8, 0, y, 0, WHITE, b=.06)
        for x in (-1.1, 1.1):
            g.box(.12, .3, .5, x, y - .22, .12, CHROME, "metal", .04)
    for k, (kind, c) in enumerate((("bottle", MINT), ("pump", RED), ("jar", rgb(250, 210, 90)), ("bottle", rgb(120, 180, 235)))):
        bottle(g, -1.02 + k * .68, 1.99, 0, kind, c, 1.0, WHITE if k % 2 else CHROME)
    for x, y, c in ((.95, .33, WHITE), (.42, .33, MINT), (.68, .78, WHITE)):
        with g.at(x, y, 0, (0, PI / 2, 0)):
            rolled_towel(g, 0, 0, 0, .7, c)
    with g.at(-.85, .09, 0, s=.34):
        pot(g, .75, 1.4, WHITE, seg=8)
        bush(g, 1.4, 1, rng, rgb(80, 170, 90), 8)


@piece("BottleShelf_stylish", ["stylish"], "Dressing", [front(15, 6.6, .15)], "ProductWall Shelf ShelfGlow Bottle Cap", wall=.14)
def _(g):
    rng = np.random.default_rng(55)
    g.box(7.0, 5.6, .24, 0, 0, .02, WALNUT, b=.04)
    g.frame(7.0, 5.6, .16, .5, 0, 0, -.1, darker(WALNUT, .2), b=.04)
    pal = [ROSE, SAGE, CREAM, rgb(190, 115, 45), INK, TERRA]
    for n, y in enumerate((-1.6, .2, 2.0)):
        g.box(6.7, .15, .9, 0, y, -.5, INK, b=.04)
        g.box(6.4, .06, .08, 0, y - .1, -.9, rgb(255, 215, 170), "glow", 0)
        for k in range(7):
            kind = ("bottle", "pump", "jar", "round")[(k + n * 2) % 4]
            bottle(g, 2.7 - k * .9, y + .08, -.5, kind, pal[(k * 2 + n) % 6], rng.uniform(.95, 1.2), BRASS if n == 1 else INK, n == 1)


@piece("BottleShelf_luxury", ["luxury"], "Dressing", [mirror(x - 7.0, 6.6, .4) for x in CHAIRS], wall=.39, new=True)
def _(g):
    for y in (0, 1.9):
        g.box(3.0, .16, .8, 0, y, 0, MARBLE, b=.05)
        g.box(3.06, .07, .84, 0, y - .1, 0, GOLD, "metal", .02)
        for s in (-1, 1):
            g.tube([(s * 1.15, y - .9, .33), (s * 1.15, y - .75, .05), (s * 1.15, y - .4, -.15), (s * 1.15, y - .14, -.25)], .07, GOLD, "metal", 5, sub=2)
    for k, (kind, c) in enumerate((("round", rgb(240, 190, 200)), ("bottle", EMERALD), ("round", rgb(250, 220, 150)), ("jar", rgb(252, 248, 238)))):
        bottle(g, -1.05 + k * .7, 1.98, 0, kind, c, 1.1, GOLD, True)
    for x, y in ((.95, .32), (.42, .32), (.68, .77)):
        with g.at(x, y, 0, (0, PI / 2, 0)):
            rolled_towel(g, 0, 0, 0, .7, rgb(250, 246, 238) if x != .42 else EMERALD)
    with g.at(-.8, .08, 0, s=.95):                            # orchid
        g.lathe([(0, 0), (.24, 0), (.32, .3), (.26, .46), (0, .42)], col=MARBLE, seg=10)
        g.tube([(0, .4, 0), (.05, .9, 0), (-.15, 1.25, -.05), (-.42, 1.35, -.1)], .035, rgb(80, 120, 60), sub=2, seg=5)
        for x, y in ((-.1, 1.2), (-.3, 1.36), (-.48, 1.3)):
            g.ball(.26, .24, .1, x, y, -.12, rgb(252, 240, 250))
            g.ball(.09, .09, .08, x, y, -.18, rgb(230, 90, 160), n=1)
        g.leaf((0, .42, 0), (1, .6, -.2), .5, .22, .6, rgb(60, 130, 70), k=3)
        g.leaf((0, .42, 0), (-1, .5, .1), .45, .22, .6, rgb(60, 130, 70), k=3)


# --------------------------------------------------------------------------------------------- plants
@piece("Plant_dump", ["dump"], "Dressing", [[-31.5, 0, 6.5, 0, 0, 0, 1.1], [33.7, 5.1, 3.8, 0, 0, 0, .45]],
       "Pot PotRim Soil Stem DeadLeaf", floor=True)
def _(g):
    pot(g, .74, 1.6, rgb(160, 95, 65), seg=10)
    crack(g, .2, 1.1, -.7, -1.3, 3, .25, np.random.default_rng(2))
    g.box(.9, .24, .04, .05, .95, -.69, TAPE, b=0, r=(-.18, 0, .3))
    br = rgb(120, 92, 56)
    g.tube([(0, 1.4, 0), (.1, 2.2, 0), (.35, 2.9, .1), (.75, 3.0, .15)], .09, br, sub=2, r2=.04, seg=5)
    g.tube([(.12, 2.3, 0), (-.35, 2.8, -.1), (-.7, 2.75, -.2)], .06, br, sub=2, r2=.03, seg=5)
    for p, d, c in (((.75, 3.0, .15), (.6, -.6, .2), rgb(156, 124, 62)), ((.4, 2.95, .1), (.2, -.4, -.8), rgb(140, 110, 55)), ((-.7, 2.75, -.2), (-.5, -.8, 0), rgb(160, 136, 60)),
                    ((.9, .1, .4), (.8, .02, .5), rgb(140, 110, 55)), ((-.5, .1, -.9), (-.6, .02, -.4), rgb(156, 124, 62))):
        g.leaf(p, d, .75, .42, .5 if p[1] > 1 else 0, c, k=3)


@piece("Plant_clean", ["clean"], "Dressing", [[s * 33.65, 5.12, z - s * 1.8, 0, 0, 0, .4] for s in (-1, 1) for z in (-12, 2)] + [[-9.65 + 5, 2.06, -18, 0, 0, 0, .3]],
       "Pot PotRim Soil Leaves", floor=True)
def _(g):
    pot(g, .75, 1.55, WHITE, MINT, seg=10)
    with g.at(0, 1.5, 0, s=(1, 1.55, 1)):
        bush(g, 0, 1.05, np.random.default_rng(8), rgb(80, 170, 90))


@piece("Plant_stylish", ["stylish"], "Dressing", [[x - 6.5, 0, 8.4] for x in CHAIRS] + [[-4.6, 0, -18.8], [4.6, 0, -18.8]], "Pot PotRim Soil Leaf", floor=True)
def _(g):
    pot(g, .74, 1.6, TERRA, lighter(TERRA, .2), seg=14)
    rng = np.random.default_rng(12)
    for k in range(9):                                       # snake plant: tall blades with a pale edge
        a = k * 2.4
        r = .12 + .38 * (k / 9)
        g.leaf((math.cos(a) * r, 1.4, math.sin(a) * r), (math.cos(a) * .22, 1, math.sin(a) * .22), rng.uniform(1.9, 2.9), .46, 0,
               mix(rgb(56, 108, 62), rgb(96, 150, 84), rng.uniform()), k=3, up=(math.sin(a), .1, -math.cos(a)), col2=rgb(196, 204, 110))


@piece("Plant_luxury", ["luxury"], "Dressing", [[-4.8, 0, -18.5, 0, 0, 0, 1.4], [5, 0, -18.5, 0, 0, 0, 1.4]], "Pot PotRim Soil Trunk Frond", floor=True)
def _(g):
    pot(g, .74, 1.55, MARBLE, GOLD, rimmat="metal", seg=14)
    g.ring(.62, .05, y=.12, col=GOLD, mat="metal", seg=14, side=5, r=(PI / 2, 0, 0))
    for k in range(6):
        g.lathe([(.2, 0), (.3 - k * .018, .62), (.18, .74)], 0, 1.35 + k * .72, 0, [rgb(150, 112, 74), rgb(126, 92, 60)][k % 2], seg=8)
    for k in range(9):
        a = k * 2 * PI / 9 + .3
        up = .75 if k % 3 == 0 else .4
        g.leaf((0, 5.75, 0), (math.cos(a), up, math.sin(a)), 2.9, .95, .8 if k % 3 else .55, [rgb(60, 140, 70), rgb(86, 166, 82), rgb(48, 116, 60)][k % 3], notch=.25, k=6, curl=-.35)


@piece("HangingPlant_stylish", ["stylish"], "Dressing", [[x - 6, 9.8, -13] for x in CHAIRS], "Macrame HangingPot Leaf")
def _(g):
    rope = rgb(225, 210, 180)
    for k in range(3):
        a = k * 2 * PI / 3
        g.tube([(math.cos(a) * .3, -.62, math.sin(a) * .3), (math.cos(a) * .66, 0, math.sin(a) * .66), (math.cos(a) * .6, .6, math.sin(a) * .6), (0, 3.2, 0)], .045, rope, seg=5)
    g.rod((0, 3.2, 0), (0, 5.2, 0), .05, rope, seg=5)
    g.ball(.24, .24, .24, 0, 3.2, 0, rope, n=1)
    g.rod((0, -.7, 0), (0, -1.5, 0), .06, rope, seg=5, r2=.16)
    g.lathe([(0, -.5), (.4, -.48), (.62, 0), (.62, .42), (.52, .42), (.5, .3), (0, .3)], col=CREAM, seg=12)
    rng = np.random.default_rng(6)
    for k in range(5):                                       # trailing vines
        a = k * 2 * PI / 5 + .5
        c, s = math.cos(a), math.sin(a)
        n = 4 + k % 3
        path = [(c * .4, .4, s * .4), (c * .75, .45, s * .75)] + [(c * (.82 + .04 * m), .1 - m * .55, s * (.82 + .04 * m)) for m in range(n)]
        g.tube(path, .03, rgb(80, 130, 66), seg=4)
        for m, p in enumerate(path[1:]):
            for q in (-1, 1):
                g.leaf(p, (c * .5 - s * q, -.3, s * .5 + c * q), .42, .34, .3, mix(rgb(80, 150, 80), LEAF2, rng.uniform(0, .5)), k=2, up=(c, .6, s))


@piece("TrailingPlant_stylish", ["stylish"], "Dressing", [[s * 33.65, 5.05, z + s * 1.6, 90 * s] for s in (-1, 1) for z in (-12, 2)], "Pot Leaf")
def _(g):
    with g.at(0, 0, 0, s=.55):
        pot(g, .7, 1.1, TERRA, lighter(TERRA, .2), seg=10)
        bush(g, 1.0, .7, np.random.default_rng(3), n=6)
    rng = np.random.default_rng(9)
    for k in range(3):
        x = (k - 1) * .28
        path = [(x * .6, .55, 0), (x, .6, -.4), (x * 1.3, .1, -.62)] + [(x * 1.4 + .05 * m, -.3 - m * .45, -.62) for m in range(2 + k)]
        g.tube(path, .025, rgb(80, 130, 66), seg=4)
        for p in path[2:]:
            for q in (-1, 1):
                g.leaf(p, (q, -.4, -.3), .36, .3, .3, mix(rgb(80, 150, 80), LEAF2, rng.uniform(0, .5)), k=2, up=(0, .5, -1))


# --------------------------------------------------------------------------------------------- lamps
def tube_light(g, w, d, dead):
    """Fluorescent fitting facing -Y / -Z; tube in the glow group unless dead."""
    house = rgb(205, 198, 170)
    g.box(w, .34, d, 0, .1, .05, house, b=.07)
    for s in (-1, 1):
        g.box(.24, .34, .34, s * (w / 2 - .1), -.1, -.12, darker(house, .15), b=.05)
    g.cyl(.12, w - .4, 0, -.14, -.15, rgb(120, 120, 108) if dead else rgb(225, 255, 210), "matte" if dead else "glow", 8, (0, 0, PI / 2), .03)


piece("TubeLight_dump", ["dump"], "Dressing", [mirror(x, 10.9, .3) for x in CHAIRS[:2]], "TubeHousing Tube", wall=.29, ao=.3)(lambda g: tube_light(g, 5, .45, False))
piece("TubeLightDead_dump", ["dump"], "Dressing", [mirror(20, 10.9, .3)], "TubeHousing Tube", wall=.29)(lambda g: (tube_light(g, 5, .45, True), tape(g, 1.2, .1, -.19, .8, .3, (0, 0, .4))))


@piece("CeilingTubes_dump", ["dump"], "Dressing", [[0, 14.75, -12], [-20, 14.75, -12], [20, 14.2, -12, 0, 0, 6.9]], "TubeHousing Tube Chain", ao=.3)
def _(g):
    house = rgb(205, 198, 170)
    g.box(5, .28, 1.3, 0, 0, 0, house, b=.07)
    g.box(4.7, .06, .12, 0, -.16, 0, darker(house, .25), b=0)
    for z in (-.3, .3):
        g.cyl(.12, 4.6, 0, -.22, z, rgb(225, 255, 210), "glow", 8, (0, 0, PI / 2), .03)
        for s in (-1, 1):
            g.box(.2, .3, .3, s * 2.35, -.2, z, darker(house, .15), b=.04)
    g.ball(.1, .05, .1, 1.4, -.2, 0, INK, n=1)               # a fly that did not make it


@piece("PartyLights_dump", ["dump"], "Dressing", [mirror(x, 8.3, .9) for x in CHAIRS], "PartyBulb PartyWire", ao=.2)
def _(g):
    cols = [rgb(255, 110, 100), rgb(255, 214, 90), rgb(110, 210, 190), rgb(255, 150, 210)]
    at = lambda u: (7 - 14 * u, -1.1 * (1 - (2 * u - 1) ** 2), 0)
    g.tube([at(k / 10) for k in range(11)], .035, rgb(70, 55, 50), seg=4)
    for k in range(11):
        x, y, z = at(k / 10)
        g.cyl(.08, .14, x, y - .07, z, rgb(70, 55, 50), seg=6, b=.02)
        g.lathe([(0, -.5), (.14, -.42), (.19, -.27), (.09, -.12)], x, y, z, cols[k % 4], "glow", 6)


@piece("Sconce_stylish", ["stylish"], "Dressing", [mirror(x + s * 3.8, 8.2) for x in CHAIRS for s in (-1, 1)], "SconcePlate SconceArm Globe", ao=.3)
def _(g):
    g.disc(.32, .1, 0, 0, -.05, BRASS, "metal", 12)
    g.tube([(0, 0, -.05), (0, -.12, -.4), (0, .02, -.64), (0, .22, -.65)], .06, BRASS, "metal", sub=3)
    g.lathe([(0, .14), (.12, .14), (.26, .26), (.24, .32)], z=-.65, col=BRASS, mat="metal", seg=10)
    g.ball(.8, .8, .8, 0, .55, -.65, rgb(255, 222, 185), "glow", 3)


@piece("Sconce_luxury", ["luxury"], "Dressing", [mirror(x + s * 4.1, 8.2, .45) for x in CHAIRS for s in (-1, 1)], "SconceArm SconceCup Candle Flame Crystal", ao=.35)
def _(g):
    g.ext([(0, -1.0), (.3, -.35), (.34, .25), (0, .8), (-.34, .25), (-.3, -.35)], .12, 0, 0, -.04, GOLD, "metal", .04)
    g.ball(.2, .2, .14, 0, .1, -.12, EMERALD, n=2)
    for s in (-1, 0, 1):
        x, z, y = s * .5, -.75 + abs(s) * .25, .28 + (.15 if s == 0 else 0)
        g.tube([(0, -.2, -.08), (x * .6, -.42, z * .6), (x, -.2, z), (x, y, z)], .055, GOLD, "metal", 5, sub=3)
        candle(g, x, y, z, .9)
        crystal(g, x, y - .28, z - .02, .8)


@piece("Pendant_stylish", ["stylish"], "Dressing", [[x, 11.4, -12] for x in CHAIRS], "PendantCord PendantCap PendantGlobe", ao=.3)
def _(g):
    g.rod((0, .8, 0), (0, 3.6, 0), .045, INK, seg=5)
    g.lathe([(0, 1.0), (.16, .98), (.34, .62), (.3, .55)][::-1], col=BRASS, mat="metal", seg=12)
    g.ball(1.4, 1.4, 1.4, 0, 0, 0, rgb(255, 225, 190), "glow", 3)
    g.ring(.72, .05, col=BRASS, mat="metal", seg=18, side=5, r=(PI / 2, 0, 0))


@piece("Chandelier_luxury", ["luxury"], "Dressing", [[x, 12.3, -11.5, 0, 0, 0, 1.25 if x == 0 else 1] for x in CHAIRS],
       "Chain Medallion Stem StemBall Arm Cup Candle Flame Crystal", ao=.35)
def _(g):
    g.rod((0, 1.2, 0), (0, 2.75, 0), .07, GOLD, "metal", 5)
    for y in (1.6, 2.05, 2.5):
        g.ring(.14, .045, y=y, col=lighter(GOLD), mat="metal", seg=8, side=4)
    g.lathe([(0, -1.35), (.12, -1.25), (.3, -.95), (.16, -.7), (.14, -.3), (.36, 0), (.36, .15), (.16, .35), (.14, .8), (.34, 1.0), (.1, 1.3), (0, 1.32)], col=GOLD, mat="metal", seg=12)
    for t, (r, y, n) in enumerate(((1.6, -.5, 8), (1.0, .5, 6))):
        for k in range(n):
            a = k * 2 * PI / n + (t + 1) * .3
            c, s = math.cos(a), math.sin(a)
            P = lambda q, h: (c * q, h, s * q)
            g.tube([P(.1, y - .1), P(r * .45, y - .32), P(r * .85, y - .22), P(r, y + .3)], .055, GOLD, "metal", 5, sub=2)
            candle(g, c * r, y + .28, s * r)
            if t == 0:
                crystal(g, c * r, y + .08, s * r, .9)
                crystal(g, c * r * .72, y - .55, s * r * .72, 1.1)
    crystal(g, 0, -1.55, 0, 2.2)


@piece("ArcLamp_stylish", ["stylish"], "Dressing", [[-5, 0, -17.6]], "LampBase LampArc LampShade LampBulb", floor=True)
def _(g):
    g.cyl(.58, .3, y=.15, col=rgb(240, 238, 232), seg=14, b=.08)
    pts = []
    for n in range(8):
        t = n / 7
        pts.append((-3.6 * (1 - math.cos(t * PI / 2)), .3 + 6.6 * math.sin(t * PI / 2 + .25 * min(1, n)) / math.sin(PI / 2 + .25) * (0 if n == 0 else 1), 2.4 * t))
    g.tube(pts, .08, BRASS, "metal", 6, sub=2)
    x, y, z = pts[-1]
    g.lathe([(.76, -.62), (.8, -.55), (.62, -.08), (.3, .16), (0, .2)], x, y, z, rgb(245, 240, 230), seg=14)
    g.lathe([(0, .1), (.55, -.1), (.76, -.62)], x, y, z, rgb(255, 236, 210), seg=14)
    g.cyl(.12, .18, x, y + .22, z, BRASS, "metal", 8)
    g.ball(.6, .6, .6, x, y - .5, z, rgb(255, 225, 190), "glow", 2)


# --------------------------------------------------------------------------------------------- signs
@piece("Sign_dump", ["dump"], "Dressing", [front(0, 12.5, .25)], "HandSign String Nail", wall=.24)
def _(g):
    c = rgb(222, 205, 160)
    for k, (dy, w) in enumerate(((.7, 10.0), (0, 9.7), (-.7, 10.1))):
        g.box(w, .66, .2, (k - 1) * .1, dy, .02, [c, darker(c, .1), lighter(c, .12)][k], b=.05, r=(0, 0, (k - 1) * .008 + .02))
    for x in (-4.0, 4.0):
        g.box(.4, 2.1, .1, x, 0, .14, darker(c, .3), b=.03)
        g.rod((x, 1.0, -.02), (x * .6, 1.75, .1), .035, rgb(90, 80, 60), seg=4)
        g.ball(.18, .18, .12, x * .6, 1.75, .08, STEEL, "metal", 1)
    wob = [(.02, .05), (-.04, -.06), (.05, .02), (0, .1), (.04, -.04), (-.03, .06), (.03, 0)]
    g.text("FLOPPY SALON", 1.2, .1, rgb(185, 40, 40), z=-.09, r=(0, PI, .02), wob=wob, flat=.5, gap=.24, fit=9.0)
    for x, l in ((-2.6, .5), (1.1, .7), (3.2, .35)):           # paint runs
        g.box(.09, l, .03, x, -.55 - l / 2, -.1, rgb(185, 40, 40), b=0)


@piece("Sign_clean", ["clean"], "Dressing", [front(0, 12.5, .2)], "Sign SignFrame Gooseneck LampHead", wall=.19)
def _(g):
    g.box(10.3, 2.6, .24, 0, 0, .05, WHITE, b=.1)
    g.box(9.9, 2.2, .2, 0, 0, -.06, MINT, b=.06)
    g.text("FLOPPY SALON", 1.3, .13, WHITE, z=-.22, r=(0, PI, 0), gap=.24, fit=8.4)
    for s in (-1, 1):
        with g.at(s * 4.55, 0, -.2):                         # scissor-red dots at the ends
            g.ball(.3, .3, .16, 0, 0, 0, RED)
        g.tube([(s * 3.5, 1.7, .18), (s * 3.5, 2.05, -.4), (s * 3.5, 2.0, -.95), (s * 3.5, 1.75, -1.1)], .06, INK, sub=3, seg=5)
        g.lathe([(.42, -.35), (.44, -.28), (.16, .05), (0, .08)], s * 3.5, 1.7, -1.1, INK, seg=10, r=(-.35, 0, 0))
        g.ball(.3, .2, .3, s * 3.5, 1.42, -1.0, WARM, "glow", 1)


@piece("Sign_stylish", ["stylish"], "Dressing", [front(0, 12.7, .3)], "NeonSign", ao=.3)
def _(g):
    with g.at(0, .1, 0, (0, PI, .05)):
        g.text("floppy", 1.75, .085, rgb(255, 120, 175), "glow", gap=.2, seg=6)
        g.tube([(-2.6, -1.35, 0), (-.6, -1.1, 0), (1.2, -1.18, 0), (2.9, -.95, 0)], .06, rgb(255, 190, 120), "glow", sub=3)
    for x, y in ((-2.4, .6), (-.7, -.5), (.9, .4), (2.4, -.3), (0, 1.2)):
        g.cyl(.07, .3, x, y, .15, rgb(235, 235, 235), seg=6, r=(PI / 2, 0, 0), b=.02)


@piece("Sign_luxury", ["luxury"], "Dressing", [front(0, 12.6, .2)], "Plaque PlaqueFrame Crown", wall=.19)
def _(g):
    g.box(11.2, 2.6, .3, 0, 0, .03, rgb(34, 34, 40), b=.08)
    g.frame(10.8, 2.2, .24, .3, 0, 0, -.05, GOLD, "metal", .08)
    g.text("FLOPPY GRAND SPA", 1.05, .085, rgb(235, 196, 108), "metal", z=-.2, r=(0, PI, 0), gap=.22, fit=10.2)
    for s in (-1, 1):
        g.tube([(s * 5.6, -1.2, 0), (s * 6.2, -.7, 0), (s * 6.25, .2, 0), (s * 5.85, .4, 0), (s * 5.8, 0, 0)], .12, GOLD, "metal", 5, sub=2, r2=.07)
    g.ext([(-.75, 0), (.75, 0), (.95, .8), (.45, .4), (0, 1.0), (-.45, .4), (-.95, .8)], .22, 0, 1.28, 0, GOLD, "metal", .05)
    for x, y in ((-.95, 2.12), (0, 2.34), (.95, 2.12)):
        g.ball(.26, .26, .26, x, y, 0, RED if x == 0 else lighter(GOLD), "metal" if x else "matte", 1)


@piece("OpenSign_dump", ["dump"], "Dressing", [front(1.5, 6.6, .26)], "OpenSign", "OpenSign")
def _(g):
    g.box(1.86, 1.04, .08, 0, 0, .025, CARDBOARD, b=.02, r=(0, 0, .12))
    g.tube([(-.6, .5, .05), (0, 1.0, .05), (.65, .62, .05)], .025, rgb(90, 80, 60), seg=4)
    g.cyl(.07, .1, 0, 1.0, .05, STEEL, "metal", 6, (PI / 2, 0, 0), .02)


@piece("WetFloorSign_dump", ["dump"], "Dressing", [[6.2, 0, 5.8, math.degrees(.35)]], "WetFloorSign", "WetFloorSign", floor=True)
def _(g):
    c = rgb(250, 205, 40)
    for s in (-1, 1):                                        # panels just inside the text planes
        with g.at(0, 1, s * .25, (s * .24, 0, 0)):
            g.box(1.14, 2.1, .06, 0, 0, -s * .02, c, b=.02, top=(.8, 1))
            g.box(.9, .06, .04, 0, -.86, s * .005, darker(c, .5), b=0)
    g.box(.5, .16, .24, 0, 2.03, 0, darker(c, .15), b=.05)


@piece("BarberPole_clean", ["clean"], "Dressing", [front(4.4, 6.4, .7)], "PoleBracket PoleBand PoleGlass PoleCap PoleKnob", wall=.69)
def _(g):
    g.box(.5, 4.2, .24, 0, 0, .56, CHROME, "metal", .06)
    for s in (-1, 1):
        g.box(.4, .3, .7, 0, s * 1.75, .3, CHROME, "metal", .06)
    n, cols = 12, [RED, WHITE, rgb(40, 90, 200), WHITE]
    for c in range(4):                                       # four strips winding once round the pole
        P, N, T = [], [], []
        for k in range(n + 1):
            for e in (0, 1, 2):
                a = 2 * PI * (k / n * 1.5 + (c + e / 2) / 4)
                P.append((math.cos(a) * .42, -1.65 + 3.3 * k / n, math.sin(a) * .42))
                N.append((math.cos(a), 0, math.sin(a)))
            if k:
                o = 3 * k
                T += [(o - 3, o - 2, o + 1), (o - 3, o + 1, o), (o - 2, o - 1, o + 2), (o - 2, o + 2, o + 1)]
        g.add(P, N, T, cols[c])
    for s in (-1, 1):
        g.lathe([(0, 1.62), (.54, 1.62), (.54, 1.78), (.46, 1.86), (.46, 1.98), (.3, 2.1), (0, 2.12)] if s > 0 else
                [(0, -2.12), (.3, -2.1), (.46, -1.98), (.46, -1.86), (.54, -1.78), (.54, -1.62), (0, -1.62)], col=CHROME, mat="metal", seg=14)
        g.ball(.55, .55, .55, 0, s * 2.25, 0, CHROME if s < 0 else rgb(255, 250, 235), "metal" if s < 0 else "glow", 2)


# --------------------------------------------------------------------------------------------- waiting area
@piece("Sofa_dump", ["dump"], "Dressing", [[-10, 0, -18]], "Sofa Cushion SofaBack SofaArm SofaLeg Tape Spring Stuffing", floor=True)
def _(g):
    fab = rgb(165, 105, 70)
    g.box(7.2, .9, 2.5, 0, .85, -.05, darker(fab, .12), b=.14)
    g.pil(3.4, .62, 2.4, -1.72, 1.55, .12, lighter(fab, .1), n=4, e=5)
    with g.at(1.72, 1.36, .12, (.14, 0, .07)):               # the side nobody picks
        g.pil(3.4, .55, 2.4, 0, 0, 0, darker(fab, .05), n=4, e=5)
    g.pil(3.7, 2.4, .95, -1.8, 2.35, -1.0, fab, n=3, e=5, r=(-.08, 0, .02))
    g.pil(3.7, 2.2, .95, 1.8, 2.25, -1.0, darker(fab, .06), n=3, e=5, r=(-.1, 0, -.04))
    for s in (-1, 1):
        g.pil(.95, 1.9, 2.7, s * 3.9, 1.3, 0, fab if s < 0 else darker(fab, .04), n=3, e=5)
        for z in (-1.0, 1.0):
            g.box(.3, .42, .3, s * 3.75, .21, z, rgb(60, 45, 35), b=.05)
    tape(g, -3.9, 1.5, 1.335, 1.3, .3, (0, 0, .7))
    tape(g, -3.9, 1.5, 1.34, 1.3, .3, (0, 0, -.7))
    tape(g, -1.2, 2.9, -.5, 1.2, .3, (-.08, 0, .4))
    pts = [(2.5 + .2 * math.cos(a), 1.55 + a * .045, .6 + .2 * math.sin(a)) for a in np.arange(0, 4 * PI, PI / 4)]
    g.tube(pts, .035, STEEL, "metal", 4)                     # escaped spring
    for x, y, z, d in ((-.25, 1.86, .8, .4), (0, 1.8, 1.0, .5), (.25, 1.72, .75, .38), (2.7, 1.55, .5, .3), (3.0, 3.3, -.75, .4)):
        g.ball(d, d * .7, d, x, y, z, STUFF)
    g.box(1.5, 1.2, .06, 2.2, 1.05, 1.24, rgb(110, 130, 150), b=.02, r=(0, 0, .1))       # patch
    for k in range(3):
        g.box(.06, .2, .02, 1.75 + k * .4, 1.62 + k * .04, 1.28, STUFF, b=0)


@piece("Sofa_clean", ["clean"], "Dressing", [[-10, 0, -18.4]], "BenchSeat BenchEnd Cushion", floor=True)
def _(g):
    g.box(7.0, .36, 2.2, 0, 1.6, 0, OAK, b=.1)
    for s in (-1, 1):
        g.box(.42, 1.5, 2.1, s * 3.0, .75, 0, WHITE, b=.12, top=(1, 1))
    g.box(5.8, .3, .3, 0, .7, -.5, WHITE, b=.08)
    g.box(7.0, .4, .3, 0, 3.55, -1.12, OAK, b=.1)
    for k in (-1, 0, 1):
        g.pil(2.26, .5, 2.05, k * 2.3, 1.98, .05, MINT, n=3, e=5)
        g.pil(2.26, 1.55, .5, k * 2.3, 2.92, -.85, lighter(MINT, .18), n=3, e=5, r=(-.1, 0, 0))
        g.ball(.2, .2, .1, k * 2.3, 2.95, -.6, WHITE, n=1)
    g.pil(1.1, 1.1, .4, -2.6, 2.75, -.35, RED, n=3, e=4, r=(-.25, .2, .15))


@piece("Sofa_stylish", ["stylish"], "Dressing", [[-10, 0, -18.2]], "Sofa SofaCushion SofaBack SofaEnd SofaBackEnd Pillow", floor=True)
def _(g):
    b = rgb(236, 228, 214)
    pill = lambda w, d: arc(w / 2, 0, d / 2, -PI / 2, PI / 2, 7) + arc(-w / 2, 0, d / 2, PI / 2, 3 * PI / 2, 7)
    g.ext(pill(5.4, 2.0), .3, 0, .15, 0, WALNUT, b=.04, r=(PI / 2, 0, 0))
    g.ext(pill(6.0, 2.4), 1.05, 0, .8, 0, b, b=.22, r=(PI / 2, 0, 0))
    g.ext(pill(5.9, 2.3), .5, 0, 1.55, .1, lighter(b, .35), b=.18, r=(PI / 2, 0, 0))
    for k in range(5):                                       # channelled, curved back
        x = (k - 2) * 1.5
        g.pil(1.62, 1.75, .95, x, 2.25, -.95 + (abs(k - 2) == 2) * .3, b if k % 2 else lighter(b, .15), n=3, e=4, r=(0, -.35 * np.sign(k - 2) * (abs(k - 2) == 2), 0))
    g.pil(1.2, 1.1, .45, -1.9, 2.2, -.3, ROSE, n=3, e=4, r=(-.25, .2, .12))
    g.pil(1.2, 1.1, .45, 2.0, 2.2, -.3, SAGE, n=3, e=4, r=(-.25, -.25, -.12))


@piece("Sofa_luxury", ["luxury"], "Dressing", [[-10, 0, -18.3]], "Sofa SofaCushion SofaBack SofaArm RolledArm SofaLeg Tuft Pillow", floor=True)
def _(g):
    e = EMERALD
    g.box(7.3, .95, 2.5, 0, .95, 0, darker(e, .1), b=.12)
    g.box(7.4, .12, 2.56, 0, .5, 0, GOLD, "metal", .04)
    for s in (-1, 1):
        g.pil(3.2, .6, 2.35, s * 1.58, 1.72, .12, lighter(e, .1), n=4, e=5)
        g.box(.85, 1.3, 2.5, s * 3.65, 1.3, 0, e, b=.1)
        g.cyl(.58, 2.7, s * 3.72, 2.12, 0, e, seg=12, r=(PI / 2, 0, 0), b=.1)
        g.ring(.36, .07, s * 3.72, 2.12, 1.36, GOLD, "metal", 12, 5)
        g.ball(.24, .24, .12, s * 3.72, 2.12, 1.36, GOLD, "metal", 1)
        for z in (-1.0, 1.0):
            g.lathe([(0, 0), (.12, 0), (.24, .2), (.16, .45)], s * 3.6, 0, z, GOLD, "metal", 8)
    g.pil(7.0, 1.85, .85, 0, 2.6, -.92, e, n=4, e=6)
    g.cyl(.46, 7.0, 0, 3.4, -1.0, lighter(e, .05), seg=10, r=(0, 0, PI / 2), b=.1)
    for r_ in range(2):
        for k in range(7 - r_):
            g.ball(.17, .17, .12, -2.7 + k * .9 + r_ * .45, 2.4 + r_ * .5, -.49, GOLD, "metal", 1)
    g.pil(1.2, 1.1, .45, 2.3, 2.4, -.25, GOLD, n=3, e=4, r=(-.25, -.2, -.1))
    g.pil(1.1, 1.0, .42, -2.4, 2.35, -.25, rgb(240, 232, 215), n=3, e=4, r=(-.25, .2, .12))


@piece("Table_dump", ["dump"], "Dressing", [[-10, 0, -15]], "Table TableLeg PizzaBox PizzaLid PizzaSlice Magazine", floor=True)
def _(g):
    g.box(2.7, .16, 1.6, 0, 1.6, 0, rgb(215, 205, 175), b=.05, r=(0, 0, .015))
    g.box(2.74, .1, 1.64, 0, 1.58, 0, STEEL, "metal", .02, (0, 0, .015))
    for s in (-1, 1):
        for q in (-1, 1):
            g.rod((s * 1.1, 1.52, -.6 * q), (s * 1.1, .05, .6 * q), .07, STEEL, "metal", 5)
    with g.at(-.4, 1.68, 0, (0, .2, 0)):
        g.box(1.4, .16, 1.4, 0, .09, 0, rgb(200, 160, 110), b=.03)
        g.cyl(.55, .06, 0, .19, 0, rgb(236, 180, 86), seg=10, b=.02)
        g.box(.62, .08, .5, .3, .2, .3, rgb(200, 160, 110), b=0, r=(0, .75, 0))          # slice taken
        for x, z in ((-.25, .1), (.05, -.25), (-.1, .32), (.3, -.1)):
            g.cyl(.1, .04, x, .23, z, rgb(190, 60, 48), seg=6, b=.01)
        g.box(1.4, 1.3, .06, 0, .74, -.86, rgb(208, 170, 120), b=.02, r=(-.37, 0, 0))
        g.disc(.36, .02, 0, .8, -.85 + .02, rgb(200, 70, 55), seg=10, b=0)
    for n, c in enumerate((rgb(220, 80, 90), rgb(80, 150, 220), rgb(240, 210, 80))):
        g.box(.9, .06, 1.2, .8, 1.72 + n * .06, .05, c, b=.015, r=(0, (-.4, .25, -.1)[n], 0))
    g.lathe([(0, 0), (.17, 0), (.17, .5), (.14, .54), (0, .5)], .2, 1.68, .6, rgb(214, 60, 60), "metal", 8, b=.02)   # soda can


@piece("Table_clean", ["clean"], "Dressing", [[-5, 0, -18.2]], "SideTable SideTableLeg Magazine", floor=True)
def _(g):
    g.cyl(.85, .16, y=1.96, col=OAK, seg=16, b=.06)
    g.lathe([(0, 0), (.55, 0), (.55, .08), (.16, .2), (.12, .4), (.12, 1.9)], col=WHITE, seg=12)
    g.box(.9, .07, 1.2, -.22, 2.08, .02, RED, b=.02, r=(0, .3, 0))
    g.box(.9, .06, 1.15, -.2, 2.14, 0, rgb(250, 210, 90), b=.02, r=(0, .55, 0))


@piece("Table_stylish", ["stylish"], "Dressing", [[-10, 0, -15.2]], "CoffeeTable CoffeeTableBase Vase PampasStem Pampas", floor=True)
def _(g):
    st = rgb(226, 206, 176)
    g.lathe([(0, 0), (.7, 0), (.75, .1), (.5, .5), (.62, .92), (1.2, .95), (1.32, 1.05), (1.32, 1.3), (1.24, 1.38), (0, 1.38)], col=st, seg=18, b=.06)
    with g.at(.5, 1.38, 0):
        g.lathe([(0, 0), (.2, 0), (.32, .3), (.24, .62), (.13, .78), (.18, .9), (.1, .88)], col=TERRA, seg=12)
        rng = np.random.default_rng(1)
        for n in range(5):
            tip = np.array([(n - 2) * .34, 1.95 + (n % 2) * .4, (n % 3 - 1) * .2])
            g.rod((0, .7, 0), tip, .025, rgb(200, 180, 140), seg=4)
            d = unit(tip - [0, .7, 0])
            for k in range(4):
                p = tip + d * (.12 + k * .2)
                g.ball(.34 - k * .06, .4, .34 - k * .06, *p, mix(rgb(232, 218, 190), rgb(250, 240, 220), rng.uniform()), n=1)
    g.box(1.0, .1, .75, -.5, 1.43, .1, SAGE, b=.02, r=(0, .3, 0))
    g.box(.9, .1, .7, -.48, 1.53, .1, CREAM, b=.02, r=(0, .1, 0))
    g.cyl(.16, .2, -.5, 1.68, .1, ROSE, seg=10)


@piece("Table_luxury", ["luxury"], "Dressing", [[-10, 0, -15.3]], "CoffeeTable TableLeg IceBucket Champagne Foil Flute FluteBase", floor=True)
def _(g):
    g.box(3.1, .24, 1.7, 0, 1.5, 0, MARBLE, b=.08)
    g.box(2.9, .14, 1.5, 0, 1.34, 0, GOLD, "metal", .04)
    for x in (-1, 1):
        for z in (-1, 1):
            g.tube([(x * 1.25, 1.3, z * .55), (x * 1.42, .95, z * .68), (x * 1.15, .4, z * .5), (x * 1.38, .06, z * .66)], .1, GOLD, "metal", 6, sub=2, r2=.06)
            g.ball(.2, .16, .2, x * 1.38, .08, z * .66, GOLD, "metal", 1)
    with g.at(-.6, 1.62, 0):
        g.lathe([(0, 0), (.24, 0), (.36, .66), (.4, .7), (.32, .7), (.24, .3), (0, .3)], col=rgb(215, 220, 225), mat="metal", seg=12, b=.03)
        for k in range(5):
            g.box(.2, .18, .2, math.cos(k * 2.3) * .17, .62, math.sin(k * 2.3) * .17, rgb(220, 240, 252), "mirror", .03, (k, k, 0))
        with g.at(0, .2, 0, (.1, 0, -.18)):
            g.lathe([(0, 0), (.16, 0), (.16, .65), (.07, .95), (.07, 1.2)], col=rgb(34, 92, 50), seg=8)
            g.lathe([(.085, .95), (.09, 1.25), (0, 1.32)], col=GOLD, mat="metal", seg=8)
    for x in (.45, .95):
        g.lathe([(0, 1.63), (.16, 1.63), (.03, 1.68), (.03, 1.86), (.11, 1.98), (.1, 2.34)], x, 0, .2, rgb(214, 234, 250), "glass", 8, b=.01)
        g.cyl(.08, .26, x, 2.12, .2, rgb(240, 200, 100), "glow", 6, b=.01)
    g.lathe([(0, 1.62), (.3, 1.62), (.42, 1.72), (.36, 1.72), (0, 1.67)], .7, 0, -.4, GOLD, "metal", 10, b=.02)
    for k in range(4):
        g.ball(.2, .17, .2, .7 + math.cos(k * 1.7) * .13, 1.77, -.4 + math.sin(k * 1.7) * .13, [RED, rgb(90, 50, 34)][k % 2], n=1)


@piece("LawnChair_dump", ["dump"], "Dressing", [[-16.4, 0, -18.2, math.degrees(.4)]], "LawnChair LawnChairLeg", floor=True)
def _(g):
    c = rgb(236, 236, 226)
    for k in range(4):
        g.box(1.7, .12, .32, 0, 1.5, -.55 + k * .39, c if k != 2 else rgb(206, 206, 190), b=.04)
    for k in range(3):
        g.box(.42, 1.55, .12, (k - 1) * .5, 2.3, -.8, c, b=.04, r=(-.15, 0, 0))
    g.box(1.75, .3, .16, 0, 3.1, -.92, c, b=.06, r=(-.15, 0, 0))
    for s in (-1, 1):
        g.box(.26, .1, 1.6, s * .92, 2.15, 0, c, b=.04)
        g.rod((s * .88, 2.12, .7), (s * .8, 0, .75), .08, c)
        g.rod((s * .75, 1.5, -.6), (s * .8, 0, -.8), .08, c)
    tape(g, .5, 2.35, -.73, .5, .26, (-.15, 0, .2))


@piece("TV_dump", ["dump"], "Dressing", [front(-10, 8.6, 1.4)[:3] + [180, -math.degrees(.12)]], "TV TVBracket TVScreen Antenna", "TVScreen")
def _(g):
    c = rgb(178, 172, 155)
    g.box(2.9, 2.3, 1.2, 0, 0, -.4, c, b=.16)
    g.box(2.2, 1.7, 1.0, 0, 0, .6, darker(c, .15), b=.2)
    g.frame(2.1, 1.6, .16, .16, .2, 0, -1.0, darker(c, .45), b=.05)    # screen part shows its text at z = -1.035
    g.box(2.14, 1.64, .1, .2, 0, -.95, rgb(140, 160, 170), "glow", .04)
    for y in (.5, 0):
        g.cyl(.16, .14, -1.2, y, -1.02, rgb(70, 66, 60), seg=8, r=(PI / 2, 0, 0))
    for k in range(3):
        g.box(.3, .05, .04, -1.2, -.4 - k * .14, -1.0, darker(c, .5), b=0)
    for a in (-1.1, 1.1):
        g.rod((0, 1.1, .2), (a, 2.9, .4), .04, STEEL, "metal", 4)
        g.ball(.14, .14, .14, a, 2.9, .4, STEEL, "metal", 1)
    g.box(.34, .3, 1.3, 0, -1.25, .8, rgb(70, 70, 70), b=.05, r=(.12, 0, 0))
    g.box(1.0, .14, 1.4, 0, -1.18, .1, rgb(70, 70, 70), b=.04)
    g.box(.7, .3, .04, .9, 1.02, -1.01, TAPE, b=0, r=(0, 0, .3))


@piece("VendingMachine_dump", ["dump"], "Dressing", [front(16, 0, 1.05)], "VendingMachine VendingGlass Shelf Snack CoinPanel Button VendingHeader", floor=True, wall=1.0)
def _(g):
    c = rgb(170, 55, 50)
    g.box(3.2, .3, 1.9, 0, .15, 0, INK, b=.03)
    g.box(.5, 6.7, 2.0, -1.35, 3.65, 0, c, b=.08)              # carcass around the window recess
    g.box(.3, 6.7, 2.0, 1.45, 3.65, 0, c, b=.08)
    g.box(3.16, 1.6, 1.96, 0, 1.1, 0, c, b=.08)
    g.box(3.16, .9, 1.96, 0, 6.55, 0, c, b=.08)
    g.box(2.9, 5.0, .8, 0, 4.0, .55, rgb(60, 62, 70), b=0)
    rng = np.random.default_rng(300)
    for r_ in range(4):
        y = 2.4 + r_ * 1.12
        g.box(2.4, .08, .9, .12, y, -.35, STEEL, "metal", 0)
        for k in range(4):
            if rng.uniform() > .3:
                a = (0, 0, .4 if rng.uniform() > .8 else 0)
                g.box(.42, .62, .26, 1.0 - k * .52, y + .36, -.42, [rgb(240, 200, 60), rgb(220, 60, 60), rgb(80, 160, 230), rgb(90, 190, 90)][rng.integers(4)], b=.06, r=a)
    g.box(.62, 2.6, .1, -1.32, 4.4, -1.0, rgb(50, 50, 55), b=.03)
    for k, k2 in enumerate((rgb(240, 220, 80), rgb(240, 80, 80), rgb(90, 200, 120))):
        g.cyl(.12, .08, -1.32, 5.2 - k * .4, -1.06, k2, seg=8, r=(PI / 2, 0, 0), b=.02)
    g.box(.3, .5, .05, -1.32, 3.6, -1.05, STEEL, "metal", .02)
    g.box(1.9, .55, .1, .35, 1.0, -.98, INK, b=.04)
    g.box(3.3, .95, .16, 0, 6.6, -.98, rgb(235, 215, 185), b=.05)
    g.text("S ACKS", .55, .07, c, z=-1.09, y=6.6, r=(0, PI, 0), flat=.6)   # the N fell off
    g.text("N", .5, .07, c, x=-1.0, y=.38, z=-1.25, r=(-1.35, PI + .5, 0), flat=.6)
    crack(g, .9, 5.3, -.93, -1.2, 5, .35, rng, rgb(200, 210, 214), .04)
    tape(g, .2, 1.65, -.985, 1.2, .3, (0, 0, .12))
    g.pil(1.0, .7, .05, .9, 1.2, -.975, darker(c, .3), n=2, e=2)          # dent


@piece("Trash_dump", ["dump"], "Dressing", [[4.8, 0, -18.6]], "Trash TrashRim PaperBall BananaPeel", floor=True)
def _(g):
    c = rgb(84, 98, 88)
    g.lathe([(0, 0), (.66, 0), (.72, .1), (.84, 2.05), (.92, 2.05), (.92, 2.18), (.8, 2.18), (.76, 1.9), (0, 1.9)], col=c, seg=14)
    for k in range(7):
        a = k * 2 * PI / 7
        g.rod((math.cos(a) * .72, .25, math.sin(a) * .72), (math.cos(a) * .82, 1.85, math.sin(a) * .82), .05, darker(c, .2), seg=4)
    rng = np.random.default_rng(30)
    for k in range(8):
        a, r_ = k * 2.4, .1 + .08 * k if k < 5 else 1.2 + rng.uniform(0, .3)
        p = (math.cos(a) * r_, 2.25 + (5 - k) * .1, math.sin(a) * r_) if k < 5 else ((k - 6) * 1.3, .2, 1.0 + rng.uniform(0, .5))
        d = rng.uniform(.42, .62)
        g.pil(d, d * .85, d, *p, mix(rgb(240, 236, 222), rgb(206, 196, 168), rng.uniform()), n=2, e=3, r=tuple(rng.uniform(0, 3, 3)))
    with g.at(1.15, 0, 1.15):                                # banana peel
        for k in range(4):
            a = k * PI / 2 + .3
            g.leaf((0, .3, 0), (math.cos(a), .15, math.sin(a)), .85, .34, .42, rgb(244, 208, 66), k=3, curl=-.3)
        g.rod((0, .25, 0), (.05, .5, 0), .06, rgb(150, 120, 50), seg=5)
    g.lathe([(0, 0), (.17, 0), (.17, .5), (0, .5)], .5, 2.25, .4, rgb(80, 150, 220), "metal", 8, (.9, 0, .5), .03)


@piece("Bucket_dump", ["dump"], "Dressing", [[3.6, 0, 6.6]], "Bucket BucketRim BucketWater Handle", floor=True)
def _(g):
    c = rgb(160, 165, 168)
    g.lathe([(0, 0), (.5, 0), (.66, 1.15), (.72, 1.15), (.72, 1.24), (.62, 1.24), (.6, 1.0), (0, 1.0)], col=c, mat="metal", seg=14, b=.03)
    for y, r_ in ((.35, .56), (.8, .62)):
        g.ring(r_, .035, y=y, col=darker(c, .15), mat="metal", seg=14, side=4, r=(PI / 2, 0, 0))
    g.cyl(.59, .04, y=1.06, col=rgb(120, 170, 200), mat="glass", seg=14, b=0)
    g.ring(.7, .04, y=1.15, col=STEEL, mat="metal", seg=10, side=5, a0=.1, a1=PI - .1, r=(.35, 0, 0))
    g.ball(.36, .16, .26, .2, 1.1, .1, rgb(250, 214, 70))      # rubber duck
    g.ball(.18, .18, .18, .1, 1.24, .1, rgb(250, 214, 70), n=1)
    g.box(.1, .04, .06, .0, 1.23, .1, rgb(240, 130, 50), b=0)


@piece("Desk_clean", ["clean"], "Dressing", [[15, 0, -17.4]], "Desk DeskTop DeskBand Bell BookPage Pot PotRim Soil Leaf", "DeskBand", floor=True)
def _(g):
    g.box(6.0, 3.3, 1.76, 0, 1.75, 0, WHITE, b=.12)
    g.box(5.8, .3, 1.6, 0, .15, 0, rgb(200, 200, 200), b=.02)
    g.box(6.5, .24, 2.25, 0, 3.48, 0, OAK, b=.09)
    g.box(6.04, .66, .05, 0, 2.5, .89, MINT, b=.01)            # RECEPTION is drawn on the old band just in front
    for k in range(8):
        g.box(.09, 1.7, .04, -2.45 + k * .7, 1.2, .885, rgb(224, 232, 228), b=0)
    g.lathe([(0, 0), (.3, 0), (.3, .06), (.24, .16), (.12, .28), (0, .3)], 1.8, 3.6, .3, rgb(228, 188, 80), "metal", 12, b=.02)
    g.ball(.1, .1, .1, 1.8, 3.93, .3, INK, n=1)
    for s in (-1, 1):
        g.box(.62, .06, .82, -.8 + s * .3, 3.64, .2, rgb(252, 250, 240), b=.01, r=(0, 0, -s * .1))
    g.rod((-.2, 3.72, .1), (.1, 3.7, .5), .03, RED, seg=4)
    with g.at(-2.4, 3.6, -.2, s=.32):
        pot(g, .75, 1.4, RED, WHITE, seg=10)
        for k in range(7):
            a = k * 2.4
            g.leaf((math.cos(a) * .3, 1.3, math.sin(a) * .3), (math.cos(a) * .2, 1, math.sin(a) * .2), 2.2 + (k % 3) * .4, .5, 0, rgb(90, 160, 90), k=3, up=(math.sin(a), .1, -math.cos(a)), col2=rgb(196, 214, 120))
    g.pil(.62, .5, .3, .7, 3.85, -.3, CHROME, n=2, e=4)         # card reader
    g.box(.44, .3, .04, .7, 3.88, -.14, rgb(120, 220, 170), "glow", 0)


@piece("Desk_stylish", ["stylish"], "Dressing", [[15, 0, -16.4]], "Counter Flute CounterTop MushroomLamp LampStem", floor=True)
def _(g):
    g.box(6.3, .25, 1.5, 0, .12, 0, INK, b=.02)
    g.box(6.4, 3.0, 1.6, 0, 1.7, 0, WALNUT, b=.06)
    flute(g, -2.95, 2.95, 1.7, 2.95, .8, 14, SLAT, .24)
    g.box(6.5, .08, 1.9, 0, 3.17, .04, BRASS, "metal", .02)
    g.box(6.8, .22, 2.1, 0, 3.3, .04, rgb(232, 225, 212), b=.08)
    with g.at(2.3, 3.4, -.2):
        g.lathe([(0, 0), (.32, 0), (.3, .08), (.1, .2), (.1, .7), (0, .7)], col=BRASS, mat="metal", seg=10, b=.02)
        g.lathe([(.52, .55), (.56, .66), (.44, .96), (.2, 1.12), (0, 1.15)], col=rgb(255, 225, 190), mat="glow", seg=12)
        g.cyl(.5, .04, y=.57, col=rgb(255, 236, 210), mat="glow", seg=12, b=0)
    g.lathe([(0, 0), (.3, 0), (.3, .06), (.24, .16), (.12, .28), (0, .3)], 1.2, 3.41, .5, BRASS, "metal", 12, b=.02)
    g.box(1.0, .08, .7, -.2, 3.45, .4, INK, b=.02, r=(0, .15, 0))
    bottle(g, -2.7, 3.41, .3, "pump", SAGE, 1.0, BRASS, True)
    bottle(g, -2.2, 3.41, .1, "round", ROSE, 1.0, BRASS, True)
    bottle(g, -1.75, 3.41, .4, "jar", CREAM, 1.0, BRASS, True)


@piece("Desk_luxury", ["luxury"], "Dressing", [[15, 0, -17.2]], "Desk DeskBand DeskTop Bell Tablet OrchidPot OrchidStem Orchid", floor=True)
def _(g):
    g.box(6.5, .35, 1.9, 0, .17, 0, GOLD, "metal", .06)
    g.box(6.3, 2.7, 1.7, 0, 1.65, 0, MARBLE, b=.08)
    g.box(6.5, .16, 1.9, 0, 3.05, 0, GOLD, "metal", .05)
    g.box(6.9, .28, 2.25, 0, 3.28, 0, rgb(34, 34, 40), b=.1)
    for k in (-1, 0, 1):
        g.box(1.7, 1.9, .06, k * 2.0, 1.65, .86, EMERALD, b=.02)
        moulding(g, 1.8, 2.0, k * 2.0, 1.65, .9, GOLD, .1)
    for s in (-1, 1):
        g.cyl(.24, 2.6, s * 3.1, 1.7, .82, MARBLE, seg=10)
        g.ring(.24, .06, s * 3.1, 2.85, .82, GOLD, "metal", 10, 5, (PI / 2, 0, 0))
        g.ring(.24, .06, s * 3.1, .5, .82, GOLD, "metal", 10, 5, (PI / 2, 0, 0))
    with g.at(0, 1.65, .92):                                 # crest: a gold hand mark
        g.ball(.5, .55, .16, 0, -.1, 0, GOLD, "metal")
        for k in range(4):
            g.rod(((k - 1.5) * .13, .05, 0), ((k - 1.5) * .2, .5 - abs(k - 1.5) * .06, 0), .075, GOLD, "metal", 5)
        g.rod((.2, -.1, 0), (.42, .14, 0), .075, GOLD, "metal", 5)
    g.lathe([(0, 0), (.3, 0), (.3, .06), (.24, .16), (.12, .28), (0, .3)], 1.9, 3.42, .4, GOLD, "metal", 12, b=.02)
    g.box(.9, .06, .65, .6, 3.46, .2, INK, b=.02, r=(0, .15, 0))
    g.box(.78, .02, .53, .6, 3.5, .2, rgb(200, 230, 220), "glow", 0, (0, .15, 0))
    with g.at(-2.2, 3.42, -.2):
        g.lathe([(0, 0), (.24, 0), (.36, .45), (.3, .62), (0, .56)], col=WHITE, seg=12)
        g.ring(.33, .04, y=.6, col=GOLD, mat="metal", seg=12, side=4, r=(PI / 2, 0, 0))
        for n, s in enumerate((-1, 1)):
            g.tube([(0, .5, 0), (s * .1, 1.1, 0), (s * .3, 1.7 + n * .25, 0), (s * .8, 1.85 + n * .25, .05)], .035, rgb(80, 120, 60), sub=2, seg=5)
            for k in range(3):
                x, y = s * (.4 + .2 * k), 1.8 + n * .25 - .03 * k
                g.ball(.34, .3, .12, x, y, .12, rgb(252, 240, 250))
                g.ball(.1, .1, .1, x, y, .19, rgb(230, 90, 160), n=1)
            g.leaf((0, .56, 0), (s, .5, .2), .7, .3, .6, rgb(60, 130, 70), k=3)


@piece("Stanchion_luxury", ["luxury"], "Dressing", [[-3.6, 0, -18.3], [3.6, 0, -18.3]], "PostBase Post PostTop Rope", floor=True)
def _(g):
    for z in (-1, 1):
        g.lathe([(0, 0), (.46, 0), (.46, .1), (.16, .24), (.1, .4), (.1, 2.7), (.2, 2.78), (.2, 2.94), (.1, 3.0)], z=z, col=GOLD, mat="metal", seg=12, b=.03)
        g.ball(.36, .36, .36, 0, 3.12, z, GOLD, "metal", 2)
        g.ring(.14, .04, 0, 2.82, z * .8, GOLD, "metal", 8, 4)
    g.tube([(0, 2.8, -.82), (0, 2.45, -.5), (0, 2.28, 0), (0, 2.45, .5), (0, 2.8, .82)], .11, VELVET, sub=2, seg=6)


# --------------------------------------------------------------------------------------------- wall pieces
@piece("Clock_clean", ["clean"], "Dressing", [mirror(6.3, 6.8, .1)], "Clock ClockRim ClockHand", wall=.09)
def _(g):
    g.disc(1.0, .2, 0, 0, .0, RED, seg=20, b=.07)
    g.disc(.84, .06, 0, 0, -.1, WHITE, seg=20, b=.02)
    for k in range(12):
        a = k * PI / 6
        g.box(.07, .2 if k % 3 == 0 else .1, .02, math.sin(a) * .7, math.cos(a) * .7, -.135, INK, b=0, r=(0, 0, -a))
    for a, l, w in ((.5, .5, .09), (-2.2, .68, .07)):
        g.box(w, l, .03, -math.sin(a) * l / 2, math.cos(a) * l / 2, -.15, INK, b=0, r=(0, 0, a))
    g.ball(.14, .14, .1, 0, 0, -.15, RED, n=1)


@piece("TowelHooks_clean", ["clean"], "Dressing", [side(0, -1, 2, 5.4, .15), side(2, -1, 2, 5.4, .15)], "HookRail Hook Towel", wall=.14)
def _(g):
    g.box(3.7, .34, .18, 0, 0, .04, OAK, b=.06)
    for n in range(4):
        x = -1.35 + n * .9
        g.tube([(x, 0, -.02), (x, -.02, -.26), (x, .12, -.3)], .05, CHROME, "metal", 5)
    for n, c in enumerate((WHITE, MINT, RED)):
        x = -1.35 + n * .9
        with g.at(x, -.05, -.18, (0, 0, (n - 1) * .05)):
            g.box(.82, 1.6, .16, 0, -.9, .02, c, b=.06, top=(.55, 1))
            g.box(.84, .14, .18, 0, -1.4, .02, lighter(darker(c, .1), .3), b=.04, top=1)


@piece("RoundMirror_stylish", ["stylish"], "Dressing", [side(0, 1, 2, 5.2, .3), side(1, 1, 2, 5.2, .3)], "RoundMirrorFrame RoundMirror Shelf Candle Flame Pot PotRim Soil Leaves", wall=.29)
def _(g):
    g.disc(1.3, .16, 0, 0, .14, darker(BRASS, .2), "metal", 22)
    g.disc(1.2, .1, 0, 0, .02, MIRROR, "mirror", 22, 0)
    g.ring(1.27, .13, 0, 0, -.02, BRASS, "metal", 22, 6)
    shine(g, .42, 0, 0, -.045)
    g.box(2.9, .18, .8, 0, -1.8, -.18, WALNUT, b=.05)
    for s in (-1, 1):
        g.tube([(s * 1.1, -2.5, .25), (s * 1.1, -2.2, 0), (s * 1.1, -1.9, -.3)], .05, BRASS, "metal", 5)
    g.cyl(.22, .5, .8, -1.46, -.25, CREAM, seg=10)
    g.ball(.14, .28, .14, .8, -1.08, -.25, rgb(255, 200, 120), "glow", 1)
    with g.at(-.7, -1.72, -.25, s=.34):
        pot(g, .75, 1.4, TERRA, lighter(TERRA, .2), seg=10)
        bush(g, 1.4, 1, np.random.default_rng(21), rgb(80, 150, 80), 8)


@piece("SunburstMirror_luxury", ["luxury"], "Dressing", [front(15, 8.4, .12)], "Ray SunburstFrame SunburstMirror", wall=.11)
def _(g):
    for n in range(24):
        a = n * PI / 12
        l = (2.45, 1.75, 2.05, 1.75)[n % 4]
        w = .16 if n % 4 == 0 else .11
        c, s = math.cos(a), math.sin(a)
        g.ext([(c * 1.1 - s * w, s * 1.1 + c * w), (c * 1.1 + s * w, s * 1.1 - c * w), (c * l, s * l)], .08, 0, 0, .04, GOLD if n % 2 == 0 else lighter(GOLD, .3), "metal", .02)
    g.disc(1.2, .14, 0, 0, .02, darker(GOLD, .15), "metal", 20)
    g.ring(1.14, .13, 0, 0, -.05, GOLD, "metal", 20, 6)
    g.disc(1.05, .06, 0, 0, -.06, MIRROR, "mirror", 20, 0)
    shine(g, .38, 0, 0, -.1)


@piece("Portrait_luxury", ["luxury"], "Dressing", [front(-10, 8, .15)], "PictureFrame Canvas PortraitCape PortraitHead PortraitHair PortraitEye PortraitSmile", wall=.14)
def _(g):
    """A very satisfied customer."""
    g.box(4.2, 3.6, .1, 0, 0, .08, rgb(74, 62, 50), b=0)
    g.frame(4.0, 3.4, .34, .3, 0, 0, 0, GOLD, "metal", .1)
    g.frame(3.8, 3.2, .1, .2, 0, 0, -.06, lighter(GOLD, .3), "metal", .03)
    for x in (-1, 1):
        for y in (-1, 1):
            g.ball(.5, .5, .24, x * 2.17, y * 1.87, -.1, GOLD, "metal", 2)
    g.ext([(-1.5, -1.6), (1.5, -1.6), (1.3, -1.0), (.7, -.72), (-.7, -.72), (-1.3, -1.0)], .1, 0, 0, 0, rgb(35, 181, 166), b=.03)
    g.disc(.88, .1, 0, .08, -.03, rgb(245, 190, 150), seg=18)
    g.ext(arc(0, .2, .95, 0, PI, 10) + [(-.6, .45), (0, .62), (.6, .45)], .1, 0, .1, -.06, rgb(138, 74, 45), b=.03)
    for s in (-1, 1):
        g.ball(.36, .4, .08, s * .34, .16, -.09, WHITE, n=2)
        g.ball(.18, .2, .08, s * .3, .13, -.13, rgb(31, 26, 51), n=1)
    g.ball(.28, .24, .2, 0, -.1, -.1, rgb(236, 160, 126), n=2)
    g.ring(.36, .05, 0, -.2, -.09, rgb(107, 30, 46), "matte", 8, 5, a0=PI * 1.15, a1=PI * 1.85)


# --------------------------------------------------------------------------------------------- buyable decor
DUMP, MIDS, LUX = ["dump"], ["clean", "stylish"], ["luxury"]
SPOTS = [[-10, 0, -10.9], [10, 0, -10.9], [-31, 0, -17.4], [31, 0, -17.4]]


def monstera(g, v):
    rng = np.random.default_rng(11)
    if v == "luxury":
        g.lathe([(0, 0), (.6, 0), (.6, .14), (.42, .3), (.62, .6), (1.0, 1.3), (1.08, 1.7), (.94, 1.74), (.9, 1.6), (0, 1.6)], col=MARBLE, seg=16)
        for y, r_ in ((.16, .56), (.34, .45), (1.7, 1.06)):
            g.ring(r_, .075, y=y, col=GOLD, mat="metal", seg=16, side=5, r=(PI / 2, 0, 0))
        g.cyl(.88, .08, y=1.62, col=SOIL, seg=14, b=.01)
    elif v == "stylish":
        g.lathe([(0, .3), (.8, .3), (1.0, .7), (1.0, 1.7), (.88, 1.7), (.86, 1.55), (0, 1.55)], col=TERRA, seg=16)
        for k in range(4):
            a = k * PI / 2 + .6
            g.rod((math.cos(a) * .8, 0, math.sin(a) * .8), (math.cos(a) * .85, .8, math.sin(a) * .85), .09, WALNUT, seg=6)
        g.cyl(.86, .08, y=1.58, col=SOIL, seg=14, b=.01)
    else:
        c = rgb(196, 110, 84) if v == "dump" else WHITE
        pot(g, .92, 1.8, c, None if v == "dump" else MINT, seg=14)
        if v == "dump":
            crack(g, -.3, 1.3, -.93, -1.4, 4, .26, rng)
            tape(g, .1, .9, -.93, 1.2, .28, (-.16, 0, .35))
    n = 5 if v == "dump" else 8 if v == "clean" else 9
    for k in range(n):
        a = k / n * 2 * PI + rng.uniform(-.25, .25)
        out, up = rng.uniform(.9, 1.6), rng.uniform(1.4, 3.3) * (.75 if v == "dump" else 1) * (.6 + .4 * (k % 2))
        d = np.array([math.cos(a), 0, math.sin(a)])
        base, tip = np.array([0, 1.6, 0]) + d * .15, np.array([0, 1.8, 0]) + d * out + [0, up, 0]
        g.tube([base, base + d * out * .35 + [0, up * .7, 0], tip], .05, rgb(80, 130, 60) if v != "dump" else rgb(134, 138, 66), sub=2, seg=5)
        c = mix(rgb(40, 120, 60), rgb(96, 176, 84), rng.uniform(0, .7))
        if v == "dump":
            c = mix(c, rgb(190, 176, 70), .25 + .5 * (k % 2))
        g.leaf(tip - d * .1, d + [0, .15 if v != "dump" else -.4, 0], 1.75, 1.6, .55 if v != "dump" else .9, c, notch=.42, k=8, curl=.22, col2=darker(c, .12))
    if v == "luxury":                                        # one bloom
        g.tube([(0, 1.6, 0), (.05, 2.8, .1), (0, 3.6, .1)], .05, rgb(80, 130, 60), sub=2, seg=5)
        g.leaf((0, 3.5, .1), (.1, 1, -.4), 1.0, .8, 0, rgb(250, 246, 236), k=4, up=(0, .3, 1), curl=.5)
        g.rod((0, 3.6, .05), (.04, 4.2, -.08), .08, rgb(250, 210, 90), seg=6)


for v in TIERS:
    piece("DecorPlant_" + v, [v], "Decor", SPOTS, "Pot PotRim Soil Stem Leaf", floor=True, decor="plant")(lambda g, v=v: monstera(g, v))

LAVA = [(rgb(170, 80, 255), rgb(255, 140, 40)), (rgb(40, 200, 220), rgb(255, 80, 160)), (rgb(255, 90, 90), rgb(255, 220, 60))]


def lavalamp(g, i, lux):
    glass, blob = LAVA[i]
    m = GOLD if lux else rgb(200, 205, 215)
    g.lathe([(0, 0), (.38, 0), (.38, .08), (.2, .34), (.24, .55), (.2, .58), (0, .58)], col=m, mat="metal", seg=12, b=.03)
    if lux:
        for k in range(3):
            a = k * 2 * PI / 3
            g.ball(.16, .16, .16, math.cos(a) * .36, .07, math.sin(a) * .36, lighter(GOLD), "metal", 1)
        g.ring(.24, .035, y=.5, col=EMERALD, seg=12, side=4, r=(PI / 2, 0, 0))
    else:
        g.box(.44, .13, .05, .06, .28, .24, TAPE, b=0, r=(-.55, 0, .25))
        g.tube([(0, .06, -.35), (.15, .03, -.6), (-.15, .03, -.75)], .025, INK, seg=4, sub=2)
    g.lathe([(.22, .55), (.27, .8), (.25, 1.2), (.15, 1.66)], col=glass, mat="glass", seg=12)
    for x, y, d in ((-.03, .74, .26), (.05, 1.02, .22), (-.02, 1.28, .16), (.02, 1.46, .1)):
        g.ball(d, d * 1.3, d, x, y, 0, blob, "glow", 2)
    g.lathe([(.17, 1.63), (.18, 1.68), (.1, 1.92), (0, 1.94)], col=m, mat="metal", seg=12, b=.02)
    if lux:
        g.ball(.14, .14, .14, 0, 1.99, 0, lighter(GOLD), "metal", 1)


for i in range(3):
    for name, t in (("cheap", DUMP + ["clean"]), ("luxury", ["stylish"] + LUX)):
        piece("DecorLavaLamp%d_%s" % (i + 1, name), t, "Decor", [on(bench(i, "left"), 3, 0, -.6)], "LampFoot LavaGlass LavaBlob LampCap", floor=True, decor="lavalamp",
              ao=.3)(lambda g, i=i, lux=name == "luxury": lavalamp(g, i, lux))


def luckycat(g, v):
    """Faces +Z, toward the stylist."""
    fur = {"dump": rgb(226, 220, 200), "clean": rgb(252, 250, 245), "luxury": GOLD}[v]
    fm = "metal" if v == "luxury" else "matte"
    pink, ears = rgb(255, 170, 180), RED if v != "luxury" else EMERALD
    g.pil(.95, .98, .85, 0, .47, 0, fur, fm, 4, 2.4)
    g.pil(.92, .8, .8, 0, 1.18, .05, fur, fm, 4, 2.4)
    for s in (-1, 1):
        if v == "dump" and s == 1:                           # chipped ear
            g.ext([(-.16, -.05), (.16, -.05), (.1, .1), (-.02, .14)], .14, s * .26, 1.5, .03, fur, b=.03)
        else:
            g.ext([(-.18, -.06), (.18, -.06), (.05 * s, .3)], .15, s * .26, 1.52, .03, fur, fm, .04)
            g.ext([(-.09, -.02), (.09, -.02), (.03 * s, .17)], .03, s * .26, 1.52, .115, ears, b=.01)
        g.ring(.1, .028, s * .18, 1.18, .425, INK, "matte", 6, 4, a0=.15, a1=PI - .15)       # happy closed eyes
        g.ball(.15, .09, .05, s * .29, 1.04, .39, pink, n=1)
        for k in (-1, 1):
            g.box(.2, .02, .02, s * .42, 1.08 + k * .04, .36, INK, b=0, r=(0, s * .7, s * k * .15))
        g.pil(.3, .2, .42, s * .24, .1, .34, fur, fm, 2, 2.5)
    g.ball(.09, .07, .07, 0, 1.12, .455, rgb(235, 110, 120), n=1)
    g.ring(.4, .05, y=.86, z=.02, col=ears if v != "luxury" else RED, seg=14, side=5, r=(PI / 2, 0, 0))
    g.ball(.18, .18, .18, 0, .79, .42, lighter(GOLD, .25) if v != "dump" else rgb(170, 140, 90), "metal", 2)
    if v == "luxury":
        g.box(.44, .4, .06, .16, .44, .42, RED, b=.03, r=(-.15, 0, 0))
        g.ball(.2, .2, .12, .16, .44, .46, rgb(120, 235, 190), n=1)
        g.cyl(.62, .1, y=.05, col=RED, seg=14, b=.03)
        g.ring(.62, .04, y=.05, col=lighter(GOLD), mat="metal", seg=14, side=4, r=(PI / 2, 0, 0))
    else:
        g.disc(.24, .07, .18, .44, .44, GOLD if v == "clean" else rgb(170, 140, 90), "metal", 12)
        g.box(.06, .2, .03, .18, .44, .48, darker(GOLD, .4), b=0)
    g.tube([(-.33, .66, .12), (-.5, .95, .2), (-.46, 1.36, .24)], .12, fur, fm, 7, sub=2)
    g.pil(.3, .34, .28, -.45, 1.46, .26, fur, fm, 2, 2.4)
    if v == "dump":
        g.box(.32, .14, .32, -.49, 1.12, .22, TAPE, b=.03, r=(0, 0, .1))
        crack(g, .1, 1.42, .4, -.8, 3, .1, np.random.default_rng(2), w=.02)
        g.box(.4, .14, .03, -.2, .5, .43, TAPE, b=0, r=(-.1, -.4, .5))
    g.ball(.24, .3, .24, .3, .3, -.42, fur, fm, 1)


for v, t in (("dump", DUMP), ("clean", MIDS), ("luxury", LUX)):
    piece("DecorLuckyCat_" + v, t, "Decor", [on(bench(i, "left"), 1.4, 0, -.45, math.degrees(.35)) for i in range(3)],
          "CatBody CatHead CatEar CatEye CatBlush CatNose CatCollar CatBell CatCoin CatArm CatPaw", floor=True, decor="luckycat")(lambda g, v=v: luckycat(g, v))

PRINTS = [[rgb(250, 240, 222), rgb(230, 110, 90), rgb(60, 120, 150)], [rgb(28, 40, 60), rgb(255, 200, 80), rgb(240, 120, 150)],
          [rgb(235, 228, 210), rgb(110, 150, 110), rgb(225, 160, 60)], [rgb(255, 225, 220), rgb(120, 90, 200), rgb(40, 180, 170)],
          [rgb(245, 245, 240), rgb(40, 38, 42), rgb(230, 70, 70)], [rgb(210, 230, 245), rgb(250, 140, 60), rgb(60, 80, 140)]]


def art(g, n, lux):
    """Six prints of salon subjects in the old prints' colours."""
    bg, a, b = PRINTS[n]
    if lux:
        g.frame(2.4, 3.0, .28, .3, 0, 0, .05, GOLD, "metal", .1)
        g.frame(2.2, 2.8, .08, .14, 0, 0, -.06, lighter(GOLD, .3), "metal", .02)
        for x in (-1, 1):
            for y in (-1, 1):
                g.ball(.42, .42, .2, x * 1.33, y * 1.63, -.08, GOLD, "metal", 1)
    else:
        g.frame(2.4, 3.0, .15, .2, 0, 0, .05, rgb(36, 34, 36), b=.05)
    g.box(2.44, 3.04, .06, 0, 0, .1, WHITE, b=0)
    z = -.02
    g.box(1.9, 2.5, .06, 0, 0, .04, bg, b=0)
    if n == 0:                                               # moustache under a bowler
        g.ext([(-.75, .55), (.75, .55), (.75, .68), (-.75, .68)], .06, 0, 0, z, b, b=.02)
        g.ext(arc(0, .66, .48, 0, PI, 8, .5), .06, 0, 0, z, b, b=.02)
        for s in (-1, 1):
            g.tube([(0, -.25, z), (s * .3, -.42, z), (s * .6, -.3, z), (s * .72, -.05, z)], .15, a, sub=2, r2=.03, flat=.3)
    elif n == 1:                                             # sunset over a hair hill
        g.disc(.5, .05, 0, .45, z, a, seg=14, b=.01)
        g.ext([(-.94, -1.24), (.94, -1.24), (.94, -.5), (.45, -.15), (0, -.35), (-.5, -.1), (-.94, -.45)], .06, 0, 0, z - .01, b, b=.02)
    elif n == 2:                                             # cactus that needs a trim
        g.pil(.5, 1.5, .08, 0, -.1, z, a, n=3, e=3)
        for s in (-1, 1):
            g.tube([(s * .15, -.2, z), (s * .5, -.2, z), (s * .55, .3, z)], .12, a, sub=2, flat=.4)
        g.ext([(-.45, -1.1), (.45, -1.1), (.6, -.65), (-.6, -.65)], .08, 0, 0, z, b, b=.02)
        g.ball(.24, .2, .1, 0, .68, z, rgb(240, 120, 150), n=1)
    elif n == 3:                                             # comb and brush
        g.box(.3, 1.9, .06, .4, 0, z, a, b=.03)
        for k in range(8):
            g.box(.3, .09, .05, .1, -.75 + k * .21, z, a, b=0)
        g.pil(.5, 1.0, .08, -.5, .5, z, b, n=3, e=3)
        g.box(.2, 1.1, .06, -.5, -.5, z, b, b=.03)
    elif n == 4:                                             # scissors
        for s in (-1, 1):
            g.ring(.26, .07, s * .33, -.75, z, b, "matte", 12, 5, flat=.5)
            g.ext([(-.09, -.55), (.09, -.55), (.0, 1.35)], .05, s * .1, .0, z - s * .012, a, b=.01, r=(0, 0, s * .28))
        g.disc(.08, .1, 0, -.1, z, b, seg=8)
    else:                                                    # poodle with a perfect puff
        for x, y, d in ((0, .1, .95), (-.42, .55, .6), (.42, .55, .6), (0, .75, .7)):
            g.ball(d, d, .08, x, y, z, a)
        g.ball(.6, .62, .1, 0, .08, z - .03, lighter(a, .5))
        g.ext([(-.5, -1.1), (.5, -1.1), (.3, -.3), (-.3, -.3)], .06, 0, 0, z + .01, b, b=.02)
        for s in (-1, 1):
            g.ball(.1, .12, .06, s * .13, .16, z - .08, INK, n=1)
        g.ball(.16, .11, .08, 0, -.02, z - .08, INK, n=1)


for n in range(6):
    i, d = n // 2, 1 if n % 2 == 0 else -1
    where = side(i, d, -5.2, 6.5 if (i, d) in ((1, -1), (2, 1)) else 4.6, .3)
    for name, t in (("black", MIDS), ("gold", LUX)):
        piece("DecorArt%d_%s" % (n + 1, name), t, "Decor", [where], "PrintFrame Mat Print PrintSun PrintHill PrintBlock PrintDot", wall=.29, decor="art",
              ao=.35)(lambda g, n=n, lux=name == "gold": art(g, n, lux))


@piece("DecorNeon_all", ["clean", "stylish", "luxury"], "Decor", [mirror(x + 6.2, 10.6, .25) for x in CHAIRS], "Acrylic NeonTube Pivot", decor="neon")
def _(g):
    pink, cyan = rgb(255, 80, 170), rgb(80, 230, 255)
    g.ext([(-1.5, -.85), (-1.2, -1.15), (1.2, -1.15), (1.5, -.85), (1.5, .85), (1.2, 1.15), (-1.2, 1.15), (-1.5, .85)], .06, 0, 0, .12, WHITE, "glass", .02)
    for x in (-1.25, 1.25):
        for y in (-.9, .9):
            g.cyl(.07, .24, x, y, .13, CHROME, "metal", 6, (PI / 2, 0, 0), .02)
    for s in (-1, 1):
        g.ring(.36, .07, -.92, s * .5, 0, cyan, "glow", 14, 6)
        g.tube([(-.6, s * .36, 0), (.1, -s * .02, 0), (1.3, -s * .42, 0), (1.38, -s * .3, 0), (.15, s * .14, 0)], .06, pink, "glow", 6)
        g.tube([(1.0, s * .85, 0), (1.25, s * .95, 0)], .045, rgb(255, 230, 120), "glow", 5)
    g.ball(.22, .22, .2, .05, 0, -.04, WHITE, "glow", 1)


@piece("DecorClaw_all", ["clean", "stylish", "luxury"], "Decor", [[-19, 0, -18.6]],
       "ClawBase ClawTrim ClawGlass ClawPost ClawMarquee Plush ClawCable ClawFinger ClawPanel Joystick JoystickStem Button", floor=True, decor="claw")
def _(g):
    pink, purple = rgb(255, 120, 190), rgb(140, 90, 230)
    g.box(2.7, .3, 2.3, 0, .15, 0, INK, b=.03)
    g.box(2.84, 2.9, 2.44, 0, 1.7, 0, pink, b=.14)
    g.box(1.1, .95, .06, .6, 1.1, 1.22, INK, b=.03)            # prize flap
    g.box(.95, .7, .06, .6, 1.12, 1.26, purple, b=.03)
    g.ext([(0, .28), (.08, .09), (.28, .08), (.12, -.05), (.18, -.26), (0, -.13), (-.18, -.26), (-.12, -.05), (-.28, .08), (-.08, .09)], .06, -.7, 1.7, 1.24, rgb(255, 230, 120), b=.02)
    g.box(2.95, .22, 2.55, 0, 3.25, 0, WHITE, b=.08)
    for x in (-1, 1):
        for z in (-1, 1):
            g.box(.2, 2.9, .2, x * 1.33, 4.75, z * 1.13, CHROME, "metal", .05)
    g.box(2.66, 2.8, 2.26, 0, 4.75, 0, rgb(220, 240, 255), "glass", 0)
    g.box(2.6, 2.8, .06, 0, 4.75, -1.08, lighter(purple, .35), b=0)
    # marquee with bulbs
    g.box(3.0, 1.0, 2.6, 0, 6.62, 0, purple, b=.16)
    g.text("CLAW!", .6, .075, rgb(255, 240, 120), "glow", 0, 6.62, 1.32, seg=6)
    for k in range(9):
        g.ball(.15, .15, .15, -1.28 + k * .32, 7.14, 1.2, [rgb(255, 240, 120), rgb(255, 150, 220)][k % 2], "glow", 1)
    rng = np.random.default_rng(5)
    cols = [rgb(255, 200, 80), rgb(120, 210, 255), rgb(255, 140, 170), rgb(150, 230, 140), rgb(200, 160, 255)]
    for k in range(9):                                       # plush bears and bunnies, faces forward
        x, z = -.95 + (k % 3) * .93 + rng.uniform(-.12, .12), -.65 + (k // 3) * .62
        c, d = cols[k % 5], rng.uniform(.52, .64)
        with g.at(x, 3.42 + (2 - k // 3) * .16, z, (rng.uniform(-.3, .1), rng.uniform(-.5, .5), rng.uniform(-.35, .35))):
            g.ball(d, d, d, 0, .18, 0, c)
            for s in (-1, 1):
                if k % 2:
                    g.ball(.2, .2, .14, s * .22, .46, 0, darker(c, .1), n=1)
                else:
                    g.ball(.13, .42, .12, s * .13, .55, 0, darker(c, .06), n=1)
                g.ball(.07, .09, .05, s * .11, .23, d / 2 - .01, INK, n=1)
            g.ball(.2, .15, .12, 0, .1, d / 2 - .03, lighter(c, .6), n=1)
    g.cyl(.2, .2, .3, 6.05, .2, CHROME, "metal", 8)
    g.rod((.3, 6.05, .2), (.3, 5.2, .2), .035, INK, seg=4)
    g.lathe([(0, 4.95), (.2, 5.0), (.2, 5.14), (.08, 5.26)], .3, 0, .2, GOLD, "metal", 8, b=.02)
    for k in range(3):
        a = k * 2 * PI / 3 + .5
        c, s = math.cos(a), math.sin(a)
        g.tube([(.3 + c * .12, 5.0, .2 + s * .12), (.3 + c * .4, 4.75, .2 + s * .4), (.3 + c * .14, 4.45, .2 + s * .14)], .045, GOLD, "metal", 5, sub=1)
    g.box(2.7, .24, .75, 0, 3.12, 1.35, rgb(58, 56, 70), b=.08, r=(.18, 0, 0))
    g.rod((-.5, 3.2, 1.35), (-.55, 3.58, 1.4), .05, CHROME, "metal", 5)
    g.ball(.32, .32, .32, -.55, 3.66, 1.4, rgb(255, 60, 60), n=2)
    g.cyl(.17, .14, .6, 3.26, 1.38, rgb(80, 220, 120), "glow", 10, (.18, 0, 0))


@piece("DecorJukebox_all", ["clean", "stylish", "luxury"], "Decor", [[25, 0, -18.9]],
       "JukeBody JukeTop JukeArc JukeWindow Record JukeGrill Chrome JukeSelector JukeSide", floor=True, decor="jukebox")
def _(g):
    wood = rgb(150, 56, 44)
    dome = lambda r_: [(-r_, 0), (r_, 0)] + arc(0, 4.4, r_, 0, PI, 14)
    g.box(3.2, .4, 1.9, 0, .2, 0, darker(wood, .4), b=.08)
    g.ext([(x, max(y, .3)) for x, y in dome(1.5)], 1.8, 0, 0, 0, wood, b=.12)
    # light arches up the sides and round the dome
    for k, c in enumerate((rgb(255, 90, 90), rgb(255, 200, 70), rgb(90, 220, 255))):
        r_ = 1.32 - k * .2
        g.tube([(r_, .7 + k * .0, .95), (r_, 4.4, .95)] + [(x, y, .95) for x, y in arc(0, 4.4, r_, 0, PI, 12)[1:]] + [(-r_, .7, .95)], .09, c, "glow", 6)
    g.disc(.8, .06, 0, 4.4, .92, rgb(40, 36, 52), seg=18)
    g.disc(.6, .05, 0, 4.4, .98, INK, seg=16, b=.01)
    g.disc(.2, .05, 0, 4.4, 1.01, rgb(255, 120, 170), seg=10, b=.01)
    g.tube([(.62, 4.85, 1.0), (.66, 4.5, 1.04), (.3, 4.28, 1.05)], .035, CHROME, "metal", 5)
    g.box(1.62, .7, .1, 0, 3.05, .94, rgb(255, 235, 180), "glow", .03)
    for k in range(5):
        g.box(.24, .2, .1, -.6 + k * .3, 2.52, .97, [WHITE, RED][k % 2], b=.03)
    g.box(1.62, 1.5, .06, 0, 1.45, .92, rgb(70, 50, 44), b=.02)
    for k in range(5):
        g.box(.11, 1.55, .1, -.62 + k * .31, 1.45, .97, CHROME, "metal", .03)
    g.box(1.8, .12, .14, 0, 2.27, .96, CHROME, "metal", .04)
    g.box(1.8, .12, .14, 0, .66, .96, CHROME, "metal", .04)
    g.ball(.5, .5, .3, 0, 6.0, .6, GOLD, "metal", 2)
    for s in (-1, 1):
        g.tube([(s * .2, 5.98, .6), (s * .7, 6.0, .6), (s * 1.05, 5.75, .6), (s * .95, 5.55, .6)], .08, GOLD, "metal", 5, sub=2, r2=.04)


@piece("DecorDisco_all", ["stylish", "luxury"], "Decor", [[x, 12.6, -15.5] for x in CHAIRS], "DiscoChain DiscoBall DiscoTile", decor="disco", ao=.2)
def _(g):
    g.rod((0, .9, 0), (0, 2.4, 0), .04, STEEL, "metal", 5)
    g.cyl(.22, .24, y=.9, col=STEEL, mat="metal", seg=10)
    pal = [rgb(225, 232, 245), rgb(200, 214, 236), rgb(255, 214, 240), rgb(206, 240, 250), rgb(245, 246, 255)]
    rng, rows, r_ = np.random.default_rng(7), 9, .88
    for i in range(rows):                                    # flat facets, one tile each
        t0, t1 = PI * i / rows, PI * (i + 1) / rows
        n = max(6, round(18 * math.sin((t0 + t1) / 2)))
        for k in range(n):
            a0, a1 = 2 * PI * (k + .06) / n, 2 * PI * (k + .94) / n
            q = [(math.sin(t) * math.cos(a) * r_, math.cos(t) * r_, math.sin(t) * math.sin(a) * r_) for t, a in ((t0 + .02, a0), (t0 + .02, a1), (t1 - .02, a1), (t1 - .02, a0))]
            nrm = unit(np.mean(q, 0)) + rng.uniform(-.12, .12, 3)
            g.add(q, [nrm] * 4, [(0, 1, 2), (0, 2, 3)], pal[rng.integers(5)], "mirror")
    g.ball(1.68, 1.68, 1.68, 0, 0, 0, rgb(120, 124, 150), "metal", 3)


def fountain(g, lux):
    st = MARBLE if lux else rgb(226, 206, 176)
    trim = GOLD if lux else BRASS
    back = [(-1.4, 2.3), (1.4, 2.3)] + arc(0, 6.9, 1.4, 0, PI, 12)
    g.ext(back, .3, 0, 0, -.15, st, b=.08)
    g.tube([(x * .86, 6.9 + (y - 6.9) * .86 if y > 3 else y + .2, -.32) for x, y in back] + [(-1.2, 2.5, -.32)], .07, trim, "metal", 5)
    if lux:                                                  # emerald niche and a gold hand that pours
        g.ext([(x * .8, max(y * .97 + .1, 3.0)) for x, y in back], .06, 0, 0, -.31, EMERALD, b=.01)
        g.ball(.85, .95, .5, 0, 6.35, -.5, GOLD, "metal", 3)
        for k in range(4):
            g.tube([((k - 1.5) * .22, 6.55, -.6), ((k - 1.5) * .26, 6.5, -.95), ((k - 1.5) * .24, 6.2, -1.1)], .11, GOLD, "metal", 6, sub=1)
        g.tube([(-.4, 6.3, -.5), (-.6, 6.15, -.75), (-.5, 5.95, -.9)], .11, GOLD, "metal", 6, sub=1)
    else:
        g.disc(.42, .2, 0, 6.2, -.38, trim, "metal", 12)
        g.tube([(0, 6.2, -.4), (0, 6.25, -.75), (0, 6.05, -.92)], .12, trim, "metal", 6, sub=2)
    g.box(.2 if not lux else .7, 2.95, .1, 0, 4.5, -.95, rgb(170, 220, 255), "glass", 0)
    for x in ((0,) if not lux else (-.25, 0, .25)):
        g.rod((x, 5.95, -.97), (x, 3.05, -.97), .04, rgb(214, 240, 255), "glass", 5)
    basin = [(1.3, 0), (1.3, .8)] + arc(0, 1.45, 1.3, 0, PI, 12)[0:] + [(-1.3, .8), (-1.3, 0)]
    g.ext([(x, -y) for x, y in basin], .5, 0, 2.4, 0, st, b=.12, r=(PI / 2, 0, 0))
    rim = [(x * .95, 2.85, -(y * .97)) for x, y in basin]
    g.tube(rim, .16, st, "matte", 6)
    if lux:
        g.tube([(x * 1.02, 2.68, z * 1.02) for x, _, z in rim], .06, GOLD, "metal", 5)
    g.ext([(x * .9, -y * .94) for x, y in basin], .05, 0, 2.86, 0, WATER, "glass", 0, (PI / 2, 0, 0))
    g.cyl(.4, .04, 0, 2.9, -.97, rgb(225, 244, 255), "glass", 10, b=0)
    g.lathe([(0, 0), (.7, 0), (.7, .2), (.42, .4), (.36, 1.4), (.62, 2.0), (.9, 2.2)], 0, 0, -.72, st, seg=14)
    if lux:
        for y, r_ in ((.24, .68), (.44, .44), (1.5, .42)):
            g.ring(r_, .06, 0, y, -.72, GOLD, "metal", 14, 5, (PI / 2, 0, 0))
    else:
        g.leaf((1.0, 2.9, -.3), (.6, .5, -.4), .9, .45, .8, rgb(80, 150, 80), k=4)
        g.leaf((1.0, 2.9, -.3), (.2, .8, -.3), .8, .4, .5, rgb(110, 170, 90), k=4)
        for x, z, d in ((-.85, -.4, .5), (-.6, -.25, .36), (.9, -.35, .4)):
            g.ball(d, d * .6, d * .8, x, 2.93, z, rgb(150, 150, 146))


for name, t in (("stone", ["stylish"]), ("marble", LUX)):
    piece("DecorFountain_" + name, t, "Decor", [front(8.6, 0)], "FountainBack FountainArch Spout SpoutPipe Stream Basin BasinRound Water WaterRound Pedestal", floor=True,
          wall=0, decor="fountain")(lambda g, lux=name == "marble": fountain(g, lux))


@piece("DecorPiano_luxury", LUX, "Decor", [[-27, 0, -13, -90]],
       "PianoCase PianoTail PianoLid LidProp Keybed Keys BlackKey GoldTrim PianoLeg Caster PianoBench BenchLeg", floor=True, decor="piano")
def _(g):
    """Keyboard faces +Z; bass side straight, treble side curves in to a narrow tail."""
    blk = rgb(34, 32, 38)
    out = [(-1.8, -1.2), (1.8, -1.2), (1.8, .6), (1.65, 1.3), (1.15, 1.9), (.75, 2.5), (.55, 3.2), (.1, 3.8), (-.6, 4.0), (-1.3, 3.85), (-1.7, 3.4), (-1.8, 2.8)]
    g.ext(out, 1.1, 0, 2.6, 0, blk, b=.1, r=(PI / 2, 0, PI))
    # (x, y) of the outline map to (-x, z = -y) through that rotation, so mirror x here to keep bass on the left
    flat = lambda k, y, sx=1.0: [(-x * k * sx, y, -z * k) for x, z in out]
    g.tube(flat(1.0, 2.1), .07, GOLD, "metal", 5, closed=True)
    g.ext([(x * .92, y * .94) for x, y in out if y > .2] + [(-1.65, .2)], .04, 0, 3.16, 0, rgb(200, 150, 70), "metal", 0, (PI / 2, 0, PI))
    for k in range(9):
        x = -1.3 + k * .3
        g.rod((x, 3.2, -.3), (x * .5 + .35, 3.2, -1.2 - 2.2 * (1 - k / 9)), .018, rgb(240, 220, 160), "metal", 4)
    with g.at(1.8, 3.2, 0, (0, 0, -.62)):                    # lid, hinged on the straight side
        with g.at(-1.8, 0, 0):
            g.ext([(x, y) for x, y in out if y > -.2] + [(-1.8, .2)][:0] + [(-1.8, .1), (1.8, .1)], .1, 0, .05, 0, blk, b=.03, r=(PI / 2, 0, PI))
    g.rod((-1.35, 3.15, -1.2), (-1.0, 4.75, -1.2), .045, GOLD, "metal", 5)
    g.box(3.7, .34, 1.1, 0, 2.28, 1.55, blk, b=.08)
    for s in (-1, 1):
        g.box(.28, .5, 1.1, s * 1.74, 2.52, 1.5, blk, b=.1)
    n = 14
    for k in range(n):
        x = -1.5 + 3.0 * (k + .5) / n
        g.box(3.0 / n - .02, .12, .7, x, 2.5, 1.65, rgb(250, 248, 240), b=.015)
        if k % 7 not in (2, 6) and k < n - 1:
            g.box(.12, .12, .4, x + 1.5 / n, 2.6, 1.5, INK, b=.02)
    g.box(3.2, .5, .12, 0, 2.85, 1.14, blk, b=.03)
    g.box(1.7, 1.0, .08, 0, 3.6, .75, blk, b=.04, r=(-.25, 0, 0))    # music stand and sheets
    for s in (-1, 1):
        g.box(.7, .8, .02, s * .37, 3.62, .82, rgb(252, 250, 240), b=0, r=(-.25, 0, -s * .02))
        for k in range(4):
            g.box(.5, .025, .02, s * .37, 3.36 + k * .15, .87 - k * .04, INK, b=0, r=(-.25, 0, 0))
    for x, z in ((-1.45, .9), (1.45, .9), (.6, -3.2)):
        g.lathe([(0, .16), (.12, .16), (.14, .4), (.3, .9), (.22, 1.3), (.32, 1.9), (.32, 2.1)], x, 0, z, blk, seg=10)
        g.ball(.32, .3, .32, x, .15, z, GOLD, "metal", 2)
        g.ring(.24, .05, x, 1.3, z, GOLD, "metal", 10, 5, (PI / 2, 0, 0))
    g.box(.6, .1, .3, 0, .3, .5, GOLD, "metal", .03)
    for s in (-1, 1):
        g.rod((s * .15, .3, .5), (s * .15, 2.1, .4), .045, GOLD, "metal", 5)
        for z in (-.3, .3):
            g.rod((s * .85, 1.4, 3 + z * 1.0), (s * .95, .05, 3 + z * 1.15), .09, blk, seg=6, r2=.07)
    g.box(2.2, .2, .95, 0, 1.45, 3, blk, b=.05)
    g.pil(2.2, .4, .95, 0, 1.66, 3, RED, n=3, e=5)
    for k in range(3):
        g.ball(.1, .06, .1, (k - 1) * .6, 1.86, 3, GOLD, "metal", 1)


@piece("DecorStatue_luxury", LUX, "Decor", [[27, 0, -13]], "Plinth PlinthTop PlinthFoot Plaque Cuff Wrist Palm Finger Fingertip Thumb Thumbtip", "Plaque", floor=True, decor="statue")
def _(g):
    """The golden glove: palm faces -X, into the room."""
    g.box(3.0, .32, 3.0, 0, .16, 0, GOLD, "metal", .1)
    g.box(2.56, 2.8, 2.56, 0, 1.6, 0, MARBLE, b=.1)
    g.box(3.0, .3, 3.0, 0, 3.15, 0, GOLD, "metal", .1)
    g.box(.08, .84, 1.96, -1.3, 1.8, 0, GOLD, "metal", .03)     # plaque: text plane sits at x = -1.355
    for s in (-1, 1):
        g.box(.05, 1.5, 1.9, 0, 1.6, s * 1.27, EMERALD, b=0, r=(0, PI / 2, 0))
        with g.at(0, 1.6, s * 1.3):
            moulding(g, 2.0, 1.6, 0, 0, 0)
    # cuff, palm and the four chubby fingers of the player's glove
    g.lathe([(0, 3.3), (.72, 3.3), (.86, 3.42), (.86, 3.62), (.72, 3.74), (.6, 4.0), (.55, 4.4)], col=GOLD, mat="metal", seg=16, b=.06)
    g.ring(.8, .13, y=3.98, col=lighter(GOLD, .25), mat="metal", seg=16, side=6, r=(PI / 2, 0, 0))
    g.pil(1.1, 1.9, 1.95, 0, 5.2, 0, GOLD, "metal", 4, 2.8)
    g.pil(.9, 1.0, .9, -.18, 5.0, -.55, GOLD, "metal", 3, 2.3)
    for k, l in enumerate((1.45, 1.75, 1.5)):
        a = (k - 1) * .24
        z = (k - 1) * .6
        root, tip = (0, 5.7, z), (-.05, 5.8 + math.cos(a) * l, z + math.sin(a) * l)
        mid = (.08, 5.8 + math.cos(a) * l * .5, z + math.sin(a) * l * .5)
        g.tube([root, mid, tip], .32, GOLD, "metal", 10, sub=2, r2=.27)
        g.ball(.58, .58, .58, *tip, GOLD, "metal", 2)
    g.tube([(-.1, 4.9, -.6), (-.2, 5.3, -1.2), (-.25, 5.9, -1.6)], .33, GOLD, "metal", 10, sub=2, r2=.27)
    g.ball(.58, .58, .58, -.25, 5.95, -1.62, GOLD, "metal", 2)
    for k in range(5):                                       # laurel at the foot
        for s in (-1, 1):
            a = PI + s * (.25 + k * .28)
            g.leaf((math.cos(a) * 1.15, 3.32, math.sin(a) * 1.15), (math.cos(a + s * 1.2), .5, math.sin(a + s * 1.2)), .6, .28, .3, EMERALD, k=3)


# ------------------------------------------------------------------------------------------------- export
SETS = {"Dump": lambda p: not p["decor"] and p["tiers"] == [1], "Clean": lambda p: not p["decor"] and p["tiers"] == [2],
        "Stylish": lambda p: not p["decor"] and p["tiers"] == [3], "Luxury": lambda p: not p["decor"] and p["tiers"] == [4],
        "Decor": lambda p: p["decor"]}
HEADER = """-- GENERATED by tools/blender/build_props.py. Do not edit. Catalogue of the salon props (the Blender models that replace
-- the Part-built furniture and decor of World, ShopTiers and Decor). Data only; geometry is in the PropData<Set> modules.
--
-- pieces[<Id>_<variant>] = {
--   set      module beside this one with the geometry: MeshData.decode(require(meshes[set])), decoded once per set
--   tiers    shop tiers (Config.SHOP_TIERS index) that show it
--   decor    Config.DECOR id: show it only while workspace.Salon.Decor has a child of that name
--   new      nothing to hide: an addition on a free spot
--   into     which model holds the Parts it stands for: "Chair" / "Station" = workspace.Salon.Chair<k> / Station<k> for the
--            k-th entry of `at`; "Dressing" and "Decor" = workspace.Salon.Dressing / Decor
--   size, center   bounding box in piece space, studs
--   groups   { material, first, last }: triangle range in decoded.tris, one MeshPart each. Build with
--            MeshBuilder.build(decoded, { tris = table.move(decoded.tris, first, last, 1, {}), rigid = true, static = true })
--   at       placements { x, y, z, yaw, pitch, roll, scale }, degrees, trailing zeros (and scale 1) left out:
--            pivot(CFrame.new(x, y, z) * CFrame.fromEulerAnglesYXZ(rad(pitch), rad(yaw), rad(roll))), size times scale
--   hides    names of the Parts it replaces: hide those descendants of `into` whose position lies inside the piece's box
--            (piece space, grown by 0.35); decor pieces hide them wherever they are. Transparency only: Bench keeps its collision, lamps keep their Light.
--   keepText hidden Parts whose SurfaceGui must stay on (the mesh has a blank plate just behind it). Turn off the
--            SurfaceGui of every other hidden Part: its lettering is modelled.
-- }
-- Piece space = the CFrame of the Parts it replaces: Y up, wall pieces face -Z with the wall behind them, floor pieces stand
-- on y = 0. Bench top is y = 0 and riser top y = .7 in Bench space, where the tools stand.
-- Not here: the customer's chair (body model), tools, and the wall art, curtains, rugs and wall trim of the room shells.
-- Materials (also the MeshData tag): matte, metal, glow (Neon), glass (see-through), mirror (reflective). Colours are baked
-- per vertex with soft contact shadows, so leave the part white.
"""


def quantise(C):
    """At most 256 colours: median cut. Returns palette, index per vertex, worst channel error."""
    full, inv = np.unique(np.clip(np.round(C * 255), 0, 255).astype(int), axis=0, return_inverse=True)
    F, boxes = full.astype(float), [np.arange(len(full))]
    while len(boxes) < 256 and np.ptp(F[boxes[0]], axis=0).max() > 0:
        b = boxes.pop(0)                                     # the widest box: halve its longest side
        v = F[b][:, np.ptp(F[b], axis=0).argmax()]
        low = v <= (v.min() + v.max()) / 2
        boxes = sorted(boxes + [b[low], b[~low]], key=lambda i: -np.ptp(F[i], axis=0).max())
    pal = np.round([(F[b].min(0) + F[b].max(0)) / 2 for b in boxes]).astype(int)
    near = ((F[:, None] - pal[None]) ** 2).sum(2).argmin(1)
    return ["#%02X%02X%02X" % tuple(c) for c in pal], near[inv.ravel()], int(np.abs(full - pal[near]).max())


def num(x):
    return ("%.3f" % x).rstrip("0").rstrip(".").replace("-0", "0") if abs(x) < 5e-4 else ("%.3f" % x).rstrip("0").rstrip(".")


def export():
    lines = []
    for sname, pick in SETS.items():
        P, N, C, M, T, nv, nt = [], [], [], [], [], 0, 0
        for name, p in PIECES.items():
            if not pick(p):
                continue
            m = p["mesh"]
            groups = []
            mats = m["M"][m["T"][:, 0]]
            for k in np.unique(mats):
                w = np.where(mats == k)[0]
                groups.append("{%s, %d, %d}" % (json.dumps(MATS[k]), nt + w[0] + 1, nt + w[-1] + 1))
            lo, hi = m["P"].min(0), m["P"].max(0)
            v = lambda a: "{" + ", ".join(num(x) for x in a) + "}"
            f = ["set = %s" % json.dumps("PropData" + sname), "tiers = {%s}" % ", ".join(map(str, p["tiers"]))]
            if p["decor"]:
                f.append("decor = %s" % json.dumps(p["decor"]))
            if p["new"]:
                f.append("new = true")
            f += ["into = %s" % json.dumps(p["into"]), "size = " + v(hi - lo), "center = " + v((hi + lo) / 2),
                  "groups = {%s}" % ", ".join(groups), "at = {%s}" % ", ".join(v(a) for a in p["at"]),
                  "hides = {%s}" % ", ".join(json.dumps(h) for h in p["hides"])]
            if p["text"]:
                f.append("keepText = {%s}" % ", ".join(json.dumps(h) for h in p["text"]))
            lines.append("\t\t%s = { %s }," % (name, ", ".join(f)))
            P.append(m["P"]); N.append(m["N"]); C.append(m["C"]); M.append(m["M"]); T.append(m["T"] + nv)
            nv, nt = nv + len(m["P"]), nt + len(m["T"])
        P, N, C, M, T = map(np.concatenate, (P, N, C, M, T))
        pal, idx, err = quantise(C)
        assert nv < 65536, sname
        size, chunks = mk.write_luau(MESHES, "PropData" + sname, dict(
            positions=P, normals=N, uvs=np.zeros((nv, 2)), color=idx, tag=M, skin_ids=np.zeros((nv, 4), int), skin_w=np.tile([1.0, 0, 0, 0], (nv, 1)),
            tris=T, bones=[("Root", None, (0, 0, 0))], tags=MATS, colors=pal), "build_props.py")
        print("PropData%s: %d verts, %d tris, %d colours (worst error %d/255), %d chars" % (sname, nv, nt, len(pal), err, sum(chunks)))
    with open(os.path.join(MESHES, "PropData.luau"), "w", newline="\n", encoding="utf-8") as fh:
        fh.write(HEADER + "return {\n\tpieces = {\n" + "\n".join(lines) + "\n\t},\n}\n")


def main():
    for name in list(PIECES):
        if ONLY and not any(o in name for o in ONLY):
            del PIECES[name]
            continue
        PIECES[name]["mesh"] = m = PIECES[name].pop("build")()
        assert np.isfinite(m["P"]).all() and np.isfinite(m["N"]).all() and len(m["T"]), name
        print("%-26s %5d tris %5d verts  size %s" % (name, len(m["T"]), len(m["P"]), np.round(m["P"].max(0) - m["P"].min(0), 2)))
    print("TOTAL", len(PIECES), "pieces", sum(len(p["mesh"]["T"]) for p in PIECES.values()), "tris")
    if not ONLY:
        export()
    if ONLY or "--render" in ARGV:
        import render_props
        render_props.sheet(PIECES, os.path.join(OUT, "props.png") if ONLY else os.path.join(mk.ROOT, "design", "maps", "props.png"), rooms=not ONLY)


if __name__ == "__main__":
    main()
