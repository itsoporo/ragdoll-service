"""Previews of the shipped src/shared/meshes/LostProperty.luau (read back from the module, not from the builder):

    python tools/blender/render_lost_property.py          -> design/art/surprises/lostproperty/mesh.png (sides) and in_hair.png (in the game's own hair and glove)

in_hair needs what render_launch.py needs. Its scratch files go to tools/blender/_out/lost_property.
"""
import io
import json
import math
import os
import re
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.join(HERE, "..", "..", "design"))
import gen_sheets as gs
import render_launch as rl

rl.OUT = os.path.join(HERE, "_out", "lost_property")
ART = os.path.join(rl.ROOT, "design", "art", "surprises", "lostproperty")
MODULE = os.path.join(rl.ROOT, "src", "shared", "meshes", "LostProperty.luau")
ITEMS = ["remote", "sandwich", "shoe"]
NAMES = ["TV remote", "Half a sandwich", "Tiny shoe"]
VIEWS = [(28, 18), (0, 0), (-90, 0), (180, 0), (90, 0), (0, 80)]
unit = lambda a: np.asarray(a, float) / np.linalg.norm(a)

# in the hair: seat frame, the customer faces -Z, -X is on the right of the picture
PLACE, WAY = np.array([-.52, 4.1, -.42]), unit([-.42, 1, -.2])
OUT_BY = dict(found=0.0, pulled=.5)
HAIR = dict(remote=.45, sandwich=.28, shoe=.36)      # how far the hair stands above PLACE along WAY, measured on these three customers
LOOKS = [dict(rl.MARI, style="curly"), dict(rl.HANK, style="classic", hair=(214, 172, 92)), dict(rl.WANDA, style="spiky")]
FACE = dict(found="surprised", pulled="pop_wince", popped="mouth_wide_open")


def spec(name):
    s = open(MODULE, encoding="utf8").read()
    a, b, found = re.search(name + r" = \{tris = \{(\d+), (\d+)\}.*found = (-?[\d.]+)", s).groups()
    return int(a) - 1, int(b), float(found)


def frame(y, z):
    y = unit(y)
    x = unit(np.cross(y, z))
    return np.stack([x, y, np.cross(x, y)], 1)


def head_of(beat):
    """Where the pose puts the head: p -> turn @ p + move."""
    W, bones = gs.solve(gs.CUST, rl.face(FACE[beat]))
    turn = np.array(W["Head"][1])
    return turn, np.array(W["Head"][0]) - turn @ bones["Head"]["head"]


def where(name, beat):
    if beat == "popped":
        return frame([-.22, 1, 0], (-.2, .05, 1)), np.array([-1.5, 4.8, -1.0])
    turn, move = head_of(beat)
    return turn @ frame(WAY, (-.15, 0, 1)), turn @ (PLACE + WAY * (HAIR[name] + OUT_BY[beat] - spec(name)[2])) + move


SHOTS = {}
for i, name in enumerate(ITEMS):
    for beat in FACE:
        at = where(name, beat)[1]
        hands = [] if beat == "found" else [dict(left=False, pose=rl.hand("pinch"), at=(at + [-.42, .66, -.12]).tolist(), to=(at + [.06, -.1, .0]).tolist(), up=[-.3, .7, -.8], shoulder=[-5.5, 1.8, -3], elbow=[-3.2, 5.6, -2.2])]
        SHOTS["%s_%s" % (name, beat)] = dict(size=(760, 760), room=1, eye=(-.9, 4.6, -8.2), look=(-.35, 3.6, 0), fov=28,
            customers=[dict(LOOKS[i], chair="stool", cape="towel", body="idle", face=rl.face(FACE[beat]))], gloves=hands)
rl.SCENES = SHOTS


