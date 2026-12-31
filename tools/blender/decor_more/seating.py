"""The sofas, chairs and poufs. Drawn first in design/art/decor_more/seating.py. One function per piece, see kit.py."""
import meshkit as mk
from meshkit import smooth_normals

from kit import PI, mix, np, paint, smooth_path, unit


def sheet(g, P, lo, hi, *, loop=False, out=None, caps=False, dark=None):
    """A smooth skin over a grid of points P[u, v]. loop: v closes on itself. out: a point inside it (the skin faces away from it).
    lo -> hi by height, dark = [u, v] 0..1 how much a point lies in a fold. caps close the ends of a loop."""
    P = np.asarray(P, float)
    nu, nv, _ = P.shape
    V = P.reshape(-1, 3)
    T = []
    for i in range(nu - 1):
        for j in range(nv if loop else nv - 1):
            a, b = i * nv + j, i * nv + (j + 1) % nv
            T += [(a, b, b + nv), (a, b + nv, a + nv)]
    T = np.array(T)
    N = smooth_normals(V, T)
    if out is not None and ((V - out) * N).sum() < 0:
        N = -N
    y = V[:, 1:2]
    C = mix(paint(lo), paint(hi), (y - y.min()) / max(np.ptp(y), 1e-6))
    if dark is not None:
        C = C * (1 - .4 * np.asarray(dark, float).reshape(-1, 1))
    g.add(V, N, T, C)
    if caps:
        for k in (0, -1):
            ring, m = P[k], P[k].mean(0)
            n = unit(np.cross(ring[1] - ring[0], ring[nv // 2] - ring[0]))
            n = n if n @ (m - P[1 if k == 0 else -2].mean(0)) > 0 else -n
            puff = m + n * .08
            g.add(np.vstack([ring, puff]), np.vstack([unit_rows(ring - m) * .6 + n * .8, n]), [(j, (j + 1) % nv, nv) for j in range(nv)],
                  np.vstack([C[:nv] if k == 0 else C[-nv:], paint(hi)[None]]))


def unit_rows(a):
    return a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)


def tufts(g, w, h, nx, ny, x, y, z, r, lo, hi, deep=.13):
    """A diamond buttoned panel in the X-Y plane that faces +Z. nx and ny count half diamonds. A button sits on every second crossing."""
    V, C, T = [], [], []
    for i in range(nx + 1):
        for j in range(ny + 1):
            inner = 0 < j < ny and 0 < i < nx
            button = (i + j) % 2 == 0 and inner
            V.append((w * (i / nx - .5), h * (j / ny - .5), 0 if button or not inner else deep))
            C.append(mix(paint(lo), paint(hi), 0 if button else .45 + .55 * j / ny))
    at = lambda i, j: i * (ny + 1) + j
    for i in range(nx):
        for j in range(ny):
            a, b, c, d = at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)
            T += [(a, b, c), (a, c, d)] if (i + j) % 2 == 0 else [(a, b, d), (b, c, d)]        # the folds run from button to button
    V = np.array(V)
    N = smooth_normals(V, np.array(T))
    N = N * np.sign(N[:, 2:])
    with g.at(x, y, z, r):
        g.add(V, N, T, np.array(C))
        for i in range(1, nx):
            for j in range(1, ny):
                if (i + j) % 2 == 0:
                    g.add(np.array([[c * .055, s * .055, .015] for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1))] + [[0, 0, .05]]) + V[at(i, j)],
                          [(1, 0, .5), (0, 1, .5), (-1, 0, .5), (0, -1, .5), (0, 0, 1)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], paint(lo) * .8)


def legs(g, c, x, z, h=.5, r=.14, splay=.1, back=None):
    for a in (-1, 1):
        for b, zz in ((1, z), (-1, back or z)):
            g.tube([(a * x, h, b * zz), (a * (x + splay), 0, b * (zz + splay))], r, c, seg=7, r2=r * .62)


