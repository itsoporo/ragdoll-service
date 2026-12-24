-- Tools: chunky Part-built tool models on each station, grab/drop, and each tool's behaviour turning
-- hand contact into CustomerState ops (applied locally at once, sent to the server in batches).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local BrowCut = require(Shared:WaitForChild("BrowCut"))
local State = require(Shared:WaitForChild("CustomerState"))

local Hands = require(script.Parent.Hands)
local Sfx = require(script.Parent.Sfx)
local CameraRig = require(script.Parent.CameraRig)
local Input = require(script.Parent.Input)
local ClipperModel = require(script.Parent.ClipperModel)

local Tools = {}

local hooks = {
	send = function(_chair, _op) end, -- (chair, op): apply locally + send
	sendOnly = function(_chair, _op) end, -- (chair, op): send without local apply
	toast = function(_text) end,
	meter = function(_p, _lo, _hi) end, -- p=nil hides
	event = function(_name) end, -- tutorial events
}

function Tools.init(h)
	for k, v in h do
		hooks[k] = v
	end
end

----------------------------------------------------------------------------------------------------
-- Model building. Tool space: pivot at the grip, working tip toward -Z, +Y up.
local function add(model, shape, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	p.Parent = model
	return p
end

local BALL, CYL, BLOCK, WEDGE = Enum.PartType.Ball, Enum.PartType.Cylinder, Enum.PartType.Block, Enum.PartType.Wedge
local NEON, METAL, GLASS = Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Glass
local C = Color3.fromRGB
local function at(x, y, z)
	return CFrame.new(x, y, z)
end
local UPCYL = CFrame.Angles(0, 0, math.pi / 2) -- cylinder axis X -> Y
local FWDCYL = CFrame.Angles(0, math.pi / 2, 0) -- cylinder axis X -> Z
-- Grip helpers. Grip space = rig.json Grip attachment on the Palm (right hand, palm -Y, fingers -Z).
local function aim(dir: Vector3, up: Vector3?)
	return CFrame.lookAlong(Vector3.zero, dir.Unit, up or Vector3.yAxis)
end
-- tripod pen grip: shaft rests in the thumb-index web and points forward-down past the fingertips
local PENCIL = CFrame.new(-0.12, 0.05, 0) * aim(Vector3.new(-0.25, -0.55, -0.8)) * CFrame.new(0, 0, 0.15)

local DEFS = {}
-- def fields: build(model) -> parts table | grip (tool pivot in hand-grip space) | tip (tool space) |
-- rest (pivot on the bench spot) | pose | gap (hover distance from the surface while touching)
DEFS.clippers = {
	pose = "grip_clippers",
	grip = aim(Vector3.new(-0.8, -0.45, -0.45)),
	tip = Vector3.new(0, -0.05, -0.72),
	rest = at(0, 0.27, 0) * CFrame.Angles(0, 0.3, 0) * CFrame.Angles(0.06, 0, 0), -- on the pad by its heel, nose up: the long guards clear the bench
	gap = 0.02,
	build = function(m)
		if ClipperModel.ready() then
			return ClipperModel.fill(m, CFrame.identity)
		end
		-- until the meshes are made, and if they cannot be
		add(m, BLOCK, Vector3.new(0.34, 0.3, 1.0), at(0, 0, -0.1), C(40, 170, 170))
		add(m, BALL, Vector3.new(0.34, 0.3, 0.34), at(0, 0, 0.4), C(40, 170, 170))
		add(m, BLOCK, Vector3.new(0.36, 0.06, 0.5), at(0, 0.16, -0.1), C(255, 220, 80)) -- racing stripe
		add(m, BLOCK, Vector3.new(0.4, 0.12, 0.14), at(0, -0.02, -0.65), C(200, 205, 215), METAL)
		for i = -2, 2 do
			add(m, BLOCK, Vector3.new(0.05, 0.08, 0.1), at(i * 0.075, -0.06, -0.74), C(230, 230, 240), METAL)
		end
		add(m, CYL, Vector3.new(0.3, 0.08, 0.08), FWDCYL + Vector3.new(0, 0, 0.62), C(30, 30, 30))
		local light = add(m, BALL, Vector3.new(0.08, 0.08, 0.08), at(0.1, 0.16, 0.2), C(90, 255, 120), NEON)
		-- clip-on guard comb under the blades: taller = longer cut (resized for the chosen guard while held)
		local guard = add(m, BLOCK, Vector3.new(0.42, 0.1, 0.3), at(0, -0.13, -0.6), C(40, 40, 50), nil, { Transparency = 0.25 })
		return { light = light, guard = guard }
	end,
}
DEFS.scissors = {
	pose = "grip_scissors",
	grip = aim(Vector3.new(-0.2, -0.35, -1)),
	tip = Vector3.new(0, 0, -0.75),
	rest = at(0, 0.06, 0) * CFrame.Angles(0, -0.4, 0),
	gap = 0.03,
	build = function(m)
		local a = add(m, WEDGE, Vector3.new(0.05, 0.1, 0.75), at(-0.03, 0, -0.38), C(210, 215, 225), METAL)
		local b = add(m, WEDGE, Vector3.new(0.05, 0.1, 0.75), at(0.03, 0, -0.38), C(210, 215, 225), METAL)
		add(m, BALL, Vector3.new(0.09, 0.09, 0.09), at(0, 0.02, -0.02), C(255, 200, 60), METAL)
		local la = add(m, CYL, Vector3.new(0.06, 0.26, 0.26), UPCYL + Vector3.new(-0.14, 0, 0.2), C(255, 120, 40))
		local lb = add(m, CYL, Vector3.new(0.06, 0.26, 0.26), UPCYL + Vector3.new(0.14, 0, 0.2), C(255, 120, 40))
		return { bladeA = a, bladeB = b, loopA = la, loopB = lb }
	end,
	-- open/close the blades around the pivot screw
	animate = function(parts, pivot, amount)
		local ang = 0.35 * (1 - amount)
		parts.bladeA.CFrame = pivot * CFrame.Angles(0, ang, 0) * at(-0.03, 0, -0.38)
		parts.bladeB.CFrame = pivot * CFrame.Angles(0, -ang, 0) * at(0.03, 0, -0.38)
		parts.loopA.CFrame = pivot * CFrame.Angles(0, ang, 0) * (UPCYL + Vector3.new(-0.14, 0, 0.2))
		parts.loopB.CFrame = pivot * CFrame.Angles(0, -ang, 0) * (UPCYL + Vector3.new(0.14, 0, 0.2))
	end,
}
DEFS.spray = {
	pose = "grip_clippers",
	grip = aim(Vector3.new(0, -0.3, -1), Vector3.new(-1, 0, 0)),
	tip = Vector3.new(0, 0.55, -0.35),
	rest = at(0, 0.45, 0),
	gap = 0.9,
	build = function(m)
		add(m, CYL, Vector3.new(0.7, 0.45, 0.45), UPCYL + Vector3.new(0, 0, 0), C(120, 200, 255), GLASS, { Transparency = 0.3 })
		add(m, CYL, Vector3.new(0.2, 0.4, 0.4), UPCYL + Vector3.new(0, -0.25, 0), C(80, 160, 240))
		add(m, BLOCK, Vector3.new(0.2, 0.22, 0.5), at(0, 0.45, -0.1), C(250, 250, 250))
		add(m, BLOCK, Vector3.new(0.08, 0.22, 0.08), at(0, 0.28, -0.25), C(250, 90, 140))
		add(m, CYL, Vector3.new(0.12, 0.08, 0.08), FWDCYL + Vector3.new(0, 0.5, -0.38), C(40, 40, 40))
		return {}
	end,
}
DEFS.towel = {
	pose = "massage_knead",
	grip = at(0, 0.12, 0.05),
	tip = Vector3.new(0, -0.1, -0.35),
	rest = at(0, 0.12, 0),
	gap = 0.06,
	build = function(m)
		add(m, BLOCK, Vector3.new(0.75, 0.18, 0.75), at(0, 0, -0.1), C(250, 250, 255))
		add(m, BLOCK, Vector3.new(0.77, 0.19, 0.12), at(0, 0, -0.3), C(120, 190, 255))
		add(m, BLOCK, Vector3.new(0.77, 0.19, 0.12), at(0, 0, 0.1), C(120, 190, 255))
		return {}
	end,
}
DEFS.foam = {
	pose = "grip_clippers",
	grip = aim(Vector3.new(0, -0.3, -1), Vector3.new(-1, 0, 0)),
	tip = Vector3.new(0, 0.55, -0.4),
	rest = at(0, 0.4, 0),
	gap = 0.25,
	build = function(m)
		add(m, CYL, Vector3.new(0.7, 0.42, 0.42), UPCYL, C(255, 170, 210))
		add(m, CYL, Vector3.new(0.12, 0.44, 0.44), UPCYL + Vector3.new(0, 0.1, 0), C(255, 255, 255))
		add(m, CYL, Vector3.new(0.2, 0.12, 0.12), UPCYL + Vector3.new(0, 0.45, 0), C(255, 255, 255))
		add(m, BLOCK, Vector3.new(0.14, 0.1, 0.4), at(0, 0.55, -0.18), C(255, 255, 255))
		local bubble = add(m, BALL, Vector3.new(0.16, 0.16, 0.16), at(0, 0.56, -0.42), C(255, 255, 255), nil, { Transparency = 0.2 })
		return { bubble = bubble }
	end,
}
DEFS.rinse = {
	pose = "grip_clippers",
	grip = aim(Vector3.new(-0.7, -0.5, -0.5)),
	tip = Vector3.new(0, -0.05, -0.75),
	rest = at(0, 0.16, 0),
	gap = 0.7,
	build = function(m)
		add(m, CYL, Vector3.new(0.75, 0.2, 0.2), FWDCYL + Vector3.new(0, 0, -0.1), C(200, 205, 215), METAL)
		add(m, CYL, Vector3.new(0.1, 0.42, 0.42), FWDCYL + Vector3.new(0, 0, -0.55), C(200, 205, 215), METAL)
		add(m, CYL, Vector3.new(0.02, 0.36, 0.36), FWDCYL + Vector3.new(0, 0, -0.61), C(120, 200, 255), NEON)
		add(m, CYL, Vector3.new(0.5, 0.12, 0.12), FWDCYL + Vector3.new(0, -0.05, 0.45), C(60, 120, 220))
		return {}
	end,
}
DEFS.suction = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.82),
	rest = at(0, 0.12, 0),
	gap = 0.02,
	build = function(m)
		add(m, CYL, Vector3.new(0.8, 0.22, 0.22), FWDCYL + Vector3.new(0, 0, -0.1), C(250, 250, 255))
		add(m, CYL, Vector3.new(0.25, 0.14, 0.14), FWDCYL + Vector3.new(0, 0, -0.62), C(180, 240, 255), GLASS, { Transparency = 0.4 })
		add(m, BALL, Vector3.new(0.16, 0.16, 0.16), at(0, 0, -0.76), C(180, 240, 255), GLASS, { Transparency = 0.4 })
		local light = add(m, BLOCK, Vector3.new(0.06, 0.04, 0.2), at(0, 0.11, 0), C(90, 255, 160), NEON)
		return { light = light }
	end,
	-- collection jar on the bench; a clear tube runs from the wand into it (see the tube code below)
	decor = function(m, spot)
		add(m, CYL, Vector3.new(0.5, 0.42, 0.42), spot * at(-0.55, 0.25, 0.4) * UPCYL, C(210, 240, 255), GLASS, { Transparency = 0.55 })
		add(m, CYL, Vector3.new(0.06, 0.46, 0.46), spot * at(-0.55, 0.52, 0.4) * UPCYL, C(250, 250, 255))
		add(m, CYL, Vector3.new(0.02, 0.4, 0.4), spot * at(-0.55, 0.01, 0.4) * UPCYL, C(90, 200, 255), NEON)
	end,
}
local JAR = at(-0.55, 0.52, 0.4) -- suction jar mouth, relative to the suction spot
DEFS.extractor = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.78),
	rest = at(0, 0.05, 0),
	gap = 0.02,
	build = function(m)
		add(m, CYL, Vector3.new(1.3, 0.07, 0.07), FWDCYL + Vector3.new(0, 0, -0.1), C(200, 205, 215), METAL)
		add(m, CYL, Vector3.new(0.02, 0.14, 0.14), UPCYL + Vector3.new(0, 0, -0.76), C(200, 205, 215), METAL)
		add(m, CYL, Vector3.new(0.02, 0.12, 0.12), UPCYL + Vector3.new(0, 0, 0.56), C(200, 205, 215), METAL)
		add(m, CYL, Vector3.new(0.4, 0.1, 0.1), FWDCYL + Vector3.new(0, 0, 0.05), C(255, 120, 160))
		return {}
	end,
}
DEFS.maskbrush = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.85),
	rest = at(0, 0.06, 0),
	gap = 0.02,
	build = function(m)
		add(m, CYL, Vector3.new(0.9, 0.08, 0.08), FWDCYL + Vector3.new(0, 0, 0), C(190, 130, 80), Enum.Material.Wood)
		add(m, BLOCK, Vector3.new(0.22, 0.06, 0.1), at(0, 0, -0.5), C(200, 205, 215), METAL)
		add(m, BLOCK, Vector3.new(0.24, 0.05, 0.28), at(0, 0, -0.68), C(120, 210, 120))
		return {}
	end,
	-- the mask jar stays on the bench next to the brush
	decor = function(m, spot)
		add(m, CYL, Vector3.new(0.4, 0.5, 0.5), spot * at(0.45, 0.2, 0.35) * UPCYL, C(110, 200, 110))
		add(m, CYL, Vector3.new(0.05, 0.42, 0.42), spot * at(0.45, 0.42, 0.35) * UPCYL, C(150, 240, 140))
	end,
}
DEFS.cream = {
	pose = "apply_cream",
	stays = true, -- the jar stays; the hand gets a dollop on two fingers
	grip = at(-0.12, 0.2, -0.38),
	tip = Vector3.new(0, -0.05, -0.15),
	rest = at(0, 0.18, 0),
	gap = 0.02,
	build = function(m)
		add(m, CYL, Vector3.new(0.3, 0.5, 0.5), UPCYL, C(250, 250, 255))
		add(m, CYL, Vector3.new(0.1, 0.54, 0.54), UPCYL + Vector3.new(0, 0.18, 0), C(180, 220, 255))
		add(m, BALL, Vector3.new(0.3, 0.18, 0.3), at(0, 0.27, 0), C(255, 255, 255))
		return {}
	end,
	buildHeld = function(m)
		add(m, BALL, Vector3.new(0.22, 0.12, 0.3), at(0, -0.05, -0.15), C(255, 255, 255))
		return {}
	end,
}
DEFS.toothbrush = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, -0.06, -0.85),
	rest = at(0, 0.06, 0),
	gap = 0.02,
	build = function(m)
		add(m, BLOCK, Vector3.new(0.1, 0.07, 1.1), at(0, 0, -0.25), C(90, 190, 255))
		add(m, BLOCK, Vector3.new(0.11, 0.1, 0.22), at(0, -0.06, -0.72), C(255, 255, 255))
		add(m, BLOCK, Vector3.new(0.11, 0.04, 0.1), at(0, -0.09, -0.72), C(120, 230, 200))
		return {}
	end,
}
DEFS.lipstick = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.5),
	rest = at(0, 0.3, 0) * CFrame.Angles(math.pi / 2, 0, 0),
	gap = 0.01,
	color = true,
	build = function(m)
		add(m, CYL, Vector3.new(0.4, 0.16, 0.16), FWDCYL + Vector3.new(0, 0, 0), C(230, 185, 60), METAL)
		local bullet = add(m, CYL, Vector3.new(0.2, 0.12, 0.12), FWDCYL + Vector3.new(0, 0, -0.3), C(205, 30, 60))
		local nub = add(m, BALL, Vector3.new(0.12, 0.12, 0.12), at(0, 0, -0.4), C(205, 30, 60))
		return { colorParts = { bullet, nub } }
	end,
}
DEFS.blush = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.85),
	rest = at(0, 0.1, 0),
	gap = 0.03,
	color = true,
	build = function(m)
		add(m, CYL, Vector3.new(0.8, 0.1, 0.1), FWDCYL + Vector3.new(0, 0, -0.05), C(40, 40, 40))
		add(m, BLOCK, Vector3.new(0.14, 0.14, 0.12), at(0, 0, -0.5), C(230, 185, 60), METAL)
		local head = add(m, BALL, Vector3.new(0.32, 0.32, 0.4), at(0, 0, -0.7), C(255, 110, 180))
		return { colorParts = { head } }
	end,
}
DEFS.shadow = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.8),
	rest = at(0, 0.06, 0),
	gap = 0.01,
	color = true,
	build = function(m)
		add(m, CYL, Vector3.new(0.85, 0.07, 0.07), FWDCYL + Vector3.new(0, 0, -0.1), C(250, 250, 250))
		local head = add(m, BALL, Vector3.new(0.12, 0.08, 0.2), at(0, 0, -0.62), C(125, 40, 110))
		return { colorParts = { head } }
	end,
}
DEFS.trimmer = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.82),
	rest = at(0, 0.09, 0),
	gap = 0.01,
	build = function(m)
		add(m, CYL, Vector3.new(0.85, 0.16, 0.16), FWDCYL + Vector3.new(0, 0, -0.05), C(255, 120, 90))
		add(m, BALL, Vector3.new(0.16, 0.16, 0.16), at(0, 0, 0.37), C(255, 120, 90))
		add(m, CYL, Vector3.new(0.06, 0.18, 0.18), FWDCYL + Vector3.new(0, 0, -0.42), C(255, 220, 80))
		add(m, BLOCK, Vector3.new(0.07, 0.05, 0.3), at(0, 0, -0.6), C(200, 205, 215), METAL)
		add(m, BLOCK, Vector3.new(0.05, 0.1, 0.05), at(0, 0, -0.78), C(230, 230, 240), METAL) -- narrow blade: one stroke, one slit
		return {}
	end,
}
DEFS.browpencil = {
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -0.8),
	rest = at(0, 0.05, 0),
	gap = 0.01,
	build = function(m)
		add(m, CYL, Vector3.new(1.0, 0.08, 0.08), FWDCYL + Vector3.new(0, 0, -0.1), C(110, 70, 50))
		add(m, CYL, Vector3.new(0.1, 0.09, 0.09), FWDCYL + Vector3.new(0, 0, 0.42), C(230, 185, 60), METAL)
		add(m, CYL, Vector3.new(0.12, 0.05, 0.05), FWDCYL + Vector3.new(0, 0, -0.66), C(225, 180, 130))
		add(m, BALL, Vector3.new(0.05, 0.05, 0.12), at(0, 0, -0.74), C(60, 40, 35))
		return {}
	end,
}
DEFS.cup = {
	pose = "hold_glass",
	grip = aim(Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0)) * at(0, 0, 0.05),
	tip = Vector3.new(0, 0.3, -0.15),
	rest = at(0, 0.3, 0),
	gap = 0.1,
	build = function(m)
		add(m, CYL, Vector3.new(0.55, 0.4, 0.4), UPCYL, C(255, 255, 255))
		add(m, CYL, Vector3.new(0.12, 0.42, 0.42), UPCYL + Vector3.new(0, 0.05, 0), C(80, 170, 255))
		local water = add(m, CYL, Vector3.new(0.03, 0.36, 0.36), UPCYL + Vector3.new(0, 0.24, 0), C(120, 200, 255), GLASS, { Transparency = 0.2 })
		return { water = water }
	end,
	decor = function(m, spot)
		-- water cooler
		add(m, BLOCK, Vector3.new(0.9, 1.4, 0.9), spot * at(-1.2, 0.7, 0.1), C(240, 240, 245))
		add(m, CYL, Vector3.new(1.0, 0.8, 0.8), spot * at(-1.2, 1.9, 0.1) * UPCYL, C(120, 200, 255), GLASS, { Transparency = 0.35 })
		add(m, BLOCK, Vector3.new(0.12, 0.12, 0.2), spot * at(-1.2, 1.1, -0.5), C(80, 140, 255))
	end,
}

