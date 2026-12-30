"""Indoor plants for the second collection. See design/art/decor_more/plants.py."""
from math import cos, sin

from kit import PI, aim, mix, np, paint, smooth_path, unit

PADDLE = [(0, 0), (.12, .69), (.34, 1), (.72, .95), (.91, .65), (1, 0)]
UP = np.array([0., 1., 0.])


def spoke(a, h, r):
    return aim(0, a)*r + UP*h


def sway(g, pivot, amplitude=.035, seconds=5.7, axis=(0, 0, 1)):
    g.motion = dict(kind="swing", axis=axis, pivot=pivot, amplitude=amplitude, seconds=seconds)


def monstera(g, p, a, i):
    # One half at a time, from midrib out. The first two lobes each
    # surround an open window. Subsequent cuts go through the margin.
    way, side = aim(-.04+.063*i, a), aim(0, a+PI/2)
    roll = .31*cos(2*i+.6)
    side = side*cos(roll)+np.cross(side, way)*sin(roll)
    length, width = 1.23-.012*i+.075*cos(a)**2, .66-.009*i
    for sign in (-1, 1):
        V, N, C, T = [], [], [], []

        def point(t, w):
            k = len(V)
            normal = unit(np.cross(side, way-UP*1.24*t))
            V.append(p+way*(length*t)-UP*(.62*length*t*t)+side*(width*w*sign)-normal*(.15*w*w))
            N.append(unit(normal+side*(sign*.5*w)))
            base = mix(paint("waxy_lo"), paint("lime" if i >= 8 else "waxy_hi"), .12+.82*max(t, 0))
            C.append(mix(base, paint("rib"), .42 if w == 0 else .02))
            return k

        # A narrow crease follows the arch. Alternating the depths of the
        # cuts avoids making the blade look like a symmetrical feather.
        ts = [0, .19, .41, .65, 1]
        spine = [point(t, 0) for t in ts]
        inner = [point(t, w) for t, w in zip(ts[:-1], [.15, .3, .24, .2])] + [spine[-1]]
        for j in range(4):
            u, v, b, c = spine[j], spine[j+1], inner[j], inner[j+1]
            T.append((u, v, b))
            if j < 3:
                T.append((b, v, c))
        skew = .045*sign*sin(i+1)
        for j, outline in enumerate([
                [(-.15, .48), (-.09, .8), (.045, .95), (.155+skew, 1)],
                [(.275+skew, 1), (.373+skew, .96), (.45+skew, .88)],
                [(.55+skew, .85), (.66+skew, .75), (.715+skew, .63)],
                [(.81+skew, .53), (.94, .23)]]):
            ring = [inner[j]]+[point(t, w) for t, w in outline]+[inner[j+1]]
            if j < 2:
                window = ([(.03, .32), (.004, .46), (.028, .59), (.082, .63), (.124, .51), (.109, .34)]
                          if j == 0 else [(.27, .36), (.29, .54), (.34, .65), (.375, .51), (.351, .34)])
                hole = [point(t, w) for t, w in window]
                for k, q in enumerate(ring):
                    b = (k+1)%len(ring)
                    T.extend([(q, ring[b], hole[k]), (hole[k], ring[b], hole[b])])
            else:
                T.extend((ring[0], ring[k], ring[k+1]) for k in range(1, len(ring)-1))
        g.add(V, N, T, np.array(C))


def swiss_cheese(g):
    g.pot(.96, 1.21, col="mustard_lo", hi="mustard", rim="cream", seg=15, lip=.108)
    g.limb([(0, 1, -.12), (0, 4.3, -.12)], [.14, .116], "olive_lo", "moss", sub=5, seg=7)
    for i in range(10):
        a, h = 1.2+i*2.4, 1.81+.263*i
        p = spoke(a, h+.29, .76-.025*i)
        g.tube([(0, h-.47, -.12), spoke(a, h, .47), p], .063, "olive", seg=4, r2=.04, sub=2, caps=False)
        monstera(g, p, a, i)
    g.limb([(0, 3.78, -.12), (.2, 4.21, -.2), (.13, 4.77, -.32)], [.068, .13, .11], "moss", "lime", seg=6, sub=3)


