"""Contact sheet of customer faces, drawn from what the game's own Luau builds (morphs, 512x512 skin, hair, extras).

    python tools/blender/render_faces.py [--bald | --pose | --noses | --plugs | --seen] [--out design/png/12_faces.png] [--blender path/to/blender.exe]

Needs tools/analysis/bin/luau.exe (check.ps1 downloads it) and Blender 4+. The faces are the ones these names and colours get
in the game; hairstyle, beard and glasses come from Shared.Looks through a stand-in for Roblox's Random, so those differ.
--bald: everyone in one skin tone, no hair or extras: only the shapes and marks tell them apart. --pose: the same with eyes shut and mouth wide open.
--seen: every haircut uncut, a row each, from the camera a player starts with, as design/png/38_brows.jpg: no fringe over the brows.
--noses: one head with each nose of Faces.NOSES, front and side, as design/png/14_noses.png. --plugs: the same with the golden nose plugs in, from a little below.
"""
import glob, os, re, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GEN = os.path.join(ROOT, "tools", "analysis", ".gen")
SKIN = [(255, 220, 185), (120, 80, 50), (240, 195, 150), (210, 160, 115), (85, 55, 35), (250, 228, 212), (170, 115, 75), (232, 178, 138),
        (66, 42, 28), (224, 170, 150), (198, 134, 88)]
HAIR = [(35, 25, 20), (90, 55, 30), (200, 150, 70), (240, 220, 150), (180, 60, 30), (35, 25, 20)]
GREY = (150, 150, 155)
EYES = [(70, 45, 25), (60, 120, 200), (60, 150, 80), (40, 40, 40)]
SHIRT = [(255, 90, 90), (90, 200, 255), (255, 210, 60), (150, 110, 255), (90, 220, 140), (255, 150, 60)]
NAMES = ["Priya Wafflecone", "Boris Pinecone", "Mabel Crumpet", "Lorenzo Quibble", "Esperanza Gumdrop", "Clyde Spatula", "Yuki Doodlebug",
         "Percival Fernsby", "Wanda Kerfuffle", "Kwame Sprocket", "Ingrid Jellybean", "Rufus Butterbean", "Agnes Featherstone",
         "Hector Muffintop", "Lulu Puddlefoot", "Mortimer Snoozington", "Marisol Tumbleweed", "Desmond McFluff", "Penelope Bobbleton",
         "Ignatius Fizzlewick"]


def noses():
    text = open(os.path.join(ROOT, "src", "shared", "Faces.luau"), encoding="utf-8").read()
    names = re.findall(r'\{ name = "([^"]+)", m =', text)
    one = dict(name="Hank", seed=101, skin=SKIN[2], hair=HAIR[1], eyes=EYES[0], shirt=SHIRT[0], scale=(1, 1, 1), bald=True, pose=False)
    row = 7
    return [dict(one, nose=n, yaw=yaw) for i in range(0, len(names), row) for yaw in (0, 90) for n in names[i:i + row]]


def people(bald, pose):
    out = []
    for i, name in enumerate(NAMES):
        hair = GREY if name.split()[0] in ("Agnes", "Mortimer", "Mabel", "Percival") else HAIR[i % len(HAIR)]
        out.append(dict(name=name, seed=101 + 37 * i, skin=SKIN[2] if bald or pose else SKIN[i % len(SKIN)], hair=hair, eyes=EYES[i % 4],
                        shirt=SHIRT[i % 6], scale=(0.94 + 0.03 * (i * 7 % 6), 0.95 + 0.02 * (i * 5 % 6), 1.0), bald=bald or pose, pose=pose))
    return out


def seen():
    styles = ["classic", "long", "curly", "spiky", "horseshoe", "crown", "mullet", "rattail", "quiff", "bowl"]
    return [dict(w, seed=w["seed"] + 1000 * j, style=s) for j, s in enumerate(styles) for w in (people(False, False) * 2)[7 * j % 20:][:7]]


