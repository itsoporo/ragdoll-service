"""Edition 02. Tool-space solids shared by the in-hand rig and the simpler, stationary counter copy.
Each builder takes a Tool (one Blender Geo per moving group) and a flag for the counter version.
"""
import math
import numpy as np
from propkit import PI, arc

FLAT = BACK = (PI / 2, 0, 0)
SIDE = (0, PI / 2, 0)
X = (0, 0, -PI / 2)


def cut(t, low, kitchen):
    # The rails cross at the pin. Each ring stays on its blade, even when the driver closes the scissors.
    pivot, col = (-.2, "red") if kitchen else (-.16, "mint")
    for side, name in ((1, "bladeA"), (-1, "bladeB")):
        t.on(name)
        with t.at(s=(side, 1, 1)):
            y = -.022 * side
            z = .34 if kitchen else .31
            long = .244 if side < 0 and kitchen else .163
            t.ring(.16, .069, .235, 0, z, seg=10 if low else 12, side=4 if low else 6,
                   ry=long, flat=1.04, r=FLAT, col=col)
            t.ext([(-.055,pivot),(.047,pivot-.05),(.246,z-long+.02),(.126,z-long+.085)],
                  .058, y=y, r=FLAT, b=0 if low else .009, col=col)
            if kitchen:
                t.ring(.118,.029,.235,0,z,ry=long-.042,flat=2.25,r=FLAT,seg=9 if low else 10,side=4,col="navy")
                if side > 0:
                    t.tube([(.37,0,.46),(.405,0,.515),(.408,0,.573),(.388,0,.61),(.337,0,.624)],
                           .039,r2=.02,seg=4 if low else 6,col=col)
                # Double bevel towards the point. Raised red inlays on both exposed faces.
                blade = [(-.021,-1.02),(.056,-.69),(.083,-.34),(.084,-.18),(.025,-.119),(-.078,-.158),(-.103,-.41)]
                t.ext(blade,.04,y=y,r=FLAT,b=0 if low else .009,col="steel")
                for face in (-1,1):
                    if not low or face == 1:
                        t.ext([(-.02,-.974),(.057,-.56),(.063,-.289),(.008,-.337)],
                              .005,y=y+face*.021,r=FLAT,b=0,col="red")
                    if not low:
                        t.ext([(-.021,-.992),(-.101,-.415),(-.072,-.313),(-.057,-.48)],
                              .004,y=y+face*.021,r=FLAT,b=0,col="edge")
            else:
                blade = [(-.062,-.094),(-.094,-.622)] + arc(0,-.626,.094,PI,2*PI,6) + [(.081,-.15),(.041,-.091)]
                t.ext(blade,.042,y=y,r=FLAT,b=0 if low else .012,col="steel")
    t.on("body").cyl(.078 if kitchen else .056, .14, 0,0,pivot,seg=8 if low else 9,
                     b=0 if low else .013,col="gold" if kitchen else "steel")
    t.box(.106 if kitchen else .072,.005,.016,0,.071,pivot,r=(0,.64,0),b=0,col="navy")


