"""Storyboard of the supply truck's arrival and shop (design/TRUCK.md): design/art/truck/storyboard.png

    python tools/blender/render_truck_board.py

The truck is a blockout with the sizes agreed for Shared.meshes.SupplyTruck. Cameras, times and motion are the numbers of design/TRUCK.md, so a
shot that does not work here does not work in the game. Prints how wide a goods place is on each screen and fails if one is too small to tap.
"""
import base64, json, math, os, re, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
OUT = os.path.join(HERE, "_out", "truck_board")
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
A = np.array

# ---- the numbers of design/TRUCK.md ----
STOP = A([2, -0.35, -35.5]); START_X = -70.0
STOP_T, BRAKE = 3.3, 1.6            # seconds: standing still, length of the braking
KNOCK, ROLL, ROLLED, GOODS, SETTLE, OPEN = 4.0, 4.5, 5.5, 5.3, 5.5, 6.4
SHUT = dict(count=10, pitch=0.46, radius=0.75, top=9.65, bottom=5.05, x=-2.0, z=4.62)
SLOTS = [(-2 + (i - 2.5) * 1.75, 4.4, 5.05) for i in range(6)]
SHOTS = {"A": ((9, 5, -24), (-9, 3.5, -42), 42), "B": ((19, 2.2, -27), (9, 4.6, -35), 42), "C": ((0, 6.0, -22.4), (0, 6.7, -31), 48)}
EYE, LOOK, NEED_W, NEED_H = (0, 7.0, -22.4), (0, 5.1, -31), 13.2, 7.0


def browse_fov(aspect):
    d = 7.9
    return math.degrees(2 * math.atan(max(NEED_H, NEED_W / aspect) / 2 / d))


def drive(t):
    v = (STOP[0] - START_X) / (STOP_T - BRAKE / 2)
    if t < STOP_T - BRAKE: return START_X + v * t
    left = max(0, STOP_T - t)
    return STOP[0] - v * left * left / (2 * BRAKE)


def slat(i, k):
    S = SHUT; h = S["bottom"] + (i + 1) * S["pitch"] + k * S["count"] * S["pitch"]
    if h <= S["top"]: return h, S["z"], 0.0
    a = (h - S["top"]) / S["radius"]
    return S["top"] + S["radius"] * math.sin(a), S["z"] - S["radius"] * (1 - math.cos(a)), -a


