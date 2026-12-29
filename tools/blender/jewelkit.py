"""Low-poly goldsmith's kit for build_jewelry.py: hoops, links, bezels and cut stones, and the baked look of polished metal.

A piece is modelled in ring units: its wrist or finger has radius 1 and axis Y (fingers at +Y), the back of the hand is at +Z.
Everything made goes on the list G as dicts: P N points and normals, tone = lighter or darker than the light says (per vertex), T, c = colour
(#rrggbb, or a metal: g s r o), mat metal/soft, bone. finish() bakes, drops what nobody sees, welds, and returns a MeshData dict.
"""
import os, sys
from math import atan2, cos, hypot, pi, sin, tau
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import hand_rig as hr
import meshkit as mk

A = np.array
TAGS = ["metal", "soft"]
# recess, base, edge: ACCESSORIES.md, with the recesses as dark as the sheets show them
RAMP = {"g": ("6E4A14", "E6B853", "FFF4C0"), "s": ("3E444F", "C6CDD7", "F8FAFF"), "r": ("743C32", "E7A48C", "FFE2D1"), "o": ("25252B", "62616A", "B9BBC6")}
METAL = {"#EABB63": "g", "#C6CDD7": "s", "#E7A48C": "r", "#62616A": "o"}
G = []


class Shape:
    f = 1.                                                            # a wrist is this much flatter than it is wide