def swords(g, x, h, z, k, compact=False):
    for i in range(13):
        a = 2.4*i+.32
        p = np.array([x, h, z])+spoke(a, 0, .035*i*k)
        length = k*(2.45-.105*i+.21*cos(i*1.6))
        way = unit(spoke(a, 1, .14+.013*i))
        side = aim(0, a+PI/2+.43*cos(i))
        face = unit(np.cross(way, side))
        side = unit(np.cross(face, way))
        if compact:
            g.leaf(p, way, length, .37*k, .04, "olive_lo", ("lime", "palm_hi", "jade")[i%3],
                   "palm", [(0, .6), (.36, 1), (.78, .91), (.92, .6), (1, 0)], thin=True, fold=.32)
            continue
        V, N, C, T = [], [], [], []
        for j, (t, w) in enumerate([(0, .64), (.22, .88), (.33, 1), (.49, .97), (.6, .95), (.76, .93), (.91, .64)]):
            for b in (-1, -.78, 0, .78, 1):
                u = t+.022*abs(b)*sin(j*3.9+i)
                V.append(p+length*(way*u-UP*.04*u*u)+.19*w*(side*b-face*.37*abs(b)))
                N.append(unit(face+side*.38*b))
                color = mix(paint("pine_lo"), paint(("palm_hi", "lime", "jade")[i%3]), .21+.76*t)
                C.append(mix(color, paint("rib"), .85 if abs(b) == 1 else .14*(j%2)))
                v = len(V)-1
                if j and b > -1:
                    T.extend([(v-6, v-5, v), (v-6, v, v-1)])
        V.append(p+length*(way-UP*.04))
        N.append(face)
        C.append(paint("rib"))
        T.extend((j, j+1, 35) for j in range(30, 34))
        g.add(V, N, T, np.array(C))


def snake_charmer(g):
    g.cyl(.84, .13, 0, .505, 0, "walnut", seg=14, b=.027)
    for i in range(4):
        a = PI/4+i*PI/2
        g.rod(spoke(a, .032, .91), spoke(a, .77, .78), .071, "walnut_hi", seg=7, r2=.08)
    g.pot(.96, 1.03, .56, "boucle_lo", "white", "white", seg=19)
    swords(g, 0, 1.43, 0, 1)


def paradise_flight(g):
    g.pot(.97, 1.27, col="velvet_lo", hi="teal", rim="brass", seg=14)
    for i in range(9):
        a, h = i*2.4+.13, 2.27+.238*i
        p = spoke(a, h+.08, .89-.078*i-.12*cos(a)**2)
        s = g.mark()
        g.tube([spoke(a, 1.1, .17), spoke(a, 1.61+.093*i, .4-.029*i), p], .076, "olive_lo", seg=5, r2=.046)
        g.shade(s, "olive_lo", "palm")
        g.leaf(p, spoke(a, 1, 1.06-.096*i), 1.48+.094*i, .77, .36-.021*i, "waxy_lo",
               "palm_hi" if i > 5 else "waxy_hi", "rib", PADDLE, fold=.18, roll=.6*cos(1.7*i))
    for x, h, z, k in ((-.88, 4.21, .45, -1), (.78, 4.85, .52, 1), (.39, 3.25, 1.02, 1)):
        g.tube([(0, 1.1, 0), (x, h, z)], .069, "palm", seg=6, r2=.045, caps=False)
        with g.at(x, h, z, s=(k, 1, 1)):
            s = g.mark()
            g.limb([(-.17, .02, 0), (.12, 0, 0), (.46, .073, 0), (.89, .27, 0)],
                   [.115, .15, .089, .012], "burgundy", "coral", seg=6, sub=2)
            # Use the local beak direction even for the mirrored blossom.
            for j in range(s, g.mark()):
                g.C[j] = mix(paint("burgundy"), paint("coral"), (g.P[j][:, :1]-x)*k+.17)
            for j in range(4):
                blue = j == 3
                dx, dy, dz = (.66, .5, -.055) if blue else (.295*j-.32, .69-.067*j, .08*j-.048)
                s = g.mark()
                g.limb([(0, .02, .02), (.48*dx-.035, .46*dy, dz), (dx, dy, dz)], [.063, .092, .009],
                       "clay", "lemon", seg=5, sub=1)
                g.shade(s, "iris" if blue else "clay", "blue" if blue else "lemon")


