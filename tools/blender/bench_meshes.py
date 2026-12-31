"""The bench tools without a ladder, the dish under every tool and the Time Stone: sculpted forms for build_tools.py.

Tool space as in tool_design.py, whose pieces, parts, grips and joints they follow. Two form makers do nearly everything, both with exact
normals (flats stay flat, rounded edges stay round): turn() revolves a profile with a radius on every corner, loft() runs a rounded
section along a bent path. DETAIL 1 is the game mesh; the design sheets (render_tools.py design bench) draw the same curves at 3.
"""
import math
import numpy as np
import tool_design as td
from propkit import PI, Geo, darker, lighter, rgb, smooth_path, unit

DETAIL = 1
FWD, BACK, SIDE = (-PI / 2, 0, 0), (PI / 2, 0, 0), (0, PI / 2, 0)   # a turned height runs to -Z (the working end) / +Z; an outline's x runs to -Z
FLOOR, LIP = .04, .08                                           # the dish: where an upright tool stands, and what a long one lies on


def fine(n):
    return max(1, round(n * DETAIL))


def colour(col, tone=0.0):
    c = rgb(*(int(td.PALETTE[col][0][i:i + 2], 16) for i in (1, 3, 5)))
    return lighter(c, tone) if tone > 0 else darker(c, -tone)


def put(t, P, N, T, col, tone=0.0, warp=None):
    """tone: a number, or one per vertex. warp(P) -> P bends the shape in place; its normals follow."""
    P, N = np.asarray(P, float), np.asarray(N, float)
    if warp:
        e, J = 1e-5, np.empty((len(P), 3, 3))
        for k in range(3):
            d = np.eye(3)[k] * e
            J[:, :, k] = (warp(P + d) - warp(P - d)) / (2 * e)
        P, N = warp(P), np.linalg.solve(J.transpose(0, 2, 1), N[:, :, None])[:, :, 0]
    c = colour(col, tone) if np.isscalar(tone) else np.array([colour(col, v) for v in tone])
    t.geo.setdefault(t.now, Geo()).add(P, N, T, c, td.PALETTE[col][1])


def thin(rows, keep=(), tol=.0022):
    """The rows a game mesh needs to stay within tol (studs) of the drawn curve; their normals are the curve's own."""
    V, out = np.asarray(rows, float).reshape(len(rows), -1, len(rows[0][-1]) if np.ndim(rows[0]) > 1 else len(rows[0])), [0]
    if DETAIL > 1:
        return list(range(len(V)))

    def fits(i, j):
        d = V[j] - V[i]
        for m in range(i + 1, j):
            k = ((V[m] - V[i]) * d).sum() / max((d * d).sum(), 1e-12)
            if m in keep or np.linalg.norm(V[m] - V[i] - d * k, axis=1).max() > tol:
                return False
        return True
    while out[-1] < len(V) - 1:
        j = out[-1] + 1
        while j < len(V) - 1 and fits(out[-1], j + 1):
            j += 1
        out.append(j)
    return out


def rounded(pts, f=.012):
    """[(r, h[, radius of this corner])] -> [(point, normal)]. A gentle bend is part of a curve; anything sharper gets its radius."""
    Q, F = [np.array(p[:2], float) for p in pts], [p[2] if len(p) > 2 else None for p in pts]
    d = [unit(b - a) for a, b in zip(Q, Q[1:])]
    L = [np.linalg.norm(b - a) for a, b in zip(Q, Q[1:])]
    n = [np.array([v[1], -v[0]]) for v in d]                    # outside = right of the direction of travel
    out, sharp = [(Q[0], n[0])], set()
    for i in range(1, len(Q) - 1):
        turn_ = math.atan2(d[i - 1][0] * d[i][1] - d[i - 1][1] * d[i][0], d[i - 1] @ d[i])
        if abs(turn_) < .8 and (F[i] is None or DETAIL == 1):
            out.append((Q[i], unit(n[i - 1] + n[i])))
            continue
        k = math.tan(abs(turn_) / 2)
        r = min(f if F[i] is None else F[i], .48 * L[i - 1] / k, .48 * L[i] / k)
        s = math.copysign(1, turn_)
        a, c = Q[i] - d[i - 1] * r * k, None
        c = a - n[i - 1] * r * s
        steps = fine(2 if r > .015 or abs(turn_) > 2 else 1)
        for j in range(steps + 1):
            w = turn_ * j / steps
            m = np.array([n[i - 1][0] * math.cos(w) - n[i - 1][1] * math.sin(w), n[i - 1][0] * math.sin(w) + n[i - 1][1] * math.cos(w)])
            sharp.add(len(out))
            out.append((c + m * r * s, m))
    out.append((Q[-1], n[-1]))
    return [out[i] for i in thin([q for q, _ in out], sharp)]


