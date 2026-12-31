"""Every picture of the catalogue as a little 3D set, rendered to flat passes that ink.py turns into a drawing. Run by make.py:
blender -b -P tools/art/draw.py -- <out dir> [id ...]

Units are the game's studs; things face -Z, so +X is the picture's left. The names are the item ids of Shared.Config.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from figures import *            # noqa: F401,F403,E402
from scene import Stage, render  # noqa: E402

ITEMS = {}
C = {k: hexc(v) for k, v in dict(
    white="#F7F4EE", cream="#F1E3C6", steel="#C9D2DE", dark="#3B3550", black="#2E2A3A", teal="#2FB3A6", yellow="#FFC83D", orange="#FF8A3D", red="#E2433F", pink="#FF7FB0",
    blue="#3F8FE0", sky="#A9DCF5", green="#63B94E", mint="#8FD694", wood="#C98B4E", brown="#8A5630", gold="#F2B632", purple="#9A7BFF", paper="#FBF3DC", glass="#CFEFFA").items()}


def item(**view):
    def keep(f):
        ITEMS[f.__name__] = (f, view)
        return f
    return keep


def portrait(lo=0.95, hi=4.6, half=1.3, **view):
    """A bust: the frame cuts it off at the bottom."""
    return item(**{**dict(box=((-half, lo, -0.6), (half, hi, 0.6)), fill=0.96, floor=False, el=2), **view})


# ------------------------------------------------------------------------------------------------------------------------ tools
def clippings(g, where, s=1.0, col="#3A2A24"):
    """Bits of hair in the air."""
    for i, (x, y) in enumerate(where):
        k = 1 if i % 2 else -1
        g.tube([(x, y, -1.5), (x - 0.1 * s, y + 0.07 * s * k, -1.5), (x - 0.22 * s, y + 0.02 * s, -1.5)], 0.028 * s, hexc(col), seg=6, sub=3)


def wind(g, y, x0, x1, curl=0.22, col="sky"):
    """A gust from x0 to x1 (+X = the picture's left), its end curled up."""
    turn = [(x1 + math.copysign(curl, x1 - x0) * math.sin(a), y + curl * (1 - math.cos(a)), -2) for a in np.linspace(0, 4.4, 9)]
    g.tube([(x0, y, -2), ((x0 + x1) / 2, y - 0.06, -2)] + turn, 0.055, C[col], seg=8, sub=2)


def scissors(g, a=16):
    for s in (-1, 1):
        with g.at(r=(0, 0, math.radians(a * s))):
            g.ext([(-0.13, -0.5), (0.13, -0.5), (0.15 if s > 0 else 0.03, 1.2), (0, 2.1), (-0.15 if s < 0 else -0.03, 1.2)], 0.07, z=0.04 * s, col=C["steel"], mat="metal", b=0.02)
            g.tube([(0, -0.4, 0), (-0.10 * s, -0.8, 0), (-0.2 * s, -1.0, 0)], 0.10, C["orange"], seg=8, sub=3)
            g.ring(0.38, 0.11, x=-0.24 * s, y=-1.36, col=C["orange"], seg=20, side=8, ry=0.46)
    g.disc(0.12, 0.2, col=C["gold"], mat="metal")


def towel(g, w=2.3, d=1.5):
    """Folded, blue stripes."""
    for i in range(3):
        g.pil(w, 0.34, d, y=0.17 + i * 0.3, col=C["white"], n=6, e=7)
        for x in (-0.72, -0.5, 0.62):
            g.pil(0.07 if x == -0.5 else 0.13, 0.355, d + 0.02, x=x, y=0.17 + i * 0.3, col=C["blue"], n=6, e=7)


def pump(g):
    """The foam bottle."""
    g.lathe([(0, 0), (0.62, 0), (0.7, 0.12), (0.7, 1.5), (0.6, 1.75), (0.3, 1.9), (0.3, 2.0), (0, 2.0)], col=C["pink"], seg=28)
    g.lathe([(0.705, 0.5), (0.72, 0.5), (0.72, 1.25), (0.705, 1.25)], col=C["white"], seg=28, b=0)
    g.ball(0.34, 0.34, 0.05, y=0.88, z=-0.72, col=C["sky"], n=3)
    g.cyl(0.34, 0.22, y=2.1, col=C["white"], seg=20)
    g.cyl(0.1, 0.3, y=2.32, col=C["white"], seg=12)
    g.pil(0.62, 0.26, 0.42, y=2.52, col=C["white"], n=4, e=4)
    g.tube([(0.2, 2.52, 0), (0.62, 2.52, 0), (0.76, 2.38, 0)], 0.10, C["white"], seg=10, sub=3)


def foam(g, x, y, z, r, seed=1):
    q = np.random.default_rng(seed)
    for i in range(9):
        a, k = i * 2.4, r * (0.25 + 0.08 * i)
        g.ball(r * q.uniform(0.75, 1.15), x=x + math.cos(a) * k, y=y + abs(math.sin(a * 1.3)) * r * 0.45, z=z + math.sin(a) * k * 0.6, col=np.ones(3), n=4)


def brush(g, stick, hair, w=0.42, metal="gold"):
    """Upright, hair on top."""
    g.lathe([(0, -1.6), (0.07, -1.58), (0.12, -0.9), (0.09, 0.0), (0.12, 0.3), (0, 0.3)], col=stick, seg=14)
    g.cyl(0.15, 0.42, y=0.42, col=C[metal], mat="metal", seg=16, r2=0.19)
    g.lathe([(0, 0.6), (0.18, 0.62), (w * 0.72, 1.0), (w * 0.6, 1.35), (0, 1.55)], col=hair, seg=18)


# ------------------------------------------------------------------------------------------------------------------------- cuts
@portrait(0.95, 4.7, 1.6, az=-14, roll=-3, shift=(-0.07, 0))
def starter(st):
    person(st, "buzz", [cropped(-30, 0, 0.05)], "#3FA7A0")
    tool(st, "safetyscissors", (-1.36, 2.45, -1.8), -75, 1.45)
    g = Geo()
    clippings(g, ((-0.6, 4.5), (-1.0, 4.65), (-1.5, 4.4), (-0.95, 4.25)))
    st.geo(g)


@item(floor=False, fill=0.88)
def kitchen(st):
    tool(st, "kitchenscissors", roll=-32)
    g = Geo()
    clippings(g, ((-1.55, 1.1), (-1.5, 0.5), (-0.95, 0.1), (-1.9, 0.75)), 1.6)
    star(g, 1.1, 1.25, 0.34)
    st.geo(g)


@item(floor=False, fill=0.90)
def spray(st):
    g = Geo()
    with g.at(0.35, -1.3, 0, r=(0, 0, 0.12)):
        g.lathe([(0, 0), (0.62, 0), (0.7, 0.1), (0.7, 1.2), (0.62, 1.5), (0.3, 1.75), (0.28, 1.95), (0, 1.95)], col=C["sky"], mat="glass", seg=28)
        g.lathe([(0, 0.06), (0.60, 0.06), (0.64, 0.14), (0.64, 0.95), (0, 0.95)], col=C["blue"], seg=28)
        g.cyl(0.34, 0.2, y=1.98, col=C["orange"], seg=20)
        g.pil(1.25, 0.46, 0.5, x=0.2, y=2.32, col=C["orange"], n=4, e=4)
        g.cyl(0.13, 0.2, x=0.9, y=2.36, r=(0, 0, PI / 2), col=C["white"], seg=14)
        g.tube([(0.42, 2.15, 0), (0.58, 1.9, 0), (0.52, 1.62, 0)], 0.09, C["white"], seg=10, sub=3)
    for i, (x, y) in enumerate(((1.75, 1.3), (2.1, 1.6), (2.15, 1.05), (2.5, 1.35), (2.55, 0.8), (2.6, 1.85))):      # psst
        g.ball(0.26 - 0.03 * (i % 3), x=x, y=y, z=-0.4, col=C["sky"], n=4)
    st.geo(g)


@item(floor=False, fill=0.88)
def handtrim(st):
    tool(st, "barberscissors", roll=-32)
    g = Geo()
    clippings(g, ((-1.35, 1.3), (-1.5, 0.75), (0.75, 1.45)), 1.6)
    for s in (-1, 1):                                           # snip, snip
        for r in (0.30, 0.52):
            a = -0.55 + (0 if s > 0 else PI)
            g.ring(r, 0.04, x=0.25 + 0.75 * s, y=-0.6, z=-2, col=C["orange"], seg=10, a0=a - 0.2, a1=a + 1.2)
    st.geo(g)


@item(floor=False, fill=0.90)
def clippers(st):
    tool(st, "proscissors", roll=-32)
    g = Geo()
    clippings(g, ((-1.75, 1.3), (-1.9, 0.75), (0.75, 1.75)), 1.6)
    for s in (-1, 1):                                           # snip, snip
        for r in (0.30, 0.52):
            a = -0.5 + (0 if s > 0 else PI)
            g.ring(r, 0.04, x=-0.35 + 0.7 * s, y=0.55 + 0.45 * s, z=-2, col=C["purple"], seg=10, a0=a + 0.4, a1=a + 1.6)
    st.geo(g)


@portrait(0.95, 4.75, az=-16, roll=3)
def taper(st):
    person(st, "taper", [cropped(6, 44, 0.05)], "#5B6BD8")
    k = Locks(st, "taper", 3)
    for i, z in enumerate(np.linspace(0.75, -0.72, 9)):         # from a parting on the picture's left, over the top to the right
        lift = 0.20 + 0.18 * smooth(-z, -0.3, 0.7)
        k.lock([k.top(0.52, z, -0.02), k.top(0.22, z - 0.10, lift), k.top(-0.32, z - 0.06, lift + 0.05), k.top(-0.74, z + 0.10, 0.10), k.on(38, -88 + z * 40, 0.02)], 0.40, 0.26, (0, 0.2, -0.14)[i % 3])
    for i, z in enumerate(np.linspace(0.6, -0.55, 6)):
        k.lock([k.top(0.55, z, 0.0), k.top(0.76, z + 0.05, 0.05), k.on(34, 88 - z * 40, 0.02)], 0.30, 0.14, (0.1, -0.1)[i % 2])


@portrait(0.95, 5.35, 1.4, az=16)
def highfade(st):
    person(st, "highfade", [cropped(44, 60, 0.03)], "#FFB53F")
    k = Locks(st, "highfade", 5)
    for x in np.linspace(-0.76, 0.76, 7):                       # curls from the skull up to a flat top
        for z in np.linspace(-0.66, 0.62, 6):
            y = k.top(x, z, 0.0)[1]
            for y in np.linspace(max(y, 3.78), 4.95 - 0.12 * abs(x), 5):
                k.curl(np.array([x * (0.94 + 0.10 * (y - 3.9)), y, z]) + k.r.uniform(-0.05, 0.05, 3), k.r.uniform(0.27, 0.40), k.r.choice([0.55, 0.2, 0.0, 0.9]))


@portrait(1.0, 5.5, 1.4, az=-22, el=0, roll=-3)
def mohawk(st):
    person(st, "mohawk", [cropped(56, 70, 0.03)], "#3B3550")
    k = Locks(st, "mohawk", 4)
    for i, e in enumerate(np.linspace(44, 170, 9)):             # a fan from the forehead over the top to the back
        el, az = (e, 0) if e <= 90 else (180 - e, 180)
        a = k.on(el, az, -0.12)
        d = unit(a - [0, 3.0, 0.10])
        long = (1.55 if 0 < i < 7 else 1.15) * (1 if i % 2 else 0.88)
        for s in (-1, 1):
            k.lock([a + [0.12 * s, 0, 0], a + d * long * 0.45 + [0.15 * s, 0, 0], a + d * long * 0.8 + [0.08 * s, 0, 0.08], a + d * long * 1.05 + [0.10 * s, 0.02, 0.20]], 0.56, 0.46, (0.25, -0.18)[(i + (s > 0)) % 2], 0.03, 0.95, sharp=1.0)


@portrait(0.95, 4.75, az=38, el=4)
def burstfade(st):
    person(st, "burstfade", [cropped(30, 52, 0.05, burst=True)], "#8E6BEF")
    k = Locks(st, "burstfade", 6)
    for i, e in enumerate(np.linspace(48, 205, 13)):            # short twists down the middle, to the nape
        for j, x in enumerate(np.linspace(-0.62, 0.62, 5) * (1 - 0.35 * smooth(e, 110, 205))):
            el, az = (e, 0) if e <= 90 else (180 - e, 180)
            a = k.on(el, az, -0.05) + [x, -0.30 * x * x, 0]
            d = unit(a - MID) + np.array([k.r.uniform(-0.3, 0.3), 0.1, k.r.uniform(-0.5, 0.0)])
            k.lock([a, a + d * 0.2, a + d * 0.38 + [0.05, 0, -0.08]], 0.24, 0.22, (0.55, 0.15, 0.8, 0.3)[(i + j * 3) % 4], 0.45, 0.9, 4)


@portrait(0.95, 4.75, az=-12, roll=-4)
def curtains(st):
    person(st, "curtains", [cropped(-30, 0, 0.05)], "#E8593C")
    k = Locks(st, "curtains", 7)
    for s in (-1, 1):
        for i, z in enumerate(np.linspace(0.8, -0.42, 6)):       # the sides, from the back to the front
            k.lock([k.top(0.02 * s, z, 0.02), k.top(0.42 * s, z - 0.02, 0.24), k.on(38, s * (104 - 7 * i), 0.24), k.on(12, s * (98 - 5 * i), 0.20), k.on(-4 - 2 * i, s * (96 - 5 * i), 0.10)], 0.46, 0.28, (0.0, 0.18, -0.12)[i % 3])
        for i in range(3):                                      # the curtain itself
            k.lock([k.top(0.03 * s, -0.45 - 0.09 * i, 0.03), k.on(58 - 3 * i, s * 26, 0.34 + 0.03 * i), k.on(38 - 4 * i, s * (50 - 3 * i), 0.34 + 0.03 * i),
                    k.on(14 - 3 * i, s * (62 - 4 * i), 0.22), k.on(-2 - 3 * i, s * (66 - 3 * i), 0.24)], 0.40, 0.24, (0.12, -0.08, 0.26)[i])


# -------------------------------------------------------------------------------------------------------------------------- spa
@item(floor=False, fill=0.90)
def brush(st):
    tool(st, "hairbrush")
    g = Geo()
    clippings(g, ((-1.5, -1.0), (-0.9, -1.25), (-2.0, -0.6), (-0.3, -0.95), (-2.1, -1.2)), 1.6)
    wind(g, -0.75, 1.9, 0.6)
    st.geo(g)


@item(az=16, el=16, fill=0.86)
def hottowel(st):
    g = Geo()
    towel(g)
    for x, h in ((-0.7, 2.5), (0, 3.0), (0.7, 2.6)):            # steam
        g.tube([(x, 1.25, 0), (x + 0.16, 1.25 + (h - 1.25) * 0.33, 0), (x - 0.14, 1.25 + (h - 1.25) * 0.66, 0), (x + 0.06, h, 0)], 0.055, C["sky"], seg=8, sub=4)
    st.geo(g)


@item(az=16, el=16, fill=0.86)
def wash(st):
    g = Geo()
    with g.at(0.55, 0, 0.1, s=1.05):
        pump(g)
    foam(g, -1.0, 0.3, -0.1, 0.72, 3)
    foam(g, 0.75, 0.12, -1.0, 0.45, 5)
    for x, y, r in ((1.75, 2.1, 0.24), (1.55, 2.75, 0.13), (-0.75, 2.45, 0.17), (-1.55, 2.6, 0.28), (-2.1, 2.05, 0.12)):
        g.ball(r * 2, x=x, y=y, z=-1.6, col=C["sky"], mat="glass", n=5)
    st.geo(g)


@item(az=20, el=10, fill=0.93)
def cooler(st):
    g = Geo()
    g.box(1.5, 2.7, 1.4, y=1.35, col=C["white"], b=0.12)
    g.box(1.1, 0.9, 0.05, y=1.75, z=-0.70, col=C["sky"], b=0.02)
    for x, c in ((0.27, "blue"), (-0.27, "red")):
        g.box(0.2, 0.26, 0.24, x=x, y=1.96, z=-0.82, col=C[c], b=0.04)
        g.cyl(0.06, 0.16, x=x, y=1.76, z=-0.86, col=C[c], seg=10)
    g.box(1.1, 0.12, 0.35, y=1.28, z=-0.85, col=C["dark"], b=0.03)
    g.cyl(0.5, 0.18, y=2.76, col=C["blue"], seg=24)
    g.lathe([(0, 2.84), (0.3, 2.86), (0.32, 3.0), (0.62, 3.3), (0.66, 3.9), (0.62, 4.0), (0.66, 4.1), (0.66, 4.6), (0.55, 4.8), (0, 4.84)], col=C["sky"], mat="glass", seg=32)
    g.lathe([(0, 2.9), (0.26, 2.92), (0.28, 3.02), (0.56, 3.33), (0.60, 4.2), (0, 4.2)], col=C["blue"], seg=32)
    for x, y, r in ((0.2, 3.5, 0.10), (-0.1, 3.8, 0.07), (0.28, 3.95, 0.08)):
        g.ball(r * 2, x=x, y=y, z=-0.62, col=C["white"], n=3)
    with g.at(-1.35, 0, -0.5):                                  # a cup, full
        g.lathe([(0, 0), (0.33, 0), (0.46, 1.05), (0.40, 1.05), (0.38, 0.92), (0, 0.92)], col=C["white"], seg=24, b=0.03)
        g.lathe([(0.40, 0.48), (0.42, 0.48), (0.44, 0.72), (0.42, 0.72)], col=C["blue"], seg=24, b=0)
        g.cyl(0.38, 0.02, y=0.93, col=C["sky"], seg=24)
    st.geo(g)


@portrait(0.95, 4.65, 1.6, az=-8, roll=5)
def massage(st):
    person(st, "massage", (), "#F06A8A")
    g = Geo()
    for s in (-1, 1):
        hand(st, "flat", (1.30 * s, 3.42, -0.66), aim((-0.62 * s, 0.80, -0.05), (0.75 * s, 0.55, -0.75)), 1.15, left=s > 0)
        for r in (0.24, 0.40):
            a = 0 if s > 0 else PI
            g.ring(r, 0.035, x=1.72 * s, y=2.75, z=-1, col=C["purple"], seg=10, a0=a - 0.9, a1=a + 0.9)
    st.geo(g)


@item(floor=False, fill=0.92)
def fan(st):
    tool(st, "fan", (-0.7, 0, 0), roll=6)
    g = Geo()
    for y, a, b in ((1.25, 0.7, 1.9), (0.55, 0.8, 2.3), (-0.15, 0.7, 1.7)):
        wind(g, y, a, b)
    clippings(g, ((2.55, 1.75), (2.75, 0.2), (1.6, 0.0)), 1.6)
    st.geo(g)


@item(floor=False, fill=0.92)
def leafblower(st):
    tool(st, "leafblower")
    g = Geo()
    for y, a, b in ((1.45, -1.9, -2.8), (0.85, -2.1, -3.2), (0.25, -1.9, -2.6)):
        wind(g, y, a, b)
    clippings(g, ((-3.3, 1.75), (-2.7, -0.15), (-3.6, 0.55)), 1.6)
    st.geo(g)


@item(floor=False, fill=0.92)
def airblower(st):
    tool(st, "airblower")
    g = Geo()
    at = [(0.62 if i % 2 else 0.30) * (1.15 if i % 4 == 1 else 1) for i in range(20)]      # pow
    g.ext([(-2.75 + r * 1.25 * math.cos(i * PI / 10), 0.75 + r * 1.25 * math.sin(i * PI / 10)) for i, r in enumerate(at)], 0.05, z=-1.6, col=C["yellow"], b=0.01)
    clippings(g, ((-3.5, 1.7), (-3.7, 0.3), (-3.2, -0.25), (-2.6, 1.85)), 1.6)
    st.geo(g)


# ------------------------------------------------------------------------------------------------------------------------- skin
def spots(st, id, where, r, col, tip=None):
    k = Locks(st, id)
    g = Geo()
    for i, (x, y) in enumerate(where):
        hit, q = k.tree.ray_cast([x, y, -6], [0, 0, 1])[0], r * (1 + 0.25 * ((i * 7) % 3 - 1))
        g.ball(q * 2, x=hit[0], y=hit[1], z=hit[2], col=hexc(col), n=4)
        if tip:
            g.ball(q * 0.9, x=hit[0], y=hit[1] + q * 0.15, z=hit[2] - q * 0.72, col=hexc(tip), n=3)
    st.geo(g)


@item(az=-20, el=-2, roll=-4, box=((-0.95, 2.25, -1.2), (0.95, 3.85, -0.6)), fill=1.0, floor=False)
def pores(st):
    person(st, "pores", (), "#5B6BD8")
    spots(st, "pores", [(0.05, 2.92), (-0.10, 2.80), (0.13, 2.76), (0.02, 2.68), (-0.05, 3.04), (0.45, 2.75), (0.62, 2.62), (0.38, 2.58), (0.58, 2.82)], 0.028, "#3A2430")
    spots(st, "pores", [(0.10, 2.86), (0.50, 2.70), (0.56, 2.66), (-0.50, 2.74), (-0.56, 2.70)], 0.075, "#FFFFFF")       # dabs of cream
    tool(st, "creamjar", (-0.48, 2.50, -1.7), 0, 0.72)


@item(floor=False, fill=0.90)
def strips(st):
    """Its underside, with everything it pulled."""
    g = Geo()
    half = [(-1.7, 0.30), (-1.62, 0.42), (-0.75, 0.42), (-0.32, 0.72), (0.32, 0.72), (0.75, 0.42), (1.62, 0.42), (1.7, 0.30)]
    with g.at(r=(0, 0, 0.2)):
        for s, z, col in ((1.0, 0.05, "#96E8D4"), (0.93, -0.03, "#FCF0D0")):
            g.ext([(x * s, y * (s * s)) for x, y in half + [(x, -y) for x, y in reversed(half)]], 0.06, z=z, col=hexc(col), b=0.02)
        rng = np.random.default_rng(3)
        for i in range(30):
            x = -1.45 + 2.9 * ((i * 0.618) % 1)
            y = (rng.random() - 0.5) * (1.1 if abs(x) < 0.35 else 0.6)
            dx, dy, long = rng.normal(0, 0.16), 0.1 + rng.random() * 0.22, 0.2 + 0.25 * rng.random()
            col = "#4A3426" if i % 13 == 0 else ("#E8B94E", "#FFE48C", "#D9A03C")[i % 3]
            g.tube([(x, y, -0.05), (x + dx * 0.4, y + dy * 0.6, -0.05 - long * 0.6), (x + dx, y + dy, -0.05 - long)], 0.085, hexc(col), seg=8, sub=3, r2=0.05)
    star(g, 1.5, 1.05, 0.34)
    star(g, 1.05, 1.35, 0.18)
    st.geo(g)


@item(floor=False, fill=0.90)
def clay(st):
    tool(st, "masktub", (0.55, -0.45, 0))
    tool(st, "maskspreader", (-1.05, 0.45, -1.2), 38)
    g = Geo()
    star(g, 1.6, 1.0, 0.30)
    st.geo(g)


@item(floor=False, fill=0.86)
def tweezers(st):
    tool(st, "tweezers", roll=-28)
    g = Geo()
    g.ball(0.26, x=-1.15, y=1.5, z=-1, col=hexc("#3A2430"), n=3)      # one plug, out
    g.tube([(-1.15, 1.5, -1), (-1.3, 1.25, -1), (-1.5, 1.15, -1)], 0.05, hexc("#3A2430"), seg=6, sub=3)
    star(g, 1.1, 0.9, 0.36)
    star(g, 1.5, 0.35, 0.2)
    st.geo(g)


@item(floor=False, fill=0.90)
def skinvac(st):
    tool(st, "skinvac")
    g = Geo()
    for x, y, r in ((-2.1, 1.0, 0.10), (-2.45, 0.6, 0.08), (-2.4, 1.45, 0.07), (-2.85, 1.05, 0.09)):      # plugs on their way in
        g.ball(r * 2, x=x, y=y, z=-1, col=hexc("#3A2430"), n=3)
        g.tube([(x - 0.18, y + 0.02, -1), (x - 0.45, y + 0.05, -1)], 0.03, C["purple"], seg=6, sub=2)
    st.geo(g)


@portrait(1.35, 4.25, 1.25, az=10, roll=3)
def pimples(st):
    person(st, "pimples", [cropped(-30, 0, 0.05)], "#FF8A3D")
    spots(st, "pimples", [(0.66, 2.72), (0.44, 2.52), (0.30, 3.62), (-0.18, 3.55), (0.80, 3.0), (-0.52, 2.62), (0.06, 2.20), (-0.02, 3.72)], 0.075, "#E8483F", "#FFF3C4")
    hand(st, "pinch", (-1.35, 2.0, -1.75), rot("y", -52) @ rot("x", 22) @ rot("z", 10), 1.05)


def masked(P):
    x, y = np.abs(P[:, 0]), P[:, 1]
    eye = np.hypot((x - 0.36) / 0.37, (y - 3.06) / 0.27)
    mouth = np.hypot(P[:, 0] / 0.50, (y - 2.46) / 0.20)
    e, a = polar(P)
    rim = np.hypot(a / 74, (e - 3) / 41)
    return smooth(eye, 0.97, 1.05) * smooth(mouth, 0.97, 1.05) * (1 - smooth(rim, 0.97, 1.02)), 0.05, hexc("#8FD07E")


@portrait(1.2, 5.05, 1.45, az=-12, roll=3)
def mask(st):
    person(st, "mask", [cropped(-30, 0, 0.06), masked], "#F7F4EE")
    k = Locks(st, "mask", 2)
    for s in (-1, 1):                                           # hair pulled up into a bun
        for i, a in enumerate(np.linspace(10, 118, 6)):
            k.lock([k.on(np.interp(a, LINE[:, 0], LINE[:, 1]) + 5, s * a, 0.03), k.on(62, s * a, 0.12), k.top(0.12 * s, 0.05, 0.12)], 0.46, 0.18, (0.1, -0.1)[i % 2], 0.5, 0.7)
    for i in range(5):
        a = i * 1.26
        k.lock([(0.05, 4.05, 0.05), (0.40 * math.cos(a), 4.35, 0.05 + 0.40 * math.sin(a)), (0.22 * math.cos(a + 1.2), 4.78, 0.05 + 0.2 * math.sin(a + 1.2)), (0, 4.6, -0.2)], 0.46, 0.4, (0.2, 0.0, -0.1)[i % 3], 0.4, 0.8)
    g = Geo()
    with g.at(-1.42, 1.50, -1.5, r=(0, 0, -0.62), s=0.95):
        brush(g, C["wood"], C["mint"])
    st.geo(g)


@item(az=-8, el=0, roll=-3, box=((-1.2, 1.75, -1.2), (1.2, 3.85, -0.6)), fill=1.0, floor=False)
def teeth(st):
    person(st, "teeth", (), "#FFB53F")
    g = Geo()
    with g.at(-1.05, 2.12, -1.75, r=(0, 0, -1.2), s=0.72):
        g.tube([(0, -1.6, 0), (0, -0.6, 0), (0, 0.1, 0), (0, 0.6, 0)], 0.13, C["blue"], seg=10, sub=3)
        g.box(0.18, 0.95, 0.30, y=0.95, col=C["blue"], b=0.06)
        for i in range(5):
            g.box(0.30, 0.14, 0.26, x=-0.22, y=0.60 + i * 0.175, col=C["white"] if i % 2 else C["sky"], b=0.03)
    star(g, 0.42, 2.62, 0.26, col=C["white"])
    star(g, 0.78, 2.32, 0.14, col=C["white"])
    st.geo(g)


# ------------------------------------------------------------------------------------------------------------------------- glam
@item(az=0, el=24, fill=0.90)
def makeup(st):
    g = Geo()
    with g.at(0.95, 0, 0, s=1.15):                              # lipstick, its cap beside it
        g.cyl(0.42, 0.95, y=0.48, col=C["dark"], seg=28)
        g.cyl(0.36, 0.55, y=1.2, col=C["gold"], mat="metal", seg=28)
        g.lathe([(0, 1.45), (0.27, 1.45), (0.27, 2.07), (0.2, 2.4), (0, 2.45)], col=C["red"], seg=28, b=0.03)
        with g.at(0.62, 0.36, -0.95, r=(PI / 2, 0, 0.5)):
            g.cyl(0.44, 1.15, col=C["dark"], seg=28)
            g.cyl(0.455, 0.12, y=0.42, col=C["gold"], mat="metal", seg=28)
    with g.at(-0.75, 0, 0.1, r=(0, 0.16, 0)):                   # the eyeshadow box, open
        g.box(2.1, 0.22, 1.3, y=0.11, z=-0.35, col=C["pink"], b=0.07)
        for i, c in enumerate(("#E2433F", "#FF7FB0", "#8E4FC0", "#F2B632", "#3F8FE0", "#63B94E")):
            g.cyl(0.24, 0.05, x=(i % 3 - 1) * 0.62, y=0.24, z=-0.05 - 0.6 * (i // 3), col=hexc(c), seg=20)
        with g.at(0, 0.2, 0.32, r=(-0.22, 0, 0)):
            g.box(2.1, 1.35, 0.16, y=0.68, col=C["pink"], b=0.07)
            g.box(1.78, 1.05, 0.03, y=0.68, z=-0.09, col=C["sky"], mat="mirror", b=0.01)
    with g.at(-0.9, 0.62, -1.35, r=(0.0, 0.15, -1.25), s=0.92):
        brush(g, C["black"], C["pink"], 0.55, "steel")
    star(g, 1.55, 3.1, 0.3)
    star(g, -1.9, 2.3, 0.2)
    st.geo(g)


@item(az=-10, el=0, roll=-3, box=((-1.30, 2.62, -1.2), (0.80, 4.2, -0.6)), fill=1.0, floor=False)
def brows(st):
    def slit(P):
        u = P[:, 0] + 0.5 * (P[:, 1] - 3.6)
        return (np.abs(u - 0.52) < 0.036) | (np.abs(u - 0.67) < 0.036)
    person(st, "brows", (), "#3FA7A0", slit)
    g = Geo()
    with g.at(-0.86, 3.36, -1.7, r=(0, 0, -0.75), s=0.46):         # the trimmer
        g.pil(0.62, 2.6, 0.5, y=-1.3, col=hexc("#FF6F61"), n=5, e=4)
        g.cyl(0.30, 0.16, y=0.02, col=C["yellow"], seg=20)
        g.box(0.5, 0.34, 0.2, y=0.26, col=C["steel"], mat="metal", b=0.03)
        for i in range(5):
            g.box(0.06, 0.18, 0.14, x=(i - 2) * 0.105, y=0.5, col=C["steel"], mat="metal", b=0.01, top=0.4)
        g.pil(0.22, 0.6, 0.12, y=-0.9, z=-0.26, col=C["white"], n=3, e=4)
    st.geo(g)


# ----------------------------------------------------------------------------------------------------------------- the game's decor
def piece(id, name, **view):
    ITEMS[id] = (lambda st: prop(st, name), {**dict(az=180, el=10, fill=0.92), **view})


piece("plant", "DecorPlant_clean", az=0, el=8, pen=0.72)
piece("lavalamp", "DecorLavaLamp1_cheap", az=20)
piece("luckycat", "DecorLuckyCat_clean", az=205, soft=True)
piece("claw", "DecorClaw_all", az=205, el=8, pen=0.8)
piece("jukebox", "DecorJukebox_all", az=205, el=8)
piece("disco", "DecorDisco_all", floor=False)
piece("fountain", "DecorFountain_marble", az=0)
piece("piano", "DecorPiano_luxury", az=0)
piece("statue", "DecorStatue_luxury", az=205)


@item(az=-8, el=0, box=((-1.6, -1.3, 0), (1.6, 1.3, 0)), fill=0.96, floor=False, pen=0.72)
def neon(st):
    prop(st, "DecorNeon_all")
    g = Geo()
    g.box(6, 6, 0.1, z=0.40, col=hexc("#40356F"), b=0)       # a dark wall, or it does not glow
    st.geo(g)


@item(az=8, el=0, fill=0.94, floor=False)
def art(st):
    for n, at, a in (("DecorArt1_black", (1.55, 0.1, 0.1), 4), ("DecorArt5_black", (-1.65, -0.15, 0.1), -4), ("DecorArt3_black", (0, 0.0, -0.4), 1)):
        prop(st.put(at, rot("z", a)), n)


# ------------------------------------------------------------------------------------------------------------------------ comfy
for _id in ("wood", "salon", "barber", "throne"):
    ITEMS[_id] = (lambda st, i=_id: chair(st, i), dict(az=28, el=14, fill=0.92))


def caped(**view):
    return item(**{**dict(az=-16, el=5, box=((-2.0, -1.05, -0.6), (2.0, 4.4, 0.6)), fill=0.97, floor=False), **view})


@caped()
def cotton(st):
    model(st, "cotton", [cropped(-30, 0, 0.05)])


@caped()
def striped(st):
    model(st, "striped", [cropped(20, 50, 0.08)])


@caped()
def silk(st):
    model(st, "silk", [cropped(-30, 0, 0.05)])


@caped()
def gold(st):
    model(st, "gold", [cropped(20, 50, 0.08)])


# ---------------------------------------------------------------------------------------------------------- repairs (Shared.Repairs)
PLASTER, FRESH, BRICK, GRIME = hexc("#CDBF9F"), hexc("#FFDC8C"), hexc("#B8604A"), hexc("#6E6A4A")


def bricks(g, w, h, z=0.0, x=0.0, y=0.0):
    """A brick wall that faces -Z, lower left corner at x - w / 2, y."""
    g.box(w, h, 0.2, x=x, y=y + h / 2, z=z + 0.12, col=hexc("#E3C9A8"), b=0.02)
    rows = round(h / 0.42)
    for j in range(rows):
        for i in range(-1, round(w / 0.86) + 1):
            a, b = max(-w / 2, -w / 2 + (i + 0.5 * (j % 2)) * 0.86 + 0.04), min(w / 2, -w / 2 + (i + 1 + 0.5 * (j % 2)) * 0.86 - 0.04)
            if b - a > 0.1:
                g.box(b - a, 0.34, 0.16, x=x + (a + b) / 2, y=y + (j + 0.5) * h / rows, z=z, col=BRICK * (0.9 + 0.05 * ((i * 3 + j * 5) % 4)), b=0.03)


def blob(cx, cy, rx, ry, wob=0.16, n=18, seed=1):
    q = np.random.default_rng(seed).uniform(1 - wob, 1 + wob, n)
    return [(cx + math.cos(i * 2 * PI / n) * rx * q[i], cy + math.sin(i * 2 * PI / n) * ry * q[i]) for i in range(n)]


@item(az=22, el=20, fill=0.9)
def sweep(st):
    g = Geo()
    with g.at(-0.95, 0.05, 0.2, r=(0, 0.2, -0.24)):                # the broom
        g.rod((0, 1.1, 0), (0, 4.6, 0), 0.1, C["wood"], seg=12)
        g.box(1.25, 0.3, 0.42, y=1.0, col=C["red"], b=0.08)
        for i in range(9):
            g.box(0.13, 0.95, 0.36, x=(i - 4) * 0.135, y=0.45, col=C["yellow"] if i % 2 else hexc("#EDB02E"), b=0.03)
    with g.at(0.85, 0, -0.75, r=(0, -0.25, 0)):                     # the dustpan and what was on the floor
        g.box(1.9, 0.1, 1.5, y=0.07, col=C["teal"], b=0.03)
        for s in (-1, 1):
            g.box(0.1, 0.4, 1.5, x=0.95 * s, y=0.24, col=C["teal"], b=0.03)
        g.box(1.9, 0.5, 0.1, y=0.28, z=0.75, col=C["teal"], b=0.03)
        g.rod((0, 0.4, 0.75), (0, 0.75, 1.7), 0.13, C["teal"], seg=10)
        for i in range(12):
            a, r = i * 2.4, 0.12 + 0.045 * i
            x, z = math.cos(a) * r, math.sin(a) * r - 0.05
            g.tube([(x - 0.2, 0.2, z), (x, 0.32 + 0.02 * i, z + 0.12), (x + 0.2, 0.22, z - 0.05)], 0.06, hexc(("#6B4226", "#3A2A24", "#C9782F")[i % 3]), seg=6, sub=3)
        with g.at(0.5, 0.4, -0.25, r=(0.3, 0.4, 1.2)):
            g.cyl(0.18, 0.55, col=C["red"], mat="metal", seg=16)
        for a in (0.2, 1.7, 3.2, 4.7):                              # a banana peel
            g.tube([(-0.5, 0.72, -0.2), (-0.5 + 0.25 * math.cos(a), 0.62, -0.2 + 0.25 * math.sin(a)), (-0.5 + 0.48 * math.cos(a), 0.3, -0.2 + 0.48 * math.sin(a))], 0.09, C["yellow"], seg=8, sub=3, flat=0.6)
    st.geo(g)


@item(az=-14, el=-12, fill=0.94, floor=False)
def bulb(st):
    g = Geo()
    with g.at(r=(0, 0, 0.10)):
        g.box(4.6, 0.3, 1.3, y=0.5, z=0.1, col=C["white"], b=0.06)
        for s in (-1, 1):
            g.box(0.28, 0.6, 1.2, x=2.05 * s, y=0.12, z=0.1, col=C["steel"], mat="metal", b=0.04)
            g.cyl(0.21, 3.6, y=0.02, z=0.1 - 0.32 * s, col=hexc("#FFF6C8"), mat="glow", seg=16, r=(0, 0, PI / 2))
        for x in (-1.3, 1.3):
            g.rod((x, 0.6, 0.1), (x * 0.8, 1.8, 0.1), 0.05, C["dark"])
    with g.at(0.2, -1.35, -0.6, r=(0, 0, -0.2)):                    # the old one
        g.cyl(0.19, 2.5, col=hexc("#8E8A86"), seg=16, r=(0, 0, PI / 2))
        for s in (-1, 1):
            g.cyl(0.21, 0.3, x=1.35 * s, col=C["steel"], mat="metal", seg=16, r=(0, 0, PI / 2))
            g.cyl(0.195, 0.34, x=1.0 * s, col=C["black"], seg=16, r=(0, 0, PI / 2))
    for x, y, r in ((1.7, -0.75, 0.24), (-1.75, -0.85, 0.32), (-2.1, 1.35, 0.2)):
        star(g, x, y, r)
    st.geo(g)


@item(az=20, el=34, fill=0.94)
def potholes(st):
    g = Geo()
    g.box(4.6, 0.4, 3.4, y=-0.2, col=hexc("#74707E"), b=0.08)
    g.box(0.9, 0.02, 0.2, x=1.7, y=0.02, z=1.2, col=C["white"], b=0)
    g.box(0.9, 0.02, 0.2, x=0.1, y=0.02, z=1.2, col=C["white"], b=0)
    with g.at(0.65, 0.02, -0.35, r=(PI / 2, 0, 0)):                 # filled: a fresh dark patch
        g.ext(blob(0, 0, 1.25, 0.9, 0.08, seed=2), 0.12, col=hexc("#3F3B4A"), b=0.03)
    with g.at(-1.55, 0.0, -0.9, r=(PI / 2, 0, 0)):                  # the next one
        g.ext(blob(0, 0, 0.62, 0.48, 0.2, seed=5), 0.06, col=hexc("#9B95A0"), b=0.01)
        g.ext(blob(0, 0, 0.48, 0.35, 0.2, seed=5), 0.10, col=hexc("#4E3F3A"), b=0.01)
    with g.at(0.75, 0.62, -0.3, r=(0.55, 0.5, 0), s=1.0):           # the tamper
        g.box(1.0, 0.16, 0.8, y=-0.35, col=C["steel"], mat="metal", b=0.03)
        g.rod((0, -0.3, 0), (0, 2.4, 0), 0.09, C["wood"], seg=12)
        g.rod((-0.4, 2.4, 0), (0.4, 2.4, 0), 0.11, C["red"], seg=12)
    with g.at(-1.35, 0, 0.75):                                      # a cone
        g.box(1.0, 0.12, 1.0, y=0.06, col=C["orange"], b=0.04)
        g.lathe([(0.38, 0.1), (0.09, 1.4), (0, 1.4)], col=C["orange"], seg=24)
        g.lathe([(0.29, 0.52), (0.31, 0.52), (0.23, 0.88), (0.21, 0.88)], col=C["white"], seg=24, b=0)
    st.geo(g)


@item(az=14, el=4, fill=0.96, floor=False)
def holes(st):
    g = Geo()
    bricks(g, 4.4, 3.4)
    for x, w in ((-1.72, 0.95), (1.72, 0.95)):
        g.box(w, 3.4, 0.24, x=x, y=1.7, z=-0.12, col=PLASTER, b=0.04)
    g.box(4.4, 0.75, 0.24, y=3.1, z=-0.125, col=PLASTER, b=0.04)
    g.box(4.4, 0.6, 0.24, y=0.3, z=-0.125, col=PLASTER, b=0.04)
    with g.at(z=-0.27):                                             # half plastered
        g.ext([(1.35, 0.5), (1.35, 2.85), (0.2, 2.85), (-0.1, 2.3), (0.15, 1.8), (-0.35, 1.3), (-0.05, 0.9), (-0.3, 0.5)], 0.14, col=C["cream"], b=0.05)
    with g.at(-0.35, 1.75, -0.62, r=(0.1, 0.35, 0.75)):             # the trowel
        g.ext([(0, 1.15), (-0.55, -0.35), (0.55, -0.35)], 0.06, col=C["steel"], mat="metal", b=0.02)
        g.pil(0.62, 0.42, 0.24, y=0.05, z=-0.12, col=C["cream"], n=4, e=3)
        g.tube([(0, -0.3, -0.05), (0, -0.55, -0.3), (0, -0.8, -0.32)], 0.07, C["steel"], "metal", seg=8, sub=3)
        g.rod((0, -0.75, -0.32), (0, -1.75, -0.32), 0.15, C["red"], seg=14)
    st.geo(g)


@item(az=18, el=30, fill=0.93)
def drain(st):
    g = Geo()
    g.box(4.4, 0.4, 3.2, y=-0.2, col=hexc("#B9B2AC"), b=0.08)
    with g.at(-0.35, 0.02, 0.1, r=(PI / 2, 0, 0)):
        g.ext(blob(0, 0, 1.75, 1.15, 0.1, seed=8), 0.05, col=hexc("#6FB4D6"), b=0.01)
        g.ext(blob(0, 0, 1.4, 0.88, 0.1, seed=8), 0.07, col=hexc("#8CCBE8"), b=0.01)
    g.cyl(0.92, 0.12, x=-0.35, y=0.08, z=0.1, col=C["dark"], seg=32)
    for i in range(5):
        x = (i - 2) * 0.32
        g.box(0.14, 0.12, 2 * math.sqrt(0.8 - x * x), x=x - 0.35, y=0.16, z=0.1, col=C["steel"], mat="metal", b=0.02)
    g.ring(0.88, 0.09, x=-0.35, y=0.15, z=0.1, r=(PI / 2, 0, 0), col=C["steel"], mat="metal", seg=32)
    with g.at(1.1, 0.1, -0.45, r=(0.08, 0, -0.22)):                 # the plunger
        g.lathe([(0.62, 0.0), (0.66, 0.1), (0.52, 0.42), (0.22, 0.68), (0.2, 0.85), (0, 0.85)], col=C["red"], seg=28)
        g.rod((0, 0.8, 0), (0, 3.3, 0), 0.11, C["wood"], seg=12)
        g.ball(0.3, y=3.32, col=C["wood"], n=3)
    for x, y, r in ((0.35, 0.85, 0.24), (0.1, 1.35, 0.15), (1.95, 0.8, 0.2)):
        g.ball(r, r * 1.35, r, x=x, y=y, z=-0.9, col=C["sky"], n=4)
    st.geo(g)


@item(az=-12, el=4, fill=0.94)
def graffiti(st):
    g = Geo()
    g.box(4.4, 3.5, 0.2, y=1.75, z=0.5, col=PLASTER, b=0.03)
    pink, ink = hexc("#FF5FA8"), C["dark"]
    face = [(0.55 + 1.05 * math.cos(i * PI / 9), 1.75 + 1.05 * math.sin(i * PI / 9), 0.34) for i in range(19)]
    g.tube(face, 0.1, ink, seg=8, sub=2)                            # the one with the tongue
    for sx, x in ((1, 0.2), (1, 0.95)):
        g.rod((x - 0.16, 1.85, 0.32), (x + 0.16, 2.2, 0.32), 0.07, ink); g.rod((x + 0.16, 1.85, 0.32), (x - 0.16, 2.2, 0.32), 0.07, ink)
    g.tube([(0.0, 1.45, 0.33), (0.35, 1.2, 0.33), (0.8, 1.2, 0.33), (1.15, 1.45, 0.33)], 0.08, ink, seg=8, sub=4)
    g.box(0.3, 0.42, 0.1, x=0.75, y=1.0, z=0.33, col=pink, b=0.05)
    for i in range(5):
        g.rod((0.15 + 0.2 * i, 2.75, 0.34), (-0.05 + 0.3 * i, 3.25 - 0.06 * abs(i - 2), 0.34), 0.1, hexc("#7ED321"))
    with g.at(z=0.24):                                              # half of it is gone already
        g.ext([(-2.1, 0.3), (0.2, 0.35), (0.35, 1.3), (0.1, 2.2), (0.3, 3.3), (-2.1, 3.35)], 0.08, col=FRESH, b=0.01)
    with g.at(0.0, 2.35, -0.05):                                    # the roller
        g.cyl(0.26, 1.15, col=hexc("#FFD05F"), seg=20, r=(0, 0, PI / 2))
        g.tube([(0.6, 0, 0), (0.8, 0, 0), (0.8, -0.44, -0.1), (0.05, -0.52, -0.15), (0, -0.85, -0.2)], 0.06, C["steel"], "metal", seg=8)
        g.rod((0, -0.8, -0.2), (-0.12, -1.8, -0.4), 0.16, C["red"], seg=14)
    with g.at(1.55, 0, -0.8, r=(0, 0, 0.0)):                        # whose can was it
        g.cyl(0.42, 1.25, y=0.63, col=pink, seg=28); g.cyl(0.43, 0.34, y=0.62, col=C["white"], seg=28)
        g.lathe([(0.42, 1.25), (0.3, 1.42), (0.14, 1.46), (0, 1.46)], col=C["steel"], mat="metal", seg=28); g.cyl(0.13, 0.24, y=1.56, col=C["white"], seg=16)
    st.geo(g)


@item(az=-14, el=4, fill=0.94)
def mirror(st):
    g = Geo()
    with g.at(0.45, 0, 0.3):                                        # new
        g.ring(1.35, 0.2, y=1.85, col=C["gold"], mat="metal", seg=40, side=10, ry=1.65)
        g.ext([(math.cos(i * PI / 20) * 1.3, 1.85 + math.sin(i * PI / 20) * 1.6) for i in range(40)], 0.1, col=C["sky"], mat="mirror", b=0.02)
        for x, w in ((-0.35, 0.28), (0.12, 0.12)):
            g.ext([(x - w, 0.95), (x + w, 0.95), (x + w + 0.75, 2.85), (x - w + 0.75, 2.85)], 0.02, z=-0.07, col=C["white"], b=0)
    with g.at(-1.55, 0, -0.65, r=(0, -0.2, 0.2), s=0.8):           # the old one, in pieces
        g.frame(1.3, 1.9, 0.18, 0.2, y=1.2, col=C["brown"])
        g.box(1.35, 1.95, 0.06, y=1.2, z=0.05, col=C["dark"], b=0.01)
        c = (0.1, 1.35)
        rim = [(-0.65, 0.25), (0.0, 0.25), (0.65, 0.25), (0.65, 1.2), (0.65, 2.15), (-0.1, 2.15), (-0.65, 2.15), (-0.65, 1.1)]
        for i in (0, 1, 2, 4, 5, 7):
            a, b = rim[i], rim[(i + 1) % 8]
            m = ((a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3)
            g.ext([(p[0] + (m[0] - p[0]) * 0.07, p[1] + (m[1] - p[1]) * 0.07) for p in (a, b, c)], 0.05, z=-0.03 - 0.012 * (i % 3), col=hexc(("#9FB4B8", "#B4C4C2", "#8CA4AC")[i % 3]), b=0.01)
    star(g, 1.45, 3.05, 0.34, z=-1.2)
    star(g, -0.55, 3.35, 0.2, z=-1.2)
    st.geo(g)


@item(az=12, el=6, fill=0.96)
def paint(st):
    g = Geo()
    g.box(4.4, 3.6, 0.2, y=1.8, z=0.5, col=PLASTER, b=0.03)
    for x, y, s in ((1.75, 2.9, 1), (1.5, 1.6, 4), (1.85, 0.9, 7)):
        with g.at(z=0.38):
            g.ext(blob(x, y, 0.34, 0.26, 0.3, 10, s), 0.05, col=hexc("#9B8A6A"), b=0.01)
    for i, (x, top, lo) in enumerate(((-1.55, 3.4, 0.35), (-0.6, 3.45, 0.55), (0.35, 3.35, 1.6))):
        with g.at(z=0.35 - 0.02 * i):
            g.ext([(x - 0.52, lo + 0.12), (x - 0.2, lo - 0.05), (x + 0.15, lo + 0.1), (x + 0.52, lo), (x + 0.52, top), (x - 0.52, top - 0.06)], 0.06, col=FRESH, b=0.01)
    with g.at(0.35, 1.55, 0.05):                                    # the roller
        g.cyl(0.24, 1.05, col=hexc("#FFD05F"), seg=20, r=(0, 0, PI / 2))
        g.tube([(0.55, 0, 0), (0.75, 0, 0), (0.75, -0.42, -0.1), (0.05, -0.5, -0.15), (0, -0.8, -0.2)], 0.055, C["steel"], "metal", seg=8)
        g.rod((0, -0.75, -0.2), (-0.1, -1.6, -0.35), 0.15, C["red"], seg=14)
    with g.at(-1.3, 0, -0.75):                                      # the tin
        g.cyl(0.62, 1.05, y=0.53, col=C["white"], seg=28)
        g.cyl(0.635, 0.5, y=0.5, col=FRESH, seg=28)
        g.ring(0.6, 0.06, y=1.06, r=(PI / 2, 0, 0), col=C["steel"], mat="metal", seg=28)
        g.cyl(0.55, 0.04, y=1.07, col=hexc("#FFD05F"), seg=28)
        g.pil(0.2, 0.55, 0.1, x=0.2, y=0.85, z=-0.62, col=hexc("#FFD05F"), n=3, e=3)
    st.geo(g)


@item(az=20, el=12, fill=0.94)
def leak(st):
    g = Geo()
    with g.at(0, 2.3, 0.4, r=(0.62, 0, 0)):                         # a piece of roof
        for j in range(4):
            for i in range(5):
                x = (i - 2 + 0.5 * (j % 2)) * 0.82 - 0.2
                new = (i, j) in ((2, 1), (2, 2), (3, 1))
                g.box(0.78, 1.0, 0.12, x=x, y=-0.95 + j * 0.62, z=0.05 * j - 0.1, r=(0.1, 0, 0), col=C["orange"] if new else hexc("#8A4A44") * (0.9 + 0.07 * ((i * 2 + j) % 3)), b=0.04)
    with g.at(0.35, 3.0, -1.15, r=(0.5, 0, 0.7), s=0.75):           # the hammer
        g.rod((0, -1.6, 0), (0, 0.6, 0), 0.12, C["wood"], seg=12)
        g.box(1.0, 0.36, 0.36, y=0.6, col=C["steel"], mat="metal", b=0.05)
        g.cyl(0.24, 0.22, x=0.58, y=0.6, col=C["steel"], mat="metal", seg=16, r=(0, 0, PI / 2))
    with g.at(-0.65, 0, -0.9):                                      # the bucket retires
        g.lathe([(0, 0), (0.5, 0), (0.7, 1.05), (0.62, 1.05), (0.60, 0.88), (0, 0.88)], col=C["sky"], seg=28, b=0.03)
        g.cyl(0.6, 0.03, y=0.9, col=C["blue"], seg=28)
        g.ring(0.7, 0.05, y=1.05, r=(PI / 2, 0, 0), col=C["steel"], mat="metal", seg=28)
        g.tube([(-0.7, 1.05, 0), (-0.55, 0.62, -0.62), (0, 0.45, -0.85), (0.55, 0.62, -0.62), (0.7, 1.05, 0)], 0.045, C["steel"], "metal", seg=8, sub=4)
    st.geo(g)


@item(az=26, el=36, fill=0.94)
def floor(st):
    g = Geo()
    g.box(4.3, 0.3, 4.3, y=-0.18, col=hexc("#8D8078"), b=0.05)
    q = np.random.default_rng(4)
    for i in range(4):
        for j in range(4):
            x, z, light = (i - 1.5) * 1.04, (j - 1.5) * 1.04, (i + j) % 2 == 0
            if (i, j) == (1, 0):
                continue                                            # goes in next
            if i >= 2 and j <= 1:                                   # still the old ones, cracked
                with g.at(x, 0.05, z, r=(0, q.uniform(-0.12, 0.12), 0)):
                    for poly in ([(-0.48, -0.48), (0.1, -0.48), (-0.05, 0.05), (-0.48, 0.2)], [(0.16, -0.48), (0.48, -0.48), (0.48, 0.3), (0.0, 0.05)], [(-0.48, 0.27), (-0.03, 0.12), (0.45, 0.37), (0.4, 0.48), (-0.48, 0.48)]):
                        with g.at(r=(PI / 2 + q.uniform(-0.06, 0.06), 0, 0)):
                            g.ext(poly, 0.1, col=hexc("#B7AB92") if light else hexc("#74695F"), b=0.02)
                continue
            g.box(0.99, 0.16, 0.99, x=x, y=0.06, z=z, col=C["white"] if light else C["teal"], b=0.03)
    with g.at(-0.55, 0.75, -1.65, r=(-0.4, 0.15, 0.12)):
        g.box(0.99, 0.16, 0.99, col=C["teal"], b=0.03)
    star(g, 1.0, 1.35, 0.28, z=0.6)
    st.geo(g)


@item(az=-12, el=4, fill=0.94)
def windows(st):
    g = Geo()
    with g.at(0.4, 0, 0.2):
        g.frame(2.7, 2.9, 0.26, 0.4, y=1.75, col=C["white"])
        g.box(2.75, 2.95, 0.06, y=1.75, col=C["sky"], b=0.01)
        g.box(0.14, 2.9, 0.2, y=1.75, col=C["white"], b=0.03)
        g.box(2.7, 0.14, 0.2, y=1.75, col=C["white"], b=0.03)
        g.box(3.6, 0.22, 0.7, y=0.12, z=-0.1, col=C["white"], b=0.05)
        for x, w in ((-0.95, 0.2), (0.35, 0.24)):
            g.ext([(x - w, 0.5), (x + w, 0.5), (x + w + 0.6, 1.6), (x - w + 0.6, 1.6)], 0.02, z=-0.05, col=C["white"], b=0)
    with g.at(-1.5, 0.05, -0.95, r=(0.12, -0.15, 0.16)):           # the old pane, held by tape
        g.box(1.7, 1.75, 0.08, y=0.95, col=hexc("#A9B8A6"), b=0.01)
        for p in ([(-0.1, 1.0), (0.5, 1.75)], [(-0.1, 1.0), (-0.8, 1.45)], [(-0.1, 1.0), (0.8, 0.8)], [(-0.1, 1.0), (-0.35, 0.15)]):
            g.rod((*p[0], -0.05), (*p[1], -0.05), 0.022, C["dark"])
        for a in (0.7, -0.75):
            with g.at(-0.05, 0.98, -0.07 - 0.02 * (a > 0), r=(0, 0, a)):
                g.box(1.95, 0.26, 0.03, col=hexc("#D9B679"), b=0.005)
    star(g, 1.3, 3.0, 0.26, z=-1.4)
    st.geo(g)


@item(az=-10, el=4, fill=0.96)
def mold(st):
    g = Geo()
    g.box(4.3, 3.5, 0.2, y=1.75, z=0.5, col=C["cream"], b=0.03)
    for k, (x, y, r) in enumerate(((-1.55, 2.9, 0.62), (-0.85, 3.05, 0.4), (-1.75, 2.1, 0.42), (-1.0, 2.35, 0.3), (-0.45, 2.75, 0.2), (-1.45, 1.55, 0.18), (-0.6, 2.2, 0.12))):
        with g.at(z=0.38 - 0.004 * k):
            g.ext(blob(x, y, r, r * 0.85, 0.14, 16, k), 0.05, col=GRIME, b=0.01)
            g.ext(blob(x, y, r * 0.62, r * 0.5, 0.16, 14, k), 0.09, col=hexc("#3F4A38"), b=0.01)
    with g.at(0.85, 0.05, -0.5, r=(0, 0.15, -0.06), s=1.05):       # the spray
        g.pil(1.05, 1.5, 0.66, y=0.76, col=C["green"], n=6, e=4)
        g.box(0.82, 0.66, 0.05, y=0.75, z=-0.35, col=C["white"], b=0.02)
        g.disc(0.2, 0.04, y=0.75, z=-0.39, col=C["red"])
        g.cyl(0.22, 0.4, y=1.66, col=C["white"], seg=16)
        g.box(1.0, 0.36, 0.36, x=-0.14, y=2.0, col=C["red"], b=0.08)
        g.box(0.14, 0.5, 0.18, x=-0.34, y=1.72, r=(0, 0, -0.35), col=C["red"], b=0.04)
        g.cyl(0.13, 0.14, x=-0.7, y=2.02, col=C["yellow"], seg=12, r=(0, 0, PI / 2))
    for i, (x, y, r) in enumerate(((-0.25, 2.2, 0.16), (-0.5, 2.38, 0.2), (-0.52, 2.1, 0.15), (-0.8, 2.25, 0.22), (-0.85, 2.52, 0.16), (-0.82, 1.98, 0.17))):
        g.ball(r, x=x, y=y, z=-0.55, col=C["sky"], n=4)
    foam(g, -1.0, 0.25, -0.35, 0.36, 4)
    star(g, 1.55, 3.0, 0.26, z=-1.4)
    st.geo(g)


# --------------------------------------------------------------------------------------------------------------------------- hq
@item(az=18, el=12, fill=0.94)
def franchise(st):
    g = Geo()
    g.box(3.6, 0.2, 2.6, y=0.1, z=-0.1, col=C["cream"], b=0.05)
    g.box(3.2, 2.9, 1.8, y=1.6, z=0.2, col=hexc("#FF9C86"), b=0.05)
    g.box(3.4, 0.28, 2.0, y=3.1, z=0.2, col=C["white"], b=0.06)
    g.box(0.8, 1.45, 0.08, x=0.95, y=0.92, z=-0.72, col=C["teal"], b=0.03)
    g.box(0.5, 0.75, 0.04, x=0.95, y=1.12, z=-0.78, col=C["sky"], b=0.02)
    g.ball(0.12, x=0.66, y=0.82, z=-0.80, col=C["gold"], mat="metal")
    g.box(1.75, 1.1, 0.06, x=-0.55, y=1.05, z=-0.72, col=C["white"], b=0.02)
    g.box(1.55, 0.92, 0.05, x=-0.55, y=1.05, z=-0.76, col=C["sky"], b=0.02)
    for i in range(8):                                          # awning
        c = C["white"] if i % 2 else C["red"]
        with g.at((i - 3.5) * 0.41, 2.02, -1.0, r=(-0.62, 0, 0)):
            g.box(0.41, 0.08, 0.95, col=c, b=0.01)
        g.ball(0.41, 0.34, 0.1, x=(i - 3.5) * 0.41, y=1.74, z=-1.38, col=c, n=3)
    with g.at(0, 3.75, -0.3, r=(0, 0, PI / 2), s=0.62):
        scissors(g, 20)
    g.cyl(0.13, 0.95, x=-1.72, y=1.35, z=-0.8, col=C["white"], seg=16)
    for i in range(3):
        with g.at(-1.72, 1.08 + i * 0.27, -0.8, r=(0, 0, 0.5)):
            g.cyl(0.14, 0.10, col=C["blue"] if i % 2 else C["red"], seg=16, b=0.01)
    for y in (0.85, 1.86):
        g.cyl(0.18, 0.12, x=-1.72, y=y, z=-0.8, col=C["gold"], mat="metal", seg=16)
    with g.at(1.15, 0.95, -2.3, r=(0.15, 0, 0.12)):              # the licence and its seal
        g.box(2.0, 1.5, 0.05, col=C["paper"], b=0.02)
        g.frame(1.72, 1.22, 0.04, 0.03, z=-0.03, col=C["gold"])
        g.box(1.1, 0.14, 0.03, y=0.38, z=-0.03, col=C["dark"], b=0.01)
        for i in range(3):
            g.box(1.35 - 0.25 * (i == 2), 0.05, 0.03, y=0.12 - i * 0.17, z=-0.03, col=C["brown"], b=0.005)
        with g.at(-0.62, -0.5):
            for s in (-1, 1):
                g.ext([(0.10 * s - 0.1, 0), (0.10 * s + 0.1, 0), (0.22 * s + 0.1, -0.55), (0.22 * s, -0.45), (0.22 * s - 0.1, -0.55)], 0.03, z=-0.06, col=C["red"], b=0.005)
            g.ext([((0.32 if i % 2 else 0.26) * math.cos(i * PI / 12), (0.32 if i % 2 else 0.26) * math.sin(i * PI / 12)) for i in range(24)], 0.08, z=-0.10, col=C["gold"], mat="metal", b=0.02)
            g.disc(0.18, 0.05, z=-0.16, col=C["yellow"], seg=20)
    st.geo(g)


@item(floor=False, fill=0.94)
def timestone(st):
    """The green stone on a watch face, an arrow winding it back. (u, v) = right and up as seen: +X is the picture's left."""
    g = Geo()
    at = lambda r, a: (-r * math.cos(a), r * math.sin(a))
    g.disc(1.45, 0.2, z=0.1, col=C["cream"], seg=40)
    g.ring(1.45, 0.17, col=C["gold"], mat="metal", seg=40, side=10)
    for i in range(12):
        x, y = at(1.16, i * PI / 6)
        g.ball(0.17 if i % 3 == 0 else 0.1, x=x, y=y, z=-0.04, col=C["dark"], n=3)
    g.cyl(0.24, 0.34, y=1.72, col=C["gold"], mat="metal", seg=16)               # the winder
    out = [at(0.95, PI / 2 + i * PI / 3) for i in range(6)]
    top = [(x * 0.52, y * 0.52) for x, y in out]
    shades = ("#8EFFD6", "#46D9AC", "#1FA880", "#178A6B", "#2BC095", "#6BF0C4")
    for i in range(6):                                                           # six cut faces round a flat table
        j = (i + 1) % 6
        g.ext([out[i], out[j], top[j], top[i]], 0.3, z=-0.22, col=hexc(shades[i]), b=0.015)
    g.ext(top, 0.3, z=-0.34, col=hexc("#5CEBBF"), b=0.03)
    g.ext([(x * 0.34 + 0.16, y * 0.34 + 0.16) for x, y in top], 0.04, z=-0.52, col=C["white"], b=0.01)
    arc = [(*at(1.92, a), -0.3) for a in np.linspace(math.radians(-50), math.radians(215), 18)]
    g.tube(arc, 0.15, C["orange"], seg=10, sub=3)
    a = math.radians(215)
    tip, base = at(1.92, a + 0.38), [at(r, a - 0.04) for r in (1.48, 2.36)]
    g.ext([base[0], base[1], tip], 0.24, z=-0.3, col=C["orange"], b=0.03)
    star(g, *at(2.05, math.radians(50)), 0.26, z=-0.8)
    star(g, *at(1.95, math.radians(255)), 0.19, z=-0.8)
    st.geo(g)


if __name__ == "__main__":
    out, *ids = sys.argv[sys.argv.index("--") + 1:]
    for i in ids or ITEMS:
        st = Stage()
        f, view = ITEMS[i]
        f(st)
        render(st, os.path.join(os.path.abspath(out), i), **view)
        print("drew", i, flush=True)
