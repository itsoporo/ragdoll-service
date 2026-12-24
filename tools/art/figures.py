"""What the catalogue pictures share: customers with drawn hair, gloves, the game's chairs and decorations, sparkles. Inside Blender."""
import math, os, pickle, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scene import Geo, hexc, raycaster, rot              # noqa: E402
from propkit import smooth_path, unit                    # noqa: E402

PI = math.pi
CAST = pickle.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "_out", "cast.pkl"), "rb"))
HAIR = {k: h["hair"] for k, h in CAST["heads"].items()}
MID = np.array([0, 3.0, 0.05])                            # middle of the skull


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def fine(P, N, UV, T, tex, k):
    """Cuts every triangle into k x k so that its corners can carry the picture `tex`. Returns P, N, C, T, source triangle."""
    grid = [(i, j) for i in range(k + 1) for j in range(k + 1 - i)]
    at = {q: n for n, q in enumerate(grid)}
    small = [(at[i, j], at[i + 1, j], at[i, j + 1]) for i in range(k) for j in range(k - i)]
    small += [(at[i + 1, j], at[i + 1, j + 1], at[i, j + 1]) for i in range(k) for j in range(k - 1 - i)]
    bary = np.array([(k - i - j, i, j) for i, j in grid]) / k
    P, N, UV = (np.einsum("vc,tcx->tvx", bary, np.asarray(a, float)[T]).reshape(-1, np.shape(a)[1]) for a in (P, N, UV))
    h, w = tex.shape[:2]
    C = tex[np.clip((UV[:, 1] * h).astype(int), 0, h - 1), np.clip((UV[:, 0] * w).astype(int), 0, w - 1)] / 255
    F = (np.arange(len(T))[:, None, None] * len(bary) + np.array(small)[None]).reshape(-1, 3)
    return P, N, C, F, np.repeat(np.arange(len(T)), len(small))


GROUP = {"nose": "face", "neck": "face", "scalp": "face", "lip": "face"}
LOOK = {"skin": ("face", "ear", "lid"), "gloss": ("eye", "eyewhite", "pupil", "teeth", "tongue"), "matte": ("mouth",), "cloth": ("torso", "collar"), "hair": ("brow",)}


def person(st, id, coat=(), shirt=None, slit=None):
    """A customer's head and shoulders. coat = functions(points) -> (how much, how thick, colour or None for the hair colour) painted on the skin.
    shirt = colour, or None to leave the shoulders out. slit(points) -> where a brow is shaved."""
    h = CAST["heads"][id]
    name = np.array([GROUP.get(t, "teeth" if t.startswith("tooth") else t) for t in h["tags"]])
    tri = name[h["T"][:, 0]]
    names = sorted(set(tri))
    for kind, tags in LOOK.items():
        if kind == "cloth" and shirt is None:
            continue
        sel = np.isin(tri, tags)
        P, N, C, F, src = fine(h["P"], h["N"], h["UV"], h["T"][sel], h["tex"], 5)
        t = tri[sel][src]
        if kind == "cloth":
            C[:] = hexc(shirt)
        if kind == "skin":
            on = np.repeat(tri[sel] == "face", len(P) // sel.sum())
            for f in coat:
                a, up, col = f(P)
                a = a * on
                C = C + (np.asarray(HAIR[id] if col is None else col) - C) * a[:, None]
                P = P + N * (up * a)[:, None]
        if kind == "hair":
            C[:] = np.array(HAIR[id]) * 0.8
            if slit:
                keep = ~slit(P[F].mean(1))
                F, t = F[keep], t[keep]
        st.add(P, F, C, N, kind, np.array([names.index(x) for x in t]))
    for p in h["parts"]:
        st.add(p["P"], p["T"], p["C"], p["N"], "gloss")


# ------------------------------------------------------------------------------------------------------------------ hair
def polar(P):
    """Elevation and azimuth (0 = the front, 180 = the back) in degrees, seen from the middle of the skull."""
    d = np.atleast_2d(P) - MID
    return np.degrees(np.arctan2(d[:, 1], np.hypot(d[:, 0], d[:, 2]))), np.abs(np.degrees(np.arctan2(d[:, 0], -d[:, 2])))


# lowest elevation with hair, by azimuth: forehead, temple, sideburn, round the ear, nape
LINE = np.array([(0, 44), (28, 45), (45, 42), (56, 34), (62, 6), (70, -2), (80, 2), (84, 22), (100, 24), (112, 2), (122, -26), (180, -34)], float)


def cropped(lo, hi, up=0.05, burst=False):
    """Hair cut to the skull that fades in between the elevations lo and hi (burst: away from the ear instead)."""
    def f(P):
        e, a = polar(P)
        edge = smooth(e - np.interp(a, LINE[:, 0], LINE[:, 1]), -0.5, 1.0)
        v = smooth(np.hypot((a - 92) * 0.9, e - 4) if burst else e, lo, hi)
        return edge * (0.08 + 0.92 * v), up * v, None
    return f


class Locks:
    """Drawn hair: strands and curls laid over the skull, each a part of its own."""
    def __init__(self, st, id, seed=1):
        h = CAST["heads"][id]
        keep = np.isin(h["tags"][h["T"][:, 0]], ["scalp", "face", "neck", "nose"])
        self.st, self.col, self.r = st, np.array(HAIR[id]), np.random.default_rng(seed)
        self.tree = raycaster(h["P"], h["T"][keep])

    def on(self, el, az, up=0.0):
        """The point `up` above the skin in a direction; az is signed, + = the picture's left."""
        e, a = math.radians(el), math.radians(az)
        d = np.array([math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)])
        hit = self.tree.ray_cast((MID + d * 6).tolist(), (-d).tolist())[0]
        return (np.array(hit) if hit else MID + d) + d * up

    def top(self, x, z, up=0.0):
        """The point above the crown at x, z."""
        hit = self.tree.ray_cast([x, 8, z], [0, -1, 0])[0]
        return np.array([x, (hit[1] if hit else 3.0) + up, z])

    def tone(self, tint):
        return np.clip(self.col * (1 + tint) + max(tint, 0) * 0.10, 0, 1)

    def lock(self, pts, w, t=None, tint=0.0, tip=0.12, root=0.55, sub=5, sharp=0.5):
        """A strand through pts, w wide and t thick, narrow at the tip (sharp: 0.5 = round, 1 = a spike)."""
        P = smooth_path(pts, sub)
        n, m = len(P), 10
        tan = np.gradient(P, axis=0)
        tan /= np.linalg.norm(tan, axis=1, keepdims=True)
        out = P - MID
        out -= tan * (out * tan).sum(1)[:, None]
        out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-6)
        side = np.cross(tan, out)
        s = np.linspace(0, 1, n)
        k = np.where(s < 0.35, root + (1 - root) * smooth(s, 0, 0.35), tip + (1 - tip) * np.clip(1 - (np.maximum(s - 0.35, 0) / 0.65) ** (1 / sharp), 0, 1) ** sharp)
        a = np.arange(m) * 2 * PI / m
        t = w * 0.6 if t is None else t
        V = P[:, None] + (np.cos(a)[None, :, None] * side[:, None] * w / 2 + np.sin(a)[None, :, None] * out[:, None] * t / 2) * k[:, None, None]
        N = np.cos(a)[None, :, None] * side[:, None] / w + np.sin(a)[None, :, None] * out[:, None] / t
        T = []
        for i in range(n - 1):
            for j in range(m):
                q = i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j
                T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
        T += [(n * m, j, (j + 1) % m) for j in range(m)] + [(n * m + 1, (n - 1) * m + j, (n - 1) * m + (j + 1) % m) for j in range(m)]
        self.st.add(np.r_[V.reshape(-1, 3), P[:1], P[-1:]], T, self.tone(tint), np.r_[N.reshape(-1, 3), -tan[:1], tan[-1:]], "hair")

    def curl(self, at, d, tint=0.0):
        g = Geo()
        g.ball(d, x=at[0], y=at[1], z=at[2], n=4)
        self.st.add(g.P[0], g.T[0], self.tone(tint), g.N[0], "hair")