def lua(v):
    if isinstance(v, dict):
        return "{" + ", ".join("%s = %s" % (k, lua(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua(x) for x in v) + "}"
    return '"%s"' % v if isinstance(v, str) else str(v).lower()


def dump(who, more=(), script="", name="faces"):    # more = other client modules, script = Luau to run after faces_dump.luau
    read = lambda p: open(p, encoding="utf-8").read()
    src = ["local SOURCES = {"]
    paths = glob.glob(os.path.join(ROOT, "src", "shared", "**", "*.luau"), recursive=True)
    paths += [os.path.join(ROOT, "src", "client", n + ".luau") for n in
              ("Variety", "Skin", "Hair", "Accessories", "VipWear", "MeshBuilder", "Quality", "Sfx", "NosePlugs", "PlugsWear", *more)]
    for p in paths:
        rel = os.path.relpath(p, os.path.join(ROOT, "src")).replace("\\", "/")[:-5]
        src.append('["%s"] = [====[%s]====],' % (rel, read(p)))
    shims = read(os.path.join(ROOT, "tools", "analysis", "selftest.luau")).split("-- Run ---")[0]
    os.makedirs(GEN, exist_ok=True)
    runner = os.path.join(GEN, name + ".gen.luau")
    with open(runner, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(src) + "\n}\n" + shims + "\nlocal PEOPLE = " + lua(who) + "\nlocal GRIDS = {" + ", ".join(
                    "%s = %s" % g for g in re.findall(r"(\w+) = \{ maxSteps.*?hairGrid = (\{.*?\})", read(os.path.join(ROOT, "src", "client", "Quality.luau")))) + "}\n" +
                read(os.path.join(ROOT, "tools", "blender", "faces_dump.luau")) + script)
    out = os.path.join(GEN, name + ".txt")
    with open(out, "w") as f:
        subprocess.run([os.path.join(ROOT, "tools", "analysis", "bin", "luau.exe"), "-O2", "--codegen", runner], stdout=f, check=True)
    return out


def render(path, out, close=""):    # inside Blender; close = heads only, no necks (--noses); "seen" = the player's camera (--seen)
    import bpy
    import numpy as np
    from mathutils import Euler, Matrix
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    world = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)   # Roblox (x, y, z) -> Blender (-x, z, y)
    nums = lambda line, w, t=float: np.array(line.split(), t).reshape(-1, w)

    def material(name, image=None):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = 0.6
        if image:
            tex = m.node_tree.nodes.new("ShaderNodeTexImage")
            tex.image = image
        else:
            tex = m.node_tree.nodes.new("ShaderNodeVertexColor")
            tex.layer_name = "Col"
        m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        return m
    flat = material("flat")

    def mesh(P, N, T, parent, mat):
        # the game draws both sides of hats and hair; here every triangle must face its normals
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        away = (np.cross(b - a, c - a) * N[T].sum(1)).sum(1) < 0
        T[away] = T[away][:, ::-1]
        me = bpy.data.meshes.new("m")
        me.from_pydata((P @ world.T).tolist(), [], T.tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        me.materials.append(mat)
        ob = bpy.data.objects.new("m", me)
        ob.parent = parent
        sc.collection.objects.link(ob)
        me.normals_split_custom_set_from_vertices((N @ world.T).tolist())
        return me

    def label(text, x, z, size):
        cu = bpy.data.curves.new("t", "FONT")
        cu.body, cu.size, cu.align_x = text, size, "CENTER"
        ob = bpy.data.objects.new("t", cu)
        ob.location, ob.rotation_euler = (x, -2.5, z), Euler((np.pi / 2, 0, 0))
        m = bpy.data.materials.new("ink")
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.02, 0.015, 0.05, 1)
        cu.materials.append(m)
        sc.collection.objects.link(ob)

    lines = iter(open(path).read().split("\n"))
    seen, tip = close == "seen", 0.3 if close == "plugs" else 0    # tip = the head leans back: the nostrils show
    close = close and not seen
    n, W, H, COLS = (0, 40, 40, 7) if seen else (0, 2.5, 2.6, 7) if close else (0, 3.2, 4.15, 5)
    for line in lines:
        if not line.startswith("head"):
            continue
        _, name, woman, age, nose, yaw = line.split("\t")
        P, N, UV, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 2), nums(next(lines), 3, int)
        tags = np.array(next(lines).split())
        rgb = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255.0
        img = bpy.data.images.new(name, 512, 512)
        img.pixels.foreach_set(np.concatenate([rgb, np.ones((512, 512, 1))], 2).astype(np.float32).ravel())
        col, row = n % COLS, n // COLS
        holder = bpy.data.objects.new(name, None)
        x, z = (col - (COLS - 1) / 2) * W, -row * H
        holder.location, holder.rotation_euler = (x - 0.25 * (yaw == "90"), 0, z), Euler((-tip, 0, np.radians(float(yaw) if close else 0 if seen else 14 if col % 2 else -14)))
        sc.collection.objects.link(holder)
        T = T[~(tags[T] == "torso").any(1)]
        if close:
            T = T[(P[T][:, :, 1] > 1.95).all(1)]
        me = mesh(P, N, T, holder, material(name, img))
        layer = me.uv_layers.new()
        layer.data.foreach_set("uv", (UV[T.ravel()] * [1, -1] + [0, 1]).ravel())
        for line in lines:
            if line != "part":
                break
            P, N, C, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
            me = mesh(P, N, T, holder, flat)
            ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            ca.data.foreach_set("color", np.concatenate([C ** 2.2, np.ones((len(C), 1))], 1).ravel().astype(np.float32))
        if not seen:
            label(nose if close else "%s, %s" % (name.split()[0], "woman" if woman == "true" else "man"), x, z + (1.78 if close else 0.9), 0.17 if close else 0.2)
        n += 1
    rows = -(-n // COLS)
    print("faces", n)

    def light(loc, energy, size):
        d = bpy.data.lights.new("l", "SUN")
        d.energy, d.angle = energy, size
        ob = bpy.data.objects.new("l", d)
        ob.rotation_euler = (Matrix.Identity(3) @ __import__("mathutils").Vector(loc)).to_track_quat("Z", "Y").to_euler()
        sc.collection.objects.link(ob)
    light((-3, -5, 6), 2.6, 0.3)
    light((5, -6, 1), 0.7, 0.8)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.8, 0.95, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    cam = bpy.data.cameras.new("c")
    ob = bpy.data.objects.new("c", cam)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 32
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    if seen:
        sc.collection.objects.link(ob)
        sc.camera, cam.angle = ob, np.radians(27)
        sc.render.resolution_x = sc.render.resolution_y = 280
        for i in range(n):
            at = np.array([(i % COLS - (COLS - 1) / 2) * W, 0, -(i // COLS) * H])
            ob.location = at + [0, -5.613, 5.051]    # Shared.Orbit: Orbit.eye, pulled back by Orbit.back(Orbit.START)
            ob.rotation_euler = __import__("mathutils").Vector((0, 4.7, -1.85)).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = "%s_%02d.png" % (out, i)
            bpy.ops.render.render(write_still=True)
        return
    cam.type = "ORTHO"
    ob.location = (0, -30, (3.0 if close else 2.83) - (rows - 1) * H / 2)
    ob.rotation_euler = (np.pi / 2, 0, 0)
    sc.collection.objects.link(ob)
    sc.camera = ob
    wide = 2800 if close else 2000
    sc.render.resolution_x, sc.render.resolution_y = wide, int(wide * rows * H / (COLS * W))
    cam.ortho_scale = max(COLS * W, rows * H)
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if "--" in sys.argv:
        render(*sys.argv[sys.argv.index("--") + 1:])
    else:
        opt = lambda k, d: sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d
        plugs, looks = "--plugs" in sys.argv, "--seen" in sys.argv
        close = plugs or "--noses" in sys.argv
        out = os.path.abspath(opt("--out", os.path.join(ROOT, "design", "png", "44_nose_plugs.png" if plugs else "14_noses.png" if close else "38_brows.jpg" if looks else "12_faces.png")))
        exes = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))
        path = dump([dict(w, plugs=True) for w in noses()] if plugs else noses() if close else seen() if looks else people("--bald" in sys.argv, "--pose" in sys.argv))
        subprocess.run([opt("--blender", exes[-1] if exes else "blender"), "--background", "--factory-startup", "--python", __file__,
                        "--", path, path if looks else out, *["plugs" if plugs else "close"] * close, *["seen"] * looks], check=True)
        if looks:    # one picture each, put together: a row for a haircut
            from PIL import Image
            shots = sorted(glob.glob(path + "_*.png"))
            sheet = Image.new("RGB", (7 * 280, -(-len(shots) // 7) * 280))
            for i, p in enumerate(shots):
                sheet.paste(Image.open(p).convert("RGB"), (i % 7 * 280, i // 7 * 280))
                os.remove(p)
            sheet.save(out, quality=88)
