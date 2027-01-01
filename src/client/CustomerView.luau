-- CustomerView: renders one seated customer and makes it react. Springy head and face (Bone.Transform in
-- PreSimulation, fixed timestep), expressions from design/rig.json key poses, blinking, eye/head look-at,
-- personality behaviours, hair cards, painted skin, pimples, blackheads, spinach. Contract: ARCHITECTURE.md.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local State = require(Shared:WaitForChild("CustomerState"))
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local Patience = require(Shared:WaitForChild("Patience"))
local BrowCut = require(Shared:WaitForChild("BrowCut"))
local HeadGrip = require(Shared:WaitForChild("HeadGrip"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Body = require(script.Parent:WaitForChild("Body"))
local Capes = require(Shared:WaitForChild("Capes"))
local Net = require(Shared:WaitForChild("Net"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Voice = require(script.Parent:WaitForChild("Voice"))
local Skin = require(script.Parent:WaitForChild("Skin"))
local Hair = require(script.Parent:WaitForChild("Hair"))
local Shed = require(script.Parent:WaitForChild("Shed"))
local SoftBody = require(script.Parent:WaitForChild("SoftBody"))
local Variety = require(script.Parent:WaitForChild("Variety"))
local Accessories = require(script.Parent:WaitForChild("Accessories"))
local Lumps = require(script.Parent:WaitForChild("Lumps"))
local Brows = require(script.Parent:WaitForChild("Brows"))
local Pores = require(script.Parent:WaitForChild("Pores"))
local NoseStrip = require(script.Parent:WaitForChild("NoseStrip"))
local PlugsWear = require(script.Parent:WaitForChild("PlugsWear"))
local MaskSheet = require(script.Parent:WaitForChild("MaskSheet"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local CustomerView = {}
CustomerView.__index = CustomerView

local room = Net.get().Op.Parent -- its attributes Chair and Cape are what everyone here sits on and wears (Shift.refreshShop)
local BUST = { torso = true, collar = true } -- parts of the head mesh that Body stands in for
local DT = 1 / 120 -- substeps per frame come from Quality ("maxSteps")
local ZERO = Vector3.zero
local RAD = math.pi / 180
local C = Color3.fromRGB
local abs, sin, clamp, noise, atan2 = math.abs, math.sin, math.clamp, math.noise, math.atan2

-- From design/rig.json: name = { f_hz, zeta, rot limits deg {x,y,z}, pos limits studs {x,y,z} }.
-- Bones with no spring (lids, mouth corners) follow their pose through a stiff critically damped spring.
local RIG_BONES = {
	Chest = { 1.8, 0.35, { { -15, 25 }, { -25, 25 }, { -20, 20 } }, { { -0.1, 0.1 }, { -0.05, 0.05 }, { -0.1, 0.25 } } },
	Neck = { 3, 0.3, { { -25, 30 }, { -35, 35 }, { -25, 25 } } },
	Head = { 3.5, 0.35, { { -30, 35 }, { -60, 60 }, { -30, 30 } } },
	Jaw = { 6, 0.45, { { -35, 3 }, { -10, 10 }, { -6, 6 } } },
	Tongue1 = { 5, 0.3, { { -25, 25 }, { -20, 20 }, { -15, 15 } } },
	Tongue2 = { 6, 0.25, { { -35, 35 }, { -25, 25 }, { -15, 15 } } },
	EyeL = { 14, 1, { { -30, 30 }, { -35, 35 }, { 0, 0 } } },
	EyeR = { 14, 1, { { -30, 30 }, { -35, 35 }, { 0, 0 } } },
	LidUpperL = { nil, nil, { { -80, 25 }, { 0, 0 }, { -10, 10 } } },
	LidUpperR = { nil, nil, { { -80, 25 }, { 0, 0 }, { -10, 10 } } },
	LidLowerL = { nil, nil, { { -10, 30 }, { 0, 0 }, { -10, 10 } } },
	LidLowerR = { nil, nil, { { -10, 30 }, { 0, 0 }, { -10, 10 } } },
	BrowL = { 8, 0.5, { { -10, 10 }, { -10, 10 }, { -30, 30 } }, { { -0.06, 0.06 }, { -0.08, 0.16 }, { -0.04, 0.04 } } },
	BrowR = { 8, 0.5, { { -10, 10 }, { -10, 10 }, { -30, 30 } }, { { -0.06, 0.06 }, { -0.08, 0.16 }, { -0.04, 0.04 } } },
	CheekL = { 6, 0.2, { { 0, 0 }, { 0, 0 }, { 0, 0 } }, { { -0.1, 0.1 }, { -0.05, 0.1 }, { -0.05, 0.12 } } },
	CheekR = { 6, 0.2, { { 0, 0 }, { 0, 0 }, { 0, 0 } }, { { -0.1, 0.1 }, { -0.05, 0.1 }, { -0.05, 0.12 } } },
	Nose = { 7, 0.25, { { -15, 15 }, { -15, 15 }, { -10, 10 } }, { { -0.05, 0.05 }, { -0.03, 0.06 }, { -0.03, 0.06 } } },
	LipUpper = { 8, 0.5, { { 0, 0 }, { 0, 0 }, { 0, 0 } }, { { -0.05, 0.05 }, { -0.02, 0.08 }, { -0.1, 0.02 } } },
	LipLower = { 8, 0.5, { { 0, 0 }, { 0, 0 }, { 0, 0 } }, { { -0.05, 0.05 }, { -0.06, 0.04 }, { -0.1, 0.02 } } },
	MouthCornerL = { nil, nil, { { 0, 0 }, { 0, 0 }, { 0, 0 } }, { { -0.14, 0.08 }, { -0.14, 0.16 }, { -0.05, 0.08 } } },
	MouthCornerR = { nil, nil, { { 0, 0 }, { 0, 0 }, { 0, 0 } }, { { -0.08, 0.14 }, { -0.14, 0.16 }, { -0.05, 0.08 } } },
	EarL = { 4, 0.15, { { -20, 20 }, { -15, 15 }, { -25, 25 } } },
	EarR = { 4, 0.15, { { -20, 20 }, { -15, 15 }, { -25, 25 } } },
}

-- From design/rig.json poses (degrees / studs), plus "bite" (teeth-baring grin) defined here.
local RIG_POSES = {
	neutral_idle = { Chest = { r = { 2, 0, 0 } }, Head = { r = { -3, 0, 2 } }, MouthCornerL = { p = { 0, 0.02, 0 } }, MouthCornerR = { p = { 0, 0.02, 0 } } },
	ordering_talking = { Head = { r = { 4, -8, 7 } }, Jaw = { r = { -2, 0, 0 } }, LipUpper = { p = { 0, 0.03, 0 } }, BrowL = { p = { 0, 0.07, 0 } }, BrowR = { p = { 0, 0.07, 0 } }, MouthCornerL = { p = { 0.03, 0, 0 } }, MouthCornerR = { p = { -0.03, 0, 0 } }, EyeL = { r = { 3, -8, 0 } }, EyeR = { r = { 3, 8, 0 } } },
	happy_reveal = { Chest = { r = { -4, 0, 0 } }, Head = { r = { 10, 0, -6 } }, Jaw = { r = { -8, 0, 0 } }, LipUpper = { p = { 0, 0.05, 0 } }, BrowL = { r = { 0, 0, 8 }, p = { 0, 0.12, 0 } }, BrowR = { r = { 0, 0, -8 }, p = { 0, 0.12, 0 } }, CheekL = { p = { -0.02, 0.08, -0.03 } }, CheekR = { p = { 0.02, 0.08, -0.03 } }, LidLowerL = { r = { 18, 0, 0 } }, LidLowerR = { r = { 18, 0, 0 } }, LidUpperL = { r = { 6, 0, 0 } }, LidUpperR = { r = { 6, 0, 0 } }, MouthCornerL = { p = { -0.06, 0.15, 0.02 } }, MouthCornerR = { p = { 0.06, 0.15, 0.02 } } },
	annoyed = { Head = { r = { -6, 10, -4 } }, Jaw = { r = { 1, 0, 0 } }, LipLower = { p = { 0, 0.02, -0.03 } }, BrowL = { r = { 0, 0, -20 }, p = { 0, -0.03, 0 } }, BrowR = { r = { 0, 0, 20 }, p = { 0, -0.03, 0 } }, LidUpperL = { r = { -32, 0, 0 } }, LidUpperR = { r = { -32, 0, 0 } }, MouthCornerL = { p = { 0.02, -0.1, 0 } }, MouthCornerR = { p = { -0.02, -0.1, 0 } }, EyeL = { r = { -4, -22, 0 } }, EyeR = { r = { -4, -22, 0 } } },
	surprised = { Chest = { r = { 6, 0, 0 } }, Head = { r = { 12, 0, 0 } }, Jaw = { r = { -30, 0, 0 } }, BrowL = { r = { 0, 0, 10 }, p = { 0, 0.16, 0 } }, BrowR = { r = { 0, 0, -10 }, p = { 0, 0.16, 0 } }, LidUpperL = { r = { 20, 0, 0 } }, LidUpperR = { r = { 20, 0, 0 } }, LidLowerL = { r = { -8, 0, 0 } }, LidLowerR = { r = { -8, 0, 0 } }, MouthCornerL = { p = { 0.12, 0.02, 0.03 } }, MouthCornerR = { p = { -0.12, 0.02, 0.03 } } },
	slapped_left = { Chest = { r = { 0, -8, -6 } }, Neck = { r = { 0, -14, -10 } }, Head = { r = { -4, -38, -18 } }, Jaw = { r = { -14, 8, 4 } }, Nose = { r = { 0, -10, 0 }, p = { 0.05, 0, 0 } }, Tongue1 = { r = { 0, 15, 0 } }, CheekL = { p = { 0.09, 0.02, 0.1 } }, CheekR = { p = { 0.04, 0, -0.03 } }, EarL = { r = { 0, 0, -20 } }, EarR = { r = { 0, 0, -20 } }, LidUpperL = { r = { -78, 0, 0 } }, LidLowerL = { r = { 22, 0, 0 } }, LidUpperR = { r = { -35, 0, 0 } }, BrowL = { r = { 0, 0, 18 }, p = { 0, -0.06, 0 } }, BrowR = { r = { 0, 0, 6 }, p = { 0, 0.1, 0 } }, MouthCornerL = { p = { 0.08, 0.06, 0 } }, MouthCornerR = { p = { 0.02, -0.12, 0 } } },
	slapped_right = { Chest = { r = { 0, 8, 6 } }, Neck = { r = { 0, 14, 10 } }, Head = { r = { -4, 38, 18 } }, Jaw = { r = { -14, -8, -4 } }, Nose = { r = { 0, 10, 0 }, p = { -0.05, 0, 0 } }, Tongue1 = { r = { 0, -15, 0 } }, CheekR = { p = { -0.09, 0.02, 0.1 } }, CheekL = { p = { -0.04, 0, -0.03 } }, EarR = { r = { 0, 0, 20 } }, EarL = { r = { 0, 0, 20 } }, LidUpperR = { r = { -78, 0, 0 } }, LidLowerR = { r = { 22, 0, 0 } }, LidUpperL = { r = { -35, 0, 0 } }, BrowR = { r = { 0, 0, -18 }, p = { 0, -0.06, 0 } }, BrowL = { r = { 0, 0, -6 }, p = { 0, 0.1, 0 } }, MouthCornerR = { p = { -0.08, 0.06, 0 } }, MouthCornerL = { p = { -0.02, -0.12, 0 } } },
	knocked_back = { Chest = { r = { 20, 0, 0 }, p = { 0, 0, 0.15 } }, Neck = { r = { 12, 0, 0 } }, Head = { r = { 22, 0, 8 } }, Jaw = { r = { -26, 0, 0 } }, Tongue1 = { r = { 10, 0, 0 } }, Tongue2 = { r = { 15, 0, 0 } }, EyeL = { r = { 24, 25, 0 } }, EyeR = { r = { -10, -25, 0 } }, EarL = { r = { 0, 0, -22 } }, EarR = { r = { 0, 0, 22 } }, BrowL = { p = { 0, 0.14, 0 } }, BrowR = { p = { 0, 0.14, 0 } }, LidUpperL = { r = { 14, 0, 0 } }, LidUpperR = { r = { 14, 0, 0 } }, MouthCornerL = { p = { 0.05, 0.02, 0 } }, MouthCornerR = { p = { -0.05, 0.02, 0 } } },
	relaxed_massage = { Chest = { r = { 5, 0, 0 } }, Head = { r = { 8, 0, 12 } }, Jaw = { r = { -4, 0, 0 } }, LidUpperL = { r = { -76, 0, 0 } }, LidUpperR = { r = { -76, 0, 0 } }, LidLowerL = { r = { 10, 0, 0 } }, LidLowerR = { r = { 10, 0, 0 } }, BrowL = { r = { 0, 0, 8 }, p = { 0, 0.05, 0 } }, BrowR = { r = { 0, 0, -8 }, p = { 0, 0.05, 0 } }, MouthCornerL = { p = { 0, 0.07, 0 } }, MouthCornerR = { p = { 0, 0.07, 0 } }, CheekL = { p = { 0, 0.03, 0 } }, CheekR = { p = { 0, 0.03, 0 } } },
	mouth_wide_open = { Head = { r = { 14, 0, 0 } }, Jaw = { r = { -34, 0, 0 } }, LipUpper = { p = { 0, 0.05, 0 } }, Tongue2 = { r = { 8, 0, 0 } }, BrowL = { p = { 0, 0.08, 0 } }, BrowR = { p = { 0, 0.08, 0 } }, MouthCornerL = { p = { -0.02, 0.02, 0 } }, MouthCornerR = { p = { 0.02, 0.02, 0 } }, EyeL = { r = { -10, 0, 0 } }, EyeR = { r = { -10, 0, 0 } } },
	drinking = { Head = { r = { 16, 0, 0 } }, Jaw = { r = { -6, 0, 0 } }, LipUpper = { p = { 0, 0, -0.07 } }, LipLower = { p = { 0, 0, -0.07 } }, MouthCornerL = { p = { 0.13, 0, -0.03 } }, MouthCornerR = { p = { -0.13, 0, -0.03 } }, LidUpperL = { r = { -38, 0, 0 } }, LidUpperR = { r = { -38, 0, 0 } }, CheekL = { p = { 0.03, 0, -0.04 } }, CheekR = { p = { -0.03, 0, -0.04 } } },
	pop_wince = { Head = { r = { -6, 12, 5 } }, Jaw = { r = { -5, 0, 0 } }, Nose = { p = { 0, 0.05, 0.02 } }, LipUpper = { p = { 0, 0.06, 0 } }, LidUpperL = { r = { -78, 0, 0 } }, LidUpperR = { r = { -78, 0, 0 } }, LidLowerL = { r = { 26, 0, 0 } }, LidLowerR = { r = { 26, 0, 0 } }, BrowL = { r = { 0, 0, 16 }, p = { 0, -0.04, 0 } }, BrowR = { r = { 0, 0, -16 }, p = { 0, -0.04, 0 } }, CheekL = { p = { 0, 0.07, -0.02 } }, CheekR = { p = { 0, 0.07, -0.02 } }, MouthCornerL = { p = { -0.07, -0.03, 0 } }, MouthCornerR = { p = { 0.07, -0.03, 0 } } },
	-- massage melt: everything sags, lids heavy, head lolls (blended by view.melt on top of any expression)
	melted = { Chest = { r = { 8, 0, 0 } }, Neck = { r = { 10, 0, 6 } }, Head = { r = { 14, 0, 16 } }, Jaw = { r = { -10, 0, 0 } }, LipLower = { p = { 0, -0.04, 0 } }, LidUpperL = { r = { -70, 0, 0 } }, LidUpperR = { r = { -70, 0, 0 } }, LidLowerL = { r = { 12, 0, 0 } }, LidLowerR = { r = { 12, 0, 0 } }, CheekL = { p = { 0, -0.05, 0.02 } }, CheekR = { p = { 0, -0.05, 0.02 } }, MouthCornerL = { p = { 0.02, -0.06, 0 } }, MouthCornerR = { p = { -0.02, -0.06, 0 } }, BrowL = { r = { 0, 0, 10 }, p = { 0, 0.04, 0 } }, BrowR = { r = { 0, 0, -10 }, p = { 0, 0.04, 0 } }, EarL = { r = { 0, 0, -12 } }, EarR = { r = { 0, 0, 12 } } },
	bite = { Head = { r = { 6, 0, 0 } }, Jaw = { r = { -12, 0, 0 } }, LipUpper = { p = { 0, 0.08, 0 } }, LipLower = { p = { 0, -0.06, 0 } }, MouthCornerL = { p = { -0.08, 0.02, 0 } }, MouthCornerR = { p = { 0.08, 0.02, 0 } }, CheekL = { p = { 0, 0.04, 0 } }, CheekR = { p = { 0, 0.04, 0 } }, BrowL = { p = { 0, -0.02, 0 } }, BrowR = { p = { 0, -0.02, 0 } } },
}

local EXPR = {
	idle = "neutral_idle", happy = "happy_reveal", annoyed = "annoyed", surprised = "surprised",
	relaxed = "relaxed_massage", openwide = "mouth_wide_open", talk = "ordering_talking", drink = "drinking",
	wince = "pop_wince", bite = "bite", slapL = "slapped_left", slapR = "slapped_right", knocked = "knocked_back",
	melt = "melted", chomp = "bite", tongue = "mouth_wide_open",
}

-- How much the head's angular acceleration throws each face bone around (secondary jiggle).
local GAIN = {
	Jaw = 0.6, Tongue1 = 1.3, Tongue2 = 1.7, EarL = 1.9, EarR = 1.9, Nose = 1.0, CheekL = 1.4, CheekR = 1.4,
	LipUpper = 1.1, LipLower = 1.2, BrowL = 0.5, BrowR = 0.5, MouthCornerL = 0.6, MouthCornerR = 0.6,
}
local PUSH_SHARE = { Chest = 0.2, Neck = 0.35, Head = 0.45 }
local PUSH_GAIN, MAX_SPIN = 0.6, 14 -- rad/s cap on one knock
local STEADY_K, STEADY_C, STEADY_PUSH = 2.5, 2.2, 0.35
local HELD_K, HELD_C, HELD_PUSH = 4, 6, 0.08 -- a hand holds the head: about 7 Hz with no swing left in it
local CROSS = { green = 0, yellow = 0.4, red = 0.85 } -- how much of the annoyed face they wear in each zone of their timer (view.patience)
local LID_CLOSED, LID_LOWER_CLOSED = -78 * RAD, 22 * RAD

-- massage and towel are not "contact": they must not wake a dozing customer
local CONTACT = { cut = true, brow = true, paint = true, sweep = true, brush = true, makeup = true, suck = true, vac = true, pop = true, pick = true, rinse = true, peel = true, strip = true, tug = true }
local SKIN_OPS = { paint = true, rinse = true, peel = true, makeup = true, brush = true, slap = true, pop = true, gem = true }

local function v3(t)
	return if t then Vector3.new(t[1], t[2], t[3]) else ZERO
end

local function wrap(a)
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Clamp one axis with a bouncy wall.
local function wall(x, v, lo, hi)
	if x < lo then
		return lo, if v < 0 then -v * 0.35 else v
	elseif x > hi then
		return hi, if v > 0 then -v * 0.35 else v
	end
	return x, v
end

local function clampVec(x: Vector3, v: Vector3, lim)
	if not lim then
		return ZERO, ZERO
	end
	local x1, v1 = wall(x.X, v.X, lim[1][1], lim[1][2])
	local x2, v2 = wall(x.Y, v.Y, lim[2][1], lim[2][2])
	local x3, v3_ = wall(x.Z, v.Z, lim[3][1], lim[3][2])
	return Vector3.new(x1, x2, x3), Vector3.new(v1, v2, v3_)
end

local function newBit(parent, shape, size, color, material)
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

local function basis(pos: Vector3, n: Vector3): CFrame -- +Y along n
	local t = n:Cross(if abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
	return CFrame.fromMatrix(pos, t, n)
end

-- The spinach in somebody's teeth (tools/blender/spinach.py): lime with an ink outline, big enough to see on a phone. One frozen mesh for all;
-- until it is there (or with no memory for it) a plain lime block stands in. LEAF.mid = the middle of it, from the end that is stuck.
local LEAF = { size = Vector3.new(0.42, 0.44, 0.03), center = Vector3.new(0, -0.24, -0.2), mid = Vector3.new(0, -0.22, -0.2), stub = true }
local leafMesh, leafBusy = nil, false

local function growLeaf(view) -- yields
	while leafBusy do
		task.wait()
	end
	if not leafMesh then
		leafBusy = true
		local ok, made = pcall(function()
			return MeshBuilder.build(MeshData.decode(require(Shared:WaitForChild("meshes"):WaitForChild("Spinach"))), { name = "Spinach", rigid = true, static = true })
		end)
		leafBusy = false
		if ok and made and made.mesh then -- not frozen: it would hold memory the customers need
			made.part:Destroy()
			made.mesh:Destroy()
		elseif ok and made then
			local p = made.part
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.SmoothPlastic
			leafMesh = { part = p, size = p.Size, center = made.center }
		end
	end
	if leafMesh and not view.dead and view.leaf.stub then
		local p = leafMesh.part:Clone()
		p.Transparency = 1 -- (_bits shows it)
		p.Parent = view.model
		view.spinach:Destroy()
		view.spinach, view.leaf = p, leafMesh
	end
end

----------------------------------------------------------------------------------------------------

-- Builds in slices (Quality.yieldSlice) so a customer arriving costs several short frames, not one long one.
-- `made` records every editable-backed piece so CustomerView.new can free them if a later step fails.
-- spare = the device is short of memory: no jelly, and Lumps stand in for a skin image or hair that does not fit. Without it
-- a missing one fails the build (nil), so the caller can free something and try again: only init.client, who builds the customers
-- that matter, takes it for a sign that the device is short of memory (Quality.editableFailed).
local function create(chairIndex: number, info, made, spare: boolean?)
	local decoded = MeshData.decode(require(Shared:WaitForChild("meshes"):WaitForChild("HeadData")))
	local order = info.order
	local state = if info.state then State.restore(decoded, info.state) else State.new(decoded, order, info.seed)
	local look = order.look
	local rng = Random.new(info.seed or 1)
	-- state stays on the base head (server-identical cells/scoring); visuals and raycasts use the morphed copy
	decoded = Variety.morph(decoded, info.seed or 1, look, order.name)
	Quality.yieldSlice()

	local skin = Skin.new(decoded, state, look, rng)
	made.skin = skin
	if not skin and not spare then
		return nil
	end
	Quality.yieldSlice()
	-- The head is drawn in pieces: `build` (all but the soft skin) and `face`, both static; `jelly` replaces `face` while
	-- the skin wobbles (SoftBody). Rays test `query`. Only those last two use editable memory.
	local query, idToIndex = MeshBuilder.query(decoded)
	made.query = query
	if not query then
		return nil -- no memory for the rays: stop before building the rest of them
	end
	Quality.yieldSlice()
	local body = Body.new(look, info.seed or 1, room:GetAttribute("Chair"), room:GetAttribute("Cape"), decoded.looks.woman)
	made.body = body
	Quality.yieldSlice()
	local softTris, restTris, tags = {}, {}, decoded.tags
	for _, t in decoded.tris do
		if tags[t[1]] == "brow" then
			continue -- rays still meet the brow shells; Brows.luau draws them
		end
		if body and BUST[tags[t[1]]] and BUST[tags[t[2]]] and BUST[tags[t[3]]] then
			continue
		end
		local soft = SoftBody.TAGS[tags[t[1]]] and SoftBody.TAGS[tags[t[2]]] and SoftBody.TAGS[tags[t[3]]]
		table.insert(if soft then softTris else restTris, t)
	end
	-- the still part keeps the first ring of soft triangles too: skin, not daylight, behind the seam of the moving shell
	local edge = {}
	for _, t in restTris do
		edge[t[1]], edge[t[2]], edge[t[3]] = true, true, true
	end
	for _, t in softTris do
		if edge[t[1]] or edge[t[2]] or edge[t[3]] then
			table.insert(restTris, t)
		end
	end
	local grafted = skin and #state.pores > 0 and Pores.graft(decoded, state.poreAt) or nil -- small pores, drawn with the soft skin
	for _, t in grafted and grafted.poreTris or {} do
		table.insert(softTris, t)
	end
	local white = Color3.new(1, 1, 1)
	made.pieces = {}
	local function piece(name: string, tris, moving: boolean, from)
		local b = MeshBuilder.build(from or grafted or decoded, {
			name = name, tris = tris, static = not moving, rigid = moving,
			-- with a skin texture every colour lives in the image; without one fall back to flat tag colours
			colorOverride = function(_, tag)
				return if skin then white else Skin.tagColor(tag, look)
			end,
		})
		if b then
			table.insert(made.pieces, b)
			if skin then
				b.part.DoubleSided = true -- no daylight through a crease at the corner of an open mouth
				b.part.Material = Enum.Material.Rubber -- matte vinyl toy: SmoothPlastic's highlights washed out the skin
				skin:attach(b.part)
			end
		end
		Quality.yieldSlice()
		return b
	end
	local round
	if Quality.get("roundHead") then
		round, restTris = MeshBuilder.rounded(decoded, restTris) -- the skull and the neck show their corners in the mirror and from behind
		Quality.yieldSlice()
	end
	local build = piece("Customer" .. chairIndex, restTris, false, round)
	local face = piece("Face", softTris, false)
	if not (query and build and face) then
		return nil -- CustomerView.new frees what was made
	end
	local jelly = not spare and piece("Jelly", softTris, true) or nil -- nil on a full budget: the face just does not wobble
	if skin then
		Variety.paint(skin, decoded, state, look) -- shirt pattern, bald-patch skin, stubble
	end
	local hair = not spare and Hair.new(decoded, state, look, rng, Quality.isFocus(chairIndex)) or nil
	made.hair = hair
	if not hair and #state.scalp > 0 and not spare then
		return nil
	end
	Quality.yieldSlice()

	local model = Instance.new("Model")
	made.model = model
	model.Name = "Customer" .. chairIndex
	for _, b in made.pieces do
		b.part.Parent = model
	end
	if hair then
		hair.part.Parent = model
	end
	if body then
		body:show(model)
	end

	local self = setmetatable({
		state = state, order = order, chair = chairIndex, decoded = decoded, seed = info.seed or 1,
		build = build, face = face, pieces = made.pieces, mesh = query, idToIndex = idToIndex, part = build.part, skin = skin, hair = hair, body = body, model = model,
		personality = order.personality or "chill",
		seat = Config.CHAIRS[chairIndex] or CFrame.new(chairIndex * 20, 2.6, 0),
		spin = state.spin or 0, spinV = 0, cf = CFrame.identity,
		t = 0, acc = 0, steady = false, lastW = ZERO,
		expr = "idle", exprUntil = 0, w = {}, thenExpr = nil, thenSecs = 0,
		nextBlink = 1 + rng:NextNumber() * 3, blinkT = -1,
		saccade = ZERO, nextSaccade = 0, lastHitT = -10, lookT = -10,
		droop = 0, lastTouch = 0, nextChat = 4 + rng:NextNumber() * 5, nextSnore = 0, nextHuff = 0, tickleCD = 0,
		squeeze = {}, squeezeT = {}, popAnim = {}, suckAnim = {}, pickAnim = nil,
		melt = 0, maskT = -100, tongueOff = ZERO, tonguePull = nil, foodTug = nil, suckP = {}, suckPT = {}, gemBits = {},
		rng = rng, pts = {}, inv = {}, moveParts = {}, moveCFs = {}, offAcc = 0,
	}, CustomerView)
	self:_initRig()
	self:_initGeometry()
	Quality.yieldSlice()
	-- jelly face (view.soft, nil if the mesh has no soft skin); coarse lattice below the high tier
	if jelly then
		jelly.part.Transparency = 1
		self.soft = SoftBody.new(jelly, face.part, self.dom, self.iHead, function(bone)
			return self:_invOf(bone)
		end, not Quality.get("fineSoft"))
	end
	Quality.yieldSlice()
	self:_initBits()
	self:_place()
	self:_kinematics()
	self.brows = Brows.new(self)
	made.brows = self.brows
	self.pores = Pores.new(self, grafted) -- nil unless ordered
	if skin then
		skin.pores = self.pores
	end
	if state.strip then
		self.strip = NoseStrip.new(self)
	end
	self:_moveBody(0) -- an unseen chair may never tick
	self.shed = Shed.new(self) -- cut hair on the clothes
	if hair then
		hair.catch = function(pos)
			return self.shed:under(pos)
		end
	end
	self.lumps = Lumps.new(self, skin == nil, hair == nil)
	self.extras = Accessories.new(self, info.hat) -- glasses, earrings, beard (nil if none)
	self.plugs = PlugsWear.new(self)
	model.Parent = Workspace
	self.conn = RunService.PreSimulation:Connect(function(dt)
		self:_tick(dt)
	end)
	return self
end

local function freePieces(pieces, query: EditableMesh?)
	for _, b in pieces or {} do
		b.part:Destroy()
		if b.mesh then -- nil for the static ones
			b.mesh:Destroy()
		end
	end
	if query then
		query:Destroy()
	end
end

function CustomerView.new(chairIndex: number, info, spare: boolean?)
	local made = {}
	local ok, view = pcall(create, chairIndex, info, made, spare)
	if ok and view then
		return view
	end
	-- out of budget or failed part-way: free every editable already made so none of the budget leaks
	if made.skin then
		made.skin:destroy()
	end
	if made.hair then
		made.hair:destroy()
	end
	if made.brows then
		made.brows:destroy()
	end
	freePieces(made.pieces, made.query)
	if made.body then
		made.body:destroy()
	end
	if made.model then
		made.model:Destroy()
	end
	if not ok then
		error(view, 0)
	end
	return nil
end

-- The chair in view runs every frame; the others follow Quality "offscreen" (full, 20 Hz, or frozen).
function CustomerView:_tick(dt: number)
	if self.resting then -- (client/AfterHours, while its result is up)
		return
	end
	local m = self.motion -- (Gait) on the way in or out, or in the line outside
	local mode = if Quality.isFocus(self.chair) or (m and m.outside) then "sim" else Quality.get("offscreen")
	if m and mode == "frozen" then
		mode = "slow" -- they still have to get there
	end
	if mode == "sim" then
		self.offAcc = 0
		self:_frame(dt, Quality.get("maxSteps"), true)
	elseif mode == "slow" then
		self.offAcc += dt
		if self.offAcc >= 0.05 then
			self:_frame(self.offAcc, 2, false) -- unseen: slow-mo springs, jelly face asleep
			self.offAcc = 0
		end
	end
end

function CustomerView:_initRig()
	local decoded, bones, faceBones = self.decoded, self.build.bones, self.face.bones
	self.bones, self.boneIndex = {}, {}
	for i, b in decoded.bones do
		local rig = RIG_BONES[b.name]
		local parent = b.parent and self.boneIndex[b.parent]
		local pos = b.position
		local e = {
			name = b.name, insts = { bones[b.name], faceBones[b.name] }, pos = pos, parent = parent,
			rel = if parent then pos - self.bones[parent].pos else pos,
			anim = rig ~= nil, xr = ZERO, vr = ZERO, xp = ZERO, vp = ZERO, tr = ZERO, tp = ZERO, wr = ZERO, wp = ZERO,
			corner = b.name == "MouthCornerL" or b.name == "MouthCornerR", ride = ZERO,
			gain = GAIN[b.name] or 0, poseR = {}, poseP = {}, T = CFrame.identity,
		}
		if rig then
			local w = 2 * math.pi * (rig[1] or 12)
			e.k, e.c = w * w, 2 * (rig[2] or 1) * w
			e.lim = {}
			for a = 1, 3 do
				e.lim[a] = { rig[3][a][1] * RAD, rig[3][a][2] * RAD }
			end
			e.plim = rig[4]
			for key, pose in RIG_POSES do
				local p = pose[b.name]
				if p then
					e.poseR[key] = v3(p.r) * RAD
					e.poseP[key] = v3(p.p)
				end
			end
		end
		self.bones[i] = e
		self.boneIndex[b.name] = i
	end
	local idx = self.boneIndex
	self.iRoot = 1
	self.iChest, self.iNeck = idx.Chest, idx.Neck
	self.iHead = idx.Head or idx.Neck or 1
	self.iJaw = idx.Jaw or self.iHead
	self.eyes = { idx.EyeL, idx.EyeR }
	self.primary, self.secondary = {}, {}
	for i, e in self.bones do
		if e.anim then
			table.insert(if PUSH_SHARE[e.name] then self.primary else self.secondary, e)
		end
	end
	for key in RIG_POSES do
		self.w[key] = 0
	end
end

function CustomerView:_initGeometry()
	local d, st = self.decoded, self.state
	local P, T = d.positions, d.tags
	-- dominant bone per vertex: queries and attached bits follow it
	self.dom = table.create(#P, self.iHead)
	if d.skin then
		for v, s in d.skin do
			local best, bw = self.iHead, -1
			for k, id in s.ids do
				if s.weights[k] > bw then
					best, bw = id, s.weights[k]
				end
			end
			self.dom[v] = best
		end
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local mouthSum, mouthN = ZERO, 0
	self.toothC, self.toothFront, self.toothBone = {}, {}, {}
	local toothSum, toothN = {}, {}
	local teethY, teethN = 0, 0
	for v, tag in T do
		local p = P[v]
		if tag == "face" or tag == "scalp" or tag == "ear" or tag == "nose" then
			lo, hi = lo:Min(p), hi:Max(p)
		end
		if tag == "mouth" then
			mouthSum += p
			mouthN += 1
		end
		local n = tonumber(string.match(tag, "^tooth(%d+)$"))
		if n then
			toothSum[n] = (toothSum[n] or ZERO) + p
			toothN[n] = (toothN[n] or 0) + 1
			self.toothFront[n] = math.min(self.toothFront[n] or math.huge, p.Z)
			self.toothBone[n] = self.dom[v]
		end
	end
	for n, s in toothSum do
		self.toothC[n] = s / toothN[n]
		teethY += self.toothC[n].Y
		teethN += 1
	end
	self.biteY = teethY / math.max(teethN, 1) -- where the two rows meet
	self.headC = if lo.X < math.huge then (lo + hi) * 0.5 else Vector3.new(0, 3, 0)
	self.mouthC = if mouthN > 0 then mouthSum / mouthN else Vector3.new(0, 2.48, -0.98) -- rig MouthCenter
	self.mouthBoneUsesJaw = self.iJaw ~= self.iHead
	self.faceCount = #st.face
end

-- The red ring round pimple i.
function CustomerView:_halo(i: number)
	self.skin:halo(i, self.skin:nearestCell(self.decoded.positions[self.state.pimples[i].v]), if i == 1 then 2.4 else 1.7)
end

-- The nose strip as the state has it: a new one, or none.
function CustomerView:_layStrip()
	if self.strip then
		self.strip:destroy() -- the last one, perhaps still falling
		self.strip = nil
	end
	if self.state.strip then
		local held = self.state.strip
		task.spawn(function() -- yields
			for _ = 1, 5 do -- no memory for it: a moment later there may be
				local strip = NoseStrip.new(self)
				if strip and (self.dead or strip.held ~= self.state.strip) then
					strip:destroy()
				else
					self.strip = strip
				end
				if strip then
					return
				end
				task.wait(1)
				if self.dead or self.state.strip ~= held then
					return
				end
			end
		end)
	end
end

-- The mask as a sheet, made while it dries. One try for each coat: without it Skin peels the picture.
function CustomerView:_makeSheet()
	self.sheetTried = true
	local run = (self.sheetRun or 0) + 1
	self.sheetRun = run
	task.spawn(function() -- yields
		self.skin:prepBare()
		local sheet = if self.sheetRun == run and not self.dead then MaskSheet.new(self) else nil
		if self.sheetRun == run and not self.dead then
			self.sheet = sheet
			self.skin.bare = if sheet then self.skin.bare else nil
		elseif sheet then
			sheet:destroy()
		end
	end)
end

function CustomerView:_dropSheet()
	self.sheetRun, self.sheetTried = (self.sheetRun or 0) + 1, false
	if self.sheet then
		self.sheet:destroy()
		self.sheet = nil
	end
	if self.skin then
		self.skin.bare = nil
		self.skin:unlift()
	end
end

function CustomerView:_initBits()
	local st, model = self.state, self.model
	local look = self.order.look
	self.pimpleBits = {}
	for i, p in st.pimples do
		local bump = newBit(model, Enum.PartType.Ball, Vector3.one * 0.1, look.skin:Lerp(C(240, 95, 110), 0.32))
		local tip = newBit(model, Enum.PartType.Ball, Vector3.one * 0.04, C(255, 248, 222))
		self.pimpleBits[i] = { bump = bump, tip = tip }
		if self.skin and not p.popped then
			self:_halo(i)
		end
	end
	if st.pimples[1] then -- the first one is the big one, and gets a patch once it is out
		-- Two white cloth strips on the tangent plane, one just above the other at the crossing.
		local size, white = Vector3.new(0.29, 0.012, 0.082), C(255, 255, 255)
		self.gauze = {
			{ newBit(model, Enum.PartType.Block, size, white, Enum.Material.SmoothPlastic), CFrame.new(0, 0.008, 0) },
			{ newBit(model, Enum.PartType.Block, size, white, Enum.Material.SmoothPlastic), CFrame.new(0, 0.021, 0) * CFrame.Angles(0, math.pi / 2, 0) },
		}
		for _, g in self.gauze do
			g[1].Transparency = 1
		end
	end
	self.blackBits = {}
	for i in st.blackheads do
		self.blackBits[i] = {
			plug = newBit(model, Enum.PartType.Cylinder, Vector3.new(0.09, 0.045, 0.045), C(48, 36, 30)),
			rim = newBit(model, Enum.PartType.Cylinder, Vector3.new(0.05, 0.085, 0.085), look.skin:Lerp(C(255, 225, 150), 0.45)), -- pale wax round it: a dark dot alone is lost on dark skin
		}
	end
	self.spinach = newBit(model, Enum.PartType.Block, LEAF.size, C(127, 230, 46))
	self.leaf = LEAF
	if st.food then
		task.spawn(growLeaf, self)
	end
end

----------------------------------------------------------------------------------------------------
-- Kinematics

function CustomerView:_place()
	self.cf = self.motion and self.motion.root or self.seat * CFrame.Angles(0, self.spin, 0)
	self.build.pivot(self.cf)
	self.face.pivot(self.cf)
end

-- Forward kinematics in data space; dl[i] maps a bind-pose data point onto the posed bone i.
function CustomerView:_kinematics()
	for _, e in self.bones do
		local localCF = CFrame.new(e.rel)
		if e.anim then
			localCF *= CFrame.new(e.xp + e.ride) * CFrame.Angles(e.xr.X, e.xr.Y, e.xr.Z)
		end
		e.T = if e.parent then self.bones[e.parent].T * localCF else localCF
		e.dl = e.T * CFrame.new(-e.pos)
	end
	table.clear(self.inv)
end

-- The body hangs off the chest. cupAt (world, set by Tools) is where the hand goes while they drink.
function CustomerView:_moveBody(dt: number)
	if self.body then
		self.body:setChair(self.motion and self.motion.sits or room:GetAttribute("Chair"))
		if Capes.get(room:GetAttribute("Cape")) ~= self.body.capeId then
			task.spawn(self.body.setCape, self.body, room:GetAttribute("Cape")) -- yields
		end
		local cup = self.cupAt and self.cf:PointToObjectSpace(self.cupAt)
		self.body:update(dt, self.cf, self.bones[self.iChest].dl, self.expr, cup, self.spin)
	end
end

function CustomerView:_world(i: number): CFrame
	return self.cf * self.bones[i].dl
end

-- World -> bind-pose data space through bone i (cached per frame).
function CustomerView:_invOf(i: number): CFrame
	local m = self.inv[i]
	if not m then
		m = self:_world(i):Inverse()
		self.inv[i] = m
	end
	return m
end

function CustomerView:_impulse(localPoint: Vector3, localVel: Vector3, scale: number)
	local pivot = self.bones[self.iNeck or self.iHead].pos
	local r = localPoint - pivot
	local w = r:Cross(localVel) * (PUSH_GAIN * scale / (r:Dot(r) + 0.3))
	if w.Magnitude > MAX_SPIN then
		w = w.Unit * MAX_SPIN
	end
	if self.heldTilt or self:isStill() then
		w *= HELD_PUSH
	elseif self.steady then
		w *= STEADY_PUSH
	end
	for _, e in self.primary do
		e.vr += w * PUSH_SHARE[e.name]
		if e.plim then
			e.vp += localVel * 0.02 * scale
		end
	end
	for _, e in self.secondary do
		e.vp -= localVel * 0.012 * e.gain * scale
	end
	if self.body then
		self.body:hit(localVel * scale)
	end
end

function CustomerView:_targets(dt: number)
	local t, w = self.t, self.w
	if self.t > self.exprUntil and self.expr ~= "idle" then
		if self.thenExpr then
			self.expr, self.exprUntil, self.thenExpr = self.thenExpr, self.t + self.thenSecs, nil
		else
			self.expr = "idle"
		end
	end
	local active = EXPR[self.expr]
	local p = self.personality
	local base = if p == "chill" then 0.25 elseif p == "sleepy" then 0.2 else 0
	local ease = math.min(1, dt * 10)
	-- the timer shows between their other faces; a massage melts it away, and brows being slit keep still
	local cross = if self.expr == "idle" or self.expr == "talk" then CROSS[Patience.zone(self.patience or 1)] * (1 - self.melt) else 0
	if self.brows.slits then
		cross *= 1 - (self.work or 0)
	end
	local grin = self.state.food and (self.expr == "idle" or self.expr == "talk") -- something in their teeth: they show it (closed lips hid the leaf)
	for key, cur in w do
		local target = if key == active or key == "neutral_idle" or (grin and key == "bite") then 1
			elseif key == "relaxed_massage" then base * (1 - cross)
			elseif key == "annoyed" then cross
			elseif key == "melted" then self.melt
			else 0
		w[key] = cur + (target - cur) * ease
	end

	-- procedural layers
	local period = if p == "sleepy" then 5.5 elseif p == "chill" then 4.6 else 3.8
	self.work = (self.work or 0) + ((if self:isStill() then 1 else self.workGoal or 0) - (self.work or 0)) * math.min(1, dt * 6)
	local still = 1 - 0.85 * self.work
	local breath = sin(t * 2 * math.pi / period) * (0.4 + 0.6 * still)
	local sway = noise(t * 0.23, self.chair) * still
	local talking = self.expr == "talk"
	local flap = Voice.mouth(self) or if talking then abs(sin(t * 13 + noise(t * 2.3) * 4)) * (0.55 + 0.45 * noise(t * 3.1, 7)) else 0
	local chinUp = if p == "vip" then 5 * RAD else 0

	if t > self.nextBlink then
		self.blinkT, self.nextBlink = t, t + (if p == "sleepy" then 3.5 else 1.8) + self.rng:NextNumber() * 3.5
	end
	local bt = (t - self.blinkT) / 0.14
	local blink = if bt >= 0 and bt <= 1 then sin(bt * math.pi) else 0
	local lidRest = if p == "sleepy" then 0.3 + 0.65 * self.droop elseif p == "chill" then 0.12 else 0
	lidRest = math.max(lidRest, self.melt * 0.6 + self.droop * 0.35)
	local lid = math.max(blink, lidRest)

	-- look target: explicit lookAt, else the spot being worked on, else the camera; plus saccades
	local target
	if t - self.lookT < 0.6 then
		target = self.lookTarget
	elseif t - self.lastHitT < 1.2 then
		target = self.lastHit
		local cam = Workspace.CurrentCamera
		if cam and target and (target - self:headPosition()).Magnitude < 1.6 then
			-- a spot on their own face: looking "at" it bowed the head away from the stylist mid-job
			target = target:Lerp(cam.CFrame.Position, 0.75)
		end
	else
		local cam = Workspace.CurrentCamera
		target = if cam then cam.CFrame.Position else self.cf * Vector3.new(0, 3, -4)
	end
	if t > self.nextSaccade then
		self.nextSaccade = t + 0.4 + self.rng:NextNumber() * 1.6
		self.saccade = Vector3.new(self.rng:NextNumber() - 0.5, self.rng:NextNumber() - 0.5, 0) * 0.25
	end
	target += self.saccade
	local aim = self:_invOf(self.iChest or self.iRoot) * target - self.headC
	local aimYaw = clamp(atan2(-aim.X, -aim.Z), -0.8, 0.8)
	local aimPitch = clamp(atan2(aim.Y, Vector2.new(aim.X, aim.Z).Magnitude), -0.5, 0.5)
	local headLocal = self:_invOf(self.iHead) * target

	for _, e in self.bones do
		if e.anim then
			local tr, tp = ZERO, ZERO
			for key, wk in w do
				if wk > 0.002 then
					local r, pp = e.poseR[key], e.poseP[key]
					if r then
						tr += r * wk
						tp += pp * wk
					end
				end
			end
			local n = e.name
			if PUSH_SHARE[n] then
				tr *= still
			end
			if n == "Chest" then
				tr += Vector3.new(breath * 1.5 * RAD, 0, 0)
				tp += Vector3.new(0, breath * 0.012, 0)
			elseif n == "Neck" then
				tr += Vector3.new(-self.droop * 0.42 + chinUp + breath * 0.6 * RAD, sway * 0.06, self.droop * 0.14 + sway * 0.03)
			elseif n == "Head" then
				local follow = (if p == "sleepy" then 0.12 else 0.3) * still
				tr += Vector3.new(aimPitch * follow + chinUp + (if talking then sin(t * 5) * 0.03 else 0), aimYaw * follow * 1.2, 0)
			elseif n == "Jaw" then
				tr += Vector3.new(-flap * 0.2 - (if p == "sleepy" then self.droop * 0.12 else 0)
					- (if self.expr == "drink" then 0.09 * math.max(0, sin(t * 7)) else 0), 0, 0) -- (a swallow every 0.9 s, as the gulps are heard)
			elseif n == "EyeL" or n == "EyeR" then
				if self.expr == "drink" then
					tr += Vector3.new(-self.droop * 0.3, 0, 0) -- no cross-eyed focus on the cup rim
				else
					local dd = headLocal - e.pos
					local yaw = atan2(-dd.X, -dd.Z)
					local pitch = atan2(dd.Y, Vector2.new(dd.X, dd.Z).Magnitude) - self.droop * 0.3
					tr += Vector3.new(pitch, yaw, 0)
				end
			elseif n == "LidUpperL" or n == "LidUpperR" then
				tr = tr:Lerp(Vector3.new(LID_CLOSED, 0, 0), lid)
			elseif n == "LidLowerL" or n == "LidLowerR" then
				tr = tr:Lerp(Vector3.new(LID_LOWER_CLOSED, 0, 0), blink * 0.8)
			elseif n == "LipLower" or n == "LipUpper" then
				tp += Vector3.new(0, if n == "LipLower" then -flap * 0.02 else flap * 0.012, 0)
			end
			if self.heldTilt and (n == "Neck" or n == "Head") then -- the hand decides; a trace of life stays
				tr = tr * 0.1 + self.heldTilt * (if n == "Neck" then HeadGrip.NECK else 1 - HeadGrip.NECK)
			end
			e.tr, e.tp = tr, tp
		end
	end
end

function CustomerView:_step(dt: number)
	-- chair spin follows state.spin; its acceleration flings the head (inertia)
	local target = if self.motion then self.motion.spin else self.state.spin or 0
	local spinAcc = (wrap(target - self.spin) * 220 - self.spinV * 28)
	self.spinV += spinAcc * dt
	self.spin = wrap(self.spin + self.spinV * dt)
	local fling = Vector3.new(0, -spinAcc * dt * (if self.heldTilt then 0.06 else 0.3), 0)

	local kMul, cMul = 1, 1
	if self.heldTilt then
		kMul, cMul = HELD_K, HELD_C
	elseif self.steady or self:isStill() or (self.work or 0) > 0.5 then
		kMul, cMul = STEADY_K, STEADY_C
	end
	local braced = self.t < (self.braceUntil or 0)
	for _, e in self.primary do
		if braced then
			e.vr, e.vp = ZERO, ZERO
		else
			e.vr += fling * PUSH_SHARE[e.name] + ((e.tr - e.xr) * (e.k * kMul) - e.vr * (e.c * cMul)) * dt
			e.xr += e.vr * dt
			e.xr, e.vr = clampVec(e.xr, e.vr, e.lim)
			if e.plim then
				e.vp += ((e.tp - e.xp) * (e.k * kMul) - e.vp * (e.c * cMul)) * dt
				e.xp += e.vp * dt
				e.xp, e.vp = clampVec(e.xp, e.vp, e.plim)
			end
		end
	end
	local W = ZERO
	for _, e in self.primary do
		W += e.vr
	end
	local dW = W - self.lastW
	self.lastW = W
	local headPos = self.bones[self.iHead].pos
	for _, e in self.secondary do
		if e.gain > 0 then
			e.vr -= dW * e.gain
			e.vp -= dW:Cross(e.pos - headPos) * e.gain
		end
		e.vr += ((e.tr - e.xr) * e.k - e.vr * e.c) * dt
		e.xr += e.vr * dt
		e.xr, e.vr = clampVec(e.xr, e.vr, e.lim)
		e.vp += ((e.tp - e.xp) * e.k - e.vp * e.c) * dt
		e.xp += e.vp * dt
		e.xp, e.vp = clampVec(e.xp, e.vp, e.plim)
	end
end

----------------------------------------------------------------------------------------------------
-- Personality

function CustomerView:_touched()
	local p = self.personality
	self.lastTouch = self.t
	if self:isStill() then
		return -- no giggle fling or jolt awake under a squeeze
	end
	if (p == "sleepy" or self.melt > 0.5) and self.droop > 0.45 then
		self.droop, self.melt = 0, math.min(self.melt, 0.3)
		self:express("surprised", 0.6)
		self:vocal("gasp", 0.6)
		self.bones[self.iNeck or self.iHead].vr += Vector3.new(4, 0, 0)
	elseif p == "ticklish" and self.t > self.tickleCD and self.rng:NextNumber() < 0.22 then
		self.tickleCD = self.t + 1.2
		local r = self.rng
		local w = Vector3.new(r:NextNumber(-3, 3), r:NextNumber(-7, 7), r:NextNumber(-5, 5))
		for _, e in self.primary do
			e.vr += w * PUSH_SHARE[e.name] * (if self.steady then STEADY_PUSH else 0.6)
		end
		self:express("happy", 0.9)
		self:vocal("giggle")
	end
end

function CustomerView:_personality(dt: number)
	local p, t = self.personality, self.t
	self.melt = math.max(0, self.melt - dt * 0.035)
	-- a good long massage sends anyone off to sleep
	local drowsy = self.melt > 0.5 and (self.state.massage or 0) >= 0.75
	if p ~= "sleepy" and not drowsy then
		self.droop = math.max(0, self.droop - dt * 0.25)
	end
	if p == "sleepy" or drowsy then
		if t - self.lastTouch > 2.5 or drowsy then
			self.droop = math.min(1, self.droop + dt * (if drowsy then 0.18 else 0.07))
		end
		if self.droop >= 1 and t > self.nextSnore then
			self.nextSnore = t + 2.8
			self:vocal("snore", 0.5)
		end
		if self.droop > 0.85 and not self:isStill() and self.rng:NextNumber() < dt * 0.12 then -- nodding-off jolt
			self.droop = 0.3
			self.bones[self.iNeck or self.iHead].vr += Vector3.new(5, 0, 0)
			self:express("surprised", 0.4)
		end
	elseif p == "chatty" and t > self.nextChat then
		self.nextChat = t + 5 + self.rng:NextNumber() * 6
		if self.expr == "idle" then
			Voice.say(self, nil, 1.5 + self.rng:NextNumber() * 2)
		end
	end
	-- waiting: a sidelong look now and then in the yellow, a grumble and a shake of the head in the red; never under a tool or a hand
	local zone = Patience.zone(self.patience or 1)
	if zone ~= "green" and t > self.nextHuff and self.expr == "idle" and (self.work or 0) < 0.1 and not self.heldTilt and self.droop < 0.45 then
		self.nextHuff = t + (if zone == "red" then 6 else 10) + self.rng:NextNumber() * 4
		self:express("annoyed", 1.4)
		if zone == "red" then
			self:vocal("grumble", 0.7)
			self.bones[self.iNeck or self.iHead].vr += Vector3.new(0, 6, 0)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Attached bits (pimples, blackheads, spinach)

function CustomerView:_bits(dt: number)
	local d, st, t = self.decoded, self.state, self.t
	local P, N = d.positions, d.normals
	local parts, cfs = self.moveParts, self.moveCFs
	table.clear(parts)
	table.clear(cfs)

	for i, p in st.pimples do
		local bit = self.pimpleBits[i]
		local v = p.v
		local pressure = self.squeeze[i] or 0
		if t - (self.squeezeT[i] or 0) > 0.25 then
			pressure *= math.max(0, 1 - dt * 6)
			self.squeeze[i] = pressure
		end
		local big = if i == 1 then 1.55 else 1
		local scale = big * (1 + 0.9 * pressure + sin(t * 32) * 0.05 * pressure)
		local visible = p.popped == false
		local pa = self.popAnim[i]
		if pa then
			local k = (t - pa) / 0.16
			visible = k < 1
			scale = big * (1 + 0.9 * pressure) * (1 + 0.4 * k) * (1 - k)
		end
		if visible and scale > 0.02 then
			local s = 0.1 * scale
			local n = N[v] or Vector3.zAxis
			local world = self:_world(self.dom[v]) * basis(P[v] + (if self.soft then self.soft:offset(v) else ZERO) - n * s * 0.18, n) -- a mound, with the white head filling most of it
			bit.bump.Size = Vector3.one * s
			bit.tip.Size = Vector3.one * (0.1 * (0.74 + 0.2 * pressure) * scale)
			bit.bump.Transparency, bit.tip.Transparency = 0, 0
			table.insert(parts, bit.bump)
			table.insert(cfs, world)
			table.insert(parts, bit.tip)
			table.insert(cfs, world * CFrame.new(0, s * 0.24, 0))
		elseif bit.bump.Transparency < 1 then
			bit.bump.Transparency, bit.tip.Transparency = 1, 1
		end
	end

	if self.gauze and st.pimples[1].popped then -- slapped on a moment after the pop
		local k = (t - (self.popAnim[1] or -10) - 0.5) / 0.12
		if k > 0 then
			local v = st.pimples[1].v
			local n = N[v] or Vector3.zAxis
			local on = self:_world(self.dom[v]) * basis(P[v] + (if self.soft then self.soft:offset(v) else ZERO) + n * 0.25 * math.max(0, 1 - k), n) * CFrame.Angles(0, math.pi / 4, 0)
			if not self.patched then
				self.patched = true
				for _, g in self.gauze do
					g[1].Transparency = 0
				end
				if self.popAnim[1] then
					Sfx.play("towel", on.Position, 0.35, 1.9)
				end
			end
			for _, g in self.gauze do
				table.insert(parts, g[1])
				table.insert(cfs, on * g[2])
			end
		end
	end

	for i, b in st.blackheads do
		local bit = self.blackBits[i]
		local part = bit.plug
		local v = b.v
		local slide, visible = 0, b.out == false
		local sp = self.suckP[i] or 0
		if sp > 0 then -- being drawn out by the wand: plug pokes up, wobbling
			if t - (self.suckPT[i] or 0) > 0.15 then
				sp = math.max(0, sp - dt * 3)
				self.suckP[i] = sp
			end
			slide = 0.09 * sp + sin(t * 40) * 0.006 * sp
		end
		local sa = self.suckAnim[i]
		if sa then
			local k = (t - sa) / 0.35
			visible = k < 1
			slide = 0.34 * k * k
		end
		visible = visible and not (self.sheet and self.sheet.shown) -- (the sheet has it)
		if visible and not (st.strip and State.alongStrip(st.head.positions[v])) then -- (it would poke through the paper)
			local n = N[v] or Vector3.zAxis
			local skin = self:_world(self.dom[v]) * CFrame.fromMatrix(P[v] + (if self.soft then self.soft:offset(v) else ZERO), n, n:Cross(Vector3.yAxis).Unit)
			part.Transparency, bit.rim.Transparency = 0, if b.out then 1 else 0 -- (the rim stays on the skin and goes as the plug flies)
			table.insert(parts, part)
			table.insert(cfs, skin * CFrame.new(slide - 0.03, 0, 0))
			table.insert(parts, bit.rim)
			table.insert(cfs, skin * CFrame.new(-0.017, 0, 0))
		elseif part.Transparency < 1 then
			part.Transparency, bit.rim.Transparency = 1, 1
		end
	end

	local food, pick = st.food, self.pickAnim
	local spot = food or (pick and pick.tooth)
	local c = spot and self.toothC[spot]
	if c then
		local k = if pick and not food then (t - pick.t) / 0.45 else 0
		local root, leaf = self:_leafRoot(spot), self.leaf
		if food and self.foodTug then
			-- pinched and pulled: the leaf stretches like a noodle from the tooth to the fingertip
			local a, b = root.Position, self.foodTug
			local out = b - a
			local len = clamp(out.Magnitude, 0.3, 0.9)
			local way = if out.Magnitude > 0.05 then out.Unit else root.LookVector
			self.spinach.Size = Vector3.new(leaf.size.X * (1 - len * 0.5), len, leaf.size.Z * 0.5)
			self.spinach.Transparency = 0
			table.insert(parts, self.spinach)
			local side = way:Cross(root.LookVector)
			side = if side.Magnitude > 0.05 then side.Unit else root.RightVector
			table.insert(cfs, CFrame.fromMatrix(a + way * (len * 0.5), side, -way)) -- (the leaf grows down its own -Y)
		elseif k < 1 then
			self.spinach.Size = leaf.size
			local fly = CFrame.new(0, 0.9 * k - 1.4 * k * k, -1.2 * k) * CFrame.Angles(k * 9, k * 5, 0)
			self.spinach.Transparency = k * k
			-- "over here": it flaps in their breath now and then
			local flap = if food and not GuiService.ReducedMotionEnabled then math.max(0, sin(t * 1.6)) * sin(t * 11) else 0
			table.insert(parts, self.spinach)
			table.insert(cfs, root * fly * CFrame.Angles(-0.1 * abs(flap), 0, 0.16 * flap) * CFrame.new(leaf.center))
		else
			self.spinach.Transparency, self.pickAnim = 1, nil
		end
	elseif self.spinach.Transparency < 1 then
		self.spinach.Transparency = 1
	end

	-- tooth gems: little neon studs that glint as they catch the light
	for n in st.gems or {} do
		local gc = self.toothC[n]
		if gc then
			local g = self.gemBits[n]
			if not g then
				g = newBit(self.model, Enum.PartType.Ball, Vector3.one * 0.05, C(120, 240, 255), Enum.Material.Neon)
				self.gemBits[n] = g
			end
			g.Color = C(120, 240, 255):Lerp(C(255, 140, 230), 0.5 + 0.5 * sin(t * 3 + n))
			table.insert(parts, g)
			table.insert(cfs, self:_world(self.toothBone[n]) * CFrame.new(gc.X, gc.Y, self.toothFront[n] - 0.012))
		end
	end

	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Fx.burst(kind) at a spot of the head as it is now, away from the skin.
function CustomerView:_burst(kind: string, dataPos: Vector3, n: Vector3, bone: number, count: number)
	local at = self:_world(bone) * basis(dataPos, n)
	Fx.burst(kind, at.Position, count, at.UpVector)
end

----------------------------------------------------------------------------------------------------
-- Frame

function CustomerView:_frame(dt: number, maxSteps: number, soft: boolean)
	if self.dead then
		return
	end
	debug.profilebegin("CustomerView")
	dt = math.min(dt, 0.1)
	self.t += dt
	self:_personality(dt)
	self:_targets(dt)
	if self.motion then
		self.motion:step(self) -- Gait: moves them, and layers its chest, neck and head on the bone targets
	end
	if self.onTargets then
		self.onTargets(dt) -- Reactions.luau layers squirm/sneeze/dizzy/giggle offsets onto the bone targets
	end
	self.acc += dt
	local steps = 0
	while self.acc >= DT and steps < maxSteps do
		self:_step(DT)
		self.acc -= DT
		steps += 1
	end
	if steps == maxSteps then
		self.acc = 0 -- behind after a hitch: drop the backlog (slow-mo) instead of spiralling
	end
	-- tongue stuck to the suction wand: stretch it out past its rig limits toward the wand, else snap back
	local pull = self.tonguePull
	local goal = ZERO
	if pull then
		local tip = self.bones[self.boneIndex.Tongue2 or self.iJaw].pos
		goal = self:_invOf(self.iJaw) * pull - tip
		if goal.Magnitude > 0.7 then
			goal = goal.Unit * 0.7
		end
	end
	self.tongueOff = self.tongueOff:Lerp(goal, math.min(1, dt * (if pull then 10 else 16)))
	for _, e in self.bones do
		if e.anim then
			if e.corner then -- the corners of the mouth ride halfway between skull and jaw, like the skin round them
				local jaw = self.bones[self.iJaw]
				local arm = e.pos - jaw.pos
				e.ride = (CFrame.Angles(jaw.xr.X, jaw.xr.Y, jaw.xr.Z) * arm - arm) * 0.5
			end
			local extra = if e.name == "Tongue1" then self.tongueOff * 0.45 elseif e.name == "Tongue2" then self.tongueOff * 0.55 else e.ride
			local p = e.xp + extra
			-- Transform writes are the costly part: skip bones that moved < 0.1 degree / 0.001 stud since the last write
			if (p - e.wp).Magnitude > 0.001 or (e.xr - e.wr).Magnitude > 0.0017 then
				e.wp, e.wr = p, e.xr
				local cf = CFrame.new(p) * CFrame.Angles(e.xr.X, e.xr.Y, e.xr.Z)
				for _, bone in e.insts do
					bone.Transform = cf
				end
			end
		end
	end
	if self.skin then
		local st = self.state
		self.skin:setMaskSet(if st.mask > 0 and not st.peeled then (self.t - self.maskT) / State.MASK_SET else 1)
	end
	self:_place()
	self:_kinematics()
	self:_moveBody(math.min(dt, maxSteps * DT))
	if self.soft then
		self.soft:step(math.min(dt, maxSteps * DT), soft and not (self.motion and self.motion.root)) -- asleep on the way
	end
	if self.hair then
		self.hair:damp((self.hairWetUntil or 0) > os.clock())
		self.hair:update(dt, self:_world(self.iHead))
	end
	self.shed:update(dt)
	self.brows:update(dt)
	self.lumps:update()
	if self.extras then
		self.extras:update(dt)
	end
	self.plugs:update()
	self:_bits(dt)
	if self.skin and (self.dotsOn or self.dotLevel) then
		self:_dots(dt)
	end
	if self.pores then
		self.pores:update(dt)
	end
	if self.strip then
		self.strip:update(dt)
		if self.strip.gone then
			self.strip = nil
		end
	end
	if self.sheet then
		self.sheet:update(dt)
		if self.sheet.gone then
			self.sheet = nil
		end
	elseif self.skin and not self.sheetTried and self.state.mask > 0 and not self.state.peeled
		and self:maskSetFraction() >= 0.5 and Quality.isFocus(self.chair) then
		self:_makeSheet()
	end
	if self.gloss then
		self:_glossUp()
	end
	if self.skin then
		self.skin:update(dt)
	end
	debug.profileend()
end

----------------------------------------------------------------------------------------------------
-- Public API (ARCHITECTURE.md)

function CustomerView:apply(op): boolean
	local st, t = self.state, op.t
	local before -- hair or brow cells as they were: what falls off depends on it
	if t == "brow" or (t == "cut" and self.hair) then
		before = {}
		for _, c in op.cells do
			before[c] = (if t == "brow" then st.brow else st.hair)[c]
		end
	end
	local foodBefore = st.food
	local stainBefore = if t == "brush" then st.teeth[op.tooth] else nil
	local pulled = if t == "vac" then State.pulled(st, op) else nil
	local stuck = if t == "peel" or t == "tug" then { pores = table.clone(st.pores), blackheads = {}, pimples = {} } else nil
	for _, list in if stuck then { "blackheads", "pimples" } else {} do
		for i, p in st[list] do
			stuck[list][i] = p.out == false or p.popped == false
		end
	end
	local changed = State.apply(st, op)
	if not changed then
		return false
	end
	local d = self.decoded
	if t == "cut" or t == "sweep" then
		self.shed:sync()
	end
	if t == "cut" and self.hair then
		self.hair:refresh(op.cells, before)
	elseif t == "brow" then
		self.brows:apply(op.cells, before)
		self:takeOffGlasses()
		local i = self.boneIndex[if BrowCut.at(op.cells[1]) == 1 then "BrowR" else "BrowL"]
		if i then
			self.bones[i].vp += Vector3.new(self.rng:NextNumber(-0.3, 0.3), self.rng:NextNumber(0.2, 0.8), 0) -- it twitches under the blade
		end
		self:express(if op.to == 0 then "bite" else "relaxed", 0.4) -- a nervous grin: poses that move the brows would spoil the cut
		if op.to == 0 and not BrowCut.slitsOf(self.order) then -- nobody asked for that: every partner sees them find out
			self:express("bite", 0.4, "surprised", 1.4)
			if self.t - (self.browGaspAt or -10) > 6 then
				self.browGaspAt = self.t
				self.bones[self.iNeck or self.iHead].vr += Vector3.new(4, 0, 0)
				self:vocal("gasp", 0.7)
			end
		end
	end
	if self.skin and SKIN_OPS[t] then
		if t == "peel" and self.sheet then
			self.sheet:off()
		elseif t == "peel" then
			self:_dropSheet()
			self.skin:startPeel()
		end
		self.flatPeel = if t == "peel" then nil else self.flatPeel
		if t == "peel" and self.t > 0 then -- (0: it happened before this view was there)
			self.gloss, self.glossAt = 0, self.t + 0.8
		end
		self.skin:sync()
	end
	if t == "makeup" and self.makeupWant then
		self:_drawMakeupGuide()
	end
	if SKIN_OPS[t] or t == "cut" then
		self.lumps:sync()
	end
	if CONTACT[t] then
		self:_touched()
	end
	if t == "makeup" and op.kind == "shadow" or t == "paint" and op.layer ~= "wash" then -- (mask or cream: it went through the frames)
		self:takeOffGlasses()
	end

	if t == "peel" or t == "pop" then
		for i, p in if self.skin then st.pimples else {} do
			if p.popped then
				self.skin:calm(i)
			end
		end
	end
	if t == "pop" then
		local p = st.pimples[op.i]
		local v, q = p.v, tonumber(p.popped) or 0.5
		self.popAnim[op.i] = self.t
		self:_burst("pop", d.positions[v], d.normals[v] or Vector3.zAxis, self.dom[v], 6 + math.floor(q * 10))
		if self.skin then
			self.skin:mark(self.skin:nearestCell(d.positions[v]), 1.4, 0.25 + (1 - q) * 0.35)
		end
		self:express("wince", 0.45, if q > 0.5 then "happy" else "annoyed", 1.2)
	elseif t == "suck" then
		local b = st.blackheads[op.i]
		self.suckAnim[op.i] = self.t
		local pos = self:_world(self.dom[b.v]) * d.positions[b.v]
		Sfx.play("suction_pop", pos, 0.8, 0.9 + self.rng:NextNumber() * 0.3)
		task.delay(0.3, function()
			if not self.dead then
				self:_burst("sparkle", d.positions[b.v], d.normals[b.v] or Vector3.zAxis, self.dom[b.v], 3)
			end
		end)
		self:express("surprised", 0.3, "happy", 0.6)
	elseif t == "vac" then
		self.pores:pull(pulled)
		self:takeOffGlasses()
	elseif t == "strip" then
		self:_layStrip()
		self:takeOffGlasses()
		self:express("surprised", 0.4, "relaxed", 1.2)
	elseif t == "tug" then
		local cells = {}
		for i, was in stuck.pores do
			if was ~= st.pores[i] then
				table.insert(cells, i)
			end
		end
		if self.pores then
			self.pores:pull(cells, true)
		end
		if st.strip then
			self:express("bite", 0.5)
		else
			if self.strip then
				self.strip:off()
			end
			self:express("wince", 0.35, "happy", 2.2)
			task.delay(0.3, self.vocal, self, "ooh", 0.8)
		end
	elseif t == "pick" then
		self.pickAnim = { t = self.t, tooth = foodBefore }
		self:express("happy", 1.2)
	elseif t == "peel" then
		local q = tonumber(st.peeled) or 1
		task.delay(0.15, self.vocal, self, if q >= 0.9 then "ooh" elseif q < 0.5 then "ouch" else "happy", 0.8)
		self:express("wince", 0.5, if q >= 0.9 then "happy" elseif q >= 0.5 then "relaxed" else "annoyed", if q >= 0.9 then 2.2 else 1)
		-- everything the mask pulled comes out with it
		for list, anim in { blackheads = if self.sheet then {} else self.suckAnim, pimples = self.popAnim } do
			for i, was in stuck[list] do
				if was and (st[list][i].out or st[list][i].popped) then
					anim[i] = self.t
				end
			end
		end
		if self.pores then
			local cells = {}
			for i, was in stuck.pores do
				if was ~= st.pores[i] then
					table.insert(cells, i)
				end
			end
			self.pores:pull(cells, self.sheet ~= nil) -- (they hang on the sheet)
		end
	elseif t == "paint" and op.layer == "mask" then
		self.maskT = self.t
		if self.sheet and self.sheet.offAt then
			self.sheetTried = false -- the last one is still falling
		else
			self:_dropSheet()
		end
	elseif t == "brush" then
		self:express("bite", 0.8)
		if stainBefore and stainBefore > 0 and st.teeth[op.tooth] <= 0 then
			self:_toothSparkle(op.tooth, 5)
			Sfx.play("ding", self:mouthPosition(), 0.6, 1.7 + self.rng:NextNumber() * 0.3)
		end
	elseif t == "gem" then
		self:_toothSparkle(op.tooth, 9)
		Sfx.play("ding", self:mouthPosition(), 0.8, 2.1)
		local grill = true
		for n = 1, 6 do
			grill = grill and st.gems[n] == true
		end
		if grill then
			self:vocal(if self.personality == "vip" then "happy" else "ooh", 1)
			self:express(if self.personality == "vip" then "happy" else "surprised", 2, "bite", 1.5)
		else
			self:express("bite", 0.9, "happy", 1)
		end
	elseif t == "towel" then
		self.melt = math.min(1, self.melt + 0.25)
		self:express("relaxed", 2.5)
	elseif t == "water" then
		self:slosh(12) -- (the last mouthful: partners and spectators see it too)
		Sfx.play("spill_splash", self:mouthPosition(), 0.4, 1.2)
		self:express("drink", 1.4, "happy", 1)
	elseif t == "massage" then
		self.melt = math.min(1, self.melt + 0.05 + op.amt)
		if self.expr ~= "talk" then
			self:express(if self.melt > 0.6 then "melt" else "relaxed", 1.5)
		end
	elseif t == "slap" or t == "bump" then
		local at = if typeof(op.at) == "Vector3" then op.at else self.headC
		local vel = if typeof(op.v) == "Vector3" then op.v else ZERO
		self:_impulse(at, vel, if t == "slap" then 1.3 else 1)
		if self.extras then
			self.extras:hit(t, at, vel) -- glasses fly off
		end
		if self.soft then -- shockwave through the jelly face (at/v are in the seat frame)
			self.soft:shock(self.cf * at, self.cf:VectorToWorldSpace(vel) * (if t == "slap" then 1 else 0.4))
		end
		if t == "slap" then
			self:express(if at.X < 0 then "slapL" else "slapR", 0.35, "annoyed", 2.2)
			self:handprint(at)
			self.droop, self.melt = 0, 0
		elseif vel.Magnitude > 18 then
			self:express("knocked", 0.5, "surprised", 0.6)
		elseif vel.Magnitude > 8 then
			self:express("surprised", 0.6)
		end
	elseif t == "mistake" then
		self:express("annoyed", 1.6)
	end
	Voice.onOp(self, op)
	return true
end

-- Ray in world space against the posed head; tries the head and jaw frames, then refines through the hit
-- vertex's own bone (nose, cheeks, lips...).
function CustomerView:_cast(origin: Vector3, dir: Vector3, bone: number)
	local inv = self:_invOf(bone)
	local face, p, bary, a, b, c = self.mesh:RaycastLocal(inv * origin, inv:VectorToWorldSpace(dir))
	if not face then
		return nil
	end
	local ia, ib, ic = self.idToIndex[a], self.idToIndex[b], self.idToIndex[c]
	if not (ia and ib and ic) then
		return nil
	end
	local v = if bary.X >= bary.Y and bary.X >= bary.Z then ia elseif bary.Y >= bary.Z then ib else ic
	return v, p, bary, ia, ib, ic
end

function CustomerView:raycast(origin: Vector3, dir: Vector3)
	local best, bestDist
	local function try(bone)
		local v, p, bary, ia, ib, ic = self:_cast(origin, dir, bone)
		if not v then
			return
		end
		local vb = self.dom[v]
		if vb ~= bone then
			local v2, p2, bary2, ia2, ib2, ic2 = self:_cast(origin, dir, vb)
			if v2 and self.dom[v2] == vb then
				v, p, bary, ia, ib, ic, bone = v2, p2, bary2, ia2, ib2, ic2, vb
			end
		end
		local world = self:_world(bone)
		local pos = world * p
		local dist = (pos - origin).Magnitude
		if not bestDist or dist < bestDist then
			local N = self.decoded.normals
			local n = (N[ia] or ZERO) * bary.X + (N[ib] or ZERO) * bary.Y + (N[ic] or ZERO) * bary.Z
			n = if n.Magnitude > 1e-6 then world:VectorToWorldSpace(n).Unit else -dir.Unit
			local slope = dir.Unit:Dot(n)
			if self.soft and slope < -0.25 then -- the ray met the resting face: slide along it to the dented one
				local off = self.soft:offset(ia) * bary.X + self.soft:offset(ib) * bary.Y + self.soft:offset(ic) * bary.Z
				pos += dir.Unit * clamp(world:VectorToWorldSpace(off):Dot(n) / slope, -0.3, 0.3)
			end
			best = { pos = pos, normal = n, vertex = v, tag = self.decoded.tags[v], dist = dist }
			bestDist = dist
		end
	end
	try(self.iHead)
	if self.iJaw ~= self.iHead then
		try(self.iJaw)
	end
	if best then
		self.lastHit, self.lastHitT = best.pos, self.t
	end
	return best
end

-- World point mapped into bind space through bone i, cached per query.
function CustomerView:_pt(worldPos: Vector3, bone: number): Vector3
	local q = self.pts[bone]
	if not q then
		q = self:_invOf(bone) * worldPos
		self.pts[bone] = q
	end
	return q
end

function CustomerView:hairCells(worldPos: Vector3, radius: number): { number }
	local p = self:_invOf(self.iHead) * worldPos
	if self.hair then
		return self.hair:cellsNear(p, radius)
	end
	local out, P = {}, self.decoded.positions
	for cell, v in self.state.scalp do
		if (P[v] - p).Magnitude <= radius then
			table.insert(out, cell)
		end
	end
	return out
end

-- What a snip at a world point leaves: {[new length] = cells}. trim = what hair that is already short loses (nil = all),
-- then nothing goes below the `least` length; scissors stop at what was ordered. over = go on that much further (State.OVERCUT).
-- free = down to `least` whatever was ordered (Orders.LEVELLED).
function CustomerView:hairSnip(worldPos: Vector3, radius: number, trim: number?, least: number, over: number?, free: boolean?): { [number]: { number } }
	local floors = if trim and not free then self:_goals() else nil
	if over then
		if not floors then
			return {} -- no haircut ordered: every snip is one too many already
		end
		if not self.overFloors then
			self.overFloors = {}
			for cell, goal in floors do
				self.overFloors[cell] = math.max(0, goal - over)
			end
		end
		floors = self.overFloors
	end
	if self.hair then
		return self.hair:snip(self:_invOf(self.iHead) * worldPos, radius, trim, floors or least)
	end
	local groups = {}
	for _, c in self:hairCells(worldPos, radius) do
		local h = self.state.hair[c] or 0
		local len = math.max(if floors then floors[c] else least, math.floor((h - (trim or 1)) * 50) / 50)
		if h > len then
			groups[len] = groups[len] or {}
			table.insert(groups[len], c)
		end
	end
	return groups
end

-- The hanging strand under a camera ray, as a raycast() result with tag "hair"; nil = none, or the skin is in front of it.
function CustomerView:hairHit(origin: Vector3, dir: Vector3, skin)
	if not self.hair then
		return nil
	end
	local head = self:_world(self.iHead)
	local at, out, cell = self.hair:hit(head:PointToObjectSpace(origin), head:VectorToObjectSpace(dir.Unit))
	if not at then
		return nil
	end
	local pos = head * at
	local dist = (pos - origin).Magnitude
	if skin and skin.dist < dist - 0.1 then
		return nil
	end
	return { pos = pos, normal = head:VectorToWorldSpace(out), vertex = self.state.scalp[cell], tag = "hair", dist = dist }
end

-- Height of the hair over a scalp vertex (studs).
function CustomerView:hairDepth(vertex: number): number
	if not self.hair then
		return 0
	end
	if not self.cellOfVertex then
		self.cellOfVertex = {}
		for cell, v in self.state.scalp do
			self.cellOfVertex[v] = cell
		end
	end
	local cell = self.cellOfVertex[vertex]
	return if cell then self.hair:depth(cell) else 0
end

function CustomerView:faceCells(worldPos: Vector3, radius: number): { number }
	table.clear(self.pts)
	local out, P, dom, r2 = {}, self.decoded.positions, self.dom, radius * radius
	for cell, v in self.state.face do
		local dv = P[v] - self:_pt(worldPos, dom[v])
		if dv:Dot(dv) <= r2 then
			table.insert(out, cell)
			if #out >= 200 then
				break
			end
		end
	end
	return out
end

function CustomerView:_nearest(list, flag: string, worldPos: Vector3, radius: number, lift: number): number?
	table.clear(self.pts)
	local P, N = self.decoded.positions, self.decoded.normals
	local best, bd = nil, radius
	for i, e in list do
		if e[flag] == false then
			local v = e.v
			local d = (P[v] + (N[v] or ZERO) * lift - self:_pt(worldPos, self.dom[v])).Magnitude
			if d <= bd then
				best, bd = i, d
			end
		end
	end
	return best
end

function CustomerView:hasPimple(): boolean
	for _, p in self.state.pimples do
		if not p.popped then
			return true
		end
	end
	return false
end

-- The first pimple still to pop, where it is now (the lesson's ring goes round it).
function CustomerView:pimplePosition(): Vector3?
	for _, p in self.state.pimples do
		if not p.popped then
			return self:_world(self.dom[p.v]) * self.decoded.positions[p.v]
		end
	end
	return nil
end

function CustomerView:pimpleAt(worldPos: Vector3, radius: number): number?
	return self:_nearest(self.state.pimples, "popped", worldPos, radius + 0.14, 0.03) -- (a generous catch: a pimple is a small thing to hit)
end

function CustomerView:blackheadAt(worldPos: Vector3, radius: number): number?
	local i = self:_nearest(self.state.blackheads, "out", worldPos, radius + 0.02, 0)
	return if i and self.state.strip and State.alongStrip(self.state.head.positions[self.state.blackheads[i].v]) then nil else i -- a strip is over it
end

function CustomerView:toothAt(worldPos: Vector3, radius: number): number?
	table.clear(self.pts)
	local best, bd = nil, radius
	for n, c in self.toothC do
		local d = (c - self:_pt(worldPos, self.toothBone[n])).Magnitude
		if d <= bd then
			best, bd = n, d
		end
	end
	return best
end

-- Teeth under a brush as the stylist sees it: a narrow column, tall enough for both rows (the nose hides the upper one,
-- and depth along the view ray does not matter).
function CustomerView:teethNear(worldPos: Vector3, view: CFrame): { number }
	local out = {}
	for n in self.toothC do
		local d = (self:toothPosition(n) :: Vector3) - worldPos
		if (d:Dot(view.RightVector) / 0.24) ^ 2 + (d:Dot(view.UpVector) / 0.45) ^ 2 <= 1 then
			table.insert(out, n)
		end
	end
	return out
end

-- The mask is off: a gloss runs over the fresh skin, from the forehead down to the chin, with a chime. Once for each peel.
local GLOSS = { Vector3.new(0.45, 3.5, -0.8), Vector3.new(0.05, 3.5, -1), Vector3.new(0.62, 2.85, -0.8), Vector3.new(0, 2.95, -1.1), Vector3.new(-0.42, 3.45, -0.8),
	Vector3.new(0.35, 2.4, -0.9), Vector3.new(-0.58, 2.85, -0.8), Vector3.new(0, 2.2, -0.9) }
function CustomerView:_glossUp()
	local sheet, n = self.sheet, self.gloss
	if n == 0 and (if sheet then not sheet.thrownAt or self.t < sheet.thrownAt + 0.15 else self.t < self.glossAt) then
		return -- (still in front of the face)
	elseif n == 0 then
		self.glossAt = self.t
		Sfx.play("chandelier_chime", self:headPosition(), 0.6, 1.15)
	elseif self.t < self.glossAt + n * 0.07 then
		return
	end
	n += 1
	local v = self.state.face[self.skin:nearestCell(GLOSS[n])]
	self:_burst("gloss", self.decoded.positions[v], self.decoded.normals[v] or Vector3.zAxis, self.dom[v], 1)
	if n == 3 or n == 6 then
		Sfx.play("ding", self:headPosition(), 0.25, if n == 3 then 1.6 else 2)
	end
	self.gloss = if n < #GLOSS then n else nil
end

function CustomerView:mouthPosition(): Vector3
	local c = self.mouthC
	return (self:_world(self.iHead) * c):Lerp(self:_world(self.iJaw) * c, 0.5)
end

function CustomerView:headPosition(): Vector3
	return self:_world(self.iHead) * self.headC
end

-- Farthest point of this customer's posed head along a world-space normal.
-- A pad can touch the nose even when its working point aims at the cheek.
function CustomerView:towelSupport(axis: Vector3): number
	local n, d = self.cf:VectorToObjectSpace(axis), self.decoded
	local center = self.bones[self.iHead].dl * self.headC
	local far = 0
	for i, p in d.positions do
		local tag = d.tags[i]
		if tag == "torso" or tag == "collar" or (tag == "neck" and p.Y < 1.95) then
			continue
		end
		local skin = d.skin[i]
		local point = ZERO
		for j, id in skin.ids do
			point += (self.bones[id].dl * p) * skin.weights[j]
		end
		local dist = n:Dot(point - center)
		if self.soft and dist > far - 0.4 then
			dist += n:Dot(self.bones[self.dom[i]].dl:VectorToWorldSpace(self.soft:offset(i)))
		end
		far = math.max(far, dist)
	end
	return far
end

-- Extra (not in the contract): explicit eye/head look target, e.g. the active hand. Lasts 0.6 s per call.
function CustomerView:lookAt(worldPos: Vector3)
	self.lookTarget, self.lookT = worldPos, self.t
end

function CustomerView:push(worldPos: Vector3, worldVelocity: Vector3)
	self:_impulse(self.cf:PointToObjectSpace(worldPos), self.cf:VectorToObjectSpace(worldVelocity), 1)
	local speed = worldVelocity.Magnitude
	if speed > 10 and self.expr ~= "surprised" then
		self:express("surprised", 0.5)
	end
	if speed > 2 then
		self:_touched()
	end
end

function CustomerView:setSteadied(on: boolean)
	self.steady = on and true or false
end

-- (Grip) A hand holds the head at this tilt (HeadGrip: radians, neck and head together); nil = let go.
function CustomerView:setHeld(tilt: Vector3?)
	self.heldTilt = tilt
end

-- A tool is on them: they hold still (head follow, sway and expression nods fade out); breathing, blinks and jelly stay.
function CustomerView:setWorking(on: boolean)
	self.workGoal = if on then 1 else 0
end

function CustomerView:express(name: string, seconds: number?, thenName: string?, thenSeconds: number?)
	if not EXPR[name] then
		return
	end
	self.expr, self.exprUntil = name, self.t + (seconds or 1.5)
	self.thenExpr, self.thenSecs = if thenName and EXPR[thenName] then thenName else nil, thenSeconds or 1
end

-- A spot is being lined up, squeezed or plucked: they sit still for it. (A sneeze still goes off.)
function CustomerView:holdStill()
	self.stillUntil = self.t + 0.5
end

function CustomerView:isStill(): boolean
	return self.t < (self.stillUntil or 0)
end

-- A strip is being pulled off their nose: neck and head freeze where they are. Any give moves the strip under the fingers, which
-- moves the pull, which moves the head again.
function CustomerView:brace()
	self:holdStill()
	self.braceUntil = self.t + 0.25
end

function CustomerView:setSqueeze(i: number, pressure: number)
	if not self.state.pimples[i] then
		return
	end
	if pressure > 0 then
		self:holdStill()
	end
	self.squeeze[i], self.squeezeT[i] = clamp(pressure, 0, 1), self.t
	self.poppingUntil = self.t + 0.35 -- keep the fingers visible as the spot bursts
end

----------------------------------------------------------------------------------------------------
-- Extras for Tools (not in the original contract; see ARCHITECTURE.md "Service feel")

-- Stripe what is left of the ordered makeup zone, so "eyeshadow goes here" needs no words. kind nil = off.
function CustomerView:handprint(at: Vector3)
	if self.skin then
		self.skin:handprint(if at.X < 0 then -1 else 1)
	end
end

function CustomerView:takeOffGlasses(): boolean
	return self.extras ~= nil and self.extras:takeOff("glasses")
end

-- Photo time: no red "still too long" tint and no makeup stripes until posing(false).
function CustomerView:posing(on: boolean)
	if on then
		self:clearGuides()
		if self.hair then
			self.hair:recentre()
		end
	end
	self.isPosing = on
end

-- Every hint of what is left to do goes, at once: a photo may follow, or this view may not be drawn again for a while.
function CustomerView:clearGuides()
	self:setHairGuide(false)
	self:setMakeupGuide(nil)
	self:setBrowGuide(false)
	self.dotsOn, self.dotLevel = false, nil
	if self.skin then
		self.skin:setDots({})
		self.skin:update(0)
	end
end

-- The cover photo shows the face: foam and mask still on come off this client's picture. Call it once the visit is scored.
function CustomerView:tidy()
	local st = self.state
	st.rinsed, st.peeled = true, st.peeled or 0
	self:_dropSheet()
	self.gloss = nil
	if self.skin then
		self.skin.peelY, self.skin.peelManual = nil, nil
		self.skin:sync(true)
		self.skin:update(0) -- draw it now
	end
	if self.hair then
		self.hair:recentre()
	end
	self.lumps:sync()
end

-- Tint the slits still to be cut in the ordered brows.
function CustomerView:setBrowGuide(on: boolean)
	if not self.isPosing then
		self.brows:setGuide(if on then BrowCut.slitsOf(self.order) else nil)
	end
end

function CustomerView:setDotGuide(on: boolean)
	-- shortcut: "high" only, the glow freezes phones ~100 ms a pick-up (Skin.setDots redraws the whole face); paint it in bands to give it back
	self.dotsOn = on and not self.isPosing and Quality.tier == "high"
end

-- The face still wants cream (every frame it is held): left = 1 bare .. 0 rubbed in, all over.
function CustomerView:wantCream(left: number)
	if self.isPosing then
		return
	elseif self.skin and Quality.tier == "high" then
		self.creamLeft, self.creamAt = left, self.t
	else
		self.lumps:want(left)
	end
end

-- The blue glow on what is still to do: it fades with the rubbing, and what is done goes out in under half a second.
local DOT_STEP = 0.12 -- the image is redrawn no more often than this
function CustomerView:_dots(dt: number)
	self.dotClock = (self.dotClock or DOT_STEP) + dt
	if self.dotClock < DOT_STEP then
		return
	end
	self.dotClock = 0
	local st, goal = self.state, {}
	if self.dotsOn then
		local cleared = select(2, State.dotsLeft(st))
		for _, c in State.plugCells(st, true) do
			goal[c] = 1
		end
		for i, b in st.blackheads do
			local c = st.cellAt[b.v]
			if goal[c] and not b.out then
				goal[c] = 1 - (self.suckP[i] or 0)
			end
		end
		if cleared then -- ticked off: the few still in there are nobody's job
			table.clear(goal)
		end
		for i, p in st.pimples do
			local c = st.cellAt[p.v]
			if not p.popped and not (st.mask > 0 and not st.peeled) then
				goal[c] = 1 - (self.squeeze[i] or 0)
			end
		end
		if self.creamLeft and self.t - self.creamAt < 0.2 and not Orders.creamed(st) then
			for _, c in self.lumps.wantCells do
				goal[c] = math.max(goal[c] or 0, self.creamLeft)
			end
		end
	end
	local was, now, cells, changed = self.dotLevel or {}, {}, {}, false
	for c, g in goal do
		now[c] = math.max(math.ceil(g * 5) / 5, (was[c] or 0) - 0.34)
	end
	for c, k in was do
		if not goal[c] and k > 0.34 then
			now[c] = k - 0.34
		end
		changed = changed or now[c] ~= k
	end
	for c, k in now do
		changed = changed or was[c] ~= k
		if k > 0 then
			table.insert(cells, c)
		end
	end
	if changed then
		self.skin:setDots(cells, now)
	end
	self.dotLevel = if next(now) then now else nil
end

function CustomerView:setMakeupGuide(kind: string?, color: number?)
	if self.isPosing then
		return
	end
	local key = if kind then kind .. tostring(color) else nil
	if key == self.makeupGuide then
		return
	end
	self.makeupGuide, self.makeupWant = key, if kind then { kind, color } else nil
	self:_drawMakeupGuide()
end

function CustomerView:_drawMakeupGuide()
	local want = self.makeupWant
	local kind, color = if want then want[1] else nil, if want then want[2] else nil
	local left = if want then Orders.makeupLeft(self.state, kind, color) else nil
	if self.skin then
		self.skin:setGuide(kind, if want then self.state.zones[kind] else nil, left)
	else
		self.lumps:setGuide(left)
	end
end

-- The middle of what is still to paint, one cheek or eye after the other; nil = nothing left.
function CustomerView:makeupPosition(kind: string, color: number): Vector3?
	local sides, P = { { ZERO, 0 }, { ZERO, 0 } }, self.decoded.positions
	for c in Orders.makeupLeft(self.state, kind, color) do
		local v = self.state.face[c]
		local s = sides[if kind == "lips" or P[v].X < 0 then 1 else 2]
		s[1] += self:_world(self.dom[v]) * P[v]
		s[2] += 1
	end
	local s = if sides[1][2] > 0 then sides[1] else sides[2]
	return if s[2] > 0 then s[1] / s[2] else nil
end

-- A sound from this customer's mouth, in their own voice. kind = a ReactionRules.VOICE key.
function CustomerView:vocal(kind: string, volume: number?, pitch: number?)
	Voice.react(self, kind, volume, pitch)
end

function CustomerView:_toothSparkle(n: number, count: number)
	local c = self.toothC[n]
	if c then
		self:_burst("tooth", Vector3.new(c.X, c.Y, self.toothFront[n] - 0.02), Vector3.new(0, 0.3, -1).Unit, self.toothBone[n], count)
	end
end

-- Is this point on the mouth of somebody with food stuck in there, or behind the leaf as the stylist sees it? A bare hand there goes for the
-- leaf: it does not pinch, wipe or take hold of the head.
function CustomerView:foodAt(worldPos: Vector3): boolean
	local at, cam = self:foodPosition(), Workspace.CurrentCamera
	if not at then
		return false
	elseif (worldPos - self:mouthPosition()).Magnitude < 0.65 then
		return true
	end
	local ray = if cam then worldPos - cam.CFrame.Position else ZERO
	return ray.Magnitude > 0.1 and (at - cam.CFrame.Position):Cross(ray.Unit).Magnitude < 0.35 and (worldPos - at).Magnitude < 1.5
end

-- Where the leaf of tooth n is stuck: between the two rows, at the front. It hangs from the upper one (1 to 6), also for the tooth below: from the
-- lower row it went through the lip and the beard, and dropped with the jaw.
function CustomerView:_leafRoot(n: number): CFrame
	n = if n > 6 and self.toothC[n - 6] then n - 6 else n
	local c = self.toothC[n]
	return self:_world(self.toothBone[n]) * CFrame.new(c.X, self.biteY, self.toothFront[n] - 0.01)
end

-- The middle of the leaf in their teeth; nil = none.
function CustomerView:foodPosition(): Vector3?
	local n = self.state.food
	return if n and self.toothC[n] then self:_leafRoot(n) * LEAF.mid else nil
end

function CustomerView:toothPosition(n: number): Vector3?
	local c = self.toothC[n]
	return c and (self:_world(self.toothBone[n]) * Vector3.new(c.X, c.Y, self.toothFront[n]))
end

-- Blackhead i being drawn out by the vacuum (0..1); decays when not refreshed.
function CustomerView:setSuck(i: number, p: number)
	if self.state.blackheads[i] then
		self.suckP[i], self.suckPT[i] = clamp(p, 0, 1), self.t
	end
end

-- Tongue stuck to something at worldPos (nil lets go: it snaps back with a wobble).
function CustomerView:tongueTo(worldPos: Vector3?)
	if not worldPos and self.tonguePull then
		local i1, i2 = self.boneIndex.Tongue1, self.boneIndex.Tongue2
		for _, i in { i1, i2 } do
			if i and self.bones[i].anim then
				self.bones[i].vr += Vector3.new(self.rng:NextNumber(-14, 14), self.rng:NextNumber(-10, 10), 0)
			end
		end
	end
	self.tonguePull = worldPos
end

-- Spinach pinched and pulled toward worldPos (nil = let go or plucked).
function CustomerView:tugFood(worldPos: Vector3?)
	self.foodTug = worldPos
end

-- The ordered length of every scalp cell, and the shortest and longest that will do; nil if no haircut was ordered.
function CustomerView:_goals(): ({ number }?, { number }?, { number }?)
	for _, s in self.order.services do
		if s.kind == "haircut" then
			local plan = Orders.hairPlan(self.state.head, self.state.scalp, s.style) -- as the score reads it, not this face's morph
			return plan.at, plan.low, plan.high
		end
	end
	return nil
end

-- While scissors are out: tint hair longer than the ordered style red, shorter blue. What is too long also glows.
function CustomerView:setHairGuide(on: boolean)
	if self.isPosing then
		return
	end
	local goals, low, high
	if on then
		goals, low, high = self:_goals()
	end
	if self.hair then
		self.hair:setGuide(goals, low, high)
	else
		self.lumps:setGoals(high)
	end
end

-- The level on the scissors: the patches it cuts glow in its colour, nothing else does. nil = scissors without levels.
function CustomerView:setHairPick(guard: number?)
	local hair = self.hair
	if not hair or self.isPosing then
		return
	end
	hair:setPick(guard, guard and require(script.Parent:WaitForChild("Ui")).GUARD[guard])
end

-- Orders.hairRange at a scalp vertex for the ordered style (nil if no haircut was ordered).
function CustomerView:hairTargetAt(vertex: number): (number?, number?, number?)
	for _, s in self.order.services do
		if s.kind == "haircut" then
			return Orders.hairRange(s.style, self.state.head.normals[vertex])
		end
	end
	return nil
end

-- Is this point of the face (a hit's vertex) under a mask that holds everything? Through a thinner one dots still glow (State.plugCells), and tools reach them.
function CustomerView:maskOver(vertex: number?): boolean
	local st = self.state
	return vertex ~= nil and not st.peeled and st.mask >= State.MASK_ENOUGH and st.cellAt[vertex] ~= nil
end

function CustomerView:maskSetFraction(): number
	return clamp((self.t - self.maskT) / State.MASK_SET, 0, 1)
end

-- Client-only skin looks (each player sees their own; the state op is what scores). Both go for the whole face, wherever the water lands.
function CustomerView:rinseTo(frac: number)
	if self.skin then
		self.skin:rinseTo(frac)
	end
	self.lumps:rinseTo(frac)
end

function CustomerView:soak(amount: number)
	self.lumps:splash()
	if self.skin then
		self.skin:wet(amount)
	end
end

-- Water comes back out of the mouth: n drops off the lips, the rest down the chin and the clothes.
function CustomerView:slosh(n: number)
	local head, mouth = self:_world(self.iHead), self:mouthPosition()
	local out = head.LookVector
	local chin = mouth - head.UpVector * 0.3
	Fx.burst("gush", mouth + out * 0.08, n, out + head.UpVector * 0.5)
	Fx.burst("trickle", chin + out * 0.08, n * 0.6, out - Vector3.yAxis)
	self.lumps:splash(self:_invOf(self.iHead) * chin, 0.36)
	if self.skin then
		self.skin:wet(0.6)
	end
end

-- Temporary red mark (suction hickey) at a world point.
function CustomerView:markAt(worldPos: Vector3, radiusScale: number, amount: number)
	if self.skin then
		self.skin:mark(self.skin:nearestCell(self:_invOf(self.iHead) * worldPos), radiusScale, amount)
	end
end

-- The mask peeled this far by a hand at this world point, which took hold of the skin at `grab`; nil = it drops back.
function CustomerView:peelTo(frac: number?, hand: Vector3?, grab: Vector3?)
	if self.sheet and frac then
		self.sheet:pull(frac, hand, grab)
	elseif self.sheet then
		self.sheet:lay()
	elseif self.skin and not (frac and hand) then
		self.skin:peelTo(nil)
		self.flatPeel = nil
	elseif self.skin then -- no sheet: the painted mask slides off, from the same side
		local inv, flat = self:_invOf(self.iHead), self.flatPeel
		local h = inv * hand
		if not flat or not flat.way and flat.held ~= grab then -- (let go of before it began: from the new spot)
			flat = { held = grab, from = h, grab = MaskSheet.angles(inv * (grab or hand)), spots = {} }
			for _, v in self.state.face do
				table.insert(flat.spots, MaskSheet.angles(self.decoded.positions[v]))
			end
			self.flatPeel = flat
		end
		local drag = Vector2.new(h.X - flat.from.X, h.Y - flat.from.Y)
		if not flat.way and (drag.Magnitude > 0.07 or frac > 0.06) then
			flat.way = MaskSheet.toward(flat.spots, flat.grab, if drag.Magnitude > 0.02 then drag.Unit else Vector2.zero)
		end
		if flat.way then
			self.skin:peelTo(frac, flat.way)
		end
	end
end

-- Driven internally from RunService.PreSimulation; kept for the contract.
function CustomerView:update(_dt: number) end

function CustomerView:destroy()
	if self.dead then
		return
	end
	self.dead = true
	self.conn:Disconnect()
	if self.skin then
		self.skin:destroy()
	end
	if self.hair then
		self.hair:destroy()
	end
	self.brows:destroy()
	if self.strip then
		self.strip:destroy()
	end
	if self.sheet then
		self.sheet:destroy()
	end
	if self.extras then
		self.extras:destroy()
	end
	freePieces(self.pieces, self.mesh)
	self.model:Destroy()
end

return CustomerView
