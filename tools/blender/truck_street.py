"""The far side of the street the supply truck drifts into: src/shared/meshes/TruckStreet.luau (plain Python, no Blender).

    python tools/blender/truck_street.py        then: python tools/blender/render_truck_ride.py

World studs, as Shared.TruckRide.set(): the fronts stand at z = FRONT and face +Z, the road is z -56 to -30. Two meshes for all of it: "houses"
and "glow" (Neon). Crisp low-poly windows, striped awnings, signs as pictures (not words), street furniture, and end blocks keeping the salon clear.
"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshkit as mk
import shop_geo as sg
from shop_geo import Piece, WHITE, arc, finish, hx, mix, palette, rays, rect, rotY

FRONT, WEST, EAST, LIMIT = -62.0, -68.0, 106.0, 12000
CREAM, DARK, LIT, GLASS, IRON, BRASS, LEAF = "#F5E9CE", "#4B4058", "#FFE2A0", "#44587E", "#3E3A4C", "#D9A441", "#5EA05C"
lighter, darker = (lambda c, t: mix(c, WHITE, t)), (lambda c, t: mix(c, (24, 14, 38), t))
# From the left: width, height, wall, trim, awning, what the sign shows, windows upstairs, how many, floors, what is on the roof.
HOUSES = [
    (18, 17, "#8A9CC8", "#46557E", "#E8A33D", "fish", "rectwin", 2, 1, "chimney"), (20, 23, "#D9A07A", "#7E4A3C", "#2FA79B", "loaf", "archwin", 2, 2, "gable"),
    (16, 16, "#8FBF9F", "#3F6B58", "#E0607A", "flower", "rectwin", 2, 1, "dish"), (22, 21, "#E2C48C", "#96603A", "#D2523F", "cup", "rectwin", 3, 2, "tank"),
    (19, 17, "#C993B4", "#6E4468", "#5A78C8", "tooth", "archwin", 2, 1, "chimney"), (20, 24, "#CF7F6C", "#6E3B3C", "#F0BE4C", "key", "rectwin", 2, 2, "vents"),
    (18, 16, "#7FB4BE", "#3A5F70", "#EC7A55", "boot", "archwin", 2, 1, "gable"), (21, 22, "#D8B48A", "#7A5744", "#7B5BD6", "book", "rectwin", 3, 2, "chimney"),
    (20, 18, "#A79BD0", "#544A80", "#3FA36B", "fish", "archwin", 2, 1, "tank")]


def put(p, src, x, y, z, s=1.0, tint=WHITE, R=np.eye(3), front=False):
    """A finished piece again, smaller and in another colour. front = without what faces the wall."""
    for P, n, a, col, ao in src.F:
        if not front or n[2] > -.5:
            p.F.append(((P * s) @ R.T + [x, y, z], R @ n, a * s * s, tuple(c * t / 255 for c, t in zip(col, hx(tint))), ao))


def symbol(p, what, x, y, z, s, col):
    """A bold picture for a sign, about 2 s high, kept low-poly for street distance."""
    at = lambda pts: [(x + a * s, y + b * s) for a, b in pts]
    slab = lambda pts, c=col, d=.1: p.flat(at(pts), z + d, c, 0)
    disc = lambda cx, cy, r, c=col, d=.1, n=7: slab(arc(cx, cy, r, 0, 360, n)[:-1], c, d)
    dk = darker(col, .55)
    if what == "fish":
        slab([(-1.25, 0), (-.6, -.52), (.2, -.56), (.78, -.12), (1.35, -.56), (1.35, .56), (.78, .12), (.2, .56), (-.6, .52)]); disc(-.68, .1, .14, dk, .13, 5)
    elif what == "loaf":
        slab([(-1.2, -.58), (1.2, -.58), (1.32, 0), (.95, .52), (0, .68), (-.95, .52), (-1.32, 0)])
        for k in (-.55, 0, .55):
            slab([(k - .18, -.08), (k, -.08), (k + .22, .42), (k + .04, .42)], dk, .13)
    elif what == "flower":
        for k in range(5):
            disc(.56 * math.cos(k * 1.2566 + .3), .56 * math.sin(k * 1.2566 + .3), .42, n=5)
        disc(0, 0, .3, "#F0BE4C", .14, 6)
    elif what == "cup":
        slab([(-.75, -.7), (.45, -.7), (.7, .2), (-1, .2)])
        slab([(.58, -.48), (1.02, -.38), (1.1, .08), (.66, .08)])
        for k in (-.45, .15):
            slab([(k, .36), (k + .18, .36), (k + .26, .68), (k + .14, .95), (k, .95)])
    elif what == "tooth":
        slab([(-.72, .12), (-.48, -.88), (-.22, -.88), (0, -.2), (.22, -.88), (.48, -.88), (.72, .12), (.68, .58), (.32, .78), (0, .62), (-.32, .78), (-.68, .58)])
    elif what == "key":
        disc(-.72, 0, .56, col, .1, 8); disc(-.72, 0, .24, dk, .13, 6)
        slab([(-.22, -.12), (1.32, -.12), (1.32, .14), (-.22, .14)])
        slab([(.68, -.5), (.94, -.5), (.94, -.1), (.68, -.1)]); slab([(1.06, -.5), (1.32, -.5), (1.32, -.1), (1.06, -.1)])
    elif what == "boot":
        slab([(-.6, -.8), (1.02, -.8), (1.04, -.32), (.48, -.12), (.16, .12), (.16, .84), (-.65, .84)])
        slab([(-.7, -.95), (1.08, -.95), (1.08, -.76), (-.7, -.76)], dk, .13)
    elif what == "book":
        slab([(-1.2, -.55), (0, -.74), (0, .55), (-1.2, .74)])
        slab([(0, -.74), (1.2, -.55), (1.2, .74), (0, .55)], lighter(col, .3))


def win_frame(p, g, cx, sill, z, s, kind, frame_col, lit, rng, cloth=None, shutters=False, flower_box=False):
    """Crisp low-poly upstairs window (~24–48 tris instead of 82–224 from shop_tiers.kit)."""
    w, y0, y1 = 2.95 * s, 5.25 * s, 9.75 * s
    # sill & side jambs
    p.box(cx - w - .28 * s, cx + w + .28 * s, sill + y0 - .48 * s, sill + y0, z, z + .38 * s, frame_col, 0, "z")
    p.box(cx - w - .18 * s, cx - w, sill + y0, sill + y1 - (2.4 * s if kind == "archwin" else 0), z, z + .2 * s, frame_col, 0, "z")
    p.box(cx + w, cx + w + .18 * s, sill + y0, sill + y1 - (2.4 * s if kind == "archwin" else 0), z, z + .2 * s, frame_col, 0, "z")
    if kind == "archwin":
        loop = [(cx + a * s, sill + b * s) for a, b in sg.arch(2.95, 5.25, 7.0, 6)]
        top_y = sill + 7.0 * s
        p.box(cx - w - .24 * s, cx + w + .24 * s, top_y - .1 * s, top_y + .18 * s, z, z + .26 * s, frame_col, 0, "z")
        outer = [(cx + a * s, sill + b * s) for a, b in arc(0, 7.0, 3.25, 0, 180, 6)]
        inner = [(cx + a * s, sill + b * s) for a, b in arc(0, 7.0, 2.9, 0, 180, 6)]
        for j in range(6):
            p.face([(*outer[j], z + .2), (*outer[j + 1], z + .2), (*inner[j + 1], z + .2), (*inner[j], z + .2)], frame_col, 0)
    else:
        loop = [(cx + a * s, sill + b * s) for a, b in rect(-2.95, 2.95, 5.25, 9.75)]
        p.box(cx - w - .3 * s, cx + w + .3 * s, sill + y1, sill + y1 + .42 * s, z, z + .3 * s, frame_col, 0, "z")
    (g if lit else p).flat(loop, z + .04, LIT if lit else GLASS, 0)
    # mullions (flat crisp cross bars)
    bar_y = sill + (7.15 if kind == "archwin" else 7.5) * s
    p.flat(rect(cx - .11 * s, cx + .11 * s, sill + y0, sill + (9.9 if kind == "archwin" else 9.75) * s), z + .08, frame_col, 0)
    p.flat(rect(cx - w, cx + w, bar_y - .1 * s, bar_y + .1 * s), z + .08, frame_col, 0)
    if cloth and lit and rng.random() < .6:                               # curtains
        for t in (-1, 1):
            pts = [(cx + t * q * s, sill + r * s) for q, r in ([(2.88, 5.3), (2.88, 9.0), (1.05, 9.0), (1.95, 6.9), (2.15, 5.3)][::t])]
            p.flat(pts, z + .065, lighter(cloth, .45), 0)
    elif not lit:                                                         # diagonal glass glint
        p.flat([(cx + q * s, sill + r * s) for q, r in ((-1.9, 5.55), (-1.1, 5.55), (.45, 8.7), (-.35, 8.7))], z + .06, lighter(GLASS, .24), 0)
    if cloth and shutters:
        for t in (-1, 1):
            m = cx + t * 4.15 * s
            p.flat(rect(m - .58, m + .58, sill + y0, sill + y1), z + .09, cloth, 0)
            for r in range(3):
                ry = sill + (5.9 + r * 1.35) * s
                p.flat(rect(m - .42, m + .42, ry, ry + .42 * s), z + .11, darker(cloth, .24), 0)
    if flower_box:
        top = sill + 4.95 * s
        p.box(cx - 2.2 * s, cx + 2.2 * s, top - .65, top, z + .2, z + .92, "#A8583E", 0, "z")
        for r in range(3):
            fx = cx + (r - 1) * 1.35 * s
            p.ball(fx, top + .18, z + .58, .44, LEAF, 5, 3)
            p.flat([(fx - .18, top + .28), (fx + .18, top + .28), (fx, top + .62)], z + .96, ("#F2A0C0", "#FFC83D")[r % 2], 0)


def awning(p, x0, x1, y, z, color):
    n = 5 if (x1 - x0) < 12.5 else 7
    w = (x1 - x0) / n
    for i in range(n):
        a, b, c = x0 + i * w, x0 + (i + 1) * w, hx(color) if i % 2 == 0 else hx(CREAM)
        p.face([(a, y - 1.15, z + 2.1), (b, y - 1.15, z + 2.1), (b, y, z), (a, y, z)], c)
        p.face([(a, y, z), (b, y, z), (b, y - 1.15, z + 2.1), (a, y - 1.15, z + 2.1)], darker(c, .35))
        lip = [(a, y - 1.12), *arc((a + b) / 2, y - 1.48, w / 2, 180, 360, 2), (b, y - 1.12)]
        p.flat(lip, z + 2.1, c, 0)
        p.F.append((p.F[-1][0][::-1], -p.F[-1][1], p.F[-1][2], darker(c, .3), 1))


def house(p, g, x0, spec, i):
    w, h, wall, trim, cloth, sign, window, count, floors, roof = spec
    x1, x, z, rng = x0 + w, x0 + w / 2, FRONT, random.Random(i)
    p.box(x0, x1, -.2, h, z - 4.5, z, wall, skip="yz")
    # the front of the shop: a lit window with things in it, a door, an awning, the sign
    door = x0 + 2.6 if i % 2 else x1 - 2.6
    a, b = (door + 1.9, x1 - 1.3) if i % 2 else (x0 + 1.3, door - 1.9)
    p.box(x0, x1, -.2, 1.5, z, z + .22, darker(wall, .35), 0, "yz")
    for s in (x0, x1 - .8):
        p.box(s, s + .8, 1.5, 7.6, z, z + .3, trim, 0, "yz")
    g.flat(rect(a, b, 1.7, 6.7), z + .06, LIT)
    for y0, y1, d in ((1.5, 1.85, .5), (6.55, 6.85, .3)):
        p.box(a - .25, b + .25, y0, y1, z, z + d, trim, 0, "z")
    bars = max(2, round((b - a) / 4.2))
    for k in range(bars + 1):
        c = a + (b - a) * k / bars
        p.flat(rect(c - .13, c + .13, 1.85, 6.55), z + .22, trim, 0)
    p.flat(rect(a, b, 5.35, 5.5), z + .16, trim, 0)
    c = a + .6
    while c < b - 1.0:                                                  # what is for sale: dark against the light
        s, t, col = rng.uniform(.6, 1.15), rng.uniform(.8, 2.2), rng.choice(["#8A5A44", "#5C4A78", "#3F7A74", "#A8485A", "#C08A3A"])
        p.flat(rect(c, c + s, 1.85, 1.85 + t), z + .12, col, 0)
        c += s + rng.uniform(.25, .85)
    p.box(door - 1.45, door + 1.45, 0, 7, z, z + .26, trim, 0, "yz")
    p.flat(rect(door - 1.1, door + 1.1, .2, 5.4), z + .29, lighter(cloth, .1), 0)
    g.flat(rect(door - .75, door + .75, 2.5, 5), z + .34, LIT)
    g.flat(rect(door - 1.1, door + 1.1, 5.7, 6.7), z + .3, LIT)
    p.flat(rect(door - .75, door + .75, .55, 1.95), z + .32, darker(cloth, .25), 0)
    p.box(door + .82, door + .98, 2.6, 3.3, z + .26, z + .48, BRASS, 0, "z")
    p.box(door - 1.7, door + 1.7, -.1, .2, z, z + 1.05, "#B9B2AC", 0, "yz")
    awning(p, a - .4, b + .4, 8.1, z + .05, cloth)
    p.box(x0 + .4, x1 - .4, 8.15, 9.95, z, z + .32, darker(cloth, .45), 0, "z")
    p.box(x0 + .2, x1 - .2, 9.9, 10.22, z, z + .68, trim, 0, "z")
    for dx in (0,) if w < 20 else (-w * .27, w * .27):
        symbol(p, sign, x + dx, 9.05, z + .32, .68, hx(CREAM) if dx == 0 else mix(cloth, CREAM, .45))
    # hanging blade sign on alternate houses, projecting out over the pavement
    if i % 2 == 1:
        e = x1 - .55
        p.box(e - .08, e + .08, 12.6, 12.76, z, z + 2.6, IRON, 0, "z")
        q = Piece()
        q.slab(arc(0, 0, 1.12, 0, 360, 10)[:-1], -.06, .06, cloth, sides=True)
        q.flat(arc(0, 0, .92, 0, 360, 8)[:-1], .08, CREAM, 0)
        q.flat(arc(0, 0, .92, 0, 360, 8)[::-1][:-1], -.08, CREAM, 0)
        symbol(q, sign, 0, 0, .06, .52, darker(cloth, .3))
        put(p, q, e, 10.95, z + 1.75, 1, WHITE, rotY(90))
        put(p, q, e, 10.95, z + 1.75, 1, WHITE, rotY(-90))
    # upstairs
    for f in range(floors):
        y, wide = 10.9 + f * 5.6, w / count
        s = min(.72, (wide - 1.6) / 7.2)
        for k in range(count):
            cx, lit = x0 + wide * (k + .5), rng.random() < .62
            sill = y - 5.25 * s + .1
            win_frame(p, g, cx, sill, z + .02, s, window, lighter(trim, .72), lit, rng, cloth=cloth,
                      shutters=(window == "rectwin" and count == 2), flower_box=((k + f + i) % 3 == 0))
    for _ in range(5):                                                  # a few accent bricks
        bx, by = rng.uniform(x0 + 1, x1 - 2), rng.uniform(10.6, h - 1.4)
        p.flat(rect(bx, bx + .95, by, by + .38), z + .015, mix(wall, trim, rng.uniform(.18, .4)), 0)
    # cornice & roof details
    p.box(x0 - .1, x1 + .1, h - .22, h + .45, z - 4.5, z + .82, trim, 0, "z")
    p.box(x0, x1, h - .75, h - .22, z, z + .42, lighter(trim, .18), 0, "z")
    for k in range(max(4, int(w / 3.0))):
        c = x0 + 1.1 + k * (w - 2.2) / max(1, max(4, int(w / 3.0)) - 1)
        p.box(c - .24, c + .24, h - 1.25, h - .75, z, z + .38, lighter(trim, .18), 0, "zY")
    t = h + .45
    if roof == "gable":
        p.slab([(x - 5, t), (x + 5, t), (x + 4.2, t + 1.1), (x + 1.4, t + 3), (x - 1.4, t + 3), (x - 4.2, t + 1.1)], z - .6, z + .3, wall)
        p.sweep([(x + 5.2, t), (x + 4.3, t + 1.2), (x + 1.45, t + 3.15), (x - 1.45, t + 3.15), (x - 4.3, t + 1.2), (x - 5.2, t)],
                [(0, z - .6), (.32, z - .6), (.32, z + .55), (0, z + .55)], trim)
        g.flat(arc(x, t + 1.35, .8, 0, 360, 8)[:-1], z + .34, LIT)
        p.flat(rect(x - .8, x + .8, t + 1.28, t + 1.42), z + .36, trim, 0)
        p.flat(rect(x - .07, x + .07, t + .55, t + 2.15), z + .36, trim, 0)
    elif roof == "chimney":
        c = x0 + 3.5
        p.box(c - 1, c + 1, t, t + 2.8, z - 3, z - 1.4, darker(wall, .2), 0, "y")
        p.box(c - 1.2, c + 1.2, t + 2.7, t + 3.1, z - 3.2, z - 1.2, trim, 0, "")
        for s in (-.5, .5):
            p.lathe([(.3, 0), (.26, .85), (.34, .95), (0, 1.0)], "#C4694A", 6, x=c + s, y=t + 3.1, z=z - 2.2)
    elif roof == "tank":
        c = x1 - 5
        for s in (-1.3, 1.3):
            for u in (-3.6, -1.2):
                p.box(c + s - .12, c + s + .12, t, t + 1.8, z + u - .12, z + u + .12, IRON, 0, "yY")
        p.lathe([(0, 1.7), (1.9, 1.7), (1.9, 4.4), (2.1, 4.4), (0, 5.9)], "#A9744C", 8, x=c, y=t, z=z - 2.4)
        for yy in (2.3, 3.6):
            p.lathe([(1.94, yy), (1.97, yy + .14), (1.94, yy + .22)], IRON, 8, x=c, y=t, z=z - 2.4)
    elif roof == "vents":
        for s, r in ((-5, 1.6), (2, 1.1), (5.5, 2)):
            p.box(x + s - .75, x + s + .75, t, t + r, z - 3, z - 1.5, "#98A2B2", 0, "y")
            p.box(x + s - .9, x + s + .9, t + r, t + r + .25, z - 3.2, z - 1.3, "#6F788C", 0, "")
    else:
        c = x + 3
        p.box(c - .08, c + .08, t, t + 3.4, z - 1.6, z - 1.44, IRON, 0, "y")
        for k, l in enumerate((1.4, 1, .7)):
            p.box(c - l, c + l, t + 3.2 - k * .5, t + 3.28 - k * .5, z - 1.56, z - 1.48, IRON)
        p.lathe([(0, 0), (.65, .12), (1.1, .52), (0, .16)], "#D5D9E2", 7, x=c - 4, y=t + 1, z=z - 1.4)
        p.box(c - 4.1, c - 3.9, t, t + 1.1, z - 1.5, z - 1.3, IRON, 0, "y")


def lamp(p, g, x):
    z = FRONT + 4.9
    p.lathe([(.58, 0), (.32, .8), (.16, 1.3), (.13, 9.6)], IRON, 6, x=x, y=.05, z=z)
    p.box(x - 1.5, x + 1.5, 9.2, 9.35, z - .08, z + .08, IRON)
    for s in (-1.5, 1.5):
        g.lathe([(0, 7.75), (.38, 7.95), (.48, 8.6), (0, 8.8)], "#FFF1C2", 6, x=x + s, y=0, z=z)
        p.lathe([(.56, 8.55), (.28, 8.98), (0, 9.26)], IRON, 6, x=x + s, y=0, z=z)
    p.ball(x, 9.85, z, .26, BRASS, 5, 3)


def street(p, g):
    z = FRONT + 4.2
    for x in (-58, -28, 2, 32, 62, 92):
        lamp(p, g, x)
    posts = (-28, 2, 32, 62)
    for a, b in zip(posts, posts[1:]):                                  # bunting from lamp to lamp
        for k in range(9):
            f0, f1 = k / 9, (k + 1) / 9
            y = lambda f: 9 - 1.65 * 4 * f * (1 - f)
            xa, xb, m = a + (b - a) * f0, a + (b - a) * f1, a + (b - a) * (f0 + f1) / 2
            tri = [(xa + .35, y(f0), z + .7), (m, (y(f0) + y(f1)) / 2 - 1.25, z + .7), (xb - .35, y(f1), z + .7)]
            col = ("#D2523F", CREAM, "#2FA79B", "#F0BE4C", "#7B5BD6")[k % 5]
            p.face(tri, col, 0)
            p.face([(xa, y(f0) - .06, z + .68), (xb, y(f1) - .06, z + .68), (xb, y(f1) + .06, z + .68), (xa, y(f0) + .06, z + .68)], IRON, 0)
    for x in (-44, 17, 77):                                             # stylized trees in tubs
        p.box(x - 1.3, x + 1.3, 0, 1.5, z - 1.3, z + 1.3, "#A8583E", 0, "y")
        p.lathe([(.32, 1.4), (.22, 5.6)], "#7A5138", 6, x=x, z=z)
        for dx, y, dz, r, t in ((0, 7.4, 0, 2.25, 0), (-1.45, 6.3, .5, 1.5, .1), (1.45, 6.5, .3, 1.6, .14), (.3, 9, -.1, 1.4, .2)):
            p.ball(x + dx, y, z + dz, r, lighter(LEAF, t), 6, 4)
    for x in (-14, 47):                                                 # benches
        p.box(x - 2.2, x + 2.2, 1.52, 1.72, z - .72, z + .62, "#C98A52", 0, "")
        p.box(x - 2.2, x + 2.2, 2.15, 3.45, z - .96, z - .8, "#C98A52", 0, "")
        for s in (-1.8, 1.8):
            p.box(x + s - .12, x + s + .12, 0, 3.5, z - 1.1, z - .9, IRON, 0, "y")
            p.box(x + s - .12, x + s + .12, 0, 1.6, z + .48, z + .68, IRON, 0, "y")
    for x in (-36, 24, 68):                                             # hydrants
        p.lathe([(.6, 0), (.42, .3), (.42, 1.65), (.56, 1.82), (.36, 2.3), (0, 2.6)], "#D64242", 6, x=x, y=.05, z=z + .9)
        p.box(x - .75, x + .75, 1.15, 1.55, z + .7, z + 1.1, "#E8C25A", 0, "")
    p.box(8.3, 10, .2, 3.4, z - .8, z + .8, "#4668BE", 0, "y")          # postbox
    p.lathe([(.84, 0), (.74, .45), (0, .82)], "#4668BE", 7, x=9.15, y=3.35, z=z)
    p.flat(rect(8.6, 9.7, 2.6, 2.8), z + .82, DARK, 0)
    p.flat(rect(8.6, 9.7, 1.2, 2.1), z + .82, CREAM, 0)
    for x, c in ((-51, "#3F7A74"), (39, "#6E5A8A"), (86, "#3F7A74")):   # bins, a bag beside one
        p.lathe([(.7, 0), (.88, 2.45), (.96, 2.65), (0, 3.05)], c, 7, x=x, y=.05, z=z)
        p.ball(x + 1.7, .75, z + .1, .85, DARK, 5, 3)
    top = -.345                                                         # on the road: a crossing, covers, patches
    flat = lambda x0, x1, z0, z1, c, y=top: p.face([(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)], c, 0)
    for k in range(9):
        flat(46, 52, -55 + k * 2.8, -53.6 + k * 2.8, "#E8E2CE")
    for x, zz in ((22, -51), (-24, -38), (74, -41)):
        for r, c, y in ((1.35, "#6C6A78", top), (1.05, "#4A4858", top + .004)):
            p.face([(x + r * math.cos(t), y, zz - r * math.sin(t)) for t in np.arange(10) * 2 * math.pi / 10], c, 0)
    flat(-8, -1, -54, -49.5, "#4C4C5A")
    flat(58, 68, -36, -33, "#4C4C5A")


def end(p, g, x, yaw, wall, trim, seed):
    """The block that closes the street, facing along it. Spans z = -64..-26 (clear of the salon at -21)."""
    q, l, rng = Piece(), Piece(), random.Random(seed)
    q.box(-19, 19, -.6, 27, -4, 0, wall, skip="yz")
    q.box(-19, 19, -.6, 2, 0, .3, darker(wall, .35), 0, "yz")
    q.box(-19.2, 19.2, 26.6, 27.6, -4, .85, trim, 0, "z")
    q.box(-19, 19, 10.4, 10.9, 0, .45, trim, 0, "z")
    for f in range(3):
        for k in range(4):
            cx, sill, s = -13.5 + k * 9.0, (-1.2, 7.6, 14.2)[f], (.9, .76, .76)[f]
            win_frame(q, l, cx, sill, .02, s, "archwin" if f == 0 else "rectwin", lighter(trim, .7), rng.random() < .58, rng)
    for to, src in ((p, q), (g, l)):
        put(to, src, x, 0, -45, 1, WHITE, rotY(yaw))


def build():
    p, g, x = Piece(), Piece("Neon", ao=0), WEST
    for i, spec in enumerate(HOUSES):
        house(p, g, x, spec, i)
        x += spec[0]
    assert x == EAST, x
    street(p, g)
    end(p, g, WEST, 90, "#A496B4", "#5C4E70", 3); end(p, g, EAST, -90, "#B4A08E", "#6A5248", 5)
    return dict(glow=g, houses=p)


def main():
    pieces = build()
    tris = np.array([(P[0], P[i], P[i + 1]) for P, *_ in pieces["houses"].F for i in range(1, len(P) - 1)])
    cast = rays(tris, 2.6)
    names = sorted(pieces)
    done = [finish(pieces[n], (n, 0, 0, 0, 0, None), cast) for n in names]
    P, N, C = (np.concatenate([d[i] for d in done]) for i in range(3))
    start = np.cumsum([0] + [len(d[0]) for d in done])
    T = np.concatenate([d[3] + s for d, s in zip(done, start)])
    print({n: len(d[3]) for n, d in zip(names, done)}, len(P), "vertices")
    assert len(T) <= LIMIT and len(P) < 65536, (len(T), len(P))
    assert P[:, 2].max() < -24 and P[:, 0].min() > WEST - 5 and P[:, 0].max() < EAST + 5
    pal, ci, _ = palette([tuple(c) for c in C])
    n = len(P)
    mk.write_luau(os.path.join(mk.ROOT, "src", "shared", "meshes"), "TruckStreet", {
        "positions": P, "normals": N, "uvs": np.zeros((n, 2)), "color": ci, "tag": np.repeat(np.arange(2), np.diff(start)), "skin_ids": np.zeros((n, 4), int),
        "skin_w": np.tile([1.0, 0, 0, 0], (n, 1)), "tris": T, "bones": [("Root", None, (0, 0, 0))], "tags": names, "colors": ["#%02X%02X%02X" % tuple(int(v) for v in c) for c in pal]}, "truck_street.py")


if __name__ == "__main__":
    main()
