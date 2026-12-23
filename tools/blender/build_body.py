"""Seated customer body: shirt, trousers, bare arms with hands, shoes. The head mesh sits on its Chest joint.

    blender --background --factory-startup --python tools/blender/build_body.py [-- --render]

Writes src/shared/meshes/BodyData.luau. Same pipeline as build_hand.py: one SDF per shell, decimated and relaxed back onto it.
Each shell ends inside the next one (arm in sleeve, ankle in shoe), so joints never open. Joints come from rig.json `assets.body`.
Vertex colours hold only baked shade (greys); the colour of each part is a column of a small palette texture that
src/client/Body.luau paints per customer, u = (tag index + 0.5) / 8. So one mesh serves every customer.
--render poses it with design/gen_body.py's IK, together with the real head mesh and the chair.
"""
import base64, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
from meshkit import ellipsoid, capsule, smin, smax, smoothstep, torus

RENDER = "--render" in sys.argv
SCRATCH = os.environ.get("MESH_SCRATCH", os.path.join(mk.ROOT, "tools", "blender", "_out"))

A = mk.RIG["assets"]["body"]
BONES = A["bones"]
NAMES = [b["name"] for b in BONES]
BI = {n: i for i, n in enumerate(NAMES)}
HEAD = {b["name"]: np.array(b["head"], float) for b in BONES}
TAIL = {b["name"]: np.array(b["tail"], float) for b in BONES}
TAGS = ["skin", "shirt", "trim", "pants", "shoe", "sole", "cape", "hem"]        # palette column = index
SHADES = [0.58, 0.66, 0.73, 0.8, 0.86, 0.92, 0.96, 1.0]
SH, EL, WR, FI, TH = (HEAD[n + "R"] for n in ("UpperArm", "LowerArm", "Hand", "Fingers", "Thumb"))
UP = (EL - SH) / np.linalg.norm(EL - SH)
HIP, KNEE, ANKLE = HEAD["ThighR"], HEAD["ShinR"], HEAD["FootR"]
flip = np.array([-1.0, 1, 1])


def both(f):
    """Mirror a right-side SDF onto both sides."""
    return lambda p: f(np.abs(p) * [1, 0, 0] + p * [0, 1, 1])


def plane_cut(d, dist, k):
    return smax(d, dist, k)


torso = ellipsoid((0, 0.62, 0.1), (0.9, 0.84, 0.6))
belly = ellipsoid((0, 0.3, -0.03), (0.86, 0.52, 0.66))
yoke = ellipsoid((0, 1.2, 0.07), (0.72, 0.34, 0.56))              # closes the shirt under the paper collar
shoulder = both(ellipsoid(SH - (0.03, 0, 0), (0.32, 0.31, 0.31)))  # a ball on the joint keeps its shape when the arm turns
sleeve = both(capsule(SH - UP * 0.05, SH + UP * 0.6, 0.29, 0.3))
SLEEVE_END = 0.5


def shirt(p):
    q = np.abs(p) * [1, 0, 0] + p * [0, 1, 1]
    s = plane_cut(sleeve(p), (q - SH) @ UP - SLEEVE_END, 0.05)
    d = smin(smin(torso(p), yoke(p), 0.12), belly(p), 0.2)
    return smin(smin(d, shoulder(p), 0.16), s, 0.12)


hips = ellipsoid((0, -0.04, 0.2), (0.86, 0.37, 0.6))
thigh = both(capsule(HIP, KNEE + (0, -0.02, 0.04), 0.36, 0.31))
shin = both(capsule(KNEE + (0, -0.02, 0.04), ANKLE - (0, 0.15, 0), 0.3, 0.265))


def trousers(p):
    leg = smin(thigh(p), shin(p), 0.06)
    leg = plane_cut(leg, ANKLE[1] + 0.03 - p[:, 1], 0.04)
    return smin(leg, hips(p), 0.16)


FINGERS = [capsule(FI + (x, 0, 0.03), FI + (x * 1.12, -0.02, -0.3 + abs(x) * 0.3), 0.104, 0.094) for x in (-0.17, 0.0, 0.17)]
thumb = capsule(TH + (0.03, 0, 0.05), TAIL["ThumbR"] - (0.04, 0, 0), 0.102, 0.09)
palm = ellipsoid(WR + (0, -0.01, -0.18), (0.265, 0.145, 0.245))