def turn(t, pts, seg=20, col="white", tone=0.0, f=.012, ribs=None, strand=0.0, warp=None, smooth=0, r=(0, 0, 0), at=(0, 0, 0)):
    """Revolve a profile, drawn upwards (its outside is to the right). smooth = curve through the points, so many steps a span. ribs = (count, depth): fluted all round;
    strand = every other vertex darker by this and pulled in a little: bristles."""
    if smooth:
        pts = [tuple(p) for p in smooth_path([p[:2] for p in pts], fine(smooth))]
        pts = [(max(p[0], 0), p[1]) for p in pts]
    if ribs:
        seg = ribs[0] * (6 if DETAIL > 1 else 3)
    seg = seg * 2 if DETAIL > 1 and not strand and not ribs else seg
    P, N, T, tones, rows = [], [], [], [], []
    for q, m in rounded(pts, f):
        k = 1 if q[0] < 1e-6 else seg
        rows.append([len(P) + i for i in range(k)])
        for i in range(k):
            a = 2 * PI * i / seg
            w, dw = 1.0, 0.0
            if ribs and k > 1:
                w, dw = 1 + ribs[1] * math.cos(ribs[0] * a), -ribs[1] * ribs[0] * math.sin(ribs[0] * a)
            if strand and k > 1:
                w = 1 - .035 * (i % 2)
            c, s = math.cos(a), math.sin(a)
            P.append((q[0] * w * c, q[1], q[0] * w * s))
            N.append((m[0] * (c + dw / w * s), m[1], m[0] * (s - dw / w * c)))
            tones.append(tone - strand * (i % 2 if k > 1 else .5))
    for A, B in zip(rows, rows[1:]):
        for i in range(seg):
            a, a2, c, c2 = A[i % len(A)], A[(i + 1) % seg % len(A)], B[i % len(B)], B[(i + 1) % seg % len(B)]
            T += [v for v in ((a, a2, c2), (a, c2, c)) if len(set(v)) == 3]
    with t.at(*at, r=r):
        put(t, P, N, T, col, tones if strand else tone, warp)


def loft(t, secs, seg=14, sub=2, ends=(.01, .01), col="white", tone=0.0, up=(0, 1, 0), warp=None):
    """secs: [(x, y, z, half width, half height[, squareness: 2 = oval, 6 = box])], a smooth surface through all of them. Half height is
    toward `up`. ends: how round each end is: a radius, or at least the half height for a dome; None = open."""
    S = smooth_path([tuple(s) + (2.0,) * (6 - len(s)) for s in secs], fine(sub))
    if DETAIL > 1:
        seg *= 2
    n = len(S)
    C, tan = S[:, :3], np.gradient(S[:, :3], axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True)
    U = np.array(up, float) - tan * (tan @ np.array(up, float))[:, None]
    U /= np.linalg.norm(U, axis=1, keepdims=True)
    W = np.cross(tan, U)

    def ring(i, a, da=0.0, shrink=0.0, scale=1.0):
        w, h, e = (S[i, 3] - shrink) * scale, (S[i, 4] - shrink) * scale, S[i, 5]
        a = a + da
        c, s = (np.sign(v) * np.abs(v) ** (2 / e) for v in (np.cos(a), np.sin(a)))      # (this way most points fall in the corners)
        return C[i] + (W[i] * (c * w)[:, None]) + (U[i] * (s * h)[:, None])

    A = 2 * PI * (np.arange(seg) + .5) / seg
    grid = np.array([ring(i, A) for i in range(n)])
    along = np.gradient(grid, axis=0)
    N = np.array([np.cross(ring(i, A, 1e-4) - ring(i, A, -1e-4), along[i]) for i in range(n)])
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-12)
    N *= np.sign(((grid - C[:, None]) * N).sum(2).mean(1))[:, None, None]
    kept = thin(grid)
    P, M, tip = [grid[i] for i in kept], [N[i] for i in kept], [None, None]
    for e, i, s in ((0, 0, -1), (1, n - 1, 1)):
        f = ends[e]
        if f is None:
            continue
        small, steps = min(S[i, 3], S[i, 4]), fine(2 if f < min(S[i, 3], S[i, 4]) else 3)
        dome, more = f >= small, []
        for j in range(1, steps + 1):
            w = PI / 2 * j / steps
            axis = tan[i] * s
            if dome:
                p = ring(i, A, scale=math.cos(w)) if j < steps else None
                m = N[i] * math.cos(w) / small + axis * math.sin(w) / f
            else:
                p, m = ring(i, A, shrink=f * (1 - math.cos(w))), N[i] * math.cos(w) + axis * math.sin(w)
            if p is not None:
                more.append((p + axis * f * math.sin(w), m / np.linalg.norm(m, axis=1, keepdims=True)))
        tip[e] = (C[i] + tan[i] * s * f, tan[i] * s)
        if e:
            P, M = P + [p for p, _ in more], M + [m for _, m in more]
        else:
            P, M = [p for p, _ in more[::-1]] + P, [m for _, m in more[::-1]] + M
    rows, T = len(P), []
    for i in range(rows - 1):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            T += [(a, b, b + seg), (a, b + seg, a + seg)]
    V, M = list(np.concatenate(P)), list(np.concatenate(M))
    for e, row in ((0, 0), (1, rows - 1)):
        if tip[e] is not None:
            T += [(len(V), row * seg + j, row * seg + (j + 1) % seg) for j in range(seg)]
            V.append(tip[e][0])
            M.append(tip[e][1])
    put(t, V, M, T, col, tone, warp)


