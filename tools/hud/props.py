"""Renders the HUD's and title's drawn props in Blender: glossy rubber toys, the same studio as the logo (tools/logo/render.py).

    blender -b --factory-startup --python tools/hud/props.py -- <out dir> <LuckiestGuy-Regular.ttf> [name ...]

Two pictures per prop: <name>.png (colour, transparent) and <name>_id.png (one flat colour per piece). tools/hud/lines.py turns the
borders of the second into ink lines, so a prop reads as a drawing at 60 px. One function per prop, about 2 units tall, y = depth. The ladder
tools are the models of the game: run tools/art/make.py --cast once first.
"""
import base64, math, os, pickle, re, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

OUT, FONT, *ONLY = sys.argv[sys.argv.index("--") + 1:]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PX = 700  # render size of a 2.6 unit canvas
VIEW = 2.6
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
OBS = []


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]


MATS = {}
def mat(color, metal=0.0, rough=0.32, emit=0.0):
    key = (color, metal, rough, emit)
    if key not in MATS:
        m = MATS[key] = bpy.data.materials.new("m")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        for k, v in {"Base Color": srgb(color), "Roughness": rough, "Metallic": metal, "Coat Weight": 0.45, "Coat Roughness": 0.12,
                     "Emission Color": srgb(color), "Emission Strength": emit}.items():
            b.inputs[k].default_value = v
    return MATS[key]


GLOVE, LILAC, CUFF, TEAL, TEAL2, STAR, STEEL, INK, PAPER, CREAM, WOOD, WOOD2, PINK, RED, GLASS, WHITE, GREEN = (
    "#8A66FF", "#B9A4FF", "#FF6A3D", "#1FAFA2", "#12857C", "#FFC52E", "#C3CDD9", "#2A2140", "#F7F0DC", "#FFF3CF", "#B5672F", "#8A4A22",
    "#F58FBC", "#E8474F", "#A9E4FF", "#FFFFFF", "#3FAE5A")


def put(ob, color, **k):
    if ob.name not in scene.collection.objects:
        scene.collection.objects.link(ob)
    ob.data.materials.clear()
    ob.data.materials.append(mat(color, **k))
    if ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = True
    OBS.append(ob)
    return ob


def box(at, size, color, r=0.06, rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_cube_add(size=1)
    ob = bpy.context.object
    ob.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.location, ob.rotation_euler = at, [math.radians(a) for a in rot]
    b = ob.modifiers.new("b", "BEVEL")
    b.width, b.segments = min(r, min(size) * 0.49), 8
    return put(ob, color, **k)


def cyl(at, radius, depth, color, axis="z", r=0.04, r2=None, rot=None, **k):
    bpy.ops.mesh.primitive_cone_add(radius1=radius, radius2=radius if r2 is None else r2, depth=depth, vertices=72)
    ob = bpy.context.object
    ob.location = at
    ob.rotation_euler = rot and [math.radians(a) for a in rot] or {"z": (0, 0, 0), "y": (math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0)}[axis]
    b = ob.modifiers.new("b", "BEVEL")
    b.width, b.segments, b.limit_method = min(r, depth * 0.45), 6, "ANGLE"
    return put(ob, color, **k)


def ball(at, radius, color, squash=(1, 1, 1), rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, segments=64, ring_count=32)
    ob = bpy.context.object
    ob.scale, ob.location, ob.rotation_euler = squash, at, [math.radians(a) for a in rot]
    return put(ob, color, **k)


def ring(at, R, r, color, axis="y", squash=1, rot=None, **k):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=96, minor_segments=24)
    ob = bpy.context.object
    ob.location, ob.scale = at, (1, 1, squash)
    ob.rotation_euler = rot and [math.radians(a) for a in rot] or {"z": (0, 0, 0), "y": (math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0)}[axis]
    return put(ob, color, **k)


def lathe(at, profile, color, **k):
    """profile = [(radius, z)] turned about z; the points between the ends are rounded off."""
    if len(profile) > 3:
        P, profile = profile, [profile[0]]
        for a, b, c in zip(P, P[1:], P[2:]):
            f = min(0.4, 0.07 / max(math.dist(a, b), 1e-6)), min(0.4, 0.07 / max(math.dist(b, c), 1e-6))
            s, e = [b[i] + (a[i] - b[i]) * f[0] for i in (0, 1)], [b[i] + (c[i] - b[i]) * f[1] for i in (0, 1)]
            profile += [tuple((1 - t) ** 2 * s[i] + 2 * t * (1 - t) * b[i] + t * t * e[i] for i in (0, 1)) for t in (0, 0.25, 0.5, 0.75, 1)]
        profile.append(P[-1])
    bm = bmesh.new()
    n, rows = 72, []
    for rr, z in profile:
        rows.append([bm.verts.new((max(rr, 1e-4) * math.cos(a * 2 * math.pi / n), max(rr, 1e-4) * math.sin(a * 2 * math.pi / n), z)) for a in range(n)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("lathe")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("lathe", me)
    ob.location = at
    return put(ob, color, **k)


def curve(points, step=0.03):
    P = [np.array(p, float) for p in points]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    out = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        n = max(2, int(np.linalg.norm((c - b)[:3]) / step))
        for i in range(n):
            t = i / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [P[-2]]


def tube(strokes, color, voxel=0.025, soft=5, **k):
    """Fat rubber: strokes of (x, y, z, radius), fused."""
    bm = bmesh.new()
    for s in strokes:
        for x, y, z, r in curve(s) if len(s) > 1 else s:
            bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r, matrix=Matrix.Translation((x, y, z)))
    me = bpy.data.meshes.new("tube")
    bm.to_mesh(me)
    ob = put(bpy.data.objects.new("tube", me), color, **k)
    m = ob.modifiers.new("fuse", "REMESH")
    m.mode, m.voxel_size, m.use_smooth_shade = "VOXEL", voxel, True
    s = ob.modifiers.new("soft", "SMOOTH")
    s.factor, s.iterations = 0.5, soft
    return ob


def plate(points, at, depth, color, r=0.03, rot=(0, 0, 0), **k):
    """A flat outline [(x, z)] pushed out along y."""
    cu = bpy.data.curves.new("p", "CURVE")
    cu.dimensions, cu.fill_mode = "2D", "BOTH"
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for p, (x, z) in zip(sp.points, points):
        p.co = (x, z, 0, 1)
    sp.use_cyclic_u = True
    cu.extrude, cu.bevel_depth, cu.bevel_resolution = depth / 2, r, 5
    ob = bpy.data.objects.new("p", cu)
    ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ Matrix.Rotation(math.pi / 2 + math.radians(rot[0]), 4, "X")
    return put(ob, color, **k)


def word(s, size, at, color, extrude=0.03, rot=0.0, gap=1.05, bold=False, **k):
    cu = bpy.data.curves.new(s, "FONT")
    cu.body, cu.font, cu.size, cu.space_character = s, bpy.data.fonts.load(FONT, check_existing=True), size, gap
    if bold:                                                # LuckiestGuy's $ closes up when it is small
        cu.font = bpy.data.fonts.load(os.path.join(os.path.dirname(FONT), "BuilderSans-ExtraBold.otf"), check_existing=True)
    cu.align_x, cu.align_y, cu.extrude, cu.bevel_depth = "CENTER", "CENTER", extrude, min(0.012, size * 0.02)
    ob = bpy.data.objects.new(s, cu)
    ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rot), 4, "Y") @ Matrix.Rotation(math.pi / 2, 4, "X")
    ob["same"] = True
    return put(ob, color, **k)


def star_pts(R, r, n=5):
    return [((R if i % 2 == 0 else r) * math.sin(i * math.pi / n), (R if i % 2 == 0 else r) * math.cos(i * math.pi / n)) for i in range(2 * n)]


def rpts(w, h, r, n=8):
    out = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        out += [(cx + r * math.cos(math.radians(a0 + 90 * i / n)), cz + r * math.sin(math.radians(a0 + 90 * i / n))) for i in range(n + 1)]
    return out


def turn(yaw=0, pitch=0, roll=0, scale=1.0, at=(0, 0, 0), only=None):
    M = Matrix.Translation(at) @ Matrix.Rotation(math.radians(roll), 4, "Y") @ Matrix.Rotation(math.radians(pitch), 4, "X") @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    bpy.context.view_layer.update()
    for ob in only or OBS:
        ob.matrix_world = M @ ob.matrix_world


