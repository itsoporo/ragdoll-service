"""The drawings of the stylist card and the badges: glossy rubber shapes with a fat ink rim, as SVG text."""
import math

INK, PAPER, WHITE = "#2A2140", "#F7F4EC", "#FFFFFF"
# name: (light, base, dark)
TONES = {
    "glove": ("#BBA6FF", "#9A7BFF", "#7455E0"), "cuff": ("#FFA184", "#FF7A59", "#DD5636"), "teal": ("#62D8CB", "#23B5A6", "#15897D"),
    "star": ("#FFE58A", "#FFC83D", "#E59E12"), "pink": ("#FFC4DC", "#F28BB6", "#CF5F90"), "steel": ("#F4F8FC", "#C9D2DC", "#93A0B2"),
    "red": ("#FF8D93", "#E8505B", "#B92F40"), "sky": ("#C6EBFF", "#7CC4E8", "#4A96C2"), "green": ("#A4E39A", "#68BE62", "#3F8F45"),
    "navy": ("#8290C8", "#5C64BE", "#3E4590"), "cream": ("#FFFFFF", "#F7F0DC", "#DCCFAE"), "skin": ("#FFDCBB", "#F5BE96", "#D9946A"),
    "wood": ("#D69A5E", "#B5743A", "#8A5224"), "ink": ("#5A4C80", "#3B3058", "#2A2140"), "gold": ("#FFF0B0", "#FFC83D", "#C98A00"),
}


def defs():
    out = []
    for n, (hi, base, lo) in TONES.items():
        out.append(f'<linearGradient id="{n}" x1="0" y1="0" x2="0.25" y2="1"><stop offset="0" stop-color="{hi}"/><stop offset="0.42" stop-color="{base}"/><stop offset="1" stop-color="{lo}"/></linearGradient>')
        # the same, fixed to the picture: a limb is a stroke, and a stroke's own box can have no width
        out.append(f'<linearGradient id="{n}U" gradientUnits="userSpaceOnUse" x1="150" y1="90" x2="250" y2="430"><stop offset="0" stop-color="{hi}"/><stop offset="0.45" stop-color="{base}"/><stop offset="1" stop-color="{lo}"/></linearGradient>')
    return "<defs>" + "".join(out) + "</defs>"


def f(d, tone):  # filled path
    return ("f", d, tone, 0)


def l(d, w, tone):  # rubber limb: a fat round stroke
    return ("l", d, tone, w)


def ell(cx, cy, rx, ry=None):
    ry = ry or rx
    return f"M{cx - rx} {cy}a{rx} {ry} 0 1 0 {2 * rx} 0a{rx} {ry} 0 1 0 {-2 * rx} 0Z"


def rect(x, y, w, h, r=0):
    r = min(r, w / 2, h / 2)
    return f"M{x + r} {y}h{w - 2 * r}a{r} {r} 0 0 1 {r} {r}v{h - 2 * r}a{r} {r} 0 0 1 {-r} {r}h{-(w - 2 * r)}a{r} {r} 0 0 1 {-r} {-r}v{-(h - 2 * r)}a{r} {r} 0 0 1 {r} {-r}Z"


def poly(*p):
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in p) + "Z"


def star(cx, cy, r, inner=0.5, n=5, rot=0):
    return poly(*[(cx + (r if k % 2 == 0 else r * inner) * math.sin(math.radians(rot + k * 180 / n)), cy - (r if k % 2 == 0 else r * inner) * math.cos(math.radians(rot + k * 180 / n))) for k in range(2 * n)])


def heart(cx, cy, s):
    return f"M{cx} {cy + 0.9 * s}C{cx - 1.5 * s} {cy - 0.05 * s} {cx - 0.95 * s} {cy - 1.05 * s} {cx} {cy - 0.38 * s}C{cx + 0.95 * s} {cy - 1.05 * s} {cx + 1.5 * s} {cy - 0.05 * s} {cx} {cy + 0.9 * s}Z"


