"""Drawings of the trees: palms, bonsai and indoor trees. See sheet.py."""
from math import cos, pi, sin

from sheet import turned

FROND = ((0, .1), (.12, .5), (.35, 1), (.7, .8), (1, 0))


def planter(s, body, rim, r=1.0, h=1.4, y=0):
    s.part("pot")
    s.lathe(body, 0, y, 0, [(r * .6, 0), (r * .72, .08), (r * .98, h * .55), (r * .95, h * .88)])
    s.ring(rim, 0, y + h * .92, 0, r * .95, .11, turned(90))
    s.part("soil")
    s.cyl("soil", 0, y + h * .8, 0, r * .88, r * .88, .1)


def coconut_shy(s):
    planter(s, ("velvet", "teal"), "gold", 1.05, 1.5)
    s.part("trunk")
    trunk = [(0, 1.2, 0), (-.55, 2.2, 0), (-.7, 3.4, 0), (-.35, 4.7, 0), (.2, 5.75, 0)]
    s.tube("bark", trunk, .36, .2)
    for i in range(9):          # the scars old fronds leave
        t = i / 8
        x = -.02 - 1.25 * sin(pi * min(t * .95, 1)) * .56 + .22 * t
        s.ring("bark_hi", x, 1.75 + t * 3.8, 0, .33 - .13 * t, .05, turned(90))
    s.part("crown of ten fronds")
    for i in range(10):
        a = i * 2 * pi / 10 + .2
        up = .75 if i % 2 else .3
        s.leaf(("palm_lo", "palm_hi" if i % 2 else "palm"), (.2, 5.8, 0), (cos(a), up, sin(a)), 2.75, .95, .62 if i % 2 else .55, FROND, -.35)
    s.part("three nuts")
    for a in (.4, 2.4, 4.4):
        s.ball(("walnut_lo", "bark"), .2 + .33 * cos(a), 5.5, .33 * sin(a), .46, .52, .46)


def little_wave(s):
    s.part("tray")
    s.box(("night", "blue"), 0, .22, 0, 1.75, .3, 1.15, cut=.3)
    s.box("blue", 0, .38, 0, 1.9, .1, 1.3, cut=.4)
    for x in (-.65, .65):
        s.box("night", x, .05, 0, .3, .1, .9)
    s.part("moss and stone")
    s.ball("moss", -.1, .4, 0, 1.6, .22, 1.0)
    s.ball("stone", .55, .5, .22, .36, .26, .3)
    s.part("S trunk")
    s.tube(("bark"), [(-.25, .4, 0), (.02, .62, .05), (.2, .85, 0), (-.02, 1.08, 0), (-.12, 1.35, 0)], .15, .06)
    s.tube("bark", [(.18, .84, 0), (.4, .92, .08), (.6, .98, .1)], .06, .035)
    s.tube("bark", [(0, 1.05, 0), (-.3, 1.08, -.05), (-.55, 1.12, -.05)], .055, .03)
    s.part("three pads")
    for x, y, z, w in ((.62, 1.06, .1, .8), (-.6, 1.2, -.05, .72), (-.08, 1.5, 0, .95)):
        s.ball(("pine_lo", "pine"), x, y, z, w, w * .42, w * .8)
        for k in range(7):
            a = k * .9
            s.ball("pine_hi", x + cos(a) * w * .27, y + w * .12, z + sin(a) * w * .22, w * .3, w * .22, w * .3)


def spoke(a, h, r):
    return (r * cos(a), h, r * sin(a))


def plume(s, p, a, up, length, fall, w, pairs=6):
    def at(t):
        return (p[0] + cos(a)*length*t*cos(up), p[1] + length*t*(sin(up)-fall*t), p[2] + sin(a)*length*t*cos(up))
    s.tube("palm_hi", [at(t/4) for t in range(5)], .025, .008, n=2, sides=5)
    for j in range(pairs):
        t = .15 + .8*j/(pairs-1)
        for k in (-1, 1):
            s.leaf(("palm_lo", "palm_hi"), at(t), spoke(a+k*(1.1-.6*t), sin(up)-2*fall*t, 1),
                   length*(.25+.18*sin(pi*t)), w, .22, FROND, -.35)


