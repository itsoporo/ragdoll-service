"""Renders the title logo's sprites (and the concept sheets) in Blender. Lettering is built here from fat tubes, like
glove fingers; only SERVICE uses a font (Luckiest Guy, Apache License 2.0, the copy Roblox ships).

    blender -b --factory-startup --python tools/logo/render.py -- <concept a|c> <out dir> <LuckiestGuy-Regular.ttf> [px per unit]

One transparent PNG per part, all on the same 8.2 x 4.6 unit canvas (1 unit = 100 design px; x right, z up).
tools/logo/pack.py adds the ink outline and writes src/client/LogoData.luau.
"""
import base64, math, os, re, struct, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

concept, OUT, FONT, *rest = sys.argv[sys.argv.index("--") + 1:]
PPU = int(rest[0]) if rest else 140
W, H = 8.2, 4.6
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
PARTS = {}


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]


def material(name, color, rough=0.32, metal=0.0, sss=0.12, coat=0.5, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    for k, v in {"Base Color": srgb(color), "Roughness": rough, "Metallic": metal, "Subsurface Weight": sss, "Subsurface Scale": 0.15,
                 "Coat Weight": coat, "Coat Roughness": 0.12, "Emission Color": srgb(color), "Emission Strength": emit}.items():
        b.inputs[k].default_value = v
    return m


GLOVE = material("glove", "#8A66FF")
CUFF = material("cuff", "#FF6A3D")
TEAL = material("teal", "#1FAFA2", 0.3, sss=0)
STAR = material("star", "#FFC52E", 0.35, sss=0)
STEEL = material("steel", "#C9D2DC", 0.22, metal=0.75, sss=0, coat=0)
INK = material("ink", "#1E1732", 0.6, sss=0, coat=0)
LED = material("led", "#6BFF8E", emit=1.5)


def place(ob, part, mat, smooth=True):
    if ob.name not in scene.collection.objects:
        scene.collection.objects.link(ob)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    if smooth and ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = True
    PARTS.setdefault(part, []).append(ob)
    return ob


def curve(points, step=0.025):
    """Catmull-Rom through (x, y, z, r) points; closed when the last point repeats the first."""
    P = [np.array(p, float) for p in points]
    closed = points[0] == points[-1]
    P = [P[-2] if closed else 2 * P[0] - P[1]] + P + [P[1] if closed else 2 * P[-1] - P[-2]]
    out = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        n = max(2, int(np.linalg.norm((c - b)[:3]) / step))
        for i in range(n):
            t = i / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [P[-2]]


def tubes(part, strokes, mat, voxel=0.02, soft=6):
    """Fat rubber: every stroke is a chain of balls, fused by a voxel remesh and relaxed so joins go soft."""
    import bmesh
    bm = bmesh.new()
    for s in strokes:
        for x, y, z, r in curve(s) if len(s) > 1 else s:
            bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r, matrix=Matrix.Translation((x, y, z)))
    me = bpy.data.meshes.new(part)
    bm.to_mesh(me)
    ob = place(bpy.data.objects.new(part, me), part, mat)
    rm = ob.modifiers.new("fuse", "REMESH")
    rm.mode, rm.voxel_size, rm.use_smooth_shade = "VOXEL", voxel, True
    sm = ob.modifiers.new("soft", "SMOOTH")
    sm.factor, sm.iterations = 0.5, soft
    return ob


def ring(part, at, direction, R, r, mat=CUFF, squash=1.25):
    """Rolled cuff: a fat torus around a limb."""
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=72, minor_segments=28)
    ob = bpy.context.object
    q = Vector((0, 0, 1)).rotation_difference(Vector(direction))
    ob.matrix_world = Matrix.Translation(at) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, squash, 1))
    return place(ob, part, mat)


def box(part, at, size, mat, bevel=0.05, rot=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1)
    ob = bpy.context.object
    ob.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.location, ob.rotation_euler = at, (0, rot, 0)
    b = ob.modifiers.new("bevel", "BEVEL")
    b.width, b.segments = bevel, 8
    return place(ob, part, mat)


