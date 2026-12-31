"""Lice party design sheet, drawn before the mesh: python design/art/surprises/liceparty/sheet.py -> 01_design_sheet.png
Every view and key frame is projected from tools/blender/liceparty/form.py, which the mesh is built from too."""
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parents[1]), str(HERE.parents[3] / "tools/blender/liceparty")]
from draw import group, path, rect, dot, text, render, INK, PAPER, PRINT, MUTED, NOTE  # noqa: E402
import form as F  # noqa: E402

RING = np.linspace(0, 2 * math.pi, 40, endpoint=False)


def poly(points, c, w):
    return path("M" + " L".join("%.1f %.1f" % (x, y) for x, y in points) + " Z", c, w)


def hull(points):
    pts = sorted(map(tuple, np.round(points, 3)))
    out = []
    for run in (pts, pts[::-1]):
        part = []
        for p in run:
            while len(part) > 1 and (part[-1][0] - part[-2][0]) * (p[1] - part[-2][1]) - (part[-1][1] - part[-2][1]) * (p[0] - part[-2][0]) <= 0:
                part.pop()
            part.append(p)
        out += part[:-1]
    return out


def louse(yaw=180, el=90, k=230, hat="Coral", step=0, wear=True, lift=0, w=4, fold=1):
    """Its feet's middle at 0,0. yaw 0 = we stand before its nose, 180 behind it; el 90 = straight down on its back. fold < 1 tucks the legs in."""
    a, e = math.radians(yaw), math.radians(el)
    to = np.array([math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)])
    right = np.array([-math.cos(a), 0, -math.sin(a)])
    A = np.array([right, -np.cross(to, right)]) * k
    at = lambda p: A @ np.asarray(p, float)
    near = lambda p: float(to @ np.asarray(p, float))
    parts = []

    def blob(c, r, color, far=0):
        B = A * np.array(r)
        L = np.linalg.cholesky(B @ B.T + 1e-6 * np.eye(2))
        parts.append((near(c) + far, poly(np.c_[np.cos(RING), np.sin(RING)] @ L.T + at(c), color, w)))

    def line(points, wide, color, far=0):
        d = "M" + " L".join("%.1f %.1f" % tuple(at(p)) for p in points)
        parts.append((near(np.mean(points, 0)) + far, path(d, w=wide * k + 2 * w) + path(d, w=wide * k, line=color)))

    for side in (-1, 1):
        for i in range(3):
            pts = [np.array(p) * [fold, 1, 1] for p in F.leg(i, side, step)]
            line(pts[:3], 0.062, F.DARK, -0.12)
            line(pts[2:], 0.038, F.DARK, -0.13)
        line([np.array(p) * [side, 1, 1] for p in F.FEELER], 0.030, F.DARK, -0.05)
        x, y, z, r = F.EYE
        if near((side * x, 0.05, z + 0.385)) > -0.02:
            p = at((side * x, y, z))
            parts.append((9, dot(*p, r * k, F.INK) + dot(p[0] - r * k * .3, p[1] - r * k * .35, r * k * .34, F.WHITE)))
    y, high, long_ = F.PLATE
    for i, (z, wide) in enumerate(F.PLATES[::-1]):  # the tail first: every plate lies over the one behind it
        blob((0, y, z), (wide, high, long_), F.TAN, -0.02 if el > 60 else 0)
        p, q = at((-wide * .45, y + high * .8, z + .03)), at((wide * .45, y + high * .8, z + .03))
        m = at((0, y + high * .95, z + .055))
        parts.append((near((0, y + high, z)) + 0.02, path(f"M{p[0]:.1f} {p[1]:.1f} Q{m[0]:.1f} {m[1]:.1f} {q[0]:.1f} {q[1]:.1f}", w=max(2, k * .022), line=F.SHADE)))
    blob(*F.THORAX, F.SHADE, 0.03)
    blob(*F.HEAD, F.TAN, 0.04)
    body = "".join(s for _, s in sorted(parts, key=lambda x: x[0]))
    if not wear:
        return body
    axis = np.array(F.hat_axis())
    cap_ = cone(A, np.array(F.SEAT) + axis * lift, axis, hat, w)
    return cap_ + body if to @ axis < -0.3 and el < 30 else body + cap_


