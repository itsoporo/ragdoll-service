"""The wad of gum stuck in a customer's hair, and the strand it is pulled into: src/shared/meshes/GumWad.luau, GumStrand.luau.

    blender -b --factory-startup -P tools/blender/gum.py            writes both
    python design/art/surprises/gum/sheet.py                        the design sheet, from the same FORM (no Blender)

Wad: y = 0 is the top of the hair, +Y away from the head, +Z up the head. Its feet lie at FEET. Shaped at one size, saved SIZE times as big, in studs.
Strand: a unit mesh, foot at y = 0, wad at y = 1, 1 wide at the foot. The game sizes the part: (w, length, w).
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk

SIZE = .58                                      # the user: "gum should be smaller"
LOOK = dict(gum="#FF86B8", light="#FFC2DC", shade="#DE5593", deep="#A8336B", taut="#FFD3E6", hair="#FFFFFF")

# blobs: ("e", centre, radii) an ellipsoid, ("c", points, radii) a bent tube
BODY = [("e", (0, .10, 0), (.235, .125, .185)), ("e", (-.17, .115, -.075), (.13, .11, .115)), ("e", (.175, .095, .10), (.13, .095, .11)),
        ("e", (.155, .10, -.10), (.105, .09, .09)), ("e", (-.10, .10, .13), (.12, .09, .09))]
FOLD = [("e", (-.09, .165, .02), (.165, .115, .16))]                                       # chewed over once: one side lies on the other
NUB = [("c", [(.06, .15, -.02), (.15, .215, -.03), (.215, .27, -.075), (.27, .275, -.13)], [.11, .06, .03, .014])]  # a torn string: what the fingers take hold of
FEET = [(-.37, .012, -.19), (.39, .012, .19), (-.06, .012, .37)]
TOES = [("c", [(-.20, .07, -.10), (-.29, .035, -.15), FEET[0]], [.07, .045, .03]),
        ("c", [(.21, .06, .11), (.31, .032, .15), FEET[1]], [.07, .045, .03]),
        ("c", [(-.04, .07, .17), (-.05, .035, .28), FEET[2]], [.07, .045, .03])]
TOOTH = .042
TEETH = [(x, .175 + .115 * math.sqrt(1 - ((x + .09) / .165) ** 2 - ((z - .02) / .16) ** 2), z)          # a bite, on the fold
         for x, z in ((-.195, .035), (-.165, -.035), (-.105, -.075), (-.035, -.065), (.015, -.010))]
HAIRS = [[(-.44, .0, .05), (-.27, .20, .06), (-.09, .30, .07), (.07, .22, .13), (.24, .0, .30)],     # laid across it: in the hair colour of the customer
         [(-.10, .0, -.36), (.0, .15, -.19), (.08, .24, -.07), (.13, .24, .06), (.24, .15, .15), (.34, .0, .27)]]
STRAND = [(0, .36), (.025, .50), (.075, .40), (.16, .27), (.30, .19), (.5, .165), (.70, .19), (.84, .27), (.925, .40), (.975, .50), (1, .36)]  # (y, radius)


def bend(pts, rad):
    q = np.c_[np.asarray(pts, float), rad]
    for _ in range(2):
        q = np.r_[q[:1], np.stack([q[:-1] * .75 + q[1:] * .25, q[:-1] * .25 + q[1:] * .75], 1).reshape(-1, 4), q[-1:]]
    return q


def blob(kind, a, r):
    if kind == "e":
        return mk.ellipsoid(a, r)
    q = bend(a, r)
    parts = [mk.capsule(p[:3], n[:3], p[3], n[3]) for p, n in zip(q, q[1:])]
    return lambda p: np.minimum.reduce([f(p) for f in parts])


def join(k, blobs):
    fs = [blob(*b) for b in blobs]
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            d = mk.smin(d, g(p), k)
        return d
    return f


def skin(toes=True):
    """The wad as a distance field. toes = False: in the hand, its feet drawn out into strands."""
    body, fold, nub = join(.028, BODY + (TOES if toes else [])), join(.022, FOLD), join(.03, NUB)
    dents = [mk.sphere(t, TOOTH) for t in TEETH]
    def f(p):
        d = mk.smin(mk.smin(body(p), fold(p), .006), nub(p), .035)   # a tight seam under the lip
        for g in dents:
            d = mk.smax(d, -g(p), .008)
        return d
    return f


# ----------------------------------------------------------------------------------------------------------- mesh
hexc = lambda h: np.array(mk.hex_rgb(h)) / 255


def paint(f, P, N):
    """Baked shading: light on top, deep in the bites and seams, where the field closes in around a point."""
    c = {k: hexc(v) for k, v in LOOK.items()}
    open_ = np.clip(np.mean([f(P + N * h) / h for h in (.03, .06, .10)], 0), 0, 1)
    up = np.clip(N[:, 1] * .5 + .5, 0, 1)
    k = (open_ ** 1.6 * (.45 + .55 * up))[:, None]
    out = np.where(k < .45, c["deep"] + (c["shade"] - c["deep"]) * (k / .45), c["shade"] + (c["gum"] - c["shade"]) * np.clip((k - .45) / .3, 0, 1))
    glow = np.clip((N @ mk.v(-.35, .85, -.4) - .80) / .2, 0, 1)[:, None] * open_[:, None] ** 2
    return out + (c["light"] - out) * glow * .8


def wad(count=520):
    f = skin()
    P, q = mk.surface_nets(f, (-.46, -.10, -.36), (.48, .50, .46), .0105)
    P = mk.project(f, P, 2)
    T = mk.quads_to_tris(q, P, f)
    near = np.min([np.linalg.norm(P - np.array(t), axis=1) for t in TEETH], 0)
    fine = ((near < .072) | (P[:, 0] > .12) & (P[:, 1] > .2)).astype(int)            # the bite and the nub keep more
    P, T, reg = mk.bl_decimate_regions(P, T, fine, [((0, 1), .16), ((0,), ("count", count * .27)), ((1,), ("count", count * .23))], "gum")
    P = mk.project(f, P, 3)
    T = mk.fix_winding(P, T, f)
    edges = np.sort(np.r_[T[:, :2], T[:, 1:], T[:, ::2]], 1)
    assert np.unique(edges, axis=0, return_counts=True)[1].min() == 2, "hole in the gum"
    N = mk.normals_of(f, P)
    own = mk.smooth_normals(P, T)
    N = np.where(((N * own).sum(1) < .85)[:, None], own, N)
    C = paint(f, P, N)
    keep = ~(P[T][:, :, 1].max(1) < .0)                             # its underside lies in the hair
    P, T, N, C = mk.compact(P, T[keep], N, C)
    return P, N, C, T


def tube(pts, rad, side):
    """Open tube, points at both ends: radius rad(t)."""
    P = np.asarray(pts, float)
    tan = np.gradient(P, axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True)
    u = np.cross(tan, (0, 1, .01))
    u /= np.linalg.norm(u, axis=1, keepdims=True)
    w = np.cross(tan, u)
    n, V, N, T = len(P), [], [], []
    for i in range(n):
        for j in range(side):
            a = 2 * math.pi * j / side
            e = math.cos(a) * u[i] + math.sin(a) * w[i]
            V.append(P[i] + e * rad(i / (n - 1)))
            N.append(e)
            if i:
                k = (j + 1) % side
                o = (i - 1) * side
                T += [(o + j, o + k, o + side + k), (o + j, o + side + k, o + side + j)]
    V, N, T = np.array(V), np.array(N), np.array(T)
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    bad = (g * N[T].sum(1)).sum(1) < 0
    T[bad] = T[bad][:, [0, 2, 1]]
    return V, N, T


def hairs():
    f, out = skin(), []
    for h in HAIRS:
        q = bend(h, [0] * len(h))[:, :3]
        q = q[np.linspace(0, len(q) - 1, 10).round().astype(int)]
        d = f(q)
        n = mk.normals_of(f, q)
        q = np.where((d < .022)[:, None], mk.project(f, q, 3) + n * .022, q)     # laid on the gum, never through it
        V, N, T = tube(q, lambda t: .016 * (.35 + .65 * math.sin(math.pi * t)), 3)
        out.append((V, N, np.tile(hexc(LOOK["hair"]), (len(V), 1)), T))
    return out


def strand(side=8):
    """White: the game tints it from gum to taut (part.Color), darker where it leaves the hair."""
    y, r = np.array(STRAND).T
    V, N, C, T = [], [], [], []
    slope = np.gradient(r, y)
    for i in range(len(y)):
        for j in range(side):
            a = 2 * math.pi * (j + .5 * (i % 2)) / side
            lump = 1 + .10 * math.sin(2 * a + 9 * y[i])              # pulled, not turned on a lathe
            V.append((math.cos(a) * r[i] * lump, y[i], math.sin(a) * r[i] * lump))
            N.append((math.cos(a), -slope[i] * .25, math.sin(a)))    # (.25: it is about four times as long as wide in play)
            C.append([.80 + .20 * min(1, y[i] / .2)] * 3)
            if i:
                k, o, b = (j + 1) % side, (i - 1) * side, i * side
                T += [(o + j, o + k, b + j), (o + k, b + k, b + j)] if i % 2 else [(o + j, b + k, b + j), (o + j, o + k, b + k)]
    for o, e in ((0, -1), ((len(y) - 1) * side, 1)):                 # closed, or it looks like a pipe
        T += [(o + j, o + (j + 1) % side, len(V)) for j in range(side)]
        V.append((0, .5 + .5 * e + .004 * e, 0))
        N.append((0, e, 0))
        C.append(C[o])
    V, N, C, T = np.array(V), np.array(N), np.array(C), np.array(T)
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    bad = (g * N[T].sum(1)).sum(1) < 0
    T[bad] = T[bad][:, [0, 2, 1]]
    return V, N / np.linalg.norm(N, axis=1, keepdims=True), C, T


def save(name, pieces, note="gum.py"):
    """pieces = [(tag, V, N, C, T)]"""
    n = np.cumsum([0] + [len(p[1]) for p in pieces])
    P, N, C = (np.concatenate([p[i] for p in pieces]) for i in (1, 2, 3))
    T = np.concatenate([p[4] + o for p, o in zip(pieces, n)])
    tags = list(dict.fromkeys(p[0] for p in pieces))
    q = np.round(C * 255 / 4).clip(0, 63).astype(int) * 4            # few enough colours for a byte
    q[(C >= .999).all(1)] = 255
    colors, idx = np.unique(q, axis=0, return_inverse=True)
    assert len(colors) <= 256, len(colors)
    w = np.zeros((len(P), 4))
    w[:, 0] = 1
    mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), name, dict(
        positions=P, normals=N, uvs=np.zeros((len(P), 2)), color=idx.ravel(), tag=np.concatenate([np.full(len(p[1]), tags.index(p[0])) for p in pieces]),
        skin_ids=np.zeros((len(P), 4)), skin_w=w, tris=T, bones=[("Root", None, (0, 0, 0))], tags=tags, colors=["#%02x%02x%02x" % tuple(c) for c in colors]), note)
    print("MESH", name, len(T), "triangles,", len(P), "vertices,", len(colors), "colours, size", (P.max(0) - P.min(0)).round(3))


if __name__ == "__main__":
    P, N, C, T = wad()
    save("GumWad", [(tag, V * SIZE, *rest) for tag, V, *rest in [("gum", P, N, C, T)] + [("hair", *h) for h in hairs()]])
    save("GumStrand", [("gum", *strand())])
