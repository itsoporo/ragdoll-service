"""B01–05, A01 and A07. Blender -b --factory-startup -P tools/blender/build_seating.py
In customer/tool space, in studs. propkit uses Blender's BVH for visibility and bounced shade.
The chair pads, back pitch and sole targets are measured against shared/Chairs.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from math import cos, sin, pi
from propkit import Geo, darker, lighter, rgb, arc
import meshkit as mk

OUT = os.path.join(mk.ROOT, "src", "shared", "meshes")
S = -1.4
SIDES = (-1, 1)


def color(hexcode):
    return rgb(*mk.hex_rgb(hexcode))


def save(name, pieces, bones=None, skin=None):
    P, N, C, T, tags = [], [], [], [], []
    start = 0
    for tag, data in pieces.items():
        P.append(data["P"])
        N.append(data["N"])
        C.append(data["C"])
        tags.append(np.full(len(P[-1]), len(tags)))
        T.append(data["T"] + start)
        start += len(P[-1])
    p, t = np.concatenate(P), np.concatenate(T)
    colors, idx = np.unique(np.round(np.concatenate(C)*255).astype(int), axis=0, return_inverse=True)
    assert len(colors) <= 256
    ids, w = np.zeros((len(p), 4)), np.zeros((len(p), 4))
    if bones:
        ids, w = mk.top4(skin(p), [b[0] for b in bones])
    else:
        bones = [("Root",None,(0,0,0))]
        w[:,0] = 1
    d = dict(positions=p, normals=np.concatenate(N), color=idx.ravel(), uvs=np.zeros((len(p), 2)),
             tag=np.concatenate(tags), tris=t, skin_ids=ids, skin_w=w, bones=bones,
             tags=list(pieces), colors=["#%02x%02x%02x" % tuple(c) for c in colors])
    mk.write_luau(OUT, name, d, "build_seating.py")
    print(name, len(t), "triangles", len(p), "vertices", len(colors), "colours")


def stool(g, base, floor):
    red, oak, tape = map(color, ("DC4C3A", "F9D797", "C5B8AC"))
    g.cyl(.83, .20, 0, S-.1, .16, red, seg=28, b=.035)
    # Paint worn away along a few irregular stretches of the rolled edge.
    P, C = g.P[-1], g.C[-1]
    a = np.arctan2(P[:, 2]-.16, P[:, 0])
    C[(np.linalg.norm(P[:,[0,2]]-[0,.16],axis=1)>.818) & (P[:, 1] > S-.065)
      & ((np.cos(5*a+.7)+np.sin(9*a)) > 1.03)] = oak
    g.cyl(.72, .09, 0, S-.235, .16, darker(red, .34), seg=16, b=0)
    feet = []
    for i in range(4):
        angle = pi/4 + i*pi/2
        direction = np.array([cos(angle), 0, sin(angle)])
        top = [0, S-.21, .16] + direction*.52
        foot = [0, floor+(.125 if i == 1 else .035), .16] + direction*.95
        g.rod(foot, top, .116, oak if i == 2 else red, seg=9, r2=.139)
        # Trim the sloping leg square to the pavement.
        g.P[-1][:, 1] = np.maximum(g.P[-1][:, 1], floor+(.093 if i == 1 else 0))
        feet.append((foot, top))
        if i == 2:
            g.rod(foot+direction*.108, top+direction*.095, .063, darker(oak, .14), seg=5)
            for h in (.22, .66):
                p = foot + (top-foot)*h + direction*.028
                delta = (top-foot)*(.077/np.linalg.norm(top-foot))
                g.rod(p-delta, p+delta, .169, tape, "metal", 10)
    for i in range(4):
        h = .41 if i % 2 else .55
        g.rod(*(f+(t-f)*h for f,t in (feet[i-1], feet[i])), .055, darker(red, .36), seg=5)
    for i in range(2):
        g.box(.48, .05, .38, -.68, floor+.025+i*.05, .83+i*.018, color("FFE6B6"), b=0, r=(0,.34+i*.11,0))
    g.box(.28, .009, .43, .3, S-.002, -.32, tape, b=0, r=(0,.48,0))


def wood(g, base, floor):
    oak, edge, red = map(color, ("EAA047", "BB6B28", "E04443"))
    g.box(2.8, .24, 2.38, 0, S-.295, 0, oak, b=.046)
    g.box(2.64, .09, 2.27, 0, S-.436, 0, edge, b=.024)
    g.pil(2.4, .18, 2.05, 0, S-.09, -.054, red, n=4, e=7)
    for s in SIDES:
        for side in SIDES:
            foot = (s*1.22, floor+.043, side*1.095)
            g.rod(foot, (s*1.14, S-.34, side*.94), .138, darker(oak, .08), seg=7, r2=.157)
        g.box(.28, 2.82, .295, 1.135*s, -.34, 1.136, oak, b=.066, r=(.122,0,0))
        g.box(.115,.14,2.09,1.18*s,(floor+S-.45)/2,0,edge,b=.019)
        # Tie the cushion to each post with an open loop and two tails.
        with g.at(s*1.16, S-.06, .98, s=(s,1,1)):
            g.box(.335, .087, .38, 0, 0, 0, red, b=.015)
            g.tube([(.14,0,0),(.24,.078,0),(.34,.03,.03),(.31,-.045,.06),(.15,-.01,0)],.033,red,seg=5)
            for t in SIDES:
                g.rod((.15,0,0), (.25,-.29,.115*t),.047,red,seg=5,r2=.034)
    g.box(2.36, .135, .135, 0, (floor+S-.31)/2, -1.02, edge, b=.021)
    for y in (-.49, .065, .62):
        g.box(2.17, .383, .175, 0, y, 1.15+(y+.34)*.122, oak, b=.044, r=(.12,0,0))
        g.box(2.04, .026, .025, 0, y-.129, 1.045+(y+.34)*.122, darker(oak,.14), b=0, r=(.12,0,0))


CHROME = color("D8C8BD")
IVORY = color("FFEBCE")


def pedestal(g, floor, size, enamel=False):
    # Stand and swivel meet on the ram only.
    g.lathe([(0,0),(size,0),(size,.085),(size-.08,.135),(.6,.222),(0,.222)],
            y=floor,z=.1,col=CHROME,mat="metal",seg=24,b=.022)
    if enamel:
        g.lathe([(0,.15),(1.14,.15),(1.14,.225),(.65,.33),(.5,.45),(.47,.6),(0,.6)],
                y=floor,z=.1,col=IVORY,seg=16,b=.018)
    top = S-.51
    g.cyl(.34 if enamel else .277,top-floor-.16,0,(floor+.16+top)/2,.1,CHROME,"metal",seg=12,b=0)


def salon(g, base, floor):
    pink, plum = map(color, ("F6888B", "6A3D5D"))
    pedestal(base, floor, 1.35)
    g.box(2.36, .14, 2.08, 0, S-.49, .05, plum, b=.052)
    g.pil(2.75,.44,2.45,0,S-.22,.05,pink,n=4,e=7)
    with g.at(0, .12, 1.306, (.10,0,0)):
        g.pil(2.6, 2.3, .4, col=pink, n=5, e=7)
        for y in (.39,-.15):
            g.pil(1.94,.056,.042,0,y,-.2,darker(pink,.33),n=2)
            g.pil(1.89,.022,.026,0,y+.043,-.199,lighter(pink,.26),n=2)
        g.pil(1.94,.42,.235,0,-.817,-.169,pink,n=3)
    for s in SIDES:
        x = 1.75*s
        g.pil(.59,.231,2.15,x,-.679,-.178,plum,n=5,e=6)
        # Fingers drape down from the wrist. Roll the front half of the pad under them.
        p = g.P[-1]
        p[:,1] -= np.maximum(0,-p[:,2]-.55)*.43
        p[:,0] += s*np.maximum(0,-p[:,2]-.55)*.19
        g.tube([(x+s*.08,-.98,-1.08),(x+s*.08,-1.09,-1.08),(x,-1.66,-.845),(x,-1.794,-.717),
                (x,-1.81,.45),(x,-1.72,.59),(x,-.745,.74)], .083,CHROME,"metal",8)
        g.rod((x,-1.8,0),(s*1.1,-1.86,0),.081,CHROME,"metal")
        g.tube([(s*.79,-1.91,.85),(s*.79,-1.91,1.36),(s*.79,-1.81,1.47),(s*.79,.36,1.47)],
               .087,CHROME,"metal",7)
        g.rod((s*.76,-1.89,-.71),(s*.84,floor+.086,-1.8),.038,CHROME,"metal")
    with g.at(0,floor+.133,-1.945,(.274,0,0)):
        g.pil(2.1,.055,.81,col=CHROME,mat="metal",n=4,e=8)
        for i in (-1,0,1):
            g.box(1.78,.023,.111,0,.031,.258*i,plum,b=.01)

def tuft(g, cloth, button):
    """A continuous quilt. Buttons sit inside the depressions, between pairs of diagonal creases."""
    n = 16
    u, v = np.meshgrid(np.linspace(-1,1,n+1), np.linspace(-1,1,n+1))
    x, y = u.ravel(), v.ravel()
    f = [(j*(n+1)+i) for j in range(n) for i in range(n)]
    t = np.array([tri for i in f for tri in [(i,i+n+1,i+1),(i+1,i+n+1,i+n+2)]])
    pleat = (np.cos(4*pi*x) * np.cos(4*pi*y))
    dip = np.zeros_like(x)
    for j in (-1,0,1):
        for i in range(-2+abs(j),3-abs(j),2):
            px, py = i*.25, j*.5
            dip += np.exp(-((x-px)**2+(y-py)**2)/.022)
            g.disc(.077, .08, px*1.15, py*1.13, -.247, button, seg=8, b=.014)
    z = -.293 + .074*dip + .014*pleat + .086*(x**8+y**8)
    p = np.stack([1.15*x,1.13*y,z],1)
    g.add(p, mk.smooth_normals(p,t), t, cloth*(1-.29*dip[:,None]-.046*pleat[:,None]))


def deep_seat(g, cloth, trim, throne):
    # The lower apron also carries the arms and ties the back into the pan.
    g.box(2.96,.219,2.53,0,S-.542,.05,trim,b=.065)
    g.pil(2.83,.47,2.49,0,S-.235,.042,cloth,n=4,e=6)
    for s in SIDES:
        g.pil(.353,.295,2.16,s*1.232,-1.383,.015,cloth,n=3,e=3.2)
        g.rod((s*1.017,-1.93,1.01),(s*1.017,-.71,1.49), .13, trim,seg=7)
    # Allow the thick rolled mantle to move back with folded arms.
    with g.at(0,.2,1.577 if throne else 1.373,(.095,0,0)):
        g.pil(2.95,2.65,.313,0,0,.129,trim,n=4,e=8)
        g.pil(2.76,2.51,.331,0,0,-.02,cloth,n=4,e=6)
        tuft(g, cloth, color("FFCB53") if throne else darker(cloth,.4))
        for s in SIDES:
            g.pil(.47,2.399,.474,s*1.137,0,-.147,cloth,n=4,e=4)


def barber(g, base, floor):
    red = color("DE3839")
    pedestal(base, floor, 1.49, True)
    deep_seat(g,red,IVORY,False)
    for s in SIDES:
        x = s*1.764
        g.box(.65,.18,1.71,s*1.608,-1.93,.05,IVORY,b=.066)
        g.pil(.501,1.29,2.036,x,-1.388,-.034,IVORY,n=4,e=6)
        g.pil(.585,.113,2.01,x,-.896,-.011,CHROME,"metal",n=3,e=7)
        g.pil(.65,.286,2.047,x,-.771,-.016,red,n=4,e=5)
        g.cyl(.189,.122,s*2.009,-1.473,.057,CHROME,"metal",10,(0,0,pi/2),.02)
        g.rod((s*.816,-1.96,-.825),(s*.816,-2.35,-1.673),.083,CHROME,"metal")
        g.rod((s*.674,-1.97,-.946),(s*.674,-1.766,-1.973),.075,CHROME,"metal")
    g.rod((2.065,-1.463,.057),(2.113,-1.093,.786),.069,CHROME,"metal",8)
    g.ball(.281,x=2.113,y=-1.065,z=.818,col=red)
    with g.at(0,-1.585,-1.94,(-.62,0,0)):
        g.pil(1.895,.298,1.135,col=red,n=4,e=6)
        g.box(1.934,.104,1.135,0,-.158,0,CHROME,"metal",b=.046)
    g.box(2.072,.113,.795,0,floor+.251,-1.73,CHROME,"metal",b=.05)
    for i in range(-2,3):
        g.box(1.828,.042,.084,0,floor+.319,-1.73+i*.137,darker(CHROME,.3),b=.015)


def throne(g, base, floor):
    velvet, gold, ruby, plum = map(color, ("963887","FFCB53","E93249","55214A"))
    deep_seat(g, velvet, gold, True)
    base.cyl(2.045,.068,0,floor+.034,0,plum,seg=32,b=0)
    base.cyl(1.916,.018,0,floor+.072,0,gold,seg=32,b=0)
    base.cyl(1.855,.018,0,floor+.085,0,darker(velvet,.163),seg=32,b=0)
    # Low gold crown curves down in the middle, away from the nape.
    crown = [(x, 1.519+.126*(1-cos(x*3.16)),1.703) for x in np.linspace(-1.5,1.5,19)]
    g.ext([(x,y) for x,y,z in crown]+[(1.5,1.295),(-1.5,1.295)],.20,0,0,1.734,gold,b=.023)
    g.tube(crown,.095,gold,"metal",seg=7)
    for i in range(-3,4):
        g.ball(.143,.174,.125,i*.411,-1.955,-1.217,lighter(gold),n=1)
    for s in SIDES:
        x = s*1.795
        g.cyl(.155,3.797,s*1.53,-.397,1.498,gold,"metal",9,b=0)
        g.cyl(.215,.249,s*1.53,1.642,1.498,gold,"metal",10,b=.027)
        g.ball(.364,x=s*1.53,y=1.956,z=1.498,col=ruby)
        g.rod((x,-.851,-.731),(s*1.496,-2.273,-.95),.144,gold,"metal",8,r2=.19)
        for z in (-.959,1.36):
            g.pil(.517,.412,.586,s*1.506,-2.285,z,gold,n=2,e=3.6)
            for i in SIDES:
                g.ball(.255,.22,.288,s*1.5+i*.107,-2.37,z-.205,lighter(gold,.18),n=1)
        g.rod((x,-.881,.678),(s*1.53,-1.976,.664),.126,gold,"metal")
        g.box(.49,.153,1.914,x,-.954,.199,gold,b=.055)
        g.pil(.547,.316,1.905,x,-.789,.192,velvet,n=4,e=3.6)
        # A single scroll, with a lifted spiral on the outside face.
        g.cyl(.238,.549,x,-.799,-.746,gold,"metal",14,(0,0,pi/2),.036)
        points = [(x+s*.273,-.799+r*cos(a),-.746+r*sin(a)) for a,r in zip(np.linspace(0,7.34,17),np.linspace(.033,.184,17))]
        g.tube(points,.038,darker(gold,.26),"metal",seg=5)
    # The ottoman follows the seat. Ease the far toe inboard during the turn.
    g.pil(1.61,.2,.86,-.3,-2.339,-2.015,velvet,n=4,e=4)
    g.box(1.48,.079,.707,-.3,-2.432,-2.015,gold,b=.032)
    for s in SIDES:
        for t in SIDES:
            g.rod((-.30+.652*s,-2.56,-2.035+t*.291),(-.3+.596*s,-2.411,-2.035+t*.253),.069,gold,seg=6,r2=.085)


def seats():
    for fn, lift in ((stool,1.05),(wood,.85),(salon,.90),(barber,0),(throne,0)):
        for h in ([0,lift] if lift else [0]):
            g, base = Geo(), Geo()
            fn(g, base, -2.6-h)
            swivel = g.finish(ao=.37)
            pieces = {"Swivel":swivel}
            if base.n:
                pieces["Stand"] = base.finish(floor=True, ao=.38)
            p = swivel["P"]
            sweep = np.linalg.norm(p[:,[0,2]],axis=1).max()
            print("sweep", round(sweep,3))
            assert sweep < 2.60
            name = ("high_" if h else "") + fn.__name__
            save("Chair_" + name, pieces)


if __name__ == "__main__":
    seats()