def rubber_sole(g):
    g.pot(.9, 1.21, col="rose_lo", hi="rose_hi", rim="wine", seg=17)
    for x, h, z, n in ((-.34, 4.36, -.09, 10), (.46, 3.24, .18, 7)):
        branch = smooth_path([(0, 1, 0), (x, 2.31, z), (x, h, z)], 4)
        g.tube(branch, .093, "burgundy", seg=6, r2=.043)
        for i in range(n):
            a, y = 2.4*i+.36+z*5, h-.265*(n-i)
            p = np.array([np.interp(y, branch[:, 1], dim) for dim in branch.T])
            q = p+spoke(a, .075, .123)
            g.tube([p, q], .041, "wine", seg=4, r2=.027, caps=False)
            red = i%3 == 0
            g.leaf(q, spoke(a, .31+.077*i+.27*sin(i*1.57), 1), .965+.23*sin(a)**2, .78, .38,
                   "burgundy" if red else "waxy_lo", "wine" if red else "jade", "rose" if red else "olive_hi",
                   "round", .18, -.23, .37*sin(a*3+.3))
        s = g.mark()
        g.limb([(x, h-.18, z), (x+.043, h+.025, z), (x+.17, h+.46, z)], [.105, .135, .012],
               "wine", "coral", seg=7, sub=2)
        g.shade(s, "wine", "coral")


# Small leaves have a folded ridge and a separate outline for each species.
HEART = [(-.08, .55), (.09, .99), (.39, .91), (.69, .53)]
IVY = [(.14, 1), (.32, .55), (.53, .73), (.56, .33)]


def pendant(g, p, way, side, size, ivy, tip, mat, simple=False):
    way, side = unit(way), unit(side)
    normal = unit(np.cross(way, side))
    outline = IVY if ivy else HEART
    if simple:
        outline = [(.16, 1), (.35, .48), (.5, .67)]
    V, C, N, T = [], [], [], []
    edge = [(0, 0)]+outline+[(1, 0)]+[(t, -w) for t, w in reversed(outline)]
    for t, w in edge+[(.32, 0)]:
        V.append(p+size*(1.25*way*t+.5*side*w+normal*(.09-.15*abs(w)-.24*t*t-.09*(t == 0))))
        N.append(unit(normal+.34*side*w+way*(.36*t-.1)))
        c = mix(paint("jade" if ivy else "palm_lo"), paint(tip), .08+.89*max(0, t))
        C.append(mix(c, paint("rib"), .21 if not w else 0))
    for k in range(len(edge)):
        T.append((k, (k+1)%len(edge), len(edge)))
    g.add(V, N, T, np.array(C), mat)


def strand(g, p, length, a, size=.36, drift=0, ivy=False, mat="metal"):
    n = max(1, round(length/size*1.19))
    side = aim(0, a-PI/2)
    at = lambda t: p+side*(drift*t+.064*sin(6*t)*sin(a))+spoke(a, -length*t, .043*sin(5*t))
    g.tube([at(t) for t in np.linspace(0, 1-.73/n, min(6, n+1))], .024, "olive", mat, seg=3, caps=False, r2=.011)
    for i in range(n):
        b = a+(.55+.18*cos(i*2+a))*(-1)**i
        pendant(g, at(i/n), spoke(b, -1.56, 1), aim(0, b-PI/2), size, ivy,
                ("rib", "palm_hi", "pine_hi")[i%3], mat)


def flower(g, p, r, color, mat="matte", yaw=0):
    with g.at(*p, r=(-.25, yaw, .14), s=r):
        for j in range(5):
            a = j*2*PI/5
            with g.at(cos(a), sin(a), 0, r=(0, 0, a)):
                # Soft, cupped petals converging behind a pollen button.
                V = [(.84*cos(b), .79*sin(b), -.12+.19*cos(b)) for b in np.arange(6)*PI/3]
                g.add(V+[(0, 0, .35)], [(x, y, 1) for x, y, _ in V]+[(0, 0, 1)],
                      [(i, (i+1)%6, 6) for i in range(6)], color, mat)
        g.lathe([(.67, .13), (.59, .51), (0, .76)], col="lemon", mat=mat, seg=6, b=0, r=(PI/2, 0, 0))


