"""Set the v3 plates as sponsored-tile art: burst, halftone, sticker edge and Luckiest Guy lettering, like ../../store/banners/01 and 02.

    python design/launch/v3/source/compose.py [--draft]      (after plates.py; --draft writes to ../.work instead)
"""

import io
import math
from pathlib import Path
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, shift

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "v2" / "source"))
import layout  # noqa: E402

import resvg_py  # noqa: E402

OUT, WORK = HERE.parent, HERE.parent / ".work"
DRAFT = "--draft" in sys.argv
W, H = 1920, 1080
INK, IVORY, GOLD, CORAL = "#231338", "#FFF9ED", "#FFD52E", "#FF6A4D"
TEAL = ("#3FE3D0", "#00A3B8")
PINK = ("#FF8E9E", "#E8306F")
AMBER = ("#FFD65C", "#FF9A1F")


def rgb(h):
    return np.array([int(h[i : i + 2], 16) for i in (1, 3, 5)], float)


def burst(colors, cx, cy, turn=0.0):
    """Rays from behind the head, darker to the edges, dots that swell towards the corners."""
    y, x = np.mgrid[0:H, 0:W].astype(float)
    far = np.hypot(x - cx, y - cy) / 1150
    ray = np.sin((np.arctan2(y - cy, x - cx) + turn) * 14)
    t = np.clip(far * 1.05 - 0.05, 0, 1) + 0.13 * np.clip(ray * 14 * np.maximum(far, 0.05), -1, 1)
    im = rgb(colors[0]) + (rgb(colors[1]) - rgb(colors[0])) * np.clip(t, 0, 1.15)[..., None]
    step = 26
    row = np.floor(y / step)
    dx = (x + (row % 2) * step / 2) % step - step / 2
    dy = y % step - step / 2
    dot = np.clip((np.clip(far - 0.42, 0, 1) * 16) - np.hypot(dx, dy) + 0.5, 0, 1)
    im *= (1 - 0.13 * dot)[..., None]
    return Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).convert("RGBA")


def tint(mask, color):
    im = Image.new("RGBA", (mask.shape[1], mask.shape[0]), color)
    im.putalpha(Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8)))
    return im


def grown(alpha, by):
    return np.clip(by + 0.5 - distance_transform_edt(alpha < 0.5), 0, 1)


def sticker(im, edge=13, drop=(-7, 13)):
    """The cut-out with its ivory edge and the ink shadow under it, on a full canvas."""
    a = np.asarray(im)[..., 3] / 255
    rim = grown(a, edge)
    ink = shift(grown(a, edge + 4), (drop[1], drop[0]), order=0, mode="nearest")
    ink[: drop[1]] = 0
    out = tint(ink, INK)
    out.alpha_composite(tint(rim, IVORY))
    out.alpha_composite(im)
    return out


def plate(name, x=0, y=0, zoom=1.0):
    im = Image.open(WORK / ("draft" if DRAFT else "full") / f"launch_{name}.png").convert("RGBA")
    k = 1080 / im.height * zoom
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, H))
    canvas.paste(im, (x, y))
    return canvas


def svg(*body):
    doc = f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">' + "".join(body) + "</svg>"
    raw = bytes(resvg_py.svg_to_bytes(svg_string=doc, font_files=layout.FONTS, skip_system_fonts=True))
    return Image.open(io.BytesIO(raw)).convert("RGBA")


def text(x, y, words, size, color, angle=-4):
    """The tiles' lettering: a fat ink edge that is deeper below."""
    rim = size * 0.105
    ink = f'font-family="Luckiest Guy" font-size="{size}" text-anchor="middle" stroke-linejoin="round"'
    under = "".join(f'<text y="{d}" {ink} fill="{INK}" stroke="{INK}" stroke-width="{rim * 2}">{words}</text>' for d in (0, size * 0.05, size * 0.1))
    return f'<g transform="translate({x} {y}) rotate({angle})">{under}<text {ink} fill="{color}">{words}</text></g>'


