"""Seated adult customer: shirt, neck, bare arms with five-digit hands, trousers, belt, shoes; and the capes (a mesh of their own).

    blender --background --factory-startup --python tools/blender/build_body.py

Writes src/shared/meshes/BodyData.luau and CapeData.luau. Same pipeline as build_hand.py: one SDF per shell, decimated and relaxed
back onto it. Each shell ends inside the next one (arm in sleeve, ankle in shoe), so joints never open. Joints come from rig.json
`assets.body`. The head mesh sits on the Chest joint.
Vertex colours hold only baked shade (greys). Body: the colour of each part is a column of a small palette texture that
src/client/Body.luau paints per customer, u = (tag index + 0.5) / 8. Capes: u runs round the neck (0.5 = front), v from the neck to
the hem, so src/shared/Capes.luau paints cloth patterns; v > 0.9 is a strip of 8 plain colours for clip, clasp and trim.
Renders: tools/blender/render_body.py.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
from meshkit import ellipsoid, capsule, smin, smax, smoothstep, torus

A = mk.RIG["assets"]["body"]
BONES = A["bones"]
NAMES = [b["name"] for b in BONES]
BI = {n: i for i, n in enumerate(NAMES)}
HEAD = {b["name"]: np.array(b["head"], float) for b in BONES}
TAIL = {b["name"]: np.array(b["tail"], float) for b in BONES}
TAGS = ["skin", "shirt", "trim", "pants", "shoe", "sole"]        # palette column = index
CAPE_BONES = ["Pelvis", "Chest", "UpperArmR", "UpperArmL", "DrapeR", "DrapeL"]
SHADES = [0.58, 0.66, 0.73, 0.8, 0.86, 0.92, 0.96, 1.0]
SH, EL, WR = (HEAD[n + "R"] for n in ("UpperArm", "LowerArm", "Hand"))
UP = (EL - SH) / np.linalg.norm(EL - SH)
HIP, KNEE, ANKLE = HEAD["ThighR"], HEAD["ShinR"], HEAD["FootR"]
FINGERS = ("Index", "Middle", "Ring", "Little")
flip = np.array([-1.0, 1, 1])


def both(f):
    """Mirror a right-side SDF onto both sides."""
    return lambda p: f(np.abs(p) * [1, 0, 0] + p * [0, 1, 1])


def plane_cut(d, dist, k):
    return smax(d, dist, k)


# The trunk is a stack of rounded cross sections: height, half width, half depth, z of the middle.
LOFT = np.array([(-1.3, 0.80, 0.46, 0.24), (-1.0, 0.90, 0.56, 0.22), (-0.6, 0.80, 0.50, 0.15), (-0.25, 0.725, 0.455, 0.11), (0.2, 0.80, 0.50, 0.08),
                 (0.55, 0.93, 0.545, 0.07), (0.85, 1.02, 0.52, 0.09), (1.08, 0.94, 0.485, 0.09), (1.24, 0.69, 0.50, 0.075), (1.4, 0.50, 0.47, 0.065)])


def trunk(p, grow=0.0):
    y = np.clip(p[:, 1], LOFT[0, 0], LOFT[-1, 0])
    # smooth interpolation between the sections
    i = np.clip(np.searchsorted(LOFT[:, 0], y) - 1, 0, len(LOFT) - 2)
    t = (y - LOFT[i, 0]) / (LOFT[i + 1, 0] - LOFT[i, 0])
    slope = np.gradient(LOFT[:, 1:], LOFT[:, 0], axis=0)
    h = (LOFT[i + 1, 0] - LOFT[i, 0])[:, None]; t = t[:, None]
    a, b, c = ((2 * t ** 3 - 3 * t ** 2 + 1) * LOFT[i, 1:] + (t ** 3 - 2 * t ** 2 + t) * h * slope[i]
               + (-2 * t ** 3 + 3 * t ** 2) * LOFT[i + 1, 1:] + (t ** 3 - t ** 2) * h * slope[i + 1]).T
    q = (np.abs(p[:, 0] / a) ** 2.3 + np.abs((p[:, 2] - c) / b) ** 2.3) ** (1 / 2.3)
    return (q - 1) * np.minimum(a, b) * 0.9 - grow


shoulder = both(ellipsoid(SH - (0.06, 0.07, 0), (0.33, 0.27, 0.32)))   # a ball on the joint keeps its shape when the arm turns
chest = both(ellipsoid((0.8, 0.76, 0.08), (0.44, 0.38, 0.45)))        # fills the armpit, or the sleeve reads as a puff
sleeve = both(capsule(SH + UP * 0.08, SH + UP * 0.75, 0.275, 0.295))
SLEEVE_END = 0.68
NECKLINE = lambda p: p[:, 1] - 1.27 - 0.25 * (p[:, 2] - 0.07)       # lower in front


def shirt(p):
    q = np.abs(p) * [1, 0, 0] + p * [0, 1, 1]
    s = plane_cut(sleeve(p), (q - SH) @ UP - SLEEVE_END, 0.05)
    tuck = -0.1 * smoothstep(WAIST, WAIST - 0.25, p[:, 1])         # slimmer under the belt, so no bend pushes it through the trousers
    d = smin(smin(smin(trunk(p, tuck), chest(p), 0.2), shoulder(p), 0.28), s, 0.1)
    d = plane_cut(d, NECKLINE(p), 0.05)
    return plane_cut(d, WAIST - 0.22 - p[:, 1], 0.03)              # tucked into the trousers


seat = ellipsoid((0, -1.0, 0.27), (0.9, 0.4, 0.6))
thigh = both(capsule(HIP, KNEE, 0.385, 0.30))
shin = both(lambda p: smin(capsule(KNEE, ANKLE + (0, -0.05, 0), 0.285, 0.205)(p), ellipsoid((0.735, -1.12, -1.74), (0.265, 0.5, 0.28))(p), 0.1))
kneecap = both(ellipsoid(KNEE + (0, 0.02, -0.03), (0.3, 0.3, 0.3)))
WAIST = -0.56


def trousers(p):
    """As they sit (what the capes lie on)."""
    leg = smin(smin(thigh(p), shin(p), 0.09), kneecap(p), 0.06)
    leg = plane_cut(leg, ANKLE[1] + 0.02 - p[:, 1], 0.03)
    top = plane_cut(trunk(p, 0.035), p[:, 1] - WAIST, 0.03)
    return smin(smin(top, seat(p), 0.1), leg, 0.13)


# The trousers' mesh is made in a half squat, halfway between sitting and standing, and bent back to the bind pose: so hips and
# seat are smooth in both, where cloth made on a seat tears open when they get up. The thigh turns about the hip, the shin only moves.
SQUAT = np.radians(-56)
TURN = np.array([[1, 0, 0], [0, np.cos(SQUAT), -np.sin(SQUAT)], [0, np.sin(SQUAT), np.cos(SQUAT)]])
KNEE2 = HIP + TURN @ (KNEE - HIP)
MOVED = (KNEE2 - KNEE) * [0, 1, 1]
seat2 = ellipsoid((0, -1.0, 0.22), (0.87, 0.4, 0.54))
thigh2 = both(capsule(HIP, KNEE2, 0.385, 0.30))


def squat(p):
    s = p - MOVED
    leg = smin(smin(thigh2(p), shin(s), 0.09), kneecap(s), 0.06)
    leg = plane_cut(leg, ANKLE[1] + 0.02 - s[:, 1], 0.03)
    top = plane_cut(plane_cut(trunk(p, 0.035), p[:, 1] - WAIST, 0.03), -0.95 - p[:, 1], 0.35)
    return smin(smin(top, seat2(p), 0.16), leg, 0.2)


def unbend(P, N, W):
    """Half squat -> bind pose: the inverse of the skinning that would bring it there."""
    th, sh = (W[:, [BI[b + "R"], BI[b + "L"]]].sum(1)[:, None, None] for b in ("Thigh", "Shin"))
    M = np.eye(3) * (1 - th) + TURN * th
    back = lambda v: np.linalg.solve(M, v[:, :, None])[:, :, 0]
    N = back(N)
    return back(P - th[:, 0] * (HIP - TURN @ HIP) * [0, 1, 1] - sh[:, 0] * MOVED), N / np.linalg.norm(N, axis=1, keepdims=True)


def digits(p):
    """Distance to each finger and the thumb: index, middle, ring, little, thumb."""
    out = []
    for f, r in zip(FINGERS, (0.077, 0.08, 0.077, 0.069)):
        a, b, c = HEAD[f + "1R"], HEAD[f + "2R"], TAIL[f + "2R"]
        d = (c - b) / np.linalg.norm(c - b)
        out.append(smin(capsule(a + (0, 0, 0.06), b, r * 1.02, r * 0.96)(p), capsule(b, c - d * r * 0.2, r * 0.98, r * 0.82)(p), 0.02))
    a, b, c = HEAD["Thumb1R"], HEAD["Thumb2R"], TAIL["Thumb2R"]
    out.append(smin(capsule(a, b, 0.105, 0.09)(p), capsule(b, c, 0.094, 0.076)(p), 0.03))
    return out


def palm(p):
    d = np.full(len(p), 9.0)
    for f, x in zip(FINGERS, (-0.07, -0.025, 0.025, 0.07)):        # the four bones of the back of the hand
        d = smin(d, capsule(WR + (x, 0, -0.06), HEAD[f + "1R"] + (0, -0.005, 0), 0.1, 0.088)(p), 0.09)
    ball = ellipsoid(WR + (-0.13, -0.06, -0.2), (0.115, 0.1, 0.2))  # ball of the thumb
    heel = ellipsoid(WR + (0.1, -0.05, -0.2), (0.1, 0.085, 0.19))
    return smin(smin(d, ball(p), 0.08), heel(p), 0.08)


def arm(p):
    fore = (WR - EL)
    d = smin(capsule(SH + UP * 0.4, EL, 0.21, 0.185)(p), capsule(EL, WR + (0, 0, -0.04), 0.195, 0.122)(p), 0.05)
    d = smin(d, ellipsoid(EL + fore * 0.24 + (0.0, 0.0, 0), (0.205, 0.195, 0.4))(p), 0.08)
    d = smin(d, ellipsoid(EL + (0.02, -0.07, 0.1), (0.14, 0.12, 0.14))(p), 0.12)      # elbow
    *four, thumb = digits(p)
    hand = palm(p)
    hand = np.minimum.reduce([smin(hand, f, 0.05) for f in four] + [smin(hand, thumb, 0.07)])  # fingers never melt into each other
    return smin(d, hand, 0.07)


def neck(seg=20):
    """A turned column: closes just inside the head's own neck, wraps its lower edge, ends inside the shirt."""
    prof = [(1.46, 0.37), (1.435, 0.41), (1.415, 0.452), (1.3, 0.455), (1.05, 0.44)]
    ph = 2 * np.pi * np.arange(seg) / seg
    P = np.concatenate([np.stack([r * np.cos(ph), np.full(seg, y), 0.065 + r * np.sin(ph)], 1) for y, r in prof])
    T = np.array([t for i in range(len(prof) - 1) for j in range(seg) for a, b in [(i * seg + j, i * seg + (j + 1) % seg)] for t in ((a, b, a + seg), (b, b + seg, a + seg))])
    return P, outward(P, T, P[T].mean(1) * [0, 1, 0] + [0, 0, 0.065])


