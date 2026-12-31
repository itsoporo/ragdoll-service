"""Design sheet of Fringe leaning on the counter: python design/art/truck/fringe_sheet.py  -> 10_fringe_sheet.png beside it.

Drawn before the mesh, as plain round volumes, from the poses in src/shared/Fringe.luau (through the game's own code).
"""
import math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "tools/blender"))
import hand_rig, luau_body  # noqa: E402

A = np.array
INK, PAPER, GREY = "#2A2140", "#FAF8F4", "#6B6580"
PAL = [("curl", "#C9962E", "matte, painted streaks", "the heap, brows"), ("root", "#5A3E16", "matte", "under the curls, brows"), ("skin", "#E8AE80", "matte", "head, neck, arms, eyelids"), ("white", "#FFFFFF", "satin", "eyes"),
       ("ink", "#2A2140", "satin", "pupils, smirk"), ("glove", "#23B5A6", "rubber", "the game's gloves"), ("cuff", "#FBF1DC", "rubber", "cuffs, collar, stripes"), ("shirt", "#7B5BD6", "cloth", "bowling shirt"), ("coral", "#FF7A59", "cloth", "buttons, trim")]
C = {n: h for n, h, *_ in PAL}
LUA = """
local F = load("shared/Fringe")
local mesh, Ride = load("shared/meshes/SupplyTruck"), load("shared/TruckRide")
local stop = Ride.stop(mesh)
local eye = V3.new(-stop.X, 7, -22.4 - stop.Z)
local out = {}
for i, w in WANT do
	local s = F.state(w[1], w[2])
	local p, long = F.pieces(s, w[3] or 1, eye, V3.new(-7.2, 6, 5.2), 0, 0)
	out[i] = { p = p, long = long, a = s.fingers, b = F.FIST }
end
emit(out)
"""
KEYS = [("1 admire", "{1.6}", "eyes down on the hand, half shut"), ("2 turn", "{3.4}", "rolls it over, spreads the fingers"), ("3 buff", "{4.62}", "rubs it on the curls, checks you see it"), ("4 hold it out", "{6.6}", "leans back: perfect"),
        ("5 glance", "{8.6}", "one brow up at the customer"), ("6 picked", "{1.6, {look = .5}}", "only the eyes bother"), ("7 sold", "{1.6, {sold = .8}}", "thumb up and a wink"), ("8 coming up", "{0, nil, .5}", "straight up, then leans over")]


def mat(f):
    return A(f[0]), A(f[1:]).T                               # position, columns = right, up, back