def trimmer(t, low):
    t.box(.54,.055,.205,0,-.045,-.681,b=0 if low else .012,col="steel")
    t.box(.242,.06,.235,0,-.039,-.524,b=0,col="steel",tone=-.18)
    for k in range(7):
        t.box(.049,.047,.158,(k-3)*.077,-.045,-.841,b=0,top=.84,col="steel")
    t.on("cutter").box(.446,.044,.156,0,.006,-.697,b=0,col="steel",tone=-.23)
    for k in range(6):
        t.box(.043,.033,.1,(k-2.5)*.077,.001,-.809,b=0,top=.7,col="edge")
    t.on("body").cyl(.075,.093,0,.042,-.46,b=0,seg=6 if low else 10,col="gold")
    with t.at(0,0,-.46,r=(0,.62,0)):
        for side in (-1,1):
            t.box(.096,.065,.052,side*.071,.101,0,r=(0,0,side*.5),b=0 if low else .012,col="gold")
    for side in (-1,1):
        t.on("body" if side == -1 else "lever")
        with t.at(s=(side,1,1)):
            t.ext([(-.018,-.48),(.088,-.478),(.169,-.403),(.21,-.287),(.225,-.12),
                   (.146,-.122),(.124,-.293),(.08,-.365),(.004,-.4)],.086,r=FLAT,b=0 if low else .014,col="steel")
            t.box(.144,.18,.787,.221,0,.198,r=(0,.079,0),b=0 if low else .033,col="cobalt")
            if side == -1:
                t.tube([(.246,0,.291),(.32,0,.318),(.359,0,.36),(.364,0,.415),(.342,0,.451)],
                       .042,r2=.013,seg=4 if low else 6,col="steel")
    # The end of the spring disappears inside the moving rubber sleeve under compression.
    a = np.linspace(0,11*PI,12 if low else 29)
    t.on("spring").tube(np.stack([np.linspace(-.16,.16,len(a)),.018+.062*np.cos(a),.02+.062*np.sin(a)],1),
                        .025,seg=3 if low else 4,col="gold",caps=False)


def brush(t, low):
    # One rounded maple paddle. The heel is open all the way through.
    edge = [(0,-1.245),(.144,-1.215),(.251,-1.124),(.3,-.969),(.3,-.558),(.256,-.423),(.16,-.315),
            (.114,-.232),(.104,-.1),(.116,.42)]
    t.ext(edge + [(-x,z) for x,z in edge[:0:-1]],.166,y=.026,r=FLAT,b=0 if low else .028,col="wood")
    t.ring(.093,.048,0,.026,.494,seg=9 if low else 12,side=4 if low else 7,flat=1.78,r=FLAT,col="wood")
    if not low:
        for z,w in ((-.91,.195),(-.697,.123)):
            t.ext([(-w,z),(-w*.65,z-.051),(0,z-.058),(w,z),(0,z-.037),(-w*.67,z-.036)],
                  .003,y=.11,r=FLAT,b=0,col="wood",tone=-.14)
    n = 5 if low else 7
    t.ext(arc(0,-.548,.278,0,PI,n)+arc(0,-.975,.278,PI,2*PI,n),.089,y=-.078,r=FLAT,
          b=0 if low else .021,col="coral")
    t.on("bristles")
    for i in range(3):
        for j in range(5):
            # The root reaches into the cushion so the two end rows do not float at +/-9 degrees.
            t.lathe([(0,-.34),(.052,-.34),(.042,-.063)],(i-1)*.164,0,-.76+(j-2)*.16,
                    seg=5 if low else 6,b=0,col="bristle",tone=.09*((i+j)%2))


def turbine(t, low, blades, r, depth):
    # Swept silver vanes. A single rotor spans the two open side intakes on W3.
    contour = [(.09,-.08),(.33,-.32),(.66,-.47),(.865,-.404),(.986,-.16),(.993,.098),
               (.917,.322),(.76,.475),(.676,.285),(.51,.16),(.292,.109),(.095,.16)]
    for i in range(blades):
        with t.at(r=(0,0,i*2*PI/blades)):
            poly = [(x*r,y*r*(1.46 if blades==3 else .86)) for x,y in (contour[::2] if low else contour)]
            t.ext(poly,depth,b=0 if low else .011,col="steel")