def cone(A, seat, axis, hat, w):
    u = np.array([1.0, 0, 0])
    v = np.cross(axis, u)
    r, h = F.HAT
    circle = lambda s: np.array([seat + axis * h * s + (u * math.cos(t) + v * math.sin(t)) * r * (1 - s) for t in RING]) @ A.T
    out = poly(hull(np.r_[circle(0), circle(1)]), INK, 2 * w)
    for i, (lo, hi) in enumerate(zip(F.STRIPES, F.STRIPES[1:])):
        out += poly(hull(np.r_[circle(lo), circle(hi)]), F.CREAM if i % 2 else F.BANDS[hat], 0)
    p = A @ (seat + axis * h)
    return out + dot(*p, F.POM * np.linalg.norm(A[0]), F.CREAM, w)


def cap(hat="Coral", k=230, w=4):  # by itself, upright
    return cone(np.array([[1.0, 0, 0], [0, -1, 0]]) * k, np.zeros(3), np.array([0, 1.0, 0]), hat, w)


def piece(name, el=40, k=300, yaw=180, tint=None, w=4):
    """A piece of the table, its foot at 0,0."""
    a, e = math.radians(yaw), math.radians(el)
    to = np.array([math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)])
    right = np.array([-math.cos(a), 0, -math.sin(a)])
    A = np.array([right, -np.cross(to, right)]) * k
    stacks = {}
    for corners, color, middle in F.rings(name):
        c = np.array(corners)
        n = np.cross(c[1] - c[0], c[2] - c[0])
        n = n * (1 if n @ (c.mean(0) - middle) > 0 else -1)
        if tint and color in ("#FFFFFF", F.CREAM):
            color = tint if color == "#FFFFFF" else "#FFFFFF"
        stacks.setdefault(middle, []).append((n @ to, c @ A.T, color))
    out = ""
    for _, faces in sorted(stacks.items(), key=lambda s: (s[0][1], s[0][2])):
        out += poly(hull(np.concatenate([f[1] for f in faces])), INK, 2 * w)
        for front, pts, color in faces:
            if front > 0:
                out += path("M" + " L".join("%.1f %.1f" % tuple(q) for q in pts) + " Z", color, 1.2, line=color)
    return out


def party(el=40, k=300, food=True, w=4):
    up, away = math.cos(math.radians(el)) * k, math.sin(math.radians(el)) * k
    out = piece("table", el, k, w=w)
    for name, x, z, tint in sorted(F.SERVED, key=lambda f: f[2]) if food else ():
        out += group(piece(name, el, k, tint=tint, w=w), x * k, z * away - F.TOP * up)
    return out


def guests(k, el=40, w=4, wide=1, **pose):
    """The six round the table, noses to the cake: those behind it, those in front of it."""
    back, front = "", ""
    for i, (deg, far) in enumerate(F.GUESTS[:6]):
        a = math.radians(deg)
        x, y = math.sin(a) * far * wide * k, math.cos(a) * far * wide * k * .8
        one = group(louse(el=72, k=k * F.LENGTH, hat=list(F.BANDS)[i % 3], step=i % 2, w=w, **pose), x, y, a=-math.degrees(math.atan2(x, y)))
        back, front = (back + one, front) if y < 0 else (back, front + one)
    return back, front


def title(y, n, s):
    return rect(40, y - 22, 8, 44, "#FF7A59", 3) + text(62, y, f"{n}  {s}", 34, PRINT, anchor="start")


def label(x, y, name, note=""):
    return text(x, y, name, 24, PRINT) + (text(x, y + 28, note, 19, c=MUTED) if note else "")


def note(x, y, s, size=22):
    return text(x, y, s, size, c=MUTED, anchor="start")


