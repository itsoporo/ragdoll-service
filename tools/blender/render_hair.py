"""Hair, tutorial glow, head and neck from the four chair views, drawn from what the game's own Luau builds.

    python tools/blender/render_hair.py [sheet ...] [--out folder] [--size px]     sheets: tutorial head tiers styles cuts (default: all)

Writes design/png/18_hair_<sheet>.jpg and prints the triangle counts. Needs what render_faces.py needs. The camera is the
stylist's (Config.EYE), the glow is drawn at the brightest moment of its pulse.
"""
import os, re, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_faces as rf

VIEWS = (("front", 0), ("left", 90), ("back", 180), ("right", 270))
BROWN = (90, 55, 30)


def one(name, yaws=VIEWS, **k):
    return dict(dict(name=name, style="", cut="", upTo=-99, glow=False, held=False, tier="high"), **k), yaws


BACK = VIEWS[2:3]
SHEETS = {   # columns, [(what the dump builds, views)]
    "tutorial": (4, [one("untouched"), one("untouched, clippers in hand", glow=True), one("half clipped", glow=True, upTo=0.55),
                     one("a few cells missed at the nape", glow=True, upTo=99, keep=True), one("done", glow=True, upTo=99),
                     one("head held at the side", glow=True, held=True)]),
    "head": (4, [one("low, no hair", tier="low", bald=True), one("high, no hair", bald=True)]),
    "tiers": (4, [one(t + ", " + w, tier=t, **k) for t in ("low", "mid", "high") for w, k in (("untouched", {}), ("half clipped", dict(glow=True, upTo=0.55)))]),
    "styles": (6, [one(s, (VIEWS[0], VIEWS[1], VIEWS[2]), style=s, hair=h) for s, h in zip(
        ("classic", "long", "curly", "spiky", "horseshoe", "mullet", "rattail", "quiff", "bowl"),
        (BROWN, (180, 60, 30), (35, 25, 20), (200, 150, 70), (150, 150, 155), (120, 70, 40), BROWN, (240, 220, 150), (60, 35, 25)))]),
    "cuts": (6, [one(c, (VIEWS[0], VIEWS[1], VIEWS[2]), cut=c, upTo=99, style="classic") for c in
                 ("buzz", "lowfade", "highfade", "taper", "mohawk", "burstfade", "curtains")]),
}


def render(path, out, size, specs):    # inside Blender
    import bpy
    import numpy as np
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    world = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)   # Roblox (x, y, z) -> Blender (-x, z, y)
    nums = lambda line, w, t=float: np.array(line.split(), t).reshape(-1, w)

    def material(name, image=None, glow=False):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = 0.55
        tex = nt.nodes.new("ShaderNodeTexImage" if image else "ShaderNodeVertexColor")
        if image:
            tex.image = image
        else:
            tex.layer_name = "Col"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if glow:    # Neon: unlit, see-through
            em, clear, mix = (nt.nodes.new("ShaderNode" + n) for n in ("Emission", "BsdfTransparent", "MixShader"))
            mul = nt.nodes.new("ShaderNodeMixRGB")
            mul.blend_type, mul.inputs[0].default_value = "MULTIPLY", 1
            mul.inputs[2].default_value = (*(np.array(glow[:3]) ** 2.2), 1)
            nt.links.new(tex.outputs["Color"], mul.inputs[1])
            nt.links.new(mul.outputs[0], em.inputs[0])
            mix.inputs[0].default_value = glow[3]
            nt.links.new(clear.outputs[0], mix.inputs[1])
            nt.links.new(em.outputs[0], mix.inputs[2])
            nt.links.new(mix.outputs[0], nt.nodes["Material Output"].inputs[0])
        return m

    def mesh(P, N, T, mat):
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        away = (np.cross(b - a, c - a) * N[T].sum(1)).sum(1) < 0
        T[away] = T[away][:, ::-1]
        me = bpy.data.meshes.new("m")
        me.from_pydata((P @ world.T).tolist(), [], T.tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        me.materials.append(mat)
        ob = bpy.data.objects.new("m", me)
        sc.collection.objects.link(ob)
        me.normals_split_custom_set_from_vertices((N @ world.T).tolist())
        return me, ob

    for loc, energy, angle in (((-3, -5, 6), 2.4, 0.3), ((5, -6, 1), 0.7, 0.8)):
        d = bpy.data.lights.new("l", "SUN")
        d.energy, d.angle = energy, angle
        ob = bpy.data.objects.new("l", d)
        ob.rotation_euler = Vector(loc).to_track_quat("Z", "Y").to_euler()
        sc.collection.objects.link(ob)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.78, 0.85, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    cam = bpy.data.cameras.new("c")
    cam.angle = np.radians(50)
    eye = bpy.data.objects.new("c", cam)
    eye.location = (0, -4.6, 4.6)
    eye.rotation_euler = (Vector((0, -4.6, 4.6)) - Vector((0, 0, 2.75))).to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(eye)
    sc.camera = eye
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"

    lines, n = iter(open(path).read().split("\n")), 0
    neon = eval(next(lines))
    for line in lines:
        if not line.startswith("head"):
            continue
        P, N, UV, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 2), nums(next(lines), 3, int)
        rgb = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255.0
        img = bpy.data.images.new("skin", 512, 512)
        img.pixels.foreach_set(np.concatenate([rgb, np.ones((512, 512, 1))], 2).astype(np.float32).ravel())
        me, ob = mesh(P, N, T, material("skin", img))
        made = [ob]
        me.uv_layers.new().data.foreach_set("uv", (UV[T.ravel()] * [1, -1] + [0, 1]).ravel())
        for line in lines:
            if line not in ("part", "glow"):
                break
            P, N, C, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
            me, ob = mesh(P, N, T, material("flat", glow=line == "glow" and neon))
            made.append(ob)
            me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set(
                "color", np.concatenate([C ** 2.2, np.ones((len(C), 1))], 1).ravel().astype(np.float32))
        for yaw in specs[n]:
            for ob in made:
                ob.rotation_euler = (0, 0, np.radians(yaw))
            sc.render.filepath = "%s_%02d_%03d.png" % (out, n, yaw)
            bpy.ops.render.render(write_still=True)
        for ob in made:
            bpy.data.objects.remove(ob)
        n += 1


