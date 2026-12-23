"""Builds, checks and exports the four shop room shells (shapes: shop_tiers.py, concept: design/maps/*_look.png).

    python tools/blender/build_shop.py [tier ...]
    blender -b --python-exit-code 1 -P tools/blender/build_shop.py -- [tier ...] --render      (pictures need Blender)

Writes src/shared/meshes/ShopKit.luau (pieces several tiers use) and Shop1..Shop4.luau: one mesh per file in the project
format, one vertex tag per piece, plus `pieces` (material) and `place` (every copy), read by src/client/Scenery.luau.
Prints triangles and memory per tier. --render writes design/maps/t<N>_<id>_views.png and _map.png.
"""
import json, math, os, random, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshkit as mk
from shop_geo import WHITE, finish, hx, mix, palette, rays, rotY
from shop_tiers import BAYS, TIERS, kit

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
ONLY = [int(a) for a in ARGS if a.isdigit()] or [1, 2, 3, 4]
MAPS = os.path.join(mk.ROOT, "design", "maps")
PH = json.load(open(os.path.join(MAPS, "placeholders.json"), encoding="utf-8"))


def placed(T, K, skip=()):
    for name, x, y, z, yaw, tint in T.place:
        if name not in skip:
            yield name, T.P.get(name) or K[name], rotY(yaw), np.array([x, y, z], float)


def room_rays(T, K):
    tris = []
    for _, p, R, o in placed(T, K, ("sky", "street")):
        for f in p.F:
            q = f[0] @ R.T + o
            tris += [(q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)]
    return rays(np.array(tris), 2.6)


# ------------------------------------------------------------------------------------------------ export
def lua_hex(c):
    return '"#%02X%02X%02X"' % tuple(int(round(a)) for a in hx(c))


def export(name, pieces, done, place):
    names = sorted(pieces)
    P, N, C = (np.concatenate([done[n][i] for n in names]) for i in range(3))
    start = np.cumsum([0] + [len(done[n][0]) for n in names])
    assert start[-1] < 65536, name
    pal, ci, step = palette([tuple(c) for c in C])
    n = len(P)
    mesh = {"positions": P, "normals": N, "uvs": np.zeros((n, 2)), "color": ci, "tag": np.repeat(np.arange(len(names)), np.diff(start)),
            "skin_ids": np.zeros((n, 4), int), "skin_w": np.tile([1.0, 0, 0, 0], (n, 1)), "tris": np.concatenate([done[k][3] + s for k, s in zip(names, start)]),
            "bones": [("Root", None, (0, 0, 0))], "tags": names, "colors": [lua_hex(c).strip('"') for c in pal]}
    rows = []
    for k in names:
        p = pieces[k]
        a = ['material = "%s"' % p.mat] + (["color = " + lua_hex(p.color)] if p.color else []) + (["reflectance = %g" % p.reflect] if p.reflect else []) + (["shadow = true"] if p.shadow else [])
        rows.append("\t\t%s = { %s },\n" % (k, ", ".join(a)))
    fields = "\tpieces = {\n%s\t},\n" % "".join(rows)
    if place:
        fields += "\tplace = { -- piece, x, y, z, yaw (degrees), tint\n%s\t},\n" % "".join(
            '\t\t{ "%s", %g, %g, %g, %g%s },\n' % (a, round(x, 4), round(y, 4), round(z, 4), yaw, ", " + lua_hex(t) if t else "") for a, x, y, z, yaw, t in place)
    size, _ = mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), name, mesh, "build_shop.py", fields=fields)
    return size, step


# ------------------------------------------------------------------------------------------------ checks
def check(T, K):
    """Bench tops exactly where Config.luau has them; nothing of the shell where people walk, sit or work."""
    solid = [(name, np.concatenate([f[0] for f in p.F]) @ R.T + o) for name, p, R, o in placed(T, K)]
    want = {(round(c + x, 3), round(z, 3)) for c in BAYS for x, z in ((3.7, -3.2), (-3.7, -3.2), (0, -6.9))}
    tops = set()
    for name, V in solid:
        lo, hi = V.min(0), V.max(0)
        if name == "benchtop":
            assert abs(hi[1] - 3.8) < 1e-6 and abs((hi[0] - lo[0]) * (hi[2] - lo[2]) - 7.6 * 2.4) < 1e-6, "bench top changed"
            tops.add((round((lo[0] + hi[0]) / 2, 3), round((lo[2] + hi[2]) / 2, 3)))
        if name == "riser":
            assert abs(hi[1] - 4.5) < 1e-6, "riser changed"
        if name in ("floor", "bayline", "mat", "medal"):
            assert hi[1] < .04, name + " would trip a customer"
    assert tops == want, "benches moved: %s" % (tops ^ want)

    def clear(what, lo, hi, skip=()):
        for name, V in solid:
            hit = ((V > lo) & (V < hi)).all(1)
            assert name in skip or not hit.any(), "%s: %s stands in %s at %s" % (T.id, name, what, V[hit][0].round(2))
    for c in BAYS:
        clear("the station", (c - 2.4, .1, -5.5), (c + 2.4, 9, 2.6), ("pull", "drawer", "baddrawer"))
        aisle = c + (-6.5 if c > 0 else 6.5)                            # Config.walkPath
        path = [(0, -17), (aisle, -11), (aisle, 3.5), (c, 3.5)]
        for a, b in zip(path, path[1:]):
            for t in np.linspace(0, 1, 25):
                x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                clear("the walk line", (x - 1.2, .1, z - 1.2), (x + 1.2, 8, z + 1.2))
    for b in PH["tiers"][T.n - 1] + PH["decor"]:
        for c in BAYS if b.get("bay") else (0,):
            mid = np.array(b["at"], float) + [c, b["size"][1] / 2, 0]
            half = np.array(b["size"]) / 2 - .12
            if (half > 0).all():
                for name in sorted({name for name, V in solid if (abs(V - mid) < half).all(1).any()}):
                    print("  note: %s reaches into placeholder %s" % (name, b["id"]))


