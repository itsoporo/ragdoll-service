"""The room shells themselves: what each shop tier is made of and where every piece goes (concept: design/maps/*_look.png).

A wall piece is modelled facing +z with its wall plane at z = 0, x to the right and the floor at y = 0, then turned by yaw.
Benches, desks and everything that stands or hangs in the room are props (build_props.py); the wall mirrors are here, set in their walls.
"""
import math
import numpy as np
from shop_geo import *

BAYS = (0, -20, 20, 40)                         # Config.CHAIRS x, in chair order
X0, X1 = -34, 54                                # side walls: the fourth bay went on the east side; the door stays at x = 0
HALF = (X1 - X0) / 4                            # a floor piece is half the room, 22 wide
PARTS = tuple(b + 10 for b in sorted(BAYS)[:-1])  # partitions between the bays (Kit.PARTITIONS)
DADO = 4.15                                     # where the wall pieces take over from the wainscot pieces
RECT_WIN, ARCH_WIN = rect(-3, 3, 5.25, 9.75), arch(3, 5.25, 7)


# ------------------------------------------------------------------------------------------- pieces shared by tiers
def kit():
    K = {}
    for name, loop, bars in (("rectwin", RECT_WIN, ((0, 9.75),)), ("archwin", ARCH_WIN, ((-1.5, 9.6), (0, 10), (1.5, 9.6)))):
        p = K[name] = Piece()                                          # window frame, tinted
        p.sweep(loop, bar(0.36, 0.26, 0.07, -0.55), WHITE, closed=True)
        for x, top in bars:
            p.box(x - 0.08, x + 0.08, 5.25, top, -0.4, -0.13, WHITE, 0, "zyY")
        y = 7.5 if name == "rectwin" else 7
        p.box(-3, 3, y - 0.08, y + 0.08, -0.4, -0.13, WHITE, 0, "zxX")
        p.box(-3.6, 3.6, 4.85, 5.15, -0.05, 0.7, WHITE, 0.07, "z")
    p = K["coffer"] = Piece()                                          # 10 x 10 ceiling field, tinted
    p.at(R=DOWN).slab(rect(-5, 5, -5, 5), 0, 0, WHITE, holes=[hole(rect(-4.4, 4.4, -4.4, 4.4))], sides=False)
    p.sweep(hole(rect(-4.4, 4.4, -4.4, 4.4)), [(0.35, -0.42), (0.28, -0.12), (0, 0)], (236, 236, 236), closed=True)
    p.sweep(hole(rect(-4.05, 4.05, -4.05, 4.05)), [(0.5, -0.42), (0.35, -0.3), (0, -0.42)], WHITE, closed=True)
    p.grid(-3.55, 3.55, -3.55, 3.55, -0.42, (244, 244, 244), 3.6, 3.6)
    return K


class Tier:
    def __init__(s, n, tid):
        s.n, s.id, s.P, s.place = n, tid, {}, []

    def piece(s, name, *a, **kw):
        s.P[name] = Piece(*a, **kw)
        return s.P[name]

    def put(s, name, x=0, y=0, z=0, yaw=0, tint=None, **on):
        """on: fix = there once this repair (shared/Repairs) is done, unless = until it is, paint = the tint after "paint"."""
        s.place.append((name, x, y, z, yaw % 360, tint, on))

    def round_room(s, name, tint=None, **on):
        """A 10-wide wainscot piece round the whole room; the outer two on the mirror wall run on behind the corner."""
        for x in range(X0 + 4, X1 - 3, 10):
            s.put(name, x, 0, 10, 180, tint, **on)
        for x in (9, 19, 29, 39, 49, -9, -19, -29):
            s.put(name, x, 0, -20, 0, tint, **on)
        for z in (-15, -5, 5):
            s.put(name, X0, 0, z, 90, tint, **on)
            s.put(name, X1, 0, z, -90, tint, **on)

    def bays(s, name, y=0, z=10, yaw=180, ends=False, tint=None, **on):
        for c in BAYS + ((X0 - 6, X1 + 6) if ends else ()):           # ends: two more bays fill the last 4 studs
            s.put(name, c, y, z, yaw, tint, **on)

    def floor(s, name="floor", **on):
        s.put(name, X0 + HALF, 0, -5, **on)
        s.put(name, X1 - HALF, 0, -5, 180, **on)

    def sides(s, name, tint=None, **on):
        s.put(name, X0, 0, -5, 90, tint, **on)
        s.put(name, X1, 0, -5, -90, tint, **on)

    def windows(s, frame, tint):
        for name, t in ((frame, tint), ("view", None), ("sky", None)):
            for z in (-12, 2):
                s.put(name, X0, 0, z, 90, t)
                s.put(name, X1, 0, z, -90, t)
        s.put("street", 0, 0, -20)

    def outside(s, sky, street):
        for name, col, loop, z in (("sky", sky, rect(-3.5, 3.5, 4.6, 10.4), -1.1), ("street", street, rect(-3.1, 3.1, 0, 10), -.55)):
            s.piece(name, "Neon", color=col, ao=0).flat(loop, z, WHITE)


def door_wall(w, top):
    """The front wall above the wainscot, cut out for a doorway 2w wide."""
    return [(X0, DADO), (-w, DADO), (-w, top), (w, top), (w, DADO), (X1, DADO), (X1, 15), (X0, 15)]


