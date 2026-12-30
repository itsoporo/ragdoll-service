"""The water pieces. Drawn first in design/art/decor_water/water.py. One function per piece, see kit.py.
Their falling water, spray and glass are added in the game (client/DecorLife), at the same numbers with x and z turned round;
the painted water below it is what a picture, a phone on its last legs and Reduced Motion show."""
from math import cos, sin

from kit import PI, np
from tables import turned


def oval(g, rx, rz, h, y, col, x=0, z=0, seg=20, b=.03):
    g.ext([(rx * cos(2 * PI * i / seg), rz * sin(2 * PI * i / seg)) for i in range(seg)], h, x, y, z, col, b=b, r=(PI / 2, 0, 0))


def rock(g, w, h, d, x, y, z, lo, hi, n=3, turn=0.0):
    """A boulder: a cushion knocked out of shape, pale where the light falls."""
    s = g.mark()
    g.pil(w, h, d, x, y, z, lo, n=n, e=2.7, r=(0, turn, 0))
    c = np.array([x, y, z])
    q = g.P[-1] - c
    g.P[-1] = c + q * (1 + .07 * np.sin(q[:, :1] * 7 + x * 9) * np.cos(q[:, 1:2] * 6 + z * 7))
    g.shade(s, lo, hi, power=.9)


def fall(g, x, y0, y1, z, w):
    """Painted water: a sheet from y0 down to y1 that bows out over its lip, white where it breaks."""
    rows = [(y0 + .015, z - .16, "pool"), (y0 - .03, z - .03, "white"), ((y0 + y1) / 2, z, "pool"), (y1 + .06, z + .02, "pool"), (y1, z + .05, "white")]
    for (a, p, c), (b, q, e) in zip(rows, rows[1:]):
        s = g.mark()
        g.quad([(x - w / 2, b, q), (x + w / 2, b, q), (x + w / 2, a, p), (x - w / 2, a, p)], c)
        g.shade(s, e, c)


def trickle_down(g):
    g.ao = .5
    with g.at(0, 0, 0, s=(1, 1, .76)):              # the oval tray
        s = g.mark()
        turned(g, [(.92, 0), (.96, .19), (1.05, .22), (1.07, .33)], 0, 0, 0, "blue", 18)
        g.shade(s, "night", "blue")
        turned(g, [(1.06, .32), (1.09, .36), (1.0, .39), (.98, .36)], 0, 0, 0, "gold", 18)
        turned(g, [(1.0, .37), (.7, .372), (.35, .374)], 0, 0, 0, "neon_blue", 18)
    rock(g, 1.15, 1.75, .7, -.25, .95, -.32, "slate", "stone", 4)
    rock(g, .6, 1.0, .6, .5, .6, -.25, "slate", "stone", 3, .4)
    rock(g, .5, .7, .55, -.68, .55, -.1, "slate", "stone", 3, .8)
    rock(g, 1.0, .85, .7, .1, .72, -.05, "slate", "stone", 3)
    rock(g, .95, .42, .6, -.15, .48, .2, "stone_lo", "stone", 3)
    rock(g, .3, .24, .3, .62, .42, .12, "stone_lo", "stone", 2)
    for x, y, z, rx, rz in ((-.2, 1.78, -.2, .28, .2), (.08, 1.14, .1, .34, .22), (-.12, .69, .32, .36, .2)):
        oval(g, rx, rz, .05, y, "pool", x, z, 10, .02)
    for x, y0, y1, z, w in ((-.18, 1.8, 1.15, .08, .32), (.08, 1.16, .7, .36, .42), (-.12, .71, .39, .56, .5)):
        fall(g, x, y0, y1, z, w)
    for x, y, z, w in ((-.62, .92, -.02, .4), (.62, 1.05, -.2, .42), (-.52, 1.66, -.3, .34), (.31, 1.2, -.05, .3)):
        g.pil(w, w * .45, w * .8, x, y, z, "moss", n=2, e=2.2)
    g.limb([(.52, 1.0, -.22), (.68, 1.4, -.2), (.5, 1.78, -.2)], [.09, .06, .035], "bark_lo", "bark_hi", seg=6, sub=3, lump=.12, flare=.4)
    g.pad(.76, 1.52, -.16, .52, .26, .46, leaves=14, size=.15)
    g.pad(.42, 1.93, -.2, .74, .36, .62, leaves=22, size=.16)
    # the duck bobs
    x, y, z = .56, .475, .44
    g.pil(.32, .19, .22, x, y, z, "lemon", "metal", n=2, e=2.2)
    g.ball(.09, .1, .12, x - .15, y + .06, z, "lemon", "metal", n=1)
    g.ball(.18, .18, .17, x + .09, y + .15, z, "lemon", "metal", n=2)
    g.ball(.11, .04, .09, x + .19, y + .13, z, "clay", "metal", n=1)
    for e in (-1, 1):
        g.ball(.035, .04, .025, x + .135, y + .185, z + e * .068, "ink", "metal", n=1)
    g.motion = dict(kind="slide", axis=(0, 1, 0), pivot=(x, y, z), seconds=2.6, amplitude=.022)