def spark(x, y, s, color=IVORY):
    q = s * 0.16
    pts = " ".join(f"{x + a * s * 0.62 + b * q},{y + c * s + d * q}" for a, b, c, d in
                   [(0, 0, -1, 0), (0, 1, 0, -1), (1, 0, 0, 0), (0, 1, 0, 1), (0, 0, 1, 0), (0, -1, 0, 1), (-1, 0, 0, 0), (0, -1, 0, -1)])
    return f'<polygon points="{pts}" fill="{color}"/>'


def ticks(x, y, angle, s=1.0, color=GOLD):
    """Three wedges: something just went snip."""
    one = "".join(f'<polygon transform="rotate({a})" points="-5,-34 5,-34 {w},{-h} {-w},{-h}" fill="{color}"/>' for a, h, w in ((-38, 92, 11), (0, 118, 14), (38, 92, 11)))
    return f'<g transform="translate({x} {y}) rotate({angle}) scale({s})">{one}</g>'


def split(noob, pro, colors, over=0):
    """Two panels on a slanted ivory bar. Above y = over, the noob's sticker lies on top of the bar."""
    x, lean = 960, 62
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    line = xx - (x + lean - 2 * lean * yy / H)
    im = burst(colors[1], 1430, 470, 0.1)
    im.alpha_composite(sticker(pro))
    left = burst(colors[0], 480, 480)
    cut_out = sticker(noob)
    left.alpha_composite(cut_out)
    im.paste(left, (0, 0), Image.fromarray((np.clip(0.5 - line, 0, 1) * 255).astype(np.uint8)))
    im.alpha_composite(tint(np.clip(19.5 - abs(line), 0, 1), INK))
    im.alpha_composite(tint(np.clip(11.5 - abs(line), 0, 1), IVORY))
    im.alpha_composite(cut_out.crop((0, 0, W, over)) if over else Image.new("RGBA", (1, 1)))
    im.alpha_composite(svg(*LABELS, text(960, 1012, "PLAY WITH FRIENDS", 138, IVORY, -2)))
    return im


LABELS = [text(296, 212, "NOOB", 200, CORAL, -7), text(1688, 206, "PRO", 218, GOLD, 6), spark(1130, 200, 56), spark(1096, 330, 30, GOLD), spark(1830, 330, 40), spark(1118, 560, 34, GOLD)]


def noob_vs_pro():
    return split(plate("noob", -40), plate("pro", 890), (PINK, TEAL))


def granny_vs_granny():
    return split(plate("gnoob", -40), plate("gpro", 890), (AMBER, TEAL), over=330)


def granny_oops():
    im = burst(PINK, 1240, 520)
    im.alpha_composite(sticker(plate("granny")))
    im.alpha_composite(svg(text(352, 752, "OOPS!", 210, GOLD, -6), text(345, 892, "PLAY WITH", 112, IVORY, -4), text(350, 1010, "FRIENDS", 132, IVORY, -4),
        spark(120, 130, 56), spark(205, 215, 30, GOLD), spark(700, 170, 34, GOLD), ticks(1450, 235, 14, 0.95), spark(1800, 760, 44)))
    return im


FINALS = {"V01_noob_vs_pro": noob_vs_pro, "V02_granny_oops": granny_oops, "V03_granny_noob_vs_pro": granny_vs_granny}

if __name__ == "__main__":
    dest = WORK if DRAFT else OUT
    small = Image.new("RGB", (3 * 384 + 40, 236), "#1b1b1f")
    for i, (name, make) in enumerate(FINALS.items()):
        im = make().convert("RGB")
        assert im.size == (W, H)
        im.save(dest / f"{name}.png", optimize=not DRAFT)
        small.paste(im.resize((384, 216), Image.LANCZOS), (10 + i * 394, 10))
    small.save(dest / "proof_384.png")