def parlour_palm(s):
    s.part("willow basket")
    s.lathe(("basket_lo", "basket"), 0, 0, 0, [(.65, 0), (.84, .25), (.93, .8), (.86, 1.22)])
    for i, r in enumerate((.8, .86, .91, .93, .94, .92, .9)):
        s.ring(("basket", "birch", "basket_lo")[i%3], 0, .22+i*.145, 0, r, .052, turned(90))
    s.cyl("soil", 0, 1.1, 0, .84, .84, .1)
    for i, (a, h, reach) in enumerate(((.12, 3.93, .76), (1.7, 2.95, .64), (3.25, 3.48, .86), (4.7, 4.43, .48), (2.5, 4.99, .23))):
        s.part("five canes")
        p = spoke(a, h, reach)
        s.tube(("olive_lo", "palm_hi"), [spoke(a, 1.14, reach/2), p], .09, .055)
        s.part("soft sprays")
        for j in range(3):
            plume(s, p, a+j*2.1, (.62, 1.16, .37)[j], 1.24 if i < 3 else 1.61, .51, .18)


def fan_club(s):
    planter(s, ("clay", "coral"), "cream", .92, 1.24)
    s.part("shaggy trunk")
    s.tube(("walnut", "basket_lo"), [(0, 1, 0), (-.15, 2.3, 0), (0, 3, 0)], .35, .24)
    for i in range(20):
        s.leaf(("bark", "straw"), (0, 3, 0), spoke(i*2.4, -.55, .7), .68+.12*sin(i), .24, .47)
    s.part("fan stems")
    for i in range(9):
        a, r, h = i*2.4+.22, 1.14-i*.103, 3.05+.145*i
        p = spoke(a, h, r)
        s.tube("olive", [(0, 2.85, 0), spoke(a, h*.5+1.55, r*.5), p], .06, .036)
        s.part("pleated fans")
        for j in range(-4, 5):
            b, up = j*.315, .56+.112*i
            way = (cos(a)*cos(up)*cos(b)-sin(a)*sin(b), sin(up)*cos(b), sin(a)*cos(up)*cos(b)+cos(a)*sin(b))
            s.leaf(("jade" if i < 5 else "palm", "lime" if i > 4 else "palm_hi"), p, way, 1.07-.012*j*j, .32, .09, ((0, 0), (.74, 1), (1, 0)), -.45)
        s.part("fan stems")