def arm(p):
    d = smin(capsule(SH + UP * 0.28, EL, 0.205, 0.195)(p), capsule(EL, WR, 0.195, 0.15)(p), 0.05)
    d = smin(d, palm(p), 0.09)
    d = np.minimum.reduce([smin(d, f(p), 0.045) for f in FINGERS] + [smin(d, thumb(p), 0.06)])
    return d


def shoe(p):
    d = smin(ellipsoid((0.5, -1.6, -1.68), (0.285, 0.2, 0.32))(p), ellipsoid((0.5, -1.52, -1.4), (0.275, 0.25, 0.3))(p), 0.12)
    return plane_cut(d, -1.68 - p[:, 1], 0.04)


def sole(seg=16):
    """Slab under the shoe: three ellipse rings and two caps."""
    ph = 2 * np.pi * np.arange(seg) / seg
    ring = lambda k, y: np.stack([0.5 + 0.315 * k * np.cos(ph), np.full(seg, y), -1.56 + 0.45 * k * np.sin(ph)], 1)
    P = np.concatenate([ring(0.94, -1.775), ring(1.04, -1.72), ring(0.96, -1.655), [[0.5, -1.775, -1.56], [0.5, -1.655, -1.56]]])
    T = [t for i in range(seg) for j in (i, i + seg) for n in ((i + 1) % seg + j - i,) for t in ((j, n, j + seg), (n, n + seg, j + seg))]
    T += [t for i in range(seg) for t in ((3 * seg, (i + 1) % seg, i), (3 * seg + 1, 2 * seg + i, 2 * seg + (i + 1) % seg))]
    return P, outward(P, np.array(T), np.array([0.5, -1.715, -1.56]))


def outward(P, T, core):
    bad = (np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * (P[T].mean(1) - core)).sum(1) < 0
    T[bad] = T[bad][:, [0, 2, 1]]
    return T


def mesh_of(f, lo, hi, h, target):
    V, Q = mk.surface_nets(f, lo, hi, h)
    V = mk.project(f, V, 3)
    T = mk.quads_to_tris(Q, V, f)
    V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [({0}, ("count", target, {0}))])
    V = mk.relax(mk.project(f, V, 3), T, f, 8)
    return mk.compact(V, mk.fix_winding(V, T, f))


def cuff_ring(seg=13, ring=5, r=0.052):
    """Rolled sleeve hem: a torus round the sleeve end."""
    c = SH + UP * (SLEEVE_END - 0.06)
    a = np.cross(UP, [0, 1, 0]); a /= np.linalg.norm(a); b = np.cross(a, UP)
    P, T = [], []
    for i in range(seg):
        o = np.cos(2 * np.pi * i / seg) * a + np.sin(2 * np.pi * i / seg) * b
        for j in range(ring):
            t = 2 * np.pi * j / ring
            P.append(c + o * (0.285 + r * np.cos(t)) + UP * r * 1.3 * np.sin(t))
            n = lambda i_, j_: (i_ % seg) * ring + j_ % ring
            T += [(n(i, j), n(i + 1, j), n(i, j + 1)), (n(i, j + 1), n(i + 1, j), n(i + 1, j + 1))]
    P, T = np.array(P), np.array(T)
    m = P[T].mean(1); rad = (m - c) - ((m - c) @ UP)[:, None] * UP
    core = c + rad / np.linalg.norm(rad, axis=1, keepdims=True) * 0.285
    return P, outward(P, T, core)


# ------------------------------------------------------------------------------------------- skin weights
def new_w(n):
    return np.zeros((n, len(NAMES)))


def shirt_w(p):
    W = new_w(len(p))
    chest = smoothstep(0.0, 0.75, p[:, 1])
    front = np.exp(-(((p - [0, 0.25, -0.55]) / [0.62, 0.42, 0.5]) ** 2).sum(1)) * 0.85
    q = p * [1, 1, 1]; q[:, 0] = np.abs(q[:, 0])
    t = (q - SH) @ UP
    off = np.linalg.norm(q - SH - t[:, None] * UP, axis=1)
    a = smoothstep(-0.12, 0.3, t) * smoothstep(0.52, 0.33, off)
    W[:, BI["Belly"]] = front * (1 - a)
    W[:, BI["Chest"]] = chest * (1 - front) * (1 - a)
    W[:, BI["Pelvis"]] = (1 - chest) * (1 - front) * (1 - a)
    W[p[:, 0] > 0, BI["UpperArmR"]] = a[p[:, 0] > 0]
    W[p[:, 0] <= 0, BI["UpperArmL"]] = a[p[:, 0] <= 0]
    return W