# ---- blockout ----
lin = lambda h: (A([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255) ** 2.2
VIOLET, CREAM, CORAL, INK, BRASS, STEEL = "#8a6ae0", "#fbf1dc", "#ee7160", "#2a2140", "#e2b04a", "#aeb4c6"


def box(size, at, color, R=np.eye(3), glow=0):
    V = A([[(-.5, .5)[i >> a & 1] for a in range(3)] for i in range(8)]) * size
    T = A([(0, 2, 1), (1, 2, 3), (4, 5, 6), (5, 7, 6), (0, 1, 4), (1, 5, 4), (2, 6, 3), (3, 6, 7), (0, 4, 2), (2, 4, 6), (1, 3, 5), (3, 7, 5)])
    V = V[T.ravel()] @ R.T + at
    return V, np.arange(36).reshape(-1, 3), np.tile(np.r_[lin(color), 1 + glow], (36, 1))


def cyl(r, h, at, color, R=np.eye(3), n=28, glow=0):
    """Round, along its own z."""
    a = np.arange(n) * 2 * np.pi / n; ring = np.stack([np.cos(a) * r, np.sin(a) * r], 1)
    V, T = [], []
    for i in range(n):
        p, q = ring[i], ring[(i + 1) % n]; b = len(V)
        V += [(*p, -h / 2), (*q, -h / 2), (*q, h / 2), (*p, h / 2), (0, 0, h / 2), (*p, h / 2), (*q, h / 2), (0, 0, -h / 2), (*q, -h / 2), (*p, -h / 2)]
        T += [(b, b + 1, b + 2), (b, b + 2, b + 3), (b + 4, b + 5, b + 6), (b + 7, b + 8, b + 9)]
    return A(V) @ R.T + at, A(T), np.tile(np.r_[lin(color), 1 + glow], (len(V), 1))


def ball(r, at, color, glow=0):
    u, v = np.meshgrid(np.linspace(0, 2 * np.pi, 25), np.linspace(0, np.pi, 13), indexing="ij")
    V = np.stack([np.cos(u) * np.sin(v), np.cos(v), np.sin(u) * np.sin(v)], -1).reshape(-1, 3)
    T = [t for i in range(24) for j in range(12) for a in (i * 13 + j,) for t in ((a, a + 14, a + 13), (a, a + 1, a + 14))]
    return V * r + at, A(T), np.tile(np.r_[lin(color), 1 + glow], (len(V), 1)), V


def rx(a): c, s = math.cos(a), math.sin(a); return A([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = math.cos(a), math.sin(a); return A([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): c, s = math.cos(a), math.sin(a); return A([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def mesh(name):
    """One of the game's own meshes, read back."""
    s = open(os.path.join(ROOT, "src", "shared", "meshes", name + ".luau"), encoding="utf8").read()
    n, t = (int(re.search(r"\b%s = (\d+)" % k, s)[1]) for k in "nt")
    lo, hi = (A([float(x) for x in re.search(k + r" = \{([^}]*)\}", s)[1].split(",")]) for k in ("lo", "hi"))
    cols = re.findall(r"#[0-9a-f]{6}", re.search(r"colors = \{([^}]*)\}", s)[1])
    b = base64.b64decode("".join(re.findall(r'"([^"]*)"', re.search(r"data = \{(.*)\}", s)[1])))
    P = np.frombuffer(b, "<u2", 3 * n).reshape(-1, 3) / 65535 * (hi - lo) + lo
    c = np.frombuffer(b, np.uint8, n, 12 * n); T = np.frombuffer(b, "<u2", 3 * t, 22 * n).reshape(-1, 3)
    return P, T.astype(int), np.c_[A([lin(h) for h in cols])[c], np.ones(n)]


def street():
    o = [box((190, 1, 8.6), (-30, -.5, -25.3), "#bcb8b2"), box((190, 1, .7), (-30, -.48, -29.9), "#dedad0"), box((190, 1, 26), (-30, -.85, -43.2), "#54545f")]
    o += [box((.08, .02, 8.6), (x, .005, -25.3), "#96928e") for x in range(-100, 40, 6)]
    o += [box((5, .02, .5), (x, -.34, -43.2), "#d8d2c0") for x in range(-110, 60, 11)]
    o += [box((190, 1, 7), (-30, -.4, -59.6), "#a8a4a0")]
    for i, (w, h, c) in enumerate(((22, 19, "#b07868"), (18, 14, "#8490a8"), (24, 22, "#c8b088"), (17, 16, "#7a9a88"), (21, 20, "#a87890"), (19, 15, "#c09070"), (23, 21, "#7c86a4"), (20, 17, "#b89c78"))):
        x = 40 - i * 21
        o += [box((w, h, 4), (x, h / 2, -64), c), box((w + 1, .8, 4.6), (x, h, -64), "#5a4c60")]
        o += [box((3, 3.6, .2), (x + dx, y, -61.9), "#ffe2a0", glow=.8) for dx in (-5, 0, 5) for y in (5, 11) if y < h - 3]
    o.append(box((4, 26, 44), (-126, 13, -46), "#8a7c90"))
    return o


def truck(t, k, wig, bob):
    """The truck at its origin: k = shutter open 0..1, bob = its body's nod in radians."""
    o = []; b = lambda s, a, c, **q: o.append(box(s, a, c, **q))
    x0, x1, wl, wr, lo, hi, z = -11, 5.6, -7.6, 3.6, 4.4, 10.4, 4.5
    b((16.6, 3.9, 9), (-2.7, 3.0, 0), VIOLET); b((16.6, .5, 9.12), (-2.7, 4.75, 0), CORAL)          # skirt, belt
    b((16.6, .7, 9.3), (-2.7, 12.0, 0), VIOLET); b((16.6, 7.3, .3), (-2.7, 8.3, -4.35), CREAM)       # roof, back wall
    b((.3, 7.3, 9), (x0 + .15, 8.3, 0), CREAM); b((.3, 7.3, 9), (x1 - .15, 8.3, 0), CREAM)
    b((wl - x0, 7.3, .3), ((wl + x0) / 2, 8.3, 4.35), CREAM); b((x1 - wr, 7.3, .3), ((x1 + wr) / 2, 8.3, 4.35), CREAM); b((wr - wl, 1.3, .3), (-2, 11.1, 4.35), CREAM)
    b((wr - wl, .1, 7), (-2, 4.5, .6), "#7a5230"); b((wr - wl, 6, .1), (-2, 7.4, -1.6), "#ffd894" if k > .12 else "#4a3a30", glow=.75 * min(1, max(0, k * 1.6 - .1)))
    for y in (6.9, 9.0): b((wr - wl - .6, .16, 1.1), (-2, y, -1.0), "#9a6a40")
    for i in range(9): b((.75, .95 + .3 * (i % 3), .7), (-6.6 + i * 1.15, 7.5 + .15 * (i % 3), -1.0), ("#e07060", "#58b0a8", "#f2c050", "#9a80e0")[i % 4])
    b((6, 5.0, 8.7), (8, 3.5, 0), VIOLET); b((4.6, 4.6, 8.5), (7.4, 8.2, 0), VIOLET); b((.2, 3, 7.2), (9.75, 8.0, 0), "#26304e"); b((2.8, 2.7, .1), (7.6, 8.1, 4.3), "#26304e")   # cab
    for s in (-1, 1):
        o.append(cyl(1.0, .5, (11.05, 4.6, s * 2.8), CREAM, ry(math.pi / 2))); o.append(cyl(.72, .6, (11.08, 4.6, s * 2.8), "#fff2c0", ry(math.pi / 2), glow=1.2))
        b((.5, .35, 2.4), (11.0, 5.9, s * 2.8), CORAL, R=rx(-s * .18))
        for n, (y, zz, r) in enumerate(((2.75, .7, .75), (2.6, 1.7, .62), (2.75, 2.6, .45), (3.05, 3.3, .3))): o.append(ball(r, (11.1, y, s * zz), "#3a2446"))      # the moustache
    b((.6, .7, 9), (11.1, 1.35, 0), STEEL)
    for i in range(16): b((.42, 1.2, .3), (-6.5 + i * .6, 13.7, 3.4), CORAL)                         # the comb on the roof
    b((10.2, .9, .4), (-2, 12.8, 3.4), CORAL)
    for i in range(8): b((1.4, .12, 1.7), (-2 + (i - 3.5) * 1.4, 10.55, 5.25), (CORAL, CREAM)[i % 2], R=rx(.42))
    out = min(1, max(0, (k - .75) / .25)); b((11.4, .28, 1.3), (-2, 4.26, 4.35 + .95 * out), "#b07a48"); b((11.4, .5, .12), (-2, 4.2, 5.0 + .95 * out), CORAL)
    for i in range(SHUT["count"]):
        y, zz, a = slat(i, k); R = rx(a); b((11.0, .44, .1), A([-2, y, zz]) + R @ A([0, -.23, 0]), "#c4cad8" if i % 2 else "#aab0c2", R=R)
    y, zz, a = slat(-1, k); b((11.1, .26, .22), A([-2, y + .1, zz]), "#6a7088")
    V = [(P @ rz(bob).T, *r) for P, *r in o] if bob else o
    for x in (-7.2, 7.2):
        for s in (-1, 1):
            R = rz(-t); V.append(cyl(1.55, 1.1, (x, 1.55, s * 4.0), "#2c2838", R)); V.append(cyl(.8, 1.2, (x, 1.55, s * 4.02), CREAM, R))
            V += [box((.34, 1.5, .1), (x, 1.55, s * 4.64), CORAL, R=R @ rz(j * math.pi / 2.5)) for j in range(5)]
    if wig is not None:                                                                                # Fringe
        P, T, C = mesh("Wig_curly"); at = A([-2, 5.9 + wig, 1.2])
        V.append(((P * A([1.05, 1.05, 1.05])) @ ry(math.pi).T + at, T, C)); V.append(ball(.95, at + A([0, 0, 0]), "#3a2230"))
        for s in (-1, 1): V.append(ball(.36, at + A([s * .42, .0, 1.02]), "#ffffff", glow=.4)); V.append(ball(.17, at + A([s * .42 - .05, -.04, 1.33]), INK))
    return V


def panels():
    """name -> (caption lines, aspect w/h, camera, truck x, shutter, seller, goods 0..1, ui)"""
    c = lambda s: SHOTS[s]
    fit = lambda a: (EYE, LOOK, browse_fov(a))
    W = 16 / 9
    return [
        ("1  0.0 to 2.2 s  THE CORNER", "The card lifts off. Horn: toot-toot. The truck comes down the street.", W, c("A"), 1.55, 0, None, 0, "skip"),
        ("2  2.2 to 3.7 s  THE FACE", "Low, by the kerb. It brakes at us, the nose dips, air hisses.", W, c("B"), 2.85, 0, None, 0, "skip"),
        ("3  3.7 to 4.5 s  KNOCK, KNOCK", "Cut to the shut window. Two knocks from inside rattle the slats.", W, c("C"), 4.1, 0, None, 0, "skip"),
        ("4  4.5 to 5.5 s  THE SHUTTER", "It sticks at a quarter, then rattles up round the drum. Light spills out.", W, c("C"), 5.0, .5, None, 0, "skip"),
        ("5  5.3 to 6.4 s  THE GOODS", "They hop onto the counter left to right. Fringe pops up. The camera moves in.", W, "mix", 5.75, 1, .1, .55, "skip"),
        ("6  6.4 s on  OPEN (computer, 16:9)", "Prices hang on the counter. The first thing you can afford is already picked.", W, fit(W), 7, 1, .45, 1, "shop"),
        ("7  The same on a phone, 19.5:9", "One big tap target for each thing, one BUY key, NEXT DAY under the right thumb.", 19.5 / 9, fit(19.5 / 9), 7, 1, .45, 1, "phone"),
        ("8  The same on a tablet, 4:3", "The view widens until all six fit. Nothing is ever cut off.", 4 / 3, fit(4 / 3), 7, 1, .45, 1, "shop"),
    ]


ART = ["scissors", "wash", "chair", "cape", "plant", "chair"]
PRICE = ["$65", "DAY 4", "$110", "$70", "$45", "$140"]
H = 540


def goods(k, x):
    """Pictures on little crates: crates (solid), cards (png, corners)."""
    solid, cards = [], []
    for i, s in enumerate(SLOTS):
        a = min(1, max(0, k * 2.4 - i * .22)); hop = math.sin(a * math.pi) * .7
        if a <= 0: continue
        p = A(s) + STOP + A([x - STOP[0], hop + (.35 if i == 0 and k == 1 else 0), 0]); g = .4 + .6 * a
        solid += [box(A([1.5, .5, .8]) * g, p + A([0, .25 * g, 0]), "#a8713c"), box(A([1.56, .12, .86]) * g, p + A([0, .44 * g, 0]), "#c98d52")]
        solid.append(box(A([1.56, 1.42, .06]) * g, p + A([0, 1.2 * g, .1]), INK if i else "#ffb020", glow=0 if i else .6))
        c, w, h = p + A([0, 1.2 * g, .15]), .72 * g, .65 * g
        cards.append((os.path.join(OUT, "pic_%s.png" % ART[i]), [c + A([-w, h, 0]), c + A([w, h, 0]), c + A([w, -h, 0]), c + A([-w, -h, 0])]))
    return solid, cards


def render():
    import meshkit as mk
    for n, (_, _, aspect, cam, t, k, wig, gk, _) in enumerate(panels()):
        if cam == "mix":
            e = .35; (p, l, f), g = SHOTS["C"], (EYE, LOOK, browse_fov(aspect)); cam = (A(p) * (1 - e) + A(g[0]) * e, A(l) * (1 - e) + A(g[1]) * e, f * (1 - e) + g[2] * e)
        x = drive(t); nod = -.03 if STOP_T - BRAKE < t < STOP_T else 0
        solid, cards = goods(gk, x)
        objs = street() + solid + [(o[0] + A([x, STOP[1], STOP[2]]), *o[1:]) for o in truck((x - STOP[0]) / 1.55, k, wig, nod)]
        if k:   # the lamp inside: a floor of light on the pavement
            objs.append(box((11, .02, 4.5), (0, .02, -27.4), "#ffe2a8", glow=.25 * k))
        mk.bl_render(objs, os.path.join(OUT, "p%d" % n), [("x", tuple(cam[0]), tuple(cam[1]), 1, cam[2])], size=(round(H * aspect), H), art=cards)


def seen(p, aspect):
    f = A(LOOK, float) - EYE; f /= np.linalg.norm(f); r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f)
    d = A(p, float) - EYE; s = 1 / math.tan(math.radians(browse_fov(aspect)) / 2)
    return .5 + d @ r / (d @ f) * s / aspect / 2, .5 - d @ u / (d @ f) * s / 2


def check():
    for name, w, h in (("small phone", 667, 375), ("phone", 844, 390), ("tablet", 1024, 768), ("laptop", 1366, 768)):
        ends = [seen(A(s) + STOP + A([dx, 0, .4]), w / h)[0] * w for s in (SLOTS[0], SLOTS[5]) for dx in (-.875, .875)]
        wide = ends[1] - ends[0]
        print("%-12s fov %.1f  a place is %.0f px wide, the row runs from %.0f to %.0f of %d" % (name, browse_fov(w / h), wide, ends[0], ends[3], w))
        assert wide >= 48 and ends[0] > 0 and ends[3] < w, name


def ui(d, w, kind, F, aspect):
    P = lambda size, bold=1: F(size, bold)
    def key(x, y, a, b, text, fill, color="white", size=22):
        d.rounded_rectangle((x + 2, y + 5, x + a + 2, y + b + 5), 14, fill=INK); d.rounded_rectangle((x, y, x + a, y + b), 14, fill=fill, outline=INK, width=4)
        d.text((x + a / 2, y + b / 2), text, font=P(size), fill=color, anchor="mm")
    if kind == "skip":
        key(w - 190, H - 88, 130, 46, "SKIP", "#3b3350", size=19); return
    for i, s in enumerate(SLOTS):
        x, y = seen(A(s) + STOP + A([0, -.42, .85]), aspect); x, y = x * w, y * H; late, poor = i == 1, i in (2, 5)
        a, b = (76, 32); fill = "#e6dcc4" if late else "#cbc6d8" if poor else "#df5a6a"
        d.rounded_rectangle((x - a / 2, y - b / 2, x + a / 2, y + b / 2), 7, fill=fill, outline="#ffb020" if i == 0 else INK, width=4 if i == 0 else 3)
        d.text((x, y), PRICE[i], font=P(18), fill=INK if late or poor else "white", anchor="mm")
    d.text((28, 20), "$95", font=P(40), fill="#7df0d0", stroke_width=4, stroke_fill=INK)
    top = (w / 2 - 190, 16, w / 2 + 190, 58); d.rounded_rectangle(top, 18, fill="white", outline=INK, width=4)
    d.text((w / 2, 37), "I'm Fringe. It's all clean. Mostly.", font=P(20), fill=INK, anchor="mm")
    key(24, H - 84, 104, 58, "BACK", "#f7f2e6", INK, 19)
    key(w - 214, H - 90, 190, 66, "NEXT DAY", "#9a78ff", INK, 23)
    x0, x1 = 148, w - 236; d.rounded_rectangle((x0, H - 98, x1, H - 18), 12, fill="#f7f4ec", outline=INK, width=4)
    d.text((x0 + 16, H - 90), "Kitchen Scissors", font=P(22), fill=INK); d.text((x0 + 16, H - 56), "Faster cuts", font=P(18, 0), fill="#17806f")
    key(x1 - 132, H - 88, 118, 56, "BUY $65", "#df5a6a", size=20)


def main():
    from PIL import Image, ImageDraw, ImageFont
    os.makedirs(OUT, exist_ok=True); check()
    src = Image.open(os.path.join(ROOT, "design", "png", "14_truck.png")).convert("RGB")
    for n, x in (("scissors", 118), ("wash", 353), ("chair", 587), ("cape", 821), ("plant", 1055)):
        src.crop((x + 1, 199, x + 188, 368)).save(os.path.join(OUT, "pic_%s.png" % n))
    r = subprocess.run([BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__)], capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stdout[-2500:] + r.stderr[-2500:])
    F = lambda size, bold=1: ImageFont.truetype("arialbd.ttf" if bold else "arial.ttf", size)
    W, gap, head = 960, 28, 78
    P = panels(); im = Image.new("RGB", (2 * W + 3 * gap, 4 * (H + head + gap) + 150), "#f7f3ea"); d = ImageDraw.Draw(im)
    d.text((gap, 26), "THE SUPPLY TRUCK: storyboard", font=F(46), fill=INK)
    d.text((gap, 86), "First visit in full, 6.4 s. Later visits: one shot, 2.0 s. Skip any time. Blockout truck; the cameras and times are those of design/TRUCK.md.", font=F(24, 0), fill="#5a5068")
    for i, (cap, line, aspect, *_, kind) in enumerate(P):
        p = Image.open(os.path.join(OUT, "p%d_x.png" % i)).convert("RGB"); ui(ImageDraw.Draw(p), p.width, kind, F, aspect)
        if p.width > W: p = p.resize((W, round(p.height * W / p.width)), Image.LANCZOS)
        x, y = gap + i % 2 * (W + gap), 140 + i // 2 * (H + head + gap)
        d.text((x, y), cap, font=F(25), fill=INK); d.text((x, y + 33), line, font=F(21, 0), fill="#5a5068")
        q = (x + (W - p.width) // 2, y + head - 8); im.paste(p, q); d.rectangle((q[0], q[1], q[0] + p.width - 1, q[1] + p.height - 1), outline=INK, width=4)
    dst = os.path.join(ROOT, "design", "art", "truck", "storyboard.png"); im.save(dst); print("wrote", dst, im.size)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        render()
