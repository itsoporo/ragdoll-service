"""The book shelves. Drawn first in design/art/decor_more/shelves.py. One function per piece, see kit.py."""
from kit import PI, aim, np  # noqa: F401


def page_turner(g):
    g.ao = .42
    for x in (-1.68, 1.68):
        g.box(.22, 5.5, 1.26, x, 3, 0, "walnut_hi", b=.05)
    g.quad([(-1.6, .3, -.56), (1.6, .3, -.56), (1.6, 5.9, -.56), (-1.6, 5.9, -.56)], "walnut_lo")
    g.quad([(1.6, .3, -.6), (-1.6, .3, -.6), (-1.6, 5.9, -.6), (1.6, 5.9, -.6)], "walnut_lo")
    g.box(3.66, .42, 1.4, 0, .21, .02, "walnut", b=.07)
    g.ext([(-1.82, 5.7), (1.82, 5.7), (1.82, 5.96), (1.45, 6.2), (.95, 6.42), (.4, 6.53), (-.4, 6.53), (-.95, 6.42), (-1.45, 6.2), (-1.82, 5.96)], 1.4, 0, 0, .02, "walnut", b=.07)
    g.ball(.34, .34, .16, 0, 6.12, .72, "gold")
    for y in (1.65, 2.95, 4.25):
        g.box(3.2, .14, 1.1, 0, y, .02, "walnut_hi", b=.04)
    front = .48
    g.books(-1.56, 1.5, .42, front, 1.0)
    g.books(-1.56, -.1, 1.72, front, .98)
    for i, (c, w) in enumerate((("denim", 1.1), ("cream", 1.0), ("coral", .9))):
        g.box(w, .19, .72, .85, 1.82 + i * .19, .1, c, b=.035, r=(0, .08 * (i - 1), 0))
    g.lathe([(0, 0), (.24, 0), (.2, .06), (.05, .12), (.05, .2)], -1.12, 3.02, .1, "brass", seg=10)
    g.ball(.72, x=-1.12, y=3.56, z=.1, col="denim", n=3)
    P = g.P[-1]
    g.C[-1][np.sin(P[:, 0] * 9 + 1) * np.cos(P[:, 1] * 8) + np.sin(P[:, 2] * 7) > .35] = [.6, .75, .4]
    g.books(-.62, 1.52, 3.02, front, 1.0)
    g.books(-1.56, .5, 4.32, front, .98)
    y = g.pot(.27, .42, 4.32, "clay", "coral", "terracotta_hi", x=1.0, z=.1, seg=10, lip=.035)
    for i in range(8):
        g.leaf((1.0, y, .1), aim(1.15 - .09 * i, i * 2.4), .55 + .02 * i, .24, .25, "waxy", "lime", "rib", "oval", thin=True)


FOLIOS = ("teal", "coral", "cream", "denim", "wine", "mustard", "velvet", "rose")


def board(g, w, h, d, x, y, z, c, hi=None, b=0, **kw):
    m = g.mark()
    g.box(w, h, d, x, y, z, c, b=b, **kw)
    if hi:
        g.shade(m, c, hi)


def panel(g, x, y, z, w, h, c):
    g.quad([(x - w/2, y - h/2, z), (x + w/2, y - h/2, z), (x + w/2, y + h/2, z), (x - w/2, y + h/2, z)], c)


def stack(g, x, y, z, w, h, colors, depth=None, angles=(-.08, .11, -.035, -.17, .06)):
    d = depth or w * .68
    for i, c in enumerate(colors):
        a = w - i * .038
        with g.at(x, y + (i + .5) * h, z, (0, angles[i], 0)):
            board(g, a, h, d, 0, 0, 0, c, b=.026)
            panel(g, .012, 0, d/2 + .005, a - .082, h * .655, "paper")
            for k in (-1, 1):
                with g.at(k * (a/2 + .005), 0, 0, (0, k * PI/2, 0)):
                    panel(g, -.02 * k, 0, 0, d - .085, h * .64, "paper_lo")


