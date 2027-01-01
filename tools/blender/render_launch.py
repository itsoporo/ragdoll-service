"""The store page pictures in design/launch: icon_512.png and three 1920x1080 thumbnails, rendered from the game's own models.

    python tools/blender/render_launch.py [scene ...] [--draft]        scenes: icon fumble before after closeup (default: all)

Faces, strand hair, bodies, capes, chairs, gloves, clippers and rooms come out of the game's Luau (launch_dump.luau) and its mesh
modules, the logo out of src/client/LogoData.luau. Poses, colours and lamps are set by hand here; nothing is painted over.
--draft: half size, few samples, into tools/blender/_out. Needs tools/analysis/bin/luau.exe (check.ps1 downloads it), Blender 5.1
(BLENDER = path to blender.exe) and the zstd command.
"""
import base64, glob, json, math, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(HERE, "_out")
LAUNCH = os.path.join(ROOT, "design", "launch")
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
RIG = json.load(open(os.path.join(ROOT, "design", "rig.json"), encoding="utf-8"))["poses"]


def face(name, **more):
    """A customer pose of design/rig.json; more = {bone: {"rot": .., "pos": ..}} laid over it."""
    p = {b: dict(v) for b, v in RIG["customer"][name]["bones"].items()}
    for b, v in more.items():
        p[b] = {**p.get(b, {}), **v}
    return p


def hand(name, **more):
    p = {b: list(v["rot"]) for b, v in RIG["hand"][name]["bones"].items() if "rot" in v}
    return {**p, **{b: list(v) for b, v in more.items()}}


def gaze(pitch, left, right=None):
    return {"EyeL": {"rot": [pitch, left, 0]}, "EyeR": {"rot": [pitch, left if right is None else right, 0]}}


HANK = dict(name="Hector Muffintop", seed=582, skin=(240, 195, 150), hair=(255, 100, 190), eyes=(60, 120, 200), shirt=(90, 200, 255), sil="classic", build="regular")
WANDA = dict(name="Wanda Kerfuffle", seed=397, skin=(150, 100, 66), hair=(90, 140, 255), eyes=(60, 150, 80), shirt=(255, 210, 60), sil="curvy", build="regular")
MARI = dict(name="Lorenzo Quibble", seed=212, skin=(255, 214, 178), hair=(110, 62, 34), eyes=(60, 150, 80), shirt=(150, 110, 255), sil="broad", build="round")

# Seat frame: seat at y = 0, floor at -2.6, the customer faces -Z. The camera looks along +Z, so +X is on the LEFT of the picture.
SCENES = {
    "icon": dict(size=(1024, 1024), room=0, eye=(1.0, 3.3, -8.4), look=(0.15, 2.95, 0), fov=29.5, backdrop=((1.0, 0.87, 0.36), (0.98, 0.62, 0.12)),
        customers=[dict(HANK, style="curly", chair="salon", cape="cotton", body="surprised", face=face("surprised", Head={"rot": [6, -6, 5]}, **gaze(-2, 24, 30)))],
        gloves=[dict(left=False, pose=hand("grip_clippers"), tool=dict(at=[1.55, 2.95, -1.9], to=[0.55, 3.35, -1.35]), shoulder=[3.4, -1.6, -2.5], elbow=[3.2, 1.0, -2.6])]),
    "fumble": dict(size=(1920, 1080), room=3, eye=(0.9, 4.0, -9.0), look=(1.35, 2.0, 0), fov=40, logo=(60, 56, 700),
        customers=[dict(WANDA, style="spiky", chair="salon", cape="striped", body="surprised", face=face("surprised", Head={"rot": [8, 6, -4]}, **gaze(2, -18, -24)))],
        gloves=[dict(left=True, pose=hand("grip_clippers"), tool=dict(at=[-1.75, 3.7, -1.3], to=[-0.8, 3.75, -0.6]), shoulder=[-4.6, 0.2, -4.6], elbow=[-4.2, 3.4, -2.6]),
                dict(left=False, pose=hand("slap_follow_through", Wrist=(40, -20, 10)), at=[2.05, 2.9, -1.6], to=[1.5, 3.7, -1.25], up=[0.7, 0.6, -0.9], shoulder=[7.5, 2.4, -2.6], elbow=[4.0, 1.5, -2.2])]),
    "before": dict(size=(960, 1080), room=1, eye=(0.6, 3.6, -9.0), look=(0, 2.25, 0), fov=37,
        customers=[dict(MARI, style="curly", chair="stool", cape="towel", body="annoyed", face=face("annoyed", MouthCornerL={"pos": [0.03, -0.17, 0]}, MouthCornerR={"pos": [-0.03, -0.17, 0]}))], gloves=[]),
    "after": dict(size=(960, 1080), room=4, eye=(-0.6, 3.6, -9.0), look=(0, 2.25, 0), fov=37,
        customers=[dict(MARI, style="curly", cut="highfade", chair="throne", cape="gold", body="happy", face=face("happy_reveal"))], gloves=[]),
    "closeup": dict(size=(1920, 1080), room=4, eye=(-1.6, 4.4, -6.4), look=(-0.35, 2.9, 0), fov=34,
        customers=[dict(HANK, style="long", hair=(200, 150, 70), cut="buzz", side=1, chair="barber", cape="silk", body="idle", face=face("neutral_idle"))],
        gloves=[dict(left=False, pose=hand("grip_clippers"), tool=dict(at=[0.95, 4.35, -1.05], to=[0.35, 4.0, -0.5]), shoulder=[4.6, 0.4, -3.4], elbow=[3.6, 2.4, -2.6])]),
}
DECOR = {}  # {tier: [Config.DECOR ids to show]}
FILES = {"icon": "icon_512.png", "fumble": "thumb1_fumble.png", "after": "thumb2_glowup.png", "closeup": "thumb3_closeup.png"}


