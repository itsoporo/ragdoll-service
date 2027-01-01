"""Key frames of the supply truck's arrival, from the game's own numbers (Shared.TruckRide) and mesh: design/art/truck/08_ride_full.png, 09_ride_short.png,
and Fringe at the counter (Shared.Fringe, FringeData): 11_fringe_poses.png.

    python tools/blender/render_truck_ride.py
"""
import json, math, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
import render_supply_truck as st
import render_truck_board as tb
import luau_body
OUT = os.path.join(HERE, "_out", "truck_ride")
A = np.array
W = 16 / 9
FRAMES = dict(full=[(t, W) for t in (0.05, 0.45, 0.85, 1.25, 1.70, 2.15, 2.45, 2.85, 3.25, 3.60, 3.95)] + [(4.20, W), (4.20, 19.5 / 9), (4.20, 4 / 3)],
              fringe=[("short", W, 2, *q) for q in ((1, "nil"), (1.95, "nil"), (2.93, "nil"), (4.45, "nil"), (5.76, "nil"), (5.88, "nil"), (6, "nil"), (7.95, "nil"), (1.6, "{ look = .5 }"), (1.6, "{ sold = .8 }"))]
              + [("short", 19.5 / 9, 2, 1.6, "nil"), ("short", 4 / 3, 2, 6.6, "nil")],
              short=[(t, W) for t in (0.0, 0.35, 0.70, 1.15, 1.55, 2.0)] + [("leave", W, t) for t in (0.2, 0.55, 0.95, 1.35, 1.65, 1.80)])
LUA = """
local Ride, MD, raw = load("shared/TruckRide"), load("shared/MeshData"), load("shared/meshes/SupplyTruck")
local d = MD.decode(raw)
local stRaw = load("shared/meshes/TruckStreet")
local st = MD.decode(stRaw)
emit({ P = d.positions, N = d.normals, C = d.colors, T = d.tris, tag = d.tags, slots = raw.slots, slot = raw.slot, counterOut = raw.counterOut, wheels = raw.wheels, wheelRadius = raw.wheelRadius, shutter = raw.shutter, seller = raw.seller })
emit(Ride.set(false))
emit({ P = st.positions, N = st.normals, C = st.colors, T = st.tris, tag = st.tags })
local F, out = load("shared/Fringe"), {}
for i, f in FRAMES do
	local eye, look, fov = Ride.camera(f[1], f[2], f[3], 1920)
	local p = Ride.pose(raw, f[1], f[2])
	local stop = Ride.stop(raw)
	local trail = {}
	local steps = math.max(0, math.floor(f[2] * 25))
	for k = 0, steps do
		local tp = Ride.pose(raw, f[1], k / 25)
		if tp.drift > 0.22 then
			table.insert(trail, { t = k / 25, x = tp.x, z = tp.z, yaw = tp.yaw, drift = tp.drift })
		end
	end
	out[i] = { t = f[2], p = p, eye = eye, look = look, fov = fov, stop = stop, trail = trail }
	local s = F.state(f[4], f[5])
	local at, long = F.pieces(s, p.seller, eye - V3.new(p.x, stop.Y, p.z), V3.new(-5, 6, 5), 0, 0)
	out[i].fringe = { at = at, long = long, handA = s.fingers, handP = F.FIST, size = F.SIZE }
end
emit(out)
"""


def jobs():
    """(kind, seconds, aspect, sheet, Fringe's clock, Fringe's moods as Luau)"""
    return [(f[0], f[2], f[1], sheet, *(f[3:] or (0, "nil"))) if isinstance(f[0], str) else (sheet, f[0], f[1], sheet, 0, "nil") for sheet in FRAMES for f in FRAMES[sheet]]