def long_wait(g):
    g.ao = .5
    g.cushion(5.7, .7, 2.35, 0, .78, 0, "velvet_lo", "velvet", e=9)
    g.cushion(5.5, 2.0, .62, 0, 1.68, -.92, "velvet_lo", "velvet", e=7, r=(-.13, 0, 0))
    for a in (-1, 1):
        g.cushion(.7, 1.62, 2.5, a * 2.8, 1.3, .04, "velvet_lo", "velvet_hi", e=4.5)
    for i in (-1, 0, 1):
        g.cushion(1.64, .56, 2.0, i * 1.63, 1.33, .2, "velvet", "velvet_hi", e=5, dent=.05)
        g.cushion(1.6, 1.3, .66, i * 1.63, 2.2, -.52, "velvet", "velvet_hi", e=4, r=(-.22, .03 * i, 0))
    g.cushion(1.05, 1.05, .46, -1.95, 2.02, .05, "rose_lo", "rose_hi", e=3.2, r=(-.34, .1, .2))
    g.cushion(1.0, 1.0, .46, 1.72, 1.99, .02, "mustard_lo", "mustard", e=3.2, r=(-.36, -.15, -.32))
    # the throw: over the right arm, a fringe on its end
    w = [(2.42, 1.72), (2.44, 2.05), (2.62, 2.16), (2.98, 2.16), (3.17, 2.04), (3.21, 1.6), (3.2, 1.1)]
    sheet(g, [[(x, y + .02 * np.sin(5 * k), .35 + (k - 1.5) * .37) for k in range(4)] for x, y in w], "cream", "white", out=np.array([2.8, 1.4, .35]))
    for k in range(6):
        g.box(.05, .17, .11, 3.2, 1.03, -.17 + k * .21, "mustard", b=0)
    legs(g, "walnut", 2.45, .85)


def two_of_us(g):
    g.ao = .5
    ribs, per = 11, 3
    rows = [(.86, .55, 0), (.86, 1.3, .3), (.84, 2.2, .55), (.88, 1.0, 1), (1.0, 1.06, 1), (1.11, .97, 1), (1.12, 2.0, .5), (1.06, .5, 0)]
    P, D = [], []
    for u in range(ribs * per + 1):
        a = PI * (-.09 + 1.18 * u / (ribs * per))
        b = abs(np.sin(PI * u / per))                        # 0 in the seams between two channels
        top = 2.62 - .75 * max(0, abs(u / (ribs * per) - .5) * 2 - .45) ** 1.6 * 1.9
        ring, dark = [], []
        for k, (r, y, t) in enumerate(rows):
            y = top * y + (.1 * b if k == 4 else 0) if k in (3, 4, 5) else y * (top / 2.62) ** (y > 1)
            swell = (-.13 if k < 3 else .1 if k > 5 else 0) * b
            ring.append(((2.12 * r + swell) * np.cos(a), y, -(1.18 * r + swell) * np.sin(a) * 1.02))
            dark.append(1 - b)
        P.append(ring)
        D.append(dark)
    sheet(g, P, "boucle_lo", "boucle", loop=True, out=None, caps=True, dark=D)
    if (g.N[0] * (g.P[0] - [0, 1.5, 0])).sum() < 0:
        g.N[0] *= -1
    for y, h, k, lo, hi in ((.72, .62, 1.0, "boucle_lo", "boucle"), (1.24, .58, .9, "boucle", "white")):
        g.pil(4.05 * k, h, 2.3 * k, 0, y, .1, lo, n=5, e=3)
        g.C[-1] = mix(paint(lo), paint(hi), np.clip((g.P[-1][:, 1:2] - y) / h + .5, 0, 1))
    g.cushion(1.05, 1.0, .5, .95, 1.98, -.12, "clay", "coral", e=2.4, r=(-.3, -.35, 0))
    for x, z in ((-1.4, .5), (1.4, .5), (-1.3, -.55), (1.3, -.55)):
        g.ball(.5, .48, .5, x, .24, z, "oak", n=2)


def button_down(g):
    g.ao = .5
    g.cushion(5.4, .7, 2.3, 0, .78, .05, "oxblood_lo", "oxblood", e=10)
    g.box(5.2, 1.7, .5, 0, 1.6, -.95, "oxblood", b=.1)
    tufts(g, 4.7, 1.15, 14, 4, 0, 1.92, -.7, (-.16, 0, 0), "oxblood_lo", "oxblood_hi", .15)
    g.tube([(-2.9, 2.42, -.98), (2.9, 2.42, -.98)], .4, "oxblood_hi", seg=10)
    for a in (-1, 1):
        g.box(.5, 1.7, 2.2, a * 2.62, 1.38, .1, "oxblood", b=.08)
        g.tube([(a * 2.72, 2.27, -1.05), (a * 2.72, 2.27, 1.26)], .41, "oxblood_hi", seg=10, caps=False)
        g.disc(.4, .06, a * 2.72, 2.27, 1.27, "oxblood", seg=10, b=.02)
        g.box(.42, 1.45, .06, a * 2.64, 1.2, 1.22, "oxblood", b=.02)
        for k in range(10):
            t = k * PI / 5
            g.ball(.1, .1, .07, a * 2.72 + .31 * np.cos(t), 2.27 + .31 * np.sin(t), 1.31, "gold", n=1)
    for i in (-1, 1):
        g.cushion(2.3, .55, 2.0, i * 1.17, 1.3, .28, "oxblood", "oxblood_hi", n=4, e=5.5, dent=.05)
    for x, z in ((-2.5, .95), (2.5, .95), (-2.5, -.85), (2.5, -.85)):
        g.ball(.52, .5, .52, x, .25, z, "walnut", n=2)