def ivy(g, x, y, z, lip, long=7):
    with g.at(x, y, z):
        m = g.mark()
        g.lathe([(.184, 0), (.242, .117), (.27, .322), (.264, .37), (.222, .372), (.21, .32)], col="clay", seg=10, b=.013)
        g.shade(m, "terracotta", "mustard")
        g.lathe([(.224, .333), (0, .354)], col="soil", seg=10)
        g.lathe([(.273, .283), (.277, .324)], col="cream", seg=10)
        for i in range(10):
            g.leaf((0, .34, 0), aim(.53 + i % 4 * .216, i * 2.4), .456 + .017 * i, .274, .35, "waxy_lo",
                   "palm_hi" if i % 2 else "waxy_hi", "rib", "heart", fold=-.23, roll=i % 3 - 1, thin=True)
        f = lip - z
        g.tube([(0, .346, 0), (-.033, .44, f * .57), (0, .344, f), (.035, .11, f), (-.025, -.22, f), (0, .31 - long * .14, f)], .022, "jade", seg=4, caps=False)
        for i in range(long):
            k = (-1)**i
            g.leaf((.025 * np.sin(i), .344 - i * .14, f), (k * .76, -.78, .31), .364 - i * .016, .224 - i * .007, .12,
                   "waxy" if i % 3 else "jade", "palm_hi", "rib", "heart", thin=True, roll=-k * 1.27)


def short_story(g):
    g.ao = .38
    for k in (-1, 1):
        for j in (-1, 1):
            with g.at(k * 1.635, .157, j * .421, (-j * .145, 0, k * .226)):
                g.cyl(.081, .34, col="tan", r2=.134, seg=7, b=.012)
        board(g, .16, 1.65, 1.21, k * 1.84, 1.236, 0, "basket", "birch", .033)
    board(g, 3.614, 1.61, .1, 0, 1.23, -.555, "velvet_lo", "teal")
    for y in (.38, 1.23, 2.08):
        board(g, 3.554 if y == 1.23 else 4, .14, 1.14 if y == 1.23 else 1.26, 0, y, .033 if y == 1.23 else 0, "oak", "birch", .041)
    edge = g.books(-1.726, .375, .45, .473, .678, .69, FOLIOS, wide=(.135, .224))
    with g.at(edge + .184, .45, 0, (0, 0, .313)):
        board(g, .146, .591, .615, .073, .2955, .184, "coral", b=.012)
        panel(g, .073, .46, .497, .12, .032, "lemon")
    stack(g, 1.07, .45, .08, 1.012, .169, ("wine", "teal", "mustard"))
    stack(g, -1.237, 1.3, .05, .882, .152, ("denim", "coral", "jade"))
    g.books(-.637, 1.712, 1.3, .487, .664, .63, FOLIOS, wide=(.154, .231))
    ivy(g, -1.4, 2.15, .135, .7)
    with g.at(1.03, 2.15, .021, (0, -.131, 0)):
        board(g, 1.29, .65, .558, 0, .325, 0, "cherry", "coral", .113)
        g.tube([(-.347, .617, 0), (-.347, .751, 0), (-.285, .81, 0), (.285, .81, 0), (.347, .751, 0), (.347, .617, 0)], .044, "shadow", seg=5, caps=False)
        g.disc(.256, .061, -.29, .327, .281, "cream", seg=14, b=.013)
        g.disc(.226, .038, -.29, .327, .307, "night", seg=14, b=0)
        for i in range(-2, 3):
            panel(g, -.29, .327 + i * .071, .333, .377 - i*i * .029, .022, "slate")
        panel(g, .271, .445, .287, .452, .141, "cream")
        panel(g, .271, .445, .294, .387, .031, "burgundy")
        panel(g, .347, .445, .3, .025, .123, "cherry")
        for x in (.161, .393):
            g.disc(.086, .097, x, .215, .307, "lemon", seg=8, b=.019)


def plot_twist(g):
    g.ao = .35
    board(g, 3.18, 5.86, .147, 0, 3.2, -.655, "night", "denim_lo")
    for k in (-1, 1):
        board(g, .221, 5.931, 1.482, k * 1.63, 3.2, 0, "night", "teal", .062)
        board(g, 3.6, .303, 1.574, 0, 3.2 + k * 3.049, 0, "velvet_lo", "teal", .071)
    for i in range(4):
        k = (-1)**i
        with g.at(0, .83 + 1.38 * i, .07, (0, 0, k * PI/10), s=(k, 1, 1)):
            board(g, 3.244, .175, 1.306, 0, 0, 0, "oak", "birch", .038)
            # The brass stops take the weight of each row downhill.
            board(g, .094, .805, .969, -1.149, .49, .054, "brass", "gold", .027)
            board(g, .311, .08, .953, -1.257, .1275, .053, "brass", "gold", .024)
            g.books(-1.102, -.361, .0875, .532, 1.188 if i == 3 else 1.3, .988, FOLIOS, lean=False, wide=(.236, .243))
            g.books(-.36, .173, .0875, .5, 1.122, .954, FOLIOS, lean=False, wide=(.244, .26))
            g.books(.177, .634, .0875, .523, .849 if i == 3 else .924, .844, FOLIOS, lean=False, wide=(.216, .223))
            for x in (-1.422, 1.422):
                g.disc(.055, .025, x, 0, .656, "brass", seg=8, b=0)
    stack(g, .948, .303, .16, .874, .178, ("wine", "teal"))


