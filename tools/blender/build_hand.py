"""Right glove hand generator (left = X mirror in Hands.luau).

    blender --background --factory-startup --python tools/blender/build_hand.py [-- --render]

Writes src/shared/meshes/HandData.luau. Glove = one SDF (palm, wrist, thumb, three chunky fingers; fingers are
hard-unioned with each other and smooth-unioned into the palm), decimated and relaxed back onto the SDF.
The coral cuff is a separate closed shell on Forearm. Origin at the wrist, fingers -Z, palm -Y (rig.json hand_R).
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
from meshkit import ellipsoid, capsule, smin, smax, smoothstep

RENDER = "--render" in sys.argv
SCRATCH = os.environ.get("MESH_SCRATCH", os.path.join(mk.ROOT, "tools", "blender", "_out"))

A = mk.RIG["assets"]["hand_R"]
BONES = A["bones"]
NAMES = [b["name"] for b in BONES]
BI = {n: i for i, n in enumerate(NAMES)}
HEAD = {b["name"]: np.array(b["head"], float) for b in BONES}
TAIL = {b["name"]: np.array(b["tail"], float) for b in BONES}
CHAINS = {
    "Thumb": (["Thumb1", "Thumb2", "Thumb3"], [0.125, 0.11, 0.1]),
    "Index": (["Index1", "Index2", "Index3"], [0.1, 0.097, 0.094]),
    "Middle": (["Middle1", "Middle2", "Middle3"], [0.1, 0.097, 0.094]),
    "Ring": (["Ring1", "Ring2", "Ring3"], [0.098, 0.095, 0.092]),
}
TIP_PAD = 0.035          # fingertip extends past the last bone tail

TAGS = ["glove", "cuff"]
COLS = ["glove", "cuff", "outline"]

palm = ellipsoid((0, 0.0, -0.3), (0.33, 0.135, 0.27))
palm_back = ellipsoid((0, 0.03, -0.27), (0.3, 0.12, 0.24))       # slight dome on the back of the hand
wrist = capsule((0, 0, -0.12), (0, 0, 0.2), 0.165, 0.18)


def chain_sdf(name):
    bones, radii = CHAINS[name]
    caps = []
    for k, b in enumerate(bones):
        a = HEAD[b]
        t = TAIL[b]
        if k == len(bones) - 1:
            t = t + (t - a) / np.linalg.norm(t - a) * TIP_PAD
        r1 = radii[k + 1] if k + 1 < len(radii) else radii[k] * 0.96
        caps.append(capsule(a, t, radii[k], r1))
    def f(p):
        d = caps[0](p)
        for c in caps[1:]:
            d = smin(d, c(p), 0.015)
        return d
    return f


FINGERS = {n: chain_sdf(n) for n in CHAINS}


def glove_sdf(p):
    base = smin(smin(palm(p), palm_back(p), 0.05), wrist(p), 0.12)
    d = None
    for name, f in FINGERS.items():
        k = 0.09 if name == "Thumb" else 0.05
        g = smin(base, f(p), k)
        d = g if d is None else np.minimum(d, g)
    return d


def cuff_sdf(p):
    q = p - np.array([0, 0, 0.2])
    rad = 0.255 + 0.06 * smoothstep(-0.1, 0.1, q[:, 2])           # bell: wider toward the arm
    e = np.sqrt((q[:, 0] / 1.0) ** 2 + (q[:, 1] / 0.9) ** 2)
    side = e - rad
    cap = np.abs(q[:, 2]) - 0.1
    d = np.minimum(np.maximum(side, cap), 0.0) + np.linalg.norm(np.stack([np.maximum(side, 0), np.maximum(cap, 0)], 1), axis=1)
    d = d - 0.045                                                  # rounded rubber edges
    dish = ellipsoid((0, 0, 0.36), (0.22, 0.2, 0.08))
    return smax(d, -dish(p), 0.04)


def mesh_of(f, lo, hi, h, target):
    V, Q = mk.surface_nets(f, lo, hi, h)
    V = mk.project(f, V, 3)
    T = mk.quads_to_tris(Q, V, f)
    V, T, _ = mk.bl_decimate_regions(V, T, np.zeros(len(V), int), [({0}, ("count", target, {0}))])
    V = mk.relax(mk.project(f, V, 3), T, f, 8)
    T = mk.fix_winding(V, T, f)
    return V, T


def chain_param(p, bones):
    """Arc-length position along a bone chain (s=0 at the first head) and segment lengths."""
    pts = [HEAD[bones[0]]] + [TAIL[b] for b in bones]
    seglen = [np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(bones))]
    best_d = np.full(len(p), np.inf)
    s = np.zeros(len(p))
    acc = 0.0
    for i in range(len(bones)):
        a, b = pts[i], pts[i + 1]
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), -0.6 if i == 0 else 0.0, 1.0 if i < len(bones) - 1 else 2.0)
        d = np.linalg.norm(p - (a + t[:, None] * ab), axis=1)
        m = d < best_d
        best_d[m] = d[m]
        s[m] = acc + t[m] * seglen[i]
        acc += seglen[i]
    return s, np.cumsum(seglen)


def glove_weights(p):
    N = len(p)
    W = np.zeros((N, len(NAMES)))
    base = smin(smin(palm(p), palm_back(p), 0.05), wrist(p), 0.12)
    dist = np.stack([FINGERS[n](p) for n in CHAINS], 1)
    near = np.argmin(dist, 1)
    names = list(CHAINS)
    # base weights: Forearm (inside the cuff) -> Wrist -> Palm, by z
    z = p[:, 2]
    fore = smoothstep(0.04, 0.14, z)
    wr = smoothstep(-0.2, -0.06, z) * (1 - fore)
    pa = 1 - fore - wr
    for i, n in enumerate(names):
        bones, _ = CHAINS[n]
        m = near == i
        s, ends = chain_param(p[m], bones)
        # how far out of the palm along this finger: palm -> segment 1 blend around the knuckle
        knuckle = 0.1 if n == "Thumb" else 0.06
        fw = smoothstep(knuckle - 0.07, knuckle + 0.05, s)
        fw *= smoothstep(0.02, -0.03, dist[m, i] - base[m])     # only where the finger, not the palm, is nearest
        j = 0.035                                                # blend half-width at the finger joints
        w1 = 1 - smoothstep(ends[0] - j, ends[0] + j, s)
        w2 = smoothstep(ends[0] - j, ends[0] + j, s) * (1 - smoothstep(ends[1] - j, ends[1] + j, s))
        w3 = smoothstep(ends[1] - j, ends[1] + j, s)
        rest = 1 - fw
        rows = np.where(m)[0]
        W[rows, BI["Forearm"]] = fore[m] * rest
        W[rows, BI["Wrist"]] = wr[m] * rest
        W[rows, BI["Palm"]] = pa[m] * rest
        W[rows, BI[bones[0]]] = fw * w1
        W[rows, BI[bones[1]]] = fw * w2
        W[rows, BI[bones[2]]] = fw * w3
    return W


def main():
    os.makedirs(SCRATCH, exist_ok=True)
    Vg, Tg = mesh_of(glove_sdf, (-0.74, -0.26, -1.16), (0.48, 0.26, 0.24), 0.0075, 1650)
    Vc, Tc = mesh_of(cuff_sdf, (-0.42, -0.4, 0.0), (0.42, 0.4, 0.4), 0.01, 330)
    print("glove", len(Vg), len(Tg), mk.edge_len_stats(Vg, Tg), "cuff", len(Vc), len(Tc))
    Wg = glove_weights(Vg)
    Wc = np.zeros((len(Vc), len(NAMES)))
    Wc[:, BI["Forearm"]] = 1
    P = np.concatenate([Vg, Vc])
    T = np.concatenate([Tg, Tc + len(Vg)])
    N = np.concatenate([mk.smooth_normals(Vg, Tg), mk.smooth_normals(Vc, Tc)])
    tag = np.concatenate([np.zeros(len(Vg), int), np.ones(len(Vc), int)])
    col = tag.copy()
    W = np.concatenate([Wg, Wc])
    ids, w = mk.top4(W, NAMES)
    # UVs: glove top-down in the left 3/4, cuff front view in the right 1/4 (hands are not painted)
    def box(uv, u0, v0, u1, v1):
        lo, hi = uv.min(0), uv.max(0)
        return np.array([u0, v0]) + (uv - lo) / (hi - lo) * [u1 - u0, v1 - v0]
    UV = np.concatenate([box(np.stack([Vg[:, 0], Vg[:, 2]], 1), 0.01, 0.01, 0.74, 0.99),
                         box(np.stack([Vc[:, 0], -Vc[:, 1]], 1), 0.76, 0.01, 0.99, 0.5)])
    print("TOTAL verts", len(P), "tris", len(T))
    np.savez(os.path.join(SCRATCH, "hand.npz"), P=P, N=N, T=T, ids=ids, w=w, tag=tag)
    mesh = {
        "positions": P, "normals": N, "uvs": UV, "color": col, "tag": tag, "skin_ids": ids, "skin_w": w, "tris": T,
        "bones": [(b["name"], b["parent"], b["head"]) for b in BONES], "tags": TAGS,
        "colors": [mk.PALETTE[c] for c in COLS],
    }
    size, chunks = mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), "HandData", mesh, "build_hand.py")
    print("HandData bytes", size, "chunks", chunks)
    if RENDER:
        rgb = (np.array([mk.hex_rgb(mk.PALETTE[COLS[c]]) for c in col]) / 255.0) ** 2.2
        views = [("top", (0, 6, -0.35), (0, 0, -0.35)), ("palm", (0, -6, -0.35), (0, 0, -0.35)),
                 ("thumb", (-6, 0.3, -0.35), (0, 0, -0.35)), ("fp", (0.9, 1.6, 2.2), (0, 0, -0.4))]
        mk.bl_render([(P, T, rgb)], os.path.join(SCRATCH, "hand"), views, ortho_scale=1.7, look=(0, 0, -0.35))


main()