def oval(a, b, n=16, x=0, y=0, e=2.0):
    out = []
    for v in 2 * PI * np.arange(fine(n)) / fine(n):
        k = (abs(math.cos(v)) ** e + abs(math.sin(v)) ** e) ** (-1 / e)
        out.append((x + a * k * math.cos(v), y + b * k * math.sin(v)))
    return out


def sheet(t, edge, thick=.01, on=None, col="white", tone=0.0, rings=2, both=False, at=(0, 0, 0), r=(0, 0, 0)):
    """A pad with a rounded rim on the XY plane, facing +Z: a printed label, a plaster. on(x, y) -> z lays it over a form; both = has a back."""
    E = np.array(edge, float)
    c, n = E.mean(0), len(E)
    size = np.linalg.norm(E - c, axis=1).mean()
    b = min(thick, size * .3)
    rows = [(1.0, 0.0), (1 - b * .3 / size, .7), (1 - b / size, 1.0)] + [((1 - b / size) * (1 - i / rings), 1.0) for i in range(1, rings)]
    on = on or (lambda x, y: x * 0)
    P, N, T = [], [], []
    for face in (1, -1) if both else (1,):
        o = len(P)
        Q = np.concatenate([c + (E - c) * s for s, _ in rows] + [c[None]])
        lift = np.concatenate([np.full(n, h) for _, h in rows] + [[1.0]]) * thick * (.5 if both else 1)
        e = 1e-4
        gx, gy = (on(Q[:, 0] + e, Q[:, 1]) - on(Q[:, 0] - e, Q[:, 1])) / (2 * e), (on(Q[:, 0], Q[:, 1] + e) - on(Q[:, 0], Q[:, 1] - e)) / (2 * e)
        up = np.stack([-gx, -gy, np.ones(len(Q))], 1)
        up /= np.linalg.norm(up, axis=1, keepdims=True)
        out = np.zeros((len(Q), 3))
        out[:, :2] = Q - c
        out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
        lean = np.concatenate([np.full(n, v) for v in (1.2, .8, 0)[:3]] + [np.zeros(len(Q) - 3 * n)])[:, None]
        P += list(np.c_[Q, on(Q[:, 0], Q[:, 1])] + up * (lift * face)[:, None])
        N += list(up * face + out * lean)
        for i in range(len(rows) - 1):
            for j in range(n):
                a, d = o + i * n + j, o + i * n + (j + 1) % n
                T += [(a, d, d + n), (a, d + n, a + n)]
        T += [(o + len(rows) * n, o + (len(rows) - 1) * n + j, o + (len(rows) - 1) * n + (j + 1) % n) for j in range(n)]
    with t.at(*at, r=r):
        put(t, P, N, T, col, tone)


def round_(radius):
    """sheet(on=...) for a turned body whose radius at height y is radius(y); faces +Z."""
    return lambda x, y: np.sqrt(np.maximum(radius(y) ** 2 - x ** 2, 1e-6))


def comb(teeth, pitch, root, base, tip):
    """Outline of a toothed blade: x forward, teeth stacked along y."""
    half, pts = teeth * pitch / 2, []
    for k in range(teeth):
        y = -half + pitch * k
        pts += [(root, y + pitch * .1), (tip - .008, y + pitch * .3), (tip, y + pitch * .5), (tip - .008, y + pitch * .7), (root, y + pitch * .9)]
    return [(base, -half * .8)] + pts + [(base, half * .8)]


# ------------------------------------------------------------------------------------------------- the tools
SAUCER = [(.255, .004), (.26, 0, .006), (.285, 0, .006), (.292, .012), (.36, .02), (.42, .036), (.458, .058), (.475, .071, .008), (.466, LIP, .009), (.45, LIP - .001, .009), (.415, .06), (.37, .047), (.31, FLOOR + .001), (0, FLOOR)]