def cliffhanger(g):
    board(g, 3.076, .186, .958, -.2, .791, .479, "walnut", "oak", .046)
    panel(g, -.2, .792, .961, 2.921, .033, "gold")
    ivy(g, -1.247, .884, .46, 1.002, 8)
    g.books(-.716, 1.016, .884, .865, 1.027, .823, ("mustard", "denim", "teal", "wine", "cream", "coral"), lean=False, wide=(.207, .259))
    board(g, .134, .904, .727, 1.108, 1.336, .493, "brass", "lemon", .035)
    g.ring(.088, .026, 1.199, 1.693, .547, "gold", seg=9, side=4)
    g.tube([(1.202, 1.717, .547), (1.62, .992, .547), (1.762, .363, .554), (1.696, .218, .598)], .025, "shadow", seg=5)
    m = g.mark()
    g.pil(.22, .34, .22, 1.526, .462, .543, "gold", n=2, e=2.7, r=(0, 0, -.288))
    g.ball(.243, .247, .243, 1.571, .722, .544, "gold")
    for k in (-1, 1):
        g.tube([(1.539, .553, .547 + k * .053), (1.403, .717, .547 + k * .192),
                (1.568 + k * .049, 1.075 - k * .083, .547)], .053, "brass", seg=6, sub=3)
        g.tube([(1.493, .366, .547 + k * .033), (1.331 - k * .112, .221 + k * .079, .547 + k * .081),
                (1.439 - k * .184, .024 + k * .044, .547 + k * .131)], .071, "gold", seg=6, sub=3, r2=.05)
    g.shade(m, "brass", "FFDF68")
    g.cyl(.132, .074, 1.501, .379, .543, "copper", seg=8, b=.008, r=(0, 0, -.288))
    g.lathe([(.158, 0), (.154, .036), (.119, .045), (.098, .103), (0, .134)], 1.573, .742, .544, "brass", seg=9, b=.006)
    for k in (-1, 1):
        g.ball(.116, .112, .118, 1.568 + k * .049, 1.075 - k * .083, .547, "gold")
        g.pil(.194, .117, .127, 1.423 - k * .184, .024 + k * .044, .547 + k * .131, "brass", n=2, e=3, r=(0, 0, -.16))



