"""Nose Plugs as a comic speech bubble: draws sheet.png. Design mockup only.

    python design/ui/noseplugs_a/render.py <phone screenshot 2000x923> <desktop screenshot 1459x1074>
"""
import glob, io, math, os, sys
from pathlib import Path
import numpy as np, resvg_py
from PIL import Image

OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(OUT.parents[2] / "tools" / "card"))
from art import INK, WHITE, defs, dot, ell, eyes, f, g, gloss, ink, line, rect

FONTS = Path(max(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts")), key=os.path.getmtime))
FILES = [str(FONTS / n) for n in ("LuckiestGuy-Regular.ttf", "BuilderSans-ExtraBold.otf", "BuilderSans-Bold.otf") if (FONTS / n).exists()]
PAPER2, STAMP, STAMPLO, RED, BLUSH, STAR = "#E9E1CC", "#D9576B", "#A83F52", "#EC4C54", "#FFE3E0", "#FFC83D"
W, H = 112, 44                      # the body, in HUD points


def svg(w, h, view, body):
    raw = resvg_py.svg_to_bytes(svg_string=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="{view}">{defs()}{body}</svg>',
                                font_files=FILES, skip_system_fonts=True)
    return Image.open(io.BytesIO(bytes(raw))).convert("RGBA")


def text(x, y, s, size, fill, rim=0, font="Luckiest Guy", anchor="middle"):
    st = f' stroke="{INK}" stroke-width="{rim * 2}" stroke-linejoin="round" paint-order="stroke"' if rim else ""
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" font-weight="{800 if font[0] == chr(66) else 400}" text-anchor="{anchor}" fill="{fill}"{st}>{s}</text>'


def robux(x, y, r):
    """Stands in for the sign in Roblox's own fonts (U+E002), which these font files lack."""
    hexagon = "M" + "L".join(f"{x + r * math.sin(k * math.pi / 3):.2f} {y - r * math.cos(k * math.pi / 3):.2f}" for k in range(6)) + "Z"
    return line(hexagon, 2, WHITE) + f'<path d="{rect(x - 1.7, y - 1.7, 3.4, 3.4, .4)}" fill="{WHITE}"/>'


def oval(k=lambda i: 1, n=96, power=3.0):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        r = k(i)
        pts.append((W / 2 + r * W / 2 * math.copysign(abs(c) ** (2 / power), c), H / 2 + r * H / 2 * math.copysign(abs(s) ** (2 / power), s)))
    return "M" + "L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "Z"


TAIL = "M12 13Q0 24 -17 33Q2 35 20 33Z"          # curls towards the customer
SPIKE = "M10 12L-1 21L1 25L-18 34L14 34Z"


def nose(state):
    """The product icon's nose and eyes (design/launch/products/render.py), no head: a nose alone reads as a mushroom."""
    red = state in ("offer", "last")
    look = {"offer": (0.1, 0.35), "pressed": (0.05, 0.45), "timer": (0.35, 0.1), "last": (0.35, 0.4)}[state]
    out = eyes(256, 160, 50, 42, look)
    out += ink(f(ell(178, 274, 50, 44), "skin"), f(ell(334, 274, 50, 44), "skin"), f(ell(256, 254, 80, 70), "skin"), o=14)
    if red:
        out += dot(256, 262, 50, "#FF6F6F", 0.55)
    out += gloss("M206 232Q218 204 246 198", 16, 0.95)
    for i, x in enumerate((200, 312)):
        drop, turn = {"offer": (28, 0), "pressed": (12, 0), "timer": (0, 0), "last": ((6, -4), (34, -24))[i]}[state]
        out += f'<path d="{ell(x, 300, 34, 19)}" fill="{INK}"/>'
        plug = ink(f("M-26 -2Q-26 -14 0 -14Q26 -14 26 -2V52Q26 78 0 78Q-26 78 -26 52Z", "star"), o=13) + gloss("M-11 8v32", 11, 0.95)
        out += g(f"translate({x} {298 + drop}) rotate({turn})", plug)
    if state == "last":                             # a tickle: puffs beside the loose plug
        out += line("M392 356l34 14M382 396l24 26", 15)
    return out


def bubble(state, scale):
    down = state == "pressed"
    live = state in ("timer", "last")
    if state == "last":
        body = oval(lambda i: 1.07 if i % 2 else 0.9, 36, 2.7)
        tail, fill = SPIKE, BLUSH
    else:
        body, tail, fill = oval(), TAIL, (PAPER2 if down else WHITE)
    art = ""
    if not live:                                    # a key's lip: only what can be pressed has one
        art += g("translate(0 5)", ink(f(body, PAPER2), f(tail, PAPER2), o=3))
    face = ink(f(body, fill), f(tail, fill), o=3)
    if state == "last":
        face += g("translate(11 5.5) scale(.128) translate(-128 -112)", nose(state))
        face += text(77, 30.5, "0:42", 22, RED, 2)
    elif state == "timer":
        face += g("translate(8 2.5) scale(.146) translate(-128 -112)", nose(state))
        face += text(79, 29.5, "29:58", 20, STAR, 2)
    else:
        face += g("translate(9 2.5) scale(.130) translate(-128 -112)", nose(state))
        face += text(77, 19.5, "30:00", 16.5, STAR, 1.8)
        face += ink(f(rect(55, 23, 44, 16, 8), STAMPLO if down else STAMP), o=2)
        face += robux(68, 31, 5.6) + text(84, 35.8, "12", 14, WHITE, 0, "Builder Sans")
    art += g("translate(56 27) scale(1.03 .95) translate(-56 -22)" if down else "translate(0 0)", face)
    return svg(round(150 * scale), round(66 * scale), "-26 -8 150 66", art)


def put(screen, state, x, y, scale):
    """x, y = the body's top left corner."""
    out = screen.copy()
    out.alpha_composite(bubble(state, scale), (round(x - 26 * scale), round(y - 8 * scale)))
    return out


def phone(path):
    px = np.asarray(Image.open(path).convert("RGB")).astype(float)
    y0, y1, x0, x1 = 366, 444, 1452, 1858            # the notice moves out: the solo wallet stands here
    t = np.linspace(0, 1, y1 - y0)[:, None, None]
    px[y0:y1, x0:x1] = px[y0 - 4:y0, x0:x1].mean(0) * (1 - t) + px[y1:y1 + 4, x0:x1].mean(0) * t
    im = Image.fromarray(px.astype("uint8")).convert("RGBA")
    p = 2.536                                        # screenshot pixels in a HUD point
    wallet = f'<path d="{rect(0, 0, 184, 44, 4)}" fill="{INK}" opacity="0.88"/>'
    wallet += text(66, 18, "$81", 17, "#F7F4EC", 0, "Builder Sans") + text(66, 37, "Day 2&#160;&#160; 2/3&#160;&#160; $69/40", 13, STAR, 0, "Builder Sans")
    wallet += ink(f(rect(141.5, 3.5, 41, 38, 16), PAPER2), o=3) + ink(f(rect(141.5, -1, 41, 38, 16), "#F7F4EC"), o=3) + line("M157.5 18h9M162 13.5v9", 2.4)
    im.alpha_composite(svg(round(192 * p), round(54 * p), "-4 -5 192 54", wallet), (round(1386 - 4 * p), round(279 - 5 * p)))
    return im, (1853 - (W + 1) * p, 402, p)


def desktop(path):
    im = Image.open(path).convert("RGBA").crop((18, 0, 1459, 1074))
    return im, (1312 - 18 - W * 1.5, 262, 1.5)


def main(phone_path, desktop_path):
    states = [("offer", "Offer"), ("pressed", "Pressed"), ("timer", "Bought"), ("last", "Last minute")]
    pad, full, half = 40, 2640, 1260
    sheet = Image.new("RGBA", (full, 5000), "#F7F4EC")
    y = pad
    for i, (s, name) in enumerate(states):
        b = bubble(s, 4)
        x = pad + i * 645
        sheet.alpha_composite(b, (x, y + 50))
        sheet.alpha_composite(svg(600, 50, "0 0 600 50", text(104, 36, name, 34, INK, 0, "Builder Sans", "start")), (x, y))
    y += 350
    for path, make, label in ((phone_path, phone, "Phone 844 x 390"), (desktop_path, desktop, "Desktop")):
        base, at = make(path)
        sheet.alpha_composite(svg(900, 50, "0 0 900 50", text(0, 36, label, 34, INK, 0, "Builder Sans", "start")), (pad, y))
        y += 56
        h = round(half * base.height / base.width)
        for i, (s, _) in enumerate(states):
            shot = put(base, s, *at).resize((half, h), Image.LANCZOS)
            sheet.paste(shot, (pad + i % 2 * (half + pad), y + i // 2 * (h + 24)))
        y += 2 * (h + 24) + 20
    sheet.crop((0, 0, full, y)).convert("RGB").save(OUT / "sheet.png")
    print(OUT / "sheet.png", (full, y))


main(*sys.argv[1:3])
