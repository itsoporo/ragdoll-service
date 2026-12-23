"""The drawings of the stylist card and the ten badges: glossy rubber shapes with a fat ink rim, as SVG text."""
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


def hand(tr, fingers, thumb, cuff=True):
    """Open glove, palm centre at 0,0; fingers = tips, thumb = (corner, tip)."""
    # the limbs' gradient is fixed to the picture (y 90..430), so the hand is drawn there and moved back
    def P(p):
        return f"{p[0] + 200} {p[1] + 300}"
    s = [l(f"M{P((-34, -20))}L{P(fingers[0])}", 58, "glove"), l(f"M{P((8, -30))}L{P(fingers[1])}", 60, "glove"), l(f"M{P((44, -14))}L{P(fingers[2])}", 54, "glove"),
         l(f"M{P((-30, 40))}Q{P(thumb[0])} {P(thumb[1])}", 56, "glove"), l(f"M{P((-14, 14))}L{P((18, 14))}", 128, "glove")]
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


# ---------------------------------------------------------------------------------------------- the ten badges, 512 x 512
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


BADGES = [("first_snip", first_snip), ("five_alive", five_alive), ("week_one", week_one), ("hand_slipped", hand_slipped), ("pop_star", pop_star),
          ("hundred_heads", hundred_heads), ("best_buds", best_buds), ("till_tycoon", till_tycoon), ("grand_opening", grand_opening), ("chain_reaction", chain_reaction)]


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