def ladder_of_letters(g):
    g.ao = .385
    board(g, 5.048, 6.548, .158, 0, 3.575, -.659, "102C34", "pine_lo")
    board(g, 5.564, .545, 1.654, 0, .2725, 0, "0F3939", "spruce", .076)
    board(g, 5.268, .495, 1.551, 0, 6.896, 0, "spruce", "velvet_lo")
    board(g, 5.431, .088, 1.636, 0, 7.16, 0, "brass", "lemon")
    board(g, 5.6, .218, 1.71, 0, 7.299, 0, "spruce", "jade", .048, top=1.036)
    for k in (-1, 1):
        x = k * 2.462
        board(g, .423, 6.232, 1.498, x, 3.595, 0, "spruce", "238465", .046)
        panel(g, x, 3.614, .756, .065, 5.591, "gold")
        for y in (.668, 6.517):
            board(g, .507, .25, 1.588, x, y, 0, "velvet_lo", "jade")
            panel(g, x, y, .802, .496, .068, "brass")
        board(g, .167, .186, .355, x, 6.609, .899, "brass")
        g.disc(.104, .08, x, 6.609, 1.045, "gold", seg=6, b=0)
    for i in range(4):
        y = .545 + i * 1.56
        if i:
            board(g, 4.552, .161, 1.312, 0, y - .0805, .09, "walnut_hi", "oak")
        g.books(-.757 if i == 1 else -2.226, 2.219 if i % 2 else .722, y, .624, 1.31 if i < 3 else 1.273, 1.119,
                ("wine", "denim", "terracotta", "velvet_hi", "mustard", "burgundy", "birch", "jade"), wide=(.215, .323))
        if i < 3:
            for j, c in enumerate([("wine", "teal", "mustard", "denim"), ("denim", "coral", "velvet"), ("mustard", "denim", "wine")][i]):
                with g.at(-1.503 if i == 1 else 1.477, y + .133 + j * .266, .125, (0, .09 * (j - 1), 0)):
                    board(g, 1.274 - .046 * j, .266, 1.032, 0, 0, 0, c)
                    panel(g, 0, 0, .523, 1.132 - .046 * j, .153, "paper")
    for k in (-1, 1):
        panel(g, k * 1.288, 6.928, .784, 1.908, .031, "brass")
        for x in (.251, 2.337):
            with g.at(k*x, 6.928, .787, (0, 0, PI/4)):
                panel(g, 0, 0, 0, .114, .114, "gold")
    with g.at(0, 6.928, .791, (0, 0, PI/4)):
        board(g, .251, .251, .063, 0, 0, 0, "gold", b=.017)
        panel(g, 0, 0, .039, .138, .138, "spruce")
    g.rod((-2.631, 6.606, 1.014), (2.631, 6.606, 1.014), .072, "gold", seg=8)
    for x in (-1.489, -.195):
        board(g, .155, 6.491, .182, x, 3.426, 1.24, "copper", "tan_hi", .037, r=(-.078, 0, 0))
        for y, z in ((.17, 1.5), (6.611, .998)):
            g.disc(.165, .174, x, y, z, "brass", seg=9, b=.021)
            g.disc(.079, .06, x, y, z + .087, "lemon", seg=7, b=0)
    for i in range(8):
        y, z = .761 + i * .77, 1.449 - i * .06
        board(g, 1.165, .119, .204, -.842, y, z, "tan", "birch")
        for x in (-1.489, -.195):
            g.quad([(x+.035*np.cos(a), y+.035*np.sin(a), z+.1) for a in np.arange(6)*PI/3], "gold")



def moon(g):
    # A crescent drawn between two arcs, with two hills below.
    with g.at(0, 3.34, -1.054):
        g.lathe([(1.373, 0), (1.314, .1), (1.226, .1), (1.202, .014)], col="gold", r=(PI/2, 0, 0), seg=18, b=0)
        m = g.mark()
        g.quad([(1.225 * np.cos(a), 1.225 * np.sin(a), .04) for a in np.arange(18) * PI/9], "night")
        g.shade(m, "5655AC", "12193D")
        with g.at(-.27, .246, .06, (0, 0, .5)):
            arc = np.linspace(1.276, 5.007, 11)
            outer = [(.561 * np.cos(a), .561 * np.sin(a), 0) for a in arc]
            inner = [(.344 + .566 * np.cos(a), .566 * np.sin(a), 0) for a in np.linspace(1.896, 4.387, 11)]
            for i in range(10):
                p = [outer[i], outer[i+1]]
                if i < 9:
                    p.append(inner[i+1])
                if i:
                    p.append(inner[i])
                g.quad(p, "FFCF6D", "glow")
        for x, y, w in ((.438, .432, .123), (.77, -.096, .079), (-.635, -.446, .08), (.1, .871, .061), (-.917, .168, .047), (.21, -.426, .041)):
            g.quad([(x-w, y, .072), (x, y-w*1.5, .072), (x+w, y, .072), (x, y+w*1.5, .072)], "FFCA59", "glow")
        for i, c in enumerate(("5556A5", "263267")):
            z = .054 + i*.015
            ridge = [(-1.036, -.417), (-.77, -.527), (-.39, -.72), (0, -.599), (.43, -.443), (.78, -.452), (1.056, -.36)]
            for j, ((x, y), (u, v)) in enumerate(zip(ridge, ridge[1:])):
                floor = lambda a: -np.sqrt(1.223**2 - a*a)
                g.quad([(x, floor(x), z), (u, floor(u), z), (u, v - .181*i, z), (x, y - .181*i, z)], c)


