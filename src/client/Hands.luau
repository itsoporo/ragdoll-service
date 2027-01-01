-- Hands: floppy skinned cartoon gloves. The cuff follows the aim on a firm spring (precise), the wrist and
-- fingers flop on soft springs (funny), the arm is a striped rubber sleeve that runs out of the picture (shared/ArmPath).
-- Local hands are simulated at a fixed 120 Hz in the stylist's body frame (CameraRig.eyeCFrame), so turning
-- carries them along instead of swinging them into the customer, and rendered interpolated between steps.
-- Also owns the 20 Hz Hands buffer layout and renders other players' hands.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmPath = require(Shared:WaitForChild("ArmPath"))
local Config = require(Shared:WaitForChild("Config"))
local Gestures = require(Shared:WaitForChild("Gestures"))
local Orbit = require(Shared:WaitForChild("Orbit"))
local SalonEvents = require(Shared:WaitForChild("SalonEvents"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local ToolDefs = require(script.Parent:WaitForChild("ToolDefs"))

local Hands = {}

-- Key poses copied from design/rig.json poses.hand (Euler degrees, R = Rx*Ry*Rz, right hand).
local function V(x, y, z)
	return Vector3.new(x, y, z)
end
Hands.POSES = {
	rest_open = { Index1 = V(-8, 4, 0), Index2 = V(-10, 0, 0), Index3 = V(-5, 0, 0), Middle1 = V(-10, 0, 0), Middle2 = V(-12, 0, 0), Middle3 = V(-6, 0, 0), Ring1 = V(-13, -4, 0), Ring2 = V(-15, 0, 0), Ring3 = V(-8, 0, 0), Thumb1 = V(0, -5, 10), Thumb2 = V(0, 0, 8), Thumb3 = V(0, 0, 5) },
	hover = { Wrist = V(12, 0, 0), Index1 = V(-18, 0, 0), Index2 = V(-18, 0, 0), Index3 = V(-10, 0, 0), Middle1 = V(-24, 0, 0), Middle2 = V(-24, 0, 0), Middle3 = V(-12, 0, 0), Ring1 = V(-30, 0, 0), Ring2 = V(-30, 0, 0), Ring3 = V(-15, 0, 0), Thumb1 = V(0, -12, 18), Thumb2 = V(0, 0, 12), Thumb3 = V(0, 0, 10) },
	point = { Index1 = V(0, 0, 0), Index2 = V(0, 0, 0), Index3 = V(0, 0, 0), Middle1 = V(-88, 0, 0), Middle2 = V(-95, 0, 0), Middle3 = V(-60, 0, 0), Ring1 = V(-88, 0, 0), Ring2 = V(-98, 0, 0), Ring3 = V(-62, 0, 0), Thumb1 = V(0, -30, 45), Thumb2 = V(0, -25, 35), Thumb3 = V(0, -10, 25) },
	pinch = { Wrist = V(-10, 0, 0), Index1 = V(-38, 0, 0), Index2 = V(-38, 0, 0), Index3 = V(-18, 0, 0), Middle1 = V(-60, 0, 0), Middle2 = V(-70, 0, 0), Middle3 = V(-40, 0, 0), Ring1 = V(-70, 0, 0), Ring2 = V(-80, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -14, 19), Thumb2 = V(0, -10, 21), Thumb3 = V(0, -4, 5) },
	grip_clippers = { Index1 = V(-72, 0, 0), Index2 = V(-80, 0, 0), Index3 = V(-45, 0, 0), Middle1 = V(-76, 0, 0), Middle2 = V(-84, 0, 0), Middle3 = V(-48, 0, 0), Ring1 = V(-80, 0, 0), Ring2 = V(-88, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -30, 40), Thumb2 = V(0, -18, 30), Thumb3 = V(0, -8, 20) },
	grip_brush = { Index1 = V(-60, 0, 0), Index2 = V(-39, 0, 0), Index3 = V(-43, 0, 0), Middle1 = V(-69, 0, 0), Middle2 = V(-32, 0, 0), Middle3 = V(-44, 0, 0), Ring1 = V(-63, 0, 0), Ring2 = V(-35, 0, 0), Ring3 = V(-43, 0, 0), Thumb1 = V(-42, -17, 48), Thumb2 = V(-15, -29, 41), Thumb3 = V(-2, -17, 23) },
	grip_motor = { Wrist = V(0, 0, -80), Index1 = V(-11, 8, 0), Index2 = V(-16, 0, 0), Index3 = V(-16, 0, 0), Middle1 = V(-30, 1, 0), Middle2 = V(-41, 0, 0), Middle3 = V(-23, 0, 0), Ring1 = V(-51, -4, 0), Ring2 = V(-47, 0, 0), Ring3 = V(-31, 0, 0), Thumb1 = V(-28, -8, 27), Thumb2 = V(-19, -14, 8), Thumb3 = V(-9, 4, 7) },
	grip_bottle = { Wrist = V(0, 0, -80), Index1 = V(-30, 4, 0), Index2 = V(-32, 0, 0), Index3 = V(-20, 0, 0), Middle1 = V(-33, 5, 0), Middle2 = V(-41, 0, 0), Middle3 = V(-27, 0, 0), Ring1 = V(-31, -5, 0), Ring2 = V(-36, 0, 0), Ring3 = V(-26, 0, 0), Thumb1 = V(-53, -8, 27), Thumb2 = V(-24, -12, 0), Thumb3 = V(-12, 2, 2) },
	grip_scissors = { Wrist = V(0, 0, -15), Index1 = V(-12, 6, 0), Index2 = V(-10, 0, 0), Index3 = V(-6, 0, 0), Middle1 = V(-55, 0, 0), Middle2 = V(-70, 0, 0), Middle3 = V(-45, 0, 0), Ring1 = V(-62, 0, 0), Ring2 = V(-78, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -20, 35), Thumb2 = V(0, -10, 25), Thumb3 = V(0, 0, 15) },
	grip_suction_wand = { Wrist = V(-14, 0, 0), Index1 = V(-35, 0, 0), Index2 = V(-28, 0, 0), Index3 = V(-15, 0, 0), Middle1 = V(-45, 0, 0), Middle2 = V(-40, 0, 0), Middle3 = V(-22, 0, 0), Ring1 = V(-70, 0, 0), Ring2 = V(-80, 0, 0), Ring3 = V(-50, 0, 0), Thumb1 = V(0, -21, 16), Thumb2 = V(0, -15, 8), Thumb3 = V(0, -6, 4) },
	grip_post = { Wrist = V(0, 0, -80), Index1 = V(-48, 0, 0), Index2 = V(-50, 0, 0), Index3 = V(-28, 0, 0), Middle1 = V(-50, 0, 0), Middle2 = V(-52, 0, 0), Middle3 = V(-30, 0, 0), Ring1 = V(-54, 0, 0), Ring2 = V(-56, 0, 0), Ring3 = V(-32, 0, 0), Thumb1 = V(-50, -15, 51), Thumb2 = V(-14, -29, 41), Thumb3 = V(0, -18, 22) },
	hold_glass = { Wrist = V(0, 0, -80), Index1 = V(-48, 0, 0), Index2 = V(-50, 0, 0), Index3 = V(-28, 0, 0), Middle1 = V(-50, 0, 0), Middle2 = V(-52, 0, 0), Middle3 = V(-30, 0, 0), Ring1 = V(-54, 0, 0), Ring2 = V(-56, 0, 0), Ring3 = V(-32, 0, 0), Thumb1 = V(0, -20, 25), Thumb2 = V(0, -10, 15), Thumb3 = V(0, 0, 10) },
	massage_flat = { Wrist = V(-12, 0, 0), Palm = V(0, 0, 0), Index1 = V(8, 6, 0), Index2 = V(4, 0, 0), Index3 = V(2, 0, 0), Middle1 = V(8, 0, 0), Middle2 = V(4, 0, 0), Middle3 = V(2, 0, 0), Ring1 = V(8, -6, 0), Ring2 = V(4, 0, 0), Ring3 = V(2, 0, 0), Thumb1 = V(0, 15, 0), Thumb2 = V(0, 0, 0), Thumb3 = V(0, 0, 0) },
	massage_knead = { Wrist = V(-8, 0, 0), Palm = V(0, 0, 8), Index1 = V(-50, 0, 0), Index2 = V(-40, 0, 0), Index3 = V(-20, 0, 0), Middle1 = V(-55, 0, 0), Middle2 = V(-42, 0, 0), Middle3 = V(-22, 0, 0), Ring1 = V(-58, 0, 0), Ring2 = V(-45, 0, 0), Ring3 = V(-24, 0, 0), Thumb1 = V(0, -6, 25), Thumb2 = V(0, -6, 19), Thumb3 = V(0, -8, 5) },
	apply_cream = { Wrist = V(-16, 0, 0), Index1 = V(-6, -4, 0), Index2 = V(-4, 0, 0), Index3 = V(0, 0, 0), Middle1 = V(-6, 3, 0), Middle2 = V(-4, 0, 0), Middle3 = V(0, 0, 0), Ring1 = V(-85, 0, 0), Ring2 = V(-95, 0, 0), Ring3 = V(-60, 0, 0), Thumb1 = V(0, -28, 45), Thumb2 = V(0, -22, 35), Thumb3 = V(0, -10, 25) },
	-- cupped round a head; client/Grip replaces the fingers with ones closed on the shape under them (hand.grip.fingers)
	grip_head = { Index1 = V(-14, 0, 0), Index2 = V(-10, 0, 0), Index3 = V(-8, 0, 0), Middle1 = V(-14, 0, 0), Middle2 = V(-10, 0, 0), Middle3 = V(-8, 0, 0), Ring1 = V(-14, 0, 0), Ring2 = V(-10, 0, 0), Ring3 = V(-8, 0, 0), Thumb1 = V(0, 0, 15), Thumb2 = V(0, 0, 8), Thumb3 = V(0, 0, 5) },
	slap_follow_through = { Wrist = V(28, -18, 0), Palm = V(0, 0, -8), Index1 = V(18, 10, 0), Index2 = V(10, 0, 0), Index3 = V(6, 0, 0), Middle1 = V(14, 0, 0), Middle2 = V(8, 0, 0), Middle3 = V(4, 0, 0), Ring1 = V(10, -10, 0), Ring2 = V(6, 0, 0), Ring3 = V(3, 0, 0), Thumb1 = V(0, 28, -10), Thumb2 = V(0, 10, 0), Thumb3 = V(0, 6, 0) },
}
Hands.POSES.swat = Hands.POSES.massage_flat -- flat stiff palm while swinging fast
Hands.POSE_NAMES = {
	"rest_open", "hover", "point", "pinch", "grip_clippers", "grip_scissors", "grip_suction_wand",
	"hold_glass", "massage_flat", "massage_knead", "apply_cream", "slap_follow_through", "swat", "grip_head",
}
for _, g in Gestures.LIST do -- (their place in the list goes over the net: new names at the end)
	Hands.POSES["sign_" .. g.id] = g.pose
	table.insert(Hands.POSE_NAMES, "sign_" .. g.id)
end
-- Append grip poses in wire order so the gestures retain their existing indices.
table.insert(Hands.POSE_NAMES, "grip_brush")
table.insert(Hands.POSE_NAMES, "grip_motor")
table.insert(Hands.POSE_NAMES, "grip_post")
table.insert(Hands.POSE_NAMES, "grip_bottle")
local POSE_INDEX = {}
for i, n in Hands.POSE_NAMES do
	POSE_INDEX[n] = i
end

-- Attachments from rig.json assets.hand_R.attachments (asset space; bone rest frames are identity).
local ATTACH = {
	Grip = { "Palm", V(0, -0.25, -0.42) },
	PalmContact = { "Palm", V(0, -0.16, -0.3) },
	IndexTip = { "Index3", V(-0.2435, 0.02, -0.9187) },
	MiddleTip = { "Middle3", V(0, 0.02, -0.98) },
	ThumbTip = { "Thumb3", V(-0.53, -0.06, -0.58) },
}

-- rig.json hand_R bones (heads), used when HandData/MeshBuilder are unavailable.
local RIG_BONES = {
	{ "Forearm", nil, V(0, 0, 0.22) }, { "Wrist", "Forearm", V(0, 0, 0) }, { "Palm", "Wrist", V(0, 0, -0.12) },
	{ "Thumb1", "Palm", V(-0.2, -0.05, -0.15) }, { "Thumb2", "Thumb1", V(-0.38, -0.06, -0.32) }, { "Thumb3", "Thumb2", V(-0.47, -0.06, -0.46) },
	{ "Index1", "Palm", V(-0.21, 0.02, -0.5) }, { "Index2", "Index1", V(-0.2244, 0.02, -0.6794) }, { "Index3", "Index2", V(-0.2347, 0.02, -0.809) },
	{ "Middle1", "Palm", V(0, 0.02, -0.53) }, { "Middle2", "Middle1", V(0, 0.02, -0.72) }, { "Middle3", "Middle2", V(0, 0.02, -0.86) },
	{ "Ring1", "Palm", V(0.21, 0.02, -0.5) }, { "Ring2", "Ring1", V(0.2236, 0.02, -0.6695) }, { "Ring3", "Ring2", V(0.2331, 0.02, -0.7891) },
}
local TIPS = { Thumb3 = V(-0.53, -0.06, -0.58), Index3 = V(-0.2435, 0.02, -0.9187), Middle3 = V(0, 0.02, -0.98), Ring3 = V(0.2411, 0.02, -0.8888) }

local function fallbackDecoded()
	local bones = {}
	for _, b in RIG_BONES do
		table.insert(bones, { name = b[1], parent = b[2], position = b[3] })
	end
	return { bones = bones }
end

local MeshBuilder, decodedRight
do
	local ok, err = pcall(function()
		local MeshData = require(Shared:WaitForChild("MeshData", 10))
		local data = require(Shared:WaitForChild("meshes", 10):WaitForChild("HandData", 10))
		decodedRight = MeshData.decode(data)
		MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder", 10))
	end)
	if not ok then
		warn("[Hands] using fallback hands:", err)
	end
end

local function mx(p: Vector3)
	return Vector3.new(-p.X, p.Y, p.Z)
end

-- Mirror decoded mesh data across X for the left hand (new tables, never mutate the decode cache).
local function mirrorDecoded(d)
	local m = { uvs = d.uvs, colors = d.colors, skin = d.skin, tags = d.tags }
	if d.positions then
		m.positions = table.create(#d.positions)
		for i, p in d.positions do
			m.positions[i] = mx(p)
		end
	end
	if d.normals then
		m.normals = table.create(#d.normals)
		for i, n in d.normals do
			m.normals[i] = mx(n)
		end
	end
	if d.tris then
		m.tris = table.create(#d.tris)
		for i, t in d.tris do
			m.tris[i] = { t[1], t[3], t[2] } -- mirroring flips winding
		end
	end
	m.bones = {}
	for i, b in d.bones do
		m.bones[i] = { name = b.name, parent = b.parent, position = mx(b.position) }
	end
	return m
end

Hands.mirror = mirrorDecoded -- (Jewelry)

local FALLBACK = fallbackDecoded()
decodedRight = decodedRight or FALLBACK
local decodedLeft = mirrorDecoded(decodedRight)

-- Bone springs from design/ANIMATION.md: {Hz, zeta, steady Hz, steady zeta}. Fingers by segment 1-3.
local BONE_SPRING = { Forearm = { 1, 1, 1, 1 }, Wrist = { 4, 0.35, 6, 0.6 }, Palm = { 9, 0.4, 10, 0.6 } }
local SEG_SPRING = { { 6, 0.35, 8, 0.5 }, { 7, 0.3, 9, 0.5 }, { 8, 0.3, 10, 0.5 } }

-- Precompute per bone: local offset from its parent, display direction and length.
local function analyse(decoded, left)
	local rig = { bones = {}, byName = {}, left = left }
	local byName, firstChild = {}, {}
	for _, b in decoded.bones do
		byName[b.name] = b
		if b.parent and not firstChild[b.parent] then
			firstChild[b.parent] = b
		end
	end
	for _, b in decoded.bones do
		local parent = b.parent and byName[b.parent]
		local tail = if TIPS[b.name] then (if left then mx(TIPS[b.name]) else TIPS[b.name]) elseif firstChild[b.name] then firstChild[b.name].position else nil
		local dir = if tail then tail - b.position else Vector3.new(0, 0, -0.1)
		local bname: string = tostring(b.name)
		local kind = string.match(bname, "^(%a+)%d$") -- Thumb/Index/Middle/Ring
		local spring = BONE_SPRING[bname] or SEG_SPRING[tonumber(string.sub(bname, -1)) or 1] or SEG_SPRING[1]
		local w, ws = 2 * math.pi * spring[1], 2 * math.pi * spring[3]
		local info = {
			name = b.name,
			parent = if parent then b.parent else nil,
			pos = b.position,
			offset = b.position - (if parent then parent.position else Vector3.zero),
			dir = if dir.Magnitude > 1e-4 then dir.Unit else Vector3.new(0, 0, -1),
			len = dir.Magnitude,
			root = parent == nil,
			kind = kind,
			k = w * w, c = 2 * spring[2] * w, -- normal
			ks = ws * ws, cs = 2 * spring[4] * ws, -- steady hands
		}
		table.insert(rig.bones, info)
		rig.byName[b.name] = info
	end
	rig.fk = {} -- [pose] = {[bone] = CFrame in hand-root space}, goal pose without flop (for aiming)
	rig.attach = {}
	for name, a in ATTACH do
		local bone = rig.byName[a[1]]
		local p = if left then mx(a[2]) else a[2]
		rig.attach[name] = { bone = a[1], offset = p - (if bone then bone.pos else Vector3.zero) }
	end
	return rig
end

local RIG_R = analyse(decodedRight, false)
local RIG_L = analyse(decodedLeft, true)

local folder = Instance.new("Folder")
folder.Name = "SalonHands"
folder.Parent = workspace

-- a striped shirt in no colour a skin or a glove has: short, pink and round-ended it looked like anything but an arm
local SLEEVE, CREAM = Color3.fromRGB(38, 132, 170), Color3.fromRGB(255, 246, 226)
local GLOVE = Color3.fromRGB(250, 250, 255)

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	return p
end

-- One link of a sleeve, a bulging barrel along X in a 1-stud box: a row of them is cloth with a soft fold at every stripe. One
-- frozen mesh for every arm (no editable budget); without it the links are cylinders.
function Hands.linkMesh()
	local d = { positions = {}, normals = {}, uvs = {}, colors = {}, tris = {}, tags = {}, bones = {} }
	local PROFILE, SIDES = { { -0.5, 0.36 }, { -0.44, 0.44 }, { -0.25, 0.485 }, { 0, 0.5 }, { 0.25, 0.485 }, { 0.44, 0.44 }, { 0.5, 0.36 } }, 16
	for r, ring in PROFILE do
		local before, after = PROFILE[math.max(r - 1, 1)], PROFILE[math.min(r + 1, #PROFILE)]
		local slope = (before[2] - after[2]) / (after[1] - before[1])
		for i = 0, SIDES - 1 do
			local a = i / SIDES * 2 * math.pi
			local out = Vector3.new(0, math.cos(a), math.sin(a))
			table.insert(d.positions, Vector3.new(ring[1], 0, 0) + out * ring[2])
			table.insert(d.normals, (out + Vector3.new(slope, 0, 0)).Unit)
			table.insert(d.uvs, Vector2.zero)
			table.insert(d.colors, Color3.new(1, 1, 1))
			table.insert(d.tags, "sleeve")
			if r > 1 then
				local v, w = (r - 1) * SIDES + i + 1, (r - 1) * SIDES + (i + 1) % SIDES + 1
				table.insert(d.tris, { v - SIDES, w - SIDES, v })
				table.insert(d.tris, { v, w - SIDES, w })
			end
		end
	end
	return d
end
local linkPart: BasePart? = nil
do
	local built = MeshBuilder and MeshBuilder.build(Hands.linkMesh(), { name = "Sleeve", rigid = true, static = true })
	if built and not built.mesh then
		linkPart = built.part
		built.part.CanQuery, built.part.CanTouch = false, false
	elseif built then -- not frozen: it would hold memory the customers need
		built.part:Destroy()
		built.mesh:Destroy()
	end
end

local D2R = math.pi / 180
local ZERO = Vector3.zero

-- Pose angle for a bone in radians, mirrored for the left hand: (x, y, z) -> (x, -y, -z)
local function poseAngles(pose, bone, left)
	local v = pose[bone]
	if not v then
		return ZERO
	end
	v *= D2R
	return if left then Vector3.new(v.X, -v.Y, -v.Z) else v
end

----------------------------------------------------------------------------------------------------
-- Simulation constants. Fixed step: every spring below has w*STEP <= 0.47 and c*STEP <= 0.75, well inside
-- the semi-implicit Euler stability limit (w*dt < 2), and the result is identical at 20 fps (6 steps per
-- frame) and 144 fps (0-1 steps per frame, interpolated).
local STEP = 1 / 120
local MAX_STEPS = 15 -- below ~8 fps the hands run in slow motion instead of spiralling
local IDENT = CFrame.identity
local ROOT = { -- cuff spring {Hz, zeta}. The steered point must be crisp; the floppiness lives in wrist/fingers.
	loose = { 5, 0.5 }, -- bare hand far from work: 16% overshoot, comic
	firm = { 7, 0.7 }, -- holding a tool or working near the face: 4.6% overshoot, 32 ms lag (gamefeel.md 3.0.4)
	steady = { 8, 0.9 }, -- accessibility
}
for _, s in ROOT do
	local w = 2 * math.pi * s[1]
	s.k, s.c = w * w, 2 * s[2] * w
	s.kr, s.cr = s.k * 0.7, s.c * 0.85 -- rotation a bit lazier than position
end
local FLOP_SPEED = 12 -- swinging faster than this goes limp at the wrist for 0.3 s (ANIMATION.md slap)
local FLOP_K, FLOP_C = (2 * math.pi * 2.5) ^ 2, 2 * 0.3 * 2 * math.pi * 2.5
local LAG, LAG_MAX = 2.5, 500 -- fingers trail the cuff's acceleration (rad/s^2 per stud/s^2)
local CALM_SPEED = 11 -- after a swap/turn/teleport the hand glides
local NEAR_Z, EYE_R = 1.0, 1.25 -- the wrist never comes closer to the eye than this
-- A resting cursor gets a resting hand: target slower than this (studs/s) eases damping up to 2x and drops finger lag.
local REST_SPEED, BOUNCE_SPEED = 0.8, 3
local PROBES = { ZERO, Vector3.new(0, -0.1, -0.45) } -- wrist and mid-palm keep out of the head sphere

local obstacle: Vector3?, obstacleR = nil, 0.72
local customerAt
local KEEP_IN = 4 -- studs/s: how fast a hand that stops working is eased out to its own distance (h.keep)
local stopUntil = 0

-- Hitstop: hands (local and remote) run at 5% speed for ms, then ease back over 40 ms. Input and camera keep
-- real time, so nothing the player does is dropped. Use 25-90 ms (gamefeel.md 1.2).
function Hands.hitstop(ms: number)
	stopUntil = math.max(stopUntil, os.clock() + ms / 1000)
end

local function timeScale(): number
	local r = stopUntil - os.clock()
	return if r > 0 then 0.05 elseif r > -0.04 then 0.05 + 0.95 * (-r / 0.04) else 1
end

-- Body frame the local hands live in. Remote hands live in world space.
local function carrier(h): CFrame
	return if h.remote then IDENT else CameraRig.eyeCFrame()
end

function Hands.new(left: boolean, sleeveColor: Color3?)
	local rig = if left then RIG_L else RIG_R
	local decoded = if left then decodedLeft else decodedRight
	local h = {
		left = left,
		rig = rig,
		remote = false,
		-- simulation state, in the carrier frame
		p = ZERO, v = ZERO, pp = ZERO, -- cuff position, velocity, previous step
		q = IDENT, w = ZERO, pq = IDENT, -- cuff rotation, angular velocity, previous step
		tp = ZERO, tq = IDENT, -- target
		accS = ZERO, -- smoothed acceleration
		still = 0, settle = 0, -- how long the target has rested
		clock = 0, t = 0, flopUntil = 0, calmUntil = 0, firm = 0,
		-- world-space outputs read by the rest of the client
		cf = CFrame.new(),
		target = CFrame.new(),
		vel = Vector3.zero, -- relative to the stylist's body; at an impact, the speed going in
		acc = Vector3.zero,
		shoulder = Vector3.zero,
		pose = "rest_open",
		ang = {}, -- [bone] = Vector3 radians
		angVel = {},
		angPrev = {},
		boneWorld = {},
		tool = nil,
		toolGrip = CFrame.new(),
		toolTilt = Vector3.zero,
		toolTiltVel = Vector3.zero,
		sway = ZERO, swayVel = ZERO, -- the elbow swings after the glove
		keep = 0, out = 0, -- studs from the middle of the head it stays while it has no business there, and as eased
		idle = 0, -- 0..1, eased: it does nothing (keep > 0), so its arm keeps out of the picture
		jitter = 0,
		squeeze = 0,
		initialized = false,
	}
	for _, info in rig.bones do
		local a = poseAngles(Hands.POSES.rest_open, info.name, left)
		h.ang[info.name], h.angPrev[info.name], h.angVel[info.name] = a, a, Vector3.zero
	end
	h.model = Instance.new("Model")
	h.model.Name = if left then "LeftHand" else "RightHand"
	h.model.Parent = folder

	if MeshBuilder and decoded.positions then
		local ok, res = pcall(MeshBuilder.build, decoded, { name = h.model.Name .. "Mesh" })
		if ok and res then
			h.mesh = res
			res.part.CanQuery = false
			res.part.CanTouch = false
			res.part.CanCollide = false
			res.part.Parent = h.model
		elseif not ok then
			warn("[Hands] MeshBuilder failed:", res)
		end
	end
	if not h.mesh then
		-- parts glove: palm ball + a capsule per finger segment, posed by the same FK
		h.parts = {}
		h.palmPart = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.62, 0.36, 0.62), Color = GLOVE, Parent = h.model })
		for _, info in rig.bones do
			if string.match(info.name, "%d$") and info.len > 0.01 then
				h.parts[info.name] = part({
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(info.len + 0.12, 0.17, 0.17),
					Color = GLOVE,
					Parent = h.model,
				})
			end
		end
	end
	h.sleeve, h.links = sleeveColor or SLEEVE, {}
	return h
end

-- See-through glove and sleeve (local only): a fist on a fine tool hid the lips, teeth and lashes it was working on.
function Hands.setGhost(h, alpha: number)
	if h.ghost == alpha then
		return
	end
	h.ghost = alpha
	for _, p in h.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = alpha
		end
	end
end

local function fade(a: number, alpha: number, dt: number): number
	a += (alpha - a) * math.min(1, dt * 9)
	return if math.abs(alpha - a) < 0.02 then alpha else a
end

-- Eased version, call every frame: the glove fades instead of blinking as strokes start and stop.
function Hands.fadeGhost(h, alpha: number, dt: number, popping: boolean?)
	if popping then
		alpha = math.min(alpha, 0.32) -- even a close-up should show the fingers doing the squeeze
	end
	Hands.setGhost(h, fade(h.ghost or 0, alpha, dt))
end

-- The same for what it holds. (A tool that is put down or handed over is solid again: attachTool.)
local function setToolGhost(h, alpha: number)
	if h.tool and (h.toolGhost or 0) ~= alpha then
		h.toolGhost = alpha
		for _, p in h.tool:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = alpha
			end
		end
	end
end
function Hands.fadeTool(h, alpha: number, dt: number)
	local a = h.toolGhost or 0
	a += (alpha - a) * math.min(1, dt * 9)
	setToolGhost(h, if math.abs(alpha - a) < 0.02 then alpha else a)
end

-- Off screen (title, cover, time card): the glove and what it holds wait outside the workspace.
function Hands.show(h, on: boolean)
	h.model.Parent = if on then folder else ReplicatedStorage
	local away = h.toolAway
	h.toolAway = nil
	if away and away.model.Parent == ReplicatedStorage then
		away.model.Parent = away.home
	end
	if not on and h.tool then
		h.toolAway = { model = h.tool, home = h.tool.Parent }
		h.tool.Parent = ReplicatedStorage
	end
end

-- A short glow on a glove: this is the one you are working with now.
function Hands.flash(h)
	local old = h.model:FindFirstChildOfClass("Highlight")
	if old then
		old:Destroy()
	end
	local glow = Instance.new("Highlight")
	glow.FillColor, glow.OutlineColor, glow.FillTransparency = Color3.fromRGB(255, 122, 89), Color3.new(1, 1, 1), 0.4
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = h.model
	local fade = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	game:GetService("TweenService"):Create(glow, fade, { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	task.delay(0.8, glow.Destroy, glow)
end

function Hands.destroy(h)
	if h.tool and h.toolOwned then
		h.tool:Destroy()
	end
	h.model:Destroy()
	if h.mesh and h.mesh.mesh then
		h.mesh.mesh:Destroy() -- the EditableMesh is not a descendant of the model
	end
end

function Hands.setTarget(h, cf: CFrame, shoulder: Vector3)
	h.target = cf
	h.shoulder = shoulder
	local l = carrier(h):ToObjectSpace(cf)
	h.tp, h.tq = l.Position, l.Rotation
	if not h.initialized then
		h.initialized = true
		h.p, h.pp, h.v = h.tp, h.tp, ZERO
		h.q, h.pq, h.w = h.tq, h.tq, ZERO
		h.cf = cf
	end
end

function Hands.setPose(h, name: string)
	if Hands.POSES[name] then
		h.pose = name
	end
end

-- Kick the hand (slap recoil, tool kick). World-space velocity.
function Hands.impulse(h, v: Vector3)
	h.v += carrier(h):VectorToObjectSpace(v)
end

-- The hand travels on its own for a moment (hand swap, touch tap, chair spin): glide, never slap.
-- Ends early once the hand arrives.
function Hands.calm(h, seconds: number?)
	h.calmUntil = math.max(h.calmUntil, os.clock() + (seconds or 0.6))
end

-- Keep the wrist and palm out of a sphere (the customer's head). nil clears it.
function Hands.setObstacle(center: Vector3?, radius: number?, seatedView)
	obstacle, obstacleR = center, radius or obstacleR
	customerAt = seatedView
end

function Hands.towelOffset(h, cf: CFrame): Vector3
	local view = customerAt and customerAt(if h.remote then h.chair else CameraRig.chair())
	return if view then ToolDefs.clearTowel(cf, view) else ZERO
end

function Hands.attachTool(h, model: Model?, grip: CFrame?, owned: boolean?)
	setToolGhost(h, 0)
	if h.tool and h.toolOwned and h.tool ~= model then
		h.tool:Destroy()
	end
	h.tool = model
	h.toolOwned = owned
	h.toolGrip = grip or CFrame.new()
	h.toolTilt = Vector3.zero
	h.toolTiltVel = Vector3.zero
	-- the tool hops from where it lies into the glove instead of teleporting
	local from = if model and not h.remote then model:GetPivot() else nil
	h.toolFly = if from and (from.Position - h.cf.Position).Magnitude < 12 then { from = from, t = 0 } else nil
end

local function mirrorCF(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end
Hands.mirrorCF = mirrorCF

local function attachCF(h, name, bones, root): CFrame
	local a = h.rig.attach[name]
	local w = bones[a.bone] or root
	return w * CFrame.new(a.offset)
end

-- World frame of a rig attachment ("Grip", "PalmContact", "IndexTip", "MiddleTip", "ThumbTip").
function Hands.attachment(h, name: string): Vector3
	return attachCF(h, name, h.boneWorld, h.cf).Position
end

local function toolGrip(h)
	return if h.left then mirrorCF(h.toolGrip) else h.toolGrip
end

-- Grip frame (Palm bone): tools are authored for the right hand and mirrored for the left.
function Hands.gripCFrame(h): CFrame
	return attachCF(h, "Grip", h.boneWorld, h.cf) * toolGrip(h)
end

function Hands.toolCFrame(h): CFrame
	-- The brush's narrow shaft must stay in the fingers while the wrist flops.
	local tilt = if h.pose == "grip_brush" then ZERO else h.toolTilt
	local jit = if h.tool and h.tool.Name == "towel" then 0 else h.jitter
	local j = if jit > 0
		then CFrame.new((math.random() - 0.5) * jit, (math.random() - 0.5) * jit, (math.random() - 0.5) * jit)
		else CFrame.new()
	return Hands.gripCFrame(h) * j * CFrame.Angles(tilt.X, tilt.Y, tilt.Z)
end

function Hands.palmPosition(h): Vector3
	return Hands.attachment(h, "PalmContact")
end

-- Working point in hand-root space for the *goal* pose (no flop, tilt or jitter): aim with this, so the
-- floppy wrist cannot feed back into its own target. attach = "IndexTip"/"PalmContact"/...; with toolTip
-- (a point in the tool's frame, Tools def.tip) it is the held tool's tip.
function Hands.workOffset(h, attach: string?, toolTip: Vector3?): Vector3
	local rig = h.rig
	local bones = rig.fk[h.pose]
	if not bones then
		bones = {}
		local pose = Hands.POSES[h.pose] or Hands.POSES.rest_open
		for _, info in rig.bones do
			local a = poseAngles(pose, info.name, h.left)
			local transform = if info.root then IDENT else CFrame.Angles(a.X, a.Y, a.Z)
			bones[info.name] = (if info.parent then bones[info.parent] else IDENT) * CFrame.new(info.offset) * transform
		end
		rig.fk[h.pose] = bones
	end
	if toolTip then
		return (attachCF(h, "Grip", bones, IDENT) * toolGrip(h) * CFrame.new(toolTip)).Position
	end
	return attachCF(h, attach or "IndexTip", bones, IDENT).Position
end

-- The goal rotation that points the held tool along dir (from its grip to its tip), back of the hand toward up.
function Hands.pointing(h, toolTip: Vector3, dir: Vector3, up: Vector3): CFrame
	local axis = Hands.workOffset(h, nil, toolTip) - Hands.workOffset(h, nil, Vector3.zero)
	return CFrame.lookAlong(Vector3.zero, dir, up) * CFrame.lookAlong(Vector3.zero, axis.Unit, Vector3.yAxis):Inverse()
end

-- The goal rotation that lays the held tool along the skin, its nose `dip` radians into it and its top away from it, whatever way
-- it sits in the fist. fwd = the way it cuts, n = out of the skin.
function Hands.along(h, fwd: Vector3, n: Vector3, dip: number): CFrame
	local root = Hands.workOffset(h, nil, Vector3.zero)
	local held = CFrame.lookAlong(Vector3.zero, Hands.workOffset(h, nil, -Vector3.zAxis) - root, Hands.workOffset(h, nil, Vector3.yAxis) - root)
	return CFrame.lookAlong(Vector3.zero, fwd.Unit * math.cos(dip) - n * math.sin(dip), n) * held:Inverse()
end

-- What is held like a pistol points where the arm does and stays upright. n = out of the skin, for a bottle: where the
-- arm only grazes that skin the nozzle turns to face it (down, on top of a head), or its bottom and the fist would be in there.
function Hands.level(reach: Vector3, n: Vector3?): CFrame
	local dir = reach.Unit
	if n then
		n = Vector3.new(n.X, math.max(n.Y, 0), n.Z) -- (never up under a chin: the bottle would lie back into the neck)
		local turn = math.clamp((0.95 * n.Magnitude + dir:Dot(n)) * 2, 0, 0.9)
		dir = dir * (1 - turn) - n * turn
	end
	return CFrame.lookAlong(Vector3.zero, dir, Vector3.yAxis)
end

-- One fixed step. Returns the velocity going into an obstacle if the hand hit one.
local function simulate(h, steady: boolean?, calm: boolean, obsC: Vector3?)
	h.out = math.min(h.keep, h.out + KEEP_IN * STEP)
	local radius = math.max(obstacleR, h.out)
	h.t += STEP
	-- blend loose -> firm in 80 ms, back in 250 ms
	local wantFirm = h.tool ~= nil or (h.pose ~= "rest_open" and h.pose ~= "swat")
	h.firm += ((if wantFirm then 1 else 0) - h.firm) * (if wantFirm then STEP / 0.08 else STEP / 0.25)
	local s = ROOT.steady
	if not steady then
		local a, b, f = ROOT.loose, ROOT.firm, h.firm
		s = { k = a.k + (b.k - a.k) * f, c = a.c + (b.c - a.c) * f, kr = a.kr + (b.kr - a.kr) * f, cr = a.cr + (b.cr - a.cr) * f }
	end
	local v = h.v + ((h.tp - h.p) * s.k - h.v * math.min(s.c * (1 + h.settle), 90)) * STEP
	if calm and v.Magnitude > CALM_SPEED then
		v = v.Unit * CALM_SPEED
	end
	local p = h.p + v * STEP

	local axis, angle = (h.tq * h.q:Inverse()):ToAxisAngle()
	if angle > math.pi then
		angle -= 2 * math.pi
	end
	local w = h.w + (axis * angle * s.kr - h.w * math.min(s.cr * (1 + h.settle), 90)) * STEP
	local q = h.q
	local wm = w.Magnitude
	if wm > 1e-5 then
		q = (CFrame.fromAxisAngle(w / wm, wm * STEP) * q):Orthonormalize()
	end

	-- never into the camera: outside a small sphere around the eye, and in front of it near the view axis
	-- (off to the side, e.g. still resting on the head after a turn, it may sit level with the eye)
	if not h.remote then
		if p.Z > -NEAR_Z and math.max(math.abs(p.X), math.abs(p.Y)) < 1.5 then
			p = Vector3.new(p.X, p.Y, -NEAR_Z)
			v = Vector3.new(v.X, v.Y, math.min(v.Z, 0))
		end
		local d = p.Magnitude
		if d < EYE_R then
			local n = p / d
			p = n * EYE_R
			v -= n * math.min(v:Dot(n), 0)
		end
	end
	-- never through the head: push out, bounce a little, remember the speed going in (for Tools' slap check)
	local hitV
	if obsC then
		for _, o in PROBES do
			local d = p + q * o - obsC
			local dist = d.Magnitude
			if dist < radius then
				local n = if dist > 1e-4 then d / dist else Vector3.yAxis
				hitV = hitV or v
				p += n * (radius - dist)
				local into = math.min(v:Dot(n), 0)
				v -= n * into * (if into < -BOUNCE_SPEED then 1.25 else 1) -- a resting touch must not bounce forever
			end
		end
	end

	h.accS += ((v - h.v) / STEP - h.accS) * 0.15
	h.p, h.v, h.q, h.w = p, v, q, w
	if v.Magnitude > FLOP_SPEED then
		h.flopUntil = h.t + 0.3
	end

	-- bones: springs toward the pose, plus the floppy secondary motion
	local pose = (h.grip and h.grip.fingers) or Hands.POSES[h.pose] or Hands.POSES.rest_open
	local lv = q:VectorToObjectSpace(v)
	local la = q:VectorToObjectSpace(h.accS)
	local sec = (if steady then 0.4 else 1) * Hands.floppy
	local limp = (not steady or Hands.floppy > 1) and h.t < h.flopUntil -- (steady is how most people play: it must show there too)
	local left = h.left
	local lag = Vector3.new(
		math.clamp(-la.Y * LAG, -LAG_MAX, LAG_MAX),
		math.clamp(la.X * LAG * 0.6, -LAG_MAX, LAG_MAX),
		0
	) * sec * (1 - h.settle)
	for _, info in h.rig.bones do
		if info.root then
			continue
		end
		local name = info.name
		local goal = poseAngles(pose, name, left)
		local k, c = if steady then info.ks else info.k, if steady then info.cs else info.c
		local force = ZERO
		if name == "Wrist" then
			-- lags behind motion: flops up when pushed down, rolls when swiped sideways
			goal += Vector3.new(math.clamp(-lv.Y * 0.035, -0.7, 0.7), math.clamp(lv.X * 0.035, -0.6, 0.6), 0) * sec
			if limp then
				k, c = FLOP_K, FLOP_C
			end
		elseif info.kind then
			force = lag
			if info.kind == "Thumb" then
				goal += Vector3.new(0, 0, h.squeeze * 0.35 * (if left then -1 else 1))
			elseif info.kind == "Index" then
				goal += Vector3.new(-h.squeeze * 0.3, 0, 0)
			end
		end
		local a, av = h.ang[name], h.angVel[name]
		h.angPrev[name] = a
		if not limp or steady then
			c = math.min(c * (1 + h.settle), 90) -- 90 * STEP = 0.75, the stability margin above
		end
		av += ((goal - a) * k - av * c + force) * STEP
		h.ang[name], h.angVel[name] = a + av * STEP, av
	end

	-- the sleeve trails the hand on a loose spring: 2.2 Hz, zeta 0.28
	h.swayVel += ((v * -0.06 * Hands.floppy - h.sway) * 191 - h.swayVel * 7.7) * STEP
	h.sway += h.swayVel * STEP
	if h.sway.Magnitude > 0.8 * Hands.floppy then
		h.sway = h.sway.Unit * 0.8 * Hands.floppy
	end

	-- held tool lags and tilts against the hand's motion
	if h.tool then
		local goal = Vector3.new(math.clamp(lv.Z * 0.03, -0.5, 0.5), 0, math.clamp(-lv.X * 0.04, -0.5, 0.5))
		h.toolTiltVel += ((goal - h.toolTilt) * 160 - h.toolTiltVel * 9 * (1 + h.settle)) * STEP
		h.toolTilt += h.toolTiltVel * STEP
	end
	return hitV
end

local ARM_SEG = 2.5 -- a partner's upper arm = forearm; beyond 2 * ARM_SEG the rubber just stretches
local PITCH, LINKS = 0.42, 24 -- studs a stripe, and how many an arm has at most
local HIPS = 2.6 -- studs from the middle of a customer's head down to the seat
local cfs = {}

local BENCH_Y = Config.CHAIRS[1].Y + Config.BENCH_TOP
local function drawArm(h, C: CFrame)
	local wrist, back = h.cf * Vector3.new(0, 0.02, 0.2), -h.cf.LookVector
	local sway = C:VectorToWorldSpace(h.sway)
	local a, b, c, d
	if h.remote then
		if not h.watched then -- a spectator sees a ghost head and two gloves, no arms
			a, b, c, d = ArmPath.hanging(wrist, back, h.shoulder, ARM_SEG, sway)
		end
	else
		local camera = workspace.CurrentCamera
		local size = camera.ViewportSize
		a, b, c, d = ArmPath.offScreen(camera.CFrame, math.rad(camera.FieldOfView), size.X / math.max(size.Y, 1), if h.left then -1 else 1, wrist, back, h.overhead or 0, obstacle, sway, h.idle)
	end
	local n, pitch = 0, PITCH
	if a then
		n, pitch = ArmPath.links(a, b, c, d, PITCH, LINKS, cfs)
	end
	local view = if obstacle and (not h.remote or h.chair == CameraRig.chair()) then workspace.CurrentCamera.CFrame else nil
	local head = if view then view:PointToObjectSpace(obstacle) else nil
	local low = if view then view:PointToObjectSpace(obstacle - Vector3.new(0, HIPS * h.idle, 0)) else nil
	for i = 1, math.max(n, #h.links) do
		local p = h.links[i]
		if not p then
			p = if linkPart then linkPart:Clone() else part({ Shape = Enum.PartType.Cylinder })
			p.CastShadow = false -- (the lamp is behind you: an arm's shadow would cross the face you work on)
			p.Color = if i % 2 == 0 then h.sleeve:Lerp(CREAM, 0.45) else h.sleeve
			p.LocalTransparencyModifier = h.ghost or 0
			p.Parent = h.model
			h.links[i] = p
		end
		local see = if i > n then 1 else 0
		if view and i > 1 and i <= n then
			see = math.max(see, ArmPath.overThem(view:PointToObjectSpace(cfs[i].Position), head, low))
		end
		if p.Transparency ~= see then
			p.Transparency = see
		end
		if i <= n then
			local thick = 0.36 + 0.02 * math.min(i - 1, 6)
			local cf, scale = cfs[i], 1
			if not h.remote and i > 2 then -- keep the cuff at the actual wrist
				cf, scale = ArmPath.clearBench(workspace.CurrentCamera.CFrame.Position, cf, BENCH_Y)
			end
			local size = Vector3.new(pitch * 1.3, thick, thick) * scale
			if p.Size ~= size then
				p.Size = size
			end
			p.CFrame = cf
		end
	end
end

local function drawParts(h)
	local palm = h.boneWorld.Palm or h.cf
	h.palmPart.CFrame = palm * CFrame.new(0, -0.02, -0.2)
	for name, p in h.parts do
		local info = h.rig.byName[name]
		local wcf = h.boneWorld[name]
		local mid = wcf * (info.dir * info.len * 0.5)
		local tip = wcf * (info.dir * info.len)
		p.CFrame = CFrame.lookAt(mid, tip) * CFrame.Angles(0, math.pi / 2, 0)
	end
end

-- The copy shares the glove's painted mesh, but has its own bones and no sleeve or springs.
function Hands.preview(h, pose, at: CFrame, world: WorldModel)
	local function copy(p)
		local twin = p:Clone()
		twin.LocalTransparencyModifier = 0
		twin.Parent = world
		return twin
	end
	if h.mesh then
		local glove = copy(h.mesh.part)
		glove:PivotTo(at)
		for _, bone in glove:GetDescendants() do
			if bone:IsA("Bone") then
				local a = poseAngles(pose, bone.Name, h.left)
				bone.Transform = CFrame.Angles(a.X, a.Y, a.Z)
			end
		end
	else
		local parts, bones = {}, {}
		for _, info in h.rig.bones do
			local a = poseAngles(pose, info.name, h.left)
			bones[info.name] = (bones[info.parent] or at) * CFrame.new(info.offset) * CFrame.Angles(a.X, a.Y, a.Z)
			if h.parts[info.name] then
				parts[info.name] = copy(h.parts[info.name])
			end
		end
		drawParts({ rig = h.rig, palmPart = copy(h.palmPart), parts = parts, boneWorld = bones })
	end
end

local function render(h, C: CFrame, alpha: number, dt: number)
	h.cf = C * CFrame.new(h.pp:Lerp(h.p, alpha)) * h.pq:Lerp(h.q, alpha)
	h.target = C * CFrame.new(h.tp) * h.tq
	local rig = h.rig
	for _, info in rig.bones do
		local name = info.name
		local transform = IDENT
		if not info.root then
			local a = h.angPrev[name]:Lerp(h.ang[name], alpha)
			transform = CFrame.Angles(a.X, a.Y, a.Z)
		end
		h.boneWorld[name] = (if info.parent then h.boneWorld[info.parent] else h.cf) * CFrame.new(info.offset) * transform
		local bone = h.mesh and h.mesh.bones and h.mesh.bones[name]
		if bone then
			bone.Transform = transform
		end
	end

	-- Resolve the whole grip after the spring integration, before drawing
	-- either mesh. No correction feeds back into the next aiming target.
	if h.tool and h.tool.Name == "towel" and not h.toolFly then
		local push = Hands.towelOffset(h, Hands.toolCFrame(h))
		h.cf += push
		for name, bone in h.boneWorld do
			h.boneWorld[name] = bone + push
		end
	end
	if h.mesh then
		h.mesh.pivot(h.cf)
	else
		drawParts(h)
	end

	h.idle += ((if h.keep > 0 then 1 else 0) - h.idle) * math.min(1, dt * 8)
	drawArm(h, C)

	if h.tool then
		local goal = Hands.toolCFrame(h)
		local fly = h.toolFly
		if fly then
			fly.t += dt / 0.16
			if fly.t >= 1 then
				h.toolFly = nil
			else
				goal = fly.from:Lerp(goal, 1 - (1 - fly.t) ^ 3)
			end
			if h.tool.Name == "towel" then
				goal += Hands.towelOffset(h, goal)
			end
		end
		h.tool:PivotTo(goal)
		ToolDefs.step(h.tool, h.using == true, dt) -- blades, rotors, levers: yours and your partners'
	end
end

-- Land the open palm on the confirmed hit before hitstop. On a touch flick the
-- travelling glove can still be gliding to where the finger started.
local function land(h, strike)
	local n = strike.hit.normal
	local along = strike.v - n * strike.v:Dot(n)
	if along.Magnitude < 0.01 then
		along = n:Cross(if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
	end
	h.pose = "swat"
	local rot = CFrame.lookAlong(ZERO, along.Unit, n)
	local wrist = strike.hit.pos + n * 0.02 - rot:VectorToWorldSpace(Hands.workOffset(h, "PalmContact"))
	Hands.setTarget(h, CFrame.new(wrist) * rot, h.shoulder)
	h.p, h.pp, h.v = h.tp, h.tp, ZERO
	h.q, h.pq, h.w = h.tq, h.tq, ZERO
	h.calmUntil, h.accS = 0, ZERO
	for _, bone in h.rig.bones do
		local a = poseAngles(Hands.POSES.swat, bone.name, h.left)
		h.ang[bone.name], h.angPrev[bone.name], h.angVel[bone.name] = a, a, ZERO
	end
end

-- How floppy arms and wrists are on the salon's event of the day (Shared.SalonEvents, id or nil); what is aimed with stays put.
Hands.floppy = 1
local today = 1
function Hands.event(id: string?)
	local event = SalonEvents.byId(id or "")
	today = event and event.floppyBoost or 1
	Hands.floppy = today
end
-- ...or for one customer (buttered scissors: client/Callers).
function Hands.slip(boost: number?)
	Hands.floppy = math.max(today, boost or 1)
end

-- steady = accessibility mode: stiffer, better damped, less flop
function Hands.step(h, dt: number, steady: boolean?, strike)
	local C = carrier(h)
	local obsC = if obstacle then C:PointToObjectSpace(obstacle) else nil
	local calm = false
	if not h.remote then
		local turning = CameraRig.turning()
		if os.clock() < h.calmUntil and not turning and (h.tp - h.p).Magnitude < 0.25 then
			h.calmUntil = 0 -- arrived
		end
		calm = turning or os.clock() < h.calmUntil
	end
	local speed = (h.tp - (h.lastTp or h.tp)).Magnitude / math.max(dt, 1e-3)
	h.lastTp = h.tp
	h.still = if speed < REST_SPEED then h.still + dt else 0
	h.settle = math.clamp((h.still - 0.1) / 0.25, 0, 1) -- the follow-through after a flick still plays
	h.clock += math.min(dt, 0.25) * timeScale()
	local hitV, n = nil, 0
	while h.clock >= STEP do
		n += 1
		if n > MAX_STEPS then
			h.clock = 0
			break
		end
		h.clock -= STEP
		h.pp, h.pq = h.p, h.q
		local hv = simulate(h, steady, calm, obsC)
		hitV = hitV or hv
	end
	if strike then
		land(h, strike)
		hitV = C:VectorToObjectSpace(strike.v)
	elseif h.grip then -- (Grip) holding a head: once it got there the glove rides it instead of chasing it
		h.glue = math.min(1, h.glue + dt * (if h.remote or h.grip.fringe then 4 else 10))
		h.p, h.q = h.p:Lerp(h.tp, h.glue), h.q:Lerp(h.tq, h.glue)
		if h.glue >= 1 then
			h.pp, h.pq, h.v, h.w, hitV = h.p, h.q, ZERO, ZERO, nil
		end
	end
	render(h, C, h.clock / STEP, dt)
	h.vel = C:VectorToWorldSpace(hitV or h.v)
	h.acc = C:VectorToWorldSpace(h.accS)
end

----------------------------------------------------------------------------------------------------
-- Net buffer. Layout: u8 chair, u8 viewIndex, u8 count, u8 orbit (256ths of a circle), then per hand (21 bytes):
-- f32 x,y,z (target position) | i8 look xyz | i8 up xyz | u8 pose | u8 tool (0 = none) | u8 flags
-- flags: bit0 left hand, bit1 using, bit2 active, bit3 pinching the jelly face, bit4 holding the head, bit5 holding the fringe back (with bit4)
-- and if one is holding the head (a player only ever holds with one hand):
-- i8 tilt xyz (HeadGrip, over TILT_MAX) | i8 grip point from the middle of the head, in its frame (over POINT_MAX studs)
local HEADER, HAND_BYTES, HOLD_BYTES = 4, 21, 6
local TILT_MAX, POINT_MAX = 1.5, 2

local function q(v)
	return math.clamp(math.round(v * 127), -127, 127)
end

function Hands.encode(chair: number, viewIndex: number, orbit: number, list)
	local hold = nil -- entry.hold = {tilt, point}
	for _, e in list do
		hold = hold or e.hold
	end
	local b = buffer.create(HEADER + #list * HAND_BYTES + (if hold then HOLD_BYTES else 0))
	if hold then
		local t, p = hold.tilt / TILT_MAX, hold.point / POINT_MAX
		for i, v in { t.X, t.Y, t.Z, p.X, p.Y, p.Z } do
			buffer.writei8(b, HEADER - 1 + #list * HAND_BYTES + i, q(v))
		end
	end
	buffer.writeu8(b, 0, chair)
	buffer.writeu8(b, 1, viewIndex)
	buffer.writeu8(b, 2, #list)
	buffer.writeu8(b, 3, math.round(orbit / (2 * math.pi) * 256) % 256)
	for i, e in list do
		local o = HEADER + (i - 1) * HAND_BYTES
		local p, look, up = e.cf.Position, e.cf.LookVector, e.cf.UpVector
		buffer.writef32(b, o, p.X)
		buffer.writef32(b, o + 4, p.Y)
		buffer.writef32(b, o + 8, p.Z)
		buffer.writei8(b, o + 12, q(look.X))
		buffer.writei8(b, o + 13, q(look.Y))
		buffer.writei8(b, o + 14, q(look.Z))
		buffer.writei8(b, o + 15, q(up.X))
		buffer.writei8(b, o + 16, q(up.Y))
		buffer.writei8(b, o + 17, q(up.Z))
		buffer.writeu8(b, o + 18, POSE_INDEX[e.pose] or 1)
		buffer.writeu8(b, o + 19, e.tool or 0)
		buffer.writeu8(b, o + 20, (if e.left then 1 else 0) + (if e.using then 2 else 0) + (if e.active then 4 else 0) + (if e.pinch then 8 else 0) + (if e.hold then 16 else 0) + (if e.hold and e.hold.fringe then 32 else 0))
	end
	return b
end

function Hands.decode(b: buffer)
	if typeof(b) ~= "buffer" or buffer.len(b) < HEADER then
		return nil
	end
	local chair, view, count = buffer.readu8(b, 0), buffer.readu8(b, 1), buffer.readu8(b, 2)
	if buffer.len(b) < HEADER + count * HAND_BYTES then
		return nil
	end
	local out = { chair = chair, view = view, orbit = buffer.readu8(b, 3) / 256 * 2 * math.pi, hands = {} }
	local hold, at = nil, HEADER + count * HAND_BYTES
	if buffer.len(b) >= at + HOLD_BYTES then
		local function vec(o: number)
			return Vector3.new(buffer.readi8(b, o), buffer.readi8(b, o + 1), buffer.readi8(b, o + 2)) / 127
		end
		hold = { tilt = vec(at) * TILT_MAX, point = vec(at + 3) * POINT_MAX }
	end
	for i = 1, math.min(count, 2) do
		local o = HEADER + (i - 1) * HAND_BYTES
		local p = Vector3.new(buffer.readf32(b, o), buffer.readf32(b, o + 4), buffer.readf32(b, o + 8))
		local look = Vector3.new(buffer.readi8(b, o + 12), buffer.readi8(b, o + 13), buffer.readi8(b, o + 14)) / 127
		local up = Vector3.new(buffer.readi8(b, o + 15), buffer.readi8(b, o + 16), buffer.readi8(b, o + 17)) / 127
		if p ~= p or p.Magnitude > 1e5 or look.Magnitude < 0.1 or up.Magnitude < 0.1 then
			return nil -- NaN or garbage
		end
		local flags = buffer.readu8(b, o + 20)
		table.insert(out.hands, {
			cf = CFrame.lookAlong(p, look, up),
			pose = Hands.POSE_NAMES[buffer.readu8(b, o + 18)] or "rest_open",
			tool = buffer.readu8(b, o + 19),
			left = bit32.band(flags, 1) ~= 0,
			using = bit32.band(flags, 2) ~= 0,
			active = bit32.band(flags, 4) ~= 0,
			pinch = bit32.band(flags, 8) ~= 0,
			hold = if hold and bit32.band(flags, 16) ~= 0 then { tilt = hold.tilt, point = hold.point, fringe = bit32.band(flags, 32) ~= 0 } else nil,
		})
	end
	return out
end

-- For a hand on top of the head: from below, the sleeve lay across the customer's face.
function Hands.overhead(eyeCF: CFrame, left: boolean, head: Vector3): Vector3
	return head + Vector3.new(0, 4, 0) + eyeCF.RightVector * (if left then -2.5 else 2.5)
end

-- Shoulder anchor for a stylist at an eye frame: off-screen below and to the side.
function Hands.shoulderFor(eyeCF: CFrame, left: boolean)
	return (eyeCF * CFrame.new(if left then -2.5 else 2.5, -2.9, 0.3)).Position
end

----------------------------------------------------------------------------------------------------
-- Remote players
local remotes = {} -- [userId] = {hands={[left]=hand}, last, toolIds}
local watchers = {} -- [userId] = {head, decals, fade, eye, tag}: spectators, a head and no hands (Hands.spectator)
local PLAYER_SLEEVES = {
	Color3.fromRGB(110, 200, 255), Color3.fromRGB(140, 230, 120), Color3.fromRGB(255, 190, 90), Color3.fromRGB(190, 140, 255),
}

-- Characters never spawn in the salon. Start with a classic smile (also for Studio's
-- negative test IDs), then take just the visual head from Roblox's R6 or R15 rig, with what is worn on it.
local function partnerHead(r, userId: number)
	local head = part({ Name = "PartnerHead", Size = V(2, 1, 1), Color = Color3.fromRGB(255, 212, 111),
		CFrame = r.eye, CastShadow = false, Parent = folder })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Parent = Enum.MeshType.Head, head
	local face = Instance.new("Decal")
	face.Texture, face.Parent = "rbxasset://textures/face.png", head
	r.head, r.decals, r.fade = head, { face }, 0
	if userId <= 0 then
		return
	end
	task.spawn(function()
		local ok, avatar = pcall(Players.CreateHumanoidModelFromUserIdAsync, Players, userId)
		if not ok or not avatar then
			return
		end
		local real = avatar:FindFirstChild("Head")
		if (remotes[userId] == r or watchers[userId] == r) and real and real:IsA("BasePart") and real.Transparency < 1 and real.Size.Y > 0.2 then
			local worn = {} -- hair, hats, glasses: whatever hangs on an attachment the head has (read before those go)
			for _, accessory in avatar:GetChildren() do
				local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
				for _, own in if handle then handle:GetChildren() else {} do
					local at = own:IsA("Attachment") and real:FindFirstChild(own.Name)
					if at and at:IsA("Attachment") then
						table.insert(worn, { handle, at.CFrame * own.CFrame:Inverse() })
						break
					end
				end
			end
			local decals = {} -- (all that fades along with the head)
			for _, child in real:GetChildren() do
				if child:IsA("Decal") then
					child.LocalTransparencyModifier = r.fade
					table.insert(decals, child)
				elseif not (child:IsA("DataModelMesh") or child:IsA("SurfaceAppearance") or child:IsA("Bone")
					or child:IsA("FaceControls") or child:IsA("WrapTarget")) then
					child:Destroy()
				end
			end
			real.Anchored, real.CanCollide, real.CanTouch, real.CanQuery, real.CastShadow = true, false, false, false, false
			real.Name, real.CFrame, real.LocalTransparencyModifier = head.Name, head.CFrame, r.fade
			for _, w in worn do
				local handle = w[1]
				for _, child in handle:GetChildren() do
					if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
						child:Destroy()
					end
				end
				handle.Anchored, handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.CastShadow = false, false, false, false, false
				handle.Massless, handle.CFrame, handle.LocalTransparencyModifier = true, real.CFrame * w[2], r.fade
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = real, handle, handle
				handle.Parent = real
				table.insert(decals, handle)
			end
			real.Parent = folder
			r.head, r.decals = real, decals
			head:Destroy()
		end
		avatar:Destroy()
	end)
end

-- toolFactory(index) -> (model, gripCFrame) or nil
function Hands.receive(userId: number, b: buffer, toolFactory, seat: number?, watched: boolean?)
	local data = Hands.decode(b)
	if not data or not Config.CHAIRS[data.chair] or not Config.VIEWS[data.view] then
		return
	end
	data.seat = seat or 1
	local r = remotes[userId]
	if r and r.pending then
		r.pending = data -- keep the latest pose, even if the sender goes quiet during the build
		return
	elseif not r then
		local color = PLAYER_SLEEVES[userId % #PLAYER_SLEEVES + 1]
		r = { hands = {}, toolIds = {}, pending = data }
		remotes[userId] = r -- Hands.new yields. Only this thread builds the pair.
		for _, left in { true, false } do
			local h = Hands.new(left, color)
			if remotes[userId] ~= r then -- left or changed salons while the mesh was building
				Hands.destroy(h)
				return
			end
			h.remote = true -- world space, no camera keep-out
			h.userId = userId -- MetaUI reads the owner's MetaEquip attribute for cosmetics
			r.hands[left] = h
		end
		data, r.pending = r.pending, nil
	end
	local eye = Orbit.partnerEye(Config.CHAIRS[data.chair], data.orbit, data.view, data.seat)
	r.eye = eye * CFrame.Angles(0.25, 0, 0)
	if not r.head then
		partnerHead(r, userId)
	elseif r.chair ~= data.chair then
		r.head.CFrame = r.eye
	end
	r.last, r.chair, r.watched = os.clock(), data.chair, watched
	for _, e in data.hands do
		local h = r.hands[e.left]
		h.seat, h.watched = data.seat, watched
		Hands.setPose(h, e.pose)
		h.chair, h.pinch = data.chair, e.pinch -- co-op soft-body pokes and stretches (init.client remoteSoft)
		h.using = e.using
		h.jitter = if e.using and e.tool ~= 0 then 0.02 else 0
		if r.toolIds[e.left] ~= e.tool then
			r.toolIds[e.left] = e.tool
			local model, grip
			if e.tool ~= 0 and toolFactory then
				model, grip = toolFactory(e.tool)
				if remotes[userId] ~= r or r.toolIds[e.left] ~= e.tool then
					if model then
						model:Destroy()
					end
					return
				end
				if model then
					model.Parent = h.model
					if h.ghost and h.ghost > 0 then
						local alpha = h.ghost
						h.ghost = nil -- include the new tool even if the fade was steady
						Hands.setGhost(h, alpha)
					end
				end
			end
			Hands.attachTool(h, model, grip, true)
		end
		local cf = e.cf
		if string.sub(e.pose, 1, 5) == "sign_" then -- (a sign is for you to read: it stays facing you)
		elseif not (e.active or e.hold) then -- resting at their side: not in our lap with the arm stretched across the salon
			cf = Orbit.aside(Config.CHAIRS[data.chair], cf, data.view, data.seat)
		else
			local def = h.tool and ToolDefs.DEFS[Config.TOOLS[e.tool].id]
			local attach = if string.sub(e.pose, 1, 8) == "massage_" then "PalmContact" else "IndexTip"
			cf = Orbit.turned(cf, Hands.workOffset(h, attach, def and def.tip), data.seat) -- the arm comes from their side
		end
		h.hold, h.wire, h.heardAt = e.hold, cf, r.last -- Grip puts a holding hand on the head
		Hands.setTarget(h, cf, (r.eye * CFrame.new(if e.left then -0.5 else 0.5, -0.45, 0.1)).Position) -- out of their head
	end
end

-- Senders only send when something changed, so an idle player goes quiet: keep their hands (and the two
-- EditableMeshes behind them) for a minute instead of destroying and rebuilding them; leaving removes them.
local REMOTE_TIMEOUT = 60

local function stepPartner(r, dt: number, target: Vector3?)
	local camera = workspace.CurrentCamera.CFrame.Position
	local head = r.head
	head.CFrame = head.CFrame:Lerp(r.eye, math.min(1, dt * 16))
	local across = not r.watched and target and ArmPath.blocks(camera, target, head.CFrame.Position, 0.88) -- (a spectator came to see them)
	local alpha = fade(r.fade, if r.watched then 0.45 elseif across then 0.9 else 0, dt)
	if alpha ~= r.fade then
		r.fade = alpha
		head.LocalTransparencyModifier = alpha
		for _, decal in r.decals do
			decal.LocalTransparencyModifier = alpha
		end
	end
	for _, h in r.hands do
		Hands.step(h, dt, false)
		local blocked = target and ArmPath.blocks(camera, target, Hands.palmPosition(h), 0.72)
		if blocked or (h.ghost or 0) > 0 then
			Hands.fadeGhost(h, if blocked then 0.85 else 0, dt)
		end
	end
end

-- A spectator's head where their camera is, see-through, with their name very small over it. Whatever stands between our eye and
-- the work (or sits on our eye) fades out, the name first.
local function stepWatcher(r, dt: number, target: Vector3?)
	local camera = workspace.CurrentCamera.CFrame.Position
	local head = r.head
	head.CFrame = head.CFrame:Lerp(r.eye, math.min(1, dt * 12))
	local at = head.CFrame.Position
	local hidden = (at - camera).Magnitude < 3 or (target ~= nil and ArmPath.blocks(camera, target, at, 0.88))
	local alpha = fade(r.fade, if hidden then 0.92 else 0.55, dt)
	if alpha ~= r.fade then
		r.fade = alpha
		head.LocalTransparencyModifier = alpha
		for _, decal in r.decals do
			decal.LocalTransparencyModifier = alpha
		end
	end
	r.tag.Adornee = head -- (partnerHead swaps in the avatar's own head when it loads)
	r.tag.Enabled = alpha < 0.8
end

function Hands.spectator(userId: number, pos: Vector3, look: Vector3, name: string)
	local r = watchers[userId]
	local eye = CFrame.lookAlong(pos, look)
	if r then
		r.eye = eye
		return
	end
	r = { eye = eye }
	watchers[userId] = r
	partnerHead(r, userId)
	r.fade, r.head.LocalTransparencyModifier, r.decals[1].LocalTransparencyModifier = 1, 1, 1 -- (fades in)
	local tag = Instance.new("BillboardGui") -- in the workspace, not PlayerGui: it never takes a click or a touch
	tag.Name, tag.Size, tag.StudsOffset, tag.LightInfluence, tag.MaxDistance = "SpectatorName", UDim2.fromOffset(96, 13), Vector3.new(0, 0.95, 0), 0, 45
	local label = Instance.new("TextLabel")
	label.AutoLocalize = false
	label.Size, label.BackgroundTransparency, label.Text, label.TextSize = UDim2.fromScale(1, 1), 1, name, 11
	label.FontFace = Font.fromEnum(Enum.Font.BuilderSansBold)
	label.TextColor3, label.TextTransparency, label.TextStrokeTransparency = Color3.new(1, 1, 1), 0.3, 0.65
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = tag
	tag.Adornee, tag.Parent, r.tag = r.head, folder, tag
end

-- Only these user ids still watch (server/Room "spectators"): the rest go.
function Hands.spectators(ids: { number })
	for userId, r in watchers do
		if not table.find(ids, userId) then
			watchers[userId] = nil
			r.head:Destroy()
			r.tag:Destroy()
		end
	end
end

function Hands.updateRemotes(dt: number, workPoint: Vector3?)
	local now = os.clock()
	for _, r in watchers do
		stepWatcher(r, dt, workPoint or obstacle)
	end
	local mode = Quality.get("offscreen")
	for userId, r in remotes do
		if r.pending then
			continue
		elseif now - r.last > REMOTE_TIMEOUT then
			Hands.removeRemote(userId)
		elseif r.chair == CameraRig.chair() or mode == "sim" then
			r.acc = 0
			stepPartner(r, dt, if r.chair == CameraRig.chair() then workPoint or obstacle else nil)
		elseif mode == "slow" then -- at another chair (off-screen): 20 Hz, capped at 2 sim steps (slow-mo)
			r.acc = (r.acc or 0) + dt
			if r.acc >= 0.05 then
				local step = math.min(r.acc, 2 * STEP)
				r.acc = 0
				stepPartner(r, step, nil)
			end
		end -- "frozen": no work until it is in view
	end
end

-- Other players' hands (for high-fives).
function Hands.remoteList()
	local list = {}
	for _, r in remotes do
		if not r.pending then
			table.insert(list, r.hands[true])
			table.insert(list, r.hands[false])
		end
	end
	return list
end

function Hands.removeRemote(userId: number)
	local r = remotes[userId]
	if r then
		remotes[userId] = nil
		if r.head then
			r.head:Destroy()
		end
		for _, h in r.hands do
			Hands.destroy(h)
		end
	end
end

-- Includes pairs still being built, which remoteList deliberately hides.
function Hands.pruneRemotes(keep: ((number) -> (number | boolean)?)?)
	if not keep then -- another salon: its spectators too
		Hands.spectators({})
	end
	for userId in remotes do
		if not keep or not keep(userId) then
			Hands.removeRemote(userId)
		end
	end
end

return Hands
