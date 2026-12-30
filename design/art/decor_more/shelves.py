"""Drawings of the book shelves. See sheet.py."""
from random import Random

from sheet import turned

SPINES = ("cherry", "teal", "mustard", "denim", "plum", "coral", "jade", "rose", "night", "cream")


def row(s, x0, x1, y, z, seed, top=.95, depth=.8):
    """Books side by side from x0 to x1 on y, spines at z."""
    r, x = Random(seed), x0
    while True:
        w, h = r.uniform(.13, .26), r.uniform(.72, 1) * top
        if x + w > x1:
            return x
        s.box(r.choice(SPINES), x + w / 2, y + h / 2, z - depth / 2, w * .94, h, depth, cut=.12)
        s.box("gold", x + w / 2, y + h * .8, z + .005, w * .8, .035, .02)
        x += w


def page_turner(s):
    s.part("arched case")
    for x in (-1.68, 1.68):
        s.box(("walnut", "walnut_hi"), x, 2.9, 0, .2, 5.6, 1.25)
    s.box("walnut_lo", 0, 3, -.55, 3.3, 5.8, .1)
    s.box("walnut", 0, .2, .02, 3.6, .4, 1.36, cut=.2)
    s.part("arch and moulding")
    s.slab(("walnut", "walnut_hi"), 0, 5.7, 0, [(-1.78, 0), (1.78, 0), (1.78, .25), (1.2, .62), (.5, .85), (-.5, .85), (-1.2, .62), (-1.78, .25)], 1.3)
    s.ball("gold", 0, 6.2, .66, .3, .3, .12)
    s.part("shelves")
    for y in (1.65, 2.95, 4.25):
        s.box("walnut_hi", 0, y, .02, 3.2, .14, 1.12)
    s.part("books")
    x = row(s, -1.55, .9, .42, .45, 1)
    s.box("cherry", 1.15, .88, .05, .2, .95, .8, -14)
    row(s, -1.55, -.35, 1.74, .45, 2)
    for i, c in enumerate(("denim", "cream", "coral")):
        s.box(c, .75, 1.85 + i * .2, .05, 1.1 - i * .08, .19, .75)
    row(s, -.6, 1.55, 3.04, .45, 3)
    row(s, -1.55, .3, 4.34, .45, 4)
    s.part("globe, pot and frame")
    s.cyl("brass", -1.08, 3.03, .1, .24, .1, .16)
    s.ball(("denim", "pool"), -1.08, 3.52, .1, .68)
    s.cyl(("clay", "coral"), .95, 4.33, .05, .2, .28, .4)
    for a in range(5):
        s.leaf(("waxy", "lime"), (.95, 4.72, .05), (.6 * (a - 2), 1.1, .3 if a % 2 else -.1), .62, .26, .2)
    s.box("gold", .72, 2.72, .05, .3, .34, .08)


def stack(s, x, y, z, w, h=.17, n=3):
    for i, c in enumerate(("denim", "mustard", "wine", "velvet", "coral")[:n]):
        s.box(c, x, y + (i + .5) * h, z, w - .05 * i, h, w * .66, turned(0, (-5, 8, -2, -12, 3)[i]))
        s.box("paper", x, y + (i + .5) * h, z + .01, w - .08 - .05 * i, h * .65, w * .67, turned(0, (-5, 8, -2, -12, 3)[i]))


def vine(s, x, y, z, lip):
    s.part("potted ivy")
    s.cyl(("clay", "mustard"), x, y, z, .2, .28, .37)
    s.ring("cream", x, y + .36, z, .26, .034, turned(90))
    for i in range(7):
        s.leaf(("pine_lo", "lime"), (x, y + .37, z), (i - 3.1, 2, i % 3 - .7), .57, .25, .33)
    s.tube("jade", [(x, y + .39, z), (x, y + .4, lip - .1), (x, y, lip), (x + .04, y - .58, lip)], .022)
    for i in range(7):
        s.ball(("waxy", "palm_hi"), x + (-1)**i * .09, y + .27 - i * .14, lip, .2, .31, .11, (-1)**i * 32)