def fringe(d, at, R_root=None):
    """Fringe as client/Truck draws it: objects for meshkit.bl_render. d = what LUA gives, at = the truck's origin."""
    import hand_rig as hr
    text = open(os.path.join(tb.ROOT, "src", "shared", "meshes", "FringeData.luau"), encoding="utf8").read()
    m, tags = hr.read_mesh(text), __import__("re").findall(r'"(\w+)"', __import__("re").search(r"tags = \{(.*?)\}", text)[1])
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    P, T, C = tb.mesh("Wig_curly")
    out = []
    for name, cf in d["at"].items():
        root = np.eye(3) if R_root is None else R_root
        o, R = root @ A(cf[0]) + at, root @ A(cf[1:]).T
        size = d["size"].get(name, 1)
        if name == "hair":
            out.append((P * size @ R.T + o, T, C)); continue
        tag = {"handA": "HandR", "handP": "HandL"}.get(name) or name.rstrip("LRAP").capitalize()
        t = m["T"][m["tag"][m["T"][:, 0]] == tags.index(tag)]
        used, t = np.unique(t, return_inverse=True)
        p, n = m["P"], m["N"]
        if tag[:4] == "Hand":
            M = hr.fk({k: v for k, v in d[name].items()}, tag[-1] == "L")
            p, n = hr.skin(m, {b: M.get(b[2:], np.eye(4)) if b[0] == tag[-1] else np.eye(4) for b in m["bones"]})
        p = p[used] * [1, 1, d["long"].get(name, 1)] * size
        out.append((p @ R.T + o, t.reshape(-1, 3), np.c_[lin(m["C"][used]), np.ones(len(used))], n[used] @ R.T))
    return out


def ry(a):
    return A([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])


def rx(a):
    return A([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])


def smoke_ball(at, r, col=(0.82, 0.80, 0.78)):
    """Low-poly stylized smoke puff for offline preview."""
    verts, tris = [], []
    segs, rings = 8, 5
    for j in range(rings + 1):
        ph = math.pi * j / rings
        for i in range(segs):
            th = 2 * math.pi * i / segs
            verts.append(at + r * A([math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th)]))
    for j in range(rings):
        for i in range(segs):
            a = j * segs + i
            b = j * segs + (i + 1) % segs
            c = (j + 1) * segs + (i + 1) % segs
            d = (j + 1) * segs + i
            tris.append((a, b, c)); tris.append((a, c, d))
    V = A(verts)
    return (V, A(tris), np.tile([*col, 1.0], (len(V), 1)))