# ------------------------------------------------------------------------------------------------- 1 The Dump
def dump(rng):
    """Broken, with every repair next to what it replaces: Scenery shows one or the other (put's `on`)."""
    T = Tier(1, "dump")
    CONC, PLAS, BRICK, PLY, RUST, YEL, STUD = "#A39C8C", "#D2BF8E", "#A8604A", "#C49C66", "#8F5A3C", "#E0B23C", "#8C7350"
    MORTAR, DARK = "#6E5648", "#3A342E"
    LOW, FRESH, FRESHLOW, PLUG = "#A9B296", "#FFDC8C", "#8FCDB0", "#F1ECDF"      # tints: the walls are modelled white, so they can be repainted

    def brick(p, x0, x1, y0, y1, z=-.16):
        p.flat(rect(x0, x1, y0, y1), z, MORTAR)
        for r in range(int((y1 - y0) / .5)):
            x = x0 - (.62 if r % 2 else 0)
            while x < x1:
                a, b = max(x0, x) + .04, min(x1, x + 1.24) - .04
                if b - a > .15:
                    p.flat(rect(a, b, y0 + r * .5 + .04, y0 + r * .5 + .48), z + .05, mix(BRICK, rng.choice(("#7F4636", "#C27A60", "#8A6A58")), rng.choice((0, .25, .5))))
                x += 1.24

    def jag(pts, k=.2):
        """The same outline, broken by hand."""
        out = []
        for a, b in zip(pts, pts[1:] + pts[:1]):
            n = max(1, round(math.dist(a, b) / .9))
            for j in range(n):
                t, w = j / n, k if j else 0
                out.append((a[0] + (b[0] - a[0]) * t + rng.uniform(-w, w), a[1] + (b[1] - a[1]) * t + rng.uniform(-w, w)))
        return out

    def broken(p, L):
        p.sweep(hole(L), [(0, -.18), (0, 0)], WHITE, closed=True)

    def plugged(p, L):                                                 # filled and smoothed over, a bit proud of the wall
        c = np.mean(L, 0); G = [tuple(c + (np.array(q) - c) * 1.07) for q in L]
        p.slab(G, -.01, .035, WHITE, bev=.03, ao=.2)
        (x0, y0), (x1, y1) = np.min(L, 0), np.max(L, 0)
        for k in range(4):                                             # the trowel
            x, y, w = x0 + (x1 - x0) * rng.uniform(.3, .55), y0 + (y1 - y0) * (.3 + .13 * k), (x1 - x0) * rng.uniform(.1, .2)
            p.flat([(x - w, y), (x + w, y + .12), (x + w * .9, y + .2), (x - w * .8, y + .09)], .04, (232, 230, 224), .2)

    p = T.piece("floor")                                               # concrete slabs, half a room
    p.at(R=UP).flat(rect(-HALF - .8, HALF, -15.8, 15.8), -.1, DARK, 0)     # runs on under the walls
    for i in range(5):
        for j in range(4):
            x, y = -HALF + i * 8.8, -15 + j * 7.5
            L = rect(x + .05, x + 8.75, y + .05, y + 7.45)
            if rng.random() < .5:                                      # a corner broken off
                k, u, v = rng.randrange(4), rng.uniform(.07, .2), rng.uniform(.07, .2)
                a, b, o = L[k], L[(k + 1) % 4], L[k - 1]
                L[k:k + 1] = [(a[0] + (o[0] - a[0]) * u, a[1] + (o[1] - a[1]) * u), (a[0] + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v)]
            p.slab(L, -.1, -rng.choice((0, 0, .02, .035)), mix(CONC, "#857E70", rng.choice((0, .15, .3, .45))), bev=.06)

    p = T.piece("bayline")                                             # every chair is parked in a parking bay
    p.at(R=UP)
    def dash(x0, x1, y0, y1):
        up = y1 - y0 > x1 - x0
        a, b = (y0, y1) if up else (x0, x1)
        while a < b - .05:
            e = min(b, a + rng.uniform(1.2, 3.4))
            j = [rng.uniform(-.07, .07) for _ in range(4)]
            q = [(x0 + j[0], a), (x1 + j[1], a), (x1 + j[2], e), (x0 + j[3], e)] if up else [(a, y0 + j[0]), (e, y0 + j[1]), (e, y1 + j[2]), (a, y1 + j[3])]
            p.flat(q, .014, mix(YEL, CONC, rng.choice((.05, .2, .4))))
            a = e + rng.choice((.04, .04, .3, .7))
    dash(-8.6, -8.2, -9.4, 8.4); dash(8.2, 8.6, -9.4, 8.4); dash(-8.1, 8.1, -9.4, -9.0)
    for cx, cy, r, col, z in ((-3.4, -5.4, 1.7, "#6B645A", .010), (-3.2, -5.3, 1.1, "#4E4941", .018), (5.9, 6.5, .9, "#6B645A", .010), (-6.6, 4.6, .6, "#736C61", .010)):
        p.flat([(cx + r * rng.uniform(.8, 1.1) * math.cos(a * math.pi / 5), cy + .7 * r * rng.uniform(.8, 1.1) * math.sin(a * math.pi / 5)) for a in range(10)], z, col)
    for x, y, a in ((3, -4, .5), (-7, -1, 1.9), (6.8, 1, 4.2)):         # cracks
        for _ in range(4):
            nx, ny = x + rng.uniform(.6, 1.2) * math.cos(a), y + rng.uniform(.6, 1.2) * math.sin(a)
            s, c = math.sin(a) * .05, math.cos(a) * .05
            p.flat([(x + s, y - c), (nx + s * .6, ny - c * .6), (nx - s * .6, ny + c * .6), (x - s, y + c)], .012, DARK)
            x, y, a = nx, ny, a + rng.uniform(-.8, .8)

    # The walls are one thing: brick under plaster, painted in two colours like a school corridor. Where the plaster fell off there is brick.
    G = jag([(2.7, .75), (4.6, .6), (4.8, 2.2), (4.1, 3.3), (3.0, 2.8)], .12)
    for name, holes in (("low", ()), ("lowhole", (G,))):
        p = T.piece(name)
        p.slab(rect(-5, 5, 0, DADO), 0, 0, WHITE, holes=[hole(L) for L in holes], ao=.4, sides=False)
        p.flat(rect(-5, 5, 3.97, DADO), .008, (150, 146, 138))         # the line between the colours, painted by eye
        p.box(-5, 5, 0, .5, 0, .12, (112, 98, 84), .03, "yzxX")        # skirting board
        for L in holes:
            broken(p, L)
    p = T.piece("lowbrick"); brick(p, 2.4, 5.0, .5, 3.6)
    p = T.piece("lowchips")                                            # the green flakes off, the yellow under it shows
    for x, y, r in ((-4.1, .95, .42), (-1.9, 3.3, .3), (-.4, .8, .28), (1.7, 1.2, .5), (3.9, 3.55, .22), (-3.0, 2.2, .2)):
        L = [(x + r * rng.uniform(.7, 1.25) * math.cos(a * math.pi / 4), y + r * rng.uniform(.45, .9) * math.sin(a * math.pi / 4)) for a in range(8)]
        p.flat([(a + .03, b - .04) for a, b in L], .010, "#6E7660"); p.flat(L, .014, mix(PLAS, "#8B7E5C", rng.choice((.1, .3))))

    A = jag([(4.9, 4.6), (9.3, 4.5), (9.4, 7.8), (8.6, 8.3), (7.3, 6.8), (6.2, 7.3), (5.2, 6.1)])
    B = jag([(-9.2, 8.5), (-5.6, 9.0), (-6.4, 11.7), (-9.0, 11.3)])
    p = T.piece("up")                                                  # one bay of the mirror wall: plaster falling off the brick
    p.slab(rect(-10, 10, DADO, 15), 0, 0, WHITE, holes=[hole(A), hole(B)], ao=.2, sides=False)
    broken(p, A); broken(p, B)
    p = T.piece("upbrick")
    brick(p, 4.7, 9.6, 4.3, 8.8); brick(p, -9.6, -5.2, 8.2, 12.2)
    for L in ([(-3.3, 4.4), (-3.7, 5.6), (-3.45, 6.5), (-4.4, 8.1)], [(3.2, 14.9), (3.9, 13.6), (3.5, 12.6), (4.5, 11.2)]):
        for (a, b), (c, d) in zip(L, L[1:]):                           # plaster cracks
            q = [(a - .05, b), (a + .05, b), (c + .035, d), (c - .035, d)]
            p.flat(q if d > b else q[::-1], .012, "#6B5B3C")

    C = jag([(-1.8, 5.2), (1.6, 4.7), (2.2, 7.4), (.4, 9.4), (-1.6, 8.3)])
    p = T.piece("side")
    p.slab(rect(-15, 15, DADO, 15), 0, 0, WHITE, holes=[hole(shift(RECT_WIN, -7)), hole(shift(RECT_WIN, 7)), hole(C)], ao=.6, sides=False)
    broken(p, C); p = T.piece("sidebrick"); brick(p, -2.2, 2.6, 4.5, 9.7)

    # half working: what the drains and the wiring are like (mirror wall, x to the right of whoever looks at it)
    def tube(p, pts, r, col, seg=8):
        """A pipe or a wire through 3D points."""
        P = np.array(pts, float); D = np.gradient(P, axis=0); rings = []
        for q, d in zip(P, D):
            d = d / np.linalg.norm(d); u = np.cross(d, (0, 0, 1) if abs(d[2]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u)
            rings.append([q + r * (u * math.cos(a) + v * math.sin(a)) for a in np.arange(seg) * 2 * math.pi / seg])
        for A_, B_ in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg; p.face([A_[i], A_[j], B_[j], B_[i]], col)
    p = T.piece("pipe")                                                # comes down from the ceiling pipe, burst, and is held with tape
    tube(p, [(4.2, 13.6, .38), (4.2, 9, .38), (4.2, 3.35, .38)], .17, RUST); tube(p, [(4.36, 3.1, .42), (4.3, 1.4, .38), (4.3, 0, .38)], .17, mix(RUST, "#4E3626", .3))
    for y in (12.6, 8.9, .5):
        p.lathe([(0, -.2), (.25, -.2), (.25, .2), (0, .2)], mix(RUST, "#3A2A22", .35), 10, x=4.2 if y > 1 else 4.3, y=y, z=.38)
    for k in range(4):                                                 # four turns of tape, none of them where it leaks
        p.lathe([(.18, -.13), (.27 - .02 * (k % 2), -.1), (.27, .1), (.18, .13)], mix("#B9BCBC", "#8E9294", .5 * (k % 2)), 10, x=4.21 + .03 * k, y=3.55 - k * .17, z=.39)
    p.box(4.0, 4.44, 6.2, 6.42, 0, .6, "#6B645A", .03)                 # bracket
    p = T.piece("newpipe")
    tube(p, [(4.2, 13.6, .38), (4.2, 7, .38), (4.2, 0, .38)], .17, "#C9D3CE")
    for y in (12.6, 6.3, .5):
        p.lathe([(0, -.16), (.24, -.16), (.24, .16), (0, .16)], "#9FB0AA", 10, x=4.2, y=y, z=.38)
    p = T.piece("wires")                                               # a junction box without a lid, and what came out of it
    p.box(-4.9, -3.9, 9.6, 10.7, 0, .22, "#8D8F88", .04, "z"); p.flat(rect(-4.78, -4.02, 9.72, 10.58), .225, "#23222A")
    p.box(-4.86, -3.94, 8.62, 9.62, .05, .09, "#9DA098", .01, "z")     # the lid hangs on one screw
    for (x0, x1, y1, z1), col in zip(((-4.65, -5.5, 7.5, .5), (-4.45, -4.75, 6.7, .55), (-4.25, -3.75, 7.7, .6), (-4.55, -6.3, 8.6, .4)), ("#D8443C", "#3F6FD0", "#E8C23A", "#4FA35A")):
        w = [(x0, 10.1, .22), (x0 - .06, 9.9, .6), ((x0 * 2 + x1) / 3, 9.2, .7), ((x0 + x1 * 2) / 3, (9.2 + y1) / 2 - .15, z1 + .1), (x1, y1, z1), (x1 - .14, y1 + .22, z1 + .12)]
        tube(p, w, .055, col, 5); tube(p, [w[-1], (w[-1][0] - .06, w[-1][1] + .16, w[-1][2] + .06)], .025, "#D89A5C", 4)
    tube(p, [(-3.95, 10.2, .12), (-3.4, 10.75, .14), (-2.9, 10.6, .14), (-2.45, 10.95, .2)], .05, "#2B2A30", 5)
    p = T.piece("boards")                                              # over the worst hole; centre at the origin
    for (x, y, a, l), c in zip(((0, 1.0, 5, 4.7), (.1, .1, -7, 4.9), (-.1, -1.0, 3, 4.4), (.2, .1, 62, 3.9)), ("#A5835A", "#B9966A", "#93734E", "#9C7B54")):
        R = np.array([[math.cos(math.radians(a)), -math.sin(math.radians(a)), 0], [math.sin(math.radians(a)), math.cos(math.radians(a)), 0], [0, 0, 1]])
        z = .16 if a > 45 else .04
        p.at(x, y, 0, R).box(-l / 2, l / 2, -.34, .34, z, z + .12, c, .03, "z")
        for s in (-1, 1):
            p.flat(rect(s * (l / 2 - .3) - .06, s * (l / 2 - .3) + .06, -.06, .06), z + .125, "#4A4540")
    p.at()

    p = T.piece("ceil")                                                # 10 x 30: boards on rafters
    p.at(0, 15, 0, DOWN).flat(rect(-5, 5, -15, 15), -.12, DARK, 0)
    for j in range(4):
        p.slab(rect(-4.95, 4.95, -14.94 + j * 7.5, -7.56 + j * 7.5), -.12, 0 if j != 1 else -.05, mix("#B9B296", "#8B8268", rng.choice((0, .3, .55))), bev=.05)
    p.at().box(-5.28, -4.72, 14.2, 15, -15, 15, STUD, .05, "YzZ")

    p = T.piece("rail", "Metal", color="#8A8F8C")                      # garage door track: up the wall, then along the ceiling
    for x in (-3.6, 3.6):
        p.at(x, 0, 0, rotY(-90)).sweep([(.35, 10.75), (.35, 12.6)] + arc(1.65, 12.6, 1.3, 180, 90, 5)[1:] + [(9.5, 13.9)],
                                       [(.09, -.12), (.09, .12), (-.09, .12), (-.09, -.12), (.09, -.12)], WHITE)

    D = jag([(22, 5.2), (27.6, 4.8), (29, 7.9), (26, 9.6), (22.6, 8.4)])
    E = jag([(-29.5, 7), (-25, 7.6), (-24.4, 10.6), (-28.6, 11.2)])
    p = T.piece("frontwall")
    p.slab(door_wall(4, 10), 0, 0, WHITE, holes=[hole(D), hole(E)], ao=.6, sides=False)
    broken(p, D); broken(p, E)
    p = T.piece("frontbrick"); brick(p, 21.6, 29.4, 4.6, 10.1); brick(p, -30, -24, 6.7, 11.7)
    p = T.piece("front")                                               # the half-open roll-up door
    for s in (-1, 1):
        x0, x1 = (3.0, 4.0) if s > 0 else (-4.0, -3.0)
        p.box(x0, x1, 0, 10, -.6, .35, RUST, .05, "zyY")
        for k in range(5):                                             # hazard stripes
            y = .3 + k * .9
            p.flat([(x0 + .06, y), (x1 - .06, y + .5), (x1 - .06, y + .95), (x0 + .06, y + .45)], .36, YEL)
        x0, x1 = (.04, 2.98) if s > 0 else (-2.98, -.04)               # two doors that do not match
        c, sill = ("#7C8A78", 3.9) if s > 0 else ("#9C8A62", 4.6)
        p.slab(rect(x0, x1, 0, 7.9), -.3, -.08, c, holes=[hole(rect(x0 + .45, x1 - .45, sill, 7.2))], bev=.04)
        p.box(x0 + .4, x1 - .4, .5, 3.3, -.1, -.02, mix(c, "#000000", .12), .05, "z")
        xh = x0 + .2 if s > 0 else x1 - .2
        p.box(xh - .09, xh + .09, 3.2, 4.4, -.1, .12, "#B8B4A8", .04, "z")
    p.box(-4.7, 4.7, 9.95, 10.65, -.3, .5, RUST, .06, "z")
    for x in (-4.2, -2.1, 0, 2.1, 4.2):
        p.ball(x, 10.3, .5, .1, mix(RUST, WHITE, .2), 6, 4)
    for k in range(5):                                                 # shutter slats
        y = 8.0 + k * .42
        p.face([(-3, y, .02), (3, y, .02), (3, y + .2, .14), (-3, y + .2, .14)], "#A9ADA6")
        p.face([(-3, y + .2, .14), (3, y + .2, .14), (3, y + .42, .02), (-3, y + .42, .02)], "#8E938D")
    p.box(-3, 3, 7.82, 8.02, -.02, .2, "#6F736E", .03)
    p.at(0, 0, 6.5, UP).flat(rect(-1.6, 1.6, -.9, .9), .012, "#5A554C")  # floor drain inside the entrance
    for k in range(6):
        p.flat(rect(-1.4 + k * .48, -1.12 + k * .48, -.72, .72), .02, DARK)

    p = T.piece("part", shadow=True)                                   # plywood on studs with a pegboard
    p.box(-.44, .44, 0, 7, -9.4, 9.5, STUD, 0, "yYZ")
    for s in (-1, 1):
        p.at(R=rotY(90 * s))
        edges = [-9.45, -4.7, .1, 4.9, 9.5]
        for k in range(4):
            c = mix(PLY, rng.choice(("#A97F4C", "#D9BE8E")), rng.choice((.15, .35, .6)))
            a, b, top = edges[k], edges[k + 1] - .06, 6.95 - rng.choice((0, 0, .18))
            p.box(a, b, .08, top, .42, .5, c, .03, "z")
            for x, y in ((a + .25, .4), (b - .25, .4), (a + .25, top - .3), (b - .25, top - .3)):
                p.flat(rect(x - .05, x + .05, y - .05, y + .05), .505, "#5F5648")
            y = rng.uniform(1.0, 3.4)                                  # plywood grain
            p.flat([(a + .5, y), (a + 2.3, y - .1), (b - .4, y + .02), (a + 2.2, y + .12)], .504, mix(c, "#7A5630", .3))
        x0, x1 = (1.8, 4.5) if s > 0 else (-4.5, -1.8)                 # toward the open end on both faces, clear of the notes
        p.box(x0, x1, 3.9, 6.5, .5, .56, "#D9BE8E", .02, "z")
        for i in range(6):
            for j in range(5):
                p.flat(rect(x0 + .25 + i * .42, x0 + .32 + i * .42, 4.2 + j * .46, 4.27 + j * .46), .566, "#5A4630")
        m = (x0 + x1) / 2                                              # painted outlines of tools long gone: hammer, spanner
        for L in ([(m - .9, 4.5), (m - .7, 4.5), (m - .7, 5.6), (m - .35, 5.6), (m - .35, 5.95), (m - 1.2, 5.95), (m - 1.2, 5.6), (m - .9, 5.6)],
                  [(m + .3, 4.4), (m + .55, 4.4), (m + .55, 5.4), (m + .85, 5.7), (m + .75, 6.05), (m + .52, 5.75), (m + .33, 5.75), (m + .1, 6.05), (m, 5.7), (m + .3, 5.4)]):
            p.slab(L, .57, .57, "#F1ECDC", sides=False)
    p.at().box(-.62, .62, 6.98, 7.3, -9.6, 9.5, STUD, .06, "Z")
    p.box(-.56, .56, 0, 7, -9.6, -9.35, "#9C8156", .05, "yYZ")

    p = T.piece("mframe")                                              # four odd planks
    for q, c in (([(-3.35, 3.55), (3.3, 3.75), (3.25, 4.2), (-3.4, 4.0)], "#9C8A62"), ([(-3.55, 9.95), (3.45, 9.75), (3.5, 10.3), (-3.5, 10.5)], "#A8946A"),
                 ([(-3.3, 3.8), (-2.75, 3.8), (-2.65, 10.2), (-3.25, 10.2)], "#8A7854"), ([(2.65, 3.9), (3.2, 3.9), (3.35, 9.9), (2.75, 9.9)], "#93815A")):
        p.slab(q, 0, .34, c, bev=.05)
    p = T.piece("mglass", reflect=.2, ao=.3)                           # shards round the hit, each its own shade, one missing
    rim, hit = rect(-2.72, 2.72, 3.95, 10.05), (-1.2, 8.1)
    p.flat(rim, .15, "#4A4A44")
    pts = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(rim, rim[1:] + rim[:1]) for t in (0, .37, .7)]
    for i, (a, b) in enumerate(zip(pts, pts[1:] + pts[:1])):
        g = [(a[k] + b[k] + hit[k]) / 3 for k in (0, 1)]
        tri = [tuple(q[k] + (g[k] - q[k]) * .025 for k in (0, 1)) for q in (hit, a, b)]
        p.flat(tri, .17 if i == 6 else .2, "#6A5A48" if i == 6 else mix("#A9B9A9", rng.choice(("#8FA596", "#C2CDBF", "#97A9A4")), rng.uniform(.2, .8)))

    p = T.piece("view", ao=0)                                                # the wall across the alley
    brick(p, -3.4, 3.4, 4.9, 8.4, -1.0)
    p.box(-3.4, 3.4, 8.3, 8.6, -1.05, -.85, "#7A6A5C", 0, "zxX")
    T.outside((150, 158, 122), (150, 158, 122))

    # what the repairs put in
    for name, loops in (("lowplug", (G,)), ("upplug", (A, B)), ("sideplug", (C,)), ("frontplug", (D, E))):
        p = T.piece(name)
        for L in loops:
            plugged(p, L)
    p = T.piece("oldtiles")                                            # what is left of a checkered floor, half a room
    p.at(R=UP)
    gone = [(rng.uniform(-HALF, HALF), rng.uniform(-15, 15), rng.uniform(3, 6.4)) for _ in range(12)]
    for i in range(22):
        for j in range(15):
            x, y = -HALF + 1 + 2 * i, -14 + 2 * j
            d = min(math.dist((x, y), g[:2]) - g[2] for g in gone)
            if d < 0 or rng.random() < .08:
                continue
            c = mix("#D9CFAE" if (i + j) % 2 else "#6E9A8E", "#4E4638", rng.choice((.05, .15, .25, .4)))
            L = rect(x - .96, x + .96, y - .96, y + .96)
            if d < 1.7 or rng.random() < .12:                          # cracked: two pieces, one of them often lost
                a, b = rng.uniform(-.5, .6), rng.uniform(-.6, .5)
                L1, L2 = [L[0], L[1], (x + .96, y + a), (x + .1, y + (a + b) / 2 - .16), (x - .96, y + b)], [(x - .9, y + b + .14), (x + .16, y + (a + b) / 2), (x + .92, y + a + .13), L[2], L[3]]
                p.slab(L1, .012, .03, c, sides=False)
                if rng.random() < .45:
                    p.slab([(q[0] + .07, q[1] + .1) for q in L2], .012, .026, mix(c, "#4E4638", .15), sides=False)
            else:
                p.flat(L, .03, c)
    p = T.piece("newfloor")
    p.at(R=UP).flat(rect(-HALF - .8, HALF, -15.8, 15.8), -.02, "#8E8672", 0)
    for i in range(22):
        for j in range(15):
            x, y = -HALF + 1 + 2 * i, -14 + 2 * j
            p.flat(rect(x - .97, x + .97, y - .97, y + .97), 0, mix("#F6EDD6" if (i + j) % 2 else "#7CC4B0", WHITE, rng.choice((0, .06, .12))))
    p = T.piece("newframe")                                            # painted, square, all four sides
    p.sweep(rect(-2.75, 2.75, 3.95, 10.05), bar(.55, .36, .1, .1), "#3FA99C", closed=True)
    p.sweep(rect(-2.75, 2.75, 3.95, 10.05), [(.1, .1), (.1, .3), (0, .3), (0, .1)], "#F6EDD6", closed=True)
    p = T.piece("newglass", reflect=.25, ao=.3)
    p.flat(rect(-2.75, 2.75, 3.95, 10.05), .2, "#BFDDE2"); streaks(p, 1.1, 8.4, 1, .205, "#E9F8F8")

    T.floor(unless="floor"); T.bays("bayline", z=0, yaw=0, unless="floor"); T.floor("oldtiles", unless="floor"); T.floor("newfloor", fix="floor")
    T.round_room("low", LOW, paint=FRESHLOW)
    bad = {(x, 10) for x in BAYS} | {(9, -20), (-19, -20), (X0, -5), (X1, -5)}
    for i, (_, x, y, z, yaw, tint, on) in enumerate(T.place):
        if T.place[i][0] == "low":
            if z != -20:                                               # nobody stands close to the front wall
                T.put("lowchips", x, y, z, yaw, unless="paint")
            if (x, z) in bad:
                T.place[i] = ("lowhole", x, y, z, yaw, tint, on)
                T.put("lowbrick", x, y, z, yaw, unless="holes"); T.put("lowplug", x, y, z, yaw, PLUG, fix="holes", paint=FRESHLOW)
    T.bays("pipe", unless="drain"); T.bays("newpipe", fix="drain"); T.bays("wires", unless="bulb")
    for c in BAYS:
        T.put("boards", c + 7.4, 10.1, 10, 180, unless="holes")
    T.put("boards", X0, 7, -5.2, 90, unless="holes"); T.put("boards", X1, 7, -4.8, -90, unless="holes"); T.put("boards", -27, 9.1, -20, unless="holes")
    T.bays("up", ends=True, tint=PLAS, paint=FRESH); T.sides("side", PLAS, paint=FRESH); T.put("frontwall", 0, 0, -20, 0, PLAS, paint=FRESH)
    T.bays("upbrick", ends=True, unless="holes"); T.sides("sidebrick", unless="holes"); T.put("frontbrick", 0, 0, -20, unless="holes")
    T.bays("upplug", ends=True, tint=PLUG, fix="holes", paint=FRESH); T.sides("sideplug", PLUG, fix="holes", paint=FRESH); T.put("frontplug", 0, 0, -20, 0, PLUG, fix="holes", paint=FRESH)
    T.put("front", 0, 0, -20); T.put("rail", 0, 0, -20)
    for x in range(X0 + 4, X1 - 3, 10):
        T.put("ceil", x, 0, -5)
    for x in PARTS:
        T.put("part", x, 0, .5)
    T.bays("mframe", unless="mirror"); T.bays("mglass", unless="mirror"); T.bays("newframe", fix="mirror"); T.bays("newglass", fix="mirror")
    T.windows("rectwin", "#A0967A")
    return T


