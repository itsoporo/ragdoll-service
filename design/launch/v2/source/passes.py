"""Draw the five pass symbols with the stylist card's vector brushes. Needs resvg-py."""

from pathlib import Path
import sys

import resvg_py

OUTPUT = Path(__file__).resolve().parents[1] / "passes"
sys.path.insert(0, str(OUTPUT.parents[3] / "tools" / "card"))
from art import WHITE, coin, defs, dot, ell, f, g, gloss, heart, ink, l, line, rect, star  # noqa: E402


def fill(path, color, opacity=1):
    return f'<path d="{path}" fill="{color}" opacity="{opacity}"/>'


def shape(path, color, rim=8):
    return ink(f(path, color), o=rim)


def spark(x, y, size):
    return shape(star(x, y, size, 0.36, n=4), WHITE, 5)


def rewind():
    # A cut-corner salon timer. Its dial is a single piece of faceted green glass.
    case = ink(l("M256 116V90", 38, "steel"), f(rect(212, 76, 88, 33, 10), "steel"), o=8)
    case += gloss("M224 87h48", 6)
    case += shape("M183 121H329L399 191V337L329 407H183L113 337V191Z", "teal", 10)
    case += fill("M183 121H329L301 164H210L156 215L113 191Z", "#8BFFBF")
    case += fill("M329 121L399 191L353 216L301 164Z", "#42D9A6")
    case += fill("M113 191L156 215V311L113 337Z", "#29AD95")
    case += fill("M113 337L156 311L210 365H301L329 407H183Z", "#08765F")
    case += fill("M301 365L353 311L399 337L329 407Z", "#085A60")
    case += shape(ell(256, 264, 102), "cream", 7)
    for i in range(12):
        case += g(
            f"rotate({i * 30} 256 264)",
            line("M256 178v12" if i % 3 == 0 else "M256 179v4", 8 if i % 3 == 0 else 5),
        )
    case += line("M256 199V264L300 290", 17) + shape(ell(256, 264, 14), "cuff", 6)
    case += gloss("M150 182l42 -42h41", 10) + gloss("M253 140h9", 9)
    case += ink(l("M104 275A153 153 0 0 0 408 275", 30, "star"), f("M406 193L350 281L461 273Z", "star"), o=9)
    case += gloss("M109 288Q118 361 189 395", 7) + gloss("M401 225l-15 23", 6)
    return coin("gold", "navy", g("translate(16 22) scale(.93) rotate(-9 256 256)", case))


def boom():
    pieces = ink(l("M167 206V140Q167 124 185 124H327Q345 124 345 141V206", 25, "ink"), o=7)
    pieces += gloss("M179 116H301", 6, 0.45)
    pieces += shape(rect(124, 162, 53, 34, 7), "cuff", 6)
    pieces += shape(rect(70, 184, 372, 192, 26), "glove", 9)
    pieces += gloss("M83 219v-9q0-12 15-12h197", 9)
    pieces += line("M108 358h286", 9, "#5538A6")
    for x in (152, 360):
        pieces += shape(ell(x, 284, 65), "steel", 7)
        pieces += shape(ell(x, 284, 50), "ink", 6)
        pieces += shape(ell(x, 284, 23), "star", 5)
        pieces += gloss(f"M{x - 35} 265q9 -16 29 -19", 6, 0.6)
    pieces += shape(rect(226, 230, 60, 42, 7), "teal", 6)
    for x, h in ((238, 11), (249, 20), (260, 14), (272, 23)):
        pieces += line(f"M{x} 262v-{h}", 5, "#C7FFE2")
    pieces += shape(rect(225, 290, 62, 47, 8), "cream", 6)
    pieces += line("M239 310h34", 13) + dot(241, 310, 4, WHITE) + dot(271, 310, 4, WHITE)
    note = ink(
        l("M328 161V79L409 63V147", 16, "pink"),
        f("M327 78L409 62V90L327 106Z", "pink"),
        f(ell(309, 163, 26, 20), "pink"),
        f(ell(390, 149, 26, 20), "pink"),
        o=7,
    )
    pieces += g("translate(14 56) scale(.84)", note, gloss("M333 81l62 -12", 5))
    return coin("gold", "teal", g("translate(36 43) scale(.855) rotate(-8 256 256)", pieces))


