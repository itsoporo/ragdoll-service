"""The design of the three tool ladders (sweep, cut, skin): colours, measurements, grips, moving parts, and a blockout of
plain Roblox part shapes. One table, three users: the design sheets (render_tools.py design), the meshes (build_tools.py)
and the parts-only fallback that ships in Shared.meshes.ToolData.

Tool space, as in src/client/Tools.luau: studs, origin in the middle of the fist, the working end points to -Z, +Y is up.
The electric clippers, top of the cut ladder, are not here (tools/blender/build_clippers.py).
"""
import math

PI = math.pi

# id: (hex, material, where)
PALETTE = {
    "wood": ("#C98A4B", "matte", "brush body, spreader handle"), "bristle": ("#FFF1CF", "matte", "bristles"), "coral": ("#F2665A", "matte", "brush cushion"),
    "sky": ("#58BDF5", "matte", "fan shell"), "white": ("#F7F4EC", "matte", "fan blades, dials, jar"), "sun": ("#FFD23F", "matte", "buttons, star, stripes"),
    "amber": ("#FFA21A", "matte", "leaf blower shell"), "rubber": ("#3B3F55", "matte", "grips, tubes, tyres"), "blue": ("#2E62E8", "matte", "air blower, toy half B"),
    "red": ("#EB3B43", "matte", "tank, toy half A, needle"), "steel": ("#C9D2DC", "metal", "blades, tubes, bands"), "brass": ("#E0A93B", "metal", "valves, screws, wing nut"),
    "green": ("#2E9E6B", "matte", "trimmer grips"), "blush": ("#FFB3CC", "matte", "cream jar"), "cream": ("#FFFDF6", "matte", "cream"), "clay": ("#8CCB5E", "matte", "clay mask"),
    "stone": ("#E8DCC3", "matte", "mask tub"), "pink": ("#FF4F9A", "matte", "tweezers, vacuum grip"), "pearl": ("#FBF6FF", "matte", "vacuum shell"), "gold": ("#F2C14E", "metal", "vacuum trim"),
    "glow": ("#5CF0FF", "glow", "power rings"), "clear": ("#BFE8FF", "glass", "vacuum tank, suction cup"), "ink": ("#2A2140", "matte", "holes, slots"),
}

# Grips: (position in the hand's grip frame, look = where -Z goes, up). Hand frame: fingers -Z, back of the hand +Y, thumb -X.
UPRIGHT = ((0, .02, .02), (0, 0, -1), (-1, 0, 0))            # a C-grip round a post, as the cup: pose hold_glass rolls the palm inwards
FIST = ((0, 0, 0), (-.8, -.45, -.45), (0, 1, 0))            # a fist round a stick that leaves at the thumb, as the clippers
PEN = ((-.1875, -.0985, -.216), (-.25, -.55, -.8), (0, 1, 0))  # Tools.luau's PENCIL, .12 further out: these are fatter