def book_nook(g):
    g.ao = .331
    board(g, 6.299, .9, 2.784, 0, .45, .096, "793527", "tan_hi", .081)
    panel(g, 0, .24, 1.497, 6.08, .062, "gold")
    board(g, 6.03, 4.644, .148, 0, 3.195, -1.128, "6C292F", "B66132")
    board(g, 6.168, .183, 2.514, 0, 5.56, .011, "copper", "oak", .041)
    for k in (-1, 1):
        for x in (1.92, 2.955):
            board(g, .179, 4.581, 2.424, k*x, 3.187, 0, "walnut_hi", "tan_hi")
            panel(g, k*x, 3.173, 1.223, .046, 4.531, "gold")
        for i in range(4):
            y = .9 + 1.136*i
            if i:
                board(g, .883, .124, 1.823, k*2.44, y-.062, .299, "tan", "birch")
            if i == (1 if k == 1 else 2):
                for j, c in enumerate(("teal", "mustard", "wine")):
                    board(g, .696 - .053*j, .197, .731, k*2.427, y+.0985+.197*j, .738, c)
                    panel(g, k*2.427, y+.105+.197*j, 1.11, .586-.053*j, .104, "paper")
            else:
                g.books(2.44*k-.41, 2.44*k+.407, y, 1.107, .968, .855, FOLIOS, lean=False, wide=(.20, .237))
    # A continuous curved roof from the front eave to the rear gable.
    roof = [(-3.075, 5.637), (-2.877, 6.049), (-2.307, 6.53), (-1.382, 6.836), (0, 6.966),
            (1.382, 6.836), (2.307, 6.53), (2.877, 6.049), (3.075, 5.637)]
    g.quad([(x, y, -1.19) for x, y in roof], "walnut")
    g.quad([(x, y-.112, -1.027) for x, y in reversed(roof)], "walnut_hi")
    for k in (-1, 1):
        panel(g, k*1.49, .546, 1.498, 2.872, .418, "A55029")
        panel(g, k*1.49, .546, 1.504, 2.8, .358, "C2753A")
        board(g, .487, .091, .078, k*1.49, .572, 1.537, "brass", "gold")
    for (x, y), (u, v) in zip(roof, roof[1:]):
        g.quad([(x, y, 1.247), (u, v, 1.247), (u, v, -1.19), (x, y, -1.19)], "tan")
        g.quad([(x, y-.132, -1.027), (u, v-.132, -1.027), (u, v-.132, 1.247), (x, y-.132, 1.247)], "walnut_hi")
        g.quad([(x, y-.132, 1.247), (u, v-.132, 1.247), (u, v, 1.247), (x, y, 1.247)], "gold")
    g.books(-1.778, 1.766, 5.6515, 1.133, .945, .864, FOLIOS, wide=(.205, .271))
    arch = [(1.845*np.cos(a), 4.069+1.369*np.sin(a), 1.216) for a in np.linspace(PI, 0, 11)]
    g.tube(arch, .138, "gold", seg=5, caps=False)
    for a, b in zip(arch, arch[1:]):
        g.quad([a, b, (b[0], 5.526, 1.2), (a[0], 5.526, 1.2)], "copper")
    moon(g)
    g.cushion(3.732, .666, 2.421, 0, 1.198, .298, "velvet_lo", "velvet_hi", n=3, e=6.2, dent=.048)
    for x in (-1.19, -.396, .396, 1.19):
        g.quad([(x+.068*np.cos(a), 1.194+.068*np.sin(a), 1.514) for a in np.arange(7)*2*PI/7], "gold")
    for k in (-1, 1):
        with g.at(1.037*k, 1.997, -.136 if k < 0 else -.034, (-.286, -.286*k, .212*k if k == 1 else -.384)):
            g.cushion(1.331, 1.259, .711, col="wine" if k == 1 else "mustard_lo", hi="rose_hi" if k == 1 else "lemon", n=3, e=3.55)
            g.quad([(.08*np.cos(a), .08*np.sin(a), .356) for a in np.arange(7)*2*PI/7], "gold")
        with g.at(k*1.375, 3.742, .997):
            g.tube([(0, .644, 0), (0, 1.776, 0)], .031, "brass", seg=4, caps=False)
            g.lathe([(.079, 0), (.293, .119), (.245, .168)], col="brass", seg=7, b=0)
            g.lathe([(.238, .159), (.25, .649)], col="FFAB37", seg=7, mat="glow")
            g.lathe([(.305, .627), (.075, .821)], col="gold", seg=7)
            g.lathe([(0, -.087), (.08, .01)], col="gold", seg=7)
        with g.at(2.37*k, 5.6515, .768):
            g.lathe([(.17, 0), (.219, .284), (0, .285)], col="teal", seg=7, b=0)
            g.tube([(0, .28, 0), (0, .323, .529), (0, -.462, .598)], .029, "jade", seg=3, caps=False)
            for i in range(3):
                g.leaf((0, .263, 0), (i - 1.45, .62, .76), .397, .206, .317, "jade", "lime", "rib", "leaflet", thin=True)
            for i in range(5 if k == 1 else 6):
                g.leaf((0, .297 - i*.136, .567), ((-1)**i, -.774, .254), .372, .296, .21, "jade", "lime", "rib", "lance", roll=1.48, thin=True)



