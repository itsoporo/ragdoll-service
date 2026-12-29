"""Typeset the five ad concepts, split plates, ranked contact sheet and scale proof."""

import base64
from functools import lru_cache
from html import escape
import os
from pathlib import Path
import shutil
import subprocess
import sys

import resvg_py

OUT = Path(__file__).resolve().parents[1]
BLENDER = OUT.parents[2] / "tools" / "blender"
CACHE = BLENDER / "_out" / "v2"
sys.path.insert(0, str(BLENDER))

# Stable IDs are independent of the order in which the proposals are shown.
ICONS = ["first_snip", "pink_guard", "clay_mask", "half_buzz", "double_peace", "brush_time"]
THUMBS = [
    "just_a_trim",
    "four_hands",
    "mask_in_progress",
    "dump_to_spa",
    "halfway",
    "cherry_lips",
    "three_cuts",
    "head_massage",
]
PASSES = ["time_stone", "boombox", "more_save_slots", "jewelry_box"]
ADS = ["just_a_trim", "four_hands", "dump_to_spa", "paint_and_peel", "same_order"]
KINDS = {"I": ("icons", ICONS), "T": ("thumbnails", THUMBS), "P": ("passes", PASSES), "A": ("ads", ADS)}
RANK = {"I": [1, 2, 4, 3, 5, 6], "T": [1, 2, 4, 3, 5, 7, 6, 8], "A": [1, 2, 5, 3, 4], "P": [2, 3, 4, 1]}
INK, IVORY, GOLD, MINT = "#2A2140", "#FFF9ED", "#FFD341", "#78F4D1"
FONT = "Luckiest Guy"
FONTS = [
    str(
        sorted(
            (Path(os.environ["LOCALAPPDATA"]) / "Roblox/Versions").glob("*/content/fonts/LuckiestGuy-Regular.ttf")
        )[-1]
    )
]
FONTS += [str(Path(os.environ["WINDIR"]) / "Fonts" / (f + ".ttf")) for f in ("segoeui", "segoeuib", "consolab")]


def file(kind, i):
    directory, names = KINDS[kind]
    prefix = "" if kind == "P" else f"{kind}{i:02}_"
    return OUT / directory / (prefix + names[i - 1] + ".png")


def plate(id):
    return CACHE / f"launch_{id}.png"


def render(dest, width, height, *body):
    doc = (
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'width="{width}" height="{height}" viewBox="0 0 {width} {height}">' + "".join(body) + "</svg>"
    )
    dest.parent.mkdir(exist_ok=True, parents=True)
    dest.write_bytes(resvg_py.svg_to_bytes(svg_string=doc, font_files=FONTS, skip_system_fonts=True))


@lru_cache(maxsize=80)
def png(path, size):
    # Lanczos reduction only for the proof sheets. Masters use the native camera output.
    if size:
        data = subprocess.check_output(
            [
                "ffmpeg",
                "-v",
                "error",
                "-threads",
                "1",
                "-i",
                str(path),
                "-vf",
                f"scale={size}:-1:flags=lanczos",
                "-frames:v",
                "1",
                "-threads",
                "1",
                "-f",
                "image2pipe",
                "-vcodec",
                "png",
                "-",
            ]
        )
    else:
        data = path.read_bytes()
    return base64.b64encode(data).decode("ascii")


def picture(path, x, y, w, h, proof=False):
    src = png(path, w if proof else None)
    return f'<image x="{x}" y="{y}" width="{w}" height="{h}" xlink:href="data:image/png;base64,{src}"/>'


def box(x, y, w, h, color, radius=0):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" fill="{color}"/>'


def path(d, color, stroke="none", width=0):
    return f'<path d="{d}" fill="{color}" stroke="{stroke}" stroke-linejoin="round" stroke-width="{width}"/>'


def group(trans, *parts):
    return f'<g transform="{trans}">' + "".join(parts) + "</g>"


def label(x, y, txt, size=26, color=INK, font="Segoe UI", anchor="start", weight=700):
    return (
        f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="{font}" font-weight="{weight}" '
        f'font-size="{size}" fill="{color}">{escape(txt)}</text>'
    )


def headline(x, y, txt, size, color, angle=0, rim=14):
    def letters(offset, stroke, tone):
        return (
            f'<text y="{offset}" text-anchor="middle" font-family="{FONT}" font-size="{size}" '
            f'fill="{tone}" stroke="{INK}" stroke-width="{stroke}" stroke-linejoin="round">{escape(txt)}</text>'
        )

    return group(
        f"translate({x} {y}) rotate({angle})",
        letters(11, rim * 2, INK),
        letters(0, rim * 2, INK),
        letters(0, 0, color),
    )


def strip(ids):
    w = 1920 // len(ids)
    return "".join(picture(plate(k), i * w, 0, w, 1080) for i, k in enumerate(ids))


def masters():
    for n in range(1, 7):
        dest = file("I", n)
        dest.parent.mkdir(exist_ok=True)
        shutil.copyfile(plate(f"i{n}b"), dest)
    for n, source in {1: "t1", 2: "t2b", 3: "t3", 5: "t5b", 6: "t6b", 8: "t8b"}.items():
        dest = file("T", n)
        dest.parent.mkdir(exist_ok=True)
        shutil.copyfile(plate(source), dest)
    render(file("T", 4), 1920, 1080, strip(["t4a", "t4b"]), box(953, 0, 14, 1080, IVORY))
    render(
        file("T", 7),
        1920,
        1080,
        strip(["t7a", "t7b", "t7c"]),
        box(635, 0, 10, 1080, IVORY),
        box(1275, 0, 10, 1080, IVORY),
    )


