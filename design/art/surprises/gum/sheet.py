"""Design sheet of the gum surprise, drawn before the mesh: python design/art/surprises/gum/sheet.py [panel ...] -> 01_gum_sheet.png
Every shape is a distance field traced in flat tones with an ink line. The gum's own come from tools/blender/gum.py, so drawing and mesh agree.
The head, hair, glove and scissors are stand-ins for scale: the real ones are in 02_gum_in_hair.png."""
import math, os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "..", "tools", "blender"))
import gum, meshkit as mk

INK, PAPER, CARD = "#2A2140", "#FFF8EA", "#FFFFFF"
L, S = gum.LOOK, gum.SIZE
HAIR, HAIR_D, SKIN, SKIN_D, GLOVE, GLOVE_D, STEEL, STEEL_D, RED = "#7A4A2C", "#4E2C1C", "#F5BE96", "#D99A70", "#9A7BFF", "#6E50D6", "#D5DCE6", "#8E99AB", "#FF7A59"
rgb = lambda h: np.array(mk.hex_rgb(h), float)
unit = lambda a: np.asarray(a, float) / np.linalg.norm(a)

# ------------------------------------------------------------------------------------------------ the stand-in head
MID = mk.v(0, 2.95, 0)
WHORL = unit((0, .86, .5))


def turned(f, at, A):
    """f in a frame: columns of A are its axes in the world."""
    return lambda p: f((p - at) @ A)


def frame(up, toward):
    y = unit(up)
    z = unit(np.asarray(toward, float) - y * (y @ toward))
    return np.stack([np.cross(y, z), y, z], 1)


OUT = unit((.36, .80, -.48))                                    # where the gum sits: the top, left of the parting, in sight from the chair
A_GUM = frame(OUT, WHORL)
AT = MID + OUT * 1.45


def locks(bald):
    out = []
    side = np.cross(WHORL, (1, 0, 0))
    for th, n in ((.18, 5), (.55, 9), (.95, 13), (1.35, 15), (1.7, 15)):
        for i in range(n):
            a = 2 * math.pi * (i + .37 * th * 7) / n
            d = math.cos(th) * WHORL + math.sin(th) * (math.cos(a) * unit(side) + math.sin(a) * mk.v(1, 0, 0))
            if d[2] < -.3 and d[1] < .50 or d[1] < -.45:       # the face
                continue
            c = MID + d * 1.27
            if bald and np.linalg.norm(c - (MID + OUT * 1.27)) < .62:
                continue
            out.append((turned(mk.ellipsoid((0, 0, 0), (.27, .115, .50)), c, frame(d, d - WHORL * 1.2 if th > .3 else mk.v(0, 0, 1))), c, .5))
    return out


def scene_head(bald=False, look="calm"):
    s = [(mk.ellipsoid(MID, (1.04, 1.16, 1.06)), SKIN, SKIN_D), (mk.ellipsoid((0, 2.80, -1.10), (.13, .17, .2)), SKIN, SKIN_D)]
    cap = mk.ellipsoid(MID + mk.v(0, .06, .05), (1.13, 1.20, 1.13))
    hollow = mk.sphere(MID + OUT * 1.27, .40)
    front = lambda p: np.maximum(p[:, 1] - 0 * p[:, 0], 0)      # (the cap ends at the hairline)
    def capped(p):
        d = np.maximum(cap(p), 3.45 - p[:, 1] - np.maximum(p[:, 2] + .55, 0) * 1.1)
        return np.maximum(d, -hollow(p)) if bald else d
    s.append((capped, HAIR_D, "#38200F"))
    s += [(f, HAIR, HAIR_D) for f, _, _ in locks(bald)]
    wide = {"calm": 1, "ouch": .35, "wow": 1.18}[look]
    for x in (-.36, .36):
        s.append((mk.ellipsoid((x, 3.08, -.93), (.25, .27 * wide, .17)), "#FBF8F2", "#D9D2E4"))
        s.append((mk.ellipsoid((x * .93, 3.09, -1.07), (.10, .11 * min(wide, 1), .06)), "#1F1A33", "#1F1A33"))
    s.append((mk.ellipsoid((0, 2.36, -.93), (.26, .035 if look == "calm" else .13, .1)), "#6B1E2E", "#6B1E2E"))
    return s


