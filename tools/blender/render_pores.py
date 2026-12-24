"""Key frames of the pore vacuum, played by the game's own code (Pores, PoreStream, Skin, CameraRig) on a real head: design/png/31_pore_pop.jpg.

    python tools/blender/render_pores.py [--fast] [--blender path/to/blender.exe]

Needs what render_faces.py needs. The counter over the pictures is drawn here, after HudPores.luau; the glove (see-through in the
game while it works) is left out. --fast = small and grainy.
"""
import glob, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_faces as rf

ROOT, OUT = rf.ROOT, os.path.join(rf.GEN, "pores")
SHEET = os.path.join(ROOT, "design", "png", "31_pore_pop.jpg")
WHO = dict(name="Hank", seed=101, skin=rf.SKIN[2], hair=rf.HAIR[1])
# (name, caption, when) in the order they happen; p = pores, view, st = state, all = plugs at the start
flying = lambda lo, hi, n: "local k = 0 for _, q in p.stream.plugs do local a = view.t - q.t0 if a > %g and a < %g then k += 1 end end return k >= %d" % (lo, hi, n)
layer = lambda n, left: "p.top == %d and p.rest < %g * #st.pores" % (5 - n, left)
SHOTS = [
    ("arrive", "1  Close-up: 256 pores, 4 plugs deep", "return view.t > 0.98"),
    ("stretch", "2  Stretch: noodles strain up the bell", flying(.17, .23, 5)),
    ("snap", "3  Snap: fat beans, clean pores behind", flying(.245, .31, 5)),
    ("fly", "4  Up the clear throat, into the chamber", flying(.36, .5, 6)),
    ("path", "5  Swept path: clean skin, strata", "return " + layer(1, .35)),
    ("rise", "6  Layer clear: the next one comes up in a ring", "if p.top ~= 3 then return false end local k = 0 for _, r in p.rise do if r < 1 then k += 1 end end return k > 60 and next(p.rise) ~= nil"),
    ("deep", "7  Layer 2: candy colours", "if not (" + layer(2, .5) + ") then return false end " + flying(.16, .32, 9)),
    ("jumbo", "8  Layer 3: jumbos, bigger bursts", "if not (" + layer(3, .6) + ") then return false end " + flying(.18, .34, 11)),
    ("gold", "9  Layer 4: the gold rush", "if not (" + layer(4, .35) + ") then return false end " + flying(.18, .34, 11)),
    ("finale", "10  Finale: the last 30 come from everywhere", "return p.top == 0 and view.t - p.doneAt > .19"),
    ("clean", "11  Squeaky clean: pores close, chamber full", "return p.top == 0 and view.t - p.doneAt > 1.55"),
]