def balls(f):
    """The pose as [(middle, radius, colour, piece)]."""
    P, out = f["p"], []
    put = lambda name, at, r, c: out.append((mat(P[name])[0] + mat(P[name])[1] @ A(at, float), r, c, name))
    rng = np.random.default_rng(3)
    for k in range(170):                                     # the curls: on top, at the sides and behind, never in the face (hair looks the other way)
        y = 1 - 2 * (k + .5) / 170
        a = k * 2.399
        n = A([math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y)])
        if n[1] < -.45 or (n[2] < -.45 and n[1] < .42):
            continue
        put("hair", n * [.92, .98, .9] + [0, .17, .08], .17 + .04 * rng.random(), C["curl"] if k % 3 else "#A97C26")
    put("head", (0, .1, -.05), .68, C["skin"]); put("head", (0, -.27, .1), .46, C["skin"])
    for k, q in enumerate(((0, -.02, .66), (0, -.1, .74))):
        put("head", q, .1 + .03 * k, "#CC8A5E")
    for s in "LR":
        put("eye" + s, (0, 0, 0), .25, C["white"]); put("pupil" + s, (0, 0, 0), .11, C["ink"])
        for k in range(110):                                 # the upper half of a ball, just wider than the eye
            y, a = k / 110, k * 2.399; g = math.sqrt(1 - y * y); put("lid" + s, (.24 * g * math.cos(a), .24 * y + .03, .24 * g * math.sin(a)), .05, "#C98A5C")
        for u in np.linspace(-1, 1, 9):
            put("brow" + s, (u * .23, .05 * (1 - u * u), 0), .065 * (1 - .35 * abs(u)), C["root"])
    for u in np.linspace(-1, 1, 15):
        put("smirk", (u * .24, .1 * u * u + .07 * u, -.05 * u * u), .02 * (1.2 - .5 * abs(u)), C["ink"])
    for v in np.linspace(-1.2, .3, 8):                       # belly to shoulders
        for u in np.linspace(-1, 1, 9):
            belly = .1 * math.exp(-((v + .4) / .5) ** 2)
            put("torso", (u * (.5 + .03 * v), v, belly * (1 - u * u)), .45, C["cuff"] if abs(abs(u) - .5) < .1 else C["shirt"])
    for u in (-1, 1):
        put("torso", (u * .72, .42, 0), .3, C["shirt"])
        for k in range(4):
            put("torso", (u * (.08 + .09 * k), .66 + .03 * k, .36 - .07 * k), .1, C["cuff"])
    for k in range(4):
        put("torso", (0, .75 + .1 * k, 0), .26, C["skin"])
    for v in (.35, .02, -.32):
        put("torso", (0, v, .47 + .08 * (v < .2)), .05, C["coral"])
    for n in ("sleeveA", "sleeveP"):                          # -Z = the elbow
        for u in np.linspace(.5, -.5, 11):
            put(n, (0, 0, u * f["long"][n]), .3 if u > -.12 else .17, C["shirt"] if u > 0 else C["cuff"] if u > -.12 else C["skin"])
    for n in ("foreA", "foreP"):
        for u in np.linspace(-.5, .5, 9):
            put(n, (0, 0, u * f["long"][n]), .17, C["skin"])
    for n, tips, left in (("handA", f["a"], False), ("handP", f["b"], True)):
        M = hand_rig.fk({b: [math.degrees(0) + x for x in v] for b, v in tips.items()}, left)
        m = A([-1, 1, 1]) if left else 1
        seg = [(b, hand_rig.HEAD[b] * m, hand_rig.TAIL[b] * m, .105) for b in hand_rig.NAMES if b[-1] in "123"]
        seg += [("Palm", A([x, 0, -.12]) * m, A([x * 1.1, 0, -.45]) * m, .15) for x in (-.15, 0, .15)]
        for b, p, q, r in seg:
            for u in np.linspace(0, 1, 5):
                put(n, (M[b] @ [*(p + (q - p) * u), 1])[:3], r, C["glove"])
        for a in np.arange(10) * math.pi / 5:
            put(n, (math.cos(a) * .2, math.sin(a) * .18, .2), .1, C["cuff"])
    return out


class View:
    def __init__(s, eye, look, size, zoom, ortho=False):
        s.eye, f = A(eye, float), A(look, float) - eye
        s.dist = np.linalg.norm(f)
        s.f = f / s.dist; r = np.cross(s.f, [0, 1, 0]); s.r = r / np.linalg.norm(r); s.u = np.cross(s.r, s.f)
        s.size, s.zoom, s.ortho = size, zoom, ortho

    def __call__(s, p):
        d = A(p) - s.eye; z = d @ s.f; k = s.zoom * (1 if s.ortho else s.dist / z)
        return s.size[0] / 2 + d @ s.r * k, s.size[1] / 2 - d @ s.u * k, z, k


def mixed(h, to, k):
    a, b = ([int(x[i:i + 2], 16) for i in (1, 3, 5)] for x in (h, to))
    return tuple(round(p + (q - p) * k) for p, q in zip(a, b))