def wad_at(pos, A=A_GUM, size=(1, 1, 1), toes=True, pale=0):
    k = np.array(size, float) * S
    f = gum.skin(toes)
    mixc = lambda a, b: "#%02x%02x%02x" % tuple((rgb(a) * (1 - pale) + rgb(b) * pale).astype(int))
    return (lambda p: f(((p - pos) @ A) / k) * k.min(), mixc(L["gum"], L["taut"]), L["shade"], L["light"])


def strand(a, b, w, pale=0):
    a, b = np.asarray(a, float), np.asarray(b, float)
    y, r = np.array(gum.STRAND).T
    fs = [mk.capsule(a + (b - a) * y[i], a + (b - a) * y[i + 1], r[i] * w, r[i + 1] * w) for i in range(len(y) - 1)]
    c = "#%02x%02x%02x" % tuple((rgb(L["gum"]) * (1 - pale) + rgb(L["taut"]) * pale).astype(int))
    n = np.linalg.norm(b - a)
    d = (b - a) / n                                             # (flat ends, like the mesh)
    return (lambda p: np.maximum(np.minimum.reduce([f(p) for f in fs]), np.abs((p - a) @ d - n / 2) - n / 2), c, "#%02x%02x%02x" % tuple((rgb(L["shade"]) * (1 - pale) + rgb(L["light"]) * pale).astype(int)), L["light"])


foot = lambda i: AT + A_GUM @ np.array(gum.FEET[i]) * S


def thick(n):
    return max(.09, .15 * math.sqrt(.25 / max(n, .25)))        # the law of DESIGN.md: it thins as it gets longer


def glove(at, away, open_=0):
    """Thumb and finger closed on `at`, the hand on the side of `away`."""
    d, up = unit(away), mk.v(0, 1, 0)
    s = unit(np.cross(d, (0, 0, -1)))
    out = []
    for k in (-1, 1):
        q = [at + s * k * (.085 + open_), at + d * .22 + s * k * (.20 + open_), at + d * .52 + s * k * .17]
        out += [(mk.capsule(a, b, ra, rb), GLOVE, GLOVE_D) for a, b, ra, rb in ((q[0], q[1], .10, .12), (q[1], q[2], .12, .15))]
    out.append((mk.ellipsoid(at + d * .74, (.33, .30, .27)), GLOVE, GLOVE_D))
    out.append((mk.capsule(at + d * .98, at + d * 1.12, .25, .25), RED, "#CF5436"))
    return out


def scissors(tip, away, gap):
    d = unit(away)
    s = unit(np.cross(d, (0, 0, -1)))
    out = []
    for k in (-1, 1):
        j = tip + d * .62
        out.append((mk.capsule(tip + s * k * gap, j + s * k * .05, .022, .06), STEEL, STEEL_D))
        out.append((mk.torus(j + d * .52 - s * k * .20, .14, .05, "z"), RED, "#CF5436"))
        out.append((mk.capsule(j, j + d * .40 - s * k * .15, .055, .05), RED, "#CF5436"))
    return out + [(mk.sphere(tip + d * .62 - mk.v(0, 0, .06), .055), "#FFC94D", "#B98A1E")]