def corner_office(g):
    g.ao = .5
    g.cushion(6.2, .62, 2.2, .1, .68, -1.35, "denim_lo", "denim", e=10)
    g.cushion(2.2, .62, 2.95, -1.95, .68, 1.0, "denim_lo", "denim", e=10)
    g.cushion(6.2, 1.95, .55, .1, 1.62, -2.18, "denim_lo", "denim", e=8, r=(-.09, 0, 0))
    g.cushion(.55, 1.7, 3.0, -2.9, 1.4, -.85, "denim_lo", "denim", e=6)
    g.cushion(.62, 1.45, 2.3, 2.95, 1.2, -1.2, "denim_lo", "denim_hi", e=4.5)
    g.cushion(2.02, .55, 3.75, -1.72, 1.2, .5, "denim", "denim_hi", e=7, n=4, dent=.05)
    for x in (.18, 1.83):
        g.cushion(1.64, .55, 2.05, x, 1.2, -1.0, "denim", "denim_hi", e=5, dent=.05)
    for i, x in enumerate((-1.62, .15, 1.85)):
        g.cushion(1.6, 1.25, .62, x, 1.98, -1.7, "denim", "denim_hi", e=4, r=(-.24, .05 * (i - 1), 0))
    g.cushion(1.0, 1.0, .45, -2.18, 1.92, -.8, "mustard_lo", "mustard", e=3.2, r=(-.25, .75, .1))
    g.cushion(.95, .95, .45, 2.15, 1.85, -1.05, "boucle_lo", "boucle", e=3.2, r=(-.35, -.25, -.25))
    for i, c in enumerate(("coral", "cream")):
        g.box(1.72 - i * .1, .15, .85 - i * .1, -1.75, 1.53 + i * .14, 1.65, c, b=.06, r=(0, .06 - i * .1, 0))
    for x, z in ((-2.8, -2.1), (2.9, -2.1), (2.9, -.45), (-2.8, 2.25), (-1.1, 2.25)):
        g.cyl(.12, .45, x, .22, z, "oak", seg=7, r2=.17, b=0)


