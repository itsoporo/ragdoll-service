"""The game's glove and its key poses in numpy, read from what ships: HandData.luau, Hands.luau (POSES) and Gestures.luau.
For build_jewelry.py and render_jewelry.py. Data space: right hand, wrist at the origin, fingers -Z, back of the hand +Y."""
import base64, json, math, os, re
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "src")
BONES = json.load(open(os.path.join(ROOT, "design", "rig.json")))["assets"]["hand_R"]["bones"]
NAMES = [b["name"] for b in BONES]
HEAD = {b["name"]: np.array(b["head"], float) for b in BONES}
TAIL = {b["name"]: np.array(b["tail"], float) for b in BONES}
PARENT = {b["name"]: b["parent"] for b in BONES}


def read_mesh(text):
    """A MeshData table as Luau text -> dict(P, N, UV, C, tag, ids, w, T, bones, tags); the numbers the game decodes."""
    vec = lambda k: np.array([float(x) for x in re.search(k + r" = \{([^}]*)\}", text).group(1).split(",")])
    n, t = map(int, re.search(r"n = (\d+), t = (\d+)", text).groups())
    raw = base64.b64decode("".join(re.findall(r'"([^"]*)"', re.search(r"data = \{(.*?)\}", text, re.S).group(1))))
    cut = [np.frombuffer(raw, kind, count, at) for kind, count, at in (
        ("<u2", 3 * n, 0), ("u1", 2 * n, 6 * n), ("<u2", 2 * n, 8 * n), ("u1", n, 12 * n), ("u1", n, 13 * n), ("u1", 4 * n, 14 * n), ("u1", 4 * n, 18 * n), ("<u2", 3 * t, 22 * n))]
    lo, hi = vec("lo"), vec("hi")
    x, y = (cut[1].reshape(-1, 2) / 255 * 2 - 1).T
    z = 1 - abs(x) - abs(y)
    flip = z < 0
    N = np.stack([np.where(flip, (1 - abs(y)) * np.where(x >= 0, 1, -1), x), np.where(flip, (1 - abs(x)) * np.where(y >= 0, 1, -1), y), z], 1)
    pal = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in re.findall(r'"#(\w{6})"', re.search(r"colors = \{(.*?)\}", text, re.S).group(1))]) / 255
    names = re.findall(r'\{"(\w+)", (?:"\w+"|nil), \{', text)
    return dict(P=cut[0].reshape(-1, 3) / 65535 * (hi - lo) + lo, N=N / np.linalg.norm(N, axis=1, keepdims=True), UV=cut[2].reshape(-1, 2) / 65535, C=pal[cut[3]], tag=cut[4],
                ids=cut[5].reshape(-1, 4), w=cut[6].reshape(-1, 4) / 255, T=cut[7].reshape(-1, 3).astype(int), bones=names)


def glove():
    return read_mesh(open(os.path.join(SRC, "shared", "meshes", "HandData.luau"), encoding="utf-8").read())


def poses():
    out = {}
    lua = open(os.path.join(SRC, "client", "Hands.luau"), encoding="utf-8").read()
    signs = open(os.path.join(SRC, "shared", "Gestures.luau"), encoding="utf-8").read()
    angles = lambda s: {b: tuple(float(x) for x in v.split(",")) for b, v in re.findall(r"(\w+) = V\(([^)]*)\)", s)}
    for name, body in re.findall(r"^\t(\w+) = \{ (.*) \},$", lua[lua.index("Hands.POSES = {"):lua.index("Hands.POSE_NAMES")], re.M):
        out[name] = angles(body)
    vec = lambda s: [tuple(float(x) for x in v.split(",")) for v in re.findall(r"V\(([^)]*)\)", s)]
    words = {k: vec(v) for k, v in re.findall(r"^local (FIST|TUCKED|OUT) = (\{.*\})", signs, re.M)}
    for sign, body in re.findall(r"\{ id = \"(\w+)\".*?pose = pose\(\{(.*?)\}\) \}", signs, re.S):
        p = {}
        for f in ("Thumb", "Index", "Middle", "Ring"):
            m = re.search(f + r" = (OUT|\{.*?\})", body)
            v = words["TUCKED" if f == "Thumb" else "FIST"] if not m else words["OUT"] if m.group(1) == "OUT" else vec(m.group(1))
            p.update({f + str(k + 1): a for k, a in enumerate(v)})
        out["sign_" + sign] = p
    return out


def rot(rx, ry, rz):
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    return (np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]))


def fk(pose, left=False, extra=None):
    """{bone: 4x4 that takes a point of the rest pose to the posed one}, hand-root space (as Hands.render). extra adds degrees."""
    W, out = {}, {}
    m = np.array([-1, 1, 1]) if left else np.ones(3)
    for b in NAMES:
        a = np.radians(np.array(pose.get(b, (0, 0, 0)), float) + (extra or {}).get(b, (0, 0, 0)))
        if left:
            a = a * [1, -1, -1]
        M = np.eye(4)
        M[:3, :3] = np.eye(3) if PARENT[b] is None else rot(*a)
        M[:3, 3] = (HEAD[b] - (HEAD[PARENT[b]] if PARENT[b] else 0)) * m
        W[b] = W[PARENT[b]] @ M if PARENT[b] else M
        back = np.eye(4)
        back[:3, 3] = -HEAD[b] * m
        out[b] = W[b] @ back
    return out


def skin(mesh, M):
    """Posed positions and normals of a decoded mesh (its own bone list)."""
    A = np.stack([M[b] for b in mesh["bones"]])
    B = np.einsum("vk,vkij->vij", mesh["w"], A[mesh["ids"]])
    P = np.einsum("vij,vj->vi", B[:, :3, :3], mesh["P"]) + B[:, :3, 3]
    N = np.einsum("vij,vj->vi", B[:, :3, :3], mesh["N"])
    return P, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def mirrored(mesh):
    m = dict(mesh, P=mesh["P"] * [-1, 1, 1], N=mesh["N"] * [-1, 1, 1], T=mesh["T"][:, [0, 2, 1]])
    return m
