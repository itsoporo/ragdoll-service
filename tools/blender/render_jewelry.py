"""Looks at the jewellery that ships (src/shared/meshes/jewelry) on the game's glove, posed as client/Hands poses it.

    blender --background --factory-startup --python tools/blender/render_jewelry.py -- sheets [id or number ...]
    ... -- poses <id> [left]      every pose of Hands.POSES and the hand signs
    ... -- worn                   both hands as their owner sees them: skin or glove, sleeve and hem (client/Jewelry) and a few pieces
    ... -- clip                   numbers only: how deep the glove comes through the metal, all pieces, poses, both hands

Writes design/png/jewelry/*.jpg. The light is a stand-in for the salon's, not Roblox's renderer.
"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
import hand_rig as hr

OUT = os.path.join(hr.ROOT, "design", "png", "jewelry")
ITEMS = json.load(open(os.path.join(hr.ROOT, "design", "art", "accessories.json"), encoding="utf-8"))["accessories"]
GLOVE, POSES = hr.glove(), hr.poses()
CELL = 420


def piece(item):
    return hr.read_mesh(open(os.path.join(hr.SRC, "shared", "meshes", "jewelry", item["id"] + ".luau"), encoding="utf-8").read())


def posed(mesh, pose, left, watch=False, extra=None):
    """Points, normals, triangles as the game shows them. A watch is not mirrored: its dial must read on either wrist."""
    M = hr.fk(POSES[pose], left, extra)
    M["Sweep"] = M["Forearm"]
    m = hr.mirrored(mesh) if left and not watch else mesh
    P, N = hr.skin(m, M)
    return P, N, m["T"]


def material(name, metallic, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes
    b = n["Principled BSDF"]
    c = n.new("ShaderNodeVertexColor")
    c.layer_name = "C"
    if name == "soft":                                                  # the knit of client/Jewelry: ribs in u, white where u is near 0
        im = bpy.data.images.new("knit", 256, 1)
        im.pixels.foreach_set(np.repeat([[1. if x < 8 or x % 6 < 3 else .87] for x in range(256)], 4, 1).astype(np.float32).ravel())
        t, mix = n.new("ShaderNodeTexImage"), n.new("ShaderNodeMix")
        t.image, mix.data_type, mix.blend_type = im, "RGBA", "MULTIPLY"
        mix.inputs[0].default_value = 1
        m.node_tree.links.new(c.outputs[0], mix.inputs[6])
        m.node_tree.links.new(t.outputs[0], mix.inputs[7])
        c = mix
    m.node_tree.links.new(c.outputs[2] if name == "soft" else c.outputs[0], b.inputs["Base Color"])
    b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = metallic, rough
    return m


def show(P, N, T, C, tags, mats, UV=None):
    me = bpy.data.meshes.new("m")
    # Roblox (x, y up, z back) -> Blender (x, -z, y)
    me.from_pydata(P[:, [0, 2, 1]] * [1, -1, 1], [], T.tolist())
    a = me.color_attributes.new("C", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.c_[np.where(C <= .04045, C / 12.92, ((C + .055) / 1.055) ** 2.4), np.ones(len(C))].astype(np.float32).ravel())
    if UV is not None:
        me.uv_layers.new(name="UV").data.foreach_set("uv", UV[T.ravel()].astype(np.float32).ravel())
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", tags[T[:, 0]].astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    me.normals_split_custom_set_from_vertices((N[:, [0, 2, 1]] * [1, -1, 1]).tolist())
    ob = bpy.data.objects.new("m", me)
    bpy.context.collection.objects.link(ob)
    return ob


def studio():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "BLENDER_EEVEE_NEXT"
    s.eevee.taa_render_samples = 32
    s.view_settings.view_transform = "Standard"
    s.render.resolution_x = s.render.resolution_y = CELL
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.80, .78, .76, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .62
    s.world = w
    for d, e in (((-.4, -.3, 1), 1.5), ((.8, .5, .5), .4)):
        l = bpy.data.lights.new("l", "SUN")
        l.energy, l.angle = e, .3
        o = bpy.data.objects.new("l", l)
        o.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler()
        bpy.context.collection.objects.link(o)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    bpy.context.collection.objects.link(cam)
    s.camera = cam
    return cam, [material("metal", .25, .33), material("soft", 0, .42)], [material("glove", 0, .75)] * 2


def shoot(cam, at, frm, size, path=os.path.join(OUT, "_cell.png")):
    b = lambda v: Vector((v[0], -v[2], v[1]))
    d = b(frm).normalized()
    cam.data.lens, cam.data.clip_start = 85, .01
    cam.location = b(at) + d * size * 85 / 36 * 1.05
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    s = bpy.context.scene
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(path)
    px = np.empty(CELL * CELL * 4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    return px.reshape(CELL, CELL, 4)


def save(rows, name):
    a = np.concatenate([np.concatenate(r, 1) for r in rows[::-1]], 0)
    im = bpy.data.images.new(name, a.shape[1], a.shape[0])
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.filepath_raw, im.file_format = os.path.join(OUT, name + ".jpg"), "JPEG"
    im.save()
    print("SHOT", im.filepath_raw)


def on_hand(item, mesh, pose, left, mats, flesh, extra=None):
    out = [show(*posed(mesh, pose, left, item["kind"] == "watch", extra), mesh["C"], mesh["tag"], mats, mesh["UV"])]
    P, N, T = posed(GLOVE, pose, left, False, extra)
    wrist = "wrist" in item["occupies"]
    out.append(show(P, N, T[GLOVE["tag"][T[:, 0]] == 0] if wrist else T, GLOVE["C"], GLOVE["tag"], flesh))
    return out


def middle(P):
    return (P.min(0) + P.max(0)) / 2


def sheets(want):
    cam, mats, flesh = studio()
    todo = [(i, it) for i, it in enumerate(ITEMS) if not want or it["id"] in want or str(i + 1) in want]
    for page in range(0, len(todo), 5):
        rows = []
        for i, it in todo[page:page + 5]:
            mesh = piece(it)
            P, N, T = posed(mesh, "rest_open", False, it["kind"] == "watch")
            seen = np.unique(T)
            c, size = middle(P[seen]), np.ptp(P[seen], 0).max() * 1.12
            if it["mount"] in ("bridge", "mitt"):
                size *= 1.05
            alone = show(P, N, T, mesh["C"], mesh["tag"], mats, mesh["UV"])
            row = [shoot(cam, c, (-.45, .75, -.75) if it["mount"] == "digit" else (-.35, .8, .62), size), shoot(cam, c, (.0, 1, .12), size)]
            bpy.data.objects.remove(alone)
            worn = on_hand(it, mesh, "rest_open", False, mats, flesh)
            row += [shoot(cam, c, (-.2, .78, .62), size * (1.25 if it["mount"] == "digit" else 1.)), shoot(cam, (0, 0, -.42), (0, .78, .62), 1.5)]
            for o in worn:
                bpy.data.objects.remove(o)
            rows.append(row)
        save(rows, "sheet_%02d" % (todo[page][0] + 1) if not want else "look_%02d" % (todo[page][0] + 1))


def poses(name, left):
    cam, mats, flesh = studio()
    it = next(i for i in ITEMS if i["id"] == name)
    mesh, cells = piece(it), []
    for pose in POSES:
        worn = on_hand(it, mesh, pose, left, mats, flesh)
        cells.append(shoot(cam, (0, -.05, -.3), (0, .78, .62), 1.5))
        for o in worn:
            bpy.data.objects.remove(o)
    cells += [np.zeros_like(cells[0])] * (-len(cells) % 6)
    save([cells[k:k + 6] for k in range(0, len(cells), 6)], "poses_%s%s" % (name, "_left" if left else ""))


def lathe(rings, at=(0, 0, 0)):
    """A {Z, radius} profile round the wrist, as client/Jewelry's hem and Hands.linkMesh are made."""
    a = np.arange(24) / 24 * 2 * np.pi
    P = np.array([[r * np.cos(t), r * np.sin(t), z] for z, r in rings for t in a]) + at
    N = np.array([[np.cos(t), np.sin(t), 0] for _ in rings for t in a])
    T = [(k * 24 + i, k * 24 + (i + 1) % 24, k * 24 + 24 + i) for k in range(len(rings) - 1) for i in range(24)]
    T += [(k * 24 + 24 + i, k * 24 + (i + 1) % 24, k * 24 + 24 + (i + 1) % 24) for k in range(len(rings) - 1) for i in range(24)]
    return P, N, np.array(T)