def short_story(s):
    s.part("splayed legs")
    for x in (-1.67, 1.67):
        for z in (-.4, .4):
            s.cyl("tan", x, 0, z, .08, .125, .35, 6 * x)
    s.part("birch case")
    s.box("velvet", 0, 1.22, -.56, 3.76, 1.74, .1)
    for x in (-1.84, 1.84):
        s.box("birch", x, 1.22, 0, .16, 1.78, 1.2)
    for y in (.38, 1.23, 2.08):
        s.box(("oak", "birch"), 0, y, 0, 3.54 if y == 1.23 else 4, .14, 1.26)
    s.part("books")
    row(s, -1.74, -.1, .45, .48, 17, .64, .65)
    stack(s, .95, .45, .12, .97)
    stack(s, -1.22, 1.3, .06, .89)
    row(s, -.51, 1.75, 1.3, .48, 3, .67, .64)
    vine(s, -1.43, 2.15, .15, .7)
    s.part("portable radio")
    s.box(("cherry", "coral"), 1.06, 2.47, 0, 1.26, .64, .54, cut=.29)
    s.tube("walnut_lo", [(.72, 2.75, 0), (.75, 2.92, 0), (1.35, 2.92, 0), (1.4, 2.75, 0)], .04)
    s.ball("night", .79, 2.47, .27, .49, .49, .08)
    s.ring("cream", .79, 2.47, .3, .24, .024)
    s.box("paper", 1.33, 2.58, .28, .4, .11, .046)
    for x in (1.22, 1.44):
        s.ball("gold", x, 2.35, .29, .16)


def plot_twist(s):
    s.part("lacquer frame")
    s.box("night", 0, 3.18, -.66, 3.3, 5.95, .15)
    for x in (-1.63, 1.63):
        s.box(("denim_lo", "teal"), x, 3.2, 0, .22, 6.13, 1.45)
    for y in (.15, 6.25):
        s.box("teal", 0, y, 0, 3.6, .3, 1.58)
    for i in range(4):
        k, y = (-1)**i, .83 + 1.38 * i
        s.part("switchback")
        s.box("oak", 0, y, .09, 3.24, .16, 1.32, k * 18)
        s.part("tilted books")
        for j in range(7):
            t, h = -.97 + .235 * j, (1.3 if i < 3 else 1.21) - j * .077
            p = turned(0, 0, k * 18) @ [k * t, .08 + h / 2, 0]
            s.box(SPINES[(j + 3 * i) % 10], p[0], y + p[1], .07, .225, h, 1.03, k * 18)
            q = turned(0, 0, k * 18) @ [k * t, .08 + h * .8, 0]
            s.box("gold", q[0], y + q[1], .59, .22, .055, .02, k * 18)


def ladder_of_letters(s):
    s.part("panel and plinth")
    s.box("pine_lo", 0, 3.65, -.66, 5.2, 6.9, .16)
    s.box("spruce", 0, .28, 0, 5.55, .56, 1.65)
    s.part("cornice")
    for y, w, h, c in ((6.91, 5.28, .47, "spruce"), (7.16, 5.48, .09, "gold"), (7.31, 5.6, .21, "jade")):
        s.box(c, 0, y, 0, w, h, 1.6)
    s.part("pilasters")
    for k in (-1, 1):
        s.box(("spruce", "jade"), k * 2.46, 3.6, 0, .42, 6.3, 1.52)
        s.box("brass", k * 2.46, 3.6, .76, .075, 6.14, .06)
    s.part("four rows")
    for i in range(4):
        y = .56 + i * 1.56
        if i:
            s.box("oak", 0, y - .08, 0, 4.52, .16, 1.44)
        row(s, -2.2 if i != 1 else -.74, 2.24 if i % 2 else .68, y, .61, 10 + i, 1.32, 1)
        if i < 3:
            stack(s, -1.5 if i == 1 else 1.46, y, .09, 1.22, .25, 4 if i < 2 else 3)
    s.part("brass rail")
    s.tube("gold", [(-2.6, 6.59, 1), (2.6, 6.59, 1)], .085)
    for x in (-2.46, 2.46):
        s.box("brass", x, 6.59, .89, .22, .23, .28)
    s.part("rolling ladder")
    for x in (-1.41, -.18):
        s.tube("tan", [(x, .17, 1.51), (x, 6.63, 1)], .101)
        s.ball("brass", x, .18, 1.5, .35, .35, .2)
    for i in range(8):
        s.box("oak", -.795, .76 + i * .77, 1.47 - .061 * i, 1.24, .13, .22)


