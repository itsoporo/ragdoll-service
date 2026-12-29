"""Contact sheets of the seated customer, posed and reshaped by the game's own Luau (BodyPose, Chairs, Capes): design/png/10-13 and 35.

    python tools/blender/render_body.py [sheet ...]        sheets: body capes chairs hands clippings (default: all)
    python tools/blender/render_body.py fit                surface contact against the exported chairs

Runs itself in Blender for the pictures (BLENDER = path to blender.exe), then puts them together with Pillow.
Hair is a placeholder: the scalp pushed out. The face poses come from rig.json.
"""
import json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.environ.get("MESH_SCRATCH", os.path.join(HERE, "_out"))
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 4.4\blender.exe")

Q, STYLIST = ((5, 4.2, -10), (0, 0.8, -0.3), 7.4), ((0, 6.2, -8), (0, 1.0, -0.4), 6.6)
FRONT, SIDE, BACK = ((0, 1.6, -12), (0, 0.8, -0.3), 7.4), ((12, 1.6, -0.3), (0, 0.8, -0.3), 7.4), ((-4, 3.4, 11), (0, 0.8, -0.3), 7.4)
UPPER = ((3.5, 3.2, -10), (0, 1.6, -0.1), 5.2)
SEATED = (*Q[:2], 8.25)
ABOVE = (STYLIST[0], (0, .72, -.48), 8.4)
TIERS = (("stool", "classic", "towel"), ("wood", "curvy", "cotton"), ("salon", "broad", "striped"), ("barber", "curvy", "silk"), ("throne", "classic", "gold"))
# sheet: (columns, [(caption, silhouette, build, chair, cape, expression, view)])
SHEETS = {
    "body": ("10_body_mesh.jpg", 4, [
        ("Classic, front", "classic", "regular", "stool", None, "idle", FRONT), ("Side", "classic", "regular", "stool", None, "idle", SIDE),
        ("Back", "classic", "regular", "stool", None, "idle", BACK), ("Three-quarter", "classic", "regular", "stool", None, "idle", Q),
        ("Broad", "broad", "regular", "wood", None, "idle", Q), ("Curvy", "curvy", "regular", "wood", None, "idle", Q),
        ("Classic, slim build", "classic", "slim", "wood", None, "idle", Q), ("Broad, round build", "broad", "round", "wood", None, "idle", Q),
        ("Flinch", "curvy", "regular", "salon", None, "surprised", Q), ("Slapped", "classic", "regular", "stool", None, "slapL", Q),
        ("Annoyed", "broad", "regular", "barber", None, "annoyed", Q), ("Delighted", "curvy", "regular", "throne", None, "happy", Q)]),
    "chairs": ("12_chairs_capes.jpg", 5, [(f"0{k + 1}   {n.title()} + {c}", b, "regular", n, c, "idle", SEATED) for k, (n, b, c) in enumerate(TIERS)]
        + [("Side", "classic", "regular", n, None, "idle", (*SIDE[:2], 8.1)) for n, _, _ in TIERS]
        + [("Seat fit", "classic", "regular", n, None, "idle", SEATED) for n, _, _ in TIERS]
        + [("Stylist view", b, "regular", n, c, "idle", ABOVE) for n, b, c in TIERS]
        + [(n.title(), None, None, n, None, None, ((5, 4.2, -10), (0, -0.48, -.25), 6.62)) for n, _, _ in TIERS]),
    "capes": ("11_cape.jpg", 5, [(f"{c.title()}   /   {e}", s, b, ch, c, e, v) for c, s, b, ch in (("towel", "broad", "round", "stool"), ("cotton", "classic", "regular", "salon"), ("gold", "curvy", "slim", "throne"))
                                 for e, v in (("surprised", SEATED), ("annoyed", SEATED), ("happy", SEATED), ("drink", SEATED), ("idle", (*BACK[:2], 8.25)))]
        + [(c.title(), s, "regular", "stool", c, "idle", (*UPPER[:2], 5.85)) for c, s in (("towel", "classic"), ("cotton", "curvy"), ("striped", "broad"), ("silk", "curvy"), ("gold", "classic"))]),
    "clippings": ("35_hair_on_clothes.jpg", 5, [(c, b, "regular", n, c, "idle", v) for v in (STYLIST, Q, BACK) for n, b, c in TIERS]),
    "hands": ("13_hands.jpg", 4, [
        ("On the thigh", "classic", "regular", "stool", None, "idle", ((3, 5, -7), (0.62, 0.0, -1.0), 1.9)), ("From above", "classic", "regular", "stool", None, "idle", ((0.62, 9, -2.6), (0.62, 0, -1.0), 1.9)),
        ("On an armrest", "classic", "regular", "salon", None, "idle", ((5, 3.0, -8), (1.7, -0.5, -1.0), 1.9)), ("Armrest, front", "classic", "regular", "salon", None, "idle", ((1.7, 0.5, -10), (1.7, -0.5, -1.0), 1.9)),
        ("Round the cup", "classic", "regular", "stool", None, "drink", ((6, 3, -8), (0.25, 2.0, -1.35), 1.9)), ("Flinch, fingers splayed", "classic", "regular", "stool", None, "surprised", ((2, 3, -10), (1.4, 1.6, -1), 1.9)),
        ("Folded arms", "classic", "regular", "stool", None, "annoyed", ((0.5, 3, -10), (0, 0.2, -1), 2.6)), ("Waving", "classic", "regular", "stool", None, "happy", ((2, 3, -10), (1.9, 2.2, -0.5), 1.9)),
        ("Neck and collar", "classic", "regular", "stool", None, "idle", ((2, 3, -10), (0, 1.4, 0), 2.2)), ("Neck, side", "curvy", "regular", "stool", None, "surprised", ((9, 3, -5), (0, 1.4, 0), 2.2)),
        ("Neck, back", "classic", "regular", "stool", None, "slapL", ((-4, 4, 9), (0, 1.4, 0), 2.2)), ("Shoes", "classic", "regular", "stool", None, "idle", ((5, 3, -8), (0.2, -2.2, -2.0), 2.6))]),
}
FACE = {"idle": "neutral_idle", "surprised": "surprised", "slapL": "slapped_left", "annoyed": "annoyed", "happy": "happy_reveal", "drink": "drinking", "openwide": "mouth_wide_open", "relaxed": "relaxed_massage", "wince": "pop_wince", "talk": "ordering_talking"}
CUP = (0.0, 2.36, -1.32)
# skin, hair, shirt per silhouette (or a caption's own), so nobody looks like anybody else
LOOK = {"classic": ("#F2C6A0", "#5B3A29", "#F2B632"), "broad": ("#B77B52", "#241C1C", "#3FA7A0"), "curvy": ("#E9B48C", "#A5452B", "#D8607E")}


