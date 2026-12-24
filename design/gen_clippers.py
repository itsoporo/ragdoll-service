"""Sheets 14 and 15: the hair clippers. Run: python design/gen_clippers.py  (writes png/14_clippers_sides.png, png/15_clippers_exploded.png)
The measurements below are the design: tools/blender/build_clippers.py models the same numbers. Studs, tool space of Tools.luau:
the origin is the grip, the teeth point to -Z, +Y is up (against the palm). Drawn as blocks with ink lines, before any mesh."""
import math, os
import numpy as np

# body: z, half width, top, bottom. The top dips where the glove sits (z -0.2..0.25) and swells in front of it for the controls.
BODY = [(-.565, .150, .062, -.070), (-.52, .188, .105, -.098), (-.42, .205, .150, -.122), (-.29, .203, .163, -.140), (-.14, .182, .138, -.152),
        (.04, .168, .115, -.156), (.22, .170, .118, -.156), (.38, .184, .142, -.150), (.50, .172, .136, -.134), (.58, .130, .098, -.100), (.615, .075, .052, -.060)]
SEAM = -.045                                     # over this the teal shell, under it the dark tray
STRIPE = (.062, -.17, .49)                       # half width, z from, z to
SWITCH = (-.055, -.275, .095, .075)              # x, z, width, length of the sliding button; it sits in a dark slot
LIGHT = (.105, -.275, .036)                      # x, z, radius
BLADE = dict(half=.212, y=-.066, thick=.034, back=-.53, root=-.665, tip=-.795, teeth=7)      # fixed comb: the tool's tip point (0, -.05, -.72) is on it
CUTTER = dict(half=.165, y=-.034, thick=.030, back=-.55, root=-.675, tip=-.758, teeth=6)     # the blade that would slide on top
CORD = [(0, -.01, .61), (0, -.03, .74), (.03, -.08, .85), (.11, -.105, .90), (.19, -.105, .86)]
PLUG = (.19, -.105, .86, 40)                      # where the cord ends: a little plug, turned 40 degrees; it is plugged in nowhere
GUARD = dict(half=.232, band=(-.490, -.365), root=-.53, teeth=6)
DROP = [.030, .070, .115, .165, .215]            # how far the comb of guard #1..#5 hangs under the blade
REACH = [-.845, -.865, -.885, -.905, -.925]      # where its teeth end
DIGITS = [[(.25, .8), (.5, 1), (.5, 0)], [(.05, .8), (.3, 1), (.62, .8), (.55, .5), (.05, 0), (.65, 0)], [(.08, .86), (.32, 1), (.6, .8), (.34, .55), (.64, .28), (.34, 0), (.05, .14)],
          [(.5, 0), (.5, 1), (.05, .3), (.7, .3)], [(.6, 1), (.1, 1), (.1, .58), (.45, .62), (.62, .3), (.38, 0), (.05, .08)]]      # raised on the band, one stroke each
DIGIT = .092                                     # its height; the foot points to the cord
COLORS = dict(shell="#28AAAA", trim="#FFDC50", rubber="#3B3F55", steel="#C9D2DC", light="#5AFF78", load="#FFC83C", ink="#2A2140")
GUARD_COLORS = ["#F7F4EC", "#9BE04A", "#FF7A59", "#F0559B", "#4C7DF0"]      # #1..#5: colour coded like real guards


def top_at(z, i=2):
    """Height of the body's top (2) or bottom (3), or its half width (1), at z."""
    return float(np.interp(z, [b[0] for b in BODY], [b[i] for b in BODY]))


# ------------------------------------------------------------------------------------------------ drawing
EXP = 2.9                                        # superellipse of the cross-section


