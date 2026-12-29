"""A01 folded towel and A07 Corner Shop linens. Blender -b --factory-startup -P tools/blender/build_linens.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from propkit import Geo, darker, unit
from build_seating import save, color, CHROME

CREAM, TEAL, TAB = map(color, ("FFEBCC", "2E9D9D", "F48625"))


def strip(g, rows, colors, folded=False):
    """Sweep a closed contour along a fold. Duplicate the seam at each colour change."""
    rows = np.array(rows)
    n = len(rows[0])
    e = np.roll(rows,-1,1)-np.roll(rows,1,1)
    normals = np.cross(e, np.gradient(rows,axis=0))
    if (normals*(rows-rows.mean(1)[:,None])).sum()<0:
        normals = -normals
    for i, col in enumerate(colors):
        p = np.vstack(rows[i:i+2])
        tri = []
        for j in range(n):
            k = (j+1)%n
            tri += [(j,k,n+j),(n+j,k,n+k)]
        g.add(p,np.vstack(normals[i:i+2]),tri,col)
    for i in (0,-1):
        p = rows[i]
        normal = unit(p.mean(0)-rows[1 if i==0 else -2].mean(0))
        if folded:
            # Join top and bottom at each hinge. A fan across the whole side
            # slices through the turned-up lip when the last two bones bend.
            mid = n//2-2
            tri = [(n-2,n-1,n-3),(mid-1,mid,mid+1)]
            for a in range(-1,mid-1):
                b = n-4-a
                tri += [(a%n,a+1,b),(b,a+1,b-1)]
            g.add(p,[normal]*n,tri,colors[i])
        else:
            g.add(np.vstack([p,p.mean(0)]),[normal]*(n+1),[(n,k,(k+1)%n) for k in range(n)], colors[i])


def rails(prefix, at, half):
    bones = []
    for letter,x in (("L",-half),("R",half)):
        parent = "TowelRoot"
        for j,(y,z) in enumerate(at):
            name = prefix+letter+str(j+1)
            bones.append((name,parent,(x,y,z)))
            parent = name
    return bones


def weights(P, along, half):
    """Interpolate across a pair of three-link chains, easing out of the pin."""
    w = np.zeros((len(P),7))
    w[:,0] = np.clip(1-along,0,1)
    f = np.clip(.5+.5*P[:,0]/half,0,1)
    for j in range(3):
        k = np.maximum(0,1-np.abs(np.minimum(along,3)-j-1))
        w[:,1+j], w[:,4+j] = (1-f)*k, f*k
    return w


def hot():
    g = Geo()
    # The lower fold stops just behind the first hinge. The tab and both
    # selvedges belong to the upper fold so they travel with the free lip.
    xs = [-.38,-.35,-.26,0,.2,.234,.271,.307,.35,.38]
    colors = [TEAL if i in (4,6) else CREAM for i in range(len(xs)-1)]
    for upper in (False,True):
        def row(x):
            tip = -.68 if upper else -.374
            base = .28
            y,r = (.071,.047) if upper else (-.041,.064)
            corner = abs(x)>.362
            if corner:
                tip,base,r = tip+.023,base-.023,r-.016
            edge = [tip+r]+([-.58,-.48,-.38] if upper else [])+[.11,base-r]
            path = [(z,r) for z in edge]+[(base-.008,.68*r),(base,0),(base-.008,-.68*r)]
            path += [(z,-r) for z in edge[::-1]]+[(tip+.008,-.68*r),(tip,0),(tip+.008,.68*r)]
            return [(x,y+dy+.006*np.sin(x*12+z*4),z) for z,dy in path]
        strip(g,[row(x) for x in xs],colors,folded=True)
    g.box(.057,.025,.087,-.332,.102,-.657,TAB,b=.008,r=(.04,-.1,0))
    bones = [("TowelRoot",None,(0,0,0))]+rails("Towel",[(.07,z) for z in (-.38,-.48,-.58)],.26)
    save("HotTowel",{"Fold":g.finish(ao=.32)},bones,
         lambda p: weights(p, np.where(p[:,1]>.018,(-p[:,2]-.38)*10+.5,0),.26))


def wall():
    # Rail and hooks share a fixed root. Each towel is a closed folded tube
    # with two woven stripes and a little slack between the rails.
    g = Geo()
    g.box(3.7,.34,.18,0,0,.04,color("C78D51"),b=.043)
    for i in range(4):
        x = -1.35+i*.9
        g.tube([(x,0,-.015),(x,-.04,-.26),(x,.105,-.314)],.046,CHROME,"metal",6)
    save("LinenRail",{"Fixed":g.finish(ao=.31)})
    g = Geo()
    def row(y):
        k = 1-.55*np.exp(-y*3.5)
        outline = [(-.396,0),(-.368,-.045),(-.28,-.057),(-.18,-.057),(-.09,-.048),
                   (.023,-.055),(.13,-.06),(.23,-.058),(.33,-.05),(.396,0),
                   (.35,.041),(.23,.056),(.13,.055),(.023,.05),(-.09,.05),(-.18,.056),(-.3,.05),(-.36,.04)]
        return [(x*k, -y+.12*abs(x)-.05+.022*np.sin(13*x)*min(y,1),
                 -.202+z+(.065-.021*y)*np.sin(19*x+y*.7)) for x,z in outline]
    strip(g,[row(y) for y in (0,.26,.56,.86,1.13,1.39,1.445,1.492,1.543,1.7)],
          [TEAL if i in (5,7) else CREAM for i in range(9)])
    bones = [("TowelRoot",None,(0,0,0))]+rails("Rail",[(y,-.202) for y in (-.05,-.61,-1.18)],.2)
    data = g.finish(ao=.28)
    # Three colourways in one skinned mesh. Each has independent sway.
    sections = {}
    for index, c in enumerate((CREAM, color("54AB92"), color("CE5341"))):
        d = dict(data)
        d["P"] = data["P"]+[-1.35+.9*index,0,0]
        if index:
            d["C"] = np.where((data["C"][:,0]>.6)[:,None], c, CREAM)
        sections["Drop"+str(index+1)]=d
    def skin(p):
        w = np.zeros((len(p),19))
        for i in range(3):
            x = -1.35+.9*i
            mask = np.abs(p[:,0]-x)<.44
            q = p[mask]-[x,0,0]
            k = weights(q, -q[:,1]/.565, .20)
            w[mask,0], w[mask,1+i*6:7+i*6] = k[:,0], k[:,1:]
        return w
    rig = bones[:1]
    for i in range(3):
        for name,parent,(x,y,z) in bones[1:]:
            rig.append((name+str(i),parent if parent=="TowelRoot" else parent+str(i),(x-1.35+.9*i,y,z)))
    save("HangingTowels",sections,rig,skin)


hot()
wall()
