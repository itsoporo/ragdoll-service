"""Customer bust generator.

    blender --background --factory-startup --python tools/blender/build_head.py [-- --render]

Writes src/shared/meshes/HeadData.luau (+ chunks). Skin = one analytic SDF (skull, jowls, cheeks, chin,
nose, lips, eye mounds, neck) with the mouth cavity and eye openings carved out, polygonised with surface
nets, decimated per region (dense face paint cells, sparse scalp hair cells) and relaxed back onto the SDF.
Eyes, lids, brows, teeth, tongue, ears, collar and cape are separate shells. Data space = rig.json space.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
from meshkit import ellipsoid, sphere, capsule, torus, smin, smax, smoothstep

RENDER = "--render" in sys.argv
OUT_PNG = os.path.join(mk.ROOT, "design", "png")
SCRATCH = os.environ.get("MESH_SCRATCH", os.path.join(mk.ROOT, "tools", "blender", "_out"))

BONES = [b for b in mk.RIG["assets"]["customer"]["bones"]]
BONE_NAMES = [b["name"] for b in BONES]
BI = {n: i for i, n in enumerate(BONE_NAMES)}
BPOS = {b["name"]: np.array(b["head"], float) for b in BONES}

EYE_L, EYE_R = BPOS["EyeL"], BPOS["EyeR"]
EYE_R_BALL = 0.255
LID_UP_EDGE, LID_LO_EDGE = 48.0, -48.0          # rest edge angles (deg, about X through the eye centre)
MOUTH_Y = 2.48
NOSE_C = np.array([0.0, 2.76, -1.05])
CORNER = np.array([0.40, 2.50, -0.88])

TAGS = ["face", "scalp", "ear", "nose", "lip", "eye", "eyewhite", "pupil", "brow", "neck", "torso", "mouth",
        "tongue", "lid", "collar"] + ["tooth%02d" % i for i in range(1, 13)]
TI = {t: i for i, t in enumerate(TAGS)}
COLS = ["skin", "skin_shade", "lips", "eye_white", "pupil", "brow", "mouth", "tongue", "teeth", "cape", "collar",
        "blush"]
CI = {c: i for i, c in enumerate(COLS)}

# ------------------------------------------------------------------------------------------ skin SDF
def eye_carve(c):
    c = np.asarray(c)
    sock = sphere(c, 0.262)
    rh, rv = 0.25, 0.236
    def f(p):
        q = p - c
        e = np.sqrt((q[:, 0] / rh) ** 2 + (q[:, 1] / rv) ** 2)
        cyl = (e - 1.0) * rv
        cyl = np.maximum(cyl, q[:, 2] + 0.02)     # only in front of the eye centre
        return np.minimum(sock(p), cyl)
    return f


skull = ellipsoid((0, 3.0, -0.05), (1.02, 0.98, 0.98))
cranium = ellipsoid((0, 3.16, 0.14), (0.98, 0.9, 0.9))
jowl = ellipsoid((0, 2.32, -0.24), (0.8, 0.52, 0.74))
chin = ellipsoid((0, 2.06, -0.66), (0.3, 0.2, 0.24))
cheekL = ellipsoid((-0.52, 2.66, -0.72), (0.27, 0.22, 0.23))
cheekR = ellipsoid((0.52, 2.66, -0.72), (0.27, 0.22, 0.23))
neck = capsule((0, 1.22, 0.07), (0, 2.45, 0.04), 0.45, 0.37)
nose_ball = sphere(NOSE_C, 0.225)
nose_bridge = capsule((0, 2.98, -0.9), (0, 2.86, -1.0), 0.05, 0.075)
wingL = sphere((-0.13, 2.66, -0.98), 0.09)
wingR = sphere((0.13, 2.66, -0.98), 0.09)
def mwarp(f):
    """Evaluate f in 'mouth space': the lip line smiles up (corners +0.04) and wraps back with the face."""
    def g(p):
        x = p[:, 0]
        return f(np.stack([x, p[:, 1] - 0.25 * x * x, p[:, 2] - 0.55 * x * x], 1))
    return g


lipU = mwarp(capsule((-0.3, 2.522, -0.935), (0.3, 2.522, -0.935), 0.058, 0.058))
lipUc = mwarp(ellipsoid((0, 2.54, -0.955), (0.27, 0.062, 0.085)))
lipL = mwarp(ellipsoid((0, 2.425, -0.945), (0.29, 0.075, 0.1)))
moundL = sphere(EYE_L, 0.305)
moundR = sphere(EYE_R, 0.305)
browridge = capsule((-0.5, 3.36, -0.8), (0.5, 3.36, -0.8), 0.1)

slit = mwarp(ellipsoid((0, MOUTH_Y, -0.97), (0.41, 0.016, 0.16)))
cavity = ellipsoid((0, 2.45, -0.5), (0.36, 0.18, 0.36))
vestibule = mwarp(ellipsoid((0, 2.47, -0.8), (0.44, 0.165, 0.13)))
throat = capsule((0, 2.42, -0.4), (0, 2.38, -0.12), 0.16)
nostL = ellipsoid((-0.085, 2.6, -1.07), (0.05, 0.04, 0.05))
nostR = ellipsoid((0.085, 2.6, -1.07), (0.05, 0.04, 0.05))
carveL, carveR = eye_carve(EYE_L), eye_carve(EYE_R)


def carve_mouth(p):
    return np.minimum(np.minimum(np.minimum(slit(p), cavity(p)), throat(p)), vestibule(p))


def body(p):
    d = smin(skull(p), cranium(p), 0.2)
    d = smin(d, jowl(p), 0.35)
    d = smin(d, chin(p), 0.2)
    d = smin(d, cheekL(p), 0.24)
    d = smin(d, cheekR(p), 0.24)
    d = smin(d, moundL(p), 0.16)
    d = smin(d, moundR(p), 0.16)
    d = smin(d, neck(p), 0.22)
    nose = smin(smin(nose_ball(p), nose_bridge(p), 0.05), np.minimum(wingL(p), wingR(p)), 0.05)
    d = smin(d, nose, 0.09)
    lips = smin(np.minimum(lipU(p), lipUc(p)), lipL(p), 0.02)
    d = smin(d, lips, 0.035)
    return d


def head_sdf(p):
    d = body(p)
    d = smax(d, -carve_mouth(p), 0.03)
    d = smax(d, -np.minimum(nostL(p), nostR(p)), 0.025)
    d = smax(d, -carveL(p), 0.06)
    d = smax(d, -carveR(p), 0.06)
    d = np.maximum(d, 1.3 - p[:, 1])          # open neck bottom (hidden inside the cape)
    return d


# ---------------------------------------------------------------------------------- classification
HAIR = np.array([(0, 3.68), (30, 3.64), (50, 3.52), (66, 3.36), (76, 3.05), (82, 2.86), (88, 2.86),
                 (95, 3.3), (106, 3.28), (122, 2.78), (150, 2.45), (180, 2.38)])


def hairline(p):
    phi = np.degrees(np.arctan2(np.abs(p[:, 0]), -(p[:, 2] - 0.05)))
    return np.interp(phi, HAIR[:, 0], HAIR[:, 1]), phi


def interior_mask(p):
    """Faces/points on the mouth cavity wall (carve surface), as opposed to outer skin and lip roll."""
    zm = p[:, 2] - 0.55 * p[:, 0] ** 2
    return (carve_mouth(p) < 0.012) & (zm > -0.925)


def classify(p, n, inside):
    yh, phi = hairline(p)
    tag = np.full(len(p), TI["face"])
    scalp = (p[:, 1] > yh) & (p[:, 1] > 2.3)
    neckm = ~scalp & ((phi > 104) | (p[:, 1] < 1.9) | ((n[:, 1] < -0.5) & (p[:, 1] < 2.25)))
    tag[scalp] = TI["scalp"]
    tag[neckm] = TI["neck"]
    near_nose = np.linalg.norm((p - NOSE_C) * [1, 1.0, 1], axis=1) < 0.25
    bridge = (np.abs(p[:, 0]) < 0.12) & (p[:, 1] > 2.6) & (p[:, 1] < 3.0) & (p[:, 2] < -0.95)
    tag[(near_nose | bridge) & ~scalp] = TI["nose"]
    # lips: a smooth band above and below the smile line (in mouth space), so the paint edge is clean
    ym = p[:, 1] - 0.25 * p[:, 0] ** 2 - MOUTH_Y
    u = np.clip(1 - (p[:, 0] / 0.42) ** 2, 0, 1)
    lip = (p[:, 2] < -0.8) & (ym < 0.085 * np.sqrt(u) + 0.004) & (ym > -0.095 * np.sqrt(u) - 0.004) & (u > 0)
    tag[lip] = TI["lip"]
    tag[inside] = TI["mouth"]
    return tag


EDGE = (0.06, 0.1, 0.032, 0.04, 0.13)   # target edge: face, scalp, lips/nostrils, eye rims, neck+mouth wall


def detail_regions(p, tag):
    region = np.where(tag == TI["scalp"], 1, np.where(np.isin(tag, [TI["neck"], TI["mouth"]]), 4, 0))
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ym = y - 0.25 * x * x
    lips = (np.abs(ym - MOUTH_Y) < 0.065) & (np.abs(x) < 0.46) & (z - 0.55 * x * x < -0.86)
    nost = (np.linalg.norm(p - [0, 2.63, -1.05], axis=1) < 0.16) & (y < 2.7)
    region[lips | nost] = 2
    for c in (EYE_L, EYE_R):
        rho = np.hypot((x - c[0]) / 1.06, y - c[1])
        rim = (rho > 0.2) & (rho < 0.31) & (z < c[2] - 0.05) & (np.linalg.norm(p - c, axis=1) < 0.4)
        region[rim] = 3
    return region


# ----------------------------------------------------------------------------------------- weights
def gauss(p, c, r):
    q = (p - np.asarray(c)) / np.asarray(r)
    return np.exp(-(q * q).sum(1))


def skin_weights(p):
    N = len(p)
    W = np.zeros((N, len(BONE_NAMES)))
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    ax = np.abs(x)
    h_neck = smoothstep(1.32, 1.7, y)
    y_eff = y + 0.55 * np.clip(-(z + 0.25), 0, 0.6)
    H = smoothstep(1.88, 2.32, y_eff)
    # jaw split: the smiling lip line at the front, sloping down toward the hinge under the ears
    ys = MOUTH_Y + 0.25 * np.minimum(ax, 0.5) ** 2 * smoothstep(-0.3, -0.7, z)
    ys -= 0.22 * smoothstep(-0.8, 0.15, z) + 0.04 * smoothstep(0.45, 0.9, ax)
    d = y - ys
    # The mouth opens as an oval: the lips part fully in the middle and meet, halfway between skull and jaw, at the corners.
    # (Split straight across, the few triangles at each corner became the whole side of the open mouth: smeared panels.)
    gap = np.clip(1 - (ax / 0.37) ** 2, 0, 1) ** 0.6       # 0.37: where the lips join in the mesh
    reach = 0.17 + 0.12 * smoothstep(0.35, 0.8, ax)     # how far above and below the line the skin gives way
    upper = 0.5 * (1 - gap) * smoothstep(reach, 0, d)
    lower = 1 - 0.5 * (1 - gap) * smoothstep(-reach, 0, d)
    w = 0.012 + 0.1 * smoothstep(-0.75, -0.3, z)        # by position only: the twins along the seam must move together
    s = smoothstep(w, -w, d)
    J = upper * (1 - s) + lower * s
    J *= smoothstep(0.2, -0.25, z)            # nothing behind the jaw hinge follows the jaw
    J *= 1 - 0.55 * smoothstep(-0.45, -0.15, z) * smoothstep(2.2, 1.95, y)   # throat blends to neck
    W[:, BI["Chest"]] = 1 - h_neck
    W[:, BI["Neck"]] = h_neck * (1 - H)
    W[:, BI["Head"]] = h_neck * H * (1 - J)
    W[:, BI["Jaw"]] = h_neck * H * J
    front = smoothstep(-0.2, -0.5, z)
    D = np.zeros((N, len(BONE_NAMES)))
    D[:, BI["CheekL"]] = 0.7 * gauss(p, (-0.56, 2.64, -0.78), (0.24, 0.2, 0.3)) * front
    D[:, BI["CheekR"]] = 0.7 * gauss(p, (0.56, 2.64, -0.78), (0.24, 0.2, 0.3)) * front
    dn = np.linalg.norm(p - NOSE_C, axis=1)
    D[:, BI["Nose"]] = 0.95 * smoothstep(0.34, 0.17, dn) * smoothstep(2.55, 2.62, y)
    up = (1 - J)
    D[:, BI["LipUpper"]] = 0.85 * gauss(p, (0, 2.54, -0.93), (0.3, 0.075, 0.16)) * up
    D[:, BI["LipLower"]] = 0.85 * gauss(p, (0, 2.42, -0.93), (0.28, 0.085, 0.16)) * J
    D[:, BI["MouthCornerL"]] = 0.85 * gauss(p, (-0.4, 2.49, -0.86), (0.1, 0.1, 0.12))
    D[:, BI["MouthCornerR"]] = 0.85 * gauss(p, (0.4, 2.49, -0.86), (0.1, 0.1, 0.12))
    s = D.sum(1, keepdims=True)
    D = D * (np.minimum(s, 0.95) / np.maximum(s, 1e-9))
    W = W * (1 - D.sum(1, keepdims=True)) + D
    return W


# --------------------------------------------------------------------------------------------- UVs
ISL = {}   # island name -> (u0, v0, u1, v1) in 0..1 (v down)


def layout():
    S = 512.0
    def box(x0, y0, x1, y1):
        return (x0 / S, y0 / S, x1 / S, y1 / S)
    ISL["skin"] = box(2, 2, 510, 376)
    y0 = 380
    ISL["cape"] = box(2, y0, 150, 510)
    ISL["earL"] = box(152, y0, 190, 444)
    ISL["earR"] = box(152, 446, 190, 510)
    ISL["mouth"] = box(192, y0, 290, 470)
    ISL["collar"] = box(192, 472, 290, 510)
    ISL["tongue"] = box(292, y0, 348, 430)
    ISL["browL"] = box(292, 432, 348, 470)
    ISL["browR"] = box(292, 472, 348, 510)
    for i in range(12):
        col, row = i % 6, i // 6
        ISL["tooth%d" % (i + 1)] = box(350 + col * 17, y0 + row * 32, 350 + col * 17 + 15, y0 + row * 32 + 30)
    ISL["lidUL"] = box(350, 446, 390, 476)
    ISL["lidLL"] = box(350, 478, 390, 510)
    ISL["lidUR"] = box(392, 446, 432, 476)
    ISL["lidLR"] = box(392, 478, 432, 510)
    ISL["eyeL"] = box(454, y0, 510, 436)
    ISL["eyeR"] = box(454, 440, 510, 496)


layout()


def fit(uv, isl, keep_aspect=False):
    u0, v0, u1, v1 = ISL[isl]
    lo, hi = uv.min(0), uv.max(0)
    span = np.maximum(hi - lo, 1e-9)
    t = (uv - lo) / span
    if keep_aspect:
        s = min((u1 - u0) / span[0], (v1 - v0) / span[1])
        t = (uv - lo) * s
        off = np.array([(u1 - u0) - span[0] * s, (v1 - v0) - span[1] * s]) * 0.5
        return np.array([u0, v0]) + off + t
    return np.array([u0, v0]) + t * [u1 - u0, v1 - v0]


UV_C = np.array([0.0, 2.75, -0.15])


def skin_uv_raw(p):
    q = p - UV_C
    phi = np.arctan2(q[:, 0], -q[:, 2]) / math.pi           # -1..1, 0 = front
    lam = np.degrees(np.arctan2(q[:, 1], np.hypot(q[:, 0], q[:, 2])))
    g = phi * (1.5 - 0.5 * np.abs(phi))                      # widen the face, squeeze the back
    u = 0.5 + 0.5 * g
    vv = (90.0 - lam) / 170.0
    return np.stack([u, vv], 1)


# -------------------------------------------------------------------------------------- the skin mesh
def build_skin():
    lo, hi = (-1.2, 1.25, -1.36), (1.2, 4.12, 1.12)
    V, Q = mk.surface_nets(head_sdf, lo, hi, 0.013)
    V = mk.project(head_sdf, V, 3)
    T = mk.quads_to_tris(Q, V, head_sdf)
    print("dense", len(V), len(T))
    # regions: 0 face, 1 coarse (scalp, neck, mouth wall), 2 lips/nostrils, 3 eye rims
    def regions(V):
        return detail_regions(V, classify(V, mk.normals_of(head_sdf, V), interior_mask(V)))
    # target vertex counts from each region's area and edge length (~1.15 * area / e^2 for a triangle mesh)
    region = regions(V)
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    ar = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    rarea = np.bincount(region[T[:, 0]], weights=ar, minlength=5)
    want = [int(1.15 * rarea[r] / e ** 2) for r, e in enumerate(EDGE)]
    print("  region areas", np.round(rarea, 3), "targets", want)
    def level(rids, e):    # total count for these regions all meshed at edge e
        return ("count", int(sum(1.15 * rarea[r] / e ** 2 for r in rids)), rids)
    for rids, ratio in [({0, 1, 2, 3, 4}, level({0, 1, 2, 3, 4}, EDGE[2])),
                        ({0, 1, 3, 4}, level({0, 1, 3, 4}, EDGE[3])),
                        ({0, 1, 4}, level({0, 1, 4}, EDGE[0])),
                        ({1, 4}, level({1, 4}, EDGE[1])),
                        ({4}, level({4}, EDGE[4]))]:
        for _ in range(4):
            region = regions(V)
            ref = list(ratio[2])
            have = np.isin(region, ref).sum()
            if have <= ratio[1] * 1.08:
                break
            V, T, _ = mk.bl_decimate_regions(V, T, region, [(rids, ratio)])
        print("  pass", sorted(rids), len(V), np.bincount(regions(V), minlength=5))
    for r in (2, 3, 0, 1):
        for _ in range(3):
            region = regions(V)
            if (region == r).sum() <= want[r] * 1.1:
                break
            V, T, _ = mk.bl_decimate_regions(V, T, region, [({r}, ("count", want[r], {r}))])
    region = regions(V)
    print("  final", np.bincount(region, minlength=5), "want", want)
    pinned = region == 2
    if not os.environ.get("NORELAX"):
        free = ~pinned
        V[free] = mk.project(head_sdf, V[free], 3)
        V = mk.relax(V, T, head_sdf, iters=10, lam=0.5, pinned=pinned)
    T = mk.fix_winding(V, T, head_sdf)
    print("skin", len(V), len(T), "edge", mk.edge_len_stats(V, T))
    return V, T


def split_skin(V, T):
    """Tags, mouth-interior seam split, back seam split, UVs. Returns per-vertex arrays."""
    N = mk.normals_of(head_sdf, V)
    cen = (V[T[:, 0]] + V[T[:, 1]] + V[T[:, 2]]) / 3
    f_in = interior_mask(cen)
    # vertices used by interior faces and by exterior faces get a twin (same position/normal/weights)
    used_in = np.zeros(len(V), bool)
    used_out = np.zeros(len(V), bool)
    used_in[T[f_in].ravel()] = True
    used_out[T[~f_in].ravel()] = True
    both = np.where(used_in & used_out)[0]
    twin = -np.ones(len(V), np.int64)
    twin[both] = len(V) + np.arange(len(both))
    V2 = np.concatenate([V, V[both]])
    N2 = np.concatenate([N, N[both]])
    inside = np.zeros(len(V2), bool)
    inside[len(V):] = True
    inside[:len(V)][used_in & ~used_out] = True
    Ti = T.copy()
    m = f_in[:, None] & (twin[T] >= 0)
    Ti[m] = twin[T][m]
    T = Ti
    tag = classify(V2, N2, inside)
    # UVs: outer skin by central projection, mouth wall as a tunnel seen from the front (rim outside, throat in the middle)
    # the lips' roll takes the texels between the lips, running to the line where they meet the deeper it goes (by plain
    # projection it folded back over the lip and the cheek beside it: flecks of skin and stripes in an open mouth)
    front = V2.copy()
    line, zm = MOUTH_Y + 0.25 * V2[:, 0] ** 2, V2[:, 2] - 0.55 * V2[:, 0] ** 2
    roll = (np.abs(V2[:, 0]) < 0.4) & (np.abs(V2[:, 1] - line) < 0.12) & (V2[:, 2] < -0.7)
    front[roll, 1] = (line + (V2[:, 1] - line) * np.clip((-0.93 - zm) / 0.09, 0, 1))[roll]
    front[roll, 2] = np.minimum(V2[roll, 2], 0.55 * V2[roll, 0] ** 2 - 1.04)
    uv = skin_uv_raw(front)
    # back seam: faces straddling u=0/1 get twins on the low side
    skin_f = ~inside[T].any(1)
    us = uv[T, 0]
    wrap = skin_f & (us.min(1) < 0.2) & (us.max(1) > 0.8)          # straddles the back seam
    low = wrap[:, None] & (us < 0.5)
    need = np.unique(T[low])
    tw2 = -np.ones(len(V2), np.int64)
    tw2[need] = len(V2) + np.arange(len(need))
    V2 = np.concatenate([V2, V2[need]])
    N2 = np.concatenate([N2, N2[need]])
    tag = np.concatenate([tag, tag[need]])
    inside = np.concatenate([inside, inside[need]])
    uv = np.concatenate([uv, uv[need] + [1.0, 0.0]])
    T[low] = tw2[T[low]]
    src = np.concatenate([np.arange(len(V)), both, np.concatenate([np.arange(len(V)), both])[need]])
    skin_uv = uv[~inside]
    uv_out = np.zeros((len(V2), 2))
    skin_uv[:, 0] = np.clip(skin_uv[:, 0], 0.0, 1.0)      # back-seam twins past u=1 clamp (hair only there)
    u_lo, u_hi = 0.0, 1.0                                   # fixed: front of the face stays centred
    v_lo, v_hi = skin_uv[:, 1].min(), skin_uv[:, 1].max()
    u0, v0, u1, v1 = ISL["skin"]
    uv_out[~inside] = np.stack([u0 + (skin_uv[:, 0] - u_lo) / (u_hi - u_lo) * (u1 - u0),
                                v0 + (skin_uv[:, 1] - v_lo) / (v_hi - v_lo) * (v1 - v0)], 1)
    mp = V2[inside]
    ax_ = mp[:, :2] - [0, 2.45]
    rho = np.hypot(ax_[:, 0], ax_[:, 1])
    depth = np.clip((mp[:, 2] + 0.95) / 0.95, 0, 1)
    ring = 0.8 * (1 - depth) + 0.2 * np.minimum(rho / 0.36, 1)
    uv_out[inside] = fit(ax_ * [1, -1] * (ring / np.maximum(rho, 1e-6))[:, None], "mouth")
    print("seam twins: mouth", len(both), "back", len(need))
    return V2, N2, T, tag, inside, uv_out


# -------------------------------------------------------------------------------------- rigid shells
def grid_tris(rows, cols, start=0, close=False):
    t = []
    cc = cols if close else cols - 1
    for r in range(rows - 1):
        for c in range(cc):
            a = start + r * cols + c
            b = start + r * cols + (c + 1) % cols
            t += [(a, a + cols, b), (b, a + cols, b + cols)]
    return t


def eyeball(c, side):
    """Rings around the forward axis; boundary rings doubled so pupil/iris/white stay crisp."""
    seg = 16
    psi_p, psi_i = 15.0, 27.0
    rings = [(5, "pupil"), (psi_p, "pupil"), (psi_p, "eye"), (21, "eye"), (psi_i, "eye"), (psi_i, "eyewhite"),
             (44, "eyewhite"), (64, "eyewhite"), (84, "eyewhite"), (108, "eyewhite"), (135, "eyewhite")]
    P, tags = [], []
    a = np.arange(seg) / seg * 2 * math.pi
    stretch = 1 / np.sqrt(np.cos(a) ** 2 + (np.sin(a) / 1.15) ** 2)
    P.append([0, 0, -1])
    tags.append("pupil")
    for psi, tg in rings:
        k = stretch if psi <= psi_i else 1.0 + (stretch - 1) * max(0, 1 - (psi - psi_i) / 20)
        ps = np.radians(psi * k)
        for j in range(seg):
            P.append([math.sin(ps[j]) * math.cos(a[j]), math.sin(ps[j]) * math.sin(a[j]), -math.cos(ps[j])])
            tags.append(tg)
    P = np.array(P)     # open at the back (hidden in the socket): a back cap would smear across the UV island
    T = [(0, 1 + (j + 1) % seg, 1 + j) for j in range(seg)]
    for r in range(len(rings) - 1):
        if rings[r][0] == rings[r + 1][0]:
            continue                     # doubled ring: no faces between the twins
        for j in range(seg):
            a0 = 1 + r * seg + j
            b0 = 1 + r * seg + (j + 1) % seg
            T += [(a0, b0, a0 + seg), (b0, b0 + seg, a0 + seg)]
    T = orient(P, np.array(T), np.zeros(3))
    n = P.copy()
    pos = c + P * EYE_R_BALL
    # azimuthal UV around the front
    psi = np.arccos(np.clip(-P[:, 2], -1, 1))
    ang = np.arctan2(P[:, 1], P[:, 0])
    rr = (psi / psi.max()) ** 0.75          # front of the eye gets most of the island
    uv = np.stack([rr * np.cos(ang), -rr * np.sin(ang)], 1)
    return pos, n, T, [TI[t] for t in tags], fit(uv, "eye" + side, True)


def lid(c, upper, side):
    """Spherical lid shell that rotates about X through the eye centre. Edge at the rest angle."""
    cols = 11
    beta = np.radians(np.linspace(-80, 80, cols))
    if upper:
        ro, ri, e = 0.284, 0.271, LID_UP_EDGE
        outer = [e + d for d in (0, 5, 14, 30, 52, 78, 108, 140)]   # <= 32 deg steps: chords stay off the eyeball
        inner = [e + d for d in (0, 30)]
        rim = e - 2.5
    else:
        ro, ri, e = 0.268, 0.2585, LID_LO_EDGE
        outer = [e - d for d in (0, 5, 14, 30, 52, 78, 108, 135)]
        inner = [e - d for d in (0, 30)]
        rim = e + 2.5
    rows = [(ro, a) for a in outer[::-1]] + [((ro + ri) / 2 + 0.003, rim)] + [(ri, a) for a in inner]
    P, Nn = [], []
    for r, al in rows:
        al = math.radians(al)
        for b in beta:
            d = np.array([math.sin(b), math.cos(b) * math.sin(al), -math.cos(b) * math.cos(al)])
            P.append(c + r * d)
            Nn.append(d)
    P, Nn = np.array(P), np.array(Nn)
    nrow = len(rows)
    # inner surface normals point inward; rim row normal points toward the edge direction
    k = len(outer)
    Nn[(k + 1) * cols:] *= -1
    for j in range(cols):
        al = math.radians(rim)
        b = beta[j]
        tdir = np.array([0, math.cos(al), math.sin(al)]) * (-1 if upper else 1)
        Nn[k * cols + j] = tdir
    T = np.array(grid_tris(nrow, cols))
    T = orient(P, T, c, outward=None, normals=Nn)
    uv = np.stack([np.tile(np.arange(cols), nrow), np.repeat(np.arange(nrow), cols)], 1).astype(float)
    return P, Nn, T, [TI["lid"]] * len(P), fit(uv, ("lidU" if upper else "lidL") + side)


def orient(P, T, c, outward=True, normals=None):
    a, b, cc = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    fn = np.cross(b - a, cc - a)
    if normals is not None:
        ref = normals[T].sum(1)
    else:
        ref = (a + b + cc) / 3 - c
    bad = (fn * ref).sum(1) < 0
    T = T.copy()
    T[bad] = T[bad][:, [0, 2, 1]]
    return T


def superellipsoid(c, r, nu=8, nv=6, e=0.5, taper=None):
    P, Nn = [], []
    for i in range(nv + 1):
        th = -math.pi / 2 + math.pi * i / nv
        for j in range(nu):
            ph = 2 * math.pi * j / nu
            def sp(w, m):
                return np.sign(w) * abs(w) ** m
            x = sp(math.cos(th), e) * sp(math.cos(ph), e)
            y = sp(math.sin(th), e)
            z = sp(math.cos(th), e) * sp(math.sin(ph), e)
            s = 1.0 if taper is None else taper(y)
            P.append([c[0] + r[0] * x * s, c[1] + r[1] * y, c[2] + r[2] * z * s])
    P = np.array(P)
    T = np.array(grid_tris(nv + 1, nu, close=True))
    # weld poles
    P, T = weld(P, T)
    T = orient(P, T, np.asarray(c))
    T = T[np.array([len(set(t)) == 3 for t in T])]
    Nn = vertex_normals(P, T)
    return P, Nn, T


def weld(P, T, eps=1e-7):
    key = np.round(P / eps).astype(np.int64)
    _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return P[idx], inv.ravel()[T]


def vertex_normals(P, T):
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    fn = np.cross(b - a, c - a)
    n = np.zeros_like(P)
    for k in range(3):
        np.add.at(n, T[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def teeth():
    """Six upper (head) and six lower (jaw) chunky teeth on the rig's arch; fixed so uppers sit above lowers."""
    parts = []
    xs = [-0.32, -0.19, -0.065, 0.065, 0.19, 0.32]
    zs = [-0.8139, -0.8438, -0.8581, -0.8581, -0.8438, -0.8139]
    for row, (yc, ry, dz, bone) in enumerate([(2.572, 0.095, 0.0, "Head"), (2.386, 0.09, 0.018, "Jaw")]):
        for k in range(6):
            n = row * 6 + k + 1
            c = (xs[k], yc + 0.25 * xs[k] ** 2, zs[k] + dz + 0.035)
            ang = math.atan2(xs[k], 0.75)
            P, Nn, T = superellipsoid((0, 0, 0), (0.063, ry, 0.042), 6, 5, 0.35)
            # face outward along the arch
            ca, sa = math.cos(ang), math.sin(ang)
            R = np.array([[ca, 0, -sa], [0, 1, 0], [sa, 0, ca]])
            P = P @ R.T + c
            Nn = Nn @ R.T
            uv = fit(np.stack([np.arctan2(P[:, 0] - c[0], -(P[:, 2] - c[2])), -(P[:, 1] - c[1])], 1), "tooth%d" % n)
            parts.append((P, Nn, T, [TI["tooth%02d" % n]] * len(P), uv, bone, n))
    return parts