def shoe(p):
    x, y, z = ANKLE
    d = smin(ellipsoid((x + 0.01, -2.41, z - 0.48), (0.255, 0.18, 0.34))(p), ellipsoid((x, -2.36, z + 0.02), (0.225, 0.25, 0.3))(p), 0.14)
    d = smin(d, ellipsoid((x, -2.29, z - 0.22), (0.2, 0.2, 0.3))(p), 0.1)              # instep
    d = smin(d, plane_cut(capsule((x, -2.3, z + 0.03), (x, -2.0, z + 0.03), 0.245, 0.255)(p), p[:, 1] - y - 0.06, 0.03), 0.06)
    return plane_cut(d, -2.51 - p[:, 1], 0.03)


def outline(z):
    """Half width of the sole at z (ankle space, -z = toe)."""
    return 0.2 + 0.075 * np.exp(-((z + 0.52) / 0.26) ** 2) + 0.045 * np.exp(-((z - 0.05) / 0.22) ** 2)


def sole(seg=22):
    ph = 2 * np.pi * np.arange(seg) / seg
    z = -0.27 + 0.62 * np.sin(ph)
    w = outline(z) * np.sign(np.cos(ph)) * np.abs(np.cos(ph)) ** 0.62
    mid = np.array([ANKLE[0] + 0.005, 0, ANKLE[2] - 0.27])
    ring = lambda k, y: np.stack([ANKLE[0] + 0.005 + w * k, np.full(seg, y), mid[2] + (z + 0.27) * k], 1)
    P = np.concatenate([ring(0.96, -2.6), ring(1.03, -2.55), ring(1.0, -2.475), [mid + (0, -2.6, 0), mid + (0, -2.475, 0)]])
    T = [t for i in range(seg) for j in (i, i + seg) for n in ((i + 1) % seg + j - i,) for t in ((j, n, j + seg), (n, n + seg, j + seg))]
    T += [t for i in range(seg) for t in ((3 * seg, (i + 1) % seg, i), (3 * seg + 1, 2 * seg + i, 2 * seg + (i + 1) % seg))]
    return P, outward(P, np.array(T), mid + (0, -2.54, 0))