def fan(t, low):
    t.lathe([(0,-.43),(.137,-.43),(.149,-.38),(.155,.396),(.124,.493)],seg=8 if low else 12,b=0,col="aqua")
    t.box(.113,.17,.05,0,.262,.147,b=0 if low else .018,col="white")
    with t.at(0,.92,-.02):
        if low:
            t.lathe([(.47,-.12),(.47,.12),(.411,.12),(.411,-.12),(.47,-.12)],r=BACK,seg=11,b=0,col="aqua")
        else:
            for side in (-1,1):
                t.ring(.439,.035,0,0,side*.086,seg=18,side=4,col="aqua")
        for i in range(4):
            a = i*PI/2
            with t.at(r=(0,0,a)):
                t.box(.395,.03,.041,.232,0,-.118,b=0,col="edge")
                t.box(.345,.036,.043,.27,0,.109,b=0,col="aqua")
                if not low:
                    t.box(.038,.045,.22,.436,0,0,b=0,col="aqua")
        t.disc(.116,.065,0,0,-.146,seg=8 if low else 12,b=0 if low else .016,col="lemon")
        t.disc(.144,.17,0,0,.195,seg=6 if low else 10,b=0 if low else .024,col="jade")
        if not low:
            for i in range(5):
                with t.at(r=(0,0,2*PI*i/5)):
                    t.box(.048,.018,.007,.083,0,.282,b=0,col="navy")
        t.on("rotor")
    with t.at(0,.92,-.02):
        turbine(t,low,3,.39,.058)
        t.disc(.087,.21,seg=8,b=0,col="gold")


def blower_grip(t, low, top=.372):
    t.box(.253,top+.442,.303,0,(top-.442)/2,.024,b=0 if low else .047,r=(-.065,0,0),col="navy")
    if not low:
        for k in range(3):
            t.box(.255,.025,.297,0,-.04-k*.088,.022+k*.005,b=.006,col="navy",tone=.115)
    t.on("button").box(.145,.148,.099,0,.149,-.145,b=0 if low else .022,col="lemon")
    t.on("body")


def leaf(t, low):
    blower_grip(t, low, .295)
    t.box(.502,.257,.533,0,-.533,.055,b=0 if low else .046,col="navy")
    for side in (-1,1):
        t.box(.03,.104,.201,side*.25,-.519,.055,b=0 if low else .009,col="amber")
    # The stepped intake shell is hollow. A dark liner gives the impeller a reading from either side.
    with t.at(0,.66,.02):
        if low:
            t.lathe([(.422,-.268),(.422,.268),(.317,.268),(.317,-.268),(.422,-.268)],r=X,seg=12,b=0,col="amber")
        else:
            t.lathe([(.419,-.204),(.439,-.126),(.439,.126),(.419,.204),(.37,.263),(.329,.263),
                     (.329,-.263),(.37,-.263),(.419,-.204)],r=X,seg=18,b=0,col="amber")
            for s in (-1,1):
                t.ring(.343,.031,s*.267,0,0,r=SIDE,seg=16,side=5,col="amber",tone=.09)
            t.lathe([(.324,.25),(.324,-.25),(.33,-.25),(.33,.25),(.324,.25)],seg=16,b=0,r=X,col="navy")
        # Keep the handle behind the intake and curl the trailing lip down to the pistol grip.
        t.ext([(-.5,-.13),(-.475,.11),(-.358,.285),(-.196,.397),(-.1,.409),(-.351,.06),(-.373,-.13)],
              .368,r=SIDE,b=0 if low else .021,col="amber")
    t.box(.259,.174,.192,0,.286,.202,b=0 if low else .028,r=(.15,0,0),col="navy")
    with t.at(0,.5,-1.2):
        # A flared rectangular mouth narrowing into a tall throat.
        t.ext([(0,-.069),(0,.069),(-.76,.182),(-.86,-.145)],.4,r=SIDE,b=0 if low else .024,col="navy")
        t.box(.487,.164,.068,0,0,.034,b=0 if low else .02,col="lemon")
        t.box(.412,.103,.008,0,0,-.004,b=0,col="ink")
    t.on("impeller")
    with t.at(0,.66,.02,r=SIDE):
        turbine(t,low,6,.306,.461)
        t.disc(.108,.569,seg=8 if low else 12,b=0 if low else .021,col="amber")