# ------------------------------------------------------------------------------------------------- 2 Corner Shop
def clean(rng):
    T = Tier(2, "clean")
    MINT, DEEP, TILE, OAK, RED, CREAM, PALE = "#A9DCCB", "#5FB3A1", "#F7F6F1", "#D9AE7C", "#D6404B", "#F4F1E6", "#CFE6DE"
    p = T.piece("floor")                                               # oak boards, half a room
    p.at(R=UP).flat(rect(-HALF - .8, HALF, -15.8, 15.8), -.05, "#8C6238", 0)
    for i in range(22):
        x, y = -HALF + i * 2, -15
        while y < 15:
            e = y + rng.uniform(6, 11)
            e = 15 if 15 - e < 2.5 else e
            p.flat(rect(x + .03, x + 1.97, y + .03, e - .03), 0, mix(OAK, rng.choice(("#BE8F5C", "#E6C596")), rng.choice((0, .2, .4, .6))))
            y = e
    p = T.piece("mat")                                                 # checker island under each station
    p.at(R=UP).slab(rrect(-7.3, 7.3, -9.3, 7.3, .5), 0, .022, DEEP)
    for i in range(7):
        for j in range(8):
            p.flat(rect(-7 + i * 2, -5 + i * 2, -9 + j * 2, -7 + j * 2), .034, CREAM if (i + j) % 2 else "#8CCDBB")
    p = T.piece("low")                                                 # metro tile, mint skirting, red bullnose
    p.flat(rect(-5, 5, 0, 4), -.03, "#BFD5CD")
    p.box(-5, 5, 0, .66, -.03, .14, DEEP, .05, "zyxX")
    for r in range(4):
        x = -5 - (1.25 if r % 2 else 0)
        while x < 5:
            p.box(max(-5, x) + .03, min(5, x + 2.5) - .03, .73 + r * .8, 1.47 + r * .8, -.03, .07, mix(TILE, PALE, rng.choice((0, 0, .35, .7))), .06, "z")
            x += 2.5
    p.sweep([(-5, 4.05), (5, 4.05)], [(.16, 0), (.15, .13), (.07, .22), (-.07, .22), (-.15, .13), (-.16, 0)], RED)

    def cornice(p, x0, x1):
        p.sweep([(x0, 14.3), (x1, 14.3)], [(.12, 0), (.12, .12), (-.1, .16), (-.25, .4), (-.7, .55)], WHITE)
        p.box(x0, x1, 11.05, 11.33, -.01, .05, RED, .02, "zxX")
    p = T.piece("up", ao=.35); p.grid(-10, 10, DADO, 15, 0, MINT); cornice(p, -10, 10)
    p = T.piece("side"); cornice(p, -15, 15)
    p.slab(rect(-15, 15, DADO, 15), 0, 0, MINT, holes=[hole(shift(RECT_WIN, -7)), hole(shift(RECT_WIN, 7))], ao=.6, sides=False)
    p = T.piece("front"); cornice(p, X0, X1)
    p.slab(door_wall(4, 10), 0, 0, MINT, ao=.6, sides=False)
    p.sweep([(3, 0)] + arc(2.3, 9.2, .7, 0, 90, 4) + arc(-2.3, 9.2, .7, 90, 180, 4) + [(-3, 0)], [(1.0, 0), (1.0, .2), (.9, .28), (.12, .28), (0, .18), (0, -.4)], WHITE)
    for s in (-1, 1):
        x0, x1 = (.04, 2.98) if s > 0 else (-2.98, -.04)
        p.slab(rect(x0, x1, 0, 9.9), -.4, -.14, WHITE, holes=[hole(rrect(x0 + .42, x1 - .42, 3.2, 9.0, .5))], bev=.05)
        p.box(x0 + .42, x1 - .42, .45, 2.7, -.16, -.06, DEEP, .07, "z")
        xh = x0 + .2 if s > 0 else x1 - .2
        p.box(xh - .07, xh + .07, 3.4, 5.2, -.14, .1, RED, .05, "z")

    p = T.piece("awning")                                              # 8 wide, over the mirrors and the door
    for k in range(8):
        x, c = -4 + k, WHITE if k % 2 else RED
        A, B, C, D = (x, 1.55, .02), (x + 1, 1.55, .02), (x + 1, .42, 1.35), (x, .42, 1.35)
        p.face([D, C, B, A], c)
        p.face([(a, b - .08, z) for a, b, z in (A, B, C, D)], mix(c, "#000000", .12))
        lip = [(x + 1, .42), (x, .42)] + arc(x + .5, .1, .5, 180, 360, 6)
        p.flat(lip, 1.37, c)
        p.face([(a, b, 1.33) for a, b in lip[::-1]], mix(c, "#000000", .15))
    for x in (-4, 4):
        q = [(x, 1.55, .02), (x, .42, .02), (x, .42, 1.35)]
        p.face(q, WHITE); p.face(q[::-1], WHITE)
    p.box(-4.1, 4.1, 1.5, 1.68, 0, .16, WHITE, .05, "z")
    p = T.piece("mframe")
    L = rrect(-2.7, 2.7, 4, 10, .7)
    p.sweep(L, [(.42, 0), (.42, .28), (.34, .36), (.16, .36), (.12, .3)], WHITE, closed=True)
    p.sweep(L, [(.12, .3), (.06, .33), (0, .22), (0, .12)], RED, closed=True)
    p.box(-3.9, 3.9, 3.38, 3.62, 0, .85, OAK, .06, "z")
    for x in (-3, 2.7):
        p.box(x, x + .3, 2.8, 3.4, 0, .5, WHITE, .05, "zY")
    p = T.piece("mglass", reflect=.25, ao=.3)
    p.slab(L, .14, .14, "#8FB8C4", sides=False); streaks(p, .1, 7.2, 1.7, .155, "#D2E8EC")

    p = T.piece("part", shadow=True)                                   # streamline: round end toward the door, oak cap
    out = lambda r: arc(0, 9.0, r, 0, 180, 8)                          # drawn in x and -z
    wall = lambda r: [(r, -9.5)] + out(r) + [(-r, -9.5)]
    p.at(R=UP).sweep(wall(.46), [(0, 3.5), (0, 4.6), (0, 6.2), (0, 7)], TILE)
    for k, c in enumerate((RED, DEEP, DEEP)):                          # speed lines round the nose
        p.sweep(wall(.46), [(0, 4.7 + k * .42), (.05, 4.74 + k * .42), (.05, 4.9 + k * .42), (0, 4.94 + k * .42)], c)
    p.sweep(wall(.46), [(.05, .5), (.05, 3.35), (0, 3.35)], DEEP)
    p.sweep(wall(.46), [(.03, 3.33), (.12, 3.4), (.12, 3.56), (0, 3.62)], RED)
    p.sweep(wall(.46), [(.09, 0), (.09, .5), (0, .55)], WHITE)
    p.slab(wall(.66), 6.95, 7.3, OAK, bev=.1)
    p = T.piece("view", ao=0)                                                # the row of shops across the street
    p.flat(rect(-3.4, 3.4, 4.9, 5.9), -1.0, "#9BB08A")
    for x, w, h, c, sign in ((-3.4, 1.9, 7.5, "#F2B8A0", RED), (-1.5, 1.6, 8.3, "#F6E3A8", DEEP), (.1, 1.9, 7.2, "#9CCBE8", WHITE), (2.0, 1.5, 8.0, "#E8A0B0", OAK)):
        p.flat(rect(x, x + w, 5.5, h), -.95, c)
        p.flat([(x - .1, h), (x + w + .1, h), (x + w / 2, h + .7)], -.94, mix(c, "#5A3A3A", .5))
        for j in (0, 1):
            p.flat(rect(x + .25 + j * .75, x + .65 + j * .75, h - 1.0, h - .4), -.93, WHITE)
        p.flat(rect(x + .2, x + w - .2, 6.0, 6.25), -.92, sign)
    T.outside((170, 220, 255), (170, 220, 255))

    T.floor(); T.bays("mat", z=0, yaw=0); T.round_room("low"); T.bays("up", ends=True); T.sides("side"); T.put("front", 0, 0, -20)
    for x in range(X0 + 4, X1 - 3, 10):
        for z in (-15, -5, 5):
            T.put("coffer", x, 15, z, 0, "#FAFAF6")
    for x in PARTS:
        T.put("part", x, 0, .5)
    T.bays("mframe"); T.bays("mglass"); T.bays("awning", y=10.62); T.put("awning", 0, 9.0, -19.75)
    T.windows("rectwin", "#FFFFFF")
    return T


