"""Run with Python 3, resvg-py and Pillow to rebuild the product art and size proof."""

import base64
import sys
from pathlib import Path

import resvg_py
from PIL import Image

OUT = Path(__file__).resolve().parent
PASSES = OUT.parent / "v2" / "passes"
sys.path.insert(0, str(OUT.parents[2] / "tools" / "card"))
from art import INK, PAPER, WHITE, coin, defs, dot, ell, eyes, f, g, gloss, heart, ink, line, rect, star


def shape(path, tone, rim=8):
    return ink(f(path, tone), o=rim)


def paint(path, color, opacity=1):
    return f'<path d="{path}" fill="{color}" opacity="{opacity}"/>'


def sparkle(x, y, size):
    return shape(star(x, y, size, 0.35, n=4), WHITE, 5)


def money(x, y, scale=1, angle=0):
    disc = shape(ell(0, 0, 52), "star", 8)
    disc += line(ell(0, 0, 38), 5, "#DF9012")
    disc += paint(star(0, 1, 31, 0.54), "#BD7107")
    disc += paint(star(0, -2, 29, 0.54), "#FFF4BA")
    disc += gloss("M-42 -11Q-36 -36 -13 -41", 8, 0.87)
    return g(f"translate({x} {y}) rotate({angle}) scale({scale})", disc)


def stack(x, y, count):
    out = ""
    for i in range(count):
        face = shape(rect(-49, -20, 98, 25, 12), "star", 6)
        face += line("M-9 -12v10M7 -12v10M23 -12v10", 5, "#D8830A")
        face += gloss("M-37 -12h12", 5, 0.8)
        out += g(f"translate({x + i % 2 * 4} {y - i * 26})", face)
    return out


def note(x, y, angle, scale=1):
    # The short edge of a banknote, with an engraved border and corner rosettes.
    bill = shape(rect(-54, 0, 108, 188, 7), "#92F4AB", 8)
    bill += paint(rect(-44, 10, 88, 168, 3), "#37B87F")
    bill += paint("M-43 35Q-20 35 -20 11H20Q20 35 43 35V154H-43Z", "#ABF5B1")
    bill += dot(-34, 21, 5, "#CDFFCE") + dot(34, 21, 5, "#CDFFCE")
    bill += paint(ell(0, 91, 35, 42), "#198661") + paint(ell(0, 91, 25, 33), "#48C580")
    bill += gloss("M-38 5h36", 5, 0.8)
    return g(f"translate({x} {y}) rotate({angle}) scale({scale})", bill)


def bundle():
    # A banded brick of cash, drawn in perspective to show the thickness.
    bills = shape("M-70 -14L70 -14V19L48 46H-70Z", "#179465", 7)
    bills += line("M-61 34H44L61 15", 5, "#7CEBA8")
    bills += shape("M-70 19L-46 -33H70L48 19Z", "#98F8B7", 6)
    bills += paint("M-54 10L-40 -23H55L41 10Z", "#32B77D")
    bills += paint(ell(0, -6, 25, 13), "#97F8B5")
    bills += shape("M-28 19L-6 -33H31L9 19V46H-28Z", "cream", 5)
    bills += line("M-25 19H6", 5, "#B39367")
    return g("translate(315 337) rotate(-9)", bills)


def tip_jar():
    jar = shape("M173 190H339V214Q364 224 364 253V354Q364 395 322 395H190Q148 395 148 354V253Q148 224 173 214Z",
                "sky", 10)
    jar += paint("M164 328V258Q164 235 186 226H325Q348 235 348 258V328Z", "#DBF7FF")
    jar += line("M179 378Q256 389 333 378", 8, "#A5E8FF")
    jar += money(208, 323, 0.73, -21) + money(301, 315, 0.81, 9)
    jar += money(252, 340, 0.76, 12)
    jar += gloss("M163 294V256Q163 241 176 234M163 312v5", 10, 0.93)
    jar += gloss("M345 250v44", 9, 0.72)
    jar += shape(heart(255, 261, 46), "red", 7) + gloss("M226 253q3 -12 14 -12", 7)
    jar += shape(rect(153, 166, 206, 42, 16), "teal", 9)
    jar += gloss("M170 179h46M229 179h6", 7, 0.86)
    jar += line("M304 180v13M322 180v13M340 180v13", 6, "#126F74")
    # A coin caught halfway through the slot.
    jar += '<clipPath id="slot"><rect width="512" height="166"/></clipPath>'
    jar += '<g clip-path="url(#slot)">' + money(256, 130, 0.92, 16) + '</g>'
    jar += line("M207 166h98", 12)
    return coin("gold", "pink", g("translate(23 13) scale(.91) rotate(-8 256 256)", jar)
                + sparkle(111, 251, 21) + sparkle(370, 141, 24))


