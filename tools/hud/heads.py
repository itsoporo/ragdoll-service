"""Renders the order ticket's portraits: the game's own head wearing each haircut, in layers the HUD tints per customer.

    python tools/hud/heads.py <out dir> [--blender path/to/blender.exe]      (needs tools/analysis/bin/luau.exe, see check.ps1)

Per view (front, side): skin_, eyes_, lips_, lids_ (one head for all) and hair_<style> (front), map_<style> (side: the hair painted
in the colour of the clipper guard each part needs). White layers take the customer's colour. zones.json = where on the map each guard's
patch sits. All pictures share one canvas per view, so they stack.
"""
import glob, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
STYLES = ["trim", "buzz", "lowfade", "highfade", "taper", "mohawk", "burstfade", "curtains", "long"]     # long = nobody cuts it (hairTarget 1)
GUARDS = [0.05, 0.2, 0.4, 0.6, 0.8]                                     # Config.GUARDS
GUARD_COLORS = ["#F7F4EC", "#9BE04A", "#FF7A59", "#F0559B", "#4C7DF0"]      # the snap-on guards of design/gen_clippers.py; Ui.GUARD
YAW = {"front": 0, "side": -118}     # side: from behind their ear, where every fade is
W, H, PX = 2.75, 2.75, 640


def render(path, out):
    import bpy
    import numpy as np
    from mathutils import Euler, Vector
    world = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)     # Roblox (x, y, z) -> Blender
    nums = lambda line, w, t=float: np.array(line.split(), t).reshape(-1, w)
    lin = lambda h: np.array([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)])
    heads, lines = {}, iter(open(path).read().split("\n"))
    for line in lines:
        if not line.startswith("head"):
            continue
        h = {"P": nums(next(lines), 3), "N": nums(next(lines), 3), "UV": nums(next(lines), 2), "T": nums(next(lines), 3, int), "tags": np.array(next(lines).split())}
        h["rgb"] = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255.0
        assert next(lines) == "cut"
        h["cells"], h["len"] = nums(next(lines), 3), np.array(next(lines).split(), float)
        assert next(lines) == "part"
        h["hair"] = (nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int))
        heads[STYLES[len(heads)]] = h

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    def material(kind, value=None):
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        nt, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.5
        if kind == "holdout":
            nt.links.new(nt.nodes.new("ShaderNodeHoldout").outputs[0], nt.nodes["Material Output"].inputs[0])
        elif kind == "image":
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = value
            nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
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
    img = bpy.data.images.new("skin", 512, 512)
    img.pixels.foreach_set(np.concatenate([first["rgb"], np.ones((512, 512, 1))], 2).astype(np.float32).ravel())
    hold, white, skin = material("holdout"), material("flat", (0.62, 0.62, 0.62)), material("image", img)
    LAYER = {"skin": "face nose ear neck scalp".split(), "lids": ["lid"], "lips": ["lip"], "eyes": "eye eyewhite pupil mouth tongue".split(), "brow": ["brow"]}
    parts = {}
    for key, tags in LAYER.items():
        t = np.isin(first["tags"][first["T"]], tags)
        T = first["T"][t.all(1)] if key == "lips" else first["T"][t.any(1) & ~(first["tags"][first["T"]] == "torso").any(1)]
        parts[key] = mesh(first["P"], first["N"], T, uv=first["UV"])
    guard = lambda l: np.abs(np.array(GUARDS)[None] - l[:, None]).argmin(1)
    for style, h in heads.items():
        P, N, _, T = h["hair"]
        length = []
        for p in np.array_split(P, max(1, len(P) // 500)):          # the scalp cells round each hair vertex, near ones first
            w = 1 / (((p[:, None] - h["cells"][None]) ** 2).sum(-1) + 1e-4) ** 4
            length.append((w * h["len"]).sum(1) / w.sum(1))
        length = np.concatenate(length)
        parts["hair_" + style] = mesh(P, N, T, np.repeat((0.3 + 0.35 * np.clip(length / 0.4, 0, 1))[:, None], 3, 1))
        parts["map_" + style] = mesh(P, N, T, np.repeat(length[:, None], 3, 1))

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
    cam.type, cam.ortho_scale = "ORTHO", W
    eye = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(eye)
    sc.camera = eye
    sc.render.resolution_x, sc.render.resolution_y = PX, PX
    sc.render.film_transparent = True
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising = 40, True
    sc.view_settings.view_transform = "Standard"
    mid = np.array([0, 3.03, 0.1])

    def shoot(name, view, show, mats, hidden=()):
        a = np.radians(YAW[view])
        c = mid @ world.T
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

    body = ("skin", "lids", "eyes")
    for view in YAW:
        shoot("skin", view, ("skin", "lids"), {"skin": white, "lids": white}, ("eyes",))
        shoot("eyes", view, ("eyes",), {"eyes": skin}, ("skin", "lids"))
        shoot("lips", view, ("lips",), {"lips": white}, ("skin", "eyes"))
        shoot("lids", view, ("lids",), {"lids": white}, ("skin", "eyes"))
    zones = {}
    vert, bands = material("vertex"), material("guards")
    for style, h in heads.items():
        shoot("hair_" + style, "front", ("hair_" + style, "brow"), {"hair_" + style: vert, "brow": white}, body)
        shoot("map_" + style, "side", ("map_" + style,), {"map_" + style: bands}, body)
        # where each guard's patch is on the map: the middle of its cells that face the camera
        a = np.radians(YAW["side"])
        C, g = (h["cells"] - mid) @ world.T, guard(h["len"])
        right, toward = np.array([np.cos(a), np.sin(a), 0]), np.array([np.sin(a), -np.cos(a), 0])
        out_ = C / np.linalg.norm(C, axis=1)[:, None]
        rows = []
        for k in range(5):
            sel = (g == k) & (out_ @ toward > 0.15)
            if sel.sum() >= 4:
                flat = np.stack([C @ right / W + 0.5, 0.5 - C[:, 2] / H], 1)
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
        # number 7 of design/png/12_faces.png: no hat, no glasses, a plain friendly face
        who = [dict(rf.people(False, False)[6], cut=s) for s in STYLES]
        path = rf.dump(who)
        exes = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))
        exe = sys.argv[sys.argv.index("--blender") + 1] if "--blender" in sys.argv else exes[-1]
        subprocess.run([exe, "--background", "--factory-startup", "--python", __file__, "--", path, out], check=True)
