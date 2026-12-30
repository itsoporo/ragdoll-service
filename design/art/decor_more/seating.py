"""Drawings of the sofas, chairs and poufs. See sheet.py."""
from math import cos, pi, sin

from sheet import turned


def feet(s, c, x, z, h=.45, r=.14, splay=.1):
    s.part("feet")
    for a in (-1, 1):
        for b in (-1, 1):
            s.tube(c, [(a * x, h, b * z), (a * (x + splay), 0, b * (z + splay))], r, r * .6)


def long_wait(s):
    s.part("frame")
    s.box(("velvet_lo", "velvet"), 0, .75, 0, 5.7, .65, 2.4, cut=.2)
    s.box(("velvet_lo", "velvet"), 0, 1.65, -.95, 5.5, 1.9, .6, turned(-8), cut=.25)
    s.part("arms")
    for a in (-1, 1):
        s.box(("velvet_lo", "velvet_hi"), a * 2.8, 1.25, .05, .62, 1.55, 2.5, cut=.45)
    s.part("three seat cushions")
    for i in (-1, 0, 1):
        s.box(("velvet", "velvet_hi"), i * 1.65, 1.3, .2, 1.62, .55, 2.0, cut=.4)
    s.part("three back cushions")
    for i in (-1, 0, 1):
        s.box(("velvet", "velvet_hi"), i * 1.65, 2.2, -.58, 1.6, 1.25, .6, turned(-12), cut=.35)
    s.part("loose cushions")
    s.box(("rose_lo", "rose_hi"), -1.95, 1.98, .05, 1.0, 1.0, .4, turned(-20, 0, 12), cut=.3)
    s.box(("mustard_lo", "mustard"), 1.75, 1.95, .0, .95, .95, .4, turned(-20, 0, -18), cut=.3)
    s.part("throw")
    s.box("cream", 2.8, 2.06, .35, .74, .1, 1.1, cut=.4)
    s.box("cream", 3.13, 1.55, .35, .1, 1.05, 1.1, cut=.3)
    for i in range(5):
        s.box("mustard", 3.13, .98, -.1 + i * .22, .08, .16, .1)
    feet(s, "walnut", 2.5, .9)


def two_of_us(s):
    s.part("base")
    s.slab(("boucle_lo", "boucle"), 0, .72, 0, [(2.15 * cos(a * pi / 12), 1.1 * sin(a * pi / 12)) for a in range(24)], .6, turned(90))
    s.part("channelled back")
    for i in range(11):
        a = pi * (-.06 + 1.12 * i / 10)
        h = 2.55 if 1 < i < 9 else (2.3, 1.9)[i in (0, 10)]
        s.tube(("boucle_lo", "boucle"), [(2.05 * cos(a), .55, -1.0 * sin(a)), (2.12 * cos(a), 1.6, -1.08 * sin(a)), (2.2 * cos(a), h, -1.16 * sin(a))], .36, .33)
    s.part("seat")
    s.slab(("boucle", "white"), 0, 1.25, .12, [(1.85 * cos(a * pi / 12), 1.05 * sin(a * pi / 12)) for a in range(24)], .5, turned(90))
    s.part("round cushion")
    s.ball(("clay", "coral"), .95, 1.95, -.1, 1.0, .95, .5, turned(-15, -20))
    s.part("ball feet")
    for x, z in ((-1.4, .5), (1.4, .5), (-1.3, -.6), (1.3, -.6)):
        s.ball("oak", x, .24, z, .48)


def button_down(s):
    s.part("frame")
    s.box(("oxblood_lo", "oxblood"), 0, .72, .05, 5.5, .6, 2.4, cut=.2)
    s.box(("oxblood_lo", "oxblood"), 0, 1.6, -.85, 5.4, 1.7, .6, cut=.2)
    s.part("rolled back and arms")
    s.tube("oxblood", [(-2.7, 2.4, -.95), (2.7, 2.4, -.95)], .42)
    for a in (-1, 1):
        s.box(("oxblood_lo", "oxblood"), a * 2.65, 1.3, .1, .55, 1.6, 2.3, cut=.2)
        s.tube("oxblood_hi", [(a * 2.75, 2.3, -.9), (a * 2.75, 2.3, 1.25)], .4)
    s.part("seat cushions")
    for i in (-1, 1):
        s.box(("oxblood", "oxblood_hi"), i * 1.18, 1.25, .25, 2.32, .5, 2.0, cut=.35)
    s.part("buttons")
    for j in range(2):
        for i in range(7 - j):
            s.ball("oxblood_lo", -2.1 + .7 * i + .35 * j, 1.75 + .42 * j, -.53, .13)
    s.part("brass studs")
    for a in (-1, 1):
        for k in range(12):
            s.ball("gold", a * 2.75 + .32 * cos(k * pi / 6), 2.3 + .32 * sin(k * pi / 6), 1.26, .08)
    s.part("bun feet")
    for a in (-1, 1):
        for z in (-.8, 1.0):
            s.ball("walnut_lo", a * 2.5, .22, z, .5, .44)