# ------------------------------------------------------------------------------------------------- 3 Studio Salon
def stylish(rng):
    T = Tier(3, "stylish")
    TER, DEEP, CREAM, WAL, WAL2, BRASS, BLK = "#C8745A", "#A6573F", "#F2E8DA", "#8A5D40", "#553626", "#C9A05C", "#2C2826"
    p = T.piece("floor")                                               # terrazzo with brass seams, half a room
    p.at(R=UP).flat(rect(-HALF - .8, HALF, -15.8, 15.8), -.05, BLK, 0)
    for i in range(5):
        for j in range(4):
            p.flat(rect(-HALF + i * 8.8, -HALF + (i + 1) * 8.8, -15 + j * 7.5, -7.5 + j * 7.5), 0, mix("#E8DECB", "#DCCFB8", rng.choice((0, .3, .6))))
    for i in range(1, 6):
        p.flat(rect(-HALF + i * 8.8 - .06, -HALF + i * 8.8 + (.06 if i < 5 else 0), -15, 15), .016, BRASS)
    for j in range(1, 4):
        p.flat(rect(-HALF, HALF, -15 + j * 7.5 - .06, -15 + j * 7.5 + .06), .015, BRASS)
    for _ in range(220):
        x, y, r, a, n = rng.uniform(-HALF + .5, HALF - .5), rng.uniform(-14.6, 14.6), rng.uniform(.13, .4), rng.uniform(0, 6), rng.choice((4, 4, 5))
        p.flat([(x + r * rng.uniform(.75, 1.1) * math.cos(a + k * 2 * math.pi / n), y + r * rng.uniform(.65, 1) * math.sin(a + k * 2 * math.pi / n)) for k in range(n)],
               .009, rng.choice((TER, "#7E9478", "#5A5048", "#FFFFFF", "#D69696")))
    p = T.piece("low")                                                 # fluted walnut, brass rail
    p.box(-5, 5, 0, .6, -.02, .2, BLK, .04, "zyxX")
    flutes(p, -5, 5, 12, .6, 3.95, .16, WAL, WAL2)
    p.sweep([(-5, 4.05), (5, 4.05)], [(.1, 0), (.1, .2), (.05, .25), (-.05, .25), (-.1, .2), (-.1, 0)], BRASS)

    def rings(p, r, y0, ys, spec):
        """Stepped plaster rings round an arch: (outer radius, z, colour), outermost first."""
        prof, col = [(spec[0][0] - r, 0)], []
        for (ro, z, c), inner in zip(spec, [q[0] for q in spec[1:]] + [r]):
            prof += [(ro - r, z - .04), (ro - r - .04, z), (inner - r, z)]
            col += [c, c, c]
        p.sweep([(r, y0)] + arc(0, ys, r, 0, 180, 14) + [(-r, y0)], prof + [(0, -.72)], col + [spec[-1][2]])
    cove = lambda p, x0, x1: p.sweep([(x0, 14.4), (x1, 14.4)], [(0, 0), (-.1, .22), (-.35, .5), (-.6, .6)], CREAM)

    p = T.piece("up"); cove(p, -10, 10)                                     # an alcove round every mirror
    over = arc(0, 8.25, 3.3, 180, 0, 14)
    p.slab([(-10, DADO), (-3.3, DADO)] + over + [(3.3, DADO), (10, DADO), (10, 15), (-10, 15)], 0, 0, TER, sides=False, ao=.6)
    p.slab(arch(3.3, DADO, 8.25), -.7, -.7, DEEP, sides=False)
    rings(p, 3.3, DADO, 8.25, [(4.35, .16, "#D98B70"), (3.85, .28, CREAM)])
    p.box(-3.75, 3.75, 3.86, 4.22, -.72, .62, CREAM, .07, "z")
    p = T.piece("side"); cove(p, -15, 15)
    p.slab(rect(-15, 15, DADO, 15), 0, 0, CREAM, holes=[hole(shift(ARCH_WIN, -7)), hole(shift(ARCH_WIN, 7))], ao=.6, sides=False)
    p = T.piece("front"); cove(p, X0, X1)                                  # arched steel doors in the same rings
    p.slab([(X0, DADO), (-3.9, DADO), (-3.9, 0), (-3, 0)] + arc(0, 6.9, 3, 180, 0, 14) + [(3, 0), (3.9, 0), (3.9, DADO), (X1, DADO), (X1, 15), (X0, 15)], 0, 0, CREAM, sides=False, ao=.6)
    rings(p, 3.0, 0, 6.9, [(3.95, .18, TER), (3.45, .3, "#E9B49C")])
    for x, y1 in ((-2.93, 6.9), (-1.5, 9.4), (-.09, 9.88), (.09, 9.88), (1.5, 9.4), (2.93, 6.9)):
        p.box(x - .07, x + .07, 0, y1, -.4, -.18, BLK, 0, "zyY")
    for y in (.12, 2.4, 4.65, 6.9):
        p.box(-3, 3, y - .08, y + .08, -.4, -.17, BLK, 0, "zxX")
    p.sweep(arc(0, 6.9, 3, 0, 180, 14), [(0, -.17), (-.13, -.17), (-.13, -.4)], BLK)
    for s in (-1, 1):
        p.box(s * .32 - .06, s * .32 + .06, 3.1, 5.4, -.2, .02, BRASS, .04, "z")
        p.flat(rect(*sorted((s * .16, s * 2.86)), .2, 2.32), -.28, WAL)
    p = T.piece("ceil")
    p.at(0, 15, 0, DOWN).grid(-5, 5, -15, 15, 0, "#EEE4D6", 5, 5)
    p.at().box(-5.35, -4.65, 14.35, 15, -15, 15, WAL2, .08, "YzZ")

    p = T.piece("part", shadow=True)                                   # fluted walnut, quarter round at the open end
    top = lambda z: 7 if z > -7.1 else 4.6 + math.sqrt(max(0, 2.4 ** 2 - (z + 7.1) ** 2))
    q = [(0, 0), (.15, .75), (.4, 1), (.6, 1), (.85, .75), (1, 0)]
    for s in (-1, 1):
        for i in range(24):
            for k in range(5):
                w = 19 / 24
                za, zb = -9.5 + (i + q[k][0]) * w, -9.5 + (i + q[k + 1][0]) * w
                xa, xb = s * (.36 + q[k][1] * .13), s * (.36 + q[k + 1][1] * .13)
                f = [(xa, .02, za), (xb, .02, zb), (xb, top(zb) - .05, zb), (xa, top(za) - .05, za)]
                p.face(f if s < 0 else f[::-1], WAL if 0 < k < 4 else WAL2)
    path = [(9.5, 0)] + arc(7.1, 4.6, 2.4, 0, 90, 8) + [(-9.5, 7)]     # black steel edge with a brass line; drawn in -z
    p.at(R=rotY(90)).sweep(path, [(-.1, -.3), (-.1, -.56), (.12, -.56), (.2, -.48), (.2, .48), (.12, .56), (-.1, .56), (-.1, .3)], BLK)
    p.sweep(path, [(.2, -.1), (.235, -.1), (.235, .1), (.2, .1)], BRASS)
    p = T.piece("mframe", "Metal")
    p.sweep(pill(2.35, 4.4, 10.55), [(.28, -.6), (.28, -.3), (.2, -.2), (.08, -.2), (0, -.3), (0, -.42)], BRASS, closed=True)
    p = T.piece("mglass", reflect=.25, ao=.3)
    p.slab(pill(2.35, 4.4, 10.55), -.4, -.4, "#93AEB6", sides=False); streaks(p, .1, 7.7, 1.6, -.385, "#D6E4E6")

    p = T.piece("view", ao=0)                                                # rooftops against the sunset
    near = [5.9, 6.6, 6.2, 7.3, 6.4, 6.0, 6.9, 6.3, 7.0]
    for k, t in enumerate(near):
        x = -3.5 + k * .78
        p.flat(rect(x, x + .78, 4.9, t), -.95, ("#B8705E", "#9A5A52")[k % 2])
        if k % 2:
            p.flat(rect(x + .25, x + .45, t - .7, t - .4), -.94, "#FFE2A0")
    for k, t in enumerate((6.9, 7.9, 7.2, 8.3, 7.4, 7.7)):
        p.flat(rect(-3.5 + k * 1.2, -2.6 + k * 1.2, 4.9, t), -1.0, "#D98F72")
    p.flat(arc(1.2, 8.3, .75, 0, 324, 9), -1.05, "#FFF3CF")
    T.outside((255, 199, 154), (255, 214, 176))

    T.floor(); T.round_room("low"); T.bays("up", ends=True); T.sides("side"); T.put("front", 0, 0, -20)
    for x in range(X0 + 4, X1 - 3, 10):
        T.put("ceil", x, 0, -5)
    for x in PARTS:
        T.put("part", x, 0, .5)
    T.bays("mframe"); T.bays("mglass"); T.windows("archwin", BLK)
    return T