def cube(g, lo, hi):
    def loop(w, h, r, z):
        return [(x, .65 + y, z) for x, y in ((w-r, h), (-w+r, h), (-w, h-r), (-w, -h+r),
                                             (-w+r, -h), (w-r, -h), (w, -h+r), (w, h-r))]
    outer = loop(.718, .65, .062, 0)
    lip = loop(.718, .65, .062, 1.013)
    edge = loop(.692, .624, .047, 1.047)
    inner = loop(.589, .526, .025, 1.047)
    back = loop(.589, .526, .025, .062)
    for a, b, c in ((outer, lip, lo), (lip, edge, hi), (edge, inner, hi), (inner, back, lo)):
        for j in range(8):
            g.quad([a[j-1], a[j], b[j], b[j-1]], c)
    g.quad(back, "8D5342")


def cube_route(g):
    g.ao = .342
    for i in range(6):
        x = (i % 3 - 1) * 1.451
        y = i // 3 * 1.319 + (.362 if x == 0 else 0)
        with g.at(x, y, 0):
            cube(g, *(("velvet", "teal"), ("terracotta", "terracotta_hi"), ("mustard_lo", "mustard"))[(0, 1, 2, 2, 0, 1)[i]])
            if i in (0, 4):
                g.books(-.568, .571, .124, .936, .945, .789, FOLIOS, lean=i == 4, wide=(.171, .212))
            if i == 2:
                stack(g, .002, .124, .543, .989, .193, ("denim", "teal", "rose", "wine"))
    with g.at(0, .485, .476, (0, -.044, 0)):
        board(g, .955, .523, .484, 0, .2615, 0, "ink", "charcoal_hi", .05)
        board(g, .955, .174, .495, 0, .557, 0, "tan", "birch", .028)
        board(g, .344, .127, .32, .072, .693, 0, "slate", top=.648)
        panel(g, .072, .563, .255, .192, .113, "ink")
        panel(g, -.321, .557, .254, .11, .074, "paper")
        g.cyl(.058, .056, -.31, .661, 0, "coral", seg=7, b=.01)
        g.disc(.258, .219, .045, .295, .331, "charcoal_hi", seg=12, b=.029)
        g.disc(.212, .061, .045, .295, .444, "gold", seg=12, b=.012)
        g.disc(.177, .061, .045, .295, .472, "night", seg=12, b=.02)
        g.disc(.055, .013, -.019, .369, .505, "pool", seg=7, b=0)
        for i in range(5):
            panel(g, -.333, .104+i*.071, .249, .134, .029, "slate")
    m = g.mark()
    g.lathe([(.193, 0), (.328, .184), (.365, .343), (.308, .498), (.119, .698), (.12, .766),
             (.195, .883), (.132, .893), (.094, .772)], -1.45, 1.443, .543, "wine", seg=10, b=.018)
    g.shade(m, "wine", "rose_hi")
    g.lathe([(.364, .293), (.371, .343)], -1.45, 1.443, .543, "gold", seg=10)
    g.lathe([(.177, .834), (.198, .88), (.132, .895)], -1.45, 1.443, .543, "gold", seg=10, b=0)
    g.lathe([(.356, .374), (.341, .41)], -1.45, 1.443, .543, "rose_hi", seg=10)
    with g.at(1.345, 1.443, .556, (0, -.511, 0)):
        m = g.mark()
        g.lathe([(.231, 0), (.287, .147), (.264, .275), (.168, .519)], col="night", seg=9)
        g.pil(.547, .411, .483, 0, .669, .05, "night", n=2, e=2.68, r=(0, 0, .08))
        for k in (-1, 1):
            g.ext([(.056*k, .795), (.214*k, 1.014), (.258*k, .712)], .155, z=.089, col="night", b=.018)
            g.ball(.132, .118, .188, k*.108, .061, .23, "night")
        g.tube([(.117, .148, -.117), (.321, .104, -.135), (.489, .191, -.117), (.502, .437, -.088), (.444, .512, .015)], .065, "night", seg=5, sub=2)
        g.shade(m, "171D3F", "515F97")
        for k in (-1, 1):
            g.quad([(.128*k, .817, .169), (.217*k, .794, .169), (.203*k, .942, .169)][::k], "rose")
        g.cyl(.202, .068, 0, .475, .02, "gold", seg=9, b=.01)
        g.ball(.088, .099, .077, 0, .426, .212, "lemon")