# meshes, chair parts and cape cloth, as the first three things a dump emits
MESHES = """
local BP, Chairs, Capes, Cloth, MD = load("shared/BodyPose"), load("shared/Chairs"), load("shared/Capes"), load("shared/Cloth"), load("shared/MeshData")
local bodyD, capeD = MD.decode(load("shared/meshes/BodyData")), MD.decode(load("shared/meshes/CapeData"))
local headD = MD.decode(load("shared/meshes/HeadData"))
local function mesh(d)
	local ids, ws, names, rest, col = {}, {}, {}, {}, {}
	for i, s in d.skin do ids[i], ws[i], col[i] = s.ids, s.weights, d.colors[i].R end
	for i, b in d.bones do names[i], rest[i] = b.name, b.position end
	local uv = {}
	for i, u in d.uvs do uv[i] = { u.X, u.Y } end
	return { ids = ids, w = ws, names = names, rest = rest, tags = d.tags, uv = uv, shade = col, tris = d.tris, P = d.positions, rgb = d.colors }
end
emit({ body = mesh(bodyD), cape = mesh(capeD), head = mesh(headD) })
local chairs = {}
for id, c in Chairs.BY_ID do chairs[id] = c.parts end
emit(chairs)
local cloth = {}
for _, id in Capes.ORDER do
	local px, hex = Capes.pixels(id), {}
	for i = 0, buffer.len(px) / 4 - 1 do hex[i + 1] = string.format("%02x%02x%02x", buffer.readu8(px, i * 4), buffer.readu8(px, i * 4 + 1), buffer.readu8(px, i * 4 + 2)) end
	cloth[id] = table.concat(hex)
end
emit(cloth)
"""