def worn():
    hem = [tuple(map(float, m)) for m in re.findall(r"{ ([\d.]+), ([\d.]+) }", re.search(r"local HEM = {(.*)}", open(os.path.join(hr.SRC, "client", "Jewelry.luau"), encoding="utf-8").read())[1])]
    barrel = [(.41 + x * .546, r * .36) for x, r in ((-.5, .36), (-.44, .44), (-.25, .485), (0, .5), (.25, .485), (.44, .44), (.5, .36))]
    cam, mats, flesh = studio()
    cells = []
    for skin, pose, right, left in (
            ("C99779", "rest_open", ["watch_meridian", "ring_salon_suite"], ["bracelet_harbour_link", "ring_amour"]),
            ("59372F", "massage_flat", ["bracelet_reed", "ring_iron_choir"], ["watch_rue_claire", "ring_vesper"]),
            ("FFE7DA", "pinch", ["handchain_pearl_veil"], ["bracelet_vault", "ring_blue_hour"]),
            ("9A7BFF", "hover", ["watch_nocturne", "ring_court_band"], [])):
        made = []
        for is_left, ids in ((False, right), (True, left)):
            side = np.array([-.75 if is_left else .75, 0, 0])
            for it in ITEMS:
                if it["id"] in ids:
                    m = piece(it)
                    P, N, T = posed(m, pose, is_left, it["kind"] == "watch")
                    made.append(show(P + side, N, T, m["C"], m["tag"], mats, m["UV"]))
            P, N, T = posed(GLOVE, pose, is_left)
            bare = skin != "9A7BFF" or any(it["id"] in ids and "wrist" in it["occupies"] for it in ITEMS)
            C = np.where(GLOVE["tag"][:, None] == 0, [int(skin[i:i + 2], 16) / 255 for i in (0, 2, 4)], GLOVE["C"])
            made.append(show(P + side, N, T[GLOVE["tag"][T[:, 0]] == 0] if bare else T, C, GLOVE["tag"], flesh))
            for rings, off in ((barrel, .02), (hem, 0)) if bare else ((barrel, .02),):
                P, N, T = lathe(rings, side + [0, off, 0])
                made.append(show(P, N, T, np.tile(np.array([38, 132, 170]) / 255, (len(P), 1)), np.zeros(len(P), int), flesh))
        cells.append(shoot(cam, (0, 0, -.25), (0, .8, .6), 2.7))
        cells.append(shoot(cam, (.75, .05, .02), (.3, .8, .75), .95))
        for o in made:
            bpy.data.objects.remove(o)
    save([cells[k:k + 4] for k in (0, 4)], "worn")