def more():
    cards = ""
    for turn, tone in ((-19, "glove"), (-7, "cuff")):
        cards += g(f"rotate({turn} 262 333)", shape(rect(148, 102, 215, 268, 18), tone))
    # File tabs and the metal shutter are visible even when the plus covers the label.
    disk = shape("M148 159H329L376 206V377Q376 393 360 393H148Q131 393 131 376V176Q131 159 148 159Z", "sky", 10)
    disk += shape("M175 159H312V226Q312 239 300 239H187Q175 239 175 226Z", "steel", 7)
    disk += line("M278 176v44", 24) + gloss("M194 175h44", 7)
    disk += shape(rect(163, 272, 180, 121, 13), "cream", 7)
    disk += line("M189 302h102M189 329h63", 10, "#9189A1")
    disk += gloss("M144 251v-65q0-14 11-14", 7)
    cards += g("rotate(5 256 256)", disk)
    cards += shape(ell(354, 317, 76), "teal", 9)
    cards += ink(l("M354 276v82M313 317h82", 28, "#FFFFFF"), o=6)
    return coin("gold", "navy", g("translate(28 23) scale(.91)", cards))


def jewel():
    box = shape("M127 303L108 176Q105 131 151 126Q253 108 362 126Q407 131 403 176L384 303Z", "red", 9)
    box += shape("M153 278L138 178Q136 157 157 154Q248 138 352 154Q374 157 372 178L358 278Z", "ink", 6)
    box += gloss("M125 184q-9-40 31-44l59-7", 8)
    box += shape("M129 274L99 317L249 378L411 316L381 274Z", "pink", 8)
    # The central ring sits behind the lip of the case.
    box += ink(l(ell(254, 282, 65, 72), 27, "gold"), o=7)
    box += gloss("M184 292q-4-24 9-44", 7)
    box += shape("M184 191L213 159H296L325 191L254 252Z", "sky", 8)
    box += fill("M185 191L254 251L230 191Z", "#4485D1")
    box += fill("M324 191L254 251L278 191Z", "#2964AB")
    box += fill("M213 160H296L278 191H230Z", "#E5FCFF")
    box += line("M186 191H323M214 162L231 191L254 248L278 191L296 162", 5)
    box += gloss("M235 175h29", 6)
    box += shape("M99 316Q256 335 411 316L394 379Q383 403 359 406Q254 422 148 406Q123 401 115 377Z", "red")
    box += line("M111 332Q253 351 397 332", 10, "#FF9F9D")
    box += shape(rect(225, 322, 62, 55, 11), "gold", 6)
    box += dot(256, 342, 9) + line("M256 342v17", 9)
    box += spark(356, 181, 33) + spark(159, 224, 22)
    return coin("gold", "glove", g("translate(20 11) scale(.92) rotate(-6 256 256)", box))


def signs():
    # A glove throwing "rock on", with the heart sign's heart between the raised fingers.
    hand = ink(
        l("M214 320L171 163", 62, "glove"),  # index
        l("M311 320L354 185", 56, "glove"),  # little finger
        l("M245 322L241 268", 60, "glove"),  # the two folded ones
        l("M290 326L292 276", 58, "glove"),
        l("M232 338L294 338", 128, "glove"),
    )
    hand += line("M268 272v34", 8)
    hand += ink(l("M202 353Q230 318 298 330", 54, "glove"), o=9) + gloss("M221 334q26 -17 57 -13", 9)
    hand += gloss("M157 172l22 75", 12) + gloss("M343 195l-17 53", 11)
    hand += ink(f(rect(182, 392, 164, 56, 27), "cuff")) + gloss("M211 410h58", 11)
    love = ink(f(heart(268, 137, 47), "red"), o=9) + gloss("M235 130q1 -19 19 -20", 9)
    return coin("gold", "pink", g("translate(10 10) scale(.96) rotate(-6 256 256)", hand, love, spark(392, 130, 30), spark(116, 268, 22)))


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    for key, draw in [
        ("time_stone", rewind),
        ("boombox", boom),
        ("more_save_slots", more),
        ("jewelry_box", jewel),
        ("hand_signs", signs),
    ]:
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">{defs()}{draw()}</svg>'
        (OUTPUT / (key + ".png")).write_bytes(resvg_py.svg_to_bytes(svg_string=svg, skip_system_fonts=True))