def text(part, s, size, at, mat, extrude=0.05, bevel=0.03, rot=0.0, sx=1.0, gap=1.0):
    cu = bpy.data.curves.new(s, "FONT")
    cu.body, cu.font, cu.size = s, bpy.data.fonts.load(FONT, check_existing=True), size
    cu.space_character = gap
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.extrude, cu.bevel_depth, cu.bevel_resolution = extrude, bevel, 5
    ob = bpy.data.objects.new(s, cu)
    ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Y") @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Diagonal((sx, 1, 1, 1))
    return place(ob, part, mat)


def pose(part, x, z, deg=0.0, scale=1.0, yaw=0.0):
    M = Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.radians(deg), 4, "Y") @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    bpy.context.view_layer.update()
    for ob in PARTS[part]:
        ob.matrix_world = M @ ob.matrix_world


def concept_a():
    r = 0.185
    # letters: origin at the baseline's left, about 1.0 wide and 1.75 tall. Limbs droop, knees buckle, feet flop.
    tubes("1R", [[(0.1, 0, 0.1, r), (0.06, 0, 0.8, r), (0.12, 0, 1.55, r)],
                 [(0.12, 0, 1.55, r), (0.6, 0, 1.6, r), (0.8, 0, 1.24, r), (0.55, 0, 0.88, r), (0.12, 0, 0.84, r)],
                 [(0.42, 0, 0.86, r), (0.66, -0.05, 0.42, r), (0.84, -0.1, 0.06, r * 1.04), (1.08, -0.14, 0.03, r * 1.1)]], GLOVE)
    ring("1R", (0.1, 0, 0.0), (0.05, 0, 1), 0.19, 0.085)
    tubes("2A", [[(0.04, 0, 0.08, r), (0.2, 0, 0.75, r), (0.5, 0, 1.6, r)],
                 [(0.5, 0, 1.6, r), (0.72, 0, 1.0, r), (0.98, 0, 0.56, r), (0.94, -0.05, 0.06, r * 1.08)],
                 [(0.2, 0, 0.62, r * 0.8), (0.5, -0.06, 0.48, r * 0.86), (0.86, 0, 0.64, r * 0.8)]], GLOVE)
    ring("2A", (0.02, 0, 0.0), (0.22, 0, 1), 0.19, 0.085)
    tubes("3G", [[(0.92, -0.08, 1.3, r * 1.06), (0.76, 0, 1.56, r), (0.42, 0, 1.6, r), (0.1, 0, 1.22, r), (0.06, 0, 0.62, r), (0.34, 0, 0.1, r),
                  (0.76, 0, 0.12, r), (0.94, 0, 0.44, r), (0.88, 0, 0.74, r), (0.56, -0.08, 0.72, r)]], GLOVE)
    tubes("4D", [[(0.1, 0, 0.12, r), (0.14, 0, 0.8, r), (0.08, 0, 1.55, r)],
                 [(0.08, 0, 1.58, r), (0.5, 0, 1.52, r), (0.86, 0, 1.1, r), (0.94, 0, 0.6, r), (0.7, 0, 0.14, r * 1.05), (0.1, 0, 0.1, r)]], GLOVE)
    tubes("5O", [[(0.5, 0, 1.58, r), (0.14, 0, 1.34, r), (0.04, 0, 0.74, r), (0.2, 0, 0.2, r), (0.54, 0, 0.06, r * 1.04), (0.88, 0, 0.22, r),
                  (1.02, 0, 0.78, r), (0.86, 0, 1.36, r), (0.5, 0, 1.58, r)]], GLOVE)
    tubes("6L", [[(0.26, -0.1, 1.66, r * 1.08), (0.12, 0, 1.3, r), (0.1, 0, 0.7, r), (0.14, 0, 0.14, r), (0.44, 0, 0.08, r), (0.74, -0.05, 0.2, r * 1.06)]], GLOVE)
    # the last L is the glove itself: index up, thumb out, the other fingers curled, orange cuff below
    tubes("7L", [[(0.42, 0, 0.5, 0.26), (0.44, 0, 1.0, 0.215), (0.46, 0, 1.55, 0.205), (0.56, -0.06, 1.98, 0.2)],
                 [(0.36, 0, 0.3, 0.27), (0.75, -0.05, 0.2, 0.215), (1.05, -0.1, 0.18, 0.2), (1.26, -0.12, 0.34, 0.195)],
                 [(0.16, 0.06, 0.62, 0.3), (0.36, 0.06, 0.45, 0.33), (0.18, 0.05, 0.1, 0.33), (0.18, 0.08, -0.35, 0.25)]], GLOVE)
    tubes("7L", [[(0.16, -0.05, 0.94, 0.18), (0.18, -0.36, 0.84, 0.18), (0.24, -0.42, 0.52, 0.17)]], GLOVE)
    tubes("7L", [[(-0.13, 0, 0.8, 0.165), (-0.12, -0.31, 0.7, 0.17), (-0.06, -0.36, 0.4, 0.16)]], GLOVE)
    ring("7L", (0.18, 0.08, -0.42), (0, -0.12, 1), 0.28, 0.125, squash=1.35)
    for part, x, z, deg, yaw in (("1R", 0.42, 2.3, -7, 8), ("2A", 1.4, 2.16, 4, -4), ("3G", 2.42, 2.27, -5, 6), ("4D", 3.44, 2.2, 4, -5),
                                 ("5O", 4.42, 2.24, -4, 0), ("6L", 5.5, 2.24, 3, 6), ("7L", 6.6, 2.12, 4, 0)):
        pose(part, x, z, deg, 1.0, yaw)
    clippers("8S", 3.1, 1.2)