def trousers_w(p):
    W = new_w(len(p))
    side = np.where(p[:, 0] > 0, 1, 0)
    th = smoothstep(0.15, -0.35, p[:, 2])
    # knee: blend across the bisector plane of thigh (-z) and shin (-y)
    s = ((p - KNEE)[:, 2] - (p - KNEE)[:, 1]) / np.sqrt(2)
    sn = smoothstep(-0.16, 0.2, s - 0.03) * smoothstep(-1.0, -1.25, p[:, 2])
    W[:, BI["Pelvis"]] = 1 - th
    for k, n in ((1, "R"), (0, "L")):
        m = side == k
        W[m, BI["Thigh" + n]] = (th * (1 - sn))[m]
        W[m, BI["Shin" + n]] = (th * sn)[m]
    return W


def arm_w(p):
    W = new_w(len(p))
    fore = (WR - EL) / np.linalg.norm(WR - EL)
    bis = (UP + fore) / np.linalg.norm(UP + fore)
    e = smoothstep(-0.13, 0.13, (p - EL) @ bis)
    w = smoothstep(-0.09, 0.09, (p - WR) @ fore)
    f = smoothstep(FI[2] + 0.05, FI[2] - 0.07, p[:, 2])
    dt, df = thumb(p), np.minimum.reduce([g(p) for g in FINGERS])
    th = smoothstep(0.03, -0.05, dt - np.minimum(palm(p), df)) * smoothstep(WR[0] - 0.1, WR[0] - 0.22, p[:, 0])
    W[:, BI["ThumbR"]] = w * th
    W[:, BI["FingersR"]] = w * f * (1 - th)
    W[:, BI["HandR"]] = w * (1 - f) * (1 - th)
    W[:, BI["LowerArmR"]] = e * (1 - w)
    W[:, BI["UpperArmR"]] = 1 - e
    return W


CAPE = dict(seg=56, rings=11, length=1.26, gap=0.06, thick=0.03, lined=6)