SAUCER_GAME = [(.31, .004), (.42, .036), (.475, .071, .008), (.466, LIP, .009), (.445, LIP - .003), (.38, .049), (.3, FLOOR), (0, FLOOR)]     # nobody sees its foot


def dish(t):
    t.piece("dish")
    turn(t, SAUCER if DETAIL > 1 else SAUCER_GAME, seg=26, col="porcelain")


def spray(t):
    k = FLOOR - .45                                             # it stands in the dish
    waist = [(.2, k + .085), (.196, k + .13), (.172, -.13), (.158, -.04), (.166, .045), (.176, .1), (.166, .155), (.13, .205), (.096, .235), (.086, .262), (.086, .3)]
    t.piece("bottle")
    turn(t, [(0, k), (.196, k, .03), (.205, k + .07, .012), (.196, k + .085, .008)] + waist, seg=22, col="clear")
    t.piece("water")
    inner = [(r - .014, y) for r, y in waist[:5]]
    turn(t, [(0, k + .02), (.184, k + .02)] + inner + [(.146, .046), (0, .044)], seg=16, col="water")
    t.piece("label")
    at = lambda y: np.interp(y, [q[1] for q in waist], [q[0] for q in waist])
    sheet(t, oval(.105, .1, 18, 0, -.115, 4), .006, round_(at), col="white")
    drop = [(0, .062), (.016, .03), (.034, -.002), (.038, -.026), (.024, -.05), (0, -.058), (-.024, -.05), (-.038, -.026), (-.034, -.002), (-.016, .03)]
    sheet(t, [(x, y - .115) for x, y in (smooth_path(drop, fine(1), True) if DETAIL > 1 else drop)], .006, lambda x, y: round_(at)(x, y) + .005, col="blue", rings=1)
    t.piece("collar")
    turn(t, [(.112, .285), (.108, .375, .02), (.07, .392)], ribs=(12, .05), col="white")
    t.piece("head")
    loft(t, [(0, .375, 0, .07, .07), (0, .43, -.005, .064, .07), (0, .48, -.01, .056, .06)], seg=12, sub=1, ends=(None, None), up=(0, 0, 1), col="white", tone=-.05)
    loft(t, [(0, .452, .172, .024, .026, 2), (0, .459, .148, .054, .056, 2.4), (0, .47, .09, .074, .08, 2.8), (0, .487, 0, .08, .093, 3), (0, .508, -.1, .07, .078, 3), (0, .524, -.19, .055, .056, 2.6), (0, .53, -.262, .047, .047, 2)],
         seg=16, sub=2, ends=(.02, .008), col="white")
    t.piece("nozzle")
    turn(t, [(.035, .25), (.052, .262, .008), (.056, .285), (.05, .335), (.045, .352, .008), (.022, .352), (.017, .336), (0, .336)], seg=14, r=FWD, at=(0, .53, 0), col="ink")
    t.piece("trigger")
    loft(t, [(0, .455, -.19, .03, .026, 3), (0, .385, -.232, .036, .024, 3), (0, .32, -.236, .038, .02, 3), (0, .26, -.235, .039, .018, 3), (0, .21, -.258, .037, .017, 3), (0, .182, -.298, .032, .013, 3)],
         seg=10, sub=2, ends=(.01, .02), up=(0, 0, 1), col="pink")


def foam(t):
    k = FLOOR - .4
    side = [(.2, k + .07), (.21, -.17), (.206, 0), (.198, .1), (.18, .17), (.14, .222), (.112, .245), (.1, .27)]
    at = lambda y: np.interp(y, [q[1] for q in side], [q[0] for q in side])
    t.piece("bottle")
    turn(t, [(0, k), (.188, k, .045)] + side, seg=22, col="candy")
    t.piece("label")
    turn(t, [(.206, -.155), (.22, -.155, .006), (.2195, -.05), (.215, .06, .006), (.2, .06)], seg=26, col="white")
    for x, y, r in ((-.045, -.075, .04), (.04, -.04, .028), (.03, -.105, .019)):
        sheet(t, oval(r, r, 10, x, y), .006, round_(lambda y: np.interp(y, [-.155, -.05, .06], [.2185, .2185, .214])), col="candy", rings=1)
    t.piece("collar")
    turn(t, [(.128, .255), (.124, .335, .022), (.045, .352)], ribs=(12, .05), col="white")
    t.piece("pump")
    turn(t, [(.036, .3), (.036, .49), (.052, .505)], seg=12, col="white", tone=-.08)
    turn(t, [(.03, .498), (.074, .5, .012), (.088, .528), (.086, .56), (.068, .585), (.035, .597), (0, .6)], seg=18, col="white")
    loft(t, [(0, .545, .0, .058, .034, 2.6), (0, .553, -.11, .047, .029, 2.4), (0, .556, -.21, .038, .026), (0, .548, -.29, .033, .025), (0, .53, -.345, .031, .026)], seg=12, sub=2, ends=(None, .012), col="white")
    t.piece("bubble")                                           # exactly .16 across: Tools sizes it as a box
    for x, y, z, d in ((0, .555, -.425, .125), (-.036, .53, -.405, .078), (.043, .54, -.44, .074), (.01, .594, -.41, .092), (-.03, .57, -.462, .076), (.02, .512, -.43, .064)):
        t.ball(d, x=x, y=y, z=z, n=fine(3 if d > .1 else 2), col="cream")


