"""Renders the order ticket's portraits: the game's own head wearing each haircut, in layers the HUD tints per customer.

    python tools/hud/heads.py <out dir> [--blender path/to/blender.exe]      (needs tools/analysis/bin/luau.exe, see check.ps1)

Per view (front, side): skin_, eyes_, iris_, lips_, lids_, brow_ (one head for all: FACE) and, front, chin_ (the skin without the neck), hair_<haircut>, own_<hairstyle they
came with>, beard_<kind>, glasses_<kind>; side: map_<haircut> (the hair painted in the colour of the clipper guard each part needs). White
layers take the customer's colour. zones.json = where on the map each guard's patch sits. All pictures of a view share one canvas, so they stack.
"""
import glob, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
STYLES = ["trim", "buzz", "lowfade", "highfade", "taper", "mohawk", "burstfade", "curtains"]
OWN = ["classic", "long", "curly", "spiky", "crown", "horseshoe", "rattail", "mullet", "quiff", "bowl"]     # Shared.Looks.HAIR
GLASSES = ["round", "square", "shades"]
BEARDS = ["moustache", "handlebar", "goatee", "full", "chinstrap", "stubble"]      # of Shared.Looks; goatee and full without their moustache
GUARDS = [0.05, 0.2, 0.4, 0.6, 0.8]                                     # Config.GUARDS
GUARD_COLORS = ["#F7F4EC", "#9BE04A", "#FF7A59", "#F0559B", "#4C7DF0"]      # the snap-on guards of design/gen_clippers.py; Ui.GUARD
HAIR = (35, 25, 20)                                                    # of the one who sits for the pictures
# view -> turn, studs across the picture, height of its middle. Side: from behind their ear, where every fade is. Front: room for the biggest hair.
VIEWS = {"front": (0, 3.9, 3.09), "side": (-118, 2.95, 3.05)}
PX = 640
NECK, JAW = (1.66, 0), (2.3, 0.6)     # skin is drawn above this height, + studs per stud towards the back: the end of the bust, the line under the chin
# the face that stands for everybody (fields of Faces.traits): a round jaw, a small nose, lids at rest, a little smile, no marks of anybody's own
FACE = dict(
    face=dict(jaw=0, forehead=0, cheek=0.03, chinDrop=0, chinJut=0.03), eyes=dict(size=1.2, spacing=0.02), ears=dict(size=1, out=8), mouth=1.05, marks=[], freckles=0,
    nose=dict(wide=[0.8, 0.85, 1.05, 1], fwd=[0, 0, 0, 0], deep=0.85, tall=0.8, turn=0.25, drop=0, tip=0, flare=0, lump=0, crook=0),
    brows=dict(thick=1.1, len=1, tilt=0, arch=0.045, raise_=0, uni=False),
    shape=dict(temple=0, cheek=0.04, jaw=-0.02, corner=0, chinW=0.1, long=0, crown=0, gaunt=0, bone=0, jowl=0, neck=-0.2, ridge=0, cleft=0, hood=25, low=11, tilt=0,
               iris=1.25, eyeY=0, bags=0, lash=0, upper=1, lower=1.15, corner2=0.065, smirk=0, bow=0.01, pout=0, lipY=0, lobe=0))
FACE["brows"]["raise"] = FACE["brows"].pop("raise_")
# the lips as Variety paints them: the mesh's own lip cells are far coarser and came out ragged
LIPS = """
local who = PEOPLE[1]
local c = C3.fromRGB
local d = Variety.morph(head, who.seed, { skin = c(table.unpack(who.skin)), hair = c(table.unpack(who.hair)), eyes = c(table.unpack(who.eyes)) }, who.name) -- the same face as below: scale 1
local B, K, P, N, T = d.base or d, 24, {}, {}, {}
for _, t in d.tris do
	local a, b, c = B.positions[t[1]], B.positions[t[2]], B.positions[t[3]]
	local near = (d.tags[t[1]] == "face" or d.tags[t[1]] == "lip") and math.abs(a.X) < 0.6 and math.abs(a.Y - 2.5) < 0.3 and a.Z < -0.5
	local function at(i, j)
		local u, v = i / K, j / K
		local n = (d.normals[t[1]] * (1 - u - v) + d.normals[t[2]] * u + d.normals[t[3]] * v).Unit
		table.insert(P, d.positions[t[1]] * (1 - u - v) + d.positions[t[2]] * u + d.positions[t[3]] * v + n * 0.012)
		table.insert(N, n)
		return #P
	end
	local function small(p, q, r)
		local u, v = (p[1] + q[1] + r[1]) / 3 / K, (p[2] + q[2] + r[2]) / 3 / K
		if Variety.lip(a * (1 - u - v) + b * u + c * v) > 0.5 then
			table.insert(T, { at(p[1], p[2]), at(q[1], q[2]), at(r[1], r[2]) })
		end
	end
	for i = 0, if near then K - 1 else -1 do
		for j = 0, K - 1 - i do
			small({ i, j }, { i + 1, j }, { i, j + 1 })
			if i + j < K - 1 then
				small({ i + 1, j }, { i + 1, j + 1 }, { i, j + 1 })
			end
		end
	end
end
print("lips")
print(vec(P))
print(vec(N))
print(faces(T))
"""


