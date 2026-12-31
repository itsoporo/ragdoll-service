"""The design of the three tool ladders (sweep, cut, skin): colours, measurements, grips, moving parts, and a blockout of
plain Roblox part shapes. One table, three users: the design sheets (render_tools.py design), the meshes (build_tools.py)
and the parts-only fallback that ships in Shared.meshes.ToolData.

Tool space, as in src/client/Tools.luau: studs, origin in the middle of the fist, the working end points to -Z, +Y is up.
"""
import math

PI = math.pi

# id: (hex, material, where)
PALETTE = {
    "mint": ("#60E290", "matte", "safety rings, silicone"), "maple": ("#FFAF57", "matte", "spreader handle"),
    "jade": ("#009B85", "matte", "vacuum, mask tub"), "aqua": ("#00C7B7", "matte", "fan"),
    "navy": ("#252E52", "matte", "rubber"), "violet": ("#982AA5", "matte", "tweezer arms"),
    "ice": ("#96D7FF", "matte", "lid"), "edge": ("#F7FAFF", "metal", "cutting bevel"),
    "lemon": ("#FFCD0A", "matte", "horn, controls"), "cobalt": ("#1E53DE", "matte", "pads and barrel"),
    "wood": ("#CE6B2D", "matte", "brush body, spreader handle"), "bristle": ("#FFCB32", "matte", "bristles"), "coral": ("#F2665A", "matte", "brush cushion"),
    "white": ("#F7F4EC", "matte", "fan blades, dials, jar"), "sun": ("#FFD23F", "matte", "buttons, star, stripes"),
    "amber": ("#FF7710", "matte", "leaf blower shell"), "rubber": ("#3B3F55", "matte", "grips, tubes, tyres"), "blue": ("#2E62E8", "matte", "air blower, toy half B"),
    "red": ("#F2263C", "matte", "tank, toy half A, needle"), "steel": ("#C9D2DC", "metal", "blades, tubes, bands"), "brass": ("#E0A93B", "metal", "valves, screws, wing nut"),
    "blush": ("#FF80AD", "matte", "cream jar"), "cream": ("#FFFDF6", "matte", "cream"), "clay": ("#61A72A", "matte", "clay mask"),
    "stone": ("#E8DCC3", "matte", "mask tub"), "pink": ("#FF4F9A", "matte", "tweezers, vacuum grip"), "pearl": ("#FBF6FF", "matte", "vacuum shell"), "gold": ("#FFC527", "metal", "vacuum trim"),
    "glow": ("#5CF0FF", "glow", "power rings"), "clear": ("#80E7F2", "glass", "vacuum tank, suction cup"), "ink": ("#2A2140", "matte", "holes, slots"),
    # the bench tools and the Time Stone (the HUD icons' colours, tools/hud/props.py)
    "candy": ("#FF9CC8", "matte", "foam bottle"), "sky": ("#5ABEFF", "matte", "toothbrush"), "spearmint": ("#78E6C8", "matte", "bristle tips"),
    "seafoam": ("#96E8D4", "matte", "strip box"), "skin": ("#FFCEAA", "matte", "the nose on the box"), "cocoa": ("#7A4C36", "matte", "brow pencil"),
    "birch": ("#E1B482", "matte", "sharpened wood"), "lead": ("#3C2823", "matte", "pencil lead, spoolie"), "frost": ("#EEF8FF", "glass", "water cup"),
    "water": ("#59C8F5", "matte", "water"), "rouge": ("#E8304F", "matte", "lipstick (tinted in play)"), "rose": ("#FF6EB4", "matte", "blush puff (tinted in play)"),
    "plum": ("#7D286E", "matte", "shadow sponge (tinted in play)"), "jewel": ("#46D9AC", "matte", "Time Stone"), "timeglow": ("#8EFFD6", "glow", "its lit facets"),
    "porcelain": ("#FFFFFF", "matte", "dishes (tinted per shop)"), "saucer": ("#E6DED2", "matte", "the Time Stone's dish"),
}

