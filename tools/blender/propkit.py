"""Low-poly prop kit for build_props.py: chunky bevelled primitives in Roblox data space (studs, +Y up), a baked
ambient-occlusion pass and hidden-face removal. Runs inside Blender's Python (numpy + mathutils).

Every primitive carries its own vertex normals (a bevelled box shades flat on its faces and soft on its edges without
splitting vertices), so winding is never written by hand: Geo.add turns each triangle to face its normals.
"""
import math
from contextlib import contextmanager
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

PI = math.pi
MATS = ["matte", "metal", "glow", "glass", "mirror"]        # order of the triangle groups; index = MeshData tag


def rgb(r, g, b):
    return np.array([r, g, b], float) / 255


def mix(a, b, t):
    return a + (b - a) * t


WHITE, BLACK = rgb(255, 255, 255), rgb(30, 28, 30)


def lighter(c, t=0.2):
    return mix(c, WHITE, t)


def darker(c, t=0.2):
    return mix(c, BLACK * 0.5, t)


def rot(rx=0, ry=0, rz=0):
    """CFrame.Angles(rx, ry, rz) as a 3x3 matrix."""
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    return (np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
            @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]))


def unit(a):
    a = np.asarray(a, float)
    return a / max(np.linalg.norm(a), 1e-12)


def arc(cx, cy, r, a0, a1, n, ry=None):
    """n + 1 points on an ellipse arc, angles in radians."""
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy + (ry or r) * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def smooth_path(pts, sub, closed=False):
    """Catmull-Rom through the points, `sub` steps per span."""
    P = np.asarray(pts, float)
    n = len(P)
    get = (lambda i: P[i % n]) if closed else (lambda i: P[min(max(i, 0), n - 1)])
    out = []
    for i in range(n if closed else n - 1):
        a, b, c, d = get(i - 1), get(i), get(i + 1), get(i + 2)
        for k in range(sub):
            t = k / sub
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(P[-1])
    return np.array(out)


# Stroke font (capitals on a 1-high grid, y = 0 baseline): lists of strokes; "~" first = smooth curve, "o" = closed curve.
_P = [("", (0, 0), (0, 1)), ("~", (0, 1), (.36, 1), (.6, .77), (.36, .5), (0, .5))]
_C = [("~", (.62, .82), (.36, 1), (.08, .8), (0, .5), (.08, .2), (.36, 0), (.62, .18))]
GLYPHS = {
    "A": [("", (0, 0), (.35, 1), (.7, 0)), ("", (.15, .34), (.55, .34))], "C": _C,
    "D": [("", (0, 0), (0, 1)), ("~", (0, 1), (.38, .95), (.62, .5), (.38, .05), (0, 0))],
    "F": [("", (0, 0), (0, 1), (.55, 1)), ("", (0, .52), (.45, .52))],
    "G": _C + [("", (.62, .18), (.62, .46), (.36, .46))], "K": [("", (0, 0), (0, 1)), ("", (.55, 1), (0, .42)), ("", (.18, .58), (.58, 0))],
    "L": [("", (0, 1), (0, 0), (.52, 0))], "N": [("", (0, 0), (0, 1), (.6, 0), (.6, 1))],
    "O": [("o", *arc(.36, .5, .36, 0, 2 * PI * 7 / 8, 7, .5))], "P": _P, "R": _P + [("", (.28, .5), (.62, 0))],
    "S": [("~", (.58, .84), (.3, 1), (.04, .77), (.3, .52), (.58, .25), (.3, 0), (0, .16))],
    "W": [("", (0, 1), (.2, 0), (.42, .7), (.64, 0), (.84, 1))], "Y": [("", (0, 1), (.33, .5), (.66, 1)), ("", (.33, .5), (.33, 0))],
    "!": [("", (.05, 1), (.05, .36)), ("", (.05, .06), (.05, 0))],
    # lower case: neon handwriting
    "f": [("~", (-.05, .3), (.2, .55), (.42, .95), (.32, 1.12), (.18, .9), (.16, .2), (.06, -.2)), ("", (0, .55), (.42, .55))],
    "l": [("~", (-.02, .25), (.2, .7), (.2, 1.08), (.07, 1), (.07, .2), (.2, .04), (.34, .18))],
    "o": [("o", *arc(.25, .3, .23, 0, 2 * PI * 7 / 8, 7, .29))],
    "p": [("", (.02, .6), (.02, -.4)), ("~", (.02, .42), (.22, .6), (.44, .32), (.22, .02), (.02, .16))],
    "y": [("~", (0, .6), (.05, .16), (.24, .06), (.42, .28)), ("~", (.45, .6), (.41, -.16), (.2, -.4), (0, -.24))],
}