def pressure(t, low):
    blower_grip(t, low)
    t.box(.304,.127,.35,0,-.445,.039,b=0 if low else .024,col="navy")
    t.tube([(0,-.414,-.065),(0,-.407,-.344),(0,-.323,-.491),(0,-.209,-.552),
            (0,-.035,-.553),(0,.175,-.508),(0,.308,-.375),(0,.373,-.27)],
           .056,seg=4 if low else 8,col="navy",caps=False)
    # Recess the square end of the barrel behind the inclined face. The angled collar
    # fills the underside without poking through the top of the pressure scale.
    t.disc(.278,.601,0,.58,-.014,b=0 if low else .036,seg=10 if low else 16,col="cobalt")
    t.cyl(.229,.179,0,.532,.317,r=(PI/3,0,0),seg=8 if low else 12,b=0,col="cobalt")
    t.disc(.194,.21,0,.58,-.311,b=0,seg=8 if low else 14,col="steel")
    if not low:
        t.disc(.289,.038,0,.58,-.244,b=.008,seg=14,col="cobalt",tone=.24)
        t.box(.188,.152,.174,0,.271,-.294,b=.025,col="cobalt")
    for z in (-.17,.156):
        if low:
            t.cyl(.151,.305,0,.97,z,seg=6,b=0,col="red")
        else:
            t.lathe([(0,.81),(.121,.81),(.158,.865),(.158,1.088),(.123,1.157),(0,1.157)],
                    0,0,z,b=0,seg=12,col="red")
        t.cyl(.081,.074,0,1.188 if not low else 1.147,z,seg=6 if low else 10,b=0,col="steel")
    # Keep the face, scale and pointer in the joint's tilted frame.
    tilt = (-PI/6,0,0)
    with t.at(0,.63,.487,r=tilt):
        t.disc(.303,.128,0,0,-.088,seg=10 if low else 14,b=0 if low else .018,col="lemon")
        badge(t,0,0,-.019,.248,"white",10 if low else 16)
        if not low:
            for k in range(5):
                with t.at(r=(0,0,.11+k*.405)):
                    t.add([(-.011,.166,-.016),(.011,.166,-.016),(.011,.222,-.016),(-.011,.222,-.016)],
                          [(0,0,1)]*4,[(0,1,2),(0,2,3)],col="navy")
            t.ext(arc(0,0,.222,-.36,1.25,4)+arc(0,0,.165,1.25,-.36,4),.006,z=-.014,b=0,col="red")
    t.on("needle")
    with t.at(0,.63,.487,r=tilt):
        t.ext([(-.025,-.024),(.025,-.024),(.013,.199),(-.008,.199)],.017,b=0,col="red")
        if not low:
            t.disc(.043,.027,seg=9,b=0,col="red")
    # Real trumpet bore, rolled lip and telescoping sleeve on the sliding group.
    t.on("nozzle")
    with t.at(0,.58,0,r=(-PI/2,0,0)):
        if low:
            t.lathe([(.153,.421),(.47,1),(.399,1),(.09,.42)],seg=10,b=0,col="lemon")
        else:
            t.lathe([(.139,.401),(.154,.538),(.203,.686),(.282,.819),(.432,.94),(.47,.948),(.47,.987),
                     (.448,1),(.414,.992),(.259,.856),(.168,.699),(.106,.51)],seg=14,b=0,col="lemon")
            t.cyl(.113,.035,0,.514,0,seg=8,b=0,col="ink")
            t.lathe([(.181,.297),(.181,.478),(.141,.478)],seg=14,b=0,col="steel")