def tongue():
    f1 = ellipsoid((0, 2.31, -0.38), (0.25, 0.075, 0.22))
    f2 = ellipsoid((0, 2.33, -0.6), (0.2, 0.065, 0.15))
    groove = capsule((0, 2.4, -0.25), (0, 2.4, -0.68), 0.035)
    def f(p):
        return smax(smin(f1(p), f2(p), 0.08), -groove(p), 0.03)
    V, Q = mk.surface_nets(f, (-0.3, 2.15, -0.8), (0.3, 2.45, -0.1), 0.012)
    V = mk.project(f, V, 3)
    T = mk.quads_to_tris(Q, V, f)
    V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [({0}, 110 / len(V))])
    V = mk.relax(mk.project(f, V, 3), T, f, 6)
    T = mk.fix_winding(V, T, f)
    return V, mk.normals_of(f, V), T, f


def ear(side):
    s = -1 if side == "L" else 1
    c = np.array([1.02 * s, 3.0, 0.1])
    rot = math.radians(-12 * s)       # top tips outward
    def local(p):
        q = p - c
        x, y = q[:, 0] * math.cos(rot) + q[:, 1] * math.sin(rot), -q[:, 0] * math.sin(rot) + q[:, 1] * math.cos(rot)
        return np.stack([x, y, q[:, 2]], 1)
    outer = ellipsoid((0, 0, 0), (0.11, 0.27, 0.19))
    dish = ellipsoid((0.085 * s, 0.01, -0.025), (0.07, 0.175, 0.105))
    stalk = capsule((-0.12 * s, -0.02, 0.0), (0.0, 0.0, 0.0), 0.12, 0.08)
    def f(p):
        q = local(p)
        d = smin(outer(q), stalk(q), 0.05)
        return smax(d, -dish(q), 0.035)
    lo = c - [0.3, 0.35, 0.3]
    hi = c + [0.3, 0.35, 0.3]
    V, Q = mk.surface_nets(f, lo, hi, 0.01)
    V = mk.project(f, V, 3)
    T = mk.quads_to_tris(Q, V, f)
    # drop the part buried in the skull
    keep = (head_sdf(V) > -0.04)
    T = T[keep[T].all(1)]
    V, T = mk.compact(V, T)
    V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [({0}, 130 / len(V))])
    V = mk.relax(mk.project(f, V, 3), T, f, 4)
    T = mk.fix_winding(V, T, f)
    return V, mk.normals_of(f, V), T, f


