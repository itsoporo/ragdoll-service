"""The lucky cat (maneki-neko) of build_props.py: one blended skin from a distance field, then paint, collar, bell and koban laid
on that surface. Studs, +Y up, stands on y = 0 and faces +Z; its raised paw is at -X. The drawing design/art/lucky_cat/sheet.py
reads FORM, LOOKS and lines from here, so it must import without Blender (propkit only inside build).
"""
import math
import numpy as np
import meshkit as mk

PI = math.pi

# part -> blobs: ("e", centre, radii) an ellipsoid, ("c", points, radii) a bent tube, ("t", corners, radii) a
# triangle with round edges. ear, haunch and foot come in pairs, mirrored in x.
FORM = {
    "torso": [("e", (0, .40, -.03), (.43, .42, .39)), ("e", (0, .72, 0), (.335, .27, .305))],
    "head": [("e", (0, 1.20, .03), (.43, .355, .375)), ("e", (-.205, 1.10, .13), (.226, .19, .22)), ("e", (.205, 1.10, .13), (.226, .19, .22))],
    "muzzle": [("e", (-.055, 1.075, .365), (.085, .062, .075)), ("e", (.055, 1.075, .365), (.085, .062, .075)), ("e", (0, 1.015, .33), (.085, .05, .06))],
    "ear": [("t", [(.155, 1.41, .02), (.36, 1.35, .02), (.33, 1.72, .02)], [.088, .088, .05])],
    "haunch": [("e", (.325, .25, .09), (.17, .25, .27))],
    "foot": [("c", [(.25, .09, .2), (.265, .088, .41)], [.09, .1])],
    "arm_up": [("c", [(-.26, .68, .06), (-.40, .755, .12), (-.52, .88, .20), (-.575, 1.08, .26), (-.57, 1.36, .28)], [.14, .125, .11, .093, .092])],
    "paw_up": [("e", (-.57, 1.45, .315), (.118, .115, .13)), ("e", (-.57, 1.40, .405), (.108, .095, .075))],
    "arm_coin": [("c", [(.26, .68, .06), (.39, .61, .12), (.45, .53, .22), (.41, .47, .37)], [.14, .125, .113, .1])],
    "paw_coin": [("e", (.325, .455, .48), (.115, .1, .1))],
    "tail": [("c", [(0, .13, -.33), (.17, .10, -.44), (.33, .095, -.44), (.45, .13, -.37), (.545, .21, -.31), (.57, .32, -.28), (.53, .41, -.27)], [.085, .08, .077, .074, .073, .072, .070])],
}
LOOKS = {                                                      # the palette of sheet 1
    "dump": dict(fur="#E2DCC8", ear="#C9837A", collar="#A8483F", bell="#AA8C5A", koban="#AA8C5A", mark="#5B4730", paint="#3A3436", nose="#C9776F", blush="#D9A79B"),
    "clean": dict(fur="#FCFAF5", ear="#F08A84", collar="#CD2D37", bell="#DFBF7C", koban="#E3B14A", mark="#7A5320", paint="#242126", nose="#EB6E78", blush="#FFAAB4"),
    "luxury": dict(fur="#D4AA50", ear="#1C5440", collar="#AA1423", bell="#F0D690", koban="#AA1423", mark="#78EBBE", paint="#3A2412", nose="#AA1423", blush="#E39A62")}


def bend(pts, rad):
    """The tube's corners cut twice (Chaikin), so it bends instead of kinking: rows x y z radius."""
    q = np.c_[np.asarray(pts, float), rad]
    for _ in range(2 if len(q) > 2 else 0):
        q = np.r_[q[:1], np.stack([q[:-1] * .75 + q[1:] * .25, q[:-1] * .25 + q[1:] * .75], 1).reshape(-1, 4), q[-1:]]
    return q


def tube(pts, rad):
    q = bend(pts, rad)
    parts = [mk.capsule(a[:3], b[:3], a[3], b[3]) for a, b in zip(q, q[1:])]
    return lambda p: np.minimum.reduce([f(p) for f in parts])


def flap(c, r):
    """Triangle in an XY plane, radius r[i] at corner i."""
    c, r = np.asarray(c, float), np.asarray(r, float)
    A = np.linalg.inv(np.r_[c[:, :2].T, np.ones((1, 3))])
    def f(p):
        w = A @ np.r_[p[:, :2].T, np.ones((1, len(p)))]
        best = np.where((w > 0).all(0), np.abs(p[:, 2] - c[0, 2]) - r @ w, np.inf)
        for i in range(3):
            j = (i + 1) % 3
            best = np.minimum(best, mk.capsule(c[i], c[j], r[i], r[j])(p))
        return best
    return f