def sink_in(g):
    """Three fat rolls bent round the seat, the top one lower at the arms."""
    g.ao = .5
    P = []
    loop = [(-.24, 0), (.0, -.06), (.24, 0), (.36, .3), (.27, .56), (.36, .86), (.27, 1.12), (.33, 1.42), (.18, 1.72), (-.08, 1.8), (-.3, 1.62), (-.22, 1.12), (-.3, .86), (-.22, .56)]
    for u in range(17):
        a = -2.3 + 4.6 * u / 16
        k = .72 + .28 * np.cos(a / 2.3 * PI / 2) ** .7
        P.append([((1.26 + r) * np.sin(a), .72 + y * k, -(1.2 + r) * np.cos(a)) for r, y in loop])
    sheet(g, P, "rose_lo", "rose_hi", loop=True, caps=True, dark=[[(0, 0, 0, 0, .7, 0, .7, 0, 0, 0, 0, .7, 0, .7)[j] for j in range(14)]] * 17)
    q = np.array(P)
    i = np.abs(g.P[0][:, None] - q.reshape(-1, 3)[None]).sum(2).argmin(1)
    mid = q.mean(1)[i // 14]
    if (g.N[0] * (g.P[0] - mid)).sum() < 0:
        g.N[0] *= -1
    g.lathe([(0, .42), (1.15, .42), (1.36, .55), (1.44, .85), (1.38, 1.12)], 0, 0, 0, "rose_lo", seg=18)
    g.cushion(2.3, .8, 2.4, 0, 1.26, .2, "rose", "rose_hi", n=4, e=2.8, dent=.1)
    g.cushion(1.15, .85, .5, .25, 2.02, -.42, "boucle_lo", "boucle", e=3, r=(-.35, 0, .18))
    legs(g, "oak", .82, .82, .5, .16, .14)


def wing_commander(g):
    g.ao = .5
    lo, col, hi = "mustard_lo", "mustard", "lemon"
    g.cushion(2.3, .62, 1.9, 0, 1.12, -.2, lo, col, e=9)
    g.cushion(1.8, .5, 1.85, 0, 1.55, -.05, col, hi, e=5, n=4, dent=.06)
    g.cushion(2.05, 3.0, .56, 0, 2.82, -1.0, lo, col, e=5, r=(-.14, 0, 0))
    tufts(g, 1.55, 1.9, 6, 6, 0, 3.0, -.82, (-.14, 0, 0), lo, hi, .12)
    for a in (-1, 1):
        g.cushion(.36, 1.75, 1.0, a * 1.07, 3.02, -.6, lo, col, e=3.4, r=(-.1, a * -.25, 0))
        g.cushion(.4, 1.0, 1.85, a * 1.15, 1.7, -.15, lo, col, e=7)
        g.tube([(a * 1.18, 2.2, -.95), (a * 1.18, 2.18, .2), (a * 1.18, 2.12, .82)], .25, col, seg=8)
        g.tube([(a * .95, .9, .55), (a * 1.03, .5, .74), (a * .99, 0, .66)], .14, "walnut", seg=7, sub=2, r2=.08)
        g.tube([(a * .85, .9, -.9), (a * .98, 0, -1.2)], .13, "walnut", seg=7, r2=.07)
    g.cushion(1.65, .52, 1.0, 0, .84, 1.7, lo, hi, e=3.6)
    for a in (-1, 1):
        for z in (1.42, 1.98):
            g.tube([(a * .6, .7, z), (a * .7, 0, z + (z - 1.7) * .3)], .1, "walnut", seg=6, r2=.06)


def bean_there(g):
    """One soft body: a wide seat and the slumped back that grows out of it, a dent where somebody sat, piping along its seams."""
    seat, back = mk.ellipsoid((0, .62, .25), (1.5, .78, 1.32)), mk.ellipsoid((0, 1.3, -.62), (1.16, 1.18, .74))
    dent = mk.ellipsoid((0, 1.72, .5), (.8, .62, .72))

    def f(p):
        d = mk.smax(mk.smin(seat(p), back(p), .38), -dent(p), .3)
        fold = np.sin(np.arctan2(p[:, 2], p[:, 0]) * 7 + p[:, 1] * 2) * .022
        return mk.smax(d + fold, -p[:, 1], .16)         # it lies flat on the floor
    V, Q = mk.surface_nets(f, (-1.8, -.3, -1.7), (1.8, 2.8, 1.9), .29)
    V = mk.project(f, V)
    T = mk.quads_to_tris(Q, V, f)
    V = mk.relax(V, T, f, iters=6)
    C = mix(paint("clay"), paint("coral"), np.clip(V[:, 1:2] / 1.5, 0, 1)) * (1 - .22 * np.exp(-(dent(V)[:, None] / .16) ** 2) * (V[:, 1:2] > .9))
    g.add(V, mk.normals_of(f, V), T, C)
    for line in ([(-.5, 2.35, -.9), (-.78, 2.0, -.3), (-.95, 1.4, .1), (-1.15, 1.2, .6), (-1.05, .8, 1.3), (-.9, .2, 1.4)], [(0, 2.5, -1.2), (0, 1.9, -1.5), (0, 1.2, -1.5), (0, .3, -1.3)]):
        for k in (1, -1) if line[0][0] else (1,):
            q = mk.project(f, smooth_path(np.array(line) * [k, 1, 1], 3), 6)
            g.tube(q, .05, "lemon", seg=5)
    top = mk.project(f, np.array([[-.24, 2.5, -.85], [.24, 2.5, -.85]]), 6)
    g.tube([top[0], top[0] + [.06, .22, -.08], top[1] + [-.06, .22, -.08], top[1]], .065, "lemon", seg=6, sub=3)


def puff_piece(g):
    g.step = .01                                                  # small shells that cross: at .12 slivers of them went missing
    ribs, per = 14, 3
    rows = [(.62, 0), (1.1, .12), (1.24, .5), (1.1, .84), (.62, 1.02), (.1, .98)]
    P, D = [], []
    for u in range(ribs * per + 1):
        a, b = 2 * PI * u / (ribs * per), abs(np.sin(PI * u / per))
        P.append([((r + .07 * b * (r > .2)) * np.cos(a + y * .5), y + .06 * b * (.5 < y), (r + .07 * b * (r > .2)) * np.sin(a + y * .5)) for r, y in rows])
        D.append([1 - b] * 6)
    sheet(g, P, "sage_lo", "sage", out=np.array([0, .5, 0]), dark=D)
    g.ball(.3, .12, .3, 0, 1.04, 0, "sage_lo", n=1)
    # the cat, asleep in a ring
    fur, dark = "amber", "clay"
    ring = [(.5 * np.cos(t), 1.2 + .05 * np.sin(t * 2), .42 * np.sin(t)) for t in np.linspace(.75, 5.4, 7)]
    ring[0] = (.45, 1.27, .37)                                    # the neck goes into the head
    g.limb(ring, [.2, .3, .36, .36, .3, .22, .12], fur, "lemon", seg=14, sub=3, lump=.02, start=True)
    C, P2 = g.C[-1], g.P[-1]
    band = np.sin(np.arctan2(P2[:, 2], P2[:, 0]) * 13) > .55
    C[band & (P2[:, 1] > 1.18)] = paint(dark)                     # tabby stripes on its back
    g.ball(.56, .44, .5, .5, 1.34, .42, fur, n=4, r=(0, -.6, 0))
    for a in (-1, 1):
        x, z = .52 + a * .15, .4 + a * .1
        g.lathe([(0, -.08), (.11, -.05), (.07, .1), (0, .21)], x, 1.5, z, dark, seg=8, r=(0, 0, -a * .2))
    for a in (-1, 1):
        c = np.array([.655 + a * .1, 1.345, .6 - a * .1])
        s = unit([.62, 0, -.62]) * a
        g.tube([c - s * .055 + [0, .02, 0], c + [.012, -.018, .012], c + s * .055 + [0, .02, 0]], .014, "walnut_lo", seg=4)
    g.ball(.07, .05, .07, .7, 1.29, .62, "rose", n=1)
    g.tube([(-.05, 1.16, -.45), (-.6, 1.14, .0), (-.45, 1.12, .55), (.05, 1.12, .78), (.45, 1.14, .74)], .11, fur, seg=8, sub=4, r2=.07)
    g.C[-1][g.P[-1][:, 0] > .25] = paint("cream")


def shell_suite(g):
    g.ao = .5
    ribs, per = 9, 3
    n = ribs * per
    P, D, rim = [], [], []
    for u in range(n + 1):
        a = PI * (.0 + 1.0 * u / n)
        b = abs(np.sin(PI * u / per)) ** .7
        d = np.array([np.cos(a), np.sin(a), 0])
        edge = np.array([2.95, 3.3, 0]) * (1 + .055 * b)
        ring = []
        for k, (t, z, f) in enumerate(((.0, -.5, 0), (.42, -.62, .16), (.75, -.8, .26), (.97, -.92, .24), (1.0, -1.08, .1), (.9, -1.2, 0), (.0, -.9, 0))):
            ring.append(d * edge * t + [0, 1.55, z + f * b])
        P.append(ring)
        D.append([(1 - b) * (k < 4) for k in range(7)])
        rim.append(d * edge * 1.005 + [0, 1.55, -1.02 + .1 * b])
    sheet(g, P, "rose_lo", "rose_hi", loop=False, dark=D)
    if g.N[0][2 * 7 + 2, 2] < 0:
        g.N[0] *= -1
    g.tube(rim, .09, "gold", seg=4, caps=False)
    g.cushion(5.1, .62, 2.35, 0, .9, .15, "rose_lo", "rose", e=8, n=3)
    g.box(5.0, .14, 2.4, 0, .58, .15, "gold", b=.05)
    g.cushion(4.7, .62, 2.15, 0, 1.38, .22, "rose", "rose_hi", e=5, n=4, dent=.08)
    for a in (-1, 1):
        g.cushion(1.0, 1.1, 2.15, a * 2.55, 1.5, .22, "rose_lo", "rose_hi", e=2.4)
        g.disc(.27, .16, a * 2.55, 1.55, 1.2, "gold", seg=9, b=.05)
        g.ball(.36, .36, .22, a * 2.55, 1.55, 1.27, "white", n=2)
    g.ball(1.0, x=-1.35, y=2.12, z=-.05, col="white", n=2)
    g.ball(.7, x=-.5, y=1.98, z=.2, col="blossom_hi", n=2)
    g.cushion(1.05, .95, .42, 1.35, 2.08, -.1, "gold", "lemon", e=3.2, r=(-.35, -.2, -.2))
    for x, z in ((-2.0, 1.0), (2.0, 1.0), (-2.0, -.65), (2.0, -.65)):
        g.ball(.56, x=x, y=.28, z=z, col="white", n=2)
