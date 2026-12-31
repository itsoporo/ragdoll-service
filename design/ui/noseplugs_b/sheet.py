"""Nose Plugs, direction B "the sneezy nose": the widget, its states and the sheet.

    python design/ui/noseplugs_b/hud.py      (once: the phone's HUD)
    python design/ui/noseplugs_b/sheet.py    -> noseplugs_b.png"""
import base64
import glob
import io
import math
import os
import sys
from pathlib import Path

import resvg_py
from PIL import Image, ImageOps

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
WORK = HERE / "_work"
SHOTS = ROOT / "design/launch/devlog2/screenshots"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/card"))
from art import INK, PAPER, WHITE, defs, ell, f, g, gloss, ink, line, rect, star  # noqa: E402

FONTS = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts")))[-1]
FILES = [os.path.join(FONTS, n) for n in ("BuilderSans-ExtraBold.otf", "BuilderSans-Medium.otf", "BuilderExtended-Bold.otf", "LuckiestGuy-Regular.ttf")]
STAMP, STAMP_LO, STAMP_HI, SORE, STAR, MUTED, WAX = "#D9576B", "#9E3446", "#EC8C9B", "#FF6F6F", "#FFC83D", "#6B6280", "#FFF8E6"
DEFS = defs().replace("</defs>", """
<radialGradient id="blown" gradientUnits="userSpaceOnUse" cx="104" cy="250" r="200"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.45" stop-color="#E6F6FF"/><stop offset="0.8" stop-color="#BFE8FF"/><stop offset="1" stop-color="#CDBBFF"/></radialGradient>
<radialGradient id="air" cx="0.36" cy="0.28" r="0.85"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.5" stop-color="#E6F6FF"/><stop offset="0.86" stop-color="#BFE8FF"/><stop offset="1" stop-color="#CDBBFF"/></radialGradient>
<radialGradient id="airhot" cx="0.36" cy="0.28" r="0.85"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.5" stop-color="#FFEDEA"/><stop offset="1" stop-color="#FFB9B4"/></radialGradient>
<radialGradient id="airgold" cx="0.36" cy="0.28" r="0.85"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.5" stop-color="#FFF6D6"/><stop offset="1" stop-color="#FFE08A"/></radialGradient>
<radialGradient id="tip"><stop offset="0" stop-color="#FF6A5C" stop-opacity="0.75"/><stop offset="1" stop-color="#FF6A5C" stop-opacity="0"/></radialGradient></defs>""")


def words(x, y, s, size, fill=INK, font="Builder Sans ExtraBold", anchor="middle", rim=0):
    face, _, bold = font.replace(" ExtraBold", "|800").replace(" Medium", "|500").partition("|")  # one family, by weight
    if face == "Builder Extended":
        bold = "700"
    t = lambda extra: f'<text x="{x}" y="{y}" font-family="{face}" font-weight="{bold or 400}" font-size="{size}" text-anchor="{anchor}" {extra}>{s}</text>'
    return (t(f'fill="{INK}" stroke="{INK}" stroke-width="{rim}" stroke-linejoin="round"') if rim else "") + t(f'fill="{fill}"')


comic = lambda x, y, s, size, fill=WHITE, rim=14: words(x, y, s, size, fill, "Luckiest Guy", rim=rim)


def png(im):
    b = io.BytesIO()
    im.save(b, "PNG")
    return base64.b64encode(b.getvalue()).decode()


# ---- the widget. Its own units: 4 to a phone point (offer 288 x 475 = 72 x 119 points)
def plug(tr):
    """A golden plug, upright: a rounded stem with two grooves on a flat stopper."""
    return g(tr, ink(f("M-22 22V-28Q-22 -56 0 -56Q22 -56 22 -28V22Z", "star"), f(rect(-33, 16, 66, 22, 11), "star"), o=7)
             + line("M-19 -8H19M-19 8H19", 6, "#D18A00") + gloss("M-10 -22Q-10 -38 -3 -43", 8, 0.95) + gloss("M-20 26h12", 7, 0.95))


