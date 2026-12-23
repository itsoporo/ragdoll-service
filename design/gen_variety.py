#!/usr/bin/env python3
"""Customer variety sheet: what Shared.Looks + client Variety/Accessories aim for.

    python design/gen_variety.py   -> design/05_variety.svg  (render to png/05_variety.png with headless Edge)

Front views at 60 px/stud using the measured head profile (HeadData half-widths per height), so the morph
ranges drawn here are the ones the runtime applies.
"""
import math, os

HERE = os.path.dirname(os.path.abspath(__file__))
S = 52  # px per stud
INK = "#2B2140"
FONT = "font-family:'Segoe UI',Arial,sans-serif"
# measured base head: (y, half width) of face/scalp at the widest x
PROFILE = [(1.99, 0.18), (2.05, 0.5), (2.2, 0.83), (2.5, 0.92), (2.8, 1.02), (3.0, 1.04), (3.2, 1.04), (3.4, 1.0),
           (3.7, 0.82), (3.9, 0.63), (4.0, 0.45), (4.07, 0.0)]


def hw(y):
    for (y0, w0), (y1, w1) in zip(PROFILE, PROFILE[1:]):
        if y0 <= y <= y1:
            t = (y - y0) / (y1 - y0)
            return w0 + (w1 - w0) * t
    return 0.0


def bell(y, c, s):
    return math.exp(-((y - c) / s) ** 2)


def f(v):
    return f"{v:.1f}"


class C:
    """One character: parameters mirror Shared.Looks fields."""

    def __init__(self, name, **k):
        self.name = name
        d = dict(skin="#F5BE96", hair="#8A4B2D", shirt="#22B5A5", shirt2="#FFFFFF", pattern="solid", style="classic",
                 sx=1.0, sy=1.0, jaw=0.0, brow=0.0, chin=0.0, cheek=0.0, nose=1.0, nosew=1.0, ears=1.0, earout=0.0,
                 eyes=1.0, eyesp=0.0, bthick=1.0, btilt=0.0, barch=0.0, uni=False, beard="none", glasses=None,
                 earrings=None, hat=None, note="")
        d.update(k)
        self.__dict__.update(d)


def head_path(c, ox, oy):
    pts = []
    ys = [1.99 + i * (4.07 - 1.99) / 40 for i in range(41)]
    for side in (1, -1):
        seq = ys if side == 1 else list(reversed(ys))
        for y in seq:
            w = hw(y) * c.sx * (1 + c.jaw * bell(y, 2.25, 0.32) + c.brow * bell(y, 3.7, 0.35) + c.cheek * bell(y, 2.6, 0.25))
            yy = 2.0 + (y - 2.0) * c.sy
            if y < 2.28:
                yy -= c.chin * (2.28 - y) / 0.29
            pts.append((ox + side * w * S, oy - yy * S))
    return "M" + " L".join(f"{f(x)},{f(y)}" for x, y in pts) + " Z"


def px(ox, oy, x, y):
    return ox + x * S, oy - y * S


