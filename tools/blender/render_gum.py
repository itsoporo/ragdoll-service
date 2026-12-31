"""The exported gum (src/shared/meshes/GumWad, GumStrand) on heads the game's own Luau builds, from the camera a player starts with.

    python tools/blender/render_gum.py [sheet ...]        sheets: styles pull size (default: all)

Writes design/art/surprises/gum/02_gum_in_hair.png, 03_gum_pull.png, 04_gum_true_size.png. Needs what render_faces.py needs.
No hand is drawn. The bald patch is a cut to length 0 on the cells under the gum, as DESIGN.md asks.
"""
import base64, glob, math, os, re, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import gum, render_faces as rf

OUT = os.path.join(rf.ROOT, "design", "art", "surprises", "gum")
TMP = os.path.join(rf.GEN, "gum")
SPOTS = dict(right=(.36, .86, -.36), left=(-.36, .86, -.36))    # head normals; DESIGN.md, Where it sits
PATCH = .34
BROWN, DARK, BLOND, PALE, RED, GREY = (90, 55, 30), (35, 25, 20), (200, 150, 70), (240, 220, 150), (180, 60, 30), (150, 150, 155)


def who(name, style="classic", hair=BROWN, **k):
    w = dict(name=name, style=style, cut="", upTo=-99, glow=False, held=False, tier="high", hair=hair, spot="right", yaw=0, drag=0, feet=0, pale=0, patch=False, squash=1, gone=False)
    return dict(w, **k)


STYLES = [who("classic", "classic"), who("long", "long", RED), who("curly", "curly", DARK), who("spiky", "spiky", BLOND), who("mullet", "mullet", PALE), who("bowl", "bowl", GREY),
          who("on the red glow", "classic", cut="trim", glow=True), who("glow, red hair", "long", RED, cut="trim", glow=True), who("cut short under it", "classic", cut="trim", upTo=99),
          who("left, low quality", "quiff", BLOND, spot="left", tier="low"), who("left", "rattail", BROWN, spot="left"), who("rattail, dark skin", "rattail", DARK)]
PULL = [who("stuck"), who("grabbed: swells", squash=.86), who("0.75 studs, three feet", drag=.75, feet=3), who("1.4 studs, two feet", drag=1.4, feet=2), who("2.1 studs, one foot", drag=2.1, feet=1),
        who("too fast: taut", drag=1.8, feet=3, pale=1), who("snapped: lands flat", squash=1.6), who("snipped: bald patch", patch=True, gone=True), who("bald patch after the trim", patch=True, gone=True, cut="trim", upTo=99)]
SHEETS = dict(styles=(STYLES, 4, "02_gum_in_hair.png"), pull=(PULL, 3, "03_gum_pull.png"), size=([PULL[0], PULL[3], PULL[7]], 3, "04_gum_true_size.png"))


def mesh_of(name):
    s = open(os.path.join(rf.ROOT, "src", "shared", "meshes", name + ".luau")).read()
    n, t = map(int, re.search(r"n = (\d+), t = (\d+)", s).groups())
    lo, hi = (np.array([float(v) for v in g.split(",")]) for g in re.search(r"lo = \{(.*?)\}, hi = \{(.*?)\}", s).groups())
    b = base64.b64decode("".join(re.findall(r'"([A-Za-z0-9+/=]{200,})"', s)))
    P = np.frombuffer(b, "<u2", 3 * n).reshape(-1, 3) / 65535 * (hi - lo) + lo
    x, y = (np.frombuffer(b, np.uint8, 2 * n, 6 * n).reshape(-1, 2) / 255 * 2 - 1).T
    z = 1 - abs(x) - abs(y)
    x, y = np.where(z < 0, (1 - abs(y)) * np.where(x >= 0, 1, -1), x), np.where(z < 0, (1 - abs(x)) * np.where(y >= 0, 1, -1), y)
    N = np.stack([x, y, z], 1)
    pal = np.array([gum.mk.hex_rgb(h) for h in re.search(r"colors = \{(.*?)\}", s).group(1).replace('"', "").split(", ")]) / 255
    tags = np.array(re.findall(r'"(\w+)"', re.search(r"tags = \{(.*?)\}", s).group(1)))
    return P, N / np.linalg.norm(N, axis=1, keepdims=True), pal[np.frombuffer(b, np.uint8, n, 12 * n)], np.frombuffer(b, "<u2", 3 * t, 22 * n).reshape(-1, 3).astype(int), tags[np.frombuffer(b, np.uint8, n, 13 * n)]