def cash_envelope():
    envelope = shape("M110 223L239 121Q256 107 273 121L402 223V347Q402 366 384 366H128Q110 366 110 347Z",
                     "cream", 10)
    envelope += paint("M111 224L256 130L401 224V342H111Z", "#C58B52")
    envelope += note(173, 164, -29, 0.92) + note(247, 101, -5) + note(341, 143, 23)
    envelope += shape("M110 222L256 301L402 222V352Q402 372 381 372H131Q110 372 110 352Z", "cream", 9)
    envelope += shape("M113 356L238 275Q256 263 274 275L399 356Q395 372 379 372H133Q117 372 113 356Z", "cream", 7)
    envelope += gloss("M125 246v45M139 354l56 -36", 8, 0.95)
    envelope += shape(ell(256, 296, 43), "gold", 7)
    envelope += shape(heart(256, 294, 30), "red", 4) + gloss("M237 288q2 -6 8 -6", 5)
    return coin("gold", "glove", g("translate(10 4) scale(.96) rotate(-8 256 256)", envelope)
                + sparkle(116, 169, 21))


def full_till():
    # The raised display, two key banks and pulled-out cash drawer silhouette a register.
    till = shape(rect(190, 130, 80, 70, 12), "steel", 7)
    till += shape(rect(151, 98, 154, 59, 16), "ink", 8)
    till += shape(rect(163, 109, 130, 37, 8), "teal", 5)
    till += gloss("M180 136l17 -17M200 136l17 -17", 8, 0.72)
    till += line("M258 127h20", 9, "#B1FCE8")
    till += shape("M109 297L130 200Q135 181 156 181H345Q369 181 374 205L395 297V337H109Z", "cuff", 10)
    till += gloss("M133 252l10 -47q3 -11 16 -11h68", 8, 0.84)
    till += shape(rect(287, 204, 67, 59, 13), "red", 6)
    till += gloss("M300 227v-4q0 -6 7 -6h18", 6)
    for row in range(2):
        for col in range(3):
            x = 157 + col * 42 - 5 * row
            till += shape(rect(x, 207 + row * 32, 31, 22, 6), "cream", 5)
    till += shape(rect(104, 277, 298, 81, 15), "ink", 8)
    till += note(159, 284, -18, 0.53) + note(229, 272, -6, 0.58)
    till += stack(321, 330, 2)
    till += shape(rect(122, 333, 268, 57, 15), "cuff", 9)
    till += gloss("M138 352q0 -7 11 -7h47", 7)
    till += shape(rect(204, 347, 98, 23, 11), "gold", 6)
    till += money(358, 148, 0.72, 13)
    return coin("gold", "teal", g("translate(0 -9) rotate(-5 256 256)", till) + sparkle(103, 168, 22))


def salon_safe():
    safe = shape(rect(119, 131, 285, 243, 38), "gold", 10)
    safe += gloss("M134 239v-69q0 -23 24 -23h101M279 147h12", 10, 0.85)
    safe += shape(rect(157, 167, 210, 171, 21), "ink", 8)
    safe += shape(rect(167, 176, 191, 152, 18), "navy", 5)
    safe += gloss("M181 228v-26q0 -13 14 -13h35", 7, 0.53)
    for y in (186, 273):
        safe += shape(rect(348, y, 35, 49, 9), "star", 6)
        safe += gloss(f"M357 {y + 9}v21", 6, 0.82)
    # Heavy three-spoke vault handle.
    safe += shape(ell(256, 250, 65), "ink", 6)
    safe += shape(ell(256, 250, 49), "steel", 6)
    for angle in (0, 120, 240):
        arm = shape(rect(244, 177, 24, 76, 10), "gold", 6)
        arm += gloss("M252 191v18", 5, 0.86)
        safe += g(f"rotate({angle} 256 250)", arm)
    safe += shape(ell(256, 250, 25), "star", 7) + gloss("M242 247q3 -9 12 -10", 6, 0.85)
    crown = shape("M193 134L180 88L223 105L256 68L289 105L332 88L319 134Z", "star", 8)
    crown += gloss("M200 120l-4 -11M238 107l17 -20", 6, 0.85)
    crown += shape("M256 97L270 112L256 127L242 112Z", "red", 4)
    loot = stack(135, 344, 3) + bundle() + money(196, 343, 0.90, -12)
    return coin("gold", "navy", safe + crown + loot + sparkle(393, 150, 26) + sparkle(100, 218, 20))