def book_nook(s):
    s.part("alcove")
    s.box(("cocoa", "tan"), 0, 3.11, -1.17, 6, 5.92, .14)
    s.box(("copper", "oak"), 0, .45, .12, 6.28, .9, 2.78)
    for k in (-1, 1):
        for x in (1.92, 2.95):
            s.box("tan", k * x, 3.19, 0, .18, 4.64, 2.44)
        for i in range(4):
            y = .9 + i * 1.14
            if i:
                s.box("oak", k * 2.43, y - .06, .07, .96, .12, 2.32)
            row(s, 2.44 * k - .4, 2.44 * k + .41, y, 1.09, 20 + i + k, .94)
    s.part("arched canopy")
    s.box("oak", 0, 5.55, 0, 6.14, .2, 2.55)
    roof = [(-3.12, 5.65), (-2.9, 5.98), (-2.3, 6.57), (-1.38, 6.88), (0, 7), (1.38, 6.88), (2.3, 6.57), (2.9, 5.98), (3.12, 5.65)]
    s.slab("cocoa", 0, 0, -.57, roof, 1.48)
    s.tube("oak", [(x, y, 1.21) for x, y in roof], .125)
    s.tube("gold", [(-1.86, 4.04, 1.21), (-1.52, 4.95, 1.21), (0, 5.45, 1.21), (1.52, 4.95, 1.21), (1.86, 4.04, 1.21)], .13)
    s.part("attic books")
    row(s, -1.85, 1.85, 5.65, 1.12, 8, .94)
    s.part("moon window")
    s.ball(("denim", "night"), 0, 3.31, -1.01, 2.47, 2.47, .11)
    s.ring("gold", 0, 3.31, -.93, 1.24, .12)
    s.ball("bulb", -.31, 3.58, -.9, .84, .84, .08)
    s.ball("night", -.14, 3.68, -.85, .7, .7, .08)
    for x, y in ((.65, 3.6), (.14, 4.11), (-.72, 2.98), (.43, 2.7)):
        s.box("cream", x, y, -.9, .14, .14, .06, 45)
    s.part("velvet seat")
    s.box(("velvet_lo", "teal"), 0, 1.19, .28, 3.72, .63, 2.39, cut=.45)
    for k in (-1, 1):
        s.box(("wine", "rose_hi") if k == 1 else ("mustard", "lemon"), k * 1.04, 2, -.36, 1.27, 1.19, .65, k * 17, .25)
        s.ball("brass", k * 1.04, 2, -.02, .13)
    s.part("lanterns")
    for k in (-1, 1):
        s.tube("brass", [(k * 1.39, 5.1, .81), (k * 1.39, 4.27, .81)], .035)
        s.cyl("brass", k * 1.39, 4.31, .81, .3, .08, .2)
        s.glow()
        s.cyl("mustard", k * 1.39, 3.81, .81, .24, .26, .52)
        s.glow(False)
        s.cyl("brass", k * 1.39, 3.69, .81, .17, .29, .13)
    for x in (-2.36, 2.36):
        vine(s, x, 5.65, .82, 1.4)