def rinse(t):
    t.piece("neck")
    loft(t, [(0, -.035, .3, .06, .058), (0, -.026, .2, .061, .06), (0, -.01, .04, .056, .056), (0, 0, -.12, .052, .052), (0, 0, -.27, .056, .056)], seg=16, sub=2, ends=(None, None), col="steel")
    t.piece("head")
    turn(t, [(.056, .262), (.06, .32), (.078, .39), (.115, .45), (.165, .497), (.2, .525), (.212, .55), (.212, .575, .012), (.196, .6, .012), (.178, .6, .006), (.176, .586)], seg=26, r=FWD, col="steel")
    t.piece("face")
    turn(t, [(.18, .588), (.1, .597), (0, .601)], seg=24, r=FWD, col="glow")
    for R, n in ((0, 1), (.062, 6), (.125, 11)):
        for a in 2 * PI * np.arange(n) / n:
            turn(t, [(.015, .592), (0, .614)], seg=5, r=FWD, at=(R * math.cos(a), R * math.sin(a), 0), col="cobalt")
    t.piece("handle")
    turn(t, [(.05, .215), (.072, .225, .01), (.074, .262, .01), (.05, .272)], seg=18, r=BACK, at=(0, -.033, 0), col="steel", tone=.15)
    loft(t, [(0, -.034, .262, .062, .062), (0, -.04, .34, .073, .074), (0, -.045, .43, .067, .066), (0, -.046, .52, .074, .073), (0, -.045, .6, .067, .066), (0, -.043, .67, .056, .054)], seg=16, sub=2, ends=(.008, .045), col="blue")
    t.piece("lever")
    loft(t, [(0, -.088, -.215, .03, .022, 3), (0, -.108, -.13, .044, .02, 3), (0, -.117, -.02, .047, .017, 3), (0, -.113, .08, .045, .015, 3), (0, -.124, .165, .038, .013, 3)], seg=12, sub=2, ends=(.02, .012), col="red")


STRIP = [(0, .098), (.075, .118), (.13, .1), (.2, .092), (.3, .108), (.375, .088), (.392, 0)]      # a quarter of a nose strip


def strip_edge(k=1.0, tabs=False):
    q = STRIP
    p = [(x, y) for x, y in q] + [(x, -y) for x, y in q[-2::-1]] + [(-x, -y) for x, y in q[1:]] + [(-x, y) for x, y in q[-2:0:-1]]
    p = [(x * k, y * k) for x, y in p]
    return smooth_path(p, fine(1), True) if DETAIL > 1 else np.array(p)


def stripbox(t):
    lo = LIP + .004 - .17
    t.piece("box")
    loft(t, [(0, lo + .02, 0, .335, .215, 7), (0, .04, 0, .342, .222, 7), (0, .135, 0, .342, .222, 7)], seg=24, sub=1, ends=(.02, None), up=(0, 0, 1), col="seafoam")
    t.piece("lid")
    loft(t, [(0, .108, 0, .352, .232, 7), (0, .14, 0, .354, .234, 7), (0, .165, 0, .35, .23, 7)], seg=24, sub=1, ends=(.006, .035), up=(0, 0, 1), col="blush")
    t.ring(.2, .016, 0, .2, 0, seg=fine(18), side=fine(5), r=BACK, ry=.062, col="white")
    sheet(t, oval(.196, .058, 18), .004, at=(0, .198, 0), r=FWD, col="ink", rings=1)
    t.piece("peek")
    bow = lambda x, y: .035 * (x / .3) ** 2 - .35 * (y + .1) ** 2
    with t.at(0, .262, .005, r=(-.22, 0, 0)):
        sheet(t, strip_edge(.44), .012, bow, both=True, rings=1, col="white")
        for s in (-1, 1):
            sheet(t, oval(.022, .036, 8, s * .146, 0, 3), .004, lambda x, y: bow(x, y) + .005, col="seafoam", rings=1)
    t.piece("nose")                                             # faces the stylist
    loft(t, [(0, .1, .21, .022, .014), (0, .06, .214, .026, .024), (0, .01, .218, .038, .034), (0, -.03, .22, .064, .042), (0, -.052, .217, .06, .032)], seg=14, sub=2, ends=(.012, .02), up=(0, 0, 1), col="skin")
    nose = lambda x, y: .222 + .024 * np.exp(-(x / .036) ** 2)
    sheet(t, strip_edge(.3) + np.array([0, .03]), .009, nose, col="white")