class Block:
    """Collects Roblox-shaped primitives. Every one belongs to a named piece (the exploded view pulls pieces apart)."""

    def __init__(self):
        self.prims, self.name = [], "body"

    def piece(self, name):
        self.name = name
        return self

    def _add(self, shape, size, at, r, col):
        self.prims.append(dict(shape=shape, size=[float(v) for v in size], at=[float(v) for v in at], r=[float(v) for v in r], col=col, piece=self.name))
        return self

    def box(self, w, h, d, x, y, z, col, r=(0, 0, 0)):
        return self._add("Block", (w, h, d), (x, y, z), r, col)

    def cyl(self, rad, length, x, y, z, col, axis="y", tilt=0.0):
        """Roblox cylinders lie along X. tilt turns it about X (degrees), + lifts the -Z end."""
        r = {"x": (0, 0, 0), "y": (0, 0, PI / 2), "z": (0, PI / 2, 0)}[axis]
        if tilt:
            r = (math.radians(tilt), PI / 2, 0) if axis == "z" else (math.radians(tilt), 0, PI / 2)
        return self._add("Cylinder", (length, rad * 2, rad * 2), (x, y, z), r, col)

    def ball(self, dia, x, y, z, col):
        return self._add("Ball", (dia, dia, dia), (x, y, z), (0, 0, 0), col)

    def ring(self, R, rad, x, y, z, col, plane="xy", n=8, rz=None):
        """A hoop out of n blocks; rz = second radius of an oval."""
        rz = rz or R
        for i in range(n):
            a, b = 2 * PI * i / n, 2 * PI * (i + 1) / n
            p, q = (R * math.cos(a), rz * math.sin(a)), (R * math.cos(b), rz * math.sin(b))
            mx, my, ln, t = (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, math.dist(p, q) + rad * .7, math.atan2(q[1] - p[1], q[0] - p[0])
            if plane == "xy":
                self.box(ln, rad * 2, rad * 2, x + mx, y + my, z, col, (0, 0, t))
            else:                                               # xz: lies flat
                self.box(ln, rad * 2, rad * 2, x + mx, y, z + my, col, (0, -t, 0))
        return self


TOOLS = {}


def tool(id, **kw):
    """parts: moving part -> dict(kind turn|slide, at pivot, axis, range (value at 0, value at 1; degrees or studs), rest (amount it is
    built at, 0 if left out), pieces, does). icon: direction of the camera that shows the tool best (ToolIcon's own if left out)."""
    def deco(f):
        b = Block()
        f(b)
        TOOLS[id] = dict(id=id, prims=b.prims, **{**dict(parts={}, rest=(0, 0, 0, 0, 0, 0), labels={}, bench=None, held=None, icon=(1, .8, .5)), **kw})
        return f
    return deco


# ------------------------------------------------------------------------------------------------- sweep: hair off the clothes
@tool("hairbrush", ladder="sweep", tier=1, name="Brush", pose="grip_clippers", grip=FIST, tip=(0, -.34, -.76), gap=.02, rest=(0, .36, .2, 0, 0, 0),
      parts=dict(bristles=dict(kind="turn", at=(0, -.08, -.76), axis=(1, 0, 0), range=(-9, 9), rest=.5, pieces=["bristles"], does="lean back and forth with the stroke")),
      labels=dict(handle="Wooden handle, hanging loop", head="Paddle", cushion="Rubber cushion", bristles="15 fat tufts"),
      explode=dict(head=(0, .25, -.25), cushion=(0, -.12, -.25), bristles=(0, -.55, -.25), handle=(0, 0, .25)))
def _(b):
    b.piece("handle").cyl(.125, .78, 0, 0, .12, "wood", "z").ball(.29, 0, 0, .52, "wood").ring(.09, .025, 0, 0, .72, "coral", "xz", 6)
    b.piece("head").box(.56, .15, .44, 0, .02, -.76, "wood").cyl(.28, .15, 0, .02, -.54, "wood").cyl(.28, .15, 0, .02, -.98, "wood")
    b.piece("cushion").box(.46, .06, .66, 0, -.08, -.76, "coral")
    b.piece("bristles")
    for i in range(3):
        for k in range(5):
            b.cyl(.055, .26, (i - 1) * .15, -.22, -.76 + (k - 2) * .13, "bristle")


@tool("fan", ladder="sweep", tier=2, name="Hand Fan", pose="hold_glass", grip=UPRIGHT, tip=(0, .92, -.2), gap=.7, rest=(0, .53, 0, 0, 0, 0), icon=(.62, .35, 1),
      parts=dict(rotor=dict(kind="turn", at=(0, .92, -.02), axis=(0, 0, 1), range=(0, 360), pieces=["rotor"], does="spins")),
      labels=dict(handle="Handle, battery inside", button="Button", motor="Motor pod", cage="Cage: hoop and 3 bars", rotor="4 soft blades"),
      explode=dict(handle=(0, -.35, 0), button=(0, -.35, .4), motor=(0, .1, .5), cage=(0, .1, -.75), rotor=(0, .1, -.25)))
def _(b):
    b.piece("handle").cyl(.175, .86, 0, -.05, 0, "sky").cyl(.21, .1, 0, -.48, 0, "white").cyl(.2, .08, 0, .36, 0, "white")
    b.piece("button").cyl(.07, .05, 0, .27, .18, "sun", "z")
    b.piece("motor").cyl(.17, .2, 0, .92, .13, "sky", "z").ball(.3, 0, .92, .22, "sky")
    for k in range(3):
        a = PI / 2 + k * 2 * PI / 3
        b.box(.34, .05, .05, .29 * math.cos(a), .92 + .29 * math.sin(a), .1, "sky", (0, 0, a))
    b.piece("cage").ring(.46, .055, 0, .92, -.02, "sky", "xy", 12).cyl(.1, .05, 0, .92, -.17, "sun", "z")
    for k in range(3):
        a = PI / 2 + k * 2 * PI / 3
        b.box(.4, .04, .04, .26 * math.cos(a), .92 + .26 * math.sin(a), -.14, "white", (0, 0, a))
    b.piece("rotor").cyl(.085, .1, 0, .92, -.04, "white", "z")
    for k in range(4):
        a = PI / 4 + k * PI / 2
        b.box(.3, .2, .03, .22 * math.cos(a), .92 + .22 * math.sin(a), -.02, "white", (.35, 0, a))


@tool("leafblower", ladder="sweep", tier=3, name="Leaf Blower", pose="hold_glass", grip=UPRIGHT, tip=(0, .5, -1.2), gap=.5, rest=(0, .72, .25, 0, 0, 0),
      parts=dict(impeller=dict(kind="turn", at=(0, .66, .02), axis=(1, 0, 0), range=(0, 360), pieces=["impeller"], does="spins behind the grilles"),
                 button=dict(kind="slide", at=(0, .16, -.2), axis=(0, 0, 1), range=(0, .05), pieces=["button"], does="pressed in while blowing")),
      labels=dict(housing="Snail housing", grille="Intake grille, both sides", impeller="Impeller", tube="Tube", nozzle="Flat flared nozzle", handle="Loop handle", button="Red button", battery="Battery"),
      explode=dict(housing=(0, .15, .1), grille=(.55, .15, .1), impeller=(.28, .15, .1), tube=(0, .15, -.35), nozzle=(0, .15, -.65), handle=(0, -.3, .1), button=(0, -.25, -.35), battery=(0, -.65, .1)))
def _(b):
    b.piece("housing").cyl(.42, .5, 0, .66, .02, "amber", "x").box(.44, .42, .5, 0, .58, -.3, "amber").box(.2, .1, .5, 0, 1.08, -.02, "rubber")
    b.piece("grille")
    for s in (-1, 1):
        b.cyl(.3, .03, s * .25, .66, .02, "ink", "x")
        for k in range(3):
            b.box(.03, .6, .045, s * .275, .66, .02 + (k - 1) * .17, "rubber")
    b.piece("impeller").cyl(.1, .54, 0, .66, .02, "steel", "x")
    for k in range(6):
        a = k * PI / 3
        b.box(.525, .16, .05, 0, .66 + .17 * math.sin(a), .02 + .17 * math.cos(a), "steel", (-a + PI / 2, 0, 0))
    b.piece("tube").cyl(.19, .16, 0, .56, -.58, "rubber", "z", -5).cyl(.155, .5, 0, .53, -.8, "rubber", "z", -5)
    b.piece("nozzle").box(.4, .2, .16, 0, .5, -1.04, "amber").box(.54, .2, .1, 0, .5, -1.15, "amber").box(.46, .12, .02, 0, .5, -1.205, "ink")
    b.piece("handle").box(.32, .8, .36, 0, -.03, .02, "rubber").box(.14, .1, .34, 0, -.42, -.34, "amber").box(.14, .72, .1, 0, -.09, -.5, "amber")
    b.piece("button").box(.16, .16, .08, 0, .16, -.19, "red")
    b.piece("battery").box(.46, .24, .56, 0, -.52, .02, "rubber").box(.47, .07, .57, 0, -.5, .02, "sun")


@tool("airblower", ladder="sweep", tier=4, name="Pressure Blower", pose="hold_glass", grip=UPRIGHT, tip=(0, .58, -1.0), gap=.6, rest=(0, .52, .2, 0, 0, 0),
      parts=dict(needle=dict(kind="turn", at=(0, .63, .487), axis=(0, .5, .866), range=(120, -120), rest=.75, pieces=["needle"], does="0 = empty, 1 = full: falls while blowing"),
                 button=dict(kind="slide", at=(0, .16, -.2), axis=(0, 0, 1), range=(0, .05), pieces=["button"], does="pressed in while blowing"),
                 nozzle=dict(kind="slide", at=(0, .58, -.6), axis=(0, 0, 1), range=(0, .1), pieces=["nozzle"], does="kicks back on each blast")),
      labels=dict(barrel="Barrel, steel bands", tanks="Twin air tanks", valve="Brass manifold and wheel", gauge="Pressure gauge, faces the stylist", needle="Needle", nozzle="Big trumpet", ring="Power ring (Neon)",
                  handle="Grip", button="Button", hose="Air hose, closes the handle"),
      explode=dict(barrel=(0, 0, 0), tanks=(0, .4, 0), valve=(0, .4, .4), gauge=(0, 0, .5), needle=(0, .12, .8), nozzle=(0, 0, -.55), ring=(0, 0, -.3), handle=(0, -.4, .1), button=(0, -.35, -.2), hose=(0, -.45, -.45)))
def _(b):
    b.piece("barrel").cyl(.3, .66, 0, .58, 0, "blue", "z").cyl(.325, .07, 0, .58, .24, "steel", "z").cyl(.325, .07, 0, .58, -.2, "steel", "z")
    b.piece("ring").cyl(.32, .06, 0, .58, -.31, "glow", "z")
    b.piece("tanks")
    for s in (-1, 1):
        b.cyl(.17, .5, s * .185, .98, -.04, "red", "z").ball(.34, s * .185, .98, .2, "red").ball(.34, s * .185, .98, -.29, "red").cyl(.18, .06, s * .185, .98, -.2, "steel", "z").cyl(.18, .06, s * .185, .98, .1, "steel", "z")
    b.piece("valve").cyl(.05, .46, 0, .98, .4, "brass", "x").cyl(.045, .12, 0, .98, .46, "brass", "z").cyl(.13, .05, 0, .98, .52, "brass", "z")
    b.piece("gauge").cyl(.23, .16, 0, .58, .4, "steel", "z", -30).cyl(.19, .03, 0, .622, .474, "white", "z", -30)
    b.piece("needle").box(.04, .16, .02, 0, .682, .457, "red", (-PI / 6, 0, 0))
    b.piece("nozzle").cyl(.17, .22, 0, .58, -.42, "steel", "z").cyl(.21, .1, 0, .58, -.57, "steel", "z").cyl(.28, .1, 0, .58, -.67, "steel", "z").cyl(.35, .1, 0, .58, -.77, "steel", "z")
    b.cyl(.43, .12, 0, .58, -.88, "sun", "z").cyl(.36, .02, 0, .58, -.945, "ink", "z")
    b.piece("handle").box(.32, .72, .36, 0, -.04, .02, "rubber").box(.4, .14, .46, 0, -.44, 0, "blue")
    b.piece("button").box(.16, .16, .08, 0, .16, -.19, "red")
    b.piece("hose").cyl(.065, .32, 0, -.44, -.3, "sun", "z").cyl(.065, .56, 0, -.2, -.46, "sun", "y").cyl(.065, .22, 0, .16, -.4, "sun", "y", 30)


# ------------------------------------------------------------------------------------------------- cut
def halves(b, loops, blade):
    """Two crossing halves, drawn shut. s = +1: loop at +X (half A, the lower blade), -1: half B."""
    for s, name in ((1, "bladeA"), (-1, "bladeB")):
        b.piece(name)
        loops(b, s)
        blade(b, s, -s * .035)


def scissor_parts(z, deg):
    return dict(bladeA=dict(kind="turn", at=(0, 0, z), axis=(0, 1, 0), range=(deg, 0), rest=.45, pieces=["bladeA"], does="0 = open, 1 = shut"),
                bladeB=dict(kind="turn", at=(0, 0, z), axis=(0, 1, 0), range=(-deg, 0), rest=.45, pieces=["bladeB"], does="mirrors bladeA"))


SCISSOR = ((-.03, .02, -.34), (-.2, -.2, -1), (0, 1, 0))


@tool("safetyscissors", ladder="cut", tier=1, name="Safety Scissors", pose="grip_scissors", grip=SCISSOR, tip=(0, 0, -.72), gap=.03, rest=(0, .1, .1, 0, 25, 0), icon=(.6, 1.5, .5),
      parts=scissor_parts(-.16, 24),
      labels=dict(bladeA="Red half: loop and blunt blade", bladeB="Blue half: mirror of it", screw="Star over the pivot"),
      explode=dict(bladeA=(.35, -.1, 0), bladeB=(-.35, .15, 0), screw=(0, .55, 0)))
def _(b):
    col = {1: "red", -1: "blue"}
    halves(b, lambda b, s: b.ring(.18, .07, s * .25, 0, .3, col[s], "xz", 8).box(.14, .1, .36, s * .1, 0, 0, col[s], (0, s * .55, 0)),
           lambda b, s, y: b.box(.21, .07, .4, 0, y, -.4, col[s]).cyl(.105, .07, 0, y, -.6, col[s]).box(.04, .075, .36, -s * .085, y, -.4, "steel"))
    b.piece("screw").cyl(.1, .06, 0, .09, -.16, "sun")


@tool("kitchenscissors", ladder="cut", tier=2, name="Kitchen Scissors", pose="grip_scissors", grip=SCISSOR, tip=(0, 0, -1.02), gap=.03, rest=(0, .1, .2, 0, 25, 0), icon=(.6, 1.5, .5),
      parts=scissor_parts(-.2, 20),
      labels=dict(bladeA="Long blade with saw teeth, round loop", bladeB="Long plain blade, big oval loop, nutcracker jaw", screw="Steel bolt"),
      explode=dict(bladeA=(.35, -.1, 0), bladeB=(-.35, .15, 0), screw=(0, .55, 0)))
def _(b):
    def loops(b, s):
        long = .3 if s < 0 else .2
        b.ring(.17, .065, s * .235, 0, .22 + long * .8, "rubber", "xz", 10, long).ring(.12, .03, s * .235, .035, .22 + long * .8, "red", "xz", 8, long - .05)
        b.box(.15, .11, .42, s * .1, 0, -.02, "rubber", (0, s * .5, 0))
        for k in range(3):
            b.box(.05, .08, .05, s * .03, 0, .02 + k * .06, "steel", (0, PI / 4, 0))

    def blade(b, s, y):
        b.box(.2, .05, .4, 0, y, -.42, "steel").box(.15, .05, .24, s * .025, y, -.74, "steel").box(.08, .05, .18, s * .05, y, -.92, "steel")
        for k in range(5 if s > 0 else 0):
            b.box(.045, .05, .045, -.1, y, -.38 - k * .075, "steel", (0, PI / 4, 0))
    halves(b, loops, blade)
    b.piece("screw").cyl(.085, .05, 0, .08, -.2, "steel").box(.12, .02, .03, 0, .11, -.2, "ink")


@tool("handtrimmer", ladder="cut", tier=3, name="Squeeze Trimmer", pose="grip_clippers", grip=((0, 0, 0), (-.8, -.45, -.45), (0, 1, 0)), tip=(0, -.05, -.92), gap=.02, rest=(0, .1, .15, 0, 20, 0), icon=(.6, 1.5, .5),
      parts=dict(lever=dict(kind="turn", at=(.0, 0, -.46), axis=(0, 1, 0), range=(0, -10), pieces=["lever"], does="0 = sprung open, 1 = squeezed"),
                 cutter=dict(kind="slide", at=(0, .02, -.8), axis=(1, 0, 0), range=(-.035, .035), rest=.5, pieces=["cutter"], does="one squeeze carries it across"),
                 spring=dict(kind="turn", at=(-.1, 0, .02), axis=(0, 1, 0), range=(0, -6), pieces=["spring"], does="gives half as much as the lever")),
      labels=dict(comb="Fixed comb, 7 teeth", cutter="Cutter on top, 6 teeth", nut="Brass wing nut", fixed="Fixed handle, finger hook", lever="Lever: squeezed", spring="Bow spring"),
      explode=dict(comb=(0, -.25, -.3), cutter=(0, .15, -.3), nut=(0, .5, 0), fixed=(-.25, 0, .1), lever=(.4, 0, .1), spring=(.08, .35, .1)))
def _(b):
    b.piece("comb").box(.5, .05, .22, 0, -.045, -.7, "steel").box(.24, .07, .26, 0, -.04, -.5, "steel")
    for k in range(7):
        b.box(.04, .045, .16, (k - 3) * .074, -.045, -.86, "steel")
    b.piece("cutter").box(.42, .04, .18, 0, .005, -.69, "steel")
    for k in range(6):
        b.box(.036, .036, .12, (k - 2.5) * .074, .005, -.82, "steel")
    b.piece("nut").cyl(.085, .07, 0, .06, -.5, "brass").box(.26, .07, .05, 0, .11, -.5, "brass", (0, .5, 0))
    b.piece("fixed").box(.11, .1, .32, -.08, 0, -.33, "steel", (0, -.5, 0)).box(.13, .16, .62, -.15, 0, .1, "green").box(.08, .1, .16, -.13, 0, .46, "steel", (0, -.4, 0)).box(.06, .08, .16, -.2, 0, .55, "steel", (0, 1.0, 0))
    b.piece("lever").box(.11, .1, .32, .09, 0, -.32, "steel", (0, .5, 0)).box(.13, .16, .62, .23, 0, .1, "green", (0, .17, 0)).box(.08, .1, .14, .3, 0, .46, "steel", (0, .17, 0))
    b.piece("spring").box(.05, .06, .2, -.03, 0, -.06, "brass", (0, .5, 0)).box(.05, .06, .2, .06, 0, .06, "brass", (0, .5, 0))


# ------------------------------------------------------------------------------------------------- skin
@tool("creamjar", ladder="skin", tier=1, name="Face Cream", pose="apply_cream", grip=None, tip=(0, .5, 0), gap=.02, rest=(0, 0, 0, 0, 0, 0), held="creamdollop",
      labels=dict(jar="Fat glass jar", label="Heart label", cream="Whipped peak", lid="Lid, leans on the jar"),
      explode=dict(jar=(0, 0, 0), label=(.35, 0, .35), cream=(0, .45, 0), lid=(-.45, 0, 0)))
def _(b):
    b.piece("jar").cyl(.34, .3, 0, .17, 0, "blush").cyl(.3, .08, 0, .36, 0, "white")
    b.piece("label").box(.3, .18, .04, .233, .17, .233, "white", (0, PI / 4, 0)).box(.1, .1, .02, .25, .17, .25, "pink", (0, PI / 4, PI / 4))
    b.piece("cream").cyl(.27, .06, 0, .42, 0, "cream").cyl(.19, .08, 0, .48, 0, "cream").ball(.2, .02, .56, 0, "cream")
    b.piece("lid").cyl(.33, .1, -.44, .31, -.06, "sky", "x").cyl(.2, .02, -.5, .31, -.06, "white", "x")


@tool("creamdollop", ladder="skin", tier=1, name="Cream on two fingers", pose="apply_cream", grip=((-.12, .2, -.38), (0, 0, -1), (0, 1, 0)), tip=(0, -.05, -.15), gap=.02,
      labels=dict(cream="Dollop"), explode=dict(cream=(0, 0, 0)))
def _(b):
    b.piece("cream").ball(.24, .02, -.05, -.16, "cream").ball(.2, -.05, -.05, -.02, "cream").ball(.15, 0, .01, -.28, "cream")


@tool("maskspreader", ladder="skin", tier=2, name="Clay Mask", pose="grip_suction_wand", grip=PEN, tip=(0, -.02, -.92), gap=.02, rest=(0, .08, 0, 0, 0, 0), bench="masktub",
      parts=dict(clay=dict(kind="slide", at=(0, .02, -.76), axis=(0, 1, 0), range=(0, -.09), pieces=["clay"], does="0 = loaded, 1 = wiped off (inside the blade)")),
      labels=dict(handle="Bamboo handle", collar="Collar", blade="Soft silicone blade", clay="Clay on the blade"),
      explode=dict(handle=(0, 0, .3), collar=(0, 0, 0), blade=(0, 0, -.25), clay=(0, .35, -.25)))
def _(b):
    b.piece("handle").cyl(.075, .9, 0, 0, .02, "wood", "z").ball(.18, 0, 0, .47, "wood")
    b.piece("collar").cyl(.095, .12, 0, 0, -.44, "white", "z")
    b.piece("blade").box(.24, .06, .16, 0, 0, -.56, "pink").box(.34, .055, .24, 0, 0, -.74, "pink").box(.26, .04, .1, 0, -.005, -.89, "pink")
    b.piece("clay").box(.3, .08, .22, 0, .05, -.76, "clay").ball(.17, .03, .08, -.74, "clay")


@tool("masktub", ladder="skin", tier=2, name="Mask tub (bench)", pose=None, grip=None, tip=(0, .5, 0), gap=.02, rest=(0, 0, 0, 0, 0, 0),
      labels=dict(tub="Stone tub", band="Leaf label", clay="Clay, stirred", lid="Bamboo lid, leans on the tub"),
      explode=dict(tub=(0, 0, 0), band=(.35, 0, .35), clay=(0, .45, 0), lid=(-.5, 0, 0)))
def _(b):
    b.piece("tub").cyl(.34, .1, 0, .05, 0, "stone").cyl(.4, .34, 0, .26, 0, "stone").cyl(.43, .07, 0, .43, 0, "white")
    b.piece("band").box(.34, .2, .04, .276, .25, .276, "white", (0, PI / 4, 0)).box(.12, .12, .02, .293, .25, .293, "clay", (0, PI / 4, PI / 4))
    b.piece("clay").cyl(.36, .05, 0, .46, 0, "clay").ball(.24, .06, .47, .04, "clay")
    b.piece("lid").cyl(.38, .08, -.49, .38, -.04, "wood", "x").cyl(.07, .08, -.57, .38, -.04, "wood", "x")


@tool("tweezers", ladder="skin", tier=3, name="Tweezers", pose="grip_suction_wand", grip=PEN, tip=(0, 0, -.92), gap=.01, rest=(0, .11, 0, 0, 0, 0), icon=(.75, 1, .35),
      parts=dict(prongA=dict(kind="turn", at=(0, 0, .5), axis=(0, 1, 0), range=(-6, 0), pieces=["prongA", "tipA"], does="0 = open, 1 = pinched"),
                 prongB=dict(kind="turn", at=(0, 0, .5), axis=(0, 1, 0), range=(6, 0), pieces=["prongB", "tipB"], does="mirrors prongA")),
      labels=dict(heel="Welded heel", prongA="Right arm, finger pad", prongB="Left arm, finger pad", tipA="Slanted steel tip", tipB="Slanted steel tip"),
      explode=dict(heel=(0, 0, .35), prongA=(.35, 0, 0), prongB=(-.35, 0, 0), tipA=(.35, 0, -.3), tipB=(-.35, 0, -.3)))
def _(b):
    b.piece("heel").box(.16, .22, .2, 0, 0, .52, "steel")
    for s, n in ((1, "A"), (-1, "B")):
        b.piece("prong" + n).box(.06, .22, .3, s * .085, 0, .32, "pink", (0, -s * .2, 0)).box(.06, .24, .46, s * .125, 0, -.04, "pink").box(.055, .18, .3, s * .09, 0, -.39, "pink", (0, s * .22, 0))
        for k in range(3):
            b.box(.03, .18, .035, s * .155, 0, .04 - k * .08, "white")
        b.piece("tip" + n).box(.05, .14, .24, s * .045, 0, -.64, "steel", (0, s * .12, 0)).box(.035, .1, .2, s * .02, 0, -.82, "steel")


@tool("skinvac", ladder="skin", tier=4, name="Skin Vacuum 3000", pose="hold_glass", grip=UPRIGHT, tip=(0, .85, -.95), gap=.02, rest=(0, .54, .15, 0, 0, 0),
      parts=dict(turret=dict(kind="turn", at=(0, .62, -.45), axis=(0, 0, 1), range=(0, 360), pieces=["turret", "suction", "suctionring", "pad", "spout"], does="1/3 turn per head: suction, clay pad, cream spout"),
                 swirl=dict(kind="turn", at=(0, .62, .4), axis=(0, 0, 1), range=(0, 360), pieces=["swirl"], does="spins in the tank while it sucks"),
                 button=dict(kind="slide", at=(0, .16, -.2), axis=(0, 0, 1), range=(0, .05), pieces=["button"], does="pressed in while working")),
      labels=dict(shell="Pearl shell, gold bands", tank="Clear tank, faces the stylist", swirl="Gunk swirl", lamps="Three mode lamps (Neon)", turret="Turret", suction="Suction cup: pores and pops", suctionring="Power ring (Neon)",
                  pad="Clay pad", spout="Cream spout", handle="Grip", button="Button", hose="Ribbed hose, closes the handle"),
      explode=dict(shell=(0, 0, 0), tank=(0, 0, .65), swirl=(0, 0, .35), lamps=(0, .4, 0), turret=(0, 0, -.35), suction=(0, .15, -.8), suctionring=(0, .1, -.6), pad=(.15, -.05, -.6), spout=(-.15, -.05, -.6),
                   handle=(0, -.4, .1), button=(0, -.4, -.2), hose=(0, -.5, -.45)))
def _(b):
    b.piece("shell").cyl(.37, .46, 0, .62, 0, "pearl", "z").cyl(.39, .07, 0, .62, .24, "gold", "z").cyl(.39, .07, 0, .62, -.24, "gold", "z").box(.2, .06, .4, 0, .985, 0, "pink")
    b.piece("tank").cyl(.32, .18, 0, .62, .34, "clear", "z").ball(.64, 0, .62, .4, "clear")
    b.piece("swirl").cyl(.05, .3, 0, .62, .42, "gold", "z")
    for k in range(3):
        a = k * 2 * PI / 3
        b.ball(.2, .15 * math.cos(a), .62 + .15 * math.sin(a), .34 + k * .08, "pink")
    b.piece("lamps")
    for k in range(3):
        b.box(.12, .04, .08, 0, 1.025, -.12 + k * .12, "glow")
    b.piece("turret").cyl(.42, .16, 0, .62, -.38, "pink", "z").cyl(.1, .08, 0, .62, -.49, "gold", "z")
    b.piece("suction").cyl(.14, .2, 0, .85, -.54, "pearl", "z").cyl(.11, .12, 0, .85, -.69, "clear", "z").cyl(.18, .1, 0, .85, -.79, "clear", "z").cyl(.25, .1, 0, .85, -.89, "clear", "z")
    b.piece("suctionring").cyl(.16, .05, 0, .85, -.63, "glow", "z")
    b.piece("pad").cyl(.07, .14, .2, .505, -.52, "white", "z").cyl(.155, .1, .2, .505, -.63, "clay", "z")
    b.piece("spout").cyl(.12, .12, -.2, .505, -.51, "sky", "z").cyl(.06, .14, -.2, .505, -.63, "white", "z")
    b.piece("handle").box(.32, .72, .36, 0, -.04, .02, "pink").box(.4, .14, .46, 0, -.44, 0, "pearl")
    b.piece("button").box(.16, .16, .08, 0, .16, -.19, "gold")
    b.piece("hose")
    for y, z, tilt in ((-.44, -.24, 0), (-.43, -.33, 15), (-.37, -.41, 45), (-.28, -.46, 75), (-.18, -.47, 90), (-.08, -.47, 90), (.02, -.45, 100), (.12, -.41, 115), (.21, -.36, 125)):
        b.cyl(.095, .06, 0, y, z, "rubber", "z", tilt)


LADDERS = {"sweep": ("Sweep ladder: hair off the clothes", ["hairbrush", "fan", "leafblower", "airblower"]),
           "cut": ("Cut ladder (tier 4 = the electric clippers, sheets 14 and 15)", ["safetyscissors", "kitchenscissors", "handtrimmer"]),
           "skin": ("Skin ladder: cream, clay mask, tweezers, one machine that does it all", ["creamjar", "maskspreader", "tweezers", "skinvac"])}


def part_of(t, piece):
    return next((n for n, p in t["parts"].items() if piece in p["pieces"]), "body")


for _t in TOOLS.values():                                      # a typo in the table should stop the build
    names = {p["piece"] for p in _t["prims"]}
    assert names == set(_t["explode"]) == set(_t["labels"]), (_t["id"], names ^ set(_t["explode"]), names ^ set(_t["labels"]))
    assert all(set(p["pieces"]) <= names for p in _t["parts"].values()), _t["id"]
    assert all(p["col"] in PALETTE for p in _t["prims"]), _t["id"]
