"""Draws the effect textures and packs them for the game.

    pip install skia-python numpy scipy Pillow            (and the zstd command, as for the other packers)
    python tools/art/vfx.py draw                          design/png/fx/<sheet>.png and the contact sheet design/png/41_fx_contact.png
    python tools/art/vfx.py pack [folder] [sheet ...]     src/client/FxData.luau, from design/png/fx or from anybody else's sheets;
                                                          with names, only those sheets change (the best of two artists)

A sheet is a square PNG of grid x grid pictures, left to right, top to bottom. src/shared/FxArt.luau says what each is for."""
import base64, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.cluster.vq import kmeans2, vq
from scipy.ndimage import distance_transform_edt

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "design", "png", "fx")
DATA = os.path.join(ROOT, "src", "client", "FxData.luau")
LIMIT = 185_000             # characters in one module; Studio refuses scripts over 200k
CELL = 256                  # px of one picture in the PNG

INK, WHITE = "#2a2140", "#ffffff"
RIM = 0.085                 # ink outline, in half cells: the HUD's, a touch heavier because particles are small


def table():
    """{sheet: (grid, px of one picture in the game, colours)} from FxArt.luau, so the two cannot drift apart."""
    text = open(os.path.join(ROOT, "src", "shared", "FxArt.luau"), encoding="utf-8").read()
    rows = re.findall(r"^\t(\w+) = \{ id = \"[^\"]*\", grid = (\d)(.*)\}", text, re.M)
    get = lambda rest, key, default: int(m[1]) if (m := re.search(key + r" = (\d+)", rest)) else default
    return {n: (int(g), get(rest, "px", 128), get(rest, "colours", 64)) for n, g, rest in rows}


# Drawing: one cell is -1..1 both ways, y down -------------------------------------------------------------------------------

