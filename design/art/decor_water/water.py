"""Drawings of the water pieces. See decor_more/sheet.py. FALLS = where the water runs (client/DecorLife has the same numbers, x and z turned)."""
from math import cos, pi, sin

from sheet import turned


def oval(rx, rz, n=28):
    return [(rx * cos(2 * pi * i / n), rz * sin(2 * pi * i / n)) for i in range(n)]


def trickle_down(s):
    flat = turned(90)
    s.part("glazed tray")
    s.slab("night", 0, .12, 0, oval(.95, .7), .24, flat)
    s.slab(("night", "blue"), 0, .24, 0, oval(1.06, .8), .2, flat)
    s.slab("gold", 0, .36, 0, oval(1.09, .83), .06, flat)
    s.part("pool")
    s.slab("pool", 0, .385, 0, oval(.98, .72), .03, flat)
    s.part("three rock steps")
    for c, x, y, z, w, h, d in (("slate", -.25, .95, -.32, 1.15, 1.75, .7), ("stone_lo", .1, .72, -.05, 1.0, .85, .7), ("stone_lo", -.15, .48, .2, .95, .42, .6),
                                ("slate", .5, .6, -.25, .6, 1.0, .6), ("slate", -.68, .55, -.1, .5, .7, .55), ("stone", .62, .42, .2, .3, .24, .3)):
        s.ball((c, "stone"), x, y, z, w, h, d)
    s.part("ledge pools")
    for x, y, z, rx, rz in ((-.2, 1.72, -.2, .28, .2), (.08, 1.14, .1, .34, .22), (-.12, .69, .32, .36, .2)):
        s.slab("pool", x, y, z, oval(rx, rz), .04, flat)
    s.part("three falls")
    for x, y0, y1, z, w in ((-.18, 1.72, 1.15, .04, .32), (.08, 1.14, .7, .34, .42), (-.12, .69, .4, .54, .5)):
        s.box(("white", "pool"), x, (y0 + y1) / 2, z, w, y0 - y1, .05)
        s.ball("white", x, y1, z + .03, w * 1.1, .07, .16)
    s.part("moss")
    for x, y, z, w in ((-.62, .92, -.02, .4), (.62, 1.05, -.2, .42), (-.5, 1.62, -.3, .36), (.42, .46, .42, .3)):
        s.ball("moss", x, y, z, w, w * .45, w * .8)
    s.part("bonsai pine")
    s.tube(("bark_lo", "bark"), [(.52, 1.05, -.22), (.66, 1.4, -.2), (.5, 1.75, -.2)], .07, .04)
    for x, y, w in ((.72, 1.55, .55), (.42, 1.95, .7)):
        s.ball(("pine_lo", "pine_hi"), x, y, -.2, w, .3, w * .85)
    s.part("rubber duck")
    s.ball("lemon", .55, .45, .42, .3, .2, .22)
    s.ball("lemon", .64, .6, .42, .17)
    s.ball("clay", .74, .59, .42, .1, .04, .08)


def slow_rinse(s):
    s.part("walnut trough")
    s.box(("walnut_lo", "walnut"), 0, .5, 0, 4.4, .9, 1.7)
    s.box("gold", 0, .92, 0, 4.46, .1, 1.76)
    s.box("shadow", 0, .06, 0, 4.1, .12, 1.5)
    s.part("pool")
    s.box("pool", 0, .93, .1, 4.0, .12, 1.3)
    s.part("river stones")
    for i in range(9):
        s.ball(("stone_lo", "stone") if i % 2 else ("slate", "stone_lo"), -1.8 + i * .45, 1.0, .55 + .12 * sin(i * 2.3), .42, .22, .32)
    s.part("slate face")
    for i in range(6):
        s.box(("charcoal", "slate"), 0, 1.4 + i * .82, -.32 + .03 * (i % 2), 3.7, .8, .5, cut=.03)
    s.part("walnut posts")
    for a in (-1, 1):
        s.box(("walnut_lo", "walnut_hi"), a * 2.0, 3.7, -.25, .34, 5.6, .7)
    s.part("header")
    s.box(("walnut", "walnut_hi"), 0, 6.45, -.12, 4.4, .6, 1.1)
    s.box("gold", 0, 6.13, .05, 3.6, .1, .9)
    s.part("brass shower rail")
    s.tube("gold", [(-1.75, 5.98, .3), (1.75, 5.98, .3)], .08, n=1)
    for i in range(5):
        s.cyl("gold", -1.3 + i * .65, 5.8, .3, .17, .08, .16)
    s.part("water sheet")
    s.box(("pool", "white"), 0, 3.4, .06, 3.1, 4.8, .05, cut=.01)
    s.ball("white", 0, 1.0, .2, 3.1, .12, .3)
    s.part("reeds")
    for a in (-1, 1):
        for k in range(6):
            s.leaf(("palm_lo", "palm_hi"), (a * (1.78 + .04 * k), .95, .4 - .1 * k), (a * (.02 + .01 * k), 1, .06 - .03 * k), 1.5 + .35 * (k % 3), .2, .06)