def hand_mesh(color=GLOVE):
    """The game's own right glove (HandData), bind pose: fingers up, back or palm to the camera."""
    src = open(os.path.join(ROOT, "src", "shared", "meshes", "HandData.luau")).read()
    n, t = (int(re.search(r"\b" + k + r" = (\d+)", src).group(1)) for k in ("n", "t"))
    lo, hi = (np.array([float(v) for v in re.search(k + r" = \{([^}]*)\}", src).group(1).split(",")]) for k in ("lo", "hi"))
    blob = base64.b64decode("".join(re.findall(r'"([A-Za-z0-9+/=]{60,})"', src)))
    P = lo + np.frombuffer(blob, "<u2", n * 3).reshape(-1, 3) / 65535 * (hi - lo)
    o = n * 13
    tag = np.frombuffer(blob, "u1", n, o)
    T = np.frombuffer(blob, "<u2", t * 3, o + n + n * 8).reshape(-1, 3)
    for i, col in ((0, color), (1, CUFF)):
        me = bpy.data.meshes.new("hand")
        me.from_pydata([(x, y, -z) for x, y, z in P], [], [tuple(int(k) for k in f) for f in T if tag[f[0]] == i])
        ob = put(bpy.data.objects.new("hand", me), col)
        ob.modifiers.new("s", "SUBSURF").render_levels = 2


# Props --------------------------------------------------------------------------------------------
def clock():
    box((0, 0, -0.1), (1.62, 0.6, 1.95), TEAL, 0.2)
    box((0, -0.3, -0.78), (1.36, 0.14, 0.42), TEAL2, 0.1)
    box((0, 0, 0.92), (1.3, 0.5, 0.16), INK, 0.05)
    cyl((0, -0.3, 0.2), 0.66, 0.12, STAR, "y")
    cyl((0, -0.36, 0.2), 0.56, 0.08, PAPER, "y")
    for i in range(12):
        a = math.radians(30 * i)
        box((0.44 * math.sin(a), -0.41, 0.2 + 0.44 * math.cos(a)), (0.05, 0.02, 0.13 if i % 3 == 0 else 0.07), INK, 0.01, (0, 30 * i, 0))
    box((-0.12, -0.43, 0.3), (0.075, 0.03, 0.3), INK, 0.02, (0, -50, 0))
    box((0.16, -0.43, 0.32), (0.06, 0.03, 0.42), CUFF, 0.02, (0, 52, 0))
    cyl((0, -0.44, 0.2), 0.07, 0.06, INK, "y")
    ball((-0.55, -0.4, -0.78), 0.07, "#6BFF8E", emit=0.8)
    # the lever
    box((0.88, -0.05, -0.1), (0.2, 0.26, 0.4), STEEL, 0.06, metal=0.5)
    tube([[(0.95, -0.1, -0.05, 0.05), (1.14, -0.2, 0.25, 0.05), (1.16, -0.2, 0.55, 0.05)]], STEEL, metal=0.5)
    ball((1.16, -0.2, 0.66), 0.15, CUFF)
    turn(at=(-0.12, 0, 0), scale=0.96)


def bell():
    cyl((0, 0, -0.62), 1.0, 0.3, CUFF, r=0.12)
    cyl((0, 0, -0.42), 0.82, 0.14, "#D9512B", r=0.05)
    lathe((0, 0, -0.36), [(0.86, 0), (0.86, 0.06)] + [(0.8 * math.cos(a / 24 * math.pi), 0.08 + 0.78 * math.sin(a / 24 * math.pi)) for a in range(12)] + [(0, 0.86)], STAR, metal=0.35, rough=0.18)
    cyl((0, 0, 0.52), 0.07, 0.16, INK)
    ball((0, 0, 0.66), 0.17, GLOVE, (1, 1, 0.8))
    turn(0, 14)


def register():
    box((0, 0.05, -0.62), (2.1, 1.3, 0.5), CUFF, 0.1)
    box((0, -0.58, -0.64), (1.8, 0.14, 0.3), "#D9512B", 0.05)
    ball((0, -0.68, -0.64), 0.09, STAR)
    box((0, 0.2, -0.12), (1.86, 0.95, 0.62), CUFF, 0.16, (-24, 0, 0))
    for r in range(2):
        for i in range(5):
            cyl((-0.62 + i * 0.31, -0.2 - 0.0 * r + r * 0.2, 0.0 + r * 0.17), 0.105, 0.14, [PAPER, STAR, PAPER, TEAL, PAPER][(i + r * 2) % 5], rot=(-24 + 60, 0, 0))
    box((0, 0.35, 0.56), (1.5, 0.4, 0.66), TEAL, 0.14)
    box((0, 0.13, 0.57), (1.24, 0.06, 0.4), INK, 0.05)
    turn(0, 10, 0, 0.95)


def coin():
    cyl((0, 0, 0), 0.9, 0.24, STAR, "y", 0.07, metal=0.2)
    ring((0, -0.12, 0), 0.7, 0.05, "#E09A00")
    word("$", 1.15, (0, -0.13, -0.05), "#B97400", 0.04)
    turn(-16, 0, 8)


def coins():
    for x, z, n in ((-0.5, -0.75, 4), (0.45, -0.85, 2)):
        for i in range(n):
            cyl((x + 0.04 * math.sin(i * 5), -0.1 * (x > 0), z + i * 0.23), 0.55, 0.2, STAR, r=0.05, metal=0.2)
    cyl((0.62, -0.5, 0.2), 0.5, 0.2, STAR, "y", 0.06, metal=0.2)
    ring((0.62, -0.61, 0.2), 0.37, 0.035, "#E09A00")
    word("$", 0.6, (0.62, -0.62, 0.17), "#B97400", 0.03)
    turn(0, 16)


def star():
    plate(star_pts(1.0, 0.52), (0, 0, 0), 0.2, STAR, 0.1)


def heart():
    tube([[(-0.36, 0, 0.32, 0.42), (-0.2, 0, -0.05, 0.4), (0, 0, -0.42, 0.24), (0, 0, -0.62, 0.12)], [(0.36, 0, 0.32, 0.42), (0.2, 0, -0.05, 0.4), (0, 0, -0.42, 0.24)]], PINK, 0.035, 8)


def calendar():
    box((0, 0, -0.1), (1.7, 0.22, 1.8), PAPER, 0.07)
    box((0.05, 0.06, -0.16), (1.7, 0.2, 1.8), "#D9CFB2", 0.07)
    box((0, -0.04, 0.66), (1.76, 0.26, 0.46), CUFF, 0.08)
    for x in (-0.5, 0.5):
        tube([[(x, -0.22, 0.72, 0.06), (x, -0.26, 0.98, 0.06), (x, 0.0, 1.08, 0.06), (x, 0.12, 0.9, 0.06)]], STEEL, metal=0.5)


def candle():
    lathe((0, 0, -1.1), [(0.0, 0), (0.62, 0), (0.7, 0.1), (0.66, 0.16), (0.4, 0.13), (0, 0.13)], TEAL)
    ring((0.72, 0, -0.98), 0.2, 0.05, TEAL)
    cyl((0, 0, -0.3), 0.32, 1.4, CREAM, r=0.08)
    tube([[(-0.2, -0.27, 0.36, 0.08), (-0.2, -0.3, 0.1, 0.09)], [(0.12, -0.3, 0.36, 0.08), (0.12, -0.32, -0.15, 0.1)]], CREAM)
    cyl((0, 0, 0.45), 0.03, 0.16, INK)
    flame((0, 0, 0.5))


def flame(at=(0, 0, -0.6)):
    x, y, z = at
    k = 1 if at[2] > 0 else 2.0
    tube([[(x, y, z + 0.16 * k, 0.16 * k), (x, y, z + 0.32 * k, 0.12 * k), (x + 0.02 * k, y, z + 0.56 * k, 0.02 * k)]], STAR, emit=0.5)
    ball((x, y - 0.16 * k, z + 0.13 * k), 0.09 * k, "#FFF6C9", (1, 0.4, 1.3), emit=0.7)


def clip():
    box((0, 0, -0.2), (1.9, 0.5, 0.5), CUFF, 0.2)
    box((0, -0.24, -0.2), (1.5, 0.06, 0.1), "#D9512B", 0.03)
    tube([[(-0.5, 0, 0.0, 0.08), (-0.42, -0.1, 0.42, 0.08), (0, -0.14, 0.56, 0.08), (0.42, -0.1, 0.42, 0.08), (0.5, 0, 0.0, 0.08)]], GLOVE)