def draw():
    import skia
    from math import cos, pi, sin

    def col(c, a=1.0):
        v = int(c[1:], 16)
        return skia.Color(v >> 16, v >> 8 & 255, v & 255, round(a * 255))

    def fill(c, a=1.0, glow=0, **kw):
        p = skia.Paint(AntiAlias=True, Color=col(c, a), **kw)
        if glow:
            p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, glow))
        return p

    def line(c, w, a=1.0, glow=0):
        return fill(c, a, glow, Style=skia.Paint.kStroke_Style, StrokeWidth=w, StrokeJoin=skia.Paint.kRound_Join, StrokeCap=skia.Paint.kRound_Cap)

    def poly(pts, soft=0.0):
        """Closed; soft = how far from a corner it starts to round."""
        p = skia.Path()
        if not soft:
            p.addPoly([skia.Point(*q) for q in pts], True)
            return p
        for i, q in enumerate(np.asarray(pts, float)):
            back, on = np.asarray(pts[i - 1], float) - q, np.asarray(pts[(i + 1) % len(pts)], float) - q
            r1, r2 = q + back * min(0.5, soft / np.hypot(*back)), q + on * min(0.5, soft / np.hypot(*on))
            p.lineTo(*r1) if i else p.moveTo(*r1)
            p.quadTo(*q, *r2)
        p.close()
        return p

    def circle(x, y, r):
        p = skia.Path()
        p.addCircle(x, y, r)
        return p

    def union(paths):
        out = paths[0]
        for p in paths[1:]:
            out = skia.Op(out, p, skia.kUnion_PathOp)
        return out

    def moved(p, dx, dy):
        q = skia.Path(p)
        q.offset(dx, dy)
        return q

    def solid(c, p, base, shade, light=None, rim=RIM, lift=(-0.1, -0.11)):
        """The house look: ink outline, flat colour, one hard shade at the lower right, one lit edge at the upper left."""
        c.drawPath(p, line(INK, rim * 2))
        c.save()
        c.clipPath(p, skia.ClipOp.kIntersect, True)
        c.drawPath(p, fill(shade))
        c.drawPath(moved(p, *lift), fill(base))
        if light:
            c.drawPath(skia.Op(p, moved(p, 0.055, 0.06), skia.kDifference_PathOp), fill(light))
        c.restore()

    def shine(c, x, y, rx, ry, turn=-35, a=0.95):
        c.save()
        c.translate(x, y)
        c.rotate(turn)
        c.drawOval(skia.Rect.MakeLTRB(-rx, -ry, rx, ry), fill(WHITE, a))
        c.restore()

    def star(n, r, inner, turn=0.0, cx=0.0, cy=0.0):
        return [(cx + sin(turn + k * pi / n) * (inner if k % 2 else r), cy - cos(turn + k * pi / n) * (inner if k % 2 else r)) for k in range(n * 2)]

    def spike(n, r, waist, turn=0.0, long=None):
        """A sparkle: n points with hollow sides; every other one reaches `long`."""
        p = skia.Path()
        for k in range(n):
            a, b = turn + 2 * pi * k / n, turn + 2 * pi * (k + 0.5) / n
            tip = r if long is None or k % 2 == 0 else long
            at = (sin(a) * tip, -cos(a) * tip)
            p.moveTo(*at) if k == 0 else None
            k2 = (k + 1) % n
            tip2 = r if long is None or k2 % 2 == 0 else long
            a2 = turn + 2 * pi * (k + 1) / n
            p.quadTo(sin(b) * waist, -cos(b) * waist, sin(a2) * tip2, -cos(a2) * tip2)
        p.close()
        return p

    art = {}

    # stars: chubby, four candy colours
    CANDY = [("#ffd23f", "#f79a1f", "#fff3b0"), ("#ff8fb8", "#e4508a", "#ffd9e8"), ("#ffe98a", "#ffbe3d", WHITE), ("#6fe0d2", "#23a99b", "#d4fff8")]

    def stars(c, k):
        base, shade, light = CANDY[k]
        solid(c, poly(star(5, 0.86, 0.47, [0, 0.2, -0.16, 0.1][k], 0, 0.05), 0.22), base, shade, light)
        shine(c, -0.2, -0.24, 0.13, 0.07)
    art["star"] = stars

    # dizzy swirls: a fat spiral that tapers to its tail
    def swirl(c, k):
        base, shade = [("#b69cff", "#7a57e0"), ("#ffd23f", "#f08a24"), ("#fff6e6", "#c9b8f0"), ("#ff9fc2", "#dd4f8c")][k]
        turns, start = [2.1, 1.7, 2.3, 1.9][k], [0, 1.6, 3.1, 4.6][k]
        dots = []
        for i in range(260):
            t = i / 259
            a, r = start + t * turns * 2 * pi, 0.06 + 0.64 * t ** 0.9
            dots.append((cos(a) * r, sin(a) * r, 0.028 + 0.082 * sin(pi * min(1, 0.18 + t * 0.92)) ** 0.8))
        for grow, paint, d in ((RIM * 0.85, fill(INK), 0), (0, fill(shade), 0), (-0.022, fill(base), -0.018)):
            for x, y, w in dots:
                c.drawCircle(x + d, y + d, max(0.004, w + grow), paint)
    art["swirl"] = swirl

    # glints: white hot, gold at the rim so they show on pale skin too
    def glint(c, k):
        p = [spike(4, 0.9, 0.1), spike(4, 0.62, 0.1, 0.2), spike(8, 0.9, 0.2, 0, 0.62), spike(4, 0.9, 0.08, 0, 0.5)][k]
        c.scale(0.88, 0.88)
        c.drawCircle(0, 0, 0.34, fill("#ffe27a", 0.55, 0.16))
        c.drawPath(p, line("#ffc233", 0.13, 0.75, 0.045))
        c.drawPath(p, fill(WHITE))
        c.drawPath(p, line(WHITE, 0.035))
        c.drawCircle(0, 0, 0.16, fill(WHITE, 1, 0.03))
        if k == 1:
            for x, y, s in ((0.6, -0.56, 0.24), (-0.62, 0.5, 0.18)):
                c.save()
                c.translate(x, y)
                c.scale(s, s)
                c.drawPath(spike(4, 1, 0.12), line("#ffc233", 0.3, 0.7))
                c.drawPath(spike(4, 1, 0.12), fill(WHITE))
                c.restore()
    art["glint"] = glint

    # the smack: a comic burst that opens, hollows out and flies apart
    def flash(c, k):
        rng = np.random.default_rng(4)
        jag = rng.uniform(0.82, 1.0, 24)

        def burst(r, inner, turn=0.0):
            pts = star(12, r, r * inner, turn)
            return poly([(x * j, y * j) for (x, y), j in zip(pts, jag)], 0.02)
        if k == 0:
            solid(c, burst(0.5, 0.6), "#ffd23f", "#ff9a2e", rim=0.07)
            c.drawPath(burst(0.3, 0.6), fill(WHITE))
        elif k == 1:
            solid(c, burst(0.9, 0.6), "#ff7a59", "#d9573a", rim=0.07)
            c.drawPath(burst(0.68, 0.6), fill("#ffd23f"))
            c.drawPath(burst(0.44, 0.6), fill(WHITE))
        elif k == 2:
            solid(c, skia.Op(burst(0.92, 0.66), burst(0.66, 0.68, 0.13), skia.kDifference_PathOp), "#ffd23f", "#ff9a2e", rim=0.05)
        else:
            for i in range(12):
                a = i * pi / 6 + 0.1
                r0, r1 = (0.66, 0.92) if i % 2 else (0.74, 0.88)
                q = [(sin(a - 0.05) * r0, -cos(a - 0.05) * r0), (sin(a) * r1, -cos(a) * r1), (sin(a + 0.05) * r0, -cos(a + 0.05) * r0)]
                solid(c, poly(q), "#ffe98a", "#ffbe3d", rim=0.035)
    art["flash"] = flash

    # the pop: a ring that runs out and breaks up; white, so it takes any colour
    def ring(c, k):
        r, w = [(0.34, 0.24), (0.58, 0.17), (0.74, 0.1), (0.84, 0.065)][k]
        if k < 3:
            c.drawCircle(0, 0, r, line(INK, w + 0.09))
            c.drawCircle(0, 0, r, line(WHITE, w))
        else:
            box = skia.Rect.MakeLTRB(-r, -r, r, r)
            for i in range(10):
                c.drawArc(box, i * 36 + 4, 17, False, line(INK, w + 0.07))
                c.drawArc(box, i * 36 + 4, 17, False, line(WHITE, w))
    art["ring"] = ring

    # water: drawn lying down and the same from both ends, because in a jet they point along the way they fly
    def drop(c, k):
        long, w = [(0.62, 0.23), (0.44, 0.27), (0.7, 0.16), (0.02, 0.46)][k]
        p = skia.Path()
        if k == 3:
            p = circle(0, 0, 0.46)
        else:
            p.moveTo(-long - w, 0)
            p.cubicTo(-long - w, -w * 1.33, long + w, -w * 1.33, long + w, 0)
            p.cubicTo(long + w, w * 1.33, -long - w, w * 1.33, -long - w, 0)
        solid(c, p, "#6cc9ff", "#2f8fe8", "#d2f1ff", rim=0.075, lift=(-0.02, -0.12))
        shine(c, -long * 0.35 - (0.14 if k == 3 else 0), -w * 0.36, 0.13, w * 0.24, 0 if k != 3 else -35)
    art["drop"] = drop

    # soap bubbles: they wobble, then burst
    def bubble(c, k):
        if k == 3:
            for i in range(9):
                a = i * 2 * pi / 9
                c.drawLine(sin(a) * 0.52, -cos(a) * 0.52, sin(a) * 0.8, -cos(a) * 0.8, line(INK, 0.17))
                c.drawLine(sin(a) * 0.52, -cos(a) * 0.52, sin(a) * 0.8, -cos(a) * 0.8, line(["#9fe4ff", "#ffc4e4", WHITE][i % 3], 0.09))
            return
        rx, ry = [(0.72, 0.72), (0.78, 0.67), (0.68, 0.79)][k]
        box = skia.Rect.MakeLTRB(-rx, -ry, rx, ry)
        c.drawOval(box, fill("#cdf0ff", 0.34))
        c.drawOval(box, line(INK, 0.15))
        c.drawOval(box, line("#c6ecff", 0.075))
        inner = skia.Rect.MakeLTRB(-rx + 0.15, -ry + 0.15, rx - 0.15, ry - 0.15)
        c.drawArc(inner, 20, 70, False, line("#ff9fd0", 0.09, 0.9))
        c.drawArc(inner, 102, 34, False, line("#ffe27a", 0.08, 0.9))
        c.drawArc(inner, 200, 52, False, line(WHITE, 0.13))
        c.drawCircle(-0.12, -ry + 0.24, 0.05, fill(WHITE))
    art["bubble"] = bubble

    LOBES = [
        [(0, 0.1, 0.5), (-0.38, 0.18, 0.34), (0.4, 0.2, 0.32), (-0.2, -0.26, 0.36), (0.26, -0.22, 0.34)],
        [(0, 0.05, 0.44), (-0.44, 0.02, 0.3), (0.42, -0.08, 0.34), (0.02, -0.34, 0.34), (-0.1, 0.36, 0.34)],
        [(-0.14, 0, 0.5), (0.36, 0.12, 0.36), (-0.3, -0.34, 0.28), (0.2, -0.32, 0.3)],
        [(0, 0, 0.42), (-0.4, -0.14, 0.3), (0.38, 0.22, 0.3), (0.3, -0.3, 0.27), (-0.26, 0.34, 0.31)],
    ]

    # lather: a heap of white blobs
    def foam(c, k):
        solid(c, union([circle(*q) for q in LOBES[k]]), WHITE, "#b9dcf5", rim=0.075)
        for x, y, r in LOBES[k][1:4]:
            c.drawArc(skia.Rect.MakeLTRB(x - r * 0.6, y - r * 0.6, x + r * 0.6, y + r * 0.6), 20, 80, False, line("#9ccbec", 0.05))
        shine(c, -0.22, -0.2, 0.1, 0.06)
    art["foam"] = foam

    # steam and dust: the same heap growing and falling apart, no hard outline
    def puff(c, k):
        s = [0.62, 0.95, 1.08, 1.1][k]
        lobes = [(x * s, y * s, r * s * [1, 1, 0.92, 0.62][k]) for x, y, r in LOBES[k]]
        p = union([circle(*q) for q in lobes])
        c.drawPath(p, line("#8f8aa8", 0.07, 0.45))
        c.save()
        c.clipPath(p, skia.ClipOp.kIntersect, True)
        c.drawPath(p, fill("#cfd0e0"))
        c.drawPath(moved(p, -0.09, -0.12), fill(WHITE))
        c.restore()
    art["puff"] = puff

    # snipped hair: little locks, blunt where the scissors went through; nearly white, so the hair's own colour can lie over them
    def hair(c, k):
        bend = [0.5, -0.62, 0.3, -0.42][k]
        n = [4, 3, 2, 4][k]
        c.rotate([-18, 14, 28, -34][k])
        locks = []
        for i in range(n):
            v = (i - (n - 1) / 2) / max(1, n - 1)                       # -0.5..0.5 across the lock
            y0, y1, x1 = v * 0.34, v * 0.95 + bend * 0.55, 0.66 - abs(v) * 0.3 - 0.12 * (i % 2)
            w = 0.36 / n + 0.03
            p = skia.Path()
            p.moveTo(-0.66, y0 - w)
            p.quadTo(0.0, y0 - bend * 0.55 - w * 1.3, x1, y1)
            p.quadTo(-0.02, y0 - bend * 0.55 + w * 1.5, -0.7, y0 + w)
            p.close()
            locks.append(p)
        solid(c, union(locks), WHITE, "#cfcfd6", rim=0.07, lift=(-0.02, -0.06))
        for p in locks[1:]:
            c.save()
            c.clipPath(union(locks), skia.ClipOp.kIntersect, True)
            c.drawPath(p, line("#8d8a9c", 0.03))
            c.restore()
    art["hair"] = hair

    # goo: white too, it is tinted
    def goo(c, k):
        if k == 3:
            p = union([circle(-0.3, -0.1, 0.32), circle(0.38, 0.22, 0.2), circle(0.2, -0.46, 0.14)])
        else:
            p = union([circle(0, 0, [0.52, 0.44, 0.5][k])] + [circle(cos(a) * r, sin(a) * r, s) for a, r, s in
                      [((0.6, 0.45, 0.26), (3.6, 0.48, 0.22)), ((2.2, 0.46, 0.27), (5.2, 0.5, 0.2), (0.2, 0.44, 0.2)), ((4.4, 0.5, 0.24),)][k]])
        solid(c, p, WHITE, "#d6cfc4", rim=0.08)
        shine(c, -0.24, -0.24, 0.13, 0.075)
    art["goo"] = goo

    # a banknote turning over in the air
    def cash(c, k):
        phase = k * pi / 2
        top, bottom = [], []
        for i in range(41):
            t = i / 40
            x, y = (t - 0.5) * 1.62, 0.15 * sin(t * 2 * pi + phase) + (t - 0.5) * 0.12
            h = 0.4 * (1 - 0.16 * cos(phase + t * pi))
            top.append((x, y - h))
            bottom.append((x + 0.04, y + h))
        note = poly(top + bottom[::-1], 0.03)
        solid(c, note, "#59d98c", "#2fa866", "#b6f7cf", rim=0.075, lift=(-0.03, -0.09))
        mid = 0.15 * sin(pi + phase)
        inner = lambda t, s: ((t - 0.5) * 1.34, 0.15 * sin(t * 2 * pi + phase) + (t - 0.5) * 0.12 + s * 0.27 * (1 - 0.16 * cos(phase + t * pi)))
        c.drawPath(poly([inner(i / 20, -1) for i in range(21)] + [inner(1 - i / 20, 1) for i in range(21)]), line("#d9ffe6", 0.04))
        c.save()
        c.translate(0.01, mid)
        c.drawCircle(0, 0, 0.22, fill("#eafff1"))
        c.drawCircle(0, 0, 0.22, line("#1f7d49", 0.04))
        dollar(c, 0.15, "#1f7d49", 0.055)
        c.restore()

    def dollar(c, s, color, w):
        p = skia.Path()
        p.moveTo(0.62 * s, -0.5 * s)
        p.cubicTo(0.3 * s, -1.0 * s, -0.75 * s, -0.85 * s, -0.6 * s, -0.36 * s)
        p.cubicTo(-0.45 * s, 0.08 * s, 0.55 * s, -0.1 * s, 0.64 * s, 0.36 * s)
        p.cubicTo(0.72 * s, 0.86 * s, -0.36 * s, 1.0 * s, -0.66 * s, 0.5 * s)
        c.drawPath(p, line(color, w))
        c.drawLine(0, -1.12 * s, 0, 1.12 * s, line(color, w * 0.8))
    art["cash"] = cash

    # a coin spinning
    def coin(c, k):
        sx = [1, 0.66, 0.2, 0.66][k]
        c.save()
        c.scale(1, 1)
        edge = skia.Path()
        edge.addOval(skia.Rect.MakeLTRB(-0.7 * sx + 0.1, -0.7, 0.7 * sx + 0.1, 0.7))
        face = skia.Path()
        face.addOval(skia.Rect.MakeLTRB(-0.7 * sx, -0.7, 0.7 * sx, 0.7))
        solid(c, union([edge, face]), "#d98a12", "#b86c08", rim=0.08)
        c.drawPath(face, fill("#ffc83d"))
        c.restore()
        c.save()
        c.scale(sx * (-1 if k == 3 else 1), 1)
        if k != 2:
            c.drawCircle(0, 0, 0.5, line("#e39a1a", 0.07))
            dollar(c, 0.3, "#b86c08", 0.12)
            c.drawArc(skia.Rect.MakeLTRB(-0.6, -0.6, 0.6, 0.6), 195, 55, False, line("#fff3b0", 0.09))
        else:
            c.drawLine(-0.25, -0.35, -0.25, 0.2, line("#fff3b0", 0.2))
        c.restore()
    art["coin"] = coin

    # wind: lines along the way it blows
    def streak(c, k):
        rows = [[(-0.05, 0.8, 0.0), (-0.42, 0.45, 0.2), (0.4, 0.5, -0.15)], [(0, 0.85, 0)], [(-0.24, 0.7, 0.1), (0.24, 0.6, -0.2)], [(0.1, 0.75, -0.1), (-0.3, 0.4, -0.3)]][k]
        for y, half, x in rows:
            p = skia.Path()
            p.moveTo(x - half, y)
            p.quadTo(x, y - 0.1, x + half, y)
            p.quadTo(x, y + 0.1, x - half, y)
            c.drawPath(p, line("#8fb7d8", 0.09, 0.7))
            c.drawPath(p, fill(WHITE))
            c.drawPath(p, line(WHITE, 0.03))
    art["streak"] = streak

    # music notes for the jukebox and the piano; white, tinted
    def note(c, k):
        def head(x, y):
            p = skia.Path()
            p.addOval(skia.Rect.MakeLTRB(-0.25, -0.18, 0.25, 0.18))
            m = skia.Matrix()
            m.setRotate(-22)
            p.transform(m)
            return moved(p, x, y)
        bar = lambda x, y0, y1: poly([(x - 0.055, y0), (x + 0.055, y0), (x + 0.055, y1), (x - 0.055, y1)])
        if k in (0, 2):
            parts = [head(-0.16, 0.5), bar(0.05, -0.68, 0.45)]
            if k == 0:
                f = skia.Path()
                f.moveTo(0.0, -0.7)
                f.cubicTo(0.12, -0.35, 0.6, -0.32, 0.4, 0.14)
                f.cubicTo(0.42, -0.12, 0.2, -0.2, 0.0, -0.26)
                f.close()
                parts.append(f)
        else:
            y = -0.62 if k == 1 else -0.54
            parts = [head(-0.52, 0.5), head(0.36, 0.4), bar(-0.31, y, 0.45), bar(0.57, y - 0.1, 0.35), poly([(-0.365, y), (0.625, y - 0.12), (0.625, y + 0.12), (-0.365, y + 0.24)])]
        solid(c, union(parts), WHITE, "#cfc8e6", rim=0.075, lift=(-0.04, -0.05))
    art["note"] = note

    def dot(c, k):
        c.drawCircle(0, 0, 0.42, fill(WHITE, 0.55, 0.2))
        c.drawCircle(0, 0, 0.3, fill(WHITE, 1, 0.07))
    art["dot"] = dot

    # the time stone's dial: outer band, inner figure, hand, ripple; green light, drawn as light (no ink)
    def dial(c, k):
        c.scale(0.93, 0.93)
        G, H = "#35f58a", "#d8ffe6"

        def lit(paint, w):
            paint(line(G, w * 3.2, 0.5, 0.035))
            paint(line(G, w * 1.5))
            paint(line(H, w * 0.7))
        if k == 0:
            for r, w in ((0.9, 0.018), (0.74, 0.012)):
                lit(lambda p: c.drawCircle(0, 0, r, p), w)
            for i in range(60):
                a, r0 = i * pi / 30, 0.785 if i % 5 else 0.0
                if r0:
                    lit(lambda p: c.drawLine(sin(a) * r0, -cos(a) * r0, sin(a) * 0.855, -cos(a) * 0.855, p), 0.007)
                else:                           # twelve marks between the ticks: rune-like, no real numerals
                    c.save()
                    c.rotate(i * 6)
                    d = [[(-0.035, 0), (0, -0.05), (0.035, 0), (0, 0.05)], [(-0.03, 0.04), (0, -0.045), (0.03, 0.04)], [(-0.03, -0.04), (0.03, -0.04), (0, 0.045)]][(i // 5) % 3]
                    lit(lambda p: c.drawPath(moved(poly(d), 0, -0.82), p), 0.01)
                    c.restore()
        elif k == 1:
            for r, w in ((0.92, 0.014), (0.5, 0.012)):
                lit(lambda p: c.drawCircle(0, 0, r, p), w)
            for t in (0, 30, 60):
                q = poly([(sin(t * pi / 180 + i * pi / 2) * 0.92, -cos(t * pi / 180 + i * pi / 2) * 0.92) for i in range(4)])
                lit(lambda p: c.drawPath(q, p), 0.01)
            for i in range(12):
                a = i * pi / 6
                lit(lambda p: c.drawCircle(sin(a) * 0.92, -cos(a) * 0.92, 0.035, p), 0.01)
        elif k == 2:                            # points up from the middle of the cell
            p2 = poly([(-0.028, 0.0), (-0.05, -0.5), (0, -0.92), (0.05, -0.5), (0.028, 0.0)])
            c.drawPath(p2, line(G, 0.08, 0.5, 0.04))
            c.drawPath(p2, fill(H))
            lit(lambda p: c.drawCircle(0, 0, 0.07, p), 0.018)
            lit(lambda p: c.drawCircle(0, -0.6, 0.085, p), 0.012)
        else:
            c.drawCircle(0, 0, 0.82, line(G, 0.2, 0.5, 0.06))
            c.drawCircle(0, 0, 0.84, line(H, 0.03, 0.9, 0.008))
    for i, name in enumerate(("dialband", "dialstar", "dialhand", "ripple")):
        art[name] = lambda c, _, i=i: dial(c, i)

    os.makedirs(OUT, exist_ok=True)
    sheets = table()
    assert set(art) | {"vignette"} == set(sheets), "drawn and listed in FxArt.luau differ: %s" % (set(art) ^ set(sheets))
    for name, paint in art.items():
        grid = sheets[name][0]
        cell = max(CELL, sheets[name][1] * 2)
        surface = skia.Surface(cell * grid * 2, cell * grid * 2)       # twice the size, halved at the end
        with surface as c:
            for k in range(grid * grid):
                c.save()
                c.clipRect(skia.Rect.MakeXYWH(k % grid * cell * 2, k // grid * cell * 2, cell * 2, cell * 2))
                c.translate((k % grid + 0.5) * cell * 2, (k // grid + 0.5) * cell * 2)
                c.scale(cell, cell)
                paint(c, k)
                c.restore()
        a = surface.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType, alphaType=skia.kUnpremul_AlphaType)
        im = halve(a, cell * grid)
        for k in range(grid * grid):                                # nothing may touch the edge of its cell: the neighbour would bleed in
            q = np.asarray(im)[k // grid * cell:(k // grid + 1) * cell, k % grid * cell:(k % grid + 1) * cell, 3]
            assert max(q[:2].max(), q[-2:].max(), q[:, :2].max(), q[:, -2:].max()) < 12, "%s %d runs out of its cell" % (name, k)
        im.save(os.path.join(OUT, name + ".png"), optimize=True)
    vignette(sheets["vignette"][1] * 2).save(os.path.join(OUT, "vignette.png"), optimize=True)
    contact()


def halve(a, size):
    """Shrunk with the colours weighted by alpha; what is clear takes the colour of what is next to it, so no edge turns dark or white."""
    a = np.asarray(a, float)
    pre = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1)
    k = a.shape[0] // size
    pre = pre.reshape(size, k, size, k, 4).mean((1, 3))
    rgb = pre[..., :3] * 255 / np.maximum(pre[..., 3:], 1e-6)
    near = distance_transform_edt(pre[..., 3] < 2, return_distances=False, return_indices=True)
    out = np.concatenate([rgb[tuple(near)], pre[..., 3:]], -1)
    return Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), "RGBA")


def vignette(size):
    """Green light creeping in from the edges, frayed like smoke, nearly black in the corners. The middle, where the customer is, stays clear."""
    v = (np.arange(size) + 0.5) / size * 2 - 1
    x, y = np.meshgrid(v, v)
    a = np.arctan2(y, x)
    fray = sum(np.sin(a * n + p) * s for n, p, s in ((3, 0.4, 0.025), (5, 1.1, 0.045), (8, 2.1, 0.03), (13, 4.0, 0.014)))
    d = (np.abs(x) ** 2.6 + np.abs(y) ** 2.6) ** (1 / 2.6) + fray
    step = lambda lo, hi: np.clip((d - lo) / (hi - lo), 0, 1) ** 2 * (3 - 2 * np.clip((d - lo) / (hi - lo), 0, 1))
    glow, dark = step(0.62, 1.02)[..., None], step(0.9, 1.3)[..., None]
    rgb = np.array([34, 236, 116.0]) * (1 - dark) + np.array([2, 46, 26.0]) * dark
    alpha = 255 * np.clip(0.72 * glow + 0.25 * dark, 0, 1)
    return Image.fromarray(np.clip(np.concatenate([rgb, alpha], -1) + 0.5, 0, 255).astype(np.uint8), "RGBA")


def contact(folder=OUT, path=os.path.join(ROOT, "design", "png", "41_fx_contact.png")):
    """Every sheet on what it is seen against (skin, a dark wall), and once small, as it is on the screen."""
    sheets, S, cols = table(), 300, 6
    rows = -(-len(sheets) // cols)
    im = Image.new("RGB", (cols * (S + 20) + 20, rows * (S + 96) + 60), "#f7f4ec")
    d = ImageDraw.Draw(im)
    big, small = ImageFont.load_default(26), ImageFont.load_default(17)
    d.text((20, 14), "Floppy Salon effect textures (tools/art/vfx.py)", INK, big)
    for i, (name, (grid, px, _)) in enumerate(sheets.items()):
        x, y = 20 + i % cols * (S + 20), 60 + i // cols * (S + 96)
        s = Image.open(os.path.join(folder, name + ".png")).convert("RGBA")
        d.rectangle((x, y, x + S // 2, y + S), "#efc3a0")
        d.rectangle((x + S // 2, y, x + S, y + S), "#4a5a8c")
        big_one = s.resize((S, S), Image.LANCZOS)
        im.paste(big_one, (x, y), big_one)
        d.text((x, y + S + 6), "%s  %dx%d" % (name, grid, grid), INK, small)
        cell = s.width // grid
        for k in range(grid * grid):
            t = s.crop((k % grid * cell, k // grid * cell, (k % grid + 1) * cell, (k // grid + 1) * cell)).resize((40, 40), Image.LANCZOS)
            im.paste(t, (x + 110 + k * 46, y + S + 4), t)
    im.save(path, optimize=True)
    print(path)


# Packing: zstd and base64 of a palette of RGBA colours, then the palette index of every pixel ----------------------------------------

def pack(folder, only):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from pack import zstd
    old = {}
    if only:
        old = {n: l for l, n in re.findall(r"^(\t(\w+) = .*\n)", open(DATA, encoding="utf-8").read(), re.M)}
    lines, memory = [], 0
    for name, (grid, px, colours) in table().items():
        memory += (grid * px) ** 2 * 4
        if only and name not in only:
            lines.append(old[name])
            continue
        im = Image.open(os.path.join(folder, name + ".png")).convert("RGBA")
        size = grid * px
        assert im.width == im.height and im.width % size == 0, "%s is %dx%d, not a square multiple of %d" % (name, *im.size, size)
        a = np.asarray(halve(np.asarray(im), size), float).reshape(-1, 4)
        shown = a[:, 3] > 3
        pre = np.concatenate([a[:, :3] * a[:, 3:] / 255, a[:, 3:]], -1)[shown]          # alpha-weighted: what is barely there needs few colours
        pal, _ = kmeans2(pre, colours - 1, 30, minit="++", seed=1)
        pal = np.nan_to_num(pal)[np.lexsort((np.nan_to_num(pal).sum(1),))]
        idx = np.zeros(len(a), np.uint8)
        idx[shown] = vq(pre, pal)[0] + 1
        pal[:, :3] = pal[:, :3] * 255 / np.maximum(pal[:, 3:], 1)
        pal[pal[:, 3] > 250, 3] = 255
        rim = a[(a[:, 3] > 3) & (a[:, 3] < 128), :3]
        clear = [*(rim.mean(0) if len(rim) else (255, 255, 255)), 0]
        head = np.clip(np.round(np.r_[[clear], pal]), 0, 255).astype(np.uint8)
        lines.append('\t%s = { size = %d, colours = %d, data = "%s" },\n' % (name, size, colours, base64.b64encode(zstd(head.tobytes() + idx.tobytes())).decode()))
        print("%-9s %6d characters" % (name, len(lines[-1])))
    body = "".join(lines)
    assert len(body) < LIMIT, "%d characters: too big for one module" % len(body)
    with open(DATA, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- GENERATED by tools/art/vfx.py. Do not edit; read by Fx.luau for the sheets that have no uploaded image yet.\n")
        f.write("-- sheet -> zstd + base64: `colours` RGBA colours, then size*size indices.\nreturn {\n" + body + "}\n")
    print("%d sheets, %d characters, %.1f MB as images" % (len(lines), len(body), memory / 1e6))


if __name__ == "__main__":
    what, rest = sys.argv[1], sys.argv[2:]
    if what == "draw":
        draw()
    elif what == "pack":
        pack(rest[0] if rest else OUT, rest[1:])
    else:
        sys.exit(__doc__)
