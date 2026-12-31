"""Design sheet of the lucky cat, drawn before the mesh: python design/art/lucky_cat/sheet.py -> 01_palette, 02_turnaround, 03_exploded .png
Shapes and brush lines come from tools/blender/lucky_cat.py (FORM, lines), so drawing and mesh cannot drift apart."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "blender"))
import lucky_cat as cat

SS = 2
INK, PAPER, GUIDE = "#2A2140", "#FFF8EA", "#C9B9A0"
SHADE = {"dump": "#BDB59E", "clean": "#D9D2CC", "luxury": "#9C742C"}
LOOKS = {k: {"fur": L["fur"], "shade": SHADE[k], **L} for k, L in cat.LOOKS.items()}
NAMES = dict(fur="Fur glaze", shade="Fur in shade (baked)", ear="Inner ear", collar="Collar", bell="Bell", koban="Koban coin", mark="Koban stamp", paint="Eyes, mouth, whiskers, toes", nose="Nose", blush="Cheek blush")
font = lambda s, b=True: ImageFont.truetype("arialbd.ttf" if b else "arial.ttf", s * SS)


def axes(az, el):
    a, e = math.radians(az), math.radians(el)                 # az 0 = from the front (+Z), 90 = from its left (+X)
    to = np.array([math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)])
    right = np.array([math.cos(a), 0, -math.sin(a)])
    return np.array([right, np.cross(to, right), to])


def blobs(name, s=1):
    for b in cat.FORM[name]:
        yield b if s > 0 else cat.flip(b)


def outline(b, A):
    """Polygons (picture plane) that fill a blob."""
    kind, c, r = b
    t = np.linspace(0, 2 * math.pi, 48, endpoint=False)
    ring = np.c_[np.cos(t), np.sin(t)]
    if kind == "e":
        B = A[:2] * np.array(r)
        L = np.linalg.cholesky(B @ B.T + 1e-9 * np.eye(2))
        return [ring @ L.T + A[:2] @ np.array(c)]
    out = []
    if kind == "t":
        out, c, r = [np.array(c) @ A[:2].T], [*c, c[0]], [*r, r[0]]
    else:
        c, r = cat.bend(c, r)[:, :3], cat.bend(c, r)[:, 3]
    for p, q, a, d in zip(c, c[1:], r, r[1:]):
        for k in np.linspace(0, 1, 14):
            out.append(ring * (a + (d - a) * k) + A[:2] @ (np.array(p) * (1 - k) + np.array(q) * k))
    return out


GROUPS = [("tail", 1), ("torso", 1), ("haunch", 1), ("haunch", -1), ("foot", 1), ("foot", -1), ("arm_coin", 1), ("arm_up", 1), ("head", 1), ("ear", 1), ("ear", -1), ("paw_up", 1), ("paw_coin", 1)]
F, LINES = {}, {}
for kind in ("clean", "dump"):
    F[kind] = cat.skin(kind == "dump")
    LINES[kind] = cat.lines(F[kind])


def koban():
    t = np.linspace(0, 2 * math.pi, 40, endpoint=False)
    c, s = math.cos(-.16), math.sin(-.16)
    q = lambda k: np.array([(.105 + .16 * k * math.cos(a), .44 + .228 * k * math.sin(a) * c, .47 + .228 * k * math.sin(a) * s) for a in t])
    return q(1), q(.84)


def draw(D, org, scale, az, el, look, kind="clean", apart=None, back=PAPER):
    """One view. apart = {part key: offset} for the exploded view."""
    A, L = axes(az, el), LOOKS[look]
    px = lambda P: [(org[0] + x * scale, org[1] - y * scale) for x, y in np.atleast_2d(P)[:, :2]]
    grow = lambda poly, k: poly + (poly - poly.mean(0)) / np.maximum(np.linalg.norm(poly - poly.mean(0), axis=1, keepdims=True), 1e-9) * k
    off = lambda n, s: np.array((apart or {}).get((n, s), (0, 0, 0)), float)
    mid = lambda g: np.mean([np.mean(np.atleast_2d(b[1]), 0) for b in blobs(*g)], 0)
    order = sorted(GROUPS, key=lambda g: A[2] @ (mid(g) + off(*g)) + (0.0 if g[0] != "torso" else -.12))
    shapes = [(g, [p + A[:2] @ off(*g) for b in blobs(*g) for p in outline(b, A)] + ([p for b in blobs("muzzle") for p in [q + A[:2] @ off(*g) for q in outline(b, A)]] if g[0] == "head" and A[2][2] > -.2 else [])) for g in order]
    ink = 5 * SS / scale
    if apart is None:
        for g, polys in shapes:
            for p in polys:
                D.polygon(px(grow(p, ink)), fill=INK)
    for g, polys in shapes:
        for p in polys:
            D.polygon(px(grow(p, ink if apart is not None else ink * .28)), fill=INK if apart is not None else L["shade"])
        for p in polys:
            D.polygon(px(p), fill=L["shade"])
        for p in polys:
            c = p.mean(0)
            D.polygon(px(c + (p - c) * .93 + np.array([-.010, .016])), fill=L["fur"])
    def seen(P):
        """How squarely it faces the eye; 0 behind something."""
        n = cat.mk.normals_of(F[kind], P)
        free = np.min([F[kind](P + n * .02 + A[2] * k) for k in np.linspace(0, 1.4, 60)], 0) > -.004
        return (n @ A[2]) * free
    def path(P, ok, fill, width):
        """The visible stretches of a line, each drawn in one go."""
        run = []
        for q, v in [*zip(P, ok), (None, False)]:
            if v:
                run.append(q)
                continue
            if len(run) > 1:
                D.line(px(np.array(run) @ A[:2].T), fill=fill, width=max(2, int(width)), joint="curve")
            run = []
    if apart is not None:
        return px
    # ears' colour, blush
    for s in (1, -1):
        ear = [(s * x, min(y, 1.575) if kind == "dump" and s == 1 else y) for x, y in cat.EAR]
        blush = [(s * .285 + .085 * math.cos(t), 1.09 + .052 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
        for q, c in ((ear, "ear"), (blush, "blush")):
            P = cat.front(F[kind], q)
            if seen(P)[None].mean() > .1:
                D.polygon(px(P @ A[:2].T), fill=L[c])
    # collar
    ring = cat.around(cat.core(), [(a, .872 - .035 * math.cos(math.radians(a))) for a in np.linspace(-180, 180, 145)], (0, 0))
    ok = seen(ring + cat.mk.normals_of(cat.core(), ring) * .02) > .02
    for h, c in ((.04 + 2.5 * SS / scale, INK), (.04, L["collar"])):
        for i in np.where(ok[:-1] & ok[1:])[0]:
            q = ring[[i, i + 1, i + 1, i]] + np.array([(0, h, 0), (0, h, 0), (0, -h, 0), (0, -h, 0)])
            D.polygon(px(q @ A[:2].T), fill=c, outline=c)
    if A[2][2] > .1:
        o, i = koban()
        D.polygon(px(o @ A[:2].T), fill=L["koban"], outline=INK, width=3 * SS)
        D.polygon(px(i @ A[:2].T), outline=L["bell"] if look == "luxury" else L["mark"], width=2 * SS)
        for x0, y0, x1, y1 in cat.STAMP:
            D.line(px(np.array([(.105 + x0, .44 + y0, .49), (.105 + x1, .44 + y1, .49)]) @ A[:2].T), fill=L["mark"], width=int(.016 * scale))
    if A[2][2] > -.3:
        c = A[:2] @ np.array([0, .735, .36])
        t = np.linspace(0, 2 * math.pi, 40)
        ball = c + .088 * np.c_[np.cos(t), np.sin(t)]
        D.polygon(px(ball), fill=L["bell"], outline=INK, width=3 * SS)
        D.line(px([c + (0, -.01), c + (0, -.06)]), fill=INK, width=4 * SS)
        D.line(px([c + (-.085, .012), c + (.085, .012)]), fill=INK, width=2 * SS)
    # the paw goes over the coin again
    for g, polys in shapes:
        if g[0] == "paw_coin" and A[2][2] > .1:
            for p in polys: D.polygon(px(grow(p, ink * .5)), fill=INK)
            for p in polys: D.polygon(px(p), fill=L["fur"])
    for n, (P, w) in LINES[kind].items():
        Q = cat.bend(P, np.zeros(len(P)))[:, :3]
        path(Q, seen(Q) > .08, L["paint"], 2 * w * scale)
    if A[2][2] > .1:
        P = cat.front(F[kind], [(-.032, 1.112), (.032, 1.112), (0, 1.075)])
        D.polygon(px(P @ A[:2].T), fill=L["nose"], outline=L["nose"], width=4 * SS)
    if kind == "dump" and A[2][2] > .1:
        P = cat.front(F[kind], [(-.36, .36), (-.12, .61), (-.06, .56), (-.29, .32)])
        D.polygon(px(P @ A[:2].T), fill="#B2B2AC", outline="#8A8A84", width=2 * SS)
        q = A[:2] @ np.array([-.575, 1.10, .26])
        D.polygon(px(q + np.array([(-.115, -.06), (.115, -.06), (.115, .075), (-.115, .075)])), fill="#B2B2AC", outline=INK, width=2 * SS)
        path(cat.front(F[kind], [(.07, 1.49), (.095, 1.44), (.055, 1.40), (.10, 1.345), (.08, 1.30)]), [True] * 5, L["paint"], .012 * scale)
        t = A[:2] @ np.array([.425, 1.80, .04])
        a = np.linspace(0, 2 * math.pi, 60)
        D.polygon(px(t + .185 * np.c_[np.cos(a), np.sin(a)]), fill=back)
        a = np.linspace(math.radians(207), math.radians(262), 12)
        D.line(px(t + .185 * np.c_[np.cos(a), np.sin(a)]), fill="#C89E7C", width=int(.03 * scale))
        D.line(px(t + .17 * np.c_[np.cos(a), np.sin(a)]), fill=INK, width=4 * SS)
    return px


def page(w, h, title, note):
    im = Image.new("RGB", (w * SS, h * SS), PAPER)
    D = ImageDraw.Draw(im)
    D.text((36 * SS, 24 * SS), title, font=font(30), fill=INK)
    D.text((36 * SS, 64 * SS), note, font=font(16, False), fill=INK)
    return im, D


def save(im, name):
    im.resize((im.width // SS, im.height // SS), Image.LANCZOS).save(os.path.join(HERE, name), optimize=True)
    print(os.path.join(HERE, name))


def palette():
    im, D = page(1500, 1010, "LUCKY CAT  1 palette", "sRGB. Glazed china: warm white dominates, red collar supports, gold bell and koban are the focal accent. Right column = the same colour in greyscale.")
    for c, (look, L) in enumerate(LOOKS.items()):
        x = 36 + c * 488
        D.text((x * SS, 104 * SS), {"dump": "DUMP  chipped junk-shop china", "clean": "CLEAN  white glazed china", "luxury": "LUXURY  cast gold on a cushion"}[look], font=font(20), fill=INK)
        for i, (k, h) in enumerate(L.items()):
            y = 140 + i * 58
            D.rounded_rectangle([x * SS, y * SS, (x + 120) * SS, (y + 48) * SS], 8 * SS, fill=h, outline=INK, width=2 * SS)
            g = int(np.dot([int(h[j:j + 2], 16) for j in (1, 3, 5)], (.299, .587, .114)))
            D.rounded_rectangle([(x + 126) * SS, y * SS, (x + 160) * SS, (y + 48) * SS], 8 * SS, fill=(g, g, g), outline=INK, width=2 * SS)
            metal = "polished metal" if k in ("bell",) or (k == "koban" and look != "luxury") or (look == "luxury" and k in ("fur", "shade")) else "lacquer" if look == "luxury" and k == "koban" else "satin glaze" if k in ("fur", "shade") else "matte paint"
            D.text(((x + 172) * SS, (y + 3) * SS), k.upper() + "  " + h, font=font(16), fill=INK)
            D.text(((x + 172) * SS, (y + 25) * SS), NAMES[k] + ", " + metal, font=font(14, False), fill=INK)
        y = 140 + 10 * 58
        D.rounded_rectangle([x * SS, y * SS, (x + 460) * SS, 990 * SS], 10 * SS, fill=["#CDC3A0", "#D7AF82", "#EEEAE2"][c])
        draw(D, ((x + 230) * SS, 985 * SS), 128 * SS, 18, 8, look, "dump" if look == "dump" else "clean", back=["#CDC3A0", "#D7AF82", "#EEEAE2"][c])
    save(im, "01_palette.png")


def turnaround():
    S = 250
    im, D = page(1980, 1370, "LUCKY CAT  2 turnaround", "One scale, one ground line. 1.77 studs tall, footprint 1.32 x 1.1 (was 1.16 x 1.04). Raised paw is the cat's own right (-X). Grid lines every 0.5 stud.")
    def ground(y, x0, x1):
        for k in range(5):
            D.line([(x0 * SS, (y - k * S * .5) * SS), (x1 * SS, (y - k * S * .5) * SS)], fill=GUIDE if k else INK, width=(1 if k else 3) * SS)
    ground(630, 36, 1944); ground(1230, 36, 1944)
    for i, (n, az, el) in enumerate((("FRONT", 0, 0), ("3/4 LEFT", 40, 6), ("LEFT SIDE (coin)", 90, 0), ("BACK", 180, 0), ("RIGHT SIDE (raised paw)", -90, 0))):
        draw(D, ((220 + i * 385) * SS, 630 * SS), S * SS, az, el, "clean")
        D.text(((220 + i * 385) * SS, 650 * SS), n, font=font(17), fill=INK, anchor="ma")
    for i, (n, az, el, look) in enumerate((("3/4 RIGHT", -40, 6, "clean"), ("STYLIST'S VIEW (from above)", -20, 38, "clean"), ("BACK 3/4: tail curls to its left", 140, 12, "clean"), ("DUMP: chipped ear, tape, crack", 25, 6, "dump"), ("LUXURY: gold, red lacquer koban with jade", -25, 6, "luxury"))):
        if look == "luxury":
            D.rounded_rectangle([(220 + i * 385 - 165) * SS, 1204 * SS, (220 + i * 385 + 165) * SS, 1248 * SS], 22 * SS, fill="#AA1423", outline="#D4AA50", width=5 * SS)
        draw(D, ((220 + i * 385) * SS, (1230 - (22 if look == "luxury" else 52 if el > 20 else 0)) * SS), S * SS * (.94 if look == "luxury" else 1), az, el, look, "dump" if look == "dump" else "clean")
        D.text(((220 + i * 385) * SS, 1266 * SS), n, font=font(17), fill=INK, anchor="ma")
    D.text((36 * SS, 1318 * SS), "Silhouette rules: head wider than chest, one unbroken curve from ear to cheek, haunches bulge past the belly, no straight edge anywhere but the ground.", font=font(16, False), fill=INK)
    save(im, "02_turnaround.png")


def exploded():
    im, D = page(1700, 1240, "LUCKY CAT  3 exploded view", "Static prop: no pivots, nothing animates (its arm never moved in the game). Lines show which part sits in which seam. White = one blended skin; the rest is laid on it.")
    apart = {("head", 1): (0, .42, 0), ("ear", 1): (.16, .74, 0), ("ear", -1): (-.16, .74, 0), ("arm_up", 1): (-.52, .10, 0), ("paw_up", 1): (-.62, .36, 0), ("arm_coin", 1): (.66, .10, 0), ("paw_coin", 1): (.98, -.12, .1),
             ("haunch", 1): (.46, -.22, 0), ("haunch", -1): (-.46, -.22, 0), ("foot", 1): (.38, -.52, .1), ("foot", -1): (-.38, -.52, .1), ("tail", 1): (.80, -.42, -.2)}
    S, org = 330 * SS, (700 * SS, 1000 * SS)
    A = axes(22, 8)
    to = lambda p: (org[0] + (A[0] @ p) * S, org[1] - (A[1] @ p) * S)
    socket = {("head", 1): ((0, .92, .02), "head > torso   smooth joint 0.09, hidden by the collar"), ("ear", 1): ((.27, 1.42, .02), "ear > head   0.05, front hollowed, colour inlay"), ("ear", -1): ((-.27, 1.42, .02), None),
              ("arm_up", 1): ((-.28, .70, .07), "raised arm > shoulder   0.09"), ("paw_up", 1): ((-.57, 1.36, .28), "paw > wrist   0.05, folds forward, 2 toe lines"), ("arm_coin", 1): ((.28, .70, .07), "coin arm > shoulder   0.09"),
              ("paw_coin", 1): ((.42, .46, .36), "paw > wrist, over the koban's edge"), ("haunch", 1): ((.30, .28, .05), "haunch > torso   0.045"), ("haunch", -1): ((-.30, .28, .05), None), ("foot", 1): ((.25, .1, .2), "foot > haunch   0.05, 2 toe lines"), ("foot", -1): ((-.25, .1, .2), None),
              ("tail", 1): ((0, .13, -.33), "tail > back   0.05, curls left")}
    draw(D, org, S, 22, 8, "clean", apart=apart)
    for g, (p, label) in socket.items():
        p = np.array(p); q = p + np.array(apart[g])
        a, b = to(p), to(q)
        n = max(2, int(math.dist(a, b) / (14 * SS)))
        for k in range(0, n, 2):
            D.line([tuple(np.add(a, np.subtract(b, a) * k / n)), tuple(np.add(a, np.subtract(b, a) * (k + 1) / n))], fill="#D0453B", width=3 * SS)
        for c in (a, b):
            D.ellipse([c[0] - 6 * SS, c[1] - 6 * SS, c[0] + 6 * SS, c[1] + 6 * SS], fill="#D0453B", outline=PAPER, width=2 * SS)
        if label:
            t = {("head", 1): (930, 600), ("ear", 1): (940, 175), ("arm_up", 1): (36, 780), ("paw_up", 1): (36, 270), ("arm_coin", 1): (960, 690), ("paw_coin", 1): (1160, 830), ("haunch", 1): (1215, 960), ("foot", 1): (900, 1190), ("tail", 1): (1270, 1110)}[g]
            D.line([((t[0] + 90) * SS, (t[1] + (24 if t[1] < b[1] / SS else -4)) * SS) if t[0] < 100 else ((t[0] - 8) * SS, (t[1] + 9) * SS), b], fill=GUIDE, width=2 * SS)
            D.text((t[0] * SS, t[1] * SS), label, font=font(15), fill=INK)
    D.rounded_rectangle([1330 * SS, 100 * SS, 1670 * SS, 500 * SS], 14 * SS, outline=INK, width=3 * SS)
    draw(D, (1500 * SS, 440 * SS), 180 * SS, 22, 8, "clean")
    D.text((1500 * SS, 474 * SS), "ASSEMBLED, same angle", font=font(14), fill=INK, anchor="ma")
    y = 540
    D.text((1330 * SS, y * SS), "LAID ON THE SKIN (rigid)", font=font(16), fill=INK)
    for k, t in enumerate(("collar: flat band, 0.075 high, on the neck seam", "bell: ball, raised seam, loop, slot with round ends", "koban: oval 0.32 x 0.46, raised rim, stamped", "eyes, mouth, whiskers, toes: thin raised strokes", "nose, blush, inner ears: inlays that follow the skin", "DUMP: tape cuff on the raised arm, strip on the", "   belly, crack in the brow, bitten ear in raw clay", "LUXURY: cushion with piping and four tassels")):
        D.text((1330 * SS, (y + 28 + k * 24) * SS), t, font=font(14, False), fill=INK)
    save(im, "03_exploded.png")


palette(); turnaround(); exploded()