def blob(kind, a, b):
    return {"e": mk.ellipsoid, "c": tube, "t": flap}[kind](a, b)


def flip(b):
    kind, a, r = b
    m = lambda q: (-q[0], q[1], q[2])
    return (kind, m(a) if kind == "e" else [m(q) for q in a], r)


def join(k, *fs):
    """Smooth union, k = width of the fillet."""
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            d = mk.smin(d, g(p), k)
        return d
    return f


def part(name, k=0.06, s=1):
    return join(k, *[blob(*(b if s > 0 else flip(b))) for b in FORM[name]])


def core():
    """Torso and head without limbs: what the collar goes round."""
    return join(.09, part("torso", .22), part("head", .12))


def chips(p):
    """What the dump cat lost from the tip of its ear."""
    return mk.sphere((.425, 1.80, .04), .185)(p)


def skin(chipped=False):
    def ear(s):
        e, scoop = part("ear", .05, s), mk.ellipsoid((s * .30, 1.52, .125), (.085, .16, .07))
        return lambda p: mk.smax(e(p), -scoop(p), .035)
    head = join(.05, part("head", .12), part("muzzle", .04), ear(1), ear(-1))
    torso = part("torso", .22)
    seat = join(.05, join(.045, torso, part("haunch"), part("haunch", s=-1)), part("foot"), part("foot", s=-1), part("tail"))
    seat = join(.09, seat, join(.05, part("arm_up"), part("paw_up", .04)), join(.05, part("arm_coin"), part("paw_coin")))
    whole = join(.02, join(.09, torso, head), seat)            # the raised arm passes the cheek without a web
    def f(p):
        d = mk.smax(whole(p), -p[:, 1], .02)                   # sits flat
        return mk.smax(d, -chips(p), .008) if chipped else d
    return f


# ------------------------------------------------------------------------------------------- places on the surface
def march(f, o, d):
    """Where the rays from far out at o + 1.2 d, looking back along -d, meet the surface."""
    o, d = np.atleast_2d(o).astype(float), np.atleast_2d(d).astype(float)
    out = []
    for a, b in zip(o, np.broadcast_to(d, o.shape)):
        q = a + np.linspace(1.2, 0, 400)[:, None] * b
        k = np.argmax(f(q) < 0)
        out.append(q[k])
    return mk.project(f, np.array(out), 3)


def front(f, xy):
    xy = np.asarray(xy, float)
    return march(f, np.c_[xy, np.zeros(len(xy))], (0, 0, 1))


def around(f, az_y, c=(0, .03)):
    """Points at (degrees from the front, height) round the upright axis through c."""
    q = np.asarray(az_y, float)
    a = np.radians(q[:, 0])
    d = np.c_[np.sin(a), 0 * a, np.cos(a)]
    return march(f, np.c_[np.full(len(q), c[0]), q[:, 1], np.full(len(q), c[1])], d)


def lines(f):
    """Every brush line: name -> (points on the surface, half width)."""
    out, face = {}, part("head", .12)
    for s, n in ((1, "l"), (-1, "r")):
        x = lambda pts: [(s * a, b) for a, b in pts]
        out["eye_" + n] = front(f, x([(.265, 1.185), (.248, 1.232), (.182, 1.262), (.116, 1.232), (.099, 1.185)])), .0165
        out["mouth_" + n] = front(f, x([(0, 1.082), (.012, 1.05), (.055, 1.03), (.098, 1.046), (.112, 1.072)])), .0105
        for k, (y0, y1) in enumerate(((1.135, 1.17), (1.095, 1.10), (1.055, 1.03))):
            out["whisker_%s%d" % (n, k)] = around(face, [(s * (44 + (i * 11)), y0 + (y1 - y0) * i / 2) for i in range(3)]), .0085
        for k in (-1, 1):
            out["toe_%s%d" % (n, k)] = front(f, x([(.265 + k * .034, y) for y in (.15, .11, .065)])), .0085
    for k in (-1, 1):
        out["toe_up%d" % k] = front(f, [(-.57 + k * .037, y) for y in (1.475, 1.42, 1.365)]), .0085
        out["toe_coin%d" % k] = march(f, [(.32 + k * .008, .455 + k * .035, .475)] * 4, [mk.v(-math.sin(a), 0, math.cos(a)) for a in (-.1, .3, .7, 1.1)]), .008
    return out