def cliffhanger(s):
    s.part("floating ledge")
    s.box(("walnut", "oak"), -.2, .79, .48, 3.06, .18, .96)
    s.box("gold", 1.09, 1.29, .5, .12, .85, .61)
    s.part("books")
    row(s, -.67, 1.05, .88, .85, 64, 1.04, .78)
    vine(s, -1.24, .88, .5, 1)
    s.part("rope")
    s.tube("shadow", [(1.07, 1.7, .55), (1.62, 1.02, .55), (1.56, .36, .55)], .025)
    s.part("brass climber")
    s.ball("gold", 1.59, .69, .55, .24, .27, .24)
    s.tube("brass", [(1.58, .57, .55), (1.49, .29, .55)], .12)
    for k in (-1, 1):
        s.tube("gold", [(1.55, .52, .55), (1.42, .59, .55 + k * .13), (1.6, .92 + k * .08, .55)], .048)
        s.tube("gold", [(1.5, .32, .55), (1.31 + k * .1, .2, .55 + k * .09), (1.45 + k * .19, .04, .55 + k * .1)], .06)


def cube_route(s):
    for i in range(6):
        x = (i % 3 - 1) * 1.45
        y = i // 3 * 1.32 + (.36 if x == 0 else 0)
        c = ("teal", "terracotta", "mustard", "mustard", "teal", "terracotta")[i]
        s.part("stacked cubes")
        s.box("walnut_lo", x, y + .645, .04, 1.38, 1.29, .08)
        for k in (-1, 1):
            s.box(c, x + k * .646, y + .65, .52, .13, 1.29, 1.04)
            s.box(c, x, y + .65 + k * .585, .52, 1.29, .13, 1.04)
        s.part("books")
        if i in (0, 4):
            row(s, x - .54, x + .56, y + .13, .89, 6 + i, .94)
        if i == 2:
            stack(s, x, y + .13, .51, .98, .18, 4)
    s.part("camera")
    s.box("ink", 0, .81, .44, .91, .62, .54)
    s.box("birch", 0, 1.02, .45, .91, .17, .55)
    s.box("slate", .12, 1.16, .46, .34, .19, .45)
    s.cyl("slate", .1, .79, .68, .25, .24, .23, turned(90))
    s.ring("gold", .1, .79, .9, .21, .03)
    s.ball("night", .1, .79, .92, .37, .37, .09)
    s.part("porcelain vase")
    s.lathe(("wine", "rose_hi"), -1.45, 1.45, .51, [(.21, 0), (.34, .24), (.35, .39), (.12, .67), (.19, .86)])
    s.part("sitting cat")
    s.ball("night", 1.38, 1.77, .5, .57, .64, .54)
    s.ball("night", 1.46, 2.12, .58, .48, .41, .49)
    for x in (1.3, 1.62):
        s.cyl("night", x, 2.2, .61, .12, .01, .24)
    s.tube("night", [(1.54, 1.55, .47), (1.84, 1.55, .53), (1.84, 1.96, .57), (1.78, 1.87, .59)], .07)
    s.ring("gold", 1.45, 1.98, .57, .2, .032, turned(90))


def overdue(s):
    s.part("five novels")
    stack(s, 0, 0, 0, 1.62, .18, 5)
    s.part("ribbon")
    s.slab("cherry", .34, .28, .615, [(-.04, .18), (.09, .18), (.035, -.18), (-.025, -.14), (-.095, -.18)], .024)
    s.part("round glasses")
    for x in (-.41, .034):
        s.ring("ink", x, .94, .283, .192, .023, turned(90))
        s.tube("brass", [(x * 1.85 + .16, .94, .27), (x * 1.85 + .16, .92, -.29), (x * 1.78 + .16, .93, -.36)], .021)
    s.box("gold", -.19, .94, .28, .13, .04, .04)
    s.part("coffee")
    s.cyl(("velvet", "mint"), .38, .9, -.16, .19, .244, .46)
    s.ring("teal", .62, 1.16, -.16, .13, .04)
    s.cyl("walnut", .38, 1.35, -.16, .19, .19, .012)
    s.part("steam")
    for x in (.31, .44):
        s.tube("paper", [(x, 1.36, -.16), (x + .04, 1.5, -.16), (x - .02, 1.66, -.16)], .026, .01)