def nose(tr, plugs=(0, 0), red=0.0, flare=1.0):
    """plugs = how far each has come out (0 = in, None = none)."""
    a = ink(f("M-32 40C-26 -20 -34 -66 -46 -92Q0 -122 46 -92C34 -66 26 -20 32 40Z", "skin"), f(ell(-76, 24, 48 * flare, 41), "skin"), f(ell(76, 24, 48 * flare, 41), "skin"),
            f(ell(0, 4, 78, 66), "skin"), o=9)
    if red:
        a += f'<ellipse cx="0" cy="10" rx="76" ry="62" fill="url(#tip)" opacity="{red}"/>'
    a += gloss("M-46 -16Q-36 -44 -10 -48", 13, 0.95) + line("M-34 -78Q-28 -50 -31 -36", 7, WHITE, 0.45)
    for x, out in zip((-53, 53), plugs):
        a += f'<ellipse cx="{x}" cy="50" rx="{33 * flare:.0f}" ry="18" fill="{INK}"/>'
        if out is not None:
            a += g(f"translate({x} {50 + out}) rotate({(-1 if x < 0 else 1) * -out * 0.4:.0f})",
                   ink(f("M-23 -2Q0 -10 23 -2V36Q23 58 0 58Q-23 58 -23 36Z", "star"), o=7) + gloss("M-10 8v24", 8, 0.95))
    return g(tr, a)


def robux(x, y, r, fill):
    pts = " ".join(f"{x + r * math.sin(math.radians(a)):.1f},{y - r * math.cos(math.radians(a)):.1f}" for a in range(0, 360, 60))
    return f'<polygon points="{pts}" fill="none" stroke="{fill}" stroke-width="{r * 0.36:.1f}" stroke-linejoin="round"/><rect x="{x - r * 0.27:.1f}" y="{y - r * 0.27:.1f}" width="{r * 0.54:.1f}" height="{r * 0.54:.1f}" fill="{fill}"/>'


def price(cx, y, down=0, w=170, h=78):
    """The house's stamp key (Ui.key "stamp"), the only thing that says a price."""
    lip = 12 - down
    x = cx - w / 2
    s = f'<path d="{rect(x, y + 12, w, h, 34)}" fill="{INK}" stroke="{INK}" stroke-width="18"/><path d="{rect(x, y + down, w, h, 34)}" fill="{INK}" stroke="{INK}" stroke-width="18"/>'
    s += f'<path d="{rect(x, y + 12, w, h, 34)}" fill="{STAMP_LO}"/><path d="{rect(x, y + down, w, h, 34)}" fill="{STAMP}"/>' + (gloss(f"M{x + 30} {y + down + 14}h46", 9, 0.4) if lip > 4 else "")
    return s + robux(cx - 38, y + down + h / 2 + 1, 23, WAX) + words(cx + 28, y + down + h / 2 + 21, "12", 60, WAX)


def shine(cx, cy, r):
    return (gloss(f"M{cx - r * .74:.0f} {cy - r * .12:.0f}A{r * .75:.0f} {r * .75:.0f} 0 0 1 {cx - r * .3:.0f} {cy - r * .69:.0f}", r * 0.11, 0.95)
            + f'<circle cx="{cx - r * .06:.0f}" cy="{cy - r * .77:.0f}" r="{r * .055:.1f}" fill="{WHITE}"/>'
            + line(f"M{cx + r * .8:.0f} {cy + r * .1:.0f}A{r * .8:.0f} {r * .8:.0f} 0 0 1 {cx + r * .42:.0f} {cy + r * .68:.0f}", r * 0.05, "#FFB6DA", 0.8))


def twitch(cx, cy, s=1.0):
    return "".join(line(d, 9, INK) for d in (f"M{cx - 118 * s} {cy - 32}q-15 -11 -11 -27", f"M{cx - 140 * s} {cy + 5}q-17 -1 -23 -15", f"M{cx + 118 * s} {cy - 32}q15 -11 11 -27", f"M{cx + 140 * s} {cy + 5}q17 -1 23 -15"))


