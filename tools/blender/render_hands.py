"""The stylist's hands and sleeves as the player sees them, posed and aimed by the game's own Hands, ArmPath and CameraRig: design/png/36_sleeves.jpg.

    python tools/blender/render_hands.py [scene ...] [--draft]
    python tools/blender/render_hands.py signs [--draft]          the hand signs (shared/Gestures): design/png/37_gestures.jpg

Needs what render_launch.py needs and draws with it (room, customer, light); hands_dump.luau runs the hands. Tools are the ones ToolDefs
builds from plain parts. How far things fade is copied here from init.client (GLOVE, TOOL).
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_launch as rl

SHEET = os.path.join(rl.ROOT, "design", "png", "36_sleeves.jpg")
WHO = dict(rl.MARI, style="classic", hair=(180, 60, 30), chair="stool", cape="towel", body="idle", face=rl.face("neutral_idle"))
PARK = dict(left=True, parked=True, pose="rest_open")
TOP, CHEEK, FAR_CHEEK, SIDE = [-.55, .75, -.6], [-.45, -.15, -1], [.6, -.1, -.9], [-1, .25, -.2]    # the customer faces -Z: -X is on the right of the picture
GLOVE, TOOL = .85, .7
FIELD = [0, 2.85, -.95]                                                     # what the pores' own close-up looks at


def scene(title, hands, size=(1280, 720), **play):
    return dict(title=title, size=size, room=1, eye=None, look=None, fov=70, customers=[WHO], gloves=[], play=dict(play, size=size, hands=hands))


rl.SCENES = {
    "front": scene("Empty hand over the cheek", [dict(left=False, at=CHEEK), PARK]),
    "far": scene("The far cheek: the elbow goes round the face", [dict(left=False, at=FAR_CHEEK), PARK]),
    "clip": scene("Clippers on top, cutting", [dict(left=False, at=TOP, tool="clippers"), PARK], using=True),
    "lap": scene("Down at the lap", [dict(left=False, spot=[-.3, .9, -1.6]), PARK]),
    "side": scene("Walked round to the side, 80 degrees", [dict(left=False, at=[-1, .5, -.6], tool="clippers"), PARK], orbit=80),
    "back": scene("Behind the customer", [dict(left=False, at=[.3, .5, 1], tool="clippers"), PARK], orbit=165),
    "close": scene("Distance slider at 0", [dict(left=False, at=SIDE), PARK], distance=0),
    "away": scene("Distance slider at 1", [dict(left=False, at=SIDE), PARK], distance=1),
    "rub": scene("Head rub: from above", [dict(left=False, at=[-.2, 1, -.4], pose="massage_knead", overhead=1), PARK], using=True),
    "left": scene("Left hand", [dict(left=True, at=[.45, .1, -1]), dict(PARK, left=False)]),
    "partner": scene("A partner across from you (blue)", [dict(left=False, at=TOP, tool="clippers"), PARK, dict(left=False, at=[.7, .6, .3], remote=110), dict(left=True, at=[.9, .3, -.3], remote=110)]),
    "phone": scene("Phone held upright", [dict(left=False, at=CHEEK), PARK], size=(540, 960)),
    "zoom": scene("Right-click zoom, tool held", [dict(left=False, at=CHEEK, tool="clippers", ghost=GLOVE, toolGhost=TOOL), dict(PARK, ghost=GLOVE)], zoom=1),
    "zoomcut": scene("Right-click zoom, cutting", [dict(left=False, at=[-.45, .4, -1], tool="clippers", ghost=GLOVE, toolGhost=TOOL / 2), dict(PARK, ghost=GLOVE)], zoom=1, using=True),
    "vacuum": scene("Pore vacuum: chamber and glove beside the work", [dict(left=False, at=[-.12, -.3, -1], tool="suction", ghost=GLOVE), dict(PARK, ghost=GLOVE)], zoom=1.25, field=FIELD, using=True),
    "vacfar": scene("Pore vacuum on the far cheek", [dict(left=False, at=FAR_CHEEK, tool="suction", ghost=GLOVE), dict(PARK, ghost=GLOVE)], zoom=1.25, field=FIELD, using=True),
}


def sign(title, id, hold=None, **play):                                      # hold = the tool in the other hand
    if id == "heart":
        return scene(title, [dict(left=False, gesture=id), dict(left=True, gesture=id)], **play)
    if hold:
        return scene(title, [dict(left=True, gesture=id), dict(left=False, at=TOP, tool=hold)], **play)
    return scene(title, [dict(left=True, gesture=id), dict(left=False, at=[-1.6, -.6, -1])], **play)


SIGNS = {
    "s_point": scene("1 Point: follows the cursor", [dict(left=False, gesture="point", at=CHEEK), PARK]), "s_poke": scene("...and pokes", [dict(left=False, gesture="point", at=CHEEK, gap=-.12), PARK]), "s_peace": sign("2 Peace", "peace"), "s_fingerheart": sign("3 Saranghe", "fingerheart"),
    "s_heart": sign("4 Heart, both hands", "heart"), "s_thumbsup": sign("5 Thumbs up", "thumbsup"), "s_ok": sign("6 OK", "ok"),
    "s_guns": sign("7 Finger gun", "guns"), "s_rock": sign("8 Rock on", "rock"), "s_wave": sign("9 Wave", "wave"),
    "s_right": sign("The right hand, when the left one is busy", "fingerheart"), "s_tool": sign("Clippers stay in the other hand", "peace", "clippers"),
    "s_near": sign("Distance slider at 0", "heart", distance=0), "s_far": sign("Distance slider at 1", "fingerheart", distance=1),
    "s_phone": sign("Phone held upright", "fingerheart", size=(540, 960)), "s_phoneheart": sign("Phone held upright, both hands", "heart", size=(540, 960)),
}
SIGNS["s_right"]["play"]["hands"] = [dict(left=False, gesture="fingerheart"), PARK]
SLEEVES = list(rl.SCENES)
rl.SCENES.update(SIGNS)


def edit(src):
    more = open(os.path.join(HERE, "hands_dump.luau"), encoding="utf-8").read()
    src = src.replace("for _, tier in ROOMS do", more + "\nfor _, tier in ROOMS do", 1)
    return src.replace("	emit(out)\nend", "	if s.play then out.gloves, out.cam = playing(s) end\n	emit(out)\nend")


def main():
    names, draft = list(SIGNS) if "signs" in sys.argv else [n for n in rl.SCENES if n in sys.argv[1:]] or SLEEVES, "--draft" in sys.argv
    os.makedirs(rl.OUT, exist_ok=True)
    text = rl.dump(names, ("Hands", "CameraRig", "PoreStream", "ToolDefs", "ToolModels", "ClipperModel"), edit, ("customers", "gloves", "play"))
    with open(os.path.join(rl.OUT, "launch.json"), "w") as f:
        f.write(text)
    r = subprocess.run([rl.BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", *names, *["--draft"] * draft], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(r.stdout[-3000:] + r.stderr[-3000:])
    from PIL import Image, ImageDraw, ImageFont
    font, ink, W, H, pad, cap, cols = ImageFont.truetype("arialbd.ttf", 22), (42, 33, 64), 640, 360, 10, 34, 3
    rows = -(-len(names) // cols)
    big = Image.new("RGB", (cols * (W + pad) + pad, rows * (H + cap + pad) + pad), (247, 244, 236))
    d = ImageDraw.Draw(big)
    for i, n in enumerate(names):
        x, y = pad + i % cols * (W + pad), pad + i // cols * (H + cap + pad)
        im = Image.open(os.path.join(rl.OUT, "launch_%s.png" % n)).convert("RGB")
        im.thumbnail((W, H), Image.LANCZOS)
        big.paste(im, (x + (W - im.width) // 2, y))
        d.text((x + 4, y + H + 4), rl.SCENES[n]["title"], ink, font)
    out = SHEET if names == SLEEVES else SHEET.replace("36_sleeves", "37_gestures") if names == list(SIGNS) and not draft else os.path.join(rl.OUT, "hands_part.jpg")
    big.save(out, quality=88)
    print(out, big.size)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        args = sys.argv[sys.argv.index("--") + 1:]
        rl.render([a for a in args if a in rl.SCENES], "--draft" in args)