def laces():
    """Three bars across the instep, laid on the shoe."""
    P, T = [], []
    for z in (-0.2, -0.3, -0.4):
        xs = np.linspace(-0.13, 0.13, 5)
        top = np.stack([ANKLE[0] + xs, np.full(5, -1.9), ANKLE[2] + z + 0 * xs], 1)
        for _ in range(40):                                        # drop onto the shoe
            top[:, 1] -= np.maximum(shoe(top), -0.1) * 0.6
        for o in ((0, 0, 0.032), (0, 0.03, 0.0), (0, 0, -0.032)):
            P += (top + o + (0, 0.0, 0)).tolist()
        b = len(P) - 15
        T += [t for r in (0, 5) for i in range(4) for a in (b + r + i,) for t in ((a, a + 1, a + 5), (a + 1, a + 6, a + 5))]
    P, T = np.array(P), np.array(T)
    n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    T[n[:, 1] < 0] = T[n[:, 1] < 0][:, [0, 2, 1]]
    return P, T


def outward(P, T, core):
    bad = (np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * (P[T].mean(1) - core)).sum(1) < 0
    T[bad] = T[bad][:, [0, 2, 1]]
    return T


def mesh_of(f, lo, hi, h, target, region=None):
    """target = vertices, or with region(V) -> 0 / 1 a pair: one count for each."""
    V, Q = mk.surface_nets(f, lo, hi, h)
    V = mk.project(f, V, 3)
    T = mk.quads_to_tris(Q, V, f)
    if region is None:
        V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [({0}, ("count", target, {0}))])
    else:
        V, T, _ = mk.bl_decimate_regions(V, T, region(V), [({k}, ("count", n, {k})) for k, n in enumerate(target)])
    V = mk.relax(mk.project(f, V, 3), T, f, 8)
    return mk.compact(V, mk.fix_winding(V, T, f))


