"""Release mockups. Run with python -B design/art/boards.py, with Roblox fonts installed."""
import re
from draw import (DESIGN, INK, PAPER, SHADE, MUTED, LILAC, HI, LO, CORAL, TEAL, DARK, NOTE,
                  PINK, GOLD, WHITE, SKY, ROSE, BODY, KEY, PRINT, COMIC, group, dot, rect,
                  path, text, render)
from effects import star, glint, coin, bubble, droplet

OUT = DESIGN / 'png/art/ui'
PEN = 'Patrick Hand'


def asset(name, x, y, h):
    raw = (DESIGN / f'ui/art/{name}.svg').read_text()
    left, top, w, height = map(float,re.search('viewBox="([^"]+)"',raw)[1].split())
    return group(group(raw.split('>',1)[1].split('</svg>')[0],-left-w/2,-top),x,y,h/height)


def key(x,y,w,s,h=44,primary=False,quiet=False):
    c,base,shine = (PAPER,SHADE,WHITE) if quiet else (LILAC,LO,HI)
    return (rect(x,y+4,w,h,base,13,2.6) + rect(x,y,w,h-1,c,13,2.6)
            + rect(x+10,y+4,w*.46,5,shine,3)
            + (text(x+w/2,y+h/2+2,s,23,COMIC,WHITE,stroke=4) if primary
               else text(x+w/2,y+h/2+1,s,14,KEY)))


def toggle(x,y,on):
    return (rect(x,y,84,34,TEAL if on else SHADE,18,2.4)
            + dot(x+(66 if on else 18),y+17,13,LILAC,2)
            + dot(x+(63 if on else 15),y+13,4,HI)
            + text(x+(27 if on else 56),y+17,'ON' if on else 'OFF',14,KEY))


def plate(x,y,w,s,h=25):
    return rect(x,y,w,h,INK,4) + text(x+w/2,y+h/2,s,14,BODY,PAPER)


def clip(x,y):
    return group(rect(-37,-6,74,16,CORAL,7,2.4) + rect(-16,-11,32,12,LILAC,5,2.4),x,y,1,-4)


def card(title,tag,close=True):
    s = (group(rect(0,0,640,314,INK,9),8,10,alpha=.48)
         + group(rect(-320,-157,640,314,SHADE,8,2.5),320,158,1,-1.2)
         + rect(0,0,640,314,PAPER,7,3))
    for i in range(22):
        s += dot(14+i*29,10,2.2,'#D9CEBD')
    s += clip(320,0) + text(24,37,title,30,PRINT,INK,'start')
    s += text(558 if close else 615,38,tag,15,KEY,DARK,'end')
    s += path('M24 62H616','none',2.4)
    if close:
        s += key(572,10,44,'') + path('M587 25l14 14m0 -14l-14 14','none',3.5)
    return s


def fan():
    s = (rect(-10,17,20,64,TEAL,6,4)+rect(-43,67,86,21,TEAL,10,4)+rect(-29,72,24,6,SKY,3)
         + dot(0,0,60,DARK,4)+dot(0,0,54,'#D2F4E5',3))
    for a in range(0,360,90):
        s += group(path('M0 0Q-29 -31 -12 -42C9 -58 45 -25 26 -22Q5 -20 0 0Z',TEAL,3),a=a)
    for a in range(0,180,30):
        s += group(path('M0 -54V54','none',1.8),a=a,alpha=.65)
    return s+dot(0,0,14,GOLD,3)+dot(-4,-4,4,WHITE)


def tv():
    return (path('M0 -22L-35 -56M0 -22L27 -65M-37 49L-46 64M37 49L46 64','none',8)
            + rect(-70,-31,140,89,CORAL,17,5)+rect(-59,-21,87,68,SKY,14,4)
            + path('M-43 9L-27 -7M-43 29L-26 12','none',7,WHITE)
            + dot(48,-3,11,GOLD,3)+dot(48,25,11,WHITE,3))