def spray():
    lathe((0, 0, -1.1), [(0, 0), (0.5, 0), (0.56, 0.08), (0.56, 0.9), (0.52, 1.08), (0.4, 1.24), (0.22, 1.33), (0.2, 1.45), (0, 1.45)], "#59C8F5", rough=0.15)
    cyl((0, 0, -0.62), 0.575, 0.5, PAPER, r=0.02)
    ball((0, -0.55, -0.62), 0.16, "#59C8F5", (1, 0.3, 1.3))
    box((-0.12, 0, 0.62), (0.9, 0.36, 0.36), PAPER, 0.12)
    cyl((-0.64, 0, 0.66), 0.09, 0.2, CUFF, "x")
    tube([[(-0.3, 0, 0.45, 0.07), (-0.42, 0, 0.2, 0.08), (-0.38, 0, 0.02, 0.06)]], CUFF)
    cyl((0, 0, 0.4), 0.24, 0.14, CUFF)
    for i, (x, z) in enumerate(((-0.98, 0.72), (-1.08, 0.95), (-1.12, 0.52))):
        ball((x, 0, z), 0.075, "#59C8F5")
    turn(12, 0, 6, 0.93, (0.12, 0, 0))


def trimmer():
    tube([[(0, 0, -1.0, 0.17), (0, 0, -0.4, 0.22), (0, 0, 0.35, 0.17)]], PINK)
    box((0, -0.2, -0.35), (0.14, 0.08, 0.32), PAPER, 0.04)
    ring((0, 0, 0.42), 0.15, 0.06, STAR, "z")
    box((0, 0, 0.62), (0.24, 0.16, 0.36), STEEL, 0.04, metal=0.6)
    for i in range(5):
        box((0.17, 0, 0.5 + i * 0.075), (0.16, 0.1, 0.035), STEEL, 0.01, metal=0.6)
    turn(0, 0, 38, 1.05)


def hand():
    hand_mesh()
    turn(0, 0, 0, 1.0, (0, 0, 0))
    turn(200, 0, -8, 1.45, (0.05, 0, -0.62))


def thumb():
    """A glove giving the thumbs up."""
    tube([[(-0.05, 0, -0.2, 0.42), (0.1, 0, 0.0, 0.42), (0.1, 0, -0.35, 0.4)], [(-0.25, 0, 0.1, 0.26), (-0.32, -0.05, 0.5, 0.21), (-0.25, -0.05, 0.98, 0.2)]], GLOVE)
    for i, z in enumerate((0.17, -0.12, -0.41, -0.66)):
        tube([[(0.45, -0.1, z, 0.165), (0.42, -0.42, z, 0.17), (0.05, -0.47, z - 0.02, 0.16)]], GLOVE)
    tube([[(-0.4, 0.05, -0.35, 0.33), (-0.75, 0.05, -0.5, 0.27)]], GLOVE)
    ring((-0.86, 0.05, -0.55), 0.27, 0.13, CUFF, rot=(0, 65, 0))
    turn(0, 0, 0, 0.95, (0.12, 0, -0.05))


def trowel():
    """Decorate: the glove with a plasterer's trowel and a dollop of plaster on it."""
    plate([(-0.58, 0.5), (0.58, 0.5), (0.66, 0.66), (0.14, 1.74), (-0.14, 1.74), (-0.66, 0.66)], (0, -0.12, 0), 0.06, "#8F9DB5", 0.05, metal=0.2)
    tube([[(0, -0.2, 0.2, 0.08), (0, -0.2, 0.62, 0.08)]], STEEL, metal=0.3)
    tube([[(0, -0.2, 0.2, 0.17), (0, -0.2, -0.95, 0.19)]], WOOD)
    tube([[(-0.27, -0.28, 0.8, 0.27), (-0.03, -0.3, 1.0, 0.36), (0.2, -0.28, 1.18, 0.24)], [(-0.08, -0.32, 1.06, 0.32), (-0.34, -0.34, 1.34, 0.19), (-0.42, -0.34, 1.56, 0.1), (-0.3, -0.34, 1.7, 0.05)],
          [(0.2, -0.28, 1.1, 0.2), (0.5, -0.28, 0.76, 0.13), (0.72, -0.28, 0.53, 0.14)], [(-0.15, -0.28, 0.8, 0.2), (0.16, -0.28, 0.6, 0.12)]], PAPER)
    tube([[(0.1, 0.1, -0.05, 0.36), (0.1, 0.1, -0.5, 0.36)], [(0.35, 0.05, -0.25, 0.36), (0.6, 0.05, -0.35, 0.3)]], GLOVE)
    for z in (0.03, -0.22, -0.47, -0.7):
        tube([[(-0.33, -0.05, z, 0.15), (-0.3, -0.42, z, 0.155), (0.12, -0.5, z - 0.02, 0.15)]], GLOVE)
    tube([[(0.42, -0.2, -0.2, 0.2), (0.3, -0.42, 0.08, 0.17), (0.02, -0.5, 0.24, 0.155)]], GLOVE)
    ring((0.8, 0.05, -0.44), 0.28, 0.15, CUFF, rot=(0, 113, 0))
    cyl((1.02, 0.05, -0.53), 0.32, 0.4, TEAL, r=0.05, rot=(0, 113, 0))
    turn(0, 0, 44, 0.8, (-0.24, 0, -0.1))


def clapper():
    """The prize wheel's pointer: one slim drop, so no seam runs through it, and its pin."""
    tube([[(0, 0, 0.66, 0.27), (0, 0, 0.3, 0.22), (0, 0, -0.92, 0.035)]], RED, rough=1, voxel=0.012)
    ball((0, -0.3, 0.66), 0.1, PAPER)


def pointer():
    """A glove with the index finger out to the left."""
    tube([[(0.3, 0, 0, 0.42), (0.1, 0, -0.05, 0.42), (0.1, 0, -0.25, 0.36)], [(0.0, 0, 0.18, 0.22), (-0.5, -0.05, 0.22, 0.2), (-1.0, -0.05, 0.16, 0.19)], [(0.25, -0.1, 0.35, 0.22), (0.0, -0.3, 0.58, 0.18), (-0.25, -0.35, 0.66, 0.17)]], GLOVE)
    for z in (-0.12, -0.38, -0.6):
        tube([[(-0.12, 0, z, 0.17), (-0.3, -0.2, z, 0.17), (-0.05, -0.42, z, 0.16)]], GLOVE)
    tube([[(0.4, 0.05, -0.08, 0.36), (0.75, 0.05, -0.1, 0.3)]], GLOVE)
    ring((0.9, 0.05, -0.1), 0.3, 0.14, CUFF, rot=(0, 85, 0))


def pole():
    cyl((0, 0, 0), 0.34, 1.5, PAPER, r=0.01)
    for i in range(5):
        for c, o in ((RED, 0), ("#2F6FE0", 0.19)):
            z = -0.62 + i * 0.36 + o
            if abs(z) < 0.72:
                ring((0, 0, z), 0.31, 0.055, c, squash=1, rot=(0, 24, 0))
    for z, s in ((0.86, 1), (-0.86, -1)):
        cyl((0, 0, z), 0.44, 0.24, STEEL, r=0.06, metal=0.55)
    ball((0, 0, 1.1), 0.26, STAR)
    turn(0, 0, 0, 0.88, (0, 0, -0.1))


def comb():
    box((0, 0, 0.35), (2.2, 0.2, 0.36), CUFF, 0.1)
    for i in range(12):
        box((-0.97 + i * 0.176, 0, -0.12), (0.1, 0.14, 0.75), CUFF, 0.04)


def shop():
    """A crate with goodies."""
    tube([[(-0.35, 0.1, 0.1, 0.14), (-0.4, 0.1, 0.75, 0.14)]], PINK)
    cyl((-0.41, 0.1, 0.93), 0.09, 0.16, PAPER)
    lathe((0.3, 0.1, -0.1), [(0, 0), (0.28, 0), (0.28, 0.62), (0.14, 0.78), (0.14, 0.95), (0, 0.95)], "#59C8F5")
    cyl((0.3, 0.1, 0.9), 0.17, 0.14, CUFF)
    for i in range(3):
        box((0, -0.55, -0.82 + i * 0.36), (2.0, 0.1, 0.3), [WOOD, "#C9783A", WOOD][i], 0.05)
        box((0, 0.5, -0.82 + i * 0.36), (2.0, 0.1, 0.3), WOOD2, 0.05)
    for x in (-0.94, 0.94):
        box((x, -0.6, -0.46), (0.16, 0.14, 1.1), WOOD2, 0.04)
    plate(star_pts(0.3, 0.15), (0, -0.66, -0.46), 0.05, STAR, 0.03)
    turn(0, 8, 0, 1.0, (0, 0, 0.05))


