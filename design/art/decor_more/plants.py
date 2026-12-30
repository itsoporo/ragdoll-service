"""Drawings of the floor, hanging and wall plants. See sheet.py."""
from math import cos, pi, sin

from sheet import turned
from trees import planter, plume, spoke, stand

HEART = ((0, 0), (-.08, .56), (.14, 1), (.44, .87), (.7, .52), (1, 0))
IVY = ((0, 0), (.08, .52), (.22, 1), (.36, .48), (.51, .68), (.56, .35), (1, 0))
BLADE = ((0, .6), (.33, 1), (.74, .96), (.91, .64), (1, 0))
PADDLE = ((0, 0), (.12, .69), (.34, 1), (.72, .95), (.91, .65), (1, 0))


def swiss_cheese(s):
    planter(s, ("mustard_lo", "mustard"), "cream", .89, 1.21)
    s.part("moss pole")
    s.cyl(("olive_lo", "moss"), 0, 1, -.12, .135, .12, 3.43)
    for i in range(10):
        a, h = 1.2+i*2.4, 1.81+.266*i
        p = spoke(a, h+.29, .76-.025*i)
        s.part("stems")
        s.tube("olive", [(0, h-.47, -.12), spoke(a, h, .47), p], .06, .04)
        s.part("split leaves")
        s.leaf(("waxy_lo", "waxy_hi" if i < 8 else "lime"), p, spoke(a, -.02+.062*i, 1), 1.31, 1.31, .68,
               ((0, 0), (-.12, .58), (.08, .93), (.21, .45), (.24, 1), (.41, .86), (.44, .34),
                (.5, .86), (.65, .7), (.67, .27), (.71, .65), (.89, .36), (1, 0)), -.28)
    s.part("first curl")
    s.tube(("moss", "lime"), [(0, 3.8, -.12), (.2, 4.23, -.2), (.13, 4.89, -.32)], .09, .13)


def blades(s, x, h, z, k):
    s.part("striped swords")
    for i in range(13):
        a = 2.4*i+.32
        r = .043*i*k
        p = (x+r*cos(a), h, z+r*sin(a))
        s.leaf(("olive_lo", ("lime", "palm_hi", "jade")[i%3]), p, spoke(a, 1, .14+.013*i), k*(2.42-.105*i+.21*cos(i*1.6)), k*.35, .05, BLADE, .36)


def snake_charmer(s):
    stand(s, .85, .56)
    planter(s, ("boucle_lo", "white"), "white", .93, 1.03, .56)
    blades(s, 0, 1.43, 0, 1)


def paradise_flight(s):
    planter(s, ("velvet_lo", "teal"), "brass", .89, 1.27)
    for i in range(9):
        a, h = i*2.4+.13, 2.27+.238*i
        p = spoke(a, h, .9-.078*i)
        s.part("long stalks")
        s.tube(("olive_lo", "palm"), [spoke(a, 1.1, .17), p], .072, .048)
        s.part("paddles")
        s.leaf(("waxy_lo", "palm_hi" if i > 5 else "waxy_hi"), p, spoke(a, 1, 1.06-.096*i), 1.57+.092*i, .74, .36-.021*i, PADDLE)
    for x, h, z, k in ((-.88, 4.21, .45, -1), (.78, 4.85, .52, 1), (.39, 3.25, 1.02, 1)):
        p = (x, h, z)
        s.part("flower stalks")
        s.tube("palm", [(0, 1.14, 0), p], .064, .038)
        s.part("spathe and petals")
        s.tube(("burgundy", "coral"), [(x-.19*k, h, z), (x+.26*k, h+.02, z), (x+.88*k, h+.27, z)], .15, .015)
        for i in range(3):
            s.tube(("clay", "lemon"), [p, (x+k*(.31*i-.36), h+.66-.07*i, z+.08*i)], .11, .005)
        s.tube(("iris", "blue"), [p, (x+k*.61, h+.48, z)], .102, .016)


def rubber_sole(s):
    planter(s, ("rose_lo", "rose_hi"), "wine", .83, 1.21)
    for x, h, z, n in ((-.34, 4.43, -.09, 10), (.46, 3.24, .18, 7)):
        s.part("branches")
        s.tube("burgundy", [(0, 1, 0), (x, 2.31, z), (x, h, z)], .093, .043)
        s.part("waxed leaves")
        for i in range(n):
            a = 2.4*i+.36+z*5
            s.leaf(("burgundy" if i%3 == 0 else "waxy_lo", "wine" if i%3 == 0 else "jade"),
                   (x, h-.265*(n-i), z), spoke(a, .31+.077*i+.27*sin(i*1.57), 1), 1.12, .78, .39, PADDLE, -.24)
        s.part("sheaths")
        s.tube(("wine", "coral"), [(x, h-.18, z), (x+.17, h+.48, z)], .146, .015)