def slow_rinse(g):
    g.ao = .5
    s = g.mark()
    g.box(4.4, .86, 1.66, 0, .5, 0, "walnut", b=.08)
    g.shade(s, "walnut_lo", "walnut")
    g.box(4.1, .14, 1.45, 0, .07, 0, "shadow", b=0)
    for z in (-.84, .84):
        g.box(4.48, .1, .1, 0, .93, z, "gold", b=.03)
    for x in (-2.19, 2.19):
        g.box(.1, .1, 1.6, x, .93, 0, "gold", b=.03)
    g.box(4.3, .05, 1.6, 0, .925, 0, "pool", b=0)
    for i in range(6):                              # split slate, every other course proud of the last
        s = g.mark()
        g.box(3.75, .8, .5, 0, 1.36 + i * .81, -.36 + .045 * (i % 2), "slate", b=.035)
        g.shade(s, "charcoal", "slate")
        for k in range(3):
            x = -1.5 + (i * 1.27 + k * 1.05) % 3.0
            g.quad([(x, 1.2 + i * .81 + k * .13, -.103 + .045 * (i % 2)), (x + .7, 1.21 + i * .81 + k * .13, -.103 + .045 * (i % 2)),
                    (x + .7, 1.235 + i * .81 + k * .13, -.103 + .045 * (i % 2)), (x, 1.225 + i * .81 + k * .13, -.103 + .045 * (i % 2))], "charcoal_hi")
    for a in (-1, 1):
        s = g.mark()
        g.box(.36, 5.4, .74, a * 2.0, 3.6, -.25, "walnut", b=.06)
        g.shade(s, "walnut_lo", "walnut_hi")
        g.box(.42, .16, .8, a * 2.0, 1.1, -.25, "gold", b=.03)
    s = g.mark()
    g.box(4.44, .6, 1.2, 0, 6.48, -.1, "walnut", b=.1)
    g.shade(s, "walnut", "walnut_hi")
    g.box(3.7, .1, 1.0, 0, 6.15, .0, "gold", b=.03)
    g.tube([(-1.78, 5.98, .3), (1.78, 5.98, .3)], .085, "gold", seg=8)
    for a in (-1, 1):
        g.tube([(a * 1.78, 5.98, .3), (a * 1.8, 5.98, -.1)], .085, "gold", seg=6)
    for i in range(5):
        turned(g, [(0, 0), (.19, .02), (.07, .14), (.07, .24)], -1.3 + i * .65, 5.7, .3, "gold", 8)
    # painted water: streaks on the slate, foam at its foot
    for i in range(11):
        x, w = -1.5 + i * .3, .07 + .05 * ((i * 7) % 3)
        top, low = 5.6 - .5 * ((i * 5) % 4) * .4, 1.0 + .3 * ((i * 3) % 4)
        s = g.mark()
        g.quad([(x - w, low, -.045), (x + w, low, -.045), (x + w * .6, top, -.045), (x - w * .6, top, -.045)], "pool")
        g.shade(s, "white", "pool")
    g.pil(3.2, .12, .3, 0, .97, .1, "white", n=3, e=3)
    for i in range(7):
        k = 1 + .3 * ((i * 3) % 4) / 3
        rock(g, .42 * k, .24 * k, .34 * k, -1.7 + i * .57, 1.0, .53 + .12 * sin(i * 2.3), ("slate", "stone_lo", "charcoal_hi")[i % 3], ("stone_lo", "stone", "stone")[i % 3], 2, i)
    for a in (-1, 1):
        for k in range(8):
            g.leaf((a * (1.9 - .05 * (k % 3)), .92, .42 - .11 * k), (a * (.03 - .05 * (k % 3)), 1, .1 - .03 * k), 1.35 + .35 * (k * 5 % 4), .17, .06, "palm_lo", "palm_hi", shape="blade", thin=True, roll=k * .7)


