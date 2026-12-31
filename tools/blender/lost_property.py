"""The "lost property" haircut surprise: a TV remote, half a sandwich and a tiny shoe, found in somebody's hair.

    blender -b --factory-startup --python-exit-code 1 -P tools/blender/lost_property.py      -> src/shared/meshes/LostProperty.luau

Item space, in studs: the origin is where the fingers pinch, +Y is the way out of the hair, -Z is the side shown to the player.
The sheet (design/art/surprises/lostproperty/sheet.py) draws the same curves at DETAIL 3, so this imports without Blender.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshkit as mk

PI = math.pi
DETAIL = 1
SCALE = 1.2                                          # the shapes below are drawn at 1; half a head long reads on a phone
PALETTE = {
    "remote": dict(shell="#454C6B", face="#DCD6C4", power="#E8363B", key="#59608A", green="#4DB06A", yellow="#FFC23D", blue="#3F8FE0", window="#6E1530", tape="#B4B9C2"),
    "sandwich": dict(bread="#F8E3B6", crust="#B56E2E", cheese="#FFC02E", ham="#F2939B", lettuce="#6DBE45", tomato="#DE4433"),
    "shoe": dict(canvas="#1FA99F", rubber="#FBF4E4", stripe="#FF6A52", star="#FFC93C", lace="#FFFFFF", lining="#E9CFA6", tread="#CDBE9F"),
}
ITEMS = list(PALETTE)
# found = the height on the item where the hair closes round it while it is stuck; limit = triangles it may have
SPEC = {"remote": dict(found=-.23, limit=420), "sandwich": dict(found=-.13, limit=420), "shoe": dict(found=-.27, limit=520)}


def col(item, name, k=1.0):
    return np.clip(np.array(mk.hex_rgb(PALETTE[item][name])) / 255 * k, 0, 1)


def unit(a):
    a = np.asarray(a, float)
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


# ------------------------------------------------------------------------------------------- shapes
def rounded(pts):
    """[(x, y, radius)] counter-clockwise -> outline with its corners rounded."""
    P, out = np.array([p[:2] for p in pts], float), []
    for i, (_, _, r) in enumerate(pts):
        a, b, c = P[i - 1], P[i], P[(i + 1) % len(P)]
        if r <= 0:
            out.append(b)
            continue
        n = 2 * DETAIL
        for t in np.linspace(0, 1, n + 1):          # a quadratic bend: near enough to an arc
            p, q = b + unit(a - b) * r, b + unit(c - b) * r
            out.append(p * (1 - t) ** 2 + b * 2 * t * (1 - t) + q * t * t)
    return np.array(out)


def smooth(g, P, T, C, away=None):
    """Triangles with soft normals, facing away from their middle. C = one colour, or one per triangle (a hard edge between colours)."""
    P, T = np.asarray(P, float), np.asarray(T, int)
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    ok = np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-10
    T = T[ok]
    N = mk.smooth_normals(P, T)
    if (N * (P - (P.mean(0) if away is None else away))).sum() < 0:
        N = -N
    if np.ndim(C) == 1:
        return g.add(P, N, T, C)
    C = np.asarray(C)[ok]
    for c in np.unique(C, axis=0):
        g.add(P, N, T[(C == c).all(1)], c)


def plate(g, Q, z0, z1, top, side, b=.02, back=True):
    """An outline (counter-clockwise from +Z, star-shaped round its middle) between z0 (the shown side) and z1, the front edge and, with
    back, the back edge chamfered. side = a colour, or one per edge i -> i + 1. Returns the outline inside the chamfer."""
    Q = np.asarray(Q, float)
    n = len(Q)
    side = np.broadcast_to(side, (n, 3))
    e = unit(np.roll(Q, -1, 0) - Q)
    en = np.stack([e[:, 1], -e[:, 0]], 1)
    vn = unit(en + np.roll(en, 1, 0))
    inner = Q - vn * (b / np.maximum(.5, (vn * en).sum(1)))[:, None]
    lip = inner if b else Q
    for z, s, ring in ((z0, -1, lip), (z1, 1, lip if back else Q)):
        P = np.c_[np.r_[ring, [ring.mean(0)]], np.full(n + 1, z)]
        g.add(P, np.tile([0, 0, s], (n + 1, 1)), [(i, (i + 1) % n, n) for i in range(n)], top)
    rows = [(lip, z0, -.9), (Q, z0 + b, -.15), (Q, z1 - b, .15), (lip, z1, .9)] if back and b else [(lip, z0, -.9), (Q, z0 + b, 0), (Q, z1, 0)] if b else [(Q, z0, 0), (Q, z1, 0)]
    for i in range(n):
        j, P, N, T = (i + 1) % n, [], [], []
        soft = [vn[k] if en[k - 1] @ en[k] > .5 else en[i] for k in (i, j)]
        for ring, z, nz in rows:
            for k, m in ((i, soft[0]), (j, soft[1])):
                P.append((*ring[k], z))
                N.append((*m, nz))
        for r in range(len(rows) - 1):
            T += [(2 * r, 2 * r + 1, 2 * r + 3), (2 * r, 2 * r + 3, 2 * r + 2)]
        g.add(P, unit(N), T, side[i])
    return lip


def button(g, Q, z, h, c, b=.012):
    """A key on the shown side: its face and sloping edge, nothing underneath."""
    Q = np.asarray(Q, float)
    n, m = len(Q), Q.mean(0)
    top = m + (Q - m) * (1 - b / np.linalg.norm(Q - m, axis=1).max())
    out = unit(Q - m)
    P = np.r_[np.c_[top, np.full(n, z - h)], np.c_[Q, np.full(n, z)]]
    N = np.r_[np.c_[out * .35, np.full(n, -.94)], np.c_[out, np.full(n, -.35)]]
    T = [(0, i, i + 1) for i in range(1, n - 1)] + [t for i in range(n) for j in [(i + 1) % n] for t in ((i, j, n + j), (i, n + j, n + i))]
    g.add(P, unit(N), T, c)


def disc(x, y, r, n):
    a = np.arange(n * DETAIL) * 2 * PI / (n * DETAIL) + PI / n
    return np.c_[x + r * np.cos(a), y + r * np.sin(a)]


def rect(x, y, w, h):
    return np.array([(x - w / 2, y - h / 2), (x + w / 2, y - h / 2), (x + w / 2, y + h / 2), (x - w / 2, y + h / 2)])


def band(g, path, across, half, thick, c):
    """A flat strap along a path: half wide along `across`, thick through. Its ends are meant to sink into something."""
    path, across = np.asarray(path, float), np.asarray(across, float)
    tan = unit(np.gradient(path, axis=0))
    up = unit(np.cross(tan, across))
    n = len(path)
    P = np.concatenate([path + across * half * s + up * thick / 2 * t for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for k in range(4):                              # four flat sides, bent along the path
        a, b = k * n, (k + 1) % 4 * n
        N = (up * (-1, 0, 1, 0)[k] + across * (0, 1, 0, -1)[k])
        g.add(np.r_[P[a:a + n], P[b:b + n]], np.r_[N, N], [t for i in range(n - 1) for t in ((i, i + 1, n + i + 1), (i, n + i + 1, n + i))], c)


# ------------------------------------------------------------------------------------------- the three things
def remote(g):
    c = lambda n, k=1.0: col("remote", n, k)
    front = -.085
    body = rounded([(-.165, .15, .07), (-.14, -.42, .1), (-.17, -.89, .09), (.17, -.89, .09), (.14, -.42, .1), (.165, .15, .07)])
    face = plate(g, body, front, .085, c("shell"), c("shell"), b=.03)
    button(g, face, front, .012, c("face"))
    z = front - .012
    button(g, rect(0, .094, .15, .042), z, .008, c("window"), .008)
    button(g, disc(0, -.005, .062, 8), z, .035, c("power"), .016)
    for i in range(9):
        button(g, rect((i % 3 - 1) * .078, -.135 - i // 3 * .088, .062, .062), z, .024, c("key"))
    button(g, disc(0, -.485, .1, 10), z, .018, c("shell"))
    button(g, disc(0, -.485, .042, 6), z - .018, .014, c("face"))
    for i, k in enumerate(("power", "green", "yellow", "blue")):
        button(g, rect((i - 1.5) * .058, -.665, .046, .075), z, .024, c(k))
    button(g, rect(0, -.785, .13, .036), z, .008, c("key"), .006)
    # the battery cover is long gone: two turns of silver tape, a little askew
    y0, y1, w, d = -.6, -.76, .178, .096
    ring = [(-w + .03, -d), (w - .03, -d), (w, -d + .03), (w, d - .03), (w - .03, d), (-w + .03, d), (-w, d - .03), (-w, -d + .03)]
    back = [(x, y + .03 * x / w, zz) for y in (y0, y1) for x, zz in ring[2:]]          # round the back only: the keys stay free
    n = len(ring) - 2
    N = [unit((x / w, 0, zz / d)) for _, _ in enumerate((0, 1)) for x, zz in ring[2:]]
    g.add(back, N, [t for i in range(n - 1) for t in ((i, i + 1, n + i + 1), (i, n + i + 1, n + i))], c("tape"))


def slice_outline(grow=0.0):
    """Half a slice, cut side up, with a bite out of its +X corner. Returns the outline and True for every edge with crust on it."""
    top, tip, half = .12 + grow, -.42 - grow, .5 + grow
    left = rounded([(-half, top, 0), (-half + .02, top - .07, .03), (0, tip - .05, .12), (.285, -.137, 0)])[:-1]      # (the last one: where the bite starts)
    bite = []
    cusp = np.array([(.285, -.137), (.268, -.03), (.198, .045), (.178, top)])
    for p, q in zip(cusp, cusp[1:]):                 # three teeth
        w = np.linspace(0, 1, 2 * DETAIL + 1)[:-1, None]
        bite.append(p + (q - p) * w + np.array([p[1] - q[1], q[0] - p[0]]) * 1.3 * w * (1 - w))
    Q = np.r_[left, np.concatenate(bite), cusp[-1:]]
    n = len(left)
    crust = np.array([i < n for i in range(len(Q))])
    crust[-1] = False                                # the cut side
    return Q, crust


def sandwich(g):
    c = lambda n, k=1.0: col("sandwich", n, k)
    Q, crust = slice_outline()
    edge = np.where(crust[:, None], c("crust"), c("bread", .97))
    plate(g, Q, -.19, -.075, c("bread"), edge, b=.026, back=False)
    with g.at(s=(1, 1, -1)):
        plate(g, Q, -.19, -.075, c("bread"), edge, b=.026, back=False)
    # what is inside only shows its edges
    for name, z0, z1, k, up in (("cheese", -.078, -.05, .985, .012), ("ham", -.05, .003, .97, .02), ("tomato", .003, .078, .96, .024)):
        F = Q * k + [0, up]
        n = len(F)
        e = unit(np.roll(F, -1, 0) - F)
        for i in range(n):
            j = (i + 1) % n
            m = (e[i][1], -e[i][0], 0)
            g.add([(*F[i], z0), (*F[j], z0), (*F[j], z1), (*F[i], z1)], [m] * 4, [(0, 1, 2), (0, 2, 3)], c(name))
        if name != "ham":                            # the lips that stand proud of the bread
            for z, s in ((z0, -1), (z1, 1)):
                g.add([(F[0][0], F[0][1], z), (F[-1][0], F[-1][1], z), (Q[-1][0], .08, z), (Q[0][0], .08, z)], [(0, 0, s)] * 4, [(0, 1, 2), (0, 2, 3)], c(name))
    # a frill of lettuce all round, but not where they bit it
    d = np.r_[0, np.cumsum(np.linalg.norm(np.roll(Q, -1, 0) - Q, axis=1))]
    stop = d[crust.sum()]                            # up to the bite; and along the cut side
    s = np.r_[np.linspace(d[-2] + .02, d[-1], 9 * DETAIL)[:-1], np.linspace(d[-1], d[-1] + stop - .03, 13 * DETAIL)]
    closed = np.r_[Q, Q[:1]]
    at = np.stack([np.interp(s % d[-1], d, closed[:, k]) for k in (0, 1)], 1)
    t = unit(np.gradient(at, axis=0))
    out = np.stack([t[:, 1], -t[:, 0]], 1)
    wave = np.sin(np.arange(len(s)) * PI * .74 / DETAIL + .6)
    A = np.c_[at - out * .05, np.full(len(s), .003)]
    M = np.c_[at + out * (.034 + .016 * wave)[:, None], .003 + .034 * wave]
    n = len(s)
    P = np.r_[A, M]
    T = [q for i in range(n - 1) for q in ((i, i + 1, n + i + 1), (i, n + i + 1, n + i))]
    N = mk.smooth_normals(P, np.array(T))
    shade = np.r_[np.tile(c("lettuce", .72), (n, 1)), np.array([c("lettuce", 1.02 + .1 * w) for w in wave])]
    N = unit(N * np.where(N[:, 2:] < 0, -1, 1) + [0, 0, .3])
    g.add(P + N * .004, N, T, shade)
    g.add(P - N * .004, -N, T, shade * .93)
    # one corner of the cheese has flopped over the front
    F = np.array([(-.30, .135, -.07), (.03, .135, -.07), (-.30, .118, -.197), (.03, .118, -.197), (-.235, .02, -.207), (-.05, .02, -.207), (-.15, -.085, -.2)])
    g.add(F + [0, .008, -.004], unit([(0, 1, 0), (0, 1, 0), (0, .7, -.7), (0, .7, -.7), (0, 0, -1), (0, 0, -1), (0, 0, -1)]), [(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4), (4, 5, 6)], c("cheese", 1.0))


def in_item(p):
    """Shoe space (toe, up, across) -> item space: it hangs by its heel, its side to the player."""
    p = np.asarray(p, float)
    return np.stack([.25 - p[..., 1], -.045 - p[..., 0], p[..., 2]], -1)


def foot(t0, t1, heel, toe, n):
    """Outline of a foot from heel t0 to toe t1, half as wide as heel / toe there. The toe lies between the last point and the first."""
    a = (np.arange(n) + .5) * 2 * PI / n
    f = lambda v, e: np.sign(v) * np.abs(v) ** e
    x = f(np.cos(a), .85)
    return np.c_[(t0 + t1) / 2 + (t1 - t0) / 2 * x, (heel + (toe - heel) * (x + 1) / 2) * f(np.sin(a), .85)]


def shoe(g):
    c = lambda n, k=1.0: col("shoe", n, k)
    n = 12 * DETAIL

    def tower(rows, colour, cap=None, away=None):
        R = [in_item(np.c_[o[:, 0], np.full(n, u), o[:, 1]]) for u, *o_ in rows for o in [foot(*o_, n)]]
        P, T, C = np.concatenate(R), [], []
        for k in range(len(R) - 1):
            for i in range(n):
                j = (i + 1) % n
                q = colour(k, i)
                T += [(k * n + i, k * n + j, k * n + n + j), (k * n + i, k * n + n + j, k * n + n + i)]
                C += [q, q]
        smooth(g, P, T, C, away)
        return R

    # sole: cream rubber with a coral line round it
    S = tower([(0, .015, .745, .135, .165), (.03, -.022, .788, .166, .198), (.062, -.022, .788, .167, .199), (.1, -.015, .775, .16, .19), (.105, .02, .72, .13, .16)],
              lambda k, i: c("stripe") if k == 1 else c("rubber"))
    g.add(np.r_[S[0], [S[0].mean(0)]], np.tile([1, 0, 0], (n + 1, 1)), [(i, (i + 1) % n, n) for i in range(n)], c("tread"))
    # upper: canvas, with a rubber toe
    toe = lambda k, i: k < 2 and math.cos((i + 1) * 2 * PI / n) > .42
    rows = [(.095, 0, .752, .148, .176), (.18, -.004, .738, .15, .172), (.25, 0, .65, .148, .142), (.33, .002, .48, .14, .118), (.5, -.012, .375, .145, .128)]
    U = tower(rows, lambda k, i: c("rubber") if toe(k, i) else c("canvas"))
    # collar, and down inside
    P = [in_item(np.c_[o[:, 0], np.full(n, u), o[:, 1]]) for u, *q in ((.5, -.012, .375, .145, .128), (.522, .012, .35, .123, .106), (.5, .035, .328, .1, .084)) for o in [foot(*q, n)]]
    ring = lambda A, B, m, q: g.add(np.r_[A, B], m, [t for i in range(n) for j in [(i + 1) % n] for t in ((i, j, n + j), (i, n + j, n + i))], q)
    mid = in_item((.17, .5, 0))
    out = unit((P[0] - mid) * [0, 1, 1])
    ring(P[0], P[1], unit(np.r_[out + [-.4, 0, 0], np.tile([-1., 0, 0], (n, 1))]), c("canvas", 1.1))
    ring(P[1], P[2], unit(np.r_[np.tile([-1., 0, 0], (n, 1)), -out + [-.5, 0, 0]]), c("lining"))
    low = in_item(np.c_[foot(.05, .32, .09, .075, n)[:, 0], np.full(n, .36), foot(.05, .32, .09, .075, n)[:, 1]])
    ring(P[2], low, unit(np.r_[-out, -out]), c("lining", .75))
    g.add(np.r_[low, [low.mean(0)]], np.tile([-1, 0, 0], (n + 1, 1)), [(i, (i + 1) % n, n) for i in range(n)], c("lining", .45))
    # three laces over the instep, and a bow
    for u, t1, heel, wide in ((.262, .628, .147, .138), (.31, .528, .142, .124), (.36, .458, .14, .12)):
        o = foot(.0, t1, heel, wide, 10 * DETAIL)
        k = 2 * DETAIL
        arc = np.r_[o[-k:], o[:k]]
        path = in_item(np.c_[arc[:, 0] + .014, np.full(len(arc), u + .018), arc[:, 1] * 1.04])
        path[[0, -1]] += in_item((-.03, -.035, 0)) - in_item((0, 0, 0))
        band(g, path, unit(in_item((-.6, .8, 0)) - in_item((0, 0, 0))), .017, .022, c("lace"))
    knot = np.array((.455, .405, 0))
    for s in (-1, 1):
        a = np.linspace(0, 2 * PI, 6 * DETAIL, endpoint=False)
        r = np.c_[.012 + .085 * (1 - np.cos(a)), .055 * np.sin(a) * (1 - .3 * np.cos(a))]          # a loop from the knot outwards
        Q = [knot + np.array([.045 * x / .17 + y * .55, .02 - .035 * x / .17 - y * .83 + .03 * math.sin(x * 18), s * x]) for x, y in r]
        lift = np.array([.83, .55, 0]) * .014
        up = in_item((.83, .55, 0)) - in_item((0, 0, 0))
        m = len(Q)
        F = in_item(np.array(Q))
        dz = in_item(lift) - in_item((0, 0, 0))
        mid2 = F.mean(0)
        for k in (1, -1):
            g.add(np.r_[F + dz * k, [mid2 + dz * k]], np.tile(up * k, (m + 1, 1)), [(i, (i + 1) % m, m) for i in range(m)], np.r_[np.tile(c("lace"), (m, 1)), [c("lace", .8)]])
        rim = unit(F - mid2)
        g.add(np.r_[F + dz, F - dz], np.r_[rim, rim], [t for i in range(m) for j in [(i + 1) % m] for t in ((i, j, m + j), (i, m + j, m + i))], c("lace", .96))
    band(g, in_item([knot + (.02, .0, -.03), knot + (.035, .012, 0), knot + (.02, .0, .03)]), unit(in_item((-.6, .8, 0)) - in_item((0, 0, 0))), .026, .04, c("lace"))
    # a star on each side of the ankle
    for s in (-1, 1):
        a = PI / 2 + np.arange(10) * PI / 5
        r = np.where(np.arange(10) % 2 == 0, .088, .04)
        Q = np.c_[.185 + r * np.cos(a), .345 + r * np.sin(a), np.full(10, s * .128)]
        g.add(in_item(np.r_[Q, [(.185, .345, s * .143)]]), np.tile([0, 0, s], (11, 1)), [(i, (i + 1) % 10, 10) for i in range(10)], c("star"))
    # the tab on the heel: this is what the fingers take
    a = np.linspace(-PI / 2, PI / 2, 5 * DETAIL)
    band(g, in_item(np.c_[.03 - .125 * np.cos(a), .37 + .085 * np.sin(a), 0 * a]), (0, 0, 1), .042, .024, c("stripe"))


BUILD = dict(remote=remote, sandwich=sandwich, shoe=shoe)
OFFSET = dict(remote=(0, 0, 0), sandwich=(.16, 0, 0), shoe=(.12, 0, 0))      # the grip lands on the origin


def build(g, name):
    x, y, z = np.array(OFFSET[name]) * SCALE
    with g.at(x, y, z, s=(SCALE,) * 3):
        BUILD[name](g)


# ------------------------------------------------------------------------------------------- the mesh module
def main():
    from propkit import Geo
    P, N, C, T, tags, items, nv, nt = [], [], [], [], [], [], 0, 0
    for i, name in enumerate(ITEMS):
        g = Geo()
        build(g, name)
        m = g.finish(ao=.42, step=.05, levels=10)
        lo, hi = m["P"].min(0), m["P"].max(0)
        print(name, len(m["T"]), "triangles,", len(m["P"]), "vertices, size", np.round(hi - lo, 3))
        assert len(m["T"]) <= SPEC[name]["limit"], name
        assert np.isfinite(m["N"]).all() and lo[1] < SPEC[name]["found"] < 0 < hi[1], name
        P.append(m["P"]); N.append(m["N"]); C.append(m["C"]); T.append(m["T"] + nv); tags.append(np.full(len(m["P"]), i))
        v = lambda a: "{%.4f, %.4f, %.4f}" % tuple(a)
        items.append("\t\t%s = {tris = {%d, %d}, lo = %s, hi = %s, found = %.2f},\n" % (name, nt + 1, nt + len(m["T"]), v(lo), v(hi), SPEC[name]["found"]))
        nv, nt = nv + len(m["P"]), nt + len(m["T"])
    P, N, C, T, tags = map(np.concatenate, (P, N, C, T, tags))
    colors, ids = np.unique(np.round(C * 255 / 3).astype(int) * 3, axis=0, return_inverse=True)
    assert len(colors) <= 256, len(colors)
    fields = "\t-- origin = where the fingers pinch, +Y = out of the hair, -Z = the side to show. tris = first and last triangle of the item;\n"
    fields += "\t-- found = the height on it where the hair closes round it while it is stuck.\n\titems = {\n" + "".join(items) + "\t},\n"
    mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), "LostProperty", dict(
        positions=P, normals=N, uvs=np.zeros((nv, 2)), color=ids.ravel(), tag=tags, tris=T, skin_ids=np.zeros((nv, 4), int), skin_w=np.tile([1.0, 0, 0, 0], (nv, 1)),
        bones=[("Root", None, (0, 0, 0))], tags=ITEMS, colors=["#%02x%02x%02x" % tuple(np.minimum(c, 255)) for c in colors]), "lost_property.py", fields=fields)
    print("LostProperty", nt, "triangles", nv, "vertices", len(colors), "colours")


if __name__ == "__main__":
    main()