def cream(t, low):
    # Frosted body, heart and lid in one well. The cap leans along Z instead of overhanging the next well.
    t.lathe([(0,0),(.3,0),(.36,.045),(.36,.247),(.307,.293),(0,.293)],0,0,-.126,b=0,seg=12,col="blush")
    t.cyl(.296,.064,0,.302,-.126,b=0,seg=12,col="white")
    heart = [(0,-.081),(-.077,-.002),(-.09,.036),(-.061,.077),(-.028,.071),(0,.046),
             (.028,.071),(.061,.077),(.09,.036),(.077,-.002)]
    with t.at(0,.155,-.126,r=(0,.78,0)):
        t.ext(heart,.024,z=.355,b=0,col="cream")
    t.lathe([(.274,.324),(.257,.382),(.157,.406),(.13,.46),(.06,.48),(0,.545)],0,0,-.126,b=0,seg=9,col="cream")
    t.cyl(.299,.094,0,.286,.385,r=(1.11,0,0),b=0,seg=12,col="ice")


def dab(t, low):
    # A curled peak offset over the two fingers.
    t.lathe([(0,-.106),(.101,-.102),(.14,-.061),(.114,-.015),(.07,-.009),(.056,.025),(0,.046)],
            0,0,-.15,b=0,seg=11,col="cream")
    t.tube([(0,.002,-.15),(-.015,.046,-.16),(-.054,.062,-.173)],.05,r2=.003,seg=6,col="cream")


def mask(t, low):
    t.lathe([(.066,-.418),(.088,.474),(.074,.521),(0,.54)],r=BACK,seg=8 if low else 12,b=0,col="maple")
    t.cyl(.085,.14,0,0,-.427,r=BACK,r2=.068,b=0 if low else .01,seg=8 if low else 12,col="gold")
    edge = [(.061,-.476),(.096,-.625),(.17,-.806),(.18,-.889),(.145,-.92)]
    t.ext(edge+[(-x,z) for x,z in edge[::-1]],.058,r=FLAT,b=0 if low else .011,col="mint")
    t.on("clay").tube([(-.143,.055,-.864),(-.085,.068,-.823),(-.008,.068,-.808),(.061,.061,-.817),(.132,.054,-.852)],
                      .052,r2=.029,seg=5 if low else 8,col="clay")
    if not low:
        t.tube([(-.115,.071,-.828),(-.066,.084,-.802),(.024,.08,-.785),(.117,.064,-.837)],
               .028,r2=.006,seg=7,col="clay",tone=.22)


def tub(t, low):
    t.lathe([(0,0),(.195,0),(.24,.038),(.24,.231),(.205,.267),(.18,.267),(.17,.223)],seg=9,b=0,col="jade")
    t.lathe([(.19,.221),(.173,.259),(.075,.274),(0,.321)],seg=8,b=0,col="clay")
    t.cyl(.211,.042,0,.021,-.462,b=0,seg=9,col="jade")


def tweezers(t, low):
    t.box(.141,.201,.129,0,0,.494,b=0 if low else .038,col="gold")
    for side,name in ((1,"prongA"),(-1,"prongB")):
        t.on(name)
        with t.at(s=(side,1,1),x=-side*.029):
            t.ext([(-.49,-.067),(-.35,-.105),(-.041,-.119),(.191,-.099),(.255,-.076),(.255,.076),
                   (.191,.099),(-.041,.119),(-.35,.105),(-.49,.067)],.051,.069,0,0,r=SIDE,b=0 if low else .011,col="violet")
            # Two rails around an actual window in the spring arm, no dark painted slot.
            for h in (-1,1):
                with t.at(s=(1,h,1)):
                    t.ext([(.201,.063),(.263,.043),(.635,.031),(.669,.056),(.674,.073),(.24,.094)],
                          .051,.069,0,0,r=SIDE,b=0 if low else .006,col="violet")
            t.box(.051,.142,.078,.069,0,-.673,b=0,col="violet")
            t.ext([(-.372,-.06),(-.323,-.097),(.085,-.098),(.131,-.067),(.131,.067),(.085,.098),
                   (-.323,.097),(-.372,.06)],.03,.1,0,0,r=SIDE,b=0 if low else .009,col="navy")
            for i in range(3):
                t.box(.019,.143,.033,.121,0,-.017+i*.103,b=0,r=(.51,0,0),col="gold")
            # Faces touch on X=0 when both jaws reach zero degrees.
            with t.at(.064,0,-.795,r=(0,.082,0)):
                t.ext([(-.113,-.05),(-.069,-.075),(.075,-.064),(.113,.066),(-.068,.076),(-.113,.049)],
                      .052,r=SIDE,b=0 if low else .01,col="gold")


