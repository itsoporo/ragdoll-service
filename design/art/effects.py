"""Render the salon flipbooks, full-resolution overlay and exposure proof."""
from math import cos, sin, pi, tau
from draw import (DESIGN, INK, PAPER, HI, LO, WHITE, LILAC, CORAL, GOLD, SKY, TEAL,
                  NOTE, PRINT, KEY, COMIC, group, dot, rect, path, text, render)

OUT = DESIGN / 'png/vfx'


def glint(c=WHITE, w=0):
    return path('M0 -90 Q8 -12 65 0 Q8 10 0 90 Q-8 12 -65 0 Q-8 -10 0 -90Z', c, w)


def star():
    return (path('M-13 -75Q0 -104 13 -75L30 -38L73 -33Q101 -30 81 -9L49 22L57 64Q62 94 36 80L0 59L-37 80Q-62 94 -57 64L-49 22L-81 -9Q-101 -30 -73 -33L-30 -38Z', GOLD, 10)
            + path('M-51 67L0 38L51 65Q54 81 45 77L0 52L-42 77Q-56 84 -51 67M48 15L37 8L81 -22Q90 -24 77 -12', '#F89238')
            + path('M-66 -18L-22 -25L-5 -62', 'none', 10, '#FFFAD4')
            + dot(-10,-9,7,INK,ry=14) + dot(13,-12,7,INK,ry=14)
            + dot(-26,10,9,CORAL,ry=5) + dot(29,6,9,CORAL,ry=5))


def droplet():
    return (path('M0 -94C-8 -54 -62 -18 -62 27A62 62 0 0 0 62 27C62 -18 8 -54 0 -94Z', '#61CDF9', 9)
            + path('M-54 30Q15 87 55 17C66 95 -46 112 -54 30', '#3397E0')
            + path('M-37 10Q-34 0 -19 -19', 'none', 14, WHITE)
            + dot(-39,30,6,WHITE) + path('M12 68Q29 64 34 54','none',6,SKY))


def bubble(x,y,r):
    return group(dot(0,0,45,'#ADE2F8',5) + dot(-3,-5,39,'#EFFCFF')
                 + dot(13,21,14,'#DBCFFF',ry=7) + dot(-13,-16,16,WHITE)
                 + path('M-29 -11Q-24 -25 -12 -28','none',5,'#90D5E6'),x,y,r/45)


def coin(t):
    f = max(.09, abs(cos(tau*t)))
    dx = 20*(1-f)
    side = rect(-77*f-dx,-87,154*f+2*dx,174,'#DF8530',77*f,9)
    for i in range(-3,4):
        side += path(f'M{-dx} {i*21}h{dx*2}', 'none', 5, '#A75526')
    face = (dot(0,0,79,GOLD,8,ry=87) + dot(0,0,61,'#FBA231',5,'#BC682B',68)
            + path('M-63 -33Q-42 -77 8 -77M63 33Q42 77 -8 77','none',9,NOTE)
            + path('M24 -26C-24 -55 -47 -4 -1 0S24 52 -26 27M0 -48V47','none',22,'#A65526')
            + path('M24 -29C-24 -58 -47 -7 -1 -3S24 49 -26 24M0 -51V44','none',11,NOTE))
    if cos(tau*t) < 0:
        face += dot(0,0,59,'#FBA231',ry=65) + group(star(),k=.56)
    return group(side + group(face,dx if sin(tau*t)>=0 else -dx,0,f'{f} 1'),a=9)