def lua(v):
    if isinstance(v, dict):
        return "{" + ", ".join("[%s] = %s" % (json.dumps(k), lua(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua(x) for x in v) + "}"
    return json.dumps(v)


def dump(names, more=(), edit=lambda s: s, keys=("customers", "gloves")):     # more = other client modules, edit(launch_dump.luau), keys of a scene it wants: render_hands.py
    import luau_body
    read = lambda *p: open(os.path.join(ROOT, *p), encoding="utf-8").read()
    paths = glob.glob(os.path.join(ROOT, "src", "shared", "**", "*.luau"), recursive=True)
    paths += [os.path.join(ROOT, "src", "client", n + ".luau") for n in ("Variety", "Skin", "Hair", "Accessories", "VipWear", "MeshBuilder", "Quality", "Sfx", *more)]
    src = ['["%s"] = [====[%s]====],' % (os.path.relpath(p, os.path.join(ROOT, "src")).replace("\\", "/")[:-5], read(p)) for p in paths]
    tools = read("src", "client", "ToolDefs.luau")
    clip = tools[tools.index("DEFS.clippers = {"):tools.index("local towels = ")] if "DEFS.clippers = {" in tools else ""  # (they are a mesh now: client/ToolModels)
    rooms = sorted({SCENES[n]["room"] for n in names} - {0})
    scenes = [{k: SCENES[n][k] for k in keys} for n in names]
    gen = os.path.join(ROOT, "tools", "analysis", ".gen", "launch.gen.luau")
    os.makedirs(os.path.dirname(gen), exist_ok=True)
    with open(gen, "w", encoding="utf-8", newline="\n") as f:
        f.write("local SOURCES = {\n" + "\n".join(src) + "\n}\n" + read("tools", "analysis", "selftest.luau").split("-- Run ---")[0]
                + "\nlocal GRIDS = {" + ", ".join("%s = %s" % g for g in re.findall(r"(\w+) = \{ maxSteps.*?hairGrid = (\{.*?\})", read("src", "client", "Quality.luau"))) + "}\n"
                + read("tools", "blender", "faces_dump.luau").split("local function vec(list)")[0] + luau_body.LIB
                + "\nlocal ROOMS, DECOR, SCENES = %s, %s, %s\n" % (lua(rooms), lua(DECOR), lua(scenes))
                + edit(read("tools", "blender", "launch_dump.luau")).replace("--CLIPPERS--", clip))
    r = subprocess.run([os.path.join(ROOT, "tools", "analysis", "bin", "luau.exe"), "-O2", "--codegen", gen], capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        raise SystemExit(r.stdout[-800:] + r.stderr[-3000:])
    return '{"rooms": %s, "raw": [%s]}' % (json.dumps(rooms), ",".join(l[4:] for l in r.stdout.splitlines() if l.startswith("JSON")))


def logo(width):
    """The title logo, put together from the sprites the game ships."""
    import numpy as np
    from PIL import Image
    s = open(os.path.join(ROOT, "src", "client", "LogoData.luau")).read()
    raw = subprocess.run(["zstd", "-dcq"], input=base64.b64decode(re.search(r'data = "([^"]+)"', s).group(1)), capture_output=True, check=True).stdout
    im, at = Image.new("RGBA", tuple(int(re.search(r"\b%s = (\d+)" % k, s).group(1)) for k in "wh")), 0
    for row in re.findall(r"x = (\d+), y = (\d+), w = (\d+), h = (\d+)", s):
        x, y, w, h = map(int, row)
        pal = np.frombuffer(raw, np.uint8, 1024, at).reshape(256, 4)
        im.alpha_composite(Image.fromarray(pal[np.frombuffer(raw, np.uint8, w * h, at + 1024).reshape(h, w)]), (x, y))
        at += 1024 + w * h
    return im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)


# ------------------------------------------------------------------------------------------------ in Blender
def render(names, draft):
    import bmesh, bpy, numpy as np
    from mathutils import Vector
    D = json.load(open(os.path.join(OUT, "launch.json")))
    raw = iter(D["raw"])
    rooms = {t: [next(raw) for _ in range(4)] for t in D["rooms"]}
    A = lambda a: np.array(a, float)
    BL = lambda a: np.stack([-a[..., 0], a[..., 2], a[..., 1]], -1)     # Roblox (x, y, z) -> Blender (-x, z, y), a rotation
    lin = lambda c: np.where(A(c) <= .04045, A(c) / 12.92, ((A(c) + .055) / 1.055) ** 2.4)
    hexc = lambda h: A([int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    SEAT = A([0, 2.6, 0])

    def turn(yaw, pitch=0, roll=0):
        (cy, sy), (cx, sx), (cz, sz) = ((math.cos(math.radians(v)), math.sin(math.radians(v))) for v in (yaw, pitch, roll))
        return A([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ A([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ A([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])

    for name in names:
        S, scene = SCENES[name], next(raw)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        mats = {}

        def material(kind, image=None):
            key = (kind, image and image.name)
            if key in mats:
                return mats[key]
            m = mats[key] = bpy.data.materials.new(kind)
            m.use_nodes = True
            nt = m.node_tree
            b = nt.nodes["Principled BSDF"]
            col = nt.nodes.new("ShaderNodeTexImage" if image else "ShaderNodeVertexColor")
            if image:
                col.image = image
            else:
                col.layer_name = "Col"
            nt.links.new(col.outputs["Color"], b.inputs["Base Color"])
            b.inputs["Roughness"].default_value = {"metal": .3, "mirror": .06, "glass": .1, "hair": .5, "cloth": .6, "matte": .55}.get(kind, .45)
            b.inputs["Metallic"].default_value = {"metal": .6, "mirror": .8}.get(kind, 0)
            if kind == "skin":
                b.inputs["Subsurface Weight"].default_value, b.inputs["Subsurface Scale"].default_value = .12, .12
            if kind == "glow":
                nt.links.new(col.outputs["Color"], b.inputs["Emission Color"])
                b.inputs["Emission Strength"].default_value = 1.2
            if kind == "glass" or kind.startswith("ghost"):
                b.inputs["Alpha"].default_value = float(kind[5:] or .4) if kind != "glass" else .4
            return m

        def mesh(P, N, T, mat, C=None, uv=None):
            P, N, T = A(P), A(N), np.array(T, int)
            a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
            away = (np.cross(b - a, c - a) * N[T].sum(1)).sum(1) < 0    # the game draws hair and cloth from both sides
            T[away] = T[away][:, ::-1]
            me = bpy.data.meshes.new("m")
            me.from_pydata(BL(P).tolist(), [], T.tolist())
            me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
            me.materials.append(mat)
            if C is not None:
                ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
                ca.data.foreach_set("color", np.c_[lin(C), np.ones(len(P))].ravel().astype(np.float32))
            if uv is not None:
                me.uv_layers.new().data.foreach_set("uv", (A(uv)[T.ravel()] * [1, -1] + [0, 1]).ravel())
            me.normals_split_custom_set_from_vertices(BL(N).tolist())
            sc.collection.objects.link(bpy.data.objects.new("m", me))

        def picture(hexes, w, h):
            px = np.frombuffer(bytes.fromhex(hexes), np.uint8).reshape(h, w, 3)[::-1] / 255
            im = bpy.data.images.new("t%d" % len(bpy.data.images), w, h)
            im.pixels.foreach_set(np.concatenate([px, np.ones((h, w, 1))], 2).astype(np.float32).ravel())
            return im

        def part(p, along):     # along = the axis its cylinders lie on: Roblox X, Chairs.luau Y
            at, *axes = (A(v) for v in p["cf"])
            bm = bmesh.new()
            if p["shape"] == "box":
                bmesh.ops.create_cube(bm, size=1)
            elif p["shape"] == "cyl":
                bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=.5, radius2=.5, depth=1)
            else:
                bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=20, radius=.5)
            for v in bm.verts:
                q = A(v.co)
                if p["shape"] == "cyl":
                    q = q[[2, 0, 1]] if along == "x" else q[[0, 2, 1]]
                v.co = BL((q * A(p["size"])) @ np.stack(axes) + at + SEAT)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            for f in bm.faces:
                f.smooth = p["shape"] == "ball" or p["shape"] == "cyl" and len(f.verts) == 4
            me = bpy.data.meshes.new("p")
            bm.to_mesh(me)
            bm.free()
            ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            ca.data.foreach_set("color", np.tile(np.r_[lin(p["color"]), 1], len(me.vertices)).astype(np.float32))
            me.materials.append(material("ghost%.2f" % (1 - p["alpha"]) if p.get("alpha", 0) > .02 and p["alpha"] != .6 else "glass" if p.get("alpha", 0) > .1 else {"Metal": "metal", "Neon": "glow"}.get(p.get("material"), "plain")))
            ob = bpy.data.objects.new("p", me)
            if p["shape"] == "box":
                m = ob.modifiers.new("b", "BEVEL")
                m.width, m.segments = .012, 2
            sc.collection.objects.link(ob)

        if S["room"]:
            *shells, place, props = rooms[S["room"]]
            for src in shells:
                P, N, C = (A(src[k]) for k in "PNC")
                for piece, x, y, z, yaw, tint in place:
                    if piece in src["tris"]:
                        look, R = src["looks"][piece], turn(yaw)
                        used, T = np.unique(np.array(src["tris"][piece], int) - 1, return_inverse=True)
                        kind = {"Neon": "glow", "Metal": "metal"}.get(look["material"], "mirror" if look.get("reflectance", 0) > .2 else "matte")
                        mesh(P[used] @ R.T + [x, y, z], N[used] @ R.T, T.reshape(-1, 3), material(kind), C[used] * (hexc(tint or look.get("color") or "FFFFFF")))
            for p in props:
                for at in p["at"]:
                    x, y, z, *more = at
                    yaw, pitch, roll, size = more + [0, 0, 0, 1][len(more):]
                    if abs(x) < 14 and z > -5:     # the back bench stands where the camera is
                        R = turn(yaw, pitch, roll)
                        mesh(A(p["P"]) * size @ R.T + [x, y, z], A(p["N"]) @ R.T, np.array(p["T"]) - 1, material(p["kind"]), p["C"])

        S = {**S, **scene.get("cam", {})}
        for c in scene["customers"]:
            h, b, k = c["head"], c["body"], c.get("cape")
            T = np.array(h["T"]) - 1
            T = T[~np.isin(h["tags"], ["torso", "collar"])[T].any(1)]
            mesh(A(h["P"]) + SEAT, h["N"], T, material("skin", picture(h["skin"], 512, 512)), uv=h["uv"])
            for e in c["extras"]:
                mesh(A(e["P"]) + SEAT, e["N"], np.array(e["T"]) - 1, material("hair"), e["C"])
            tag = np.floor(A(b["uv"])[:, 0] * 8).astype(int)
            mesh(A(b["P"]) + SEAT, b["N"], np.array(b["T"]) - 1, material("plain"), A(b["outfit"])[tag] * A(b["shade"])[:, None])
            if k:
                mesh(A(k["P"]) + SEAT, k["N"], np.array(k["T"]) - 1, material("cloth", picture(k["cloth"], 256, 128)), uv=k["uv"])
            for p in c["chair"]:
                part(p, "y")
        for g in scene["gloves"]:
            mesh(A(g["P"]) + SEAT, g["N"], np.array(g["T"]) - 1, material("ghost%.2f" % g["see"] if g.get("see", 1) < 1 else "plain"), g["C"])
            if "arm" not in g:
                for p in g["parts"]:
                    part(p, "x")
                continue
            cu = bpy.data.curves.new("arm", "CURVE")     # Hands.luau: SLEEVE, 0.36 thick
            cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", .18, 8
            line = cu.splines.new("POLY")
            line.points.add(len(g["arm"]) - 1)
            line.points.foreach_set("co", np.c_[BL(A(g["arm"]) + SEAT), np.ones(len(g["arm"]))].ravel())
            line.use_smooth = True
            m = bpy.data.materials.new("sleeve")
            m.use_nodes = True
            m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin([1, 120 / 255, 170 / 255]), 1)
            cu.materials.append(m)
            sc.collection.objects.link(bpy.data.objects.new("arm", cu))
            for p in g["parts"]:
                part(p, "x")

        def aimed(data, at, to):
            o = bpy.data.objects.new("o", data)
            sc.collection.objects.link(o)
            e, t = (Vector(BL(A(v) + SEAT)) for v in (at, to))
            o.location, o.rotation_euler = e, (t - e).to_track_quat("-Z", "Y").to_euler()
            return o

        def lamp(kind, at, to, energy, size, color=(1, 1, 1)):
            l = bpy.data.lights.new("l", kind)
            l.energy, l.color = energy, color
            setattr(l, "size" if kind == "AREA" else "shadow_soft_size", size)
            aimed(l, at, to)

        lamp("AREA", (4.5, 7.5, -7.5), (0, 2.5, 0), 450, 3.5, (1, .95, .88))
        lamp("AREA", (-6, 3, -7), (0, 2.5, 0), 260, 5, (.8, .86, 1))
        lamp("AREA", (-3.5, 6.5, 5), (0, 2.8, 0), 240, 2.5, (1, .86, .95))
        if S["room"]:
            for x in (-9, 0, 9):
                lamp("POINT", (x, 9.5, 4), (x, 0, 4), 700, 1.2, (1, .88, .72))
                lamp("POINT", (x, 9.5, -7), (x, 0, -7), 500, 1.2, (1, .88, .72))
        w = sc.world = bpy.data.worlds.new("w")
        w.use_nodes = True
        bg = w.node_tree.nodes["Background"]
        bg.inputs[0].default_value, bg.inputs[1].default_value = (.85, .84, 1, 1), .5

        cd = bpy.data.cameras.new("c")
        cd.sensor_fit, cd.angle = "VERTICAL", math.radians(S["fov"])
        sc.camera = aimed(cd, S["eye"], S["look"])
        sc.render.engine = "CYCLES"
        sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = 24 if draft else 128, True, 5
        sc.view_settings.view_transform = "Standard"
        sc.render.resolution_x, sc.render.resolution_y = (v // (2 if draft else 1) for v in S["size"])
        sc.render.film_transparent = "backdrop" in S
        sc.render.image_settings.color_mode = "RGBA"
        sc.render.filepath = os.path.join(OUT, "launch_%s.png" % name)
        bpy.ops.render.render(write_still=True)


def finish(name, draft):
    import numpy as np
    from PIL import Image
    S = SCENES[name]
    shot = lambda n, size: Image.open(os.path.join(OUT, "launch_%s.png" % n)).convert("RGBA").resize(size, Image.LANCZOS)
    if name == "icon":
        im = shot(name, (512, 512))
        hi, lo = (np.array(c) * 255 for c in S["backdrop"])
        y, x = np.mgrid[0:512, 0:512] / 512
        t = np.clip(np.hypot(x - .5, y - .42) / .75, 0, 1)[..., None]
        back = Image.fromarray((hi * (1 - t) + lo * t).astype(np.uint8)).convert("RGBA")
        back.alpha_composite(im)
        im = back
    elif name == "after":   # beside `before`, a white line between them
        im = Image.new("RGBA", (1920, 1080), "white")
        im.paste(shot("before", (960, 1080)).crop((0, 0, 955, 1080)), (0, 0))
        im.paste(shot("after", (960, 1080)).crop((5, 0, 960, 1080)), (965, 0))
    else:
        im = shot(name, S["size"])
    if "logo" in S:
        x, y, w = S["logo"]
        im.alpha_composite(logo(w), (x, y))
    out = os.path.join(OUT if draft else LAUNCH, FILES[name])
    im.convert("RGB").save(out, optimize=True)
    print(out, im.size, os.path.getsize(out) // 1024, "KB")


def main():
    names, draft = [n for n in SCENES if n in sys.argv[1:]] or list(SCENES), "--draft" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "launch.json"), "w") as f:
        f.write(dump(names))
    r = subprocess.run([BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names, *["--draft"] * draft], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    for n in names:
        if n in FILES:
            finish(n, draft)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        args = sys.argv[sys.argv.index("--") + 1:]
        render([a for a in args if a in SCENES], "--draft" in args)