def shirt(c, ox, oy, cid):
    o = []
    # torso: rounded bust 0..1.5 studs, half width 1.5 * shoulder
    w = 1.5
    path = (f"M{f(ox - w * S)},{f(oy)} C{f(ox - w * S)},{f(oy - 1.2 * S)} {f(ox - 0.9 * S)},{f(oy - 1.52 * S)} {f(ox)},{f(oy - 1.52 * S)} "
            f"C{f(ox + 0.9 * S)},{f(oy - 1.52 * S)} {f(ox + w * S)},{f(oy - 1.2 * S)} {f(ox + w * S)},{f(oy)} Z")
    o.append(f'<clipPath id="{cid}"><path d="{path}"/></clipPath>')
    o.append(f'<path d="{path}" fill="{c.shirt}"/>')
    g = [f'<g clip-path="url(#{cid})">']
    x0, x1, y0, y1 = ox - w * S, ox + w * S, oy - 1.6 * S, oy
    p2 = c.shirt2
    if c.pattern == "stripes":
        y = y0
        while y < y1:
            g.append(f'<rect x="{f(x0)}" y="{f(y)}" width="{f(x1 - x0)}" height="{f(0.12 * S)}" fill="{p2}"/>')
            y += 0.3 * S
    elif c.pattern == "pinstripe":
        x = x0
        while x < x1:
            g.append(f'<rect x="{f(x)}" y="{f(y0)}" width="{f(0.035 * S)}" height="{f(y1 - y0)}" fill="{p2}"/>')
            x += 0.18 * S
    elif c.pattern == "dots":
        for i in range(-8, 9):
            for j in range(0, 9):
                cx, cy = ox + i * 0.32 * S + (0.16 * S if j % 2 else 0), y1 - j * 0.28 * S
                g.append(f'<circle cx="{f(cx)}" cy="{f(cy)}" r="{f(0.07 * S)}" fill="{p2}"/>')
    elif c.pattern == "plaid":
        for k in range(-6, 7):
            g.append(f'<rect x="{f(ox + k * 0.42 * S)}" y="{f(y0)}" width="{f(0.14 * S)}" height="{f(y1 - y0)}" fill="{p2}" opacity="0.45"/>')
        for k in range(0, 6):
            g.append(f'<rect x="{f(x0)}" y="{f(y1 - k * 0.42 * S)}" width="{f(x1 - x0)}" height="{f(0.14 * S)}" fill="{p2}" opacity="0.45"/>')
    elif c.pattern == "hawaiian":
        import random
        r = random.Random(c.name)
        for _ in range(16):
            cx, cy = r.uniform(x0, x1), r.uniform(y0, y1)
            for a in range(5):
                ang = a * 2 * math.pi / 5
                g.append(f'<circle cx="{f(cx + math.cos(ang) * 0.09 * S)}" cy="{f(cy + math.sin(ang) * 0.09 * S)}" r="{f(0.07 * S)}" fill="{p2}"/>')
            g.append(f'<circle cx="{f(cx)}" cy="{f(cy)}" r="{f(0.04 * S)}" fill="#FFD84A"/>')
    elif c.pattern == "zigzag":
        for k in range(0, 5):
            y = y1 - 0.15 * S - k * 0.34 * S
            pts = " ".join(f"{f(x0 + i * 0.2 * S)},{f(y - (0.1 * S if i % 2 else 0))}" for i in range(17))
            g.append(f'<polyline points="{pts}" fill="none" stroke="{p2}" stroke-width="{f(0.07 * S)}"/>')
    g.append("</g>")
    o += g
    o.append(f'<path d="{path}" fill="none" stroke="{INK}" stroke-width="2"/>')
    # collar strip and neck
    o.append(f'<ellipse cx="{f(ox)}" cy="{f(oy - 1.5 * S)}" rx="{f(0.56 * S)}" ry="{f(0.08 * S)}" fill="#F7F4EC" stroke="{INK}" stroke-width="1.5"/>')
    return o