def rgb(h):
    return A([int(h.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]) / 255


def unit(v):
    return v / np.maximum(1e-9, np.linalg.norm(v, axis=-1, keepdims=True))


def rz(a):
    return A([[cos(a), sin(a), 0], [-sin(a), cos(a), 0], [0, 0, 1]])


def turn(a):
    """From the top of the wrist (or finger) round to angle a."""
    return A([[cos(a), 0, -sin(a)], [0, 1, 0], [sin(a), 0, cos(a)]])


def angles(n):
    return np.arange(n) * tau / n


def xy(a):
    return np.stack([np.cos(a), np.sin(a)], -1)


# ------------------------------------------------------------------------------------------------- surfaces
def soup(P, T, c, core, smooth=True, tone=0., mat=None, stone=False):
    """Consistently wound triangles, turned to face away from core (one point, or one per face)."""
    P, T = np.asarray(P, float), np.asarray(T, int).reshape(-1, 3)
    n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    ok = np.linalg.norm(n, axis=1) > 1e-9
    core = np.broadcast_to(np.asarray(core, float), (len(T), 3))[ok]
    tone = np.broadcast_to(np.asarray(tone, float), len(T))[ok]
    T, n = T[ok], n[ok]
    if ((P[T].mean(1) - core) * n).sum() < 0:
        T, n = T[:, [0, 2, 1]], -n
    if smooth:
        _, key = np.unique(np.round(P * 1e5).astype(np.int64), axis=0, return_inverse=True)
        key = key.ravel()
        s, t, k = np.zeros((key.max() + 1, 3)), np.zeros(key.max() + 1), np.zeros(key.max() + 1)
        for j in range(3):
            np.add.at(s, key[T[:, j]], n)
            np.add.at(t, key[T[:, j]], tone)
            np.add.at(k, key[T[:, j]], 1)
        N, tone = unit(s)[key], (t / np.maximum(k, 1))[key]
    else:
        P, N, tone = P[T].reshape(-1, 3), np.repeat(unit(n), 3, 0), np.repeat(tone, 3)
        T = np.arange(len(P)).reshape(-1, 3)
    c = METAL.get(c, c)
    G.append(dict(P=P, N=N, tone=tone, T=T, c=c, mat=mat or ("metal" if c in RAMP else "soft"), stone=stone, bone=None))


def grid(m, k, closed):
    """Two triangles for each cell of an m x k grid of points."""
    i, j = [x.ravel() for x in np.meshgrid(np.arange(m - 1), np.arange(k if closed else k - 1), indexing="ij")]
    a, b, d, e = i * k + j, i * k + (j + 1) % k, (i + 1) * k + j, (i + 1) * k + (j + 1) % k
    return i, j, np.stack([a, b, d, b, e, d], 1).reshape(-1, 3)


def skin(v, c, closed=True, along=0, **kw):
    """Points v[row][column]. along=0: a row is a cross-section of a tube; 1: a column is one of a hoop; None: a lump."""
    v = np.asarray(v, float)
    i, j, T = grid(v.shape[0], v.shape[1], closed)
    core = v.mean((0, 1)) if along is None else np.repeat(v.mean(1)[i] if along == 0 else v.mean(0)[j], 2, 0)
    soup(v.reshape(-1, 3), T, c, core, **kw)


def tube(p, r, c, closed=True, n=4, a0=0., **kw):
    p = np.asarray(p, float)
    t = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    if not closed:
        t[0], t[-1] = unit(p[1] - p[0]), unit(p[-1] - p[-2])
    u = unit(np.cross(t, np.eye(3)[np.argmin(np.max(abs(t), axis=0))]))
    v = unit(np.cross(u, t))
    q = angles(n) + a0
    ring = p[:, None] + (np.cos(q)[None, :, None] * u[:, None] + np.sin(q)[None, :, None] * v[:, None]) * np.broadcast_to(np.asarray(r, float), len(p))[:, None, None]
    skin(np.concatenate([ring, ring[:1]]) if closed else ring, c, **kw)


def halo(x, y, z, w, h, th, c, a=0, n=12, m=4):
    tube(np.c_[xy(angles(n)) * [w, h], np.zeros(n)] @ rz(a) + [x, y, z], th, c, n=m)


def ball(x, y, z, r, c, h=None, d=None, a=0, n=7, m=5, **kw):
    h, d = h or r, d or r
    v = A([np.c_[xy(angles(n) + i * .3) * [r * cos(i), h * cos(i)], np.full(n, d * sin(i))] for i in np.linspace(-pi / 2, pi / 2, m)])
    skin(v @ rz(a) + [x, y, z], c, along=None, **kw)


def cone(r0, r1, z0, z1, c, n=8, a=0, tip=True, smooth=True, **kw):
    rows = [(r0, z0), (r1, z1)] + ([(0, z1 + r1 * .15)] if tip else [])
    skin([np.c_[xy(angles(n) + a) * r, np.full(n, z)] for r, z in rows], c, along=None, smooth=smooth, **kw)


def poly(path, x, y, z, d, c, a=0, bev=.12, **kw):
    """A plate standing on z: walls, a bright bevel and a flat top; no bottom."""
    p = np.asarray(path, float)
    n = len(p)
    rows = [(1, 0), (1, 1 - bev), (1 - bev * .55, 1)] if bev else [(1, 0), (1, 1)]
    P = np.concatenate([np.c_[p * k, np.full(n, d * j)] for k, j in rows])
    _, _, T = grid(len(rows), n, True)
    tone = [-.1] * (2 * n) + ([.55] * (2 * n) if bev else [])
    top = (len(rows) - 1) * n
    e = np.roll(p, -1, 0) - p
    f = np.roll(e, -1, 0)
    bend = e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]
    if bend.min() < -1e-9 and bend.max() > 1e-9:                       # not convex: fan from the middle
        P = np.r_[P, [[0, 0, d]]]
        lid = [(len(P) - 1, top + j, top + (j + 1) % n) for j in range(n)]
    else:
        lid = [(top, top + j, top + j + 1) for j in range(1, n - 1)]
    soup(P @ rz(a) + [x, y, z], np.r_[T, lid], c, A([0, 0, d * .5]) @ rz(a) + [x, y, z], smooth=False, tone=tone + [0] * len(lid), **kw)


def disk(x, y, z, r, d, c, n=16, a=0, h=None, **kw):
    poly(xy(angles(n)) * [r, h or r], x, y, z, d, c, a, **kw)


def box(x, y, z, w, h, d, c, a=0, bev=.18, **kw):
    poly(A([[1, 1], [-1, 1], [-1, -1], [1, -1]]) * [w / 2, h / 2], x, y, z, d, c, a, bev, **kw)


def rod(x, y, X, Y, z, w, d, c, **kw):
    box((x + X) / 2, (y + Y) / 2, z, hypot(x - X, y - Y) + w, w, d, c, atan2(Y - y, X - x), **kw)


def flat(p, c, core, **kw):
    """One convex printed shape (stitch, marker, inlay)."""
    soup(p, [(0, j, j + 1) for j in range(1, len(p) - 1)], c, core, smooth=False, **kw)
    G[-1]["printed"] = True                                            # lies in the light: no occlusion from its rim