function Tools.def(id)
	return DEFS[id]
end

local function buildModel(id: string, held: boolean?)
	local def = DEFS[id]
	local m = Instance.new("Model")
	m.Name = id
	local parts
	if held and def.buildHeld then
		parts = def.buildHeld(m)
	else
		parts = def.build(m)
	end
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Size = Vector3.new(0.05, 0.05, 0.05)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.CFrame = CFrame.new()
	pivot.Parent = m
	m.PrimaryPart = pivot
	return m, parts
end

-- For remote hands: tool index (Config.TOOLS order) -> model, grip
function Tools.factory(index: number)
	local t = Config.TOOLS[index]
	if not t or not DEFS[t.id] then
		return nil
	end
	local m = buildModel(t.id, DEFS[t.id].stays)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	return m, DEFS[t.id].grip
end

function Tools.indexOf(id: string)
	for i, t in Config.TOOLS do
		if t.id == id then
			return i
		end
	end
	return 0
end

----------------------------------------------------------------------------------------------------
-- Stations
local folder = Instance.new("Folder")
folder.Name = "SalonTools"
folder.Parent = workspace

local stations = {} -- [chair] = {[id] = entry}; entry = {id, chair, model, parts, looks, restCF, locked, heldBy}; looks = its parts and those of its jar
local unlocked = {}

local function isUnlocked(t)
	if not t.unlock or t.unlock == "" then
		return true
	end
	return unlocked[t.unlock] == true
end

-- A padlock as long as a finger, standing on the near edge of the tool's pad and leaning back to face the stylist.
local function padlock(parent, spot)
	local m = Instance.new("Model")
	m.Name = "Padlock"
	local cf = spot * at(0, 0.26, 0.46) * CFrame.Angles(-0.5, 0, 0)
	local brass, steel, hole = C(255, 196, 40), C(70, 70, 82), C(45, 35, 30)
	add(m, BLOCK, Vector3.new(0.4, 0.32, 0.15), cf, brass)
	for _, x in { -0.12, 0.12 } do
		add(m, CYL, Vector3.new(0.2, 0.07, 0.07), cf * at(x, 0.24, 0) * UPCYL, steel)
		add(m, BALL, Vector3.new(0.07, 0.07, 0.07), cf * at(x, 0.34, 0), steel)
	end
	add(m, CYL, Vector3.new(0.24, 0.07, 0.07), cf * at(0, 0.34, 0), steel)
	add(m, CYL, Vector3.new(0.02, 0.11, 0.11), cf * at(0, 0.03, 0.075) * FWDCYL, hole)
	add(m, BLOCK, Vector3.new(0.045, 0.12, 0.02), cf * at(0, -0.05, 0.075), hole)
	m.Parent = parent
end

local function visibleParts(model)
	local out = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Pivot" then
			table.insert(out, p)
		end
	end
	return out
end

-- Not bought yet: a solid grey stand-in with a padlock. No price: the supply truck sells it, once the day is over.
local function setLocked(entry, locked)
	entry.locked = locked
	for _, p in entry.looks do
		if not p:GetAttribute("Color0") then
			p:SetAttribute("Color0", p.Color)
			p:SetAttribute("Transparency0", p.Transparency)
			p:SetAttribute("Material0", p.Material.Name)
		end
		local color: Color3 = p:GetAttribute("Color0")
		local light = 0.3 + 0.35 * (0.3 * color.R + 0.59 * color.G + 0.11 * color.B) -- light and dark parts still tell the shape
		p.Color = if locked then Color3.new(light, light, light + 0.03) else color
		p.Transparency = if locked then 0 else p:GetAttribute("Transparency0")
		p.Material = if locked then Enum.Material.SmoothPlastic else Enum.Material[p:GetAttribute("Material0")]
	end
	local tag = entry.model:FindFirstChild("LockTag")
	if locked and not tag then
		padlock(entry.model, entry.spot)
		tag = Instance.new("BillboardGui")
		tag.Name = "LockTag"
		tag.Size = UDim2.fromOffset(400, 28)
		tag.StudsOffset = Vector3.new(0, 0.6, 0)
		tag.AlwaysOnTop = false
		tag.Enabled = false -- shown while you point at the tool (one over every bench was noise)
		tag.Adornee = entry.model.PrimaryPart
		local l = Instance.new("TextLabel")
		l.AnchorPoint, l.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
		l.Size, l.AutomaticSize = UDim2.fromScale(0, 1), Enum.AutomaticSize.X
		l.BackgroundColor3 = C(40, 40, 50)
		l.BackgroundTransparency = 0.2
		l.TextColor3 = C(255, 255, 255)
		l.FontFace = require(script.Parent:WaitForChild("Ui")).F.key
		l.TextSize = 17
		local u = Config.UNLOCK_BY_ID[entry.tool.unlock]
		l.Text = entry.tool.name .. (if u then " · supply truck, end of day " .. u.day else " · locked")
		local pad = Instance.new("UIPadding", l)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
		Instance.new("UICorner", l).CornerRadius = UDim.new(0.5, 0)
		l.Parent = tag
		tag.Parent = entry.model
	elseif not locked and tag then
		tag:Destroy()
		entry.model.Padlock:Destroy()
	end
end

-- The modelled clippers take the place of the Part-built ones as soon as they are made.
local function swapClippers()
	local ok, ready = pcall(ClipperModel.load)
	if not (ok and ready) then
		if not ok then
			warn("[Tools] clippers:", ready)
		end
		return
	end
	for _, list in stations do
		local entry = list.clippers
		local m, home = entry.model, entry.model.Parent
		m.Parent = nil -- it comes back as a new model, so MetaUI puts the tool skin on
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p ~= m.PrimaryPart then
				p:Destroy()
			end
		end
		entry.parts = ClipperModel.fill(m, m:GetPivot())
		entry.looks = visibleParts(m)
		setLocked(entry, entry.locked)
		m.Parent = home
	end
end

function Tools.buildStations()
	for chair in Config.CHAIRS do
		stations[chair] = {}
		local station = Instance.new("Model")
		station.Name = "Station" .. chair
		for _, t in Config.TOOLS do
			local def = DEFS[t.id]
			if def then
				local spot = Config.toolCFrame(chair, t)
				local model, parts = buildModel(t.id)
				local restCF = spot * def.rest
				model:PivotTo(restCF)
				if def.animate then
					def.animate(parts, restCF, 0)
				end
				model.Parent = station
				local looks = visibleParts(model)
				if def.decor then
					local decor = Instance.new("Model")
					decor.Name = t.id .. "Decor"
					def.decor(decor, spot)
					for _, p in decor:GetChildren() do
						p.CanQuery = false
						if t.id ~= "cup" then -- the water cooler is furniture
							table.insert(looks, p)
						end
					end
					decor.Parent = station
				end
				local entry = { id = t.id, chair = chair, model = model, parts = parts, looks = looks, spot = spot, restCF = restCF, tool = t }
				stations[chair][t.id] = entry
				if t.id == "suction" then
					entry.jarPos, entry.jar, entry.tube = (spot * JAR).Position, {}, {}
					for i = 1, 8 do
						entry.tube[i] = add(station, CYL, Vector3.new(0.2, 0.07, 0.07), CFrame.new(), C(200, 235, 255), GLASS, { Transparency = 0.45, CanQuery = false, CastShadow = false })
						table.insert(looks, entry.tube[i])
					end
					entry.tubeUntil = math.huge -- draw once at rest
				end
				setLocked(entry, not isUnlocked(t))
			end
		end
		station.Parent = folder
	end
	task.spawn(swapClippers)