def blender(args):
    import bpy
    from mathutils import Vector
    sys.path.insert(0, os.path.join(HERE, "decor_more"))
    import render as rd
    P, N, C, tag, T, _ = rd.decode("../LostProperty")
    bl = lambda a: np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)

    def put(sc, name, R=np.eye(3), at=(0, 0, 0)):
        a, b, _ = spec(name)
        used, t = np.unique(T[a:b], return_inverse=True)
        assert (tag[used] == ITEMS.index(name)).all()
        me = bpy.data.meshes.new(name)
        me.from_pydata(bl(P[used] @ R.T + at).tolist(), [], t.reshape(-1, 3).tolist())
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(bl(N[used] @ R.T).tolist())
        c = C[used]
        lin = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.c_[lin, np.ones(len(c))].astype("f").ravel())
        me.materials.append(rd.material("item"))
        ob = bpy.data.objects.new(name, me)
        sc.collection.objects.link(ob)
        return ob, P[used]

    if args[0] == "sides":
        sc, cam = rd.scene()
        sc.render.film_transparent = True
        sc.render.image_settings.color_mode = "RGBA"
        sc.render.resolution_x = sc.render.resolution_y = 520
        cam.data.type, cam.data.ortho_scale = "ORTHO", 1.42
        for name in ITEMS:
            ob, q = put(sc, name)
            mid = Vector(bl(((q.min(0) + q.max(0)) / 2)[None])[0])
            for k, (yaw, pitch) in enumerate(VIEWS):
                a, b = math.radians(yaw), math.radians(pitch)
                d = Vector(bl(np.array([[math.sin(a) * math.cos(b), math.sin(b), -math.cos(a) * math.cos(b)]]))[0])
                cam.location, cam.rotation_euler = mid + d * 8, (-d).to_track_quat("-Z", "Y").to_euler()
                sc.render.filepath = os.path.join(rl.OUT, "%s_%d.png" % (name, k))
                bpy.ops.render.render(write_still=True)
            bpy.data.objects.remove(ob)
        return
    path = os.path.join(rl.OUT, "launch.json")          # the item goes along as one more thing on the customer
    with open(path) as f:
        data = json.load(f)
    for shot, scene in zip(SHOTS, data["raw"][-len(SHOTS):]):
        name, beat = shot.split("_")
        a, b, _ = spec(name)
        used, t = np.unique(T[a:b], return_inverse=True)
        R, at = where(name, beat)
        scene["customers"][0]["extras"].append(dict(P=(P[used] @ R.T + at).tolist(), N=(N[used] @ R.T).tolist(), C=C[used].tolist(), T=(t.reshape(-1, 3) + 1).tolist()))
    with open(path, "w") as f:
        json.dump(data, f)
    rl.render(args, "--draft" in sys.argv)


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(rl.OUT, exist_ok=True)

    def run(*args):
        r = subprocess.run([rl.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *args], capture_output=True, text=True)
        if r.returncode:
            raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    font = lambda s, b=True: ImageFont.truetype("segoeuib.ttf" if b else "segoeui.ttf", s)
    ink = "#2A2140"
    if "hair" not in sys.argv:
        run("sides")
        w = 330
        page = Image.new("RGB", (len(VIEWS) * w + 40, 3 * (w + 44) + 30), "#FAF8F4")
        d = ImageDraw.Draw(page)
        for r, name in enumerate(ITEMS):
            a, b, _ = spec(name)
            y = 20 + r * (w + 44)
            d.text((24, y), "%s   %d triangles" % (NAMES[r], b - a), ink, font(22))
            for k in range(len(VIEWS)):
                im = Image.open(os.path.join(rl.OUT, "%s_%d.png" % (name, k))).resize((w, w), Image.LANCZOS)
                page.paste(im, (20 + k * w, y + 34), im)
        page.save(os.path.join(ART, "mesh.png"), optimize=True)
    if "sides" not in sys.argv:
        # render_launch.dump still pastes in the Part-built clippers that ToolDefs.luau no longer has; nobody holds any here
        rl.open = lambda p, *a, **k: io.StringIO("DEFS.clippers = {local towels = ") if str(p).endswith("ToolDefs.luau") else open(p, *a, **k)
        text = rl.dump(list(SHOTS), edit=lambda s: s.replace("local CLIP, GRIP = clippers()", "local CLIP, GRIP = {}, CF.identity").replace("--CLIPPERS--", "").replace("DEFS.clippers.build(nil)", "").replace("return parts, DEFS.clippers.grip", "return parts"))
        with open(os.path.join(rl.OUT, "launch.json"), "w") as f:
            f.write(text)
        run(*SHOTS, *["--draft"] * ("--draft" in sys.argv))
        w = 600
        page = Image.new("RGB", (3 * (w + 10) + 10, 3 * (w + 44) + 10), "#FAF8F4")
        d = ImageDraw.Draw(page)
        for i, n in enumerate(SHOTS):
            x, y = 10 + i % 3 * (w + 10), 10 + i // 3 * (w + 44)
            page.paste(Image.open(os.path.join(rl.OUT, "launch_%s.png" % n)).convert("RGB").resize((w, w), Image.LANCZOS), (x, y))
            d.text((x + 6, y + w + 4), "%s, %s" % (NAMES[i // 3], n.split("_")[1]), ink, font(22))
        page.save(os.path.join(ART, "in_hair.png"), optimize=True)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        blender([a for a in sys.argv[sys.argv.index("--") + 1:] if a != "--draft"])
