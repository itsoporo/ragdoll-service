"""The tables. Drawn first in design/art/decor_more/tables.py. One function per piece, see kit.py."""
from kit import PI, mix, np, paint


def mug(g, c, x, y, z, r=.17, h=.34, a=0.0, seg=10, full="walnut_lo"):
    turned(g, [(r * .8, 0), (r, h * .3), (r, h), (r * .82, h), (r * .8, h * .8)], x, y, z, c, seg)
    g.quad([(x + r * .81 * np.cos(-t), y + h * .9, z + r * .81 * np.sin(-t)) for t in np.linspace(0, 2 * PI, seg, endpoint=False)], full)
    with g.at(x, y, z, (0, a, 0)):
        g.tube([(r * .9, h * .82, 0), (r * 1.55, h * .78, 0), (r * 1.6, h * .4, 0), (r * .92, h * .24, 0)], .035, c, seg=5, sub=2, caps=False)


def turned(g, prof, x, y, z, col, seg=10, r=(0, 0, 0)):
    """A turned profile with one soft ring per point: half the triangles of g.lathe, which rounds every corner."""
    q = np.array(prof, float)
    t = np.gradient(q, axis=0)
    V, N, T = [], [], []
    for i, ((rad, h), (dr, dh)) in enumerate(zip(q, t)):
        for j in range(seg):
            a = 2 * PI * j / seg
            V.append((rad * np.cos(a), h, rad * np.sin(a)))
            N.append((dh * np.cos(a), -dr, dh * np.sin(a)))
            if i:
                o, k = i * seg, (j + 1) % seg
                T += [(o - seg + j, o - seg + k, o + k), (o - seg + j, o + k, o + j)]
    N = np.array(N) + 1e-9
    with g.at(x, y, z, r):
        g.add(V, N, T, col)


def plank(g, w, h, d, y, col, r=.5, seg=3, b=.05):
    """A round-cornered board lying flat."""
    pts = []
    for sx, sz, a0 in ((1, 1, 0), (-1, 1, PI / 2), (-1, -1, PI), (1, -1, 3 * PI / 2)):
        pts += [(sx * (w / 2 - r) + r * np.cos(a0 + k * PI / 2 / seg), sz * (d / 2 - r) + r * np.sin(a0 + k * PI / 2 / seg)) for k in range(seg + 1)]
    g.ext(pts, h, 0, y, 0, col, b=b, r=(PI / 2, 0, 0))


def slow_coffee(g):
    g.ao = .45
    plank(g, 3.85, .24, 2.15, 1.42, "walnut_hi", .55, 4, .07)
    plank(g, 3.0, .12, 1.45, .58, "walnut", .3, 2, .03)
    for i, (z, k) in enumerate(((-.62, .8), (-.1, 1.1), (.5, .7))):         # the grain
        for x0, x1 in ((-1.6, -.2), (.1, 1.5)):
            g.quad([(x0 * k, 1.546, z + .02), (x1 * k, 1.546, z + .015), (x1 * k, 1.546, z - .015), (x0 * k, 1.546, z - .02)], "walnut")
    for a in (-1, 1):
        for b in (-1, 1):
            g.tube([(a * 1.32, 1.34, b * .66), (a * 1.62, 0, b * .9)], .15, "walnut", seg=8, r2=.085)
            g.tube([(a * 1.585, .16, b * .872), (a * 1.622, 0, b * .902)], .098, "gold", seg=8, r2=.092)
    for i, (c, x, a) in enumerate((("coral", -.5, -.12), ("teal", -.42, .1), ("cream", -.46, .02))):
        g.box(1.15, .07, .82, x, .68 + i * .075, .08, c, b=.02, r=(0, a, 0))
    g.box(.5, .012, .34, -.46, .87, .08, "mustard", b=0, r=(0, .02, 0))
    g.box(.75, .16, .55, .7, .72, .0, "denim", b=.03, r=(0, -.2, 0))
    mug(g, "teal", 1.0, 1.54, .3, .2, .38, -.6)
    g.lathe([(0, 0), (.32, 0), (.5, .07), (.46, .08), (.3, .03)], -.85, 1.54, .15, "white", seg=14)
    for k, (x, z, y, t) in enumerate(((-.98, .05, .04, 0), (-.72, .08, .04, 0), (-.86, .32, .04, 0), (-.84, .13, .1, .25))):
        g.cyl(.17, .07, x, 1.55 + y + .02, z, "oak", seg=9, r=(t, k, 0), b=.02)
        g.ball(.05, .03, .05, x + .05, 1.55 + y + .06, z + .03, "walnut_lo", n=1)
        g.ball(.05, .03, .05, x - .06, 1.55 + y + .06, z - .04, "walnut_lo", n=1)
    # an open book, face up
    with g.at(.12, 1.55, -.4, (0, .25, 0)):
        for a in (-1, 1):
            q = [(0, .05), (.12, .1), (.3, .09), (.46, .05)]
            for (x0, y0), (x1, y1) in zip(q, q[1:]):
                p = [(a * x0, y0, .32), (a * x1, y1, .32), (a * x1, y1, -.32), (a * x0, y0, -.32)]
                g.quad(p if a > 0 else p[::-1], "paper")
            for k in range(3):
                p = [(a * .14, .104, -.18 + k * .15), (a * .38, .084, -.18 + k * .15), (a * .38, .084, -.215 + k * .15), (a * .14, .104, -.215 + k * .15)]
                g.quad(p if a > 0 else p[::-1], "ash")
        g.box(1.0, .035, .7, 0, .02, 0, "cherry", b=0)