# --------------------------------------------------------------------------------------------------------- the game's own things
def hand(st, pose, at, R, s=1.0, left=False):
    """The player's glove; fingers along -Z, back of the hand up. at = where the wrist goes."""
    h = CAST["hands"][pose]
    k = np.array([-1, 1, 1]) if left else np.ones(3)
    cuff = h["tags"] == "cuff"
    st.put(at, R, s).add(h["P"] * k, h["T"], np.where(cuff[:, None], hexc("#FF7A59"), hexc("#9A7BFF")), h["N"] * k, "cloth", cuff[h["T"][:, 0]].astype(int)).put()


def aim(ahead, back):
    """Turn for a hand whose fingers point `ahead` and whose back faces `back`."""
    z = -unit(ahead)
    y = unit(np.asarray(back, float) - z * (z @ np.asarray(back, float)))
    return np.stack([np.cross(y, z), y, z], 1)


def chair(st, name):
    g = Geo()
    for p in CAST["chairs"][name]:
        c, x, y, z = (np.array(v) for v in p["cf"])
        s, look = np.array(p["size"]), dict(col=np.array(p["color"]), mat="metal" if p["material"] == "Metal" else "matte")
        g.stack.append((np.stack([x, y, z], 1), c))
        if p["shape"] == "box":
            g.box(*s, **look)
        elif p["shape"] == "cyl":
            g.cyl(s[0] / 2, s[1], seg=28, b=0.03, **look)
        else:
            g.ball(*s, n=4, **look)
        g.stack.pop()
    st.geo(g)


def prop(st, name, kind="decor"):
    d = CAST[kind][name]
    for m in np.unique(d["M"]):
        sel = d["M"][d["T"][:, 0]] == m
        st.add(d["P"], d["T"][sel], d["C"], d["N"], str(m), d["I"][d["T"][sel][:, 0]])


def tool(st, name, at=(0, 0, 0), roll=0, s=2.0):
    """One of the game's modelled tools as its icon shows it, turned in the picture (degrees)."""
    st.put(at, rot("z", roll), s)
    prop(st, name, "tools")
    st.put()


def model(st, id, coat=()):
    """A customer wearing the cape `id`: the seated body and the cape as the game drapes it, and a head."""
    b = CAST["bodies"][id]
    B, Q = b["body"], b["cape"]
    st.add(B["P"], B["T"], B["C"], B["N"], "cloth")
    P, N, C, F, _ = fine(Q["P"], Q["N"], Q["UV"], Q["T"], CAST["cloth"][id], 8)
    st.add(P, F, C, N, "cloth")
    person(st, id, coat)


def star(g, x, y, r, z=-2.5, col=hexc("#FFF4B0")):
    """A four-pointed twinkle facing the viewer."""
    g.ext([(x + math.cos(i * PI / 4) * r * (0.3 if i % 2 else 1), y + math.sin(i * PI / 4) * r * (0.3 if i % 2 else 1)) for i in range(8)], 0.02, z=z, col=col, mat="glow", b=0)
