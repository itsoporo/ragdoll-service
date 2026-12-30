"""Hardware, game scenes and arcade furniture. Construction studies for sheet.py."""
from math import cos, pi, sin

from sheet import turned


def star(s, c, x, y, z, r, d=.04, a=0):
    s.slab(c, x, y, z, [(sin(i * pi / 5) * r * k, cos(i * pi / 5) * r * k)
                         for i, k in enumerate([1, .52] * 5)], d, a)


def controls(s, x, y, z, a, scale=1, stick=False):
    p = lambda u, v, w=0: a @ [u * scale, v * scale, w * scale] + [x, y, z]
    for i, c in enumerate(("coral", "lemon", "mint", "blue")):
        s.ball(c, *p(.34 + .099 * cos(pi * i / 2), .099 * sin(pi * i / 2), .035), .118 * scale)
    for w, h in ((.27, .097), (.097, .27)):
        s.box("night", *p(-.34, 0, .027), w * scale, h * scale, .075 * scale, a)
    if stick:
        s.ball("charcoal", *p(-.104, -.04, .078), .188 * scale)
        s.ball("slate", *p(-.104, -.04, .158), .17 * scale, .17 * scale, .04 * scale, a)


def pad(s, x, y, z, a, c="teal", scale=1, stick=False):
    s.box(c, x, y, z, 1.19 * scale, .5 * scale, .171 * scale, a, .44)
    for k in (-1, 1):
        s.ball(c, *(a @ [.385 * k * scale, -.138 * scale, 0] + [x, y, z]), .41 * scale, .377 * scale, .19 * scale, a)
    controls(s, *(a @ [0, 0, .085 * scale] + [x, y, z]), a, scale, stick)


def player_one(s):
    s.part("shell")
    s.box(("night", "teal"), 0, .15, -.26, 2.12, .3, 1.12, cut=.34)
    s.box(("birch", "white"), 0, .416, -.26, 2.19, .29, 1.13, cut=.33)
    s.part("vents and lamps")
    for i in range(6):
        s.box("night", .74, .565, -.59 + i * .096, .36, .013, .046)
    for x, c in ((.5, "mint"), (.72, "coral")):
        s.glow()
        s.ball(c, x, .408, .302, .139, .1, .04)
        s.glow(False)
    s.box("coral", -.85, .578, -.15, .19, .07, .34)
    s.part("cartridge")
    s.box("night", -.15, .57, -.43, 1.18, .06, .33)
    s.box(("clay", "coral"), -.15, .783, -.43, 1.02, .45, .209, cut=.18)
    s.box("night", -.15, .775, -.32, .8, .29, .017)
    star(s, "mustard", -.15, .78, -.298, .132)
    s.part("pad")
    pad(s, .286, .1, .647, turned(-90, 8), "teal", 1, True)
    s.part("cable")
    s.tube("ink", [(-.59, .22, .26), (-.66, .063, .53), (-.96, .039, .56), (-.83, .04, .85), (-.46, .052, .73), (-.25, .09, .47), (.31, .1, .437)], .031)


def pocket_money(s):
    s.part("charging dock")
    s.box(("night", "iris"), 0, .142, 0, 1.29, .284, .96, cut=.39)
    s.box("lemon", 0, .15, .49, .28, .05, .022)
    s.part("handheld")
    a = turned(-13)
    p = lambda x, y, z: a @ [x, y, z] + [0, .82, 0]
    s.box(("cherry", "coral"), *p(0, 0, 0), 1.17, 1.373, .44, a, .195)
    s.box("ink", *p(0, .258, .224), 1.033, .731, .09, a, .15)
    s.part("hills at sunset")
    s.glow()
    s.box(("neon_pink", "iris"), *p(0, .259, .271), .89, .59, .023, a)
    s.ball("lemon", *p(.18, .388, .284), .225, .225, .015, a)
    s.glow(False)
    s.slab("velvet", *p(0, 0, .295), [(-.44, -.03), (.44, -.03), (.44, .21), (.21, .15), (-.194, .296), (-.44, .12)], .014, a)
    s.box("lime", *p(0, .014, .313), .869, .077, .01, a)
    s.box("lemon", *p(-.1, .136, .316), .128, .152, .017, a)
    s.part("buttons")
    controls(s, *p(0, -.286, .22), a, .973)
    for i in (-1, 1):
        s.box("cream", *p(.076 * i, -.426, .231), .106, .047, .059, a)