def tube(C, tube_r, ring=5, flat=1.0):
    """A closed ring of rope along the points C (n, 3); flat < 1 squashes it against the body."""
    n = len(C); mid = C.mean(0)
    t = np.roll(C, -1, 0) - np.roll(C, 1, 0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    o = C - mid; o -= (o * t).sum(1, keepdims=True) * t; o /= np.linalg.norm(o, axis=1, keepdims=True)
    u = np.cross(t, o)
    a = 2 * np.pi * np.arange(ring) / ring
    P = (C[:, None] + tube_r * (np.cos(a)[None, :, None] * o[:, None] * flat + np.sin(a)[None, :, None] * u[:, None])).reshape(-1, 3)
    T = np.array([x for i in range(n) for j in range(ring) for k, l in [((i + 1) % n, (j + 1) % ring)]
                  for x in ((i * ring + j, k * ring + j, i * ring + l), (i * ring + l, k * ring + j, k * ring + l))])
    return P, outward(P, T, np.repeat(C, ring, 0)[T[:, 0]])


def slice_ring(f, at, seg):
    """Where rays from a centre line leave the solid: `at(angle)` = (origin, direction)."""
    P = []
    for a in 2 * np.pi * np.arange(seg) / seg:
        o, d = (np.array(x, float) for x in at(a)); t = 0.05
        for _ in range(60):
            t -= f((o + d * t)[None])[0] * 0.8
        P.append(o + d * t)
    return np.array(P)


def band(rows, inside):
    """A hem sewn onto the cloth: rings of points from under the cloth, over its edge and in to what it goes round, so nothing shows
    behind it however far the coarser shirt mesh strays from its SDF. `inside` = a point inside the band per ring point."""
    m, n = len(rows), len(rows[0])
    P = np.concatenate(rows)
    T = np.array([t for i in range(m - 1) for j in range(n) for a, b in [(i * n + j, i * n + (j + 1) % n)] for t in ((a, b, a + n), (b, b + n, a + n))])
    return P, outward(P, T, np.tile(inside, (m, 1))[T[:, 0]])


def collar():
    seg = 28; a = 2 * np.pi * np.arange(seg) / seg; c, s = np.cos(a), np.sin(a)
    on_neck = lambda y, r: np.stack([r * c, y + 0.25 * r * s, 0.065 + r * s], 1)
    P = mk.project(shirt, on_neck(1.3, 0.49), 8); walk = [P]       # from the neckline down the cloth, so it is as wide on the shoulders as in front
    for _ in range(6):
        N = mk.normals_of(shirt, P); d = np.stack([c, np.full(seg, -0.7), s], 1); d -= (d * N).sum(1, keepdims=True) * N
        P = mk.project(shirt, P + 0.03 * d / np.linalg.norm(d, axis=1, keepdims=True), 3); walk.append(P)
    off = lambda k, out: walk[k] + out * mk.normals_of(shirt, walk[k])
    rows = [off(6, -0.07), off(5, 0.03), off(2, 0.05), 0.5 * off(0, 0.05) + 0.5 * on_neck(1.325, 0.485), on_neck(1.325, 0.47), on_neck(1.27, 0.44)]
    return band(rows, off(3, -0.03))


def collar_line():
    return slice_ring(trunk, lambda a: ((0, 1.24 + 0.25 * 0.42 * np.sin(a), 0.07), (np.cos(a), 0, np.sin(a))), 22)


def cuff():
    a = np.cross(UP, [0, 1, 0]); a /= np.linalg.norm(a); b = np.cross(a, UP); t = 2 * np.pi * np.arange(16) / 16
    way = np.cos(t)[:, None] * a + np.sin(t)[:, None] * b
    r = 0.275 + (0.295 - 0.275) * (SLEEVE_END - 0.08) / 0.67          # the sleeve's own radius at its end
    ring = lambda along, rad: SH + UP * along + rad * way
    E = SLEEVE_END
    return band([ring(E - 0.11, r - 0.05), ring(E - 0.1, r + 0.03), ring(E - 0.01, r + 0.03), ring(E + 0.02, r + 0.004), ring(E + 0.015, 0.21), ring(E - 0.04, 0.17)], ring(E - 0.05, (r + 0.17) / 2))


def cuff_line():
    a = np.cross(UP, [0, 1, 0]); a /= np.linalg.norm(a); b = np.cross(a, UP)
    return np.array([SH + UP * (SLEEVE_END - 0.05) + 0.292 * (np.cos(t) * a + np.sin(t) * b) for t in 2 * np.pi * np.arange(14) / 14])


# ------------------------------------------------------------------------------------------- skin weights
def new_w(n):
    return np.zeros((n, len(NAMES)))


def trunk_w(p):
    """Pelvis below, Chest above, Belly in front."""
    W = new_w(len(p))
    chest = smoothstep(-0.15, 0.75, p[:, 1])
    front = np.exp(-(((p - [0, -0.3, -0.42]) / [0.6, 0.42, 0.42]) ** 2).sum(1)) * 0.85
    W[:, BI["Belly"]] = front
    W[:, BI["Chest"]] = chest * (1 - front)
    W[:, BI["Pelvis"]] = (1 - chest) * (1 - front)
    return W


def shirt_w(p):
    W = trunk_w(p)
    q = np.abs(p) * [1, 0, 0] + p * [0, 1, 1]
    t = (q - SH) @ UP
    off = np.linalg.norm(q - SH - t[:, None] * UP, axis=1)
    a = smoothstep(-0.2, 0.34, t) * smoothstep(0.64, 0.3, off)
    W *= (1 - a)[:, None]
    W[p[:, 0] > 0, BI["UpperArmR"]] = a[p[:, 0] > 0]
    W[p[:, 0] <= 0, BI["UpperArmL"]] = a[p[:, 0] <= 0]
    return W


def bend(p, joint, a, b, w):
    """0 on the side of bone direction a, 1 on the side of b, blended across the bisector plane."""
    n = a / np.linalg.norm(a) + b / np.linalg.norm(b)
    return smoothstep(-w, w, (p - joint) @ (n / np.linalg.norm(n)))


def trousers_w(p):
    """For the half squat; round the waist, where nothing bends, for the bind pose just as well."""
    q = np.abs(p) * [1, 0, 0] + p * [0, 1, 1]
    W = trunk_w(p) * smoothstep(-0.9, -0.6, p[:, 1])[:, None]
    W[:, BI["Pelvis"]] += 1 - W.sum(1)
    along = (KNEE2 - HIP) / np.linalg.norm(KNEE2 - HIP)
    t = (q - HIP) @ along
    th = bend(q, HIP, np.array([0, -1.0, 0]), along, 0.5) * smoothstep(-0.62, -1.05, p[:, 1])
    sn = bend(q, KNEE2, KNEE2 - HIP, ANKLE - KNEE, 0.19) * smoothstep(1.1, 1.4, t)
    W *= (1 - th)[:, None]
    split = 0.24 - 0.22 * smoothstep(0.15, 0.6, t)                  # between the legs the cloth follows both
    right = smoothstep(-split, split, p[:, 0])
    for share, n in ((right, "R"), (1 - right, "L")):
        W[:, BI["Thigh" + n]] = th * (1 - sn) * share
        W[:, BI["Shin" + n]] = th * sn * share
    return W


def arm_w(p):
    W = new_w(len(p))
    fore = WR - EL
    e = bend(p, EL, UP, fore, 0.14)
    w = smoothstep(-0.09, 0.09, (p - WR) @ (fore / np.linalg.norm(fore)))
    D = np.stack(digits(p), 1); near = D.argmin(1)
    left = w.copy()
    for k, f in enumerate((*FINGERS, "Thumb")):
        a, b, c = HEAD[f + "1R"], HEAD[f + "2R"], TAIL[f + "2R"]
        m = near == k
        g = smoothstep(-0.05, 0.07, (p - a) @ (b - a) / np.linalg.norm(b - a)) if f != "Thumb" else smoothstep(0.0, 0.14, (p - a) @ (b - a) / np.linalg.norm(b - a)) * smoothstep(0.06, 0.0, D[:, k])
        h = bend(p, b, b - a, c - b, 0.045)
        W[m, BI[f + "1R"]] = (w * g * (1 - h))[m]
        W[m, BI[f + "2R"]] = (w * g * h)[m]
        left[m] = (w * (1 - g))[m]
    W[:, BI["HandR"]] = left
    W[:, BI["LowerArmR"]] = e * (1 - w)
    W[:, BI["UpperArmR"]] = (1 - e) * (1 - w)
    return W


def rigid(n, bone):
    W = new_w(n)
    W[:, BI[bone]] = 1
    return W


def mirrored(P, T, W):
    M = np.zeros_like(W)
    for n, i in BI.items():
        M[:, BI[n[:-1] + "L"] if n.endswith("R") else i] += W[:, i]
    return P * flip, T[:, [0, 2, 1]], M


def shade(f, P, N):
    """Ambient occlusion from the SDF: how much closer than free space the surface is, a little way out."""
    ao = np.mean([np.clip(f(P + N * h) / h, 0, 1) for h in (0.08, 0.2, 0.4)], 0)
    return np.abs(ao[:, None] * 0.42 + 0.58 - np.array(SHADES)).argmin(1)


def hand_shade(P, N):
    """The arm's own, with finer steps so the gaps between the fingers read."""
    ao = np.mean([np.clip(arm(P + N * h) / h, 0, 1) for h in (0.03, 0.07, 0.15)], 0)
    return np.abs(ao[:, None] * 0.42 + 0.58 - np.array(SHADES)).argmin(1)


def build():
    shells = []     # (P, N, T, tag, W, shade)
    whole = lambda p: np.minimum(shirt(p), trousers(p))
    foot = lambda p: np.minimum(both(shoe)(p), trousers(p))

    def add(P, T, tag, W, occ, sides=False, f=None):
        N = mk.smooth_normals(P, T) if f is None else mk.normals_of(f, P)      # f: the shell's own SDF, smoother than its few triangles
        s = hand_shade(P, N) if occ is None else shade(occ, P, N)
        shells.append((P, N, T, tag, W, s))
        if sides:
            P2, T2, W2 = mirrored(P, T, W)
            shells.append((P2, N * flip, T2, tag, W2, s))
        assert np.abs(P).max() < 4, "%s: a vertex flew off: %s" % (tag, P[np.abs(P).max(1).argmax()])
        print("%-8s %4d verts %4d tris%s" % (tag, len(P), len(T), " x2" if sides else ""))

    V, T = mesh_of(shirt, (-1.95, -1.0, -0.8), (1.95, 1.5, 0.9), 0.03, 520)
    add(V, T, "shirt", shirt_w(V), whole, f=shirt)
    V, T = neck()
    add(V, T, "skin", rigid(len(V), "Chest"), shirt)
    # collar and sleeve hems move exactly like the cloth they are sewn to; the belt is a rope laid round the waist
    V, T = collar()
    add(V, T, "trim", shirt_w(V), lambda p: shirt(p) + 0.05)
    V, T = cuff()
    add(V, T, "trim", shirt_w(V), lambda p: shirt(p) + 0.05, True)
    C = slice_ring(lambda p: trunk(p, 0.035), lambda a: ((0, WAIST - 0.05, 0.14), (np.cos(a), 0, np.sin(a))), 24)
    V, T = tube(C, 0.08, 6, 0.8)
    add(V, T, "shoe", trousers_w(V), lambda p: trousers(p) + 0.05)
    V, T = mesh_of(squat, (-1.2, -4.6, -2.2), (1.2, 0.0, 1.1), 0.03, 900)
    N, W = mk.normals_of(squat, V), trousers_w(V)
    s = np.maximum(shade(squat, V, N), 3)                          # the dark cut ends would bleed up the long triangles
    V, N = unbend(V, N, W)
    shells.append((V, N, T, "pants", W, s))
    print("pants    %4d verts %4d tris" % (len(V), len(T)))
    V, T = mesh_of(arm, (0.95, -0.75, -2.36), (2.05, 0.75, 0.6), 0.0125, (150, 470), lambda V: (V[:, 2] < WR[2] + 0.02).astype(int))
    add(V, T, "skin", arm_w(V), None, True, arm)
    V, T = mesh_of(shoe, (0.4, -2.6, -2.8), (1.15, -1.95, -1.4), 0.025, 120)
    add(V, T, "shoe", rigid(len(V), "FootR"), foot, True, shoe)
    V, T = sole()
    add(V, T, "sole", rigid(len(V), "FootR"), foot, True)
    V, T = laces()
    add(V, T, "trim", rigid(len(V), "FootR"), lambda p: foot(p) + 0.03, True)
    return shells


# ------------------------------------------------------------------------------------------- capes
SEG, RINGS, LINED = 44, 11, 4
CLOTH_V = 0.88                              # the cloth's share of the texture
# lengths from the neck, front / side / back
SHAPES = {"towel": (0.98, 0.42, 0.36), "cape": (1.72, 2.0, 1.75), "robe": (1.95, 2.2, 1.9)}
FULL = 0.8                                  # 1 = cut from a full disc (deep folds), less = a cone that hangs closer


def drape(length):
    """A flat sheet of cloth pinned round the neck and dropped on the shirt, arms and lap, so the folds are what the spare hem makes of
    itself. Position-based dynamics on a (rings, seg) grid. Column j is at angle 2 pi j / seg from the back."""
    n, m = SEG, RINGS
    ph = 2 * np.pi * np.arange(n) / n + np.pi / 2                  # starts at the back (+z)
    c, s = np.cos(ph), np.sin(ph)
    front, side, back = length
    L = side + np.where(s < 0, front - side, back - side) * np.abs(s) ** 3
    r = np.linspace(0, 1, m)[:, None] * L
    neck_at = np.stack([0.47 * c, 1.39 + 0.05 * s, 0.07 + 0.46 * s], 1)
    flat = np.stack([(0.47 + r) * c, np.zeros((m, n)), (0.46 + r) * s], 2)
    both_arms = both(lambda p: np.minimum(capsule(SH, EL, 0.24, 0.22)(p), capsule(EL, WR, 0.21, 0.17)(p)))
    ropes = np.concatenate([(1 - t) * C + t * np.roll(C, -1, 0) for C in (collar_line(), cuff_line(), cuff_line() * flip) for t in (0, 0.33, 0.67)])
    rope = lambda p: np.linalg.norm(p[:, None] - ropes[None], axis=2).min(1) - 0.08
    solid = lambda p: np.minimum.reduce([shirt(p), both_arms(p), trousers(p), rope(p), 0.86 + 0.08 * p[:, 1] - p[:, 2]])   # the last: the chair back
    X = flat + [0, 1.45, 0.07]
    X[:, :, 1] += r * 0.05 * np.sin(ph * 9 + 0.6) * r              # which way the folds start
    links = []                                                     # (from, to, length, stiffness)
    for di, dj, k in ((1, 0, 1), (0, 1, 1), (1, 1, 0.5), (1, -1, 0.5), (2, 0, 0.12), (0, 2, 0.12)):
        at = [(i, j) for i in range(m - di) for j in range(n)]
        a = np.array([i * n + j for i, j in at]); b = np.array([(i + di) * n + (j + dj) % n for i, j in at])
        rho = (0.465 / FULL + r).reshape(-1); da = 2 * np.pi / n * dj * FULL
        links.append((a, b, np.sqrt(rho[a] ** 2 + rho[b] ** 2 - 2 * rho[a] * rho[b] * np.cos(da)), k))
    X = X.reshape(-1, 3); V = np.zeros_like(X); X[:n] = neck_at
    count = np.zeros(len(X))
    for a, b, _, _ in links:
        np.add.at(count, a, 1); np.add.at(count, b, 1)
    dt = 1 / 60
    top = SH + [0.05, 0.25, 0]                                     # more room over the shoulders: they rise and roll under the cloth
    room = lambda p: 0.055 + 0.055 * np.exp(-(np.linalg.norm(p * [0, 1, 1] + np.abs(p) * [1, 0, 0] - top, axis=1) / 0.4) ** 2)
    for _ in range(420):
        V = V * 0.97 + [0, -14 * dt, 0]
        V[:, 2] += 22 * dt * smoothstep(-0.4, -0.7, X[:, 2])       # the front hangs close: crossed arms go over it
        Y = X + V * dt
        for _ in range(24):
            D = np.zeros_like(Y)
            for a, b, l, k in links:
                d = Y[b] - Y[a]; q = np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
                e = d * (0.5 * k * (1 - l[:, None] / q))
                np.add.at(D, a, e); np.add.at(D, b, -e)
            Y += D / count[:, None] * 2.2
            Y[:n] = neck_at
        d, gap = solid(Y), room(Y)
        hit = np.where(d < gap)[0]; hit = hit[hit >= n]
        if len(hit):
            Y[hit] += mk.normals_of(solid, Y[hit]) * (gap - d)[hit][:, None]
        V = np.clip((Y - X) / dt, -6, 6)
        V[hit] *= 0.6                                              # friction
        X = Y
    T = np.array([t for i in range(m - 1) for j in range(n) for p, q in [(i * n + j, i * n + (j + 1) % n)]
                  for t in ((p, p + n, q), (q, p + n, q + n))])
    for _ in range(4):                                             # irons out the crumple of single triangles, leaves the folds
        G = X.reshape(m, n, 3)
        S = 0.25 * (np.roll(G, 1, 1) + np.roll(G, -1, 1)) + 0.5 * G
        S[1:-1] = 0.5 * S[1:-1] + 0.25 * (G[2:] + G[:-2])
        S[0] = G[0]
        X = S.reshape(-1, 3)
        d, gap = solid(X), room(X); hit = np.where(d < gap)[0]; hit = hit[hit >= n]
        X[hit] += mk.normals_of(solid, X[hit]) * (gap - d)[hit][:, None] * 0.7
    up = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]).sum(0)[1]
    return X, (T if up > 0 else T[:, [0, 2, 1]])