def corner_office(s):
    s.part("base")
    s.box(("denim_lo", "denim"), .1, .65, -1.35, 6.2, .55, 2.2, cut=.2)
    s.box(("denim_lo", "denim"), -1.95, .65, 1.0, 2.2, .55, 2.9, cut=.2)
    s.part("backs and arm")
    s.box(("denim_lo", "denim"), .1, 1.6, -2.2, 6.2, 1.9, .5, turned(-6), cut=.25)
    s.box(("denim_lo", "denim"), -2.95, 1.35, -.9, .5, 1.6, 2.9, cut=.3)
    s.box(("denim_lo", "denim_hi"), 2.95, 1.2, -1.2, .55, 1.4, 2.3, cut=.45)
    s.part("seat cushions")
    s.box(("denim", "denim_hi"), -1.75, 1.15, .45, 2.0, .5, 3.7, cut=.25)
    for x in (.2, 1.85):
        s.box(("denim", "denim_hi"), x, 1.15, -1.0, 1.62, .5, 2.0, cut=.35)
    s.part("back cushions")
    for x in (-1.6, .15, 1.85):
        s.box(("denim", "denim_hi"), x, 1.95, -1.75, 1.6, 1.2, .55, turned(-12), cut=.35)
    s.part("loose cushions")
    s.box(("mustard_lo", "mustard"), -2.2, 1.85, -.95, .95, .95, .4, turned(-15, 35), cut=.3)
    s.box(("boucle_lo", "boucle"), 2.2, 1.8, -1.15, .9, .9, .38, turned(-18, -15, -14), cut=.3)
    s.part("folded blanket")
    s.box(("coral", "coral"), -1.8, 1.47, 1.7, 1.7, .16, .8, cut=.4)
    s.box("cream", -1.8, 1.6, 1.7, 1.6, .12, .72, cut=.4)
    s.part("feet")
    for x, z in ((-2.8, -2.1), (2.9, -2.1), (2.9, -.5), (-2.8, 2.2), (-1.1, 2.2)):
        s.cyl("oak", x, 0, z, .12, .16, .4)


def sink_in(s):
    s.part("round shell")
    s.lathe(("rose_lo", "rose"), 0, .4, 0, [(1.2, 0), (1.42, .15), (1.5, .8), (1.3, .9)])
    for y, r in ((1.35, 1.25), (1.8, 1.27), (2.2, 1.22), (2.5, 1.12)):
        k = 1.08 if y < 2 else .85
        s.tube(("rose_lo", "rose") if y < 2 else "rose_hi", [(r * sin(t * k), y - (.25 if abs(t) > 2 and y > 2 else 0), -r * cos(t * k)) for t in [-2.2 + i * .55 for i in range(9)]], .32, n=3)
    s.part("seat cushion")
    s.ball(("rose", "rose_hi"), 0, 1.32, .15, 2.15, .75, 2.2)
    s.part("small pillow")
    s.ball(("boucle_lo", "boucle"), .25, 1.95, -.45, 1.1, .8, .5, turned(-20, 0, 10))
    feet(s, "oak", .85, .85, .5, .15)


def wing_commander(s):
    s.part("seat")
    s.box(("mustard_lo", "mustard"), 0, 1.1, -.2, 2.3, .6, 1.9, cut=.2)
    s.box(("mustard", "lemon"), 0, 1.5, -.1, 1.75, .45, 1.8, cut=.4)
    s.part("tall back")
    s.box(("mustard_lo", "mustard"), 0, 2.8, -.95, 2.0, 2.9, .5, turned(-8), cut=.3)
    for i in (-.45, 0, .45):
        for y in (2.5, 3.1):
            s.ball("mustard_lo", i, y, -.7 - (y - 2.5) * .12, .12)
    s.part("wings")
    for a in (-1, 1):
        s.box(("mustard_lo", "mustard"), a * 1.08, 3.0, -.6, .32, 1.7, .95, turned(0, a * -14), cut=.45)
    s.part("arms")
    for a in (-1, 1):
        s.box(("mustard_lo", "mustard"), a * 1.15, 1.7, -.15, .36, .95, 1.8, cut=.4)
        s.tube("mustard", [(a * 1.18, 2.15, -.95), (a * 1.18, 2.15, .75)], .24)
    s.part("footstool")
    s.box(("mustard_lo", "mustard"), 0, .75, 1.75, 1.6, .45, .95, cut=.4)
    for a in (-1, 1):
        for z in (1.45, 2.05):
            s.tube("walnut", [(a * .6, .6, z), (a * .68, 0, z)], .1, .06)
    s.part("legs")
    for a in (-1, 1):
        s.tube("walnut", [(a * .95, .9, .55), (a * 1.0, .45, .72), (a * 1.0, 0, .66)], .13, .09)
        s.tube("walnut", [(a * .85, .9, -.9), (a * .95, 0, -1.15)], .12, .07)


