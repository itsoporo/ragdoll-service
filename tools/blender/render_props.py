"""Contact sheet for build_props.py: the shop at its four tiers, then every piece with its triangle count."""
import math, os
import numpy as np
import bpy
from mathutils import Vector
from propkit import MATS

BL = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)     # Roblox (x, y, z) -> Blender (-x, z, y), as meshkit.bl_render
lin = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def material(kind):
    m = bpy.data.materials.new(kind)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    nt.links.new(col.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = {"matte": .55, "metal": .32, "glass": .1, "mirror": .12}.get(kind, .5)
    b.inputs["Metallic"].default_value = {"metal": .55, "mirror": .75}.get(kind, 0)
    if kind == "glow":
        nt.links.new(col.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 1.1
    if kind == "glass":
        b.inputs["Alpha"].default_value = .4
    return m


def scene(world=(.62, .7, .86), sun=3.6):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*world, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    if sun:
        l = bpy.data.lights.new("sun", "SUN")
        l.energy, l.angle = sun, .3
        o = bpy.data.objects.new("sun", l)
        o.rotation_euler = (.75, -.35, 2.7)
        sc.collection.objects.link(o)
    return sc, {k: material(k) for k in MATS}


def add(sc, mats, m, M=np.eye(3), o=(0, 0, 0), s=1.0):
    P = BL(m["P"] * s @ M.T + np.asarray(o, float))
    me = bpy.data.meshes.new("p")
    me.from_pydata(P.tolist(), [], m["T"].tolist())
    for k in MATS:
        me.materials.append(mats[k])
    me.polygons.foreach_set("material_index", m["M"][m["T"][:, 0]].astype(np.int32))
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.c_[lin(m["C"]), np.ones(len(P))].ravel().astype(np.float32))
    me.normals_split_custom_set_from_vertices(BL(m["N"] @ M.T).tolist())
    ob = bpy.data.objects.new("p", me)
    sc.collection.objects.link(ob)
    return ob


def place(a):
    a = list(a) + [0] * (6 - len(a)) + ([1] if len(a) < 7 else [])
    y, p, r = (math.radians(v) for v in a[3:6])
    c, s = math.cos, math.sin
    R = (np.array([[c(y), 0, s(y)], [0, 1, 0], [-s(y), 0, c(y)]]) @ np.array([[1, 0, 0], [0, c(p), -s(p)], [0, s(p), c(p)]])
         @ np.array([[c(r), -s(r), 0], [s(r), c(r), 0], [0, 0, 1]]))
    return R, a[:3], a[6]


def camera(sc, eye, look, fov=None, ortho=None):
    cd = bpy.data.cameras.new("c")
    e, l = (Vector(BL(np.array([v], float))[0]) for v in (eye, look))
    if ortho:
        cd.type, cd.ortho_scale = "ORTHO", ortho
    else:
        cd.angle = math.radians(fov)
    cd.clip_end = 1000
    co = bpy.data.objects.new("c", cd)
    co.location = e
    co.rotation_euler = (l - e).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(co)
    sc.camera = co
    return co


def shot(sc, path, w, h):
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def flat(sc, rgb, corners):
    me = bpy.data.meshes.new("wall")
    me.from_pydata(BL(np.array(corners, float)).tolist(), [], [(0, 1, 2, 3)])
    mt = bpy.data.materials.new("wall")
    mt.use_nodes = True
    b = mt.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(np.array(rgb) / 255), 1)
    b.inputs["Roughness"].default_value = .8
    me.materials.append(mt)
    sc.collection.objects.link(bpy.data.objects.new("wall", me))


ROOMS = [((201, 185, 138), (120, 128, 104), (128, 114, 86)), ((190, 228, 212), (248, 248, 245), (214, 178, 135)),
         ((192, 112, 90), (78, 52, 38), (232, 222, 205)), ((236, 231, 223), (34, 84, 66), (96, 92, 96))]