def clip():
    """How far what stands outside the glove at rest sinks into it in a pose. Only the glove around the piece counts: a ring may press on the palm."""
    worst = []
    for it in ITEMS:
        mesh = piece(it)
        gt = GLOVE["T"][GLOVE["tag"][GLOVE["T"][:, 0]] == 0]
        used = np.unique(mesh["T"])

        def depth(P, G, T):
            tree = BVHTree.FromPolygons([Vector(p) for p in G], [tuple(int(x) for x in t) for t in T])
            return np.array([(Vector(p) - at).dot(n) for p in P for at, n, _, _ in [tree.find_nearest(Vector(p))]])
        near = BVHTree.FromPolygons([Vector(p) for p in mesh["P"]], [tuple(int(x) for x in t) for t in mesh["T"]])
        gt = np.array([t for t in gt if near.find_nearest(Vector(GLOVE["P"][t].mean(0)))[3] < .09])
        rest = depth(mesh["P"][used], GLOVE["P"], gt)
        out = used[rest > .003]
        for left in (False, True):
            for pose in POSES:
                P, _, _ = posed(mesh, pose, left)
                G, _, T = posed(dict(GLOVE, T=gt), pose, left)
                d = np.maximum(depth(P[out], G, T), depth(P[out], G, posed(GLOVE, pose, left)[2]))      # the cut edge of the part around it is no wall
                worst.append((float(d.min()), int((d < -.002).sum()), len(out), it["id"], pose, "left" if left else "right"))
        mine = min(w for w in worst if w[3] == it["id"])
        print("CLIP %-26s deepest %.4f studs, %3d of %4d points under the glove (%s, %s)" % (it["id"], *mine[:3], *mine[4:]), flush=True)
    print("CLIP worst %.4f studs: %s" % (min(worst)[0], min(worst)[3:]))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["sheets"]
    os.makedirs(OUT, exist_ok=True)
    if args[0] == "sheets":
        sheets(args[1:])
    elif args[0] == "poses":
        poses(args[1], "left" in args)
    elif args[0] == "worn":
        worn()
    elif args[0] == "clip":
        clip()
    if os.path.exists(os.path.join(OUT, "_cell.png")):
        os.remove(os.path.join(OUT, "_cell.png"))
