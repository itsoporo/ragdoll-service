"""Draws the shop front's dirt and SALE posters (Street.art places them: src/client/StreetData.luau) and the filth inside
(Repairs.art places it: src/client/FilthData.luau), with a preview of each.

    python tools/street/art.py <folder with PermanentMarker-Regular.ttf and PatrickHand-Regular.ttf> [out dir]

Both fonts are the open copies Roblox Studio ships (content/fonts); only pictures of the words end up in the game. Needs numpy,
scipy, Pillow and the zstd command. Everything is drawn at 3x and shrunk; seeds are fixed, so a rebuild gives the same art.
With an out dir every picture is also written there as <name>.png (tools/blender/render_walk.py hangs them in its renders).
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter, zoom

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "logo"))
from sprites import index, write

FONTS = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("MESH_SCRATCH", os.path.join(HERE, "..", "blender", "_out"))
S = 3
INK, RED, BLUE, PURPLE, YELLOW, PAPER, PINK, CARD = "#2A2140", "#D8323C", "#2E56B8", "#6F52D9", "#FFD23F", "#F7F0DC", "#FF9BB3", "#C99A62"
SKIN = "#F2C6A0"


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def noise(w, h, cell, seed, wrap=False):
    """Soft noise 0..1; wrap = tiles sideways."""
    r = np.random.default_rng(seed).random((h, w))
    n = gaussian_filter(r, cell, mode=("nearest", "wrap") if wrap else "nearest")
    lo, hi = np.percentile(n, (1, 99))
    return np.clip((n - lo) / (hi - lo), 0, 1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Sheet:
    """A picture in final pixels, drawn at S times the size."""

    def __init__(s, w, h, seed, fill=None):
        s.w, s.h, s.r = w, h, np.random.default_rng(seed)
        s.im = Image.new("RGBA", (w * S, h * S), rgb(fill) + (255,) if fill else (42, 33, 64, 0))

    def over(s, layer):
        s.im = Image.alpha_composite(s.im, layer)

    def layer(s):
        l = Image.new("RGBA", s.im.size, (0, 0, 0, 0))
        return l, ImageDraw.Draw(l)

    def brush(s, pts, width, color, wob=0.6, a=255, dry=0.0):
        """One stroke of a loaded brush through the points (Catmull-Rom), never quite straight, never quite even."""
        P = np.array([pts[0], *pts, pts[-1]], float)
        path = [0.5 * ((2 * P[i]) + (P[i + 1] - P[i - 1]) * t + (2 * P[i - 1] - 5 * P[i] + 4 * P[i + 1] - P[i + 2]) * t * t + (3 * P[i] - P[i - 1] - 3 * P[i + 1] + P[i + 2]) * t ** 3)
                for i in range(1, len(P) - 2) for t in np.linspace(0, 1, 40)]
        l, d = s.layer(); ph = s.r.random(3) * 9
        for k, (x, y) in enumerate(path):
            u = k / len(path)
            q = width / 2 * (1 + 0.10 * math.sin(u * 9 + ph[0]) + 0.05 * math.sin(u * 31 + ph[1])) * (1 - 0.25 * max(0, u - 0.85) / 0.15)
            x, y = x + wob * math.sin(u * 7 + ph[2]), y + wob * math.cos(u * 6 + ph[0])
            d.ellipse([(x - q) * S, (y - q) * S, (x + q) * S, (y + q) * S], fill=rgb(color) + (a,))
        if dry:                                                 # bristles: the paper shows through towards the end of the stroke
            n = noise(s.w * S, s.h * S, 1.6, int(s.r.integers(1e6)))
            l.putalpha(ImageChops.multiply(l.getchannel("A"), Image.fromarray(np.where(n > 1 - dry, 40, 255).astype("uint8"))))
        s.over(l)

    def text(s, words, x, y, size, color, font="PermanentMarker", jitter=1.0, lean=0, center=True, wide=None):
        """Marker lettering, every letter on its own: a bit off the line, a bit turned. x, y = middle of the line."""
        f = ImageFont.truetype(os.path.join(FONTS, font + "-Regular.ttf"), round(size * S))
        adv = [f.getlength(c) / S for c in words]; k = min(1, wide / sum(adv)) if wide else 1
        at = x - sum(adv) * k / 2 if center else x
        for c, a in zip(words, adv):
            if c != " ":
                g = Image.new("L", (round(size * S * 1.9),) * 2, 0)
                ImageDraw.Draw(g).text((g.width / 2, g.height / 2), c, font=f, fill=255, anchor="mm")
                z = 1 + s.r.uniform(-.05, .05) * jitter
                g = g.resize((max(1, round(g.width * k * z)), round(g.height * z)), Image.LANCZOS).rotate(s.r.uniform(-4, 4) * jitter + lean, Image.BICUBIC, True)
                l, _ = s.layer()
                cx, cy = at + a * k / 2, y + s.r.uniform(-.045, .045) * size * jitter - math.tan(math.radians(lean)) * (at + a * k / 2 - x)
                l.paste(Image.new("RGBA", g.size, rgb(color) + (255,)), (round(cx * S - g.width / 2), round(cy * S - g.height / 2)), g)
                s.over(l)
            at += a * k

    def drip(s, x, y, length, width, color):
        s.brush([(x, y), (x + .4, y + length * .6), (x, y + length)], width, color, .2)
        l, d = s.layer(); q = width * .75
        d.ellipse([(x - q) * S, (y + length - q) * S, (x + q) * S, (y + length + q * 1.3) * S], fill=rgb(color) + (255,)); s.over(l)

    def sheet(s, color, inset=5, tear=2.0, seed=0, shade=0.10):
        """A sheet of paper, not cut straight, a bit wavy, with its shadow on the wall."""
        l, d = s.layer(); w, h, n = s.w - inset * 2, s.h - inset * 2, 26
        e = lambda: s.r.uniform(-tear, tear) * .5
        ring = [(inset + w * i / n, inset + e()) for i in range(n)] + [(inset + w + e(), inset + h * i / n) for i in range(n)]
        ring += [(inset + w * (1 - i / n), inset + h + e()) for i in range(n)] + [(inset + e(), inset + h * (1 - i / n)) for i in range(n)]
        d.polygon([(a * S, b * S) for a, b in ring], fill=(255,) * 4)
        mask = l.getchannel("A")
        sh = Image.new("RGBA", s.im.size, (30, 20, 40, 0))
        sh.putalpha(ImageChops.offset(mask, S * 2, S * 3).filter(ImageFilter.GaussianBlur(S * 1.3)).point(lambda v: v * 110 // 255))
        s.over(sh)
        H, W = s.h * S, s.w * S
        yy, xx = np.mgrid[0:H, 0:W] / S
        fold = shade * .6 * (np.exp(-((yy - s.h * .5) / 1.2) ** 2) - np.exp(-((yy - s.h * .5 - 2.2) / 1.5) ** 2) + .7 * (np.exp(-((xx - s.w * .5) / 1.2) ** 2) - np.exp(-((xx - s.w * .5 - 2.2) / 1.5) ** 2)))
        tone = 1 - fold - shade * smooth(.55, 1, noise(W // 6 + 1, H // 6 + 1, 9, seed + 5).repeat(6, 0).repeat(6, 1)[:H, :W])
        px = np.clip(np.array(rgb(color))[None, None] * tone[..., None], 0, 255)
        s.over(Image.merge("RGBA", [*Image.fromarray(px.astype("uint8")).split(), mask]))
        s.paper = mask

    def tape(s, x, y, w, h, deg, color=(236, 226, 176), a=205):
        t = Image.new("RGBA", (w * S, h * S), color + (a,)); d = ImageDraw.Draw(t)
        for i in range(0, w * S, S * 5):
            d.line([(i, 0), (i + S * 2, h * S)], fill=tuple(v - 14 for v in color) + (a,), width=S)
        t = t.rotate(deg, Image.BICUBIC, True); l, _ = s.layer()
        l.paste(t, (round(x * S - t.width / 2), round(y * S - t.height / 2))); s.over(l)

    def dirt(s, amount, seed, color=(92, 66, 40), cell=16):
        """Smudges over what is there already."""
        H, W = s.h * S, s.w * S
        n = zoom(noise(W // 3 + 2, H // 3 + 2, cell, seed), 3, order=1)[:H, :W]
        l = np.zeros((H, W, 4), "uint8"); l[..., :3] = color; l[..., 3] = (np.round(smooth(.55, 1, n) * 6) / 6 * 255 * amount)
        l = Image.fromarray(l); l.putalpha(ImageChops.multiply(l.getchannel("A"), s.im.getchannel("A"))); s.over(l)

    def done(s):
        a = np.asarray(s.im, float); pre = a.copy(); pre[..., :3] *= a[..., 3:] / 255
        pre = pre.reshape(s.h, S, s.w, S, 4).mean((1, 3))
        out = np.concatenate([pre[..., :3] * 255 / np.maximum(pre[..., 3:], 1e-6), pre[..., 3:]], -1)
        out[out[..., 3] < 3] = (42, 33, 64, 0)
        return out


# Big brush letters on a 1 x 1.3 box, stroke by stroke, the way somebody in a hurry paints them.
BIG = {
    "S": [[(.86, .2), (.55, .02), (.16, .2), (.3, .52), (.72, .7), (.82, 1.04), (.45, 1.28), (.08, 1.1)]],
    "A": [[(.08, 1.28), (.3, .6), (.5, .02)], [(.5, .02), (.72, .62), (.96, 1.3)], [(.2, .86), (.55, .8), (.84, .84)]],
    "L": [[(.2, .02), (.17, .6), (.18, 1.2)], [(.18, 1.22), (.5, 1.24), (.88, 1.17)]],
    "E": [[(.17, .06), (.2, .6), (.16, 1.24)], [(.17, .08), (.5, .06), (.88, .02)], [(.2, .62), (.5, .62), (.74, .58)], [(.16, 1.24), (.5, 1.26), (.92, 1.2)]],
    "!": [[(.42, .0), (.4, .45), (.38, .86)], [(.37, 1.2), (.4, 1.22)]],
}


def big(s, words, x, y, w, h, thick, color, gap=.16, under=None, drips=(), dry=.12, lean=0.0):
    """words across the box at x, y (top left), w wide, h high."""
    cw = {c: (.45 if c == "!" else 1) for c in words}
    k = w / (sum(cw[c] for c in words) + gap * (len(words) - 1))
    for pas in ([under] if under else []) + [None]:
        at = x
        for i, c in enumerate(words):
            up = -h * .05 * (i % 2) - lean * (at - x)
            for st in BIG[c]:
                pts = [(at + px * k + (pas[1] if pas else 0), y + up + py / 1.3 * h + (pas[2] if pas else 0)) for px, py in st]
                s.brush(pts, thick * (1.0 if not pas else pas[3]), pas[0] if pas else color, thick * .07, dry=0 if pas else dry)
            at += (cw[c] + gap) * k
    for dx, dy, l in drips:
        s.drip(x + dx, y + dy, l, thick * .24, color)


def head(s, x, y, r):
    """The model customer: one side mown, the other not."""
    def shape(pts, fill, width=3.2, closed=True):
        l, d = s.layer(); q = [(a * S, b * S) for a, b in pts]
        d.polygon(q, fill=rgb(fill) + (255,)); s.over(l)
        s.brush(pts + ([pts[0]] if closed else []), width, INK, .4)
    ring = lambda cx, cy, rx, ry, n=18, a0=0, a1=2 * math.pi: [(cx + rx * math.cos(a0 + (a1 - a0) * i / n), cy + ry * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    shape(ring(x + r * 1.0, y + r * .1, r * .22, r * .28, 10), SKIN)
    shape(ring(x - r * 1.0, y + r * .1, r * .22, r * .28, 10), SKIN)
    shape(ring(x, y, r, r * 1.12), SKIN)
    shaggy = [(x + r * .02, y - r * .55), (x - r * .05, y - r * 1.5), (x - r * .4, y - r * 1.75), (x - r * .62, y - r * 1.42), (x - r * 1.05, y - r * 1.5), (x - r * 1.12, y - r * 1.02), (x - r * 1.5, y - r * .8),
              (x - r * 1.22, y - r * .42), (x - r * 1.45, y - r * .02), (x - r * .98, y - r * .02), (x - r * .8, y - r * .5), (x - r * .4, y - r * .42)]
    shape(shaggy, "#8A4B2D")
    for i in range(6):                                          # what is left on the other side
        a = -1.35 + i * .24; s.brush([(x + r * math.cos(a), y + r * 1.12 * math.sin(a)), (x + r * 1.16 * math.cos(a), y + r * 1.3 * math.sin(a))], 2, INK, 0)
    for sx in (-.36, .36):
        l, d = s.layer(); q = r * .22
        d.ellipse([(x + sx * r - q) * S, (y - .12 * r - q * 1.15) * S, (x + sx * r + q) * S, (y - .12 * r + q * 1.15) * S], fill=(255,) * 4, outline=rgb(INK) + (255,), width=S * 2)
        q *= .42; d.ellipse([(x + sx * r - q) * S, (y - .06 * r - q) * S, (x + sx * r + q) * S, (y - .06 * r + q) * S], fill=rgb(INK) + (255,)); s.over(l)
    s.brush([(x - r * .42, y + r * .45), (x, y + r * .74), (x + r * .44, y + r * .42)], 3.2, INK)
    s.brush([(x - r * .05, y + r * .1), (x + r * .12, y + r * .26), (x - r * .04, y + r * .3)], 2.4, INK)


ART = {}
def art(f):
    ART[f.__name__] = f


@art
def banner():                                                   # an old bed sheet over the door
    s = Sheet(480, 188, 1); s.sheet("#F2EAD6", 6, 5, 1, .16)
    big(s, "SALE!", 40, 22, 400, 78, 19, RED, under=(YELLOW, 4, 4, 1.12), drips=((8, 70, 16), (166, 70, 13), (344, 70, 18)), lean=-.008)
    s.text("EVERYTHING MUST GO", 240, 137, 33, INK, wide=410, lean=1)
    s.text("(especially hair)", 246, 165, 22, PURPLE, wide=240, lean=1)
    s.dirt(.5, 3)
    for x, y, d in ((16, 14, -42), (464, 12, 40), (15, 172, 44), (466, 174, -40)): s.tape(x, y, 40, 13, d, (150, 152, 158), 255)
    return s


@art
def oneside():
    s = Sheet(200, 272, 2); s.sheet("#FFE36B", 7, 2.5, 2)
    s.text("BUY 1 SIDE", 100, 34, 33, INK, wide=172, lean=2)
    head(s, 100, 126, 40)
    s.brush([(150, 88), (163, 76), (176, 80)], 3, RED); s.text("wow", 163, 64, 17, RED, lean=12)
    s.text("GET 1 SIDE", 100, 198, 28, INK, wide=160, lean=-1)
    s.text("FREE!", 100, 234, 47, RED, wide=150, lean=2)
    s.brush([(38, 256), (90, 252), (164, 254)], 3.4, RED)
    s.dirt(.35, 7); s.tape(100, 9, 52, 15, 3); s.tape(16, 262, 32, 12, 42)
    return s


@art
def half():
    s = Sheet(200, 272, 3); s.sheet("#F7F0DC", 7, 2.5, 4)
    l, d = s.layer(); c = [(100 + (88 if i % 2 else 70) * math.cos(i * math.pi / 14), 88 + (78 if i % 2 else 61) * math.sin(i * math.pi / 14)) for i in range(28)]
    d.polygon([(a * S, b * S) for a, b in c], fill=rgb(PINK) + (255,)); s.over(l); s.brush(c + c[:1], 2.6, RED, .3)
    s.text("50%", 99, 72, 60, INK, wide=122, lean=4); s.text("OFF", 104, 119, 38, INK, lean=4)
    s.text("ALL HAIR", 100, 180, 34, BLUE, wide=164)
    s.text("we keep the", 100, 214, 22, INK, lean=1, wide=150); s.text("other 50%", 102, 240, 22, INK, lean=1, wide=132)
    s.dirt(.4, 11); s.tape(18, 14, 34, 13, 40); s.tape(182, 14, 34, 13, -42); s.tape(184, 260, 30, 12, 42)
    return s


@art
def ends():
    s = Sheet(176, 224, 4); s.sheet("#BFE3D6", 7, 2.5, 6)
    s.text("SALE ENDS", 88, 34, 30, INK, wide=146, lean=-2)
    for i, day in enumerate(("MONDAY", "FRIDAY", "TOMORROW")):
        y = 72 + i * 32
        s.text(day, 86 + (i % 2) * 6, y, 24, BLUE, wide=118, lean=1)
        s.brush([(26 + i * 4, y + 3), (90, y - 3 + i * 3), (152 - i * 3, y + 1)], 4.4, RED); s.brush([(30, y + 8), (100, y + 4), (146, y + 7)], 3.2, RED)
    s.text("someday", 90, 180, 38, RED, wide=136, lean=5)
    s.dirt(.4, 14); s.tape(88, 9, 48, 14, -4)
    return s


@art
def board():                                                    # chalk on the A-board; the frame is a part of its own
    s = Sheet(192, 256, 5, "#2F3B3A")
    H, W = 256 * S, 192 * S
    n = np.round(smooth(.35, 1, zoom(noise(W // 6, H // 6, 6, 21), 6, order=1)[:H, :W]) * 5) / 5          # wiped, never washed
    l = np.zeros((H, W, 4), "uint8"); l[..., :3] = (206, 214, 206); l[..., 3] = n * 46; s.over(Image.fromarray(l))
    chalk = "#F6F3E6"
    big(s, "SALE", 20, 18, 152, 66, 12, "#FFE36B", dry=.3)
    s.text("this is why", 96, 108, 22, chalk, wide=140, lean=1); s.text("there is", 78, 132, 22, chalk, wide=100); s.text("a LINE", 98, 162, 34, PINK, wide=130, lean=-2)
    s.brush([(164, 212), (110, 204), (34, 214)], 8, chalk, dry=.25); s.brush([(62, 192), (44, 204), (28, 215)], 8, chalk, dry=.25); s.brush([(28, 215), (48, 224), (64, 238)], 8, chalk, dry=.25)
    s.dirt(.22, 23, (200, 206, 200), 9)
    return s


@art
def window():                                                   # splashed on the glass itself
    s = Sheet(320, 150, 6)
    big(s, "SALE", 22, 20, 272, 100, 25, "#E8443F", dry=.2, under=("#FFFDF2", 0, 0, 1.45), drips=((52, 92, 22), (236, 96, 16)))
    return s


@art
def peel():                                                     # plaster gone, bricks behind it
    w = h = 224; s = Sheet(w, h, 7); W = w * S
    yy, xx = np.mgrid[0:W, 0:W] / S
    ang = np.arctan2(yy - 112, xx - 112); r = np.random.default_rng(31)
    edge = 74 + sum(a * np.sin(ang * k + p) for k, a, p in ((2, 13, .4), (3, 10, 2.1), (5, 5, 1.0), (9, 3, 4.0), (17, 1.8, 2.5), (31, 1.2, 0.5)))
    d = np.hypot((xx - 112) * .92, (yy - 112) * 1.04) - edge - 8                                             # < 0 = hole
    out = np.zeros((W, W, 4))
    bh, bw = 15.5, 35.0
    row = np.floor(yy / bh); col = np.floor((xx + (row % 2) * bw / 2) / bw)
    fy, fx = yy % bh, (xx + (row % 2) * bw / 2) % bw
    mortar = (fy < 2.6) | (fx < 2.6)
    tone = r.random((40, 40))[row.astype(int) % 40, col.astype(int) % 40]
    brick = np.array([[168, 78, 56], [184, 94, 64], [146, 66, 54], [196, 112, 80]])[(tone * 4).astype(int)]
    lit = np.where(fy < 4.4, 1.12, np.where(fy > bh - 1.8, .84, 1.0)) * (1 - .12 * np.round(smooth(.4, 1, zoom(noise(W // 3, W // 3, 5, 8), 3, order=1)[:W, :W]) * 3) / 3)
    inside = np.where(mortar[..., None], np.array([150, 134, 118])[None, None], np.clip(brick * lit[..., None], 0, 255))
    under = smooth(0, 1, np.clip(1 + d / 9, 0, 1)) * (yy + (xx - 112) * -.3 < 112)                         # the plaster's edge throws a shadow on the bricks
    inside = inside * (1 - .5 * np.round(under * 4)[..., None] / 4)
    hole, rim = d < 0, (d >= 0) & (d < 4.2 + 2 * np.sin(ang * 11))
    out[hole, :3] = inside[hole]; out[hole, 3] = 255
    out[rim, :3] = np.where((yy > 112)[..., None], (250, 240, 216), (214, 198, 168))[rim]; out[rim, 3] = 255
    s.im = Image.fromarray(out.astype("uint8"))
    for a, l in ((-2.5, 44), (-.7, 52), (.55, 38), (1.9, 34), (2.9, 40)):                                 # cracks run on into the wall
        x, y = 112 + 78 * math.cos(a), 112 + 66 * math.sin(a); pts = [(x, y)]
        for i in range(5):
            a2 = a + r.uniform(-.8, .8); x, y = x + l / 5 * math.cos(a2), y + l / 5 * math.sin(a2); pts.append((x, y))
        s.brush(pts, 2.4, "#5E4A3C", 0, 215)
        s.brush([pts[2], (pts[2][0] + 9 * math.cos(a + 1.1), pts[2][1] + 9 * math.sin(a + 1.1)), (pts[2][0] + 15 * math.cos(a + .8), pts[2][1] + 15 * math.sin(a + .8))], 1.6, "#5E4A3C", 0, 200)
    return s


def soft(w, h, seed, make):
    """A picture made of one or two colours and an alpha in few steps: small when packed."""
    s = Sheet(w, h, seed); yy, xx = np.mgrid[0:h, 0:w].astype(float)
    a, color = make(xx, yy, np.random.default_rng(seed))
    px = np.zeros((h, w, 4)); px[..., :3] = color; px[..., 3] = np.round(np.clip(a, 0, 1) * 20) / 20 * 255
    s.done = lambda: px
    return s


@art
def drips():                                                    # soot and rust running down from an edge; tiles sideways
    def make(x, y, r):
        w, h = 256, 128
        a = .5 * np.exp(-y / 9) + .16 * np.exp(-y / 40)
        for _ in range(26):
            cx, wd, ln, k = r.uniform(0, w), r.uniform(1.5, 7), r.uniform(18, 118), r.uniform(.14, .42)
            dx = (x - cx - 1.6 * np.sin(y / 17 + cx) + w / 2) % w - w / 2
            a = a + k * np.exp(-(dx / wd) ** 2) * np.clip(1 - y / ln, 0, 1) ** .7
        rust = np.exp(-(((x - 150 + 128) % 256 - 128) / 22) ** 2)[..., None]
        return np.minimum(a, .72) * (.72 + .4 * noise(w, h, 5, 3, True)), np.array([70, 56, 44]) * (1 - rust) + np.array([140, 74, 34]) * rust
    return soft(256, 128, 8, make)


@art
def grime():                                                    # what the street throws up at the foot of a wall; tiles sideways
    def make(x, y, r):
        w, h = 256, 96
        n, f = noise(w, h, 9, 5, True), noise(w, h, 2.2, 6, True)
        a = .85 * smooth(h * (.18 + .42 * n), h * 1.0, y) + .3 * smooth(.72, .95, f) * smooth(10, 90, y)
        for _ in range(30):                                      # splashes
            cx, cy, q = r.uniform(0, w), h - r.exponential(24), r.uniform(1, 3.4)
            a = np.maximum(a, .55 * (np.hypot((x - cx + w / 2) % w - w / 2, y - cy) < q))
        color = np.zeros((h, w, 3)) + (58, 44, 32)
        for _ in range(9):                                       # scuffs: shoe rubber, and paint knocked off
            cx, cy, l, t, up = r.uniform(0, w), r.uniform(18, 80), r.uniform(10, 26), r.uniform(-.4, .4), r.random() > .55
            dx, dy = (x - cx + w / 2) % w - w / 2, y - cy
            u, v = dx * math.cos(t) + dy * math.sin(t), dy * math.cos(t) - dx * math.sin(t) + r.uniform(-.006, .006) * dx * dx
            m = (abs(u) < l) & (abs(v) < 1.7 * (1 - (u / l) ** 2) + .3)
            a = np.where(m, .75, a); color[m] = (206, 196, 172) if up else (36, 30, 34)
        return a, color
    return soft(256, 96, 9, make)


@art
def doorwear():                                                 # a door leaf: kicked at the bottom, greasy at the edges where hands push it
    def make(x, y, r):
        w, h = 96, 316
        n, f = noise(w, h, 7, 8), noise(w, h, 1.6, 9)
        a = .62 * smooth(h * .82 + 26 * (n - .5), h, y) + .42 * np.exp(-((np.minimum(x, w - 1 - x) - 3) / 12) ** 2 - ((y - 178) / 44) ** 2) * (.6 + .6 * n) + .28 * np.exp(-y / 14) * n
        a = a + .30 * np.exp(-np.minimum(x, w - 1 - x) / 3.0)
        color = np.zeros((h, w, 3)) + (44, 28, 22)
        for _ in range(34):                                      # scratches down to bare wood, most of them at boot height
            cx, cy, l, t = r.uniform(4, w - 4), h - r.exponential(46) - 6, r.uniform(4, 15), r.uniform(-1.1, 1.1)
            u, v = (x - cx) * math.cos(t) + (y - cy) * math.sin(t), (y - cy) * math.cos(t) - (x - cx) * math.sin(t)
            m = (abs(u) < l) & (abs(v) < .9)
            a = np.where(m, .8, a); color[m] = (206, 158, 110)
        chips = (f > .93) & ((n > .62) | (y > h * .86))         # flaked paint
        a = np.where(chips, .85, a); color[chips] = (196, 146, 98)
        return a, color
    return soft(96, 316, 10, make)


@art
def paving():                                                   # seen from the camera: image top = the wall
    def make(x, y, r):
        w, h = 420, 200
        n, f = noise(w, h, 15, 11), noise(w, h, 4, 12)
        a = .34 * smooth(.52, .95, n) + .5 * np.exp(-y / 13) * (.5 + .7 * f)
        color = np.zeros((h, w, 3)) + (52, 46, 44)
        for cx, cy, q, k in ((305, 128, 30, .5), (92, 150, 22, .42), (210, 60, 17, .34)):                 # puddles that dried
            d = np.hypot((x - cx) / 1.5, y - cy) + 7 * (f - .5) + 5 * (n - .5)
            a = np.maximum(a, k * .5 * smooth(q + 3, q - 5, d) + k * .5 * np.exp(-((d - q) / 3) ** 2))
        def crack(px, py, t, l, wd):
            nonlocal a
            for _ in range(int(l / 5)):
                t2 = t + r.uniform(-.9, .9); qx, qy = px + 7 * math.cos(t2), py + 4.2 * math.sin(t2)
                ux, uy = qx - px, qy - py; k = np.clip(((x - px) * ux + (y - py) * uy) / (ux * ux + uy * uy), 0, 1)
                m = np.hypot(x - px - k * ux, y - py - k * uy); a = np.maximum(a, .85 * np.clip(wd - m + .5, 0, 1)); px, py = qx, qy
                if r.random() < .16 and l > 40: crack(px, py, t + r.choice((-1, 1)) * 1.0, l * .35, wd * .7)
        crack(20, 40, .5, 170, 1.2); crack(400, 30, 2.5, 120, 1.1); crack(230, 190, -.7, 90, 1.0)
        gum = [(150, 92, 4.6), (172, 104, 3.2), (268, 84, 3.6), (60, 96, 4), (356, 120, 4.2), (118, 170, 4.4), (330, 176, 3.6), (200, 140, 4), (388, 74, 3.2), (246, 158, 4.8)]
        for i, (cx, cy, q) in enumerate(gum):                   # chewed and trodden flat; two are still pink
            d = np.hypot((x - cx) / 1.45, y - cy) + 1.6 * (f - .5); m = d < q
            c = np.array([(240, 122, 158), (74, 66, 70), (206, 200, 188), (74, 66, 70), (64, 58, 62)][i % 5])
            color[m] = c; a[m] = .95; e = m & (d > q - 1.5) & (y > cy); color[e] = c * .72
        return a, color
    return soft(420, 200, 11, make)


# ---- what a poor shop is made of: the repairs of shared/Repairs take these down again
def dist(s):
    yy, xx = np.mgrid[0:s.h * S, 0:s.w * S] / S
    return xx, yy


def lumpy(s, xx, yy, cx, cy, rx, ry, seed, rough=.10):
    """< 0 inside a hole or a puddle that nobody drew with a compass; in pixels, roughly."""
    a = np.arctan2((yy - cy) / ry, (xx - cx) / rx); r = np.random.default_rng(seed)
    edge = 1 + sum(rough / k ** .7 * r.uniform(.5, 1) * np.sin(a * k + r.uniform(0, 6)) for k in (2, 3, 4, 5, 7, 11))
    return (np.hypot((xx - cx) / rx, (yy - cy) / ry) - edge) * min(rx, ry)


def paint_in(s, m, color, a=255):
    l = np.zeros((*m.shape, 4), "uint8"); l[..., :3] = np.clip(color, 0, 255); l[..., 3] = np.clip(np.asarray(m, float), 0, 1) * a
    s.over(Image.fromarray(l))


def crack(s, x, y, t, l, wd, color=INK, a=235, bend=.7):
    pts = [(x, y)]
    for _ in range(4):
        t2 = t + s.r.uniform(-bend, bend); x, y = x + l / 4 * math.cos(t2), y + l / 4 * math.sin(t2); pts.append((x, y))
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        lay, d = s.layer(); d.line([p[0] * S, p[1] * S, q[0] * S, q[1] * S], fill=rgb(color) + (a,), width=max(1, round(wd * (1 - i * .2) * S))); s.over(lay)
    return pts


@art
def pothole():                                                  # the pavement broken through, rubble and rain in it; image top = the wall
    s = Sheet(256, 150, 41); xx, yy = dist(s)
    for i, t in enumerate(np.linspace(0, 2 * math.pi, 9)[:-1]):
        crack(s, 128 + 84 * math.cos(t), 74 + 42 * math.sin(t), t + s.r.uniform(-.3, .3), s.r.uniform(18, 36), 2.4, "#4A4240")
    d = lumpy(s, xx, yy, 128, 75, 92, 48, 3)
    paint_in(s, d < 7, (222, 216, 206)); paint_in(s, d < 3.4, (120, 112, 108))                      # the broken rim, lit
    n = zoom(noise(258, 152, 5, 4), 3, order=1)[:s.h * S, :s.w * S]
    paint_in(s, d < 0, np.where((n > .5)[..., None], (74, 60, 54), (58, 46, 44)))
    paint_in(s, (d < 0) & (lumpy(s, xx, yy + -13, 128, 75, 92, 48, 3) > 0), (36, 27, 32))            # the near side of the rim throws no light in: a deep edge
    w = lumpy(s, xx, yy, 132, 84, 58, 24, 8)
    paint_in(s, w < 2.5, (44, 34, 38)); paint_in(s, w < 0, (96, 140, 164)); paint_in(s, (w < -5) & (yy < 82 + 5 * np.sin(xx / 17)), (138, 182, 198))
    for x0, x1, y in ((104, 126, 78), (134, 142, 76), (142, 164, 88)): s.brush([(x0, y), ((x0 + x1) / 2, y - 1.5), (x1, y)], 2.6, "#E4F4F4", 0)
    for x, y, q in ((56, 70, 8), (72, 98, 6), (196, 92, 8), (206, 66, 6), (88, 52, 6), (168, 48, 5), (24, 104, 5), (236, 112, 5.5), (120, 138, 5)):
        k = lumpy(s, xx, yy, x, y, q * 1.25, q * .9, int(x)); paint_in(s, k < 1.6, (42, 33, 40)); paint_in(s, k < 0, (150, 142, 136)); paint_in(s, (k < 0) & (yy < y - q * .1), (196, 190, 182))
    return s


@art
def patch():                                                    # the same place, filled
    s = Sheet(256, 150, 42); xx, yy = dist(s)
    d = np.maximum(abs(xx - 128 + 3 * np.sin(yy / 19)) - 100, abs(yy - 75 + 2.4 * np.sin(xx / 23)) - 52)
    n = zoom(noise(258, 152, 1.6, 6), 3, order=1)[:s.h * S, :s.w * S]
    paint_in(s, d < 0, (112, 106, 110)); paint_in(s, d < -4, np.where((n > .62)[..., None], (150, 144, 144), (138, 132, 134)))
    for x in (60, 104, 150, 196): s.brush([(x, 34), (x + 5, 75), (x - 1, 116)], 2, "#7C7678", .6, 150)
    return s


@art
def puddle():                                                   # brown water with the sky in it
    s = Sheet(256, 128, 43); xx, yy = dist(s)
    d = np.minimum(lumpy(s, xx, yy, 112, 62, 84, 36, 12, .13), lumpy(s, xx, yy, 196, 84, 38, 20, 13, .12))
    paint_in(s, smooth(11, 1, d), (62, 52, 48), 150); paint_in(s, d < 0, (92, 104, 104)); paint_in(s, d < -4, (112, 136, 140))
    paint_in(s, (d < -8) & (yy < 60 + 7 * np.sin(xx / 21)), (150, 186, 194))
    for x0, x1, y in ((58, 104, 48), (112, 126, 46), (84, 148, 60), (178, 204, 82)): s.brush([(x0, y), ((x0 + x1) / 2, y - 2), (x1, y)], 3, "#EAF6F2", 0)
    s.brush([(120, 78), (136, 74), (150, 80), (138, 85), (120, 78)], 3.2, "#8C6A3C", .4); s.brush([(116, 80), (150, 78)], 1.4, "#5E4426", 0)      # a leaf
    for x, y, q in ((70, 74, 5), (76, 70, 3.4), (166, 58, 4)):
        l, dr = s.layer(); dr.ellipse([(x - q) * S, (y - q * .7) * S, (x + q) * S, (y + q * .7) * S], outline=(226, 240, 238, 230), width=S); s.over(l)
    return s


def glass(w, h, seed, hits, tapes):
    """Cracks from where it was hit, held with duct tape; everything else is see-through."""
    s = Sheet(w, h, seed)
    for x, y, reach, n in hits:
        T = np.sort(s.r.uniform(0, 2 * math.pi, n) * .35 + np.linspace(0, 2 * math.pi, n, endpoint=False)); rays_ = []
        for i, t in enumerate(T):
            rays_.append(crack(s, x, y, t, reach * s.r.uniform(.65, 1.15), 3.0, "#3E4A5E", 240, .28))
        for k in (1, 2):                                        # rings between the spokes
            for i in range(n):
                if s.r.random() < (.95, .55)[k - 1]:
                    p, q = rays_[i][k], rays_[(i + 1) % n][k]
                    l, d = s.layer(); d.line([p[0] * S, p[1] * S, q[0] * S, q[1] * S], fill=rgb("#4E5C70") + (225,), width=round(2.0 * S)); s.over(l)
                    if s.r.random() < .5:
                        l, d = s.layer(); d.polygon([(a * S, b * S) for a, b in (rays_[i][k - 1], p, q)], fill=(255, 255, 255, 96)); s.over(l)
        for i, r_ in enumerate(rays_):                          # the light catches one side of every crack
            l, d = s.layer(); d.line([((a + 2) * S, (b + 1.6) * S) for a, b in r_], fill=(255, 255, 255, 190), width=round(1.3 * S)); s.over(l)
        l, d = s.layer(); d.polygon([((x + q * math.cos(t)) * S, (y + q * math.sin(t)) * S) for t, q in zip(np.linspace(0, 6.28, 11)[:-1], s.r.uniform(5, 11, 10))], fill=rgb(INK) + (255,)); s.over(l)
    for x, y, l_, wd, deg in tapes:                             # duct tape: silver, wrinkled, torn at the ends
        t = Image.new("RGBA", (round(l_ * S), round(wd * S)), (0, 0, 0, 0)); d = ImageDraw.Draw(t); W, H = t.size
        z = lambda x0: [(x0 + (S * 2.2 if i % 2 else 0) * (1 if x0 == 0 else -1), H * i / 6) for i in range(7)]
        ring = z(0) + z(W - 1)[::-1]
        d.polygon(ring, fill=(146, 150, 160, 255)); d.rectangle([S * 3, H * .12, W - S * 3, H * .34], fill=(186, 190, 198, 255)); d.rectangle([S * 3, H * .84, W - S * 3, H - 1], fill=(112, 114, 128, 255))
        for i in range(int(l_ / 13)):
            q = s.r.uniform(.05, .95) * W; d.line([q, H * .1, q + s.r.uniform(-9, 9) * S, H * .9], fill=(116, 118, 132, 255), width=S)
        t = t.rotate(deg, Image.BICUBIC, True)
        sh = Image.new("RGBA", t.size, (30, 24, 44, 0)); sh.putalpha(t.getchannel("A").point(lambda v: v * 80 // 255))
        for im, o in ((sh, 2), (t, 0)):
            l, _ = s.layer(); l.paste(im, (round((x + o) * S - t.width / 2), round((y + o) * S - t.height / 2))); s.over(l)
    return s


@art
def shopglass():                                                # one shop window
    return glass(352, 190, 44, ((112, 82, 92, 11), (292, 142, 44, 8)), ((112, 82, 150, 17, 38), (112, 84, 146, 17, -36), (292, 142, 74, 14, 12), (30, 24, 66, 14, 45)))


@art
def pane():                                                     # one window of the room
    return glass(224, 168, 45, ((130, 72, 78, 10),), ((130, 72, 128, 16, 34), (128, 74, 122, 16, -40)))


@art
def mold():                                                     # grows from the top edge of the picture
    def make(x, y, r):
        w, h = 224, 160; a = np.zeros((h, w)); color = np.zeros((h, w, 3)) + (58, 70, 46)
        n, f = noise(w, h, 10, 51), noise(w, h, 2.4, 52)
        reach = 1 - np.hypot((x - w / 2) / (w * .5), y / (h * .94))
        a = .62 * smooth(.02, .5, reach + .5 * (n - .5)); color[n > .55] = (76, 92, 54)
        for _ in range(230):                                     # colonies, thicker towards the damp
            cx, cy = w / 2 + r.normal() * w * .20, abs(r.normal()) * h * .36; q = r.uniform(1.2, 7) * (1.15 - cy / h)
            if q <= .8 or not (q < cx < w - q) or cy > h - q: continue
            d = np.hypot(x - cx, y - cy) + 2.2 * (f - .5); c = [(30, 36, 30), (44, 58, 40), (98, 118, 66)][r.integers(3)]
            m = d < q; a = np.where(m, np.maximum(a, .92), a); color[m] = c
            if q > 4: m = (d < q) & (d > q - 1.5); color[m] = (142, 158, 104)
        return a, color
    return soft(224, 160, 51, make)


@art
def leakstain():                                                # brown water down a wall, ring in ring
    def make(x, y, r):
        w, h = 192, 256; f, n = noise(w, h, 3, 54), noise(w, h, 14, 55); a = np.zeros((h, w))
        for cx, l, wd, k in ((96, 236, 46, 1.0), (52, 150, 26, .8), (142, 176, 28, .85), (118, 110, 34, .7), (24, 70, 16, .6), (170, 90, 15, .6)):
            u = np.clip(y / l, 0, 1.3); half = wd * (1 - .45 * np.clip(u, 0, 1)) + 7 * (n - .5) + 3 * (f - .5)
            d = np.where(u < .82, abs(x - cx) - half, np.hypot(x - cx, (y - l * .82) * wd * .55 / (l * .18)) - half)
            a = np.maximum(a, k * (.34 * smooth(3, -5, d) + .46 * np.exp(-((d + 2) / 2.6) ** 2) + .24 * np.exp(-((d + 13) / 2) ** 2)))
        edge = smooth(0, 9, np.minimum(x, w - x))
        return a * (.75 + .5 * f) * edge, np.zeros((h, w, 3)) + (118, 74, 30) + (n > .6)[..., None] * np.array([-34, -20, -4])
    return soft(192, 256, 54, make)


@art
def ceilstain():                                                # the same water seen from below
    def make(x, y, r):
        w = 192; f, n = noise(w, w, 3, 57), noise(w, w, 14, 58); a = np.zeros((w, w))
        for cx, cy, q in ((96, 96, 74), (74, 110, 46), (118, 84, 26)):
            d = np.hypot(x - cx, y - cy) - q - 16 * (n - .5) - 4 * (f - .5)
            a = np.maximum(a, .26 * smooth(2, -6, d) + .5 * np.exp(-((d + 3) / 3) ** 2))
        m = np.hypot(x - 116, y - 86) < 9 + 4 * f; a = np.where(m, .9, a); c = np.zeros((w, w, 3)) + (124, 80, 36); c[m] = (56, 38, 28)
        return a * (.8 + .4 * f), c
    return soft(192, 192, 57, make)


@art
def peelpaint():                                                # paint hanging off in curls, two older colours under it
    s = Sheet(224, 224, 60); xx, yy = dist(s)
    d = np.minimum(lumpy(s, xx, yy, 104, 96, 70, 60, 61, .26), lumpy(s, xx, yy, 148, 156, 38, 34, 62, .24))
    paint_in(s, smooth(9, 0, d - 3), (70, 56, 44), 90)
    n = zoom(noise(226, 226, 7, 63), 3, order=1)[:s.h * S, :s.w * S]
    paint_in(s, d < 0, np.where((n > .62)[..., None], (150, 142, 124), np.where((n > .3)[..., None], (172, 164, 146), (128, 158, 152))))
    paint_in(s, (d < 0) & (d > -7) & (yy + .5 * xx < 175), (104, 90, 78), 190)                       # shadow under the paint's edge
    for x, y, w_, h_, t in ((56, 66, 34, 24, -.5), (118, 44, 30, 20, .25), (164, 82, 24, 26, .9), (84, 146, 32, 20, -.2), (176, 176, 20, 20, .6), (34, 116, 20, 26, -.9)):
        c, q = math.cos(t), math.sin(t); P = lambda a, b: ((x + a * c - b * q) * S, (y + a * q + b * c) * S)       # curls: lit back, dark roll
        for o, col in (((3, 5), (58, 46, 44, 120)), ((0, 0), (244, 234, 204, 255))):
            l, dr = s.layer(); dr.polygon([(a + o[0] * S, b + o[1] * S) for a, b in (P(-w_ * .5, -h_ * .5), P(w_ * .5, -h_ * .42), P(w_ * .42, h_ * .3), P(.1 * w_, h_ * .55), P(-w_ * .44, h_ * .28))], fill=col); s.over(l)
        a, b = P(-w_ * .44, h_ * .28), P(w_ * .42, h_ * .3); m = P(.1 * w_, h_ * .55)
        s.brush([(a[0] / S, a[1] / S), (m[0] / S, m[1] / S), (b[0] / S, b[1] / S)], 4.6, "#C2AE7E", 0); s.brush([(a[0] / S, a[1] / S - 1.6), (m[0] / S, m[1] / S - 1.6), (b[0] / S, b[1] / S - 1.6)], 1.8, "#FFF8E2", 0)
    for t in (.4, 1.9, 3.4, 5.2): crack(s, 104 + 74 * math.cos(t), 100 + 64 * math.sin(t), t, 30, 1.8, "#6E5C46", 210)
    return s


@art
def hands():                                                    # everybody leans here
    def make(x, y, r):
        w, h = 224, 176; f, n = noise(w, h, 2, 65), noise(w, h, 12, 66); a = .34 * smooth(.42, .9, n) * smooth(0, 26, np.minimum(np.minimum(x, w - x), np.minimum(y, h - y)))
        for cx, cy, t, z, k in ((62, 66, -.35, 1.0, .74), (150, 58, .3, 1.05, .66), (112, 124, -.05, .9, .5), (186, 122, .55, .95, .6)):
            u, v = ((x - cx) * math.cos(t) + (y - cy) * math.sin(t)) / z, ((y - cy) * math.cos(t) - (x - cx) * math.sin(t)) / z
            m = np.hypot(u / 15, (v - 5) / 17) - 1
            for i, (fx, fy, l) in enumerate(((-12, -16, 15), (-4, -21, 18), (4.5, -20, 17), (12, -14, 13), (20, 2, 12))):
                g = (.95 if i == 4 else (i - 1.5) * .16); uu, vv = (u - fx) * math.cos(g) + (v - fy) * math.sin(g), (v - fy) * math.cos(g) - (u - fx) * math.sin(g)
                m = np.minimum(m, np.hypot(uu / 4.4, vv / l * 1.05) - 1)
            a = np.maximum(a, k * smooth(.10, -.12, m) * (.55 + .7 * f)); a = np.maximum(a, k * .5 * smooth(1, 0, abs(u) / 16) * smooth(56, 14, v) * (v > 10) * f)      # and slides down
        return a, np.zeros((h, w, 3)) + (74, 50, 34)
    return soft(224, 176, 65, make)


@art
def floorgrime():                                               # trodden in, with the tracks of whoever did it
    def make(x, y, r):
        w = 288; f, n = noise(w, w, 2.4, 68), noise(w, w, 20, 69); out = np.minimum(np.minimum(x, w - x), np.minimum(y, w - y))
        a = .62 * smooth(.38, .92, n) * (.6 + .6 * f) * smooth(0, 44, out + 18 * (n - .5)); color = np.zeros((w, w, 3)) + (56, 44, 34)
        for i in range(7):                                       # a boot sole, then the other
            cx, cy = 60 + i * 27 + (13 if i % 2 else -13), 238 - i * 30 + (10 if i % 2 else -10); t = .74
            u, v = (x - cx) * math.cos(t) + (y - cy) * math.sin(t), (y - cy) * math.cos(t) - (x - cx) * math.sin(t)
            m = ((np.hypot(u / 8, (v + 7) / 13) < 1) | (np.hypot(u / 6.6, (v - 14) / 7) < 1)) & (np.mod(v + abs(u) * .5, 4.6) > 1.5)
            a = np.where(m, .74 * (.6 + .5 * f), a)
        for cx, cy, q in ((84, 74, 20), (206, 198, 26), (222, 62, 13)):      # cup rings, dried spills
            d = np.hypot(x - cx, y - cy) + 5 * (f - .5) - q; m = .7 * np.exp(-(d / 2) ** 2) + .24 * (d < 0); a = np.maximum(a, m); color[(d < 3)] = (104, 58, 30)
        return a, color
    return soft(288, 288, 68, make)


@art
def hair():                                                     # last month's haircuts
    s = Sheet(256, 200, 71)
    for cx, cy, q, col in ((78, 74, 48, "#3A2620"), (168, 62, 42, "#8A4B2D"), (128, 134, 52, "#241C26"), (204, 142, 34, "#C98B3E"), (46, 148, 30, "#6B3A2A")):
        xx, yy = dist(s); d = lumpy(s, xx, yy, cx, cy, q * .74, q * .46, int(cx), .2); paint_in(s, d < 0, rgb(col)); paint_in(s, (d < 0) & (d > -5) & (yy > cy), tuple(v * .66 for v in rgb(col)))
        for i in range(40):
            t, l = s.r.uniform(0, 6.28), q * s.r.uniform(.34, .84); x, y = cx + s.r.normal() * q * .30, cy + s.r.normal() * q * .19; b = s.r.uniform(-1.3, 1.3)
            pts = [(x, y), (x + l * .5 * math.cos(t), y + l * .32 * math.sin(t)), (x + l * math.cos(t + b), y + l * .6 * math.sin(t + b))]
            c = rgb(col); k = s.r.choice((.7, 1, 1.35)); s.brush(pts, 2.2, "#%02X%02X%02X" % tuple(min(255, int(v * k) + (6 if k > 1 else 0)) for v in c), 0)
    return s


@art
def litter():                                                   # gum, a plaster, a ticket, a bottle cap
    s = Sheet(192, 160, 73); xx, yy = dist(s)
    for x, y, q, c in ((40, 40, 13, "#F07A9E"), (150, 118, 11, "#7FC8B4"), (104, 24, 8, "#4A4246"), (24, 118, 9, "#4A4246"), (168, 58, 7, "#CEC8BC")):
        d = lumpy(s, xx, yy, x, y, q * 1.2, q, int(x) + 3, .2); paint_in(s, d < 2, rgb(INK), 230); paint_in(s, d < 0, rgb(c)); paint_in(s, (d < -2) & (yy < y - q * .2) & (xx < x + q * .4), np.minimum(np.array(rgb(c)) * 1.25 + 14, 255))
    s.brush([(40, 40), (58, 56), (62, 74), (78, 86)], 3, "#F07A9E", .3)
    s.brush([(84, 74), (122, 60)], 19, INK, 0); s.brush([(84, 74), (122, 60)], 15, "#E7B48A", 0); s.brush([(98, 69), (108, 65)], 14, "#F6DCC0", 0); s.brush([(100, 68), (106, 66)], 6, "#B8403A", 0)
    l, d = s.layer(); d.polygon([(a * S, b * S) for a, b in ((58, 106), (104, 98), (110, 128), (100, 126), (92, 132), (82, 129), (64, 136))], fill=rgb(PAPER) + (255,), outline=rgb(INK) + (255,), width=S * 2); s.over(l)
    for i in range(3): s.brush([(66, 112 + i * 7), (98 - i * 6, 107 + i * 7)], 2, "#8C8494", 0)
    paint_in(s, np.hypot(xx - 146, yy - 26) < 11 + 1.4 * np.sin(np.arctan2(yy - 26, xx - 146) * 12), rgb(INK)); paint_in(s, np.hypot(xx - 146, yy - 26) < 8.4, (214, 62, 60)); paint_in(s, np.hypot(xx - 143, yy - 23) < 3, (246, 150, 140))
    return s


@art
def roach():
    s = Sheet(64, 72, 75)
    for sx in (-1, 1):
        for y, t in ((32, -.5), (40, .1), (48, .7)): s.brush([(32, y), (32 + sx * 14, y + 8 * t), (32 + sx * 22, y + 20 * t)], 2.8, INK, 0)
        s.brush([(32, 18), (32 + sx * 8, 8), (32 + sx * 17, 4)], 1.8, INK, 0)
    xx, yy = dist(s); d = np.hypot((xx - 32) / 11.5, (yy - 41) / 21) - 1; paint_in(s, d < .14, rgb(INK)); paint_in(s, d < -.04, (134, 66, 36)); paint_in(s, (d < -.2) & (xx < 30), (180, 98, 52)); s.brush([(32, 32), (32, 58)], 1.8, INK, 0)
    d = np.hypot((xx - 32) / 7.5, (yy - 20) / 6) - 1; paint_in(s, d < .2, rgb(INK)); paint_in(s, d < -.1, (104, 48, 30))
    for x in (28.6, 35.4): paint_in(s, np.hypot(xx - x, yy - 17.5) < 2.9, (255, 255, 255)); paint_in(s, np.hypot(xx - x, yy - 17) < 1.3, rgb(INK))
    return s


@art
def cobweb():                                                   # top right corner
    s = Sheet(144, 144, 77); T = [math.pi / 2 + .05, 2.05, 2.55, math.pi - .05]; R = (134, 122, 118, 136); c = "#F4F1EA"
    for t, r_ in zip(T, R): s.brush([(142, 2), (142 + r_ * .5 * math.cos(t), 2 + r_ * .5 * math.sin(t)), (142 + r_ * math.cos(t), 2 + r_ * math.sin(t))], 2.2, c, 0, 230)
    for k in (.24, .42, .6, .8):
        for i in range(3):
            p, q = ((142 + R[j] * k * math.cos(T[j]), 2 + R[j] * k * math.sin(T[j])) for j in (i, i + 1)); m = ((p[0] + q[0]) / 2 + 8 * k, (p[1] + q[1]) / 2 - 8 * k)
            s.brush([p, m, q], 1.7, c, 0, 215)
    x, y = 74, 66; s.brush([(96, 36), (x + 4, y)], 1.4, c, 0); xx, yy = dist(s)
    for i in range(4):
        for sx in (-1, 1): s.brush([(x, y), (x + sx * 9, y - 7 + i * 4), (x + sx * 13, y - 2 + i * 6)], 1.7, INK, 0)
    paint_in(s, np.hypot((xx - x) / 7, (yy - y - 2) / 8) < 1, rgb(INK)); [paint_in(s, np.hypot(xx - a, yy - y) < 2.1, (255, 255, 255)) for a in (x - 2.7, x + 2.7)]
    return s


@art
def dye():                                                      # a colour job that went everywhere
    s = Sheet(176, 224, 79); xx, yy = dist(s); d = lumpy(s, xx, yy, 86, 72, 44, 38, 80, .34)
    for t in np.linspace(0, 6.28, 17)[:-1]:
        l = s.r.uniform(54, 78); q = s.r.uniform(2, 6); d = np.minimum(d, np.hypot(xx - 86 - l * math.cos(t), yy - 72 - l * .84 * math.sin(t)) - q)
    for x, l, w_ in ((62, 78, 5), (82, 132, 6.4), (102, 58, 4.4), (114, 96, 5)):
        d = np.minimum(d, np.maximum(abs(xx - x - 1.4 * np.sin(yy / 13)) - w_ * .72, np.maximum(80 - yy, yy - 84 - l))); d = np.minimum(d, np.hypot(xx - x, (yy - 84 - l) * .8) - w_)
    paint_in(s, d < 1.6, (62, 36, 96)); paint_in(s, d < 0, (122, 74, 176)); paint_in(s, (d < -5) & (xx + yy < 142), (164, 118, 214))
    return s


@art
def mirrorgrime():                                              # nobody wiped it, somebody wrote on it
    def make(x, y, r):
        w, h = 264, 296; f, n = noise(w, h, 2.6, 82), noise(w, h, 18, 83); e = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y * 1.1, h - 1 - y))
        a = .56 + .36 * np.exp(-e / 20) + .2 * smooth(.45, .95, n); color = np.zeros((h, w, 3)) + (150, 138, 104) - np.exp(-e / 16)[..., None] * 52
        for _ in range(60):                                      # toothpaste, foam, who knows
            cx, cy, q = r.uniform(8, w - 8), h - 10 - r.exponential(66), r.uniform(1.2, 4.6); m = np.hypot(x - cx, y - cy) + f < q; a = np.where(m, .8, a); color[m] = (236, 238, 226)
            if q > 4.2: m = (abs(x - cx) < 1.8) & (y > cy) & (y < cy + q * 5); a = np.where(m, .66, a); color[m] = (236, 238, 226)
        t = Sheet(w, h, 84); t.text("WASH ME", w / 2, 176, 45, "#FFFFFF", wide=196, lean=4); q = 26; cx, cy = 128, 238
        t.brush([(cx + q * math.cos(u), cy + q * math.sin(u)) for u in np.linspace(0, 6.4, 14)], 5, "#FFFFFF"); t.brush([(cx - 12, cy + 13), (cx, cy + 5), (cx + 12, cy + 13)], 4.6, "#FFFFFF")
        for sx in (-9, 9): t.brush([(cx + sx, cy - 9), (cx + sx, cy - 4)], 5, "#FFFFFF")
        return np.minimum(a, .88) * (1 - .97 * t.done()[..., 3] / 255), color
    return soft(264, 296, 82, make)


@art
def sludge():                                                   # what came back up the drain
    s = Sheet(256, 200, 86); xx, yy = dist(s); d = lumpy(s, xx, yy, 126, 100, 98, 66, 87, .20)
    for x, y, q in ((24, 40, 9), (232, 160, 10), (226, 40, 7), (36, 172, 6)): d = np.minimum(d, lumpy(s, xx, yy, x, y, q * 1.2, q, int(x)))
    n = zoom(noise(258, 202, 11, 88), 3, order=1)[:s.h * S, :s.w * S]
    paint_in(s, smooth(10, 1, d), (50, 46, 34), 140); paint_in(s, d < 0, (66, 74, 44)); paint_in(s, d < -4, np.where((n > .55)[..., None], (116, 134, 64), (92, 108, 56)))
    for x, y, q in ((78, 70, 9), (92, 62, 5), (168, 128, 11), (184, 118, 6), (150, 60, 6), (70, 126, 7), (196, 86, 5)):
        k = np.hypot(xx - x, yy - y); paint_in(s, k < q + 1.6, (58, 66, 38)); paint_in(s, k < q, (138, 156, 82)); paint_in(s, np.hypot(xx - x + q * .3, yy - y + q * .35) < q * .3, (232, 240, 196))
    for x0, y0, b in ((112, 84, 1), (140, 108, -1), (118, 122, 1)): s.brush([(x0, y0), (x0 + 16, y0 - 9 * b), (x0 + 30, y0 + 6 * b), (x0 + 46, y0 - 3 * b)], 2.4, "#2E2420", .5)
    s.brush([(70, 88), (92, 80), (112, 84)], 3.4, "#DCE6B8", 0, 210)
    return s


# ---- graffiti: our own tags and doodles, sprayed
def spray(s, strokes, width, color, drips=(), mist=.32):
    """Lines from a can held too close: a soft edge, a fat even line, runs. drips = (x, y, length)."""
    was = s.im; s.im = Image.new("RGBA", was.size, rgb(color) + (0,))
    for st in strokes: s.brush(st, width, color, .3)
    l = s.im; s.im = was
    fog = Image.new("RGBA", was.size, rgb(color) + (0,)); fog.putalpha(l.getchannel("A").filter(ImageFilter.GaussianBlur(S * min(width * .55, 6))).point(lambda v: int(v * mist / 8) * 8))
    s.over(fog); s.over(l)
    for x, y, n in drips: s.drip(x, y, n, width * .34, color)


TAG = {  # fat letters on a 1 x 1.2 box
    "F": [[(.2, 1.14), (.2, .6), (.22, .12), (.55, .08), (.86, .12)], [(.24, .6), (.46, .58), (.7, .6)]],
    "L": [[(.22, .06), (.2, .6), (.22, 1.08), (.5, 1.14), (.84, 1.06)]],
    "O": [[(.5, .1), (.16, .34), (.16, .86), (.5, 1.12), (.84, .86), (.84, .34), (.5, .1), (.3, .18)]],
    "P": [[(.22, 1.16), (.2, .6), (.22, .1), (.6, .08), (.86, .34), (.6, .62), (.28, .64)]],
}


@art
def throwup():                                                  # the big one: two colours, one outline, no permission
    s = Sheet(336, 192, 91); lines = []
    for i, c in enumerate("FLOP"):
        lines += [[(26 + i * 72 + x * 66, 30 + (i % 2) * 14 + y * 98) for x, y in st] for st in TAG[c]]
    off = lambda dx, dy: [[(x + dx, y + dy) for x, y in st] for st in lines]
    spray(s, off(7, 8), 40, "#1E2A5A", mist=.5); spray(s, off(0, 0), 40, INK, mist=0)
    for st in lines: s.brush(st, 29, "#FF5FA8", .3)
    for st in off(0, -3): s.brush(st, 13, "#FF9CCB", .3)
    for st in off(-5, -8): s.brush(st[:2], 4.4, "#FFFFFF", .2)
    for x, y, n in ((66, 146, 34), (128, 156, 20), (206, 146, 40), (282, 158, 26)): s.drip(x, y, n, 5, "#FF5FA8")
    for x, y in ((20, 20), (314, 26), (304, 172)):
        spray(s, [[(x - 8, y), (x + 8, y)], [(x, y - 8), (x, y + 8)]], 4, "#FFE14A", mist=.4)
    return s


@art
def handstyle():                                                # a name, an arrow and a crown
    s = Sheet(256, 150, 92)
    t = Sheet(256, 150, 93); t.text("bad hair", 128, 54, 58, "#17A9A0", wide=226, lean=5); t.text("DAY", 116, 104, 50, "#17A9A0", lean=5)
    fog = Image.new("RGBA", s.im.size, rgb("#17A9A0") + (0,)); fog.putalpha(t.im.getchannel("A").filter(ImageFilter.GaussianBlur(S * 5)).point(lambda v: int(v * .4 / 8) * 8))
    s.over(fog); s.over(t.im)
    spray(s, [[(166, 116), (196, 108), (236, 96)], [(220, 90), (238, 95), (228, 110)], [(66, 24), (64, 8), (74, 16), (82, 4), (90, 15), (100, 6), (99, 22)]], 5, "#17A9A0", ((60, 78, 26), (150, 76, 34), (92, 124, 18)))
    return s


@art
def doodle():                                                   # the owner, from memory
    s = Sheet(192, 232, 94); c = "#2B2B36"
    ring = lambda x, y, a, b, n=16: [(x + a * math.cos(t), y + b * math.sin(t)) for t in np.linspace(0, 6.5, n)]
    for i, x in enumerate((62, 78, 95, 112, 128)): spray(s, [[(x, 84 - (i % 2) * 4), (x + (x - 95) * .5, 34 + abs(x - 95) * .5)]], 9, "#7ED321", mist=.4)
    spray(s, [ring(95, 128, 54, 58)], 7, c, ((70, 180, 30), (128, 172, 44)))
    spray(s, [ring(74, 116, 13, 14), [(104, 104), (126, 126)], [(126, 104), (104, 126)], [(62, 150), (82, 162), (108, 162), (130, 148)]], 6, c)
    s.brush([(76, 118), (78, 120)], 8, c); spray(s, [[(96, 164), (95, 184), (108, 188), (114, 176), (112, 162)]], 5.4, "#FF5F6D")
    return s


@art
def snip():
    s = Sheet(240, 136, 95); red = "#E8412F"
    t = Sheet(240, 136, 96); t.text("SNIP!", 150, 62, 62, red, wide=160, lean=-4)
    fog = Image.new("RGBA", s.im.size, rgb(red) + (0,)); fog.putalpha(t.im.getchannel("A").filter(ImageFilter.GaussianBlur(S * 5)).point(lambda v: int(v * .4 / 8) * 8))
    s.over(fog); s.over(t.im)
    ring = lambda x, y, q: [(x + q * math.cos(a), y + q * math.sin(a)) for a in np.linspace(0, 6.5, 12)]
    spray(s, [ring(22, 92, 13), ring(52, 98, 13), [(30, 80), (44, 50), (62, 18)], [(46, 84), (36, 52), (28, 16)]], 6, red, ((102, 78, 30), (160, 84, 44), (208, 72, 22)))
    return s


TAGS = ("throwup", "doodle", "handstyle", "snip")               # inside and out: in both modules
DIRT = ("peel", "drips", "grime", "doorwear", "paving")            # last in the module: a slow device leaves them out
SOFT = DIRT[1:] + ("mold", "leakstain", "ceilstain", "hands", "floorgrime", "mirrorgrime")      # few colours
INSIDE = TAGS[:2] + ("mold", "leakstain", "ceilstain", "peelpaint", "pane", "mirrorgrime", "sludge", "hair", "litter", "roach", "dye", "cobweb", "hands", "floorgrime") + TAGS[2:]     # FilthData, the room's; the rest is StreetData
EXTRA = ("cobweb", "hands", "floorgrime", "dye")                  # a slow device does without: other damage says the same


def main():
    os.makedirs(OUT, exist_ok=True)
    pics = {name: f().done() for name, f in ART.items()}
    for name, px in pics.items():
        Image.fromarray(np.clip(px + .5, 0, 255).astype("uint8")).save(os.path.join(OUT, "art_%s.png" % name))
    street = sorted((n for n in ART if n not in INSIDE or n in TAGS[:3]), key=lambda n: n in DIRT)      # stable
    pack(pics, street, "StreetData", "hung by StreetArt.luau where shared/Street says", "17_street_art.jpg")
    pack(pics, INSIDE, "FilthData", "hung by Filth.luau where shared/Repairs says", "31_filth_art.jpg")


def pack(pics, names, module, where, preview):
    raw, rows = b"", []
    for name in names:
        px = pics[name]; h, w = px.shape[:2]
        packed, err = index(px, 48 if name in SOFT else 96)
        rows.append(f'name = "{name}", w = {w}, h = {h}' + (", dirt = true" if name in DIRT + EXTRA else "")); raw += packed
        print("%-11s %3d x %3d   99%% of pixels within %.0f/255" % (name, w, h, err))
    size = write(module, "-- GENERATED by tools/street/art.py. Do not edit; %s." % where, raw, rows)
    print(f"{module}: {sum(pics[n].shape[0] * pics[n].shape[1] for n in names) * 4 / 1e6:.1f} MB of pixels, {size} characters in the module")
    x = y = line = 0; im = Image.new("RGBA", (1000, 1400), (190, 172, 128, 255))
    for n in names:
        p = pics[n]; h, w = p.shape[:2]
        if x + w > 1000: x, y, line = 0, y + line + 10, 0
        im.alpha_composite(Image.fromarray(np.clip(p + .5, 0, 255).astype("uint8")), (x, y)); x += w + 10; line = max(line, h)
    im.crop((0, 0, 1000, y + line)).convert("RGB").save(os.path.join(HERE, "..", "..", "design", "png", preview), quality=90)


main()