def tuft(x, y, wide=250):
    return path(f"M{x - wide / 2} {y} Q{x} {y - 26} {x + wide / 2} {y} L{x + wide / 2} {y + 26} L{x - wide / 2} {y + 26} Z", "#5A371E", 4)


def star(x, y, r):
    p = [(x + (r if i % 2 == 0 else r * .45) * math.sin(i * math.pi / 5), y - (r if i % 2 == 0 else r * .45) * math.cos(i * math.pi / 5)) for i in range(10)]
    return poly(p, "#FFC83D", 4)


W, H, DOWN = 2200, 3610, 1050
art = rect(0, 0, W, H, PAPER) + text(40, 58, "LICE PARTY", 60, PRINT, anchor="start") + text(330, 64, "third look: now with a table", 30, PRINT, "#FF7A59", anchor="start")
art += note(40, 108, "Real head lice, drawn friendly: flat teardrop body in plates, six hooked legs, short feelers, two dot eyes. Tiny party hats, and a party table. Never gross: no eggs, no blood, no biting.", 24)

art += title(170, 1, "PALETTE")
sw = [("tan", F.TAN, "head, plates"), ("seam", F.SHADE, "chest, seams"), ("dark", F.DARK, "legs, feelers, rim"), ("ink", F.INK, "eyes"), ("white", F.WHITE, "glint"), ("cream", F.CREAM, "hat paper, pompom"),
      ("hat coral", F.BANDS["Coral"], "stripes"), ("hat gold", F.BANDS["Gold"], "stripes"), ("hat pink", F.BANDS["Pink"], "stripes")]
for i, (name, c, use) in enumerate(sw):
    x = 40 + i * 236
    art += rect(x, 206, 218, 76, c, 14, 4) + text(x + 4, 304, name, 24, PRINT, anchor="start") + text(x + 4, 331, c, 20, anchor="start") + note(x + 4, 355, use, 18)
art += note(40, 396, "Pale plates show on dark hair, the dark rim and legs on fair hair. Matte vertex colours. The same six in grey on the right.")
hairs = [("brown", "#5A371E"), ("black", "#231914"), ("blond", "#C89646"), ("platinum", "#F0DC96"), ("red", "#B43C1E"), ("grey", "#96969B")]
art += '<filter id="g"><feColorMatrix type="saturate" values="0"/></filter>'
for i, (name, c) in enumerate(hairs):
    one = lambda x: rect(x, 420, 164, 160, c, 14, 4) + group(louse(el=72, k=104, hat=list(F.BANDS)[i % 3], step=i % 2, w=0.1), x + 82, 516, a=(-24, 18, 8, -14, 26, 0)[i])
    art += one(40 + i * 178) + text(122 + i * 178, 600, name, 19, c=MUTED) + '<g filter="url(#g)">' + one(1106 + i * 178) + "</g>"

art += title(660, 2, "TURNAROUND")
art += note(330, 662, "One scale. Nose to tail 0.20 stud, 0.25 with the hat. Before: 0.53 tall.")
for i, (name, yaw, el, hint) in enumerate((("TOP", 180, 90, "what the player sees"), ("3/4 FROM BEHIND", 215, 38, "as it clings to a fringe"), ("SIDE", 90, 0, "flat as a button"), ("FRONT, hat off", 0, 14, "dot eyes, short feelers"), ("STEP TWO", 180, 90, "the other three feet lead"))):
    x = 190 + i * 312
    art += group(louse(yaw, el, 220, step=int(i == 4), wear=i != 3), x, (868, 878, 900, 900, 868)[i]) + label(x, 1020, name, hint)
art += text(1640, 662, "PARTS: one rigid body, one hat", 26, PRINT, anchor="start")
art += group(louse(k=205, wear=False), 1735, 872) + group(cap(k=205), 2030, 890)
art += path("M1735 770 Q1900 700 2000 812", w=3, line="#FF7A59").replace("<path", '<path stroke-dasharray="4 12"')
art += label(1735, 1020, "BODY", "step one, step two") + label(2030, 1020, "HAT", "three colours")
art += note(1640, 700, "The hat sits on top of the head and leans 58 degrees forward.", 19)