def stump_speech(g):
    seg, rows = 20, [(0, 1.02), (.12, .92), (.34, .8), (.8, .72), (1.3, .72), (1.68, .76), (1.78, .72)]
    V, N, C, T = [], [], [], []
    for i, (y, r) in enumerate(rows):
        for j in range(seg):
            a = 2 * PI * j / seg
            root = max(0, np.cos(a * 5 + .6)) ** 2 * max(0, 1 - y / .55) * .3
            groove = .05 * (j % 2) * (y < 1.7)
            k = r + root - groove
            V.append((k * np.cos(a), y, k * np.sin(a)))
            N.append((np.cos(a), .25 if y < .3 else 0, np.sin(a)))
            C.append(mix(paint("bark_lo"), paint("bark_hi"), (0 if j % 2 else .5) + .3 * y / 1.8))
        if i:
            o = i * seg
            T += [t for j in range(seg) for t in ((o - seg + j, o - seg + (j + 1) % seg, o + (j + 1) % seg), (o - seg + j, o + (j + 1) % seg, o + j))]
    g.add(V, N, T, np.array(C))
    r0 = .74
    for r1, c in ((.62, "bark_hi"), (.56, "birch"), (.42, "straw"), (.38, "birch"), (.24, "straw"), (.2, "birch"), (0, "straw")):       # the rings
        P = [(r * (1 + .05 * np.sin(3 * a + 1)) * np.cos(a), 1.79, r * (1 + .05 * np.sin(3 * a + 1)) * np.sin(a)) for r in (r0, r1) for a in np.linspace(0, 2 * PI, 14, endpoint=False)]
        g.add(P, [(0, 1, 0)] * 28, [t for j in range(14) for t in ((j, (j + 1) % 14, 14 + (j + 1) % 14), (j, 14 + (j + 1) % 14, 14 + j))], c)
        r0 = r1
    g.limb([(.6, 1.12, .3), (.86, 1.25, .42), (1.02, 1.42, .48)], [.19, .16, .15], "bark_lo", "bark_hi", seg=7, sub=2)
    g.ball(.24, .24, .24, 1.03, 1.44, .485, "birch", n=1)
    g.leaf((.9, 1.4, .45), (.2, 1, .6), .42, .22, .3, "leaf", "lime", "rib")
    for x, z, k, t in ((.52, .86, 1.0, .1), (.2, 1.0, .72, -.12), (.82, .62, .6, -.2), (-.78, .72, .55, .15)):
        with g.at(x, 0, z, (0, 0, t)):
            g.lathe([(.1 * k, 0), (.075 * k, .15 * k), (.07 * k, .34 * k)], col="cream", seg=7)
            g.lathe([(.07 * k, .3 * k), (.25 * k, .29 * k), (.245 * k, .36 * k), (.15 * k, .48 * k), (0, .53 * k)], col="cherry", seg=9, b=.01)
            for a, u in ((1.2, .16), (2.6, .17), (.1, .15), (4, .15)):
                g.ball(.07 * k, .03 * k, .07 * k, u * k * np.cos(a), .46 * k, u * k * np.sin(a), "white", n=1)
    g.pil(.5, .12, .4, -.75, .05, .85, "moss", n=2, e=2)
    mug(g, "white", -.2, 1.79, .12, .19, .32, -.8)
    g.leaf((.2, 1.82, -.15), (1, .12, .45), .42, .22, .15, "amber", "lemon", "clay")