def nosestrip(t):
    bow = lambda x, y: -.16 * x ** 2 + .05 * np.exp(-(x / .07) ** 2) * .4
    t.piece("strip")
    sheet(t, strip_edge(1.02), .016, bow, both=True, rings=2, at=(0, -.1, -.5), r=FWD, col="white")
    t.piece("tabs")
    for s in (-1, 1):
        sheet(t, oval(.045, .078, 14, s * .345, 0, 3.2), .004, lambda x, y: bow(x, y) + .007, at=(0, -.1, -.5), r=FWD, col="seafoam")


def toothbrush(t):
    t.piece("handle")
    loft(t, [(0, .002, .4, .036, .028), (0, .004, .33, .05, .036), (0, .004, .2, .053, .041), (0, 0, .04, .046, .038), (0, -.002, -.12, .05, .038), (0, .006, -.27, .037, .032),
             (0, .024, -.4, .025, .025), (0, .024, -.52, .024, .022), (0, .008, -.62, .04, .023, 2.4), (0, .002, -.72, .058, .023, 2.8), (0, .002, -.815, .046, .021, 2.4)], seg=14, sub=2, ends=(.03, .025), col="sky")
    t.piece("grip")
    loft(t, [(0, .034, .29, .017, .012), (0, .038, .2, .028, .014), (0, .031, .04, .025, .014), (0, .031, -.1, .029, .014), (0, .034, -.17, .017, .011)], seg=10, sub=2, ends=(.02, .02), col="white")
    t.piece("bristles")
    for i, z in enumerate(np.linspace(-.645, -.815, 6)):
        for x in (-.032, 0, .032):
            if x and i in (0, 5):
                x *= .72
            h = (-.098 if x else -.088) - (.012 if i == 5 else 0)
            turn(t, [(0, h), (.015, h + .002), (.0195, h + .012), (.015, h + .05), (.0125, -.008)], seg=5, strand=.1, at=(x, 0, z), col="spearmint" if i % 2 else "white")


def lipstick(t):
    e = .3 - FLOOR
    t.piece("base")
    turn(t, [(0, -e), (.086, -e, .014), (.09, -.12), (.086, -.012, .012), (.07, -.004)], seg=20, r=FWD, col="ink")
    t.piece("case")
    turn(t, [(.07, -.02), (.078, -.02, .006), (.078, .012, .006), (.071, .018, .004), (.071, .19), (.074, .202, .006), (.074, .214, .006), (.063, .214, .004), (.061, .16), (0, .16)], seg=20, r=FWD, col="brass")
    t.piece("bullet")                                           # white, tinted in play; cut at a slant and rounded over
    slant = lambda V: np.c_[V[:, 0], V[:, 1] - V[:, 2] * .95 * smoothstep((V[:, 1] - .3) / .16), V[:, 2]]
    turn(t, [(0, .1), (.054, .1, .006), (.054, .33), (.0535, .37), (.05, .405), (.041, .43), (.026, .445), (0, .452)], seg=20, col="white", warp=slant, r=FWD)