def clippers(part, x, z):
    """The game's clippers (teal, yellow stripe, steel teeth) lying on their side with SERVICE on the stripe."""
    box(part, (0, 0, 0), (4.5, 0.6, 1.12), TEAL, 0.24)
    box(part, (0.12, -0.28, 0), (3.72, 0.16, 0.92), STAR, 0.075)
    text(part, "SERVICE", 1.17, (0.12, -0.37, -0.03), INK, 0.03, 0.012, 0, 1.06, 1.09)
    box(part, (2.34, 0, 0), (0.3, 0.5, 1.2), STEEL, 0.05)
    for i in range(6):
        box(part, (2.6, 0, -0.5 + i * 0.2), (0.36, 0.36, 0.115), STEEL, 0.045)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.085, segments=32, ring_count=16)
    led = bpy.context.object
    led.location = (-2.0, -0.28, 0.0)
    place(led, part, LED)
    tubes(part, [[(-2.2, 0, 0, 0.15), (-2.45, 0, -0.02, 0.12)], [(-2.45, 0, -0.02, 0.075), (-2.72, 0, -0.12, 0.075), (-2.78, 0, -0.42, 0.075), (-2.55, 0, -0.62, 0.075), (-2.2, 0.1, -0.72, 0.075)]], INK, 0.015, 3)
    pose(part, x, z, -3.5)


def game_hand():
    """The right glove straight from src/shared/meshes/HandData.luau, bind pose."""
    src = open(os.path.join(ROOT, "src", "shared", "meshes", "HandData.luau")).read()
    n, t = (int(re.search(r"\b" + k + r" = (\d+)", src).group(1)) for k in ("n", "t"))
    lo, hi = (np.array([float(v) for v in re.search(k + r" = \{([^}]*)\}", src).group(1).split(",")]) for k in ("lo", "hi"))
    blob = base64.b64decode("".join(re.findall(r'"([A-Za-z0-9+/=]{60,})"', src)))
    P = lo + np.frombuffer(blob, "<u2", n * 3).reshape(-1, 3) / 65535 * (hi - lo)
    o = n * 6 + n * 2 + n * 4 + n
    tag = np.frombuffer(blob, "u1", n, o)
    T = np.frombuffer(blob, "<u2", t * 3, o + n + n * 8).reshape(-1, 3)
    return P, T, tag