def room(pieces, tier, path, eye, look, fov, w, h, back):
    """The pieces at their catalogue placements in a plain shell (the real shells are another module)."""
    sc, mats = scene((.75, .75, .78), sun=0)
    wall, dado, floor = ROOMS[tier - 1]
    flat(sc, floor, [(-34, 0, -20), (34, 0, -20), (34, 0, 10), (-34, 0, 10)])
    z = -20 if back else 10
    for c, y0, y1 in ((dado, 0, 4), (wall, 4, 15)):
        flat(sc, c, [(-34, y0, z), (34, y0, z), (34, y1, z), (-34, y1, z)])
        for x in ((-10, 10) if not back else (-34, 34)):
            if y0 == 0 or back:
                flat(sc, c, [(x, y0, -9 if not back else -20), (x, y0, 10), (x, 7 if not back else y1, 10), (x, 7 if not back else y1, -9 if not back else -20)])
    for x, zz in ((0, 2), (-14, -12), (14, -12), (0, -12)):
        l = bpy.data.lights.new("a", "AREA")
        l.energy, l.size = 900, 9
        l.color = [(1, .95, .8), (1, 1, 1), (1, .88, .76), (1, .9, .75)][tier - 1]
        o = bpy.data.objects.new("a", l)
        o.location = BL(np.array([[x, 14.6, zz]], float))[0]
        sc.collection.objects.link(o)
    for p in pieces.values():
        if tier in p["tiers"]:
            for a in p["at"]:
                R, o, s = place(a)
                add(sc, mats, p["mesh"], R, o, s)
    camera(sc, eye, look, fov)
    shot(sc, path, w, h)


def text(sc, s, loc, size, rot, mat, align="CENTER"):
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.align_x = s, size, align
    ob = bpy.data.objects.new("t", cu)
    ob.location, ob.rotation_euler = loc, rot
    cu.materials.append(mat)
    sc.collection.objects.link(ob)


def grid(pieces, path, cols, cell_px):
    """Every piece scaled into a cell, seen from its front, a little above and to the side."""
    sc, mats = scene()
    ink = bpy.data.materials.new("ink")
    ink.use_nodes = True
    ink.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.02, .015, .05, 1)
    el, az = math.radians(20), math.radians(24)
    c, s, ce, se = math.cos(az), math.sin(az), math.cos(el), math.sin(el)
    tilt = np.array([[1, 0, 0], [0, ce, -se], [0, se, ce]])
    rows = math.ceil(len(pieces) / cols)
    for k, (name, p) in enumerate(pieces.items()):
        m = p["mesh"]
        front = 0 if p["into"] == "Chair" or len(p["at"][0]) > 3 and p["at"][0][3] in (180, 90, -90) and not name.startswith("Bench") or abs(p["at"][0][2] - 10) < 1.5 else math.pi
        a = front + az
        turn = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
        R = np.array([[1, 0, 0], [0, ce, se], [0, -se, ce]]) @ turn       # nod toward the camera, which looks along +Z
        Q = m["P"] @ R.T
        lo, hi = Q.min(0), Q.max(0)
        sz = min(.86 / (hi[0] - lo[0]), .74 / (hi[1] - lo[1]))
        x, y = -(k % cols) - .5, -(k // cols) - .47
        mid = (lo + hi) / 2
        add(sc, mats, m, R, (x - mid[0] * sz, y - mid[1] * sz, -mid[2] * sz), sz)
        t = BL(np.array([[x, y - .46, -1.0]]))[0]
        text(sc, "%s  %d" % (name, len(m["T"])), t, .062, (math.pi / 2, 0, 0), ink)
    cx, cy = -cols / 2, -rows / 2
    camera(sc, (cx, cy, -50), (cx, cy, 0), ortho=max(cols, rows))
    sc.render.film_transparent = False
    shot(sc, path, cols * cell_px, rows * cell_px)


def load(path):
    im = bpy.data.images.load(path)
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)


def sheet(pieces, out, rooms=True, cols=10, cell=200):
    os.makedirs(os.path.dirname(out), exist_ok=True)
    tmp = os.path.join(os.path.dirname(os.path.abspath(__file__)), "_out")
    os.makedirs(tmp, exist_ok=True)
    cols = min(cols, max(4, len(pieces)))
    stack = []
    if rooms:
        w = cols * cell // 4
        for back in (False, True):
            row = []
            for t in (1, 2, 3, 4):
                f = os.path.join(tmp, "room%d%d.png" % (t, back))
                if back:
                    room(pieces, t, f, (3, 7.5, 5), (0, 5.2, -20), 88, w, int(w * .62), True)
                else:
                    room(pieces, t, f, (0, 6.9, -7.4), (0, 5.0, 4), 82, w, int(w * .62), False)
                row.append(f)
            stack.append(row)
    g = os.path.join(tmp, "grid.png")
    grid(pieces, g, cols, cell)
    imgs = [np.concatenate([load(f) for f in row], 1) for row in stack] + [load(g)]
    full = np.concatenate(imgs[::-1], 0)                      # image rows run bottom up
    im = bpy.data.images.new("sheet", full.shape[1], full.shape[0])
    im.pixels.foreach_set(full.ravel())
    im.filepath_raw, im.file_format = out, "PNG"
    im.save()
    print("sheet", out, full.shape)
