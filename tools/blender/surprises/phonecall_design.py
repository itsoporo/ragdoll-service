"""The "phone call" surprise: colours, measurements, key poses. One table, three users: the drawn sheet
(design/art/surprises/phonecall/sheet.py), the mesh and its renders (phonecall.py), and the numbers in DESIGN.md.

Phone space (studs): origin = middle of the hinge, +Y to the earpiece, -Z = the side with keys and screen (the ear's side), as in
Motion.phone. Modelled open flat; the lid turns about X: OPEN on the call, SHUT folded over the keys.
Customer space: BodyPose's (faces -Z, +X = its right). Arms are for the right ear; the left one mirrors X.
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

PALETTE = {  # id: (hex, finish, where)
    "lime": ("#B9E534", "gloss plastic", "shell, both halves"), "leaf": ("#86B51C", "gloss plastic", "hinge barrel, shell edge"),
    "ink": ("#2A2140", "matte", "inside faces, aerial"), "cream": ("#FFF8EA", "matte", "number keys, earpiece"),
    "sky": ("#9BE4FF", "glow", "inside screen"), "coral": ("#FF5A4A", "matte", "hang-up key, aerial tip"),
    "mint": ("#3FD08A", "matte", "answer key"), "sun": ("#FFD23F", "neon, flashes", "ring light on the lid"),
}
SCALE = 1.2                       # of every length below: smaller, and the hand hid it
W, T = 0.56, 0.15                 # width, thickness of each half
BODY, LID = (-0.74, -0.07), (0.07, 0.72)   # y from, to
ROUND, BEVEL, SINK = 0.13, 0.035, 0.018    # outline corner, edge, how deep the inside face lies
BARREL = (0.078, 0.44)            # hinge: radius, length
AERIAL = ((0.19, -0.12, 0.17), (0.19, 0.50, 0.17), 0.028, 0.052)  # from, to, radius, ball
LIGHT = (0.0, 0.40, 0.125)        # ring light on the lid's back: x, y, radius
OPEN, AJAR, SHUT = -14, -95, -180  # degrees about X

# Key poses. chest / neck / head = degrees (rig.json signs: +yaw = face to their left, shows the RIGHT ear to the front).
# arm: at, pole, fingers, palm; on = "head" (rides the head) or "chest". phone: hinge, up (to the earpiece), face (the keys' side), same frame.
EAR = dict(on="head", grip="cup", at=(1.66, 2.04, -0.36), pole=(0.75, -1, -0.1), fingers=(-0.12, 0.86, -0.5), palm=(-1, -0.12, 0.05),
           hinge=(1.40, 2.66, -0.30), up=(0.10, 0.72, 0.69), face=(-1, 0.10, 0.04))
SHOW = dict(on="chest", grip="relax", at=(1.12, 1.12, -1.42), pole=(1, -0.8, 0.3), fingers=(-0.05, 1, -0.05), palm=(-0.12, 0, -1),
            hinge=(1.04, 2.30, -1.92), up=(-0.05, 1, -0.05), face=(-0.12, 0, -1))
FLICK = dict(on="chest", grip="relax", at=(1.42, 1.32, -1.12), pole=(1, -0.8, 0.2), fingers=(0.05, 0.95, -0.3), palm=(-0.75, 0.1, -0.65),
             hinge=(1.10, 2.24, -1.56), up=(0.05, 0.95, -0.3), face=(-0.75, 0.1, -0.65))
LOOK = {**SHOW, "palm": (-0.35, 0.1, 1)}  # the empty hand, palm to their own face
POSES = {
    "ring": dict(chest=(-3, 0, 0), neck=(0, -8, 0), head=(-8, -18, -4), face="surprised", arm=SHOW, lid=SHUT),
    "answer": dict(chest=(2, 0, 0), neck=(0, -6, -4), head=(2, -14, -12), face="ordering_talking", arm=FLICK, lid=AJAR),
    "swing": dict(chest=(0, 8, -4), neck=(0, 18, -10), head=(-2, 36, -22), face="ordering_talking", arm=EAR, lid=OPEN),
    "swing_side": dict(chest=(0, -4, -5), neck=(0, -6, -11), head=(-2, -8, -22), face="ordering_talking", arm=EAR, lid=OPEN),  # stylist at their right side
    "swing_back": dict(chest=(0, -10, -3), neck=(0, -22, -10), head=(2, -44, -20), face="ordering_talking", arm=EAR, lid=OPEN),   # stylist behind them
    "clear": dict(chest=(0, -4, -1), neck=(0, -10, -5), head=(3, -18, -12), face="happy_reveal", arm=EAR, lid=OPEN),
    "smack": dict(chest=(0, 8, -4), neck=(0, 18, -10), head=(-2, 36, -22), face="ordering_talking", arm=EAR, lid=OPEN),
    "still": dict(chest=(0, 0, 0), neck=(0, 4, -5), head=(0, 10, -14), face="ordering_talking", arm=EAR, lid=None),   # talks on into the empty hand
    "hey": dict(chest=(-2, 0, 0), neck=(0, -8, 0), head=(-6, -22, 8), face="annoyed", arm=LOOK, lid=None),
    "done": dict(chest=(0, 0, 0), neck=(0, -8, 0), head=(-4, -18, 4), face="happy_reveal", arm=SHOW, lid=SHUT),      # nobody smacked it
}

# The smacked phone, customer space. It always lands on the same free bit of floor, beside and behind the chair, whatever hit it.
FLOOR, LAND, G = -2.5, (3.6, 3.0), 32.0     # height of a phone lying flat; x (on the phone's side) and z; studs/s2
STOP, FLY, BOW = 0.05, 0.85, 0.8            # held still at the hit; in the air; studs it swings out round the head on the way
HOPS, SLIDE = ((0.36, 0.9), (0.20, 0.35)), (0.30, 0.3)  # seconds, studs further: two bounces, then the slide


def flight(p0, t):
    """Where the phone is, t seconds after the hit, from the hinge at p0 (customer space)."""
    side = 1 if p0[0] >= 0 else -1
    x1, z1 = side * LAND[0], LAND[1]
    far = ((x1 - p0[0]) ** 2 + (z1 - p0[2]) ** 2) ** .5
    ux, uz = (x1 - p0[0]) / far, (z1 - p0[2]) / far
    t = max(0, t - STOP)
    if t < FLY:
        k = t / FLY
        along = p0[0] * ux + p0[2] * uz     # level and away from the neck, square to the way it goes
        nx, nz = p0[0] - along * ux, p0[2] - along * uz
        bow = BOW * 4 * k * (1 - k) / max(1e-3, (nx * nx + nz * nz) ** .5)
        vy = (FLOOR - p0[1]) / FLY + G * FLY / 2
        return p0[0] + (x1 - p0[0]) * k + nx * bow, p0[1] + vy * t - G * t * t / 2, p0[2] + (z1 - p0[2]) * k + nz * bow
    t, gone, up = t - FLY, 0, 0
    for secs, d in HOPS:
        if t < secs:
            gone, up = gone + d * t / secs, G * t * (secs - t) / 2
            break
        t, gone = t - secs, gone + d
    else:
        k = min(1, t / SLIDE[0])
        gone += SLIDE[1] * (1 - (1 - k) ** 2)
    return x1 + ux * gone, FLOOR + up, z1 + uz * gone

LUA = """
local rad = math.rad
local function angles(a) return CF.Angles(rad(a.X), rad(a.Y), rad(a.Z)) end
local CHEST, NECK, HEAD = V3.new(0, 0.6, 0.05), V3.new(0, 1.45, 0.05), V3.new(0, 2.1, 0.05)
local function moves(p) -- how chest and head have moved from rest
	local c = CF.new(CHEST) * angles(p.chest)
	local h = c * CF.new(NECK - CHEST) * angles(p.neck) * CF.new(HEAD - NECK) * angles(p.head)
	return c * CF.new(-CHEST), h * CF.new(-HEAD)