# ----------------------------------------------------------------------------------------------------------- mesh
def flips(P, T, f, passes=12):
    """Turn every edge whose other diagonal lies closer to the surface: few long triangles then follow a bend."""
    T = T.copy()
    for _ in range(passes):
        side = {}
        for t, tri in enumerate(T.tolist()):
            for i in range(3):
                side.setdefault((min(tri[i], tri[i - 1]), max(tri[i], tri[i - 1])), []).append((t, tri[i - 2]))
        E = [(a, b, s[0][1], s[1][1], s[0][0], s[1][0]) for (a, b), s in side.items() if len(s) == 2 and tuple(sorted((s[0][1], s[1][1]))) not in side]
        a, b, c, d, t0, t1 = np.array(E).T
        gain = np.abs(f((P[a] + P[b]) / 2)) - np.abs(f((P[c] + P[d]) / 2))
        n = mk.normals_of(f, (P[a] + P[b] + P[c] + P[d]) / 4)
        turn = lambda x, y, z: (lambda q: (q * n).sum(1) / np.maximum(np.linalg.norm(q, axis=1), 1e-12))(np.cross(P[y] - P[x], P[z] - P[x]))
        long = np.linalg.norm(P[c] - P[d], axis=1) > 1.5 * np.linalg.norm(P[a] - P[b], axis=1)
        ok = (gain > .0008) & ~long & (turn(c, d, a) * turn(c, d, b) < 0) & (np.minimum(np.abs(turn(c, d, a)), np.abs(turn(c, d, b))) > .5)
        done, new = set(), set()
        for i in np.where(ok)[0][np.argsort(-gain[ok])]:
            if t0[i] in done or t1[i] in done or (min(c[i], d[i]), max(c[i], d[i])) in new:
                continue
            new.add((min(c[i], d[i]), max(c[i], d[i])))
            T[t0[i]], T[t1[i]] = (c[i], d[i], a[i]), (c[i], d[i], b[i])
            done.update((t0[i], t1[i]))
        if not done:
            break
    return mk.fix_winding(P, T, f)


RAW = np.array([200, 158, 124]) / 255                         # unglazed clay
TIP, THIN, FLAT = [(math.cos(a), math.sin(a)) for a in np.linspace(0, PI, 5)], [(1, 0), (0, 1), (-1, 0)], [(-1, 0), (-1, 1), (-.33, 1), (.33, 1), (1, 1), (1, 0)]


def stroke(g, f, pts, w, h, col, mat="matte", sub=4, sec=TIP, taper=.35, closed=False, sink=.004):
    """A brush line (or tape, or collar) on the surface f: half width w, height h, thinner at the ends."""
    from propkit import smooth_path
    P = mk.project(f, smooth_path(pts, sub, closed), 3)
    n, m = len(P), len(sec)
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0) if closed else np.gradient(P, axis=0)
    S = np.cross(mk.normals_of(f, P), T)
    S /= np.linalg.norm(S, axis=1, keepdims=True)
    k = np.ones(n) if closed or not taper else taper + (1 - taper) * np.sin(np.linspace(0, PI, n)) ** .6
    V, N = [], []
    for x, y in sec:
        q = mk.project(f, P + S * (w * k * x)[:, None], 2)
        e = mk.normals_of(f, q)
        V.append(q + e * ((h + sink) * k * y - sink)[:, None])
        N.append(e * max(y, .15) + S * x * (0.0 if sec[0] == (-1, 0) else 1.0))
    V, N = np.stack(V, 1).reshape(-1, 3), np.stack(N, 1).reshape(-1, 3)
    tri = []
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for a in range(m - 1):
            tri += [(i * m + a, i * m + a + 1, j * m + a + 1), (i * m + a, j * m + a + 1, j * m + a)]
    if not closed and sec[0] != (-1, 0):                              # rounded off ends
        for i, d in ((0, -1), (n - 1, 1)):
            t = T[i] / np.linalg.norm(T[i]) * d
            V = np.r_[V, mk.project(f, (P[i] + t * w * k[i])[None], 2) - mk.normals_of(f, P[i:i + 1]) * sink]
            N = np.r_[N, [t]]
            tri += [(i * m + a, i * m + a + 1, len(V) - 1) for a in range(m - 1)]
    g.add(V, N, tri, col, mat)