def overdue(g):
    g.ao = .285
    for i, (c, w, d, a) in enumerate((("denim", 1.604, 1.172, -.093), ("mustard", 1.51, 1.034, .197),
                                      ("wine", 1.58, 1.178, -.034), ("velvet", 1.463, 1.088, -.209), ("coral", 1.443, 1.076, .079))):
        with g.at(.028 * np.sin(i*2.4), i*.18+.09, 0, (0, a, 0)):
            # The spine curls over the two boards. Paper shows on three sides.
            board(g, w-.092, .135, d-.062, .011, 0, 0, "EAD4AA", "white")
            for k in (-1, 1):
                board(g, w-.09, .024, d, .038, k*.077, 0, c, b=.009 if i == 4 and k == 1 else 0)
            with g.at(-w/2+.079, 0, 0):
                g.ext([(.044, -.093), (-.026, -.093), (-.078, -.041), (-.078, .041), (-.026, .093), (.044, .093)], d+.006, col=c, b=.012)
                for z in (-.359, .359):
                    g.quad([(-.081, -.041, z-.029), (-.081, -.041, z+.029), (-.081, .041, z+.029), (-.081, .041, z-.029)], "gold")
    ribbon = [(.368, .447, .546), (.373, .444, .653), (.363, .397, .68), (.306, .129, .692)]
    for (x, y, z), (u, v, w) in zip(ribbon, ribbon[1:]):
        g.quad([(u-.063, v, w), (u+.063, v, w), (x+.063, y, z), (x-.063, y, z)], "cherry")
    for k in (-1, 1):
        g.quad([(.243 if k == -1 else .369, .129, .692), (.306+k*.065, .059, .694), (.306, .129, .692)], "cherry")
    with g.at(-.227, .918, .251, (0, -.062, 0)):
        for k in (-1, 1):
            g.ring(.19, .022, k*.24, 0, 0, "ink", seg=16, side=4, r=(PI/2, 0, 0))
            g.tube([(k*.429, 0, 0), (k*.45, .003, -.068), (k*.439, -.003, -.447),
                    (k*.394, -.004, -.529), (k*.297, -.003, -.56)], .019, "brass", seg=5, sub=2)
            g.cyl(.037, .054, k*.432, 0, 0, "gold", seg=6, b=.006)
        g.tube([(-.051, 0, 0), (0, .029, -.036), (.051, 0, 0)], .018, "brass", seg=5, sub=3)
    with g.at(.433, .899, -.175, (0, -.202, 0)):
        m = g.mark()
        g.lathe([(.155, 0), (.189, .032), (.212, .142), (.231, .406), (.222, .442), (.194, .44), (.181, .344)], col="teal", seg=15, b=.011)
        g.shade(m, "velvet", "mint")
        g.lathe([(.23, .376), (.233, .408)], col="cream", seg=15)
        g.lathe([(.193, .398), (0, .389)], col="walnut_lo", seg=15)
        g.tube([(.192, .334, 0), (.319, .36, 0), (.376, .254, 0), (.315, .152, 0), (.182, .117, 0)], .045, "teal", seg=6, sub=2, caps=False)
        for k in (-1, 1):
            x = k*.068
            g.tube([(x, .397, 0), (x+.037, .476, 0), (x-.016, .577, 0), (x+.029, .687+.042*k, 0)], .019, "white", seg=4, sub=3, r2=.006)