def badge(t, x, y, z, radius, col, n=8, side=1):
    a = np.linspace(0,2*PI,n,endpoint=False)
    t.add(np.stack([x+radius*np.cos(a), y+radius*np.sin(a), np.full(n,z)],1),
          [[0,0,side]]*n,[(0,i,i+1) for i in range(1,n-1)],col=col)


def pump(t, low):
    # Always on the counter. The turret looks away from us, the clear window towards us.
    t.box(.802,.55,.43,0,.304,0,b=.047,col="jade")
    t.box(.785,.056,.431,0,.037,0,b=0,col="lemon")
    t.ext([(-.228,.56),(-.196,.72),(.196,.72),(.228,.56),(.155,.56),(.135,.656),(-.135,.656),(-.155,.56)],
          .084,b=0,col="navy")
    t.cyl(.056,.059,.403,.3,0,r=X,seg=5,b=0,col="lemon")
    badge(t,.173,.363,.218,.134,"lemon",10)
    badge(t,.173,.363,.22,.116,"white",10)
    t.box(.019,.104,.009,.156,.379,.223,b=0,r=(0,0,.72),col="red")
    for i,col in enumerate(("mint","lemon","red")):
        badge(t,.08+i*.09,.15,.218,.036,col,6)
    t.lathe([(.135,-.19),(.135,.19)],-.203,.3,.218,seg=8,b=0,col="clear")
    for y in (.095,.505):
        t.cyl(.141,.047,-.203,y,.218,seg=7,b=0,col="lemon")
    a = np.linspace(0,3.6*PI,9)
    t.on("swirl").tube(np.stack([-.203+.088*np.cos(a),.3+.093*np.sin(a),np.linspace(.227,.292,len(a))],1),
                       .019,seg=3,caps=False,col="gold")
    t.on("turret").disc(.197,.051,0,.3,-.243,b=0,seg=7,col="navy")
    for k in range(3):
        a = k*2*PI/3
        badge(t,.109*math.sin(a),.3+.109*math.cos(a),-.272,.052,"lemon",6,-1)
    t.on("button").box(.077,.067,.061,.285,.3,-.223,b=0,col="lemon")


