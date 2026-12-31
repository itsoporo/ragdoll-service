"""Mesh kit of the second decoration collection (inside Blender's Python), on top of ../propkit.py.

A piece is a function named like its id in trees.py, plants.py, ... :   def coconut_shy(g): ...
g is a Piece: every propkit.Geo solid (box, pil, ball, lathe, cyl, disc, rod, tube, ring, ext, frame) plus the ones below.
Studs, the drawing's axes: X right, Y up, Z TOWARD THE VIEWER (the front). Floor and counter pieces stand on their lowest point,
ceiling pieces hang from their highest, wall pieces have their back on their lowest z: export() moves them there and centres the rest.
Colours: names of design/art/decor_more/palette.py, or (r, g, b) in 0..1. mat="matte" is the body, mat="glow" a lit screen or lamp,
mat="metal" the one group that moves (g.motion). At most 1500 triangles; hidden faces are dropped and soft shadows baked in for you."""
import re, sys, zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path += [str(HERE.parent), str(ROOT / "design/art/decor_more")]      # (after this folder: the drawings have the same names)
import meshkit
import propkit
from palette import PAINT
from propkit import PI, arc, mix, rot, smooth_path, unit  # noqa: F401  (for the pieces)

OUT = ROOT / "src/shared/meshes/decor"
LIMIT = 1500
SPINES = ("cherry", "teal", "mustard", "denim", "plum", "coral", "jade", "rose", "night", "cream")
# outlines: (how far along the leaf, how wide there), both 0..1. Every inner row costs 4 triangles a side.
SHAPES = dict(
    leaflet=[(0, 0), (.36, 1), (1, 0)],            # the cheapest: 4 triangles when thin
    lance=[(0, 0), (.25, .85), (.6, .8), (1, 0)],
    oval=[(0, 0), (.16, .68), (.45, 1), (.78, .68), (1, 0)],
    round=[(0, 0), (.1, .62), (.4, 1), (.75, .86), (.94, .42), (1, 0)],
    heart=[(-.12, .5), (.06, .92), (.3, 1), (.65, .6), (1, 0)],
    paddle=[(0, .08), (.1, .6), (.3, .98), (.62, 1), (.86, .7), (1, 0)],
    fiddle=[(0, .1), (.14, .5), (.34, .56), (.68, 1), (.9, .72), (1, 0)],
    blade=[(0, .7), (.3, 1), (.7, .85), (1, 0)],
)


def paint(c):
    if isinstance(c, str):
        code = PAINT.get(c, c)
        return np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
    return np.asarray(c, float)


def aim(up=0.0, a=0.0):
    """Unit direction: a = angle round Y (0 = right, PI / 2 = at the viewer), up = how steep. Radians."""
    return np.array([np.cos(a) * np.cos(up), np.sin(up), np.sin(a) * np.cos(up)])