def hair_back(c, ox, oy):
    """Hair behind the head (long styles, mullet, rat tail)."""
    o = []
    col = c.hair
    if c.style == "long":
        o.append(f'<path d="M{f(ox - 1.15 * S)},{f(oy - 3.4 * S)} Q{f(ox - 1.35 * S)},{f(oy - 2.0 * S)} {f(ox - 1.05 * S)},{f(oy - 1.45 * S)} '
                 f'L{f(ox + 1.05 * S)},{f(oy - 1.45 * S)} Q{f(ox + 1.35 * S)},{f(oy - 2.0 * S)} {f(ox + 1.15 * S)},{f(oy - 3.4 * S)} Z" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    elif c.style == "mullet":
        o.append(f'<path d="M{f(ox - 1.0 * S)},{f(oy - 3.0 * S)} Q{f(ox - 1.2 * S)},{f(oy - 2.0 * S)} {f(ox - 0.8 * S)},{f(oy - 1.55 * S)} '
                 f'L{f(ox + 0.8 * S)},{f(oy - 1.55 * S)} Q{f(ox + 1.2 * S)},{f(oy - 2.0 * S)} {f(ox + 1.0 * S)},{f(oy - 3.0 * S)} Z" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    elif c.style == "rattail":
        o.append(f'<path d="M{f(ox + 0.55 * S)},{f(oy - 2.3 * S)} Q{f(ox + 1.25 * S)},{f(oy - 1.8 * S)} {f(ox + 1.0 * S)},{f(oy - 1.05 * S)}" fill="none" stroke="{col}" stroke-width="{f(0.12 * S)}" stroke-linecap="round"/>')
    elif c.style == "curly":
        for i in range(22):
            a = math.pi * (0.05 + 0.9 * i / 21)
            cx, cy = ox + math.cos(a) * 1.25 * S * c.sx, oy - (3.25 + math.sin(a) * 1.05) * S
            o.append(f'<circle cx="{f(cx)}" cy="{f(cy)}" r="{f(0.32 * S)}" fill="{col}" stroke="{INK}" stroke-width="1.5"/>')
    return o


def hair_front(c, ox, oy):
    o = []
    col = c.hair
    top = oy - 4.07 * c.sy * S
    w = 1.06 * c.sx * S
    def cap(lo_y, fringe=True, lw=1.0):
        yb = oy - lo_y * S
        return (f'<path d="M{f(ox - w * lw)},{f(yb)} C{f(ox - w * 1.12)},{f(top - 0.1 * S)} {f(ox + w * 1.12)},{f(top - 0.1 * S)} {f(ox + w * lw)},{f(yb)} '
                + (f'Q{f(ox + 0.5 * S)},{f(oy - 3.35 * S)} {f(ox)},{f(oy - 3.6 * S)} Q{f(ox - 0.4 * S)},{f(oy - 3.3 * S)} {f(ox - w * lw)},{f(yb)} Z"' if fringe else 'Z"')
                + f' fill="{col}" stroke="{INK}" stroke-width="2"/>')
    if c.style in ("classic", "long", "mullet", "rattail"):
        o.append(cap(3.05 if c.style != "rattail" else 3.25))
    elif c.style == "bowl":
        yb = oy - 3.3 * S
        o.append(f'<path d="M{f(ox - w * 1.05)},{f(oy - 2.85 * S)} C{f(ox - w * 1.15)},{f(top - 0.15 * S)} {f(ox + w * 1.15)},{f(top - 0.15 * S)} {f(ox + w * 1.05)},{f(oy - 2.85 * S)} '
                 f'L{f(ox + w * 0.9)},{f(yb)} L{f(ox - w * 0.9)},{f(yb)} Z" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    elif c.style == "spiky":
        pts = []
        n = 9
        for i in range(n + 1):
            a = math.pi * (1 - i / n)
            r = 1.05 + (0.45 if i % 2 else 0)
            pts.append((ox + math.cos(a) * r * w, oy - (3.15 + math.sin(a) * (0.95 + (0.45 if i % 2 else 0))) * S))
        o.append(f'<polygon points="{" ".join(f"{f(x)},{f(y)}" for x, y in pts)}" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    elif c.style == "quiff":
        o.append(cap(3.15, fringe=False))
        o.append(f'<path d="M{f(ox - 0.7 * S)},{f(oy - 3.7 * S)} C{f(ox - 0.6 * S)},{f(oy - 4.9 * S)} {f(ox + 0.9 * S)},{f(oy - 4.8 * S)} {f(ox + 0.75 * S)},{f(oy - 3.75 * S)} Z" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    elif c.style == "curly":
        for i in range(9):
            a = math.pi * (0.1 + 0.8 * i / 8)
            cx, cy = ox + math.cos(a) * 0.85 * S, oy - (3.55 + math.sin(a) * 0.55) * S
            o.append(f'<circle cx="{f(cx)}" cy="{f(cy)}" r="{f(0.3 * S)}" fill="{col}" stroke="{INK}" stroke-width="1.5"/>')
    elif c.style == "crown":
        o.append(cap(3.05))
        o.append(f'<ellipse cx="{f(ox)}" cy="{f(top + 0.25 * S)}" rx="{f(0.42 * S)}" ry="{f(0.2 * S)}" fill="{c.skin}" stroke="{INK}" stroke-width="1.5"/>')
    elif c.style == "horseshoe":
        for side in (-1, 1):
            o.append(f'<path d="M{f(ox + side * w * 0.98)},{f(oy - 2.95 * S)} Q{f(ox + side * w * 1.18)},{f(oy - 3.4 * S)} {f(ox + side * w * 0.8)},{f(oy - 3.75 * S)} '
                     f'L{f(ox + side * w * 0.9)},{f(oy - 3.0 * S)} Z" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    return o


def face(c, ox, oy):
    o = []
    # ears
    for side in (-1, 1):
        ex = ox + side * (1.0 * c.sx + 0.05 + c.earout * 0.4) * S
        o.append(f'<ellipse cx="{f(ex)}" cy="{f(oy - 2.98 * S)}" rx="{f(0.16 * c.ears * S)}" ry="{f(0.27 * c.ears * S)}" fill="{c.skin}" stroke="{INK}" stroke-width="2"/>')
    o.append(f'<path d="{head_path(c, ox, oy)}" fill="{c.skin}" stroke="{INK}" stroke-width="2.2"/>')
    # cheeks blush
    for side in (-1, 1):
        o.append(f'<ellipse cx="{f(ox + side * 0.6 * S)}" cy="{f(oy - 2.65 * S)}" rx="{f(0.16 * S)}" ry="{f(0.08 * S)}" fill="#F2797B" opacity="0.45"/>')
    # eyes
    for side in (-1, 1):
        ex, ey = ox + side * (0.36 + c.eyesp) * S, oy - 3.06 * c.sy * S + (c.sy - 1) * 0
        r = 0.22 * c.eyes * S
        o.append(f'<circle cx="{f(ex)}" cy="{f(ey)}" r="{f(r)}" fill="#FBF8F2" stroke="{INK}" stroke-width="2"/>')
        o.append(f'<circle cx="{f(ex + side * -0.03 * S)}" cy="{f(ey)}" r="{f(r * 0.45)}" fill="#1F1A33"/>')
        o.append(f'<circle cx="{f(ex + side * -0.06 * S)}" cy="{f(ey - r * 0.2)}" r="{f(r * 0.14)}" fill="#fff"/>')
    # brows
    bc = "#3a2418" if c.hair in ("#F0DC96", "#F5F2EA", "#9696A0") else c.hair
    for side in (-1, 1):
        cx, cy = ox + side * (0.4 + (-0.08 if c.uni else 0)) * S, oy - 3.5 * S
        L = 0.3 * (1.35 if c.uni else 1) * S
        t = 0.06 * c.bthick * S
        ang = side * c.btilt
        dx, dy = math.cos(math.radians(ang)) * L, math.sin(math.radians(ang)) * L
        o.append(f'<path d="M{f(cx - dx)},{f(cy - dy)} Q{f(cx)},{f(cy - c.barch * S * 2)} {f(cx + dx)},{f(cy + dy)}" stroke="{bc}" stroke-width="{f(t * 2)}" fill="none" stroke-linecap="round"/>')
    # nose
    o.append(f'<ellipse cx="{f(ox)}" cy="{f(oy - 2.8 * S)}" rx="{f(0.24 * c.nose * c.nosew * S)}" ry="{f(0.22 * c.nose * S)}" fill="{c.skin}" stroke="{INK}" stroke-width="2"/>')
    # mouth
    o.append(f'<path d="M{f(ox - 0.34 * S)},{f(oy - 2.5 * S)} Q{f(ox)},{f(oy - 2.36 * S)} {f(ox + 0.34 * S)},{f(oy - 2.5 * S)}" stroke="#B0414F" stroke-width="5" fill="none" stroke-linecap="round"/>')
    return o


def beard(c, ox, oy):
    o = []
    col = c.hair
    if c.beard == "moustache":
        o.append(f'<path d="M{f(ox - 0.36 * S)},{f(oy - 2.52 * S)} Q{f(ox)},{f(oy - 2.75 * S)} {f(ox + 0.36 * S)},{f(oy - 2.52 * S)} Q{f(ox)},{f(oy - 2.6 * S)} {f(ox - 0.36 * S)},{f(oy - 2.52 * S)} Z" fill="{col}" stroke="{INK}" stroke-width="1.5"/>')
    elif c.beard == "handlebar":
        o.append(f'<path d="M{f(ox - 0.55 * S)},{f(oy - 2.72 * S)} Q{f(ox - 0.45 * S)},{f(oy - 2.5 * S)} {f(ox)},{f(oy - 2.64 * S)} Q{f(ox + 0.45 * S)},{f(oy - 2.5 * S)} {f(ox + 0.55 * S)},{f(oy - 2.72 * S)}" fill="none" stroke="{col}" stroke-width="{f(0.09 * S)}" stroke-linecap="round"/>')
    elif c.beard in ("full", "chinstrap", "goatee"):
        if c.beard == "full":
            d = (f"M{f(ox - 1.0 * c.sx * S)},{f(oy - 2.95 * S)} Q{f(ox - 1.0 * S)},{f(oy - 1.75 * S)} {f(ox)},{f(oy - 1.7 * S)} "
                 f"Q{f(ox + 1.0 * S)},{f(oy - 1.75 * S)} {f(ox + 1.0 * c.sx * S)},{f(oy - 2.95 * S)} L{f(ox + 0.75 * S)},{f(oy - 2.65 * S)} "
                 f"Q{f(ox)},{f(oy - 2.15 * S)} {f(ox - 0.75 * S)},{f(oy - 2.65 * S)} Z")
            o.append(f'<path d="{d}" fill="{col}" stroke="{INK}" stroke-width="1.5"/>')
            o.append(f'<path d="M{f(ox - 0.38 * S)},{f(oy - 2.52 * S)} Q{f(ox)},{f(oy - 2.72 * S)} {f(ox + 0.38 * S)},{f(oy - 2.52 * S)}" fill="none" stroke="{col}" stroke-width="{f(0.08 * S)}"/>')
        elif c.beard == "chinstrap":
            o.append(f'<path d="M{f(ox - 0.98 * S)},{f(oy - 2.9 * S)} Q{f(ox - 0.9 * S)},{f(oy - 1.95 * S)} {f(ox)},{f(oy - 1.95 * S)} Q{f(ox + 0.9 * S)},{f(oy - 1.95 * S)} {f(ox + 0.98 * S)},{f(oy - 2.9 * S)}" fill="none" stroke="{col}" stroke-width="{f(0.1 * S)}"/>')
        else:
            o.append(f'<path d="M{f(ox - 0.22 * S)},{f(oy - 2.3 * S)} Q{f(ox)},{f(oy - 1.75 * S)} {f(ox + 0.22 * S)},{f(oy - 2.3 * S)} Z" fill="{col}" stroke="{INK}" stroke-width="1.5"/>')
    elif c.beard == "stubble":
        import random
        r = random.Random(c.name)
        for _ in range(120):
            a = r.uniform(0.15, math.pi - 0.15)
            rr = r.uniform(0.55, 0.95)
            o.append(f'<circle cx="{f(ox + math.cos(a) * rr * S)}" cy="{f(oy - (2.55 - math.sin(a) * rr * 0.6) * S)}" r="1" fill="{col}" opacity="0.7"/>')
    return o


def accessories(c, ox, oy):
    o = []
    if c.earrings:
        for side in (-1, 1):
            ex, ey = ox + side * (1.0 * c.sx + 0.05) * S, oy - 2.72 * S
            if c.earrings == "hoops":
                o.append(f'<circle cx="{f(ex)}" cy="{f(ey + 0.12 * S)}" r="{f(0.12 * S)}" fill="none" stroke="#E6B428" stroke-width="3"/>')
            else:
                o.append(f'<circle cx="{f(ex)}" cy="{f(ey)}" r="{f(0.05 * S)}" fill="#7FD8FF" stroke="{INK}" stroke-width="1"/>')
    if c.glasses:
        lens = {"round": "#DDEEFF", "square": "#DDEEFF", "shades": "#22222A"}[c.glasses]
        op = 0.35 if c.glasses != "shades" else 0.92
        frame = "#E2463C" if c.glasses == "square" else INK
        for side in (-1, 1):
            ex, ey = ox + side * 0.37 * S, oy - 3.06 * S
            if c.glasses == "square":
                o.append(f'<rect x="{f(ex - 0.24 * S)}" y="{f(ey - 0.18 * S)}" width="{f(0.48 * S)}" height="{f(0.36 * S)}" rx="4" fill="{lens}" fill-opacity="{op}" stroke="{frame}" stroke-width="3.5"/>')
            else:
                o.append(f'<circle cx="{f(ex)}" cy="{f(ey)}" r="{f(0.23 * S)}" fill="{lens}" fill-opacity="{op}" stroke="{frame}" stroke-width="3"/>')
        o.append(f'<line x1="{f(ox - 0.14 * S)}" y1="{f(oy - 3.1 * S)}" x2="{f(ox + 0.14 * S)}" y2="{f(oy - 3.1 * S)}" stroke="{frame}" stroke-width="3"/>')
    if c.hat:
        y = oy - 3.68 * S
        if c.hat == "beanie":
            o.append(f'<path d="M{f(ox - 1.08 * S)},{f(y + 0.12 * S)} C{f(ox - 1.1 * S)},{f(oy - 4.75 * S)} {f(ox + 1.1 * S)},{f(oy - 4.75 * S)} {f(ox + 1.08 * S)},{f(y + 0.12 * S)} Z" fill="#E2463C" stroke="{INK}" stroke-width="2"/>')
            o.append(f'<rect x="{f(ox - 1.12 * S)}" y="{f(y - 0.05 * S)}" width="{f(2.24 * S)}" height="{f(0.26 * S)}" rx="6" fill="#B8302A" stroke="{INK}" stroke-width="2"/>')
            o.append(f'<circle cx="{f(ox)}" cy="{f(oy - 4.6 * S)}" r="{f(0.17 * S)}" fill="#FFF4E0" stroke="{INK}" stroke-width="2"/>')
        elif c.hat == "cap":
            o.append(f'<path d="M{f(ox - 1.05 * S)},{f(y + 0.05 * S)} C{f(ox - 1.05 * S)},{f(oy - 4.6 * S)} {f(ox + 1.05 * S)},{f(oy - 4.6 * S)} {f(ox + 1.05 * S)},{f(y + 0.05 * S)} Z" fill="#3D7BE0" stroke="{INK}" stroke-width="2"/>')
            o.append(f'<ellipse cx="{f(ox - 0.25 * S)}" cy="{f(y + 0.08 * S)}" rx="{f(0.95 * S)}" ry="{f(0.13 * S)}" fill="#2C5FB8" stroke="{INK}" stroke-width="2"/>')
        elif c.hat == "tophat":
            o.append(f'<rect x="{f(ox - 0.72 * S)}" y="{f(oy - 4.95 * S)}" width="{f(1.44 * S)}" height="{f(1.25 * S)}" fill="#2B2B33" stroke="{INK}" stroke-width="2"/>')
            o.append(f'<rect x="{f(ox - 0.72 * S)}" y="{f(oy - 3.98 * S)}" width="{f(1.44 * S)}" height="{f(0.2 * S)}" fill="#C23B5A"/>')
            o.append(f'<ellipse cx="{f(ox)}" cy="{f(oy - 3.72 * S)}" rx="{f(1.25 * S)}" ry="{f(0.12 * S)}" fill="#2B2B33" stroke="{INK}" stroke-width="2"/>')
        elif c.hat == "bucket":
            o.append(f'<path d="M{f(ox - 0.85 * S)},{f(y)} L{f(ox - 0.7 * S)},{f(oy - 4.55 * S)} L{f(ox + 0.7 * S)},{f(oy - 4.55 * S)} L{f(ox + 0.85 * S)},{f(y)} Z" fill="#E8C66A" stroke="{INK}" stroke-width="2"/>')
            o.append(f'<path d="M{f(ox - 1.3 * S)},{f(y + 0.25 * S)} L{f(ox - 0.85 * S)},{f(y - 0.05 * S)} L{f(ox + 0.85 * S)},{f(y - 0.05 * S)} L{f(ox + 1.3 * S)},{f(y + 0.25 * S)} Z" fill="#D9B24F" stroke="{INK}" stroke-width="2"/>')
    return o


def text(x, y, s, size=13, weight="normal", anchor="middle", fill="#222"):
    return f'<text x="{f(x)}" y="{f(y)}" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" fill="{fill}" style="{FONT}">{s}</text>'


def character(c, ox, oy, i):
    o = shirt(c, ox, oy, f"sh{i}")
    o.append(f'<rect x="{f(ox - 0.3 * S)}" y="{f(oy - 2.2 * S)}" width="{f(0.6 * S)}" height="{f(0.75 * S)}" fill="{c.skin}" stroke="{INK}" stroke-width="2"/>')
    o += hair_back(c, ox, oy)
    o += face(c, ox, oy)
    o += beard(c, ox, oy)
    o += hair_front(c, ox, oy)
    o += accessories(c, ox, oy)
    return o


CAST = [
    C("Gertrude", skin="#F5BE96", hair="#9696A0", style="crown", jaw=-0.1, nose=1.3, glasses="round", earrings="studs", pattern="dots", shirt="#B98AF0", shirt2="#FFFFFF", note="crown bald patch · round specs"),
    C("Ziggy", skin="#B5774C", hair="#5A8CFF", style="spiky", sx=0.95, sy=1.06, nose=0.85, ears=1.3, earout=0.3, btilt=-14, pattern="zigzag", shirt="#2B2B33", shirt2="#FFD84A", earrings="hoops", note="spiky · stick-out ears"),
    C("Bartholomew", skin="#E0A178", hair="#23170F", style="horseshoe", sx=1.1, jaw=0.2, chin=0.1, nose=1.45, nosew=1.2, beard="handlebar", bthick=1.7, hat="tophat", pattern="pinstripe", shirt="#3A3A55", shirt2="#9090B0", note="horseshoe · handlebar · top hat"),
    C("Priya", skin="#7A4B2E", hair="#23170F", style="long", sy=1.05, jaw=-0.12, nose=0.9, eyes=1.15, barch=0.04, earrings="hoops", pattern="hawaiian", shirt="#FF7A5C", shirt2="#FFFFFF", note="long · arched brows · hoops"),
    C("Kwame", skin="#55361F", hair="#23170F", style="curly", sx=1.06, cheek=0.06, nose=1.2, nosew=1.3, beard="goatee", glasses="square", pattern="plaid", shirt="#3D9A5C", shirt2="#1B4D2C", note="curly · goatee · square specs"),
    C("Mabel", skin="#FFDCB9", hair="#E6B428", style="bowl", sx=0.92, sy=0.96, jaw=-0.15, nose=0.8, eyes=1.2, eyesp=0.03, hat="beanie", pattern="stripes", shirt="#5AC8FF", shirt2="#FFFFFF", note="bowl · beanie · big eyes"),
    C("Rufus", skin="#F0C39A", hair="#B4461E", style="mullet", sx=1.12, jaw=0.22, chin=0.12, cheek=0.04, nose=1.15, beard="full", uni=True, bthick=1.5, pattern="plaid", shirt="#C23B3B", shirt2="#2B1B1B", note="mullet · full beard · unibrow"),
    C("Yuki", skin="#F5D2B0", hair="#FF64BE", style="rattail", sy=1.04, nose=0.85, ears=0.85, btilt=10, glasses="shades", pattern="dots", shirt="#2B2B33", shirt2="#FF64BE", note="rat tail · shades"),
    C("Hector", skin="#A86E44", hair="#3C2A1E", style="quiff", sx=0.98, sy=1.08, jaw=0.15, chin=0.08, nose=1.1, beard="moustache", pattern="solid", shirt="#FFD84A", note="quiff · moustache · long face"),
    C("Dolores", skin="#F5BE96", hair="#F5F2EA", style="classic", sx=1.08, sy=0.95, cheek=0.1, nose=1.0, glasses="round", earrings="studs", hat="bucket", pattern="hawaiian", shirt="#6AD0A0", shirt2="#FF64BE", note="chubby cheeks · bucket hat"),
    C("Clyde", skin="#B4E68C", hair="#2B5D1E", style="classic", sx=1.12, sy=0.92, jaw=0.18, nose=1.6, nosew=1.4, ears=1.45, earout=0.5, beard="stubble", btilt=-18, bthick=1.8, hat="cap", pattern="stripes", shirt="#FF9A3C", shirt2="#8A3B10", note="alien green · huge nose · cap"),
    C("Ollie", skin="#C98B5C", hair="#C8963C", style="spiky", sx=0.94, jaw=-0.18, nose=0.9, eyes=0.9, beard="chinstrap", pattern="pinstripe", shirt="#FFFFFF", shirt2="#5A8CFF", note="spiky · chinstrap"),
]


def knock_strip(x, y, w):
    o = [text(x, y, "Knock-off rules (client physics, every client from the echoed op)", 15, "bold", "start")]
    rows = [
        "slap  ->  hat + glasses always fly (away from the hand, spin), the slapped-side earring stays (pierced)",
        "bump  ->  hat flies above 10 studs/s, glasses above 20 studs/s; nothing below",
        "fallen pieces tumble on the floor (local physics), go with the customer;",
        "late joiners with slaps > 0 see no hat or glasses",
        "hats only with classic/long/bowl/crown/horseshoe/mullet/rattail (no spiky, curly or quiff)",
    ]
    for i, r in enumerate(rows):
        o.append(text(x, y + 22 + i * 19, r, 13, anchor="start", fill="#444"))
    return o


def ranges(x, y):
    o = [text(x, y, "Morph ranges (vertex deformation at build, bones moved by the same map)", 15, "bold", "start")]
    rows = [
        "head scale = order.look.scale (x 0.9-1.12, y 0.94-1.08, z 0.92-1.08), pivot at the chin, fades out over the neck",
        "jaw width -18..+22%   forehead -12..+15%   chin drop 0..0.14 / jut 0..0.1   cheeks 0..+0.1 bulge",
        "nose size 0.8-1.6, width 0.85-1.4, length +0..0.18, droop 0..0.06   eyes size 0.88-1.18, spacing -0.03..+0.05",
        "ears size 0.8-1.45, stick-out 0..28 deg   mouth width 0.9-1.15   shoulders 0.88-1.15, belly 0..0.15",
        "brows (own shells): thickness 0.6-1.9, length 0.85-1.25, tilt -18..18 deg, arch 0..0.05, unibrow 8%",
    ]
    for i, r in enumerate(rows):
        o.append(text(x, y + 22 + i * 19, r, 13, anchor="start", fill="#444"))
    return o


def main():
    cols, cw, ch = 6, 200, 330
    W, H = cols * cw + 40, 2 * ch + 290
    o = [f'<rect width="{W}" height="{H}" fill="#FAF8F4"/>',
         text(20, 34, "05 · Customer variety — one seed, one character", 24, "bold", "start"),
         text(20, 56, "Shared.Looks.get(seed) picks every trait; hair start lengths are authoritative (bald cells are 0 in state and excluded from haircut scoring).", 13, anchor="start", fill="#555")]
    for i, c in enumerate(CAST):
        cx, cy = 20 + (i % cols) * cw + cw / 2, 80 + (i // cols) * ch
        o.append(f'<rect x="{f(cx - cw / 2 + 6)}" y="{f(cy)}" width="{cw - 12}" height="{ch - 12}" rx="10" fill="#fff" stroke="#E4DED4"/>')
        o += character(c, cx, cy + 285, i)
        o.append(text(cx, cy + 300, c.name, 14, "bold"))
        o.append(text(cx, cy + 314, c.note, 10.5, fill="#666"))
    o += ranges(20, 2 * ch + 110)
    o += knock_strip(640, 2 * ch + 110, 560)
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">' + "\n".join(o) + "</svg>"
    open(os.path.join(HERE, "05_variety.svg"), "w", encoding="utf-8").write(svg)
    print("wrote 05_variety.svg", W, H)


if __name__ == "__main__":
    main()