end
-- What the game would do: rig.free.arms, as client/Gait does for the waiting line. A side left out stays on the lap.
local function armOf(p)
	local c, h = moves(p)
	local a = p.arm
	local on = if a.on == "head" then h else c
	return { R = BP.arm(on * a.at, on.Rotation * a.pole, on.Rotation * a.fingers, on.Rotation * a.palm, BP.GRIP[a.grip], "seat") }, on
end
"""


def lua(v):
    if isinstance(v, dict):
        return "{" + ", ".join("%s = %s" % (k, lua(x)) for k, x in v.items()) + "}"
    if isinstance(v, (tuple, list)):
        return "V3.new(%s)" % ", ".join("%.5f" % x for x in v)
    return '"%s"' % v if isinstance(v, str) else repr(v)


def solved(bones_lua, names):
    """The game's rig in each pose: [bone transforms], from src/shared/BodyPose.luau."""
    import luau_body
    s = 'local BP, Chairs = load("shared/BodyPose"), load("shared/Chairs")\n' + LUA + bones_lua
    for n in names:
        s += """
do
	local p = %s
	local rig = BP.new(bones, Chairs.get("salon"), 3)
	rig.free = { arms = armOf(p) }
	for _ = 1, 120 do rig:step(1 / 60, moves(p), "idle") end
	emit(rig.out)
end""" % lua({k: v for k, v in POSES[n].items() if k != "face"})
    return luau_body.dump(s)