def frame(y, toward):
    y = y / np.linalg.norm(y)
    z = np.asarray(toward, float) - y * (y @ np.asarray(toward, float))
    z /= np.linalg.norm(z)
    return np.stack([np.cross(y, z), y, z], 1)


def pieces(w, at, normal):
    """[(P, N, C, T)] of the gum in head space: the law the game is to follow."""
    P, N, C, T, tag = mesh_of("GumWad")
    C = np.where((tag == "hair")[:, None], np.array(w["hair"]) / 255, C)
    A, k = frame(normal, (0, .86, .5)), w["squash"]
    size = np.array([math.sqrt(k), 1 / k, math.sqrt(k)])
    if not w["drag"]:
        return [((P * size) @ A.T + at, (N / size) @ A.T, C, T)]
    way = np.array([.90, .30, -.55]) / np.linalg.norm([.90, .30, -.55])
    core, B = at + normal * .06 + way * w["drag"], frame(way, (0, .86, .5))
    out = [(P @ B.T + core, N @ B.T, C, T)]
    P, N, C, T, _ = mesh_of("GumStrand")
    tint = (np.array(gum.mk.hex_rgb(gum.LOOK["gum"])) * (1 - w["pale"]) + np.array(gum.mk.hex_rgb(gum.LOOK["taut"])) * w["pale"]) / 255
    for i in range(3 - w["feet"], 3):
        a, b = at + A @ (np.array(gum.FEET[i]) * gum.SIZE - [0, .03, 0]), core + B @ (np.array(gum.FEET[i]) * gum.SIZE * [.62, 1, .62] + [0, .03, 0])
        n = np.linalg.norm(b - a)
        wide = max(.09, .15 * math.sqrt(.25 / max(n, .25))) * (1 - .2 * w["pale"])
        S, s = frame(b - a, (0, .5, .86)), np.array([wide, n, wide])
        out.append(((P * s) @ S.T + a, (N / s) @ S.T, C * tint, T))
    return out