class Piece(propkit.Geo):
    def __init__(self, name):
        super().__init__()
        self.id = name
        self.ao = .55               # strength of the baked shadows; less for big flat boards, whose corners darken the whole face
        self.step = .12             # spacing of the hidden-face samples; smaller keeps faces that only peep out between two solids
        self.motion = None          # dict(kind="spin"|"swing"|"slide", axis=(x,y,z), pivot=(x,y,z), seconds=, amplitude=radians or studs)
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))

    def add(self, P, N, T, col, mat="matte"):
        super().add(P, N, T, paint(col), mat)

    def mark(self):
        return len(self.P)

    def shade(self, start, lo, hi, axis=1, power=1.0):
        """Repaints everything added since start (= g.mark()) from lo at the bottom to hi at the top."""
        P = np.concatenate(self.P[start:])
        a, b = P[:, axis].min(), P[:, axis].max()
        for i in range(start, len(self.P)):
            self.C[i] = mix(paint(lo), paint(hi), np.clip((self.P[i][:, axis:axis + 1] - a) / max(b - a, 1e-6), 0, 1) ** power)

    @property
    def count(self):
        return sum(len(t) for t in self.T)

    def quad(self, pts, col, mat="matte"):
        """One flat convex face, its corners counterclockwise as seen from its front."""
        p = np.asarray(pts, float)
        n = unit(sum(np.cross(p[i] - p[0], p[i + 1] - p[0]) for i in range(1, len(p) - 1)))
        self.add(p, np.tile(n, (len(p), 1)), [(0, i, i + 1) for i in range(1, len(p) - 1)], col, mat)

    # ------------------------------------------------------------------------------------------ plants
    def leaf(self, base, way, length, width, droop=.25, col="leaf", tip=None, rib=None, shape="oval", thick=.1, fold=.2, roll=0.0, thin=False, notch=(), mat="matte"):
        """A creased leaf with a body: a top and a bottom sheet that meet in a sharp edge. way = its direction at the stalk, droop = how far the
        tip falls (x length). col -> tip along it, rib = colour of the crease. fold > 0: a valley, < 0: a roof. thick: x width. roll turns it
        round its stalk. thin: the top sheet only, half the triangles (for leaves under 0.4 stud wide; the game shows both sides).
        shape = a name in SHAPES or your own rows; notch = the rows (1, 2, ...) that are cut in, for torn and split leaves."""
        way, base = unit(way), np.asarray(base, float)
        side = np.cross(way, [0, 1.0, 0])
        side = unit(side) if np.linalg.norm(side) > .06 else np.array([1.0, 0, 0])
        side = side * np.cos(roll) + np.cross(side, way) * np.sin(roll)
        a, b, r = paint(col), paint(col if tip is None else tip), None if rib is None else paint(rib)
        rows = SHAPES[shape] if isinstance(shape, str) else shape
        for sheet in ((1,) if thin else (1, -1)):
            V, C, idx = [], [], []
            for i, (t, w) in enumerate(rows):
                w = w * width / 2 * (.45 if i in notch else 1)
                p = base + way * length * t - np.array([0, 1.0, 0]) * droop * length * t * t
                n = unit(np.cross(side, unit(way - np.array([0, 2.0, 0]) * droop * t)))
                c = mix(a, b, max(t, 0)) * (1 if sheet > 0 else .86)
                if w < 1e-6:
                    idx.append([len(V)] * 3)
                    V.append(p)
                    C.append(c)
                    continue
                idx.append([len(V), len(V) + 1, len(V) + 2])
                body = 0 if thin else n * sheet * thick * width * .5 * np.sin(PI * min(max(t, .04) * .9 + .06, 1))
                up = n * fold * w
                V += [p - side * w + up, p + body, p + side * w + up]
                C += [c, c if r is None or sheet < 0 else mix(r, c, .35 + .4 * max(t, 0)), c]
            T = []
            for A, B in zip(idx, idx[1:]):
                for k in (0, 1):
                    T += [f for f in ((A[k], A[k + 1], B[k + 1]), (A[k], B[k + 1], B[k])) if len(set(f)) == 3]
            V, T = np.array(V), np.array(T)
            g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
            if g.sum(0) @ np.cross(side, way) * sheet < 0:
                g = -g
            N = np.zeros_like(V)
            for k in range(3):
                np.add.at(N, T[:, k], g)
            self.add(V, N, T, np.array(C), mat)

    def frond(self, base, way, length, droop=.5, pairs=10, leaflet=.8, width=.16, col="palm", tip="palm_hi", stalk="palm_hi", r=.05, sweep=.75, hang=.35, bare=.12, mat="matte"):
        """A feathered palm or fern frond: an arching stalk with pairs of folded leaflets (4 triangles each) that sweep to its tip.
        leaflet = the length of the longest, sweep: 0 = straight out, 1 = along the stalk, hang = how far the leaflets fall."""
        way, base = unit(way), np.asarray(base, float)
        at = lambda t: base + way * length * t - np.array([0, 1.0, 0]) * droop * length * t * t
        self.tube([at(t) for t in np.linspace(0, .96, 5)], r, stalk, mat, 3, r2=r * .35, caps=False)
        for i in range(pairs):
            t = bare + (1 - bare) * i / (pairs - 1)
            tan = unit(way - np.array([0, 2.0, 0]) * droop * t)
            side = unit(np.cross(tan, [0, 1.0, 0]))
            size = leaflet * (np.sin(PI * (.2 + .72 * t)) * .75 + .25)
            k = sweep * (.45 + .55 * t)
            lo, hi = mix(paint(col), paint(tip), .6 * t), mix(paint(col), paint(tip), .35 + .65 * t)
            for s in (-1, 1):
                self.leaf(at(t) + side * s * r * .4, unit(side * s * (1 - k) + tan * (k + .25) + np.array([0, .18, 0])), size, width, hang, lo, hi, None, "leaflet", fold=-.35, thin=True, mat=mat)

    def limb(self, pts, radii, col="bark", hi=None, seg=8, sub=4, lump=.06, flare=0.0, step=0.0, start=False, mat="matte"):
        """A trunk or branch along smoothed points, with radii spread evenly over them; slightly lumpy, its ridges lighter than its furrows.
        flare > 0 spreads the roots at the first point; step > 0 makes every other ring a pale swollen scar (palm, bamboo). Only its far end is closed;
        start = True closes the first one too, where nothing covers it. Returns its points."""
        P = smooth_path(pts, sub)
        R = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(radii)), radii)
        T = np.gradient(P, axis=0)
        u = np.array([0, 0, 1.0]) if abs(unit(T[0])[2]) < .9 else np.array([1.0, 0, 0])
        lo, up = paint(col), paint(hi) if hi is not None else propkit.lighter(paint(col), .22)
        V, N, C, tris, phase = [], [], [], [], self.rng.uniform(0, 6.28, 3)
        for i, (p, t) in enumerate(zip(P, T)):
            t = unit(t)
            u = unit(u - t * (u @ t))
            w = np.cross(t, u)
            for j in range(seg):
                a = 2 * PI * j / seg
                wave = np.sin(3 * a + phase[0] + i * .55) * .6 + np.sin(2 * a + phase[1] - i * .8) * .4
                root = flare * max(0, 1 - i / 2.5) ** 2 * (1 + .5 * np.sin(4 * a + phase[2]))
                e = np.cos(a) * u + np.sin(a) * w
                V.append(p + e * R[i] * (1 + lump * wave + root + step * (i % 2)))
                N.append(e)
                C.append(mix(lo, up, np.clip(.45 + .5 * wave, 0, 1) if not step else i % 2))
            if i:
                o = i * seg
                for j in range(seg):
                    k = (j + 1) % seg
                    tris += [(o - seg + j, o - seg + k, o + k), (o - seg + j, o + k, o + j)]
        for i, out in ((len(P) - 1, 1), (0, -1))[:1 + start]:
            o, n = len(V), unit(T[i]) * out
            V.append(P[i] + n * R[i] * .4)
            N.append(n)
            C.append(up)
            tris += [(o, i * seg + j, i * seg + (j + 1) % seg) for j in range(seg)]
        self.add(V, N, tris, np.array(C), mat)
        return P

    def pad(self, x, y, z, w, h, d, lo="pine_lo", hi="pine", tuft="pine_hi", leaves=16, size=.16, n=2):
        """A bonsai cloud: a lumpy dark cushion lit from above, with small real leaves standing out of it (4 triangles each)."""
        s, c, box = self.mark(), np.array([x, y, z]), np.array([w, h, d])
        self.pil(w, h, d, x, y, z, lo, n=n, e=2.0)
        q = (self.P[-1] - c) / box * 2
        self.P[-1] = c + q * box / 2 * (1 + .09 * np.sin(q[:, :1] * 4.5 + 1) * np.cos(q[:, 2:] * 4.5))
        self.shade(s, lo, hi, power=.8)
        for i in range(leaves):
            a, v = i * 2.39996 + self.rng.uniform(-.2, .2), 1 - (i + .5) / leaves * 1.05
            r = np.sqrt(max(0, 1 - v * v))
            e = np.array([r * np.cos(a), v, r * np.sin(a)])
            k = size * self.rng.uniform(.85, 1.2)
            self.leaf(c + e * box * .46, unit(e / box * w * [1, .45, 1] + [np.cos(a * 3) * .5, .25, np.sin(a * 3) * .5]), k, k * .72, .2, mix(paint(hi), paint(tuft), .3 + .3 * v), tuft, None, "leaflet", fold=-.3, thin=True)

    def pot(self, r=1.0, h=1.4, y=0.0, col="teal", hi=None, rim="gold", soil="soil", seg=12, foot=.68, x=0.0, z=0.0, lip=.09):
        """A turned pot with a rolled rim and domed soil. r = its widest radius. Returns the height of the soil."""
        s = self.mark()
        self.lathe([(0, 0), (r * foot, 0), (r * (foot + .16), h * .28), (r * .97, h * .68), (r * .9, h * .9)], x, y, z, col, seg=seg, b=.05)
        if hi is not None:
            self.shade(s, col, hi)
        self.ring(r * .9, lip, x, y + h * .92, z, rim, seg=seg, side=5, r=(PI / 2, 0, 0))
        self.lathe([(r * .88, h * .84), (r * .5, h * .9), (0, h * .93)], x, y, z, soil, seg=seg)
        return y + h * .88

    # ------------------------------------------------------------------------------------------ cloth, books
    def cushion(self, w, h, d, x=0, y=0, z=0, col="velvet", hi=None, n=3, e=4.0, r=(0, 0, 0), dent=0.0, mat="matte"):
        """A stuffed cushion, lighter on top; 12 n^2 triangles. dent = how deep the middle of its upper face is sat in (studs)."""
        with self.at(x, y, z, r):
            self.pil(w, h, d, col=col, n=n, e=e, mat=mat)
            A, o = self.stack[-1]
        q = (self.P[-1] - o) @ A                    # (under g.at only turns and moves, no scale)
        if dent:
            k = np.exp(-(q[:, 0] / (w * .3)) ** 2 - (q[:, 2] / (d * .3)) ** 2) * (q[:, 1] > 0)
            self.P[-1] = self.P[-1] - np.outer(k * dent, A[:, 1])
        c = paint(col)
        self.C[-1] = mix(c * .9, paint(hi) if hi is not None else propkit.lighter(c, .16), np.clip(q[:, 1:2] / h + .5, 0, 1))

    def books(self, x0, x1, y, z, top=.95, depth=.8, colors=SPINES, band="gold", lean=True, wide=(.15, .28)):
        """A row of books from x0 to x1 standing on y, their spines at z (the front): round backs, gilt bands, paper on top; the last one
        leans. About 14 triangles a book. Returns where the row ends."""
        x, last, rng = x0, -1, self.rng
        while True:
            w, h, d, tilt = rng.uniform(*wide), rng.uniform(.74, 1) * top, depth * rng.uniform(.86, 1), 0.0
            if x + w > x1 - (.3 * top if lean else 0):
                h = top * .8
                tilt = .22                          # its foot is out, its head rests on the row
                if not lean or x + w + np.sin(tilt) * h > x1 + .03:
                    return x
            k = (last + 1 + rng.integers(len(colors) - 1)) % len(colors)
            last, c, f = k, paint(colors[k]), .035  # the spine bulges by f
            with self.at(x + np.sin(tilt) * h, y, z, (0, 0, tilt)):
                self.quad([(0, 0, -f), (w / 2, 0, 0), (w / 2, h, 0), (0, h, -f)], np.minimum(c * 1.05, 1))
                self.quad([(w / 2, 0, 0), (w, 0, -f), (w, h, -f), (w / 2, h, 0)], c * .95)
                self.quad([(0, 0, -d), (0, 0, -f), (0, h, -f), (0, h, -d)], c * .9)
                self.quad([(w, 0, -f), (w, 0, -d), (w, h, -d), (w, h, -f)], c * .9)
                self.quad([(0, h, -f), (w / 2, h, 0), (w, h, -f), (w, h, -d), (0, h, -d)], "paper")
                if band and rng.random() < .75:
                    b, t = h * rng.choice([.74, .82, .2]), .05
                    self.quad([(0, b, .008 - f), (w / 2, b, .008), (w / 2, b + t, .008), (0, b + t, .008 - f)], band)
                    self.quad([(w / 2, b, .008), (w, b, .008 - f), (w, b + t, .008 - f), (w / 2, b + t, .008)], band)
            if tilt:
                return x + w + np.sin(tilt) * h
            x += w + .004