def room_divider(g):
    g.box(4.86, .94, 1.12, 0, .56, 0, "walnut_lo", b=.035)
    g.box(4.78, .07, 1.09, 0, 1.03, 0, "soil", b=0)
    for x in (-2, 2):
        g.box(.34, .16, .94, x, .08, 0, "walnut", b=0)
    for i in range(16):
        for z in (-.56, .56):
            # The dark recessed strip between boards is part of the slat.
            with g.at((i-7.5)*.31, .63, z, r=(0, 0 if z > 0 else PI, 0)):
                s = g.mark()
                g.box(.286, 1, .11, col="oak", b=0)
                g.shade(s, "tan_lo", ("oak", "tan_hi", "basket")[i%3])
                if i != (15 if z > 0 else 0):
                    g.quad([(.143, -.5, .035), (.167, -.5, .035), (.167, .5, .035), (.143, .5, .035)], "walnut")
    swords(g, -1.6, 1, 0, .86, True)
    for x in (-.46, .55, 1.51):
        for i in range(5):
            a = i*PI+.45*sin(i*2+x)
            fern(g, (x, 1.04, .02), a, .63+.12*i, .92, .45, .204, 5)
    sway(g, (1.45, 1.24, .65), .042)
    for x, length in ((1, .4), (1.45, .68), (1.94, .31)):
        g.tube([(x, 1.05, .12), (x, 1.29, .44), (x, 1.25, .64)], .03, "olive", "metal", seg=3, caps=False)
        strand(g, (x, 1.25, .64), length, PI/2, size=.32)


def step_up(g):
    for x in (-1.41, 1.41):
        for k in (-1, 1):
            g.rod((x, .04, k*1.04), (x, 3.42, -.14), .107, "walnut_hi", seg=7)
        g.ball(.3, .3, .3, x, 3.41, -.14, "gold", n=2)
    for i in range(3):
        s = g.mark()
        g.box(3.56, .16, .86, 0, .7+i*1.32, .68-i*.34, "oak", b=.032)
        g.shade(s, "tan", "oak")
    sway(g, (.89, 3.96, .47), .049)
    for i, (x, level, c) in enumerate(((-.85, 0, "denim"), (.65, 0, "clay"), (-.48, 1, "white"),
                                        (-.95, 2, "mustard"), (.89, 2, "teal"))):
        y, z = .78+level*1.32, .68-level*.34
        s = g.mark()
        g.lathe([(0, 0), (.269, 0), (.405, .46), (.36, .51), (.32, .46)], x, y, z, c, seg=9, b=0)
        g.shade(s, paint(c)*.71, c)
        g.lathe([(.33, 0), (0, .029)], x, y+.46, z, "soil", seg=9)
        p = np.array([x, y+.46, z])
        if i == 2:
            for j in range(6):
                g.frond(p, aim(.66+.17*sin(j*4), j*2.4), .62, .39, 4, .29, .13, "palm_lo", "lime", r=.022, sweep=.42)
            continue
        for j in range(8):
            g.leaf(p, spoke(2.4*j, .55+.18*j, 1), (.6, .43, 0, 1.2, .57)[i], .24, .21, "jade",
                   ("mint", "lime", None, "palm", "rib")[i], shape="lance", thin=True, fold=.35)
        if i == 1:
            for j in range(3):
                q = p+[(j-1)*.22, .37+.12*(j%2), .14]
                g.tube([p, q], .026, "olive", seg=3, caps=False)
                flower(g, q, .107, "pink", yaw=(j-1)*.36)
        if i == 4:
            g.tube([p, p+[0, .14, .3], (.89, 3.96, .47)], .025, "olive", "metal", seg=4, caps=False)
            strand(g, (.89, 3.96, .47), 1.73, PI/2, .29, .23)