def cape():
    """Barber's cape: a flat ring of cloth pinned at the collar and dropped on the shirt, arms and chair back, so the folds are what
    the spare hem makes of itself. Position-based dynamics on a (rings, seg) grid. Returns the outer layer with its normals."""
    n, m = CAPE["seg"], CAPE["rings"]
    ph = 2 * np.pi * np.arange(n) / n
    c, s = np.cos(ph), np.sin(ph)
    r = np.linspace(0, CAPE["length"], m)[:, None]
    neck = np.stack([0.43 * c, np.full(n, 1.5), 0.06 + 0.4 * s], 1)
    flat = np.stack([(0.43 + r) * c, np.zeros((m, n)), (0.4 + r) * s], 2)
    both_arms = both(lambda p: np.minimum(capsule(SH, EL, 0.24, 0.22)(p), capsule(EL, WR, 0.21, 0.17)(p)))
    solid = lambda p: np.minimum(np.minimum(shirt(p), both_arms(p)), np.minimum(trousers(p), 1.33 - p[:, 2]))
    X = flat + [0, 1.56, 0.06]
    X[:, :, 1] += r * 0.05 * np.sin(ph * 9 + 0.6) * r               # which way the folds start
    links = []                                                     # (di, dj, stiffness)
    for di, dj, k in ((1, 0, 1), (0, 1, 1), (1, 1, 0.5), (1, -1, 0.5), (2, 0, 0.12), (0, 2, 0.12)):
        A = [(i, j) for i in range(m - di) for j in range(n)]
        a = np.array([i * n + j for i, j in A]); b = np.array([(i + di) * n + (j + dj) % n for i, j in A])
        f = flat.reshape(-1, 3)
        links.append((a, b, np.linalg.norm(f[a] - f[b], axis=1), k))
    X = X.reshape(-1, 3); V = np.zeros_like(X); X[:n] = neck
    count = np.zeros(len(X))
    for a, b, _, _ in links:
        np.add.at(count, a, 1); np.add.at(count, b, 1)
    dt = 1 / 60
    for _ in range(420):
        V = V * 0.97 + [0, -14 * dt, 0]
        V[:, 2] += 22 * dt * smoothstep(-0.45, -0.75, X[:, 2])     # the front hangs close: crossed arms go over it
        Y = X + V * dt
        for _ in range(24):
            D = np.zeros_like(Y)
            for a, b, l, k in links:
                d = Y[b] - Y[a]; q = np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
                e = d * (0.5 * k * (1 - l[:, None] / q))
                np.add.at(D, a, e); np.add.at(D, b, -e)
            Y += D / count[:, None] * 2.2
            Y[:n] = neck
        d = solid(Y)
        hit = np.where(d < CAPE["gap"])[0]; hit = hit[hit >= n]
        if len(hit):
            Y[hit] += mk.normals_of(solid, Y[hit]) * (CAPE["gap"] - d[hit])[:, None]
        V = np.clip((Y - X) / dt, -6, 6)
        V[hit] *= 0.6                                              # friction
        X = Y
    f = X[(np.abs(X[:, 0]) < 0.5) & (X[:, 2] < 0) & (X[:, 1] < 0.85)]; print("cape front reaches z %.2f, hem y %.2f" % (f[:, 2].min(), f[:, 1].min()))
    T = np.array([t for i in range(m - 1) for j in range(n) for p, q in [(i * n + j, i * n + (j + 1) % n)]
                  for t in ((p, p + n, q), (q, p + n, q + n))])
    up = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]).sum(0)[1]
    return X, (T if up > 0 else T[:, [0, 2, 1]])


def around(v, T):
    """Mean of each vertex's neighbours."""
    e = mk.neighbours(len(v), T)
    total, k = np.zeros_like(v), np.bincount(e[:, 0], minlength=len(v))
    np.add.at(total, e[:, 0], v[e[:, 1]])
    return total / k.reshape([-1] + [1] * (v.ndim - 1))


def cape_w(X, T):
    """The shoulders carry it: over the sleeve it goes with the upper arm, elsewhere with the chest, blended wide like cloth."""
    q = np.abs(X) * [1, 0, 0] + X * [0, 1, 1]
    t = (q - SH) @ UP
    a = smoothstep(-0.1, 0.35, t) * smoothstep(0.95, 0.45, np.linalg.norm(q - SH - t[:, None] * UP, axis=1))
    for _ in range(3):
        a = 0.5 * a + 0.5 * around(a, T)
    W = new_w(len(X))
    W[:, BI["Chest"]] = 1 - a
    W[X[:, 0] > 0, BI["UpperArmR"]] = a[X[:, 0] > 0]
    W[X[:, 0] <= 0, BI["UpperArmL"]] = a[X[:, 0] <= 0]
    return W