def around(v, T):
    """Mean of each vertex's neighbours."""
    e = mk.neighbours(len(v), T)
    total, k = np.zeros_like(v), np.bincount(e[:, 0], minlength=len(v))
    np.add.at(total, e[:, 0], v[e[:, 1]])
    return total / k.reshape([-1] + [1] * (v.ndim - 1))


def cape_w(X, T):
    """The shoulders carry it: over the sleeve it goes with the upper arm, elsewhere with the chest, blended wide like cloth. What
    hangs lower follows the arm's place but not its turn (Drape bones), or a raised arm would fold the whole side open."""
    q = np.abs(X) * [1, 0, 0] + X * [0, 1, 1]
    t = (q - SH) @ UP
    a = smoothstep(-0.1, 0.35, t) * smoothstep(0.95, 0.45, np.linalg.norm(q - SH - t[:, None] * UP, axis=1))
    h = smoothstep(0.3, 0.95, t)
    for _ in range(3):
        a = 0.5 * a + 0.5 * around(a, T); h = 0.5 * h + 0.5 * around(h, T)
    # where it lies on the shirt it moves just as the shirt under it does, or that comes through
    under = mk.project(shirt, X, 6); w = shirt_w(under); w = w[:, BI["UpperArmR"]] + w[:, BI["UpperArmL"]]
    near = smoothstep(0.32, 0.14, np.linalg.norm(X - under, axis=1))
    a = near * w + (1 - near) * a; a = 0.6 * a + 0.4 * around(a, T)
    W = np.zeros((len(X), len(CAPE_BONES)))
    W[:, 1] = 1 - a
    for k, m in ((0, X[:, 0] > 0), (1, X[:, 0] <= 0)):
        W[m, 2 + k] = (a * (1 - h))[m]; W[m, 4 + k] = (a * h)[m]
    return W