def hanger(g, r, h, body, rim, rope, seg=12):
    g.cyl(.185, .1, 0, -.05, 0, "brass", seg=9, r2=.206, b=0)
    g.ring(.14, .043, 0, -.21, 0, "gold", seg=9, side=4)
    sway(g, (0, -.32, 0), .029, 6.4, (.25, 0, 1))
    for i in range(3):
        a = .42+2*PI*i/3
        g.tube([(0, -.32, 0), spoke(a, -h, r*1.05), spoke(a, -h-.56*r, r*.93), (0, -h-r, 0)],
               .044, rope, "metal", seg=4, caps=False)
    s = g.mark()
    g.lathe([(0, -r), (r*.36, -.98*r), (.8*r, -.69*r), (r, -.24*r), (.94*r, 0)],
            0, -h, 0, body[0], "metal", seg=seg, b=.015)
    g.shade(s, *body)
    g.ring(.94*r, .065, 0, -h, 0, rim, "metal", seg=seg, side=4, r=(PI/2, 0, 0))
    g.lathe([(.91*r, 0), (0, .044)], 0, -h-.026, 0, "soil", "metal", seg=seg)


def long_fringe(g):
    hanger(g, .75, 1.78, ("terracotta", "rose_hi"), "cream", "birch")
    for i in range(3):
        a = .42+2*PI*i/3
        for y, r in ((-1.11, .427), (-1.88, .77)):
            g.lathe([(0, -.123), (.076, -.032), (.076, .034), (0, .123)], *spoke(a, y, r), "straw", "metal", seg=5, b=0)
    for i, length in enumerate((2.16, 1.51, 3.17, 1.19, 2.34, 1.41, 2.77, 1.83)):
        a = i*PI/4+.29
        start = spoke(a, -1.81, .82)
        g.tube([spoke(a, -1.79, .38), spoke(a, -1.67, .71), start], .028, "olive", "metal", seg=3, caps=False)
        for j in range(2):
            way = spoke(a+j*.3, 1.8-j*1.44, 1)
            g.leaf(spoke(a, -1.81, .21), way, .89, .44, .42, "palm_lo", "lime" if i%2 else "rib",
                   shape=[(0, 0), (.05, .76), (.31, 1), (.67, .66), (1, 0)], thin=True, fold=-.32, mat="metal")
        strand(g, start, length*1.03, a, .39)


def ribbon(g, path, side, col, width, mat):
    # Fine stems seen between adjacent leaflets. Taper the last segment.
    V, T, N = [], [], []
    for j, (p, tangent) in enumerate(zip(path, np.gradient(path, axis=0))):
        w = width*(1-.63*j/(len(path)-1))
        V.extend((p-side*w, p+side*w))
        N.extend([unit(np.cross(side, tangent))]*2)
        if j:
            k = 2*j
            T.extend([(k-2, k-1, k), (k-1, k+1, k)])
    g.add(V, N, T, col, mat)


def pearl_strings(g):
    hanger(g, .65, 1.38, ("denim", "pool"), "mint", "tan", seg=10)
    for i, count in enumerate((7, 10, 14, 5, 8, 10, 4)):
        a = i*2*PI/7+.11
        path = [spoke(a+.062*sin(j*.52), -1.27-.215*j, .696+.026*cos(j*1.04)) for j in range(count)]
        ribbon(g, [spoke(a, -1.39, .42)]+path, aim(0, .24), "olive", .022, "metal")
        for j, q in enumerate(path):
            s = g.mark()
            # Tilt the equator toward the front. Its wavy edge keeps the
            # pearls plump in side view without another ring of faces.
            yaw = -.23+.085*cos(i*3+j)
            side, pole = aim(0, yaw), aim(0, yaw+PI/2)
            V = [side*(.113*cos(b))+UP*(.111*sin(b))+pole*(.028*(-1)**k)
                 for k, b in enumerate(np.arange(8)*PI/4+.15*sin(j))]
            V.extend([pole*.108, -pole*.108])
            T = [(k, (k+1)%8, cap) for k in range(8) for cap in (8, 9)]
            g.add(q+np.array(V), V, T, "jade", "metal")
            g.shade(s, "jade", "mint" if j%2 else "lime")
        if i in (0, 1, 3, 5):
            g.tube([spoke(a, -1.39, .46), spoke(a, -1.14, .615)], .02, "olive", "metal", seg=3, caps=False)
            flower(g, spoke(a, -1.14, .615), .107, "pink", "metal", PI/2-a)