# Grips: (position in the hand's grip frame, look = where -Z goes, up). Hand frame: fingers -Z, back of the hand +Y, thumb -X.
UPRIGHT = ((0, -.03, .025), (0, 0, -1), (-1, 0, 0))            # a C-grip round a post, as the cup: pose hold_glass rolls the palm inwards
FIST = ((-.08, .002, .045), (-1, -.025, -.05), (0, 1, 0))    # maple shaft along the gap between bent fingers and opposing thumb
BOTTLE = ((0, -.12, 0), (0, 0, -1), (-1, 0, 0))                 # the same round a wide bottle
PEN = ((-.135, -.077, -.328), (.15, -.235, -.96), (0, 1, 0))  # let the thick heel pass under the palm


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
@tool("hairbrush", ladder="sweep", tier=1, name="Brush", pose="grip_brush", grip=FIST, tip=(0, -.34, -.76), gap=.02, rest=(0, .421, .31, 0, 0, 0),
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


@tool("fan", ladder="sweep", tier=2, name="Hand Fan", pose="grip_post", grip=UPRIGHT, tip=(0, .92, -.2), gap=.7, rest=(0, .471, 0, 0, 0, 0), icon=(.62, .35, 1),
      parts=dict(rotor=dict(kind="turn", at=(0, .92, -.02), axis=(0, 0, 1), range=(0, 360), pieces=["rotor"], does="spins")),
      labels=dict(handle="Handle, battery inside", button="Button", motor="Motor pod", cage="Cage: hoop and 4 stays", rotor="3 silver blades"),
      explode=dict(handle=(0, -.35, 0), button=(0, -.35, .4), motor=(0, .1, .5), cage=(0, .1, -.75), rotor=(0, .1, -.25)))
def _(b):
    b.piece("handle").cyl(.175, .86, 0, -.05, 0, "aqua").cyl(.21, .1, 0, -.48, 0, "white").cyl(.2, .08, 0, .36, 0, "white")
    b.piece("button").cyl(.07, .05, 0, .27, .18, "sun", "z")
    b.piece("motor").cyl(.17, .2, 0, .92, .13, "aqua", "z").ball(.3, 0, .92, .22, "aqua")
    for k in range(4):
        a = PI / 2 + k * PI / 2
        b.box(.34, .05, .05, .29 * math.cos(a), .92 + .29 * math.sin(a), .1, "aqua", (0, 0, a))
    b.piece("cage").ring(.46, .055, 0, .92, -.02, "aqua", "xy", 12).cyl(.1, .05, 0, .92, -.17, "sun", "z")
    for k in range(4):
        a = PI / 2 + k * PI / 2
        b.box(.4, .04, .04, .26 * math.cos(a), .92 + .26 * math.sin(a), -.14, "white", (0, 0, a))
    b.piece("rotor").cyl(.085, .1, 0, .92, -.04, "white", "z")
    for k in range(3):
        a = PI / 4 + k * 2 * PI / 3
        b.box(.3, .2, .03, .22 * math.cos(a), .92 + .22 * math.sin(a), -.02, "white", (.35, 0, a))


@tool("leafblower", ladder="sweep", tier=3, name="Leaf Blower", pose="grip_post", grip=UPRIGHT, tip=(0, .5, -1.2), gap=.5, rest=(0, .741, .32, 0, 0, 0),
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


@tool("airblower", ladder="sweep", tier=4, name="Pressure Blower", pose="grip_post", grip=UPRIGHT, tip=(0, .58, -1.0), gap=.6, rest=(0, .576, .18, 0, 0, 0),
      parts=dict(needle=dict(kind="turn", at=(0, .63, .487), axis=(0, .5, .866), range=(120, -120), rest=.12, pieces=["needle"], does="0 = empty, 1 = full: falls while blowing"),
                 button=dict(kind="slide", at=(0, .16, -.2), axis=(0, 0, 1), range=(0, .05), pieces=["button"], does="pressed in while blowing"),
                 nozzle=dict(kind="slide", at=(0, .58, -.6), axis=(0, 0, 1), range=(0, .1), pieces=["nozzle"], does="kicks back on each blast")),
      labels=dict(barrel="Barrel, steel bands", tanks="Twin air tanks", valve="Brass manifold and wheel", gauge="Pressure gauge, faces the stylist", needle="Needle", nozzle="Big trumpet", ring="Power ring (Neon)",
                  handle="Grip", button="Button", hose="Air hose, closes the handle"),
      explode=dict(barrel=(0, 0, 0), tanks=(0, .4, 0), valve=(0, .4, .4), gauge=(0, 0, .5), needle=(0, .12, .8), nozzle=(0, 0, -.55), ring=(0, 0, -.3), handle=(0, -.4, .1), button=(0, -.35, -.2), hose=(0, -.45, -.45)))
def _(b):
    b.piece("barrel").cyl(.3, .66, 0, .58, 0, "blue", "z").cyl(.325, .07, 0, .58, .24, "steel", "z").cyl(.325, .07, 0, .58, -.2, "steel", "z")
    b.piece("ring").cyl(.32, .06, 0, .58, -.31, "glow", "z")
    for z in (-.141,.185):
        b.piece("tanks").cyl(.157,.34,0,.98,z,"red")
        b.piece("valve").cyl(.081,.074,0,1.188,z,"steel")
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


# Rotate around the loops so the pin shows beside the extended index finger.
SCISSOR = ((.053, .018, -.537), (.184, -.1, -1), (0, 1, 0))


@tool("safetyscissors", ladder="cut", tier=1, name="Safety Scissors", pose="grip_scissors", grip=SCISSOR, tip=(0, 0, -.72), gap=.03, rest=(0, .143, .07, 0, 0, 0), icon=(.6, 1.5, .5),
      parts=scissor_parts(-.16, 24),
      labels=dict(bladeA="Mint ring: loop and blunt blade", bladeB="Matching ring and blade", screw="Silver pin"),
      explode=dict(bladeA=(.35, -.1, 0), bladeB=(-.35, .15, 0), screw=(0, .55, 0)))
def _(b):
    col = {1: "mint", -1: "mint"}
    halves(b, lambda b, s: b.ring(.18, .07, s * .25, 0, .3, col[s], "xz", 8).box(.14, .1, .36, s * .1, 0, 0, col[s], (0, s * .55, 0)),
           lambda b, s, y: b.box(.21, .07, .4, 0, y, -.4, "steel").cyl(.105, .07, 0, y, -.6, "steel").box(.04, .075, .36, -s * .085, y, -.4, "steel"))
    b.piece("screw").cyl(.1, .06, 0, .09, -.16, "steel")


def grown(b, rail, lining):
    def loops(b, s):
        long = .3 if s < 0 else .2
        b.ring(.17, .065, s * .235, 0, .22 + long * .8, rail, "xz", 10, long).ring(.12, .03, s * .235, .035, .22 + long * .8, lining, "xz", 8, long - .05)
        b.box(.15, .11, .42, s * .1, 0, -.02, rail, (0, s * .5, 0))
        for k in range(3):
            b.box(.05, .08, .05, s * .03, 0, .02 + k * .06, "steel", (0, PI / 4, 0))

    def blade(b, s, y):
        b.box(.2, .05, .4, 0, y, -.42, "steel").box(.15, .05, .24, s * .025, y, -.74, "steel").box(.08, .05, .18, s * .05, y, -.92, "steel")
        for k in range(5 if s > 0 else 0):
            b.box(.045, .05, .045, -.1, y, -.38 - k * .075, "steel", (0, PI / 4, 0))
    halves(b, loops, blade)
    b.piece("screw").cyl(.085, .05, 0, .08, -.2, "steel").box(.12, .02, .03, 0, .11, -.2, "ink")


@tool("kitchenscissors", ladder="cut", tier=2, name="Kitchen Scissors", pose="grip_scissors", grip=SCISSOR, tip=(0, 0, -1.02), gap=.03, rest=(0, .143, .19, 0, 0, 0), icon=(.6, 1.5, .5),
      parts=scissor_parts(-.2, 20),
      labels=dict(bladeA="Long blade with saw teeth, round loop", bladeB="Long plain blade, big oval loop, nutcracker jaw", screw="Steel bolt"),
      explode=dict(bladeA=(.35, -.1, 0), bladeB=(-.35, .15, 0), screw=(0, .55, 0)))
def _(b):
    grown(b, "rubber", "red")


@tool("barberscissors", ladder="cut", tier=3, name="Barber Scissors", pose="grip_scissors", grip=SCISSOR, tip=(0, 0, -1.06), gap=.03, rest=(0, .143, .19, 0, 0, 0), icon=(.6, 1.5, .5),
      parts=scissor_parts(-.2, 20),
      labels=dict(bladeA="Slimmer blade with a blue inlay, round loop", bladeB="Matching blade, longer oval loop with a finger rest", screw="Steel pin"),
      explode=dict(bladeA=(.35, -.1, 0), bladeB=(-.35, .15, 0), screw=(0, .55, 0)))
def _(b):
    grown(b, "cobalt", "navy")


@tool("proscissors", ladder="cut", tier=4, name="Pro Scissors", pose="grip_scissors", grip=SCISSOR, tip=(0, 0, -1.11), gap=.03, rest=(0, .143, .19, 0, 0, 0), icon=(.6, 1.5, .5),
      parts=scissor_parts(-.2, 20),
      labels=dict(bladeA="Longest, slimmest blade with a gold inlay, round loop", bladeB="Matching blade, longer oval loop with a finger rest", screw="Gold pin"),
      explode=dict(bladeA=(.35, -.1, 0), bladeB=(-.35, .15, 0), screw=(0, .55, 0)))
def _(b):
    grown(b, "ink", "gold")


# ------------------------------------------------------------------------------------------------- skin
@tool("creamjar", ladder="skin", tier=1, name="Face Cream", pose="apply_cream", grip=None, tip=(0, .5, 0), gap=.02, rest=(-.126, .079, .06, 0, -90, 0), held="creamdollop",
      labels=dict(jar="Fat glass jar", label="Heart label", cream="Whipped peak", lid="Lid, leans on the jar"),
      explode=dict(jar=(0, 0, 0), label=(.35, 0, .35), cream=(0, .45, 0), lid=(-.45, 0, 0)))
def _(b):
    b.piece("jar").cyl(.34, .3, 0, .17, 0, "blush").cyl(.3, .08, 0, .36, 0, "white")
    b.piece("label").box(.3, .18, .04, .233, .17, .233, "white", (0, PI / 4, 0)).box(.1, .1, .02, .25, .17, .25, "pink", (0, PI / 4, PI / 4))
    b.piece("cream").cyl(.27, .06, 0, .42, 0, "cream").cyl(.19, .08, 0, .48, 0, "cream").ball(.2, .02, .56, 0, "cream")
    b.piece("lid").cyl(.33, .1, -.44, .31, -.06, "aqua", "x").cyl(.2, .02, -.5, .31, -.06, "white", "x")


@tool("creamdollop", ladder="skin", tier=1, name="Cream on two fingers", pose="apply_cream", grip=((-.12, .132, -.407), (0, 0, -1), (0, 1, 0)), tip=(0, -.05, -.15), gap=.02,
      labels=dict(cream="Dollop"), explode=dict(cream=(0, 0, 0)))
def _(b):
    b.piece("cream").ball(.24, .02, -.05, -.16, "cream").ball(.2, -.05, -.05, -.02, "cream").ball(.15, 0, .01, -.28, "cream")


@tool("maskspreader", ladder="skin", tier=2, name="Clay Mask", pose="grip_suction_wand", grip=PEN, tip=(0, -.02, -.92), gap=.02, rest=(-.22, .161, .21, 0, 0, 0), bench="masktub",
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


@tool("tweezers", ladder="skin", tier=3, name="Tweezers", pose="grip_suction_wand", grip=((-.16,-.092,-.353),(.1,-.17,-.98),(-.71,1,0)), tip=(0, 0, -.92), gap=.01, rest=(0, .19, .2, 0, 0, 0), icon=(.75, 1, .35),
      parts=dict(prongA=dict(kind="turn", at=(0, 0, .5), axis=(0, 1, 0), range=(-6, 0), pieces=["prongA", "tipA"], does="0 = open, 1 = pinched"),
                 prongB=dict(kind="turn", at=(0, 0, .5), axis=(0, 1, 0), range=(6, 0), pieces=["prongB", "tipB"], does="mirrors prongA")),
      labels=dict(heel="Welded heel", prongA="Right arm, finger pad", prongB="Left arm, finger pad", tipA="Slanted steel tip", tipB="Slanted steel tip"),
      explode=dict(heel=(0, 0, .35), prongA=(.35, 0, 0), prongB=(-.35, 0, 0), tipA=(.35, 0, -.3), tipB=(-.35, 0, -.3)))
def _(b):
    b.piece("heel").box(.16, .22, .2, 0, 0, .52, "gold")
    for s, n in ((1, "A"), (-1, "B")):
        b.piece("prong" + n).box(.06, .22, .3, s * .085, 0, .32, "violet", (0, -s * .2, 0)).box(.06, .24, .46, s * .125, 0, -.04, "violet").box(.055, .18, .3, s * .09, 0, -.39, "violet", (0, s * .22, 0))
        for k in range(3):
            b.box(.03, .18, .035, s * .155, 0, .04 - k * .08, "gold")
        b.piece("tip" + n).box(.05, .14, .24, s * .045, 0, -.64, "gold", (0, s * .12, 0)).box(.035, .1, .2, s * .02, 0, -.82, "gold")


@tool("skinvac", ladder="skin", tier=4, name="Skin Vacuum 3000", pose="hold_glass", grip=UPRIGHT, tip=(0, .85, -.95), gap=.02, rest=(0, .07, -.64, 0, 0, 0),
      parts=dict(turret=dict(kind="turn", at=(0, .30, -.243), axis=(0, 0, 1), range=(0, 360), pieces=["turret", "suction", "suctionring", "pad", "spout"], does="1/3 turn per head: suction, clay pad, cream spout"),
                 swirl=dict(kind="turn", at=(-.203, .3, .208), axis=(0, 0, 1), range=(0, 360), pieces=["swirl"], does="spins in the tank while it sucks"),
                 button=dict(kind="slide", at=(0, .16, -.2), axis=(0, 0, 1), range=(0, .05), pieces=["button"], does="pressed in while working")),
      labels=dict(shell="Pump", tank="Sight glass", swirl="Amber cyclone", lamps="Three lamps", turret="Turret", suction="Suction", suctionring="Trim",
                  pad="Clay pad", spout="Cream spout", handle="Carry handle", button="Button", hose="Hose port"),
      explode=dict(shell=(0,0,0), tank=(0,0,.48), swirl=(0,0,.24), lamps=(.25,0,.4), turret=(0,0,-.35), suction=(0,.1,-.55), suctionring=(0,.1,-.46),
                   pad=(.12,-.08,-.55), spout=(-.12,-.08,-.55), handle=(0,.25,0), button=(.25,0,-.3), hose=(.4,0,0)))
def _(b):
    b.piece("shell").box(.8,.58,.42,0,.29,0,"jade")
    b.piece("tank").cyl(.135,.396,-.203,.30,.208,"clear")
    b.piece("swirl").box(.14,.04,.05,-.203,.3,.208,"gold")
    b.piece("lamps")
    for k,col in enumerate(("mint","lemon","red")):
        b.ball(.06,.1+.09*k,.16,.22,col)
    b.piece("turret").cyl(.204,.065,0,.3,-.225,"navy","z")
    for k,part in enumerate(("suction","spout","pad")):
        a=k*2*PI/3
        b.piece(part).cyl(.05,.065,.11*math.sin(a),.3+.11*math.cos(a),-.27,"gold","z")
    b.piece("suctionring").cyl(.035,.02,0,.41,-.309,"clear","z")
    b.piece("handle").box(.38,.14,.09,0,.62,0,"navy")
    b.piece("button").box(.085,.09,.073,.29,.3,-.22,"lemon")
    b.piece("hose").cyl(.06,.07,.395,.30,0,"gold","x")


@tool("vacwand", ladder="skin", tier=4, name="Vacuum wand", pose="grip_suction_wand", grip=PEN, tip=(0,0,-1), gap=.02,
      parts=dict(rotor=dict(kind="turn", at=(0,0,.33), axis=(0,0,1), range=(0,360), pieces=["rotor"], does="4 turns per second"),
                 button=dict(kind="slide", at=(0,.08,.06), axis=(0,0,1), range=(0,-.06), pieces=["button"], does="slide on")),
      labels=dict(body="Wand and chamber", rotor="Tail rotor", button="Switch"),
      explode=dict(body=(0,0,0), rotor=(0,0,.25), button=(0,.2,0)))
def _(b):
    b.piece("body").cyl(.108,.46,0,0,.06,"jade","z").cyl(.15,.31,0,0,-.335,"clear","z").cyl(.06,.5,0,0,-.74,"clear","z").cyl(.12,.044,0,0,-.978,"clear","z")
    b.piece("body").cyl(.15,.02,0,0,-.174,"glow","z")
    b.piece("rotor").box(.06,.19,.035,0,0,.33,"gold")
    b.piece("button").box(.075,.04,.09,0,.111,.06,"mint")


# ------------------------------------------------------------------------------------------------- bench: the tools without a ladder
# Grips, tips and joints are the ones ToolDefs.luau had for its Part-built versions. The forms are in bench_meshes.py, piece by piece under
# these names; the shapes here are only the fallback. Lying tools touch the lip of their dish (selftest: "tools rest on their dishes")
# and in the back row are turned past the post of their price plate.
_d = (-.25, -.55, -.8)                                          # ToolDefs' PENCIL: tripod grip, shaft in the thumb-index web
PENCIL = (tuple(round(o - .15 * v / math.dist(_d, (0, 0, 0)), 4) for o, v in zip((-.12, .05, 0), _d)), _d, (0, 1, 0))


@tool("dish", ladder="bench", tier=1, name="Dish", pose=None, grip=None, tip=(0, .08, 0), gap=.02,
      labels=dict(dish="Porcelain dish: foot, bowl, rolled lip"), explode=dict(dish=(0, 0, 0)))
def _(b):
    b.piece("dish").cyl(.475, .08, 0, .04, 0, "porcelain")


@tool("spray", ladder="bench", tier=1, name="Spray Bottle", pose="grip_bottle", grip=BOTTLE, tip=(0, .55, -.35), gap=.9, rest=(0, .45, 0, 0, 0, 0),
      parts=dict(trigger=dict(kind="turn", at=(0, .38, -.24), axis=(1, 0, 0), range=(0, -32), pieces=["trigger"], does="pulled back on each press")),
      labels=dict(bottle="Clear waisted bottle, base ring", water="Water inside", label="Wrapped label, blue drop", collar="Fluted screw collar", head="Sprayer head, rounded back", nozzle="Turned nozzle", trigger="Curved trigger"),
      explode=dict(bottle=(0, -.2, 0), water=(.5, -.45, 0), label=(-.1, -.2, .5), collar=(0, .1, 0), head=(0, .4, 0), nozzle=(0, .4, -.3), trigger=(0, .1, -.45)))
def _(b):
    b.piece("bottle").cyl(.2, .5, 0, -.13, 0, "clear").cyl(.12, .14, 0, .2, 0, "clear")
    b.piece("water").cyl(.17, .3, 0, -.2, 0, "water")
    b.piece("label").box(.18, .2, .02, 0, -.115, .195, "white")
    b.piece("collar").cyl(.11, .1, 0, .33, 0, "white")
    b.piece("head").box(.16, .18, .4, 0, .49, -.06, "white")
    b.piece("nozzle").cyl(.05, .09, 0, .53, -.3, "ink", "z")
    b.piece("trigger").box(.075, .26, .04, 0, .3, -.24, "pink")


@tool("foam", ladder="bench", tier=1, name="Foam", pose="grip_bottle", grip=BOTTLE, tip=(0, .55, -.4), gap=.25, rest=(0, .4, 0, 0, 0, 0),
      parts=dict(pump=dict(kind="slide", at=(0, .55, 0), axis=(0, 1, 0), range=(0, -.13), pieces=["pump"], does="pressed down on each puff"),
                 bubble=dict(kind="slide", at=(0, .55, 0), axis=(0, 1, 0), range=(0, -.13), pieces=["bubble"], does="rides on the spout; Tools puffs it up")),
      labels=dict(bottle="Pink bottle, soft shoulders", label="Label band with bubbles", collar="Fluted collar", pump="Pump: stem, button, bent spout", bubble="Dollop of foam"),
      explode=dict(bottle=(0, -.25, 0), label=(.55, -.25, 0), collar=(0, .1, 0), pump=(0, .4, 0), bubble=(0, .4, -.3)))
def _(b):
    b.piece("bottle").cyl(.205, .55, 0, -.06, 0, "candy")
    b.piece("label").cyl(.214, .2, 0, -.05, 0, "white")
    b.piece("collar").cyl(.12, .1, 0, .3, 0, "white")
    b.piece("pump").cyl(.036, .2, 0, .42, 0, "white").cyl(.085, .09, 0, .55, 0, "white").box(.08, .055, .3, 0, .55, -.2, "white")
    b.piece("bubble").ball(.16, 0, .55, -.42, "cream")


@tool("rinse", ladder="bench", tier=1, name="Rinse Bottle", pose="grip_suction_wand", grip=((-.12, -.08, -.5), (.08, -.2, -1), (0, 1, 0)), tip=(0, -.05, -.75), gap=.7, rest=(0, .204, .02, 3, 0, 75),
      parts=dict(lever=dict(kind="turn", at=(0, -.12, -.2), axis=(1, 0, 0), range=(22, 0), pieces=["lever"], does="0 = sprung open, 1 = squeezed: water runs")),
      labels=dict(neck="Bent chrome neck", head="Shower head, flared bell", face="Glowing face, rubber nubs", handle="Blue grip, two finger swells", lever="Curved red lever"),
      explode=dict(neck=(0, .25, 0), head=(0, .25, -.25), face=(0, .25, -.55), handle=(0, 0, .35), lever=(0, -.3, 0)))
def _(b):
    b.piece("neck").cyl(.056, .55, 0, 0, -.02, "steel", "z")
    b.piece("head").cyl(.13, .1, 0, 0, -.44, "steel", "z").cyl(.21, .1, 0, 0, -.55, "steel", "z")
    b.piece("face").cyl(.18, .02, 0, 0, -.6, "glow", "z")
    b.piece("handle").cyl(.07, .46, 0, -.045, .47, "blue", "z")
    b.piece("lever").box(.09, .035, .38, 0, -.115, -.03, "red")


@tool("stripbox", ladder="bench", tier=1, name="Nose Strips (box)", pose=None, grip=None, tip=(0, .3, 0), gap=.02, rest=(0, .159, 0, 0, math.degrees(.25), 0), held="nosestrip",
      labels=dict(box="Carton, soft corners", lid="Lid and oval slot", peek="The next strip", nose="A nose with a strip on it"),
      explode=dict(box=(0, 0, 0), lid=(0, .3, 0), peek=(0, .55, 0), nose=(0, 0, .45)))
def _(b):
    b.piece("box").box(.68, .22, .44, 0, .025, 0, "seafoam")
    b.piece("lid").box(.7, .09, .46, 0, .155, 0, "blush").box(.4, .01, .12, 0, .2, 0, "ink")
    b.piece("peek").box(.34, .1, .012, 0, .26, 0, "white", (-.22, 0, 0))
    b.piece("nose").ball(.1, 0, -.02, .23, "skin").box(.24, .06, .02, 0, .04, .25, "white")


@tool("nosestrip", ladder="bench", tier=1, name="Nose strip", pose="massage_knead", grip=((0, .12, .05), (0, 0, -1), (0, 1, 0)), tip=(0, -.1, -.5), gap=.05,
      labels=dict(strip="Butterfly strip, bowed to a nose", tabs="Mint pull tabs"), explode=dict(strip=(0, 0, 0), tabs=(0, .2, 0)))
def _(b):
    b.piece("strip").box(.8, .014, .22, 0, -.1, -.5, "white")
    b.piece("tabs").box(.08, .016, .15, -.35, -.1, -.5, "seafoam").box(.08, .016, .15, .35, -.1, -.5, "seafoam")


@tool("toothbrush", ladder="bench", tier=1, name="Toothbrush", pose="grip_suction_wand", grip=PENCIL, tip=(0, -.06, -.85), gap=.02, rest=(.12, .132, .2, -.5, -30, 180),
      parts=dict(bristles=dict(kind="slide", at=(0, -.06, -.72), axis=(0, 0, 1), range=(-.045, .045), rest=.5, pieces=["bristles"], does="scrubs back and forth")),
      labels=dict(handle="Contoured handle, bent neck, oval head", grip="Soft white thumb grip", bristles="Six rows of tufts"),
      explode=dict(handle=(0, 0, 0), grip=(0, .3, 0), bristles=(0, -.3, 0)))
def _(b):
    b.piece("handle").box(.09, .07, .82, 0, 0, 0, "sky").box(.045, .045, .24, 0, .02, -.5, "sky").box(.11, .045, .25, 0, 0, -.72, "sky")
    b.piece("grip").box(.055, .02, .44, 0, .04, .06, "white")
    b.piece("bristles").box(.1, .08, .2, 0, -.055, -.73, "white")


@tool("lipstick", ladder="bench", tier=1, name="Lipstick", pose="grip_suction_wand", grip=PENCIL, tip=(0, 0, -.5), gap=.01, rest=(0, .3, 0, 90, 0, 0),
      parts=dict(bullet=dict(kind="slide", at=(0, 0, -.3), axis=(0, 0, 1), range=(.19, 0), rest=1, pieces=["bullet"], does="0 = twisted down, 1 = up; the chosen colour")),
      labels=dict(base="Ink base, rounded shoulders", case="Gold case, rolled mouth", bullet="Bullet, cut at a slant"),
      explode=dict(base=(0, 0, .25), case=(0, 0, 0), bullet=(0, 0, -.3)))
def _(b):
    b.piece("base").cyl(.088, .24, 0, 0, .12, "ink", "z")
    b.piece("case").cyl(.073, .22, 0, 0, -.1, "brass", "z")
    b.piece("bullet").cyl(.054, .3, 0, 0, -.25, "rouge", "z").ball(.108, 0, 0, -.4, "rouge")


@tool("blush", ladder="bench", tier=1, name="Blush", pose="grip_suction_wand", grip=PENCIL, tip=(0, 0, -.85), gap=.03, rest=(-.13, .143, .22, 6.75, -30, 0),
      parts=dict(head=dict(kind="turn", at=(0, 0, -.5), axis=(0, 1, 0), range=(-20, 20), rest=.5, pieces=["head"], does="sweeps side to side; the chosen colour")),
      labels=dict(handle="Tapered ink handle", ferrule="Crimped gold ferrule", head="Fluffy powder head"),
      explode=dict(handle=(0, 0, .25), ferrule=(0, 0, 0), head=(0, 0, -.3)))
def _(b):
    b.piece("handle").cyl(.048, .8, 0, 0, -.02, "ink", "z")
    b.piece("ferrule").cyl(.065, .16, 0, 0, -.48, "brass", "z")
    b.piece("head").ball(.32, 0, 0, -.72, "rose")


@tool("shadow", ladder="bench", tier=1, name="Eyeshadow", pose="grip_suction_wand", grip=PENCIL, tip=(0, 0, -.8), gap=.01, rest=(-.1, .109, .17, .5, -30, 0),
      parts=dict(head=dict(kind="turn", at=(0, 0, -.52), axis=(0, 1, 0), range=(-22, 22), rest=.5, pieces=["head"], does="dabs side to side; the chosen colour")),
      labels=dict(wand="White wand, shaped like a baluster", collar="Gold collars", head="Teardrop sponge"),
      explode=dict(wand=(0, 0, .25), collar=(0, .2, .1), head=(0, 0, -.25)))
def _(b):
    b.piece("wand").cyl(.032, .82, 0, 0, -.06, "white", "z")
    b.piece("collar").cyl(.04, .07, 0, 0, -.5, "brass", "z").cyl(.04, .025, 0, 0, .25, "brass", "z")
    b.piece("head").cyl(.055, .24, 0, 0, -.65, "plum", "z")


@tool("trimmer", ladder="bench", tier=1, name="Brow Trimmer", pose="grip_suction_wand", grip=PENCIL, tip=(0, 0, -.82), gap=.01, rest=(0, .149, .18, -1.5, 0, 0),
      parts=dict(blade=dict(kind="slide", at=(0, 0, -.78), axis=(0, 1, 0), range=(-.03, .03), rest=.5, pieces=["blade"], does="buzzes up and down")),
      labels=dict(body="Coral pen body, finger waist", switch="Slide switch, mint lamp", ring="Yellow ring", neck="Steel neck and fixed comb", blade="Toothed blade"),
      explode=dict(body=(0, 0, .25), switch=(0, .3, .25), ring=(0, 0, 0), neck=(0, 0, -.2), blade=(.25, 0, -.35)))
def _(b):
    b.piece("body").cyl(.075, .8, 0, 0, .02, "coral", "z").ball(.14, 0, 0, .39, "coral")
    b.piece("switch").box(.05, .03, .16, 0, .075, .01, "white")
    b.piece("ring").cyl(.088, .05, 0, 0, -.41, "sun", "z")
    b.piece("neck").box(.05, .11, .3, 0, 0, -.58, "steel")
    b.piece("blade").box(.014, .12, .1, .009, 0, -.75, "edge")


@tool("browpencil", ladder="bench", tier=1, name="Brow Pencil", pose="grip_suction_wand", grip=PENCIL, tip=(0, 0, -.8), gap=.01, rest=(0, .129, .02, -.5, 0, 0),
      labels=dict(body="Hex body, scalloped paint edge", ferrule="Crimped gold ferrule", spoolie="Twisted spoolie brush", wood="Sharpened wood", point="Lead"),
      explode=dict(body=(0, 0, 0), ferrule=(0, 0, .2), spoolie=(0, 0, .35), wood=(0, 0, -.2), point=(0, 0, -.35)))
def _(b):
    b.piece("body").cyl(.044, .99, 0, 0, -.11, "cocoa", "z")
    b.piece("ferrule").cyl(.048, .09, 0, 0, .42, "brass", "z")
    b.piece("spoolie").cyl(.032, .16, 0, 0, .54, "lead", "z")
    b.piece("wood").cyl(.03, .11, 0, 0, -.65, "birch", "z")
    b.piece("point").cyl(.01, .05, 0, 0, -.73, "lead", "z")


@tool("cup", ladder="bench", tier=1, name="Water Cup", pose="hold_glass", grip=((0, 0, .05), (0, 0, -1), (-1, 0, 0)), tip=(0, .3, -.15), gap=.1, rest=(0, .3, 0, 0, 0, 0),
      parts=dict(water=dict(kind="slide", at=(0, .24, 0), axis=(0, 1, 0), range=(-.4, 0), rest=1, pieces=["water"], does="0 = empty, 1 = full")),
      labels=dict(glass="Tapered tumbler, rolled rim, heavy base", band="Two blue bands", water="Water"),
      explode=dict(glass=(0, 0, 0), band=(.55, 0, 0), water=(0, .4, 0)))
def _(b):
    b.piece("glass").cyl(.2, .53, 0, .03, 0, "frost")
    b.piece("band").cyl(.205, .085, 0, .043, 0, "blue")
    b.piece("water").cyl(.17, .03, 0, .23, 0, "water")


# The Time Stone over the skin bench's back row (client/Counter): origin = the display's pivot, the post stands on the bench 2.5 below.
@tool("timestone", ladder="bench", tier=1, name="Time Stone", pose=None, grip=None, tip=(0, .45, 0), gap=.02, icon=(.45, .3, 1),
      parts=dict(gem=dict(kind="turn", at=(0, .45, 0), axis=(0, 1, 0), range=(0, 360), pieces=["gem"], does="turns slowly and bobs (Counter)")),
      labels=dict(post="Turned brass post and foot", dish="Its own dish", claws="Gold foot, four claws", gem="Brilliant-cut stone, some facets lit"),
      explode=dict(post=(0, -.35, 0), dish=(0, -.1, 0), claws=(0, .2, 0), gem=(0, .75, 0)))
def _(b):
    b.piece("post").cyl(.03, 2.5, 0, -1.25, -.02, "brass").cyl(.09, .04, 0, -2.48, -.02, "brass")
    b.piece("dish").cyl(.45, .08, 0, .04, 0, "saucer")
    b.piece("claws").cyl(.12, .1, 0, .12, 0, "gold")
    b.piece("gem").box(.24, .24, .24, 0, .45, 0, "jewel", (math.radians(35), 0, PI / 4)).ball(.26, 0, .45, 0, "timeglow")


BENCH = {"hair": ("Hair bench and water: spray, brow tools, cup", ["spray", "trimmer", "browpencil", "cup"]),
         "wash": ("Skin bench, front: foam, rinse, nose strips", ["foam", "rinse", "stripbox", "nosestrip"]),
         "makeup": ("Skin bench, back row: toothbrush and make-up", ["toothbrush", "lipstick", "blush", "shadow"]),
         "stone": ("The dish under every tool, and the Time Stone", ["dish", "timestone"])}

LADDERS = {"sweep": ("Sweep ladder: hair off the clothes", ["hairbrush", "fan", "leafblower", "airblower"]),
           "cut": ("Cut ladder: four pairs of scissors", ["safetyscissors", "kitchenscissors", "barberscissors", "proscissors"]),
           "skin": ("Skin ladder: cream, clay mask, tweezers, one machine that does it all", ["creamjar", "maskspreader", "tweezers", "skinvac"])}


def part_of(t, piece):
    return next((n for n, p in t["parts"].items() if piece in p["pieces"]), "body")


for _t in TOOLS.values():                                      # a typo in the table should stop the build
    names = {p["piece"] for p in _t["prims"]}
    assert names == set(_t["explode"]) == set(_t["labels"]), (_t["id"], names ^ set(_t["explode"]), names ^ set(_t["labels"]))
    assert all(set(p["pieces"]) <= names for p in _t["parts"].values()), _t["id"]
    assert all(p["col"] in PALETTE for p in _t["prims"]), _t["id"]
