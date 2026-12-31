"""A little stage inside Blender: solids go in with a colour and a part number, flat data passes come out for ink.py.

Everything is in the game's data space (studs, +Y up, things face -Z). Every solid added is a part of its own, so ink.py can draw a
line where two parts meet, also where they only pass through each other.
"""
import math, os, sys
import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "blender"))
from propkit import Geo, MATS                                             # noqa: E402
from meshkit import smooth_normals                                        # noqa: E402

W, H, SS = 248, 224, 4                      # finished size, and how much bigger it is drawn
BL = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)                  # Roblox (x, y, z) -> Blender (-x, z, y)
KINDS = MATS + ["skin", "hair", "gloss", "cloth"]                         # how ink.py shades it
hexc = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def rot(axis, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


class Stage:
    def __init__(self):
        self.objs, self.n = [], 1                                          # part 0 = nothing there
        self.M, self.o = np.eye(3), np.zeros(3)

    def put(self, at=(0, 0, 0), R=None, s=1.0):
        """Where the next solids go."""
        self.M, self.o = (np.eye(3) if R is None else R) * s, np.asarray(at, float)
        return self

    def add(self, P, T, C, N=None, kind="matte", part=None):
        """C = one colour or one per vertex, part = one number or one per triangle, counted from this call."""
        P, T = np.asarray(P, float), np.asarray(T, int)
        N = smooth_normals(P, T) if N is None else np.asarray(N, float)
        P, N = P @ self.M.T + self.o, N @ np.linalg.inv(self.M)
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        C = np.broadcast_to(np.asarray(C, float), (len(P), 3))
        part = np.zeros(len(T), int) if part is None else np.broadcast_to(np.asarray(part, int), (len(T),))
        away = (np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]) * N[T].sum(1)).sum(1) < 0
        T = np.where(away[:, None], T[:, ::-1], T)
        self.objs.append(dict(P=P[T.ravel()], N=N[T.ravel()], C=C[T.ravel()], part=np.repeat(part + self.n, 3), kind=kind))
        self.n += int(part.max()) + 1 if len(part) else 0
        return self

    def geo(self, g, merge=False):
        """Everything in a propkit Geo; each primitive is a part (merge = they are all one)."""
        base = 0
        for P, N, C, M, T in zip(g.P, g.N, g.C, g.M, g.T):
            keep = self.n
            self.add(P, T - base, C, N, MATS[M[0]])
            base += len(P)
            if merge:
                self.n = keep
        if merge:
            self.n += 1
        return self


def raycaster(P, T):
    return BVHTree.FromPolygons(np.asarray(P, float).tolist(), np.asarray(T, int).tolist())


def _link(name, data):
    ob = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _emission(name, build):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out, em = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    nt.links.new(build(nt), em.inputs["Color"])
    return m


def _attr(name):
    def build(nt):
        a = nt.nodes.new("ShaderNodeAttribute")
        a.attribute_name = name
        return a.outputs["Color"]
    return build


def _depth(nt):
    c = nt.nodes.new("ShaderNodeCameraData")
    return c.outputs["View Z Depth"]