def cartridge_club(s):
    s.part("wall rack")
    s.box(("denim_lo", "denim"), 0, 1.6, .086, 3.14, 1.61, .172)
    for j in range(2):
        y = .9 + j * .732
        s.part("lips")
        s.box("birch", 0, y, .388, 3.2, .139, .776)
        s.part("cartridges")
        for i in range(5):
            x = (i - 2) * .592
            s.box(("teal", "rose", "mustard", "iris", "coral")[(i + j * 2) % 5], x, y + .379, .362, .523, .619, .269)
            s.box("cream", x, y + .37, .501, .401, .386, .013)
            if (i + j) % 2:
                star(s, "cherry", x, y + .371, .52, .156)
            else:
                s.ball("pool", x, y + .37, .52, .245, .245, .03)
    s.part("pegs and cords")
    for k in (-1, 1):
        x = .771 * k
        s.ball("gold", x, .779, .403, .149)
        s.tube("night", [(x, .779, .4), (x + k * .13, .68, .415), (x, .472, .426)], .029)
    s.part("two pads")
    pad(s, -.771, .275, .418, turned(0, 0, 6), "teal", .93)
    pad(s, .771, .275, .418, turned(0, 0, -7), "coral", .98, True)


def couch_co_op(s):
    s.part("low cabinet")
    for y in (.29, 1.27):
        s.box(("walnut", "tan"), 0, y, -.35, 4.59, .21, 1.49)
    for x in (-2.106, .72, 2.106):
        s.box("cocoa", x, .655, -.35, .211, 1.302, 1.33)
    s.part("games and console")
    s.box("teal", -.704, .596, -.25, 1.92, .388, 1.113)
    s.box("cream", -.704, .766, -.25, 1.934, .182, 1.14)
    for i, c in enumerate(("denim", "rose", "amber", "teal", "wine")):
        s.box(c, .978 + .201 * i, .759, -.235, .186, .707, .857)
    s.part("tube set")
    s.box(("clay", "coral"), -.45, 2.435, -.354, 3.384, 2.112, 1.29, cut=.164)
    s.box("ink", -.707, 2.44, .29, 2.699, 1.915, .238, cut=.182)
    for y in (2.66, 3.09):
        s.ball("cream", .89, y, .346, .327, .327, .21)
    s.part("split race")
    for k in (-1, 1):
        x = -.707 + k * .604
        s.glow()
        s.box(("neon_pink", "screen_hi"), x, 2.43, .424, 1.18, 1.623, .053)
        s.ball("lemon", x + k * .22, 2.87, .46, .323, .323, .04)
        s.glow(False)
        s.slab("screen", x, 1.633, .49, [(-.57, 0), (.57, 0), (k * .19 + .14, .972), (k * .19 - .14, .972)], .02)
        s.box("mint" if k == 1 else "mustard", x, 1.961, .53, .61, .33, .052, cut=.42)
        s.box("ink", x, 2.038, .564, .367, .1, .017)
        for i in range(3):
            s.box("paper", x + k * i * .078, 2.225 + i * .139, .522, .032, .083, .013, -19 * k)
        s.part("aerial")
        s.tube("ink", [(-.617, 3.48, -.23), (-.64 + k * .69, 4.137, -.23)], .044)
        s.ball("gold", -.64 + k * .69, 4.137, -.23, .126)
        s.part("pads and cables")
        pad(s, k * 1.21, .091, .759, turned(-90, -12 * k), "coral" if k == -1 else "teal", .93)
        s.tube("ink", [(-.704 + k * .445, .6, .28), (-.669 + k * .42, .091, .54), (.3 * k, .043, .972), (k * .803, .061, .644), (k * 1.21, .09, .599)], .034)
        s.part("split race")
    s.part("popcorn")
    s.cyl("cherry", 1.76, 1.37, -.26, .28, .466, .68)
    for i in range(11):
        s.ball("cream", 1.76 + .31 * cos(i * 2.4), 2 + .07 * (i % 3), -.26 + .31 * sin(i * 2.4), .29)


