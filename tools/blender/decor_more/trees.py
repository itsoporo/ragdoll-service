"""The trees: palms, bonsai and indoor trees. Drawn first in design/art/decor_more/trees.py. One function per piece, see kit.py."""
from math import cos, sin

from kit import PI, aim, mix, np, paint, unit


def coconut_shy(g):
    y = g.pot(1.1, 1.5, col="velvet_lo", hi="teal", rim="gold")
    g.limb([(.05, y - .1, 0), (-.5, 2.5, 0), (-.68, 3.9, .05), (-.35, 5.3, .05), (.25, 6.4, 0)], [.36, .3, .26, .22, .2], "bark", "bark_hi", seg=7, sub=4, lump=.03, flare=.5, step=.16)
    top = np.array([.25, 6.42, 0])
    for ring, (n, up, length) in enumerate(((4, 1.0, 2.6), (6, .45, 3.0))):
        for i in range(n):
            a = 2 * PI * (i + ring * .5) / n + g.rng.uniform(-.12, .12)
            g.frond(top + aim(0, a) * .1, aim(up, a), length * g.rng.uniform(.94, 1.04), .62, 8, 1.05, .34, "palm_lo" if ring else "palm", "palm" if ring else "palm_hi", "palm_hi", .06)
    for a in (.5, 2.6, 4.6):
        g.ball(.5, .56, .5, *(top + aim(-.55, a) * .4), col="walnut", n=2)


def little_wave(g):
    s = g.mark()
    g.box(1.8, .3, 1.15, 0, .25, 0, "night", b=.08, top=1.06)
    g.box(1.98, .1, 1.32, 0, .42, 0, "blue", b=.045)
    g.shade(s, "night", "blue")
    for x in (-.62, .62):
        g.box(.34, .12, .95, x, .06, 0, "night", b=.03)
    g.pil(1.72, .3, 1.06, -.02, .43, 0, "moss", n=3, e=2.6)
    g.ball(.34, .28, .3, .58, .56, .26, "stone")
    g.ball(.2, .16, .18, .38, .54, .38, "stone_lo", n=1)
    g.limb([(-.28, .46, 0), (0, .68, .06), (.2, .92, 0), (0, 1.14, -.03), (-.1, 1.42, 0)], [.17, .14, .11, .085, .06], "bark_lo", "bark_hi", seg=7, sub=3, lump=.14, flare=.55)
    g.limb([(.17, .9, 0), (.4, .96, .08), (.62, 1.02, .1)], [.07, .05, .035], "bark", "bark_hi", seg=5, sub=2)
    g.limb([(.02, 1.1, 0), (-.28, 1.12, -.05), (-.56, 1.18, -.05)], [.065, .05, .03], "bark", "bark_hi", seg=5, sub=2)
    g.pad(.64, 1.12, .1, .82, .4, .68, leaves=40, size=.24)
    g.pad(-.62, 1.27, -.05, .74, .38, .62, leaves=36, size=.23)
    g.pad(-.08, 1.58, 0, 1.0, .5, .84, leaves=52, size=.26)


def radial(a, r, y):
    return np.array([cos(a)*r, y, sin(a)*r])