def plant():
    s = ''
    for a in (-64,63,-36,34,0):
        s += group(path('M0 32Q-39 -10 0 -67Q39 -10 0 32Z',TEAL if a%2==0 else DARK,4)
                   + path('M0 25V-33','none',3,NOTE),a=a)
    return (s + path('M-41 20H41L31 74H-31Z',PINK,4)+rect(-47,12,94,22,ROSE,6,4)
            + group(glint(WHITE),0,53,.16))


def room():
    # 844 x 390, centre crop for the taller Counter frame.
    s = rect(-150,0,1144,400,'#FFF0CA')
    for x in range(-150,1000,42):
        s += rect(x,0,19,245,'#FADFB0')
    s += rect(-150,160,1144,100,'#75BCAC')+rect(-150,154,1144,10,'#B77A50',0,2)
    s += rect(-150,246,1144,158,'#FFF1CE')+rect(-150,236,1144,10,DARK,0,2)
    for j,y in enumerate([246,269,302,351,422][:-1]):
        b = [269,302,351,422][j]
        for i in range(-12+j%2,12,2):
            l,r = (y-80)*.32,(b-80)*.32
            s += path(f'M{422+i*l} {y}h{l}L{422+(i+1)*r} {b}h{-r}Z','#CE947A')
    for x in (122,422,722):
        m = (rect(-100,8,200,195,'#B56C48',90,3)+rect(-94,11,188,184,GOLD,90,2)
             + rect(-86,18,172,172,'#9FCAD8',86,2)
             + group(path('M-75 114L17 25M-53 130L34 45','none',12,WHITE),alpha=.4)
             + rect(-116,184,232,65,DARK,6,3)+rect(-124,176,248,17,NOTE,6,3))
        for dx in (-81,81):
            m += rect(dx-25,203,50,36,TEAL,4,2) + dot(dx,217,5,GOLD,2)
        for dx,h,c in [(52,22,CORAL),(75,31,LILAC),(97,16,TEAL)]:
            m += rect(dx-5,165-h,10,14,INK,3)+rect(dx-9,175-h,18,h,c,5,2)+rect(dx-6,181-h,12,7,PAPER,2)
        s += group(m,x,0)
    for x in (122,722):
        s += group(dot(0,321,88,INK,ry=14),x,0,alpha=.14)
        s += group(rect(-10,253,20,63,'#A9B6D5',5,3)+dot(0,317,55,'#CED8E9',3,ry=11)
                   +rect(-60,178,120,86,ROSE,23,4)+rect(-63,173,126,78,CORAL,23,4)
                   +rect(-68,235,136,43,ROSE,18,4)+rect(-68,228,136,39,CORAL,17,4)
                   +path('M-46 194Q-41 186 -25 186H17','none',5,'#FFB087')
                   +rect(-80,220,21,48,GOLD,9,3)+rect(59,220,21,48,GOLD,9,3),x,0)
    return s + group(plant(),248,197,.92) + group(plant(),596,197,.92)