def strand(s, p, length, a, ivy=False, drift=0, size=.37):
    x, y, z = p
    at = lambda t: (x+drift*t+.066*sin(6*t+a), y-length*t, z+.04*cos(5*t))
    s.tube("olive", [at(i/5) for i in range(6)], .024, .01, n=2, sides=5)
    n = max(2, round(length/size*1.32))
    for i in range(n):
        s.leaf(("jade" if ivy else "palm_lo", ("rib", "palm_hi", "pine_hi")[i%3]), at(i/n), spoke(a+.93*(-1)**i, -1.48, 1), size*1.28, size, .06, IVY if ivy else HEART)


def room_divider(s):
    s.part("tub")
    s.box("walnut_lo", 0, .56, 0, 4.83, .94, 1.12)
    s.box("soil", 0, 1.03, 0, 4.78, .07, 1.09)
    for x in (-2, 2):
        s.box("walnut", x, .08, 0, .34, .16, .94)
    s.part("slats")
    for i in range(16):
        for z in (-.56, .56):
            s.box(("tan_lo", ("oak", "tan_hi", "basket")[i%3]), (i-7.5)*.307, .63, z, .284, 1, .11)
    blades(s, -1.6, 1, 0, .86)
    for x in (-.46, .55, 1.51):
        s.part("ferns")
        for i in range(7):
            a = i*pi+.36*sin(i)
            plume(s, (x, 1.06, .02), a, .67+.094*i, 1.04, .43, .19, 5)
    s.part("trailing vine")
    for x, l in ((1, .4), (1.45, .68), (1.94, .31)):
        strand(s, (x, 1.32, .66), l, pi/2, size=.33)


def flower(s, x, y, z, r, c):
    for i in range(5):
        a = 2*pi*i/5
        s.ball(c, x+r*cos(a), y+r*sin(a), z, 1.57*r, 1.57*r, r*.72)
    s.ball("lemon", x, y, z+.41*r, 1.13*r)


def step_up(s):
    s.part("folding rails")
    for x in (-1.41, 1.41):
        for k in (-1, 1):
            s.tube("walnut_hi", [(x, 0, k*1.02), (x, 3.42, -.14)], .107)
        s.ball("gold", x, 3.41, -.14, .3)
    s.part("treads")
    for i in range(3):
        s.box(("tan", "oak"), 0, .7+i*1.32, .68-i*.34, 3.54, .16, .86)
    for i, (x, level, c) in enumerate(((-.85, 0, "denim"), (.65, 0, "clay"), (-.48, 1, "white"), (-.95, 2, "mustard"), (.89, 2, "teal"))):
        y, z = .78+level*1.32, .68-level*.34
        s.part(("aloe", "pink flowers", "fern", "small palm", "hanging vine")[i])
        s.cyl(c, x, y, z, .27, .4, .51)
        for j in range(8):
            if i == 2:
                plume(s, (x, y+.5, z), j*2.4, .68, .65, .4, .12, 4)
            else:
                s.leaf(("jade", ("mint", "lime", "palm_hi", "palm", "rib")[i]), (x, y+.46, z), spoke(2.4*j, .55+.18*j, 1), (.6, .43, .59, 1.22, .57)[i], .24, .21)
        if i == 1:
            for j in range(3):
                flower(s, x+(j-1)*.2, y+.81+.1*(j%2), z+.1, .104, "pink")
        if i == 4:
            strand(s, (x, y+.55, z+.47), 1.83, 1.57, drift=.23, size=.29)



def hanger(s, r, h, body, rim, rope):
    s.part("ceiling eye")
    s.cyl("brass", 0, -.1, 0, .19, .21, .1)
    s.ring("gold", 0, -.22, 0, .14, .044)
    s.part("sling")
    for i in range(3):
        a = .42+2*pi*i/3
        s.tube(rope, [(0, -.31, 0), spoke(a, -h, r), spoke(a, -h-.56*r, r*.87), (0, -h-r, 0)], .041, n=2)
    s.part("bowl")
    s.lathe(body, 0, -h, 0, [(r*.36, -.98*r), (.8*r, -.69*r), (r, -.24*r), (.94*r, 0)])
    s.ring(rim, 0, -h, 0, .94*r, .065, turned(90))


def long_fringe(s):
    hanger(s, .75, 1.78, ("terracotta", "rose_hi"), "cream", "birch")
    s.part("knots")
    for i in range(3):
        a = .42+2*pi*i/3
        for y, r in ((-1.11, .42), (-1.88, .77)):
            s.ball("straw", *spoke(a, y, r), .14, .2, .14)
    for i, length in enumerate((2.16, 1.51, 3.17, 1.19, 2.34, 1.41, 2.77, 1.83)):
        a = i*pi/4+.29
        s.part("crown")
        for j in range(2):
            s.leaf(("palm_lo", "lime" if i%2 else "rib"), spoke(a, -1.82, .2), spoke(a+j*.3, 1.88-j*1.5, 1), .99, .43, .42, HEART)
        s.part("heart strands")
        strand(s, spoke(a, -1.81, .82), length, a)