def ink(*shapes, o=9, tr=""):
    """Shapes that melt into one: all rims first, then all colours."""
    a, b = [], []
    for kind, d, tone, w in shapes:
        fill = tone if tone.startswith("#") else f"url(#{tone})"
        if kind == "f":
            a.append(f'<path d="{d}" fill="{INK}" stroke="{INK}" stroke-width="{2 * o}" stroke-linejoin="round"/>')
            b.append(f'<path d="{d}" fill="{fill}"/>')
        else:
            col = tone if tone.startswith("#") else f"url(#{tone}U)"
            a.append(f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w + 2 * o}" stroke-linecap="round" stroke-linejoin="round"/>')
            b.append(f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
    return f'<g transform="{tr}">' + "".join(a + b) + "</g>"


def line(d, w=9, col=INK, op=1):
    return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" opacity="{op}"/>'


def gloss(d, w=11, op=0.6):
    return line(d, w, WHITE, op)


def dot(cx, cy, r, col=INK, op=1):
    return f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{col}" opacity="{op}"/>'


def g(tr, *s):
    return f'<g transform="{tr}">' + "".join(s) + "</g>"


def word(x, y, s, size, col, rim=0, font="LuckiestGuy"):
    st = f' stroke="{INK}" stroke-width="{2 * rim}" stroke-linejoin="round" paint-order="stroke"' if rim else ""
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" text-anchor="middle" fill="{col}"{st}>{s}</text>'


def eyes(cx, cy, gap, r, look=(0, 0)):
    out = ""
    for m in (-1, 1):
        out += f'<circle cx="{cx + m * gap}" cy="{cy}" r="{r}" fill="{WHITE}" stroke="{INK}" stroke-width="{r * 0.32:.1f}"/>' + dot(cx + m * gap + look[0] * r, cy + look[1] * r, r * 0.52) + dot(cx + m * gap + look[0] * r - r * 0.18, cy + look[1] * r - r * 0.2, r * 0.16, WHITE)
    return out


def hand(tr, fingers, thumb, cuff=True, tone="glove"):
    """Open glove, palm centre at 0,0; fingers = tips, thumb = (corner, tip)."""
    # the limbs' gradient is fixed to the picture (y 90..430), so the hand is drawn there and moved back
    def P(p):
        return f"{p[0] + 200} {p[1] + 300}"
    s = [l(f"M{P((-34, -20))}L{P(fingers[0])}", 58, tone), l(f"M{P((8, -30))}L{P(fingers[1])}", 60, tone), l(f"M{P((44, -14))}L{P(fingers[2])}", 54, tone),
         l(f"M{P((-30, 40))}Q{P(thumb[0])} {P(thumb[1])}", 56, tone), l(f"M{P((-14, 14))}L{P((18, 14))}", 128, tone)]
    out = ink(*s)
    for (bx, by), (tx, ty) in zip(((-34, -20), (8, -30), (44, -14)), fingers):
        out += gloss(f"M{P((bx + (tx - bx) * 0.62 - 12, by + (ty - by) * 0.62))}L{P((tx - 12, ty + 4))}", 12, 0.55)
    if cuff:
        out += ink(f(rect(130, 372, 146, 54, 27), "cuff")) + gloss("M158 390h52", 11)
    return g(tr + " translate(-200 -300)", out)


def scissors(tr, spread=17):
    out = ""
    for m in (1, -1):
        blade = ink(f("M-15 14L-9 -196Q0 -222 13 -196L17 14Z", "steel"), f(rect(-13, 4, 26, 66, 12), "steel"), o=8) + line("M4 -180L6 -10", 6, WHITE, 0.8)
        loop = f'<ellipse cx="{8 if m == 1 else -8}" cy="122" rx="44" ry="56" fill="none" stroke="{INK}" stroke-width="42"/><ellipse cx="{8 if m == 1 else -8}" cy="122" rx="44" ry="56" fill="none" stroke="url(#cuff)" stroke-width="25"/>' + gloss(f"M{-22 if m == 1 else -38} 92q8 -16 24 -20", 7)
        out += g(f"rotate({m * spread}) translate({m * 3} 0) scale({m} 1)", loop, blade)
    return g(tr, out, ink(f(ell(0, 0, 13), "star"), o=7))


# ---------------------------------------------------------------------------------------------- the badges, 512 x 512
def coin(rim, field, inner, rays=True):
    hi, base, lo = TONES[field]
    r = ""
    if rays:
        for k in range(12):
            a, b = math.radians(k * 30 - 7), math.radians(k * 30 + 7)
            r += f'<path d="M256 256L{256 + 260 * math.sin(a):.0f} {256 - 260 * math.cos(a):.0f}L{256 + 260 * math.sin(b):.0f} {256 - 260 * math.cos(b):.0f}Z" fill="{WHITE}" opacity="0.16"/>'
    return (f'<clipPath id="field"><circle cx="256" cy="256" r="203"/></clipPath><circle cx="256" cy="256" r="250" fill="{INK}"/><circle cx="256" cy="256" r="239" fill="url(#{rim})"/>'
            + gloss("M62 172A212 212 0 0 1 166 60", 15, 0.75) + gloss("M190 49l12 -4", 14, 0.7)
            + f'<circle cx="256" cy="256" r="211" fill="{INK}"/><circle cx="256" cy="256" r="202" fill="{base}"/><circle cx="256" cy="246" r="150" fill="{hi}" opacity="0.45"/><g clip-path="url(#field)">{r}{inner}</g>'
            + f'<circle cx="256" cy="256" r="207" fill="none" stroke="{INK}" stroke-width="10"/>')


def first_snip():
    lock = ink(f("M252 236C300 150 214 120 262 40L340 40C312 120 372 160 318 240Z", "wood")) + line("M284 220C318 150 262 130 292 50", 7, TONES["wood"][2]) + line("M308 224C338 160 290 130 318 54", 6, TONES["wood"][0])
    piece = g("translate(356 356) rotate(28)", ink(f("M-30 -44C-10 -60 26 -56 34 -40C24 0 40 24 2 66C4 26 -34 6 -30 -44Z", "wood")) + line("M4 -40C-4 0 20 20 6 48", 6, TONES["wood"][0]))
    return coin("cuff", "teal", lock + piece + scissors("translate(222 282) rotate(56) scale(0.98)", 19) + line("M390 286l22 -8M396 312l22 6", 9))


def five_alive():
    small = "".join(ink(f(star(256 + 142 * math.sin(math.radians(a)), 276 - 142 * math.cos(math.radians(a)), 42, 0.52, rot=a * 0.5), "cream"), o=8) for a in (-82, -41, 41, 82))
    big = ink(f(star(256, 280, 134, 0.56), "star"), o=11) + gloss("M214 236L238 188", 13, 0.8) + eyes(256, 270, 30, 21, (0.1, 0.1)) + line("M226 310Q256 344 286 310", 10) + dot(206, 304, 12, "#FF8F6B", 0.7) + dot(306, 304, 12, "#FF8F6B", 0.7)
    return coin("star", "glove", small + big)


def week_one():
    page = ink(f(rect(140, 140, 232, 244, 26), "cream"), o=11) + f'<path d="M140 212v-46a26 26 0 0 1 26 -26h180a26 26 0 0 1 26 26v46Z" fill="url(#red)"/>' + line("M140 212h232", 9) + gloss("M164 162h70", 11)
    rings = "".join(ink(l(f"M{x} 118v44", 16, "steel"), o=7) for x in (196, 316))
    curl = f'<path d="M372 326v32a26 26 0 0 1 -26 26h-34q50 -6 60 -58Z" fill="{TONES["cream"][2]}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>'
    return coin("teal", "star", g("rotate(-7 256 256)", page, curl, rings, word(250, 366, "7", 172, "url(#cuff)", 9)) + ink(f(star(394, 146, 26, 0.45, 4), "cream"), f(star(118, 372, 22, 0.45, 4), "cream"), o=7))


def hand_slipped():
    waves = "".join(line(f"M{x} {y}q{-10 * m} 34 0 68", 13, WHITE, 0.95) for x, y, m in ((92, 196, 1), (122, 178, 1), (420, 196, -1), (390, 178, -1)))
    face = eyes(252, 296, 27, 19, (0.5, -0.45)) + line("M236 336q18 -12 36 2", 9)  # it looks away: nothing to see here
    drop = ink(f("M344 142c24 34 22 52 0 54c-22 -2 -24 -20 0 -54Z", "sky"), o=7) + gloss("M336 176l2 6", 7)
    return coin("glove", "cuff", waves + hand("translate(252 306) rotate(4) scale(1.02)", ((-76, -150), (4, -178), (76, -142)), ((-108, 20), (-120, -52))) + face + drop)


def pop_star():
    blob = ink(f("M70 520C84 320 172 214 256 214C340 214 428 320 442 520Z", "pink"), o=11)
    tip = ink(f("M206 236C212 186 232 166 256 166C280 166 300 186 306 236C284 254 228 254 206 236Z", "cream"), o=10) + gloss("M230 196q6 -12 16 -14", 9, 0.9)
    shades = ink(f(star(204, 312, 50, 0.6), "ink"), f(star(308, 312, 50, 0.6), "ink"), o=8) + line("M240 306h32", 12) + gloss("M186 306l14 -20", 9, 0.8) + gloss("M290 306l14 -20", 9, 0.8)
    pops = "".join(line(f"M{256 + 108 * math.sin(a):.0f} {206 - 100 * math.cos(a):.0f}L{256 + 146 * math.sin(a):.0f} {206 - 138 * math.cos(a):.0f}", 15, WHITE) for a in (-1.15, -0.6, 0, 0.6, 1.15))
    return coin("pink", "green", pops + blob + tip + shades + line("M222 378Q262 404 298 370", 11) + gloss("M130 372q12 -48 34 -76", 13, 0.55))


def hundred_heads():
    head = ink(f(ell(150, 268, 24, 30), "skin"), f(ell(362, 268, 24, 30), "skin"), f("M160 232C160 150 352 150 352 232C356 340 330 396 256 396C182 396 156 340 160 232Z", "skin"), o=10)
    hawk = ink(f("M206 190C190 150 214 132 206 84C236 104 238 84 256 58C274 84 276 104 306 84C298 132 322 150 306 190C286 172 226 172 206 190Z", "red"), o=10) + gloss("M240 158q-6 -34 8 -62", 11, 0.55)
    face = eyes(256, 250, 38, 27, (0.15, 0.2)) + ink(f(ell(256, 290, 19, 15), "skin"), o=5) + line("M212 214l34 -8M300 214l-34 -8", 12)
    sign = g("rotate(-5 256 370)", ink(f(rect(134, 328, 244, 92, 20), "cream"), o=10), word(256, 404, "100", 92, "url(#glove)", 7))
    return coin("red", "sky", head + hawk + face + sign)


def best_buds():
    back = g("rotate(14 330 236)", ink(f(heart(330, 236, 88), "glove"), o=10) + gloss("M274 196q6 -26 30 -32", 12))
    front = g("rotate(-10 212 290)", ink(f(heart(212, 290, 108), "red"), o=11) + gloss("M136 246q8 -34 40 -42", 14) + eyes(212, 274, 32, 21, (0.4, -0.1)) + line("M182 316Q212 346 242 316", 10))
    more = eyes(338, 222, 24, 16, (-0.4, 0.2)) + line("M322 252q16 14 32 0", 8)
    return coin("red", "pink", back + more + front + ink(f(star(140, 146, 20, 0.45, 4), "cream"), f(star(392, 356, 22, 0.45, 4), "cream"), o=7))


def till_tycoon():
    pile = "".join(ink(f(rect(x - 62, y, 124, 34, 17), "star"), o=9) + line(f"M{x - 34} {y + 12}v12M{x - 10} {y + 14}v12M{x + 14} {y + 14}v12M{x + 38} {y + 12}v12", 6, TONES["star"][2]) for x, y in ((160, 372), (164, 338), (352, 372), (346, 338), (350, 304)))
    big = ink(f(ell(256, 238, 118), "star"), o=12) + f'<circle cx="256" cy="238" r="90" fill="none" stroke="{TONES["star"][2]}" stroke-width="10"/>' + word(256, 300, "$", 164, "url(#cream)", 9) + gloss("M160 206q14 -50 62 -68", 15, 0.8)
    return coin("star", "green", pile + big + ink(f(star(384, 148, 26, 0.42, 4), "cream"), f(star(126, 238, 18, 0.42, 4), "cream"), o=7))


def shop(tr, tone, sign):
    body = ink(f(rect(-92, -40, 184, 150, 10), "cream"), o=9) + ink(f(rect(-70, 6, 78, 66, 8), "sky"), o=6) + gloss("M-54 54l26 -34", 9, 0.8) + ink(f("M30 110v-90a12 12 0 0 1 12 -12h22a12 12 0 0 1 12 12v90Z", tone), o=6) + dot(66, 64, 5, WHITE)
    aw = ""
    for i in range(5):
        x = -110 + i * 44
        aw += f'<path d="M{x} -58h44v44a22 22 0 0 1 -44 0Z" fill="{"url(#%s)" % tone if i % 2 == 0 else PAPER}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>'
    return g(tr, body, ink(f(rect(-110, -62, 220, 30, 8), tone), o=9), aw, sign)


def grand_opening():
    crown = g("translate(256 128)", ink(f("M-58 34L-70 -34L-30 -6L0 -52L30 -6L70 -34L58 34Z", "star"), o=9) + "".join(ink(f(ell(x, y, 9), "red"), o=5) for x, y in ((-70, -38), (0, -56), (70, -38))) + gloss("M-40 18l-6 -26", 9, 0.8))
    ribbon = ink(l("M150 344Q256 392 362 344", 26, "red"), o=8) + ink(f("M256 366L206 330L206 398Z", "red"), f("M256 366L306 330L306 398Z", "red"), f(ell(256, 366, 17), "red"), o=8)
    return coin("star", "navy", shop("translate(256 268) scale(1.28)", "teal", "") + crown + ribbon)


def chain_reaction():
    links = g("translate(256 372) rotate(-8)", "".join(f'<rect x="{x}" y="-28" width="92" height="56" rx="28" fill="none" stroke="{INK}" stroke-width="40"/><rect x="{x}" y="-28" width="92" height="56" rx="28" fill="none" stroke="url(#{t})" stroke-width="23"/>' for x, t in ((-126, "steel"), (34, "steel"), (-46, "star"))) + gloss("M-104 -28h26M56 -28h26M-24 -28h26", 7, 0.8))
    return coin("cuff", "glove", shop("translate(160 222) rotate(-6) scale(0.74)", "teal", "") + shop("translate(352 222) rotate(6) scale(0.74)", "red", "") + links)


def sparks(*at):
    return ink(*[f(star(x, y, r, 0.42, 4), "cream") for x, y, r in at], o=7)


def on_the_board():
    face = lambda x, y, tone: ink(f(ell(x, y, 25), tone), o=6) + dot(x - 8, y - 3, 4) + dot(x + 8, y - 3, 4) + line(f"M{x - 8} {y + 8}q8 7 16 0", 5)
    rows = "".join(ink(f(rect(150, y, 212, 58, 18), "cream"), o=7) + face(184, y + 29, t) + line(f"M222 {y + 22}h{w}M222 {y + 39}h{w - 34}", 9) for y, t, w in ((168, "star", 108), (240, "sky", 90), (312, "cuff", 72)))
    board = ink(f(rect(122, 130, 268, 264, 30), "wood"), o=11) + gloss("M148 154h64", 11, 0.45)
    pin = ink(f("M256 150l-10 -34h20Z", "steel"), o=6) + ink(f(ell(256, 108, 34), "red"), o=9) + gloss("M240 100q6 -14 20 -16", 9, 0.8)
    return coin("cuff", "sky", g("rotate(-5 256 262)", board, rows, pin) + sparks((396, 156, 24), (112, 364, 20)))


def podium():
    step = lambda x, y, h, tone, n: ink(f(rect(x, y, 100, h, 14), tone), o=10) + word(x + 50, y + 74, n, 72, "url(#cream)", 7)
    steps = step(106, 300, 130, "steel", "2") + step(306, 328, 102, "cuff", "3") + step(206, 248, 182, "star", "1")
    winner = ink(f(star(256, 166, 80, 0.55), "star"), o=11) + gloss("M230 138l14 -30", 10, 0.8) + eyes(256, 162, 21, 15, (0.1, 0.1)) + line("M236 190q20 20 40 0", 8)
    return coin("star", "glove", steps + winner + sparks((124, 180, 24), (390, 204, 28)))


def number_one():
    handles = "".join(f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="46" stroke-linecap="round"/><path d="{d}" fill="none" stroke="url(#starU)" stroke-width="26" stroke-linecap="round"/>' for d in ("M182 168C94 160 104 268 204 272", "M330 168C418 160 408 268 308 272"))
    cup = ink(f(rect(232, 296, 48, 70, 10), "gold"), f(rect(190, 352, 132, 38, 14), "gold"), f(rect(168, 386, 176, 44, 16), "wood"), o=10) + ink(f("M168 138H344C340 250 312 312 256 312C200 312 172 250 168 138Z", "star"), o=11)
    return coin("star", "red", handles + cup + gloss("M194 164q4 66 30 100", 14, 0.75) + word(262, 258, "1", 120, "url(#cream)", 8) + sparks((256, 92, 30), (122, 108, 20), (392, 112, 22), (400, 340, 18)))


def better_together():
    left = hand("translate(158 312) rotate(-14) scale(0.74)", ((-76, -150), (4, -178), (76, -142)), ((-108, 20), (-120, -52)))
    right = g("translate(512 0) scale(-1 1)", hand("translate(158 312) rotate(-14) scale(0.74)", ((-76, -150), (4, -178), (76, -142)), ((-108, 20), (-120, -52)), tone="teal"))
    love = ink(f(heart(256, 156, 62), "red"), o=10) + gloss("M216 138q6 -22 24 -26", 10, 0.8)
    return coin("teal", "pink", left + right + love + sparks((148, 126, 22), (372, 134, 22)))


def salon_pet():
    """Biscuit the spaniel halfway through his appointment: ears in rollers, not impressed."""
    coat = "".join(f'<linearGradient id="{n}" x1="0" y1="0" x2="0.25" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="0.42" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></linearGradient>' for n, a, b, c in (("fur", "#FFCB7C", "#E8A551", "#BC7434"), ("ear", "#E08E57", "#B86633", "#8C4722")))
    def roller(tr, w, r, hair, dark):
        ends = ink(f(rect(-w, -r, 2 * w, 2 * r, 11), "cuff"), o=9) + "".join(dot(x, y, 5, "#A83A22") for x in (-w + 15, w - 15) for y in (-r * 0.42, r * 0.42))
        k = w - 33
        return g(tr, ends, ink(f(f"M{-k} {-r - 5}Q0 {-r - 13} {k} {-r - 5}Q{k + 9} 0 {k} {r + 5}Q0 {r + 13} {-k} {r + 5}Q{-k - 9} 0 {-k} {-r - 5}Z", hair), o=8), line(f"M{-k * 0.42} {-r + 4}q-7 {r - 4} 0 {2 * r - 8}M{k * 0.42} {-r + 4}q7 {r - 4} 0 {2 * r - 8}", 6, dark), gloss(f"M{-k + 6} {-r + 7}q-4 8 -3 {r * 0.7}", 7, 0.5))
    cape = ink(f("M120 520C140 420 206 386 280 380C356 376 430 420 450 520Z", "glove"), o=11) + line("M226 428q-16 22 -20 60M336 424q16 22 20 60", 7, TONES["glove"][2]) + gloss("M168 432q10 -12 24 -19", 10, 0.55)
    neck = ink(f("M216 280C226 330 216 360 212 392C250 410 326 406 350 384C342 330 346 290 340 230Z", "fur"), o=10)
    collar = ink(l("M204 392Q280 424 356 386", 24, "cream"), o=9)
    far = ink(f(ell(168, 186, 23, 27), WHITE), o=8) + dot(176, 196, 9) + ink(f("M144 186C146 150 190 150 192 186Z", "fur"), o=7)
    jaw = ink(f("M130 296C126 340 176 354 226 330L236 286Z", "cream"), o=9)
    head = ink(f("M352 300C378 220 350 132 268 130C214 130 186 162 184 206C200 300 260 350 352 300Z", "fur"),
               f("M183 206C166 226 140 214 112 212C82 214 74 246 82 276C90 318 132 330 166 314C204 326 252 316 256 268C252 230 216 220 206 150C190 162 183 186 183 206Z", "cream"), o=10)
    mouth = line("M252 290q16 4 20 24", 9) + "".join(dot(x, y, 5, "#A98F68") for x, y in ((190, 262), (210, 278), (186, 286)))
    tooth = f'<path d="M150 328Q150 310 158 300Q170 310 172 325Z" fill="{WHITE}"/>' + line("M150 325Q150 310 158 300Q170 310 173 324", 7)
    nose = ink(f("M76 214C80 188 126 186 138 204C142 228 116 244 98 244C82 242 74 230 76 214Z", "ink"), o=6) + dot(98, 206, 7, WHITE, 0.9)
    eye = ink(f(ell(240, 212, 31, 32), WHITE), o=9) + dot(259, 221, 16) + dot(253, 216, 5, WHITE) + ink(f("M205 214C204 164 276 160 276 206Q240 204 205 214Z", "fur"), o=8)
    ear = ink(f("M300 186C322 144 384 152 402 194C418 214 406 232 416 252C428 282 400 300 394 338L324 350C320 318 284 306 288 270C274 246 280 208 300 186Z", "ear"), o=10) + line("M318 232q-10 44 20 92M348 206q-4 60 14 112M380 214q24 46 0 98", 7, "#7E3D1C") + gloss("M326 184q20 -12 40 2", 10, 0.4)
    return coin("teal", "sky", coat + cape + neck + collar + g("translate(18 14) rotate(11 280 300) scale(0.93)", far, jaw, head, mouth, tooth, nose, eye, ink(l("M196 150Q206 112 238 120", 15, "#B0602F"), o=8), roller("translate(318 116) rotate(16)", 66, 23, "fur", "#A8652F"), ear, roller("translate(352 354) rotate(-18)", 80, 25, "ear", "#7E3D1C")))


def s_grade():
    """The grade itself, and it knows: a fat gold S with its hair done, comb still in."""
    d = "M352 192C330 142 176 138 172 218C168 292 348 262 346 346C344 432 182 428 158 362"
    quiff = ink(f("M182 170C140 152 146 98 196 98C202 58 270 44 306 70C340 90 330 124 304 126C322 138 314 164 288 160C256 152 214 154 182 170Z", "red"), o=11) + line("M200 138C214 112 244 102 278 106M238 142C252 130 268 126 286 128", 7, TONES["red"][2]) + gloss("M212 100q18 -18 42 -22", 11, 0.55)
    comb = g("translate(306 78) rotate(28)", ink(f(rect(-30, -34, 92, 24, 10), "sky"), *[f(rect(-24 + i * 18, -14, 9, 34, 4), "sky") for i in range(5)], o=8) + gloss("M-10 -23h48", 6, 0.8))
    lids = "".join(f'<path d="M{x - 31} 214A31 31 0 0 1 {x + 31} 214Z" fill="{TONES["star"][1]}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>' for x in (194, 266))
    face = eyes(230, 214, 36, 27, (0.35, 0.3)) + lids + line("M206 274q32 20 54 -8", 10)
    return coin("glove", "teal", g("translate(33 32) scale(0.89)", ink(l(d, 72, "star"), o=12) + gloss("M330 380q-22 22 -58 26", 12, 0.6) + quiff + comb + face) + sparks((106, 292, 26), (412, 268, 20)))


def first_slap():
    """There was a fly. There still is: the hand print is where it used to sit."""
    limbs = ((52, "M-34 -20L-70 -138"), (54, "M8 -30L6 -166"), (48, "M44 -14L74 -130"), (50, "M-30 40Q-96 26 -114 -40"), (122, "M-14 14L18 14"))
    mark = f'<g transform="translate(206 262) rotate(-14) scale(0.92)" opacity="0.8">' + "".join(line(d, w, PAPER) for w, d in limbs) + "</g>"
    wing = lambda tr: g(tr, ink(f("M0 0C-34 -46 -40 -128 0 -140C42 -130 36 -46 0 0Z", "sky"), o=9) + line("M0 -26L-4 -104M4 -50L16 -94", 6, TONES["sky"][2]) + gloss("M-16 -84q-2 -22 6 -36", 8, 0.8))
    legs = ink(l("M250 330Q218 350 212 388", 13, "ink"), l("M290 350Q276 382 284 412", 13, "ink"), l("M336 346Q356 372 354 406", 13, "ink"), o=5)
    body = ink(f(ell(318, 316, 74, 60), "glove"), o=11) + line("M330 262q26 48 0 106M362 276q16 38 2 78", 8, TONES["glove"][2])
    head = ink(f(ell(238, 262, 62, 56), "ink"), o=10)
    face = "".join(ink(f(ell(x, 238, r, r + 5), "cream"), o=8) + dot(x - 8, 250, 13) + dot(x - 12, 247, 4, WHITE) + f'<path d="M{x - r - 3} 236A{r + 3} {r + 8} 0 0 1 {x + r + 3} 236Z" fill="url(#red)" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>' for x, r in ((206, 32), (268, 36)))
    grin = line("M212 294q30 16 52 -8", 9, WHITE)
    return coin("cuff", "green", mark + g("translate(54 48) scale(0.88)", wing("translate(316 270) rotate(12)"), wing("translate(340 280) rotate(52)"), legs, body, head, face, grin))


def walk_in():
    """No appointment, badly overdue: a heap of hair on two legs strolls in off the doormat."""
    mat = g("translate(256 418) rotate(-3)", ink(f(rect(-150, -18, 300, 42, 14), "teal"), o=9) + line("M-120 2h240", 6, TONES["teal"][0]))
    legs = ink(l("M222 330L188 388", 26, "skin"), l("M292 330L326 372", 26, "skin"), o=9) + ink(f("M202 376L214 408Q180 420 138 412Q134 388 172 382Z", "red"), f("M312 352L346 366Q340 398 312 420Q292 414 300 388Z", "red"), o=9)
    hair = ink(f("M250 96C262 70 292 66 304 82C290 84 284 92 286 102C352 112 384 168 380 226C382 270 396 296 408 312C390 320 372 318 360 310C360 330 350 346 336 354C324 350 314 342 308 332C298 350 282 360 266 364C254 356 246 346 242 334C228 350 210 356 192 354C184 344 180 332 180 320C164 330 142 330 124 320C140 300 142 270 140 232C136 162 178 106 250 96Z", "wood"), o=11)
    strands = line("M238 122C196 138 172 178 172 226M300 124C334 142 350 180 350 222M352 262q4 22 14 34M176 266q-2 22 -10 36M246 296q-2 20 -8 32M306 294q2 18 8 30", 8, TONES["wood"][2]) + gloss("M202 138q14 -14 30 -20", 12, 0.5)
    fringe = ink(f("M176 214C190 168 220 146 262 142C304 146 334 168 344 212C330 210 322 204 316 196C308 212 296 218 282 220C276 212 272 204 270 196C260 212 246 220 230 222C224 214 220 208 218 200C208 212 194 216 176 214Z", "wood"), o=7) + line("M252 160q-22 12 -30 30M282 160q20 10 28 28", 7, TONES["wood"][0])
    face = eyes(258, 230, 36, 29, (-0.3, 0.05)) + line("M228 280q30 26 60 0", 10)
    return coin("sky", "star", mat + legs + g("translate(26 14) scale(0.9)", hair, strands, face, g("translate(0 -22)", fringe)) + sparks((112, 176, 22), (410, 190, 24)))


# After Hours: bronze (wood), silver (steel) and gold rims, Fly Swat then Wig Rescue
def fly(tr, tone="green", out=False):
    """Head up, 200 wide; out = it has met the glove."""
    wings = "".join(ink(f(f"M{m * 16} -6C{m * 40} -86 {m * 116} -84 {m * 112} -30C{m * 106} 12 {m * 50} 22 {m * 16} -6Z", "sky"), o=9) + gloss(f"M{m * 64} -50q{m * 16} -8 {m * 26} 2", 8, 0.8) for m in (-1, 1))
    legs = ink(*[l(f"M{m * 34} {y}Q{m * 74} {y + 4} {m * 78} {y + 30}", 11, "ink") for m in (-1, 1) for y in (12, 46)], o=5)
    body = ink(f(ell(0, 40, 48, 62), tone), o=10) + line("M-40 32q40 20 80 0M-38 62q38 20 76 0", 8, TONES[tone][2])
    head = ink(f(ell(0, -38, 54, 46), "ink"), o=9)
    if out:
        face = "".join(ink(f(ell(x, -46, 27), "cream"), o=7) + line(f"M{x - 11} -57l22 22M{x + 11} -57l-22 22", 9) for x in (-28, 28)) + line("M-16 -10q16 -12 32 0", 8, WHITE)
    else:
        face = eyes(0, -46, 28, 25, (0.1, 0.25)) + line("M-14 -10h28", 8, WHITE)
    return g(tr, legs, wings, body, head, face)


def buzz_kill():
    bang = f'<path d="{star(256, 262, 196, 0.72, 11, 8)}" fill="{WHITE}" opacity="0.85"/>'
    return coin("wood", "cuff", bang + fly("translate(256 262) rotate(160) scale(1.42)", "green", True) + sparks((120, 168, 24), (398, 156, 20)))


def slap_happy():
    swish = "".join(line(f"M{x} {y}q{-12 * m} 30 0 62", 12, WHITE, 0.95) for x, y, m in ((112, 330, 1), (400, 330, -1)))
    palm = hand("translate(252 316) rotate(2) scale(1.0)", ((-76, -150), (4, -178), (76, -142)), ((-108, 20), (-120, -52)))
    grin = eyes(252, 302, 27, 19, (0, -0.2)) + ink(f("M222 330Q252 340 282 330Q276 368 252 368Q228 368 222 330Z", "red"), o=6)
    return coin("steel", "teal", swish + palm + grin + fly("translate(116 206) rotate(-34) scale(0.62)", "green", True) + fly("translate(404 222) rotate(38) scale(0.62)", "pink", True))


def no_flies():
    head = ink(f(ell(150, 316, 24, 30), "skin"), f(ell(362, 316, 24, 30), "skin"), f("M160 270C160 190 352 190 352 270C356 390 330 440 256 440C182 440 156 390 160 270Z", "skin"), o=10)
    hair = ink(f("M150 282C140 190 200 150 262 152C330 152 372 196 362 282C344 262 336 246 330 230C290 246 220 246 184 226C178 246 168 266 150 282Z", "cuff"), o=10) + gloss("M190 200q20 -22 48 -26", 11, 0.55)
    calm = line("M196 306q20 14 40 0M276 306q20 14 40 0", 10) + ink(f(ell(256, 334, 18, 14), "skin"), o=5) + line("M218 376q38 34 76 0", 10) + dot(192, 350, 14, "#FF8F6B", 0.6) + dot(320, 350, 14, "#FF8F6B", 0.6)
    away = fly("translate(110 226) rotate(-48) scale(0.52)", "green", True) + fly("translate(256 116) rotate(8) scale(0.48)", "pink", True) + fly("translate(402 226) rotate(48) scale(0.52)", "glove", True)
    return coin("star", "navy", away + g("translate(20 42) scale(0.92)", head + hair + calm) + sparks((168, 146, 20), (346, 146, 20)))


def wig(tr, tone):
    """A bob without anybody in it, 220 wide, the crown of the head at 0,0."""
    hair = ink(f("M-104 96C-128 10 -96 -84 0 -88C96 -84 128 10 104 96C84 112 62 100 60 74C58 40 52 26 40 10C10 24 -30 22 -52 4C-60 28 -60 44 -60 74C-62 100 -84 112 -104 96Z", tone), o=10)
    return g(tr, hair, line("M-84 74C-92 20 -76 -30 -40 -52M84 74C92 20 76 -30 40 -52M4 -62q-8 26 -2 54", 8, TONES[tone][2]), gloss("M-62 -34q18 -26 44 -32", 12, 0.6))


def dummy(tr):
    """A shop-window head on its stand: smooth, patient, top of the head at 0,0."""
    stand = ink(f(rect(-20, 186, 40, 60, 8), "wood"), f(rect(-72, 232, 144, 36, 14), "wood"), o=9)
    face = ink(f("M-74 60C-78 -26 78 -26 74 60C76 142 44 196 0 196C-44 196 -76 142 -74 60Z", "cream"), o=10)
    return g(tr, stand, face, line("M-46 84q16 -14 32 0M14 84q16 -14 32 0", 9), line("M-18 148q18 12 36 0", 9), gloss("M-52 40q4 -18 14 -28", 9, 0.9))


def hair_borne():
    feather = lambda m: g(f"translate({256 + m * 76} 244) scale({m} 1) rotate(-12)", ink(f("M-10 34C6 -30 60 -76 118 -78C112 -56 104 -46 92 -38C104 -38 108 -36 114 -34C104 -14 92 -8 78 -4C86 0 90 2 94 6C70 34 28 46 -10 34Z", "cream"), o=10) + line("M22 10Q50 -20 84 -34M36 20Q56 6 74 -2", 7, TONES["cream"][2]))
    puff = "".join(line(f"M{x} {y}v{h}", 13, WHITE, 0.9) for x, y, h in ((190, 388, 40), (256, 372, 62), (322, 388, 40)))
    return coin("wood", "sky", puff + feather(-1) + feather(1) + wig("translate(256 262) rotate(-6) scale(0.94)", "red") + sparks((186, 122, 20), (330, 118, 24)))


def wig_wrangler():
    return coin("steel", "red", dummy("translate(256 236) scale(0.96)") + wig("translate(256 262) scale(0.92)", "sky") + wig("translate(260 198) rotate(5) scale(0.8)", "star") + wig("translate(252 142) rotate(-6) scale(0.66)", "wood") + sparks((118, 330, 24), (396, 322, 20), (394, 150, 22)))


def big_wig():
    curls = [(172, 268, 38), (340, 268, 38), (170, 200, 42), (342, 200, 42), (196, 134, 42), (316, 134, 42), (256, 104, 48)]
    tower = ink(f("M150 292C130 180 176 84 256 84C336 84 382 180 362 292C330 250 300 236 256 236C212 236 182 250 150 292Z", "pink"), *[f(ell(x, y, r), "pink") for x, y, r in curls], o=11)
    rolls = "".join(line(f"M{x - r * 0.45:.0f} {y + 4}a{r * 0.45:.0f} {r * 0.45:.0f} 0 1 1 {r * 0.5:.0f} {r * 0.42:.0f}", 8, TONES["pink"][2]) for x, y, r in curls) + line("M256 160v64M222 172q-8 30 -18 60M290 172q8 30 18 60", 8, TONES["pink"][2])
    crown = g("translate(256 74) scale(0.72)", ink(f("M-58 34L-70 -34L-30 -6L0 -52L30 -6L70 -34L58 34Z", "star"), o=11) + dot(0, 12, 10, TONES["red"][1]))
    return coin("star", "green", g("translate(46 62) scale(0.82)", dummy("translate(256 226) scale(0.92)") + tower + rolls + crown) + sparks((104, 144, 24), (410, 148, 24), (118, 366, 18), (398, 366, 18)))


# The haircut surprises, tips and water
def wrong_number():
    """The customer's flip phone, off the hook and still ringing."""
    keys = "".join(ink(f(rect(-46 + c * 34, 42 + r * 30, 24, 20, 7), "cream"), o=4) for r in range(3) for c in range(3))
    body = ink(f(rect(-66, 4, 132, 140, 26), "red"), o=11) + keys + gloss("M-52 26v66", 8, 0.45)
    screen = ink(f(rect(-46, -128, 92, 84, 14), "sky"), o=6) + eyes(0, -96, 20, 16, (0.1, 0.15)) + line("M-14 -62q14 -12 28 0", 7) + gloss("M-36 -116h16", 6, 0.9)
    lid = g("rotate(-9)", ink(f(rect(-66, -154, 132, 146, 26), "red"), o=11) + screen + dot(-10, -26, 5) + dot(10, -26, 5) + gloss("M-52 -132v40", 8, 0.55))
    hinge = ink(f(rect(-72, -14, 144, 30, 15), "steel"), o=9) + gloss("M-54 -6h40", 6, 0.9)
    aerial = ink(l("M44 -140V-196", 13, "steel"), f(ell(44, -200, 13), "star"), o=7)
    rings = "".join(line(f"M{256 + m * x} {256 - h}q{m * 26} {h} 0 {2 * h}", 15, WHITE, 0.95) for m in (-1, 1) for x, h in ((116, 34), (148, 58)))
    return coin("glove", "teal", rings + g("translate(252 270) rotate(13)", aerial, body, lid, hinge) + sparks((150, 128, 22), (386, 390, 20)))


def sticky_situation():
    """A wad of gum that has moved in, and a glove that wants it out."""
    hair = ink(f("M20 520C30 390 96 338 150 344C186 316 226 326 256 338C296 316 336 326 366 346C424 342 484 396 494 520Z", "wood"), o=11) + line("M96 452q8 -48 44 -74M168 456q4 -50 30 -84M344 456q-4 -46 -26 -82M418 452q-8 -48 -42 -72", 8, TONES["wood"][2]) + gloss("M92 396q14 -20 34 -28", 11, 0.45)
    gum = ink(f("M150 372C132 326 170 288 212 290C234 262 246 220 262 160L298 164C294 226 300 264 318 290C360 290 388 330 366 372C376 400 344 416 326 398C314 430 280 428 268 404C250 432 214 426 206 398C182 414 142 402 150 372Z", "pink"), o=11)
    face = eyes(258, 332, 34, 25, (0.1, -0.4)) + line("M240 378q18 -14 38 0", 9) + gloss("M172 336q6 -20 26 -24", 12, 0.75) + gloss("M266 244q8 -30 10 -52", 8, 0.7)
    behind = ink(l("M372 88L292 128", 56, "glove"), o=9)
    grip = ink(l("M396 96L372 156", 104, "glove"), l("M368 172L286 172", 54, "glove"), o=9) + gloss("M300 158h40", 10, 0.55) + gloss("M322 98l34 -18", 10, 0.55)
    cuff = g("translate(434 92) rotate(68)", ink(f(rect(-74, -27, 148, 54, 27), "cuff"), o=9) + gloss("M-44 -8h50", 10))
    return coin("pink", "sky", hair + g("translate(8 58) scale(0.87)", behind, gum, face, grip, cuff) + sparks((136, 196, 26), (196, 128, 18)))


def lost_and_found():
    """So that is where the remote went. And the shoe. And lunch."""
    remote = g("translate(150 178) rotate(-28)", ink(f(rect(-32, -88, 64, 170, 18), "ink"), o=10) + ink(f(ell(0, -60, 12), "red"), o=4) + "".join(dot(x, y, 7, c) for y, c in ((-28, PAPER), (-6, "#7CC4E8"), (16, PAPER)) for x in (-14, 14)) + gloss("M-22 -70v24", 5, 0.5))
    bread = "M-78 34L0 -74Q8 -82 16 -74L88 34Q92 46 80 46H-70Q-82 46 -78 34Z"
    lunch = g("translate(258 134) rotate(6)", ink(f(bread, "wood"), o=10), g("translate(4 4) scale(0.8)", f'<path d="{bread}" fill="url(#cream)"/>'), ink(l("M-66 52Q-44 66 -24 52T18 52T60 52T80 52", 15, "green"), o=6), ink(f(rect(-74, 60, 156, 20, 9), "red"), o=6), ink(f(rect(-80, 78, 168, 24, 11), "wood"), o=7))
    shoe = g("translate(366 180) rotate(26)", ink(f("M-44 -64H16Q14 -26 50 -14Q76 -4 72 28H-48Q-54 -20 -44 -64Z", "cuff"), o=10) + ink(f(rect(-56, 22, 134, 24, 12), "cream"), o=8) + line("M2 -34l22 -10M12 -16l22 -12", 8, WHITE) + gloss("M-32 -48v34", 8, 0.55))
    hair = ink(f("M88 372C52 340 62 284 104 276C98 224 158 196 196 218C222 186 292 186 316 218C356 196 414 226 408 276C450 286 460 340 424 372C420 404 384 414 360 400H152C128 414 92 404 88 372Z", "glove"), o=11)
    curls = line("M126 330q-4 -28 24 -30M176 268q8 -24 32 -18M300 254q24 -6 32 18M360 300q28 2 24 30M232 296q22 -16 44 0", 9, TONES["glove"][2]) + gloss("M124 262q10 -22 34 -26", 11, 0.55)
    head = ink(f("M150 366C150 336 362 336 362 366C366 520 146 520 150 366Z", "skin"), o=10) 
    return coin("star", "green", g("translate(33 56) scale(0.87)", remote, lunch, shoe, head, hair, curls, eyes(256, 392, 40, 28, (0, -0.45))))


def hydration():
    """A tall cold one for a dry customer, and it is pleased to be of use."""
    straw = ink(l("M286 220L312 116L350 104", 24, "red"), o=8) + line("M290 186l20 5M299 150l20 5", 9, WHITE, 0.85)
    glass = ink(f("M150 158H362L336 400Q334 420 312 420H200Q178 420 176 400Z", "cream"), o=12)
    water = f'<path d="M160 216Q208 196 256 216T352 216L332 396Q330 410 312 410H200Q182 410 180 396Z" fill="url(#sky)"/>' + line("M162 216Q208 196 256 216T350 216", 8, WHITE)
    ice = g("translate(208 238) rotate(-14)", ink(f(rect(-26, -26, 52, 52, 11), "cream"), o=6) + gloss("M-14 -12h14", 6, 1)) + "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{WHITE}" opacity="0.75"/>' for x, y, r in ((312, 262, 9), (322, 288, 6), (200, 372, 7), (306, 374, 9)))
    face = eyes(258, 304, 34, 25, (0.1, 0)) + ink(f("M228 342Q258 352 288 342Q284 378 258 378Q232 378 228 342Z", "red"), o=6)
    drops = "".join(g(f"translate({x} {y}) scale({k})", ink(f("M0 -46C32 -4 32 36 0 38C-32 36 -32 -4 0 -46Z", "sky"), o=9) + gloss("M-12 10q2 10 8 12", 8, 0.9)) for x, y, k in ((106, 258, 0.95), (412, 232, 0.8), (404, 344, 0.62)))
    return coin("sky", "cuff", drops + straw + glass + water + ice + face + gloss("M172 180l16 150", 11, 0.8))


def keep_the_change():
    """The tip jar, full, with one more on the way in."""
    jar = f'<path d="M150 208Q126 226 126 258V376Q126 418 168 418H344Q386 418 386 376V258Q386 226 362 208Z" fill="url(#sky)" stroke="{INK}" stroke-width="22" stroke-linejoin="round" paint-order="stroke"/>'
    spots = ((176, 380), (230, 382), (284, 382), (336, 380), (170, 334), (214, 340), (298, 340), (342, 334), (182, 294), (244, 300), (322, 294))
    coins = "".join(ink(f(ell(x, y, 33, 27), "star"), o=7) + line(f"M{x - 15} {y - 5}q15 -11 30 0", 6, WHITE, 0.75) for x, y in reversed(spots))
    glass = gloss("M150 260v84", 13, 0.8) + ink(f(rect(142, 186, 228, 32, 16), "steel"), o=9) + gloss("M164 197h70", 7, 0.9)
    label = g("rotate(-5 256 340)", ink(f(rect(174, 298, 164, 86, 16), "cream"), o=9) + word(256, 365, "TIPS", 62, "url(#cuff)", 5))
    drop = g("translate(262 116) rotate(12)", ink(f(ell(0, 0, 56), "star"), o=10) + f'<circle r="40" fill="none" stroke="{TONES["star"][2]}" stroke-width="7"/>' + word(0, 27, "$", 74, "url(#cream)", 6) + gloss("M-42 -14q8 -20 24 -26", 8, 0.85))
    return coin("green", "glove", line("M176 104v46M348 104v46", 13, WHITE, 0.9) + jar + coins + glass + label + drop + sparks((122, 164, 22), (398, 168, 24)))


BADGES = [("on_the_board", on_the_board), ("podium", podium), ("number_one", number_one), ("better_together", better_together), ("salon_pet", salon_pet), ("s_grade", s_grade), ("first_slap", first_slap), ("walk_in", walk_in), ("first_snip", first_snip), ("five_alive", five_alive), ("week_one", week_one), ("hand_slipped", hand_slipped), ("pop_star", pop_star),
          ("hundred_heads", hundred_heads), ("best_buds", best_buds), ("till_tycoon", till_tycoon), ("grand_opening", grand_opening), ("chain_reaction", chain_reaction),
          ("buzz_kill", buzz_kill), ("slap_happy", slap_happy), ("no_flies", no_flies), ("hair_borne", hair_borne), ("wig_wrangler", wig_wrangler), ("big_wig", big_wig),
          ("wrong_number", wrong_number), ("sticky_situation", sticky_situation), ("lost_and_found", lost_and_found), ("hydration", hydration), ("keep_the_change", keep_the_change)]


# ---------------------------------------------------------------------------------------------- the card
def mirror():
    """512 x 560, hole at the middle: a dressing-room mirror. The avatar goes under it."""
    outer, hole = rect(46, 40, 420, 440, 120), rect(108, 102, 296, 316, 78)
    frame = f'<path d="{outer}{hole}" fill-rule="evenodd" fill="{INK}" stroke="{INK}" stroke-width="22" stroke-linejoin="round"/><path d="{outer}{hole}" fill-rule="evenodd" fill="url(#cream)"/>'
    bulbs = ""
    for x, y in [(77, 190), (77, 270), (77, 350), (435, 190), (435, 270), (435, 350), (176, 71), (256, 71), (336, 71), (106, 108), (406, 108)]:
        bulbs += dot(x, y, 34, "#FFE58A", 0.35) + ink(f(ell(x, y, 19), "star"), o=6) + dot(x - 6, y - 7, 6, WHITE, 0.95)
    shelf = ink(f(rect(20, 448, 472, 62, 26), "wood"), o=11) + gloss("M56 468h150", 11, 0.45) + gloss("M224 468h14", 11, 0.45)
    shine = line("M150 176L196 130", 20, WHITE, 0.35) + line("M150 226L240 136", 11, WHITE, 0.3)
    return frame + shine + bulbs + shelf


def glove():
    """440 x 460: the salon's glove, scissors at the ready, leaning on the card's corner."""
    sc = scissors("translate(250 170) rotate(24) scale(0.86)", 13)
    s = [l("M176 250Q214 214 262 232", 60, "glove"), l("M176 282Q230 262 278 284", 58, "glove"), l("M178 318Q226 320 262 332", 54, "glove"), l("M140 262Q152 196 196 176", 58, "glove"), l("M146 296L166 296", 122, "glove"), l("M112 366L130 330", 84, "glove")]
    arm = ink(*s) + gloss("M226 216q18 -2 30 4", 11) + gloss("M240 266q16 -2 28 6", 11) + gloss("M150 220q8 -22 26 -34", 12) + line("M190 262q26 -14 60 -4M192 298q28 -8 62 4", 7, TONES["glove"][2])
    return g("translate(26 58) scale(0.84)", sc, arm, g("translate(96 396) rotate(32)", ink(f(rect(-74, -26, 148, 58, 29), "cuff"), o=10) + gloss("M-46 -8h56", 11)))


def ribbon():
    """620 x 150, stretched to nothing: the title is written over it."""
    tails = ink(f("M20 54L132 54L132 136L20 136L52 95Z", "cuff"), f("M600 54L488 54L488 136L600 136L568 95Z", "cuff"), o=9) + "".join(f'<path d="M{a} 118L{b} 118L{b} 136Z" fill="{INK}"/>' for a, b in ((92, 132), (528, 488)))
    return tails + ink(f(rect(92, 14, 436, 104, 16), "cuff"), o=9) + gloss("M118 34h110", 10, 0.5) + line("M114 100h392", 5, TONES["cuff"][2])


def pattern():
    """640 x 372, white on nothing: the tools of the trade scattered over the card."""
    import random
    rng, out = random.Random(4), ""
    comb = lambda: f'<path d="{rect(-46, -20, 92, 16, 7)}"/>' + "".join(f'<path d="{rect(-44 + i * 13, -8, 7, 28, 3)}"/>' for i in range(7))
    snips = lambda: f'<path d="M-5 0L-2 -44L6 -44L8 0Z" transform="rotate(16)"/><path d="M-8 0L-6 -44L2 -44L5 0Z" transform="rotate(-16)"/><g fill="none" stroke="#fff" stroke-width="7"><circle cx="-13" cy="20" r="11"/><circle cx="13" cy="20" r="11"/></g>'
    curl = lambda: '<path d="M-24 10C-24 -22 22 -22 22 6C22 28 -8 26 -6 8C-5 -4 10 -2 8 8" fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round"/>'
    glint = lambda: f'<path d="{star(0, 0, 20, 0.36, 4)}"/>'
    kinds = [comb, glint, snips, curl, glint]
    k = 0
    for r in range(5):
        for c in range(7):
            x, y = 20 + c * 104 + (52 if r % 2 else 0), 22 + r * 84
            out += f'<g transform="translate({x} {y}) rotate({rng.randint(-40, 40)}) scale(0.8)">{kinds[(k * 2 + r * 2) % 5]()}</g>'
            k += 1
    return f'<g fill="{WHITE}">{out}</g>'


CARD = [("pattern", pattern, 640, 372, 640), ("mirror", mirror, 512, 560, 360), ("glove", glove, 440, 460, 230), ("ribbon", ribbon, 620, 150, 420)]  # name, drawing, canvas, width in the module
