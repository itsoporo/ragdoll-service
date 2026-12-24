"""Key frames of the nose strip, the raised dots, the whiteheads and the gauze patch from the player's close-up camera, by the game's own
code (NoseStrip, Pores, Skin, CustomerView, CameraRig): design/png/40_nose_strip.jpg.

    python tools/blender/render_strip.py [--fast] [--blender path/to/blender.exe]

Needs what render_faces.py needs. Hands and the HUD are left out. --fast = small and grainy.
"""
import glob, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import render_faces as rf
import render_pores as rp

ROOT, OUT = rf.ROOT, os.path.join(rf.GEN, "strip")
SHEET = os.path.join(ROOT, "design", "png", "40_nose_strip.jpg")
WHO = dict(name="Hank", seed=110, skin=rf.SKIN[2], hair=rf.HAIR[1])
tug = lambda a, b: "local k = %g + (%g - %g) * math.min(t / 0.6, 1) return { { t = 'tug', side = 1, p = k } }" % (a, b, a)
# (name, caption, seconds after the shot before, what happens in between as Luau of t, framed on the big whitehead?)
SHOTS = [
    ("wide", "1  The customer: clusters of raised dots, whiteheads with a red halo", 1.5, "return {}", True),
    ("dots", "2  Close-up: every dot is a raised waxy bead, half with a dark head", 1.2, "return {}", False),
    ("damp", "3  Stuck on, still damp", 0.4, "return { { t = 'strip' } }", False),
    ("set", "4  Set: stiff and white, grab either end", 4.2, "return {}", False),
    ("start", "5  The end lifts, the first plugs slide out", 0.8, tug(0, .2), False),
    ("half", "6  Half way, let go to admire: a forest below, empty pores behind", 0.8, tug(.2, .5), False),
    ("most", "7  Over the nose and nearly off", 0.8, tug(.5, .8), False),
    ("trophy", "8  Off! It turns its underside to you while the count runs up", 1.0, "return { { t = 'tug', side = 1, p = 1 } }", False),
    ("after", "9  What is left behind: holes that close while you watch", 2.2, "return {}", False),
    ("patch", "10  The big whitehead is popped and patched, its halo calms down", 2.5, "return { { t = 'pop', i = 1, q = 1 } }", True),
]


def sheet(path):
    from PIL import Image, ImageDraw, ImageFont
    fonts = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts")))
    font = lambda n, s: ImageFont.truetype(os.path.join(fonts[-1], n) if fonts else "arialbd.ttf", s)
    ink, W, H, cols, pad, cap = (42, 33, 64), 960, 540, 2, 14, 46
    big = Image.new("RGB", (cols * (W + pad) + pad, -(-len(SHOTS) // cols) * (H + cap + pad) + pad + 70), (247, 244, 236))
    d = ImageDraw.Draw(big)
    d.text((pad + 4, 12), "NOSE STRIP: key frames by the game's own code, from the player's camera", ink, font("Oswald-Bold.ttf", 40))
    for i, (name, caption, *_) in enumerate(SHOTS):
        x, y = pad + i % cols * (W + pad), 70 + pad + i // cols * (H + cap + pad)
        big.paste(Image.open(os.path.join(OUT, name + ".png")).convert("RGB").resize((W, H), Image.LANCZOS), (x, y))
        d.text((x + 4, y + H + 4), caption, ink, font("Oswald-Bold.ttf", 25))
    big.save(SHEET, quality=88)
    print(SHEET, big.size)


if __name__ == "__main__":
    if "--" in sys.argv:
        path, fast = sys.argv[sys.argv.index("--") + 1:]
        rp.render(path, OUT, fast == "True")
    else:
        os.makedirs(OUT, exist_ok=True)
        rules = "".join('{ name = "%s", after = %g, ops = function(t) %s end, wide = %s },\n' % (n, a, o, str(w).lower()) for n, _, a, o, w in SHOTS)
        path = rf.dump([], ("Pores", "PoreStream", "NoseStrip", "CameraRig", "CustomerView", "Body", "Voice", "Shed", "Brows", "SoftBody", "Lumps"), "\nlocal WHO = %s\nlocal SHOTS = {\n%s}\n" % (rf.lua(WHO), rules) +
                       open(os.path.join(HERE, "strip_dump.luau"), encoding="utf-8").read(), "strip")
        print([l.strip() for l in open(path) if l.startswith(("stats", "shot"))])
        exes = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender [4-9].*\blender.exe"))
        exe = sys.argv[sys.argv.index("--blender") + 1] if "--blender" in sys.argv else exes[-1] if exes else "blender"
        subprocess.run([exe, "--background", "--factory-startup", "--python", __file__, "--", path, str("--fast" in sys.argv)], check=True, stdout=subprocess.DEVNULL)
        sheet(path)