def frame(kind,i):
    t = i/15
    loop = i/16
    punch = min(1,.28+t*5) * (1-.83*t**4)
    if kind == 'slap':
        return group(star(),0,0,punch*(1+.11*sin(t*tau)),t*78-38)
    if kind == 'daze':
        spiral = 'M' + ' L'.join(f'{r*cos(a):.2f} {r*sin(a):.2f}' for a,r in
                                 [(j*.105,6+.62*j) for j in range(135)])
        s = path(spiral,'none',24) + path(spiral,'none',12,HI)
        return group(s + dot(84,1,14,GOLD,6),0,0,1,360*loop)
    if kind == 'shine':
        return (group(glint(GOLD,8)+group(glint(),k=.66),0,0,punch*(1+.16*sin(t*pi)),t*48-24)
                + group(glint(WHITE,9),72,-59,.06+.37*sin(t*pi)**2,8)
                + group(glint(WHITE,9),-75,45,.04+.24*sin(t*pi)**2,-4))
    if kind == 'water':
        return group(droplet(),0,0,f'{.8+.26*t} {1.1-.34*t}',-22+40*t)
    if kind == 'foam':
        return group(bubble(44,-57-10*t,23-12*t)+bubble(-44,-20,39)+bubble(22,3,58)
                     + bubble(-24,33,39)+bubble(64,40,18),0,0,punch,-12+32*t)
    if kind == 'snips':
        s = ''
        for j,c in enumerate(('#A95B3D','#DA8041','#9A5B58')):
            x = (j-1)*(27+40*t)
            lock = (path('M-15 -38L19 -41Q-7 -8 18 43Q-24 28 -15 -38Z',c,7)
                    + path('M-5 -28L-7 -2','none',7,'#FFC184'))
            s += group(lock,x,(-1)**j*(16+21*t),1 if j==1 else .79,(-1)**j*(35+120*t))
        return s
    if kind == 'pop':
        s = ''
        for j in range(7):
            a = j*tau/7
            r = (20+77*t)*(.82 if j%2 else 1)
            s += group(dot(0,0,14,NOTE,5,ry=22)+dot(-4,-9,5,WHITE),
                       r*sin(a),-r*cos(a),.94-.56*t,j*360/7)
        goo = (path('M-28 -27C-67 -88 4 -95 8 -52S57 -81 73 -44S18 0 62 21S75 85 36 60S9 33 -11 67S-76 63 -52 29S-80 18 -81 -15S-4 10 -28 -27Z', '#FFDF74',8)
               + path('M-30 -4Q-5 1 -10 -25M-42 40L-35 30','none',11,WHITE))
        return s+group(goo,0,0,max(.015,min(.86,.28+t*4,1.57-2*t)),t*50)
    if kind == 'coin':
        return coin(loop)
    return rewind(loop)


def rewind(t):
    # The edge is intentionally continuous. Keep all marks outside the face.
    s = (f'<defs><radialGradient id="warp{int(t*16)}" r="69%">'
         '<stop offset="47%" stop-color="#19FFAC" stop-opacity="0"/>'
         f'<stop offset="71%" stop-color="#32FF99" stop-opacity="{.18+.05*cos(t*tau)}"/>'
         '<stop offset="84%" stop-color="#00DF94" stop-opacity=".46"/>'
         '<stop offset="100%" stop-color="#00584D" stop-opacity=".93"/></radialGradient></defs>'
         + rect(-128,-128,256,256,f'url(#warp{int(t*16)})'))
    for j in range(60):
        a = j*6 - 24*t
        s += group(path('M0 -116v'+('12' if j%5==0 else '5'),'none',2 if j%5==0 else 1,'#CBFFE0'),
                   a=j*6,alpha=.65 if j%5==0 else .32)
        if j%4==0:
            s += group(path('M-3 -112Q-25 -110 -36 -99Q-17 -107 -3 -106L-7 -101L8 -109L-8 -118Z','#95FFBB'),
                       a=a,k='-1 1',alpha=.83)
        if j%3==0:
            s += group(path('M-7 -190L0 -120L6 -190Z','#8EFFAB'),a=a,alpha=.18)
    return f'<svg x="-128" y="-128" width="256" height="256" viewBox="-128 -128 256 256" overflow="hidden">{s}</svg>'


def build():
    kinds = ['slap','daze','shine','water','foam','snips','pop','coin','rewind']
    labels = ['Slap stars','Dazed','Shine','Rinse','Lather','Hair snips','Pop','Tips','Rewind']
    proof = rect(0,0,1480,1200,INK)+rect(740,0,740,1200,PAPER)
    for j,kind in enumerate(kinds):
        cells = [frame(kind,i) for i in range(16)]
        art = ''.join(group(s,128+i%4*256,128+i//4*256) for i,s in enumerate(cells))
        render(OUT,kind,art,1024,1024)
        for x,c in [(0,PAPER),(740,INK)]:
            y = 174+j*114
            proof += rect(x+32,y-57,676,1,'#635A77' if not x else '#C5BFD2')
            proof += text(x+38,y,labels[j].upper(),22,PRINT,c,'start')
            for k,i in enumerate([1,4,7,10,13]):
                proof += group(cells[i],x+215+k*110,y,.38 if j!=8 else .34)
    for x,c,tag in [(0,PAPER,'INK'),(740,INK,'PAPER')]:
        proof += text(x+36,55,'SALON FX',46,COMIC,c,'start') + text(x+701,49,tag+'   /   4 × 4',18,KEY,c,'end')
        for k,i in enumerate([2,5,8,11,14]):
            proof += text(x+215+k*110,94,f'{i:02}',15,KEY,c)
    render(OUT,'contact',proof,1480,1200)
    render(OUT,'rewind_full',group(rewind(0),128,128),256,256,4)


if __name__ == '__main__':
    build()