def fern(g, p, a, up, length, fall, width, pairs, mat="matte"):
    way, side = aim(up, a), aim(0, a+PI/2)
    at = lambda t: p+length*t*(way-UP*fall*t)
    ts = np.linspace(.12, .95, pairs)
    ribbon(g, [at(t) for t in [0, *ts]], side+.48*UP, "palm_hi", .032, mat)
    for t in ts:
        for k in (-1, 1):
            b = a+k*(1.12-.65*t)
            g.leaf(at(t), spoke(b, sin(up)-2*fall*t, 1), length*(.26+.17*sin(PI*t)), width, .22,
                   "palm_lo", "lime" if up > .74 else "palm_hi", shape="leaflet", thin=True, fold=-.39, mat=mat)


def fern_perm(g):
    hanger(g, .77, 1.9, ("walnut", "basket"), "straw", "walnut")
    for i in range(22):
        a = i*2.4
        fern(g, spoke(a, -1.94, .13), a, .2+.055*i, 1.45 if i < 14 else 1.28, 1.1-.034*i, .227, 5, "metal")


def chain_link(g, x, y, yaw):
    # Flat brass links alternate their planes and overlap in the central hole.
    with g.at(x, y, 0, r=(0, yaw, 0)):
        V, N, T = [], [], []
        for j in range(8):
            a = PI*j/4
            for s in (-1, 1):
                V.append(((.078+.021*s)*cos(a), (.092+.021*s)*sin(a), 0))
                N.append((.65*s*cos(a), .65*s*sin(a), 1))
            k, b = j*2, (j*2+2)%16
            T.extend([(k, k+1, b), (b, k+1, b+1)])
        g.add(V, N, T, "gold")


def curtain_call(g):
    for x in (-1.88, 1.88):
        g.cyl(.18, .11, x, -.055, 0, "brass", seg=8, b=0, r2=.2)
        for i in range(7):
            chain_link(g, x, -.17-i*.136, -.3+1.26*(i%2))
        for z in (-.57, .57):
            g.tube([(x, -1.035, 0), (x, -1.26, z)], .04, "brass", "metal", seg=4, caps=False)
    sway(g, (0, -1.035, 0), .024, 6.8, (1, 0, 0))
    s = g.mark()
    g.box(4.89, .61, 1.19, 0, -1.5, 0, "brass", "metal", b=0)
    g.shade(s, "brass", "lemon")
    g.box(5.01, .14, 1.29, 0, -1.25, 0, "gold", "metal", b=0)
    g.quad([(-2.39, -1.177, -.55), (-2.39, -1.177, .55), (2.39, -1.177, .55), (2.39, -1.177, -.55)], "pine_lo", "metal")
    for k in (-1, 1):
        for i in range(6):
            x = k*(i*.42+.18)
            for sign in (-1, 1):
                start = np.array([x, -1.16, sign*.687])
                length = ((.5, 1.31, 1.82, 2.72, 3.15, 2.38)[i]+k*.12) if sign > 0 else .35+i*.27
                size = .406 if sign > 0 else .364
                n = max(1, round(length/size))
                path = [start+[k*.28*t+.047*sin(t*6+i), -length*t, sign*.04*sin(4*t)] for t in np.arange(n)/n]
                ribbon(g, [np.array([x, -1.175, sign*.3])]+path, np.array([1., 0, 0]), "olive", .028, "metal")
                for j, p in enumerate(path):
                    a = sign*PI/2+(.78+.24*cos(i+2*j))*(-1)**(j+i)
                    pendant(g, p, spoke(a, -2.05, 1), aim(0, a-PI/2), size, True,
                            ("pine_hi", "palm_hi", "rib")[(i+j)%3], "metal", sign < 0)
                g.leaf((x, -1.19, 0), (k*.41, .88+.22*sin(i), sign), .71, .44, .34, "pine_lo", "pine_hi", shape="leaflet",
                       thin=True, mat="metal", fold=-.35)