def swimmer(g, a, y, col, belly, fin, k):
    """Nose first round the tank: g.motion turns it with a falling angle (kit axes, seen from above)."""
    with g.at(1.2 * cos(a), y, 1.2 * sin(a), (0, PI / 2 - a, 0), k):
        s = g.mark()
        g.pil(.62, .42, .24, 0, 0, 0, col, "metal", n=2, e=2.0)
        g.shade(s, belly, col)
        for h in (-1, 1):
            f = [(-.26, 0, 0), (-.56, h * .26, 0), (-.46, h * .03, 0)]
            g.quad(f if h < 0 else f[::-1], fin, "metal")
        g.quad([(.1, .19, 0), (-.06, .34, 0), (-.2, .3, 0), (-.18, .14, 0)], fin, "metal")
        g.quad([(.02, -.19, 0), (-.14, -.13, 0), (-.18, -.3, 0)], fin, "metal")
        for e in (-1, 1):
            g.quad([(.17 + .06 * cos(t), .05 + .065 * sin(t), e * .112) for t in np.arange(6)[::e] * PI / 3], "white", "metal")
            g.quad([(.185 + .03 * cos(t), .05 + .04 * sin(t), e * .118) for t in np.arange(6)[::e] * PI / 3], "ink", "metal")


def round_trip(g):
    g.ao = .5
    s = g.mark()
    turned(g, [(1.5, 0), (1.62, .1), (1.62, .3), (1.5, .42), (1.5, 1.22), (1.68, 1.36), (1.68, 1.48), (1.5, 1.52)], 0, 0, 0, "walnut", 15)
    g.shade(s, "walnut_lo", "walnut_hi")
    turned(g, [(1.56, 1.5), (1.2, 1.63), (.7, 1.66)], 0, 0, 0, "birch", 15)
    s = g.mark()
    g.lathe([(.8, 1.6), (.8, 5.15)], col="pool", seg=16)
    g.shade(s, "blue", "pool", power=1.4)
    for y, r in ((1.53, 1.6), (5.12, 1.6)):
        g.ring(r, .065, 0, y, 0, "gold", seg=15, side=3, r=(PI / 2, 0, 0))
    for i in range(6):
        a = i * PI / 3 + PI / 6
        g.box(.1, .78, .1, 1.5 * cos(a), .83, 1.5 * sin(a), "gold", b=0, r=(0, -a, 0))
    for i in range(4):
        a = i * PI / 2 + PI / 4
        g.tube([(1.6 * cos(a), 1.5, 1.6 * sin(a)), (1.6 * cos(a), 5.12, 1.6 * sin(a))], .045, "gold", seg=5, caps=False)
    for i in range(5):                              # the reef, kept low under the fish
        a, c = i * PI / 2.5, ("coral", "lilac", "pink", "clay", "iris")[i]
        for k in (-1, 0, 1):
            top = .75 - .2 * abs(k)
            g.tube([(.96 * cos(a), 1.6, .96 * sin(a)), (1.02 * cos(a + k * .2), 1.6 + top * .55, 1.02 * sin(a + k * .2)), (.98 * cos(a + k * .3), 1.6 + top, .98 * sin(a + k * .3))], .1, c, seg=3, r2=.06, caps=False)
        b = a + PI / 5
        for k in (-1, 1):
            g.leaf((.9 * cos(b + k * .08), 1.6, .9 * sin(b + k * .08)), (.05 * cos(b), 1, .05 * sin(b)), 1.0 + .35 * ((i + k) % 3), .2, .03, "jade", "lime", shape="leaflet", thin=True, roll=k * .5 + PI / 2 - b)
        g.pil(.2, .13, .18, 1.32 * cos(b), 1.62, 1.32 * sin(b), ("stone", "stone_lo")[i % 2], n=1, e=2)
    for i, (c, belly, f, y, k) in enumerate((("clay", "lemon", "amber", 3.0, 1.1), ("lemon", "white", "amber", 3.95, .85), ("lilac", "white", "iris", 2.7, .8),
                                             ("mint", "white", "teal", 4.45, .95), ("pink", "white", "cherry", 3.45, .9))):
        swimmer(g, i * 2 * PI / 5 + 1.2, y, c, belly, f, k)
    s = g.mark()
    turned(g, [(1.45, 5.12), (1.66, 5.16), (1.68, 5.42), (1.3, 5.62), (.5, 5.7), (0, 5.71)], 0, 0, 0, "walnut", 15)
    g.shade(s, "walnut", "walnut_hi")
    for k in range(-3, 4):                          # a scallop shell
        with g.at(0, 5.66, 0):
            g.leaf((.05 * k, 0, 0), (sin(k * .42), cos(k * .42), 0), .72, .3, 0, "rose", "rose_hi", shape=[(0, .3), (.7, 1), (1, .5)], thin=True, fold=.25)
    g.pil(.5, .2, .4, 0, 5.72, 0, "gold", n=2, e=2.4)
    g.motion = dict(kind="spin", axis=(0, 1, 0), pivot=(0, 3.5, 0), seconds=16)