def offer(state="rest", wait=False):
    """288 x 475: the nose, and the bubble it has blown."""
    p = state == "pressed"
    cx, cy, rx, ry = 144, (312 if p else 296), (140 if p else 132), (112 if p else 126)
    neck = f"M86 118C84 158 62 {cy - ry + 26} 58 {cy - 58}L150 {cy - ry + 12}C122 {cy - ry + 4} 118 158 118 118Z"
    s = ink(f(ell(cx, cy, rx, ry), "blown"), f(neck, "blown"), o=10) + shine(cx, cy, min(rx, ry))
    k = 0.8 if p else 0.76
    s += nose(f"translate(144 84) scale({k * (1.1 if p else 1)} {k * (0.86 if p else 1)}) rotate({0 if p else -4})", (None, None), 0.9, 1.12 if p else 1)
    if not p:
        s += twitch(144, 70, 0.93)
    top = cy - 12
    s += plug(f"translate(99 {top}) scale({1 if p else 1.08})") + plug(f"translate(189 {top}) scale({1 if p else 1.08})")
    if not p:
        s += g("translate(238 222)", ink(f(star(0, 0, 21, 0.32, n=4), WHITE), o=5))
    if wait:
        s += "".join(f'<circle cx="{x}" cy="394" r="13" fill="{INK}" opacity="{o}"/>' for x, o in ((104, 1), (144, .6), (184, .3)))
    else:
        s += price(144, cy + ry - (38 if p else 46), 10 if p else 0)
    return s


def ring(cx, cy, r, left, tone=STAR, w=26):
    """What is left of the time, drained clockwise from the top."""
    a = 2 * math.pi * (1 - left)
    s = f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{INK}" stroke-width="{w + 18}"/><circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#54497A" stroke-width="{w - 2}"/>'
    if left >= 0.999:
        return s + f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{tone}" stroke-width="{w}"/>'
    if left > 0:
        x, y = cx + r * math.sin(a), cy - r * math.cos(a)
        s += f'<path d="M{x:.1f} {y:.1f}A{r} {r} 0 {int(left > 0.5)} 1 {cx} {cy - r}" fill="none" stroke="{tone}" stroke-width="{w}" stroke-linecap="round"/>'
        s += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{w * 0.2:.1f}" fill="{WHITE}"/>'
    return s


def timer(left, text, last=False, plugs=(0, 0), air="airgold"):
    """224 x 256: the bubble has closed round the plugged nose; its rim is the clock."""
    s = f'<circle cx="112" cy="108" r="84" fill="url(#{"airhot" if last else air})"/>'
    s += nose(f"translate(112 {92 if last else 90}) scale({0.6 if last else 0.56}) rotate({-7 if last else 0})", (4, 26) if last else plugs, 1.0 if last else 0)
    s += ring(112, 108, 90, left, SORE if last else STAR) + gloss("M50 84Q56 62 72 50", 8, 0.9)
    return s + comic(112, 240, text, 66 if last else 56, "#FFD9D6" if last else WHITE, 18)


def place(s, x, y, k):
    return g(f"translate({x:.2f} {y:.2f}) scale({k:.4f})", s)


def render(w, h, body, zoom=1.0):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{DEFS}{body}</svg>'
    data = resvg_py.svg_to_bytes(svg_string=svg, skip_system_fonts=True, font_files=FILES, zoom=zoom)
    return Image.open(io.BytesIO(bytes(data))).convert("RGBA")


# ---- the screens
Z = 4
PHONE_AT, DESK_AT = (249, 66), (404, 76)  # top left of the slot, in points