def render():
    import meshkit as mk
    D, parts, stMesh, frames = json.load(open(os.path.join(OUT, "ride.json")))
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    hexed = lambda c: "#%02x%02x%02x" % tuple(round(v * 255) for v in c)
    street = [tb.box(A(p["size"]), A(p["cf"][0]), hexed(p["color"]), glow=.8 if p["material"] == "Neon" else 0) for p in parts]
    # Add detailed TruckStreet mesh
    sP, sN, sC, sT = A(stMesh["P"]), A(stMesh["N"]), A(stMesh["C"]), A(stMesh["T"]) - 1
    sGlow = np.array([stMesh["tag"][int(t[0])] == "glow" for t in sT])
    for mask, alpha in ((~sGlow, 1.0), (sGlow, 1.8)):
        sub = sT[mask]
        if len(sub) > 0:
            used, rem = np.unique(sub, return_inverse=True)
            street.append((sP[used], rem.reshape(-1, 3), np.c_[lin(sC[used]), np.full(len(used), alpha)], sN[used]))
    hop = lambda g, i: min(1, max(0, (g - i * .09) / .3))
    w1, w2 = A(D["wheels"][0][:3]), A(D["wheels"][1][:3])
    for n, (f, (_, _, aspect, *_)) in enumerate(zip(frames, jobs())):
        p, stop = f["p"], A(f["stop"])
        at = A([p["x"], stop[1], p["z"]])
        R_yaw = ry(p["yaw"])
        R_body = R_yaw @ rx(p["roll"])
        # Render truck body/shutter/wheels (apply yaw + roll + wheel steer)
        objs = []
        raw_objs = st.pose(D, up=p["up"], out=p["out"], pitch=p["nod"], spin=p["x"] / D["wheelRadius"])
        # First 14 are body/glass/lights/counter/bar/drum/wheels? Actually st.pose order is body,glass,lights,counter,bar,drum,slat*10,wheel*4
        for idx, (P, T, c, N) in enumerate(raw_objs):
            is_wheel = idx >= 6 + D["shutter"]["count"]
            if is_wheel:
                w_idx = idx - (6 + D["shutter"]["count"])
                if w_idx >= 2 and abs(p["steer"]) > 1e-4:
                    wc = A(D["wheels"][w_idx][:3])
                    Rs = ry(p["steer"])
                    P = (P - wc) @ Rs.T + wc
                    N = N @ Rs.T
                P, N = P @ R_yaw.T + at, N @ R_yaw.T
            else:
                pivot = A([0, 2.5, 0])
                P = ((P - pivot) @ rx(p["roll"]).T + pivot) @ R_yaw.T + at
                N = N @ R_body.T
            objs.append((P, T, np.c_[lin(c[:, :3]), c[:, 3]], N))
        # Skid mark ribbons from trail
        trail = f["trail"]
        if len(trail) >= 2:
            for a, b in zip(trail[:-1], trail[1:]):
                Ra, Rb = ry(a["yaw"]), ry(b["yaw"])
                for wp in (w1, w2):
                    pa = A([a["x"], stop[1], a["z"]]) + (wp * [1, 0, 1]) @ Ra.T + A([0, 0.04, 0])
                    pb = A([b["x"], stop[1], b["z"]]) + (wp * [1, 0, 1]) @ Rb.T + A([0, 0.04, 0])
                    dvec = pb - pa
                    L = np.linalg.norm(dvec)
                    if L > 0.05:
                        side = np.cross(dvec / L, A([0, 1, 0])) * 0.46
                        quad = A([pa - side, pb - side, pb + side, pa + side])
                        objs.append((quad, A([(0, 1, 2), (0, 2, 3)]), np.tile([0.04, 0.035, 0.05, 1.0], (4, 1))))
        # Stylized smoke puffs along active drift trail (0.9 s lifetime, fading out cleanly like ParticleEmitter)
        live = [pt for pt in trail if f["t"] - pt["t"] <= 0.9][-10:]
        for pt in live:
            age = (f["t"] - pt["t"]) / 0.9
            fade = max(0.0, 1.0 - age)
            Rt = ry(pt["yaw"])
            for sgn, wp in ((1, w1), (-1, w2)):
                pos = A([pt["x"], stop[1], pt["z"]]) + (wp * [1, 0, 1]) @ Rt.T + A([-age * 2.2, 0.65 + age * 2.4, sgn * age * 0.4])
                r = (0.65 + age * 1.35) * max(0.3, pt["drift"] * fade)
                if r > 0.25:
                    objs.append(smoke_ball(pos, r))
        objs += fringe(f["fringe"], at, R_yaw)
        for i, slot in enumerate(D["slots"]):                              # stand-ins for client/TruckShop's goods
            a = hop(p["goods"], i)
            if a > 0:
                h = (1.7, 2.4, 1.3, 2.9, 1.6, 2.1)[i]
                objs.append(tb.box(A([1.3, h, 1]), stop + slot + A([0, h / 2 + math.sin(math.pi * a) * 1.1, -2 * (1 - a)]), ("#c9a173", "#5c8cbf")[i % 2]))
        mk.bl_render(street + objs, os.path.join(OUT, "f%d" % n), [("x", f["eye"], f["look"], 1, f["fov"])], size=(round(450 * aspect), 450), art=[])


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(OUT, exist_ok=True)
    lua = "local FRAMES = {%s}\n" % ",".join('{ "%s", %f, %f, %f, %s }' % (*j[:3], *j[4:]) for j in jobs())
    json.dump(luau_body.dump(lua + LUA, ["SupplyTruck", "FringeData", "TruckStreet"]), open(os.path.join(OUT, "ride.json"), "w"))
    r = subprocess.run([tb.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__)], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    font = ImageFont.truetype("segoeuib.ttf", 22)
    for sheet, file in dict(full="08_ride_full.png", short="09_ride_short.png", fringe="11_fringe_poses.png").items():
        shots = [(n, j) for n, j in enumerate(jobs()) if j[3] == sheet]
        page = Image.new("RGB", (3 * 810 + 10, -(-len(shots) // 3) * 494 + 10), "#FAF8F4"); d = ImageDraw.Draw(page)
        for k, (n, (kind, t, aspect, _, clock, mood)) in enumerate(shots):
            im = Image.open(os.path.join(OUT, "f%d_x.png" % n)).convert("RGB")
            im = im.resize((800, round(800 / im.width * im.height))) if im.width > 800 else im
            x, y = 10 + k % 3 * 810, 10 + k // 3 * 494
            page.paste(im, (x, y)); d.text((x + 6, y + 453), "%s  %.2f s%s%s" % ("fringe" if sheet == "fringe" else kind, clock if sheet == "fringe" else t, "  " + mood.strip("{ }") if mood != "nil" else "", "" if aspect == W else "  phone 19.5:9" if aspect > 2 else "  tablet 4:3"), "#2A2140", font)
        page.save(os.path.join(st.ART, file), optimize=True); print(os.path.join(st.ART, file))


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        render()
