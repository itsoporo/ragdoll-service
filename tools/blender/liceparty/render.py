"""Pictures of the shipped src/shared/meshes/Lice.luau (decoded from the Luau), and on heads the game's own code builds.

    python tools/blender/liceparty/render.py        -> design/art/surprises/liceparty/02_mesh.png, 03_on_heads.png, 04_after_the_smack.png

The camera on the heads is the stylist's (Config.EYE, 70 degrees); the lice sit where DESIGN.md says (TABLES to LIFT)."""
import glob
import math
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent), str(HERE.parents[2] / "design/art")]
import form as F  # noqa: E402

ART = HERE.parents[2] / "design/art/surprises/liceparty"
TMP = HERE.parent / "_out/liceparty"
BANDS = ("coral", "gold", "pink")
SHOWN, APART = 6, 0.27  # lice out at once, and studs between two of them
TABLES = [(0, 0.80), (0, 0.92), (0.2, 0.80), (-0.2, 0.80), (0, 0.68), (0.3, 0.92), (-0.3, 0.92)]  # where the table may stand: studs right and up of the head's middle, on the screen's plane
LEAN = 0.62  # sine of the angle the player looks down on the table top
FLIGHT = (0.03, 0.10, 0.20, 0.32)  # seconds after the smack that are drawn
SPOTS = [(-0.05, 0.70), (0.52, 0.66), (-0.62, 0.66), (0.28, 0.98), (-0.36, 0.98), (0.88, 0.62), (-0.95, 0.70), (0.22, 0.52), (-0.32, 0.50), (0.66, 0.92), (-0.74, 0.94), (0, 1.16), (0.55, 0.45), (-0.62, 0.42), (0.25, 0.75), (-0.33, 0.75), (1.05, 0.4), (-1.1, 0.4)]  # the same for a louse on the run
TURN = [-18, 30, -40, 12, 48, -28]  # degrees off straight up the screen
OUTWARD = 0.6  # their back looks this much out of the head, the rest toward the player
LIFT = (0.03, 0.07, 0.11)  # studs over the strand that was hit: the lowest that nothing covers
VIEWS = [("top", 180, 89), ("player", 200, 55), ("three", 215, 35), ("side", 90, 4), ("front", 20, 25), ("under", 180, -70)]
HOP = [("one", 1, 1, 0, 0), ("two", 1, 1, 0, 0), ("one", 1.15, .6, 0, 0), ("two", .9, 1.3, .035, 0), ("two", 1, 1, .1, .03), ("one", 1.2, .6, 0, 0), ("one", .97, 1.08, 0, 0)]
PEOPLE = [("classic", (90, 55, 30)), ("curly", (35, 25, 20)), ("long", (180, 60, 30)), ("quiff", (240, 220, 150)), ("horseshoe", (150, 150, 155)), ("spiky", (200, 150, 70))]