def side_hustle(g):
    for y in (.72, 1.88):
        g.cyl(.97, .08, 0, y + .04, 0, "cream", seg=16, b=0)
        g.ring(.99, .055, 0, y + .08, 0, "gold", seg=18, side=4, r=(PI / 2, 0, 0))
    for k in range(3):
        a = k * 2 * PI / 3 + PI / 2 + .35
        x, z = 1.0 * np.cos(a), 1.0 * np.sin(a)
        g.tube([(x, 2.02, z), (x, .14, z)], .055, "gold", seg=6, caps=False)
        g.ball(.2, x=x, y=.1, z=z, col="brass", n=2)
        g.ball(.15, x=x, y=2.08, z=z, col="brass", n=1)
    s = g.mark()
    turned(g, [(.2, 0), (.34, .15), (.34, .33), (.14, .52), (.07, .62), (.07, .74)], -.25, 1.96, -.2, "jade", 12)
    g.shade(s, "jade", "mint")
    x, y, z, n = -.25, 2.55, -.2, 12
    for r0, r1, c0, c1, inner in ((.58, .33, "amber", "bulb", 1), (.55, .31, "bulb", "bulb", -1)):       # the shade: outside and inside
        P = [(x + r * np.cos(t), y + h, z + r * np.sin(t)) for r, h in ((r0, 0), (r1, .72)) for t in np.linspace(0, 2 * PI, n, endpoint=False)]
        N = [(inner * np.cos(t), .3 * inner, inner * np.sin(t)) for _ in range(2) for t in np.linspace(0, 2 * PI, n, endpoint=False)]
        T = [t for j in range(n) for t in ((j, (j + 1) % n, n + (j + 1) % n), (j, n + (j + 1) % n, n + j))]
        g.add(P, N, T, np.array([mix(paint(c0), paint(c1), h) * .92 for h in (0, 1) for _ in range(n)]), "glow")
    g.ball(.12, x=x, y=3.31, z=z, col="gold", n=1)
    g.lathe([(0, 0), (.12, 0), (.16, .34), (.14, .34), (.125, .22), (0, .22)], .45, 1.94, .35, "pool", seg=8, b=0)
    g.tube([(.42, 2.02, .36), (.62, 2.52, .3)], .022, "coral", seg=5)
    g.box(.9, .15, .62, .12, .86, .25, "plum", b=.03, r=(0, .35, 0))
    g.box(.8, .13, .56, .1, 1.0, .24, "mustard", b=.03, r=(0, .12, 0))
    top = g.pot(.2, .32, .78, "coral", rim="terracotta_hi", x=-.5, z=.15, seg=9, lip=.03)
    for i in range(7):
        a = i * 2.4
        g.leaf((-.5, top, .15), (np.cos(a), 1.3 - .1 * i, np.sin(a)), .42, .16, .35, "waxy", "lime", "rib", "lance", thin=True)


