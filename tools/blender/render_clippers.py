"""Pictures of the clippers for build_clippers.py: all sides, the five guards, in the glove, and as the stylist sees them.

The glove is the game's own HandData in the grip_clippers pose, the head HeadData, and the hand is placed by the same sums
as init.client.luau (reach from the shoulder, tool tip on the spot), so what shows here is what shows in the game.
"""
import base64, json, math, os, re, subprocess
import numpy as np
import meshkit as mk
import render_props as rp
from propkit import MATS, rot, unit

EYE, EYE_AT = np.array([0, 4.3, -3.2]), np.array([0, 2.6, 0.0])      # Config.EYE
FOV = 102.5                                                  # CameraRig.BASE_FOV 70 is vertical: 102.5 across at 16:9
HAND = mk.RIG["assets"]["hand_R"]
GRIP = next(np.array(a["pos"], float) for a in HAND["attachments"] if a["name"] == "Grip")


def look(f, up=(0, 1, 0)):
    """CFrame.lookAlong as a 3x3 matrix."""
    z = -unit(f)
    x = unit(np.cross(up, z))
    return np.stack([x, np.cross(z, x), z], 1)


OFFSET = np.array([-.235, -.063, .04])
TOOL = look((-1, -.109, -.093))                            # DEFS.clippers.grip
TIP = np.array([0, -0.05, -0.72])                            # DEFS.clippers.tip


def load(name):
    """A module of src/shared/meshes as numpy arrays (the layout is at the top of MeshData.luau)."""
    d = os.path.join(mk.ROOT, "src", "shared", "meshes")
    src = open(os.path.join(d, name + ".luau"), encoding="utf-8").read()
    n, t = (int(re.search(r"\b" + k + r" = (\d+)", src).group(1)) for k in "nt")
    lo, hi = (np.array([float(v) for v in re.search(r"\b" + k + r" = \{([^}]*)\}", src).group(1).split(",")]) for k in ("lo", "hi"))
    text, i = "".join(re.findall(r'"([A-Za-z0-9+/=]{60,})"', src)), 2
    while os.path.exists(os.path.join(d, "%s_%d.luau" % (name, i))):
        text += re.search(r'"([A-Za-z0-9+/=]{60,})"', open(os.path.join(d, "%s_%d.luau" % (name, i))).read()).group(1)
        i += 1
    b, o, out = base64.b64decode(text), 0, []
    for dt, k in (("<u2", 3), ("u1", 2), ("<u2", 2), ("u1", 1), ("u1", 1), ("u1", 4), ("u1", 4)):
        out.append(np.frombuffer(b, dt, n * k, o).reshape(n, k))
        o += n * k * np.dtype(dt).itemsize
    q, _, _, col, tag, ids, w = out
    pal = [np.array(mk.hex_rgb(h)) / 255 for h in re.findall(r'"(#[0-9A-Fa-f]{6})"', re.search(r"colors = \{(.*?)\}", src).group(1))]
    return dict(P=lo + q / 65535 * (hi - lo), T=np.frombuffer(b, "<u2", t * 3, o).reshape(t, 3).astype(int),
                C=np.array(pal)[col.ravel()], tag=tag.ravel(), tags=re.findall(r'"(\w+)"', re.search(r"tags = \{(.*?)\}", src).group(1)), ids=ids, w=w / 255.0)


def bones(pose):
    """Bone name -> (R, p) in hand space, and the bone's rest position."""
    W, rest = {}, {}
    rots = mk.RIG["poses"]["hand"][pose]["bones"] if pose else {}
    for b in HAND["bones"]:
        name, par = b["name"], b.get("parent")
        rest[name] = np.array(b["head"], float)
        R = rot(*np.radians(rots.get(name, {}).get("rot", (0, 0, 0))))
        if par in W:
            Rp, pp = W[par]
            W[name] = (Rp @ R, pp + Rp @ (rest[name] - rest[par]))
        else:
            W[name] = (R, rest[name])
    return W, rest


def glove(pose="grip_motor"):
    """The posed glove as a render_props mesh, and the grip frame (R, p), both in hand space."""
    d = load("HandData")
    src = open(os.path.join(mk.ROOT, "src", "shared", "meshes", "HandData.luau")).read()
    names = re.findall(r'\{"(\w+)", (?:nil|"\w+"), \{', src)
    W, rest = bones(pose)
    P = np.zeros_like(d["P"])
    for k in range(4):
        for b, name in enumerate(names):
            m = d["ids"][:, k] == b
            R, p = W[name]
            P[m] += d["w"][m, k:k + 1] * ((d["P"][m] - rest[name]) @ R.T + p)
    R, p = W["Palm"]
    return solid(P, d["T"], d["C"]), (R, p + R @ (GRIP - rest["Palm"]))


def solid(P, T, C):
    return dict(P=P, T=T, C=C, N=mk.smooth_normals(P, T), M=np.zeros(len(P), int))


def merge(ms):
    out, n = {k: [] for k in "PNCMT"}, 0
    for m in ms:
        for k in "PNCM":
            out[k].append(m[k])
        out["T"].append(m["T"] + n)
        n += len(m["P"])
    return {k: np.concatenate(v) for k, v in out.items()}


def move(m, R, p):
    return dict(m, P=m["P"] @ R.T + p, N=m["N"] @ R.T)