def render(stage, path, az=0.0, el=0.0, roll=0.0, fill=0.86, shift=(0, 0), box=None, floor=True, sun=(-0.55, 0.9, -0.75), pen=1.0, soft=False):
    """Fits the stage into the frame, seen from az degrees to the side and el degrees up, and saves the passes as path.npz.
    fill = share of the frame used, box = part of the data space to fit instead of everything, pen = how thick the
    ink lines are."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    fwd = rot("y", az) @ rot("x", el) @ np.array([0, 0, 1.0])  # the camera looks along this
    right = np.cross(fwd, [0, 1.0, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    c, s = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    right, up = right * c + up * s, up * c - right * s
    pts = np.concatenate([o["P"] for o in stage.objs])
    fit = pts if box is None else np.array(np.meshgrid(*zip(*box))).reshape(3, -1).T
    x, y = fit @ right, fit @ up
    scale = max((x.max() - x.min()) / (W * fill), (y.max() - y.min()) / (H * fill))      # studs per finished pixel
    mid = right * ((x.max() + x.min()) / 2 - shift[0] * W * scale) + up * ((y.max() + y.min()) / 2 - shift[1] * H * scale)
    far = 60.0
    for kind in ("solid", "glass"):
        some = [o for o in stage.objs if (o["kind"] == "glass") == (kind == "glass")]
        if not some:
            continue
        P, N, C = (np.concatenate([o[k] for o in some]) for k in "PNC")
        part = np.concatenate([o["part"] for o in some])
        k = np.concatenate([np.full(len(o["P"]), KINDS.index(o["kind"])) for o in some])
        me = bpy.data.meshes.new(kind)
        me.from_pydata(BL(P).tolist(), [], np.arange(len(P)).reshape(-1, 3).tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        for name, v in (("Col", C), ("Aux", np.c_[part, k, np.zeros(len(P))]), ("Nrm", np.c_[N @ right, N @ up, N @ -fwd] * 0.5 + 0.5)):
            a = me.color_attributes.new(name, "FLOAT_COLOR", "POINT")
            a.data.foreach_set("color", np.c_[v, np.ones(len(P))].ravel().astype(np.float32))
        me.normals_split_custom_set_from_vertices(BL(N).tolist())
        _link(kind, me)
    cam = bpy.data.cameras.new("cam")
    cam.type, cam.ortho_scale, cam.clip_end = "ORTHO", W * scale, 500
    ob = _link("cam", cam)
    ob.location = Vector(BL((mid - fwd * far)[None])[0])
    from mathutils import Matrix
    axes = [Vector(BL(v[None])[0]) for v in (right, up, -fwd)]
    ob.rotation_euler = Matrix([[a[i] for a in axes] for i in range(3)]).to_euler()
    sc.camera = ob
    light = bpy.data.lights.new("sun", "SUN")
    light.energy, light.angle = 3.0, 0.12
    way = right * sun[0] + np.array([0, 1.0, 0]) * sun[1] + fwd * sun[2]
    _link("sun", light).rotation_euler = Vector(BL(way[None])[0]).to_track_quat("Z", "Y").to_euler()
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.32, 0.32, 1)
    lo = pts[:, 1].min()
    g = bpy.data.meshes.new("floor")
    g.from_pydata(BL(np.array([(-40, lo, -40), (40, lo, -40), (40, lo, 40), (-40, lo, 40)], float)).tolist(), [], [(0, 1, 2, 3)])
    ground = _link("floor", g)

    sc.render.engine = "CYCLES"
    sc.render.resolution_x, sc.render.resolution_y = W * SS, H * SS
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Raw"
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    sc.cycles.max_bounces = 2
    clay = bpy.data.materials.new("clay")
    clay.use_nodes = True
    clay.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, 1, 1, 1)
    clay.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1
    clay.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0
    mats = dict(col=_emission("col", _attr("Col")), aux=_emission("aux", _attr("Aux")), nrm=_emission("nrm", _attr("Nrm")), z=_emission("z", _depth), light=clay)
    solid, glass = bpy.data.objects.get("solid"), bpy.data.objects.get("glass")
    out = {}

    def shot(name, mat, samples):
        bpy.context.view_layer.material_override = mats[mat]
        sc.cycles.samples = samples
        sc.cycles.use_denoising = samples > 8
        sc.cycles.pixel_filter_type, sc.cycles.filter_width = "BLACKMAN_HARRIS", 0.01 if samples == 1 else 1.5
        sc.render.filepath = path + "_t.exr"
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(path + "_t.exr", check_existing=False)
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(W * SS * H * SS * 4, np.float32)
        im.pixels.foreach_get(a)
        bpy.data.images.remove(im)
        out[name] = a.reshape(H * SS, W * SS, 4)[::-1].astype(np.float16 if name != "z" and name != "gz" else np.float32)

    ground.hide_render = True
    for pre, on, off in (("", solid, glass), ("g", glass, solid)):
        if on:
            on.hide_render = False
            if off:
                off.hide_render = True
            for p in ("aux", "nrm", "z"):
                shot(pre + p, p, 1)
            shot(pre + "col", "col", 8)
    if solid:
        solid.hide_render = False
    if glass:
        glass.hide_render = True
    ground.hide_render = not floor
    ground.visible_camera = False
    shot("light", "light", 32)
    if floor and solid:
        ground.visible_camera, solid.visible_camera = True, False
        shot("floor", "light", 32)
    os.remove(path + "_t.exr")
    if soft:                                                       # one rounded skin: between two of its vertices the mean normal is short, and ink.py would draw a fold
        n = out["nrm"][..., :3] * 2 - 1
        out["nrm"][..., :3] = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6) / 2 + 0.5
    np.savez_compressed(path + ".npz", scale=scale / SS, pen=pen, **out)