def brow(side):
    """Chunky brow sausage swept along the forehead surface (so the ends hug the skin)."""
    s = -1 if side == "L" else 1
    c = BPOS["Brow" + side]
    n = 11
    t = np.linspace(-1, 1, n)
    xs = c[0] + s * 0.25 * t
    ys = c[1] + 0.035 * (1 - t * t) + 0.012 * t * s
    pts = np.stack([xs, ys, np.full(n, -1.5)], 1)
    # drop each spine point onto the forehead along +Z
    for _ in range(40):
        d = head_sdf(pts)
        pts[:, 2] += np.clip(d, -0.05, 0.05)
    nrm = mk.normals_of(head_sdf, pts)
    pts = pts + nrm * 0.02
    rad_w = 0.08 * (1.0 - 0.45 * t * t) + 0.012 * (1 - np.abs(t))
    ring = 8
    P, Nn = [], []
    for i in range(n):
        tg = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        tg /= np.linalg.norm(tg)
        nn = nrm[i] - (nrm[i] @ tg) * tg
        nn /= np.linalg.norm(nn)
        bn = np.cross(tg, nn)
        for j in range(ring):
            a = 2 * math.pi * j / ring
            d = nn * math.cos(a) * 0.75 + bn * math.sin(a)
            P.append(pts[i] + d * rad_w[i])
            Nn.append(nn * math.cos(a) + bn * math.sin(a))
    P, Nn = np.array(P), np.array(Nn)
    T = grid_tris(n, ring, close=True)
    P = np.concatenate([P, pts[[0]] - (pts[1] - pts[0]) * 0.5, pts[[-1]] + (pts[-1] - pts[-2]) * 0.5])
    Nn = np.concatenate([Nn, [(pts[0] - pts[1]) / np.linalg.norm(pts[0] - pts[1])],
                         [(pts[-1] - pts[-2]) / np.linalg.norm(pts[-1] - pts[-2])]])
    a, b = len(P) - 2, len(P) - 1
    T += [(a, j, (j + 1) % ring) for j in range(ring)]
    T += [(b, (n - 1) * ring + (j + 1) % ring, (n - 1) * ring + j) for j in range(ring)]
    T = orient(P, np.array(T), None, normals=Nn)
    Nn = vertex_normals(P, T)
    uv = fit(np.stack([np.repeat(np.arange(n + 0.0), ring).tolist() + [-0.5, n - 0.5],
                       np.tile(np.arange(ring + 0.0), n).tolist() + [ring / 2, ring / 2]], 1), "brow" + side)
    return P, Nn, T, uv