def parlour_palm(g):
    # Shift the light over-under by a pick each row, then twist the binding.
    profile = [(.64, 0), (.76, .08), (.84, .26), (.89, .44), (.92, .62), (.93, .8), (.92, .98), (.89, 1.16)]
    g.lathe(profile, col="basket", seg=12)
    P = g.P[-1]
    for i, p in enumerate(P):
        row, col = round(p[1]*5.55), round(np.arctan2(p[2], p[0])*6/PI)
        g.C[-1][i] = paint(("basket_lo", "straw", "basket", "birch")[(row+col*2)%4]) * (.73+.26*p[1])
    for j in (0, 1):
        g.tube([radial(a, .89+.03*cos(a*7+j*PI), 1.16+.042*sin(a*7+j*PI)) for a in np.arange(18)*PI/9],
               .066, ("basket", "birch")[j], seg=3, closed=True)
    g.lathe([(.87, 1.1), (0, 1.19)], col="soil", seg=12)
    canes = [(-.16, 3.948, -.19), (.204, 3.61, -.08), (-.33, 3.166, .103), (.203, 2.766, .238)]
    for i, tip in enumerate(canes):
        x, h, z = tip
        nodes = (0, .27, .293, .59, .616, .86, .881, 1)
        path = [(x*(.69+.31*t), 1.06+(h-1.06)*t, z*(.62+.38*t)+.095*sin(PI*t)) for t in nodes]
        g.limb(path, [.079, .048], "66892F", "BFD265", seg=3, sub=1, step=.11)
        g.C[-1][:-1] = np.repeat([paint(c) for c in ("486024", "759637", "CFD681", "6D9638", "D5DF8C", "709E3F", "CADA79", "5C8736")], 3, axis=0)
    sprays = [(0, 2.671, 1.104, 2.978, .571), (0, 5.283, 1.034, 2.859, .718), (0, .698, 1.159, 3.056, .472),
              (1, .18, .951, 2.536, .734), (1, 2.05, .997, 2.545, .735), (2, 3.45, .894, 2.252, .821),
              (2, 4.321, .945, 2.51, .724), (3, 1.956, .939, 2.348, .826), (3, .618, .945, 2.462, .791)]
    for i, (cane, a, up, length, drop) in enumerate(sprays):
        base, side, way = np.array(canes[cane]), aim(0, a+PI/2), aim(up, a)
        def at(t):
            return base+length*t*(way-[0, drop*t, 0])+side*(.129*sin(PI*t))
        g.tube([at(t) for t in np.linspace(0, 1, 6)], .038, "9ABD57", seg=3, r2=.012, caps=False)
        for j in range(9):
            t = .093+.112*j
            tan = unit(way-[0, 2*drop*t, 0])
            w = sin(PI*(.048+.923*t))**.64
            # The pinnae grow on the actual five-segment stem, including at the tip.
            lo = int(t*5)
            p = mix(at(lo/5), at((lo+1)/5), t*5-lo)
            for k in (-1, 1):
                e = unit(side*k*(1-.536*t)+tan*(.402+.83*t)+[0, .116+k*.094*cos(i*2), 0])
                across = unit(tan-e*(tan@e))
                n = unit(np.cross(e, across))*k
                length_pin, width = .195+.712*w, .043+.082*w
                bend = lambda u: p+length_pin*u*(e-[0, (.429+.077*cos(i+j))*u, 0])
                m, l = bend(.335), bend(.743)
                lo = paint("2A7F40" if i < 5 else "145D37")
                hi = paint(("AAD94A", "74CB55", "94DA60")[i%3])
                g.add([p, m-across*width, m+across*width, l-across*width*.55, l+across*width*.46+n*.037, bend(1)],
                      [n, n-across*.47, n+across*.47, n-across*.29, n+across*.29, n+e*.51],
                      [(0, 1, 2), (1, 2, 3), (2, 3, 4), (3, 4, 5)],
                      [lo, mix(lo, hi, .27), mix(lo, hi, .49), mix(lo, hi, .57), mix(lo, hi, .86), hi])


def fan(g, p, a, up, r, light):
    way, side, face = aim(up, a), aim(0, a+PI/2), aim(up-PI/2, a)
    # Each pleat shares its two low edges with its neighbours up to the split.
    for sign in (-1, 1):
        P, C, N, T = [p], [paint("olive")], [face*sign], []
        for j in range(19):
            b = (j-9)*.153
            e = way*cos(b)+side*sin(b)
            l = r*(1-.14*b*b)
            f = face*((.058+.018*sign) if j%2 else -.045)
            P.append(p+l*(e*.69+f+face*.065*b*b))
            N.append(unit(face-.2*side*b)*sign)
            C.append(paint(("palm_hi" if light else "5CBA63") if j%2 else ("palm" if light else "jade")))
            if j:
                T.append((0, j, j+1))
        for j in range(9):
            b = (j-4)*.306
            e = way*cos(b)+side*sin(b)
            l = r*(1-.14*b*b+.035*sin(4*j+a))
            k, i = len(P), j*2+1
            P += [p+l*(e*.936-side*.076+face*.08*b*b), p+l*(e+face*(.037+.08*b*b)), p+l*(e*.935+side*.079+face*.08*b*b)]
            C += [paint(c) for c in (("palm_hi", "rib", "palm_hi") if light else ("palm", "palm_hi", "palm"))]
            N += [unit(face+.21*e-.2*side*b)*sign]*3
            T += [(i, i+1, k), (k, i+1, k+1), (i+1, i+2, k+2), (i+1, k+2, k+1)]
        g.add(P, N, T, np.array(C)*(1 if sign == 1 else .86))