def inlay(g, f, loops, col, edge=None, lift=.006, sink=.010):
    """Paint inside an outline on the surface: loops = outlines from the rim (which sinks in) to the middle."""
    n = len(loops[0])
    P = [mk.project(f, np.asarray(q, float), 2) for q in loops]
    P.append(mk.project(f, P[-1].mean(0)[None], 3))
    E = [mk.normals_of(f, q) for q in P]
    V = np.concatenate([q + e * (lift if i else -sink) for i, (q, e) in enumerate(zip(P, E))])
    tri = []
    for r in range(len(loops)):
        for i in range(n):
            j = (i + 1) % n
            a, b, c, d = r * n + i, r * n + j, (r + 1) * n + i, (r + 1) * n + j
            tri += [(a, b, len(V) - 1)] if r == len(loops) - 1 else [(a, b, d), (a, d, c)]
    c = np.array([col if edge is None or i >= n * (len(loops) - 1) else edge for i in range(len(V))])
    g.add(V, np.concatenate(E), tri, c)


def shrink(q, *ks):
    q = np.asarray(q, float)
    return [q.mean(0) + (q - q.mean(0)) * k for k in (1,) + ks]


SKIN = 1500                                                   # triangles of the blended skin, ears and raised paw not counted


def skin_mesh(f, count):
    """Even net, thinned in two goes: all of it, then everything but the ears and the raised paw."""
    P, q = mk.surface_nets(f, (-.75, -.06, -.62), (.70, 1.90, .66), .022)
    P = mk.project(f, P, 2)
    T = mk.quads_to_tris(q, P, f)
    fine = (((P[:, 1] > 1.44) & (np.abs(P[:, 2] - .02) < .11) & (np.abs(P[:, 0]) > .13)) | ((P[:, 1] > 1.3) & (P[:, 0] < -.45))).astype(int)
    P, T, _ = mk.bl_decimate_regions(P, T, fine, [((0, 1), .11), ((0,), ("count", count / 2))], "cat")
    for _ in range(3):
        P = mk.relax(P, T, f, 2, .35)
        T = flips(P, T, f)
    N, own = mk.normals_of(f, P), mk.smooth_normals(P, T)
    fold = (N * own).sum(1) < .93                              # in a crease the field's normal belongs to one side only
    N[fold] = own[fold]
    edges = np.sort(np.r_[T[:, :2], T[:, 1:], T[:, ::2]], 1)
    assert np.unique(edges, axis=0, return_counts=True)[1].min() == 2, "hole in the skin"
    return P, T, N


def build(g, v):
    lux, old = v == "luxury", v == "dump"
    hexc = lambda h: np.array(mk.hex_rgb(h)) / 255
    L = {k: hexc(h) for k, h in LOOKS[v].items()}
    fm = "metal" if lux else "matte"
    if lux:
        cushion(g, L)
    with g.at(0, .15 if lux else 0, 0, s=.92 if lux else 1):
        f = skin(old)
        P, T, N = skin_mesh(f, SKIN)
        bitten = np.abs(chips(P)) < .012 if old else np.zeros(len(P), bool)
        raw = bitten[T].all(1)
        for t, c in ((T[~raw], L["fur"]), (T[raw], RAW)):
            if len(t):
                p, t, n = mk.compact(P, t, N)
                g.add(p, n, t, c, "matte" if c is RAW else fm)
        # paint
        for name, (q, w) in lines(f).items():
            stroke(g, f, q, w, .009, L["paint"], sub=3 if name[0] == "e" else 2, sec=TIP if name[0] == "e" else THIN)
        nose = front(f, [(.036 * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)) * (1 + .35 * math.sin(a)), 1.096 + .023 * math.sin(a)) for a in np.linspace(0, 2 * PI, 12, endpoint=False)])
        inlay(g, f, shrink(nose, .8, .4), L["nose"], lift=.014)
        for s in (-1, 1):
            blush = front(f, [(s * .285 + .085 * math.cos(a), 1.09 + .052 * math.sin(a)) for a in np.linspace(0, 2 * PI, 12, endpoint=False)])
            inlay(g, f, shrink(blush, .4), L["blush"], L["fur"], .005)
            rim = np.array([(s * x, min(y, 1.575 if old and s == 1 else 9)) for x, y in EAR])
            ear = front(f, np.stack([rim, (rim + np.roll(rim, -1, 0)) / 2], 1).reshape(-1, 2))
            inlay(g, f, shrink(ear, .92, .5), L["ear"])
        # collar, bell
        neck = core()
        ring = around(neck, [(a, .872 - .035 * math.cos(math.radians(a))) for a in np.arange(0, 360, 15)], (0, 0))
        stroke(g, neck, ring, .04, .022, L["collar"], sub=1, sec=[(-1, 0), (-.85, 1), (.85, 1), (1, 0)], closed=True)
        bell(g, 0, .735, ring[0][2] + .055, L)
        koban(g, L, lux)
        if old:
            wear(g, f, L)