def chessman(g, kind, c, x, z, y, a=0.0):
    k = dict(pawn=.4, rook=.46, bishop=.6, queen=.72, king=.78, knight=.46)[kind]
    turned(g, [(.15, 0), (.14, .07), (.055, .16), (.05, k * .58), (.09, k * .64), (.04, k * .72)], x, y, z, c, 6)
    top = y + k * .68
    if kind == "pawn":
        g.ball(.18, x=x, y=top + .06, z=z, col=c, n=1)
    elif kind == "rook":
        g.cyl(.115, .16, x, top + .06, z, c, seg=6, b=0)
    elif kind == "bishop":
        turned(g, [(.05, 0), (.1, .09), (.05, .22), (.0, .28)], x, top - .02, z, c, 6)
    elif kind == "knight":
        g.ext([(-.1, 0), (.09, 0), (.07, .2), (.03, .32), (-.06, .27), (-.18, .18), (-.14, .11), (-.05, .12)], .12, x, top - .03, z, c, b=0, r=(0, a, 0))
    else:
        turned(g, [(.05, 0), (.125, .16), (.0, .2)], x, top - .02, z, c, 6)
        if kind == "king":
            g.box(.045, .16, .045, x, top + .25, z, "gold", b=0)
            g.box(.13, .045, .06, x, top + .26, z, "gold", b=0)
        else:
            g.ball(.09, x=x, y=top + .2, z=z, col="gold", n=1)


def your_move(g):
    g.ao = .45
    y = 2.24
    g.box(2.8, .2, 2.8, 0, 2.12, 0, "walnut", b=.06)
    g.box(2.55, .1, 2.55, 0, 1.98, 0, "walnut_lo", b=.03)
    n, c = 6, .385
    for i in range(n):                                   # an inlaid board, six by six
        for j in range(n):
            x, z = (i - n / 2) * c, (j - n / 2) * c
            if (i + j) % 2:
                g.quad([(x, y - .012, z + c), (x + c, y - .012, z + c), (x + c, y - .012, z), (x, y - .012, z)], "birch")
    e = n * c / 2
    g.quad([(-e, y - .016, e), (e, y - .016, e), (e, y - .016, -e), (-e, y - .016, -e)], "walnut_lo")
    for k in range(4):
        with g.at(r=(0, k * PI / 2, 0)):
            g.quad([(-1.24, y - .016, 1.24), (1.24, y - .016, 1.24), (1.19, y - .016, 1.19), (-1.19, y - .016, 1.19)], "gold")
    s = g.mark()
    turned(g, [(.42, .42), (.34, .54), (.19, .7), (.33, 1.02), (.33, 1.2), (.18, 1.44), (.2, 1.64), (.62, 1.93)], 0, 0, 0, "walnut", 12)
    g.shade(s, "walnut_lo", "walnut_hi")
    for k in range(3):
        a = k * 2 * PI / 3 + PI / 2
        d = np.array([np.cos(a), 0, np.sin(a)])
        g.tube([d * .2 + [0, .6, 0], d * .6 + [0, .52, 0], d * .95 + [0, .2, 0], d * 1.2 + [0, .1, 0]], .17, "walnut", seg=6, sub=1, r2=.1)
    at = lambda i, j: ((i - 2.5) * c, (j - 2.5) * c)
    for kind, col, i, j in (("king", "ink", 3, 0), ("rook", "ink", 0, 0), ("pawn", "ink", 1, 1), ("knight", "ink", 4, 2), ("pawn", "ink", 5, 1),
                            ("queen", "white", 2, 3), ("pawn", "white", 1, 4), ("king", "white", 3, 5), ("pawn", "white", 4, 4), ("bishop", "white", 0, 5)):
        x, z = at(i, j)
        chessman(g, kind, "charcoal" if col == "ink" else "white", x, z, y - .02, -.5)
    turned(g, [(.13, 0), (.12, .06), (.05, .14), (.05, .28)], 1.3, 2.33, .5, "charcoal", 6, r=(PI / 2, 0, .3))            # a taken pawn, lying
    g.ball(.17, x=1.27, y=2.31, z=.83, col="charcoal", n=1)