def book():
    box((0, 0.05, 0), (1.6, 0.4, 2.0), PINK, 0.1)
    box((0.08, 0.02, 0), (1.56, 0.26, 1.86), PAPER, 0.04)
    box((-0.02, -0.19, 0), (1.6, 0.1, 2.0), PINK, 0.05)
    box((-0.66, -0.2, 0), (0.24, 0.12, 2.0), "#D65F95", 0.05)
    tube([[(-0.02, -0.28, 0.2, 0.2), (0.05, -0.28, -0.02, 0.18), (0.13, -0.28, -0.22, 0.05)], [(0.3, -0.28, 0.2, 0.2), (0.2, -0.28, -0.02, 0.18), (0.13, -0.28, -0.22, 0.05)]], RED)
    box((0.45, -0.1, -1.0), (0.16, 0.05, 0.4), STAR, 0.01)
    turn(-14, 0, 8, 0.95)


def gear():
    n = 8
    pts = []
    for i in range(n):
        a = i * 2 * math.pi / n
        for d, r in ((-0.24, 0.72), (-0.17, 0.98), (0.17, 0.98), (0.24, 0.72)):
            pts.append((r * math.sin(a + d), r * math.cos(a + d)))
    plate(pts, (0, 0, 0), 0.2, STEEL, 0.06, metal=0.4)
    cyl((0, -0.12, 0), 0.4, 0.2, GLOVE, "y")
    cyl((0, -0.2, 0), 0.2, 0.12, INK, "y")


def friends():
    """High five: two gloves."""
    hand_mesh()
    a = list(OBS)
    turn(180, 0, 16, 1.2, (-0.6, 0, -0.55), a)
    hand_mesh(TEAL)
    b = [o for o in OBS if o not in a]
    turn(0, 0, -16, 1.2, (0.6, 0.1, -0.55), b)


def sign():
    """Hanging door sign, blank face."""
    tube([[(-0.62, 0, 0.42, 0.035), (0, 0, 0.98, 0.035)], [(0.62, 0, 0.42, 0.035), (0, 0, 0.98, 0.035)]], WOOD2, 0.015)
    cyl((0, -0.05, 1.0), 0.15, 0.16, CUFF, "y")
    box((0, 0, -0.18), (2.36, 0.2, 1.3), WOOD, 0.16)
    box((0, -0.1, -0.18), (2.12, 0.08, 1.06), PAPER, 0.1)
    for x in (-0.62, 0.62):
        cyl((x, -0.1, 0.42), 0.07, 0.08, STAR, "y")


def mirror():
    """Vanity mirror with bulbs; the glass is flat for a face to go in."""
    box((0, 0.05, -1.12), (1.3, 0.5, 0.16), CUFF, 0.07)
    cyl((0, 0.05, -1.0), 0.1, 0.3, STAR)
    cyl((0, 0, 0.1), 1.08, 0.22, CUFF, "y", 0.08)
    cyl((0, -0.08, 0.1), 0.84, 0.14, STAR, "y", 0.03)
    cyl((0, -0.12, 0.1), 0.76, 0.12, "#CDEFFF", "y", 0.01, rough=0.6)
    for i in range(12):
        a = math.radians(i * 30 + 15)
        ball((0.97 * math.sin(a), -0.16, 0.1 + 0.97 * math.cos(a)), 0.095, "#FFF3B8", emit=0.9)
    turn(0, 0, 0, 1.0, (0, 0, 0.05))


def pencil():
    tube([[(0, 0, -0.75, 0.13), (0, 0, 0.6, 0.13)]], STAR)
    cyl((0, 0, 0.75), 0.13, 0.18, STEEL, metal=0.5)
    cyl((0, 0, 0.92), 0.13, 0.2, PINK, r=0.06)
    cyl((0, 0, -0.98), 0.02, 0.32, CREAM, r2=0.14, r=0.01)
    cyl((0, 0, -1.12), 0.005, 0.1, INK, r2=0.05, r=0.005)
    turn(0, 0, 40)


def tick():
    tube([[(-0.7, 0, 0.0, 0.2), (-0.25, 0, -0.5, 0.22), (0.7, 0, 0.62, 0.2)]], "#22B573")


def hourglass():
    for z in (-1, 1):
        cyl((0, 0, z * 0.95), 0.68, 0.18, CUFF, r=0.06)
    lathe((0, 0, 0), [(0.33 + 0.23 * math.sin(abs(z) / 0.86 * math.pi * 0.75 - math.pi / 2 + 0.25), z) for z in np.linspace(-0.86, 0.86, 41)], "#CDEFFF", rough=0.1)
    turn(0, 8)


def chair():
    cyl((0, 0, -1.05), 0.62, 0.14, STEEL, r=0.05, metal=0.5)
    cyl((0, 0, -0.8), 0.14, 0.5, STEEL, metal=0.5)
    box((0, 0, -0.45), (1.3, 1.1, 0.34), CUFF, 0.15)
    box((0, 0.45, 0.35), (1.2, 0.3, 1.3), CUFF, 0.15)
    box((0, 0.42, 1.08), (0.7, 0.26, 0.36), CUFF, 0.12)
    for x in (-0.75, 0.75):
        box((x, -0.1, -0.1), (0.24, 0.9, 0.2), PAPER, 0.09)
        box((x, 0.1, -0.35), (0.12, 0.2, 0.5), STEEL, 0.04, metal=0.5)
    turn(-28, 12, 0, 0.92)


# The builder, the gift boxes and the pause menu
def play():
    plate([(-0.62, 0.86), (0.92, 0), (-0.62, -0.86)], (0, 0, 0), 0.24, TEAL, 0.14)


def skip():
    for x in (-0.95, -0.05):
        plate([(x, 0.62), (x + 0.78, 0), (x, -0.62)], (0, 0, 0), 0.2, CUFF, 0.1)
    box((0.92, 0, 0), (0.22, 0.4, 1.44), CUFF, 0.08)


def stamp():
    """A rubber stamp over the star it has printed."""
    plate(rpts(2.0, 0.62, 0.16), (0, 0.3, -0.92), 0.06, PAPER, 0.03)
    plate(star_pts(0.27, 0.13), (0.62, 0.2, -0.92), 0.04, "#D9576B", 0.02)
    box((-0.18, 0, -0.42), (1.3, 0.8, 0.22), INK, 0.05)
    box((-0.18, 0, -0.2), (1.36, 0.86, 0.32), "#D9576B", 0.09)
    lathe((-0.18, 0, -0.06), [(0, 0), (0.34, 0), (0.2, 0.3), (0.2, 0.62), (0.42, 0.86), (0.42, 1.08), (0.2, 1.24), (0, 1.24)], WOOD)
    turn(0, 10, -7, 1.0, (0.02, 0, 0))


def lamp():
    lathe((0, 0, -1.05), [(0, 0), (0.56, 0), (0.56, 0.12), (0.18, 0.2), (0.12, 0.36), (0.12, 0.9), (0, 0.9)], GLOVE)
    cyl((0, 0, 0.42), 0.88, 1.0, STAR, r=0.06, r2=0.5, emit=0.25)
    cyl((0, 0, -0.07), 0.9, 0.09, CUFF, r=0.03)
    cyl((0, 0, 0.93), 0.52, 0.09, CUFF, r=0.03)
    ball((0, 0, 1.05), 0.1, CUFF)
    turn(0, 10)


def eye():
    n = 24
    lens = [(math.cos(math.pi * i / n), 0.66 * math.sin(math.pi * i / n) ** 1.2) for i in range(n + 1)]
    plate(lens + [(-x, -z) for x, z in lens[1:-1]], (0, 0, 0), 0.2, WHITE, 0.12)
    cyl((0, -0.24, 0), 0.5, 0.1, TEAL, "y")
    cyl((0, -0.32, 0), 0.26, 0.08, INK, "y")
    ball((0.15, -0.42, 0.17), 0.11, WHITE)
    for x, a in ((-0.62, -34), (0, 0), (0.62, 34)):
        tube([[(x, 0, 0.92 - abs(x) * 0.42, 0.075), (x * 1.32, 0, 1.18 - abs(x) * 0.5, 0.075)]], INK)