# ------------------------------------------------------------------------------------------------ pictures
def render(T, done):
    import bpy
    from mathutils import Vector
    sc = bpy.context.scene
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bl = lambda a: np.stack([-a[..., 0], a[..., 2], a[..., 1]], -1)     # Roblox -> Blender; yaw keeps its sign
    def lin(c):
        c = np.asarray(hx(c), float) / 255
        return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

    def material(mat, tint, refl):
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        m.use_backface_culling = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        mul = nt.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = lin(tint)
        nt.links.new(a.outputs[0], mul.inputs[0])
        nt.links.new(mul.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = .38 if mat == "Metal" else .2 if refl else .5
        b.inputs["Metallic"].default_value = .7 if mat == "Metal" else refl
        if mat == "Neon":
            nt.links.new(mul.outputs[0], b.inputs["Emission Color"])
            mul_in = b.inputs["Base Color"]
            nt.links.remove(mul_in.links[0])
            mul_in.default_value = (0, 0, 0, 1)
            b.inputs["Emission Strength"].default_value = 1
        return m

    meshes, mats, roof = {}, {}, []
    for name, x, y, z, yaw, tint in T.place:
        V, N, C, F, p = done[name]
        if name not in meshes:
            me = meshes[name] = bpy.data.meshes.new(name)
            me.from_pydata(bl(V).tolist(), [], F.tolist())
            ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            ca.data.foreach_set("color", np.concatenate([lin(C), np.ones((len(C), 1))], 1).ravel().astype(np.float32))
            me.shade_smooth()
            me.normals_split_custom_set_from_vertices(bl(N).tolist())
            me.materials.append(None)
        key = (p.mat, hx(tint or p.color or WHITE), p.reflect)
        if key not in mats:
            mats[key] = material(*key)
        o = bpy.data.objects.new(name, meshes[name])
        sc.collection.objects.link(o)
        o.material_slots[0].link = "OBJECT"
        o.material_slots[0].material = mats[key]
        o.location = bl(np.array([x, y, z], float))
        o.rotation_euler = (0, 0, math.radians(yaw))
        if name in ("ceil", "coffer", "rosette", "rail"):
            roof.append(o)

    ghost = bpy.data.materials.new("placeholder")                       # props to come: see-through violet boxes
    ghost.use_nodes = True
    ghost.surface_render_method = "BLENDED"
    b = ghost.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (.2, .1, 1, 1)
    b.inputs["Alpha"].default_value = .13
    for b in PH["common"] + PH["tiers"][T.n - 1]:
        for c in BAYS if b.get("bay") else (0,):
            (x, y, z), (w, h, d) = b["at"], b["size"]
            bpy.ops.mesh.primitive_cube_add(size=1, location=bl(np.array([x + c, y + h / 2, z])).tolist())
            o = bpy.context.object
            o.name, o.scale, o.visible_shadow = "PLACEHOLDER " + b["id"], (w, d, h), False
            o.data.materials.append(ghost)

    warm = {1: (1, .93, .74), 2: (1, .97, .9), 3: (1, .84, .66), 4: (1, .86, .67)}[T.n]
    def lamp(pos, e, r, col=warm):
        l = bpy.data.lights.new("l", "POINT")
        l.energy, l.shadow_soft_size, l.color = e, r, col
        o = bpy.data.objects.new("l", l)
        sc.collection.objects.link(o)
        o.location = bl(np.array(pos, float))
    for c in BAYS:
        lamp((c, 11, -1.6), 900, .5); lamp((c, 13, -12), 1000, 1.2); lamp((c, 12.5, 6), 420, 1)
    if T.n == 4:
        for x in (-10, 10):
            lamp((x, 5, 2), 90, .3, (.4, .85, 1))
    w = sc.world = sc.world or bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*lin(mix(WHITE, [255 * a for a in warm], .6)), 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .42
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 32
    sc.view_settings.view_transform = "Standard"
    cd = bpy.data.cameras.new("c")
    cam = bpy.data.objects.new("c", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    cd.sensor_fit = "VERTICAL"

    def shot(eye, look, fov, size, path):
        cd.angle = math.radians(fov)
        sc.render.resolution_x, sc.render.resolution_y = size
        e, l = (Vector(bl(np.array(a, float))) for a in (eye, look))
        cam.location = e
        cam.rotation_euler = (l - e).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)

    tmp, base = os.path.join(bpy.app.tempdir, "v%d.png"), os.path.join(MAPS, "t%d_%s" % (T.n, T.id))
    views, drop = [], 1.7 / 3.2                                         # CameraRig: Config.EYE falls 1.7 over 3.2, 70 degrees high
    for dx, dz, back in ((0, 1, 1), (1, 0, 0), (0, -1, 0), (-1, 0, 0)):  # front (steps back 1), left, back, right
        e = (0, 6.9, -3.2 - dz * back)
        views.append((e, (dx * 5, 6.9 - drop * 5, e[2] + dz * 5), 70))
    views += [((-8.6, 6.6, -14), (4, 4.6, 6), 62), ((8.5, 7.2, -9.8), (-4, 5.2, -20), 66)]
    sheet = np.ones((1620, 1920, 4), np.float32)
    for k, v in enumerate(views):
        shot(*v, (960, 540), tmp % k)
        a = np.empty(960 * 540 * 4, np.float32)
        bpy.data.images.load(tmp % k).pixels.foreach_get(a)
        r, c = 2 - k // 2, k % 2
        sheet[r * 540:(r + 1) * 540, c * 960:(c + 1) * 960] = a.reshape(540, 960, 4)
    out = bpy.data.images.new("sheet", 1920, 1620)
    out.pixels.foreach_set(sheet.ravel())
    out.file_format, out.filepath_raw = "PNG", base + "_views.png"
    out.save()
    for o in roof:
        o.hide_render = True                                            # dollhouse: the near wall is culled, it faces away
    shot((0, 47, -47), (0, 0, -3.5), 38, (1920, 1080), base + "_map.png")


# ------------------------------------------------------------------------------------------------ main
def main():
    K = kit()
    tiers = [f(random.Random(40 + i)) for i, f in enumerate(TIERS)]
    rooms = [room_rays(T, K) for T in tiers]
    shaded = {}
    for name, p in K.items():                                           # kit pieces are shaded once, in the first tidy room that has them
        i = next(i for i in (1, 2, 3, 0) if any(a[0] == name for a in tiers[i].place))
        shaded[name] = finish(p, next(a for a in tiers[i].place if a[0] == name), rooms[i]) + (p,)
    size, step = export("ShopKit", K, shaded, None)
    print("ShopKit: %d KB, colour step %d" % (size / 1024, step))
    for T, cast in zip(tiers, rooms):
        check(T, K)
        if T.n not in ONLY:
            continue
        done = {n: finish(p, next(a for a in T.place if a[0] == n), cast) + (p,) for n, p in T.P.items()}
        size, step = export("Shop%d" % T.n, T.P, done, T.place)
        done.update({k: v for k, v in shaded.items() if any(a[0] == k for a in T.place)})
        nv, nt = {k: len(d[0]) for k, d in done.items()}, {k: len(d[3]) for k, d in done.items()}
        drawn = sum(nt[a[0]] for a in T.place)
        big = max(nt, key=nt.get)
        # Estimates; Roblox publishes no sizes. Editable: position 12, normal 12, uv 8, colour 16 bytes a vertex, four id triples (48)
        # a triangle, doubled for the maps of a mesh that can still grow. Frozen: 36 bytes a packed vertex, 6 bytes of index a triangle.
        edit = {k: 96 * (nv[k] + nt[k]) / 1024 for k in nt}
        print("BUDGET %s: %d meshes, %d parts, %d unique tris, %d drawn tris, %d verts, largest %s %d tris, editable peak %d KB (never freed: %d KB), frozen %d KB, blob %d KB, colour step %d" % (
            T.id, len(nt), len(T.place), sum(nt.values()), drawn, sum(nv.values()), big, nt[big], max(edit.values()), sum(edit.values()), (36 * sum(nv.values()) + 6 * sum(nt.values())) / 1024, size / 1024, step))
        assert drawn < 26000 and len(T.place) < 300, "over the room budget"
        if "--render" in ARGS:
            render(T, done)


main()