def fish(s, c, fin, a, y, r=1.2, k=1.0):
    """Swims along its circle, nose first, seen from above against the clock."""
    x, z = r * cos(a), r * sin(a)
    t = turned(0, -a * 180 / pi - 90)
    s.ball((fin, c), x, y, z, .62 * k, .4 * k, .24 * k, t)
    tx, tz = -sin(a), cos(a)
    for h in (.12, -.12):
        s.ball(fin, x - tx * .36 * k, y + h * k, z - tz * .36 * k, .3 * k, .16 * k, .06, turned(0, -a * 180 / pi - 90) @ turned(0, 0, -35 if h > 0 else 35))
    for e in (-1, 1):
        s.ball("white", x + tx * .19 * k + cos(a) * e * .09 * k, y + .05 * k, z + tz * .19 * k + sin(a) * e * .09 * k, .11 * k)
        s.ball("ink", x + tx * .21 * k + cos(a) * e * .125 * k, y + .05 * k, z + tz * .21 * k + sin(a) * e * .125 * k, .06 * k)


def round_trip(s):
    s.part("walnut drum")
    s.lathe(("walnut_lo", "walnut"), 0, 0, 0, [(1.5, 0), (1.62, .12), (1.62, .3), (1.5, .4), (1.5, 1.25), (1.68, 1.35), (1.68, 1.5)])
    s.part("brass rings and ribs")
    for y in (.34, 1.52, 5.12):
        s.ring("gold", 0, y, 0, 1.62, .06, turned(90))
    for i in range(6):
        a = i * pi / 3 + pi / 6
        s.box("gold", 1.62 * cos(a), .82, 1.62 * sin(a) * .95, .1, .8, .1)
    for i in range(4):
        a = i * pi / 2 + pi / 4
        s.tube("gold", [(1.6 * cos(a), 1.5, 1.6 * sin(a)), (1.6 * cos(a), 5.12, 1.6 * sin(a))], .045, n=1)
    s.part("sand")
    s.cyl("birch", 0, 1.5, 0, 1.54, 1.5, .14)
    s.part("deep water core")
    s.cyl(("night", "pool"), 0, 1.6, 0, .8, .8, 3.5)
    s.part("reef")
    for i in range(7):
        a = i * .9
        c = ("coral", "pink", "lilac", "clay")[i % 4]
        for k in (-1, 0, 1):
            s.tube(c, [(.86 * cos(a), 1.6, .86 * sin(a)), (.95 * cos(a + k * .16), 1.95 + .2 * (k == 0), .95 * sin(a + k * .16)), (.98 * cos(a + k * .24), 2.15 + .3 * (k == 0), .98 * sin(a + k * .24))], .08, .05)
    for i in range(6):
        a = i * 1.05 + .5
        s.leaf(("jade", "lime"), (.95 * cos(a), 1.6, .95 * sin(a)), (cos(a) * .12, 1, sin(a) * .12), 1.3 + .3 * (i % 2), .22, .06)
    s.part("five fish")
    for i, (c, f, y, k) in enumerate((("clay", "lemon", 3.0, 1.1), ("lemon", "amber", 3.9, .85), ("lilac", "iris", 2.65, .8), ("mint", "teal", 4.4, .95), ("pink", "cherry", 3.45, .9))):
        fish(s, c, f, i * 2 * pi / 5 + 1.2, y, 1.22, k)
    s.part("lid and shell")
    s.lathe(("walnut", "walnut_hi"), 0, 5.1, 0, [(1.66, 0), (1.66, .3), (1.3, .5), (.5, .58)])
    for k in range(-3, 4):
        s.ball(("rose", "rose_hi"), .3 * sin(k * .42), 5.75 + .22 * cos(k * .42), 0, .2, .75, .2, -k * 24)
    s.ball("gold", 0, 5.62, .05, .5, .2, .3)