def ivy_league(g):
    s = g.mark()
    g.ball(1.65, 1.04, .88, 0, .88, .44, "denim_lo", n=5)
    g.shade(s, "denim_lo", "denim_hi")
    g.box(1.57, .12, .75, 0, 1.3, .375, "gold", b=.034)
    g.lathe([(.33, 0), (0, .044)], 0, 1.36, .39, "soil", seg=12)
    for i in range(12):
        a = i*2.4
        g.leaf((cos(a)*.39, 1.37, .42), (cos(a), 1.34+.52*cos(i), sin(a)), .61, .38, .3,
               "spruce", "lime", "pine_hi", [(0, 0), (.22, 1), (.36, .48), (.51, .68), (.56, .35), (1, 0)],
               fold=-.24, roll=.27*sin(i))
    sway(g, (0, 1.28, .71), .034, 5.9)
    for x, length in ((-.62, 1.44), (-.24, 2.8), (.14, 1.11), (.54, 2.42)):
        g.tube([(x, 1.34, .46), (x, 1.34, .73), (x, 1.17, .864), (x, .68, .89), (x, .34, .28)],
               .026, "olive", "metal", seg=5, sub=2, caps=False)
        strand(g, (x, 1.31, .8), .88, PI/2, .34, ivy=True)
        strand(g, (x, .34, .28), length-1, PI/2, .33, -.13, True)
    strand(g, (-.226, -.25, .32), .84, PI/2, .31, .49, True)


def moss_pad(g, x, y, hi):
    # Only the exposed dome is needed against the backing board.
    V, N, T, C = [], [], [], []
    for i in range(9):
        a = i*2*PI/9
        for j in (0, 1):
            r = (1 if not j else .76)+.046*cos(4*a+2*x)
            V.append((x+.536*r*cos(a), y+.465*r*sin(a), .34+.234*j))
            N.append((cos(a), sin(a), .26+1.06*j))
            C.append(mix(paint("pine_lo"), paint(hi), .48+.36*sin(a)+.15*j))
        k, b = i*2, (i*2+2)%18
        T.extend([(k, b, k+1), (b, b+1, k+1), (k+1, b+1, 18)])
    g.add(V+[(x, y, .663)], N+[(0, 0, 1)], T, np.array(C+[paint(hi)]))


def green_room(g):
    s = g.mark()
    g.box(4.58, 2.76, .32, 0, .28, .16, "walnut", b=.132)
    g.shade(s, "walnut", "tan")
    g.box(4.22, 2.39, .04, 0, .28, .33, "pine_lo", b=0)
    for i in range(15):
        moss_pad(g, (i%5-2)*.78, (i//5-1)*.72+.28, ("moss", "jade", "pine")[i%3])
    for x, y in ((-1.64, -.22), (.24, .84), (1.34, .07)):
        for j in range(3):
            fern(g, (x, y, .62), (.24, PI-.28, .57)[j], .52+j*.36, .74, .43, .155, 4)
    for i, (x, y) in enumerate(((-1.29, .88), (.1, -.41), (1.52, .75), (-.52, .36))):
        for j in range(8):
            a = j*PI/4+i*.43
            # Keep the rosette open to the wall normal, even at the sides.
            with g.at(x, y, .616, r=(0, 0, a)):
                g.leaf((0, 0, 0), (0, 1, .49+.15*sin(j*4)), .68, .34, .09, "waxy_lo", "mint" if i%2 else "lime",
                       shape="lance", thin=True, fold=.27, roll=PI+.21*sin(j))
    sway(g, (-.73, -.26, .65), .048, 5.3)
    for i in range(3):
        strand(g, (-1.06+.33*i, -.26, .65), 1.36-.36*i, PI/2, .32)
    for x, y in ((-.71, .54), (-.33, .8), (.79, -.36), (1.23, -.58)):
        g.tube([(x, y, .52), (x, y, .87)], .031, "olive", seg=3, caps=False)
        flower(g, (x, y, .87), .14, "coral")