end

function Tools.setUnlocked(map)
	unlocked = map or {}
	for _, list in stations do
		for _, entry in list do
			setLocked(entry, not isUnlocked(entry.tool))
		end
	end
end

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = C(255, 240, 120)
highlight.DepthMode = Enum.HighlightDepthMode.Occluded
highlight.Parent = folder

-- Ray against resting tools of a chair. Returns entry, distance.
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
-- Called every frame: reuse the scratch tables and only hand the engine a new filter list when it changed.
local pickList, pickByModel, pickSent = {}, {}, {}
function Tools.pick(origin: Vector3, dir: Vector3, chair: number)
	local list, byModel = pickList, pickByModel
	table.clear(list)
	table.clear(byModel)
	for _, entry in stations[chair] or {} do
		if not entry.heldBy then
			table.insert(list, entry.model)
			byModel[entry.model] = entry
		end
	end
	local same = #list == #pickSent
	for i = 1, #list do
		if not same or list[i] ~= pickSent[i] then
			same = false
			break
		end
	end
	if not same then
		table.clear(pickSent)
		table.move(list, 1, #list, 1, pickSent)
		rayParams.FilterDescendantsInstances = list
	end
	local res = workspace:Raycast(origin, dir, rayParams)
	if not res then
		-- generous: nearest tool within a small radius of the ray
		local best, bestD = nil, 0.45
		for _, entry in byModel do
			local p = entry.restCF.Position
			local tAlong = (p - origin):Dot(dir.Unit)
			if tAlong > 0 then
				local d = ((origin + dir.Unit * tAlong) - p).Magnitude
				if d < bestD then
					best, bestD = entry, d
				end
			end
		end
		return best, best and (best.restCF.Position - origin).Magnitude
	end
	local m = res.Instance:FindFirstAncestorOfClass("Model")
	while m and not byModel[m] do
		m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
	end
	return m and byModel[m], res.Distance
end

local hoverTag
function Tools.hover(entry)
	local tag = entry and entry.model:FindFirstChild("LockTag")
	if tag ~= hoverTag then
		if hoverTag then
			hoverTag.Enabled = false
		end
		if tag then
			tag.Enabled = true
		end
		hoverTag = tag
	end
	highlight.Adornee = entry and entry.model or nil
	highlight.OutlineColor = if entry and entry.locked then C(255, 90, 90) else C(255, 240, 120)
end

-- hand.held = entry; entry.heldBy = hand
function Tools.grab(hand, entry)
	if entry.locked then
		local u = Config.UNLOCK_BY_ID[entry.tool.unlock]
		hooks.toast(entry.tool.name .. " is locked. " .. (if u then "The supply truck sells " .. u.name .. " at the end of day " .. u.day else "It comes with an upgrade") .. ".")
		Sfx.play("grumble", nil, 0.5)
		return false
	end
	if hand.held then
		Tools.drop(hand)
	end
	local def = DEFS[entry.id]
	entry.heldBy = hand
	hand.held = entry
	if def.stays then
		hand.heldModel = buildModel(entry.id, true)
		hand.heldModel.Parent = folder
		Hands.attachTool(hand, hand.heldModel, def.grip, false)
	else
		Hands.attachTool(hand, entry.model, def.grip, false)
	end
	Sfx.play("grab", entry.restCF.Position, 0.8, 0.95 + math.random() * 0.1)
	CameraRig.bob(0.03)
	Tools.onGrab(entry)
	hooks.event("grab:" .. entry.id)
	return true
end

-- Drop returns the tool to its station with a little hop.
function Tools.drop(hand)
	local entry = hand.held
	if not entry then
		return
	end
	hand.held = nil
	Hands.attachTool(hand, nil)
	if hand.heldModel then
		hand.heldModel:Destroy()
		hand.heldModel = nil
	end
	entry.heldBy = nil
	if entry.parts and entry.parts.water then
		entry.parts.water.Transparency = 0.2 -- refill the cup
	end
	local from = entry.model:GetPivot()
	local to = entry.restCF
	local def = DEFS[entry.id]
	if entry.tube then
		entry.tubeUntil = os.clock() + 0.5 -- keep the tube following the hop home
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.35 and not entry.heldBy do
			local a = (os.clock() - t0) / 0.35
			local hop = math.sin(a * math.pi) * 0.8
			entry.model:PivotTo(from:Lerp(to, a * a * (3 - 2 * a)) + Vector3.new(0, hop, 0))
			task.wait()
		end
		if not entry.heldBy then
			entry.model:PivotTo(to)
			if def.animate then
				def.animate(entry.parts, to, 0)
			end
		end
	end)
	Sfx.play("drop", to.Position, 0.7)
end

----------------------------------------------------------------------------------------------------
-- FX
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SalonFx"
fxFolder.Parent = workspace

local liveBits = 0
local function bits(pos: Vector3, color: Color3, n: number, size: number, vel: Vector3?)
	for _ = 1, n do
		if liveBits > 60 then
			return
		end
		liveBits += 1
		local p = Instance.new("Part")
		p.Size = Vector3.new(size, size * 0.4, size * 1.6)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.AssemblyLinearVelocity = (vel or Vector3.zero)
			+ Vector3.new((math.random() - 0.5) * 4, math.random() * 2, (math.random() - 0.5) * 4)
		p.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
		p.Parent = fxFolder
		Debris:AddItem(p, 1.2)
		task.delay(1.2, function()
			liveBits -= 1
		end)
	end
end

local emitters = {}
local function emitter(name, props)
	local att = Instance.new("Attachment")
	att.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		e[k] = v
	end
	e.Parent = att
	emitters[name] = { att = att, e = e }
	return emitters[name]
end
emitter("foam", {
	Color = ColorSequence.new(C(255, 255, 255)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0.22) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(0.4, 0.9),
	Speed = NumberRange.new(0.5, 1.5),
	SpreadAngle = Vector2.new(180, 180),
	Acceleration = Vector3.new(0, 0.6, 0),
	Texture = "rbxasset://textures/particles/sparkles_main.dds",
	LightEmission = 0.3,
})
emitter("water", {
	Color = ColorSequence.new(C(140, 210, 255)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.06), NumberSequenceKeypoint.new(1, 0.14) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(0.3, 0.6),
	Speed = NumberRange.new(5, 8),
	SpreadAngle = Vector2.new(12, 12),
	Acceleration = Vector3.new(0, -12, 0),
	EmissionDirection = Enum.NormalId.Front,
	LightEmission = 0.4,
})
emitter("sparkle", {
	Color = ColorSequence.new(C(255, 240, 120), C(170, 255, 140)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) }),
	Lifetime = NumberRange.new(0.4, 0.8),
	Speed = NumberRange.new(2, 5),
	SpreadAngle = Vector2.new(180, 180),
	Texture = "rbxasset://textures/particles/sparkles_main.dds",
	LightEmission = 1,
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-200, 200),
})
emitter("steam", {
	Color = ColorSequence.new(C(255, 255, 255)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.45) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(0.6, 1.1),
	Speed = NumberRange.new(0.4, 1),
	SpreadAngle = Vector2.new(25, 25),
	Acceleration = Vector3.new(0, 1.5, 0),
	EmissionDirection = Enum.NormalId.Top,
	Drag = 1.5,
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-40, 40),
})
emitter("stars", {
	Color = ColorSequence.new(C(255, 230, 60)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) }),
	Lifetime = NumberRange.new(0.6, 1.0),
	Speed = NumberRange.new(4, 7),
	SpreadAngle = Vector2.new(180, 180),
	Texture = "rbxasset://textures/particles/sparkles_main.dds",
	LightEmission = 1,
	Drag = 4,
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-300, 300),
})

local function emit(name, pos: Vector3, n: number, dir: Vector3?)
	local em = emitters[name]
	if not em then
		return
	end
	em.att.WorldCFrame = if dir then CFrame.lookAlong(pos, dir) else CFrame.new(pos)
	em.e:Emit(n)
end
Tools.emit = emit

-- Comic word pop ("SLAP!", "POP!") above a point
function Tools.popText(pos: Vector3, text: string, color: Color3?)
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = workspace.Terrain
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromScale(2.4, 1.1)
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.Adornee = att
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color or C(255, 230, 60)
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = C(60, 20, 40)
	l.Rotation = math.random(-15, 15)
	l.Parent = g
	g.Parent = att
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.7 do
			local a = (os.clock() - t0) / 0.7
			g.StudsOffset = Vector3.new(0, a * 1.2, 0)
			l.TextTransparency = math.max(0, a * 1.6 - 0.6)
			l.TextStrokeTransparency = l.TextTransparency
			task.wait()
		end
		att:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Op batching: local apply every frame, union sent to the server every BATCH seconds.
local BATCH = 0.12
local pending = {} -- [key] = {chair, op template, cells set}
local lastFlush = 0

local function queueCells(chair, key, template, cells)
	local b = pending[key]
	if not b then
		b = { chair = chair, template = template, cells = {} }
		pending[key] = b
	end
	for _, c in cells do
		b.cells[c] = true
	end
end