def cloth(X, T, tag, thick=0.03):
    """Outer cloth, its lining near the hem (seen when an arm lifts it) and the hem edge, with texture coordinates."""
    n, m = SEG, len(X) // SEG
    N, W = mk.smooth_normals(X, T), cape_w(X, T)
    N = N + 2 * around(N, T); N /= np.linalg.norm(N, axis=1, keepdims=True)
    # shade the folds: valleys are darker (how far a point sits under the mean of its neighbours)
    dip = ((around(X, T) - X) * N).sum(1)
    dip = 0.5 * dip + 0.5 * around(dip, T)
    s = np.abs(np.clip(0.95 - dip * 7, 0.7, 1)[:, None] - np.array(SHADES)).argmin(1)
    # one more column, so the texture closes at the back
    grid = lambda a: np.concatenate([a.reshape(m, n, *a.shape[1:]), a.reshape(m, n, *a.shape[1:])[:, :1]], 1).reshape(-1, *a.shape[1:])
    P, N, W, s = grid(X), grid(N), grid(W), grid(s)
    w = n + 1
    # Same UV and net coordinates on the overskirt and on the robe underneath.
    uv = np.stack([np.tile(np.arange(w) / n, m), np.repeat(np.arange(m) / (RINGS - 1) * CLOTH_V, w)], 1)
    F = np.array([t for i in range(m - 1) for j in range(n) for a in (i * w + j,) for t in ((a, a + w, a + 1), (a + 1, a + w, a + w + 1))])
    if (np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]) * N[F[:, 0]]).sum() < 0:
        F = F[:, [0, 2, 1]]
    k = (m - 1 - LINED) * w
    out = [(P, N, F, tag, W, s, uv), (P[k:] - N[k:] * thick, -N[k:], F[(F >= k).all(1)][:, [0, 2, 1]] - k, tag, W[k:], np.full(len(P) - k, 1), uv[k:])]
    e = np.arange((m - 1) * w, m * w - 1); g = m * w                # hem edge
    E = np.concatenate([np.stack([e, e + 1, e + g], 1), np.stack([e + 1, e + 1 + g, e + g], 1)])
    XE = np.concatenate([P, P - N * thick])
    rim = XE - [0, 1.2, 0.07]; rim /= np.linalg.norm(rim, axis=1, keepdims=True)
    if (np.cross(XE[E[:, 1]] - XE[E[:, 0]], XE[E[:, 2]] - XE[E[:, 0]]) * rim[E[:, 0]]).sum() < 0:
        E = E[:, [0, 2, 1]]
    out.append((XE, rim, E, tag, np.concatenate([W, W]), np.concatenate([s, s]), np.concatenate([uv, uv])))
    return out