class Draw:
    def __init__(self):
        self.tris = []                           # (3x3 points, colour, part id)
        self.off, self.id = np.zeros(3), 0

    def part(self, off=(0, 0, 0)):
        self.off, self.id = np.array(off, float), self.id + 1

    def poly(self, rings, col, closed=True):
        """Skin a list of equal rings, capped."""
        R, c = [np.array(r, float) + self.off for r in rings], np.array([int(col[i:i + 2], 16) for i in (1, 3, 5)], float)
        n, mid = len(R[0]), np.mean([r.mean(0) for r in R], 0)
        for a, b in zip(R, R[1:]):
            m = (a.mean(0) + b.mean(0)) / 2
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                for t in ((a[i], a[j], b[j]), (a[i], b[j], b[i])):
                    self.add(t, c, m)
        for r, o in ((R[0], R[-1]), (R[-1], R[0])):
            m = r.mean(0)
            for i in range(n):
                self.add((m, r[i], r[(i + 1) % n]), c, (o.mean(0) + m) / 2)

    def add(self, t, c, inside):
        t = np.array(t)
        g = np.cross(t[1] - t[0], t[2] - t[0])
        if np.linalg.norm(g) > 1e-9:
            self.tris.append((t, g * np.sign(g @ (t.mean(0) - inside) or 1), c, self.id))

    def box(self, x0, x1, y0, y1, z0, z1, col, slope=0.0):
        """slope lifts the +Z end's top."""
        ring = lambda z, y: [(x0, y0, z), (x1, y0, z), (x1, y, z), (x0, y, z)]
        self.poly([ring(z0, y1), ring(z1, y1 + slope)], col)

    def tube(self, pts, r, col):
        P = np.array(pts, float)
        rings = []
        for i, p in enumerate(P):
            t = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
            t /= np.linalg.norm(t)
            u = np.cross(t, [.1, 1, 0]); u /= np.linalg.norm(u)
            v = np.cross(t, u)
            rings.append([p + r * (math.cos(a) * u + math.sin(a) * v) for a in np.arange(10) * math.pi / 5])
        self.poly(rings, col)


def section(z, w, top, bot, lo=0.0, hi=2 * math.pi, n=28, grow=0.0):
    """Points of the body's outline at z between two angles (0 = +X, pi/2 = top)."""
    c, h, out = (top + bot) / 2, (top - bot) / 2, []
    for a in np.linspace(lo, hi, n, endpoint=hi - lo < 6.28):
        x, y = math.cos(a), math.sin(a)
        k = (abs(x) ** EXP + abs(y) ** EXP) ** (-1 / EXP)
        out.append((x * k * (w + grow), c + y * k * (h + grow), z))
    return out


def cut(ring, y, above):
    return [(x, max(v, y) if above else min(v, y), z) for x, v, z in ring]


def guard(d, i, off):
    d.part(off)
    g, col, drop = GUARD, GUARD_COLORS[i], DROP[i]
    z0, z1 = g["band"]
    y = BLADE["y"] - BLADE["thick"] / 2 - .006
    bands = [section(z, *[top_at(z, k) for k in (1, 2, 3)], lo=-.25, hi=math.pi + .25, n=20, grow=.016) for z in (z0, z1)]
    d.poly([r + [(x * .9, v - .012, z) for x, v, z in r[::-1]] for r in bands], col)
    for (x, v), (x1, v1) in zip(DIGITS[i], DIGITS[i][1:]):
        a, b = [np.array([(u - .35) * DIGIT, top_at((z0 + z1) / 2) + .022, (z0 + z1) / 2 + (.5 - w) * DIGIT]) for u, w in ((x, v), (x1, v1))]
        d.tube([a, b], .011, COLORS["ink"])
    for s in (-1, 1):                            # arms from the band to the comb
        d.poly([[(s * (g["half"] - .03), y - drop * .6, z), (s * g["half"], y - drop * .6, z), (s * g["half"], .02, z + .05), (s * (g["half"] - .03), .02, z + .05)] for z in (z0 - .06, z1 - .04)], col)
    d.box(-g["half"], g["half"], y - drop * .75 - .012, y, g["root"] - .06, g["root"] + .03, col)
    for k in range(g["teeth"]):
        x = (k / (g["teeth"] - 1) - .5) * 2 * (g["half"] - .02)
        zs = np.linspace(g["root"] - .05, REACH[i], 5)
        prof = [(y - .004, y - drop * m - .022) for m in (.75, 1, .95, .7, .3)]
        d.poly([[(x - .02, b, z), (x + .02, b, z), (x + .02, a, z), (x - .02, a, z)] for z, (a, b) in zip(zs, prof)], col)