def rage_quit(s):
    s.part("castors and star")
    for i in range(5):
        x, z = 1.238 * cos(1.257 * i), 1.238 * sin(1.257 * i)
        s.ball("charcoal", x, .183, z, .36)
        s.tube("denim_lo", [(x, .3, z), (0, .49, 0)], .095, .173)
    s.cyl("night", 0, .358, 0, .214, .144, .97)
    s.part("seat")
    s.box(("night", "denim"), 0, 1.567, 0, 2.252, .591, 2.056, cut=.35)
    s.part("bucket back")
    s.box(("denim_lo", "blue"), 0, 3.078, -.927, 1.666, 3.435, .482, turned(-9), .236)
    for k in (-1, 1):
        s.box("mustard", k * .661, 3.211, -.617, .142, 2.84, .104, turned(-9))
        s.box("blue", k * .886, 3.077, -.603, .536, 2.56, .64, turned(-9, -23 * k, -5 * k), .396)
        s.box("amber", k * 1.013, 3.63, -.47, .694, .649, .52, turned(-9, -23 * k, 28 * k), .3)
        s.box("amber", k * .952, 1.785, .075, .34, .357, 1.64, cut=.46)
        s.part("armrests")
        s.box("night", k * 1.197, 1.823, .178, .142, .964, .241)
        s.box("denim_lo", k * 1.189, 2.288, .201, .374, .208, 1.13, cut=.39)
        s.part("bucket back")
    s.part("two cushions")
    for y, z, w in ((2.159, -.199, 1.576), (4.141, -.628, 1.2)):
        s.box(("mustard", "lemon"), 0, y, z, w, .568, .52, turned(-9), .38)



def stick(s, x, y, z, c="coral", r=.14):
    s.cyl("night", x, y, z, r, r * .5, r * .59)
    s.cyl("steel", x, y, z, r * .32, r * .32, r * 2.64)
    s.ball(c, x, y + r * 2.62, z, r * 2)


def coin(s, x, y, z):
    s.part("coin door")
    s.box("ink", x, y, z, .725, .921, .127)
    for k in (-1, 1):
        s.box("coral", x + k * .143, y + .202, z + .072, .196, .238, .039)
        s.box("ink", x + k * .143, y + .202, z + .098, .042, .174, .028)
    s.box("slate", x, y - .212, z + .074, .464, .216, .038)