# --------------------------------------------------------------------------------------------------- export
def swept(P, moving, m):
    """All positions the piece takes in a cycle."""
    if not m or m["kind"] == "screen":
        return P
    out, axis, r = [P], unit(m["axis"]), P[moving] - np.asarray(m["pivot"], float)
    for a in np.linspace(0, 2 * PI, 25):
        if m["kind"] == "slide":
            out.append(P[moving] + axis * np.sin(a) * m["amplitude"])
            continue
        a = a if m["kind"] == "spin" else np.sin(a) * m["amplitude"]
        out.append(m["pivot"] + r * np.cos(a) + np.cross(axis, r) * np.sin(a) + np.outer(r @ axis, axis) * (1 - np.cos(a)))
    return np.concatenate(out)


def export(g, item):
    """Finish, put on its mount, turn to Roblox's axes (front = -Z), check and write src/shared/meshes/decor/<id>.luau."""
    raw, m, place = g.count, g.motion, item["placement"]
    mount = 2 if place == "wall" else 1
    f = g.finish(ao=g.ao, floor=place in ("floor", "counter"), step=g.step)
    P, N, C, M, T = (f[k] for k in "PNCMT")
    if place == "wall":                             # nobody sees what lies on the wall
        T = T[P[T][:, :, 2].max(1) > P[:, 2].min() + .03]
    moving = M != 0
    glow = propkit.MATS.index("glow")
    kinds = set(M[moving])
    assert len(kinds) < 2, g.id + ": one group besides the body, glow or metal"
    if kinds == {glow} and not m:                   # a still screen or lamp. DecorView makes it Neon; the tests want an amplitude
        m = dict(kind="screen", axis=(1, 0, 0), pivot=P[moving].mean(0), seconds=6, amplitude=.0001)
    assert bool(kinds) == bool(m), g.id + ": g.motion and a mat='metal' group come together"
    # on its mount
    S = swept(P, moving, m)
    shift = -(S.min(0) + S.max(0)) / 2
    shift[mount] = -(S[:, mount].max() if place == "ceiling" else S[:, mount].min())
    size = np.ceil((S.max(0) - S.min(0)) * 20 - 1e-6) / 20
    turn = np.array([-1, 1, -1.0])
    P, N = (P + shift) * turn, N * turn
    a, b, c = P[T].transpose(1, 0, 2)
    face = np.cross(b - a, c - a)
    T = T[((face * N[T].sum(1)).sum(1) > 1e-9) & (np.linalg.norm(face, axis=1) > 1e-5)]
    assert len(T) <= LIMIT, f"{g.id}: {len(T)} triangles, at most {LIMIT} ({raw} before the hidden ones went)"
    used = np.unique(T)
    to = np.zeros(len(P), int)
    to[used] = np.arange(len(used))
    P, N, C, moving, T, n = P[used], N[used], C[used], moving[used], to[T], len(used)
    for step in (1, 2, 3, 4, 6, 8, 12, 16):         # at most 256 colours
        colors, index = np.unique(np.clip(np.round(np.clip(C, 0, 1) * 255 / step) * step, 0, 255).astype(int), axis=0, return_inverse=True)
        if len(colors) <= 256:
            break
    tags, field = ["body"], ""
    if m:
        tags.append("glow" if kinds == {glow} else "mover")
        pivot = (np.asarray(m["pivot"]) + shift) * turn
        field = '\tmotion = {piece = "%s", kind = "%s", axis = {%.4f, %.4f, %.4f}, pivot = {%.4f, %.4f, %.4f}, speed = %.6f%s%s},\n' % (
            tags[1], "swing" if m["kind"] == "slide" else m["kind"], *(unit(m["axis"]) * turn), *pivot, 2 * PI / m["seconds"],
            "" if m["kind"] == "spin" else ", amplitude = %.6f" % m["amplitude"], ", slide = true" if m["kind"] in ("slide", "screen") else "")
    field += "\tsize = {%g, %g, %g},\n" % tuple(size)
    mesh = dict(positions=P, normals=N / np.linalg.norm(N, axis=1, keepdims=True), tris=T, colors=["#%02X%02X%02X" % tuple(c) for c in colors], color=index.ravel(),
                tags=tags, tag=moving.astype(int), uvs=np.zeros((n, 2)), bones=[("Root", None, (0, 0, 0))], skin_ids=np.zeros((n, 4), int), skin_w=np.tile([1., 0, 0, 0], (n, 1)))
    assert not list(OUT.glob(g.id + "_*.luau")), g.id + " is how another id begins (write_luau would delete that one)"
    meshkit.write_luau(str(OUT), g.id, mesh, "decor_more/build.py", fields=field)
    print(f"{g.id:20} {len(T):5} tris  {n:5} vertices  {len(colors):3} colours   {size[0]:.2f} x {size[1]:.2f} x {size[2]:.2f}   (target {item['target']})")


def key(name):
    return re.sub("[^a-z0-9]+", "_", name.lower()).strip("_")
