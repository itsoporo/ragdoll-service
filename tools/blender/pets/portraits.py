"""Render decoded modules, optionally in inspection poses (append 'check')."""

import math
import re
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import ART, HERE, HEIGHTS, OUT
from decor_more import render


def read(name):
    p, n, c, tags, t, _ = render.decode("../pets/" + name)
    src = (OUT / (name + ".luau")).read_text()
    names = re.findall(r'"(\w+)"', re.search(r"tags = \{(.*)\}", src)[1])
    assert np.ptp(tags[t], axis=1).max() == 0 and set(tags) == set(range(len(names)))
    assert abs(p[:, 1].min()) < 0.0001 and abs(p[:, 1].max() - HEIGHTS[name]) < 0.0001
    assert (p[tags == 1, 2].mean() < 0) and len(t) <= 2500 and len(src) < 190000
    assert np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1).min() > 1e-11
    pivots = {
        key: np.fromstring(v, sep=",") for key, v in re.findall(r"(\w+) = \{([^{}]+)\}", re.search(r"pivots = \{(.*)\}", src)[1])
    }
    assert set(names) == set(pivots)
    for key, v in pivots.items():
        if key.endswith(("L", "R")):
            assert v[0] * (1 if key.endswith("R") else -1) > 0
    return p, n, c, tags, t, names, pivots


def bl(a):
    return np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)


def make(sc, name):
    p, n, c, tags, t, names, pivots = read(name)
    mat = render.material("coat")
    mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.67
    pieces = {}
    for i, key in enumerate(names):
        use = tags == i
        idx = use.cumsum() - 1
        me = bpy.data.meshes.new(key)
        me.from_pydata(bl(p[use] - pivots[key]).tolist(), [], idx[t[use[t[:, 0]]]].tolist())
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(bl(n[use]).tolist())
        rgb = c[use]
        lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set(
            "color", np.c_[lin, np.ones(len(rgb))].astype("f").ravel()
        )
        me.materials.append(mat)
        ob = bpy.data.objects.new(key, me)
        sc.collection.objects.link(ob)
        ob.parent = pieces.get("body")
        ob.location = bl(np.array([pivots[key] - (pivots["body"] if ob.parent else 0)]))[0]
        pieces[key] = ob
    return pieces


def pose(pieces, amount):
    for k, ob in pieces.items():
        a = (1 if k.endswith("L") else -1) * amount
        if k.startswith("leg"):
            ob.rotation_euler.x = math.radians(17 * a * (-1 if "B" in k else 1))
        elif k.startswith("wing"):
            ob.rotation_euler.y = math.radians(18 * abs(a) * (1 if k.endswith("L") else -1))
        elif k == "head":
            ob.rotation_euler.x = math.radians(23 * amount)
        elif k == "tail":
            ob.rotation_euler.z = math.radians(24 * amount)


def shoot(sc, cam, pieces, path, angle, elevation, size, samples):
    bpy.context.view_layer.update()
    q = np.array([ob.matrix_world @ v.co for ob in pieces.values() for v in ob.data.vertices])
    a, b = map(math.radians, (angle, elevation))
    d = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    R = np.array(cam.rotation_euler.to_matrix())
    p = q @ R
    center = (p.min(0) + p.max(0)) * 0.5
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = np.ptp(p[:, :2], axis=0).max() * 1.11
    cam.location = Vector(R @ center) + 6 * d
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.cycles.samples = samples
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :]
    sc, cam = render.scene()
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.46
    for light in bpy.data.lights:
        light.energy *= 0.79
    rim = bpy.data.lights.new("rim", "SUN")
    rim.energy, rim.angle = 1.4, 0.55
    ob = bpy.data.objects.new("rim", rim)
    ob.rotation_euler = Vector((-0.6, -1, -0.65)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(ob)
    for name in HEIGHTS:
        if name not in args and "all" not in args:
            continue
        pieces = make(sc, name)
        if "check" in args:
            for view, angle, el, stride in [("front", 0, 0, 0), ("left", 90, 0, 0), ("walk", 74, 6, 1), ("back", 145, 13, -1)]:
                pose(pieces, stride)
                shoot(sc, cam, pieces, HERE / "__pycache__" / f"{name}_{view}.png", angle, el, 280, 4)
        else:
            angle = dict(gala=67, pip=33, mousse=37, velvet=34, suds=34, bristle=32, prism=30).get(name, 30)
            shoot(sc, cam, pieces, ART / "portraits" / (name + ".png"), angle, 26 if name == "gala" else 9, 640, 16)
        for obj in pieces.values():
            bpy.data.objects.remove(obj, do_unlink=True)