art += title(1110, 3, "THE PARTY TABLE")
art += note(390, 1112, "0.63 stud across, three lice wide. It leans toward the player, so the food shows. Sky blue stands out on brown, black, blond, red and grey.")
back, front = guests(560)
art += rect(40, 1150, 760, 470, "#5A371E", 30, 4) + group(back + party(40, 560) + front, 420, 1385)
for i, (name, what, tint) in enumerate((("table", "TABLE", None), ("cake", "CAKE", None), ("cup", "CUP, twice", F.BANDS["Coral"]), ("pizza", "PIZZA", None), ("cookies", "COOKIES", None))):
    x, k = (980, 1290, 1530, 1770, 2020)[i], (430, 800, 1000, 900, 900)[i]
    art += group(piece(name, 40, k, tint=tint), x, 1370) + label(x, 1480, what, ("feet in the hair", "one candle", "coral, gold", "one slice", "three")[i])
art += note(850, 1190, "Six pieces that come apart. All six lice stand round it, noses to the cake, bobbing to a tune only they hear.")
for i, (name, c) in enumerate((("sky", F.SKY), ("icing", F.ICING), ("sponge", F.SPONGE), ("flame", F.FLAME), ("cheese", F.CHEESE), ("salami", F.SALAMI), ("cookie", F.COOKIE), ("plate", F.PLATE_C), ("wood", F.WOOD))):
    art += rect(850 + i * 146, 1546, 130, 36, c, 10, 4) + text(850 + i * 146, 1606, f"{name} {c}", 16, c=MUTED, anchor="start")

art += title(1680, 4, "STEP ONE: SMACK THE TABLE")
art += note(500, 1682, "Empty hand, one press on the table. Hit it on the left and it goes right. The lice cannot be flicked before that.")
g = 1870
X = lambda i: 190 + i * 362
for i, (name, hint) in enumerate((("0.00 AIM", "the whole table is the target"), ("0.08 SMACK!", "glove: open palm"), ("0.16 UP IT GOES", "food leaves the table"), ("0.30 GASP", "hats jump, all six freeze"), ("0.55 RUN!", "scuttle apart, 0.6 s"), ("1.15 STEP TWO", "now flick them"))):
    art += rect(X(i) - 160, g - 150, 320, 300, "#5A371E", 30, 4) + label(X(i), g + 186, name, hint)
K = 270
back, front = guests(K, w=2)
art += group(back + party(40, K, w=3) + front, X(0), g) + dot(X(0), g - 6, 112, "none", 5, "#4CD07D", ry=100).replace("<ellipse", '<ellipse stroke-dasharray="6 14"')
c = "#9A7BFF"
palm = "".join(path(f"M0 0 L{56 + (i in (1, 2)) * 10} {-36 + i * 23}", w=28) for i in range(4)) + path("M-20 20 L-2 66", w=30) + rect(-60, -46, 76, 92, c, 26, 4)
palm += "".join(path(f"M0 0 L{56 + (i in (1, 2)) * 10} {-36 + i * 23}", w=20, line=c) for i in range(4)) + path("M-20 20 L-2 66", w=22, line=c) + rect(-86, -34, 34, 68, "#FF7A59", 10, 4)


def flying(t, k, w=3):
    """Table and food t seconds after the hit, as the numbers in form.py throw them."""
    out = ""
    for (name, x, z, tint), (vx, vy, _, spin) in zip([("table", 0, 0, None), *F.SERVED], F.SMACKED):
        y = (F.TOP * .77 if name != "table" else 0) - z * .64
        out += group(piece(name, 40, k, tint=tint, w=w), (x + vx * t) * k, -(y + vy * t - F.GRAVITY * t * t / 2) * k, a=math.degrees(spin * t))
    return out