def clippers(d, g=1, ex=0.0, light="light"):
    """ex = 0 assembled .. 1 exploded."""
    E = lambda x, y, z: np.array([x, y, z], float) * ex
    d.part(E(0, .32, 0))
    d.poly([cut(section(*b), SEAM, True) for b in BODY], COLORS["shell"])
    d.part(E(0, -.30, .05))
    d.poly([cut(section(*b), SEAM - .001, False) for b in BODY], COLORS["rubber"])
    d.part(E(0, .72, .12))
    w, a, b = STRIPE
    zs = np.linspace(a, b, 9)
    d.poly([[(-w, top_at(z) - .02, z), (w, top_at(z) - .02, z), (w, top_at(z) + .008, z), (-w, top_at(z) + .008, z)] for z in zs], COLORS["trim"])
    d.part(E(0, .72, -.02))
    x, z, w, l = SWITCH
    y = top_at(z)
    d.box(x - w * .75, x + w * .75, y - .02, y + .004, z - l * .8, z + l * .8, COLORS["rubber"])
    d.part(E(0, .82, -.02))
    d.box(x - w / 2, x + w / 2, y - .01, y + .035, z - l * .6, z + l * .15, COLORS["trim"])
    d.part(E(.12, .78, -.02))
    x, z, r = LIGHT
    d.poly([[(x + math.cos(t) * r * k, top_at(z) - .012 + h, z + math.sin(t) * r * k) for t in np.arange(12) * math.pi / 6] for k, h in ((1, 0), (.9, .024), (.5, .04))], COLORS[light])
    for n, (s, e) in enumerate(((BLADE, E(0, -.02, -.42)), (CUTTER, E(0, .16, -.34)))):
        d.part(e)
        h, y, t = s["half"], s["y"], s["thick"] / 2
        d.box(-h, h, y - t, y + t, s["root"], s["back"], COLORS["steel"])
        for k in range(s["teeth"]):
            x, w = ((k + .5) / s["teeth"] * 2 - 1) * h, h / s["teeth"] * .62
            d.poly([[(x - w * q, y - t, zz), (x + w * q, y - t, zz), (x + w * q, y + t * v, zz), (x - w * q, y + t * v, zz)] for zz, q, v in ((s["root"], 1, 1), (s["tip"], .55, 0))], COLORS["steel"])
    d.part(E(0, .32, -.30))                      # the wedge that clamps the blades to the body
    d.poly([[(-w, -.03, z), (w, -.03, z), (w, y, z), (-w, y, z)] for z, w, y in ((-.655, .150, -.012), (-.62, .155, .012), (-.54, .160, .066))], COLORS["steel"])
    for s in (-1, 1):
        d.part(E(0, .46, -.32))
        d.tube([(s * .085, .02, -.60), (s * .085, .038, -.608)], .024, COLORS["rubber"])
    d.part(E(0, 0, .30))
    P = np.array(CORD)
    d.tube(P, .030, COLORS["rubber"])
    q, a = np.array(PLUG[:3]), math.radians(PLUG[3])
    e, s = np.array([math.sin(a + 1), 0, -math.cos(a + 1)]), np.array([math.cos(a + 1), 0, math.sin(a + 1)])
    d.tube([q - e * .01, q + e * .10], .052, COLORS["rubber"])
    for k in (-.024, .024):
        d.tube([q + e * .09 + s * k, q + e * .15 + s * k], .011, COLORS["steel"])
    for z in (.635, .675, .715):
        d.tube([(0, -.012, z), (0, -.014, z + .022)], .058 - (z - .635) * .2, COLORS["rubber"])
    if g:
        guard(d, g - 1, E(0, -.42, -.52))
    return d