def wand(t, low):
    if low:
        # Parked in the narrow space in front of the pump.
        t.cyl(.098,.469,0,0,.052,r=BACK,b=0,seg=6,col="jade")
        t.cyl(.142,.35,0,0,-.331,r=BACK,b=0,seg=6,col="clear")
        t.cyl(.051,.456,0,0,-.734,r=BACK,b=0,seg=5,col="clear")
        t.cyl(.114,.05,0,0,-.975,r=BACK,b=0,seg=6,col="aqua")
        t.cyl(.103,.09,0,0,.304,r=BACK,b=0,seg=6,col="lemon")
        return
    t.lathe([(0,-.18),(.102,-.18),(.117,-.122),(.103,.199),(.09,.27),(0,.27)],r=BACK,b=0,seg=12,col="jade")
    t.disc(.103,.056,0,0,.27,b=.008,seg=12,col="gold")
    t.disc(.096,.029,0,0,.304,b=0,seg=12,col="navy")
    t.cyl(.043,.07,0,-.105,.236,b=0,seg=8,col="navy")
    # Open trumpet and throat. A separate glow group is recoloured by PoreStream as each layer fills.
    t.lathe([(.12,-1),(.118,-.974),(.077,-.923),(.053,-.841),(.053,-.49)],r=BACK,seg=14,b=0,col="clear")
    t.ring(.114,.009,0,0,-.993,seg=14,side=4,col="clear")
    t.cyl(.063,.055,0,0,-.783,r=BACK,b=0,seg=10,col="gold")
    t.lathe([(.052,-.49),(.15,-.49),(.15,-.18)],r=BACK,b=0,seg=14,col="clear")
    for z,col in ((-.492,"gold"),(-.179,"glow")):
        t.lathe([(.127,z-.015),(.15,z-.015),(.15,z+.015),(.127,z+.015)],r=BACK,seg=12,b=0,col=col)
    a = np.linspace(0,3.8*PI,15)
    t.tube(np.stack([.064*np.sin(a),-.118+.009*np.cos(a),np.linspace(-.474,-.196,len(a))],1),
           .012,seg=4,col="amber")
    t.on("rotor").disc(.037,.041,0,0,.334,b=0,seg=9,col="gold")
    for i in range(3):
        with t.at(0,0,.33,r=(0,0,2*PI*i/3)):
            t.ext([(.018,0),(.068,-.021),(.085,-.005),(.067,.044),(.043,.048),(.032,.017)],
                  .017,b=0,col="gold")
    t.on("button").box(.079,.043,.108,0,.115,.06,b=.012,col="mint")


def clipper_dock(t, low):
    t.box(.388,.267,1.185,0,0,.014,b=.061,col="jade")
    t.box(.085,.013,1.038,0,.135,.025,b=0,col="lemon")
    t.box(.354,.156,.917,0,-.078,.029,b=0,col="navy")
    t.box(.413,.072,.195,0,-.055,-.654,b=0,col="steel")
    t.box(.464,.118,.11,0,-.139,-.563,b=0,col="navy")
    for i in range(6):
        t.box(.043,.089,.3,(i-2.5)*.078,-.114,-.716,b=0,col="navy")
    for s in (-1,1):
        for z in (-.483,-.332,-.181):
            with t.at(.123*s,.123,z,r=(0,0,-s*.19)):
                t.lathe([(.044,0),(.066,.164),(.042,.164)],seg=6,b=0,col="lemon")
                t.cyl(.042,.008,0,.158,0,b=0,seg=5,col="ink")
    t.box(.102,.03,.166,0,.16,-.3,b=0,col="white")


# Maximum triangles, size in studs, builder. Scissor widths are measured shut, not at their partly open rest.
MODELS = {
    "safetyscissors": (640,(.94,.16,1.30),lambda t,l: cut(t,l,False)),
    "kitchenscissors": (780,(.94,.14,1.66),lambda t,l: cut(t,l,True)),
    "handtrimmer": (800,(.66,.24,1.52),trimmer),
    "hairbrush": (720,(.60,.45,1.87),brush),
    "fan": (1080,(.94,1.82,.47),fan),
    "leafblower": (1540,(.64,1.75,1.76),leaf),
    "airblower": (1700,(.94,1.78,1.64),pressure),
    "creamjar": (320,None,cream),
    "creamdollop": (180,(.28,.16,.30),dab),
    "maskspreader": (540,(.36,.18,1.46),mask),
    "masktub": (180,None,tub),
    "tweezers": (640,(.36,.24,1.48),tweezers),
    "skinvac": (280,(.86,.72,.68),pump),
    "vacwand": (1300-8*24,(.30,.30,1.36),wand),
}
DOCKS = {k: v[2] for k,v in MODELS.items() if k not in ("creamjar","masktub","creamdollop","skinvac")}
DOCKS["clippers"] = clipper_dock


def hose(t, low):
    # One frozen link. Tools stretches eight clones along the moving hose.
    t.cyl(.035,.12,r=X,seg=6,b=0,col="navy")


DOCKS["hose"] = hose