def render(path, out, sheet, W, H, fov):    # inside Blender
    import bpy
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    people = SHEETS[sheet][0]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    world = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
    nums = lambda line, w, t=float: np.array(line.split(), t).reshape(-1, w)

    def material(image=None, rough=.6):
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = rough
        tex = nt.nodes.new("ShaderNodeTexImage" if image else "ShaderNodeVertexColor")
        if image:
            tex.image = image
        else:
            tex.layer_name = "Col"
        nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
        return m

    def mesh(P, N, T, mat, C=None):
        a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
        T = T.copy()
        away = (np.cross(b - a, c - a) * N[T].sum(1)).sum(1) < 0
        T[away] = T[away][:, ::-1]
        me = bpy.data.meshes.new("m")
        me.from_pydata((P @ world.T).tolist(), [], T.tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        me.materials.append(mat)
        if C is not None:
            me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[C ** 2.2, np.ones(len(C))].ravel().astype(np.float32))
        ob = bpy.data.objects.new("m", me)
        sc.collection.objects.link(ob)
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        me.normals_split_custom_set_from_vertices((N @ world.T).tolist())
        return me, ob

    for loc, energy, angle in (((-3, -5, 6), 2.4, .3), ((5, -6, 1), .7, .8)):
        d = bpy.data.lights.new("l", "SUN")
        d.energy, d.angle = energy, angle
        ob = bpy.data.objects.new("l", d)
        ob.rotation_euler = Vector(loc).to_track_quat("Z", "Y").to_euler()
        sc.collection.objects.link(ob)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.6, .78, .85, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = .7
    cam = bpy.data.cameras.new("c")
    cam.sensor_fit, cam.angle = "VERTICAL", math.radians(fov)
    eye = bpy.data.objects.new("c", cam)
    eye.location = (0, -5.613, 5.051)                       # Shared.Orbit, as in render_faces --seen
    look = (0, 4.7, -1.85) if sheet == "size" else (0, 4.7, -1.2) if sheet == "styles" else (-.75, 4.7, -1.05)
    eye.rotation_euler = Vector(look).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(eye)
    sc.camera = eye
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising = "CYCLES", 24, True
    sc.view_settings.view_transform = "Standard"

    lines, n = iter(open(path).read().split("\n")), 0
    for line in lines:
        if not line.startswith("head"):
            continue
        w = people[n]
        P, N, UV, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 2), nums(next(lines), 3, int)
        px = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3)[::-1] / 255.0
        img = bpy.data.images.new("skin", 512, 512)
        img.pixels.foreach_set(np.concatenate([px, np.ones((512, 512, 1))], 2).astype(np.float32).ravel())
        me, ob = mesh(P, N, T, material(img))
        uv = np.array([UV[v.vertex_index] for v in me.loops]) * [1, -1] + [0, 1]
        me.uv_layers.new().data.foreach_set("uv", uv.ravel())
        made, solid = [ob], [(P, T)]
        for line in lines:
            if line != "part":
                break
            Q, M, C, F = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)
            made.append(mesh(Q, M, F, material(), C)[1])
            solid.append((Q, F))
        # the top of the hair along the head's normal at the spot; a small ring of rays, so one gap between locks does not matter
        d = np.array(SPOTS[w["spot"]]) / np.linalg.norm(SPOTS[w["spot"]])
        S = frame(d, (0, .86, .5))
        trees = [BVHTree.FromPolygons(q.tolist(), f.tolist()) for q, f in solid]
        hits = []
        for x, z in ((0, 0), (.16, .08), (-.16, -.08), (-.05, .18), (.08, -.17)):
            o = np.array([0, 2.95, 0]) + d * 3 + S @ np.array([x, 0, z]) * gum.SIZE
            r = [t.ray_cast(Vector(o), Vector(-d)) for t in trees]
            hits.append(min(h[3] for h in r if h[0] is not None))
        depth = min(hits)                                   # the highest lock: between spikes it would be lost
        at = np.array([0, 2.95, 0]) + d * (3 - depth - .03)
        if not w["gone"]:
            for q in pieces(w, at, d):
                made.append(mesh(q[0], q[1], q[3], material(rough=.38), q[2])[1])
        for o in made:
            o.rotation_euler = (0, 0, math.radians(w["yaw"]))
        sc.render.filepath = "%s_%02d.png" % (out, n)
        bpy.ops.render.render(write_still=True)
        for o in made:
            bpy.data.objects.remove(o)
        n += 1


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(TMP, exist_ok=True)
    read = lambda *p: open(os.path.join(rf.ROOT, *p), encoding="utf-8").read()
    script = read("tools", "blender", "hair_dump.luau")
    # cells under the gum: cut to the skin (patch)
    spot = "\tlocal under = {}\n\tfor i, v in state.scalp do\n\t\tunder[i] = (head.positions[v] - V3.new(%g, %g, %g)).Magnitude < %g\n\t\tif who.patch and under[i] then state.hair[i] = 0 end\n\tend\n"
    hook = "\tif who.bald then\n"
    assert script.count(hook) == 1, "hair_dump.luau changed"
    top = np.array(SPOTS["right"]) / np.linalg.norm(SPOTS["right"])
    c = HEAD_AT(top)
    script = script.replace(hook, spot % (*c, PATCH) + hook)
    rounds = "\nlocal ROUND = {%s}\n" % ", ".join("%s = %s" % m for m in re.findall(r"(\w+) = \{ maxSteps.*?roundHead = (\w+)", read("src", "client", "Quality.luau")))
    exe = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))[-1]
    font = lambda s: ImageFont.truetype("arialbd.ttf", s)
    for sheet in [a for a in sys.argv[1:] if a in SHEETS] or SHEETS:
        people, cols, name = SHEETS[sheet]
        W, H, fov = (1280, 720, 70) if sheet == "size" else (620, 560, 33) if sheet == "styles" else (760, 520, 38)
        path = rf.dump([], script="\nPEOPLE = " + rf.lua(people) + rounds + script, name="gum_" + sheet)
        out = os.path.join(TMP, sheet)
        r = subprocess.run([exe, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", path, out, sheet, str(W), str(H), str(fov)],
                           capture_output=True, text=True)
        if r.returncode:
            raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
        shots = [Image.open("%s_%02d.png" % (out, i)).convert("RGB") for i in range(len(people))]
        if sheet == "size":                                 # the whole screen of a laptop, then what a phone shows, pixel for point
            im = Image.new("RGB", (1280 * 2 + 30, 720 + 420 + 90), "#FFF8EA")
            d = ImageDraw.Draw(im)
            for i in (0, 1):
                im.paste(shots[i], (i * 1310, 40))
                d.text((i * 1310 + 8, 8), "1280 x 720 laptop, true size, no HUD: " + people[i]["name"], font=font(22), fill="#2A2140")
            for i, s in enumerate(shots):
                im.paste(s.resize((693, 390), Image.LANCZOS), (i * 720, 810))
                d.text((i * 720 + 8, 778), "phone, 390 points high: " + people[i]["name"], font=font(22), fill="#2A2140")
        else:
            im = Image.new("RGB", (cols * W, -(-len(people) // cols) * H))
            d = ImageDraw.Draw(im)
            for i, s in enumerate(shots):
                im.paste(s, (i % cols * W, i // cols * H))
                d.text((i % cols * W + 12, i // cols * H + 10), people[i]["name"], font=font(26), fill="white", stroke_width=3, stroke_fill="#2a2140")
        im.save(os.path.join(OUT, name))
        print("wrote", name, im.size)


def HEAD_AT(d):
    """The scalp point whose normal is nearest to d, on the base head (the game picks the cell the same way)."""
    s = "".join(open(os.path.join(rf.ROOT, "src", "shared", "meshes", f + ".luau")).read() for f in ("HeadData", "HeadData_2"))
    n = int(re.search(r"n = (\d+), t", s).group(1))
    lo, hi = (np.array([float(v) for v in g.split(",")]) for g in re.search(r"lo = \{(.*?)\}, hi = \{(.*?)\}", s).groups())
    b = base64.b64decode("".join(re.findall(r'"([A-Za-z0-9+/=]{400,})"', s)))
    P = np.frombuffer(b, "<u2", 3 * n).reshape(-1, 3) / 65535 * (hi - lo) + lo
    x, y = (np.frombuffer(b, np.uint8, 2 * n, 6 * n).reshape(-1, 2) / 255 * 2 - 1).T
    z = 1 - abs(x) - abs(y)
    x, y = np.where(z < 0, (1 - abs(y)) * np.where(x >= 0, 1, -1), x), np.where(z < 0, (1 - abs(x)) * np.where(y >= 0, 1, -1), y)
    N = np.stack([x, y, z], 1)
    tags = re.findall(r'"(\w+)"', re.search(r"tags = \{(.*?)\}", s).group(1))
    scalp = np.frombuffer(b, np.uint8, n, 13 * n) == tags.index("scalp")
    return P[scalp][np.argmax((N / np.linalg.norm(N, axis=1, keepdims=True))[scalp] @ d)]


if __name__ == "__main__":
    if "--" in sys.argv:
        a = sys.argv[sys.argv.index("--") + 1:]
        render(a[0], a[1], a[2], int(a[3]), int(a[4]), float(a[5]))
    else:
        main()