def patch(a, b, y0, y1, c, r=1., **kw):
    flat([[r * sin(t), y, r * Shape.f * cos(t)] for t, y in ((a, y0), (b, y0), (b, y1), (a, y1))], c, [0, (y0 + y1) / 2, 0], **kw)


def band(y, w, c, r=1, th=.10, n=24, inner=False, bev=None, tone=None, **kw):
    """A hoop of width w, outside radius r. inner: also the side on the skin (wrist pieces are seen from the end)."""
    b = bev if bev is not None else min(w * .3, th * .45)
    rows = [(-w / 2, r - th), (-w / 2, r - b), (-w / 2 + b, r), (w / 2 - b, r), (w / 2, r - b), (w / 2, r - th)]
    tones = [-.3, .45, 0, .45, -.3]
    if inner:
        rows, tones = rows + [rows[0]], tones + [-.35]
    t = angles(n)
    v = A([np.c_[k * np.sin(t), np.full(n, y + u), k * Shape.f * np.cos(t)] for u, k in rows])
    i, j, T = grid(len(rows), n, True)
    mid = np.c_[np.sin(t) * (r - th / 2), np.full(n, y), np.cos(t) * (r - th / 2) * Shape.f]
    soup(v.reshape(-1, 3), T, c, np.repeat(mid[j], 2, 0), tone=np.repeat(A(tones)[i], 2) if tone is None else tone, **kw)


def move(k, R, offset, scale=1.):
    for g in G[k:]:
        g["P"], g["N"] = g["P"] @ R * scale + offset, unit(g["N"] @ R / scale)


def place(k, a, r=1., y=0.):
    move(k, turn(a), [r * sin(a), y, r * Shape.f * cos(a)])


def tile(a, y, w, h, c, r=.99, d=.07, n=0, spin=0, **kw):
    k = len(G)
    if n:
        disk(0, 0, 0, w / 2, d, c, n, spin, h / 2, **kw)
    else:
        box(0, 0, 0, w, h, d, c, spin, **kw)
    place(k, a, r, y)


# ------------------------------------------------------------------------------------------------- stones
def facets(v, top, c, x, y, z, a, tones, **kw):
    """Rows of a cut stone with a table: hard facets, tones per face."""
    n = v.shape[1]
    _, _, T = grid(len(v), n, True)
    k = (len(v) - 1) * n
    lid = [(k, k + j, k + j + 1) for j in range(1, n - 1)]
    soup(v.reshape(-1, 3) @ rz(a) + [x, y, z], np.r_[T, lid], c, A([0, 0, top]) @ rz(a) + [x, y, z], smooth=False, tone=list(tones) + [.55 if rgb(c).min() > .6 else .12] * len(lid), stone=True)