def main():
    import glob
    from PIL import Image, ImageDraw, ImageFont
    args = sys.argv[1:]
    opt = lambda k, d: args[args.index(k) + 1] if k in args else d
    folder, size = os.path.abspath(opt("--out", os.path.join(rf.ROOT, "design", "png"))), int(opt("--size", "420"))
    os.makedirs(folder, exist_ok=True)
    read = lambda *p: open(os.path.join(rf.ROOT, *p), encoding="utf-8").read()
    script = "local ROUND = {%s}\n" % ", ".join("%s = %s" % m for m in re.findall(r"(\w+) = \{ maxSteps.*?roundHead = (\w+)", read("src", "client", "Quality.luau")))
    script += read("tools", "blender", "faces_dump.luau").split("local NOSES")[0] + read("tools", "blender", "hair_dump.luau")
    lit = re.search(r"GLOW_LIT = .*?Color3\.fromRGB\((\d+), (\d+), (\d+)\)$", read("src", "client", "Hair.luau"), re.M)
    clear = re.search(r"glow\.part\.Transparency = ([\d.]+) - ([\d.]+) \* beat", read("src", "client", "Hair.luau"))
    neon = [int(x) / 255 for x in lit.groups()] + [1 - float(clear[1]) + float(clear[2])]
    exe = opt("--blender", sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))[-1])
    font = ImageFont.truetype("arialbd.ttf", max(13, size // 24))
    for sheet in [a for a in args if a in SHEETS] or SHEETS:
        cols, shots = SHEETS[sheet]
        path = rf.dump([w for w, _ in shots], script)
        text = open(path).read()
        print(sheet)
        for l in text.split("\n"):
            if l.startswith("head"):
                print("  %-30s head %5s, hair %5s triangles in %3s strands, %s cells missed by the clippers" % tuple(l.split("\t")[1:]))
        open(path, "w").write(repr(neon) + "\n" + text)
        tmp = os.path.join(rf.GEN, "hair_" + sheet)
        for f in glob.glob(tmp + "_*.png"):
            os.remove(f)
        r = subprocess.run([exe, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", path, tmp, str(size),
                            repr([[y for _, y in v] for _, v in shots])], capture_output=True, text=True)
        if r.returncode:
            raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
        cells = [(i, w["name"] + ", " + v, y) for i, (w, views) in enumerate(shots) for v, y in views]
        im = Image.new("RGB", (cols * size, -(-len(cells) // cols) * size))
        d = ImageDraw.Draw(im)
        for k, (i, cap, y) in enumerate(cells):
            at = (k % cols * size, k // cols * size)
            im.paste(Image.open("%s_%02d_%03d.png" % (tmp, i, y)).convert("RGB"), at)
            d.text((at[0] + 8, at[1] + 6), cap, font=font, fill="white", stroke_width=2, stroke_fill="#2a2140")
        to = os.path.join(folder, "18_hair_%s.jpg" % sheet)
        im.save(to, quality=88)
        print("wrote", to)


if __name__ == "__main__":
    if "--" in sys.argv:
        a = sys.argv[sys.argv.index("--") + 1:]
        render(a[0], a[1], int(a[2]), eval(a[3]))
    else:
        main()
