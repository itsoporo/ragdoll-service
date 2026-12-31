"""Wig Rescue (client/AfterHours): the salon mannequin head and its four wigs -> Shared.meshes.Mannequin, Wig_<style>.

    blender -b --factory-startup -P tools/blender/build_wigs.py [-- picture prefix]     (with a prefix: also renders them)

Space: studs, the middle of the head at 0, the face to -Z, the glove under the foot at y = -1.72 (AfterHours.FOOT).
A wig is locks of hair laid over a hollow cap: from below one looks into it, there is no ball inside.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from math import cos, sin, pi, radians
import meshkit as mk
from propkit import Geo, darker, lighter, mix, unit, smooth_path
from build_seating import save, color

IVORY, WOOD, BRASS = map(color, ("F2DDC6", "8A5636", "D9AE58"))
SKULL_C, SKULL_R = np.array([0, .2, .08]), np.array([.93, .88, .97])  # what the hair lies on: just outside the cranium
rng = np.random.default_rng(4)


# ------------------------------------------------------------------------------------------- the mannequin
def head_sdf():
    parts = [
        (mk.ellipsoid((0, .2, .08), (.85, .8, .89)), 0),
        (mk.ellipsoid((0, -.3, -.14), (.61, .66, .66)), .34),
        (mk.sphere((0, -.77, -.5), .16), .26),                                   # chin
        (mk.capsule((0, -.6, .14), (0, -1.5, .14), .35, .37), .16),
        (mk.capsule((0, .16, -.80), (0, -.15, -.95), .05, .085), .11),            # nose
        (mk.capsule((-.075, -.18, -.87), (.075, -.18, -.87), .05), .06),
    ]
    f = parts[0][0]
    for g, k in parts[1:]:
        f = (lambda a, b, k: lambda p: mk.smin(a(p), b(p), k))(f, g, k)
    for s in (-1, 1):
        for g, k, cut in ((mk.ellipsoid((.33 * s, .1, -.99), (.24, .15, .2)), .16, True),       # socket
                          (mk.ellipsoid((.32 * s, .06, -.66), (.2, .145, .165)), .05, False),    # shut lid
                          (mk.ellipsoid((.8 * s, -.04, .1), (.1, .23, .15)), .05, False),        # ear
                          (mk.ellipsoid((.94 * s, -.0, .04), (.07, .14, .08)), .05, True)):
            f = (lambda a, b, k, cut: lambda p: mk.smax(a(p), -b(p), k) if cut else mk.smin(a(p), b(p), k))(f, g, k, cut)
    return f


def stroke(g, f, pts, w, h, col, m=7):
    """A painted line lying on the surface of f, thin at both ends (w wide, h high in the middle)."""
    P = mk.project(f, smooth_path(np.array(pts, float), 4))
    P = P[np.linspace(0, len(P) - 1, m).round().astype(int)]
    N = mk.normals_of(f, P)
    t = np.linspace(0, 1, m)
    lock(g, P, N, w * np.sin(pi * (.06 + .88 * t)) ** .7, h * np.sin(pi * (.06 + .88 * t)) ** .7, np.tile(col, (m, 1)), streak=0, groove=0, sides=(0, 1, 2, 4, 5))


def mannequin():
    f = head_sdf()
    V, Q = mk.surface_nets(f, (-1.05, -1.45, -1.15), (1.05, 1.15, 1.1), .045)
    T = mk.quads_to_tris(Q, V, f)
    region = ((V[:, 2] < -.42) & (V[:, 1] > -.9)).astype(int)
    V, T, _ = mk.bl_decimate_regions(V, T, region, [([0], ("count", 330)), ([1], ("count", 620))])
    V = mk.project(f, V, 3)
    N = mk.normals_of(f, V)
    blush = sum(np.exp(-(((V - [.47 * s, -.22, -.66]) / [.2, .15, .3]) ** 2).sum(1)) for s in (-1, 1))
    blush = np.round(blush * 6) / 6 * .55
    C = IVORY + (color("EE9A8E") - IVORY) * blush[:, None]
    g = Geo()
    g.add(V, N, T, C)
    ink, lip = color("4A3238"), color("CB4F5C")
    for s in (-1, 1):
        lash = [(x * s, y, -.9) for x, y in ((.15, .045), (.24, .0), (.34, -.015), (.44, .005), (.54, .045))]
        stroke(g, f, lash, .021, .02, ink)
        stroke(g, f, [(x * s, y, -.9) for x, y in ((.15, .315), (.28, .345), (.42, .345), (.56, .3))], .03, .02, color("8A6048"))
        stroke(g, f, [(x * s, y, -.8) for x, y in ((-.02, -.425), (.06, -.405), (.13, -.425), (.215, -.462))], .038, .04, lip)
    stroke(g, f, [(x, y, -.8) for x, y in ((-.18, -.47), (-.09, -.515), (0, -.525), (.09, -.515), (.18, -.47))], .048, .055, lighter(lip, .12))
    # the stand: a brass collar on a turned wooden foot
    with g.at(0, 0, .1):
        g.lathe([(.37, -1.44), (.45, -1.42), (.45, -1.33), (.37, -1.31)], col=BRASS, seg=20, b=.02)
        g.lathe([(0, -1.72), (.74, -1.72), (.76, -1.62), (.7, -1.55), (.5, -1.5), (.44, -1.42), (0, -1.42)], col=WOOD, seg=24, b=.03)
    save("Mannequin", {"Mannequin": g.finish(ao=.3, step=None)})
    return g


# ------------------------------------------------------------------------------------------- hair
SECTION = np.array([(-1, 0), (-.55, .72), (-.2, .82), (.2, 1.05), (.6, .7), (1, 0), (.4, -.4), (-.4, -.4)])  # one lock, cut across: two ridges
STREAK = np.array([.80, 1.03, .84, 1.12, .90, .78, .6, .6])


def lock(g, P, N, w, h, C, streak=1.0, groove=1.0, sides=range(8)):
    """A strip of hair along P, its back toward N; w, h = half its width and its height at every point."""
    m, k = len(P), len(sides)
    tan = np.gradient(P, axis=0)
    tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9)
    side = np.cross(tan, N)
    side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
    up = np.cross(side, tan)
    sec = SECTION.copy()
    if not groove:
        sec[:, 1] = [0, .7, .95, .95, .7, 0, -.4, -.4]
    sec = sec[list(sides)]
    V = (P[:, None] + side[:, None] * sec[None, :, :1] * w[:, None, None] + up[:, None] * sec[None, :, 1:] * h[:, None, None]).reshape(-1, 3)
    col = (C[:, None] * (1 + (STREAK[list(sides)] - 1) * streak)[None, :, None]).reshape(-1, 3)
    col /= np.maximum(col.max(1, keepdims=True), 1)                                  # too light: keep the hue
    T = []
    for i in range(m - 1):
        for j in range(k):
            a, b = i * k + j, i * k + (j + 1) % k
            T += [(a, b, b + k), (a, b + k, a + k)]
    for r in (0, (m - 1) * k):
        T += [(r, r + j, r + j + 1) for j in range(1, k - 1)]
    T = np.array(T)
    out = V - np.repeat(P, k, axis=0)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    bad = (fn * out[T].sum(1)).sum(1) < 0
    T[bad] = T[bad][:, [0, 2, 1]]
    g.add(V, mk.smooth_normals(V, T), T, col)


def way(az, el):
    """Degrees: 0 = the face, 90 = its right (+X), el up."""
    a, e = radians(az), radians(el)
    return np.array([sin(a) * cos(e), sin(e), -cos(a) * cos(e)])


def out_of(P):
    """Away from the head: from its middle above the ears, sideways below them."""
    d = (P - SKULL_C) / SKULL_R ** 2
    d[:, 1] = np.maximum(d[:, 1], 0)
    return d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)


def drape(root, az, end, m, puff=.1, flare=0.0, curl=0.0):
    """m points of a lock that starts at the direction `root`, lies over the skull to azimuth az and hangs down to y = end.
    puff = how far off the skull, flare = out toward the tip, curl = the tip turns in (+) or out (-)."""
    a, b = unit(root), way(az, 0)
    ang = np.arccos(np.clip(a @ b, -1, 1))
    s = np.linspace(0, 1, 40)[:, None]
    P = SKULL_C + (np.sin((1 - s) * ang) * a + np.sin(s * ang) * b) / sin(ang) * SKULL_R
    if end < SKULL_C[1]:
        y = np.linspace(SKULL_C[1], end, 30)[1:]
        H = np.tile(P[-1], (len(y), 1))
        H[:, 1] = y
        P = np.vstack([P, H])
    else:
        P = P[: np.argmax((P[:, 1] <= end) & (s[:, 0] > .3)) + 1 or None]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    t = np.linspace(0, 1, m)
    P = np.stack([np.interp(t * L[-1], L, P[:, i]) for i in range(3)], 1)
    lift = puff * np.minimum(1, t * 3 + .35) + flare * t ** 2 - curl * np.maximum(t - .72, 0) ** 2 * 8
    return P + out_of(P) * lift[:, None], t


def tint(col, t, root=.62, tip=1.12, by=0.0):
    """Darker at the root, lighter at the tip, every lock a little different."""
    k = (root + (tip - root) * np.minimum(t * 1.5, 1)) * (1 + by)
    return col * (np.round(k * 14) / 14)[:, None]


def hair(g, P, t, w, h, col, blunt=.16):
    prof = np.minimum(1, .5 + t * 2.2) * np.where(t > .55, blunt + (1 - blunt) * np.sqrt(np.maximum(1 - ((t - .55) / .45) ** 2, 0)), 1)
    lock(g, P, out_of(P), w * prof, h * (.35 + .65 * prof), tint(col, t, by=rng.choice([-.07, 0, .07])))


def cap(g, col):
    """What the locks are sewn to, open at the bottom: dark hair outside, a pale lining inside."""
    n, rows = 28, 7
    line = lambda a: np.interp(abs((a + 180) % 360 - 180), [0, 45, 68, 95, 130, 180], [36, 30, 4, -8, -34, -40])  # where it ends
    az = np.arange(n) * 360 / n
    for size, sign, c in ((1.0, 1, col * .55), (.95, -1, mix(col, IVORY, .45) * .9)):
        P = np.array([SKULL_C + way(a, 90 + (line(a) - 90) * i / rows) * SKULL_R * size for i in range(rows + 1) for a in az])
        N = (P - SKULL_C) / SKULL_R ** 2 * sign
        T = [t for i in range(rows) for j in range(n) for a, b in [(i * n + j, i * n + (j + 1) % n)] for t in ((a, b, b + n), (a, b + n, a + n))]
        g.add(P, N, T, c if sign > 0 else c * np.repeat(.4 + .6 * np.arange(rows + 1) / rows, n)[:, None])  # (deep = dark: a hollow, not a disc)


def classic(g, col):
    # a side-parted bob: two combed halves over a fuller layer that turns in at the jaw
    for az in np.linspace(66, 294, 15):
        P, t = drape(way(az, 48), az + rng.uniform(-3, 3), -.62 + .06 * sin(az), 8, .1, .1, .34)
        hair(g, P, t, .235, .12, col, .2)
    for side, a0 in ((1, 62), (-1, 58)):
        for i in range(9):
            u = i / 8
            root = np.array([.3 - .1 * u, 0, -.62 + 1.05 * u]) / SKULL_R
            root[1] = np.sqrt(max(1 - root[0] ** 2 - root[2] ** 2, .02))
            P, t = drape(root, side * (a0 + (184 - a0) * u), -.3 - .1 * (i % 2), 8, .2 + .03 * (i % 2), .05, .3)
            hair(g, P, t, .22, .13, col, .18)
    P, t = drape(way(14, 58), -66, .12, 8, .27, .03)                                # the fringe
    hair(g, P, t, .19, .12, lighter(col, .06))


def long(g, col):
    # parted in the middle, straight past the shoulders, the tips a little out
    for az in np.linspace(62, 298, 16):
        P, t = drape(way(az, 48), az, -1.32 + .1 * sin(az * 3), 8, .09, .14, -.12)
        hair(g, P, t, .22, .1, col, .3)
    for side in (1, -1):
        for i in range(9):
            u = i / 8
            root = np.array([.03 * side, 0, -.7 + 1.1 * u]) / SKULL_R
            root[1] = np.sqrt(1 - root[0] ** 2 - root[2] ** 2)
            P, t = drape(root, side * (60 + 122 * u), -1.0 - .18 * (i % 2), 10, .19 + .03 * (i % 2), .1, -.1)
            hair(g, P, t, .21, .115, col, .25)


def curly(g, col):
    # ringlets all over, bigger toward the outside
    spots = [(0, 88)] + [(a, 66) for a in range(0, 360, 51)] + [(a + 16, 45) for a in range(0, 360, 33)]
    spots += [(a, 25) for a in np.linspace(48, 312, 12)] + [(a, 5) for a in np.linspace(70, 290, 12)] + [(a, -18) for a in np.linspace(84, 276, 10)]
    for n, (az, el) in enumerate(spots):
        d = way(az + rng.uniform(-4, 4), el)
        at = SKULL_C + d * SKULL_R * 1.02
        out = unit(d / SKULL_R)
        down = unit(np.array([0, -1.0, 0]) + out * (.25 + 1.3 * max(sin(radians(el)), 0)))
        s1 = unit(np.cross(down, out if abs(down @ out) < .95 else np.array([1.0, 0, 0])))
        s2 = np.cross(s1, down)
        m, turns, hand = 10, 1.45, (1 if n % 2 else -1)
        t = np.linspace(0, 1, m)
        a = 2 * pi * turns * t * hand + rng.uniform(0, 2 * pi)
        r = .185 * (1 - .4 * t)
        axis = at + out * .2 + down * ((t - .25) * .6)[:, None]
        P = axis + (s1 * np.cos(a)[:, None] + s2 * np.sin(a)[:, None]) * r[:, None]
        N = P - axis
        w = .155 * np.minimum(1, .55 + 2 * t) * np.where(t > .7, .3 + .7 * np.sqrt(np.maximum(1 - ((t - .7) / .3) ** 2, 0)), 1)
        lock(g, P, N / np.linalg.norm(N, axis=1, keepdims=True), w, w * .8, tint(col, t, .7, 1.12, rng.choice([-.07, 0, .06])), sides=(0, 1, 3, 5, 6))


def spiky(g, col):
    # thick points swept up and back
    spots = [(0, 82, .7)] + [(a, 58, .72) for a in range(0, 360, 60)] + [(a + 15, 34, .64) for a in range(0, 360, 30)]
    spots += [(a, 8, .5) for a in np.linspace(70, 290, 12)] + [(a, -20, .42) for a in np.linspace(105, 255, 9)]
    for az, el, size in spots:
        d = way(az + rng.uniform(-5, 5), el)
        out = unit(d / SKULL_R)
        size *= rng.uniform(.88, 1.12)
        t = np.linspace(0, 1, 6)
        lean = np.array([0, .55 if el > 0 else -.35, .5])
        P = SKULL_C + d * SKULL_R * .94 + out * (t * size)[:, None] + lean * (t ** 2 * size * .6)[:, None]
        front = unit(np.cross(np.cross(out, lean), out) + 1e-6)
        w = .31 * (1 - t) ** .8 + .012
        lock(g, P, np.tile(front, (6, 1)), w, w * .8, tint(col, t, .6, 1.2, rng.choice([-.06, 0, .06])))


WIGS = (("classic", classic, "C4552C"), ("curly", curly, "F2B640"), ("long", long, "EC70AC"), ("spiky", spiky, "3EB2BE"))


def build():
    made = {"Mannequin": mannequin()}
    for name, make, hexcode in WIGS:
        g = Geo()
        cap(g, color(hexcode))
        make(g, color(hexcode))
        save("Wig_" + name, {"Wig": g.finish(ao=.5, step=.2)})
        made[name] = g
    return made


def picture(prefix):
    """The saved meshes as the game shows them: every wig on a mannequin, and from below on its own."""
    import base64, re
    def load(name):
        s = open(os.path.join(mk.ROOT, "src", "shared", "meshes", name + ".luau"), encoding="utf-8").read()
        n, t = map(int, re.search(r"n = (\d+), t = (\d+)", s).groups())
        lo, hi = (np.array([float(x) for x in re.search(k + r" = \{([^}]*)\}", s).group(1).split(",")]) for k in ("lo", "hi"))
        cols = np.array([mk.hex_rgb(h) for h in re.findall(r'"(#\w{6})"', s)]) / 255
        blob = base64.b64decode(re.search(r'data = \{"([^"]*)"', s).group(1))
        P = lo + np.frombuffer(blob, "<u2", 3 * n).reshape(-1, 3) / 65535 * (hi - lo)
        o = np.frombuffer(blob, "u1", 2 * n, 6 * n).reshape(-1, 2) / 255 * 2 - 1
        z = 1 - np.abs(o).sum(1)
        x, y = np.where(z[:, None] < 0, (1 - np.abs(o[:, ::-1])) * np.where(o >= 0, 1, -1), o).T
        N = np.stack([x, y, z], 1)
        C = cols[np.frombuffer(blob, "u1", n, 12 * n)]
        return P, np.frombuffer(blob, "<u2", 3 * t, 22 * n).reshape(-1, 3).astype(int), C ** 2.2, N / np.linalg.norm(N, axis=1, keepdims=True)
    def move(o, x, y=0, r=None):
        R = np.eye(3) if r is None else r
        return o[0] @ R.T + [x, y, 0], o[1], o[2], o[3] @ R.T
    from propkit import rot
    back = np.array([(-30, -30, 6), (30, -30, 6), (30, 30, 6), (-30, 30, 6)], float)
    pink = np.tile([*(np.array([1, .77, .83]) ** 2.2) * .62, 1.62], (4, 1))
    wall = (back, np.array([(0, 1, 2), (0, 2, 3)]), pink)
    dummy, wigs = load("Mannequin"), [load("Wig_" + w[0]) for w in WIGS]
    row = [wall] + [move(dummy, 5.6 - 2.8 * i) for i in range(5)] + [move(w, 2.8 - 2.8 * i) for i, w in enumerate(wigs)]
    mk.bl_render(row, prefix, [("front", (0, .6, -20), (0, -.15, 0), 14.6), ("turn", (-13, 5, -16), (0, -.15, 0), 15)], (1800, 620), art=[])
    under = [wall] + [move(w, 4.2 - 2.8 * i, 0, rot(-.75, .3, .25)) for i, w in enumerate(wigs)]
    mk.bl_render(under, prefix, [("under", (0, 0, -20), (0, 0, 0), 12.4)], (1800, 520), art=[])
    film = [wall, move(dummy, 1.15, -.25), move(dummy, -1.15, -.25), move(wigs[0], 1.15, -.25), move(wigs[1], -1.15, 1.5, rot(0, 0, .35))]
    mk.bl_render(film, prefix, [("film", (0, .5, -8.6), (0, .1, 0), 1, 40)], (976, 560), art=[])


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--only-picture" not in args:
        build()
    if args:
        picture(args[0])