def shots_of(names):
    return [(n, i, s) for n in names for i, s in enumerate(SHEETS[n][2])]


def dump(names):
    """Everything the pictures need, from the game's code."""
    import luau_body
    sys.path.insert(0, os.path.join(ROOT, "design"))
    import gen_sheets as g
    lines = [MESHES + """
local shapes = {}
-- client/Shed as it is, on just enough of a customer: a buzz cut, and everything that fell is still lying there
local laid
local function kids(t) t.WaitForChild = function(s, k) return s[k] end return t end
local heap
local Shed = assert(loadstring(SHED, "=Shed"))
setfenv(Shed, setmetatable({
	game = { GetService = function(_, name)
		return if name == "Workspace" then { BulkMoveTo = function(_, parts, cfs)
			laid = {}
			for i, p in parts do laid[i] = { cf = cfs[i], size = p.Size, color = p.Color } end
		end } else kids({ Shared = kids({ Clippings = load("shared/Clippings"), CustomerState = load("shared/CustomerState") }) })
	end },
	script = { Parent = kids({ Quality = { yieldSlice = function() end }, MeshBuilder = { build = function(d)
		local lo, hi = V3.one * 1e9, -(V3.one * 1e9)
		for _, p in d.positions do lo, hi = lo:Min(p), hi:Max(p) end
		heap = { P = d.positions, T = d.tris, rgb = d.colors, lo = lo, hi = hi }
		local part = { Size = hi - lo }
		part.Clone = function() return { Size = part.Size } end
		return { part = part }
	end } }) },
	require = function(m) return m end, task = { spawn = function(f) f() end }, Enum = { BulkMoveMode = {} },
	Vector3 = V3, Vector2 = V2, CFrame = CF, Color3 = C3, Random = RandomShim,
}, { __index = _G }))
Shed = Shed()
local function clippings(b, c, rig, capeId, hair)
	local CL, State, Orders = load("shared/Clippings"), load("shared/CustomerState"), load("shared/Orders")
	local order = Orders.generate(RandomShim.new(1), {}, true)
	local state = State.new(headD, order, 3)
	for cell, h in state.hair do state.hair[cell] = math.min(h, 0.2) end
	local layers = { { cloth = CL.cloth(b, false), moves = CL.moves(b.bones, rig.out) } }
	if c then layers[2] = { cloth = CL.cloth(c, true), moves = CL.moves(c.bones, rig.out) } end
	local view = { state = state, t = 0, cf = CF.identity, order = order, hair = { color = C3.fromHex(hair) }, body = { capeId = capeId, capeSet = true, chair = "x", cloths = function() return layers end } }
	local shed = Shed.new(view)
	for _ = 1, 60 do view.t += 1 / 30; shed:update(1 / 30) end
	return { heap = heap, laid = laid }
end
local function shot(sil, build, chair, cape, expr, rot, pos, skin, shirt, seed, hair)
	local b = BP.shape(bodyD, bodyD.bones, sil, build)
	local at = CF.new(V3.new(0, 0.6, 0.05))
	local chest = at * CF.new(pos) * CF.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z)) * at:Inverse()
	local rig = BP.new(b.bones, Chairs.get(chair), 3, sil, build)
	local hit = expr == "slapL"
	local c = cape and Cloth.rig(BP.shape(capeD, bodyD.bones, sil, build, Capes.BY_ID[cape].shape))
	local cloth = c and Cloth.new(c.net)
	rig.wrap = if c then Cloth.WRAP else 0
	local function step(to, face)
		rig:step(1 / 60, to, face)
		if cloth then cloth:step(1 / 60, rig, to) end
	end
	for _ = 1, 90 do step(CF.identity, "idle") end
	if hit then rig:hit(V3.new(26, 0, 8)) end
	for _ = 1, if hit then 10 else 90 do step(chest, expr) end
	local W, rest = world(b.bones, rig.out, chest), {}
	for _, x in b.bones do rest[x.name] = x.position end
	local ids, ws, names = {}, {}, {}
	if c then
		for name, at in world(c.bones, rig.out, chest) do W[name] = at end
		for i, x in c.bones do names[i], rest[x.name] = x.name, x.position end
		for i, k in c.skin do ids[i], ws[i] = k.ids, k.weights end
	end
	emit({ P = b.positions, N = b.normals, W = W, rest = rest, colors = BP.outfit({ skin = C3.fromHex(skin), shirt = C3.fromHex(shirt) }, seed),
		cape = c and { P = c.positions, N = c.normals, T = c.tris, ids = ids, w = ws, names = names } or false, shed = if hair then clippings(b, c, rig, cape, hair) else false })
end"""]
    lines.insert(0, "local SHED = [==[%s]==]" % open(os.path.join(ROOT, "src", "client", "Shed.luau"), encoding="utf-8").read())
    for n, i, (_, sil, build, chair, cape, expr, _) in shots_of(names):
        if sil:
            c = g.CP[FACE[expr]]["bones"].get("Chest", {}); v = lambda k: "V3.new(%f,%f,%f)" % tuple(c.get(k, [0, 0, 0]))
            q = lambda s: '"%s"' % s if s else "nil"
            seed = {"classic": 4, "broad": 9, "curvy": 6}[sil]
            lines.append("shot(%s,%s,%s,%s,%s,%s,%s,%s,%s,%d,%s)" % (q(sil), q(build), q(chair), q(cape), q(expr), v("rot"), v("pos"), q(LOOK[sil][0]), q(LOOK[sil][2]), seed, q(LOOK[sil][1] if n == "clippings" else None)))
    return luau_body.dump("\n".join(lines))