def cape_shells():
    """Outer cloth, its lining near the hem (seen when an arm lifts it) and a contrasting hem band and neck band."""
    n, m, lined = CAPE["seg"], CAPE["rings"], CAPE["lined"]
    X, T = cape()
    N, W = mk.smooth_normals(X, T), cape_w(X, T)
    # shade the folds: valleys are darker (how far a point sits under the mean of its neighbours)
    dip = ((around(X, T) - X) * N).sum(1)
    s = np.abs(np.clip(0.93 - dip * 9, 0.6, 1)[:, None] - np.array(SHADES)).argmin(1)
    ring = T.max(1) // n                                           # 1..m-1, the outer ring each triangle touches
    first = (m - lined) * n
    lin_T = T[(T >= first).all(1)][:, [0, 2, 1]]
    out = [(X, N, T[ring < m - 1], "cape", W, s), (X, N, T[ring == m - 1], "hem", W, s),
           (X - N * CAPE["thick"], -N, lin_T, "cape", W, np.full(len(X), 2))]
    e = np.arange((m - 1) * n, m * n); f = np.roll(e, -1); k = len(X)  # close the hem edge
    E = np.concatenate([np.stack([e, f, e + k], 1), np.stack([f, f + k, e + k], 1)])
    XE = np.concatenate([X, X - N * CAPE["thick"]])
    rim = mk.normals_of(lambda p: -np.linalg.norm((p - [0, 1, 0.06]) * [1, 0.6, 1], axis=1), XE) * -1
    g = np.cross(XE[E[:, 1]] - XE[E[:, 0]], XE[E[:, 2]] - XE[E[:, 0]])
    if (g * (XE[E[:, 0]] - [0, 1.2, 0.06])).sum() < 0:
        E = E[:, [0, 2, 1]]
    out.append((XE, rim, E, "hem", np.concatenate([W, W]), np.concatenate([s, s])))
    # neck band: a snug rolled strip where the cloth is gathered
    prof = [(0.05, -0.045), (0.075, 0.0), (0.045, 0.05), (-0.03, 0.05)]
    P = np.array([X[j] * [1, 0, 1] + [0, 1.5 + y, 0] + np.array([np.cos(a), 0, np.sin(a)]) * o
                  for o, y in prof for j, a in enumerate(2 * np.pi * np.arange(n) / n)])[:]
    half = np.arange(0, n, 2); h = len(half)
    P = np.concatenate([P[i * n + half] for i in range(4)])
    B = np.array([t for i in range(3) for j in range(h) for p, q in [(i * h + j, i * h + (j + 1) % h)] for t in ((p, q, p + h), (q, q + h, p + h))])
    B = outward(P, B, np.array([0, 1.4, 0.06]))
    out.append((P, mk.smooth_normals(P, B), B, "hem", rigid(len(P), "Chest"), np.full(len(P), 7)))
    res = []
    for P, Nn, F, tag, Wn, sh in out:
        used, F2 = np.unique(F, return_inverse=True)
        res.append((P[used], Nn[used], F2.reshape(-1, 3), tag, Wn[used], sh[used]))
        print("%-8s %4d verts %4d tris" % (tag, len(used), len(F)))
    return res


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


def build():
    shells = []     # (P, N, T, tag, W, shade)
    whole = lambda p: np.minimum(shirt(p), trousers(p))
    foot = lambda p: np.minimum(both(shoe)(p), trousers(p))

    def add(P, T, tag, W, occ, sides=False):
        N = mk.smooth_normals(P, T)
        s = shade(occ, P, N)
        shells.append((P, N, T, tag, W, s))
        if sides:
            P2, T2, W2 = mirrored(P, T, W)
            shells.append((P2, N * flip, T2, tag, W2, s))
        print("%-8s %4d verts %4d tris%s" % (tag, len(P), len(T), " x2" if sides else ""))

    V, T = mesh_of(shirt, (-1.75, -0.35, -0.8), (1.75, 1.55, 0.85), 0.03, 360)
    add(V, T, "shirt", shirt_w(V), whole)
    V, T = cuff_ring()
    add(V, T, "trim", rigid(len(V), "UpperArmR"), lambda p: shirt(p) + 0.05, True)
    V, T = mesh_of(trousers, (-1.0, -1.6, -1.85), (1.0, 0.5, 0.95), 0.03, 380)
    add(V, T, "pants", trousers_w(V), whole)
    V, T = mesh_of(arm, (0.85, 0.3, -1.85), (2.0, 1.2, 0.35), 0.016, 300)
    add(V, T, "skin", arm_w(V), arm, True)
    V, T = mesh_of(shoe, (0.1, -1.9, -2.1), (0.9, -1.1, -0.95), 0.025, 70)
    add(V, T, "shoe", rigid(len(V), "FootR"), foot, True)
    V, T = sole()
    add(V, T, "sole", rigid(len(V), "FootR"), foot, True)
    return shells + cape_shells()