def collar():
    R, r = 0.47, 0.085
    seg, ring = 22, 5
    P, Nn = [], []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ca, sa = math.cos(a), math.sin(a)
        for j in range(ring):
            b = 2 * math.pi * j / ring
            d = np.array([ca * math.cos(b), math.sin(b) * 0.75, sa * math.cos(b)])
            P.append([ca * (R + r * math.cos(b)) * 1.0, 1.5 + r * 0.75 * math.sin(b), 0.06 + sa * (R + r * math.cos(b))])
            Nn.append(d / np.linalg.norm(d))
    P, Nn = np.array(P), np.array(Nn)
    T = []
    for i in range(seg):
        for j in range(ring):
            a0 = i * ring + j
            b0 = i * ring + (j + 1) % ring
            a1 = ((i + 1) % seg) * ring + j
            b1 = ((i + 1) % seg) * ring + (j + 1) % ring
            T += [(a0, a1, b0), (b0, a1, b1)]
    T = orient(P, np.array(T), None, normals=Nn)
    uv = fit(np.stack([np.repeat(np.arange(seg + 0.0), ring), np.tile(np.arange(ring + 0.0), seg)], 1), "collar")
    return P, Nn, T, uv


def cape():
    torso = ellipsoid((0, 0.72, 0.08), (1.42, 0.8, 0.82))
    shL = ellipsoid((-0.92, 1.02, 0.08), (0.6, 0.44, 0.6))
    shR = ellipsoid((0.92, 1.02, 0.08), (0.6, 0.44, 0.6))
    def f(p):
        d = smin(torso(p), np.minimum(shL(p), shR(p)), 0.25)
        phi = np.arctan2(p[:, 0], -(p[:, 2] - 0.08))
        fold = 0.022 * smoothstep(1.05, 0.15, p[:, 1]) * np.sin(13 * phi)
        d = d + fold
        return np.maximum(d, 0.0 - p[:, 1])
    V, Q = mk.surface_nets(f, (-1.6, -0.05, -0.85), (1.6, 1.6, 1.0), 0.025)
    V = mk.project(f, V, 3)
    T = mk.quads_to_tris(Q, V, f)
    V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [({0}, 420 / len(V))])
    V = mk.relax(mk.project(f, V, 3), T, f, 6)
    T = mk.fix_winding(V, T, f)
    return V, mk.normals_of(f, V), T, f