def picture(d, yaw, pitch, px, w, h, at=(0, 0, 0), bg=255.0):
    """Rasterise with a depth buffer: three tones, ink where parts or depths part. yaw 0 looks at the teeth."""
    ya, pi = math.radians(yaw), math.radians(pitch)
    f = np.array([math.sin(ya) * math.cos(pi), -math.sin(pi), math.cos(ya) * math.cos(pi)])       # view direction
    r = np.array([-math.cos(ya), 0, math.sin(ya)])
    u = np.cross(r, f)
    S = 2
    W, H, k = w * S, h * S, px * S
    Z, I, C = np.full((H, W), 1e9), np.zeros((H, W), int), np.full((H, W, 3), 1.0) * bg
    L = np.array([.35, .8, -.5]) / np.linalg.norm([.35, .8, -.5])
    for t, g, c, i in d.tris:
        g = g / np.linalg.norm(g)
        if g @ f > .02:
            continue
        q = t - np.array(at)
        X, Y, D = W / 2 + q @ r * k, H / 2 - q @ u * k, q @ f
        x0, x1, y0, y1 = max(0, int(X.min())), min(W - 1, int(X.max()) + 1), max(0, int(Y.min())), min(H - 1, int(Y.max()) + 1)
        if x0 >= x1 or y0 >= y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        den = (Y[1] - Y[2]) * (X[0] - X[2]) + (X[2] - X[1]) * (Y[0] - Y[2])
        if abs(den) < 1e-9:
            continue
        a = ((Y[1] - Y[2]) * (gx - X[2]) + (X[2] - X[1]) * (gy - Y[2])) / den
        b = ((Y[2] - Y[0]) * (gx - X[2]) + (X[0] - X[2]) * (gy - Y[2])) / den
        z = a * D[0] + b * D[1] + (1 - a - b) * D[2]
        m = (a >= -1e-3) & (b >= -1e-3) & (a + b <= 1.001) & (z < Z[y0:y1 + 1, x0:x1 + 1])
        s = g @ L
        tone = c + (255 - c) * .28 if s > .72 else c if s > .0 else c * .76
        Z[y0:y1 + 1, x0:x1 + 1][m], I[y0:y1 + 1, x0:x1 + 1][m], C[y0:y1 + 1, x0:x1 + 1][m] = z[m], i, tone
    e = np.zeros((H, W), bool)
    for ax in (0, 1):
        n = np.roll(I, 1, ax) != I
        n |= np.abs(np.roll(Z, 1, ax) - Z) > .035
        e |= n
    outer = np.zeros((H, W), bool)
    for ax in (0, 1):
        outer |= (np.roll(I, 1, ax) == 0) != (I == 0)
    grow = lambda m, n: np.logical_or.reduce([np.roll(np.roll(m, i, 0), j, 1) for i in range(-n, n + 1) for j in range(-n, n + 1) if i * i + j * j <= n * n + 1])
    for m in (e, outer):                         # np.roll wraps round the picture
        m[:4], m[-4:], m[:, :4], m[:, -4:] = False, False, False, False
    C[grow(e, 1) | grow(outer, 3)] = [42, 33, 64]
    from PIL import Image
    return Image.fromarray(C.astype(np.uint8)).resize((w, h), Image.LANCZOS)