def plain(P, T, tag, column, N=None):
    """A solid-coloured piece on the chest: `column` of the strip at the bottom of the texture."""
    W = np.zeros((len(P), len(CAPE_BONES))); W[:, 1] = 1
    return (P, mk.smooth_normals(P, T) if N is None else N, T, tag, W, np.full(len(P), 7), np.tile([(column + 0.5) / 8, 0.95], (len(P), 1)))


def neck_band(X, r, flat):
    C = X[:SEG][::2] + [0, 0.02, 0]
    o = (C - [0, 0, 0.07]) * [1, 0, 1]; C = C + o / np.linalg.norm(o, axis=1, keepdims=True) * 0.03
    return tube(C, r, 6, flat)


def ball(c, r, seg=8, rings=5):
    P = [[0, 1, 0]] + [[np.sin(b) * np.cos(a), np.cos(b), np.sin(b) * np.sin(a)] for b in np.pi * np.arange(1, rings) / rings for a in 2 * np.pi * np.arange(seg) / seg] + [[0, -1, 0]]
    k = len(P) - 1
    T = [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)] + [(k, k - seg + i, k - seg + (i + 1) % seg) for i in range(seg)]
    T += [t for q in range(rings - 2) for i in range(seg) for a, b in [(1 + q * seg + i, 1 + q * seg + (i + 1) % seg)] for t in ((a, b, a + seg), (b, b + seg, a + seg))]
    P = np.array(P) * r + c
    return P, outward(P, np.array(T), np.array(c, float))