def concept_c():
    import bmesh
    # RAGDOLL as one inflated orange word, buckled by a slap from above
    text("1W", "RAGDOLL", 2.1, (4.0, 0, 2.1), STAR, 0.12, 0.05, 0, 0.88, 1.17)
    ob = PARTS["1W"][0]
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    me.transform(ob.matrix_world)
    bpy.data.objects.remove(ob)
    PARTS["1W"] = []
    ob = place(bpy.data.objects.new("word", me), "1W", STAR)
    for m, v in (("REMESH", 0.022), ("SMOOTH", 10)):
        k = ob.modifiers.new(m, m)
        if m == "REMESH":
            k.mode, k.voxel_size = "VOXEL", v
        else:
            k.factor, k.iterations = 0.5, v
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = me
    base = min(v.co.z for v in me.vertices)
    for v in me.vertices:
        dip = math.exp(-((v.co.x - 4.0) / 1.25) ** 2)
        v.co.x += 0.32 * dip * math.tanh((v.co.x - 4.0) / 0.6) * (1 - (v.co.z - base) / 1.8)
        v.co.z = base + (v.co.z - base) * (1.18 - 0.55 * dip)
    place(ob, "1W", STAR)
    P, T, tag = game_hand()
    for i, mat in ((0, GLOVE), (1, CUFF)):
        me = bpy.data.meshes.new("hand")
        me.from_pydata([(x, y, z) for x, y, z in P], [], [tuple(int(k) for k in f) for f in T if tag[f[0]] == i])
        h = place(bpy.data.objects.new("hand", me), "2H", mat)
        s = h.modifiers.new("s", "SUBSURF")
        s.render_levels = 2
        # fingers (-Z) point left and down, back of the hand (+Y) up toward the camera
        h.matrix_world = Matrix.Translation((4.95, -0.7, 3.62)) @ Matrix.Rotation(math.radians(-28), 4, "Y") @ Matrix.Rotation(math.radians(35), 4, "X") @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))) @ Matrix.Scale(1.45, 4)
    text("3S", "SERVICE", 1.15, (4.1, 0, 0.62), TEAL, 0.08, 0.035, math.radians(-3), 1.0, 1.1)


{"a": concept_a, "c": concept_c}[concept]()


# studio: big soft key top left, cool fill, warm rim
def light(at, size, power, color):
    d = bpy.data.lights.new("l", "AREA")
    d.size, d.energy, d.color = size, power, color
    o = bpy.data.objects.new("l", d)
    scene.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector((W / 2, 0, H / 2)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


light((1.0, -6, 9), 3.5, 900, (1, 0.97, 0.93))
light((10, -5, 1), 5, 160, (0.75, 0.8, 1))
light((9, 4, 7), 3, 500, (1, 0.7, 0.85))
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes.get("Background") or scene.world.node_tree.nodes.new("ShaderNodeBackground")
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.75, 0.72, 1, 1), 0.55

cam = bpy.data.cameras.new("c")
cam.type, cam.ortho_scale = "ORTHO", W
co = bpy.data.objects.new("c", cam)
co.location, co.rotation_euler = (W / 2, -20, H / 2), (math.pi / 2, 0, 0)
scene.collection.objects.link(co)
scene.camera = co
scene.render.engine = "CYCLES"
scene.cycles.samples, scene.cycles.use_denoising = 96, True
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x, scene.render.resolution_y = round(W * PPU), round(H * PPU)
scene.render.image_settings.color_mode = "RGBA"
for part, obs in PARTS.items():
    for name, others in PARTS.items():
        for o in others:
            o.hide_render = name != part
    scene.render.filepath = os.path.join(os.path.abspath(OUT), part + ".png")
    bpy.ops.render.render(write_still=True)