# --------------------------------------------------------------------------------------------- main
def main():
    os.makedirs(SCRATCH, exist_ok=True)
    nb = len(BONE_NAMES)
    out = {"P": [], "N": [], "UV": [], "tag": [], "col": [], "W": [], "T": []}
    base = 0

    def add(P, Nn, T, tags, uv, cols, W):
        nonlocal base
        Nn = mk.smooth_normals(P, np.asarray(T))   # mesh normals shade smoother than the SDF gradient
        out["P"].append(P)
        out["N"].append(Nn)
        out["UV"].append(uv)
        out["tag"].append(np.asarray(tags))
        out["col"].append(np.asarray(cols))
        out["W"].append(W)
        out["T"].append(np.asarray(T) + base)
        base += len(P)

    def rigid(nv, bone):
        W = np.zeros((nv, nb))
        W[:, BI[bone]] = 1
        return W

    # skin
    V, T = build_skin()
    V, Nn, T, tag, inside, uv = split_skin(V, T)
    W = skin_weights(V)
    col = np.full(len(V), CI["skin"])
    col[tag == TI["lip"]] = CI["lips"]
    col[tag == TI["mouth"]] = CI["mouth"]
    add(V, Nn, T, tag, uv, col, W)
    counts = {t: int((tag == TI[t]).sum()) for t in ("face", "nose", "lip", "scalp", "neck", "mouth")}
    print("skin tags", counts, "face cells", counts["face"] + counts["nose"] + counts["lip"])

    for side, c in (("L", EYE_L), ("R", EYE_R)):
        P, Nn, T, tg, uv = eyeball(c, side)
        col = [CI["pupil"] if t in (TI["pupil"], TI["eye"]) else CI["eye_white"] for t in tg]
        add(P, Nn, T, tg, uv, col, rigid(len(P), "Eye" + side))
        for upper in (True, False):
            P, Nn, T, tg, uv = lid(c, upper, side)
            add(P, Nn, T, tg, uv, [CI["skin"]] * len(P), rigid(len(P), ("LidUpper" if upper else "LidLower") + side))
        P, Nn, T, uv = brow(side)
        add(P, Nn, T, [TI["brow"]] * len(P), uv, [CI["brow"]] * len(P), rigid(len(P), "Brow" + side))
        P, Nn, T, f = ear(side)
        s = -1 if side == "L" else 1
        W = np.zeros((len(P), nb))
        base_w = smoothstep(0.97, 0.9, np.abs(P[:, 0]))       # buried root stays with the skull
        W[:, BI["Head"]] = base_w
        W[:, BI["Ear" + side]] = 1 - base_w
        inner = (P[:, 0] * s > 1.03) & (Nn[:, 0] * s < 0.2)
        uv = fit(np.stack([P[:, 2] * s, -P[:, 1]], 1), "ear" + side)
        add(P, Nn, T, [TI["ear"]] * len(P), uv, np.where(inner, CI["skin_shade"], CI["skin"]), W)

    for P, Nn, T, tg, uv, bone, n in teeth():
        add(P, Nn, T, tg, uv, [CI["teeth"]] * len(P), rigid(len(P), bone))

    P, Nn, T, f = tongue()
    W = np.zeros((len(P), nb))
    t2 = smoothstep(-0.42, -0.56, P[:, 2])
    root = smoothstep(-0.3, -0.18, P[:, 2])
    W[:, BI["Tongue2"]] = t2
    W[:, BI["Tongue1"]] = (1 - t2) * (1 - root)
    W[:, BI["Jaw"]] = (1 - t2) * root
    add(P, Nn, T, [TI["tongue"]] * len(P), fit(np.stack([P[:, 0], P[:, 2]], 1), "tongue"), [CI["tongue"]] * len(P), W)

    P, Nn, T, uv = collar()
    add(P, Nn, T, [TI["collar"]] * len(P), uv, [CI["collar"]] * len(P), rigid(len(P), "Chest"))

    P, Nn, T, f = cape()
    W = np.zeros((len(P), nb))
    ch = smoothstep(0.15, 0.75, P[:, 1])
    W[:, BI["Root"]] = 1 - ch
    W[:, BI["Chest"]] = ch
    phi = np.arctan2(P[:, 0], -(P[:, 2] - 0.08))
    uv = fit(np.stack([phi, -P[:, 1]], 1), "cape")
    add(P, Nn, T, [TI["torso"]] * len(P), uv, [CI["cape"]] * len(P), W)

    P = np.concatenate(out["P"])
    Nn = np.concatenate(out["N"])
    UV = np.concatenate(out["UV"])
    tag = np.concatenate(out["tag"])
    col = np.concatenate(out["col"])
    W = np.concatenate(out["W"])
    T = np.concatenate(out["T"])
    a_, b_, c_ = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    T = T[np.linalg.norm(np.cross(b_ - a_, c_ - a_), axis=1) > 1e-9]     # drop collapsed slivers
    ids, w = mk.top4(W, BONE_NAMES)
    print("TOTAL verts", len(P), "tris", len(T))
    np.savez(os.path.join(SCRATCH, "head.npz"), P=P, N=Nn, UV=UV, tag=tag, col=col, ids=ids, w=w, T=T)

    mesh = {
        "positions": P, "normals": Nn, "uvs": UV, "color": col, "tag": tag, "skin_ids": ids, "skin_w": w, "tris": T,
        "bones": [(b["name"], b["parent"], b["head"]) for b in BONES], "tags": TAGS,
        "colors": [mk.PALETTE[c] for c in COLS],
    }
    size, chunks = mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), "HeadData", mesh,
                                 "build_head.py")
    print("HeadData bytes", size, "chunks", chunks)

    if RENDER:
        rgb = np.array([mk.hex_rgb(mk.PALETTE[COLS[c]]) for c in col]) / 255.0
        rgb = rgb ** 2.2
        if os.environ.get("GRAY"):
            rgb = np.where((tag == TI["mouth"])[:, None], [0.2, 0.6, 0.2], [0.6, 0.6, 0.6])
        cx = (0, 2.25, 0)
        views = [("front", (0, 2.25, -12)), ("side", (12, 2.25, 0)), ("threequarter", (7.5, 3.2, -9)),
                 ("back", (0, 2.6, 12)), ("mouth", (2, 2.6, -12), (0, 2.6, -0.9), 1.4),
                 ("eye", (-1.5, 3.3, -12), (-0.36, 3.0, -0.9), 1.0)]
        mk.bl_render([(P, T, rgb)], os.path.join(SCRATCH, "head"), views, ortho_scale=4.8, look=cx)


main()