# ------------------------------------------------------------------------------------------- preview
def read_mesh(name):
    """Decode a generated mesh module (same layout as Shared.MeshData)."""
    d = os.path.join(mk.ROOT, "src", "shared", "meshes")
    s = open(os.path.join(d, name + ".luau"), encoding="utf-8").read()
    n, t = (int(x) for x in re.search(r"n = (\d+), t = (\d+)", s).groups())
    vec = lambda k: np.array([float(x) for x in re.search(k + r" = \{([^}]*)\}", s).group(1).split(",")])
    b64 = re.search(r'data = \{"([^"]*)"', s).group(1)
    i = 2
    while os.path.exists(os.path.join(d, "%s_%d.luau" % (name, i))):
        b64 += re.search(r'return "([^"]*)"', open(os.path.join(d, "%s_%d.luau" % (name, i))).read()).group(1)
        i += 1
    raw = np.frombuffer(base64.b64decode(b64), np.uint8)
    o = [0]
    def take(count, dt="u1"):
        size = count * np.dtype(dt).itemsize
        a = raw[o[0]:o[0] + size].view(dt); o[0] += size
        return a
    P = vec("lo") + take(3 * n, "<u2").reshape(-1, 3) / 65535 * (vec("hi") - vec("lo"))
    take(2 * n); take(2 * n, "<u2")
    col, tag = take(n), take(n)
    ids, w = take(4 * n).reshape(-1, 4), take(4 * n).reshape(-1, 4) / 255
    T = take(3 * t, "<u2").reshape(-1, 3).astype(int)
    strs = lambda k: re.findall(r'"([^"]*)"', re.search(k + r" = \{([^}]*)\}", s).group(1))
    bones = re.findall(r'\{"(\w+)", (?:nil|"\w+"), \{([^}]*)\}\}', s)
    return {"P": P, "T": T, "tag": np.array(strs("tags"))[tag], "rgb": np.array([mk.hex_rgb(c) for c in strs("colors")])[col] / 255,
            "ids": ids, "w": w, "bones": [b[0] for b in bones]}


def tucked(P, N, tag):
    """The shirt under a cape is drawn in a little, or a raised arm pushes it through (BodyPose.scaled does the same)."""
    return P - N * (0.075 * (tag == "shirt") * smoothstep(0.35, 0.7, P[:, 1]))[:, None]