def slab(c, size, tilt=0.0):
    P = np.array([[(-.5, .5)[i >> a & 1] for a in range(3)] for i in range(8)]) * size
    ca, sa = np.cos(tilt), np.sin(tilt)
    P = np.stack([P[:, 0], P[:, 1] * ca - P[:, 2] * sa, P[:, 1] * sa + P[:, 2] * ca], 1) + c
    T = np.array([(0, 2, 1), (1, 2, 3), (4, 5, 6), (5, 7, 6), (0, 1, 4), (1, 5, 4), (2, 6, 3), (3, 6, 7), (0, 4, 2), (2, 4, 6), (1, 3, 5), (3, 7, 5)])
    T = outward(P, T, np.array(c, float))
    return P[T.ravel()], np.arange(36).reshape(-1, 3)


def capes():
    out = []
    for name, length in SHAPES.items():
        X, T = drape(length)
        front = SEG // 2
        # Press a point into the bib. The other cuts keep a little fullness in
        # the hem, fading to zero at the neck and round the back of the chair.
        grid = X.reshape(RINGS, SEG, 3)
        h = np.linspace(0, 1, RINGS)[:, None]
        a = (np.arange(SEG) - front) * (2 * np.pi / SEG)
        if name == "towel":
            grid[:, :, 1] += h**2 * (.09 - .13 * np.maximum(0, 1 - np.abs(a) * 2.6)) * np.maximum(0, np.cos(a))
            grid[:, :, 2] -= h * (.036 + .022 * np.sin(h * 14 + a * 3)) * np.maximum(0, np.cos(a))
        else:
            fold = (.5 + .5 * np.cos(10 * a + h * 1.4)) * np.maximum(0, np.cos(a))
            grid[:, :, 2] -= h**2 * fold * (.046 if name == "cape" else .062)
            grid[:, :, 1] += h**3 * fold * .045
        out += cloth(X, T, name, 0.032 if name == "towel" else 0.022)
        at = X[front]
        if name == "towel":                                        # a clothes peg holds it at the side of the neck
            c = grid[1, front + 5] + [.04, -.04, -.065]
            for y in (-.035, .035):
                P, F = slab([0, 0, 0], (.32, .056, .095))
                P[:, 1] += .25 * P[:, 0] + y
                P[:, 2] += .56 * P[:, 0]
                out.append(plain(P + c, F, name, 0))
            out.append(plain(*ball(c + [0, 0, -.05], [.045, .066, .04], 6, 4), name, 1))
            P, F = neck_band(X, 0.058, 1.0); out.append(plain(P, F, name, 2))
        else:
            P, F = neck_band(X, 0.075, 0.7); out.append(plain(P, F, name, 2))
        if name == "cape":
            out.append(plain(*ball(X[front + 2] + [.025, .015, -.095], .071), name, 1))
        if name == "robe":
            # Short cream mantle, burgundy rolled hem and brass clasp.
            rows = 5
            M = X[:rows * SEG]; F = T[(T < rows * SEG).all(1)]
            out += cloth(M + mk.smooth_normals(X, T)[:rows * SEG] * np.repeat(np.linspace(0.02, 0.075, rows), SEG)[:, None], F, "mantle", 0.05)
            P, F = tube(X[-SEG:] , 0.06, 5); w = plain(P, F, "regal", 3); out.append((*w[:4], np.repeat(cape_w(X, T)[-SEG:], 5, 0), *w[5:]))
            for sx in (-1, 1):
                out.append(plain(*ball(at + [sx * .195, -.08, -.135], [.103, .103, .077]), "regal", 4))
            for t in np.linspace(-1, 1, 7):
                out.append(plain(*ball(at + [t * .139, -.07 * (1 - t * t) - .112, -.184], .033, 5, 3), "regal", 4))
    res = []
    for P, N, F, tag, W, s, uv in out:
        used, F2 = np.unique(F, return_inverse=True)
        res.append((P[used], N[used], F2.reshape(-1, 3), tag, W[used], s[used], uv[used]))
    for t in ("towel", "cape", "robe", "mantle", "regal"):
        print("%-8s %4d tris" % (t, sum(len(r[2]) for r in res if r[3] == t)))
    return res


def write(name, S, uvs, tags, bones):
    base = np.cumsum([0] + [len(s[0]) for s in S])
    P, N, W, sh = (np.concatenate([s[i] for s in S]) for i in (0, 1, 4, 5))
    T = np.concatenate([s[2] + b for s, b in zip(S, base)])
    tag = np.concatenate([np.full(len(s[0]), tags.index(s[3])) for s in S])
    ids, w = mk.top4(W, [b[0] for b in bones])
    print(name, "TOTAL verts", len(P), "tris", len(T))
    mesh = {"positions": P, "normals": N, "uvs": np.stack([(tag + 0.5) / 8, np.full(len(P), 0.5)], 1) if uvs is None else uvs, "color": sh, "tag": tag,
            "skin_ids": ids, "skin_w": w, "tris": T, "bones": bones, "tags": tags, "colors": ["#" + "%02X" % round(s * 255) * 3 for s in SHADES]}
    print(name, "bytes, chunks", mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), name, mesh, "build_body.py"))


def main():
    if "--capes" not in sys.argv:                                  # --capes = only those
        write("BodyData", build(), None, TAGS, [(b["name"], b["parent"], b["head"]) for b in BONES])
    S = capes()
    write("CapeData", S, np.concatenate([s[6] for s in S]), ["towel", "cape", "robe", "mantle", "regal"],
          [(n, None if n == "Pelvis" else "Pelvis" if n == "Chest" else "Chest", BONES[BI[n]]["head"]) for n in CAPE_BONES])


main()