class Geo:
    """Triangle soup under construction: positions, normals, colours, material index."""

    def __init__(self):
        self.P, self.N, self.C, self.M, self.T, self.n = [], [], [], [], [], 0
        self.stack = [(np.eye(3), np.zeros(3))]

    @contextmanager
    def at(self, x=0, y=0, z=0, r=(0, 0, 0), s=1.0):
        A, o = self.stack[-1]
        S = np.diag(np.broadcast_to(np.asarray(s, float), 3))
        self.stack.append((A @ rot(*r) @ S, o + A @ np.array([x, y, z], float)))
        yield self
        self.stack.pop()

    def add(self, P, N, T, col, mat="matte"):
        A, o = self.stack[-1]
        P = np.asarray(P, float) @ A.T + o
        N = np.asarray(N, float) @ np.linalg.inv(A)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        T = np.asarray(T, int).reshape(-1, 3)
        g = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        keep = np.linalg.norm(g, axis=1) > 1e-9
        T, g = T[keep].copy(), g[keep]
        bad = (g * N[T].sum(1)).sum(1) < 0
        T[bad] = T[bad][:, [0, 2, 1]]
        col = np.asarray(col, float)
        self.P.append(P)
        self.N.append(N)
        self.C.append(np.broadcast_to(col, (len(P), 3)).copy())
        self.M.append(np.full(len(P), MATS.index(mat)))
        self.T.append(T + self.n)
        self.n += len(P)

    # ------------------------------------------------------------------------------------------- solids
    def box(self, w, h, d, x=0, y=0, z=0, col=WHITE, mat="matte", b=None, r=(0, 0, 0), top=1.0):
        """Chamfered box (24 vertices, 44 triangles; b = 0: 12 triangles). top = scale of the upper face."""
        H = np.array([w, h, d], float) / 2
        b = min(H.min() * 0.4, 0.09) if b is None else min(b, H.min() * 0.95)
        P, N, ix = [], [], {}
        for s in np.ndindex(2, 2, 2):
            sg = np.array(s) * 2 - 1
            for a in range(3):
                ix[s, a] = len(P)
                e = H - b
                e[a] = H[a]
                P.append(sg * e)
                n = np.zeros(3)
                n[a] = sg[a]
                N.append(n)
        T = []
        for a in range(3):
            o1, o2 = [k for k in range(3) if k != a]
            for v in (0, 1):
                q = []
                for u in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    s = [0, 0, 0]
                    s[a], s[o1], s[o2] = v, *u
                    q.append(ix[tuple(s), a])
                T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
            if b > 0:                                   # the four edges running along axis a
                for u in np.ndindex(2, 2):
                    s0, s1 = [0, 0, 0], [0, 0, 0]
                    s0[o1], s0[o2], s1[o1], s1[o2] = *u, *u
                    s1[a] = 1
                    q = [ix[tuple(s0), o1], ix[tuple(s1), o1], ix[tuple(s1), o2], ix[tuple(s0), o2]]
                    T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
        if b > 0:
            T += [(ix[s, 0], ix[s, 1], ix[s, 2]) for s in np.ndindex(2, 2, 2)]
        P = np.array(P)
        if top != 1.0:
            k = 1 + (np.atleast_1d(top) - 1) * ((P[:, 1:2] + H[1]) / (2 * H[1]))
            P[:, [0, 2]] *= k if k.shape[1] == 2 else np.repeat(k, 2, 1)
        with self.at(x, y, z, r):
            self.add(P, N, T, col, mat)

    def pil(self, w, h, d, x=0, y=0, z=0, col=WHITE, mat="matte", n=3, e=5.0, r=(0, 0, 0)):
        """Overstuffed cushion: a superellipsoid (e = 2 is an ellipsoid, bigger is boxier). 12 n^2 triangles."""
        P, T, ix = [], [], {}
        for a in range(3):
            o1, o2 = [k for k in range(3) if k != a]
            for v in (-1, 1):
                g = np.empty((n + 1, n + 1), int)
                for i in range(n + 1):
                    for j in range(n + 1):
                        q = [0, 0, 0]
                        q[a], q[o1], q[o2] = v * n, 2 * i - n, 2 * j - n
                        k = tuple(q)
                        if k not in ix:
                            ix[k] = len(P)
                            P.append(k)
                        g[i, j] = ix[k]
                for i in range(n):
                    for j in range(n):
                        T += [(g[i, j], g[i + 1, j], g[i + 1, j + 1]), (g[i, j], g[i + 1, j + 1], g[i, j + 1])]
        Q = np.array(P, float) / n
        Q = np.tan(Q * PI / 4) if e < 3 else Q           # even spacing on round shapes
        Q /= (np.abs(Q) ** e).sum(1, keepdims=True) ** (1 / e)
        S = np.array([w, h, d], float) / 2
        N = np.sign(Q) * np.abs(Q) ** (e - 1) / S
        with self.at(x, y, z, r):
            self.add(Q * S, N, T, col, mat)

    def ball(self, dx, dy=None, dz=None, x=0, y=0, z=0, col=WHITE, mat="matte", n=2, r=(0, 0, 0)):
        self.pil(dx, dy or dx, dz or dx, x, y, z, col, mat, n, 2.0, r)

    def lathe(self, prof, x=0, y=0, z=0, col=WHITE, mat="matte", seg=12, r=(0, 0, 0), b=0.05, a0=0.0):
        """Revolve [(radius, height), ...] around Y. Corners sharper than 35 degrees are chamfered by b (split when b = 0)."""
        Q = [np.array(p, float) for p in prof]
        d = [unit(Q[i + 1] - Q[i]) for i in range(len(Q) - 1)]
        L = [np.linalg.norm(Q[i + 1] - Q[i]) for i in range(len(Q) - 1)]
        nr = [np.array([-t[1], t[0]]) for t in d]
        area = sum(Q[i][0] * Q[i + 1][1] - Q[i + 1][0] * Q[i][1] for i in range(len(Q) - 1))
        nr = [m * (-1 if area > 0 else 1) for m in nr]     # outward for a profile that runs from the bottom to the top
        rings = [(Q[0], nr[0])]
        for i in range(1, len(Q) - 1):
            if d[i - 1] @ d[i] > 0.82:
                rings.append((Q[i], unit(nr[i - 1] + nr[i])))
            else:
                k0, k1 = min(b, L[i - 1] * 0.45), min(b, L[i] * 0.45)
                rings += [(Q[i] - d[i - 1] * k0, nr[i - 1]), (Q[i] + d[i] * k1, nr[i])]
        rings.append((Q[-1], nr[-1]))
        P, N, T, idx = [], [], [], []
        for q, m in rings:
            k = 1 if q[0] < 1e-6 else seg
            idx.append([len(P) + i for i in range(k)])
            for i in range(k):
                a = a0 + 2 * PI * i / seg
                P.append((q[0] * math.cos(a), q[1], q[0] * math.sin(a)))
                N.append((m[0] * math.cos(a), m[1], m[0] * math.sin(a)))
        for A, B in zip(idx, idx[1:]):
            for i in range(seg):
                a, a2, c, c2 = A[i % len(A)], A[(i + 1) % seg % len(A)], B[i % len(B)], B[(i + 1) % seg % len(B)]
                T += [t for t in ((a, a2, c2), (a, c2, c)) if len(set(t)) == 3]
        with self.at(x, y, z, r):
            self.add(P, N, T, col, mat)

    def cyl(self, rad, h, x=0, y=0, z=0, col=WHITE, mat="matte", seg=12, r=(0, 0, 0), b=0.05, r2=None):
        """Closed cylinder centred on (x, y, z), axis Y; r2 = top radius."""
        self.lathe([(0, -h / 2), (rad, -h / 2), (rad if r2 is None else r2, h / 2), (0, h / 2)], x, y, z, col, mat, seg, r, min(b, h * 0.3, rad * 0.4), PI / seg)

    def disc(self, rad, h, x=0, y=0, z=0, col=WHITE, mat="matte", seg=16, b=0.04):
        """Cylinder with its axis along Z."""
        self.cyl(rad, h, x, y, z, col, mat, seg, (PI / 2, 0, 0), b)

    def rod(self, p, q, rad, col=WHITE, mat="matte", seg=6, r2=None):
        self.tube([p, q], rad, col, mat, seg, r2=r2)

    def tube(self, pts, rad, col=WHITE, mat="matte", seg=6, sub=0, closed=False, r2=None, flat=1.0, caps=True):
        """Round tube along a path (Catmull-Rom smoothed when sub > 0), radius rad -> r2."""
        P = smooth_path(pts, sub, closed) if sub else np.asarray(pts, float)
        n = len(P)
        tan = [unit(P[(i + 1) % n] - P[i - 1]) if closed else unit(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]) for i in range(n)]
        u = np.array([0, 0, 1.0]) if abs(tan[0][2]) < 0.9 else np.array([0, 1.0, 0])
        V, N, rings = [], [], []

        def ring(c, t, k):
            idx = []
            for j in range(seg):
                a = 2 * PI * (j + 0.5) / seg
                e = math.cos(a) * u * flat + math.sin(a) * np.cross(t, u)
                idx.append(len(V))
                V.append(c + e * k)
                N.append(e)
            rings.append(idx)
        for i in range(n):
            u = unit(u - tan[i] * (u @ tan[i]))
            k = rad if r2 is None else rad + (r2 - rad) * i / max(n - 1, 1)
            ring(P[i], tan[i], k)
        T = []
        for A, B in list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else []):
            for j in range(seg):
                j2 = (j + 1) % seg
                T += [(A[j], A[j2], B[j2]), (A[j], B[j2], B[j])]
        if not closed and caps:
            for R, i, s, k in ((rings[0], 0, -1, rad), (rings[-1], -1, 1, rad if r2 is None else r2)):
                T += [(len(V), R[j], R[(j + 1) % seg]) for j in range(seg)]
                V.append(P[i] + tan[i] * s * k * 0.45)
                N.append(tan[i] * s)
        self.add(V, N, T, col, mat)

    def ring(self, R, rad, x=0, y=0, z=0, col=WHITE, mat="matte", seg=16, side=6, r=(0, 0, 0), a0=0.0, a1=2 * PI, ry=None, flat=1.0):
        """Torus (or part of one) in the XY plane."""
        full = abs(a1 - a0) > 6.28
        pts = [(p[0], p[1], 0) for p in arc(0, 0, R, a0, a1, seg, ry)]
        with self.at(x, y, z, r):
            self.tube(pts[:-1] if full else pts, rad, col, mat, side, closed=full, flat=flat)

    def ext(self, poly, d, x=0, y=0, z=0, col=WHITE, mat="matte", b=0.05, r=(0, 0, 0), front=None):
        """Prism of an XY outline, depth d along Z centred on z, front and back edges chamfered. front = colour of the -Z face."""
        Q = np.asarray(poly, float)
        n = len(Q)
        if sum(Q[i][0] * Q[(i + 1) % n][1] - Q[(i + 1) % n][0] * Q[i][1] for i in range(n)) < 0:
            Q = Q[::-1]
        e = [unit(Q[(i + 1) % n] - Q[i]) for i in range(n)]
        en = [np.array([t[1], -t[0]]) for t in e]                # outward edge normals
        inner = np.array([Q[i] - unit(en[i - 1] + en[i]) * b / max(0.35, unit(en[i - 1] + en[i]) @ en[i]) for i in range(n)])
        b = min(b, d * 0.45)
        tri = [t for t in tessellate_polygon([[Vector((q[0], q[1], 0)) for q in inner]])]
        with self.at(x, y, z, r):
            for s, c in ((-1, col if front is None else front), (1, col)):
                self.add(np.c_[inner, np.full(n, s * d / 2)], np.tile([0, 0, s], (n, 1)), tri, c, mat)
            P, N, T = [], [], []
            for i in range(n):
                j = (i + 1) % n
                soft = lambda k: unit(en[k - 1] + en[k]) if en[k - 1] @ en[k] > 0.75 else None
                na = soft(i) if soft(i) is not None else en[i]
                nb = soft(j) if soft(j) is not None else en[i]
                o = len(P)
                for q, qi, m in ((Q[i], inner[i], na), (Q[j], inner[j], nb)):
                    for w, zz, nz in ((qi, -d / 2, -0.9), (q, -d / 2 + b, 0), (q, d / 2 - b, 0), (qi, d / 2, 0.9)):
                        P.append((w[0], w[1], zz))
                        N.append((m[0], m[1], nz))
                for k in range(3):
                    T += [(o + k, o + k + 1, o + k + 5), (o + k, o + k + 5, o + k + 4)]
            self.add(P, N, T, col, mat)

    def frame(self, w, h, bar, d, x=0, y=0, z=0, col=WHITE, mat="matte", b=None):
        """Four bars around a w x h opening (same envelope as Kit.frame)."""
        for s in (-1, 1):
            self.box(w + bar * 2, bar, d, x, y + s * (h + bar) / 2, z, col, mat, b)
            self.box(bar, h + bar, d * 0.96, x + s * (w + bar) / 2, y, z, col, mat, b)

    def leaf(self, base, dirv, length, width, droop, col, notch=0.0, k=4, up=(0, 1, 0), curl=0.15, col2=None):
        """Two-sided leaf along dirv that bends down by droop; notch > 0 cuts monstera splits into the edge."""
        d, base = unit(dirv), np.asarray(base, float)
        side = np.cross(d, up)
        side = unit(side) if np.linalg.norm(side) > 0.05 else np.array([1.0, 0, 0])
        nrm = unit(np.cross(side, d))
        V, T = [], []
        for i in range(k + 1):
            t = i / k
            c = base + d * length * t - np.array([0, 1, 0]) * droop * length * t * t
            w = width / 2 * math.sin(PI * min(0.12 + t * 0.88, 1.0) ** 0.75) * (1 - notch * (i % 2)) + (0.012 if i < k else 0)
            V += [c - side * w + nrm * curl * w, c, c + side * w + nrm * curl * w]
            if i:
                o = 3 * i
                T += [(o - 3, o - 2, o + 1), (o - 3, o + 1, o), (o - 2, o - 1, o + 2), (o - 2, o + 2, o + 1)]
        V = np.array(V)
        F = np.array(T)
        N = np.zeros_like(V)
        g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        g *= np.sign((g @ nrm))[:, None]
        for a in range(3):
            np.add.at(N, F[:, a], g)
        c = np.array([col if i % 3 == 1 else (col if col2 is None else col2) for i in range(len(V))])
        self.add(V, N, T, c)
        self.add(V - nrm * 0.012, -N, T, c * 0.82)

    def text(self, s, h, rad, col, mat="matte", x=0, y=0, z=0, r=(0, 0, 0), gap=0.34, wob=None, flat=1.0, seg=5, fit=None):
        """Tube lettering centred on (x, y), read from +Z (rotate by pi around Y for a sign that faces -Z).
        fit = widest it may get: the letters are condensed to it."""
        cur, strokes = 0.0, []
        for i, ch in enumerate(s):
            if ch == " ":
                cur += 0.42
                continue
            dy, tilt = wob[i % len(wob)] if wob else (0, 0)
            pts_all = [p for st in GLYPHS[ch] for p in st[1:]]
            for st in GLYPHS[ch]:
                q = [(cur + p[0] + tilt * p[1], p[1] + dy, 0) for p in st[1:]]
                strokes.append((st[0], np.array(q) * h))
            cur += max(p[0] for p in pts_all) + gap
        w = (cur - gap) * h
        if fit and w > fit:
            strokes = [(k, q * [fit / w, 1, 1]) for k, q in strokes]
            w = fit
        with self.at(x, y, z, r):
            with self.at(-w / 2, -h / 2, 0):
                for kind, q in strokes:
                    if kind == "":
                        for a, c in zip(q, q[1:]):
                            self.tube([a, c], rad, col, mat, seg, flat=flat)
                    else:
                        self.tube(q, rad, col, mat, seg, sub=2, closed=kind == "o", flat=flat)
        return w

    # ------------------------------------------------------------------------------------------- finish
    def finish(self, floor=False, wall=None, ao=0.5, step=0.12, levels=12):
        """Drop faces nobody can see, bake ambient occlusion into the colours, weld, sort triangles by material.
        floor: the piece stands on its lowest y; wall: its back lies on z = wall; step: spacing of the hidden-face samples, None keeps them all; levels: steps of shade. Returns dict P N C M T."""
        P, N, C = np.concatenate(self.P), np.concatenate(self.N), np.concatenate(self.C)
        M, T = np.concatenate(self.M), np.concatenate(self.T)
        fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        area = np.linalg.norm(fn, axis=1) / 2
        fn /= np.maximum(area[:, None] * 2, 1e-12)
        keep = np.ones(len(T), bool)
        lo = P[:, 1].min()
        if floor:
            keep &= ~((P[T][:, :, 1].max(1) < lo + 0.02) & (fn[:, 1] < -0.9))
        if wall is not None:
            keep &= ~((P[T][:, :, 2].min(1) > wall - 0.03) & (fn[:, 2] > 0.9))
        solid = M[T[:, 0]] != MATS.index("glass")
        S = T[solid]
        verts = P.tolist()
        faces = S.tolist()
        bvh = BVHTree.FromPolygons(verts, faces)
        g = np.arange(64) + 0.5
        z = 1 - 2 * g / 64
        a = g * PI * (1 + 5 ** 0.5)
        sph = np.stack([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z], 1)
        for f in np.where(keep & solid)[0] if step else []:              # hidden = no ray from any sample leaves the piece
            tri, n = P[T[f]], fn[f]
            dirs = sph[sph @ n > 0.05]
            k = int(min(8, max(2, math.ceil(math.sqrt(area[f]) / step))))
            seen = False
            for i in range(k):
                for j in range(k - i):
                    u, v = (i + 1 / 3) / k, (j + 1 / 3) / k
                    o = Vector(tri[0] + (tri[1] - tri[0]) * u + (tri[2] - tri[0]) * v + n * 0.004)
                    if any(bvh.ray_cast(o, Vector(e))[0] is None for e in dirs):
                        seen = True
                        break
                if seen:
                    break
            keep[f] = seen
        T = T[keep]
        size = P.max(0) - P.min(0)
        reach = float(np.clip(size.max() * 0.35, 0.35, 1.6))
        shade = np.ones(len(P))
        used = np.unique(T)
        lit = [MATS.index(m) for m in ("glow", "glass", "mirror")]
        for i in used:
            if M[i] in lit:
                continue
            o = P[i] + N[i] * 0.015
            occ = tot = 0.0
            for e in sph:
                w = e @ N[i]
                if w <= 0.05:
                    continue
                tot += w
                hit = bvh.ray_cast(Vector(o), Vector(e), reach)
                dist = hit[3] if hit[0] is not None else None
                if floor and e[1] < 0:
                    d = (lo - o[1]) / e[1]
                    dist = min(d, dist) if dist is not None else (d if d < reach else None)
                if dist is not None:
                    occ += w * (1 - max(dist, 0) / reach) ** 0.7
            shade[i] = 1 - ao * occ / tot
        C = C * (np.round(shade * levels) / levels)[:, None]
        key = np.round(np.c_[P * 2000, N * 60, C * 255, M]).astype(np.int64)
        _, first, inv = np.unique(key[used], axis=0, return_index=True, return_inverse=True)
        remap = np.zeros(len(P), int)
        remap[used] = inv.ravel()
        src = used[first]
        T = remap[T]
        T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
        P, N, C, M = P[src], N[src], C[src], M[src]
        T = T[np.argsort(M[T[:, 0]], kind="stable")]
        return dict(P=P, N=N, C=C, M=M, T=T)