def button_masher(s):
    s.part("curved cheeks")
    profile = [(-1.39, 0), (1, 0), (1, 2.32), (1.44, 2.9), (1.44, 3.215), (.665, 3.27),
               (.34, 5.16), (.882, 5.481), (.73, 6.186), (-1.39, 6.186)]
    for k in (-1, 1):
        s.slab("iris", k * 1.257, 0, 0, profile, .18, turned(0, -90))
        s.part("comet trails")
        for i, c in enumerate(("coral", "lemon", "pool")):
            s.box(c, 1.359 * k, 2.277, -.52 + .234 * i, .022, 4.079, .196, turned(24))
        star(s, "lemon", 1.374 * k, 4.12, .049, .521, .036, turned(0, -90))
        s.part("curved cheeks")
    s.box("night", 0, 1.535, -.157, 2.435, 3.07, 2.289)
    s.box("night", 0, 4.569, -.52, 2.422, 3.001, 1.701)
    s.part("space screen")
    s.box("ink", 0, 4.218, .433, 2.337, 2.017, .304, turned(-10))
    s.glow()
    s.box(("iris", "screen"), 0, 4.234, .58, 2.043, 1.615, .227, turned(-10), .197)
    s.ball("neon_pink", -.453, 4.45, .681, .632, .63, .15)
    s.ball("mustard", -.446, 4.443, .745, 1, .129, .122, 26)
    star(s, "mint", .553, 4.58, .708, .168)
    s.slab("pool", .183, 3.866, .817, [(-.29, -.112), (0, .259), (.29, -.112)], .046)
    s.part("marquee")
    s.box("plum_lo", 0, 5.758, .548, 2.407, .813, .684)
    star(s, "lemon", 0, 5.751, .919, .374)
    for k in (-1, 1):
        for i in (-1, 0, 1):
            s.box("neon_pink" if i else "pool", k * .724, 5.751 + .188 * i, .917, .741, .093, .05, k * 11 * i)
    s.glow(False)
    s.part("controls")
    s.box("pool", 0, 3.064, .904, 2.411, .308, 1.021)
    stick(s, -.67, 3.215, 1.021)
    for j in range(6):
        s.cyl(("coral", "mint", "lemon")[j % 3], .161 + j % 3 * .319, 3.211, .902 + j // 3 * .286, .12, .109, .081)
    coin(s, 0, 1.323, .987)


def cocktail_hour(s):
    s.part("table")
    s.box("night", 0, .144, 0, 2.644, .288, 2.172)
    s.box(("denim_lo", "teal"), 0, 1.01, 0, 2.319, 1.66, 1.996)
    s.box("tan", 0, 1.861, 0, 3.59, .347, 2.75, cut=.291)
    s.box("night", 0, 2.037, 0, 3.496, .108, 2.644)
    s.part("tabletop game")
    s.glow()
    s.box("screen_hi", 0, 2.092, 0, 1.961, .024, 2.137)
    for i in range(12):
        s.box(("mint", "neon_pink", "lemon")[i % 3], .349 * (i % 4 - 1.5), 2.118, .172 * (i // 4 - 1), .305, .03, .11)
    s.glow(False)
    s.part("control decks")
    for k in (-1, 1):
        stick(s, k * 1.374, 2.091, -.438 * k, r=.122)
        s.box("mint", k * .779, 2.113, .231 * k, .113, .04, .433)
        for i in range(3):
            s.cyl(("lemon", "pool", "coral")[i], k * 1.373, 2.09, k * (.14 + i * .26), .106, .106, .088)
    s.part("soda cup")
    s.cyl("coral", -1.422, 2.091, -1.011, .142, .191, .422)
    s.cyl("cream", -1.422, 2.5, -1.011, .205, .178, .07)
    s.tube("mint", [(-1.42, 2.547, -1), (-1.37, 2.746, -1), (-1.261, 2.777, -1)], .025)
    coin(s, 0, 1, 1.006)


def silver_ball(s):
    s.part("pin table")
    for k in (-1, 1):
        for j in (-1, 1):
            s.tube("steel", [(k * 1.32, .053, j * 2.271), (k * 1.147, 2.617, j * 2.01)], .088, .128)
    s.box(("plum_lo", "iris"), 0, 2.721, 0, 2.82, .936, 5.013, turned(6))
    s.box("screen", 0, 3.188, 0, 2.577, .08, 4.877, turned(6))
    s.part("backbox")
    s.box("night", 0, 4.673, -2.123, 2.893, 2.601, .862)
    s.glow()
    s.box(("iris", "screen"), 0, 4.699, -1.691, 2.583, 2.201, .09)
    s.ball("coral", -.132, 4.774, -1.629, 1.526, 1.526, .16)
    s.ball("lemon", -.132, 4.729, -1.545, 2.46, .243, .1, 23)
    for k in (-1, 1):
        star(s, "pool", .913 * k, 4.72 - .64 * k, -1.61, .21)
    s.glow(False)
    s.part("rails and flippers")
    for k in (-1, 1):
        s.box("steel", k * 1.324, 3.288, 0, .138, .232, 4.97, turned(6))
        s.tube("coral", [(k * .81, 3.123, 1.29), (k * .14, 3.086, 1.675)], .133, .08)
    s.box("mustard", 1.012, 3.233, .283, .063, .178, 4.381, turned(6))
    s.part("bumpers and ramps")
    for x, z in ((-.6, -.753), (.414, -.642), (-.139, .086)):
        s.cyl("teal", x, 3.172 - z * .105, z, .28, .25, .288)
        s.cyl("lemon", x, 3.457 - z * .105, z, .219, .221, .06)
    s.tube("pool", [(-.98, 3.16, .857), (-.96, 3.622, -.802), (-.664, 3.721, -1.231), (.717, 3.524, -1.276), (.802, 3.171, .584)], .085)
    s.ball("white", .389, 3.259, .635, .237)


def battle_station(s):
    s.part("braced desk")
    s.slab(("night", "denim_lo"), 0, 2.426, 0, [(-2.9, 1.3), (-2.9, -.94), (-2.633, -1.3), (-1.811, -1.3), (-1.393, -.993), (1.292, -.993), (1.76, -1.3), (2.67, -1.3), (2.9, -.95), (2.9, 1.3)], .248, turned(-90))
    for k in (-1, 1):
        x = k * 2.402
        s.box("slate", x, .085, 0, .459, .17, 2.139)
        s.box("night", x, 1.216, -.179, .317, 2.296, .492, turned(-12))
        s.tube("teal", [(x, .424, -.414), (-x, 2.197, -.549)], .077)
    s.part("curved monitor")
    s.box("ink", -.39, 3.021, -.622, .253, 1, .233)
    for i in (-1, 0, 1):
        a = turned(0, -12 * i)
        x, z = -.388 + 1.132 * i, -.773 + abs(i) * .12
        s.box("ink", x, 3.99, z, 1.174, 1.638, .173, a)
        s.glow()
        s.box(("neon_pink", "screen_hi"), x, 3.99, z + .09, 1.143, 1.482, .051, a)
        s.glow(False)
    s.ball("lemon", -.365, 4.147, -.61, .939, .939, .024)
    s.part("open tower")
    s.box("charcoal", 2.161, 3.621, -.122, 1.149, 2.144, 1.881)
    for y in (3.163, 4.098):
        s.glow()
        s.ring("pool", 2.16, y, .833, .379, .082)
        s.ring("neon_pink", 1.58, y, -.313, .383, .066, turned(0, 90))
        s.glow(False)
    s.part("keys and mouse")
    s.box("ink", -.104, 2.576, .458, 3.111, .05, .939)
    for j in range(4):
        for i, c in enumerate(("iris", "neon_pink", "mint", "pool", "denim")):
            s.box(c, -1.322 + i * .398, 2.642, .202 + j * .15, .373, .091, .123)
    s.ball("paper", 1.011, 2.69, .45, .374, .232, .558)
    s.part("headset stand")
    s.tube("steel", [(-2.18, 2.544, .282), (-2.18, 3.826, .282)], .047)
    s.tube("pool", [(-2.58, 3.208, .39), (-2.611, 3.694, .39), (-2.182, 3.916, .39), (-1.751, 3.694, .39), (-1.77, 3.208, .39)], .068)
    for x in (-2.58, -1.77):
        s.ball("iris", x, 3.188, .393, .312, .537, .366)
    s.part("plant and soda")
    s.cyl("cream", -2.59, 2.556, -.673, .156, .224, .343)
    for i in range(6):
        s.leaf(("pine_lo", "lime"), (-2.59, 2.882, -.673), (cos(i), 1.6, sin(i)), .623, .215)
    s.cyl("coral", -1.648, 2.556, .994, .144, .144, .516)



def claw_and_order(s):
    s.part("prize cabinet")
    s.box(("wine", "blossom_lo"), 0, 1.244, -.146, 3.425, 2.488, 2.831, cut=.112)
    s.box("cream", 0, 2.493, -.137, 3.551, .223, 2.944)
    s.box(("plum_lo", "lilac"), 0, 4.421, -1.446, 3.416, 3.72, .189)
    for k in (-1, 1):
        for z in (-1.427, 1.203):
            s.box("coral", k * 1.621, 4.408, z, .162, 3.744, .161)
    s.part("scalloped canopy")
    s.box("blossom_lo", 0, 6.473, -.101, 3.599, .711, 3.068, cut=.238)
    for i in range(7):
        x = (i - 3) * .501
        s.box("pink" if i % 2 else "cream", x, 6.231, 1.417, .5, .631, .232, cut=.448)
        s.ball("lemon", x, 6.631, 1.537, .185)
    star(s, "lemon", 0, 6.672, 1.443, .643, .268)
    s.box("charcoal", 0, 6.071, .361, 2.66, .112, .212)
    s.part("sliding claw")
    s.box("brass", 0, 6.028, .361, .424, .205, .334)
    s.tube("ink", [(0, 6.244, .361), (0, 5.316, .361)], .061)
    s.cyl("gold", 0, 5.112, .361, .239, .186, .321)
    for i in range(3):
        dx, dz = cos(i * 2.094 + .448), sin(i * 2.094 + .448)
        s.tube("steel", [(0, 5.209, .361), (.512 * dx, 4.854, .361 + .512 * dz), (.297 * dx, 4.451, .361 + .297 * dz)], .094, .043)
    s.part("plush pile")
    for x, y, z, c in ((-1, 3.218, -.688, "lilac"), (.033, 3.203, -.634, "teal"), (.973, 3.41, -.733, "pink"), (-.922, 3.054, .753, "mustard")):
        s.ball(c, x, y, z, 1.072, 1, 1.039)
        for k in (-1, 1):
            s.ball(c, x + k * .362, y + .386, z, .402)
            s.ball("night", x + k * .164, y, z + .464, .091)
    s.ball("pool", .28, 3.026, .761, 1.312, .879, .988)
    s.ball("cream", .294, 2.906, 1.156, .851, .393, .124)
    s.ball("pool", .988, 3.308, .757, .54, .262, .326, 42)
    s.ball("night", .071, 3.113, 1.233, .096)
    star(s, "lemon", 1.067, 3.633, .857, .572, .26)
    s.cyl("cream", -.413, 3.353, -.251, .277, .216, .463)
    s.ball("coral", -.413, 3.847, -.251, 1.11, .693, .974)
    s.part("chute and controls")
    for x in (-.39, 1.04):
        s.box("cream", x, .345, 1.28, 1.36, .109, .055)
    s.box("gold", -.539, 1.078, 1.309, 1.677, 1.122, .173, cut=.204)
    s.box("plum_lo", -.539, 1.078, 1.399, 1.415, .883, .131, cut=.19)
    s.box("teal", 0, 2.198, 1.333, 3.402, .284, .879)
    stick(s, -.817, 2.337, 1.537, "lemon", .156)
    s.cyl("coral", .921, 2.34, 1.544, .207, .207, .119)


def dance_off(s):
    s.part("stage")
    s.box(("plum_lo", "iris"), 0, .202, 0, 3.972, .404, 4.995)
    s.box("night", 0, 3.064, -1.903, 3.171, 5.732, 1.064)
    s.part("9 tiles")
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            x, z = i * 1.126, .619 + j * 1.139
            c = "pool" if i else "neon_pink"
            s.box("screen_hi" if i * j else "plum_lo", x, .434, z, 1.093, .083, 1.104)
            if abs(i) + abs(j) == 1:
                s.glow()
                a = turned(-90, -i * 90 if i else 90 + j * 90)
                s.slab(c, x, .48, z, [(-.441, .021), (0, .471), (.441, .021), (.168, .021), (.168, -.382), (-.168, -.382), (-.168, .021)], .029, a)
                s.glow(False)
            elif i == j == 0:
                star(s, "lemon", x, .489, z, .46, .024, turned(-90))
    s.part("safety rail")
    s.tube("coral", [(-1.364, .373, 2.32), (-1.364, 2.432, 2.32), (-1.077, 2.831, 2.32), (1.077, 2.831, 2.32), (1.364, 2.432, 2.32), (1.364, .373, 2.32)], .109)
    s.part("speaker pair")
    for k in (-1, 1):
        s.box("iris", k * 1.791, 2.606, -1.813, 1.005, 5.211, 1.348)
        for i in range(4):
            y = 1.032 + i * 1.092
            s.ball("night", k * 1.803, y, -1.105, .884, .884, .236)
            s.ring("pool" if i % 2 else "neon_pink", k * 1.803, y, -1.03, .412, .059)
            s.ball("lilac", k * 1.803, y, -.973, .331, .331, .116)
    s.part("rhythm screen")
    s.glow()
    s.box(("iris", "screen"), 0, 3.959, -1.307, 2.434, 3.184, .198)
    for i in range(9):
        s.box(("pool", "neon_pink", "lemon")[i % 3], .23 * (i - 4), 3.113, -1.19, .124, .468 + i % 4 * .266, .06)
    star(s, "lemon", 0, 4.419, -1.131, .782)
    s.glow(False)
    for i in range(4):
        s.box("pool", (i - 1.5) * .484, 1.494, -1.332, .271, .271, .064, 45)
    s.part("starburst")
    for i in range(-3, 4):
        s.box("mustard" if i % 2 else "neon_pink", i * .349, 5.943 - .063 * i**2, -1.569, .25, 1.781, .344, -i * 23, .46)
    star(s, "lemon", 0, 6.128, -1.274, .955, .47)
    star(s, "coral", 0, 6.128, -.978, .59, .229)