def pearl_strings(s):
    hanger(s, .65, 1.38, ("denim", "pool"), "mint", "tan")
    for i, count in enumerate((8, 11, 15, 7, 13, 9, 14, 11, 6)):
        a = i*2*pi/9+.11
        s.part("pearl strands")
        p = [spoke(a+.087*sin(j*.52), -1.27-.196*j, .71+.052*cos(j*1.04)) for j in range(count)]
        s.tube("olive", p, .021, .01, n=1, sides=4)
        for j, q in enumerate(p):
            s.ball(("jade", "mint" if j%2 else "lime"), *q, .19)
        s.part("flowers")
        if i%2 == 0:
            flower(s, *spoke(a, -1.17, .63), .11, "pink")


def fern_perm(s):
    hanger(s, .77, 1.9, ("walnut", "basket"), "straw", "walnut")
    for i in range(28):
        s.part("outer skirt" if i < 12 else "inner fronds")
        a = i*2.4
        plume(s, spoke(a, -1.97, .13), a, .19+.047*i, 1.47 if i < 18 else 1.27, 1.13-.03*i, .169, 6)


def curtain_call(s):
    s.part("ceiling plates")
    for x in (-1.88, 1.88):
        s.cyl("brass", x, -.1, 0, .19, .2, .1)
        s.part("chains")
        for i in range(7):
            s.ring("gold", x, -.17-i*.136, 0, .081, .024, turned(0, 65*(i%2)))
        for z in (-.57, .57):
            s.tube("brass", [(x, -.97, 0), (x, -1.26, z)], .037)
        s.part("ceiling plates")
    s.part("brass trough")
    s.box(("brass", "lemon"), 0, -1.5, 0, 4.89, .61, 1.19)
    s.box("gold", 0, -1.25, 0, 5.01, .14, 1.29)
    for k in (-1, 1):
        for i in range(6):
            x = k*(i*.41+.18)
            s.part("ivy sprays")
            for j in range(3):
                s.leaf(("pine_lo", "pine_hi"), (x, -1.21, 0), (k*.41, .6, j-1), .71, .41, .37, IVY)
            s.part("ivy curtains")
            strand(s, (x, -1.21, .71), (.5, 1.31, 1.82, 2.72, 3.15, 2.38)[i]+k*.12, pi/2, True, k*.27, .41)
            strand(s, (x, -1.21, -.65), .35+i*.27, -pi/2, True, size=.34)


def ivy_league(s):
    s.part("wall pocket")
    s.ball(("denim_lo", "denim_hi"), 0, .88, .44, 1.65, 1.04, .88)
    s.box("gold", 0, 1.3, .36, 1.57, .12, .72)
    s.part("ivy crown")
    for i in range(12):
        s.leaf(("spruce", "lime"), (cos(i*2.4)*.39, 1.38, .42), (cos(i*2.4), 1.34+.52*cos(i), sin(i*2.4)), .62, .38, .3, IVY)
    for x, length in ((-.67, 1.44), (-.29, 2.8), (.14, 1.11), (.54, 2.42)):
        s.part("trails")
        s.tube("olive", [(x, 1.37, .45), (x, 1.2, .86), (x, .68, .89), (x, .2, .28)], .025)
        strand(s, (x, 1.31, .83), .88, pi/2, True, size=.34)
        strand(s, (x, .34, .22), length-1, pi/2, True, -.13, .33)
    s.part("forks")
    strand(s, (-.3, -.25, .25), .84, pi/2, True, .49, .31)


def green_room(s):
    s.part("frame")
    s.box(("walnut", "tan"), 0, .28, .16, 4.58, 2.76, .32)
    s.box("pine_lo", 0, .28, .33, 4.22, 2.39, .04)
    s.part("moss")
    for i in range(15):
        x, y = (i%5-2)*.78, (i//5-1)*.72+.28
        s.ball(("pine_lo", ("moss", "jade", "pine")[i%3]), x, y, .41, 1.06, .88, .48)
    for x, y in ((-1.64, -.22), (.24, .84), (1.34, .07)):
        s.part("ferns")
        for j in range(5):
            plume(s, (x, y, .59), (j%2)*pi, .45+j*.27, .79, .43, .129, 4)
    for i, (x, y) in enumerate(((-1.29, .88), (.1, -.41), (1.52, .75), (-.52, .36))):
        s.part("rosettes")
        for j in range(8):
            a = j*pi/4+i*.43
            s.leaf(("waxy_lo", "mint" if i%2 else "lime"), (x, y, .59), (cos(a), sin(a), .49), .62, .34, .16, HEART if i%2 else PADDLE)
    s.part("trails")
    for i in range(3):
        strand(s, (-1.06+.33*i, -.26, .65), 1.36-.36*i, 1.57, size=.32)
    s.part("flowers")
    for x, y in ((-.71, .54), (-.33, .8), (.79, -.36), (1.23, -.58)):
        flower(s, x, y, .87, .14, "coral")
