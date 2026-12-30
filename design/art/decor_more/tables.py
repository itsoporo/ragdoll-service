"""Drawings of the tables. See sheet.py."""
from math import cos, pi, sin

from sheet import turned


def mug(s, c, x, y, z, r=.17, h=.34):
    s.cyl(c, x, y, z, r * .85, r, h)
    s.cyl("walnut_lo", x, y + h - .03, z, r * .8, r * .8, .04)
    s.ring(c, x + r * 1.15, y + h * .5, z, r * .5, .035)


def slow_coffee(s):
    s.part("top")
    s.box(("walnut", "walnut_hi"), 0, 1.4, 0, 3.8, .22, 2.1, cut=.5)
    s.part("shelf")
    s.box("walnut", 0, .55, 0, 3.0, .12, 1.5, cut=.5)
    s.part("splayed legs")
    for a in (-1, 1):
        for b in (-1, 1):
            s.tube(("walnut_lo", "walnut"), [(a * 1.35, 1.35, b * .7), (a * 1.6, 0, b * .88)], .14, .08)
    s.part("magazines")
    for i, c in enumerate(("coral", "teal", "cream")):
        s.box(c, -.4 + i * .05, .65 + i * .07, .1, 1.1, .06, .8, turned(0, 8 * i - 6))
    s.part("mug and biscuits")
    mug(s, "teal", .85, 1.51, .25)
    s.cyl("cream", -.75, 1.51, .1, .3, .46, .08)
    for k in range(4):
        s.cyl("oak", -.75 + .17 * cos(k * 1.6), 1.57 + .05 * (k > 2), .1 + .17 * sin(k * 1.6), .15, .15, .06)
    s.part("open book")
    for a in (-1, 1):
        s.box("paper", .25 + a * .2, 1.56, -.45, .42, .06, .6, turned(0, 0, a * 7))


def stump_speech(s):
    s.part("stump")
    s.lathe(("bark_lo", "bark"), 0, 0, 0, [(1.0, 0), (.8, .25), (.72, .8), (.76, 1.6), (.72, 1.75)])
    for k in range(5):
        a = k * 1.26 + .3
        s.tube("bark_lo", [(.6 * cos(a), .4, .6 * sin(a)), (.98 * cos(a), .08, .98 * sin(a))], .22, .1)
    s.part("ringed top")
    s.cyl("birch", 0, 1.72, 0, .7, .7, .07)
    for r in (.55, .36, .16):
        s.ring("bark_hi", 0, 1.79, 0, r, .018, turned(90))
    s.part("branch stub")
    s.tube("bark", [(.6, 1.2, .2), (.95, 1.42, .3)], .15, .12)
    s.ball("birch", .97, 1.43, .31, .2)
    s.part("mushrooms")
    for x, z, k in ((.55, .75, 1), (.25, .9, .7), (.78, .5, .6)):
        s.cyl("cream", x, .1, z, .07 * k, .06 * k, .3 * k)
        s.lathe(("coral", "cherry"), x, .1 + .27 * k, z, [(.2 * k, 0), (.17 * k, .09 * k), (.02, .16 * k)])
    s.part("tea cup and leaf")
    mug(s, "white", -.2, 1.79, .1, .16, .28)
    s.leaf(("leaf", "lime"), (.2, 1.82, -.2), (1, .1, .4), .5, .24, .1)


def side_hustle(s):
    s.part("two brass tiers")
    for y in (.7, 1.85):
        s.cyl("brass", 0, y, 0, 1.0, 1.0, .1)
        s.ring("gold", 0, y + .12, 0, .98, .05, turned(90))
        s.cyl("cream", 0, y + .08, 0, .92, .92, .04)
    s.part("three legs")
    for k in range(3):
        a = k * 2 * pi / 3 + pi / 2
        s.tube("gold", [(.96 * cos(a), 1.95, .96 * sin(a)), (.96 * cos(a), .1, .96 * sin(a))], .055)
        s.ball("gold", .96 * cos(a), .09, .96 * sin(a), .18)
    s.part("lamp")
    s.lathe(("jade", "mint"), -.25, 1.97, -.2, [(.2, 0), (.3, .18), (.26, .4), (.08, .55), (.05, .68)])
    s.glow()
    s.lathe(("amber", "bulb"), -.25, 2.62, -.2, [(.52, 0), (.3, .62), (.05, .64)])
    s.glow(False)
    s.part("glass, book, plant")
    s.cyl("pool", .42, 1.97, .35, .1, .14, .32)
    s.box("plum", .1, .87, .25, .85, .14, .6, turned(0, 20))
    s.box("mustard", .1, 1.0, .25, .75, .12, .55, turned(0, 8))