def studio(D):
    """D = what dump() read. Returns prim(part) and person(solved, skin, hair, expression, extra head turns, cape id, silhouette) -> objects to draw."""
    import numpy as np, meshkit as mk
    sys.path.insert(0, os.path.join(ROOT, "design"))
    import gen_sheets as g
    M, _, cloth, *_ = D
    lin = lambda c: np.asarray(c, float) ** 2.2
    hexc = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    cloth = {k: np.frombuffer(bytes.fromhex(v), np.uint8).reshape(128, 256, 3) / 255 for k, v in cloth.items()}
    A = {}
    def skinned(m):
        n = len(m["ids"]); ids, w = np.zeros((n, 4), int), np.zeros((n, 4))
        for i, (a, b) in enumerate(zip(m["ids"], m["w"])):
            ids[i, :len(a)] = np.array(a) - 1; w[i, :len(b)] = b
        return {**m, "ids": ids, "w": w}
    for k, m in M.items():
        A[k] = {**skinned(m), "T": np.array(m["tris"]) - 1, "tag": np.array(m["tags"]), "uv": np.array(m["uv"]), "shade": np.array(m["shade"]), "P": np.array(m["P"]), "rgb": np.array(m["rgb"])}

    def skin(m, P, W, rest, N=None):
        out, nn = np.zeros_like(P), np.zeros_like(P)
        for k in range(4):
            for b in np.unique(m["ids"][:, k]):
                sel = (m["ids"][:, k] == b) & (m["w"][:, k] > 0); name = m["names"][b]
                p, x, y, z = (np.array(v) for v in W[name]); R = np.stack([x, y, z], 1)
                out[sel] += m["w"][sel, k, None] * ((P[sel] - np.array(rest[name])) @ R.T + p)
                if N is not None: nn[sel] += m["w"][sel, k, None] * (N[sel] @ R.T)
        return out, nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)

    def textured(P, N, T, uv, shade, img, k=6):
        """Cut every triangle in k*k so vertex colours can carry the pattern."""
        g_ = [(i / k, j / k) for i in range(k + 1) for j in range(k + 1 - i)]; at = {q: n for n, q in enumerate(g_)}
        f = lambda i, j: at[(i / k, j / k)]
        F = [t for i in range(k) for j in range(k - i) for t in ([(f(i, j), f(i + 1, j), f(i, j + 1))] + ([(f(i + 1, j), f(i + 1, j + 1), f(i, j + 1))] if i + j < k - 1 else []))]
        b = np.array([(1 - u - v, u, v) for u, v in g_])
        mix = lambda a: np.einsum("vc,tc...->tv...", b, a[T]).reshape(-1, *a.shape[1:])
        P2, uv2, s2 = mix(P), mix(uv), mix(shade)
        F2 = (np.arange(len(T))[:, None, None] * len(b) + np.array(F)[None]).reshape(-1, 3)
        px = img[np.clip((uv2[:, 1] * 128).astype(int), 0, 127), np.clip((uv2[:, 0] * 256).astype(int), 0, 255)]
        n2 = mix(N)
        return P2, F2, lin(px) * s2[:, None], n2 / np.maximum(np.linalg.norm(n2, axis=1, keepdims=True), 1e-9)

    ring = np.array([(np.cos(a), np.sin(a)) for a in np.arange(20) * np.pi / 10]) / 2
    def prim(p):
        c, x, y, z = (np.array(v) for v in p["cf"]); s = np.array(p["size"])
        if p["shape"] == "box":
            V = np.array([[(-.5, .5)[i >> a & 1] for a in range(3)] for i in range(8)])
            T = np.array([(0, 2, 1), (1, 2, 3), (4, 5, 6), (5, 7, 6), (0, 1, 4), (1, 5, 4), (2, 6, 3), (3, 6, 7), (0, 4, 2), (2, 4, 6), (1, 3, 5), (3, 7, 5)])
            V, T = V[T.ravel()], np.arange(36).reshape(-1, 3)
        elif p["shape"] == "cyl":
            V = np.array([[a, h, b] for h in (-.5, .5, -.5, .5) for a, b in ring] + [[0, -.5, 0], [0, .5, 0]]); n = 20
            T = np.array([t for i in range(n) for j in ((i + 1) % n,) for t in ((i, i + n, j), (j, i + n, j + n), (80, 2 * n + i, 2 * n + j), (81, 3 * n + j, 3 * n + i))])
        else:
            V = np.array([[np.sin(b) * a[0], np.cos(b) / 2, np.sin(b) * a[1]] for b in np.linspace(0, np.pi, 9) for a in ring]); n = 20
            T = np.array([t for i in range(8) for j in range(n) for a, b in ((i * n + j, i * n + (j + 1) % n),) for t in ((a, b, a + n), (b, b + n, a + n))])
        V = (V * s) @ np.stack([x, y, z]) + c
        return V, T, np.tile(lin(p["color"]), (len(V), 1))

    head = A["head"]; hair_on = (head["tag"] == "scalp")[head["T"]].all(1)
    HN = mk.smooth_normals(head["P"], head["T"])
    def person(s, skinc, hairc, expr, sil, cape=None, turn={}):
        objs, skinc, hairc = [], hexc(skinc), hexc(hairc)
        b = A["body"]; P, N = skin(b, np.array(s["P"]), s["W"], s["rest"], np.array(s["N"]))
        tagi = np.floor(b["uv"][:, 0] * 8).astype(int)
        objs.append((P, b["T"], lin(np.array(s["colors"]))[tagi] * b["shade"][:, None], N))
        if s["cape"]:
            c = A["cape"]; T = np.array(s["cape"]["T"]) - 1
            P, N = skin(skinned(s["cape"]), np.array(s["cape"]["P"]), s["W"], s["rest"], np.array(s["cape"]["N"]))
            objs.append(textured(P, N, T, c["uv"], c["shade"], cloth[cape]))
        if s["shed"]:
            h = s["shed"]["heap"]; mid, size = (np.array(h["lo"]) + h["hi"]) / 2, np.subtract(h["hi"], h["lo"])
            for q in s["shed"]["laid"]:
                p, x, y, z = (np.array(v) for v in q["cf"])
                T = np.array(h["T"]) - 1
                objs.append(((np.array(h["P"]) - mid) * (np.array(q["size"]) / size) @ np.stack([x, y, z]) + p, T, lin(np.array(h["rgb"]) * q["color"])))
        pose = {**g.CP[FACE[expr]]["bones"]}
        for bone, add in turn.items():
            was = pose.get(bone, {}); pose[bone] = {**was, "rot": [x + y for x, y in zip(was.get("rot", [0, 0, 0]), add)]}
        W, bones = g.solve(g.CUST, pose)
        HW = {n: (W[n][0], *np.array(W[n][1]).T) for n in W}; rest = {n: bones[n]["head"] for n in W}
        P0 = head["P"]
        drop = np.isin(head["tag"], ["torso", "collar"])[head["T"]].all(1)
        Ph, _ = skin(head, P0, HW, rest)
        rgb = lin(head["rgb"]).copy(); isskin = np.isin(head["tag"], ["face", "scalp", "ear", "nose", "neck", "lid"])
        rgb[isskin] = lin(skinc); rgb[head["tag"] == "brow"] = lin(hairc)
        objs.append((Ph, head["T"][~drop], rgb))
        th = {"classic": 0.16, "broad": 0.11, "curvy": 0.3}[sil]
        Pp, _ = skin(head, P0 + HN * th * (1 + 0.12 * np.sin(P0[:, :1] * 9 + P0[:, 2:] * 5)), HW, rest)
        used, T = np.unique(head["T"][hair_on], return_inverse=True)
        objs.append((Pp[used], T.reshape(-1, 3), np.tile(lin(hairc), (len(used), 1))))
        return objs
    import bpy; bpy.context.scene.view_settings.view_transform = "Standard"
    return prim, person