# ------------------------------------------------------------------------------------------------ tracing
def trace(scene, eye_dir, look, wide, W, H, back=CARD):
    """Orthographic, flat tones: light, body, shade; an ink line where the depth or the material jumps."""
    z = -unit(eye_dir)
    x = unit(np.cross((0, 1, 0), -z)) * 1.0
    y = np.cross(-z, x)
    s = wide / W
    u, v = np.meshgrid((np.arange(W) - W / 2 + .5) * s, -(np.arange(H) - H / 2 + .5) * s)
    # +X is the customer's right: seen from the front it is on the picture's left
    O = np.asarray(look, float) - z * 6 + u.reshape(-1, 1) * x + v.reshape(-1, 1) * y
    t, live = np.zeros(len(O)), np.arange(len(O))
    who = np.full(len(O), -1)
    fs = [q[0] for q in scene]
    B = np.stack([f(O) for f in fs])                            # what each shape is at least away: only asked again once that is used up
    for _ in range(400):
        if not len(live):
            break
        for i, f in enumerate(fs):
            m = B[i] < .012
            if m.any():
                B[i, m] = f(O[live[m]] + z * t[live[m], None])
        d = B.min(0)
        hit = d < .0025
        who[live[hit]] = B[:, hit].argmin(0)
        go = np.maximum(d * .85, .002)
        t[live] += np.where(hit, 0, go)
        B -= go
        keep = ~hit & (t[live] < 12)
        live, B = live[keep], B[:, keep]
    img = np.tile(rgb(back), (len(O), 1))
    light = unit(x * -.45 + y * .75 - z * .6)
    for i, q in enumerate(scene):
        m = who == i
        if not m.any():
            continue
        p = O[m] + z * t[m, None]
        n = mk.normals_of(q[0], p)
        k = n @ light
        c = np.where((k > .22)[:, None], rgb(q[1]), rgb(q[2]))
        if len(q) > 3:
            c = np.where((k > .93)[:, None], rgb(q[3]), c)
            c = np.where((k > .985)[:, None], rgb("#FFFFFF"), c)
        img[m] = c
    img, T, M = img.reshape(H, W, 3), np.where(who < 0, 99, t).reshape(H, W), who.reshape(H, W)
    kind = np.array([hash(q[1]) % 9973 for q in scene] + [-1])[M]
    e = np.zeros((H, W), bool)
    r = max(1, W // 300)
    for dx, dy in ((r, 0), (0, r), (r, r), (r, -r)):
        a, b = np.roll(T, (dy, dx), (0, 1)), np.roll(kind, (dy, dx), (0, 1))
        e |= (np.abs(T - a) > .16) | (kind != b)
    e[:r + 1], e[-r - 1:], e[:, :r + 1], e[:, -r - 1:] = (False,) * 4
    img[e] = rgb(INK)
    return Image.fromarray(img.clip(0, 255).astype(np.uint8))


FRONT = (-.10, .42, -1)                                         # about what the stylist sees
FLAT = np.eye(3)
Z3 = mk.v(0, 0, 0)


def pulled(drag, feet, pale=0, look="ouch", size=(1, 1.05, 1)):
    """The gum held `drag` studs away, with these feet still in the hair."""
    way = unit((.95, .35, -.55))
    hand = AT + A_GUM @ mk.v(0, .17, 0) + way * drag
    A = frame(way, WHORL)
    core = hand - way * .33 * S
    s = scene_head(look=look) + [wad_at(core, A, size, toes=False, pale=pale * .5)] + glove(hand + way * .05, way)
    for i in feet:
        n = np.linalg.norm(core - foot(i))
        s.append(strand(foot(i), core + A @ (np.array(gum.FEET[i]) * [.28, 0, .28]) * S, thick(n) * (.8 if pale > .7 else 1), pale))
    return s


def panels():
    g = lambda: [wad_at(Z3, FLAT, (1 / S,) * 3)]
    hairs = [(gum.join(.0, [("c", h, [.013] * len(h))]), HAIR, HAIR_D) for h in gum.HAIRS]
    P = {}
    for name, eye in (("top", (0, 1, -.001)), ("front", (0, .12, -1)), ("side", (1, .12, 0)), ("back", (0, .12, 1)), ("three", (-.6, .75, -1)), ("under", (.5, -.8, -.7))):
        P["t_" + name] = (g() + hairs, eye, (0, .17, 0), 1.15, 300, 250)
    for i, (n, w, pale) in enumerate(((.25, .15, 0), (.7, thick(.7), .15), (1.4, thick(1.4), .55), (2.2, thick(2.2) * .8, 1))):
        P["s_%d" % i] = ([strand(np.zeros(3), np.array((0, n, 0.)), w, pale)], (0, 0, -1), (0, 1.12, 0), .7, 150, 520)
    P["x_apart"] = ([(lambda p: gum.skin(False)(p - [0, .62, 0]), L["gum"], L["shade"], L["light"])]
                    + [strand(np.array(q) * [1.15, 0, 1.15], np.array(q) * [1.15, 0, 1.15] + [0, .36, 0], .2) for q in gum.FEET]
                    + [(lambda p, f=f: f(p - [0, 1.12, 0]), HAIR, HAIR_D) for f, *_ in hairs], (-.45, .45, -1), (0, .68, 0), 1.75, 520, 520)
    face = MID + mk.v(.12, .28, 0)
    shot = lambda s, w=4.3, at=face: (s, FRONT, at, w, 460, 400)
    P["k_1"] = shot(scene_head() + [wad_at(AT)])
    P["k_2"] = shot(scene_head(look="ouch") + [wad_at(AT + OUT * .05, size=(.94, 1.18, .94))] + glove(AT + OUT * .56 * S, (.85, .55, -.3)))
    P["k_3"] = shot(pulled(.75, (0, 1, 2), .1), 4.3, face + mk.v(.35, .1, 0))
    P["k_4"] = shot(pulled(1.25, (1, 2), .2), 4.8, face + mk.v(.6, .15, 0))
    P["k_5"] = shot(pulled(1.65, (2,), .3, "wow"), 5.2, face + mk.v(.85, .2, 0))
    off = AT + mk.v(1.15, .15, -.6)
    P["k_6"] = shot(scene_head() + [wad_at(off - mk.v(0, .38 * S, 0), frame((.1, 1, 0), (0, 0, -1)), (.85, 1.05, .85), toes=False)] + glove(off + mk.v(0, .06, 0), (.55, .85, 0))
                    + [strand(off + mk.v(dx, -.36, 0) * S, off + mk.v(dx * 1.5, -.36 - n, 0) * S, .09) for dx, n in ((-.13, .30), (.10, .42), (0, .22))], 5.0, face + mk.v(.75, .1, 0))
    P["f_1"] = shot(pulled(1.6, (0, 1, 2), 1.0, "ouch", (.72, 1.1, .72)), 5.2, face + mk.v(.85, .2, 0))
    way = unit((.95, .35, -.55))
    s = scene_head(look="wow") + [wad_at(AT + way * .35 * S, size=(.9, 1.15, .9))] + glove(AT + way * 2.0, way, .06)
    for i in range(3):
        s.append(strand(foot(i), AT + way * (.3 + .06 * i) * S, .11))
    for j, k in enumerate((.95, 1.2, 1.5)):
        s.append((mk.ellipsoid(AT + way * k + mk.v(0, .16 * math.sin(j * 2.3), 0), (.05 - .009 * j,) * 3), L["gum"], L["shade"]))
    P["f_2"] = shot(s, 5.2, face + mk.v(.85, .2, 0))
    P["f_3"] = shot(scene_head(look="ouch") + [wad_at(AT, size=(1.22, .62, 1.22))])
    cut = AT + A_GUM @ mk.v(.34, .10, .05) * S
    P["c_1"] = shot(scene_head(look="wow") + [wad_at(AT, size=(1.05, .92, 1.05))] + scissors(cut, (.85, .60, -.25), .17), 4.6, face + mk.v(.4, .1, 0))
    P["c_2"] = shot(scene_head(look="ouch") + [wad_at(AT + OUT * .22 * S, size=(.95, 1.1, .95))] + scissors(cut - A_GUM[:, 0] * .3 * S, (.85, .60, -.25), .03), 4.6, face + mk.v(.4, .1, 0))
    fall = AT + mk.v(.95, -.75, -.55)
    A = frame((.6, .7, -.4), (0, 1, 1))
    tuft = [(turned(mk.ellipsoid((0, 0, 0), (.09, .05, .24)), fall + A @ mk.v(x, -.07, z) * .65, A @ mk_turn(r)), HAIR, HAIR_D) for x, z, r in ((-.25, -.12, .5), (.22, .16, -.4), (0, .28, .1), (.12, -.25, 2.7))]
    P["c_3"] = shot(scene_head(True, "wow") + tuft + [wad_at(fall, A)], 4.6, face + mk.v(.4, .1, 0))
    P["c_4"] = (scene_head(True), (-.10, .95, -.9), MID + OUT * .9, 2.9, 460, 400)
    return P


def mk_turn(a):
    return np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])


