"""Blender 4.4 build. See prepare.py for commands. Append -- save for an editable .blend."""
import json
from math import pi, radians
from pathlib import Path
import sys

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import meshkit
from profiles import Model, unit

TEMP = HERE.parent / "_out/decor810"
OUT = Path(meshkit.ROOT) / "src/shared/meshes/decor"


def blender(p):
    return p[..., [0, 2, 1]] * [1, -1, 1]


def roblox(p):
    return p[..., [0, 2, 1]] * [-1, 1, 1]


def piece(plan, name, shapes, root):
    src, dest, neg, pos = np.asarray(plan["fit"])
    verts, normals, paints, faces = [], [], [], []
    start = 0
    for points, ns, polygons, colors in shapes:
        scale = np.where(points < src, neg, pos) if root is None else pos
        verts.append(blender((points - src) * scale + (dest if root is None else 0)))
        normals.append(blender(unit(ns / scale)))
        paints.append(colors)
        # Outward winding on turned profiles, mirrored parts and the six box planes.
        for face in polygons:
            pts = points[list(face)]
            area = np.cross(pts - pts[0], np.roll(pts, -1, axis=0) - pts[0]).sum(0)
            if area @ ns[list(face)].sum(0) < 0:
                face = reversed(face)
            faces.append(tuple(i + start for i in face))
        start += len(points)
    points = np.vstack(verts)
    if root is None:
        # Keep the support on its mount even if a coarser arc misses the reference extremum.
        mount = 1 if plan["spec"]["placement"] == "wall" else 2
        side = -1 if mount == 1 else 1
        axis = points[:, mount] * side
        hit = axis.min()
        axis[axis == hit] = 0
        points[:, mount] = axis * side
    key = plan["id"] + "." + name
    me = bpy.data.meshes.new(key)
    me.from_pydata(points.tolist(), [], faces)
    assert not me.validate(), key
    me.update()
    me.shade_smooth()
    me.normals_split_custom_set_from_vertices(np.vstack(normals).tolist())
    ca = me.color_attributes.new(name="Paint", type="BYTE_COLOR", domain="POINT")
    colors = np.clip(np.vstack(paints).round(), 0, 255) / 255
    ca.data.foreach_set("color_srgb", np.c_[colors, np.ones(start)].astype("f").ravel())
    obj = bpy.data.objects.new(key, me)
    bpy.context.collection.objects.link(obj)
    if root is not None:
        obj.parent = root
        obj.location = blender(dest)
    return obj


def export(parts):
    """Use Blender's final tessellation, custom split normals and sRGB vertex paint."""
    points, normals, colors, tags, tris = [], [], [], [], []
    start = 0
    for i, ob in enumerate(parts.values()):
        me = ob.data
        me.calc_loop_triangles()
        nv = len(me.vertices)
        xyz = np.empty((nv, 3), "f")
        me.vertices.foreach_get("co", xyz.ravel())
        points.append(roblox(xyz + np.array(ob.location)))
        indices = np.empty(len(me.loops), "i")
        me.loops.foreach_get("vertex_index", indices)
        split = np.empty((len(indices), 3), "f")
        me.corner_normals.foreach_get("vector", split.ravel())
        ns = np.zeros_like(xyz)
        ns[indices] = split
        assert np.allclose(ns[indices], split, atol=.001), ob.name
        normals.append(roblox(ns))
        rgba = np.empty((nv, 4), "f")
        me.color_attributes["Paint"].data.foreach_get("color_srgb", rgba.ravel())
        colors.append((rgba[:, :3]*255).round().astype(int))
        tags.append(np.full(nv, i))
        tri = np.empty((len(me.loop_triangles), 3), "i")
        me.loop_triangles.foreach_get("vertices", tri.ravel())
        tris.append(tri + start)
        start += nv
    palette, index = np.unique(np.vstack(colors), axis=0, return_inverse=True)
    assert len(palette) <= 256 and len(np.vstack(tris)) <= 1500, (ob.name, len(palette), len(np.vstack(tris)))
    return dict(positions=np.vstack(points), normals=np.vstack(normals), tris=np.vstack(tris),
                colors=["#%02X%02X%02X" % tuple(rgb) for rgb in palette], color=index.ravel(),
                tags=list(parts), tag=np.concatenate(tags), uvs=np.zeros((start, 2)),
                bones=[("Root", None, (0, 0, 0))], skin_ids=np.zeros((start, 4), int),
                skin_w=np.tile([1., 0., 0., 0.], (start, 1)))


def motion(plan):
    if not plan["spec"]["animated"]:
        return ""
    j, = plan["spec"]["joints"]
    axis = {"Z": [0, 0, -1], "X": [-1, 0, 0]}[j["axis"]]
    pivot = np.array(j["pivot"]) * [-1, 1, -1]
    kind, amplitude = j["motion"], j["amplitude"]
    if kind == "spin":
        assert amplitude == -360
        axis = [0, 0, 1]
        extra = ""
    else:
        extra = (f", amplitude = {amplitude}, slide = true" if kind == "slide"
                 else f", amplitude = {radians(amplitude):.12f}")
        kind = "swing"
    return ('\tmotion = { piece = "%s", kind = "%s", axis = {%d, %d, %d}, '
            'pivot = {%.6f, %.6f, %.6f}, speed = %.12f%s },\n' %
            (j["name"], kind, *axis, *pivot, 2*pi / j["seconds"], extra))


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    catalog = json.loads((TEMP / "plans.json").read_text())
    for i, plan in enumerate(catalog["plans"]):
        model = Model(plan, catalog["paint"])
        parts = {}
        for name, shapes in model.parts.items():
            parts[name] = piece(plan, name, shapes, parts.get("body"))
        mesh = export(parts)
        length, _ = meshkit.write_luau(OUT, model.id, mesh, "decor810/build.py", fields=motion(plan))
        print(f"{model.id:20} {len(mesh['tris']):4} triangles   {length:5} bytes")
        parts["body"].location = ((i % 10)*6, -(i // 10)*6, 0)
    if "save" in sys.argv:
        for area in bpy.context.screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.shading.color_type = "VERTEX"
        bpy.ops.wm.save_as_mainfile(filepath=str(TEMP / "collection.blend"))


if __name__ == "__main__":
    main()