def info():
    cyl((0, 0, 0), 0.98, 0.26, "#4C7DF0", "y", 0.09)
    ball((0, -0.2, 0.5), 0.17, WHITE, (1, 0.5, 1))
    box((0, -0.2, -0.2), (0.3, 0.2, 0.86), WHITE, 0.1)


def swirl(side):
    """Three quarters round, with an arrow head at the end of it."""
    tube([[(side * 0.72 * math.cos(a), 0, 0.68 * math.sin(a) - 0.2, 0.17) for a in np.linspace(math.radians(-165), math.radians(88), 16)]], STAR)
    plate([(side * x, z) for x, z in ((-0.62, 0.48), (0.08, 0.94), (0.08, 0.02))], (0, -0.05, 0), 0.2, STAR, 0.07)


def turnleft():
    swirl(1)


def turnright():
    swirl(-1)


def store():
    """A box to put it away in."""
    box((0, 0, -0.42), (1.7, 1.1, 1.1), "#D99A55", 0.05)
    box((0, 0, 0.12), (1.46, 0.86, 0.1), WOOD2, 0.02)
    for s in (-1, 1):
        box((s * 1.0, 0, 0.32), (0.62, 1.1, 0.08), "#EBB878", 0.03, (0, -s * 38, 0))
    box((0, -0.6, 0.0), (1.74, 0.08, 0.3), "#EBB878", 0.03, (-20, 0, 0))
    plate([(-0.2, 0.42), (0.2, 0.42), (0.2, 0.02), (0.46, 0.02), (0, -0.46), (-0.46, 0.02), (-0.2, 0.02)], (0, -0.5, 0.92), 0.14, "#D9576B", 0.07)
    turn(0, 12, 0, 0.98, (0, 0, -0.12))


def grid(n, color):
    s = 1.9 / n
    for i in range(n):
        for j in range(n):
            x, z = (i - (n - 1) / 2) * s, (j - (n - 1) / 2) * s
            box((x, 0, z), (s * 0.86, 0.3, s * 0.86), color if (i + j) % 2 == 0 else PAPER, 0.1)


def gridfine():
    grid(4, TEAL)


def gridwide():
    grid(2, TEAL)


def everything():
    """Four little things: all kinds together."""
    box((-0.52, 0, 0.52), (0.84, 0.4, 0.84), GLOVE, 0.16)
    cyl((0.52, 0, 0.52), 0.46, 0.4, CUFF, "y", 0.1)
    plate([(-0.94, -0.92), (-0.52, -0.14), (-0.1, -0.92)], (0, 0, 0), 0.24, TEAL, 0.08)
    plate(star_pts(0.5, 0.25), (0.52, 0, -0.55), 0.2, STAR, 0.07)


def deskfan():
    lathe((0, 0.1, -1.1), [(0, 0), (0.5, 0), (0.5, 0.12), (0.12, 0.24), (0.1, 0.5), (0, 0.5)], CUFF)
    for i in range(4):
        a = math.radians(90 * i + 20)
        ball((0.36 * math.cos(a), 0, 0.22 + 0.36 * math.sin(a)), 0.36, TEAL, (1, 0.25, 0.62), (0, -math.degrees(a), 0))
    cyl((0, -0.12, 0.22), 0.16, 0.2, STAR, "y")
    ring((0, 0, 0.22), 0.86, 0.075, STEEL, metal=0.4)


def plant():
    lathe((0, 0, -1.1), [(0, 0), (0.42, 0), (0.58, 0.7), (0.66, 0.7), (0.66, 0.9), (0.5, 0.9), (0, 0.86)], CUFF)
    for x, z, a, s in ((-0.5, 0.2, -52, 1), (0.5, 0.2, 52, 1), (-0.26, 0.5, -20, 1.1), (0.28, 0.48, 22, 1.1), (0, 0.42, 0, 1.15)):
        ball((x, -0.1 if x == 0 else 0.05, z), 0.52 * s, GREEN if x else "#59CB72", (0.42, 0.25, 1), (0, a, 0))


def picture():
    box((0, 0, 0), (2.0, 0.2, 1.7), STAR, 0.1)
    box((0, -0.1, 0), (1.66, 0.1, 1.36), "#A9E4FF", 0.02)
    cyl((0.46, -0.17, 0.32), 0.18, 0.04, "#FFF08A", "y")
    plate([(-0.8, -0.66), (-0.26, 0.24), (0.16, -0.3), (0.4, -0.02), (0.8, -0.66)], (0, -0.17, 0), 0.04, GREEN, 0.02)


def purifier():
    box((0, 0, -0.32), (1.24, 0.8, 1.4), WHITE, 0.2)
    for i in range(4):
        box((0, -0.42, -0.72 + i * 0.2), (0.82, 0.06, 0.08), STEEL, 0.03)
    cyl((0, -0.42, 0.14), 0.13, 0.08, TEAL, "y", emit=0.4)
    for x in (-0.38, 0.0, 0.38):
        tube([[(x, 0, 0.56, 0.07), (x + 0.12, 0, 0.74, 0.075), (x - 0.06, 0, 0.94, 0.07), (x + 0.06, 0, 1.12, 0.05)]], "#59C8F5")


def screen():
    """A folding screen."""
    for i, (x, a) in enumerate(((-0.72, 24), (0, -24), (0.72, 24))):
        box((x, 0, 0), (0.76, 0.12, 2.0), WOOD, 0.05, (0, 0, a))
        box((x, -0.08, 0.05), (0.52, 0.1, 1.66), PINK if i != 1 else CREAM, 0.03, (0, 0, a))
    turn(0, 6)


def fishtank():
    ball((0, 0, -0.1), 0.98, "#8FD8FF", (1, 0.8, 0.9), rough=0.12)
    ring((0, 0, 0.68), 0.6, 0.09, WHITE, "z")
    ball((-0.08, -0.72, -0.12), 0.34, CUFF, (1.2, 0.4, 0.8))
    plate([(0, 0), (0.34, 0.28), (0.34, -0.28)], (0.24, -0.76, -0.12), 0.08, CUFF, 0.04)
    ball((-0.28, -0.88, -0.05), 0.07, INK)
    for x, z, r in ((-0.5, 0.26, 0.08), (-0.36, 0.46, 0.055)):
        ball((x, -0.8, z), r, WHITE)
    turn(0, 8)


def trophy():
    box((0, 0, -0.98), (1.1, 0.7, 0.3), WOOD2, 0.06)
    lathe((0, 0, -0.84), [(0, 0), (0.36, 0), (0.12, 0.2), (0.12, 0.46), (0.5, 0.7), (0.72, 1.2), (0.74, 1.74), (0.62, 1.74), (0, 1.6)], STAR, metal=0.2)
    for s in (-1, 1):
        tube([[(s * 0.62, 0, 0.66, 0.09), (s * 1.06, 0, 0.62, 0.09), (s * 0.96, 0, 0.14, 0.09), (s * 0.54, 0, 0.0, 0.09)]], STAR, metal=0.2)
    plate(star_pts(0.28, 0.14), (0, -0.74, 0.4), 0.06, WHITE, 0.03)
    turn(0, 6)


def couch():
    for s in (-1, 1):
        cyl((s * 0.78, -0.2, -0.78), 0.09, 0.3, WOOD2)
        box((s * 0.98, -0.12, -0.2), (0.42, 1.0, 0.86), TEAL2, 0.19)
        box((s * 0.4, 0.2, 0.22), (0.84, 0.44, 0.98), TEAL, 0.2)
        box((s * 0.4, -0.24, -0.26), (0.82, 0.86, 0.36), TEAL, 0.15)
    box((0, 0, -0.54), (1.7, 0.86, 0.24), TEAL2, 0.08)
    box((-0.42, -0.42, 0.12), (0.52, 0.2, 0.52), STAR, 0.1, (-14, 16, 0))
    turn(0, 14)


def table():
    cyl((0, 0, 0.16), 1.06, 0.2, WOOD, r=0.09)
    for a in (35, 145, 270):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        tube([[(x * 0.52, y * 0.52, 0.1, 0.12), (x * 0.82, y * 0.82, -0.9, 0.08)]], WOOD2)
    cyl((0.24, -0.1, 0.46), 0.25, 0.44, CUFF, r=0.08, r2=0.28)
    ring((0.56, -0.1, 0.47), 0.15, 0.055, CUFF)
    box((-0.42, -0.1, 0.33), (0.62, 0.44, 0.14), GLOVE, 0.05, (0, 0, 18))
    turn(0, 20)