def render(path, out, fast):                                                  # inside Blender
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    nums = lambda line, w, t=float: np.array(line.split(), t).reshape(-1, w)
    flip = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)                # as render_faces
    lines = iter(open(path).read().split("\n"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    def material(color, alpha=1, glow=0, image=None):
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.6 if image else 0.25
        b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in color], 1)
        if alpha < 1:                                                         # Roblox draws front faces only
            back, k = m.node_tree.nodes.new("ShaderNodeNewGeometry"), m.node_tree.nodes.new("ShaderNodeMapRange")
            k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = alpha, 0
            m.node_tree.links.new(back.outputs["Backfacing"], k.inputs["Value"])
            m.node_tree.links.new(k.outputs["Result"], b.inputs["Alpha"])
        if glow:
            b.inputs["Emission Color"].default_value = (*[c ** 2.2 for c in color], 1)
            b.inputs["Emission Strength"].default_value = 1
        if image:
            tex = m.node_tree.nodes.new("ShaderNodeTexImage")
            tex.image, tex.interpolation = image, "Linear"
            m.node_tree.links.new(tex.outputs["Color"], b.inputs["Base Color"])
        return m

    def mesh(P, N, T, mat, uv=None, smooth=True):
        T = T.copy()
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        away = (np.cross(b - a, c - a) * N[T].sum(1)).sum(1) < 0
        T[away] = T[away][:, ::-1]
        me = bpy.data.meshes.new("m")
        me.from_pydata((P @ flip.T).tolist(), [], T.tolist())
        me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), smooth))
        if mat:
            me.materials.append(mat)
        if uv is not None:
            me.uv_layers.new().data.foreach_set("uv", (uv[T.ravel()] * [1, -1] + [0, 1]).ravel())
        if smooth:
            me.normals_split_custom_set_from_vertices((N @ flip.T).tolist())
        return me

    def add(me, matrix=None):
        ob = bpy.data.objects.new("o", me)
        if matrix is not None:
            ob.matrix_world = matrix
        sc.collection.objects.link(ob)
        return ob
    F = Matrix([[*r, 0] for r in flip.tolist()] + [[0, 0, 0, 1]])

    def frame(v):                                                             # position, right, up -> Blender matrix
        p, r, u = Vector(v[:3]), Vector(v[3:6]), Vector(v[6:9])
        k = r.cross(u)
        return Matrix([[r[i], u[i], k[i], p[i]] for i in range(3)] + [[0, 0, 0, 1]])

    next(lines)
    P, N, UV, T, PT = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 2), nums(next(lines), 3, int), nums(next(lines), 3, int)
    skin = bpy.data.images.new("skin", 512, 512)
    look = material((1, 1, 1), image=skin)
    add(mesh(P, N, T, look, UV))
    add(mesh(P, N, PT, look, UV)).visible_shadow = False                      # 0.006 studs up: no shadow map in the game sees that
    assert next(lines) == "sausage"
    sp, sn, st = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
    span = sp.max(0) - sp.min(0)
    plug = mesh((sp - (sp.max(0) + sp.min(0)) / 2) / span, sn, st, None)
    ang = np.linspace(0, 2 * np.pi, 33)[:-1]                                  # tubes without lids: the lids are drawn see-through in the game too
    cp = np.array([[x, np.cos(a) / 2, np.sin(a) / 2] for x in (-.5, .5) for a in ang])
    ct = np.array([t for i in range(32) for t in ((i, (i + 1) % 32, 32 + i), ((i + 1) % 32, 32 + (i + 1) % 32, 32 + i))] +
                  [(e, e + i, e + i + 1) for e in (0, 32) for i in range(1, 31)])
    tube = mesh(cp, np.concatenate([cp[:, :1] * 0, cp[:, 1:]], 1) * 2 + cp * [[1e-3, 0, 0]], ct, None, None, False)
    tube.polygons.foreach_set("use_smooth", np.arange(len(ct)) < 64)
    bp = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
    box = bpy.data.meshes.new("b")
    box.from_pydata((bp @ flip.T).tolist(), [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.5)
    ball = bpy.context.object.data
    ball.polygons.foreach_set("use_smooth", np.full(len(ball.polygons), True))
    bpy.data.objects.remove(bpy.context.object)
    shapes = {"Plug": plug, "Cylinder": tube, "Block": box, "Ball": ball}
    paint = material((1, 1, 1))                                               # vertex colours
    colour = paint.node_tree.nodes.new("ShaderNodeVertexColor")
    colour.layer_name = "Col"
    paint.node_tree.links.new(colour.outputs["Color"], paint.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    paint.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.45

    def light(loc, energy, size):
        d = bpy.data.lights.new("l", "SUN")
        d.energy, d.angle = energy, size
        add(d).rotation_euler = Vector(loc).to_track_quat("Z", "Y").to_euler()
    light((-3, -5, 6), 2.4, 0.3)
    light((5, -6, 1), 0.7, 0.8)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.8, 0.95, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    cam = bpy.data.cameras.new("c")
    cam.sensor_fit, cam.clip_start = "VERTICAL", 0.01
    eye = add(cam)
    sc.camera = eye
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.transparent_max_bounces = 12 if fast else 48, True, 32
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = (640, 360) if fast else (1280, 720)
    turn = Matrix.Diagonal((1, 1, 1, 1))
    mats = {}
    for line in lines:
        w = line.split("\t")
        if w[0] != "shot":
            continue
        eye.matrix_world = F @ frame([float(x) for x in w[2].split()]) @ turn
        cam.angle = np.radians(float(w[3]))
        made = []
        for line in lines:
            q = line.split("\t")
            if q[0] == "strip":                                               # render_strip.py: a mesh with vertex colours
                sP, sN, sC, sT = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
                me = mesh(sP, sN, sT, paint)
                me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate([sC ** 2.2, np.ones((len(sC), 1))], 1).ravel())
                made.append(add(me))
                continue
            if q[0] != "part":
                break
            size, at, col = [float(x) for x in q[2].split()], [float(x) for x in q[3].split()], [float(x) for x in q[4].split()]
            ob = add(shapes[q[1]], F @ frame(at) @ Matrix.Diagonal((*size, 1)) @ F.inverted())
            key = (*col, q[5])
            mats[key] = mats.get(key) or material(col[:3], 1 - col[3], int(q[5]))
            ob.data = ob.data.copy()
            ob.data.materials.clear()
            ob.data.materials.append(mats[key])
            made.append(ob)
        rgb = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255.0
        skin.pixels.foreach_set(np.concatenate([rgb, np.ones((512, 512, 1))], 2).astype(np.float32).ravel())
        skin.update()
        sc.render.filepath = os.path.join(out, w[1] + ".png")
        bpy.ops.render.render(write_still=True)
        for ob in made:
            bpy.data.objects.remove(ob)


def sheet(path):
    from PIL import Image, ImageDraw, ImageFont
    fonts = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts")))
    font = lambda n, s: ImageFont.truetype(os.path.join(fonts[-1], n) if fonts else "arialbd.ttf", s)
    ink, paper = (42, 33, 64), (247, 244, 236)
    hud = open(os.path.join(ROOT, "src", "client", "HudPores.luau"), encoding="utf-8").read() if os.path.exists(os.path.join(ROOT, "src", "client", "HudPores.luau")) else ""
    names = re.findall(r'"([A-Z ]+)"', hud.split("NAMES =")[1].split("\n")[0]) if "NAMES =" in hud else ["ONE", "TWO", "THREE", "FOUR"]
    hue = [(255, 218, 74), (255, 92, 158), (156, 102, 255), (255, 200, 40)]
    info = [l.split("\t") for l in open(path) if l.startswith("shot\t")]
    W, H, cols, pad, cap = 960, 540, 3, 14, 46
    rows = -(-(len(info) + 1) // cols)
    big = Image.new("RGB", (cols * (W + pad) + pad, rows * (H + cap + pad) + pad + 70), paper)
    d = ImageDraw.Draw(big)
    d.text((pad + 4, 12), "PORE POP: the vacuum's key frames, played by the game's own code", ink, font("Oswald-Bold.ttf", 44))

    def words(dr, x, y, s, f, fill, o):
        dr.text((x, y), s, fill, f, anchor="mt", stroke_width=o, stroke_fill=ink)
    for i, (_, name, _, _, left, _, top, chain, burst, _, t) in enumerate(info):
        im = Image.open(os.path.join(OUT, name + ".png")).convert("RGB").resize((W, H), Image.LANCZOS)
        dr, lay = ImageDraw.Draw(im), 5 - max(int(top), 1)
        if name == "clean":
            words(dr, W // 2, 60, "SQUEAKY CLEAN!", font("PermanentMarker-Regular.ttf", 64), (120, 240, 220), 6)
        else:
            words(dr, W // 2, 14, "PORES TO GO", font("Oswald-Bold.ttf", 22), paper, 3)
            words(dr, W // 2, 44, "{:,}".format(int(left)), font("BuilderExtended-Bold.otf", 58), hue[lay - 1], 6)
            words(dr, W // 2, 104, "LAYER %d OF 4: %s" % (lay, names[lay - 1]), font("Oswald-Bold.ttf", 19), paper, 3)
            if int(burst) >= 8:
                dr.text((W // 2 + 130, 48), "+%s" % burst, paper, font("PermanentMarker-Regular.ttf", 38), stroke_width=4, stroke_fill=ink)
        x, y = pad + i % cols * (W + pad), 70 + pad + i // cols * (H + cap + pad)
        big.paste(im, (x, y))
        d.text((x + 4, y + H + 4), next(c for n, c, _ in SHOTS if n == name) + "   (%s s)" % t.strip(), ink, font("Oswald-Bold.ttf", 26))
    x, y = pad + len(info) % cols * (W + pad), 70 + pad + len(info) // cols * (H + cap + pad)     # the last tile: what one plug does, big
    for k, name in enumerate(("stretch", "snap", "fly", "jumbo")):
        im = Image.open(os.path.join(OUT, name + ".png")).convert("RGB")
        w, h = im.size
        cx, cy = zoom_at(path, name, w, h)
        r = h // 6
        box = (max(0, min(cx - r * 16 // 9, w - r * 32 // 9)), max(0, min(cy - r, h - 2 * r)))
        big.paste(im.crop((*box, box[0] + r * 32 // 9, box[1] + 2 * r)).resize((W // 2 - 3, H // 2 - 3), Image.LANCZOS), (x + k % 2 * (W // 2 + 3), y + k // 2 * (H // 2 + 3)))
    d.text((x + 4, y + H + 4), "3x: stretch, snap, fly, jumbos", ink, font("Oswald-Bold.ttf", 26))
    big.save(SHEET, quality=90)
    print(SHEET, big.size)


def zoom_at(path, name, w, h):                                                # where the nozzle is in that picture
    import math
    on, cam, pts = False, None, []
    for l in open(path):
        q = l.split("\t")
        if q[0] == "shot":
            on = q[1] == name
            if on:
                cam = [float(x) for x in q[2].split()], float(q[3])
        elif on and q[0] == "part" and q[1] == "Block":
            pts.append([float(x) for x in q[3].split()[:3]])
    p = [sum(c) / 12 for c in zip(*pts[:12])]
    e, r, u = cam[0][:3], cam[0][3:6], cam[0][6:9]
    v = [a - b for a, b in zip(p, e)]
    k = [r[1] * u[2] - r[2] * u[1], r[2] * u[0] - r[0] * u[2], r[0] * u[1] - r[1] * u[0]]
    dot = lambda a, b: sum(x * y for x, y in zip(a, b))
    f = h / 2 / math.tan(math.radians(cam[1] / 2)) / -dot(v, k)
    return int(w / 2 + dot(v, r) * f), int(h / 2 - dot(v, u) * f)


if __name__ == "__main__":
    if "--" in sys.argv:
        path, fast = sys.argv[sys.argv.index("--") + 1:]
        render(path, OUT, fast == "True")
    else:
        os.makedirs(OUT, exist_ok=True)
        rules = "".join('{ name = "%s", when = function(p, view, st, all) %s end },\n' % (n, w) for n, _, w in SHOTS)
        path = rf.dump([], ("Pores", "PoreStream", "CameraRig"), "\nlocal WHO = %s\nlocal SHOTS = {\n%s}\n" % (rf.lua(WHO), rules) +
                       open(os.path.join(HERE, "pores_dump.luau"), encoding="utf-8").read(), "pores")
        print([l.strip() for l in open(path) if l.startswith(("stats", "shot"))])
        exes = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))
        exe = sys.argv[sys.argv.index("--blender") + 1] if "--blender" in sys.argv else exes[-1] if exes else "blender"
        subprocess.run([exe, "--background", "--factory-startup", "--python", __file__, "--", path, str("--fast" in sys.argv)], check=True, stdout=subprocess.DEVNULL)
        sheet(path)
