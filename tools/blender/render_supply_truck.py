"""Pictures of the finished supply truck, read back from src/shared/meshes/SupplyTruck.luau by the game's own decoder and posed from the
module's own fields: design/art/truck/05_mesh_sides.png, 06_mesh_poses.png, 07_in_the_street.png.

    python tools/blender/render_supply_truck.py [sides poses street]
"""
import json, math, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ.setdefault("MESH_SCRATCH", os.path.join(HERE, "_out", "supply_truck"))
os.environ.setdefault("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")      # bl_daylight asks for the Eevee of Blender 5
import numpy as np
import render_body as rb
import render_walk as rw

ART = os.path.join(rb.ROOT, "design", "art", "truck")
SHUT, OPEN = {}, dict(up=1, out=1)
V = lambda yaw, pitch, look=(0, 7.2, 0), wide=30: (yaw, pitch, look, wide)
SHOTS = dict(
    sides=[("Serving side (+Z), shut", SHUT, V(0, 0)), ("Serving side, open", OPEN, V(0, 0)), ("Far side (-Z)", SHUT, V(180, 0)), ("Front (+X)", SHUT, V(90, 0)), ("Back (-X)", SHUT, V(-90, 0)), ("From above", OPEN, V(0, 89, (0, 0, 0))),
           ("Three-quarter, front", SHUT, V(38, 14)), ("Three-quarter, back", OPEN, V(-32, 12)), ("Shutter winding on, from below the valance", dict(up=.6), V(-24, -4, (-5, 8.8, 4), 11))],
    poses=[("1  Driving in", dict(pitch=.026, spin=.5), V(24, 9)), ("2  Stopped", dict(pitch=-.044, spin=1.1), V(24, 9)), ("3  Shutter half up", dict(up=.5, spin=1.1), V(24, 9)), ("4  Open", dict(up=1, out=1, goods=1, spin=1.1), V(24, 9))])
ORDER = ["sides", "poses", "street"]
LUA = """
local raw = load("shared/meshes/SupplyTruck")
local d = MD.decode(raw)
emit({ P = d.positions, N = d.normals, C = d.colors, T = d.tris, tag = d.tags, slots = raw.slots, slot = raw.slot, counterOut = raw.counterOut, wheels = raw.wheels, shutter = raw.shutter, seller = raw.seller })
"""