def bookshelf():
    box((0, 0.3, 0), (1.7, 0.1, 2.1), WOOD2, 0.03)
    for s in (-1, 1):
        box((s * 0.86, 0, 0), (0.17, 0.7, 2.2), WOOD, 0.06)
        box((0, 0, s * 1.03), (1.88, 0.72, 0.17), WOOD, 0.06)
    box((0, 0, 0.0), (1.6, 0.66, 0.13), WOOD, 0.04)
    for z, row in ((0.09, ((CUFF, 0.76), (TEAL, 0.62), (STAR, 0.72), (GLOVE, 0.58))), (-0.92, ((GREEN, 0.6), (PINK, 0.76), (WHITE, 0.66)))):
        for i, (c, h) in enumerate(row):
            box((-0.62 + i * 0.3, -0.1, z + h / 2), (0.27, 0.5, h), c, 0.07)
    box((0.42, -0.1, -0.6), (0.25, 0.5, 0.72), RED, 0.07, (0, -20, 0))


def gamepad():
    tube([[(-0.84, 0, -0.5, 0.3), (-0.62, 0, 0.14, 0.42), (0, 0, 0.2, 0.42), (0.62, 0, 0.14, 0.42), (0.84, 0, -0.5, 0.3)]], GLOVE)
    for size in ((0.42, 0.12, 0.15), (0.15, 0.12, 0.42)):
        box((-0.6, -0.42, 0.18), size, WHITE, 0.05)
    for x, z, c in ((0.6, 0.36, STAR), (0.6, 0.0, RED), (0.42, 0.18, TEAL), (0.78, 0.18, GREEN)):
        ball((x, -0.42, z), 0.105, c, (1, 0.6, 1))
    for s in (-1, 1):
        cyl((s * 0.24, -0.44, -0.12), 0.15, 0.2, INK, "y", 0.05)
        box((s * 0.6, 0.06, 0.55), (0.44, 0.3, 0.2), LILAC, 0.09)


def palm():
    tube([[(0.2, 0, -1.0, 0.2), (0.08, 0, -0.5, 0.16), (0.02, 0, 0, 0.13), (0.1, 0, 0.42, 0.12)]], WOOD)
    ball((0.16, 0, -1.02), 0.62, STAR, (1.2, 0.7, 0.24))
    for a, k, c in ((-28, 1.0, GREEN), (208, 1.0, GREEN), (28, 0.94, "#59CB72"), (152, 0.94, "#59CB72"), (90, 0.62, GREEN)):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        top = [(0.1 + ca * r * k, 0.44 + sa * r * k + 0.5 * r * (0.95 - r) + w) for r, w in ((0, 0.06), (0.3, 0.17), (0.65, 0.16), (1.02, -0.12))]
        low = [(x, z - d) for (x, z), d in zip(top, (0.12, 0.32, 0.34, 0.04))]
        plate(top + low[::-1], (0, -0.06 * (a % 7) + 0.1, 0), 0.08, c, 0.05)
    for x, y in ((-0.04, -0.24), (0.24, -0.28)):
        ball((x, y, 0.32), 0.15, WOOD2)


def bow(at, color, k=1.0):
    x, y, z = at
    for s in (-1, 1):
        ring((x + s * 0.34 * k, y, z + 0.16 * k), 0.27 * k, 0.1 * k, color, rot=(90, s * 28, 0))
    ball((x, y - 0.06, z + 0.06 * k), 0.17 * k, color)


GIFTS = dict(little=(TEAL, PAPER), ribbon=(PINK, "#D9576B"), grand=(GLOVE, STAR), pet=(CREAM, TEAL), gold=(STAR, "#D9576B"))
def pads(at, k, color):
    """A paw print, k = half its height."""
    x, y, z = at
    ball((x, y, z - 0.3 * k), 0.56 * k, color, (1.1, 0.35, 0.85))
    for dx, dz, r in ((-0.72, 0.22, 0.24), (-0.27, 0.62, 0.27), (0.27, 0.62, 0.27), (0.72, 0.22, 0.24)):
        ball((x + dx * k, y, z + dz * k), r * k, color, (0.9, 0.5, 1.2))


def paw():
    pads((0, 0, 0), 1.05, GLOVE)


def gift(paper, ribbon, lid):
    """Both pictures of one box share a frame, so the lid sits where it belongs."""
    if not lid:
        box((0, 0, -0.44), (1.56, 1.2, 1.1), paper, 0.06)
        box((0, 0, -0.44), (0.34, 1.24, 1.12), ribbon, 0.03)
        if paper == CREAM:
            for x in (-0.47, 0.47):
                pads((x, -0.6, -0.5), 0.3, CUFF)
    else:
        box((0, 0, 0.26), (1.8, 1.4, 0.38), paper, 0.08)
        box((0, 0, 0.26), (0.38, 1.44, 0.4), ribbon, 0.03)
        bow((0, -0.5, 0.5), ribbon, 1.15)
        if paper == GLOVE:
            for x in (-0.66, 0.66):
                plate(star_pts(0.15, 0.07), (x, -0.74, 0.25), 0.03, STAR, 0.02)
    turn(0, 12, 0, 0.95, (0, 0, 0.0))


# Cash by Post (client/HudCash): one thing per pack, each holding more than the one before
def bill(at, yaw=0, pitch=0, roll=0, k=1.0):
    n = len(OBS)
    box((0, 0, 0), (1.1, 0.05, 0.56), TEAL, 0.02)
    box((0, -0.025, 0), (0.94, 0.03, 0.4), TEAL2, 0.02)
    cyl((0, -0.045, 0), 0.17, 0.03, PAPER, "y", 0.01)
    word("$", 0.36, (0, -0.065, -0.015), INK, 0.003, -90 if abs(roll) > 45 else 0, bold=True)     # upright on a note that stands
    turn(yaw, pitch, roll, k, at, OBS[n:])


def brick(at, yaw=0, k=1.0, band=PAPER):
    """A banded bundle lying flat."""
    n = len(OBS)
    box((0, 0, 0), (1.0, 0.54, 0.2), "#BDEBDD", 0.03)
    box((0, 0, 0.1), (1.0, 0.54, 0.04), TEAL, 0.02)
    box((0, 0, 0.0), (0.26, 0.57, 0.26), band, 0.03)
    turn(yaw, 0, 0, k, at, OBS[n:])


def gold(at, yaw=0, pitch=0, roll=0, k=1.0):
    n = len(OBS)
    cyl((0, 0, 0), 0.3, 0.09, STAR, "y", 0.03, metal=0.35, rough=0.2)
    ring((0, -0.045, 0), 0.22, 0.02, "#E09A00")
    word("$", 0.4, (0, -0.05, -0.015), "#A56400", 0.004, bold=True)
    turn(yaw, pitch, roll, k, at, OBS[n:])


def cashjar():
    bill((-0.2, 0.1, 0.62), 10, 0, -72, 0.86)
    bill((0.24, 0.0, 0.66), -14, 0, -108, 0.86)
    bill((0.02, -0.12, 0.5), 0, 0, -88, 0.8)
    for i in range(46):
        a, z = i * 2.4, -0.88 + 0.019 * i
        gold((0.47 * math.cos(a), 0.42 * math.sin(a), z), i * 47 % 60 - 30, 20 + i * 31 % 50, i * 70, 0.84)
    glass = lathe((0, 0, 0), [(0, -1.12), (0.66, -1.12), (0.76, -1.0), (0.78, -0.2), (0.76, 0.16), (0.6, 0.36), (0.6, 0.5)], "#F4FBFF")
    glass["glass"] = True
    ring((0, 0, 0.5), 0.61, 0.06, "#D9F3FF", "z")
    ring((0, 0, 0.36), 0.6, 0.045, STAR, "z", metal=0.3)
    plate(rpts(0.98, 0.46, 0.08), (0, -0.82, -0.34), 0.03, PAPER, 0.02, (0, -4, 0))
    word("TIPS", 0.36, (0, -0.87, -0.35), CUFF, 0.01, -4)
    gold((0.86, -0.7, -0.86), -14, 0, 12, 0.95)
    gold((-0.78, -0.75, -0.98), 10, 72, 0, 0.9)
    turn(0, 13, 0, 0.98, (0, 0, 0.1))