EAR = [(.20, 1.485), (.245, 1.565), (.295, 1.65), (.325, 1.69), (.345, 1.65), (.355, 1.57), (.355, 1.485), (.32, 1.455), (.26, 1.46)]


def bell(g, x, y, z, L, r=.09):
    g.lathe([(0, -r)] + [(r * math.cos(a), r * math.sin(a)) for a in (-1.05, -.6, -.2)] + [(r * 1.1, -.012), (r * 1.1, .012)]
            + [(r * math.cos(a), r * math.sin(a)) for a in (.2, .6, 1.05)] + [(0, r)], x, y, z, L["bell"], "metal", 13, b=.004)
    f = mk.sphere((x, y, z), r)
    a = lambda t: (x, y + r * math.sin(t), z + r * math.cos(t))
    stroke(g, f, [a(t) for t in (-.42, -.8, -1.2, -1.6)], .009, .002, L["paint"], sub=2, taper=1)
    c = np.array(a(-.42))
    inlay(g, f, shrink([c + (.02 * math.cos(t), .02 * math.sin(t), 0) for t in np.linspace(0, 2 * PI, 10, endpoint=False)], .9), L["paint"], lift=.004)
    g.ring(.028, .01, x, y + r + .012, z - .012, L["bell"], "metal", 8, 3)


def koban(g, L, lux):
    """The oval coin: raised rim and its worth, "sen ryo" (a thousand gold pieces)."""
    with g.at(.105, .44, .47, r=(-.17, 0, -.04)):
        with g.at(s=(.16, .228, 1)):
            g.lathe([(.97, -.020), (1.0, .008), (.94, .027), (.86, .026), (.80, .012), (0, .012)], col=L["koban"], mat="matte" if lux else "metal", seg=22, r=(PI / 2, 0, 0), b=0)
        for x0, y0, x1, y1 in STAMP:
            g.rod((x0, y0, .013), (x1, y1, .013), .0075, L["mark"], seg=3)


STAMP = [(-.042, .15, .045, .172), (0, .16, 0, .07), (-.065, .125, .065, .125),                                  # sen
         (-.06, .035, .06, .035), (-.045, -.13, -.045, 0), (.045, -.13, .045, 0), (-.045, 0, .045, 0), (0, .035, 0, -.115), (-.022, -.045, .022, -.045)]   # ryo


def cushion(g, L):
    from propkit import lighter
    e, a = 4.5, .585
    g.pil(1.16, .22, 1.12, 0, .11, 0, L["collar"], "matte", 5, e)
    rim = [(math.copysign(abs(math.cos(t)) ** (2 / e), math.cos(t)) * a, .11, math.copysign(abs(math.sin(t)) ** (2 / e), math.sin(t)) * a * .966) for t in np.linspace(0, 2 * PI, 32, endpoint=False)]
    g.tube(rim, .022, lighter(L["bell"], .1), "metal", 5, closed=True)
    for s in (-1, 1):
        for d in (-1, 1):
            g.ball(.075, .075, .075, s * .53, .11, d * .51, L["bell"], "metal", 1)
            g.rod((s * .545, .10, d * .525), (s * .60, .02, d * .575), .02, L["bell"], "metal", 6, r2=.034)


def wear(g, f, L):
    tape = np.array([178, 178, 172]) / 255
    arm = join(.05, part("arm_up"), part("paw_up", .04))
    stroke(g, arm, march(arm, [(-.526, 1.10, .212)] * 14, [(math.cos(a), .1 * math.sin(2 * a), math.sin(a)) for a in np.linspace(0, 2 * PI, 14, endpoint=False)]), .07, .010, tape, sub=1, sec=FLAT, closed=True)
    stroke(g, f, front(f, [(-.31, .37), (-.22, .45), (-.13, .53), (-.07, .60)]), .05, .010, tape * .97, sub=2, sec=FLAT, taper=0)
    stroke(g, f, front(f, [(.07, 1.49), (.095, 1.44), (.055, 1.40), (.10, 1.345), (.08, 1.30)]), .007, .003, L["paint"], sub=1, taper=.4)