def pose(D, up=0, out=0, pitch=0, spin=0, goods=0):
    """The truck's (points, triangles, rgba, normals), as whoever animates it would place the pieces."""
    P, N, C, T, tag = (np.array(D[k]) for k in ("P", "N", "C", "T", "tag"))
    T = T - 1
    S, objs = D["shutter"], []
    rx = lambda a: np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    rz = lambda a: np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    lean, mid = rz(pitch), np.array([0, 2.5, 0])

    def put(name, at=(0, 0, 0), R=np.eye(3), sprung=True):
        t = T[tag[T[:, 0]] == name]
        used, t = np.unique(t, return_inverse=True)
        p, n = P[used] @ R.T + at, N[used] @ R.T
        if sprung:
            p, n = (p - mid) @ lean.T + mid, n @ lean.T
        c = np.c_[C[used], np.full(len(used), 1.9 if name == "lights" else 1)]
        objs.append((p, t.reshape(-1, 3), c, n))

    def way(s):
        a = max(0, s - S["top"]) / S["radius"]
        return np.array([min(s, S["top"]) + S["radius"] * math.sin(a), S["z"] - S["radius"] + S["radius"] * math.cos(a)])
    for name in ("body", "glass", "lights"):
        put(name)
    put("counter", (0, 0, D["counterOut"] * out))
    low = S["bottom"] + S["travel"] * up
    put("bar", (S["x"], low, S["z"]))
    put("drum", (S["x"], S["top"], S["z"] - S["radius"]), rx(-S["travel"] * up / S["radius"]))
    for i in range(1, S["count"] + 1):
        s = low + S["bar"] + i * S["pitch"]
        a, b = way(s), way(s - S["pitch"])
        put("slat", (S["x"], *a), rx(math.atan2(a[1] - b[1], a[0] - b[0])))
    for x, y, z, flip in D["wheels"]:
        put("wheel", (x, y, z), rz(-spin) @ np.diag([-1.0, 1, -1] if flip else [1.0, 1, 1]), sprung=False)
    if goods:                                                # stand-ins: the real goods are not part of this mesh
        for k, (x, y, z) in enumerate(D["slots"]):
            h = (1.7, 2.4, 1.3, 2.9, 1.6, 2.1)[k]
            q = np.array([(a, b, c) for a in (-.6, .6) for b in (0.05, h) for c in (-.5, .5)]) + [x, y, z]
            F = np.array([(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
            p = q[F].reshape(-1, 3)
            n = np.repeat(np.cross(p[1::3] - p[::3], p[2::3] - p[::3]), 3, 0)
            objs.append((p, np.arange(36).reshape(-1, 3), np.tile([*((.79, .63, .45), (.36, .55, .75))[k % 2], 1], (36, 1)), n / np.linalg.norm(n, axis=1, keepdims=True)))
    return objs


def pictures(names):
    import meshkit as mk
    raw = json.load(open(os.path.join(rb.OUT, "dump.json")))
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    show = lambda objs: [(p, t, np.c_[lin(c[:, :3]), c[:, 3]], n) for p, t, c, n in objs]
    D = json.load(open(os.path.join(rb.OUT, "truck.json")))
    ground = lambda c: (np.array([(-90, 0, -90), (90, 0, -90), (90, 0, 90), (-90, 0, 90)], float), np.array([(0, 2, 1), (0, 3, 2)]), np.tile([*c, 1.0], (4, 1)))
    for name in names:
        if name == "street":
            real = mk.bl_render

            def with_truck(objs, out, views, size=None, art=None, **k):
                for n, (kw, x, z, yaw, eye, look, fov) in enumerate(STREET):
                    R = np.array([[math.cos(yaw), 0, math.sin(yaw)], [0, 1, 0], [-math.sin(yaw), 0, math.cos(yaw)]])
                    more = [(p @ R.T + [x, 0 - .35, z], t, c, m @ R.T) for p, t, c, m in show(pose(D, **kw))]
                    real([*objs, *more], os.path.join(rb.OUT, "street_%d" % n), [("x", eye, look, 1, fov)], size=(1600, 900), art=[])
            mk.bl_render = with_truck
            rw.pictures(["truck"])
            mk.bl_render = real
            continue
        for i, (cap, kw, (yaw, pitch, look, wide)) in enumerate(SHOTS[name]):
            a, e = math.radians(yaw), math.radians(pitch)
            way = np.array([math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)])
            floor = [] if pitch < 0 else [ground((.62, .64, .7))]
            size = (900, 640) if name == "sides" else (1200, 800)
            mk.bl_render(show(pose(D, **kw)) + floor, os.path.join(rb.OUT, "%s_%d" % (name, i)), [("x", np.array(look) + way * 60, look, wide)], size=size, art=[])


# the pose, where it stands (x, z), its turn, the eye, what it looks at, field of view. The shop's front is at z -21.6, the road beyond z -30.
STREET = [(dict(SHUT, pitch=.02, spin=.6), -9, -36.5, 0, (13.5, 7.5, -28.4), (-5, 6.6, -36), 58), (dict(OPEN, goods=1), 3.5, -36.5, 0, (-1.2, 7.4, -22.4), (1.2, 7, -36), 66),
          (OPEN, 2, -36.5, 0, (26, 10, -56), (0, 6, -30), 46)]


def main():
    from PIL import Image, ImageDraw, ImageFont
    import luau_body
    names = [n for n in ORDER if n in sys.argv[1:]] or ORDER
    os.makedirs(rb.OUT, exist_ok=True)
    rw.SHEETS["truck"] = ("", 1, (800, 450), [("", "title", 1, [(i, "M.wait(%d)" % (i + 1), '=at("peek", 3.5)') for i in range(3)])])
    D = luau_body.dump(rb.MESHES + LUA)[-1]
    json.dump(D, open(os.path.join(rb.OUT, "truck.json"), "w"))
    json.dump(rw.dump(["truck"]) if "street" in names else [], open(os.path.join(rb.OUT, "dump.json"), "w"))
    r = subprocess.run([rb.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    font = ImageFont.truetype("segoeuib.ttf", 22)
    for name in names:
        caps = [s[0] for s in SHOTS[name]] if name in SHOTS else ["Pulling up, shut", "Open, from the salon's door", "Open, from the road"]
        cols, w, h, file = dict(sides=(3, 660, 469, "05_mesh_sides.png"), poses=(2, 960, 640, "06_mesh_poses.png"), street=(1, 1600, 900, "07_in_the_street.png"))[name]
        page = Image.new("RGB", (cols * (w + 10) + 10, -(-len(caps) // cols) * (h + 44) + 10), "#FAF8F4")
        d = ImageDraw.Draw(page)
        for i, cap in enumerate(caps):
            x, y = 10 + i % cols * (w + 10), 10 + i // cols * (h + 44)
            page.paste(Image.open(os.path.join(rb.OUT, "%s_%d_x.png" % (name, i))).convert("RGB").resize((w, h), Image.LANCZOS), (x, y))
            d.text((x + 6, y + h + 5), cap, "#2A2140", font)
        page.save(os.path.join(ART, file), optimize=True)
        print(os.path.join(ART, file))


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        rw.SHEETS["truck"] = ("", 1, (800, 450), [("", "title", 1, [(i, "M.wait(%d)" % (i + 1), "") for i in range(3)])])
        pictures(sys.argv[sys.argv.index("--") + 1:])