def cashenvelope():
    plate([(-1.02, 0), (1.02, 0), (0.14, 0.78), (-0.14, 0.78)], (0, 0.22, 0.1), 0.03, "#E8DAB4", 0.03)
    bill((-0.42, 0.1, 0.34), 0, 0, -104, 1.05)
    bill((0.44, 0.1, 0.34), 0, 0, -76, 1.05)
    bill((0.0, 0.03, 0.42), 0, 0, -90, 1.05)
    plate(rpts(2.1, 1.3, 0.1), (0, -0.1, -0.46), 0.1, CREAM, 0.03)
    for i in range(9):                                      # airmail edges
        x, c = -0.88 + i * 0.22, (RED, "#3E6FD8")[i % 2]
        for z in (0.1, -1.02):
            plate([(x - 0.1, -0.055), (x + 0.02, -0.055), (x + 0.1, 0.055), (x - 0.02, 0.055)], (0, -0.19, z), 0.01, c, 0.006)
    for s in (-1, 1):
        plate([(s * 0.98, 0.0), (s * 0.98, -0.035), (0, -0.62), (0, -0.58)], (0, -0.18, 0.02), 0.012, "#D8C48E", 0.006)
    cyl((0, -0.2, -0.56), 0.27, 0.1, RED, "y", 0.04)
    plate(star_pts(0.17, 0.08), (0, -0.27, -0.56), 0.02, "#FF9A9E", 0.015)
    turn(0, 4, 7, 0.98, (0, 0, 0.08))


def cashtill():
    box((0, 0.35, -0.5), (2.1, 1.3, 0.56), CUFF, 0.1)
    box((0, 0.5, 0.0), (1.86, 0.95, 0.62), CUFF, 0.16, (-24, 0, 0))
    for r in range(2):
        for i in range(5):
            cyl((-0.64 + i * 0.32, 0.0 + r * 0.11, 0.06 + r * 0.25), 0.105, 0.16, [PAPER, STAR, PAPER, TEAL, PAPER][(i + r * 2) % 5], rot=(66, 0, 0))
    box((0, 0.7, 0.42), (0.5, 0.3, 0.3), "#C94A28", 0.05)
    box((0, 0.6, 0.68), (1.56, 0.4, 0.5), TEAL, 0.14)
    box((0, 0.38, 0.69), (1.3, 0.06, 0.32), INK, 0.05)
    word("$$$", 0.34, (0, 0.33, 0.68), "#7CFFB0", 0.004, gap=1.3, emit=0.7, bold=True)
    # the drawer, wide open
    box((0, -0.72, -0.68), (1.86, 1.0, 0.1), "#C94A28", 0.03)
    for x in (-0.9, 0.9):
        box((x, -0.72, -0.56), (0.08, 1.0, 0.3), "#D9512B", 0.03)
    for x in (-0.52, 0.12):
        brick((x, -0.62, -0.5), 90, 0.82)
        brick((x, -0.62, -0.32), 88, 0.82, (PINK, STAR)[x > 0])
    for y, n in ((-0.42, 7), (-0.88, 5)):
        for i in range(n):
            gold((0.66 + 0.02 * math.sin(i * 5), y, -0.58 + 0.085 * i), 0, 90, 0, 0.8)
    box((0, -1.24, -0.6), (2.0, 0.12, 0.44), CUFF, 0.06)
    ball((0, -1.34, -0.58), 0.1, STAR, metal=0.3)
    bill((-0.62, -1.0, 0.02), 14, -18, -14, 0.62)
    turn(0, 24, 0, 0.93, (0, 0, 0.12))


def cashsafe():
    body, trim = "#7A58E8", "#5A3EC0"
    for at, size in (((0, 0.75, 0), (2.0, 0.12, 1.9)), ((0, 0.05, 0.88), (2.0, 1.5, 0.2)), ((0, 0.05, -0.88), (2.0, 1.5, 0.2)),
                     ((-0.92, 0.05, 0), (0.2, 1.5, 1.9)), ((0.92, 0.05, 0), (0.2, 1.5, 1.9))):
        box(at, size, body, 0.06)
    box((0, 0.66, 0), (1.66, 0.06, 1.6), INK, 0.02)
    for x in (-0.92, 0.92):
        for z in (-0.88, 0.88):
            box((x, -0.68, z), (0.32, 0.16, 0.32), STAR, 0.05, metal=0.35, rough=0.2)
    for x in (-0.7, 0.7):
        cyl((x, 0.0, -1.04), 0.14, 0.16, INK)
    for r in range(3):
        for i, x in enumerate((-0.36, 0.36)):
            brick((x, -0.2 + 0.1 * r, -0.66 + r * 0.235), (4, -5, 3)[(r + i) % 3], 0.7, (STAR, PINK, PAPER)[(r + i) % 3])
    brick((0.0, 0.0, 0.05), 6, 0.7, PINK)
    for i, x in enumerate((-0.34, 0.1, 0.44)):
        gold((x, -0.1, 0.33), 10 * i - 10, 10, 0, 0.8)
    n = len(OBS)                                            # the door, on its left hinge
    box((0.95, 0, 0), (1.86, 0.22, 1.86), body, 0.08)
    box((0.95, -0.1, 0), (1.5, 0.08, 1.5), trim, 0.06)
    ring((0.95, -0.24, 0), 0.4, 0.07, STAR, metal=0.4, rough=0.2)
    for a in (0, 60, 120):
        box((0.95, -0.24, 0), (0.8, 0.07, 0.09), STAR, 0.03, (0, a, 0), metal=0.4, rough=0.2)
    ball((0.95, -0.3, 0), 0.14, CUFF)
    box((0.95, 0.11, 0), (1.5, 0.08, 1.5), trim, 0.06)
    for z in (-0.55, 0, 0.55):
        cyl((1.92, 0, z), 0.1, 0.22, STAR, "x", 0.03, metal=0.35, rough=0.2)
    turn(-118, 0, 0, 1, (-1.0, -0.72, 0), OBS[n:])
    gold((0.16, -1.2, -0.98), -10, 0, 8, 1.0)
    gold((0.5, -1.35, -1.12), 0, 72, 0, 1.0)
    gold((-0.2, -1.3, -1.1), 0, 76, 0, 1.0)
    turn(17, 13, 0, 0.86, (0.06, 0, 0.06))


# The rest of the tool panel, in the colours of the models in Tools.luau
def foam():
    lathe((0, 0, -1.1), [(0, 0), (0.52, 0), (0.58, 0.08), (0.58, 1.05), (0.44, 1.25), (0.24, 1.3), (0, 1.3)], "#FF9CC8")
    cyl((0, 0, -0.6), 0.59, 0.42, PAPER, r=0.02)
    cyl((0, 0, 0.3), 0.27, 0.2, PAPER)
    cyl((0, 0, 0.52), 0.08, 0.3, PAPER)
    tube([[(0.2, 0, 0.74, 0.13), (-0.2, 0, 0.74, 0.13), (-0.5, 0, 0.7, 0.09), (-0.62, 0, 0.56, 0.07)]], PAPER)
    for x, z, r in ((-0.72, 0.3, 0.2), (-0.92, 0.08, 0.15), (-0.62, 0.05, 0.13)):
        ball((x, -0.1, z), r, WHITE)
    turn(0, 8, 0, 1.0, (0.18, 0, 0.05))


def rinse():
    """A shower head."""
    tube([[(0.55, 0, -1.0, 0.13), (0.4, 0, -0.35, 0.14), (0.0, 0, 0.3, 0.15)]], "#3C78DC")
    a = list(OBS)
    cyl((0, 0, 0), 0.62, 0.3, STEEL, r=0.1, metal=0.4)
    cyl((0, 0, -0.17), 0.5, 0.06, GLASS)
    turn(0, 30, 28, 1, (-0.12, 0, 0.55), [o for o in OBS if o not in a])
    for x, z in ((-0.75, 0.0), (-0.45, -0.18), (-0.95, -0.4), (-0.62, -0.6)):
        ball((x, -0.1, z), 0.11, "#59C8F5", (0.8, 0.8, 1.35), (0, 25, 0))


def towel():
    for i, (z, w) in enumerate(((-0.55, 2.0), (-0.08, 1.94), (0.4, 1.86))):
        box((0, 0, z), (w, 1.2, 0.44), WHITE, 0.21)
        for x in (-0.5, 0.5):
            box((x, -0.01, z), (0.2, 1.24, 0.47), "#78BEFF", 0.22)
    turn(-24, 20, 0, 0.92)


