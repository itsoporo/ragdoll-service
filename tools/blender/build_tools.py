"""The held tools of the upgrade ladders, modelled after design/png/20-27 (measurements, grips and moving parts: tool_design.py).

    blender -b --factory-startup -P tools/blender/build_tools.py

Writes src/shared/meshes/ToolData<Set>.luau (one MeshData mesh per ladder) and ToolData.luau (the catalogue; its header is
the contract, src/client/ToolModels.luau the loader). Pictures: python tools/blender/render_tools.py mesh
"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
import tool_design as td
from propkit import Geo, MATS, PI, arc, darker, lighter, rgb
from build_props import MESHES, num, quantise

COL = {k: rgb(*(int(h[i:i + 2], 16) for i in (1, 3, 5))) for k, (h, _, _) in td.PALETTE.items()}
FWD, BACK, FLAT, SIDE = (-PI / 2, 0, 0), (PI / 2, 0, 0), (PI / 2, 0, 0), (0, PI / 2, 0)
# FWD: a lathe's height runs to -Z. BACK: to +Z. FLAT: an outline's (x, y) lies on the ground as (x, z). SIDE: as (-z, y).
BUDGET = 1700
MODELS = {}


class Tool:
    """One Geo per part; t.on("rotor") switches. Colours by palette id bring their material along."""

    def __init__(self):
        self.geo, self.now = {}, "body"

    def on(self, part):
        self.now = part
        return self

    def __getattr__(self, name):
        g = self.geo.setdefault(self.now, Geo())
        f = getattr(g, name)

        def call(*a, col="white", tone=0.0, **kw):
            if name == "lathe":                 # outside = right of the direction of travel: (dh, -dr). Geo guesses it from an area that is
                p = a[0]                        # wrong for open profiles; sliding the profile along the axis makes the guess come out.
                area = sum(q[0] * r[1] - r[0] * q[1] for q, r in zip(p, p[1:]))
                d = p[0][0] - p[-1][0]
                c = 0 if area > 1e-6 else (1e-3 - area) / d
                pos, turn = (list(a[1:4]) + [0, 0, 0])[:3], kw.pop("r", (0, 0, 0))
                with g.at(*pos, r=turn), g.at(0, -c, 0):
                    return call.go([(q[0], q[1] + c) for q in p], col=col, tone=tone, **kw)
            return call.go(*a, col=col, tone=tone, **kw)

        def go(*a, col, tone, **kw):
            c = COL[col]
            return f(*a, col=lighter(c, tone) if tone > 0 else darker(c, -tone), mat=td.PALETTE[col][1], **kw)
        call.go = go
        return f if name == "at" else call


def model(id):
    def deco(f):
        t = Tool()
        f(t)
        MODELS[id] = {}
        for part, g in t.geo.items():           # finish samples faces at a prop's scale: show it the tool four times as big
            g.P = [p * 4 for p in g.P]
            MODELS[id][part] = m = g.finish(ao=.42)
            m["P"] = m["P"] / 4
        return f
    return deco


def post(t, col, foot=None, r=.165):
    """The upright grip of hold_glass: an oval post with three finger grooves."""
    with t.at(0, 0, 0, s=(1, 1, 1.12)):
        t.lathe([(r * 1.08, -.46), (r * .92, -.28), (r * 1.07, -.16), (r * .92, -.04), (r * 1.07, .08), (r * .95, .2), (r * 1.08, .42)], col=col, seg=10, b=0)      # open ends: inside the foot and the machine
    if foot:
        t.box(.42, .15, .48, 0, -.45, 0, col=foot, b=.05)


def band(t, r, w, z, col, y=0.0, x=0.0, seg=14, up=.022):
    """A hoop round a barrel that lies along Z."""
    t.lathe([(r - .02, -w / 2), (r + up, -w / 2), (r + up, w / 2), (r - .02, w / 2)], x, y, z, col=col, seg=seg, r=BACK, b=0)


def star(r, k=.5, n=5, a0=PI / 2):
    return [(r * (1 if i % 2 == 0 else k) * math.cos(a0 + i * PI / n), r * (1 if i % 2 == 0 else k) * math.sin(a0 + i * PI / n)) for i in range(2 * n)]


# ------------------------------------------------------------------------------------------------- sweep
@model("hairbrush")
def _(t):
    t.lathe([(0, -.46), (.17, -.46), (.105, -.34), (.12, -.15), (.142, .1), (.125, .32), (.12, .38)], col="wood", seg=10, r=BACK, b=.02)
    t.lathe([(.12, .37), (.135, .38), (.155, .47), (.13, .57), (.05, .62), (0, .625)], col="coral", seg=10, r=BACK, b=.012)
    t.ring(.085, .028, 0, 0, .69, seg=8, side=5, r=FLAT, col="coral")
    t.pil(.6, .23, 1.0, 0, .03, -.76, n=4, e=2.7, col="wood")
    t.pil(.4, .04, .62, 0, .138, -.76, n=2, e=2.4, col="wood", tone=.3)          # a worn shine on the back
    t.pil(.5, .12, .84, 0, -.06, -.76, n=3, e=2.8, col="coral")
    t.on("bristles")
    for i in range(3):
        for k in range(5):
            x, z = (i - 1) * (.15 if k not in (0, 4) else .11), (k - 2) * .15
            with t.at(x, -.09, -.76 + z, (z * .35, 0, x * .9)):               # splayed a little
                t.lathe([(.045, 0), (.062, -.2)][::-1], col="bristle", tone=-.12, seg=6, b=0)
                t.lathe([(0, -.262), (.05, -.25), (.062, -.2)], col="bristle", tone=.5, seg=6, b=0)


@model("fan")
def _(t):
    t.lathe([(0, -.53), (.2, -.53), (.215, -.43), (.18, -.41)], col="white", seg=12, b=.03)
    t.lathe([(.18, -.42), (.165, -.2), (.165, .05), (.178, .32)], col="sky", seg=12, b=.02)
    t.lathe([(.175, .31), (.205, .32), (.19, .4), (.09, .44), (.08, .52)], col="white", seg=12, b=.02)
    t.cyl(.075, .06, 0, .22, .175, seg=10, r=BACK, b=.02, col="sun")
    t.ring(.46, .062, 0, .92, -.02, seg=22, side=6, col="sky")
    t.lathe([(0, .04), (.12, .04), (.17, .1), (.16, .22), (.1, .31), (0, .33)], 0, .92, 0, col="sky", seg=12, r=BACK, b=.02)
    for k in range(3):
        a = PI / 2 + k * 2 * PI / 3
        t.rod((.14 * math.cos(a), .92 + .14 * math.sin(a), .13), (.45 * math.cos(a), .92 + .45 * math.sin(a), .0), .032, seg=5, col="sky", tone=-.12)
    for k in range(6):                                          # front bars arch over the blades
        a = PI / 2 + k * PI / 3
        c, s = math.cos(a), math.sin(a)
        t.tube([(.44 * c, .92 + .44 * s, -.06), (.3 * c, .92 + .3 * s, -.15), (.06 * c, .92 + .06 * s, -.175)], .02, seg=4, caps=False, col="white")
    t.cyl(.09, .05, 0, .92, -.18, seg=10, r=BACK, b=.02, col="sun")
    t.on("rotor").cyl(.085, .11, 0, .92, -.04, seg=10, r=BACK, b=.02, col="white", tone=-.1)
    petal = [(.05, -.05), (.18, -.13), (.33, -.13), (.385, -.04), (.37, .06), (.28, .1), (.05, .05)]
    for k in range(4):
        with t.at(0, .92, -.03, (0, 0, k * PI / 2 + PI / 4)):
            with t.at(0, 0, 0, (.42, 0, 0)):
                t.ext(petal, .035, col="white" if k % 2 else "sun", b=.012)


@model("leafblower")
def _(t):
    snail = [(-.02 + .42 * math.cos(a), .66 + .42 * math.sin(a)) for a in np.linspace(PI * .42, PI * 1.62, 13)] + [(.5, .36), (.53, .42), (.53, .72), (.48, .78)]
    t.ext(snail, .5, r=SIDE, b=.075, col="amber")
    t.box(.16, .07, .5, 0, 1.075, .03, col="rubber", b=.03)
    for s in (-1, 1):
        t.cyl(.29, .02, s * .247, .66, .02, seg=14, r=(0, 0, PI / 2), b=0, col="ink")
        t.ring(.3, .04, s * .255, .66, .02, seg=16, side=5, r=SIDE, col="rubber")
        for k in (-1, 0, 1):
            t.box(.03, .57 if k == 0 else .5, .035, s * .295, .66, .02 + k * .15, col="rubber", tone=.12, b=0)
    t.lathe([(.23, .46), (.23, .52), (.2, .56), (.2, .62), (.165, .66), (.15, .95)], 0, .56, 0, col="rubber", seg=12, r=(-PI / 2 - .05, 0, 0), b=.02)
    with t.at(0, .518, -1.03, FWD):
        t.box(.32, .24, .3, top=(1.8, .68), col="amber", b=.05)
    t.box(.6, .23, .09, 0, .512, -1.15, col="amber", tone=.12, b=.035)
    t.box(.5, .13, .03, 0, .512, -1.186, col="ink", b=0)
    post(t, "rubber")
    t.box(.48, .25, .58, 0, -.52, .02, col="rubber", b=.06)
    t.box(.495, .075, .595, 0, -.5, .02, col="sun", b=.02)
    t.tube([(0, -.47, -.2), (0, -.46, -.42), (0, -.34, -.53), (0, .1, -.53), (0, .36, -.44)], .065, sub=2, seg=6, col="amber")
    t.on("button").pil(.17, .19, .13, 0, .16, -.185, n=2, e=3, col="red")
    t.on("impeller").cyl(.09, .57, 0, .66, .02, seg=8, r=(0, 0, PI / 2), b=.02, col="steel")
    for s in (-1, 1):
        for k in range(6):
            a = k * PI / 3
            t.box(.02, .19, .08, s * .266, .66 + .17 * math.sin(a), .02 + .17 * math.cos(a), r=(PI / 2 - a + .5 * s, 0, 0), b=0, col="steel")


@model("airblower")
def _(t):
    t.lathe([(.13, -.36), (.2, -.36), (.3, -.3), (.3, .28), (.24, .36), (0, .36)], 0, .58, 0, col="blue", seg=14, r=BACK, b=0)
    band(t, .3, .08, .2, "steel", .58)
    band(t, .3, .08, -.16, "steel", .58)
    band(t, .3, .07, -.29, "glow", .58, up=.03)
    for s in (-1, 1):
        x = s * .185
        t.lathe([(0, -.45), (.09, -.425), (.155, -.34), (.17, -.24), (.17, .16), (.155, .26), (.09, .345), (0, .37)], x, .98, 0, col="red", seg=8, r=BACK, b=.02)
        band(t, .17, .08, -.06, "steel", .98, x, 8)
        t.ball(.13, .13, .13, x, .98, .39, n=1, col="brass")
    t.rod((-.185, .98, .4), (.185, .98, .4), .042, seg=6, col="brass")
    t.rod((0, .98, .4), (0, .98, .5), .035, seg=5, col="brass")
    t.ring(.115, .03, 0, .98, .51, seg=8, side=4, col="brass")
    t.box(.22, .035, .03, 0, .98, .51, b=0, col="brass")
    t.lathe([(.2, -.02), (.235, .02), (.235, .1), (.2, .115), (.19, .085)], 0, .58, .4, col="steel", seg=14, r=(PI / 3, 0, 0), b=0)
    n, up = np.array([0, .5, .866]), np.array([0, .866, -.5])
    c = np.array([0, .58, .4]) + n * .09
    with t.at(*c, r=(-PI / 6, 0, 0)):                          # the dial's own frame: +Z out of the glass
        t.cyl(.19, .012, 0, 0, 0, seg=14, r=BACK, b=0, col="white")
        for k in range(5):
            a = math.radians(-120 + k * 60)
            t.box(.022, .045, .01, .15 * math.sin(a), .15 * math.cos(a), .01, r=(0, 0, -a), b=0, col="red" if k > 3 else "ink")
    post(t, "rubber", "blue")
    t.tube([(0, -.44, -.18), (0, -.44, -.36), (0, -.34, -.49), (0, .05, -.5), (0, .25, -.42), (0, .36, -.3)], .062, sub=2, seg=5, col="sun")
    t.cyl(.09, .08, 0, -.44, -.26, seg=8, r=BACK, b=0, col="brass")
    t.on("needle")
    with t.at(0, .63, .487, (-PI / 6, 0, 0)):
        t.ext([(-.03, -.03), (.03, -.03), (.012, .15), (-.012, .15)], .016, b=0, col="red")
        t.cyl(.035, .03, 0, 0, 0, seg=6, r=BACK, b=0, col="ink")
    t.on("button").pil(.17, .19, .13, 0, .16, -.185, n=2, e=3, col="red")
    bell = [(.17, .31), (.17, .5), (.2, .6), (.27, .72), (.36, .82), (.4, .87)]
    t.on("nozzle").lathe(bell, 0, .58, 0, col="steel", seg=14, r=FWD, b=.02)
    t.lathe([(.37, .885), (.17, .66), (.0, .62)], 0, .58, 0, col="ink", seg=14, r=FWD, b=0)
    t.ring(.4, .05, 0, .58, -.9, seg=14, side=4, col="sun")


# ------------------------------------------------------------------------------------------------- cut
@model("safetyscissors")
def _(t):
    t.ext(star(.125, .55), .05, 0, .1, -.16, r=FLAT, b=.018, col="sun")
    t.cyl(.05, .1, 0, .06, -.16, seg=8, b=0, col="sun")
    for s, part, col in ((1, "bladeA", "red"), (-1, "bladeB", "blue")):
        y = -s * .037
        t.on(part).ring(.185, .072, s * .25, 0, .3, seg=14, side=7, r=FLAT, ry=.2, col=col)
        t.tube([(s * .17, 0, .17), (s * .08, y * .4, .0), (0, y, -.16)], .066, sub=2, seg=7, col=col)
        blade = [(-.1, -.1), (-.107, -.56)] + [(.107 * math.cos(a), -.6 - .107 * math.sin(a)) for a in np.linspace(PI * .9, PI * .1, 7)] + [(.107, -.56), (.1, -.1), (0, -.03)]
        t.ext(blade, .072, 0, y, 0, r=FLAT, b=.022, col=col)
        t.box(.035, .05, .4, -s * .1, y, -.4, b=.01, col="steel")            # the only metal: a blunt edge strip


@model("kitchenscissors")
def _(t):
    t.cyl(.085, .06, 0, .075, -.2, seg=10, b=.015, col="steel")
    t.box(.12, .02, .03, 0, .105, -.2, b=0, col="ink", r=(0, .6, 0))
    for s, part in ((1, "bladeA"), (-1, "bladeB")):
        y, ln, big = -s * .032, .2 if s > 0 else .31, s < 0
        cz = .22 + ln * .8
        t.on(part).ring(.17, .068, s * .235, 0, cz, seg=16 if big else 14, side=7, r=FLAT, ry=ln, col="rubber")
        t.ring(.118, .034, s * .235, .035, cz, seg=14 if big else 12, side=5, r=FLAT, ry=ln - .05, col="red")
        t.tube([(s * .17, 0, cz - ln * .86), (s * .09, y * .4, .02), (s * .02, y, -.2)], .072, sub=2, seg=7, r2=.06, col="rubber")
        # shut, both blades share one outline; only half A has the saw
        edge = [(-.105, -.24)] + [(-.105 + (.03 if k % 2 else 0), -.3 - k * .042) for k in range(12)] if s > 0 else [(-.1, -.24), (-.09, -.6)]
        t.ext([(x * s, z) for x, z in edge + [(-.045, -.88), (.02, -1.02), (.055, -.98), (.1, -.72), (.115, -.3), (.07, -.14), (-.05, -.14)]], .05, 0, y, 0, r=FLAT, b=.014, col="steel")
        jaw = [(.075, -.1), (.02, -.05), (.05, -.015), (.02, .02), (.05, .055), (.02, .09), (.09, .14), (.13, .06)]
        t.ext([(x * s, z) for x, z in jaw], .07, 0, 0, 0, r=FLAT, b=.012, col="steel")


@model("handtrimmer")
def _(t):
    def comb(w, n, back, root, tip, slim):
        p = w / (n - .5)
        out = [(-w / 2, back), (-w / 2, tip)]
        for k in range(n):
            x = -w / 2 + k * p
            out += [(x + .005, tip), (x + p * slim, tip), (x + p * .62, root), (x + p * .9, root)] if k < n - 1 else [(x + .005, tip), (w / 2, tip)]
        return out[:1] + out[2:] + [(w / 2, back)]
    t.ext(comb(.54, 7, -.6, -.78, -.945, .42), .05, 0, -.05, 0, r=FLAT, b=.012, col="steel")
    t.ext([(-.27, -.62), (-.14, -.44), (-.1, -.3), (.1, -.3), (.14, -.44), (.27, -.62)], .055, 0, -.05, 0, r=FLAT, b=.012, col="steel", tone=-.08)
    t.cyl(.095, .08, 0, .055, -.48, seg=10, b=.02, col="brass")
    for s in (-1, 1):                                          # wing nut
        with t.at(s * .1, .115, -.48 + s * .05, (0, -.45, s * .35)):
            t.pil(.17, .13, .05, n=2, e=2.6, col="brass")
    t.tube([(-.02, -.01, -.42), (-.13, 0, -.27), (-.16, 0, -.12)], .06, sub=2, seg=7, col="steel")
    t.tube([(-.155, 0, -.2), (-.18, 0, .08), (-.16, 0, .42)], .09, sub=3, seg=8, col="green")
    t.tube([(-.16, 0, .4), (-.155, 0, .52), (-.2, 0, .62), (-.29, 0, .6)], .042, sub=2, seg=6, col="steel")
    t.on("cutter").ext(comb(.45, 6, -.57, -.76, -.885, .42), .042, 0, .005, 0, r=FLAT, b=.01, col="steel", tone=.35)
    t.on("lever").tube([(.0, .02, -.44), (.13, .01, -.27), (.19, 0, -.12)], .06, sub=2, seg=7, col="steel")
    t.tube([(.18, 0, -.2), (.25, 0, .08), (.285, 0, .42)], .09, sub=3, seg=8, col="green")
    t.tube([(.285, 0, .4), (.3, 0, .5), (.3, 0, .55)], .042, seg=6, col="steel")
    t.on("spring").tube([(-.13, 0, -.02), (-.04, 0, .1), (.03, 0, .16), (.09, 0, .1), (.17, 0, -.02)], .028, sub=3, seg=6, col="brass")


# ------------------------------------------------------------------------------------------------- skin
def whip(t, r0, y0, h, turns, col, rad=.1, n=26, cx=0.0, cz=0.0):
    """Soft-serve: a tube winding up to a point."""
    pts = []
    for i in range(n):
        u = i / (n - 1)
        a, r = u * turns * 2 * PI, r0 * (1 - u) ** .8
        pts.append((cx + r * math.cos(a), y0 + h * u, cz + r * math.sin(a)))
    t.tube(pts, rad, seg=6, r2=rad * .25, col=col)


def label(t, r, w, h, y, shape, col):
    """A card on the wall of a jar, turned to the stylist and to the icon camera."""
    a = PI / 4
    n = np.array([math.sin(a), 0, math.cos(a)])
    k = .05
    card = [(x * (w / 2 - k) + k * math.cos(q), z * (h / 2 - k) + k * math.sin(q)) for x, z, q0 in ((1, 1, 0), (-1, 1, PI / 2), (-1, -1, PI), (1, -1, 1.5 * PI)) for q in (q0, q0 + PI / 2)]
    p = n * (r - .008)
    t.ext(card, .05, p[0], y, p[2], r=(0, a, 0), b=.015, col="white")
    p = n * (r + .022)
    t.ext(shape, .02, p[0], y, p[2], r=(0, a, 0), b=.005, col=col)


HEART = [(0, -.075), (.062, -.01), (.07, .03), (.05, .06), (.022, .06), (0, .035), (-.022, .06), (-.05, .06), (-.07, .03), (-.062, -.01)]
LEAF = [(0, -.085), (.05, -.04), (.062, .01), (.035, .06), (0, .09), (-.035, .06), (-.062, .01), (-.05, -.04)]


@model("creamjar")
def _(t):
    t.lathe([(0, 0), (.27, 0), (.33, .05), (.345, .17), (.32, .29), (.29, .33)], col="blush", seg=16, b=.03)
    t.lathe([(.27, .32), (.305, .32), (.305, .4), (.27, .41), (.0, .4)], col="white", seg=16, b=.018)
    label(t, .345, .3, .19, .17, HEART, "pink")
    whip(t, .17, .42, .26, 2.6, "cream")
    t.lathe([(0, .42), (.24, .42), (.18, .5), (0, .52)], col="cream", seg=10, b=.02)
    with t.at(-.445, .325, -.05, (0, 0, PI / 2 - .12)):             # leaning
        t.lathe([(0, -.05), (.3, -.05), (.33, -.02), (.33, .05), (.28, .07), (0, .07)], col="sky", seg=16, b=.02)
        t.ring(.2, .018, 0, .07, 0, seg=12, side=4, r=FLAT, col="white")


@model("creamdollop")
def _(t):
    t.pil(.26, .17, .3, .02, -.05, -.15, n=3, e=2.2, col="cream")
    t.pil(.2, .15, .2, -.05, -.05, -.01, n=2, e=2.2, col="cream")
    t.lathe([(.09, 0), (.075, .07), (.03, .13), (0, .15)], 0, -.03, -.24, col="cream", seg=8, r=(-.9, 0, 0), b=.02)


@model("maskspreader")
def _(t):
    t.lathe([(0, .57), (.06, .56), (.1, .49), (.075, .4), (.088, .2), (.07, -.05), (.066, -.4)][::-1], col="wood", seg=10, r=BACK, b=.02)
    for z in (.3, .05):                                        # bamboo knuckles
        band(t, .083 if z > .1 else .077, .03, z, "wood", seg=10, up=.016)
    t.lathe([(.05, -.52), (.095, -.51), (.1, -.38), (.05, -.37)], col="white", seg=10, r=BACK, b=.02)
    paddle = [(-.07, -.48), (-.1, -.55), (-.175, -.66), (-.18, -.82), (-.14, -.92), (-.06, -.955), (.06, -.945), (.14, -.89), (.18, -.8), (.175, -.66), (.1, -.55), (.07, -.48)]
    t.ext(paddle, .06, r=FLAT, b=.022, col="pink")
    t.on("clay").pil(.31, .13, .3, 0, .045, -.77, n=4, e=2.5, col="clay")
    t.tube([(-.09, .1, -.68), (.08, .115, -.72), (-.07, .115, -.79), (.05, .105, -.84)], .035, sub=3, seg=5, r2=.02, col="clay", tone=.18)


@model("masktub")
def _(t):
    t.lathe([(0, 0), (.32, 0), (.34, .06), (.4, .1), (.405, .38)], col="stone", seg=16, b=.03)
    t.lathe([(.39, .38), (.44, .39), (.44, .45), (.4, .47), (.36, .44)], col="white", seg=16, b=.018)
    label(t, .4, .34, .22, .245, LEAF, "clay")
    t.lathe([(.37, .43), (.3, .455), (0, .47)], col="clay", seg=14, b=0)
    whip(t, .24, .46, .05, 2.0, "clay", rad=.05, n=20)
    with t.at(-.5, .39, -.05, (0, 0, PI / 2 - .1)):
        t.lathe([(0, -.04), (.38, -.04), (.39, .0), (.36, .05), (.1, .065), (.06, .1), (.09, .15), (0, .17)], col="wood", seg=16, b=.015)


@model("tweezers")
def _(t):
    t.pil(.17, .25, .26, 0, 0, .52, n=3, e=3.2, col="steel")
    for s, n in ((1, "A"), (-1, "B")):
        t.on("prong" + n)
        with t.at(0, 0, 0, (0, 0, PI / 2)):                        # local x is up, local y is -X: a thin strap standing on its edge
            t.tube([(0, -s * .05, .5), (0, -s * .1, .34), (0, -s * .135, .1), (0, -s * .13, -.12)], .11, sub=2, seg=8, r2=.13, flat=.28, col="pink")
            t.tube([(0, -s * .13, -.12), (0, -s * .105, -.32), (0, -s * .06, -.55)], .13, sub=2, seg=8, r2=.085, flat=.28, col="pink")
        for k in range(4):
            t.box(.03, .17, .035, s * .163, 0, .08 - k * .075, b=.008, col="white")
        tip = [(.5, -.082), (.72, -.075), (.93, -.05), (.86, .045), (.72, .066), (.5, .082)]      # cut at a slant
        with t.at(s * .045, 0, -.7, (0, s * .13, 0)):
            t.ext([(u - .7, y) for u, y in tip], .05, r=SIDE, b=.012, col="steel")


@model("skinvac")
def _(t):
    cy = .62
    t.lathe([(.3, -.3), (.36, -.24), (.385, 0), (.36, .24), (.3, .28)], 0, cy, 0, col="pearl", seg=16, r=BACK, b=0)
    band(t, .35, .07, .24, "gold", cy, seg=16, up=.035)
    band(t, .35, .06, -.25, "gold", cy, seg=16, up=.035)
    t.lathe([(.32, .25), (.33, .37), (.315, .5), (.25, .63), (.14, .715), (0, .74)], 0, cy, 0, col="clear", seg=14, r=BACK, b=.02)
    t.cyl(.3, .02, 0, cy, .27, seg=12, r=BACK, b=0, col="ink")
    t.box(.2, .06, .36, 0, .985, 0, col="pink", b=.025)
    for k in range(3):
        t.box(.12, .05, .08, 0, 1.02, -.12 + k * .12, col="glow", b=0)
    post(t, "pink", "pearl")
    path = np.array([(0, -.44, -.2), (0, -.44, -.31), (0, -.4, -.4), (0, -.31, -.47), (0, -.2, -.49), (0, -.09, -.49), (0, .02, -.47), (0, .12, -.43), (0, .21, -.36), (0, .28, -.28)])
    t.tube(path, .075, seg=5, caps=False, col="rubber")
    for p, q, w in zip(path, path[1:], path[2:]):              # ribs
        d = (w - p) / np.linalg.norm(w - p) * .024
        t.tube([q - d, q + d], .105, seg=5, col="rubber", tone=.1)
    t.on("button").pil(.17, .19, .13, 0, .16, -.185, n=2, e=3, col="gold")
    t.on("swirl").tube([(.05 * k * math.cos(k * 1.1), cy + .05 * k * math.sin(k * 1.1), .62 - k * .06) for k in range(6)], .035, sub=2, seg=4, r2=.085, col="pink")
    t.ball(.14, .14, .14, -.17, cy + .08, .46, n=1, col="clay")
    t.ball(.11, .11, .11, .13, cy - .16, .5, n=1, col="cream")
    t.on("turret").lathe([(.33, .3), (.41, .33), (.41, .43), (.3, .47), (0, .47)], 0, cy, 0, col="pink", seg=15, r=FWD, b=0)
    t.lathe([(.09, .46), (.09, .51), (.05, .55), (0, .56)], 0, cy, 0, col="gold", seg=7, r=FWD, b=0)
    y = .85                                                    # the big suction cup, the tip
    t.lathe([(.16, .44), (.15, .56), (.115, .62), (.115, .67)], 0, y, 0, col="pearl", seg=8, r=FWD, b=.02)
    t.ring(.125, .04, 0, y, -.645, seg=8, side=4, col="glow")
    t.lathe([(.11, .66), (.12, .72), (.2, .8), (.255, .9), (.25, .945), (.215, .945), (.16, .84), (.0, .78)], 0, y, 0, col="clear", seg=12, r=FWD, b=0)
    x, y = .2, .505
    t.lathe([(.07, .45), (.07, .57), (.15, .59), (.16, .65), (.12, .7), (0, .71)], x, y, 0, col="clay", seg=9, r=FWD, b=0)
    t.lathe([(.13, .45), (.12, .56), (.06, .6)], -x, y, 0, col="sky", seg=8, r=FWD, b=0)
    t.lathe([(.06, .58), (.045, .68), (.02, .71), (0, .71)], -x, y, 0, col="cream", seg=7, r=FWD, b=0)


# ------------------------------------------------------------------------------------------------- export
SETS = {"Sweep": "sweep", "Cut": "cut", "Skin": "skin"}
HEADER = """-- GENERATED by tools/blender/build_tools.py. Do not edit. Catalogue of the upgrade-ladder tools; geometry is in ToolData<Set>.
-- Build and move them with client/ToolModels. Sheets: design/png/20-30.
--
-- Tool space, as in client/Tools: studs, origin in the fist, working end to -Z, +Y up. Angles in degrees.
-- tools[id] = {
--   set      module beside this one with the geometry (MeshData format 1); ladder, tier, name
--   pose     Hands pose; grip = {position xyz, look xyz, up xyz}: CFrame.lookAlong(position, look, up) in the hand's grip frame
--   tip      the working point: brush tufts, nozzle mouth, blade ends, suction cup; gap = suggested hover distance from the surface
--   rest     {x, y, z, rx, ry, rz}: CFrame on the bench spot; icon = direction from the model to its icon camera
--   held     (creamjar) id of the model that goes into the hand while this one stays on the bench
--   bench    (maskspreader) id of a model that stays on the bench beside this one
--   size, center   bounding box in the resting pose
--   parts[name] = { groups = {{material, first, last}, ...} triangle ranges of the set, one MeshPart each;
--            moving parts also: kind "turn" (degrees) | "slide" (studs), at = pivot, axis, range = {value at 0, value at 1},
--            rest = amount it is shown at }. "body" is what does not move. The geometry is stored at value 0 degrees / 0 studs.
--   fallback { {part, shape, size xyz, position xyz, rotation xyz (CFrame.Angles), hex, material}, ... }: plain Parts, same part names
-- }
-- Materials: matte, metal, glow (Neon), glass (see-through). Colours are baked per vertex, so leave the part white.
"""


def vec(a):
    return "{" + ", ".join(num(float(x)) for x in a) + "}"


def shown(t, part, P):
    from render_tools import moved
    m = t["parts"].get(part)
    return moved(P, m, m.get("rest", 0)) if m else P


def main():
    lines, bad, sets = [], [], {}
    for sname, ladder in SETS.items():
        P, N, C, M, T, nv, nt = [], [], [], [], [], 0, 0
        for id, t in td.TOOLS.items():
            if t["ladder"] != ladder:
                continue
            assert set(MODELS[id]) == {"body"} | set(t["parts"]), (id, set(MODELS[id]), set(t["parts"]))
            parts, count, box = [], 0, []
            for name, m in sorted(MODELS[id].items(), key=lambda kv: (kv[0] != "body", kv[0])):
                mats = m["M"][m["T"][:, 0]]
                groups = []
                for k in np.unique(mats):
                    w = np.where(mats == k)[0]
                    groups.append("{%s, %d, %d}" % (json.dumps(MATS[k]), nt + w[0] + 1, nt + w[-1] + 1))
                f = ["groups = {%s}" % ", ".join(groups)]
                if name in t["parts"]:
                    p = t["parts"][name]
                    f += ["kind = %s" % json.dumps(p["kind"]), "at = " + vec(p["at"]), "axis = " + vec(np.array(p["axis"]) / np.linalg.norm(p["axis"])), "range = " + vec(p["range"]), "rest = " + num(p.get("rest", 0))]
                parts.append("\t\t\t\t%s = { %s }," % (name, ", ".join(f)))
                box.append(shown(t, name, m["P"]))
                P.append(m["P"]); N.append(m["N"]); C.append(m["C"]); M.append(m["M"]); T.append(m["T"] + nv)
                nv, nt, count = nv + len(m["P"]), nt + len(m["T"]), count + len(m["T"])
            box = np.concatenate(box)
            lo, hi = box.min(0), box.max(0)
            draws = sum(len(np.unique(m["M"])) for m in MODELS[id].values())
            # the mesh has to be the thing on the sheet: same box as the blockout, and cheap
            from render_tools import corners
            sheet = np.concatenate([shown(t, td.part_of(t, p["piece"]), corners(p)) for p in t["prims"]])
            off = max(np.abs(sheet.min(0) - lo).max(), np.abs(sheet.max(0) - hi).max())
            print("%-16s %5d tris  %d MeshParts  size %s  off the sheet by %.2f" % (id, count, draws, np.round(hi - lo, 2), off))
            if count > BUDGET or off >= .13:
                bad.append(id)
                print({k: len(m["T"]) for k, m in MODELS[id].items()})
            assert np.isfinite(np.concatenate([m["N"] for m in MODELS[id].values()])).all(), id
            f = ["set = %s" % json.dumps("ToolData" + sname), "ladder = %s" % json.dumps(ladder), "tier = %d" % t["tier"], "name = %s" % json.dumps(t["name"])]
            f += ["pose = %s" % json.dumps(t["pose"])] if t["pose"] else []
            f += ["grip = " + vec([x for v in t["grip"] for x in v])] if t["grip"] else []
            f += ["tip = " + vec(t["tip"]), "gap = " + num(t["gap"]), "rest = " + vec(t["rest"]), "icon = " + vec(t["icon"])]
            f += ["%s = %s" % (k, json.dumps(t[k])) for k in ("held", "bench") if t[k]]
            f += ["size = " + vec(hi - lo), "center = " + vec((lo + hi) / 2)]
            fb = ["{%s, %s, %s, %s, %s, %s, %s}" % (json.dumps(td.part_of(t, p["piece"])), json.dumps(p["shape"]), ", ".join(map(num, p["size"])), ", ".join(map(num, p["at"])),
                                                    ", ".join(num(math.degrees(a)) for a in p["r"]), json.dumps(td.PALETTE[p["col"]][0]), json.dumps(td.PALETTE[p["col"]][1])) for p in t["prims"]]
            lines.append("\t\t%s = {\n\t\t\t%s,\n\t\t\tparts = {\n%s\n\t\t\t},\n\t\t\tfallback = {\n\t\t\t\t%s,\n\t\t\t},\n\t\t}," % (id, ", ".join(f), "\n".join(parts), ",\n\t\t\t\t".join(", ".join(fb[i:i + 3]) for i in range(0, len(fb), 3))))
        P, N, C, M, T = map(np.concatenate, (P, N, C, M, T))
        sets[sname] = P, N, C, M, T
    assert not bad, bad
    for sname, (P, N, C, M, T) in sets.items():                # nothing is written unless every tool passed
        pal, idx, err = quantise(C)
        size, chunks = mk.write_luau(MESHES, "ToolData" + sname, dict(
            positions=P, normals=N, uvs=np.zeros((len(P), 2)), color=idx, tag=M, skin_ids=np.zeros((len(P), 4), int), skin_w=np.tile([1.0, 0, 0, 0], (len(P), 1)),
            tris=T, bones=[("Root", None, (0, 0, 0))], tags=MATS, colors=pal), "build_tools.py")
        print("ToolData%s: %d verts, %d tris, %d colours (worst error %d/255), %d chars" % (sname, len(P), len(T), len(pal), err, sum(chunks)))
    with open(os.path.join(MESHES, "ToolData.luau"), "w", newline="\n", encoding="utf-8") as fh:
        fh.write(HEADER + "return {\n\ttools = {\n" + "\n".join(lines) + "\n\t},\n}\n")


main()