def slots():
    s = card('CHOOSE A SAVE','SALON FILES',False)
    s += text(320,84,'Keep one salon for solo play and another for friends.',18)
    for i,(name,desc) in enumerate([('Solo','Day 6  ·  $280'),('Friends','Day 2  ·  $75'),
                                     ('New salon','Empty slot'),('New salon','Empty slot')]):
        x,y = 24+302*(i%2),108+68*(i//2)
        s += rect(x,y,290,58,WHITE,8,2) + rect(x+7,y+7,40,44,NOTE if i<2 else SHADE,5)
        s += text(x+27,y+30,f'0{i+1}',21,PRINT) + text(x+58,y+18,name,18,BODY,INK,'start')
        s += text(x+58,y+40,desc,14,BODY,MUTED,'start')
        s += key(x+189,y+5,94,'OPEN' if i<2 else 'START',44,quiet=i>=2)
    s += text(24,273,'Switch saves in House Rules.',16,BODY,MUTED,'start')
    return s + key(426,247,190,'SLOTS 5–8',quiet=True)


def first():
    s = card('YOUR FIRST SHIFT','HOUSE RULES',False)
    s += text(24,87,'Which services can customers ask for?',20,BODY,INK,'start')
    for i,label in enumerate(['Pimple popping','Pore pulling']):
        y = 110+i*61
        s += rect(24,y,592,53,WHITE,7,1.7)
        s += dot(52,y+26,16,NOTE if i==0 else SKY,2)+group(glint(WHITE,7),52,y+26,.15)
        s += text(83,y+26,label,20,BODY,INK,'start')+toggle(515,y+9,i==1)
    return (s + text(25,257,'You can change these anytime',16,BODY,MUTED,'start')
            + text(25,278,'in House Rules.',16,BODY,MUTED,'start') + key(390,244,226,'PUNCH IN',48,True))


def invite():
    s = card('INVITE FRIENDS','HOST   /   2 OF 4')
    s += text(24,86,'SALON CODE',16,PRINT,DARK,'start') + path('M311 80V288','none',2,SHADE)
    s += rect(24,102,265,59,NOTE,5,2)+text(157,131,'F7K  39D',34,'Builder Mono')
    s += key(24,173,126,'NEW CODE') + key(160,173,129,'ENTER CODE',quiet=True)
    s += text(24,249,'New code cancels the old one.',16,BODY,MUTED,'start')
    s += text(24,274,'You approve each guest.',16,BODY,MUTED,'start')
    s += key(332,78,133,'CO-OP')+key(476,78,140,'COMPETE',quiet=True)
    s += text(333,146,'Up to 8 hands on one customer.',16,BODY,INK,'start')
    s += rect(332,168,284,126,WHITE,8,2) + plate(345,157,128,'JOIN REQUEST')
    s += text(345,200,'Pip',20,BODY,INK,'start')+text(345,223,'@pipcuts',15,BODY,MUTED,'start')
    return s + key(344,238,120,'DECLINE',quiet=True)+key(475,238,128,'ACCEPT')


def join():
    s = card('JOIN A SALON','GUEST')
    s += text(24,89,'Enter your friend’s code.',19,BODY,INK,'start')
    s += rect(24,112,266,72,WHITE,7,3,LO)+text(157,149,'F7K  39D',32,'Builder Mono')
    s += text(24,208,'The host approves your request.',16,BODY,MUTED,'start')
    s += key(24,242,266,'REQUEST TO JOIN',45,True)
    s += rect(321,85,295,204,NOTE,4,2)+clip(466,85)
    s += text(343,118,'Pip’s salon',26,PEN,INK,'start')+group(star(),578,120,.25,13)
    s += text(343,150,'@pipcuts   /   2 of 4',16,BODY,MUTED,'start')
    s += path('M343 172H593','none',2)
    s += plate(343,185,105,'COMPETE')
    s += text(343,235,'Same customer, same order.',17,BODY,INK,'start')
    return s + text(343,259,'Highest score wins.',17,BODY,INK,'start')


def result():
    s = card('GLOSSIP','COMPETE   /   FINAL',False)
    s += rect(24,78,182,213,PINK,4,2.5)+group(glint(WHITE),53,154,.3)+group(glint(WHITE),176,109,.24)
    s += asset('cust_happy',114,87,184)+plate(37,253,156,'TILLY   /   TRIM')
    s += text(231,94,'YOU WIN!',34,COMIC,WHITE,'start',5)+group(star(),422,94,.24,13)
    for x,word in [(234,'STYLIST'),(410,'CUT'),(482,'WASH'),(573,'TOTAL')]:
        s += text(x,134,word,15,PRINT,MUTED,'start' if x==234 else 'middle')
    for i,(who,cut,wash,total) in enumerate([('1   You','96','92','94'),('2   Pip','88','94','91')]):
        y = 165+i*43
        s += rect(225,y-19,391,38,NOTE if i==0 else WHITE,4)
        for x,word in [(234,who),(410,cut),(482,wash),(573,total)]:
            s += text(x,y,word,20,PRINT if x==573 else BODY,INK,'start' if x==234 else 'middle')
    return s + key(226,245,175,'LEAVE',quiet=True)+key(415,245,201,'REMATCH',44,True)


def rules():
    s = card('HOUSE RULES','SAVE 01   /   SOLO')
    s += path('M299 80V290','none',2,SHADE)
    s += key(24,80,248,'SWITCH SAVE') + key(24,137,248,'SERVICES',quiet=True)
    s += key(24,194,248,'CONTROLS',quiet=True)+key(24,251,248,'SOUND & VOICES',quiet=True)
    s += text(320,98,'MUSIC',23,PRINT,INK,'start')+toggle(532,79,True)
    s += text(320,131,'Play these tracks',16,BODY,MUTED,'start')
    for i,name in enumerate(['Curls for Days','Foam Party','Closing Time']):
        y = 151+i*50
        s += rect(319,y,297,45,WHITE,6)+dot(342,y+22,14,INK)+dot(342,y+22,7,[CORAL,HI,TEAL][i])
        s += dot(342,y+22,2,WHITE)+text(366,y+22,name,17,BODY,INK,'start')+toggle(525,y+5,i!=1)
    return s


def catalog():
    s = card('SALON DECOR','$280   /   ON HAND')
    for i,(art,name,price,mood) in enumerate([(fan(),'Desk fan','OWNED',2),(tv(),'Block TV','$180',4),(plant(),'Parlor palm','$65',1)]):
        x=24+i*201
        s += rect(x,79,190,215,WHITE,6,2)+rect(x+7,86,176,87,[SKY,NOTE,'#C3F2DC'][i],5)
        s += group(art,x+95,123 if i==0 else 129,.52)
        s += text(x+95,193,name,19)+text(x+95,219,f'+{mood} mood',16,BODY,DARK)
        s += key(x+10,238,170,'PLACE' if i==0 else 'BUY   '+price,44,quiet=i!=0)
    return s


def bell():
    return (rect(-8,-34,16,13,LILAC,5,3)
            + path('M-29 8Q-30 -24 0 -24Q30 -24 29 8Z',GOLD,3)
            + path('M-18 -6Q-16 -13 -8 -14','none',5,WHITE)
            + rect(-34,4,68,16,CORAL,7,3)+text(0,16,'DONE!',18,COMIC,WHITE,stroke=4))


def play(phone):
    s = asset('cust_front',422,-35,526) + asset('glove_L_hover',280,276,167)
    # Goal bubble, one live service and a completed step.
    s += (path('M36 159C-7 156 0 92 32 90Q42 43 92 62C133 23 172 61 172 81C223 78 216 160 171 158Q134 188 103 164Q58 189 36 159Z',WHITE,3)
          + dot(209,154,9,WHITE,3)+dot(225,165,5,WHITE,2)
          + asset('cust_happy',64,74,78)+text(136,97,'Tilly',24,PEN)
          + text(137,125,'$32',22,COMIC,WHITE,stroke=4))
    s += rect(19,185,202,60,INK,23)+dot(48,214,22,LILAC)+group(droplet(),48,214,.185)
    s += text(81,204,'RINSE',21,COMIC,WHITE,'start')+rect(81,221,113,10,PAPER,5)+rect(81,221,72,10,TEAL,5)
    s += plate(23,251,118,'TRIM   /   DONE')
    s += rect(584,15,146,42,INK,21)+group(coin(0),605,36,.16)+text(667,36,'$85 / 220',19,COMIC,WHITE)
    s += key(741,13,73,'RULES')
    # The notification is outboard of the cheek. No plate crosses the work area.
    s += group(rect(589,145,141,53,INK,9),alpha=.76)
    s += group(bubble(0,0,14),600,147)+text(659,161,'Foam done!',16,BODY,WHITE)
    s += text(659,182,'Rinse next.',15,BODY,WHITE)
    s += rect(765,99,22,166,PAPER,11,3)
    for y in range(119,245,16):
        s += rect(771,y,10,3,MUTED,2)
    s += key(752,74,48,'')+path('M767 99l9 -9l9 9','none',4)
    s += key(752,245,48,'')+path('M767 263l9 9l9 -9','none',4)
    s += dot(776,178,25,LO,3)+dot(776,175,24,LILAC,3)
    s += path('M759 175Q776 155 793 175Q776 195 759 175Z',WHITE,2)+dot(776,175,7,INK)+dot(778,173,2,WHITE)
    if phone:
        s += key(21,321,62,'')+key(93,321,62,'')+path('M57 334l-10 9l10 9M119 334l10 9l-10 9','none',4)
        s += key(167,321,108,'STATION')+key(561,321,80,'DROP')+key(651,321,88,'TOOLS')
    else:
        s += plate(22,330,234,'A / D  Orbit  ·  W / S  Height',33)+key(267,323,105,'STATION')
        s += key(608,321,113,'TOOLS')
    return s + group(bell(),785,345)


def place(phone):
    s = rect(21,49,195,90,PAPER,6,3)+clip(118,49)
    s += text(37,80,'DESK FAN',24,PRINT,INK,'start')+text(37,111,'+2 mood',17,BODY,DARK,'start')
    # The highlighted region sits on the actual counter, clear of the floor.
    s += path('M200 265V289H644V265Z','#B57049',3)
    s += path('M279 180H565L644 274H200Z',NOTE,3)
    s += path('M288 188H556L633 273H211Z', '#A1F7D8',3,DARK)
    for i in range(1,6):
        s += path(f'M{288+268*i/6} 188L{211+422*i/6} 273','none',1.8,DARK)
    s += path('M269 209H575M249 231H595M230 252H614','none',1.8,DARK)
    s += path('M377 209H467L491 252H353Z',TEAL,4,WHITE)
    s += dot(422,231,62,INK,ry=9)+group(fan(),422,144,.98)
    s += plate(354,26,136,'FITS HERE',28)
    s += plate(260,281,324,'Drag to move  ·  Tap a tile to adjust' if phone else 'Drag to move  ·  Click a tile to adjust',30)
    return s + key(36,323,124,'CANCEL',quiet=True)+key(527,323,118,'ROTATE')+key(658,323,148,'PLACE',44,True)


def build():
    base = room()
    proof = rect(0,0,1680,940,INK) + text(28,42,'RAGDOLL SERVICE',38,COMIC,PAPER,'start')
    proof += text(1652,40,'POCKET   /   844 × 390',18,KEY,HI,'end')
    titles = ['Save slots','First shift','Host invite','Compete result','Height and alerts',
              'House Rules','Decor catalog','Placement','Guest request']
    for phone in [True,False]:
        w,h = (844,390) if phone else (1440,810)
        k = h/390
        device = 'phone' if phone else 'desktop'
        for i,fn in enumerate([slots,first,invite,result,play,rules,catalog,place,join],1):
            scene = group(base,w/2-422*k,0,k)
            if fn in (play,place):
                overlay = fn(phone)
                if phone:
                    scene += overlay
                else:
                    scene += group(overlay,0,72,w/844)
            else:
                scale = 1 if phone else 1.7
                scene += group(rect(0,0,w,h,INK),alpha=.6)
                scene += group(fn(),w/2-320*scale,h/2-157*scale,scale)
            render(OUT,f'{i:02}_{fn.__name__}_{device}',scene,w,h)
            if phone:
                x = 28 + (i-1)%3 * 548
                y = 94 + (i-1)//3 * 284
                proof += text(x,y,f'{i:02}    {titles[i-1]}',19,BODY,PAPER,'start')
                proof += (f'<clipPath id="panel{i}"><rect x="{x}" y="{y+19}" width="528" height="244"/></clipPath>'
                          f'<g clip-path="url(#panel{i})">{group(scene,x,y+19,528/844)}</g>')
    render(OUT,'overview',proof,1680,940)


if __name__ == '__main__':
    build()