def toothbrush():
    tube([[(0, 0, -1.1, 0.13), (0, 0, -0.3, 0.12), (0.03, 0, 0.35, 0.08), (0, 0, 0.95, 0.12)]], "#5ABEFF")
    for i in range(5):
        box((-0.26, 0, 0.5 + i * 0.13), (0.34, 0.2, 0.11), WHITE if i % 2 else "#78E6C8", 0.03)
    turn(0, 0, 36, 1.0, (0.05, 0, 0))


def cup():
    lathe((0, 0, -0.95), [(0, 0), (0.5, 0), (0.55, 0.05), (0.74, 1.6), (0.7, 1.68), (0.64, 1.6), (0, 1.55)], WHITE)
    cyl((0, 0, -0.25), 0.61, 0.5, "#3C78DC", r=0.02, r2=0.68)
    cyl((0, 0, 0.62), 0.65, 0.06, "#59C8F5")
    turn(0, 14)


def lipstick():
    cyl((0, 0, -0.72), 0.42, 0.75, INK, r=0.06)
    cyl((0, 0, -0.18), 0.34, 0.45, "#E6B93C", metal=0.4)
    lathe((0, 0, 0.0), [(0.27, 0), (0.27, 0.62), (0.24, 0.8), (0.1, 0.98), (0, 1.0)], "#E8304F")
    turn(0, 0, 18)


def blush():
    tube([[(0, 0, -1.15, 0.08), (0, 0, -0.1, 0.12)]], INK)
    cyl((0, 0, 0.1), 0.17, 0.4, "#E6B93C", metal=0.4)
    ball((0, 0, 0.62), 0.42, "#FF6EB4", (0.95, 0.8, 1.15))
    ball((0, 0, 0.9), 0.24, "#FFA9D2", (1, 0.9, 1))
    turn(0, 0, 38)


def shadow():
    """An open palette."""
    box((0, 0, -0.3), (1.9, 0.24, 1.0), INK, 0.12)
    box((0, 0.1, 0.55), (1.9, 0.16, 0.9), INK, 0.12)
    box((0, 0, 0.56), (1.6, 0.08, 0.64), GLASS, 0.05)
    for i, c in enumerate(("#7D286E", "#E8A0D8", "#59C8F5")):
        cyl((-0.56 + i * 0.56, -0.13, -0.3), 0.22, 0.08, c, "y")
    turn(0, 0, -8)


def browpencil():
    tube([[(0, 0, -0.95, 0.15), (0, 0, 0.45, 0.15)]], "#7A4C36")
    cyl((0, 0, -0.95), 0.17, 0.26, "#E6B93C", metal=0.4)
    cyl((0, 0, 0.75), 0.15, 0.36, "#E1B482", r2=0.06, r=0.01)
    cyl((0, 0, 0.99), 0.06, 0.16, "#3C2823", r2=0.01, r=0.005)
    turn(0, 0, 38)


def tool(name):
    """One of the ladder tools: the game's own model as its icon stands (tools/art/cast.py takes it from the game)."""
    def build():
        with open(os.path.join(ROOT, "tools", "art", "_out", "cast.pkl"), "rb") as f:
            m = pickle.load(f)["tools"][name]
        P, N, C = [m[k] @ np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float) if k != "C" else m[k] for k in "PNC"]
        P = (P - (P.max(0) + P.min(0)) / 2) * 2.3 / (P.max(0) - P.min(0))[[0, 2]].max()
        groups = {}                             # pieces of one colour are one object, so ink runs only where colours meet
        for i in np.unique(m["I"]):
            sel = m["I"] == i
            groups.setdefault((m["M"][sel][0], *np.round(C[sel].mean(0) * 3).astype(int)), []).append(i)
        for (kind, *_), ids in groups.items():
            T = m["T"][np.isin(m["I"][m["T"][:, 0]], ids)]
            used, T = np.unique(T, return_inverse=True)
            T = T.reshape(-1, 3)
            p, n = P[used], N[used]
            away = (np.cross(p[T[:, 1]] - p[T[:, 0]], p[T[:, 2]] - p[T[:, 0]]) * n[T].sum(1)).sum(1) < 0
            T[away] = T[away][:, ::-1]
            me = bpy.data.meshes.new(name)
            me.from_pydata(p.tolist(), [], T.tolist())
            ob = put(bpy.data.objects.new(name, me), "#FFFFFF")
            me.normals_split_custom_set_from_vertices(n.tolist())
            me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set(
                "color", np.c_[np.where(C[used] <= 0.04045, C[used] / 12.92, ((C[used] + 0.055) / 1.055) ** 2.4), np.ones(len(used))].astype(np.float32).ravel())
            mt = mat("#FFFFFF", 0.6 if kind == "metal" else 0.0, 0.3).copy()
            v = mt.node_tree.nodes.new("ShaderNodeVertexColor")
            v.layer_name = "Col"
            mt.node_tree.links.new(v.outputs["Color"], mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
            ob.data.materials.clear()
            ob.data.materials.append(mt)
    return build


PROPS = {k: v for k, v in list(globals().items()) if callable(v) and getattr(v, "__module__", "") == "__main__"
         and k not in "srgb mat put box cyl ball ring lathe curve tube plate word star_pts rpts turn hand_mesh tool Matrix Vector light swirl grid bow gift pads bill brick gold".split()}
for _id, _two in GIFTS.items():
    PROPS["gift_" + _id] = lambda two=_two: gift(*two, False)
    PROPS["gift_" + _id + "_lid"] = lambda two=_two: gift(*two, True)
for _id, _model in dict(safetyscissors="safetyscissors", scissors="kitchenscissors", barberscissors="barberscissors", proscissors="proscissors", hairbrush="hairbrush", fan="fan",
                        leafblower="leafblower", airblower="airblower", cream="creamjar", maskbrush="maskspreader", extractor="tweezers", suction="skinvac").items():
    PROPS[_id] = tool(_model)


def light(at, size, power, color):
    d = bpy.data.lights.new("l", "AREA")
    d.size, d.energy, d.color = size, power, color
    o = bpy.data.objects.new("l", d)
    scene.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()


light((-2.6, -5, 6), 3, 520, (1, 0.97, 0.93))
light((6, -5, -1), 4, 90, (0.75, 0.8, 1))
light((4, 4, 5), 3, 350, (1, 0.7, 0.85))
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes.get("Background") or scene.world.node_tree.nodes.new("ShaderNodeBackground")
bg.inputs[0].default_value, bg.inputs[1].default_value = (0.78, 0.75, 1, 1), 0.6
cam = bpy.data.cameras.new("c")
cam.type, cam.ortho_scale = "ORTHO", VIEW
co = bpy.data.objects.new("c", cam)
co.location, co.rotation_euler = (0, -20, 0), (math.pi / 2, 0, 0)
scene.collection.objects.link(co)
scene.camera = co
scene.render.film_transparent = True
scene.render.dither_intensity = 0
scene.render.resolution_x = scene.render.resolution_y = PX
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
os.makedirs(OUT, exist_ok=True)

for name in ONLY or PROPS:
    PROPS[name]()
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 48, True
    for ob in OBS:
        if "glass" in ob:                                   # clear: what is in it shows, and has the ink lines
            m = ob.data.materials[0] = ob.data.materials[0].copy()
            for k, v in {"Transmission Weight": 1.0, "IOR": 1.08, "Roughness": 0.03}.items():
                m.node_tree.nodes["Principled BSDF"].inputs[k].default_value = v
    scene.render.filepath = os.path.join(os.path.abspath(OUT), name + ".png")
    bpy.ops.render.render(write_still=True)
    # flat piece colours: letters share one, or their outlines would clog
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_shadows = "FLAT", "OBJECT", False, False
    scene.display.render_aa = "OFF"
    for i, ob in enumerate(OBS):
        ob.hide_render = "glass" in ob
        ob.color = ((i * 67 % 13 + 1) / 14, (i * 41 % 11 + 1) / 12, (i * 29 % 7 + 1) / 8, 1)
    scene.render.filepath = os.path.join(os.path.abspath(OUT), name + "_id.png")
    bpy.ops.render.render(write_still=True)
    for ob in OBS:
        bpy.data.objects.remove(ob)
    OBS.clear()