def fan_club(g):
    g.pot(.96, 1.33, col="B1452D", hi="coral", rim="cream", seg=10)
    g.limb([(0, 1.06, 0), (-.14, 1.99, -.05), (0, 2.99, 0)], [.32, .24, .34], "walnut", "tan", seg=7, sub=4, step=.16, flare=.4)
    for i in range(18):
        a = i*2.4
        g.leaf(radial(a, .19, 3.04+.12*sin(i)), aim(-.72, a), .59+.13*sin(i*1.38), .32, .43, "bark", "straw",
               shape="leaflet", thin=True, fold=-.58)
    for i, a in enumerate((.06, 3.17, 1.23, 4.76, 2.47, -.62, .55, 4.38, 1.86)):
        h, reach = 2.93+.155*i, (1.08, 1.05, 1.09, 1.04, .86, .79, .66, .51, .22)[i]
        p = radial(a, reach, h)
        g.tube([(0, 2.79, 0), radial(a, reach*.55, h*.5+1.43), p], .065, "olive", seg=3, r2=.042, caps=False)
        fan(g, p, a+(.67, -.62, .02, .14, .17, .06, .46, -.32, -.3)[i], (.72, .85, .9, .82, 1.12, 1.13, 1.37, 1.35, 1.72)[i], 1.16+.062*cos(i*2), i > 4)