art += group(back + group(party(40, K, w=3), 8, 0, a=7) + front, X(1), g) + group(palm, X(1) - 92, g - 14, .85) + star(X(1) - 40, g - 104, 24)
box = lambda i, s: f'<clipPath id="b{i}"><rect x="{X(i) - 158}" y="{g - 148}" width="316" height="296" rx="28"/></clipPath><g clip-path="url(#b{i})">{s}</g>'
art += box(2, group(back + front, X(2), g) + group(flying(.07, K), X(2) + 10, g - 6))
back, front = guests(K, w=2, lift=.22)
art += box(3, group(back + front, X(3), g) + group(flying(.2, K), X(3) + 10, g - 6)) + "".join(path(f"M{X(3) + dx} {g + 6} l{dx * .22} {-24 + abs(dx) * .1}", w=5, line="#FFF6DC") for dx in (-34, 0, 34))
for i, wide in ((4, 1.12), (5, 1.0)):
    for j, (dx, dy, turn) in enumerate(((-84, -80, -50), (6, -98, 8), (92, -70, 46), (-100, 52, -70), (10, 40, 24), (96, 66, 80)) if i == 4 else ((-96, -66, -20), (-8, -88, 14), (92, -56, -10), (-62, 58, 26), (24, 24, -16), (100, 78, 30))):
        art += group(louse(k=62 if i == 4 else 66, hat=list(F.BANDS)[j % 3], step=j % 2, w=2), X(i) + dx * .95, g + dy, a=turn)
        if i == 4:
            t = math.radians(turn)
            art += "".join(path(f"M{X(i) + dx * .95 - math.sin(t) * 44 + o * math.cos(t):.0f} {g + dy + math.cos(t) * 44 + o * math.sin(t):.0f} l{-math.sin(t) * 18:.0f} {math.cos(t) * 18:.0f}", w=4, line="#E9E1CC") for o in (-9, 9))
top, art = art, ""

art += title(1110, 5, "WALK AND HOP")
art += note(330, 1112, "Scuttles by swapping the two bodies every 0.07 s, then hops to a new lock. Flat on the hair, back to the player. No face-on poses.")
g = 1360
walk = [("0.00 STEP ONE", "three feet lead", dict(step=0), 0, 1, 1), ("0.07 STEP TWO", "0.04 stud on", dict(step=1), 0, 1, 1), ("0.00 CROUCH", "hop: 1.15 x 0.6", dict(step=0), 0, 1.15, .6), ("0.08 PUSH", "0.9 x 1.3", dict(step=1), -36, .9, 1.3),
        ("0.18 TOP", "hat lifts 0.03 off", dict(step=1, lift=.16), -104, 1, 1), ("0.30 LAND", "1.2 x 0.6", dict(step=0), 0, 1.2, .6), ("0.40 SETTLE", "one overshoot", dict(step=0), 0, .97, 1.08)]
for i, (name, hint, pose, up, sx, sy) in enumerate(walk):
    x = 180 + i * 306
    art += tuft(x, g) + f'<g transform="translate({x} {g - 12 + up}) scale({sx} {sy})">' + louse(118, 16, 210, **pose) + "</g>" + label(x, g + 56, name, hint)

art += title(1500, 6, "STEP TWO: THE FLICK")
art += note(430, 1502, "Empty hand, one click. The glove's own poses: pinch (loaded) to point (snapped). 0.06 s of contact, 0.6 s of flight. Nobody is squashed.")


def finger(x, y, snapped, k=.72):
    c = "#9A7BFF"
    bar = lambda d, w: path(d, w=w + 8) + path(d, w=w, line=c)
    if snapped:
        s = bar("M128 44 L74 48", 30) + bar("M120 0 L4 -16", 34)
    else:
        s = bar("M128 52 L66 42", 30) + bar("M120 0 L62 -30 L48 22", 34)
    return group(s + rect(92, -26, 130, 100, c, 40, 4) + rect(190, -22, 46, 92, "#FF7A59", 14, 4), x, y, k)