def nose_plugs():
    # A contented customer, close up: the nose is the biggest thing on the face, and both nostrils are corked.
    # The plugs stand upright, apart and bright: splayed or dark they read as a moustache at 50 px.
    face = ink(f(ell(84, 250, 26, 36), "skin"), f(ell(428, 250, 26, 36), "skin"),
               f("M92 226C92 66 420 66 420 226C426 366 372 432 256 432C140 432 86 366 92 226Z", "skin"), o=10)
    face += gloss("M120 206Q128 148 176 126", 12, 0.75)
    face += dot(126, 318, 23, "#FF8F6B", 0.6) + dot(386, 318, 23, "#FF8F6B", 0.6)
    face += eyes(256, 172, 56, 31, (0.1, 0.35))
    face += line("M166 134Q186 114 214 122M346 134Q326 114 298 122", 11)
    face += line("M212 402Q256 424 300 402", 10)
    nose = ink(f(ell(178, 274, 50, 44), "skin"), f(ell(334, 274, 50, 44), "skin"), f(ell(256, 254, 80, 70), "skin"), o=9)
    nose += gloss("M208 236Q218 206 246 200", 14, 0.95)
    for x in (200, 312):
        plug = paint(ell(0, 0, 38, 21), INK)
        plug += shape("M-24 -2Q-24 -12 0 -12Q24 -12 24 -2V52Q24 76 0 76Q-24 76 -24 52Z", "star", 8)
        plug += gloss("M-11 8v32", 9, 0.95)
        nose += g(f"translate({x} 298)", plug)
    return coin("gold", "glove", g("translate(15 17) scale(.94)", face + nose))


def bow():
    # Twin loops, fishtail ends and a gold knot. The whole bow stays inside the coin.
    tail = "M-8 0Q-33 30 -101 52L-61 51L-52 78Q-19 62 0 20Z"
    loop = "M-8 -12C-60 -65 -95 -66 -108 -35Q-121 -6 -110 19C-98 45 -46 27 -8 14Z"
    ribbon = ""
    for side in (1, -1):
        end = shape(tail, "red", 7)
        ribbon += g(f"scale({side} 1)", end)
    for side in (1, -1):
        wing = shape(loop, "red", 9)
        wing += paint("M-19 0Q-99 -24 -104 9Q-108 37 -19 11Z", "#9F163B")
        wing += line("M-95 12Q-82 -2 -29 7", 6, "#F74E60")
        wing += gloss("M-98 -18Q-94 -58 -54 -34", 10, 0.88)
        ribbon += g(f"scale({side} 1)", wing)
    ribbon += shape(rect(-26, -28, 52, 56, 17), "star", 8) + gloss("M-15 0v-9q0 -8 9 -8h7", 7, 0.92)
    return g("translate(256 419) scale(.94)", ribbon)


def render(content):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">{defs()}{content}</svg>'
    return resvg_py.svg_to_bytes(svg_string=svg, skip_system_fonts=True)


def gift(png):
    data = base64.b64encode(png).decode("ascii")
    return render(f'<image width="512" height="512" href="data:image/png;base64,{data}"/>' + bow())


def proof(rows):
    # Use the actual PNGs. Keep the two cash rows aligned and show small sizes on dark ink.
    sheet = Image.new("RGB", (1000, 810), PAPER)
    for row, names in enumerate(rows):
        top = row * 270
        sheet.paste(INK, (0, top + 186, sheet.width, top + 270))
        for i, name in enumerate(names):
            center = 500 + (2 * i + 1 - len(names)) * 96
            with Image.open(OUT / f"{name}.png") as icon:
                assert icon.size == (512, 512) and icon.mode == "RGBA"
                for size, y in ((150, 18), (50, 203)):
                    tile = icon.resize((size, size), Image.Resampling.LANCZOS)
                    sheet.paste(tile, (center - size // 2, top + y), tile)
    sheet.save(OUT / "contact_sheet.png")


if __name__ == "__main__":
    cash = [tip_jar, cash_envelope, full_till, salon_safe]
    passes = ["time_stone", "boombox", "more_save_slots", "jewelry_box", "hand_signs"]
    names = [draw.__name__ for draw in cash]
    for draw in cash:
        (OUT / f"{draw.__name__}.png").write_bytes(render(draw()))
    (OUT / "nose_plugs.png").write_bytes(render(nose_plugs()))  # for the whole salon, so it has no gift version
    for folder, keys in ((OUT, names), (PASSES, passes)):
        for key in keys:
            (OUT / f"gift_{key}.png").write_bytes(gift((folder / f"{key}.png").read_bytes()))
    proof([names + ["nose_plugs"], ["gift_" + key for key in names], ["gift_" + key for key in passes]])