def banana_split(g):
    g.pot(1.06, 1.45, col="night", hi="denim", rim="pool", seg=11)
    for i in range(7):
        a, h, up = i*2.4+.2, 3.66+.187*i, .38+.145*i
        p = radial(a, .37, h)
        g.limb([radial(a, .21, 1.2), radial(a, .14, 2.63), radial(a, .12, h-.56), p], [.143, .14, .124, .075],
               ("olive", "789344", "91A84D")[i%3], "rib", seg=5, sub=2, lump=.09)
        rows = [(0, 0), (.11, .68), (.28, .92), (.45, 1), (.69, .97), (.87, .77), (.963, .44), (1, 0)]
        torn = i in (0, 3)
        if torn:
            rows[3:4] = [(.4, 1), (.435, 1), (.46, 1), (.66, .96), (.675, 1)]
        g.leaf(p, aim(up, a), 2.23+i*.11, 1.14+.12*sin(i), .61-.052*i, "waxy_lo" if i < 4 else "palm_lo",
               "palm" if i < 4 else "palm_hi", "rib", rows, .12, .19, .59*cos(i*1.68), notch=(4, 7) if torn else ())
        v = g.P[-2]
        midrib(g, v[[0, 2, 5, 8, 11, 14]], unit(v[3]-v[1]), .048, "rib")
    g.limb([(0, 4.11, 0), (.03, 5.54, 0), (.15, 6.49, .04), (.19, 6.74, .12)], [.15, .127, .115, .026],
           "palm_hi", "rib", seg=6, sub=2)
    g.leaf((0, 5.12, .075), (.27, 1, .11), 1.48, .34, .17, "palm", "lime", "rib", "lance", fold=.74)
    g.tube([(0, 3.96, 0), (.47, 3.83, .53), (.53, 3.55, .66), (.51, 2.93, .69)], .08, "olive", seg=5, r2=.044)
    for i in range(10):
        a, y = 1.257*(i//2)+.37*(i%2), 3.08+.237*(i%2)
        g.limb([np.array([.51, y, .69])+radial(a, r, h) for r, h in ((.01, 0), (.2, .01), (.32, .13), (.39, .33))],
               [.069, .126, .115, .048], "moss", "CDEE50", seg=5, sub=1)
    g.ball(.16, .24, .16, .51, 2.92, .69, "wine", n=1)


def cradle(g, n, r, h):
    for i in range(n):
        a = (i+.5)*2*PI/n
        p = radial(a, r*.91, h)
        g.tube([(0, h-.06, 0), p], .073, "walnut", seg=5, caps=False)
        g.rod(radial(a, r*1.09, .035), radial(a, r*.89, h+.26), .074, "walnut_hi", seg=6, r2=.089)


def midrib(g, centers, side, width, col):
    n = unit(np.cross(side, centers[-1]-centers[0]))
    P, T = [], []
    for i, c in enumerate(centers):
        w = width*(1-.86*i/(len(centers)-1))
        P.extend([c+side*k*w+n*.007 for k in (-1, 1)])
        if i:
            j = 2*i
            T += [(j-2, j, j+1), (j-2, j+1, j-1)]
    g.add(P, [n]*len(P), T, col)


def fiddle_figgy(g):
    cradle(g, 4, .84, .46)
    g.pot(.86, 1.41, .45, "CBA782", "white", "cream", seg=12, foot=.72, lip=.062)
    g.limb([(0, 1.66, 0), (.056, 3.11, 0), (-.065, 4.66, -.04), (0, 5.73, 0)], [.115, .077, .065, .042],
           "bark", "tan", seg=6, sub=3, flare=.4)
    rows = [(0, 0), (.126, .326), (.234, .527), (.368, .407), (.644, .938), (.806, 1), (.949, .649), (1, 0)]
    for i in range(14):
        a, h = 2.4*i+.61, 2.592+.236*i
        up, roll = .049+.066*i+.249*sin(i*1.4), .62*sin(3.56*i+.64)
        p = radial(a, .185, h+.106)
        g.tube([(sin(2*h-4)*.04, h, 0), p], .046, "olive", seg=4, r2=.032, caps=False)
        g.leaf(p, aim(up, a), 1.496-.024*i, 1.346-.017*i, .649-.028*i, "104531" if i < 11 else "waxy_lo",
               ("waxy_hi", "44AC55", "64B747")[i%3] if i < 12 else "lime", "rib", rows, .14, -.11, roll)
        # Trace the swollen midrib along the actual arch of the blade.
        v = g.P[-2]
        midrib(g, v[[0, 2, 5, 8, 11, 14]], unit(v[3]-v[1]), .034, "rib")


def hollow(g, center):
    # Replace the six triangles at one bark vertex with a rolled lip and a recessed knot.
    V, F = g.P[-1], g.T[-1]
    start = g.n-len(V)
    sel = (F == start+center).any(1)
    ring = np.setdiff1d(F[sel]-start, [center])
    g.T[-1] = F[~sel]
    p = V[center]
    ring = ring[np.argsort(np.arctan2(V[ring, 1]-p[1], V[ring, 0]-p[0]))]
    u, v = unit([1, .47, -.032]), unit([-.47, 1, -.15])
    P, N, C, T = [p-[0, 0, .18]], [[0, 0, 1]], [paint("281B21")], []
    n = len(ring)
    for i, k in enumerate(ring):
        e = V[k]-p
        a = np.arctan2((e@v)*.44, e@u)
        f = u*.113*cos(a)+v*.235*sin(a)
        P.extend([p+f*.72-[0, 0, .035], p+f+[0, 0, .009], V[k]])
        N.extend([unit(-f+[0, 0, .098]), unit(f+[0, 0, .305]), g.N[-1][k]])
        C.extend([paint("462927"), paint("A9704D"), g.C[-1][k]])
        a, b = 1+i*3, 1+((i+1)%n)*3
        T.extend(((0, a, b), (a, a+1, b), (a+1, b+1, b), (a+1, a+2, b+2), (a+1, b+2, b+1)))
    g.add(P, N, T, C)


def olive_branch(g):
    s = g.mark()
    g.lathe([(.64, 0), (.76, .09), (.96, 1.08), (1.065, 1.11), (1.07, 1.36), (.93, 1.38), (.91, 1.26)], col="copper", seg=12, b=0)
    g.shade(s, "AD4929", "F69662")
    g.C[-1] *= g.rng.uniform(.85, 1.06, (len(g.C[-1]), 1))
    g.lathe([(.94, 1.27), (0, 1.36)], col="soil", seg=12)
    g.limb([(.057, 1.107, 0), (.255, 1.97, .04), (-.22, 3.02, 0), (.12, 4, -.04), (-.36, 4.87, -.09), (-.27, 5.81, .21)],
           [.37, .31, .226, .16, .13, .056], "62402C", "ash", seg=7, sub=3, lump=.32, flare=.33)
    hollow(g, 4*7)
    g.limb([(-.2, 2.95, 0), (.65, 3.52, .08), (.98, 4.4, -.05), (1.15, 5.28, -.3)], [.196, .164, .104, .058],
           "bark_lo", "ash", seg=6, sub=2, lump=.26)
    clusters = [(-1.115, 3.897, .356), (.919, 4.19, .792), (.156, 4.926, -.94),
                (-.71, 4.864, .927), (1.15, 5.28, -.3), (-.325, 5.815, .176)]
    roots = [(-.2, 3, 0), (.64, 3.53, .08), (.12, 4, -.04), (.12, 4, -.04)]
    for i, p in enumerate(clusters):
        x, h, z = p
        if i < 4:
            g.tube([roots[i], (x*.74, h-.49, z*.63), (x*.96, h-.28, z*.84), p], .107, "8E7257", seg=4, r2=.044, caps=False)
        w = 1.115 if i < 5 else 1.365
        s = g.mark()
        g.ball(w, .808, 1.02, *p, "olive_lo")
        g.shade(s, "2F522D", "89A85F")
        for j in range(43):
            a, v = j*2.4+i*.88, 1-(j+.47)*.03
            e = radial(a, (1-v*v)**.5, v)
            b = p+e*[w*.432, .341, .431]
            way = aim(.329+.632*v+.276*sin(j), a+.97*sin(3*a))
            side = unit(np.cross(way, [0, 1.0, 0]))
            n = unit(np.cross(side, way))
            tip = b+way*(.453+.072*sin(i+j))-[0, .114, 0]
            m = mix(b, tip, .404)+[0, .074, 0]+n*.041
            g.add([b, m-side*.095, tip, m+side*.095], [n, n-side*.43, n+way*.355, n+side*.43],
                  [(0, 1, 2), (0, 2, 3)], [paint("477044"), paint("84A465"), paint(("D5EAA9","BDD875","B4DE94")[j%3]), paint("92B975")])
        for j in range(2 if i < 4 else 1):
            a = (1.002, .74, 4.378, 1.439, .45, 1.834)[i]+j*.617
            q = p+radial(a, .403, -.279-.072*j)
            g.lathe([(0, -.156), (.113, -.072), (.117, .071), (0, .148)], *q, "312039" if not j else "A4AF30", seg=5, b=0)


def money_twist(g):
    g.pot(.82, 1.13, col="burgundy", hi="cherry", rim="gold", seg=11, lip=.067)
    braids = []
    for i in range(3):
        pts = [(.204*cos(a), .865+.123*j, .126*sin(2*a)) for j, a in enumerate(i*2*PI/3+k*.379 for k in range(24))]
        braids.append(g.limb(pts, [.159, .14, .125, .089], ("99532A", "98562E", "A36638")[i], "basket", seg=5, sub=1, flare=.31))
    for i in range(11):
        a, y = 2.4*i, 3.01+.15*i
        p = radial(a, .548-.027*i, y)
        q = braids[i%3][min(23, round((y-1.12)/.12))]
        g.tube([q, mix(q, p, .55)+[0, .11, 0], p], .049, "olive", seg=3, r2=.024, caps=False)
        for j in range(-2, 3):
            g.leaf(p, aim(.41+.034*i+.18*sin(i+j), a+j*.74), .94-.075*abs(j), .363-.023*abs(j),
                   .73, "jade" if i > 5 else "pine_lo", "lime" if i > 6 else "palm_hi", "rib", "lance", thin=True, fold=-.29, roll=.44*cos(a+j))
    for a in (.37, 2.56, 3.17, 4.39):
        g.leaf(radial(a, .31, 1.029), aim(.11, a+.29), .293, .131, .19, "pine_lo", "palm_hi", "rib", "lance", thin=True)


def clipped(g, x, y, z, w, d, h, colors, phase):
    # Stagger the scallops on the two rings so each dome has a rolling crown.
    c, box, seg = np.array([x, y, z]), np.array([w, h, d])*.5, 12
    P, C, N, T = [c-[0, .487*h, 0]], [paint(colors[0])], [[0, -1, 0]], []
    for i, (r, v) in enumerate(((1, -.09), (.79, .625))):
        for j in range(seg):
            a = (j+.34*i)*PI*2/seg+phase
            wave = .66*cos(3*a+phase)+.36*sin(5*a-phase)
            e = radial(a, r*(1+.102*wave), v+wave*(.202 if i else .158))
            P.append(c+e*box)
            C.append(mix(paint(colors[i]), paint(colors[i+1]), .442+.38*wave))
            N.append(unit(e*[1, 1.74, 1]+radial(a, .14*wave, wave*.096)))
            k, b = i*seg+1+j, i*seg+1+(j+1)%seg
            if not i:
                T.append((0, k, b))
            else:
                T.extend(((k-seg, k, b-seg), (k, b, b-seg)))
    P.append(c+[0, h*.512, 0])
    N.append([0, 1, 0])
    C.append(paint(colors[2]))
    for j in range(seg):
        T.append((seg+1+j, seg+1+(j+1)%seg, 2*seg+1))
    g.add(P, N, T, C)
    return np.array(P[1:-1]).reshape(2, seg, 3)


def topiary(g, x, y, z, w, d, leaves, color):
    # Each needle tuft is a folded pair of triangles emerging from inside the rounded pad.
    center, box = np.array([x, y, z]), np.array([w, w*.456, d])
    g.pad(x, y, z, *box, lo="104735", hi="6FBC5E", leaves=0)
    for j in range(leaves):
        a, v = j*2.39996+g.rng.uniform(-.16, .16), 1-(j+.5)*1.158/leaves
        e = radial(a, (1-v*v)**.5, v)
        side = aim(0, a+PI/2)
        b = center+e*box*.442
        u = unit(e+[.313*cos(3*a), .495+.141*cos(a), .273*sin(2*a)])
        normal = unit(np.cross(side, u))
        size = w*g.rng.uniform(.163, .221)
        p = b+u*size*.29-normal*size*.12
        tip = b+u*size-[0, .182*size, 0]
        lo = mix(paint("18633C"), paint("64B955"), max(v, 0))
        hi = mix(paint("68B457"), paint(color), .566+.425*v)
        g.add([b, p-side*size*.429, tip, p+side*size*.429], [normal, normal-side*.42, normal, normal+side*.42],
              [(0, 1, 2), (0, 2, 3)], [lo, mix(lo, hi, .49), hi, mix(lo, hi, .65)])


def leaning_in(g):
    s = g.mark()
    g.lathe([(.37, 0), (.376, .064), (.323, .15), (.368, .62), (.462, 1.02), (.45, 1.105), (.41, 1.11)],
            -.48, 0, 0, "plum", seg=12, b=.021)
    g.shade(s, "301D4A", "AD88DB", power=1.45)
    for y, r, t in ((.115, .34, .021), (1.105, .452, .036)):
        g.ring(r, t, -.48, y, 0, "gold", seg=12, side=4, r=(PI/2, 0, 0))
    g.ball(.874, .212, .87, -.48, 1.105, 0, "moss")
    g.ball(.207, .139, .164, -.74, 1.163, .167, "stone")
    g.ball(.127, .111, .14, -.67, 1.171, .235, "ash_lo", n=1)
    g.limb([(-.612, 1.12, .01), (-.434, 1.448, -.06), (-.112, 1.485, 0), (.235, 1.193, .097), (.377, .793, .036), (.811, .51, .13)],
           [.127, .108, .094, .081, .067, .036], "bark_lo", "bark_hi", seg=7, sub=3, lump=.19, flare=.52)
    for i, (p, q) in enumerate((((-.44, 1.44, -.06), (-.568, 1.762, -.08, .842, .748)), ((-.096, 1.48, 0), (.262, 1.598, -.397, .664, .7)),
                                ((.224, 1.2, .092), (.15, 1.256, .434, .692, .637)), ((.378, .81, .037), (.67, .94, -.26, .713, .625)),
                                ((.74, .54, .11), (.841, .516, .21, .553, .541)))):
        if i < 4:
            g.tube([p, mix(np.array(p), np.array(q[:3]), .71)-[0, .075, 0], q[:3]], .057, "bark", seg=4, sub=2, r2=.029, caps=False)
        topiary(g, *q, 55 if i == 0 else 51, "B9EA6A")


def stone(g, x, y, z, w, h, d, col):
    P = np.array([(1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1), (0, 1, 0), (0, -1, 0)])
    g.add(P*[w/2, h/2, d/2]+[x, y, z], P, [(j, (j+1)%4, k) for j in range(4) for k in (4, 5)], col)


def cloud_nine(g):
    for x in (-1.49, 1.49):
        for z in (-.935, .935):
            g.tube([(x, .049, z), (x*1.082, .241, z*1.067), (x*.95, .549, z)], .155, "walnut", seg=5, r2=.19)
    for z in (-.949, .949):
        g.tube([(-1.53, .257, z), (-1.23, .429, z), (0, .509, z), (1.23, .429, z), (1.53, .257, z)], .094, "walnut_lo", seg=4, caps=False)
    s = g.mark()
    g.box(4.025, .222, 2.78, 0, .609, 0, "walnut", b=.061)
    g.shade(s, "4C251D", "B6683C")
    with g.at(s=(1, 1, .693)):
        s = g.mark()
        g.lathe([(1.41, .705), (1.84, .861), (2.05, 1.223), (1.9, 1.259)], col="teal", seg=14, b=0)
        g.shade(s, "0C4546", "3DCBA7")
        g.lathe([(1.921, 1.217), (0, 1.342)], col="birch", seg=14)
    for j in range(7):
        a, r = j*2.4, .82+.61*(j%3)/2
        stone(g, r*cos(a), 1.29, r*.71*sin(a), .245, .18+.088*cos(3*a), .25, ("ash_lo", "cream", "stone")[j%3])
    g.limb([(-.933, 1.175, .03), (-.864, 1.68, .032), (-.528, 2.046, .027), (.748, 2.642, .149), (.787, 3.063, .031),
            (-.449, 3.964, -.115), (-.286, 4.556, -.117), (.104, 5.099, 0)],
           [.43, .401, .372, .324, .285, .214, .157, .092], "502C24", "B5764A", seg=8, sub=2, flare=.51, lump=.24)
    surface = g.P[-1][:-1].reshape(-1, 8, 3)
    for j in range(2, len(surface)-2):
        # Follow one ridge through the bend where the pale inner wood shows.
        t = j/(len(surface)-2)
        for side in (-1, 1):
            a, b = surface[j, 0], surface[j+1, 0]
            p, q = mix(a, surface[j, side], .427*(1-t)+.084), mix(b, surface[j+1, side], .427*(1-t)+.056)
            g.quad(np.array([a, p, q, b])+[0, 0, .014], "D6AA79" if side > 0 else "F3D29B")
    pads = [(-1.498, 2.43, .389, 1.616, 1.31), (1.537, 2.933, .697, 1.603, 1.315),
            (-.547, 3.171, -1.025, 1.547, 1.429), (-1.477, 3.865, .241, 1.507, 1.308),
            (1.336, 4.128, -.573, 1.545, 1.252), (.318, 4.457, 1.041, 1.306, 1.151), (.074, 5.076, -.146, 1.831, 1.56)]
    roots = [(-.736, 1.91, 0), (.537, 2.53, .14), (.809, 2.807, .1), (-.18, 3.734, -.07), (.739, 3.08, 0), (-.215, 3.78, -.06)]
    for i, q in enumerate(pads):
        x, y, z, w, d = q
        if i < 6:
            g.tube([roots[i], (x*.793, y-.385, z*.637), (x, y, z)], .132, "865139", seg=5, r2=.063, caps=False)
        topiary(g, *q, 45 if i == 6 else 34, ("AFEA64", "8CE480", "B0EA77")[i%3])


def sakura(g, p, normal, r, turn):
    n = unit(normal)
    side = unit(np.cross([0, 1, 0], n))
    up = np.cross(n, side)
    P, N, C, T = [p], [n], [paint("FFC42D")], []
    for i in range(5):
        a = turn+i*2*PI/5
        e, f = side*cos(a)+up*sin(a), up*cos(a)-side*sin(a)
        for x, y, c in ((.21, -.156, "F35484"), (.76, -.39, "FFDCE6"), (1, .018, "FFF8F0"), (.77, .39, "FFE9F1")):
            P.append(p+r*(e*x+f*y+n*(.19*x+.14*abs(y))))
            N.append(unit(n-e*.36*x-f*y))
            C.append(paint(c))
        k, j = 4*i+1, 4*((i+1)%5)+1
        T.extend(((0, k, j), (k, k+1, k+2), (k, k+2, k+3), (k, k+3, j)))
    g.add(P, N, T, C)


def bridge(g):
    at = lambda t, h, z: (.533+t*1.042, h+1.488-.514*t*t, 1.255+z)
    g.tube([at(t, 0, 0) for t in np.linspace(-1, 1, 7)], .461, "C5212D", seg=4, flat=1.13, caps=False)
    g.P[-1][:, 1] = [at(t, -.064 if j in (0, 1) else .067, 0)[1] for t in np.linspace(-1, 1, 7) for j in range(4)]
    for z in (-.329, .329):
        for t in (-1, -.5, 0, .5, 1):
            g.tube([at(t, 0, z), at(t, .418, z)], .056, "EF292C", seg=3, caps=False)
        g.tube([at(t, .385, z) for t in np.linspace(-1, 1, 7)], .066, "FF4535", seg=3, caps=False)


def lantern(g):
    with g.at(-1.411, 1.015, .85, (0, .17, 0)):
        g.lathe([(.334, -.115), (.162, .341), (.146, .719), (.463, .785), (.425, .914)], col="ash_lo", seg=4, a0=PI/4, b=0)
        g.box(.438, .505, .438, 0, 1.132, 0, "FF9426", "glow", b=0)
        for x in (-.22, .22):
            for z in (-.22, .22):
                g.tube([(x, .892, z), (x, 1.389, z)], .057, "slate", seg=3, caps=False)
        g.lathe([(.53, 1.357), (.616, 1.443), (.263, 1.606), (.084, 1.767)], col="515568", seg=4, a0=PI/4, b=0)
        stone(g, 0, 1.752, 0, .258, .31, .258, "stone")


def blossom_hour(g):
    g.ao = .45
    s = g.mark()
    g.lathe([(1.69, 0), (2.018, .163), (2.382, .685)], col="night", seg=16, b=0)
    g.shade(s, "181433", "3F618B")
    g.lathe([(2.38, .68), (2.393, .771), (2.27, .76)], col="gold", seg=16, b=0)
    g.lathe([(2.314, .759), (0, .77)], col="pool", seg=16)
    g.C[-1][:16] = paint("238FAA")
    s = g.mark()
    g.ball(3.614, 1.176, 3.589, -.49, .899, -.115, "moss")
    g.ball(1.145, .704, 1.28, 1.545, .782, .859, "moss")
    g.shade(s, "174C3A", "A0C83D")
    bridge(g)
    lantern(g)
    for j in range(8):
        a = j*2.4
        x, z = -.49+1.216*cos(a), -.115+1.178*sin(a)
        g.leaf((x, 1.299, z), aim(.04, a+.7), .181, .127, .16, "blossom", "blossom_hi", shape="leaflet", thin=True)
    g.limb([(-.941, .943, -.157), (-1.04, 2.052, -.226), (.372, 3.363, 0), (-.25, 4.446, -.076),
            (.51, 5.362, .023), (.11, 6.66, -.21)], [.567, .487, .373, .295, .226, .139],
           "45212B", "9D593A", seg=8, sub=2, flare=.43, lump=.248)
    pads = [(-1.99, 4.17, .246, 2.154, 2.002), (1.915, 4.694, .58, 2.265, 2.024), (-.105, 5.258, 1.297, 1.864, 1.68),
            (.981, 5.561, -1.306, 2.158, 1.883), (-1.289, 5.527, -.891, 2.431, 2.22), (-1.521, 6.13, .672, 1.831, 1.741),
            (1.595, 6.128, .223, 2.061, 1.934), (.094, 6.702, -.169, 2.637, 2.28)]
    roots = [(-.38, 2.73, -.11), (.304, 3.233, -.01), (-.209, 4.344, -.061), (.116, 4.958, -.01),
             (-.246, 4.417, -.087), (-.23, 4.469, -.082), (.48, 5.317, .016)]
    for i, (x, y, z, w, d) in enumerate(pads):
        if i < 7:
            q = roots[i]
            g.tube([q, (x*.638, q[1]+.354, z*.487), (x*.912, q[1]+.736, z*.799), (x, y, z)], .249 if i < 2 else .189, "713B2D", seg=4, r2=.096, caps=False)
        h = w*(.547 if i < 6 else .51)
        phase = i*.835
        rings = clipped(g, x, y, z, w, d, h, ("BF2057", ("FF648B", "FF9BB6", "EB5891")[i%3], "FFD7E8"), phase)
        for j in range(2 if i in (0, 1, 3, 4, 5, 6, 7) else 1):
            a = (1.087, 1.213, 1.221, -.86, 3.68, 1.115, .912, .736)[i]+j*.84
            k = round((a-phase)*6/PI)%12
            p = mix(rings[0,k], rings[1,k], .445+.283*j)
            e = aim(.45+.08*j, a)
            sakura(g, p+.009*e, e, .293-.102*j, i*.81+j)
