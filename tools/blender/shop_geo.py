"""Parametric low-poly shapes for build_shop.py (plain Python and numpy, no Blender).

Space: Roblox studs, Y up. Shapes are drawn in the xy plane and pushed out along +z; Piece.at() turns them.
"""
import math, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshkit as mk

WHITE = (255, 255, 255)
SMOOTH = math.cos(math.radians(50))        # faces meeting flatter than this are shaded as one surface


def hx(h):
    return mk.hex_rgb(h) if isinstance(h, str) else h


def mix(a, b, t):
    return tuple(x * (1 - t) + y * t for x, y in zip(hx(a), hx(b)))


def rotY(deg):
    """CFrame.Angles(0, yaw, 0)."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


UP = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)       # drawing lies on the floor: (x, y, out) -> (x, out, -y)
DOWN = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)     # drawing on the ceiling:    (x, y, out) -> (x, -out, y)


# ------------------------------------------------------------------------------------------------ outlines (ccw)
def rect(x0, x1, y0, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def arc(x, y, r, a0, a1, n):
    return [(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def arch(r, y0, ys, n=14):
    return [(-r, y0), (r, y0)] + arc(0, ys, r, 0, 180, n)


def pill(r, y0, y1, n=12):
    return arc(0, y1 - r, r, 0, 180, n) + arc(0, y0 + r, r, 180, 360, n)


def rrect(x0, x1, y0, y1, r, n=4):
    return arc(x1 - r, y0 + r, r, -90, 0, n) + arc(x1 - r, y1 - r, r, 0, 90, n) + arc(x0 + r, y1 - r, r, 90, 180, n) + arc(x0 + r, y0 + r, r, 180, 270, n)


def shift(loop, dx):
    return [(x + dx, y) for x, y in loop]


def hole(loop):
    return loop[::-1]


def bar(w, h, b=0.06, back=0.0):
    """Frame profile for sweep(): outer foot, up, over, down the inside to `back`."""
    return [(w, 0), (w, h - b), (w - b, h), (b, h), (0, h - b), (0, back)]


def _miter(P, closed):
    """Per point: the vector that moves a loop one unit to the right of its direction."""
    d = np.roll(P, -1, 0) - P
    if not closed:
        d[-1] = d[-2]
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    n = np.stack([d[:, 1], -d[:, 0]], 1)
    m = np.roll(n, 1, 0)
    if not closed:
        m[0] = n[0]
    return (n + m) / np.maximum(1 + (n * m).sum(1), 0.3)[:, None]


def triangulate(loops):
    """Ear clipping. loops[0] ccw, the rest are holes (cw), each joined to the outline by the shortest free bridge.
    -> index triples into the concatenated loops."""
    pts = [tuple(p) for L in loops for p in L]
    cross = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    ids, k = [], 0
    for L in loops:
        ids.append(list(range(k, k + len(L))))
        k += len(L)
    ring, holes = ids[0], ids[1:]
    def free(a, b):
        for L in [ring] + holes:
            for i in range(len(L)):
                c, d = pts[L[i - 1]], pts[L[i]]
                if a in (c, d) or b in (c, d):
                    continue
                if cross(a, b, c) * cross(a, b, d) <= 0 and cross(c, d, a) * cross(c, d, b) <= 0:
                    return False
        return True
    while holes:
        best = sorted((math.dist(pts[ring[i]], pts[h[j]]), i, n, j) for n, h in enumerate(holes) for i in range(len(ring)) for j in range(len(h)))
        _, i, n, j = next(q for q in best if free(pts[ring[q[1]]], pts[holes[q[2]][q[3]]]))
        h = holes.pop(n)
        ring = ring[:i + 1] + h[j:] + h[:j + 1] + ring[i:]
    out = []
    while len(ring) > 3:
        ears = []
        for i in range(len(ring)):
            a, b, c = (pts[ring[k % len(ring)]] for k in (i - 1, i, i + 1))
            if cross(a, b, c) > 1e-9 and not any(q not in (a, b, c) and cross(a, b, q) >= 0 and cross(b, c, q) >= 0 and cross(c, a, q) >= 0 for q in (pts[r] for r in ring)):
                ears.append((math.dist(a, c), i))
        if not ears:                                                  # only straight runs left
            i = min(range(len(ring)), key=lambda i: abs(cross(*(pts[ring[k % len(ring)]] for k in (i - 1, i, i + 1)))))
        else:
            i = min(ears)[1]
            out.append((ring[i - 1], ring[i], ring[(i + 1) % len(ring)]))
        ring.pop(i)
    return out + [tuple(ring)]


# ------------------------------------------------------------------------------------------------ pieces
class Piece:
    """A pile of planar faces with colours; finish() smooths, welds and shades it."""
    def __init__(s, mat="SmoothPlastic", shadow=False, color=None, reflect=0, ao=1):
        s.mat, s.shadow, s.color, s.reflect, s.ao = mat, shadow, color, reflect, ao
        s.F = []
        s.at()

    def at(s, x=0, y=0, z=0, R=None):
        s.O, s.R = np.array([x, y, z], float), np.eye(3) if R is None else R
        return s

    def face(s, pts, col, ao=1.0):
        """Convex planar polygon, counter-clockwise seen from outside."""
        P = np.array(pts, float) @ s.R.T + s.O
        n = np.zeros(3)
        for i in range(1, len(P) - 1):
            n += np.cross(P[i] - P[0], P[i + 1] - P[0])
        a = np.linalg.norm(n)
        if a > 1e-7:
            s.F.append((P, n / a, a / 2, hx(col), ao))

    def flat(s, pts, z, col, ao=1.0):
        s.face([(x, y, z) for x, y in pts], col, ao)

    def grid(s, x0, x1, y0, y1, z, col, sx=5.0, sy=2.7):
        """A flat wall in cells, so contact shadows stay near what casts them."""
        nx, ny = max(1, round((x1 - x0) / sx)), max(1, round((y1 - y0) / sy))
        X, Y = np.linspace(x0, x1, nx + 1), np.linspace(y0, y1, ny + 1)
        for i in range(nx):
            for j in range(ny):
                s.flat(rect(X[i], X[i + 1], Y[j], Y[j + 1]), z, col)

    def box(s, x0, x1, y0, y1, z0, z1, col, bev=0.0, skip=""):
        """Bevelled box. skip = sides left out because nobody sees them (x = min side, X = max side, ...)."""
        lo, hi = (x0, y0, z0), (x1, y1, z1)
        gone = lambda i, t: ("xyz"[i].upper() if t > 0 else "xyz"[i]) in skip
        c = lambda i, t: hi[i] if t > 0 else lo[i]
        ins = lambda i, t: c(i, t) - t * (0 if gone(i, t) else bev)
        def put(pts, out):
            p = np.array(pts)
            s.face(pts if np.cross(p[1] - p[0], p[2] - p[0]) @ np.array(out, float) > 0 else pts[::-1], col)
        pt = lambda d: [d[0], d[1], d[2]]
        for i in range(3):
            j, k = (i + 1) % 3, (i + 2) % 3
            for t in (-1, 1):
                if gone(i, t):
                    continue
                put([pt({i: c(i, t), j: ins(j, a), k: ins(k, b)}) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [t if a == i else 0 for a in range(3)])
                for u in (-1, 1) if bev else ():           # bevel to face j, running along k
                    if not gone(j, u):
                        A = lambda w: pt({i: c(i, t), j: ins(j, u), k: ins(k, w)})
                        B = lambda w: pt({i: ins(i, t), j: c(j, u), k: ins(k, w)})
                        put([A(-1), B(-1), B(1), A(1)], [t if a == i else u if a == j else 0 for a in range(3)])
        for t in (-1, 1) if bev else ():
            for u in (-1, 1):
                for w in (-1, 1):
                    if not (gone(0, t) or gone(1, u) or gone(2, w)):
                        put([[c(0, t), ins(1, u), ins(2, w)], [ins(0, t), c(1, u), ins(2, w)], [ins(0, t), ins(1, u), c(2, w)]], (t, u, w))

    def slab(s, loop, z0, z1, col, holes=(), bev=0.0, side=None, sides=True, ao=1.0):
        """Flat shape (loop ccw, holes cw) with its face at z1 and walls down to z0; open at the back."""
        inset = []
        for L in [loop] + list(holes):
            L = np.array(L, float)
            I = L - _miter(L, True) * bev
            inset.append(I)
            for i in range(len(L)) if sides else ():
                j = (i + 1) % len(L)
                s.face([(*L[i], z0), (*L[j], z0), (*L[j], z1 - bev), (*L[i], z1 - bev)], side or col, ao)
                if bev:
                    s.face([(*L[i], z1 - bev), (*L[j], z1 - bev), (*I[j], z1), (*I[i], z1)], col, ao)
        flat = [p for L in inset for p in L]
        area = 0
        for t in triangulate(inset):
            a, b, c = (flat[i] for i in t)
            area += (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            s.face([(*a, z1), (*b, z1), (*c, z1)], col, ao)
        want = sum(x0 * y1 - x1 * y0 for L in inset for (x0, y0), (x1, y1) in zip(L, np.roll(L, -1, 0)))
        assert abs(area - want) < 1e-3 * abs(want), "outline crosses itself: area %.3f, want %.3f" % (area / 2, want / 2)

    def sweep(s, path, prof, col, closed=False):
        """Moulding along a path. prof = [(offset to the right of the path, z)] from the right-hand foot over the top.
        A ccw loop has its outside on the right, a left-to-right line its underside. col may be one colour per step."""
        P = np.array(path, float)
        off = _miter(P, closed)
        Q = [[(*(P[i] + off[i] * o), z) for o, z in prof] for i in range(len(P))]
        for i in range(len(P) if closed else len(P) - 1):
            a, b = Q[i], Q[(i + 1) % len(P)]
            for k in range(len(prof) - 1):
                s.face([a[k], b[k], b[k + 1], a[k + 1]], col[k] if isinstance(col, list) else col)

    def lathe(s, prof, col, seg=12, a0=0, a1=360, x=0, y=0, z=0):
        """prof = [(radius, height)] bottom to top, round the y axis; angles 0..180 are the +z half."""
        A = [math.radians(a0 + (a1 - a0) * i / seg) for i in range(seg + 1)]
        p = lambda r, h, a: (x + r * math.cos(a), y + h, z + r * math.sin(a))
        for i in range(seg):
            for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
                q = [p(r0, h0, A[i])] + ([p(r1, h1, A[i])]) + ([p(r1, h1, A[i + 1])] if r1 else []) + ([p(r0, h0, A[i + 1])] if r0 else [])
                s.face(q, col)

    def ball(s, x, y, z, r, col, seg=8, rows=5):
        s.lathe([(0 if k in (0, rows) else r * math.sin(math.pi * k / rows), -r * math.cos(math.pi * k / rows)) for k in range(rows + 1)], col, seg, x=x, y=y, z=z)


def streaks(p, x, y, k, z, col):
    """The cartoon mirror cue: two diagonal highlights."""
    for dx, w, l in ((-0.75, 0.34, 1.25), (-0.1, 0.17, 0.75)):
        p.flat([(x + a * k, y + b * k) for a, b in ((dx - l * .6, -l), (dx + w - l * .6, -l), (dx + w + l * .6, l), (dx + l * .6, l))], z, col)


def flutes(p, x0, x1, n, y0, y1, d, c1, c2):
    w = (x1 - x0) / n
    prof = [(0, 0), (.14, .7), (.38, 1), (.62, 1), (.86, .7), (1, 0)]
    for i in range(n):
        for k in range(5):
            (a, za), (b, zb) = prof[k], prof[k + 1]
            xa, xb = x0 + (i + a) * w, x0 + (i + b) * w
            p.face([(xa, y0, za * d), (xb, y0, zb * d), (xb, y1, zb * d), (xa, y1, za * d)], c1 if 0 < k < 4 else c2)


# ------------------------------------------------------------------------------------------------ shading
HEMI = np.array([(math.sqrt((i + .5) / 40) * math.cos(i * 2.39996), math.sqrt((i + .5) / 40) * math.sin(i * 2.39996), math.sqrt(1 - (i + .5) / 40)) for i in range(40)])


def rays(tris, reach):
    """-> cast(origin, directions): distance to the nearest of `tris` (n, 3, 3) per direction, inf beyond reach."""
    A, E, G = tris[:, 0], tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]
    lo, hi = tris.min(1) - reach, tris.max(1) + reach
    def cast(o, D):
        near = ((o > lo) & (o < hi)).all(1)
        a, e, g = A[near], E[near], G[near]
        h = np.cross(D[:, None], g)
        det = (h * e).sum(2)
        with np.errstate(divide="ignore", invalid="ignore"):
            f, s = 1 / det, o - a
            u, q = f * (h * s).sum(2), np.cross(s, e)
            v, t = f * (D @ q.T), f * (g * q).sum(1)
            t = np.where((abs(det) > 1e-9) & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4) & (t < reach), t, np.inf)
        return t.min(1, initial=np.inf)
    return cast


def finish(p, place, cast, reach=2.6):
    """-> positions, normals, rgb (0..255), triangles: shared normals across bevels and curves (big faces win, so bevels look
    round), contact shadow from the room (`cast`) multiplied into the colours. place = (name, x, y, z, yaw, tint)."""
    at = {}
    for i, f in enumerate(p.F):
        for v in f[0]:
            at.setdefault(tuple(np.round(v, 4)), []).append(i)
    vid, P, N, C, T, dim = {}, [], [], [], [], {}
    R, o = rotY(place[4]), np.array(place[1:4], float)

    def occluded(v, n):
        key = (tuple(np.round(v, 3)), tuple(np.round(n, 1)))
        if key not in dim:
            w = R @ n
            t = np.cross(w, [0, 1, 0] if abs(w[1]) < .9 else [1, 0, 0])
            t /= np.linalg.norm(t)
            b = np.cross(w, t)
            dist = cast(R @ v + o + w * .03, HEMI @ np.stack([t, b, w]))
            dim[key] = np.maximum(0, 1 - dist / reach).mean()
        return dim[key]

    for Q, n, _, col, ao in p.F:
        k = p.ao * ao * (1 if max(math.dist(a, Q[0]) for a in Q) < 6 else .35)     # a dark corner would smear over a big face
        ids = []
        for v in Q:
            m = sum(p.F[j][1] * p.F[j][2] for j in at[tuple(np.round(v, 4))] if p.F[j][1] @ n > SMOOTH)
            m = m / np.linalg.norm(m)
            f = 1 - round(.62 * occluded(v, m) * k * 9) / 9 if k else 1
            c = tuple(int(round(max(0, min(255, a * f)) / 3) * 3) for a in col)
            key = (tuple(np.round(v, 4)), tuple(np.round(m, 2)), c)
            if key not in vid:
                vid[key] = len(P)
                P.append(v); N.append(m); C.append(c)
            ids.append(vid[key])
        T += [(ids[0], ids[a], ids[a + 1]) for a in range(1, len(ids) - 1)]
    return np.array(P), np.array(N), np.array(C, float), np.array(T)


def palette(cols):
    """At most 256 colours (the format stores one byte): coarser steps until they fit."""
    step = 3
    while True:
        q = [tuple(min(255, int(round(a / step) * step)) for a in c) for c in cols]
        u = sorted(set(q))
        if len(u) <= 256:
            ix = {c: i for i, c in enumerate(u)}
            return u, np.array([ix[c] for c in q]), step
        step += 1