g = 1700
cells = [("0.00 AIM", "invisible reach: 74 px on a phone"), ("0.05 LOAD", "glove: pinch"), ("0.11 FLICK!", "glove: point"), ("0.20 WHEEE", "tumbles, hat pops off"), ("0.45 AWAY", "hat floats down after it"), ("0.60 GONE", "count and a star, $ at the end")]
X = lambda i: 190 + i * 362
for i, (name, hint) in enumerate(cells):
    art += rect(X(i) - 160, g - 150, 320, 300, "#5A371E", 30, 4) + label(X(i), g + 186, name, hint)
art += dot(X(0), g, 128, "none", 5, "#4CD07D").replace("<ellipse", '<ellipse stroke-dasharray="6 14"') + group(louse(k=175), X(0), g + 8, a=-14)
art += group(louse(k=175), X(1) - 52, g + 8, a=-14) + finger(X(1) + 10, g - 4, False, .62)
art += group(louse(k=175, step=1), X(2) - 62, g + 4, a=-32) + finger(X(2) - 14, g, True, .66) + star(X(2) - 30, g - 82, 24) + star(X(2) - 132, g + 92, 15)
art += group(louse(yaw=130, el=40, k=170, wear=False, step=1), X(3) - 60, g - 10, a=-120) + group(cap(k=190), X(3) + 70, g + 10, a=24) + path(f"M{X(3) + 130} {g + 110} Q{X(3) + 60} {g + 100} {X(3) + 6} {g + 52}", w=5, line="#FF7A59")
art += group(louse(yaw=60, el=-30, k=120, wear=False), X(4) - 96, g - 82, a=-230) + group(cap(k=190), X(4) + 30, g + 40, a=-16) + path(f"M{X(4) + 96} {g - 40} q-26 18 0 34 q26 16 0 34", w=4, line="#E9E1CC")
art += text(X(5), g, "3/6", 70, PRINT, "#FFC83D", stroke=10) + star(X(5) + 86, g - 50, 24) + star(X(5) - 94, g + 46, 16)

art += title(1990, 7, "AT PLAY SIZE")
art += note(330, 1992, "Nose to tail a tenth of the head: under half of the first look. The table is a third of the head. Six lice, one table. Left to right: laptop, tablet, phone.")
xx = 230
for px in (400, 280, 160):
    r, cy = px / 2, 2290
    head = dot(xx, cy + r * .28, r * .86, "#F5BE96", 4, ry=r * .95) + dot(xx, cy - r * .22, r, "#8A5A34", 4, ry=r * .78) + rect(xx - r * .72, cy + r * .12, r * 1.44, r * .5, "#F5BE96", r * .2)
    for s in (-1, 1):
        head += dot(xx + s * r * .34, cy + r * .36, r * .19, "#FFFFFF", 3) + dot(xx + s * r * .34, cy + r * .37, r * .1, "#3F72C8")
    head += dot(xx, cy + r * .62, r * .14, "#E39A74") + path(f"M{xx - r * .3} {cy + r * .86} Q{xx} {cy + r * 1.04} {xx + r * .3} {cy + r * .86}", w=4)
    back, front = guests(px / 2.05, w=.8)
    head += group(back + party(40, px / 2.05, w=1.4) + front, xx, cy - r * .42)
    art += head
    xx += px + 40
art += rect(1130, 2070, 1030, 400, NOTE, 14, 4)
for i, s in enumerate(["Rules", "Flat on the hair, back to the player. The shape from above is what says louse.", "Heads point up the screen, 60 degrees either way, so the hat stands clear.", "The table first, then the lice. Never on the face, never more than six.", "Small bug, big target: the reach stays 0.45 stud on touch.",
                       "No eggs, no specks, no scratching, no blood, no hairy legs.", "The hat stays bright. It is the party, and what you find first.", "Reduced motion: no hop, no spin. Table and lice just fade."]):
    art += text(1160, 2106 + i * 47, s if i == 0 else "-  " + s, 30 if i == 0 else 23, PRINT if i == 0 else "Builder Sans", anchor="start")
art = top + group(art, 0, DOWN)
render(HERE, "01_design_sheet", art, W, H)