def main():
    from PIL import Image, ImageDraw, ImageFont
    here = os.path.dirname(os.path.abspath(__file__))
    F = lambda s, b=False: ImageFont.truetype(r"C:\Windows\Fonts\%s.ttf" % ("segoeuib" if b else "segoeui"), s)
    INK = COLORS["ink"]

    def page(w, h, title, sub):
        im = Image.new("RGB", (w, h), "#faf8f3")
        t = ImageDraw.Draw(im)
        t.text((28, 18), title, INK, F(26, True))
        for i, s in enumerate(sub):
            t.text((28, 54 + i * 20), s, "#555", F(14))
        return im, t

    def cell(im, t, x, y, w, h, pic, cap, note=""):
        t.rounded_rectangle((x, y, x + w, y + h), 12, "#fff", "#e4dfd2")
        im.paste(pic, (x + 6, y + 6))
        t.text((x + 12, y + h - 28), cap, INK, F(15, True))
        t.text((x + w - 12, y + h - 26), note, "#666", F(13), anchor="ra")

    im, t = page(1400, 1500, "14 · Clippers: palette, all sides, five guards, states", [
        "Same place and size as the part-built clippers: grip at the origin, teeth to -Z, tip point (0, -0.05, -0.72). One scale for the six views: 1 stud = 285 px.",
        "The glove covers the top from z -0.2 to 0.3, so the switch, the light and the guard's number sit in front of it, where the stylist sees them."])
    sw = [("shell", "shell", "satin plastic, dominant"), ("trim", "trim", "stripe, switch"), ("rubber", "rubber", "tray, cord, slots"), ("steel", "steel", "metal, blades"),
          ("light", "light", "neon, on"), ("load", "light under load", "neon, amber")]
    for i, (k, n, use) in enumerate(sw):
        x = 28 + i * 225
        c = COLORS[k]
        lum = int(np.dot([int(c[j:j + 2], 16) for j in (1, 3, 5)], (.3, .59, .11)))
        t.rounded_rectangle((x, 104, x + 52, 156), 9, c, INK, 2)
        t.rectangle((x + 57, 106, x + 69, 154), (lum,) * 3)
        t.text((x + 78, 104), n, INK, F(15, True))
        t.text((x + 78, 122), c, INK, F(13))
        t.text((x + 78, 138), use, "#666", F(12))
    d = clippers(Draw(), 2)
    VIEWS = [("Left side", 90, 0, 560), ("Top", 90, 90, 560), ("Front, teeth", 0, 0, 250), ("Right side", -90, 0, 560), ("Bottom", 90, -90, 560), ("Back, cord", 180, 0, 250)]
    x, y = 14, 172
    for i, (n, yaw, p, w) in enumerate(VIEWS):
        if i == 3:
            x, y = 14, 172 + 262
        cell(im, t, x, y, w - 6, 254, picture(d, yaw, p, 285, w - 18, 214, (0, -.02, 0)), n, "teeth left" if i in (0, 1, 4) else "teeth right" if i == 3 else "")
        x += w
    y = 706
    cell(im, t, 14, y, 690, 390, picture(d, 50, 34, 355, 678, 350, (0, -.03, -.05)), "Three-quarter, from the front")
    cell(im, t, 710, y, 676, 390, picture(d, 118, 46, 375, 664, 350, (0, 0, -.02)), "Three-quarter, from the stylist's side")
    y = 1108
    t.text((28, y), "Snap-on guards: colour, number, and how far the comb hangs under the blade", INK, F(18, True))
    for i in range(5):
        g = clippers(Draw(), i + 1)
        x = 14 + i * 230
        cell(im, t, x, y + 32, 224, 330, Image.new("RGB", (1, 1), "#fff"), "#%d" % (i + 1), "leaves %.2f" % [.05, .2, .4, .6, .8][i])
        im.paste(picture(g, 90, 0, 300, 212, 146, (0, -.09, -.63)), (x + 6, y + 38))
        im.paste(picture(g, 24, 38, 250, 212, 140, (0, -.06, -.62)), (x + 6, y + 192))
    x = 14 + 5 * 230
    cell(im, t, x, y + 32, 222, 162, picture(clippers(Draw(), 3), 118, 46, 118, 210, 122, (0, 0, 0)), "Idle, on", "green")
    cell(im, t, x, y + 200, 222, 162, picture(clippers(Draw(), 3, light="load"), 118, 46, 118, 210, 122, (0, 0, 0)), "Cutting", "amber, shakes")
    im.save(os.path.join(here, "png", "14_clippers_sides.png"))

    im, t = page(1400, 1000, "15 · Clippers: exploded view", [
        "Same direction as the inset. Two joints, in pink: the cutter shuttles while the motor runs, the switch slides on. Grey names are the MeshParts they end up in;",
        "each has one colour of its own, so tool skins, the locked grey and the light keep working. The guard is the only piece that is swapped."])
    k, at, W, H = 400, np.array([0, .12, -.12]), 1000, 880
    yaw, pitch = 58, 24
    im.paste(picture(clippers(Draw(), 4, 1.0), yaw, pitch, k, W, H, at, np.array([250, 248, 243])), (200, 100))
    t.rounded_rectangle((1020, 720, 1386, 986), 12, "#fff", "#e4dfd2", 2)
    im.paste(picture(clippers(Draw(), 4), yaw, pitch, 185, 350, 220, (0, 0, 0)), (1028, 728))
    t.text((1036, 956), "Assembled", INK, F(15, True))
    ya, pi = math.radians(yaw), math.radians(pitch)
    f = np.array([math.sin(ya) * math.cos(pi), -math.sin(pi), math.cos(ya) * math.cos(pi)])
    r = np.array([-math.cos(ya), 0, math.sin(ya)])
    u = np.cross(r, f)
    P = lambda p: (200 + W / 2 + (np.array(p) - at) @ r * k, 100 + H / 2 - (np.array(p) - at) @ u * k)
    dash = lambda a, b: [t.line([tuple(np.array(P(a)) + (np.array(P(b)) - P(a)) * s), tuple(np.array(P(a)) + (np.array(P(b)) - P(a)) * (s + .02))], "#8a86a0", 2) for s in np.arange(0, .98, .04)]
    dash((0, -.2, .05), (0, .12, .05)); dash((0, .47, .1), (0, .82, .1)); dash((0, .0, .6), (0, 0, .92)); dash((0, -.03, -.56), (0, -.03, -.92)); dash((0, .07, -.5), (0, .16, -.9))
    LAB = [((0, .84, .45), "Racing stripe", "trim", 1), ((-.05, 1.0, -.29), "Slide switch in a dark slot", "switch: slides along Z, 0 to -0.036", 0), ((.23, .94, -.29), "Power light: green, amber under load", "light (Neon)", 0),
           ((0, .42, .45), "Upper shell: dips for the glove", "shell", 1), ((0, -.42, .4), "Tray, screwed on from below", "rubber", 1), ((0, -.02, .97), "Strain relief, cord and plug", "rubber, steel", 1),
           ((-.1, .40, -.90), "Blade clamp, two screws", "steel, rubber", 0), ((-.12, .13, -1.06), "Cutter, 6 teeth", "cutter: slides along X, -0.024 to 0.024", 0), ((-.15, -.08, -1.18), "Fixed blade, 7 teeth: the tip point", "steel", 0),
           ((-.2, -.60, -1.2), "Snap-on guard: band, arms, comb", "guard1..guard5", 0)]
    for a, b in (((-.27, .13, -1.06), (.27, .13, -1.06)), ((-.055, 1.0, -.45), (-.055, 1.0, -.13))):       # the two slides
        t.line([P(a), P(b)], "#C22F62", 4)
        for q in (P(a), P(b)):
            t.ellipse((q[0] - 5, q[1] - 5, q[0] + 5, q[1] + 5), "#C22F62")
    for side in (0, 1):
        rows = sorted((l for l in LAB if l[3] == side), key=lambda l: P(l[0])[1])
        for i, (p, n, m, _) in enumerate(rows):
            x, y = (28, 130 + i * 128) if side == 0 else (1130, (210, 330, 420, 612)[i])
            q = P(p)
            t.line([(x + (len(n) * 7.6 + 6 if side == 0 else -6), y + 11), q], "#b9a7e8", 2)
            t.ellipse((q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4), "#9A7BFF", INK)
            t.text((x, y), n, INK, F(15, True))
            t.text((x, y + 20), m, "#C22F62" if ":" in m else "#777", F(13))
    im.save(os.path.join(here, "png", "15_clippers_exploded.png"))


if __name__ == "__main__":
    main()