def inside(path):
    import bpy
    import numpy as np
    from mathutils import Matrix, Vector
    from mathutils.bvhtree import BVHTree
    from decor_more import render as kit
    sc, cam = kit.scene()
    bl = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)
    p, n, c, tag, t, _ = kit.decode("../Lice")
    seat = np.array(F.SEAT) * F.LENGTH
    mat = kit.material("coat")
    lin = lambda rgb: np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)

    def mesh(P, N, C, T, m):
        me = bpy.data.meshes.new("m")
        me.from_pydata(bl(P).tolist(), [], np.asarray(T).tolist())
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(bl(N).tolist())
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[lin(C), np.ones(len(C))].astype("f").ravel())
        me.materials.append(m)
        me["tris"] = len(T)
        return me

    made = {}
    for i, key in enumerate(("one", "two", *BANDS, *F.PIECES)):
        use = tag == i
        mine = (use.cumsum() - 1)[t[use[t[:, 0]]]]
        made[key, None] = mesh(p[use], n[use], c[use], mine, mat)
        for color in {f[3] for f in F.SERVED if f[0] == key and f[3]}:  # as part.Color tints it
            made[key, color] = mesh(p[use], n[use], c[use] * [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)], mine, mat)

    def put(me, m):
        ob = bpy.data.objects.new("o", me)
        ob.matrix_world = m
        sc.collection.objects.link(ob)
        return ob

    def guest(frame, body="one", hat="coral", wide=1, high=1, up=0, lift=0):
        size = Matrix.Diagonal((wide, wide, high, 1))
        at = frame @ Matrix.Translation((0, 0, up))
        return [put(made[body, None], at @ size), put(made[hat, None], at @ Matrix.Translation(Vector(bl((seat * [wide, high, wide])[None])[0]) + Vector((0, 0, lift))))]

    def table(frame, t=0, right=None):
        """The set, or t seconds after the smack: thrown to `right`, tumbling round the line to the player."""
        obs = []
        for (name, x, z, tint), (vx, vy, vz, spin) in zip([("table", 0, 0, None), *F.SERVED], F.SMACKED):
            at = frame @ Matrix.Translation(bl(np.array([[x, F.TOP if name != "table" else 0, z]]))[0].tolist())
            if t:
                toward = right.cross(Vector((0, 0, 1)))
                move = right * vx * t + Vector((0, 0, vy * t - F.GRAVITY * t * t / 2)) + toward * vz * t
                at = Matrix.Translation(at.translation + move) @ Matrix.Rotation(-spin * t, 4, toward) @ at.to_3x3().to_4x4()
            obs.append(put(made[name, tint], at))
        return obs

    def clean(obs):
        for ob in obs:
            bpy.data.objects.remove(ob)

    def shoot(name, w, h):
        sc.render.resolution_x, sc.render.resolution_y = w, h
        sc.render.filepath = str(TMP / (name + ".png"))
        bpy.ops.render.render(write_still=True)

    def look(eye, target):
        cam.location = eye
        cam.rotation_euler = (Vector(eye) - Vector(target)).to_track_quat("Z", "Y").to_euler()

    sc.render.film_transparent = True
    cam.data.type, cam.data.ortho_scale = "ORTHO", 0.30
    for body in ("one", "two"):
        obs = guest(Matrix(), body)
        for name, yaw, el in VIEWS:
            y, e = math.radians(yaw), math.radians(el)
            look((3 * math.sin(y) * math.cos(e), -3 * math.cos(y) * math.cos(e), 0.02 + 3 * math.sin(e)), (0, -0.01, 0.02))
            shoot(f"{body}_{name}", 340, 340)
        for ob in obs:
            bpy.data.objects.remove(ob)
    look((-2.6, 1.4, 0.9), (0, -0.01, 0.07))
    cam.data.ortho_scale = 0.34
    for i, (body, wide, high, up, lift) in enumerate(HOP):
        obs = guest(Matrix(), body, "coral", wide, high, up, lift)
        shoot(f"hop_{i}", 300, 300)
        for ob in obs:
            bpy.data.objects.remove(ob)

    cam.data.ortho_scale = 0.80
    obs = table(Matrix())
    for name, yaw, el in (("top", 180, 89), ("player", 180, 40), ("three", 215, 25), ("side", 90, 4), ("under", 180, -40)):
        y, e = math.radians(yaw), math.radians(el)
        look((3 * math.sin(y) * math.cos(e), -3 * math.cos(y) * math.cos(e), 0.14 + 3 * math.sin(e)), (0, 0, 0.14))
        shoot(f"table_{name}", 340, 340)
    clean(obs)
    cam.data.ortho_scale = 0.30
    look((0, 3 * math.cos(math.radians(40)), 0.08 + 3 * math.sin(math.radians(40))), (0, 0, 0.08))
    for name, tint in {f[0]: f[3] for f in F.SERVED}.items():
        obs = [put(made[name, tint], Matrix())]
        shoot(f"piece_{name}", 300, 300)
        clean(obs)

    # on heads
    sc.render.film_transparent = False
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.45, .62, .66, 1)
    cam.data.type, cam.data.sensor_fit, cam.data.angle = "PERSP", "VERTICAL", math.radians(70)
    eye = Vector((0, -3.2, 4.3))
    look(eye, (0, 0, 2.6))
    bpy.context.view_layer.update()
    nums = lambda line, w, kind=float: np.array(line.split(), kind).reshape(-1, w)
    lines, k = iter(open(path).read().split("\n")), 0
    for line in lines:
        if not line.startswith("head"):
            continue
        P, N, UV, T = nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 2), nums(next(lines), 3, int)
        rgb = np.frombuffer(bytes.fromhex(next(lines)), np.uint8).reshape(512, 512, 3) / 255
        px = np.clip((UV * 511).round().astype(int), 0, 511)
        parts = [(P, N, rgb[px[:, 1], px[:, 0]], T)]  # the skin's paint, sampled at the vertices: enough behind the hair
        for line in lines:
            if line != "part":
                break
            parts.append((nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3), nums(next(lines), 3, int)))
        obs, trees = [], []
        for P, N, C, T in parts:
            a, b, d = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
            away = (np.cross(b - a, d - a) * N[T].sum(1)).sum(1) < 0
            T[away] = T[away][:, ::-1]
            obs.append(put(mesh(P, N, C, T, mat), Matrix()))
            trees.append(BVHTree.FromPolygons(bl(P).tolist(), T.tolist()))
        head = parts[0][0]
        top = head[head[:, 1] > head[:, 1].max() - 1.9]
        mid = Vector(bl(((top.min(0) + top.max(0)) / 2)[None])[0])
        right, above = (cam.matrix_world.to_3x3() @ Vector(v) for v in ((1, 0, 0), (0, 1, 0)))
        clear = lambda q: not any(tr.ray_cast(q, (eye - q).normalized())[0] for tr in trees)

        def hair(x, y):
            """The first thing the player sees there, if it is hair."""
            way = (mid + right * x + above * y - eye).normalized()
            hits = [(h[3], j, h[0]) for j, h in enumerate(tr.ray_cast(eye, way) for tr in trees) if h[0]]
            hit = min(hits, key=lambda h: h[0]) if hits else (0, 0, None)
            return hit[2] if hit[1] else None

        def back_of(at):
            return ((at - mid).normalized() * OUTWARD + (eye - at).normalized() * (1 - OUTWARD)).normalized()

        def sit(at, stand, nose, i):
            for lift in LIFT:
                q = at + stand * lift
                if all(clear(q + stand * 0.03 + nose * d) for d in (0.07, 0, -0.07)):
                    frame = Matrix(((-nose).cross(stand), -nose, stand)).transposed()
                    return guest(Matrix.Translation(q) @ frame.to_4x4(), ("one", "two")[i % 2], BANDS[i % 3])
            return []

        def shots(name):
            shoot(f"{name}_{k}_desk", 1920, 1080)
            shoot(f"{name}_{k}_phone", 844, 390)
            shoot(f"{name}_{k}_sharp", 2532, 1170)

        # the table: the place and height where the most of it shows, the first and lowest of equals
        best = (-1,)
        for x, y in TABLES:
            at = hair(x, y)
            if not at:
                continue
            to = (eye - at).normalized()
            up = (to * LEAN + (above - to * above.dot(to)).normalized() * math.sqrt(1 - LEAN ** 2)).normalized()
            front = (to - up * to.dot(up)).normalized()
            frame = Matrix((front.cross(up), front, up)).transposed()
            for lift in (0, 0.05, 0.10, 0.15, 0.20):
                m = Matrix.Translation(at + up * lift) @ frame.to_4x4()
                rim = [m @ Vector((0.29 * math.sin(a), 0.29 * math.cos(a), F.TOP - (0.07 if math.cos(a) > 0.3 else 0))) for a in (i * math.pi / 4 for i in range(8))]
                rim += [m @ Vector((-x2, z2, F.TOP + 0.05)) + to * 0.1 for _, x2, z2, _ in F.SERVED]
                tip = cam.matrix_world.inverted() @ (m @ Vector((0, F.SERVED[0][2], F.TOP + 0.25)))
                seen = sum(map(clear, rim)) - (6 if tip.y / -tip.z > math.tan(math.radians(35)) else 0)  # the candle is on the screen
                if seen > best[0]:
                    best = (seen, m, (x, y), lift)
        seen, m, where, lift = best
        print("table on", k, "at", where, "lift", lift, "seen", seen, "of 13")
        guests, taken = [], []
        for i, (deg, far) in enumerate(F.GUESTS):
            a = math.radians(deg)
            v = m @ Vector((-math.sin(a) * far, math.cos(a) * far, 0)) - eye
            v = eye + v * ((mid - eye).dot(eye - mid) / v.dot(eye - mid)) - mid  # onto the plane of the screen
            at = hair(v.dot(right), v.dot(above))
            if len(taken) == SHOWN or not at or any((at - other).length < 0.2 for other in taken):
                continue
            stand = back_of(at)
            nose = m.translation - at
            made_it = sit(at, stand, (nose - stand * nose.dot(stand)).normalized(), len(taken))
            guests += made_it
            taken += [at] if made_it else []
        print("party of", len(taken), "on", k)
        food = table(m)
        shots("head")
        for j, t in enumerate(FLIGHT if k == 0 else ()):
            clean(food)
            food = table(m, t, right)
            shoot(f"smack_{j}", 1920, 1080)
        clean(food + guests)

        taken = []
        for x, y in SPOTS:
            at = hair(x, y)
            if len(taken) == SHOWN or not at or any((at - other).length < APART for other in taken):
                continue
            stand = back_of(at)
            nose = Matrix.Rotation(math.radians(-TURN[len(taken)]), 3, stand) @ (above - stand * above.dot(stand)).normalized()
            tip = cam.matrix_world.inverted() @ (at + nose * 0.16)
            made_it = tip.y / -tip.z < math.tan(math.radians(35)) and sit(at, stand, nose, len(taken))
            if made_it:
                taken.append(at)
                obs += made_it
        print("run to", len(taken), "spots on", k)
        shots("after")
        for ob in obs:
            bpy.data.objects.remove(ob)
        k += 1


