"""make.py runs this inside Blender: renders the shipped modules (decoded from their Luau, not the source meshes) to
tools/blender/_out/decor_more/<id>_<view>.png. Arguments after "--": views, then ids. Older pieces work too."""
import base64, json, re, sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE.parent / "_out/decor_more"
VIEWS = dict(hero=(.62, .42, 1.25), front=(0, 0, 1), side=(1, 0, 0), back=(-.6, .35, -1.2), top=(0, 1, .001))      # x right, y up, z at the viewer


def decode(name):
    s = (ROOT / f"src/shared/meshes/decor/{name}.luau").read_text(encoding="utf8")
    num = lambda k: np.array([float(v) for v in re.search(r"\b" + k + r" = \{([^}]*)\}", s)[1].split(",")])
    n, t = map(int, re.search(r"n = (\d+), t = (\d+)", s).groups())
    blob = base64.b64decode(re.search(r'data = \{"([^"]*)"', s)[1])
    at = 0

    def take(kind, count):
        nonlocal at
        a = np.frombuffer(blob, kind, count, at)
        at += a.nbytes
        return a
    lo, hi = num("lo"), num("hi")
    P = lo + take("<u2", 3 * n).reshape(n, 3) / 65535 * (hi - lo)
    x, y = (take("u1", 2 * n).reshape(n, 2) / 255 * 2 - 1).T
    z = 1 - abs(x) - abs(y)
    fx, fy = (1 - abs(y)) * np.where(x >= 0, 1, -1), (1 - abs(x)) * np.where(y >= 0, 1, -1)
    N = np.stack([np.where(z < 0, fx, x), np.where(z < 0, fy, y), z], 1)
    take("<u2", 2 * n)
    colors = np.array([[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] for h in re.findall("#(......)", re.search(r"colors = \{(.*)\}", s)[1])])
    C, tag = colors[take("u1", n)], take("u1", n)
    take("u1", 8 * n)
    T = take("<u2", 3 * t).reshape(t, 3).astype(int)
    assert at == len(blob)
    return P, N / np.linalg.norm(N, axis=1, keepdims=True), C, tag, T, bool(re.search('kind = "(screen|flicker)"', s))


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = 32, True, 4
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sky = sc.world.node_tree.nodes["Background"].inputs
    sky[0].default_value, sky[1].default_value = (.95, .93, .9, 1), .62
    for d, e, size in (((-.6, -1.0, .9), 2.6, .25), ((.9, -.5, .25), .55, .6)):
        l = bpy.data.lights.new("sun", "SUN")
        l.energy, l.angle = e, size
        ob = bpy.data.objects.new("sun", l)
        ob.rotation_euler = Vector([-v for v in d]).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(ob)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def material(name, color=None, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = .9 if color else .42          # SmoothPlastic
    b.inputs["Specular IOR Level"].default_value = .35
    if color:
        b.inputs["Base Color"].default_value = color
        return m
    c = n.new("ShaderNodeVertexColor")
    c.layer_name = "Col"
    l.new(c.outputs[0], b.inputs["Base Color"])
    if glow:
        l.new(c.outputs[0], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = glow
    return m


def main(names, views):
    OUT.mkdir(parents=True, exist_ok=True)
    book = {re.sub("[^a-z0-9]+", "_", i["name"].lower()).strip("_"): i["placement"] for f in ("decor", "decor_more") for i in json.loads((ROOT / f"design/art/{f}.json").read_text(encoding="utf8"))["items"]}
    sc, cam = scene()
    mats, paper = [material("plastic"), material("glow", glow=.8)], material("floor", (.86, .7, .46, 1))
    bl = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)            # Roblox's front (-Z) looks along Blender's -Y
    for name in names:
        P, N, C, tag, T, lit = decode(name)
        q, place = bl(P), book[name]
        me = bpy.data.meshes.new(name)
        me.from_pydata(q.tolist(), [], T.tolist())
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(bl(N).tolist())
        lin = np.where(C <= .04045, C / 12.92, ((C + .055) / 1.055) ** 2.4)
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[lin, np.ones(len(C))].astype("f").ravel())
        for m in mats:
            me.materials.append(m)
        if lit:
            me.polygons.foreach_set("material_index", (tag[T[:, 0]] == 1).astype("i"))
        obs = [bpy.data.objects.new(name, me)]
        s = 60
        ground = [(-s, s, 0), (-s, -s, 0), (s, -s, 0), (s, s, 0)] if place in ("floor", "counter") else [(-s, 0, -s), (s, 0, -s), (s, 0, s), (-s, 0, s)] if place == "wall" else None
        if ground:
            fm = bpy.data.meshes.new("floor")
            fm.from_pydata(ground, [], [(0, 1, 2, 3)])
            fm.materials.append(paper)
            obs.append(bpy.data.objects.new("floor", fm))
        for ob in obs:
            sc.collection.objects.link(ob)
        lo, hi = q.min(0), q.max(0)
        mid, far = Vector((lo + hi) / 2), float(np.linalg.norm(hi - lo))
        for v in views:
            x, y, z = VIEWS[v]
            if v == "hero" and place == "ceiling":
                y = -.25
            if v == "back" and place == "wall":
                x, y, z = -1, -.45, .9              # its other side, from below
            d = Vector((x, -z, y)).normalized()
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            cam.data.clip_end = 500
            sc.render.resolution_x = sc.render.resolution_y = 640 if v == "hero" else 400
            cam.location = mid + d * far * 4
            if v in ("hero", "back"):
                cam.data.type, cam.data.lens = "PERSP", 75
                R = np.array(cam.rotation_euler.to_matrix())
                p = (q - np.array(mid)) @ R
                mx = (p[:, :2].min(0) + p[:, :2].max(0)) / 2
                need = (np.abs(p[:, :2] - mx).max(1) / (np.tan(cam.data.angle / 2) * .92) + p[:, 2]).max()
                cam.location = mid + Vector(R @ np.array([*mx, need]))
            else:
                cam.data.type, cam.data.ortho_scale = "ORTHO", max((hi - lo).max() * 1.08, .1)
            sc.render.filepath = str(OUT / f"{name}_{v}.png")
            bpy.ops.render.render(write_still=True)
        for ob in obs:
            bpy.data.objects.remove(ob)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    main(a[1:], a[0].split(","))