def smoothstep(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def blush(t):
    t.piece("handle")
    turn(t, [(0, .39), (.022, .385), (.034, .36), (.04, .3), (.05, .14), (.052, .02), (.046, -.12), (.043, -.26), (.05, -.38), (.052, -.42)][::-1], seg=16, r=BACK, col="ink")
    t.piece("ferrule")
    turn(t, [(.048, .39), (.057, .395, .006), (.058, .43, .006), (.052, .442), (.056, .456, .006), (.062, .49), (.074, .53), (.079, .555, .006), (.068, .56)], seg=20, r=FWD, col="brass")
    t.piece("head")                                             # white, tinted in play
    turn(t, [(.06, .53), (.077, .552), (.115, .6), (.15, .655), (.166, .715), (.16, .775), (.134, .83), (.092, .872), (.046, .895), (0, .902)], seg=28, r=FWD, strand=.16, col="white")


def shadow(t):
    t.piece("wand")
    turn(t, [(0, -.36), (.02, -.355), (.031, -.335), (.034, -.29), (.028, -.24), (.026, -.12), (.032, .05), (.036, .2), (.034, .34), (.03, .47)], seg=14, r=FWD, col="white")
    t.piece("collar")
    for a, b in ((-.262, -.238), (.462, .53)):
        turn(t, [(.026, a), (.039, a, .006), (.04, b, .006), (.03, b)], seg=16, r=FWD, col="brass")
    t.piece("head")
    with t.at(s=(1, .62, 1)):
        turn(t, [(.03, .515), (.04, .535), (.056, .585), (.063, .64), (.057, .695), (.04, .742), (.02, .768), (0, .776)], seg=16, r=FWD, col="white")


def trimmer(t):
    t.piece("body")
    turn(t, [(0, -.45), (.03, -.446), (.054, -.427), (.069, -.39), (.077, -.31), (.076, -.18), (.069, -.03), (.066, .1), (.071, .22), (.079, .33), (.08, .385, .008), (.07, .39)], seg=20, r=FWD, col="coral")
    t.piece("switch")
    loft(t, [(0, .062, .07, .017, .014), (0, .066, .03, .026, .017), (0, .066, -.06, .026, .017), (0, .064, -.1, .017, .014)], seg=10, sub=1, ends=(.02, .02), col="white")
    turn(t, [(.013, .07), (.011, .083), (0, .087)], seg=8, at=(0, 0, -.2), col="mint")
    t.piece("ring")
    turn(t, [(.07, .388), (.086, .39, .009), (.0885, .412), (.086, .434, .009), (.06, .438)], seg=20, r=FWD, col="sun")
    t.piece("neck")
    loft(t, [(0, 0, -.43, .062, .062, 2), (0, 0, -.49, .054, .056, 2), (0, 0, -.57, .036, .048, 2.4), (0, 0, -.65, .026, .052, 3.2), (0, 0, -.71, .021, .062, 4)], seg=16, sub=2, ends=(None, .006), col="steel")
    t.ext(comb(5, .027, .755, .69, .812), .014, x=-.011, r=SIDE, b=.003, col="steel", tone=-.1)
    t.piece("blade")
    t.ext(comb(5, .025, .752, .7, .8), .014, x=.009, r=SIDE, b=.003, col="edge")


def browpencil(t):
    """A real pencil: the paint ends in scallops where the sharpener met the six flats."""
    R, flat = .047, .047 * math.cos(PI / 6)
    P, N, T, rim = [], [], [], []
    for k in range(6):                                          # per side: edge, middle, edge; the edges are bevelled by the gap to the next
        a = PI / 3 * k
        n = np.array([math.cos(a), math.sin(a)])
        s = np.array([-n[1], n[0]])
        for w in (-.42, 0, .42):
            q = n * flat + s * R * w
            rim.append(q)
            z = -.585 - (R - np.linalg.norm(q)) / .27
            P += [(*q, .39), (*q, z)]
            N += [(*n, 0)] * 2
    m = len(rim)
    for i in range(m):
        a, b = 2 * i, 2 * ((i + 1) % m)
        T += [(a, a + 1, b + 1), (a, b + 1, b)]
    t.piece("body")
    put(t, P, N, T, "cocoa")
    t.piece("wood")
    turn(t, [(R, .583), (.0105, .583 + (R - .0105) / .27)], seg=20, r=FWD, col="birch")
    t.piece("point")
    turn(t, [(.0115, .714), (.0045, .748), (0, .754)], seg=10, r=FWD, col="lead")
    t.piece("ferrule")
    turn(t, [(.044, .375), (.051, .378, .006), (.051, .402, .005), (.047, .409, .004), (.051, .416, .005), (.051, .442, .006), (.034, .456), (.012, .462)], seg=18, r=BACK, col="brass")
    t.piece("spoolie")
    turn(t, [(.009, .45), (.008, .49), (.008, .62), (0, .625)], seg=6, r=BACK, col="steel")
    for i in range(8):                                          # a twisted brush, disc by disc
        z, r = .482 + i * .018, (.026, .032, .036, .037, .036, .033, .028, .021)[i]
        rows = [[(.006 if q == 0 else r * (1 if j % 2 else .68)) * np.array([math.cos(v), math.sin(v)]) for j, v in enumerate(2 * PI * (np.arange(14) + i * .5) / 14)] for q in (0, 1)]
        V = [(*p, z - .008) for p in rows[0]] + [(*p, z) for p in rows[1]] + [(*p, z + .008) for p in rows[0]]
        M = [(*unit(p), -.6) for p in rows[0]] + [(*unit(p), 0) for p in rows[1]] + [(*unit(p), .6) for p in rows[0]]
        F = [f for q in (0, 14) for j in range(14) for f in ((q + j, q + (j + 1) % 14, q + 14 + (j + 1) % 14), (q + j, q + 14 + (j + 1) % 14, q + 14 + j))]
        put(t, V, M, F, "lead", .12 * (i % 2))


def cup(t):
    k = FLOOR - .3
    wall = lambda y: np.interp(y, [k, .27], [.183, .207])
    t.piece("glass")
    turn(t, [(0, k), (.178, k, .02), (wall(k + .06), k + .06), (.207, .262), (.215, .273), (.215, .287), (.206, .296), (.195, .29), (.19, .272), (.175, k + .05, .03), (0, k + .036)], seg=24, col="frost")
    t.piece("band")
    for y0, y1 in ((.0, .085), (.105, .122)):
        turn(t, [(wall(y0) + .003, y0), (wall(y1) + .003, y1)], seg=24, col="blue")
    t.piece("water")
    turn(t, [(0, .215), (.168, .215, .01), (.173, .244), (.163, .239), (0, .237)], seg=20, col="water")


def gem(t, y, r=.165):
    """A round brilliant: flat facets, each a shade of its own."""
    ring = lambda n, rad, h, a0=0.0: [np.array((rad * math.cos(a0 + 2 * PI * i / n), h, rad * math.sin(a0 + 2 * PI * i / n))) for i in range(n)]
    table, crown, up, low, pav = ring(8, r * .56, r * .62), ring(8, r * .84, r * .4, PI / 8), ring(16, r, r * .1), ring(16, r, r * .02), ring(8, r * .56, -r * .52, PI / 8)
    top, bottom = np.array((0, r * .62, 0)), np.array((0, -r * 1.12, 0))
    F = []
    for i in range(8):
        j, a = (i + 1) % 8, 2 * i
        b, c = a + 1, (a + 2) % 16
        F += [(top, table[i], table[j]), (table[i], crown[i], table[j]), (table[i], up[a], crown[i]), (table[j], crown[i], up[c]), (crown[i], up[a], up[b]), (crown[i], up[b], up[c])]
        F += [(low[a], low[b], pav[i]), (low[b], low[c], pav[i]), (low[c], pav[i], pav[j]), (pav[i], pav[j], bottom)]
    for i in range(16):
        F += [(up[i], low[i], low[(i + 1) % 16]), (up[i], low[(i + 1) % 16], up[(i + 1) % 16])]
    P, N, tone, light = [], [], [], unit((-.35, .8, .5))
    for n, f in enumerate(F):
        v = unit(np.cross(f[1] - f[0], f[2] - f[0]))
        v = v if v @ (sum(f) / 3) > 0 else -v
        P += [p + (0, y, 0) for p in f]
        N += [v] * 3
        tone += [float(np.clip(.55 * (v @ light) + .16 * ((n * 7) % 5 - 2) / 2, -.55, .75))] * 3
    lit = np.array([n % 11 in (1, 6, 10) for n in range(len(F))])       # these glow: it sparkles as it turns
    for mask, col in ((~lit, "jewel"), (lit, "timeglow")):
        k = np.repeat(mask, 3)
        put(t, np.array(P)[k], np.array(N)[k], np.arange(k.sum()).reshape(-1, 3), col, np.array(tone)[k] if col == "jewel" else 0)


def timestone(t):
    t.piece("post")
    turn(t, [(0, -2.5), (.092, -2.5, .012), (.09, -2.47, .008), (.062, -2.455), (.04, -2.42), (.03, -2.36), (.03, -2.2), (.036, -2.18), (.036, -2.15), (.028, -2.13), (.026, -1.2), (.028, -.34), (.038, -.32), (.038, -.28),
             (.03, -.26), (.034, -.16), (.055, -.08), (.11, -.025), (.2, -.002)], seg=14, at=(0, 0, -.02), col="brass")
    t.piece("dish")
    with t.at(s=(.95, 1, .95)):
        turn(t, SAUCER, seg=26, col="saucer")
    t.piece("claws")
    with t.at(0, FLOOR, 0, s=(1.2, 1.2, 1.2)):
        turn(t, [(.13, 0), (.135, .01, .008), (.12, .026), (.07, .038), (.045, .063), (.042, .088), (.058, .108), (.09, .12), (.098, .13, .008), (.088, .14), (0, .128)], seg=22, col="gold")
        for k in range(4):
            with t.at(r=(0, PI / 4 + k * PI / 2, 0)):           # sweeps out under the stone, up past its girdle and curls over it
                loft(t, [(0, .114, .07, .026, .018), (0, .138, .135, .024, .017), (0, .2, .187, .021, .015), (0, .288, .212, .018, .013), (0, .368, .2, .014, .011), (0, .413, .168, .009, .008)], seg=8, sub=2, ends=(None, .014), up=(0, .5, -1), col="gold")
    t.piece("gem")
    gem(t, .45, .2)


BUILD = {f.__name__: f for f in (dish, spray, foam, rinse, stripbox, nosestrip, toothbrush, lipstick, blush, shadow, trimmer, browpencil, cup, timestone)}