def gem(x, y, z, w, h, c, n=8, a=0, deep=False):
    """Crown facets by turns light and dark, one of them white, and a table. deep: with the girdle, for a stone that stands free."""
    lo = min(w, h)
    rows = ([(.55, -.30, 0)] if deep else []) + [(1, .02, 0), (.57, .5, pi / n)]
    v = A([np.c_[xy(angles(n) + s) * [w * k, h * k], np.full(n, l * lo)] for k, l, s in rows])
    crown = [t for j in range(n) for t in ((.42, -.12) if j % 2 else (-.30, .2))]
    crown[n // 3 * 2] = 1.
    facets(v, .1 * lo, c, x, y, z, a, ([-.55] * (2 * n) if deep else []) + crown)


def setting(x, y, z, w, h, c, m, n=8, a=0):
    """A stone in a bezel: a cup with a bright rim round it."""
    v = A([np.c_[xy(angles(n)) * [w * k, h * k], np.full(n, l * w)] for k, l in ((1.0, 0), (1.14, .32), (1.05, .43), (.9, .33))])
    skin(v @ rz(a) + [x, y, z], m, along=1, smooth=n > 6)
    gem(x, y, z + w * .32, w * .95, h * .95, c, n, a)


def stepcut(x, y, z, w, h, m, stone):
    base = A([[-.72, -1], [.72, -1], [1, -.7], [1, .7], [.72, 1], [-.72, 1], [-1, .7], [-1, -.7]]) * [w, h]
    poly(base * 1.15, x, y, z, .19, m, bev=.2)
    v = A([np.c_[base * k, np.full(8, d)] for k, d in ((1, 0), (.86, .075), (.66, .12))])
    tones = [t for r in range(2) for j in range(8) for t in [[-.38, .3][(j + r) % 2] + .1 * r] * 2]
    tones[4] = tones[5] = .75
    facets(v, .05, stone, x, y, z + .175, 0, tones)
    for a in (-1, 1):
        for b in (-1, 1):
            ball(x + w * .93 * a, y + h * .88 * b, z + .19, .05, m, d=.06, n=5, m=4)


# ------------------------------------------------------------------------------------------------- the look
VIEW = unit(A([0, .78, .62]))                                         # the stylist sees a hand from above and behind
UP = np.cross(VIEW, [1, 0, 0])
LAMP = unit(A([-.35, .85, .35]))
SPH = A([[(1 - (1 - 2 * (k + .5) / 40) ** 2) ** .5 * cos(k * 2.39996), (1 - (1 - 2 * (k + .5) / 40) ** 2) ** .5 * sin(k * 2.39996), 1 - 2 * (k + .5) / 40] for k in range(40)])


def shine(N):
    """What a polished piece mirrors in a studio, -1 dark .. 1 bright. Baked: the game keeps EnvironmentSpecularScale low."""
    nx, ny, nz = N[:, 0], N @ UP, abs(N @ VIEW)
    x, y, z = 2 * nx * nz, 2 * ny * nz, 2 * nz * nz - 1
    line, side = y + .29 * x - .16 * z, x + .23 * z - .1 * y
    peak = lambda t, at, w: np.exp(-((t - at) / w) ** 2)
    hot = peak(line, .5, .2) + .8 * peak(side, -.5, .2) + .7 * peak(line, -.46, .15) + .5 * peak(side, .85, .12)
    dark = peak(line, .02, .2) + .9 * peak(side, .45, .2) + .8 * peak(line, -.8, .14) + .6 * peak(side, -.9, .1)
    return np.clip(.15 + .15 * line + .95 * hot - .9 * dark, -1, 1)


def paint(g, shade):
    N, tone, c = g["N"], g["tone"][:, None], g["c"]
    if c in RAMP:
        lo, mid, hi = [rgb(h) for h in RAMP[c]]
        t = np.clip(shine(N) * (.6 if c == "o" else .85) + g["tone"] * .8 - (1 - shade), -1, 1)[:, None]
        return np.where(t > 0, mid + (hi - mid) * t, mid + (lo - mid) * -t) * (.7 + .3 * shade)[:, None]
    C = np.broadcast_to(rgb(c), (len(N), 3))
    up = np.clip(N @ VIEW, -1, 1)[:, None]
    spot = np.clip(N @ LAMP, 0, 1)[:, None]
    if g["stone"]:
        C = np.where(tone > 0, C + (1 - C) * tone * (.9 if C.min() > .6 else .55), C * (1 + tone * (1.15 if C.min() > .6 else .95)))
    elif c == "#F6EBE2":                                               # pearl: a soft lamp, a cool rim
        rim = 1 - np.clip(up, 0, 1)
        C = C * (1 - .2 * rim)
        C = C + (A([.80, .82, .90]) - C) * rim ** 2 * .55 + (1 - C) * spot ** 10 * .9
    elif c == "#39B8B2":                                               # polished turquoise
        C = C * (.78 + .24 * np.clip(up, 0, 1)) + (1 - C) * spot ** 14 * .6
    else:
        C = C * (1 + .12 * up) + tone * .1
    return np.clip(C, 0, 1) * (.45 + .55 * shade)[:, None]


def finish(flesh, weigh, on_skin, sweep=None):
    """Bakes, hides, welds. flesh = BVH of the glove, weigh(point) = its bone weights there; on_skin: what is inside the glove is never seen."""
    P = np.concatenate([g["P"] for g in G])
    base = np.cumsum([0] + [len(g["P"]) for g in G])
    tri = np.concatenate([g["T"] + b for g, b in zip(G, base)])
    owner = np.concatenate([np.full(len(g["T"]), k) for k, g in enumerate(G)])
    bvh = BVHTree.FromPolygons([Vector(p) for p in P], [tuple(int(x) for x in t) for t in tri])
    fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
    keep = np.linalg.norm(fn, axis=1) > 1e-10
    fn = unit(fn)
    cloth = [k for k, g in enumerate(G) if g["bone"] == "own"]

    def seen(q, n):
        for m in ((1 / 3, 1 / 3, 1 / 3), (.94, .03, .03), (.03, .94, .03), (.03, .03, .94), (.02, .49, .49), (.49, .02, .49), (.49, .49, .02)):
            o = Vector(A(m) @ q + n * 3e-4)
            for e in SPH[SPH @ n > .12]:
                if bvh.ray_cast(o, Vector(e), .6)[0] is None and not (on_skin and flesh.ray_cast(o, Vector(e), .02)[0]):
                    return True
        return False
    for f in np.where(keep & ~np.isin(owner, cloth))[0]:
        keep[f] = seen(P[tri[f]], fn[f])
    names, out, reach = hr.NAMES + ["Sweep"], [], .03 if on_skin else .05
    for k, g in enumerate(G):
        t = tri[keep & (owner == k)] - base[k]
        if not len(t):
            continue
        shade = np.ones(len(g["P"]))
        for v in np.unique(t) if g["bone"] != "own" and not g.get("printed") else []:
            o, n, lost, all_ = Vector(g["P"][v] + g["N"][v] * 6e-4), g["N"][v], 0., 0.
            for e in SPH[SPH @ n > .05]:
                all_ += e @ n
                hit = bvh.ray_cast(o, Vector(e), reach)[3]
                if hit is not None:
                    lost += (e @ n) * (1 - hit / reach) ** .6
            shade[v] = 1 - .85 * lost / all_
        W = np.zeros((len(g["P"]), len(names)))
        if g["bone"] == "own":
            W[:, :-1] = g["W"]
        elif g["bone"] == "surface":
            W[:, :-1] = [weigh(p) for p in g["P"]]
        else:
            W[:, names.index(g["bone"])] = 1
        uv = np.full((len(W), 2), .001)
        if g.get("cloth"):                                             # u counts the ribs, which run aslant to the fingers (client/Jewelry draws them)
            uv = np.c_[.06 + .9 * np.clip((g["P"][:, 0] + g["P"][:, 2] * .5 + .85) / 1.35, 0, 1), np.full(len(W), .5)]
        out.append((g["P"], g["N"], paint(g, shade), W, uv, np.full(len(W), TAGS.index(g["mat"])), t))
    base = np.cumsum([0] + [len(o[0]) for o in out])
    P, N, C, W, UV, M = [np.concatenate([o[x] for o in out]) for x in range(6)]
    T = np.concatenate([o[6] + b for o, b in zip(out, base)])
    for q in (4, 6, 8, 12, 16):                                        # MeshData holds at most 256 colours
        pal, col = np.unique(np.round(C * 255 / q).astype(int), axis=0, return_inverse=True)
        if len(pal) <= 256:
            break
    col = col.ravel()
    used = np.unique(T)
    key = np.round(np.c_[P * 20000, N * 60, col, M, UV * 4000]).astype(np.int64)[used]
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    remap = np.zeros(len(P), int)
    remap[used] = inv.ravel()
    src, T = used[first], remap[T]
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    T = T[np.argsort(M[src][T[:, 0]], kind="stable")]
    W, need = W[src], set()
    for b in np.where(W.max(0) > .02)[0]:                              # only the bones it hangs on, and their parents
        name = "Forearm" if names[b] == "Sweep" else names[b]
        while name:
            need.add(name)
            name = hr.PARENT[name]
    bones = [(b["name"], b["parent"], b["head"]) for b in hr.BONES if b["name"] in need]
    if sweep:
        bones.append(("Sweep", "Forearm", sweep))
    ids, w = mk.top4(np.pad(W[:, [names.index(b[0]) for b in bones]], ((0, 0), (0, 4))), bones)      # top4 wants four columns
    return dict(positions=P[src], normals=N[src], uvs=UV[src], color=col[src], tag=M[src], skin_ids=ids, skin_w=w, tris=T, bones=bones, tags=TAGS,
                colors=["#%02X%02X%02X" % tuple(np.clip(c * q, 0, 255)) for c in pal])