def poke(P, T, tag):
    """How far the shirt stands out through the outer cape: (deepest, vertices over 0.01)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    T1 = T[np.isin(tag[T[:, 0]], ["cape", "hem"])][:2 * CAPE["seg"] * (CAPE["rings"] - 1)]     # the outer layer comes first
    tree = BVHTree.FromPolygons(P.tolist(), T1.tolist())
    out = []
    for p in P[tag == "shirt"]:
        co, n, i, d = tree.find_nearest(Vector(p), 0.25)
        s = (Vector(p) - co).dot(n) if co else 0
        out.append(s if co and s > 0.8 * d and tag[T1[i][0]] == "cape" else 0)      # beside the hem is not through the cloth
    return max(out), sum(x > 0.01 for x in out)


def skin_to(P, ids, w, names, solved, rest):
    out = np.zeros_like(P)
    for k in range(ids.shape[1]):
        for b in np.unique(ids[:, k]):
            m = (ids[:, k] == b) & (w[:, k] > 0)
            pos, R = solved.get(names[b], (rest.get(names[b], [0, 0, 0]), np.eye(3)))[:2]
            out[m] += w[m, k, None] * ((P[m] - rest.get(names[b], np.zeros(3))) @ np.array(R).T + np.array(pos))
    return out


def box_mesh(lo, hi):
    P = np.array([[(lo, hi)[i >> a & 1][a] for a in range(3)] for i in range(8)], float)
    T = np.array([(0, 2, 1), (1, 2, 3), (4, 5, 6), (5, 7, 6), (0, 1, 4), (1, 5, 4), (2, 6, 3), (3, 6, 7), (0, 4, 2), (2, 4, 6), (1, 3, 5), (3, 7, 5)])
    c = P.mean(0)
    return P, outward(P, T, c)


def preview():
    sys.path.insert(0, os.path.join(mk.ROOT, "design"))
    import gen_body as gb
    body, head = read_mesh("BodyData"), read_mesh("HeadData")
    colour = {**{c["id"]: c["hex"] for c in A["palette"]}, "skin": mk.PALETTE["skin"]}
    lin = lambda c: np.asarray(c) ** 2.2
    rgb = lin(np.array([mk.hex_rgb(colour[t]) for t in body["tag"]]) / 255) * body["rgb"]
    rest = {b["name"]: np.array(b["head"], float) for b in gb.WHOLE["bones"]}
    bn = mk.smooth_normals(body["P"], body["T"][~np.isin(body["tag"][body["T"][:, 0]], ["cape", "hem"])])
    chair = []
    for kind, lo, hi in gb.CHAIR:
        P, T = box_mesh(lo, hi)
        chair.append((P[T.ravel()], np.arange(len(T) * 3).reshape(-1, 3), np.tile(lin(np.array(mk.hex_rgb(gb.CHAIR_COL[kind])) / 255), (len(T) * 3, 1))))

    def shot(name, pose, views, cape=False, **kw):
        solved, _ = gb.g.solve(gb.WHOLE, gb.pose_bones(pose))
        # what Body.luau draws: no bust, and either the cape or the sleeve cuffs it would cover
        used, T = np.unique(head["T"][~(head["tag"] == "torso")[head["T"]].all(1)], return_inverse=True)
        bt = body["T"][~np.isin(body["tag"][body["T"][:, 0]], ["trim"] if cape else ["cape", "hem"])]
        bp = tucked(body["P"], bn, body["tag"]) if cape else body["P"]
        bp = skin_to(bp, body["ids"], body["w"], body["bones"], solved, rest)
        if cape:
            print("poke %-16s %.3f studs, %d vertices" % (pose, *poke(bp, bt, body["tag"])))
        objs = [(skin_to(head["P"], head["ids"], head["w"], head["bones"], solved, rest)[used], T.reshape(-1, 3), lin(head["rgb"][used])),
                (bp, bt, rgb)] + chair
        mk.bl_render(objs, os.path.join(SCRATCH, "body_" + name), views, ortho_scale=7.2, look=(0, 1.1, -0.2), **kw)

    q = [("q", (6, 4.5, -10))]
    shot("rest", "sit_relaxed", [("front", (0, 1.1, -12)), ("side", (12, 1.1, -0.2)), ("back", (0, 1.1, 12)), ("q", (6, 4.5, -10)),
                                 ("hand", (6, 4.5, -10), (1.6, 0.6, -0.4), 1.9), ("stylist", (0, 5.5, -6), (0, 1.6, 0), 6.0)])
    for p in ("flinch", "slap_recoil", "annoyed_crossed", "delighted", "drinking"):
        shot(p, p, q + ([("front", (0, 3, -12)), ("arm", (6, 4.5, -10), (1.0, 1.0, -0.4), 2.6)] if p != "drinking" else [("side", (9, 3, -6)), ("arm", (8, 3, -8), (0.7, 1.4, -0.6), 2.6)]))
    shot("cape", "sit_relaxed", q + [("stylist", (0, 5.5, -6), (0, 1.6, 0), 6.0), ("side", (12, 1.1, -0.2)), ("front", (0, 3, -12))], cape=True)
    for p in ("flinch", "annoyed_crossed", "delighted", "slap_recoil", "drinking"):
        shot("cape_" + p, p, q + [("front", (0, 3, -12)), ("arm", (6, 4.5, -10), (0.8, 1.1, -0.2), 3.0)], cape=True)


def main():
    os.makedirs(SCRATCH, exist_ok=True)
    S = build()
    base = np.cumsum([0] + [len(s[0]) for s in S])
    P, N, W, sh = (np.concatenate([s[i] for s in S]) for i in (0, 1, 4, 5))
    T = np.concatenate([s[2] + b for s, b in zip(S, base)])
    tag = np.concatenate([np.full(len(s[0]), TAGS.index(s[3])) for s in S])
    ids, w = mk.top4(W, NAMES)
    print("TOTAL verts", len(P), "tris", len(T))
    mesh = {"positions": P, "normals": N, "uvs": np.stack([(tag + 0.5) / 8, np.full(len(P), 0.5)], 1), "color": sh, "tag": tag,
            "skin_ids": ids, "skin_w": w, "tris": T, "bones": [(b["name"], b["parent"], b["head"]) for b in BONES], "tags": TAGS,
            "colors": ["#" + "%02X" % round(s * 255) * 3 for s in SHADES]}
    size, chunks = mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), "BodyData", mesh, "build_body.py")
    print("BodyData bytes", size, "chunks", chunks)
    if RENDER:
        preview()


main()