def bean_there(s):
    s.part("wide seat")
    s.ball(("clay", "coral"), 0, .72, .2, 2.95, 1.5, 2.6)
    s.part("back it leans on")
    s.ball(("clay", "coral"), 0, 1.4, -.62, 2.35, 2.2, 1.6, turned(-16))
    s.part("a sat in dent")
    s.ball("clay", 0, 1.32, .38, 1.5, .34, 1.2, turned(12))
    s.part("piped seams")
    for a in (-1, 0, 1):
        s.tube("lemon", [(a * .25, 2.42, -.9), (a * .8, 2.05, -.1), (a * 1.0, 1.5, .35), (a * 1.3, .9, 1.0), (a * 1.05, .25, 1.18)] if a else [(0, 2.45, -.9), (0, 2.2, -.1), (0, 1.55, .15)], .04)
    s.part("handle")
    s.tube("lemon", [(-.25, 2.42, -.95), (-.18, 2.72, -1.0), (.18, 2.72, -1.0), (.25, 2.42, -.95)], .07)


def puff_piece(s):
    s.part("knitted pouf")
    for k in range(16):
        a = k * pi / 8
        s.tube(("sage_lo", "sage"), [(.45 * cos(a), .06, .45 * sin(a)), (1.05 * cos(a), .25, 1.05 * sin(a)), (1.12 * cos(a), .6, 1.12 * sin(a)), (.75 * cos(a), .95, .75 * sin(a)), (.12 * cos(a), 1.02, .12 * sin(a))], .2, n=3)
    s.part("curled cat")
    s.tube(("amber", "amber"), [(.6 * cos(t), 1.18, .5 * sin(t)) for t in [.6 + i * .6 for i in range(8)]], .3, .2)
    s.ball(("amber", "lemon"), 0, 1.15, 0, .95, .5, .8)
    s.part("head and ears")
    s.ball("amber", .48, 1.3, .42, .52, .42, .46)
    for a in (-.14, .14):
        s.lathe("amber", .5 + a, 1.45, .38, [(.1, 0), (.01, .2)])
    s.part("tail")
    s.tube(("amber", "cream"), [(-.5, 1.1, .3), (-.3, 1.12, .68), (.15, 1.14, .74), (.5, 1.14, .72)], .12, .08)


def shell_suite(s):
    n = 9
    s.part("scallop back")
    for k in range(n):
        a = pi * (.06 + .88 * k / (n - 1))
        c = (cos(a) * 3.0, 1.5 + sin(a) * 3.2, -.75 - .25 * sin(a))
        s.tube(("rose_lo", "rose_hi"), [(cos(a) * .7, 1.2, -.55), ((c[0] + cos(a) * .7) / 2, (c[1] + 1.2) / 2, -.9), c], .22, .52)
    s.part("gold rim")
    s.tube("gold", [(cos(a) * (3.1 + .12 * (i % 2)), 1.5 + sin(a) * (3.3 + .14 * (i % 2)), -.78 - .25 * sin(a)) for i, a in enumerate([pi * (.0 + 1.0 * i / 18) for i in range(19)])], .1)
    s.part("seat")
    s.box(("rose_lo", "rose"), 0, .85, .1, 5.0, .6, 2.4, cut=.45)
    s.box(("rose", "rose_hi"), 0, 1.3, .2, 4.7, .5, 2.2, cut=.45)
    s.box("gold", 0, .55, .1, 4.9, .12, 2.45, cut=.4)
    s.part("shell arms")
    for a in (-1, 1):
        s.ball(("rose_lo", "rose_hi"), a * 2.55, 1.55, .2, .95, 1.0, 2.1)
        s.ball("gold", a * 2.55, 1.6, 1.22, .42, .42, .2)
    s.part("pearl pillows")
    s.ball(("stone", "white"), -1.3, 2.0, -.05, 1.0)
    s.ball(("blossom", "blossom_hi"), -.45, 1.85, .25, .7)
    s.box(("gold", "lemon"), 1.45, 1.95, -.05, 1.0, .85, .4, turned(-20, -12, -10), cut=.3)
    s.part("pearl feet")
    for x, z in ((-2.0, .95), (2.0, .95), (-2.0, -.75), (2.0, -.75), (0, 1.0)):
        s.ball("white", x, .28, z, .56)