def paint(d, view, items, off=(0, 0)):
    for at, r, c, _ in sorted(items, key=lambda b: -view(b[0])[2]):
        x, y, _, k = view(at); x += off[0]; y += off[1]; r *= k
        d.ellipse((x - r - 1.6, y - r - 1.6, x + r + 1.6, y + r + 1.6), fill=mixed(c, INK, .55))
        d.ellipse((x - r, y - r, x + r, y + r), fill=mixed(c, INK, .12))
        d.ellipse((x - r * .75, y - r * .85, x + r * .55, y + r * .45), fill=mixed(c, "#FFFFFF", .06))


def scene(view, size):
    im = Image.new("RGB", size, "#6E5338"); d = ImageDraw.Draw(im)
    q = lambda *ps: [view(p)[:2] for p in ps]
    d.polygon(q((-12, 5, 4.3), (2.9, 5, 4.3), (2.9, 5, 6.1), (-12, 5, 6.1)), fill="#EFE6D2")
    d.polygon(q((-12, 5, 6.1), (2.9, 5, 6.1), (2.9, 4.5, 6.1), (-12, 4.5, 6.1)), fill="#D9685C")
    d.polygon(q((-12, 4.5, 6), (5, 4.5, 6), (5, 0, 6), (-12, 0, 6)), fill="#5A41A8")
    d.polygon(q((3.2, 4.5, 4.5), (6, 4.5, 4.5), (6, 14, 4.5), (3.2, 14, 4.5)), fill="#CFC7B4")
    return im, d


def crate(d, view):
    for x in (-2.55, -.95):
        q = lambda *ps: [view(p)[:2] for p in ps]
        d.polygon(q((x + .72, 5, 5.75), (x + .72, 7.4, 5.75), (x + .72, 7.4, 4.55), (x + .72, 5, 4.55)), fill="#7F93B0")
        d.polygon(q((x - .72, 5, 5.75), (x + .72, 5, 5.75), (x + .72, 7.4, 5.75), (x - .72, 7.4, 5.75)), fill="#9FB4D0", outline=INK)