def main():
    from PIL import Image
    import io
    import resvg_py  # noqa: F401  (draw needs it)
    from draw import rect, text, INK, PAPER, PRINT, MUTED, render as svg
    import render_faces as rf
    TMP.mkdir(parents=True, exist_ok=True)
    who = [dict(name=s, style=s, cut="", upTo=-99, glow=False, held=False, tier="high", hair=h) for s, h in PEOPLE]
    quality = open(os.path.join(rf.ROOT, "src/client/Quality.luau"), encoding="utf-8").read()
    import re
    script = "\nlocal ROUND = {%s}\n" % ", ".join("%s = %s" % m for m in re.findall(r"(\w+) = \{ maxSteps.*?roundHead = (\w+)", quality))
    path = rf.dump([], script="\nPEOPLE = " + rf.lua(who) + script + open(HERE.parent / "hair_dump.luau", encoding="utf-8").read(), name="liceparty")
    exe = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe"))[-1]
    r = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", __file__, "--", path], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    print("\n".join(l for l in r.stdout.split("\n") if l.startswith(("table on", "skip", "party", "run"))))

    def board(name, w, h, art, pictures):
        svg(TMP, name, rect(0, 0, w, h, PAPER) + art, w, h)
        page = Image.open(io.BytesIO((TMP / (name + ".png")).read_bytes())).convert("RGB")
        for file, x, y, crop, zoom in pictures:
            im = Image.open(TMP / file).convert("RGBA")
            im = im.crop(crop) if crop else im
            im = im.resize((round(im.width * zoom), round(im.height * zoom)), Image.LANCZOS) if zoom != 1 else im
            page.paste(im, (x, y), im)
        page.save(ART / (name + ".png"))
        print("wrote", ART / (name + ".png"))

    label = lambda x, y, s, size=26, c=INK: text(x, y, s, size, PRINT, c)
    art = text(40, 56, "LICE PARTY: the exported mesh (0.25 stud long with the hat)", 46, PRINT, anchor="start")
    pics = []
    for j, body in enumerate(("one", "two")):
        for i, (v, _, _) in enumerate(VIEWS):
            pics.append((f"{body}_{v}.png", 30 + i * 345, 100 + j * 390, None, 1))
            art += label(200 + i * 345, 460 + j * 390, f"step {body}, " + dict(top="from above", player="as the player sees it", three="3/4 from behind", side="side", front="front", under="from below")[v])
    for i, (body, *_rest) in enumerate(HOP):
        pics.append((f"hop_{i}.png", 20 + i * 300, 890, None, 1))
        art += label(170 + i * 300, 1206, ("step one", "step two", "crouch", "push", "top", "land", "settle")[i])
    for i, (v, name) in enumerate((("top", "table, from above"), ("player", "as the player sees it"), ("three", "3/4"), ("side", "side"), ("under", "from below, as it tumbles"))):
        pics.append((f"table_{v}.png", 30 + i * 400, 1250, None, 1))
        art += label(200 + i * 400, 1616, name)
    for i, name in enumerate(list(F.PIECES)[1:]):
        pics.append((f"piece_{name}.png", 100 + i * 480, 1650, None, 1))
        art += label(250 + i * 480, 1970, name)
    board("02_mesh", 2130, 2010, art, pics)
    for file, shot, head in (("03_on_heads", "head", "the party, on the game's own heads, from the stylist's eye"), ("04_after_the_smack", "after", "the smack, and where the lice run to")):
        art = text(40, 56, "LICE PARTY: " + head, 46, PRINT, anchor="start")
        art += text(40, 104, "Left: a 1920 x 1080 screen, at 0.7. Top right: an 844 x 390 phone, one dot a pixel, 1:1. Below: the same phone with its real 3 x sharpness.", 24, c=MUTED, anchor="start")
        pics, down = [], 140
        if shot == "after":
            down = 700
            for j, t in enumerate(FLIGHT):
                pics.append((f"smack_{j}.png", 30 + j * 715, 140, (460, 0, 1460, 700), 0.7))
                art += label(380 + j * 715, 664, f"{t:.2f} s after the hit")
        for i, (s, _) in enumerate(PEOPLE):
            x, y = 30 + i % 3 * 960, down + i // 3 * 760
            pics += [(f"{shot}_{i}_desk.png", x, y, (560, 0, 1360, 1000), 0.7), (f"{shot}_{i}_phone.png", x + 580, y, (317, 0, 527, 200), 1), (f"{shot}_{i}_sharp.png", x + 580, y + 220, (960, 0, 1572, 800), 0.6)]
            art += label(x + 300, y + 722, s)
        board(file, 2910, down + 1540, art, pics)


if __name__ == "__main__":
    if "--" in sys.argv:
        inside(sys.argv[-1])
    else:
        main()