def your_move(s):
    s.part("board")
    s.box("walnut_lo", 0, 2.0, 0, 2.7, .16, 2.7, cut=.1)
    s.box("walnut_hi", 0, 2.1, 0, 2.5, .08, 2.5, cut=.05)
    s.part("squares")
    for i in range(6):
        for j in range(6):
            s.box("cream" if (i + j) % 2 else "walnut", -.95 + i * .38, 2.16, -.95 + j * .38, .38, .04, .38, cut=.01)
    s.part("turned pedestal")
    s.lathe(("walnut_lo", "walnut_hi"), 0, .35, 0, [(.45, 0), (.3, .12), (.16, .35), (.3, .75), (.2, 1.05), (.18, 1.3), (.5, 1.6)])
    s.part("three feet")
    for k in range(3):
        a = k * 2 * pi / 3 + pi / 2
        s.tube("walnut", [(.2 * cos(a), .55, .2 * sin(a)), (.7 * cos(a), .4, .7 * sin(a)), (1.05 * cos(a), .1, 1.05 * sin(a))], .15, .1)
    s.part("the pieces in play")
    for i, j, c, h in ((0, 0, "ink", .45), (2, 0, "ink", .75), (3, 1, "ink", .4), (5, 0, "ink", .55), (1, 3, "ink", .4), (4, 4, "white", .4), (2, 5, "white", .75), (0, 4, "white", .4), (5, 5, "white", .55), (3, 3, "white", .5)):
        x, z = -.95 + i * .38, -.95 + j * .38
        s.lathe(c, x, 2.18, z, [(.13, 0), (.12, .06), (.05, .14), (.05, h * .6), (.09, h * .66), (.03, h * .72)])
        s.ball(c, x, 2.18 + h * .85, z, .17)
    s.part("two taken")
    s.lathe("ink", 1.15, 2.14, .9, [(.1, 0), (.04, .1), (.04, .25)])
    s.ball("ink", 1.15, 2.45, .9, .15)


def tea_for_two(s):
    s.part("table")
    s.cyl("cream", 0, 2.0, 0, 1.05, 1.05, .12)
    s.lathe("ink", 0, 0, 0, [(.62, 0), (.55, .08), (.12, .2), (.08, 1.0), (.12, 1.9), (.4, 2.0)])
    s.part("cloth")
    s.slab(("cherry", "coral"), 0, 2.13, 0, [(1.0 * cos(k * pi / 2 + pi / 4), 1.0 * sin(k * pi / 2 + pi / 4)) for k in range(4)], .04, turned(90))
    s.part("teapot")
    s.ball(("teal", "mint"), 0, 2.45, 0, .62, .52, .62)
    s.ball("gold", 0, 2.75, 0, .14)
    s.tube("teal", [(.25, 2.4, 0), (.45, 2.5, 0), (.52, 2.68, 0)], .08, .045)
    s.ring("teal", -.36, 2.48, 0, .15, .04)
    s.part("cups and cake")
    for a in (-1, 1):
        s.cyl("white", a * .55, 2.16, .42 * a, .17, .2, .04)
        mug(s, "white", a * .55, 2.2, .42 * a, .13, .2)
    s.cyl("pink", .35, 2.16, -.5, .2, .2, .22)
    s.ball("cherry", .35, 2.42, -.5, .12)
    s.part("two stools")
    for a in (-1, 1):
        s.cyl(("cherry", "coral"), a * 1.75, 1.2, .1, .5, .52, .28)
        s.ring("gold", a * 1.75, 1.22, .1, .5, .05, turned(90))
        for k in range(4):
            t = k * pi / 2 + pi / 4
            s.tube("ink", [(a * 1.75 + .3 * cos(t), 1.22, .1 + .3 * sin(t)), (a * 1.75 + .45 * cos(t), 0, .1 + .45 * sin(t))], .05)
        s.ring("ink", a * 1.75, .5, .1, .4, .035, turned(90))