def held(tool):
    """Glove + tool in hand space."""
    g, (R, p) = glove()
    return merge([g, move(tool, R @ TOOL, p + R @ OFFSET)])


def stylist(tool, at, n):
    """Glove + tool placed as the game places them for a cursor on the point `at` with surface normal n."""
    n = unit(n)
    d = unit(EYE_AT - EYE)
    E = look(d)
    reach = at - (EYE + E @ np.array([2.5, -2.9, 0.3]))
    H = look(reach - n * (reach @ n), n)
    _, (R, p) = glove()
    return move(held(tool), H, at - H @ (R @ (TOOL @ TIP + OFFSET) + p))


# ------------------------------------------------------------------------------------------------ sheets
def tool(pieces, guard, light=None):
    """The clippers with guard #n as one render_props mesh."""
    out = []
    for n in ("shell", "trim", "rubber", "steel", "cutter", "switch", "light", "guard%d" % guard):
        m = pieces[n]
        c = np.array(mk.hex_rgb(light if light and n == "light" else m["color"])) / 255
        out.append(dict(P=m["P"], N=m["N"], T=m["T"], C=m["C"] * c, M=np.full(len(m["P"]), MATS.index(m["mat"]))))
    return merge(out)


PASTE = """import json, sys
from PIL import Image, ImageDraw, ImageFont
name, W, H, cells = json.load(open(sys.argv[1]))
im = Image.new("RGB", (W, H), "#faf8f3")
d = ImageDraw.Draw(im)
for x, y, f, cap in cells:
    im.paste(Image.open(f).convert("RGB"), (x, y))
    d.text((x + 12, y + 8), cap, "#2A2140", ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 17))
im.save(name, quality=90)"""                                  # Blender has no Pillow: the system's Python puts a sheet together


def sheets(pieces):
    tmp = os.path.join(mk.ROOT, "tools", "blender", "_out")
    os.makedirs(tmp, exist_ok=True)
    shots = []

    def shoot(objs, eye, at, w, h, ortho=None, fov=None):
        sc, mats = rp.scene()
        for m in objs:
            rp.add(sc, mats, m)
        rp.camera(sc, eye, at, fov, ortho)
        shots.append(os.path.join(tmp, "clip%02d.png" % len(shots)))
        rp.shot(sc, shots[-1], w, h)
        return shots[-1]

    def page(name, W, H, cells):
        f = os.path.join(tmp, "clip.json")
        json.dump([os.path.join(mk.ROOT, "design", "png", name), W, H, cells], open(f, "w"))
        subprocess.run(["python", "-c", PASTE, f], check=True)

    t = tool(pieces, 3)
    V = lambda e, at=(0, -.03, -.02), o=2.1, m=t, w=460, h=300: shoot([m], np.array(at) + np.array(e, float) * 10, at, w, h, ortho=o)
    cells = [(10, 10, V((-.62, .62, -.5), o=1.9, w=694, h=460), "Mesh, three-quarter front"), (712, 10, V((.62, .75, .45), o=1.9, w=694, h=460), "From the stylist's side")]
    for i, (n, e) in enumerate((("Left", (-1, 0, 0)), ("Top", (0, 1, 1e-4)), ("Front", (0, 0, -1)), ("Right", (1, 0, 0)), ("Bottom", (0, -1, 1e-4)), ("Back", (0, 0, 1)))):
        cells.append((10 + i % 3 * 468, 480 + i // 3 * 308, V(e, o=3.05 if e[1] else 2.1), n))
    for i in range(5):
        g, x = tool(pieces, i + 1), 10 + i * 281
        cells.append((x, 1100, V((-1, .04, -.05), (0, -.07, -.60), .95, g, 274, 220), "#%d side" % (i + 1)))
        cells.append((x, 1326, V((.35, 1, .55), (0, 0, -.55), .95, g, 274, 220), "#%d from above" % (i + 1)))
    page("16_clippers_mesh.jpg", 1416, 1556, cells)

    head = load("HeadData")
    P, N = head["P"], mk.smooth_normals(head["P"], head["T"])
    scalp = np.where(head["tag"] == head["tags"].index("scalp"))[0]
    bust = solid(P, head["T"], head["C"])
    cells = []
    for i, (d, g, cap) in enumerate((((0, .6, -.9), 1, "Cutting the front, guard #1"), ((-.7, .2, -.3), 3, "The side, guard #3"), ((-.5, .8, -.5), 5, "The top, guard #5"))):
        k = scalp[((P[scalp] - P[scalp].mean(0)) @ unit(d)).argmax()]
        cells.append((10 + i % 2 * 806, 10 + i // 2 * 458, shoot([bust, stylist(tool(pieces, g, "#FFC83C"), P[k], N[k])], EYE, EYE_AT, 800, 450, fov=FOV), cap))
    h = held(t)
    c = h["P"].mean(0)
    for i, (n, e) in enumerate((("Back of the glove", (0, 1, .25)), ("Thumb side", (-1, .35, -.3)), ("Palm side", (.2, -1, -.2)), ("Finger side", (.2, .3, -1)))):
        cells.append((816 + i % 2 * 403, 468 + i // 2 * 227, shoot([h], c + np.array(e) * 10, c, 397, 223, ortho=2.6), n))
    page("17_clippers_glove.jpg", 1622, 926, cells)