SS = 2


def one(name):
    s, eye, look, wide, W, H = panels()[name]
    trace(s, eye, look, wide, W * SS, H * SS).resize((W, H), Image.LANCZOS).save(os.path.join(TMP, name + ".png"))
    return name


TMP = os.path.join(HERE, "..", "..", "..", "..", "tools", "blender", "_out", "gum")
font = lambda s, b=True: ImageFont.truetype("arialbd.ttf" if b else "arial.ttf", s)


def sheet():
    W, H = 2000, 2590
    im = Image.new("RGB", (W, H), PAPER)
    D = ImageDraw.Draw(im)
    def text(x, y, t, s=19, b=False, c=INK, **k):
        D.text((x, y), t, font=font(s, b), fill=c, **k)
    def head(y, t, sub=""):
        text(40, y, t, 30, True)
        text(40, y + 38, sub, 18)
    def put(name, x, y, cap=None, sub=None, n=None, tint=INK):
        p = Image.open(os.path.join(TMP, name + ".png"))
        im.paste(p, (x, y))
        D.rounded_rectangle((x - 2, y - 2, x + p.width + 1, y + p.height + 1), 10, outline=tint, width=3)
        if n:
            D.ellipse((x + 10, y + 10, x + 50, y + 50), fill=tint)
            text(x + 30, y + 30, n, 24, True, "#FFFFFF", anchor="mm")
        if cap:
            text(x + 2, y + p.height + 8, cap, 20, True)
        for i, l in enumerate((sub or "").split("\n")):
            text(x + 2, y + p.height + 33 + 21 * i, l, 17)
    text(40, 26, "GUM IN THE HAIR: design sheet", 44, True)
    text(40, 80, "Peel it out slowly, or snip it and leave a bald patch. Drawn before the mesh, from the shapes in tools/blender/gum.py.", 20)

    head(124, "1  Palette")
    sw = [("gum", "Gum", "matte, 70% of it"), ("light", "Light", "top of the folds"), ("shade", "Shade", "sides"), ("deep", "Deep", "bites and seams"), ("taut", "Taut", "strand about to snap")]
    for i, (k, a, b) in enumerate(sw):
        x = 40 + i * 196
        D.rounded_rectangle((x, 172, x + 180, 262), 12, fill=L[k], outline=INK, width=3)
        g = int(rgb(L[k]) @ [.299, .587, .114])
        D.rectangle((x + 140, 232, x + 177, 259), fill=(g, g, g))
        text(x + 2, 268, a + "  " + L[k], 18, True)
        text(x + 2, 290, b, 16)
    text(1040, 140, "On every hair colour, and on the glow of hair that is too long", 18, True)
    for i, c in enumerate(("#23190F", "#5A371E", "#C89646", "#F0DC96", "#B43C1E", "#96969B", "#D70A0A", "#FF967D")):
        x = 1040 + i * 115
        D.rounded_rectangle((x, 172, x + 105, 262), 12, fill=c, outline=INK, width=3)
        D.ellipse((x + 22, 187, x + 82, 247), fill=L["gum"], outline=L["deep"], width=5)
        D.ellipse((x + 36, 196, x + 54, 210), fill=L["light"])
    text(1040, 268, "The deep rim carries it on red and coral. Hairs stuck to the gum take the customer's hair colour.", 16)
    text(1040, 290, "The small grey corner of each swatch is its value without colour.", 16)

    head(330, "2  Turnaround", "0.50 x 0.18 x 0.44 studs, about a fifth of a head wide. One scale.")
    for i, (k, c) in enumerate((("t_top", "TOP, from outside the head"), ("t_front", "FRONT"), ("t_side", "SIDE"), ("t_back", "BACK"), ("t_three", "STYLIST'S VIEW"), ("t_under", "UNDERSIDE (never seen)"))):
        put(k, 40 + i * 325, 400, c)
    text(40, 690, "Reads as chewed gum by: one side folded over the other, five tooth marks in the fold, three toes that grip the hair, hairs stuck to it. The torn string on top is the handle.", 18)

    head(740, "3  Parts and the stretch strand", "Two meshes, no bones: the wad, and one strand used three times. The game only moves and sizes them.")
    put("x_apart", 40, 812, "Apart: hairs (tinted), wad, three strands", "Pivot of the wad: y = 0 in the middle. Pivot of a strand: its foot.\nStrand foot i sits at FEET[i], its other end follows the wad.")
    for i, (a, b) in enumerate((("0.25 stud", "at rest"), ("0.7", "easy"), ("1.4", "taut"), ("2.2", "about to snap"))):
        put("s_%d" % i, 600 + i * 172, 812, a, b)
    x = 1330
    text(x, 812, "What the strand tells the hand", 24, True)
    for i, t in enumerate(("It thins as it gets longer: width = 0.15 x sqrt(0.25 / length),", "and never under 0.09 studs, so a phone still shows it.", "",
                           "Three cues say TOO FAST, never colour alone:", "   it turns pale (gum to taut),", "   it gets a fifth thinner and trembles,", "   the crackle climbs and the needle of the gauge nears the end.", "",
                           "Let go: it sags and stays where it was. Nothing is lost.", "Too far ahead: it snaps, and the gum springs home to the", "last foot that came loose.")):
        text(x, 850 + i * 27, t, 19, t.startswith("Three"))
    # follow and lead
    y0 = 1190
    D.line((x, y0, x + 620, y0), fill=INK, width=4)
    for a, b, c, t in ((0, 330, "#8ED1A0", "gum comes along"), (330, 460, "#FFD27A", "taut"), (460, 540, RED, "SNAP")):
        D.rectangle((x + a, y0 + 10, x + b, y0 + 38), fill=c)
        text(x + (a + b) / 2, y0 + 24, t, 15, True, anchor="mm")
    text(x, y0 + 48, "how far the hand is ahead of the gum: 0", 16)
    text(x + 330, y0 + 48, "0.55", 16, anchor="ma")
    text(x + 460, y0 + 48, "0.9 studs", 16, anchor="ma")

    y = 1462
    head(y, "4  Peel: 5.4 seconds at the least", "The gum follows at its own pace however fast the hand goes. One foot lets go every 1.8 s, each with a pop of its own.")
    GREEN = "#2F9E5B"
    # rows of five, scaled to fit
    row = [("k_2", "Grab, 0.0 s", "String pinched, the wad swells towards the hand.", GREEN), ("k_3", "0 to 1.8 s", "Three strands. The head leans along.", GREEN),
           ("k_4", "1.8 s: first foot off", "POP. Two strands, longer and thinner.", GREEN), ("k_5", "3.6 s: second foot off", "One long thread. Eyes wide.", GREEN),
           ("k_6", "5.4 s: out", "Dangles with three tails. Hair is whole.", GREEN)]
    def strip(row, y):
        for i, (k, a, b, c) in enumerate(row):
            p = Image.open(os.path.join(TMP, k + ".png")).resize((376, 327), Image.LANCZOS)
            x = 40 + i * 390
            im.paste(p, (x, y))
            D.rounded_rectangle((x - 2, y - 2, x + 377, y + 328), 10, outline=c, width=5)
            text(x + 2, y + 336, a, 20, True)
            text(x + 2, y + 361, b, 16)
    strip(row, y + 72)
    y += 480
    head(y, "5  Too fast                                              6  Snip: the quick way out", "")
    strip([("f_1", "Hand 0.9 studs ahead", "Pale, thin, trembling: the last warning.", RED), ("f_2", "SPROING, 0.12 s", "Slips out of the fingers, flies home.", RED),
           ("c_1", "First press: a warning", "SNIP = BALD SPOT! The blades stick.", "#D9A21B"), ("c_2", "Second press: snip", "Within 3 s. Blades shut, hair jumps.", "#D9A21B"),
           ("c_3", "Off, with the hair", "Gum and tuft drop as one lump.", "#D9A21B")], y + 48)
    y += 440
    text(40, y + 14, "After a snap the gum lands flat (1.22 times as wide, 0.62 as high), overshoots once and settles in 0.35 s. After a snip the hair is cut to the skin 0.34 studs round the spot: stubble, and no way back.", 17)
    y += 60
    im = im.crop((0, 0, W, y))
    im.save(os.path.join(HERE, "01_gum_sheet.png"))
    print("wrote 01_gum_sheet.png", im.size)


if __name__ == "__main__":
    os.makedirs(TMP, exist_ok=True)
    names = [a for a in sys.argv[1:]] or list(panels())
    with Pool(6) as pool:
        for n in pool.imap_unordered(one, names):
            print(n, flush=True)
    sheet()