def tea_for_two(g):
    g.ao = .5
    g.cyl(1.06, .12, 0, 2.03, 0, "white", seg=18, b=0)
    g.ring(1.07, .045, 0, 2.03, 0, "gold", seg=18, side=3, r=(PI / 2, 0, 0))
    turned(g, [(.68, 0), (.64, .1), (.2, .2), (.09, .4), (.08, 1.6), (.2, 1.85), (.5, 1.96)], 0, 0, 0, "charcoal", 12)
    # a square cloth, its corners hanging over the edge
    k, m = 8, []
    for i in range(k):
        for j in range(k):
            x, z = (i / (k - 1) - .5) * 1.86, (j / (k - 1) - .5) * 1.86
            x, z = (x + z) * .7071, (z - x) * .7071
            r = np.hypot(x, z)
            over = max(0, r - 1.09)
            q = (1.09 + over * .25) / r if over else 1
            m.append((x * q, 2.125 - over * 1.35, z * q))
    T = [t for i in range(k - 1) for j in range(k - 1) for t in ((i * k + j, i * k + j + 1, i * k + k + j + 1), (i * k + j, i * k + k + j + 1, i * k + k + j))]
    from meshkit import smooth_normals
    V = np.array(m)
    N = smooth_normals(V, np.array(T))
    N *= np.sign((N * (V - [0, 1.2, 0])).sum(1, keepdims=True))
    for i in range(k - 1):                                   # gingham: every square its own colour, so the edges stay sharp
        for j in range(k - 1):
            q = [i * k + j, i * k + j + 1, i * k + k + j + 1, i * k + k + j]
            g.add(V[q], N[q], [(0, 1, 2), (0, 2, 3)], ("cream", "pink", "cherry")[i % 2 + j % 2])
    s = g.mark()
    turned(g, [(.2, 0), (.34, .12), (.36, .27), (.25, .43), (.14, .49)], -.1, 2.13, -.1, "teal", 10)
    turned(g, [(.17, .47), (.12, .54), (0, .57)], -.1, 2.13, -.1, "teal", 10)
    g.tube([(.2, 2.36, -.1), (.38, 2.42, -.1), (.44, 2.58, -.1), (.52, 2.64, -.1)], .075, "teal", seg=6, sub=1, r2=.04)
    g.tube([(-.38, 2.52, -.1), (-.66, 2.56, -.1), (-.68, 2.3, -.1), (-.43, 2.26, -.1)], .04, "teal", seg=4, sub=2, caps=False)
    g.shade(s, "teal", "mint")
    g.ball(.12, x=-.1, y=2.74, z=-.1, col="gold", n=1)
    for x, z, a in ((-.62, .42, 2.4), (.66, .12, -.4)):
        turned(g, [(.12, 0), (.25, .05), (.1, .03)], x, 2.135, z, "white", 10)
        mug(g, "white", x, 2.16, z, .13, .19, a, 7)
    g.cyl(.27, .03, .12, 2.15, .58, "gold", seg=10, b=0)
    turned(g, [(.19, 0), (.2, .17), (.14, .22), (0, .23)], .12, 2.16, .58, "pink", 8)
    g.ball(.11, x=.12, y=2.43, z=.58, col="cherry", n=1)
    for a, t in ((-1, .3), (1, 1.0)):
        x, z = a * 1.75, .12 * a
        turned(g, [(.48, 1.18), (.56, 1.28), (.5, 1.43), (.3, 1.5), (0, 1.52)], x, 0, z, "cherry", 12)
        g.ring(.52, .05, x, 1.2, z, "gold", seg=12, side=3, r=(PI / 2, 0, 0))
        g.ring(.43, .03, x, .5, z, "charcoal", seg=8, side=3, r=(PI / 2, 0, 0))
        for k in range(4):
            b = k * PI / 2 + t
            g.tube([(x + .34 * np.cos(b), 1.2, z + .34 * np.sin(b)), (x + .5 * np.cos(b), 0, z + .5 * np.sin(b))], .055, "charcoal", seg=5, caps=False)
