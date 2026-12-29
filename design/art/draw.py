"""Small SVG vocabulary shared by the release boards. Requires resvg-py."""
from html import escape
from pathlib import Path
import os
import resvg_py

DESIGN = Path(__file__).resolve().parents[1]
FONTS = sorted(Path(os.getenv("LOCALAPPDATA", ".")).glob("Roblox/Versions/*/content/fonts"))
INK, PAPER, SHADE, MUTED = '#2A2140', '#F7F4EC', '#E9E1CC', '#6B6280'
LILAC, HI, LO, CORAL = '#9A7BFF', '#BBA6FF', '#6F52D9', '#FF7A59'
TEAL, DARK, NOTE, PINK = '#23B5A6', '#16877C', '#FFF0A8', '#F29FC0'
GOLD, WHITE, SKY, ROSE = '#FFC83D', '#FFFFFF', '#BFE8FF', '#D9576B'
BODY, KEY, PRINT, COMIC = 'Builder Sans', 'Builder Extended', 'Oswald', 'Luckiest Guy'


def group(s, x=0, y=0, k=1, a=0, alpha=1):
    return f'<g transform="translate({x} {y}) rotate({a}) scale({k})" opacity="{alpha}">{s}</g>'


def style(c, w, line):
    return f'fill="{c}" stroke="{line if w else "none"}" stroke-width="{w}"'


def path(d, c='none', w=0, line=INK):
    return f'<path d="{d}" {style(c,w,line)}/>'


def rect(x, y, width, height, c, r=0, w=0, line=INK):
    return f'<rect x="{x}" y="{y}" width="{width}" height="{height}" rx="{r}" {style(c,w,line)}/>'


def dot(x, y, r, c, w=0, line=INK, ry=None):
    return f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{ry or r}" {style(c,w,line)}/>'


def text(x, y, s, size, font=BODY, c=INK, anchor='middle', stroke=0):
    weight = 700 if font in (PRINT, KEY, BODY) else 400
    base = y + size * ({PRINT:.39, COMIC:.31}.get(font,.34))
    return (f'<text x="{x}" y="{base}" font-family="{font}" font-size="{size}" '
            f'font-weight="{weight}" text-anchor="{anchor}" paint-order="stroke" '
            f'{style(c,stroke,INK)}>{escape(s)}</text>')


def render(folder, name, art, w, h, scale=1):
    folder.mkdir(parents=True, exist_ok=True)
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" '
           f'stroke-linecap="round" stroke-linejoin="round">{art}</svg>')
    data = resvg_py.svg_to_bytes(svg_string=svg, width=w*scale, height=h*scale,
                                 font_dirs=[str(d) for d in FONTS[-1:]], skip_system_fonts=bool(FONTS))
    (folder / (name+'.png')).write_bytes(data)