def phone(widget):
    """The game's own picture without a HUD, at the size an 844 x 390 screen shows a head, under the shipped HUD (hud.py).
    The picture is 720 points wide: 62 at each edge are its mirror image."""
    src = Image.open(SHOTS / "02_the_trim.png").convert("RGB").crop((0, 110, 1440, 890)).resize((720 * Z, 390 * Z), Image.LANCZOS)
    im = Image.new("RGB", (844 * Z, 390 * Z))
    side, flip = 62 * Z, ImageOps.mirror(src)
    im.paste(flip.crop((flip.width - side, 0, flip.width, flip.height)), (0, 0))
    im.paste(flip.crop((0, 0, side, flip.height)), (side + src.width, 0))
    im.paste(src, (side, 0))
    im = Image.alpha_composite(im.convert("RGBA"), Image.open(WORK / "hud_844.png"))
    return Image.alpha_composite(im, render(844, 390, widget, Z))


def desk(widget):
    im = Image.open(SHOTS / "01_granny.png").convert("RGBA")
    return Image.alpha_composite(im, render(*im.size, widget))


def sheet():
    W, H = 2400, 3060
    out = []
    pic = lambda im, x, y, w, h, r=26: out.append(
        f'<clipPath id="c{x}_{y}"><path d="{rect(x, y, w, h, r)}"/></clipPath><path d="{rect(x, y, w, h, r)}" fill="{INK}" stroke="{INK}" stroke-width="12"/>'
        f'<image x="{x}" y="{y}" width="{w}" height="{h}" preserveAspectRatio="none" clip-path="url(#c{x}_{y})" href="data:image/png;base64,{png(im)}"/>')
    t = lambda x, y, s, size=26, fill=MUTED, anchor="start", font="Builder Sans Medium": out.append(words(x, y, s, size, fill, font, anchor))
    head = lambda x, y, s: out.append(words(x, y, s, 34, INK, "Builder Extended", "start"))
    out.append(f'<rect width="{W}" height="{H}" fill="#E9E1F6"/>')
    out.append(comic(60, 98, "THE SNEEZY NOSE", 72, STAR, 16).replace('text-anchor="middle"', 'text-anchor="start"'))
    t(790, 92, "Nose Plugs, direction B. The nose blows a bubble with the plugs in it. Buy them and the bubble closes round the nose as a clock.", 25)

    # 1 states
    head(60, 178, "STATES")
    cells = [("OFFER", place(offer(), 0, 0, 1.2), 288), ("PRESSED", place(offer("pressed"), 0, 0, 1.2), 288), ("TIMER", place(timer(29 / 30, "29:00"), 0, 80, 1.6), 224), ("HALF WAY", place(timer(0.5, "15:00"), 0, 80, 1.6), 224), ("LAST MINUTE", place(timer(0.7, "0:42", True), 0, 80, 1.6), 224)]
    x = 60
    for i, (name, art, w) in enumerate(cells):
        cw = 440
        out.append(f'<path d="{rect(x, 204, cw, 660, 30)}" fill="{WHITE}" opacity="0.62"/>')
        k = 1.2 if w == 288 else 1.6
        out.append(g(f"translate({x + (cw - w * k) / 2:.0f} 226)", art))
        out.append(words(x + cw / 2, 836, name, 28, INK, "Builder Extended"))
        x += cw + 20

    # 2 phone
    head(60, 944, "PHONE 844 x 390")
    t(470, 942, "offer 72 x 119, timer 56 x 64, both at x 249, y 66: beside the tip clock", 26)
    pw, ph = 1130, round(1130 * 390 / 844)
    small = lambda im: im.convert("RGB").resize((pw * 2, ph * 2), Image.LANCZOS)
    pic(small(phone(place(offer(), *PHONE_AT, 0.25))), 60, 974, pw, ph)
    pic(small(phone(place(timer(29 / 30, "29:00"), *PHONE_AT, 0.25))), 1210, 974, pw, ph)

    # 3 storyboard
    y0 = 1590
    head(60, y0, "OFFER TO TIMER")
    t(470, y0 - 2, "0.95 s, starts only when Roblox confirms the purchase", 26)
    gone = ink(*[f(ell(144 + 118 * math.sin(math.radians(a)), 190 + 118 * -math.cos(math.radians(a)), r), "air") for a, r in ((20, 13), (75, 19), (128, 12), (180, 17), (232, 13), (290, 18))], o=6)
    rise = ink(f(ell(144, 300, 108, 104), "blown"), f("M86 128C86 160 74 186 70 240L166 206C128 200 118 160 118 128Z", "blown"), o=10) + shine(144, 300, 104)
    rise += g("translate(144 84)", nose("translate(0 12) scale(.76 .84)", (None, None), 0.6, 1.2))
    rise += plug("translate(101 192) scale(.95)") + plug("translate(187 192) scale(.95)") + line("M101 262v44M187 262v44M78 262v22M210 262v22", 9, STAR)
    snap = nose("translate(144 150) scale(1.12 .96)", (0, 0), 0.25, 1.1) + gone + "".join(line(f"M{144 + 152 * math.cos(math.radians(a)):.0f} {150 + 152 * math.sin(math.radians(a)):.0f}L{144 + 184 * math.cos(math.radians(a)):.0f} {150 + 184 * math.sin(math.radians(a)):.0f}", 13, STAR) for a in (-150, -115, -65, -30))
    close = g("translate(32 60)", timer(0.6, "", air="airgold"))
    frames = [("press", "tap", offer("pressed")), ("holds its breath", "Roblox window", offer(wait=True)), ("sniff!", "0.00 s", rise), ("plugged, pop", "0.25 s", snap), ("bubble closes, ring fills", "0.40 s", close), ("ticking", "0.95 s", g("translate(32 60)", timer(1, "30:00")))]
    fw, gap = 360, 24
    for i, (what, when, art) in enumerate(frames):
        x = 60 + i * (fw + gap)
        out.append(f'<path d="{rect(x, y0 + 28, fw, 500, 28)}" fill="{WHITE}" opacity="0.62"/>')
        out.append(place(art, x + (fw - 288 * .82) / 2, y0 + 48, 0.82))
        out.append(words(x + fw / 2, y0 + 478, what, 27, INK) + words(x + fw / 2, y0 + 510, when, 24, MUTED, "Builder Sans Medium"))
        if i:
            out.append(ink(f(f"M{x - 25} {y0 + 258}l26 20l-26 20Z", "cuff"), o=5))

    # 4 desktop
    y1 = 2204
    head(60, y1, "DESKTOP 1440 x 1104")
    t(560, y1 - 2, "offer 104 x 172, timer 80 x 91, both at x 404, y 76: right of the order cloud", 26)
    dw, dh = 960, 736
    pic(desk(place(offer(), *DESK_AT, 104 / 288)).convert("RGB"), 60, y1 + 30, dw, dh)
    pic(desk(place(timer(0.7, "0:42", True), *DESK_AT, 80 / 224)).convert("RGB"), 1050, y1 + 30, dw, dh)

    # 5 true size and colours
    x = 2050
    out.append(words(x, y1 + 66, "1:1", 30, INK, "Builder Extended", "start"))
    out.append(place(offer(), x, y1 + 90, 0.25) + place(timer(29 / 30, "29:00"), x + 92, y1 + 90, 0.25) + place(timer(0.7, "0:42", True), x + 168, y1 + 90, 0.25))
    out.append(place(offer(), x, y1 + 232, 104 / 288) + place(timer(29 / 30, "29:00"), x + 122, y1 + 232, 80 / 224))
    for i, (c, n) in enumerate(((INK, "ink"), (STAR, "gold, ring"), (STAMP, "price"), (SORE, "last minute"), ("#BFE8FF", "bubble"), ("#F5BE96", "nose"))):
        yy = y1 + 448 + i * 53
        out.append(f'<circle cx="{x + 22}" cy="{yy}" r="20" fill="{c}" stroke="{INK}" stroke-width="5"/>')
        t(x + 58, yy + 9, f"{n}  {c}", 24, INK)
    return render(W, H, "".join(out))


if __name__ == "__main__":
    phone(place(offer(), *PHONE_AT, 0.25)).convert("RGB").resize((1688, 780), Image.LANCZOS).save(WORK / "phone.png")
    sheet().convert("RGB").save(HERE / "noseplugs_b.png", optimize=True)