def render(path, out):
    import bpy
    import numpy as np
    from mathutils import Euler, Vector
    world = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)     # Roblox (x, y, z) -> Blender
    nums = lambda line, w, t=float: np.array(line.split(), t).reshape(-1, w)
    lin = lambda h: np.array([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)])
    everybody, lines = [], iter(open(path).read().split("\n"))
    piece = lambda: (nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int))
    for line in lines:
        if line == "lips":
            lips = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
        if not line.startswith("head"):
            continue
        h = {"P": nums(next(lines), 3), "N": nums(next(lines), 3), "UV": nums(next(lines), 2), "T": nums(next(lines), 3, int), "tags": np.array(next(lines).split())}
        h["rgb"] = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255.0
        assert next(lines) == "cut"
        h["cells"], h["len"] = nums(next(lines), 3), np.array(next(lines).split(), float)
        assert next(lines) == "part"
        h["hair"], h["extra"] = piece(), []
        while next(lines) == "part":
            h["extra"].append(piece())
        everybody.append(h)
    everybody = iter(everybody)
    heads, own, beards, glasses = ({k: next(everybody) for k in keys} for keys in (STYLES, OWN, BEARDS, GLASSES))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    def material(kind, value=None, above=None):
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        nt, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.5
        if value is not None and kind == "flat" and value[0] < 0.1:
            b.inputs["Specular IOR Level"].default_value = 0       # black, not grey
        if kind == "holdout":
            nt.links.new(nt.nodes.new("ShaderNodeHoldout").outputs[0], nt.nodes["Material Output"].inputs[0])
        elif kind == "image":
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = value
            nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
            if value.name == "stubble":
                nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        elif kind in ("vertex", "guards"):
            t = nt.nodes.new("ShaderNodeVertexColor")
            t.layer_name = "Col"
            last = t.outputs["Color"]
            if kind == "guards":                                    # length -> the guard nearest to it, with a crisp border
                r = nt.nodes.new("ShaderNodeValToRGB")
                r.color_ramp.interpolation = "CONSTANT"
                for i, c in enumerate(GUARD_COLORS):
                    e = r.color_ramp.elements[i] if i < 2 else r.color_ramp.elements.new(1)
                    e.position = 0 if i == 0 else (GUARDS[i - 1] + GUARDS[i]) / 2
                    e.color = (*lin(c), 1)
                nt.links.new(last, r.inputs["Fac"])
                last = r.outputs["Color"]
            nt.links.new(last, b.inputs["Base Color"])
        else:
            b.inputs["Base Color"].default_value = (*value, 1)
        if above:                                                   # nothing below the plane
            end = nt.nodes["Material Output"].inputs[0]
            at, dot, over, mix = (nt.nodes.new("ShaderNode" + k) for k in ("NewGeometry", "VectorMath", "Math", "MixShader"))
            dot.operation, dot.inputs[1].default_value = "DOT_PRODUCT", (0, -above[1], 1)
            over.operation, over.inputs[1].default_value = "GREATER_THAN", above[0]
            nt.links.new(at.outputs["Position"], dot.inputs[0])
            nt.links.new(dot.outputs["Value"], over.inputs[0])
            nt.links.new(over.outputs[0], mix.inputs[0])
            nt.links.new(nt.nodes.new("ShaderNodeBsdfTransparent").outputs[0], mix.inputs[1])
            nt.links.new(end.links[0].from_socket, mix.inputs[2])
            nt.links.new(mix.outputs[0], end)
        return m

    def mesh(P, N, T, colors=None, uv=None):
        T = T.copy()
        away = (np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * N[T].sum(1)).sum(1) < 0
        T[away] = T[away][:, ::-1]
        me = bpy.data.meshes.new("m")
        me.from_pydata((P @ world.T).tolist(), [], T.tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        ob = bpy.data.objects.new("m", me)
        sc.collection.objects.link(ob)
        me.normals_split_custom_set_from_vertices((N @ world.T).tolist())
        if colors is not None:
            me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate([colors, np.ones((len(colors), 1))], 1).ravel().astype(np.float32))
        if uv is not None:
            me.uv_layers.new().data.foreach_set("uv", (uv[T.ravel()] * [1, -1] + [0, 1]).ravel())
        return ob

    first = heads["buzz"]
    def picture(name, rgb, alpha, above=None):
        im = bpy.data.images.new(name, 512, 512, alpha=True)
        im.alpha_mode = "CHANNEL_PACKED"
        im.pixels.foreach_set(np.dstack([rgb, alpha]).astype(np.float32).ravel())
        return material("image", im, above)
    grey = (0.62, 0.62, 0.62)
    hold, white, chin, skin = material("holdout"), material("flat", grey, NECK), material("flat", grey, JAW), picture("skin", first["rgb"], np.ones((512, 512)))
    # stubble is painted: how far the skin went towards the hair colour (Variety.paint: 0.7 of it)
    bare, dark = first["rgb"][..., 0], 0.7 * HAIR[0] / 255
    grown = np.clip((bare - beards["stubble"]["rgb"][..., 0]) / np.maximum(bare - dark, 0.1), 0, 1)
    stubble = picture("stubble", np.full((512, 512, 3), 0.6), np.where(grown > 0.03, grown, 0), JAW)
    dark_iris = material("flat", (0.02, 0.02, 0.03))                # what shows between the tinted iris and the pupil
    LAYER = {"skin": "face nose ear neck scalp lip".split(), "lids": ["lid"], "iris": ["eye"], "eyes": "eyewhite pupil mouth tongue".split(), "brow": ["brow"]}
    parts = {}
    for key, tags in LAYER.items():
        t = np.isin(first["tags"][first["T"]], tags)
        parts[key] = mesh(first["P"], first["N"], first["T"][t.any(1) & ~(first["tags"][first["T"]] == "torso").any(1)], uv=first["UV"])
    parts["lips"] = mesh(*lips)
    for kind, h in beards.items():
        if h["extra"]:
            P, N, C, T = h["extra"][-1]                                # a moustache comes first, the patch on the chin after it
            parts["beard_" + kind] = mesh(P, N, T, np.repeat(C[:, :1] * 255 / HAIR[0] * 0.62, 3, 1))
    for kind, h in glasses.items():
        (P, N, C, T), = h["extra"]
        parts["glasses_" + kind] = mesh(P, N, T, C ** 2.2 * 0.62)      # white frames, dark lenses
    guard = lambda l: np.abs(np.array(GUARDS)[None] - l[:, None]).argmin(1)
    for style, h in [("hair_" + k, h) for k, h in heads.items()] + [("own_" + k, h) for k, h in own.items()]:
        P, N, _, T = h["hair"]
        length = []
        for p in np.array_split(P, max(1, len(P) // 500)):          # the scalp cells round each hair vertex, near ones first
            w = 1 / (((p[:, None] - h["cells"][None]) ** 2).sum(-1) + 1e-4) ** 4
            length.append((w * h["len"]).sum(1) / w.sum(1))
        length = np.concatenate(length)
        parts[style] = mesh(P, N, T, np.repeat((0.3 + 0.35 * np.clip(length / 0.4, 0, 1))[:, None], 3, 1))
        if style.startswith("hair_"):
            parts["map_" + style[5:]] = mesh(P, N, T, np.repeat(length[:, None], 3, 1))

    def light(loc, energy, size):
        d = bpy.data.lights.new("l", "SUN")
        d.energy, d.angle = energy, size
        ob = bpy.data.objects.new("l", d)
        ob.rotation_euler = Vector(loc).to_track_quat("Z", "Y").to_euler()
        sc.collection.objects.link(ob)
        suns.append((ob, Vector(loc)))
    suns = []
    light((-3, -5, 6), 2.7, 0.25)
    light((5, -6, 1), 0.7, 0.8)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background") or sc.world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (1, 1, 1, 1), 0.6
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    eye = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(eye)
    sc.camera = eye
    sc.render.resolution_x, sc.render.resolution_y = PX, PX
    sc.render.film_transparent = True
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising = 40, True
    sc.view_settings.view_transform = "Standard"

    def shoot(name, view, show, mats, hidden=()):
        turn, cam.ortho_scale, mid = VIEWS[view]
        a = np.radians(turn)
        c = np.array([0, mid, 0.1]) @ world.T
        d = np.array([np.sin(a), -np.cos(a), 0.0])          # the customer turned so that they look to the right
        eye.location = c + d * 30
        eye.rotation_euler = (np.pi / 2, 0, a)
        for ob, at in suns:                                     # the studio turns with the camera
            v = Vector(at)
            v.rotate(Euler((0, 0, a)))
            ob.rotation_euler = v.to_track_quat("Z", "Y").to_euler()
        for key, ob in parts.items():
            ob.hide_render = key not in show and key not in hidden
            ob.data.materials.clear()
            ob.data.materials.append(mats.get(key, hold) if key in show else hold)
        sc.render.filepath = os.path.join(out, f"{name}_{view}.png")
        bpy.ops.render.render(write_still=True)

    body = ("skin", "lids", "eyes", "iris")
    for view in VIEWS:
        shoot("skin", view, ("skin", "lids"), {"skin": white, "lids": white}, ("eyes", "iris"))
        shoot("eyes", view, ("eyes", "iris"), {"eyes": skin, "iris": dark_iris}, ("skin", "lids"))
        shoot("iris", view, ("iris",), {"iris": white}, body)
        shoot("lips", view, ("lips",), {"lips": white}, ("skin", "eyes"))
        shoot("lids", view, ("lids",), {"lids": white}, body)
        shoot("brow", view, ("brow",), {"brow": white}, body)
    shoot("chin", "front", ("skin", "lids"), {"skin": chin, "lids": white}, ("eyes", "iris"))
    zones = {}
    vert, bands = material("vertex"), material("guards")
    for kind in BEARDS[:-1]:
        shoot("beard_" + kind, "front", ("beard_" + kind,), {"beard_" + kind: vert}, body)
    shoot("beard_stubble", "front", ("skin",), {"skin": stubble}, ("eyes", "iris", "lips"))
    for kind in GLASSES:
        shoot("glasses_" + kind, "front", ("glasses_" + kind,), {"glasses_" + kind: vert}, body)
    for style in OWN:
        shoot("own_" + style, "front", ("own_" + style,), {"own_" + style: vert}, body)
    for style, h in heads.items():
        shoot("hair_" + style, "front", ("hair_" + style,), {"hair_" + style: vert}, body)
        shoot("map_" + style, "side", ("map_" + style,), {"map_" + style: bands}, body)
        # where each guard's patch is on the map: the middle of its cells that face the camera
        turn, wide, mid = VIEWS["side"]
        a = np.radians(turn)
        C, g = (h["cells"] - [0, mid, 0.1]) @ world.T, guard(h["len"])
        right, toward = np.array([np.cos(a), np.sin(a), 0]), np.array([np.sin(a), -np.cos(a), 0])
        out_ = C / np.linalg.norm(C, axis=1)[:, None]
        rows = []
        for k in range(5):
            sel = (g == k) & (out_ @ toward > 0.15)
            if sel.sum() >= 4:
                flat = np.stack([C @ right / wide + 0.5, 0.5 - C[:, 2] / wide], 1)
                here = flat[sel]
                spot = here[np.argmin(np.linalg.norm(here - here.mean(0), axis=1))]
                rows.append([k + 1, round(float(spot[0]), 3), round(float(spot[1]), 3), int((g == k).sum())])
        zones[style] = rows
    json.dump(zones, open(os.path.join(out, "zones.json"), "w"), indent=1)


if __name__ == "__main__":
    if "--" in sys.argv:
        render(*sys.argv[sys.argv.index("--") + 1:])
    else:
        sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
        import render_faces as rf
        out = os.path.abspath(sys.argv[1])
        os.makedirs(out, exist_ok=True)
        one = dict(rf.people(False, False)[6], hair=HAIR, scale=(1, 1, 1), traits=dict(FACE, glasses=False))
        path = rf.dump([dict(one, cut=s) for s in STYLES] + [dict(one, wears=s) for s in OWN] + [dict(one, cut="buzz", beard=b) for b in BEARDS]
                       + [dict(one, cut="buzz", traits=dict(FACE, glasses=dict(kind=k))) for k in GLASSES], script=LIPS)
        exes = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))
        exe = sys.argv[sys.argv.index("--blender") + 1] if "--blender" in sys.argv else exes[-1]
        subprocess.run([exe, "--background", "--factory-startup", "--python", __file__, "--", path, out], check=True)
