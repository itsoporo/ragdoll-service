"""Concept B sheet (flat paper): python tools/logo/concept_b.py <fonts dir> <out.png>"""
import sys
from PIL import Image, ImageDraw, ImageFont

FONTS, OUT = sys.argv[1:3]
K = 3 * 1.4  # supersampled px per design px
INK, PAPER, GLOVE, CUFF, STEEL, STAMP, STAR = "#2A2140", "#F7F4EC", "#9A7BFF", "#FF7A59", "#C9D2DC", "#D9576B", "#FFC83D"
sheet = Image.new("RGBA", (round(820 * K), round(460 * K)))


def s(*v):
    return [x * K for x in v]


def stamp(im, x, y, rot):
    """Paste rotated about its centre with the hard ink shadow."""
    im = im.rotate(rot, Image.BICUBIC, expand=True)
    at = (round(x * K - im.width / 2), round(y * K - im.height / 2))
    sh = Image.new("RGBA", im.size, INK)
    sh.putalpha(im.getchannel("A").point(lambda a: a * 0.35))
    sheet.alpha_composite(sh, (at[0] + round(6 * K), at[1] + round(6 * K)))
    sheet.alpha_composite(im, at)


def tile(w, h):
    im = Image.new("RGBA", (round(w * K), round(h * K)))
    return im, ImageDraw.Draw(im)


def font(name, size):
    return ImageFont.truetype(f"{FONTS}/{name}.ttf", round(size * K))


rail, d = tile(790, 18)
d.rounded_rectangle(s(2, 2, 788, 16), 7 * K, STEEL, INK, round(3 * K))
stamp(rail, 410, 40, 0)
for i, (ch, rot, y) in enumerate(zip("RAGDOLL", (4, 0, -5, 3, -3, 6, -13), (150, 150, 158, 148, 156, 152, 170))):
    x = 65 + i * 113
    if ch == "A":  # open scissors: blades up, orange loops for feet
        im, d = tile(150, 250)
        for m in (1, -1):
            f = lambda px: 75 + m * px
            d.ellipse(s(min(f(8), f(62)), 178, max(f(8), f(62)), 242), None, INK, round(20 * K))
            d.ellipse(s(min(f(11), f(59)), 181, max(f(11), f(59)), 239), None, CUFF, round(14 * K))
        for m in (1, -1):
            f = lambda px: 75 + m * px
            d.polygon([v for a, b in ((-6, 8), (12, 30), (42, 190), (24, 196)) for v in s(f(a), b)], STEEL, INK, round(3 * K))
        d.line(s(48, 134, 102, 134), INK, round(16 * K))
        d.line(s(51, 134, 99, 134), STEEL, round(10 * K))
        d.ellipse(s(66, 62, 84, 80), STAR, INK, round(3 * K))
        stamp(im, x, y + 14, 0)
        continue
    im, d = tile(116, 190)
    d.rounded_rectangle(s(4, 4, 112, 186), 5 * K, PAPER, INK, round(3 * K))
    d.text(s(58, 104), ch, GLOVE, font("LuckiestGuy-Regular", 150), "mm", stroke_width=round(4 * K), stroke_fill=INK)
    stamp(im, x, y, rot)
    peg, d = tile(26, 46)
    d.rounded_rectangle(s(2, 2, 24, 44), 6 * K, CUFF, INK, round(3 * K))
    stamp(peg, x + rot * 1.2, y - 98, rot)
tape, d = tile(480, 120)
d.rounded_rectangle(s(3, 3, 477, 117), 4 * K, PAPER, INK, round(3 * K))
d.rounded_rectangle(s(20, 16, 460, 104), 8 * K, None, STAMP, round(5 * K))
d.text(s(240, 62), "SERVICE", STAMP, font("Oswald-Bold", 78), "mm")
stamp(tape, 400, 350, 4)
sheet.resize((round(820 * 1.4), round(460 * 1.4)), Image.LANCZOS).save(OUT)