def main():
    F = lambda n, b=1: ImageFont.truetype("segoeuib.ttf" if b else "segoeui.ttf", n)
    want = "local WANT = {%s}\n" % ",".join(k[1].replace("'", '"') for k in KEYS)
    poses = luau_body.dump(want + LUA, ["SupplyTruck"])[0]
    W, H = 2040, 1960
    im = Image.new("RGB", (W, H), PAPER); d = ImageDraw.Draw(im)
    d.text((30, 20), "FRINGE, leaning on the counter", INK, F(40)); d.text((30, 74), "Smug, unhurried, in love with his own hands: a person in a bowling shirt, under a heap of curls. Blockout from src/shared/Fringe.luau, before the mesh.", GREY, F(22, 0))
    for i, (n, h, m, use) in enumerate(PAL):
        y = 130 + i * 62
        d.rounded_rectangle((30, y, 100, y + 50), 8, fill=h, outline=INK, width=2); g = round(np.dot([int(h[k:k + 2], 16) for k in (1, 3, 5)], (.299, .587, .114)))
        d.rounded_rectangle((104, y, 134, y + 50), 8, fill=(g, g, g)); d.text((146, y), "%s  %s" % (n, h), INK, F(20)); d.text((146, y + 25), "%s: %s" % (m, use), GREY, F(16, 0))
    # exploded: the same parts, pulled away from the middle
    first = balls(poses[4])
    pull = dict(hair=(0, 1.2, 0), head=(0, 0, 0), eyeL=(-1.9, .6, .6), pupilL=(-2.6, .6, 1), lidL=(-1.9, 1.5, .4), browL=(-1.9, 2.3, 0), eyeR=(1.5, .6, .6), pupilR=(2.2, .6, 1), lidR=(1.5, 1.5, .4), browR=(1.5, 2.3, 0), smirk=(2.4, -.5, .5),
                torso=(0, -.7, -1), sleeveA=(-1.3, -.8, -.6), sleeveP=(1.1, -.8, -.6), foreA=(-2.0, -1.9, 0), foreP=(1.5, -1.9, 0), handA=(-2.6, -.2, 1), handP=(2.5, -1.2, 1))
    v = View((1.9 + 3, 7.6, 16), (1.9, 6.6, 4.8), (0, 0), 74, True); O = (900, 420)
    marks = {}
    for at, r, c, n in first: marks.setdefault(n, []).append(at)
    for n, ps in marks.items():
        a = v(np.mean(ps, 0)); b = v(np.mean(ps, 0) + pull[n]); d.line((a[0] + O[0], a[1] + O[1], b[0] + O[0], b[1] + O[1]), fill="#B8B0C8", width=2)
    paint(d, v, [(at + A(pull[n]), r, c, n) for at, r, c, n in first], O)
    for n, ps in marks.items():
        if n[:5] == "pupil": continue
        b = v(np.mean(ps, 0) + pull[n]); d.text((b[0] + O[0], b[1] + O[1] + (62 if n in ("hair", "torso", "handA", "handP") else 28)), n, INK, F(17), anchor="mm", stroke_width=3, stroke_fill=PAPER)
    d.multiline_text((620, 690), "Root > torso > sleeve (ball joint, shoulder) > fore (elbow, planted on the counter) > hand\n(wrist; 3 joints a finger).  Root > head > hair, eyes, lids (hinge left to right through the eye),\nbrows, smirk.  sleeve and fore stretch along their length.", GREY, F(16, 0))
    # views
    for i, (cap, e) in enumerate((("front", (0, 0, 1)), ("his right side", (-1, 0, .001)), ("back", (0, 0, -1)), ("three-quarter", (-.7, .25, .8)))):
        o = (1330 + i % 2 * 345, 130 + i // 2 * 300)
        im.paste("#EFEAF6", (o[0], o[1], o[0] + 335, o[1] + 270)); look = A([1.85, 6.6, 4.8])
        w = View(look + A(e) * 10, look, (335, 270), 62, True); tile = Image.new("RGB", (335, 270), "#EFEAF6"); t = ImageDraw.Draw(tile)
        y = w((1.85, 5, 4.8))[1]; t.line((0, y, 335, y), fill="#B8B0C8", width=3); paint(t, w, first); im.paste(tile, o[:2]); d.text((o[0] + 6, o[1] + 270), cap, INK, F(17))
    # key poses, from the shop's own camera
    eye, look = A([-3.4, 7.35, 13.1]), A([1.0, 6.5, 5])
    for i, (cap, _, why) in enumerate(KEYS):
        x, y = 30 + i % 4 * 502, 790 + i // 4 * 575
        w = View(eye, look, (490, 490), 100); tile, t = scene(w, (490, 490)); all_ = balls(poses[i])
        behind = [b for b in all_ if b[0][2] < 4.6]; paint(t, w, behind)
        if i == 7: t2 = w; q = lambda *ps: [t2(p)[:2] for p in ps]; t.polygon(q((-12, 5, 4.3), (2.9, 5, 4.3), (2.9, 5, 6.1), (-12, 5, 6.1)), fill="#EFE6D2"); t.polygon(q((-12, 5, 6.1), (2.9, 5, 6.1), (2.9, 4.5, 6.1), (-12, 4.5, 6.1)), fill="#D9685C"); t.polygon(q((-12, 4.5, 6), (5, 4.5, 6), (5, 0, 6), (-12, 0, 6)), fill="#5A41A8")
        crate(t, w); paint(t, w, [b for b in all_ if b[0][2] >= 4.6]); im.paste(tile, (x, y)); d.rectangle((x, y, x + 490, y + 490), outline=INK, width=3)
        d.text((x + 4, y + 496), cap, INK, F(23)); d.text((x + 4, y + 526), why, GREY, F(18, 0))
    out = HERE / "10_fringe_sheet.png"; im.save(out, optimize=True); print(out)


if __name__ == "__main__":
    main()
