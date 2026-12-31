"""Fringe among the customers, same size, light and camera, and a close-up: design/art/truck/12_fringe_cast.png.

    python tools/blender/render_fringe_cast.py

The customers are what the game's own code builds (render_faces.dump) on their own bodies; Fringe is shared/Fringe and FringeData, made as big as them.
"""
import json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
import luau_body
import render_faces as rf
OUT = os.path.join(HERE, "_out", "fringe_cast")
A = np.array
CAST = ("Hector Muffintop", "Kwame Sprocket", "Desmond McFluff")
CLOCKS = (2.93, 15.88)
LUA = """
local F = load("shared/Fringe")
for _, t in {%s} do
    local s = F.state(t)
    local at, long = F.pieces(s, 1, V3.new(1.9, 7.6, 16), nil, 0, 0)
    emit({at = at, long = long, handA = s.fingers, handP = F.FIST, size = F.SIZE})
end
local raw = load("shared/MeshData").decode(load("shared/meshes/BodyData"))
local d = load("shared/BodyPose").shape(raw, raw.bones, "classic", "regular")
emit({ P = d.positions, N = d.normals, T = d.tris, tags = d.tags })
""" % ", ".join(map(str, CLOCKS))


def render():
    import bpy
    from mathutils import Vector
    import render_truck_ride as ride
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    bl = lambda P: np.stack([-P[:, 0], P[:, 2], P[:, 1]], 1)
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    nums = lambda line, w, t=float: A(line.split(), t).reshape(-1, w)

    def add(P, N, T, C=None, uv=None, image=None):
        T = T.copy()
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        if N is not None:
            away = (np.cross(b - a, c - a) * N[T].sum(1)).sum(1) < 0
            T[away] = T[away][:, ::-1]
        me = bpy.data.meshes.new("m")
        me.from_pydata(bl(P).tolist(), [], T.tolist()); me.shade_smooth()
        if N is not None:
            me.normals_split_custom_set_from_vertices(bl(N).tolist())
        mat = bpy.data.materials.new("m"); mat.use_nodes = True
        nodes, bsdf = mat.node_tree.nodes, mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = .6
        if image is None:
            me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[C, np.ones(len(C))].ravel().astype(np.float32))
            tex = nodes.new("ShaderNodeVertexColor"); tex.layer_name = "Col"
        else:
            me.uv_layers.new().data.foreach_set("uv", (uv[T.ravel()] * [1, -1] + [0, 1]).ravel())
            tex = nodes.new("ShaderNodeTexImage"); tex.image = image
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        me.materials.append(mat); sc.collection.objects.link(bpy.data.objects.new("m", me))

    *frames, body = json.load(open(os.path.join(OUT, "cast.json")))
    turn = A([-1, 1, -1])                                    # customers face -Z, the camera is at +Z
    bp, bn, bt, tags = A(body["P"]), A(body["N"]), A(body["T"]) - 1, A(body["tags"])
    bt = bt[np.isin(tags[bt[:, 0]], ["skin", "shirt", "trim"]) & (bp[bt][:, :, 1] > -.95).all(1)]
    spots = [-4.6, 0, 4.6]
    lines, k = iter(open(os.path.join(rf.GEN, "fringe_cast.txt")).read().split("\n")), 0
    for line in lines:
        if not line.startswith("head"):
            continue
        at = A([spots[k], 0, 0])
        P, N, UV, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 2), nums(next(lines), 3, int)
        tag = A(next(lines).split())
        rgb = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255
        img = bpy.data.images.new("skin", 512, 512); img.pixels.foreach_set(np.concatenate([rgb, np.ones((512, 512, 1))], 2).astype(np.float32).ravel())
        add(P * turn + at, N * turn, T[~np.isin(tag[T], ["torso", "collar"]).any(1)], uv=UV, image=img)
        who = [w for w in rf.people(False, False) if w["name"] == CAST[k]][0]
        for line in lines:
            if line != "part":
                break
            P, N, C, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
            add(P * turn + at, N * turn, T, lin(C))
        col = dict(skin=A(who["skin"]) / 255, shirt=A(who["shirt"]) / 255, trim=A([.98, .96, .93]))
        add(bp * turn + at, bn * turn, bt, lin(A([col.get(t, col["trim"]) for t in tags])))
        k += 1
    big = 1 / .75
    for i, (x, f) in enumerate(zip((-2.3, 2.3), frames)):    # the head at the height of theirs
        for P, T, C, *N in ride.fringe(f, (0, 0, 0)):
            add((P - [1.9, 7.4, 4.75]) * big + [x, 2.95, 0], N[0] if N else None, A(T), A(C)[:, :3])
    for loc, energy, size in (((-3, 5, 6), 2.6, .3), ((5, 6, 1), .7, .8)):
        d = bpy.data.lights.new("l", "SUN"); d.energy, d.angle = energy, size
        o = bpy.data.objects.new("l", d); o.rotation_euler = Vector(loc).to_track_quat("Z", "Y").to_euler(); sc.collection.objects.link(o)
    sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.75, .8, .95, 1); sc.world.node_tree.nodes["Background"].inputs[1].default_value = .6
    sc.render.engine = "CYCLES"; sc.cycles.samples = 32; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
    cam = bpy.data.cameras.new("c"); ob = bpy.data.objects.new("c", cam); sc.collection.objects.link(ob); sc.camera = ob
    for name, eye, look, fov, size in (("row", (0, 3.0, 26), (0, 1.75, 0), 32, (2000, 740)), ("close", (-2.9, 3.4, 7), (-2.3, 2.75, 0), 34, (990, 800)), ("side", (-9.0, 3.6, 5.5), (-2.3, 2.75, 0), 30, (990, 800))):
        e, l = Vector(bl(A([eye], float))[0]), Vector(bl(A([look], float))[0])
        ob.location, ob.rotation_euler = e, (l - e).to_track_quat("-Z", "Y").to_euler()
        cam.angle = np.radians(fov); sc.render.resolution_x, sc.render.resolution_y = size
        sc.render.filepath = os.path.join(OUT, name + ".png"); bpy.ops.render.render(write_still=True)


def main():
    from PIL import Image, ImageDraw, ImageFont
    import render_truck_board as tb
    os.makedirs(OUT, exist_ok=True)
    everyone = rf.people(False, False)
    rf.dump([[w for w in everyone if w["name"] == n][0] for n in CAST], name="fringe_cast")
    json.dump(luau_body.dump(LUA, ["FringeData", "BodyData"]), open(os.path.join(OUT, "cast.json"), "w"))
    r = subprocess.run([tb.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__)], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    page = Image.new("RGB", (2020, 1620), "#FAF8F4"); d = ImageDraw.Draw(page); font = ImageFont.truetype("segoeuib.ttf", 24)
    for name, at in (("row", (10, 10)), ("close", (10, 800)), ("side", (1020, 800))):
        page.paste(Image.open(os.path.join(OUT, name + ".png")).convert("RGB"), at)
    d.text((16, 756), "Fringe scratches his chin and drums his fingers between customers", "#2A2140", font)
    path = os.path.join(tb.ROOT, "design", "art", "truck", "12_fringe_cast.png"); page.save(path, optimize=True); print(path)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        render()