def check_fit(s, body, seat, label):
    """Test the actual skinned surfaces against the decoded chair triangles.
    Do not count trouser compression into the seat or rubber sole contact.
    Crossings at any other part of the customer fail the fit check.
    """
    import numpy as np
    from mathutils.bvhtree import BVHTree

    def tree(p, t):
        return BVHTree.FromPolygons(p, t, all_triangles=True)

    chair = tree(seat["p"], (np.array(seat["t"])-1).tolist())
    for data, bind, tris, cape in ((body, s, body["tris"], False),
                                   (s["cape"], s["cape"], s["cape"]["T"], True)):
        t = np.array(tris)-1
        p = np.zeros_like(bind["P"], dtype=float)
        for i, (ids, weights) in enumerate(zip(data["ids"],data["w"])):
            for j, w in zip(ids, weights):
                name = data["names"][j-1]
                cf = np.array(s["W"][name])
                p[i] += w * ((np.array(bind["P"][i])-s["rest"][name]) @ cf[1:] + cf[0])
        for _, j in chair.overlap(tree(p.tolist(), t.tolist())):
            center = p[t[j]].mean(0)
            tag = "cape" if cape else body["tags"][t[j,0]]
            if tag == "pants" and center[1] < -1.19 and center[2] > -.55:
                continue
            if tag == "sole" and center[1] < -2:
                continue
            raise AssertionError((label, tag, center.tolist()))