# ------------------------------------------------------------------------------------------------- 4 Floppy Grand Spa
def luxury(rng):
    EM = (22, 66, 50)
    T = Tier(4, "luxury")
    MAR, VEIN, EMR, DEEP, GOLD, BLK = "#EDE7DC", "#CFC6B8", "#1C5742", "#164736", "#D9AC50", "#2B2930"

    def veins(p, spots, z=.01):
        for x, y, k in spots:
            for i in range(4):
                nx, ny, w = x + k * rng.uniform(.5, 1.3), y + rng.uniform(.5, 1.5), .07 - i * .014
                p.flat([(x - w, y), (x + w, y), (nx + w * .7, ny), (nx - w * .7, ny)], z, VEIN)
                x, y = nx, ny

    def dentils(p, x0, x1, skip=0):
        p.box(x0, x1, 14.45, 15, 0, .55, GOLD, .08, "zYxX")
        for k in range(round(x1 - x0)):
            if abs(x0 + k + .4) >= skip:
                p.box(x0 + k + .2, x0 + k + .6, 14.1, 14.45, 0, .36, GOLD, 0, "zY")

    p = T.piece("floor")                                               # marble checker with gold seams, half a room
    p.at(R=UP).flat(rect(-HALF - .8, HALF, -15.8, 15.8), -.05, BLK, 0)
    W = 2 * HALF / 13
    for i in range(13):
        for j in range(9):
            c, d = (BLK, "#4A4654") if (i + j) % 2 else (MAR, VEIN)
            p.flat(rect(-HALF + i * W, -HALF + (i + 1) * W, -15 + j * 10 / 3, -15 + (j + 1) * 10 / 3), 0, mix(c, d, rng.choice((0, .2, .4))))
    for i in range(1, 14):
        p.flat(rect(-HALF + i * W - .05, -HALF + i * W + (.05 if i < 13 else 0), -15, 15), .012, GOLD)
    for j in range(1, 9):
        p.flat(rect(-HALF, HALF, -15 + j * 10 / 3 - .05, -15 + j * 10 / 3 + .05), .011, GOLD)
    p = T.piece("medal")                                               # inlaid star under each chair
    p.at(R=UP)
    for r, z, c in ((4.1, .016, GOLD), (3.9, .021, MAR), (3.6, .025, GOLD), (3.5, .029, DEEP)):
        p.flat(arc(0, 0, r, 0, 348.75, 31), z, c)
    for k in range(8):
        a, r = k * math.pi / 4, 2.6 if k % 2 else 3.4
        tip, l, m = [(q * math.cos(b), q * math.sin(b)) for q, b in ((r, a), (.95, a + .39), (.95, a - .39))]
        p.flat([(0, 0), m, tip], .035, GOLD); p.flat([(0, 0), tip, l], .035, MAR)
    p = T.piece("low")
    p.grid(-5, 5, 0, DADO, 0, EMR, 5, 2); p.box(-5, 5, 0, .62, -.02, .2, BLK, .05, "zyxX")
    for x in (-2.5, 2.5):
        p.box(x - 1.95, x + 1.95, 1.2, 3.4, 0, .1, DEEP, .1, "z")
    p = T.piece("lowg", "Metal")
    for x in (-2.5, 2.5):
        p.sweep(rect(x - 2.0, x + 2.0, 1.15, 3.45), [(.16, 0), (.16, .08), (.08, .15), (0, .08), (0, 0)], GOLD, closed=True)
    p.sweep([(-5, 4.0), (5, 4.0)], [(.18, 0), (.18, .16), (.1, .26), (-.08, .26), (-.18, .12), (-.18, 0)], GOLD)
    p.box(-5, 5, .62, .72, 0, .16, GOLD, .03, "zxXy")

    X, Y0, Y1 = 3.2, 4.2, 13.2
    p = T.piece("up")                                                  # marble round button-tufted velvet
    p.slab(rect(-10, 10, DADO, 15), 0, 0, MAR, holes=[hole(rect(-X, X, Y0, Y1))], sides=False, ao=.6)
    veins(p, ((-9.3, 5, 1), (6.2, 6.2, 1), (9.4, 9, -1), (-6, 9.8, -1)))
    nx, ny = 6, 9
    w, h = 2 * X / nx, (Y1 - Y0) / ny
    for j in range(ny * 2 + 1):
        for i in range(nx + 1 - j % 2):
            x, y = -X + (i + .5 * (j % 2)) * w, Y0 + j * h / 2
            L = [(max(-X, x - w / 2), y), (x, max(Y0, y - h / 2)), (min(X, x + w / 2), y), (x, min(Y1, y + h / 2))]
            puff = (min(X - .2, max(.2 - X, x)), min(Y1 - .2, max(Y0 + .2, y)), .2)
            for k in range(4):
                a, b = L[k], L[(k + 1) % 4]
                p.face([(*a, .02), (*b, .02), puff], mix(EMR, "#2E8062", (0, .15, .55, .35)[k]))
    p = T.piece("upg", "Metal"); dentils(p, -10, 10)
    p.sweep(rect(-X, X, Y0, Y1), [(.18, 0), (.18, .14), (.09, .24), (0, .2), (0, 0)], GOLD, closed=True)
    p = T.piece("side"); veins(p, ((-14, 5, 1), (-1.6, 6, 1), (12.4, 7, 1)))
    p.slab(rect(-15, 15, DADO, 15), 0, 0, MAR, holes=[hole(shift(ARCH_WIN, -7)), hole(shift(ARCH_WIN, 7))], ao=.6, sides=False)
    dentils(T.piece("sideg", "Metal"), -15, 15)

    p = T.piece("shaft", shadow=True)                                  # fluted half column for any wall, 8.9 tall
    for k in range(10):
        a, r = [math.radians(-5 + 19 * k + d) for d in (0, 4, 15, 19)], (.55, .49, .49, .55)
        pt = lambda i, y, f: (r[i] * f * math.cos(a[i]), y, r[i] * f * math.sin(a[i]))
        for i in range(3):
            for (y0, f0), (y1, f1) in (((0, 1), (4, 1.02)), ((4, 1.02), (8.9, .9))):
                p.face([pt(i, y0, f0), pt(i, y1, f1), pt(i + 1, y1, f1), pt(i + 1, y0, f0)], MAR if i == 1 else mix(MAR, VEIN, .35))
    p = T.piece("cap", "Metal")                                        # ionic: band, slab, two scrolls
    p.lathe([(.52, 0), (.62, .1), (.52, .2), (.7, .5)], GOLD, 10, 0, 180)
    p.box(-.92, .92, .5, .72, 0, .82, GOLD, .05, "z")
    for x in (-.68, .68):
        p.at(x, .32, 0, DOWN).lathe([(.3, 0), (.3, .7), (.22, .76), (.12, .68), (.1, .78), (0, .82)], GOLD, 10)
    p = T.piece("foot", "Metal")
    p.box(-.8, .8, 0, .18, 0, .78, GOLD, .04, "zy")
    p.lathe([(.74, .18), (.78, .27), (.7, .36), (.6, .4), (.66, .47), (.55, .55)], GOLD, 10, 0, 180)

    p = T.piece("front")
    p.slab([(X0, DADO), (-4.9, DADO), (-4.9, 0), (-3, 0), (-3, 9.8), (3, 9.8), (3, 0), (4.9, 0), (4.9, DADO), (X1, DADO), (X1, 15), (X0, 15)], 0, 0, MAR, ao=.6, sides=False)
    veins(p, ((-30, 5, 1), (-22, 7, 1), (-7, 5, -1), (9, 6, 1), (21, 5, 1), (29, 7, 1), (38, 6, -1), (47, 5, 1)))
    p.slab([(-3.9, 10.3), (3.9, 10.3), (0, 10.85)], .3, .3, EMR, sides=False)
    g = T.piece("frontg", "Metal"); dentils(g, X0, X1, 6)
    g.sweep([(3, 0), (3, 9.8), (-3, 9.8), (-3, 0)], [(.22, 0), (.22, .14), (.1, .22), (0, .14), (0, -.45)], GOLD)
    g.sweep([(4.9, 10.25), (0, 10.95), (-4.9, 10.25)], [(.14, 0), (.14, .75), (.04, .85), (-.12, .8), (-.12, 0)], GOLD)
    g.box(-4.95, 4.95, 9.92, 10.3, 0, .85, GOLD, .06, "z")
    for s in (-1, 1):
        x0, x1 = (.04, 2.98) if s > 0 else (-2.98, -.04)
        light, panel = shift(arch(1.05, 3.3, 7.9, 10), s * 1.51), rect(s * 1.51 - 1.09, s * 1.51 + 1.09, .5, 2.7)
        p.slab(rect(x0, x1, 0, 9.8), -.45, -.2, EMR, holes=[hole(light)], bev=.05)
        p.box(x0 + .42, x1 - .42, .5, 2.7, -.22, -.12, DEEP, .08, "z")
        g.sweep(light, [(.1, -.2), (.1, -.1), (0, -.1), (0, -.3)], GOLD, closed=True)
        g.sweep(panel, [(.06, -.2), (.06, -.1), (0, -.1), (0, -.2)], GOLD, closed=True)
        g.box(s * .26 - .07, s * .26 + .07, 3.4, 5.8, -.1, .12, GOLD, .05)
        g.ball(s * .26, 5.95, .01, .14, GOLD, 6, 4); g.ball(s * .26, 3.25, .01, .14, GOLD, 6, 4)

    p = T.piece("rosette", "Metal")                                    # in the ceiling coffers
    p.at(0, .41, 0, np.diag([1.0, -1.0, -1.0]))
    for k in range(8):
        a = k * math.pi / 4
        v = lambda r, b, y: (r * math.cos(b), y, r * math.sin(b))
        m, l, r, t = v(1, a, .22), v(.55, a + .36, .03), v(.55, a - .36, .03), v(1.35, a, 0)
        for f in ([(0, .1, 0), l, m], [(0, .1, 0), m, r], [l, t, m], [m, t, r]):
            p.face(f, GOLD)
    p.ball(0, .12, 0, .28, GOLD, 8, 4)

    p = T.piece("part", shadow=True)                                   # marble wall with the tank opening (z -2..5 here, y 2..6.3)
    g = T.piece("partg", "Metal")
    for s in (-1, 1):                                                  # on the face toward s, drawn x = -s z
        R, span = rotY(90 * s), lambda a, b: sorted((-s * a, -s * b))
        (h0, h1), (e0, e1) = span(-2, 5), span(-8.6, -2.9)
        tank = rect(h0, h1, 2, 6.3)
        p.at(R=R).slab(rect(-9.5, 9.5, 0, 7), .5, .5, MAR, holes=[hole(tank)], sides=False, ao=.6)
        p.sweep(hole(tank), [(0, 0), (0, .5)], mix(MAR, VEIN, .5), closed=True)
        p.box(-9.5, 9.5, 0, .5, .5, .6, BLK, .04, "zyxX")
        p.box(h0 + .15, h1 - .15, .75, 1.65, .5, .56, EMR, .05, "z")
        p.box(e0, e1, .95, 6.2, .5, .55, mix(MAR, VEIN, .35), .05, "z")
        veins(p, ((e0 + 1.2, 1.6, 1),), .56)
        g.at(R=R).sweep(tank, [(.26, .5), (.26, .6), (.13, .7), (0, .62), (0, .4)], GOLD, closed=True)
        g.sweep(rect(e0, e1, .95, 6.2), [(.1, .5), (.1, .58), (0, .58), (0, .5)], GOLD, closed=True)
    p.at().box(-.5, .5, 0, 7, -9.5, -9.4, MAR, 0, "ZyYxX")
    p.lathe([(.7, .4), (.7, 1.3), (.69, 3), (.64, 5.7), (.62, 6.6)], MAR, 14, z=-9.8)
    g.at().box(-.68, .68, 6.98, 7.3, -9.6, 9.5, GOLD, .08, "Z")
    g.lathe([(.95, 0), (.95, .16), (.82, .26), (.9, .34), (.74, .46)], GOLD, 14, z=-9.8)
    g.lathe([(.62, 6.5), (.72, 6.6), (.62, 6.7), (.95, 6.95), (.95, 7.32), (.5, 7.36), (.2, 7.45), (.38, 7.7), (.4, 7.85), (.25, 8.08), (0, 8.2)], GOLD, 14, z=-9.8)

    p = T.piece("mframe", "Metal", shadow=True)                        # gold pill with the scallop shell and its pearl
    L = pill(2.5, 4.5, 11.55, 14)
    p.sweep(L, [(.46, .2), (.46, .32), (.36, .44), (.26, .36), (.16, .46), (.04, .4), (0, .28)], GOLD, closed=True)
    n = 13
    v = lambda r, a, z: (r * math.cos(a), 11.2 + r * math.sin(a) * .95, z)
    for k in range(n):
        a0, a1 = (math.radians(8 + 164 * (k + d) / n) for d in (0, 1))
        am = (a0 + a1) / 2
        A, B, M, E = v(2.05, a0, .5), v(2.05, a1, .5), v(2.1, am, .84), v(2.27, am, .5)
        b0, b1, bm = v(.55, a0, .52), v(.55, a1, .52), v(.6, am, .68)
        for f, c in (([b0, A, M, bm], GOLD), ([bm, M, B, b1], mix(GOLD, "#8A6420", .4)), ([A, E, M], GOLD), ([M, E, B], GOLD),
                     ([A, (*A[:2], .2), (*E[:2], .2), E], GOLD), ([E, (*E[:2], .2), (*B[:2], .2), B], GOLD)):
            p.face(f, c)
    p.ball(0, 11.42, .62, .42, "#FFF6E6", 10, 6)
    for x in (-.85, .85):
        p.ball(x, 11.35, .55, .2, GOLD, 6, 4)
    p.ball(0, 4.0, .34, .24, GOLD, 8, 5)
    p = T.piece("mglass", reflect=.3, ao=.3)
    p.slab(L, .29, .29, "#93B4BC", sides=False); streaks(p, .1, 8.0, 1.75, .305, "#DDECEC")

    p = T.piece("view", ao=0)                                                # cypress garden at dusk
    p.flat(rect(-3.5, 3.5, 4.9, 6.1), -.95, "#3F6E52")
    for x, h in ((-2.5, 9.1), (-1.1, 8.0), (1.3, 8.4), (2.6, 9.3)):
        p.flat([(x - .42, 5.6), (x + .42, 5.6), (x + .3, h - 1.2), (x, h), (x - .3, h - 1.2)], -.94, "#2C5B45")
    for L in (rect(-.5, .9, 6.0, 6.35), rect(.05, .35, 6.3, 7.2), arc(.2, 7.25, .35, 0, 180, 6)):   # fountain
        p.flat(L, -.93, MAR)
    p.flat(arc(-1.8, 9.0, .4, 0, 324, 9), -1.05, "#FFF6E0")
    T.outside((255, 214, 170), (255, 224, 188))

    T.floor(); T.bays("medal", z=0, yaw=0)
    for n in ("low", "lowg"):
        T.round_room(n)
    for n in ("up", "upg"):
        T.bays(n, ends=True)
    for n in ("side", "sideg"):
        T.sides(n)
    for n in ("front", "frontg"):
        T.put(n, 0, 0, -20)
    for x, y, z, yaw in [(c + s * 4.1, 4.2, 10, 180) for c in BAYS for s in (-1, 1)] + [(s * 3.95, 0, -20, 0) for s in (-1, 1)]:
        T.put("foot", x, y, z, yaw); T.put("shaft", x, y + .52, z, yaw); T.put("cap", x, y + 9.2, z, yaw)
    for x in range(X0 + 4, X1 - 3, 10):
        for z in (-15, -5, 5):
            T.put("coffer", x, 15, z, 0, "#F0ECE4"); T.put("rosette", x, 15, z)
    for x in PARTS:
        T.put("part", x, 0, .5); T.put("partg", x, 0, .5)
    T.bays("mframe"); T.bays("mglass"); T.windows("archwin", GOLD)
    return T


TIERS = (dump, clean, stylish, luxury)