local function flush()
	for key, b in pending do
		local list = {}
		for c in b.cells do
			table.insert(list, c)
		end
		for i = 1, #list, 200 do
			local op = table.clone(b.template)
			op.cells = table.move(list, i, math.min(#list, i + 199), 1, {})
			hooks.sendOnly(b.chair, op)
		end
		pending[key] = nil
	end
end

-- Apply a cells op locally right away, queue it for the server.
local function cellsOp(view, chair, key, template, cells)
	if #cells == 0 then
		return false
	end
	local op = table.clone(template)
	op.cells = cells
	local changed = view:apply(op)
	if changed then
		queueCells(chair, key, template, cells)
	end
	return changed
end

----------------------------------------------------------------------------------------------------
-- Behaviours. Every service has its own hands-on skill (design/research/gamefeel.md juice sheet):
-- clippers = guard + grain + flick-blend, scissors = snip rhythm, foam = pump then lather, rinse = sweep,
-- towel = cool to the green then press still, vacuum = seal + pellets up the tube, extractor = swipe through,
-- pimple = feather the pressure in the band, mask = brush, wait for it to set, peel slowly from an edge,
-- cream = streak then rub in, massage = steady circles, teeth = scrub back and forth + pinch spinach + gems,
-- makeup = steady strokes in the zone, cup = tip gently so they can gulp,
-- brow trimmer = one straight pull per slit (the pencil draws a slip back in); clippers and scissors take brows too, but wide.
local throttle = {}
local function every(name: string, seconds: number)
	local now = os.clock()
	if (throttle[name] or 0) + seconds <= now then
		throttle[name] = now
		return true
	end
	return false
end

local FACE_TAGS = { face = true, nose = true, lip = true, mouth = true, brow = true, lid = true }
local EYE_TAGS = { eye = true, eyewhite = true, pupil = true }
local SEMI = 1.059

-- One-shots: ±1 semitone jitter (wider sounds silly); round-robin variants with no immediate repeat.
local VARIANTS = { clipper_cut = 3, scissors = 3, pop = 3, slap = 3 }
local lastVariant = {}
local function play(name: string, at: Vector3?, vol: number?, pitch: number?)
	local n = VARIANTS[name]
	local file = name
	if n then
		local k = math.random(1, n - 1)
		if k >= (lastVariant[name] or 0) then
			k += 1
		end
		lastVariant[name] = k
		file = if k == 1 then name else name .. "_" .. k
	end
	Sfx.play(file, at, (vol or 1) * (0.85 + math.random() * 0.15), (pitch or 1) * (1 / SEMI + math.random() * (SEMI - 1 / SEMI)))
end

-- Escalating pitch for chains (+1 semitone per success within 2.5 s, capped at +7).
local combos = {}
local function combo(key: string): number
	local c = combos[key]
	local now = os.clock()
	if not c or now - c.t > 2.5 then
		c = { n = -1, t = now }
		combos[key] = c
	end
	c.n, c.t = math.min(c.n + 1, 7), now
	return 2 ^ (c.n / 12)
end

-- Loops follow a target level with a 30 ms attack and 120 ms release, so strokes never stack one-shots.
local loopLvl = {}
local function loop(name: string, at: Vector3?, vol: number, pitch: number?)
	local l = loopLvl[name]
	if not l then
		l = { v = 0 }
		loopLvl[name] = l
	end
	l.target, l.pitch, l.at, l.want = vol, pitch or 1, at, true
end
local function stepLoops(dt: number)
	for name, l in loopLvl do
		if not l.want then
			l.target = 0
		end
		l.want = false
		local rate = if l.target > l.v then 33 else 8
		l.v += (l.target - l.v) * math.min(1, dt * rate)
		if l.target == 0 and l.v < 0.02 then
			Sfx.loop(name, false)
			loopLvl[name] = nil
		else
			Sfx.loop(name, true, l.at)
			Sfx.loopLevel(name, l.v, l.pitch)
		end
	end
end

local function haptic(name: string)
	if Input.haptic then
		Input.haptic(name)
	end
end

local function mistake(_view, chair, kind, text)
	if every("mistake:" .. kind, 2.5) then
		hooks.send(chair, { t = "mistake", kind = kind }) -- the view frowns and grumbles
		hooks.toast(text)
	end
end

-- A stroke may cross an eye; resting on it is the mistake (every crossing cost 10 points in round 1).
local eyeAt, eyeT = 0, 0
-- Massage at 100%: the customer turns to jelly.
local function meltdown(view)
	local pos = view:headPosition()
	view.melt = 1
	view:express("melt", 4)
	view:vocal("ooh", 1)
	view:push(pos + Vector3.new(0.3, 0.5, 0), Vector3.new(4, -5, 0))
	emit("stars", pos + Vector3.new(0, 0.8, 0), 30)
	emit("sparkle", pos, 24)
	Tools.popText(pos + Vector3.new(0, 1.1, 0), "JELLY MODE!", C(255, 170, 220))
	play("ding", pos, 0.8, 1)
	task.delay(0.12, Sfx.play, "boing", pos, 0.9, 0.6)
	CameraRig.punch(8)
	haptic("pop")
end

-- A perfect pop hits the "camera": a few creamy blobs that slide down the screen.
local function lensSplat()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder = "LensSplat", true, 5
	local r = Random.new()
	local cx, cy = if r:NextNumber() < 0.5 then 0.2 else 0.8, r:NextNumber(0.3, 0.5) -- beside the head: the face shows the payoff
	for i = 1, 7 do
		local size = if i == 1 then 0.13 else r:NextNumber(0.02, 0.06)
		local a, d = r:NextNumber(0, 2 * math.pi), if i == 1 then 0 else r:NextNumber(0.08, 0.16)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(cx + math.cos(a) * d * 0.7, cy + math.sin(a) * d)
		f.Size = UDim2.fromScale(size, size * r:NextNumber(0.8, 1.2))
		f.SizeConstraint = Enum.SizeConstraint.RelativeYY
		f.BackgroundColor3 = C(255, 246, 190)
		f.BackgroundTransparency = 0.12
		Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
		local s = Instance.new("UIStroke", f)
		s.Color, s.Thickness, s.Transparency = C(255, 214, 130), 3, 0.3
		f.Parent = gui
		local info = TweenInfo.new(r:NextNumber(0.9, 1.4), Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.25)
		TweenService:Create(f, info, { Position = f.Position + UDim2.fromScale(0, 0.25 + size), Size = f.Size + UDim2.fromScale(-size * 0.4, size * 0.9), BackgroundTransparency = 1 }):Play()
		TweenService:Create(s, info, { Transparency = 1 }):Play()
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	task.delay(1.8, gui.Destroy, gui)
end

local function eyePoke(view, chair, dt, text, kind)
	local now = os.clock()
	eyeT = if now - eyeAt < 0.15 then eyeT + dt else 0
	eyeAt = now
	view:express("wince", 0.3)
	if eyeT > 0.8 then
		eyeT = 0
		mistake(view, chair, kind or "eye", text)
	end
end

-- Only cells that would change: keeps batches small.
local function filterHair(state, cells, len)
	local out = {}
	for _, c in cells do
		local h = state.hair[c]
		if h and h > len then
			table.insert(out, c)
		end
	end
	return out
end

local function filterSet(set, cells)
	local out = {}
	for _, c in cells do
		if not set[c] then
			table.insert(out, c)
		end
	end
	return out
end

local function filterZone(state, kind, cells, color)
	local layer = state.makeup[kind]
	local out = {}
	for _, c in cells do
		if layer[c] ~= color then
			table.insert(out, c)
		end
	end
	return out
end

local function count(set): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local function hairColor(ctx)
	local order = ctx.order
	return order and order.look and order.look.hair or C(90, 60, 40)
end

local function orderedColor(order, kind: string): number?
	for _, s in order and order.services or {} do
		if s.kind == "makeup" and s.style == kind then
			return s.color
		end
	end
	return nil
end

-- Per-tool working state. `perView` parts reset whenever the customer changes.
local tip = { last = nil, vel = Vector3.zero, speed = 0 }
local clip = { load = 0 }
local scis = { t = 0, pos = nil, combo = 0, snip = 0 }
local towel = { temp = 1, press = 0 }
local foam = { view = nil, dollops = {} }
local rinse = { view = nil, done = {}, dry = 0, frac = 0 }
local bh = { i = nil, t = 0, linger = 0, budget = 0, count = 0, flow = 0 } -- vacuum: hold on a blackhead, sweep over the small pores
local ext = { i = nil, speed = 0, still = 0 } -- extractor swipe
local tongue = { stuck = nil }
local squeeze = { i = nil, p = 0, core = 0, strain = 0, center = 0.6, width = 0.08, lastHold = 0, pos = nil }
local massage = { last = nil, acc = 0, t0 = 0, center = nil }
local peel = { view = nil, active = false, progress = 0, tears = 0, last = nil }
local CREAM_DOLLOP = 2200 -- cells per dip: one good dip covers a face (300 needed seven)
local cream = { view = nil, budget = 0, rub = {}, glowed = false }
local brush = { dir = nil, still = 0, acc = {}, cleanSaid = nil }
local pick = { active = false, start = nil }
local mk = { still = 0, done = {}, view = nil, zoneSets = nil }
local brow = { last = nil, best = 0, done = false } -- slits: where the blade was, best score so far
local cup = { level = 1, tilt = 0, drunk = 0, spill = 0, splashed = false, said = false }
local pinch = { soft = nil, view = nil } -- bare-hand pinch-and-stretch of the jelly face (view.soft)
-- The SoftBody the local hand is stretching, or nil (sent in the hands stream; co-op pinches yield to it).
function Tools.pinching()
	return pinch.soft
end
Tools.guardHint = nil -- guard index matching the scalp under the cursor (HUD gold ring)

function Tools.onGrab(entry)
	local id = entry.id
	if id == "towel" then
		towel.temp, towel.press = 1, 0
		hooks.toast("Fresh from the steamer: wave it to cool, then press it still on the face.")
	elseif id == "cup" then
		cup.level, cup.tilt, cup.drunk, cup.spill, cup.splashed, cup.said = 1, 0, 0, 0, false, false
	elseif id == "cream" then
		cream.budget = CREAM_DOLLOP
	elseif id == "lipstick" then
		play("lipstick", entry.restCF.Position, 0.5, 1.2) -- cap pop
	end
end

----------------------------------------------------------------------------------------------------
-- Pore vacuum tube: a sagging clear hose from the wand into the jar; pellets rattle along it.
local pellets = {}

local function tubeCurve(entry, s: number): Vector3
	local a = (entry.model:GetPivot() * CFrame.new(0, 0, 0.35)).Position
	local b = entry.jarPos
	local m = (a + b) * 0.5 - Vector3.new(0, 0.9, 0)
	local u = 1 - s
	return a * (u * u) + m * (2 * u * s) + b * (s * s)
end

local tubeParts, tubeCFs = {}, {}
local function updateTubes()
	table.clear(tubeParts)
	table.clear(tubeCFs)
	local now = os.clock()
	for _, list in stations do
		local e = list.suction
		if e and e.tube and (e.heldBy or now < (e.tubeUntil or 0)) then
			if e.tubeUntil == math.huge then
				e.tubeUntil = 0 -- drawn once at rest
			end
			local n = #e.tube
			local prev = tubeCurve(e, 0)
			for i = 1, n do
				local p = tubeCurve(e, i / n)
				local len = (p - prev).Magnitude
				local part = e.tube[i]
				part.Size = Vector3.new(len + 0.03, 0.07, 0.07)
				table.insert(tubeParts, part)
				table.insert(tubeCFs, CFrame.lookAt((p + prev) * 0.5, p) * CFrame.Angles(0, math.pi / 2, 0))
				prev = p
			end
		end
	end
	if #tubeParts > 0 then
		workspace:BulkMoveTo(tubeParts, tubeCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function launchPellet(entry, small: boolean?)
	if not entry.tube then
		return
	end
	local p = Instance.new("Part")
	p.Shape = BALL
	p.Size = Vector3.one * (if small then 0.045 else 0.07)
	p.Color = if small and math.random() < 0.7 then C(232, 208, 156) else C(55, 42, 36)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = CFrame.new(tubeCurve(entry, 0))
	p.Parent = fxFolder
	table.insert(pellets, { part = p, entry = entry, t0 = os.clock(), ticks = 0, seed = math.random() * 10, small = small })
end

local function updatePellets()
	local now = os.clock()
	for i = #pellets, 1, -1 do
		local pl = pellets[i]
		local s = (now - pl.t0) / 0.8
		local e = pl.entry
		if s >= 1 then
			table.remove(pellets, i)
			-- into the jar: settle on the pile, oldest pellets recycled past 36
			local k = #e.jar
			pl.part.CFrame = CFrame.new(e.jarPos - Vector3.new(0, 0.46 - math.min(k, 36) * 0.006, 0)
				+ Vector3.new((math.random() - 0.5) * 0.24, 0, (math.random() - 0.5) * 0.24))
			table.insert(e.jar, pl.part)
			if #e.jar > 36 then
				table.remove(e.jar, 1):Destroy()
			end
			if not pl.small or every("tink", 0.12) then
				play("drop", e.jarPos, 0.2, 2.2) -- glass tink
			end
		else
			-- rattle: jitters across the hose, ticking off the walls
			local wob = Vector3.new(math.noise(now * 30, pl.seed), math.noise(pl.seed, now * 30), 0) * 0.025
			pl.part.CFrame = CFrame.new(tubeCurve(e, s * s * (3 - 2 * s)) + wob)
			if s > (pl.ticks + 1) * 0.22 then
				pl.ticks += 1
				if not pl.small or every("rattle", 0.09) then
					play("pick", pl.part.Position, 0.18, 1.8)
				end
			end
		end
	end
end

-- The small pores under the nozzle pour out for as long as it is dragged over some (the view ticks and shows them).
-- Returns whether any came this frame.
local function vacuumPores(ctx, entry): boolean
	local view, state, V = ctx.view, ctx.view.state, State.VAC
	local left = State.poresLeft(state)
	if left == 0 then
		return false
	end
	bh.budget = math.min(bh.budget + ctx.dt * V.rate * (if state.steamed then V.steamed else 1), 6)
	local near = view:poresAt(ctx.tip, if left <= 12 then V.radius * 1.8 else V.radius) -- no hunting for the last few
	if #near == 0 then
		bh.budget = math.min(bh.budget, 2)
		return false
	end
	local n = math.min(#near, math.floor(bh.budget))
	if n == 0 or not cellsOp(view, ctx.chair, "vac", { t = "vac" }, table.move(near, 1, n, 1, {})) then
		return true -- still pouring, nothing due this frame
	end
	bh.budget -= n
	for _ = 1, n do
		bh.count += 1
		if bh.count % 3 == 0 then
			launchPellet(entry, true)
		end
	end
	if every("vactick", 0.08) then
		haptic("tick")
	end
	left -= n
	if left <= #state.pores * 0.1 then
		hooks.event("vac")
	end
	if left == 0 then
		Tools.popText(ctx.tip + ctx.hit.normal * 0.4, "SQUEAKY CLEAN!", C(150, 240, 255))
		emit("sparkle", ctx.tip, 14)
		play("ding", ctx.tip, 0.7, 1.7)
		haptic("popPerfect")
		view:express("happy", 1.6)
		view:vocal("ooh", 0.8)
	end
	return true
end

----------------------------------------------------------------------------------------------------
-- Mask sheet that flops off after a one-piece peel.
local function flySheet(pos: Vector3, normal: Vector3)
	local p = Instance.new("Part")
	p.Size = Vector3.new(1.1, 0.03, 1.3)
	p.Color = C(185, 225, 180)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = fxFolder
	task.spawn(function()
		local t0 = os.clock()
		local base = CFrame.lookAlong(pos, normal:Cross(Vector3.yAxis).Unit, normal)
		while os.clock() - t0 < 1 do
			local t = os.clock() - t0
			p.CFrame = base * CFrame.new(0, 0.6 * t + 1.2 * t, -1.5 * t * t) * CFrame.Angles(t * 2.5, t * 1.5, math.sin(t * 9) * 0.4)
			p.Transparency = math.max(0, t * 1.6 - 0.6)
			task.wait()
		end
		p:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Shave (to = 0) or draw in (to = 2) the brow between the last tip position and this one, so a quick pull leaves no gaps.
-- pitch = of the bite's sound (nil: the tool makes its own). Returns how many cells changed and whether the tip is on a brow at all.
local function browStroke(ctx, to: number, pitch: number?): (number, boolean)
	local view, chair, cells = ctx.view, ctx.chair, {}
	local under = view.brows:cellsAt(brow.last or ctx.tip, ctx.tip, BrowCut.BLADE[ctx.hand.held.id])
	local near = #under > 0 or ctx.hit.tag == "brow"
	for _, c in under do
		if BrowCut.takes(view.state.brow[c], to) then
			table.insert(cells, c)
		end
	end
	brow.last = ctx.tip
	if view.soft then
		view.soft:touch(ctx.tip, 0.12, tip.vel, 0.4) -- the skin under the blade gives and drags along
	end
	if not cellsOp(view, chair, "brow:" .. to, { t = "brow", to = to }, cells) then
		return 0, near
	end
	if to == 0 and every("browcut", 0.09) then
		if pitch then
			play("clipper_cut", ctx.tip, 0.4 + math.min(#cells, 12) * 0.03, pitch) -- crunchier the more it bites off
		end
		haptic("tick")
		CameraRig.bob(0.004)
	end
	local slits = BrowCut.slitsOf(view.order)
	if to == 0 and not slits then
		if every("browslip", 8) then
			hooks.toast("Oops, that was an eyebrow! " .. (if unlocked.brows then "The brow pencil draws it back in." else "Nobody ordered that."))
		end
	elseif slits then
		local score = BrowCut.score(view.state.brow, slits)
		if to == 0 and score < brow.best - 0.08 then
			brow.best = score
			if every("browslip", 8) then
				view:vocal("gasp", 0.6)
				hooks.toast("Slipped! The brow pencil draws hair back in.")
			end
		end
		brow.best = math.max(brow.best, score)
	end
	hooks.event("brow")
	return #cells, near
end

-- The blade is off the brow: all slits in place earns a little reward (a happy face lifts the brows, so never mid-cut).
local function browLifted(view)
	brow.last = nil
	if view and not brow.done and BrowCut.slitsOf(view.order) and brow.best >= 0.8 then
		brow.done = true
		Sfx.play("ding", view:headPosition(), 0.7, combo("zone"))
		Tools.popText(view:headPosition() + Vector3.new(0, 0.9, 0), "SLICK!", C(255, 230, 90))
		view:express("happy", 1.2)
	end
end

----------------------------------------------------------------------------------------------------
-- ctx = {hand, view, chair, order, hit, tip, using, pressed, guard, color, dt}
function Tools.use(ctx)
	local hand, view, chair, dt = ctx.hand, ctx.view, ctx.chair, ctx.dt
	local entry = hand.held
	local id = entry and entry.id
	local hit = ctx.hit
	local touching = view ~= nil and hit ~= nil and ctx.using and (ctx.tip - hit.pos).Magnitude < 0.45
	-- a press made while the hand was still on its way counts when the tip arrives (quick click-and-drag)
	if ctx.pressed then
		hand.pressAt = os.clock()
	end
	local landed = touching and not hand.wasTouching and os.clock() - (hand.pressAt or -10) < 1
	hand.wasTouching = touching
	local state = view and view.state
	local meter = nil -- {p, lo, hi} shown this frame
	hand.jitter = 0

	-- tip velocity (smoothed) drives strokes, scrubs, flicks and tears
	local raw = ctx.rawTip or ctx.tip
	if tip.last and dt > 0 then
		tip.vel = tip.vel:Lerp((raw - tip.last) / dt, math.min(1, dt * 14))
	end
	tip.last = raw
	local speed = tip.vel.Magnitude

	-- new customer: forget per-customer progress
	if view ~= peel.view then
		if peel.view then
			peel.view:peelTo(nil)
		end
		peel.view, peel.active, peel.progress, peel.tears = view, false, 0, 0
		brow.last, brow.best, brow.done = nil, 0, false
		foam.dollops, rinse.done, cream.rub, cream.glowed, brush.cleanSaid, mk.done, mk.zoneSets = {}, {}, {}, false, nil, {}, nil
	end
	if brow.last and not (touching and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag])) then
		browLifted(view)
	end
	if tongue.stuck and (id ~= "suction" or tongue.stuck.view ~= view) then
		tongue.stuck.view:tongueTo(nil)
		tongue.stuck = nil
	end
	if view then
		view:setHairGuide(id == "clippers" or id == "scissors")
		local part = if id == "lipstick" then "lips" elseif id == "blush" or id == "shadow" then id else nil
		local want = part and not mk.done[part] and orderedColor(ctx.order, part) or nil
		view:setMakeupGuide(if want then part else nil, want)
		view:setBrowGuide(id == "trimmer")
		if ((want and part == "shadow") or (id == "trimmer" and BrowCut.slitsOf(view.order))) and view:takeOffGlasses() then
			Tools.popText(view:headPosition() + Vector3.new(0, 0.9, 0), "GLASSES OFF!", C(255, 230, 90))
			hooks.toast(if id == "trimmer" then "Glasses off! Now slit the red part of the brow." else "Glasses off! Now paint the striped lids.")
		end
	end
	Tools.guardHint = nil
	if view and hit and hit.tag == "scalp" and (id == "clippers" or id == "scissors") then
		local target = view:hairTargetAt(hit.vertex)
		if target then
			local best, bd = 1, math.huge
			for i, g in Config.GUARDS do
				if math.abs(g - target) < bd then
					best, bd = i, math.abs(g - target)
				end
			end
			Tools.guardHint = best
		end
	end

	if id == "clippers" then
		local guardLen = Config.GUARDS[ctx.guard] or 0.4
		local parts = entry.parts
		if parts.guardIndex ~= ctx.guard then -- snap on the chosen guard: taller comb = longer hair left
			if parts.meshed then
				ClipperModel.setGuard(entry.model, parts, ctx.guard, entry.model:GetPivot())
			else
				parts.guardIndex = ctx.guard
				local h = 0.03 + guardLen * 0.3
				parts.guard.Size = Vector3.new(0.42, h, 0.3)
				parts.guard.CFrame = entry.model:GetPivot() * at(0, -0.08 - h / 2, -0.6)
			end
		end
		local load = 0
		if touching and state then
			if hit.tag == "scalp" or hit.tag == "neck" then
				local up = view.cf.UpVector
				local vUp = tip.vel:Dot(up)
				-- a quick upward flick skims and leaves the hair a little longer: blends between guards
				local flick = if vUp > 3 then math.clamp((vUp - 3) / 9, 0, 1) else 0
				local len = math.min(1, guardLen + math.floor(flick * 4 + 0.5) * 0.05)
				-- downward strokes go with the grain and skip hairs
				local grain = if vUp > 0.6 then 1 elseif vUp < -0.6 then 0.35 else 0.75
				local cells = filterHair(state, view:hairCells(ctx.tip, 0.24), len)
				if grain < 1 then
					local kept = {}
					for _, c in cells do
						if math.random() < grain then
							table.insert(kept, c)
						end
					end
					cells = kept
				end
				if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, cells) then
					load = #cells
					bits(ctx.tip, hairColor(ctx), math.min(3, #cells), 0.05)
					if every("clipcut", 0.11) then
						play("clipper_cut", ctx.tip, 0.35 + math.min(load, 12) * 0.03, 1)
						clip.cuts = (clip.cuts or 0) + 1
						if clip.cuts % 2 == 0 then
							haptic("tick")
						end
					end
					if flick > 0.3 and load > 2 and every("blendtxt", 1.5) then
						Tools.popText(ctx.tip + up * 0.4, "BLEND", C(255, 220, 120))
					end
					if grain < 0.5 and every("grainhint", 15) then
						hooks.toast("Clip UPWARD, against the grain: downward strokes skip hairs. Flick up fast to blend.")
					end
					CameraRig.bob(0.004 + math.min(load, 10) * 0.0005)
					hooks.event("cut")
				end
			elseif FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag] then -- (not ears: a buzz cut goes round them all the time)
				local near
				load, near = browStroke(ctx, 0, 1.15) -- a brow is hair too: they shave what they pass, just far too wide for a slit
				if not near then
					eyePoke(view, chair, dt, "Ouch! Clippers belong on hair!", "nick")
				end
			end
		end
		clip.load += (math.min(load / 10, 1) - clip.load) * math.min(1, dt * 10)
		-- the motor whines higher on short guards and bogs down under load
		loop("clipper_loop", ctx.tip, 0.35 + 0.55 * clip.load + (if touching then 0.08 else 0), 1.04 + (5 - ctx.guard) * 0.025 - clip.load * 0.14)
		hand.jitter = 0.012 + clip.load * 0.03
		if entry.parts.light then
			entry.parts.light.Color = if load > 0 then C(255, 200, 60) else C(90, 255, 120)
		end
	elseif id == "trimmer" then
		local n = 0
		if touching and state then
			n = browStroke(ctx, 0, 1.35)
			if EYE_TAGS[hit.tag] then
				eyePoke(view, chair, dt, "Brows, not eyeballs!", "nick")
			end
		end
		loop("clipper_loop", ctx.tip, if touching then 0.4 else 0.22, 1.5 - math.min(n, 8) * 0.03)
		hand.jitter = 0.01 + math.min(n, 8) * 0.002
	elseif id == "browpencil" then
		if touching and state then
			if browStroke(ctx, 2) > 0 then
				loop("lipstick", ctx.tip, 0.5, 1.2)
			elseif ctx.pressed and hit.tag == "brow" and every("browfull", 20) then
				hooks.toast("The pencil fills gaps: draw where hair is missing.")
			end
		end
	elseif id == "scissors" then
		scis.snip = math.max(0, scis.snip - dt * 7)
		if ctx.using then
			scis.snip = math.max(scis.snip, 0.85) -- blades stay shut while held, open on release
		end
		if ctx.pressed then
			scis.snip = 1
			local now = os.clock()
			local gap = now - scis.t
			local moved = if scis.pos then (ctx.tip - scis.pos).Magnitude else 0
			-- rhythm: steady snips while sliding along build a combo (wider cuts, rising pitch)
			scis.combo = if gap > 0.1 and gap < 0.6 and moved > 0.03 then scis.combo + 1 else 1
			local step = math.min(scis.combo, 8)
			local wet = view ~= nil and (view.hairWetUntil or 0) > now
			local cut = false
			if touching and state and (hit.tag == "scalp" or hit.tag == "neck" or hit.tag == "hair") then
				-- strands end where the blades close; hair that is already short loses a little (more when wet)
				local n = 0
				for nl, list in view:hairSnip(ctx.tip, if step >= 4 then 0.3 else 0.22, if wet then 0.2 else 0.12) do
					if cellsOp(view, chair, "cut:" .. nl, { t = "cut", len = nl }, list) then
						n += #list
					end
				end
				if n > 0 then
					cut = true
					bits(ctx.tip, hairColor(ctx), math.min(5, n), 0.07)
					haptic("tick")
					Hands.hitstop(16)
					hooks.event("cut")
					if scis.combo == 8 or scis.combo == 16 then
						Tools.popText(ctx.tip + Vector3.new(0, 0.4, 0), "RHYTHM x" .. scis.combo, C(255, 220, 120))
					end
				end
			elseif touching and (hit.tag == "ear" or FACE_TAGS[hit.tag]) then
				local n, near = browStroke(ctx, 0)
				if n > 0 then
					cut = true
					Hands.hitstop(16)
				elseif not near then
					mistake(view, chair, "nick", "Snip snip... that was skin!")
				end
			end
			play("scissors", ctx.tip, if cut then 0.75 else 0.45, SEMI ^ (math.floor((step - 1) / 2)))
			scis.t, scis.pos = now, ctx.tip
		end
		DEFS.scissors.animate(entry.parts, entry.model:GetPivot(), scis.snip)
	elseif id == "spray" then
		if ctx.pressed then
			local tipCF = Hands.toolCFrame(hand)
			emit("water", ctx.tip, 14, tipCF.LookVector)
			play("spray", ctx.tip, 0.8)
			hand.squeeze = 1
			haptic("soft")
			CameraRig.bob(0.01)
			if view and hit and EYE_TAGS[hit.tag] then
				mistake(view, chair, "splash", "Right in the eyes!")
			elseif view and hit and (hit.tag == "scalp" or hit.tag == "neck") then
				if (view.hairWetUntil or 0) < os.clock() and every("wethint", 30) then
					hooks.toast("Damp hair: scissors trim faster for a while.")
				end
				view.hairWetUntil = os.clock() + 25
			elseif view and hit and FACE_TAGS[hit.tag] then
				view:wetAt(hit.pos, 1.3, 0.6)
				view:express("surprised", 0.6)
				view:vocal("gasp", 0.5)
			end
		else
			hand.squeeze = math.max(0, (hand.squeeze or 0) - dt * 8)
		end
	elseif id == "towel" then
		-- hot towel: waving it about cools it; press it still on the face inside the green band
		towel.temp = math.max(0, towel.temp - dt * (0.03 + math.min(speed, 20) * 0.006))
		meter = { towel.temp, 0.45, 0.7 }
		if towel.temp > 0.3 and every("steam", 0.15) then
			emit("steam", ctx.tip + Vector3.new(0, 0.15, 0), math.ceil(towel.temp * 3))
		end
		if touching and state and (FACE_TAGS[hit.tag] or hit.tag == "scalp") then
			if every("towelpat", 0.45) then
				play("towel", ctx.tip, 0.45, 0.9)
				haptic("soft")
			end
			if towel.temp > 0.7 then
				if every("toohot", 1.5) then
					mistake(view, chair, "hot", "Too hot! Wave the towel around to cool it first.")
					view:push(hit.pos, -hit.normal * 10)
					view:express("wince", 0.6)
				end
			elseif towel.temp >= 0.45 then
				towel.press = if speed < 3 then towel.press + dt else math.max(0, towel.press - dt)
				view:express("relaxed", 0.5)
				if towel.press > 2 and not state.steamed then
					hooks.send(chair, { t = "towel" })
					emit("steam", hit.pos, 20)
					Tools.popText(hit.pos + hit.normal * 0.4, "STEAMY!", C(255, 255, 255))
					hooks.toast("Pores open: suction and pimples are easier now.")
					hooks.event("towel")
					haptic("thud")
				end
			elseif every("towelcold", 3) then
				hooks.toast("Brr, it went cold. Drop it and grab it again to reheat.")
			end
		end
	elseif id == "foam" then
		-- pump a dollop where you press, then rub fast near it to lather it out
		if touching and state and FACE_TAGS[hit.tag] then
			local here = view.cf:PointToObjectSpace(ctx.tip)
			local near
			for _, x in foam.dollops do
				if x.budget > 0 and (x.p - here).Magnitude < 0.6 then
					near = x
				end
			end
			-- a held can keeps puffing once it reaches bare skin (one click per dollop left most faces half washed)
			if ctx.pressed or landed or (not near and every("autopump", 0.4)) then
				local cells = filterSet(state.wash, view:faceCells(ctx.tip, 0.12))
				cellsOp(view, chair, "paint:wash", { t = "paint", layer = "wash" }, cells)
				table.insert(foam.dollops, { p = here, budget = 700 })
				if #foam.dollops > 6 then
					table.remove(foam.dollops, 1)
				end
				play("spray", ctx.tip, 0.5, 0.6)
				emit("foam", ctx.tip, 12)
				entry.parts.bubble.Size = Vector3.one * 0.24
				haptic("soft")
			else
				local d = near
				if d and speed > 0.5 then
					local cells = filterSet(state.wash, view:faceCells(ctx.tip, 0.34))
					while #cells > d.budget do
						table.remove(cells)
					end
					if cellsOp(view, chair, "paint:wash", { t = "paint", layer = "wash" }, cells) then
						d.budget -= #cells
						hooks.event("wash")
						if every("foamtick", 0.33) then
							haptic("tick")
						end
					end
					if every("foambub", 0.06) then
						emit("foam", ctx.tip, 1 + math.floor(math.min(speed, 12) / 4))
					end
				end
				local lv = math.clamp(speed / 6, 0, 1)
				loop("foam_loop", ctx.tip, 0.15 + 0.75 * lv, 0.95 + 0.1 * lv)
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Foam in the eye! Blink blink!", "splash")
		end
		local b = entry.parts.bubble
		if b and b.Size.X > 0.16 then
			b.Size = Vector3.one * math.max(0.16, b.Size.X - dt * 0.4)
		end
	elseif id == "rinse" then
		-- sweep the stream across the foam: it clears where the water lands
		if ctx.using then
			local tipCF = Hands.toolCFrame(hand)
			emit("water", ctx.tip, 3, tipCF.LookVector)
			local onSkin = view and hit and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag])
			loop("rinse_loop", ctx.tip, 0.8, if onSkin then 0.97 else 1.03)
			if onSkin and state then
				if next(state.wash) and not state.rinsed then
					local cells = view:faceCells(hit.pos, 0.35)
					view:wipe("wash", cells, 1.3)
					for _, c in cells do
						if state.wash[c] then
							rinse.done[c] = true
						end
					end
					if every("rinsecount", 0.1) then
						local total, done = 0, 0
						for c in state.wash do
							total += 1
							if rinse.done[c] then
								done += 1
							end
						end
						rinse.frac = if total > 0 then done / total else 0
					end
					meter = { rinse.frac, 0.85, 1 }
					rinse.dry = 0
					if rinse.frac >= 0.85 then
						hooks.send(chair, { t = "rinse" })
						rinse.done, rinse.frac = {}, 0
						Tools.popText(hit.pos + hit.normal * 0.4, "SQUEAKY CLEAN!", C(140, 210, 255))
						emit("sparkle", hit.pos, 12)
						view:vocal("happy")
						haptic("pop")
						hooks.event("rinse")
					end
				else
					rinse.dry += dt
					if rinse.dry > 2.5 then
						rinse.dry = 0
						mistake(view, chair, "splash", "Glub glub! There's nothing left to rinse.")
					end
				end
				if every("rinsewet", 0.2) then
					view:wetAt(hit.pos, 1.5, 0.7)
				end
				if EYE_TAGS[hit.tag] then
					eyePoke(view, chair, dt, "Water in the eyes!", "splash")
				end
				if every("rinseflinch", 1.2) then
					view:express("surprised", 0.3)
				end
			end
		end
	elseif id == "suction" then
		local sealed, pouring = false, false
		if not ctx.using and tongue.stuck then
			tongue.stuck.view:tongueTo(nil)
			tongue.stuck = nil
		end
		if ctx.using and view and state then
			local mouth = view:mouthPosition()
			if tongue.stuck or ((ctx.tip - mouth).Magnitude < 0.4 and not (touching and hit.tag == "nose")) then
				-- surprise: the wand latches onto the tongue and stretches it out
				if not tongue.stuck then
					tongue.stuck = { t = os.clock(), view = view }
					play("suction_pop", ctx.tip, 0.9, 0.6)
					hooks.toast("SHLUUP! The tongue is stuck to the wand. Pull it free!")
				end
				view:tongueTo(ctx.tip)
				view:express("tongue", 0.3)
				sealed = true
				local pull = (ctx.tip - mouth).Magnitude
				if pull > 1.1 or os.clock() - tongue.stuck.t > 3 then
					view:tongueTo(nil)
					tongue.stuck = nil
					play("suction_pop", ctx.tip, 1, 0.5)
					task.delay(0.06, play, "boing", mouth, 0.8, 1.2)
					Tools.popText(mouth + Vector3.new(0, 0.4, 0), "THWOP!", C(255, 150, 200))
					view:express("surprised", 0.5, "happy", 1.2)
					task.delay(0.2, view.vocal, view, "giggle", 0.7)
					CameraRig.shake(0.25)
					Hands.hitstop(40)
					haptic("pop")
				end
			elseif touching then
				if EYE_TAGS[hit.tag] then
					eyePoke(view, chair, dt, "Not the eyeball!")
				else
					sealed = true
					pouring = vacuumPores(ctx, entry)
					local i = view:blackheadAt(ctx.tip, 0.2)
					if i and state.blackheads[i] and not state.blackheads[i].out then
						if bh.i ~= i then
							bh.i, bh.t = i, 0
						end
						bh.t += dt
						local need = if state.steamed then 0.35 else 0.6
						view:setSuck(i, bh.t / need)
						hand.jitter = 0.01 + bh.t * 0.03
						if every("suctick", 0.15) then
							haptic("tick")
						end
						if bh.t >= need then
							hooks.send(chair, { t = "suck", i = i }) -- the view plays suction_pop
							launchPellet(entry)
							emit("sparkle", ctx.tip, 6)
							play("pick", ctx.tip, 0.4, 1.4 * combo("pore"))
							CameraRig.bob(0.02)
							CameraRig.shake(0.1)
							Hands.hitstop(40)
							haptic("pop")
							bh.i = nil
							hooks.event("suck")
						end
						bh.linger = 0
					else
						bh.i = nil
						bh.linger = if pouring then 0 elseif speed < 1 then bh.linger + dt else math.max(0, bh.linger - dt * 2)
						if bh.linger > 2.5 then
							bh.linger = 0
							view:markAt(hit.pos, 1.1, 0.45)
							mistake(view, chair, "pinch", "Suction hickey! Keep the wand moving.")
						end
					end
					if every("suctug", 0.08) then -- the wand tugs the skin toward it
						view:push(hit.pos, hit.normal * 1.5)
					end
				end
			end
		end
		if not sealed then
			bh.i = nil
		end
		if ctx.using then
			bh.flow += ((if pouring then 0.6 else 0) - bh.flow) * math.min(1, dt * 8)
			local build = math.max(if bh.i then math.min(bh.t / 0.6, 1) else 0, bh.flow)
			loop("suction_loop", ctx.tip, if sealed then 0.95 else 0.45, if sealed then 0.88 + 0.37 * build else 1.05)
		end
	elseif id == "extractor" then
		-- swipe the loop across a blackhead at a smooth speed: too fast skids
		if touching and state and not EYE_TAGS[hit.tag] then
			local i = view:blackheadAt(ctx.tip, 0.12)
			if i and state.blackheads[i] and not state.blackheads[i].out then
				if ext.i ~= i then
					ext.i, ext.speed, ext.still = i, 0, 0
				end
				ext.speed = math.max(ext.speed, speed)
				ext.still = if speed < 0.6 then ext.still + dt else 0
				view:setSuck(i, 0.4)
				hand.jitter = 0.01
				if ext.still > 1 and every("exthint", 5) then
					hooks.toast("Swipe the loop across it, don't just press.")
				end
			elseif ext.i then
				local i0 = ext.i
				ext.i = nil
				if ext.speed > 12 then
					mistake(view, chair, "pinch", "Skidded! Slower, smoother strokes.")
				elseif ext.speed > 1.5 then
					hooks.send(chair, { t = "suck", i = i0 })
					bits(ctx.tip, C(60, 45, 40), 1, 0.05, hit.normal * 5)
					Tools.popText(ctx.tip + hit.normal * 0.3, "FLICK!", C(255, 230, 160))
					play("pick", ctx.tip, 0.7, 1.3 * combo("pore"))
					Hands.hitstop(30)
					haptic("pop")
					hooks.event("suck")
				end
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Not the eyeball!")
		else
			ext.i = nil
		end
	elseif id == "maskbrush" then
		if touching and state and FACE_TAGS[hit.tag] then
			local cells = filterSet(state.mask, view:faceCells(ctx.tip, 0.32))
			if cellsOp(view, chair, "paint:mask", { t = "paint", layer = "mask" }, cells) then
				hooks.event("mask")
				if every("masktick", 0.33) then
					haptic("tick")
				end
			end
			loop("mask_spread", ctx.tip, math.clamp(speed / 6, 0, 0.8), 0.85 + 0.1 * math.clamp(speed / 6, 0, 1))
			if count(state.mask) >= #state.face * 0.75 and every("maskset", 20) then
				hooks.toast("Now let it set: wait until it goes pale and matte, then peel from an edge.")
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Eyes closed, please!")
		end
	elseif id == "cream" then
		-- dip in the jar for a dollop, streak it on, then rub until it melts in and glows
		local dollop = hand.heldModel and hand.heldModel:FindFirstChildWhichIsA("BasePart")
		if ctx.pressed and (ctx.tip - entry.restCF.Position).Magnitude < 0.9 then
			cream.budget = CREAM_DOLLOP
			play("cream_rub", ctx.tip, 0.5, 1.4)
			haptic("soft")
		end
		if dollop and dollop.Name ~= "Pivot" then
			local k = math.clamp(cream.budget / CREAM_DOLLOP, 0, 1)
			dollop.Transparency = if k <= 0 then 1 else 0
			dollop.Size = Vector3.new(0.22, 0.12, 0.3) * (0.4 + 0.6 * k)
		end
		if touching and state and FACE_TAGS[hit.tag] then
			local cells = view:faceCells(ctx.tip, 0.34)
			local fresh = {}
			for _, c in cells do
				if not state.cream[c] and not cream.rub[c] then
					table.insert(fresh, c)
				end
			end
			if #fresh > 0 and cream.budget > 0 then
				while #fresh > cream.budget do
					table.remove(fresh)
				end
				view:smear(fresh)
				for _, c in fresh do
					cream.rub[c] = 0.01
				end
				cream.budget -= #fresh
			elseif #fresh > 0 and every("creamout", 3) then
				hooks.toast("Out of cream: dip your fingers in the jar.")
			end
			if speed > 0.4 then
				local done = {}
				for _, c in cells do
					local r = cream.rub[c]
					if r then
						r += dt * (1.2 + math.min(speed, 10) * 0.5) -- an unhurried stroke moves ~1.4 studs/s
						if r >= 1 then
							table.insert(done, c)
							cream.rub[c] = nil
						else
							cream.rub[c] = r
						end
					end
				end
				if #done > 0 then
					cellsOp(view, chair, "paint:cream", { t = "paint", layer = "cream" }, done)
					view:wipe("smear", done, 1.4)
					hooks.event("cream")
					if every("creamglint", 0.2) then
						emit("sparkle", ctx.tip, 1)
						haptic("tick")
					end
				end
			end
			loop("cream_rub", ctx.tip, math.clamp(speed / 6, 0, 0.7), 0.8 + 0.1 * math.clamp(speed / 6, 0, 1))
			if not cream.glowed and every("glowcheck", 0.5) and count(state.cream) >= #state.face * 0.75 then
				cream.glowed = true
				Tools.popText(view:headPosition() + Vector3.new(0, 0.9, 0), "GLOW UP!", C(255, 240, 160))
				emit("sparkle", view:headPosition(), 26)
				Sfx.play("ding", view:headPosition(), 0.7, combo("zone"))
				view:express("happy", 1.5)
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Eyes closed, please!")
		end
	elseif id == "toothbrush" then
		if view and state then
			local mouth = view:mouthPosition()
			if (ctx.tip - mouth).Magnitude < 0.8 then
				if every("openwide", 0.5) then
					view:express("bite", 0.8) -- a big grin: both rows together (wide open, the nose hid one and the jaw dropped the other)
				end
				if ctx.using then
					local under = view:teethNear(ctx.tip, workspace.CurrentCamera.CFrame)
					local tooth = view:toothAt(ctx.tip, 0.45) or under[1]
					if tooth then
												if speed > 0.6 then
							-- every tooth under the bristles gets cleaner while the brush moves; a scrub (reversal) counts extra
							local dir = tip.vel.Unit
							local scrub = brush.dir ~= nil and dir:Dot(brush.dir) < -0.3
							for _, n in under do
								brush.acc[n] = (brush.acc[n] or 0) + dt * (0.12 + math.min(speed, 6) * 0.05) + (if scrub then 0.05 else 0)
							end
							if scrub and every("brushfoam", 0.15) then
								emit("foam", ctx.tip, 3)
								hooks.event("brush")
							end
							brush.dir = dir
						end
						loop("brush_teeth", ctx.tip, math.clamp(speed / 6, 0, 0.9), 0.95 + 0.1 * math.clamp(speed / 6, 0, 1))
						hand.jitter = 0.015
						if state.food == tooth and every("spinachhint", 5) then
							hooks.toast("That spinach is stuck! Pinch it out with your bare fingers.")
						end
						-- bling: hold the brush still on a sparkling tooth
						if (state.teeth[tooth] or 1) <= 0 and speed < 0.8 and not state.gems[tooth] then
							brush.still += dt
							if brush.still > 1.2 then
								brush.still = 0
								hooks.send(chair, { t = "gem", tooth = tooth })
								Tools.popText(ctx.tip + Vector3.new(0, 0.35, 0), "BLING!", C(140, 240, 255))
								haptic("pop")
							end
						else
							brush.still = 0
						end
					end
				end
				if brush.cleanSaid ~= view and every("cleancheck", 0.5) then
					local clean = true
					for _, s in state.teeth do
						clean = clean and s <= 0
					end
					if clean then
						brush.cleanSaid = view
						hooks.toast("Sparkling! (Hold the brush still on a clean tooth for some bling...)")
					end
				end
			end
			if every("brushflush", 0.15) then
				for tooth, amt in brush.acc do
					if amt > 0.01 then
						hooks.send(chair, { t = "brush", tooth = tooth, amt = math.min(amt, 0.5) }) -- server caps at 0.5
					end
				end
				table.clear(brush.acc)
			end
		end
	elseif id == "lipstick" or id == "blush" or id == "shadow" then
		local kind = if id == "lipstick" then "lips" else id
		local color = ctx.color or 1
		for _, p in entry.parts.colorParts or {} do
			p.Color = (Orders.MAKEUP[color] or Orders.MAKEUP[1]).color
		end
		if id == "lipstick" then
			hand.jitter = math.min(0.05, speed * 0.005) -- fast strokes wobble off the line
		end
		if id == "shadow" and view and hit and (EYE_TAGS[hit.tag] or hit.tag == "lid") and every("eyesshut", 0.25) then
			view:express("relaxed", 0.5) -- eyes close for the applicator
		end
		local allowed = touching and state and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag] or hit.tag == "lid")
		if allowed then
			if id ~= "shadow" and EYE_TAGS[hit.tag] then
				eyePoke(view, chair, dt, "That's an eyeball, not a canvas!")
			else
				-- blush pressed in one spot spreads into clown cheeks: keep it moving in light swirls
				mk.still = if speed < 1 then mk.still + dt else math.max(0, mk.still - dt * 2)
				local radius = if id == "blush" then 0.2 + math.min(mk.still, 1.5) * 0.15 elseif id == "shadow" then (if hit.tag == "lid" or EYE_TAGS[hit.tag] then 0.42 else 0.2) else 0.13
				if not mk.zoneSets then
					mk.zoneSets = {}
					for z, list in state.zones do
						mk.zoneSets[z] = {}
						for _, c in list do
							mk.zoneSets[z][c] = true
						end
					end
				end
				-- stencil: a stroke that touches the zone colours inside the lines; only one wholly outside makes a mess
				local under, inside = view:faceCells(ctx.tip, radius), {}
				for _, c in under do
					if mk.zoneSets[kind][c] then
						table.insert(inside, c)
					end
				end
				if #inside == 0 and kind == "lips" and hit.tag == "nose" then
					under = {} -- a big nose hangs over the lips: brushing past its tip is not a smear
				end
				local cells = filterZone(state, kind, if #inside > 0 and mk.still < 1 then inside else under, color)
				if cellsOp(view, chair, "makeup:" .. kind .. ":" .. color, { t = "makeup", kind = kind, color = color }, cells) then
					hooks.event("makeup")
					local out = 0
					for _, c in cells do
						if not mk.zoneSets[kind][c] then
							out += 1
						end
					end
					if out > 3 and every("spill" .. kind, 3) then
						hooks.toast(if id == "blush" then "Clown cheeks! Lighter, moving swirls." else "Outside the lines!")
						view:express("annoyed", 0.6)
					end
					if id ~= "lipstick" then
						if every("mkpowder", 0.2) then
							play("powder", ctx.tip, 0.4)
						end
						if every("mksparkle", 0.07) then
							emit("sparkle", ctx.tip, 1)
						end
					end
				end
				if id == "lipstick" then
					loop("lipstick", ctx.tip, math.clamp(speed / 6, 0, 0.7), 0.95 + 0.1 * math.clamp(speed / 6, 0, 1))
				end
			end
		end
		-- zone complete in the ordered colour: a little reward, once per zone
		local want = orderedColor(ctx.order, kind)
		if view and state and want and not mk.done[kind] and every("mkdone", 0.5) then
			local zone, good = state.zones[kind], 0
			for _, c in zone do
				if state.makeup[kind][c] == want then
					good += 1
				end
			end
			if #zone > 0 and good / #zone >= 0.8 then
				mk.done[kind] = true
				local at = if kind == "lips" then view:mouthPosition() else view:headPosition()
				Sfx.play("ding", at, 0.6, combo("zone"))
				haptic("tick")
				if kind == "lips" then
					play("pop", at, 0.6, 1.6)
					Tools.popText(at + Vector3.new(0, 0.4, 0), "MWAH!", C(255, 120, 160))
				else
					Tools.popText(at + Vector3.new(0, 0.9, 0), "Gorgeous!", C(255, 180, 220))
				end
				view:express("happy", 1.2)
			end
		end
	elseif id == "cup" then
		-- hold to tip the cup; they can only gulp so fast, so tip too far and it spills down their face
		local water = entry.parts.water
		cup.tilt = math.clamp(cup.tilt + (if ctx.using then dt * 0.6 else -dt * 1.4), 0, 1)
		hand.toolGrip = DEFS.cup.grip * CFrame.Angles(-cup.tilt * 1.7, 0, 0)
		if water then
			water.Transparency = if cup.level > 0.02 then 0.2 else 1
			water.CFrame = entry.model:GetPivot() * (UPCYL + Vector3.new(0, -0.22 + cup.level * 0.46, 0))
		end
		local GULP = 0.4
		if cup.level > 0.01 then
			local threshold = 0.18 + (1 - cup.level) * 0.55
			local flow = math.max(0, cup.tilt - threshold) * 2.4
			meter = { math.clamp(flow / (GULP * 2), 0, 1), 0.35, 0.55 }
			if flow > 0 then
				cup.level = math.max(0, cup.level - flow * dt)
				local mouth = view and view:mouthPosition()
				if view and mouth and (ctx.tip - mouth).Magnitude < 0.75 then
					cup.drunk += math.min(flow, GULP) * dt
					view:express("drink", 0.4)
					view.cupAt = entry.model:GetPivot().Position -- their hand comes up to help
					if every("gulp", 0.55) then
						play("gulp", mouth, 0.8)
						haptic("soft")
					end
					local over = flow - GULP
					if over > 0 then
						cup.spill += over * dt
						local chin = mouth - view.cf.UpVector * 0.3
						emit("water", chin, 2, -Vector3.yAxis)
						if every("spillwet", 0.2) then
							view:wetAt(chin, 2, math.min(1, over * 3))
						end
						if every("sputter", 1) then
							play("spill_splash", chin, 0.6)
							view:vocal("gasp", 0.6)
							view:express("surprised", 0.4)
						end
					end
				else
					cup.spill += flow * dt
					emit("water", ctx.tip, 3, Hands.toolCFrame(hand).LookVector)
					if view and hit and FACE_TAGS[hit.tag] and every("pourwet", 0.2) then
						view:wetAt(hit.pos, 1.8, 0.8)
						view:express("surprised", 0.4)
					end
				end
			end
			if cup.spill > 0.3 and not cup.splashed and view then
				cup.splashed = true
				mistake(view, chair, "splash", "Splash! Tip it slowly: keep the needle in the green.")
			end
			if cup.level <= 0.01 and not cup.said then
				cup.said = true
				if cup.drunk >= 0.55 and state and not state.watered then
					hooks.send(chair, { t = "water" })
					hooks.event("water")
					hooks.toast("Ahh, refreshing!")
					haptic("thud")
				elseif cup.drunk < 0.55 then
					hooks.toast("That went everywhere except my mouth! Grab another cup.")
				end
			end
		end
	end

	-- pinch-and-stretch (bare hand, mouse or touch): press on skin grabs it, drag stretches it, let go = boing
	if pinch.soft and (id or not ctx.using or pinch.view ~= view) then
		local stretch = pinch.soft:release()
		if stretch > 0.2 and pinch.view then
			Sfx.play("boing", ctx.tip, 0.9, 1.4 - stretch * 0.6)
			pinch.view:express("surprised", 0.4)
		end
		pinch.soft, pinch.view = nil, nil
	end
	if pinch.soft then
		if pinch.soft:drag(ctx.tip) > 1.4 then -- pulled way past the limit: it slips out of the fingers
			pinch.soft:release()
			Sfx.play("boing", ctx.tip, 1, 0.8)
			Tools.popText(ctx.tip, "BOING!", C(255, 170, 220))
			CameraRig.shake(0.2)
			pinch.view:express("surprised", 0.6)
			pinch.soft, pinch.view = nil, nil
		end
	elseif not id and ctx.pressed and view and view.soft and hit and state and view.soft:canGrab(hit.vertex)
		and not view:pimpleAt(hit.pos, 0.22) and not (next(state.mask) and not state.peeled)
		and view.soft:grab(hit.pos, 0.3)
	then
		pinch.soft, pinch.view = view.soft, view
		Sfx.play("grab", hit.pos, 0.5, 1.5)
	end

	if id then
		hand.pose = DEFS[id].pose
		stepLoops(dt)
		Tools.meter(meter)
		return
	end

	-- bare hand ------------------------------------------------------------------------------------
	local pose = "rest_open"
	if state and squeeze.i and (not state.pimples[squeeze.i] or state.pimples[squeeze.i].popped ~= false) then
		view:setSqueeze(squeeze.i, 0) -- popped by a co-op partner
		squeeze.i = nil
	end
	if view and state and not pinch.soft then
		local mouth = view:mouthPosition()
		local nearMouth = (ctx.tip - mouth).Magnitude < 0.8
		if nearMouth and every("handopen", 0.5) and (state.food or pick.active) then
			view:express("openwide", 0.8)
		end
		local pimple = if hit and hit.tag ~= "scalp" then view:pimpleAt(hit.pos, 0.22) else nil

		if state.food and (pick.active or (ctx.using and view:toothAt(ctx.tip, 0.22) == state.food)) then
			-- pinch the spinach and pull: it stretches like a noodle, then lets go
			pose = "pinch"
			hand.squeeze = 0.8
			if ctx.using then
				if not pick.active then
					pick.active, pick.start = true, ctx.tip
				end
				view:express("openwide", 0.4)
				view:tugFood(ctx.tip)
				local pull = (ctx.tip - pick.start).Magnitude
				if every("tugsnd", 0.2) then
					play("squeeze", ctx.tip, 0.3, 1.4 + pull)
				end
				if pull > 0.5 then
					hooks.send(chair, { t = "pick" })
					view:tugFood(nil)
					pick.active = false
					play("pick", ctx.tip, 1)
					task.delay(0.2, Sfx.play, "chomp", mouth, 0.6)
					bits(ctx.tip, C(60, 160, 60), 2, 0.06, Vector3.new(0, 3, 0))
					Tools.popText(ctx.tip + Vector3.new(0, 0.3, 0), "SHLOOP!", C(120, 220, 100))
					hooks.toast("Spinach evicted!")
					Hands.hitstop(50)
					haptic("pop")
				end
			else
				pick.active = false
				view:tugFood(nil)
			end
		elseif squeeze.i or (ctx.using and pimple) then
			-- two-finger squeeze: hold to build pressure, ease off to keep the needle in the band;
			-- time inside the band ripens the head, pressure above it strains the skin
			local i = squeeze.i or pimple
			if squeeze.i ~= i then
				squeeze.i, squeeze.p, squeeze.core, squeeze.strain = i, 0, 0, 0
				squeeze.center = 0.5 + ((i * 37) % 10) / 40 -- each pimple wants its own pressure
				squeeze.width = if state.steamed then 0.19 else 0.14
			end
			if hit then
				squeeze.pos, squeeze.n = hit.pos, hit.normal
			end
			pose = "pinch"
			local lo, hi = squeeze.center - squeeze.width, squeeze.center + squeeze.width
			local ripe = squeeze.p >= lo and squeeze.p <= hi -- in the green everything slows down, so a person can ride it
			if ctx.using then
				squeeze.p = math.min(1, squeeze.p + dt * (if ripe then 0.3 else 0.7) * (1 + 0.2 * math.sin(os.clock() * 9)))
				squeeze.lastHold = os.clock()
			else
				squeeze.p = math.max(0, squeeze.p - dt * (if ripe then 0.45 else 1.5))
			end
			if squeeze.p >= lo and squeeze.p <= hi then
				squeeze.core += dt
				if every("ripen", 0.3) then
					play("squeeze", squeeze.pos, 0.35, 0.6 + squeeze.core * 0.5)
				end
			elseif squeeze.p > hi then
				squeeze.strain += dt * (squeeze.p - hi) * 4
				if every("strain", 0.6) then
					view:express("wince", 0.4)
				end
			end
			meter = { squeeze.p, lo, hi }
			view:setSqueeze(i, 0.4 * squeeze.p + 0.6 * squeeze.core)
			hand.squeeze = squeeze.p
			hand.jitter = squeeze.p * 0.02
			if ctx.using and every("squeeze", 0.16) then
				play("squeeze", squeeze.pos, 0.2 + 0.4 * squeeze.p, 0.8 + squeeze.p * 0.6)
				haptic("tick")
			end
			local pos, n = squeeze.pos or ctx.tip, squeeze.n or Vector3.yAxis
			if squeeze.core >= 1 then
				local perfect = squeeze.strain < 0.2
				local q = if perfect then 1 else math.clamp(1.1 - squeeze.strain, 0.15, 1) -- a clean squeeze is full marks
				squeeze.i = nil
				view:setSqueeze(i, 0)
				hooks.send(chair, { t = "pop", i = i, q = q })
				play("pop", pos, 1, (0.8 + q * 0.4) * combo("pop"))
				play("squeeze", pos, 0.35, 0.6)
				emit("sparkle", pos, 5)
				bits(pos, C(255, 245, 170), if perfect then 4 else 2, 0.05, n * 3)
				Tools.popText(pos + n * 0.4 + Vector3.new(0, 1, 0), if perfect then "PERFECT POP!" else "pop.", C(255, 250, 180))
				CameraRig.shake(if perfect then 0.45 else 0.2)
				if perfect then
					CameraRig.punch(9)
					lensSplat()
					emit("stars", view:headPosition() + Vector3.new(0, 1.3, 0), 10) -- over the head: glare on the face hid the pop
					task.delay(0.18, Sfx.play, "ding", pos, 0.5, combo("zone"))
				end
				hooks.event("pop")
			elseif squeeze.strain > 1 then
				squeeze.i = nil
				view:setSqueeze(i, 0)
				hooks.send(chair, { t = "pop", i = i, q = 0.15 })
				mistake(view, chair, "pinch", "Too hard! Ease off to stay in the green.")
				play("pop", pos, 1, 0.7)
				bits(pos, C(255, 245, 170), 4, 0.07, n * 5)
			elseif os.clock() - squeeze.lastHold > 0.8 then
				squeeze.i = nil -- wandered off: start again later
				view:setSqueeze(i, 0)
			end
		elseif hit and ctx.using and next(state.mask) and not state.peeled and (FACE_TAGS[hit.tag] or peel.active) then
			-- peel: needs a set mask, starts at an edge, and tears if you yank it
			pose = "pinch"
			local set = view:maskSetFraction()
			if not peel.active then
				if set < 0.6 then
					if every("wetmask", 2) then
						hooks.toast("Still wet! Wait until the mask goes pale and matte.")
					end
				else
					local m, bare = 0, 0
					for _, c in view:faceCells(ctx.tip, 0.25) do
						if state.mask[c] then
							m += 1
						else
							bare += 1
						end
					end
					if m > 0 and (bare > 0 or peel.progress > 0) then
						peel.active, peel.last = true, ctx.tip
						play("mask_peel", ctx.tip, 0.4, 1.2)
					elseif every("edgehint", 3) then
						hooks.toast("Pinch the EDGE of the mask to start peeling.")
					end
				end
			end
			if peel.active then
				local step = (ctx.tip - peel.last).Magnitude
				peel.last = ctx.tip
				if speed > 9 then
					if every("tear", 0.5) then
						peel.tears += 1
						Tools.popText(ctx.tip, "RIIIP!", C(255, 110, 110))
						bits(ctx.tip, C(185, 225, 180), 3, 0.08)
						play("mask_peel", ctx.tip, 0.7, 1.6)
						view:express("wince", 0.4)
					end
				else
					local before = peel.progress
					peel.progress = math.min(1, peel.progress + step / 1.8)
					if math.floor(peel.progress * 18) > math.floor(before * 18) then
						haptic("tick")
					end
				end
				view:peelTo(peel.progress)
				loop("mask_spread", ctx.tip, math.clamp(speed / 6, 0.1, 0.8), 0.7 + speed * 0.04) -- sticky crackle
				meter = { math.min(speed / 12, 1), 0, 0.75 }
				if peel.progress >= 1 then
					local q = math.clamp((if set >= 1 then 1 else 0.5) - 0.25 * peel.tears, 0.1, 1)
					hooks.send(chair, { t = "peel", q = q })
					if q >= 0.95 then
						Tools.popText(ctx.tip + hit.normal * 0.5, "ONE-PIECE PEEL!", C(255, 230, 90))
						emit("stars", ctx.tip, 26)
						CameraRig.shake(0.3)
						Sfx.play("peel_long", ctx.tip, 0.9, 1)
						flySheet(view:headPosition() - view.cf.LookVector * 0.6, -view.cf.LookVector)
					else
						Tools.popText(ctx.tip + hit.normal * 0.4, if peel.tears > 0 then "torn..." else "peeled", C(185, 225, 180))
						play("mask_peel", ctx.tip, 0.9)
					end
					Hands.hitstop(30)
					haptic("pop")
					peel.active, peel.progress, peel.tears = false, 0, 0
					hooks.event("peel")
				end
			end
		elseif hit and ctx.using and (hit.tag == "scalp" or FACE_TAGS[hit.tag]) then
			-- massage: slow steady circles melt them; frantic rubbing just tickles
			pose = "massage_knead"
			local n = hit.normal
			local u = n:Cross(Vector3.yAxis)
			if u.Magnitude < 0.1 then
				u = n:Cross(Vector3.xAxis)
			end
			u = u.Unit
			local w = n:Cross(u)
			massage.center = if massage.center then massage.center:Lerp(ctx.tip, dt * 1.5) else ctx.tip
			local d = ctx.tip - massage.center
			local ang = math.atan2(d:Dot(w), d:Dot(u))
			if massage.last and d.Magnitude > 0.05 then
				local da = (ang - massage.last + math.pi) % (2 * math.pi) - math.pi
				if massage.acc == 0 then
					massage.t0 = os.clock()
				end
				-- any slow rub counts, circles just count best: a floppy hand rarely draws a clean one
				massage.acc += math.max(math.abs(da), (ctx.tip - (massage.tip or ctx.tip)).Magnitude * 2.5)
			end
			massage.tip = ctx.tip
			massage.last = ang
			hand.squeeze = 0.25 + 0.25 * math.sin(ang * 2) -- kneading fingers
			loop("cream_rub", ctx.tip, math.clamp(speed / 8, 0, 0.35), 0.8)
			if massage.acc > 1.5 and every("massage", 0.3) then
				local tempo = massage.acc / math.max(0.1, os.clock() - massage.t0)
				if tempo > 24 then
					if every("tooFast", 4) then
						hooks.toast("Slower... big, gentle circles.")
					end
				else
					local before = state.massage
					if before < 1 then
						hooks.send(chair, { t = "massage", amt = math.min(massage.acc / (2 * math.pi) * 0.2, 0.05) }) -- server caps at 0.05
					end
					if before < 1 and state.massage >= 1 then
						meltdown(view)
					elseif before < 0.5 and state.massage >= 0.5 then
						Tools.popText(view:headPosition() + Vector3.new(0, 1, 0), "mmmmh...", C(255, 200, 230))
						view:vocal("ooh", 0.8)
					end
					haptic("soft")
					if every("hum", 2.5) then
						local melt = view.melt or 0
						view:vocal(if melt > 0.5 then "aah" else "hum", 0.6, 1.1 - melt * 0.3) -- the voice sinks as they melt
					end
					if (view.melt or 0) > 0.7 and every("zzz", 4) then
						Tools.popText(view:headPosition() + Vector3.new(0.4, 1, 0), "z z z", C(180, 200, 255))
					end
					hooks.event("massage")
				end
				massage.acc = 0
			end
		else
			pick.active = false
			massage.last, massage.center, massage.tip, massage.acc = nil, nil, nil, 0
			if peel.active then
				peel.active = false -- let go mid-peel: the flap stays lifted, pinch again to carry on
			end
			pose = if hit and (ctx.tip - hit.pos).Magnitude < 1.2 then "hover" else "rest_open"
		end
	elseif squeeze.i and view then
		view:setSqueeze(squeeze.i, 0)
		squeeze.i = nil
	end
	if not squeeze.i and pose ~= "massage_knead" and pose ~= "pinch" then
		hand.squeeze = 0
	end
	if hand.vel.Magnitude > 14 then
		pose = "swat"
	end
	if pinch.soft then
		pose = "pinch"
	end
	hand.pose = pose
	stepLoops(dt)
	Tools.meter(meter)
end

local meterShown = false
function Tools.meter(m)
	if m then
		hooks.meter(m[1], m[2], m[3])
		meterShown = true
	elseif meterShown then
		hooks.meter(nil)
		meterShown = false
	end
end

Tools.flush = flush -- send queued cells now (before Finish, so the last strokes count)

function Tools.step()
	if os.clock() - lastFlush >= BATCH then
		lastFlush = os.clock()
		flush()
	end
	updateTubes()
	updatePellets()
end

-- Stop loops when nothing is held (or the hand switched).
function Tools.silence()
	for name in loopLvl do
		Sfx.loop(name, false)
	end
	table.clear(loopLvl)
	for _, n in { "clipper_loop", "suction_loop", "rinse_loop", "foam_loop" } do
		Sfx.loop(n, false)
	end
	Tools.meter(nil)
end

----------------------------------------------------------------------------------------------------
-- Contact: hand or tool tip overlapping the head pushes it; a fast swipe is a slap.
local HEAD_R = 1.05
local SLAP_SPEED = 20
local SWING_SPEED = 9 -- hand speed that counts once the cursor has been flicked (init.client SWING)
local lastSlap = 0

-- Ops carry head-local points: the customer's spun seat frame (CustomerView.cf when available).
local function seatFrame(view, chair)
	return view.cf or (Config.CHAIRS[chair] * CFrame.Angles(0, view.state.spin or 0, 0))
end

-- points = {Vector3}; returns true if touching the head
function Tools.contact(hand, view, chair, points, steady, active)
	if not view then
		return false
	end
	local c = view:headPosition()
	local now0 = os.clock()
	local slapSpeed = SLAP_SPEED * (1 + CameraRig.back() / 4.4) -- from farther back the same mouse move sweeps the hand faster
	local touching = false
	for i, p in points do
		local d = p - c
		local dist = d.Magnitude
		if dist < HEAD_R and dist > 1e-3 then
			touching = true
			local n = d / dist
			local vIn = -hand.vel:Dot(n)
			if not hand.held and now0 < (hand.swingUntil or 0) + 0.1 and hand.vel.Magnitude > SWING_SPEED then
				vIn = math.max(vIn, slapSpeed + 0.1, hand.vel.Magnitude) -- a flick across the cheek is a slap from any angle
			end
			if not active then
				continue
			end
			-- dent the jelly face (fingertips, palm = 3rd point, tool tip); a pinching hand only pulls
			if view.soft and pinch.soft ~= view.soft then
				local r = if hand.held then 0.07 elseif i == 3 then 0.16 else 0.1
				view.soft:touch(p, r, hand.vel, if hand.pose == "massage_knead" then 1 else 0.2)
			end
			local now = os.clock()
			if vIn > slapSpeed and not hand.held and now - lastSlap > 0.6 then
				lastSlap = now
				local seat = seatFrame(view, chair)
				local v = seat:VectorToObjectSpace(hand.vel)
				local op = { t = "slap", at = seat:PointToObjectSpace(p), v = if v.Magnitude > 150 then v.Unit * 150 else v }
				hooks.send(chair, op) -- send() adds the hitstop, haptic and the free-first-slap rule
				emit("stars", p, 20)
				play("slap", p, 1, 0.9 + 0.2 * math.clamp((vIn - 20) / 30, 0, 1)) -- harder swing, higher crack
				task.delay(0.08, Sfx.play, "boing", p, 0.9, 0.9 + math.random() * 0.3)
				Tools.popText(p + n * 0.5, "SLAP!", C(255, 90, 90))
				CameraRig.shake(0.6)
				CameraRig.punch(10)
				Hands.impulse(hand, n * vIn * 0.6) -- recoil
				hooks.toast("SLAP! The customer will remember that... (-10)")
				hooks.event("slap")
			elseif vIn > 2 then
				-- a tool being used rests on the skin: only a real knock moves the head (every stroke used to shove it)
				local k = if hand.held and hand.wasTouching and vIn < 14 then 0.05 elseif steady then 0.25 else 0.6
				local push = hand.vel * 0.25 * k - n * (HEAD_R - dist) * 6 * k
				view:push(p, push)
				if every("bump", 0.15) then
					local seat = seatFrame(view, chair)
					hooks.sendOnly(chair, { t = "bump", at = seat:PointToObjectSpace(p), v = seat:VectorToObjectSpace(push) })
					if vIn > 8 and every("boing", 0.4) then
						Sfx.play("boing", p, 0.6, 1.2)
					end
				end
			end
		end
	end
	return touching
end

return Tools