def ad_art():
    import render_launch

    brand = CACHE / "title.png"
    render_launch.logo(1017).save(brand)

    def logo(x, y, width):
        return picture(brand, x, y, width, round(width * 570 / 1017))

    def still(index, *body):
        render(file("A", index), 1920, 1080, *body)

    def full(name):
        return picture(plate(name), 0, 0, 1920, 1080)

    # The game uses speech clouds for orders and a purple glove for the last letter of the logo.
    blob = (
        "M120 262 C72 152 211 45 324 106 C427 5 591 77 609 145 "
        "C742 115 806 269 732 348 Q802 433 718 518 L837 617 L637 563 "
        "C564 663 406 641 356 605 C218 674 82 574 116 482 C7 441 34 286 120 262Z"
    )
    still(
        1,
        full("a1"),
        path(blob, IVORY, INK, 24),
        headline(398, 322, "JUST A", 166, GOLD, -6, 11),
        headline(412, 523, "TRIM!", 214, "#FF856D", -6, 13),
        logo(132, 671, 533),
    )
    still(2, full("t2b"), headline(969, 954, "4 HANDS. 1 HEAD.", 153, GOLD, -3, 15))
    arrow = "M822 485H966V407L1137 540L966 673V596H822Z"
    still(
        3,
        strip(["t4a", "t4b"]),
        box(950, 0, 20, 1080, IVORY),
        path(arrow, GOLD, INK, 22),
        headline(465, 923, "THE DUMP", 147, IVORY, -5),
        headline(1444, 923, "GRAND SPA", 146, GOLD, -5),
    )
    still(
        4,
        full("a4"),
        logo(1203, 121, 542),
        headline(1470, 633, "PAINT IT.", 181, MINT, -6),
        headline(1494, 847, "PEEL IT.", 198, IVORY, -6),
    )
    still(
        5,
        strip(["a5l", "a5r"]),
        box(946, 0, 28, 1080, IVORY),
        headline(958, 165, "SAME ORDER", 140, IVORY, -2),
        headline(959, 621, "VS", 209, GOLD, -10, 18),
        headline(963, 991, "WHO WINS?", 173, MINT, -3),
    )


def caption(kind, i):
    return (
        KINDS[kind][1][i - 1]
        .replace("_", " ")
        .title()
        .replace(" To ", " to ")
        .replace(" In ", " in ")
        .replace(" A ", " a ")
        .replace(" And ", " and ")
    )


def proof():
    elements = [box(0, 0, 1110, 548, IVORY)]
    for row, kind in enumerate(("I", "P")):
        y = 70 + row * 254
        title = "GAME ICONS" if row == 0 else "GAME PASSES"
        elements.append(label(40, y - 24, title, 29, INK, FONT, weight=400))
        for j, i in enumerate(RANK[kind]):
            x = 40 + 176 * j
            elements += [
                picture(file(kind, i), x, y, 150, 150, True),
                label(x + 75, y + 180, f"{kind}{i:02}   " + caption(kind, i), 15, anchor="middle"),
            ]
    elements.extend(
        [
            label(756, 393, "150 × 150", 47, INK, FONT, weight=400),
            label(756, 432, "View at 100% zoom", 23),
            label(756, 462, "Ranked left to right", 21, "#706081", weight=400),
        ]
    )
    render(OUT / "proof_150.png", 1110, 548, *elements)


def contact():
    w, h = 2064, 2160
    content = [
        box(0, 0, w, h, IVORY),
        box(0, 0, w, 186, INK),
        picture(CACHE / "title.png", 55, 6, 310, 174, True),
        label(415, 104, "LAUNCH ART", 79, IVORY, FONT, weight=400),
        label(416, 147, "Ranked left to right, then top to bottom within each set.", 28, "#E9DFEF", weight=400),
        label(2005, 101, "V2  /  23 CANDIDATES", 32, GOLD, "Consolas", "end"),
        label(2005, 144, "RAGDOLL SERVICE", 25, IVORY, "Consolas", "end"),
    ]

    def section(y, kind, heading, specs, width, height, columns, pitch, x0=60, dy=0):
        content.extend(
            [
                label(60, y, heading, 48, INK, FONT, weight=400),
                label(w - 60, y - 4, specs, 26, "#69567A", "Consolas", "end"),
            ]
        )
        for j, i in enumerate(RANK[kind]):
            x = x0 + (j % columns) * pitch
            top = y + 26 + j // columns * dy
            content.append(picture(file(kind, i), x, top, width, height, True))
            if kind == "P":
                content.append(
                    label(
                        x + width / 2,
                        top + height + 37,
                        f"P{i:02}   " + caption(kind, i),
                        27,
                        INK,
                        anchor="middle",
                    )
                )
            else:
                content.extend(
                    [
                        box(x, top + height + 13, 68, 36, GOLD if j == 0 else INK, 7),
                        label(
                            x + 34,
                            top + height + 40,
                            f"{kind}{i:02}",
                            24,
                            INK if j == 0 else IVORY,
                            "Consolas",
                            "middle",
                        ),
                        label(x + 83, top + height + 41, caption(kind, i), 26),
                    ]
                )

    section(255, "I", "GAME ICONS", "06    /    512 × 512", 304, 304, 6, 328)
    section(713, "T", "THUMBNAILS", "08    /    1920 × 1080", 468, 263, 4, 492, dy=344)
    section(1480, "A", "AD CONCEPTS", "05    /    1920 × 1080", 368, 207, 5, 394)
    section(1840, "P", "GAME PASSES", "04    /    512 × 512    /    CIRCULAR", 196, 196, 4, 484, 208)
    render(OUT / "contact_sheet.png", w, h, *content)


if __name__ == "__main__":
    for task in (masters, ad_art, proof, contact):
        if len(sys.argv) == 1 or task.__name__ in sys.argv[1:]:
            task()