def pictures(names):
    import meshkit as mk
    import numpy as np
    D = json.load(open(os.path.join(OUT, "dump.json")))
    prim, person = studio(D)
    solved = D[3:]
    seats = json.load(open(os.path.join(OUT, "seats.json")))
    solved = iter(solved)
    if "fit" in names:
        for name, i, shot in shots_of(["fit"]):
            check_fit(next(solved), D[0]["body"], seats[shot[3]], shot[:6])
        print("Passed", i+1, "chair contact checks")
        return
    for name, i, (cap, sil, build, chair, cape, expr, view) in shots_of(names):
        seat = seats[chair]
        objs = [(np.array(seat["p"]), np.array(seat["t"])-1, np.array(seat["c"])**2.2, np.array(seat["n"]))]
        if sil:
            objs += person(next(solved), *LOOK[sil][:2], expr, sil, cape)
            if expr == "drink":
                objs.append(prim({"shape": "cyl", "cf": [CUP, [1, 0, 0], [0, .88, -.47], [0, .47, .88]], "size": [0.4, 0.6, 0.4], "color": [0.75, 0.9, 1]}))
        mk.bl_render(objs, os.path.join(OUT, "%s_%02d" % (name, i)), [("x", *view)], size=(720, 720))


def main():
    import luau_body
    names = [n for n in sys.argv[1:] if n in SHEETS] or list(SHEETS)
    os.makedirs(OUT, exist_ok=True)
    json.dump(dump(names), open(os.path.join(OUT, "dump.json"), "w"))
    seats = luau_body.dump("""
local md, seats = load("shared/MeshData"), {}
for id in load("shared/Chairs").BY_ID do
    local d = md.decode(load("shared/meshes/Chair_" .. id))
    seats[id] = {p=d.positions, n=d.normals, t=d.tris, c=d.colors}
end
emit(seats)""")[0]
    json.dump(seats, open(os.path.join(OUT, "seats.json"), "w"))
    r = subprocess.run([BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    if "fit" in names:
        print("Passed", len(SHEETS["fit"][2]), "chair contact checks")
        return
    from PIL import Image, ImageDraw, ImageEnhance, ImageFont
    font = ImageFont.truetype("arialbd.ttf", 20)
    for n in names:
        file, cols, shots = SHEETS[n]; z = 400
        band = 40 if n in ("chairs", "capes") else 0
        im = Image.new("RGB", (cols * z, -(-len(shots) // cols) * (z+band)), "#fff9ec")
        d = ImageDraw.Draw(im)
        for i, s in enumerate(shots):
            x, y = i % cols * z, i // cols * (z+band)
            frame = Image.open(os.path.join(OUT, "%s_%02d_x.png" % (n, i))).convert("RGB")
            im.paste(ImageEnhance.Brightness(frame).enhance(1.4).resize((z,z),Image.LANCZOS),(x,y+band))
            if band:
                d.text((x+15,y+8),s[0],font=font,fill="#153e36")
            else:
                d.text((x+10,y+8),s[0],font=font,fill="white",stroke_width=2,stroke_fill="#2a2140")
        im.save(os.path.join(ROOT, "design", "png", file), quality=92 if band else 88); print("wrote", file)


if __name__ == "__main__":
    if "fit" in sys.argv:
        SHEETS = {"fit": ("", 5, [("fit", s, b, chair, cape, e, None) for chair, _, cape in TIERS
                  for s, b in (("classic","regular"),("broad","round"),("curvy","slim"))
                  for e in ("idle","annoyed","happy")])}
    try:
        import bpy
    except ImportError:
        main()
    else:
        pictures(sys.argv[sys.argv.index("--") + 1:])
