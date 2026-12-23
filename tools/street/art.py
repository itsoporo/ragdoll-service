"""Draws the shop front's dirt and its SALE posters (Street.art places them), writes src/client/StreetData.luau and one preview.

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


DIRT = ("peel", "drips", "grime", "doorwear", "paving")            # last in the module: a slow device leaves them out


def main():
    os.makedirs(OUT, exist_ok=True)
    raw, rows, pics = b"", [], {}
    for name, f in ART.items():
        px = f().done(); h, w = px.shape[:2]; pics[name] = px
        Image.fromarray(np.clip(px + .5, 0, 255).astype("uint8")).save(os.path.join(OUT, "art_%s.png" % name))
        packed, err = index(px, 48 if name in DIRT[1:] else 96)
        rows.append(f'name = "{name}", w = {w}, h = {h}' + (", dirt = true" if name in DIRT else "")); raw += packed
        print("%-9s %3d x %3d   99%% of pixels within %.0f/255" % (name, w, h, err))
    size = write("StreetData", "-- GENERATED by tools/street/art.py. Do not edit; hung by StreetArt.luau where shared/Street says.", raw, rows)
    print(f"{sum(p.shape[0] * p.shape[1] for p in pics.values()) * 4 / 1e6:.1f} MB of pixels, {size} characters in the module")
    x = y = line = 0; im = Image.new("RGBA", (1000, 900), (190, 172, 128, 255))
    for p in pics.values():
        h, w = p.shape[:2]
        if x + w > 1000: x, y, line = 0, y + line + 10, 0
        im.alpha_composite(Image.fromarray(np.clip(p + .5, 0, 255).astype("uint8")), (x, y)); x += w + 10; line = max(line, h)
    im.crop((0, 0, 1000, y + line)).convert("RGB").save(os.path.join(HERE, "..", "..", "design", "png", "17_street_art.jpg"), quality=90)


main()