def banana_split(s):
    planter(s, ("night", "denim"), "pool", 1.02, 1.48)
    s.part("false trunk")
    for i in range(5):
        s.tube(("olive_lo", "rib"), [spoke(i*2.4, 1.2, .22), spoke(i*2.4, 2.6, .13), (0, 4.15, 0)], .18, .12)
    for i in range(7):
        a, h, up = i*2.4+.2, 3.6+.19*i, .36+.15*i
        p = spoke(a, h, .36)
        s.tube("rib", [(0, h-.58, 0), p], .13, .06)
        s.part("torn paddles")
        shape = ((0, 0), (.18, .8), (.49, 1), (.52, .4 if i in (0, 3) else 1), (.54, 1), (.82, .86), (.97, .42), (1, 0))
        s.leaf(("waxy_lo", "palm_hi" if i > 3 else "palm"), p, spoke(a, sin(up), cos(up)), 2.25+.1*i, 1.15, .57-.048*i, shape)
        s.part("false trunk")
    s.part("new leaf")
    s.tube(("palm", "lime"), [(0, 4, 0), (0, 5.4, 0), (.16, 6.46, 0)], .17, .055)
    s.part("green bananas")
    s.tube("olive", [(0, 4, 0), (.46, 3.8, .55), (.46, 3, .55)], .075)
    for i in range(10):
        h = 3.17+.24*(i%2)
        a = 1.257*(i//2)
        s.tube(("moss", "lime"), [(.46, h, .55), (.46+.24*cos(a), h+.03, .55+.24*sin(a)), (.46+.36*cos(a), h+.24, .55+.36*sin(a))], .11, .065)


def stand(s, r, h):
    s.part("wood cradle")
    for a in (.72, 2.42, 3.86, 5.56):
        s.tube("walnut_hi", [spoke(a, .035, r*1.08), spoke(a, h+.24, r*.95)], .072)
    s.cyl("walnut", 0, h-.08, 0, r, r, .12)


def fiddle_figgy(s):
    stand(s, .8, .48)
    planter(s, ("boucle_lo", "white"), "cream", .84, 1.36, .48)
    s.part("leader")
    s.tube("bark", [(0, 1.55, 0), (.06, 3.1, 0), (-.08, 4.5, 0), (0, 5.72, 0)], .11, .045)
    s.part("fiddle leaves")
    for i in range(18):
        a, h = i*2.4+.7, 2.45+.19*i
        p = spoke(a, h+.12, .27)
        s.tube("olive", [(0, h, 0), p], .036)
        s.leaf(("waxy_lo", "waxy_hi" if i < 14 else "lime"), p, spoke(a, .08+.052*i+.21*sin(i*1.4), 1), 1.38-.02*i, 1.06-.011*i,
               .66-.025*i, ((0, 0), (.1, .6), (.36, .48), (.68, 1), (.88, .88), (1, 0)), -.28)


def olive_branch(s):
    planter(s, ("copper", "terracotta_hi"), "terracotta", 1.05, 1.45)
    s.part("hollow trunk")
    s.tube(("walnut", "ash_lo"), [(0, 1.2, 0), (.35, 2.2, .05), (-.24, 3.15, 0), (.15, 4.18, -.04), (-.32, 5.63, 0)], .37, .1)
    s.tube("ash_lo", [(-.19, 3.1, 0), (.6, 3.59, .03), (.97, 4.4, -.06), (1.15, 5.33, -.3)], .18, .05)
    s.ball("shadow", .21, 2.52, .31, .22, .54, .09, 28)
    for i, p in enumerate(((-1.13, 3.9, .28), (.96, 4.25, .68), (.12, 4.9, -1), (-.75, 4.88, 1), (1.15, 5.33, -.3), (-1.2, 5.34, -.65), (-.27, 5.87, .24))):
        x, h, z = p
        s.part("branches")
        s.tube("ash_lo", [[(-.2, 3, 0), (.52, 3.5, 0), (.12, 4, 0), (.1, 3.9, 0), (.97, 4.4, -.06), (.08, 4.32, -.04), (-.23, 5.36, 0)][i], (x*.74, h-.64, z*.74), p], .12, .04)
        s.part("silver leaves")
        for j in range(25):
            s.leaf(("olive_lo", "olive_hi"), (x+.16*cos(j*2.4), h+.17*sin(j*2.4), z+.13*sin(j)), spoke(j*2.4+i, .7+1.02*cos(j*1.73), 1), .85, .27, .19)
        s.part("fruit")
        for j in range(2):
            s.ball("plum_lo", x+.23*j, h-.12*j, z+.33, .15, .2, .15)


def money_twist(s):
    planter(s, ("burgundy", "cherry"), "gold", .82, 1.13)
    s.part("plait")
    for i in range(3):
        s.tube(("bark", "basket"), [(.18*cos(a+i*2.094), .9+.16*j, .108*sin(2*a+4.189*i)) for j, a in enumerate(k*.55 for k in range(18))], .135, .092)
    for i in range(11):
        a, h = i*2.4, 2.86+i*.15
        p = spoke(a, h+.16, .59-.029*i)
        s.part("stalks")
        s.tube("olive", [(0, min(h, 3.51), 0), p], .043)
        s.part("five fingers")
        for j in range(-2, 3):
            s.leaf(("jade", "lime" if i > 5 else "palm_hi"), p, spoke(a+j*.73, .18+.04*i, 1), .87-.06*abs(j), .32, .43)


def cloud(s, x, y, z, w, d, bloom=False):
    c = ("blossom_lo", "blossom", "blossom_hi") if bloom else ("spruce", "jade", "pine_hi")
    s.ball(c[:2], x, y, z, w, w*(.52 if bloom else .33), d)
    for k in range(7):
        a = k*.897
        s.ball((c[1], c[2]), x+w*.29*cos(a), y+w*(.13+.025*sin(2*a)), z+d*.28*sin(a), w*.41, w*(.34 if bloom else .16), d*.4)


def leaning_in(s):
    s.part("glazed vase")
    s.lathe(("plum_lo", "lilac"), -.48, 0, 0, [(.34, 0), (.32, .16), (.46, .94), (.44, 1.13)])
    s.ring("gold", -.48, 1.12, 0, .45, .04, turned(90))
    s.ball("moss", -.48, 1.13, 0, .86, .18, .86)
    s.part("waterfall trunk")
    s.tube("bark", [(-.58, 1.1, 0), (-.4, 1.49, -.04), (-.05, 1.45, 0), (.29, 1.15, .05), (.38, .82, 0), (.79, .53, 0)], .14, .045)
    for p, q in (((-.39, 1.42, 0), (-.61, 1.8, -.09, .93, .8)), ((-.04, 1.45, 0), (.27, 1.57, -.39, .71, .73)),
                 ((.28, 1.2, .05), (.21, 1.23, .44, .7, .65)), ((.38, .86, 0), (.69, .97, -.28, .77, .64)), ((.69, .6, 0), (.88, .54, .2, .63, .6))):
        s.part("branches")
        s.tube("bark", [p, q[:3]], .06, .03)
        s.part("stepping pads")
        cloud(s, *q)


def cloud_nine(s):
    s.part("carved stand")
    for x in (-1.48, 1.48):
        for z in (-.88, .88):
            s.tube("walnut", [(x, 0, z), (x*1.08, .3, z), (x*.9, .61, z)], .14)
    s.box(("walnut_lo", "walnut_hi"), 0, .62, 0, 3.94, .24, 2.68, cut=.25)
    s.part("celadon and gravel")
    s.ball(("velvet_lo", "teal"), 0, 1, 0, 4.08, .84, 2.85)
    s.ball("birch", 0, 1.25, 0, 3.8, .39, 2.7)
    s.part("windswept trunk")
    s.tube(("walnut_lo", "bark_hi"), [(-.88, 1.28, 0), (-.6, 1.93, 0), (.55, 2.6, .18), (.75, 3.25, 0), (-.35, 4.08, -.1), (.13, 5.14, 0)], .43, .13)
    pads = [(-1.65, 2.54, .44, 1.64, 1.37), (1.64, 2.95, .54, 1.68, 1.46), (.22, 3.35, -1, 1.72, 1.44),
            (-.54, 3.33, 1.07, 1.44, 1.29), (1.5, 3.97, -.54, 1.49, 1.34), (-1.48, 4.02, -.32, 1.7, 1.5),
            (.84, 4.47, .73, 1.29, 1.23), (-.7, 4.73, -.7, 1.31, 1.08), (.08, 5.23, 0, 1.94, 1.68)]
    for (x, y), q in zip(((-.62, 1.92), (.5, 2.6), (.62, 2.72), (.71, 3.01), (.68, 3.25), (-.16, 3.8), (-.08, 3.96), (-.33, 4.1), (0, 4.78)), pads):
        s.part("branches")
        s.tube("bark", [(x, y, 0), (q[0]*.85, q[1]-.36, q[2]*.66), q[:3]], .12, .07)
        s.part("nine clouds")
        cloud(s, *q)


def blossom_hour(s):
    s.part("ink and gold basin")
    s.lathe(("night", "denim"), 0, 0, 0, [(1.73, 0), (2.08, .18), (2.39, .77)])
    s.ring("gold", 0, .73, 0, 2.32, .075, turned(90))
    s.ball(("teal", "pool"), 0, .76, 0, 4.62, .15, 4.62)
    s.part("moss island")
    s.ball(("spruce", "moss"), -.37, .9, -.42, 3.69, .98, 3.45)
    s.ball("moss", 1.6, .86, .83, 1.13, .55, 1.06)
    s.part("ancient cherry")
    s.tube(("walnut_lo", "bark"), [(-.83, 1, -.15), (-1.09, 2.12, -.26), (.32, 3.34, 0), (-.26, 4.48, -.08), (.5, 5.37, 0), (.09, 6.71, -.25)], .57, .15)
    pads = [(-2, 4.24, .25, 2.2, 2), (1.92, 4.73, .61, 2.31, 2.03), (-.16, 5.23, 1.32, 1.8, 1.6),
            (.91, 5.56, -1.41, 2.16, 1.86), (-1.28, 5.66, -.84, 2.6, 2.21), (-1.51, 6.14, .66, 1.83, 1.74),
            (1.66, 6.14, .23, 2.09, 1.96), (.15, 6.76, -.19, 2.64, 2.25)]
    for (x, y), q in zip(((-.35, 2.78), (.26, 3.31), (-.18, 4.39), (.06, 4.86), (-.22, 4.41), (-.26, 4.52), (.44, 5.39), (.4, 5.4)), pads):
        s.part("boughs")
        s.tube("walnut", [(x, y, 0), (q[0]*.72, y+.5, q[2]*.59), q[:3]], .23, .1)
        s.part("petal clouds")
        cloud(s, *q, True)
    s.part("five petals")
    for x, y, z, w, d in pads:
        for k in range(5):
            a = 1.257*k+.17
            s.ball("blossom_hi", x+.13*cos(a), y+.14*sin(a), z+d*.48, .19, .22, .11, -90+a*57)
        s.ball("lemon", x, y, z+d*.51, .13)
    s.part("arched bridge")
    for i in range(9):
        t = (i-4)/4
        s.box("cherry", .54+t*1.07, 1.45-.47*t*t, 1.37, .3, .11, .73, -40*t)
        if i%2 == 0:
            for z in (1.04, 1.7):
                s.cyl("cherry", .54+t*1.07, 1.43-.47*t*t, z, .05, .05, .41)
    for z in (1.04, 1.7):
        s.tube("cherry", [(.54+1.07*t, 1.8-.47*t*t, z) for t in (-1, -.5, 0, .5, 1)], .055)
    s.part("lantern")
    s.cyl("stone_lo", -1.41, 1.04, .86, .25, .12, .76)
    s.box("stone", -1.41, 1.84, .86, .6, .16, .59)
    s.glow()
    s.box("amber", -1.41, 2.12, .86, .43, .53, .43)
    s.glow(False)
    s.cyl("slate", -1.41, 2.36, .86, .5, .1, .32)
    s.ball("stone", -1.41, 2.74, .86, .2)
