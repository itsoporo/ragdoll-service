-- ToolDefs: what every tool looks like, how it sits in the hand and on the bench, and how it moves while it is used (client
-- only). The rungs of the upgrade ladders are modelled (ToolModels, ClipperModel); the others are built here from Parts. All list their
-- moving parts the same way (`joints`, drawn exploded on design/png/15, 24-26 and 31) and one driver, ToolDefs.step, animates them,
-- for your own hands and for a partner's: all it needs to know is whether the tool is being used. Key frames: design/png/32-34.
local ToolModels = require(script.Parent:WaitForChild("ToolModels"))
local ClipperModel = require(script.Parent:WaitForChild("ClipperModel"))
local PoreStream = require(script.Parent:WaitForChild("PoreStream"))
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local State = require(Shared:WaitForChild("CustomerState"))
local Towels = require(Shared:WaitForChild("Towels"))

local ToolDefs = { clearTowel = Towels.clear }

-- Tool space: pivot at the grip, working tip toward -Z, +Y up.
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

local BALL, CYL, BLOCK = Enum.PartType.Ball, Enum.PartType.Cylinder, Enum.PartType.Block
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
-- rest (pivot on the bench spot) | stays = it stays there and something else goes into the hand (bench = the def of what stays) | pose | gap (hover distance from the surface while touching) | points = held like a pistol, barrel along the arm | aside(eye, left, from the head's middle, normal) = the direction it points in, instead of along the skin
-- joints[name] = moving parts of that name (as in ToolData): { kind = "turn" (degrees) | "slide" (studs), at, axis, range, rest }
-- load() = build has to wait for this (yields), unless ready() | play(move, s) poses them: move(name, amount), s = the driver's state (ToolDefs.step). beat = strokes a second while used
local PI2 = 2 * math.pi
local function shuttle(s, hz: number): number -- back and forth while the motor runs, 0..1
	return 0.5 + 0.5 * math.sin(s.t * PI2 * hz) * s.on
end
DEFS.clippers = {
	pose = "grip_clippers",
	grip = aim(Vector3.new(-0.8, -0.45, -0.45)),
	tip = Vector3.new(0, -0.05, -0.72),
	rest = at(0, 0.27, 0) * CFrame.Angles(0, 0.3, 0) * CFrame.Angles(0.06, 0, 0), -- on the pad by its heel, nose up: the long guards clear the bench
	gap = 0.02,
	load = ClipperModel.load,
	ready = ClipperModel.ready,
	build = function(m)
		if ClipperModel.modelled() then
			return ClipperModel.fill(m, CFrame.identity)
		end
		add(m, BLOCK, Vector3.new(0.34, 0.3, 1.0), at(0, 0, -0.1), C(40, 170, 170))
		add(m, BALL, Vector3.new(0.34, 0.3, 0.34), at(0, 0, 0.4), C(40, 170, 170))
		add(m, BLOCK, Vector3.new(0.36, 0.06, 0.5), at(0, 0.16, -0.1), C(255, 220, 80)) -- racing stripe
		add(m, BLOCK, Vector3.new(0.4, 0.12, 0.14), at(0, -0.02, -0.65), C(200, 205, 215), METAL)
		for i = -2, 2 do
			add(m, BLOCK, Vector3.new(0.05, 0.08, 0.1), at(i * 0.075, -0.06, -0.74), C(230, 230, 240), METAL).Name = "cutter"
		end
		add(m, BLOCK, Vector3.new(0.12, 0.05, 0.14), at(-0.055, 0.2, -0.25), C(250, 90, 80)).Name = "switch"
		add(m, CYL, Vector3.new(0.3, 0.08, 0.08), FWDCYL + Vector3.new(0, 0, 0.62), C(30, 30, 30))
		local light = add(m, BALL, Vector3.new(0.08, 0.08, 0.08), at(0.1, 0.16, 0.2), C(90, 255, 120), NEON)
		-- clip-on guard comb under the blades: taller = longer cut (resized for the chosen guard while held)
		local guard = add(m, BLOCK, Vector3.new(0.42, 0.1, 0.3), at(0, -0.13, -0.6), C(40, 40, 50), nil, { Transparency = 0.25 })
		return { light = light, guard = guard }
	end,
	joints = {
		cutter = { kind = "slide", at = { 0, -0.06, -0.74 }, axis = { 1, 0, 0 }, range = { -0.024, 0.024 }, rest = 0.5 }, -- half a tooth each way
		switch = { kind = "slide", at = { -0.055, 0.2, -0.25 }, axis = { 0, 0, 1 }, range = { 0, -0.036 }, rest = 0 },
	},
	idle = 0.5, -- the motor hums for as long as they are held
	play = function(move, s)
		move("cutter", shuttle(s, 13))
		move("switch", math.min(1, s.on * 2))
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
		add(m, BLOCK, Vector3.new(0.08, 0.22, 0.08), at(0, 0.28, -0.25), C(250, 90, 140)).Name = "trigger"
		add(m, CYL, Vector3.new(0.12, 0.08, 0.08), FWDCYL + Vector3.new(0, 0.5, -0.38), C(40, 40, 40))
		return {}
	end,
	joints = { trigger = { kind = "turn", at = { 0, 0.38, -0.24 }, axis = { 1, 0, 0 }, range = { 0, -32 }, rest = 0 } },
	up = 25, down = 7, -- one pull a press
	play = function(move, s)
		move("trigger", s.on)
	end,
}
local towels = setmetatable({}, { __mode = "k" })
DEFS.towel = {
	ready = ToolModels.towelReady,
	load = ToolModels.loadTowel,
	pose = "massage_knead",
	grip = at(0, 0.12, 0.05),
	tip = Vector3.new(0, -0.1, -0.35),
	rest = at(0, 0.12, 0),
	gap = 0.06,
	build = function(m)
		local bones = ToolModels.towel(m)
		if bones then
			towels[m] = bones
			return {}
		end
		local cream = C(255, 235, 204)
		add(m, BLOCK, Vector3.new(0.75, 0.2, 0.66), at(0, 0, -0.05), cream)
		for _, x in { 0.216, 0.29 } do
			add(m, BLOCK, Vector3.new(0.035, 0.205, 0.665), at(x, 0, -0.05), C(46, 157, 157))
		end
		add(m, BLOCK, Vector3.new(0.74, 0.06, 0.31), at(0, 0.07, -0.525), cream).Name = "flap"
		return {}
	end,
	joints = { flap = { kind = "turn", at = { 0, 0.07, -0.38 }, axis = { 1, 0, 0 }, range = { -25, 25 }, rest = 0.35 } },
	play = function(move, s)
		move("flap", 0.35 + 0.35 * math.sin(s.t * 9) * s.on)
	end,
}
-- Nose strips: the box stays on the bench, what you take is one strip, flat under the fingers.
local stripBox = {
	pose = "massage_knead",
	grip = at(0, 0.12, 0.05),
	tip = Vector3.new(0, -0.1, -0.5),
	rest = at(0, 0.17, 0) * CFrame.Angles(0, 0.25, 0),
	gap = 0.05,
	build = function(m)
		add(m, BLOCK, Vector3.new(0.78, 0.34, 0.5), at(0, 0, 0), C(150, 232, 212))
		add(m, BLOCK, Vector3.new(0.8, 0.07, 0.52), at(0, 0.15, 0), C(255, 150, 190))
		add(m, BLOCK, Vector3.new(0.5, 0.01, 0.1), at(0, 0.187, 0), C(60, 50, 80)) -- the slot, and the next one looking out of it
		add(m, BLOCK, Vector3.new(0.42, 0.2, 0.015), at(0, 0.26, 0) * CFrame.Angles(0.3, 0, 0), C(255, 255, 255))
		add(m, BALL, Vector3.new(0.17, 0.17, 0.17), at(0, -0.04, 0.24), C(255, 206, 170)) -- a nose with a strip on it
		add(m, BLOCK, Vector3.new(0.34, 0.07, 0.02), at(0, -0.03, 0.325), C(255, 255, 255))
		return {}
	end,
}
DEFS.strip = {
	bench = stripBox,
	stays = true,
	pose = stripBox.pose, grip = stripBox.grip, tip = stripBox.tip, rest = stripBox.rest, gap = stripBox.gap,
	build = function(m)
		add(m, BLOCK, Vector3.new(0.8, 0.012, 0.24), at(0, -0.1, -0.5), C(252, 252, 252))
		add(m, BLOCK, Vector3.new(0.34, 0.014, 0.34), at(0, -0.1, -0.5), C(252, 252, 252)) -- taller over the nose
		for _, x in { -0.43, 0.43 } do
			add(m, BLOCK, Vector3.new(0.07, 0.013, 0.24), at(x, -0.1, -0.5), C(150, 232, 212))
		end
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
		add(m, CYL, Vector3.new(0.2, 0.12, 0.12), UPCYL + Vector3.new(0, 0.45, 0), C(235, 235, 240)).Name = "pump"
		add(m, BLOCK, Vector3.new(0.14, 0.1, 0.4), at(0, 0.55, -0.18), C(255, 255, 255)).Name = "pump"
		local bubble = add(m, BALL, Vector3.new(0.16, 0.16, 0.16), at(0, 0.56, -0.42), C(255, 255, 255), nil, { Transparency = 0.2, Name = "pump" })
		return { bubble = bubble }
	end,
	joints = { pump = { kind = "slide", at = { 0, 0.55, 0 }, axis = { 0, 1, 0 }, range = { 0, -0.13 }, rest = 0 } },
	beat = 2.5, jaw = "pump", -- as often as a held can puffs (Tools "autopump")
	play = function(move, s)
		move("pump", s.shut)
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
		add(m, BLOCK, Vector3.new(0.1, 0.05, 0.42), at(0, -0.14, 0), C(250, 90, 80)).Name = "lever"
		return {}
	end,
	joints = { lever = { kind = "turn", at = { 0, -0.12, -0.2 }, axis = { 1, 0, 0 }, range = { 22, 0 }, rest = 0 } },
	play = function(move, s)
		move("lever", s.on)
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
		add(m, BLOCK, Vector3.new(0.11, 0.1, 0.22), at(0, -0.06, -0.72), C(255, 255, 255)).Name = "bristles"
		add(m, BLOCK, Vector3.new(0.115, 0.045, 0.1), at(0, -0.09, -0.72), C(120, 230, 200)).Name = "bristles"
		return {}
	end,
	joints = { bristles = { kind = "slide", at = { 0, -0.06, -0.72 }, axis = { 0, 0, 1 }, range = { -0.045, 0.045 }, rest = 0.5 } },
	play = function(move, s)
		move("bristles", shuttle(s, 9))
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
		bullet.Name, nub.Name = "bullet", "bullet"
		return { colorParts = { bullet, nub } }
	end,
	joints = { bullet = { kind = "slide", at = { 0, 0, -0.3 }, axis = { 0, 0, 1 }, range = { 0.19, 0 }, rest = 1 } },
	play = function(move, s) -- twists up when it is taken
		move("bullet", math.min(1, s.held / 0.4))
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
		head.Name = "head"
		return { colorParts = { head } }
	end,
	joints = { head = { kind = "turn", at = { 0, 0, -0.5 }, axis = { 0, 1, 0 }, range = { -20, 20 }, rest = 0.5 } },
	play = function(move, s)
		move("head", shuttle(s, 2.2))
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
		local head = add(m, CYL, Vector3.new(0.2, 0.11, 0.11), FWDCYL + Vector3.new(0, 0, -0.62), C(125, 40, 110)) -- (a Ball is as big as its smallest side)
		head.Name = "head"
		return { colorParts = { head } }
	end,
	joints = { head = { kind = "turn", at = { 0, 0, -0.52 }, axis = { 0, 1, 0 }, range = { -22, 22 }, rest = 0.5 } },
	play = function(move, s)
		move("head", shuttle(s, 2.8))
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
		add(m, BLOCK, Vector3.new(0.05, 0.1, 0.05), at(0, 0, -0.78), C(230, 230, 240), METAL).Name = "blade" -- narrow: one stroke, one slit
		return {}
	end,
	joints = { blade = { kind = "slide", at = { 0, 0, -0.78 }, axis = { 0, 1, 0 }, range = { -0.03, 0.03 }, rest = 0.5 } },
	idle = 0.5,
	play = function(move, s)
		move("blade", shuttle(s, 13))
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
		add(m, CYL, Vector3.new(0.55, 0.4, 0.4), UPCYL, C(255, 255, 255), nil, { Transparency = 0.55 }) -- the level shows through
		add(m, CYL, Vector3.new(0.12, 0.42, 0.42), UPCYL + Vector3.new(0, 0.05, 0), C(80, 170, 255))
		local water = add(m, CYL, Vector3.new(0.03, 0.36, 0.36), UPCYL + Vector3.new(0, 0.24, 0), C(90, 180, 255), GLASS, { Name = "water" })
		return { water = water }
	end,
	joints = { water = { kind = "slide", at = { 0, 0.24, 0 }, axis = { 0, 1, 0 }, range = { -0.46, 0 }, rest = 1 } },
	down = 1,
	play = function(move, s) -- s.level: what is left in your own cup (Tools); a partner's just drains while it is tipped
		move("water", s.level or math.max(0, 1 - s.t / 3))
	end,
	decor = function(m, spot)
		-- water cooler
		add(m, BLOCK, Vector3.new(0.9, 1.4, 0.9), spot * at(-1.2, 0.7, 0.1), C(240, 240, 245))
		add(m, CYL, Vector3.new(1.0, 0.8, 0.8), spot * at(-1.2, 1.9, 0.1) * UPCYL, C(120, 200, 255), GLASS, { Transparency = 0.35 })
		add(m, BLOCK, Vector3.new(0.12, 0.12, 0.2), spot * at(-1.2, 1.1, -0.5), C(80, 140, 255))
	end,
}


----------------------------------------------------------------------------------------------------
-- The modelled ladders: where they sit and what moves comes from ToolData, only the motion is written here.
local function snips(move, s)
	move("bladeA", s.shut)
	move("bladeB", s.shut)
end
local function modelled(id: string, model: string, def)
	local on = ToolModels.info(model)
	local held = if on.held then ToolModels.info(on.held) else on
	def.model, def.heldModel, def.stays = model, on.held, on.held ~= nil
	def.pose, def.grip, def.tip, def.gap, def.rest, def.joints = held.pose, held.grip, held.tip, held.gap, on.rest, ToolModels.joints(on.held or model)
	def.points = def.pose == "hold_glass"
	DEFS[id] = def
	return def
end
modelled("safetyscissors", "safetyscissors", { beat = State.CUT.safetyscissors.beat, jaw = "bladeA", play = snips })
modelled("scissors", "kitchenscissors", { beat = State.CUT.scissors.beat, jaw = "bladeA", play = snips })
modelled("handtrimmer", "handtrimmer", {
	beat = State.CUT.handtrimmer.beat, jaw = "lever",
	play = function(move, s)
		move("lever", s.shut)
		move("spring", s.shut)
		move("cutter", 0.5 + 0.5 * math.sin(s.phase * PI2 * 2)) -- over and back twice a squeeze, and centred again at its end
	end,
})
local brush = modelled("hairbrush", "hairbrush", {
	play = function(move, s)
		move("bristles", shuttle(s, 3))
	end,
})
-- The narrow shaft runs across the curled fingers, exiting beside the thumb.
-- The clippers' diagonal grip put the butt above the little-finger side of the fist.
brush.pose = "grip_brush"
brush.grip = CFrame.lookAlong(Vector3.new(-0.09, 0.065, 0.112), -Vector3.xAxis, Vector3.yAxis)
modelled("fan", "fan", {
	up = 3, down = 0.9, spin = 5, -- turns a second at full speed; it coasts down
	play = function(move, s)
		move("rotor", s.turns)
	end,
})
modelled("leafblower", "leafblower", {
	up = 2.5, down = 0.8, spin = 3.4,
	play = function(move, s)
		move("button", if s.using then 1 else 0)
		move("impeller", s.turns)
	end,
})
modelled("airblower", "airblower", {
	oneShot = true, -- every press is one full blast (s.blasts)
	play = function(move, s)
		move("button", if s.using then 1 else 0)
		move("needle", 0.12 + 0.88 * s.kick)
		move("nozzle", s.kick)
	end,
})
modelled("cream", "creamjar", {})
modelled("maskbrush", "maskspreader", {
	decor = function(m, spot) -- the tub stays on the bench
		ToolDefs.fill(m, "masktub", spot * at(0.45, 0, 0.35))
	end,
	play = function(move, s) -- the clay presses flat against the spreader and springs back (further in it comes out underneath)
		move("clay", s.on * (0.25 + 0.2 * math.sin(s.t * 11)))
	end,
})
modelled("extractor", "tweezers", {
	beat = 4, jaw = "prongA",
	play = function(move, s)
		move("prongA", s.shut)
		move("prongB", s.shut)
	end,
})
local machine = modelled("suction", "skinvac", {
	up = 4, down = 1.5, spin = 2.6,
	play = function(move, s)
		move("button", if s.using then 1 else 0)
		move("swirl", s.turns)
		move("turret", 1 - s.on) -- one whirl round as it starts, one back as it stops
	end,
})
-- The machine is far too big for a close-up of a nose: it works on the bench, and what you take is its wand, on a hose (Tools).
DEFS.suction = {
	bench = machine,
	stays = true,
	pose = "grip_suction_wand",
	grip = PENCIL,
	tip = Vector3.new(0, 0, -1),
	aside = PoreStream.lean,
	rest = machine.rest,
	gap = 0.02,
	build = function(m)
		add(m, CYL, Vector3.new(0.48, 0.15, 0.15), FWDCYL + Vector3.new(0, 0, 0.06), C(250, 250, 255)) -- thin: the chamber shows past it
		PoreStream.dress(m, Vector3.new(0, 0, -1))
		add(m, BLOCK, Vector3.new(0.05, 0.03, 0.2), at(0, 0.08, 0.06), C(90, 255, 160), NEON).Name = "button"
		for i = 0, 2 do -- the fan at its tail, where the stylist sees it
			add(m, BLOCK, Vector3.new(0.07, 0.13, 0.03), CFrame.new(0, 0, 0.33) * CFrame.Angles(0, 0, i * PI2 / 3) * CFrame.new(0, 0.085, 0) * CFrame.Angles(0, 0.5, 0), if i == 0 then C(255, 200, 40) else C(255, 92, 158)).Name = "rotor"
		end
		add(m, CYL, Vector3.new(0.05, 0.09, 0.09), FWDCYL + Vector3.new(0, 0, 0.33), C(255, 200, 40), METAL).Name = "rotor"
		return {}
	end,
	joints = {
		rotor = { kind = "turn", at = { 0, 0, 0.33 }, axis = { 0, 0, 1 }, range = { 0, 360 }, rest = 0 },
		button = { kind = "slide", at = { 0, 0.08, 0.06 }, axis = { 0, 0, 1 }, range = { 0, -0.06 }, rest = 0 },
	},
	up = 4, down = 1.2, spin = 4,
	play = function(move, s)
		move("rotor", s.turns)
		move("button", if s.using then 1 else 0)
	end,
}

-- A padlock as long as a finger, standing on the near edge of the tool's pad and leaning back to face the stylist.
function ToolDefs.padlock(parent, spot: CFrame)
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

ToolDefs.DEFS = DEFS
function ToolDefs.def(id: string)
	return DEFS[id]
end

----------------------------------------------------------------------------------------------------
-- The driver. One state per model in use, forgotten with it.
--   using, t = seconds the motor has run, held = seconds in the hand, on = 0..1 how far it has spun up (def.up / down, per second)
--   phase, shut, bites, beats: tools with a beat: 0..1 through one stroke; how closed the jaws are; how often they have met
--   turns: rotor; blasts, kick: the pressure blower
local states = setmetatable({}, { __mode = "k" })
local defOf = setmetatable({}, { __mode = "k" }) -- [model] = the def it was built from

-- Jaws over one stroke: open wide, snap shut at BITE, stay a moment, back to where they rest.
ToolDefs.BITE = 0.5
local function jaws(phase: number, rest: number): number
	if phase < 0.33 then
		return rest * (1 - phase / 0.33) ^ 2
	elseif phase < 0.5 then
		return ((phase - 0.33) / 0.17) ^ 2
	elseif phase < 0.64 then
		return 1
	end
	local a = (phase - 0.64) / 0.36
	return 1 + (rest - 1) * a * a * (3 - 2 * a)
end

function ToolDefs.state(model: Model)
	local s = states[model]
	if not s then
		s = { on = 0, t = 0, held = 0, turns = 0, phase = 0, shut = nil, bites = 0, beats = 0, blasts = 0, kick = 0, posed = false }
		states[model] = s
	end
	return s
end

-- Everything but the parts: also run by tools/blender/render_tools.py for the key frame sheets.
function ToolDefs.advance(def, s, using: boolean, dt: number)
	s.held += dt
	local want = if using then 1 else def.idle or 0
	s.on += math.clamp(want - s.on, -dt * (def.down or 5), dt * (def.up or 10))
	s.t += dt * (if s.on > 0 then 1 else 0)
	s.turns += dt * (def.spin or 0) * s.on
	if def.beat then
		if using and s.phase == 0 then
			s.phase = 0.18 -- the first stroke answers at once
		end
		if s.phase > 0 then -- a stroke that has begun is finished
			local before = s.phase
			s.phase += dt * def.beat
			if before < ToolDefs.BITE and s.phase >= ToolDefs.BITE then
				s.bites += 1
			end
			if s.phase >= 1 then
				s.beats += 1
				s.phase = if using then math.max(1e-3, s.phase % 1) else 0
			end
		end
		s.shut = jaws(s.phase, def.joints[def.jaw].rest)
	end
	if def.oneShot then
		s.kick = math.max(0, s.kick - dt * 5)
		if using and not s.using then
			s.blasts, s.kick = s.blasts + 1, 1
		end
	end
	s.using = using
end

local function pose(model: Model, def, s)
	local root = model.PrimaryPart
	if not root then
		return -- destroyed meanwhile: a better rung took its place while it hopped back to the bench or its parts were on their way
	end
	if not s.parts or s.children ~= #model:GetChildren() then -- a modelled tool gets its parts when they are ready
		s.parts, s.children = {}, #model:GetChildren()
		for _, p in model:GetChildren() do
			if def.joints and def.joints[p.Name] then
				s.parts[p.Name] = s.parts[p.Name] or {}
				table.insert(s.parts[p.Name], { p, p:GetAttribute("Home") })
			end
		end
	end
	local pivot = root.CFrame
	def.play(function(name, amount)
		local list = s.parts[name]
		if list then
			local to = pivot * ToolModels.motion(def.joints[name], amount)
			for _, e in list do
				(e[1] :: BasePart).CFrame = to * e[2]
			end
		end
	end, s)
end

-- Every frame after model:PivotTo (Hands.render). A tool that lies still in the hand costs nothing.
function ToolDefs.step(model: Model, using: boolean, dt: number)
	local def = defOf[model]
	if not def or not def.play then
		return
	end
	local s = ToolDefs.state(model)
	ToolDefs.advance(def, s, using, dt)
	if towels[model] and model.PrimaryPart then
		s.rails = s.rails or Towels.new()
		Towels.step(s.rails, model.PrimaryPart.CFrame, dt, using, towels[model])
		return
	end
	local moving = using or s.on > 0 or s.phase > 0 or s.kick > 0 or s.held < 0.6
	if moving or s.posed or s.children ~= #model:GetChildren() then
		s.posed = moving
		pose(model, def, s)
	end
end

-- Back on the bench: everything as it was built.
function ToolDefs.rest(model: Model)
	local def = defOf[model]
	states[model] = nil
	if towels[model] then
		for _, bone in towels[model] do
			bone.Transform = CFrame.identity
		end
		return
	end
	if def.joints then
		pose(model, { joints = def.joints, play = function(move)
			for name, joint in def.joints do
				move(name, joint.rest)
			end
		end }, {})
	end
end

----------------------------------------------------------------------------------------------------
-- Building
function ToolDefs.fill(model: Model, id: string, to: CFrame?)
	local from = ToolModels.build(id) -- may yield
	local root = model.PrimaryPart
	if not root then -- destroyed while the mesh was on its way: a better rung took its place on the bench
		from:Destroy()
		return false
	end
	local pivot = to or root.CFrame
	for _, p in from:GetChildren() do
		if p ~= from.PrimaryPart then
			p.CFrame = pivot * p.CFrame
			p.Parent = model
		end
	end
	from:Destroy()
	return true
end

-- model (named after the tool, PrimaryPart "Pivot"), parts. held = what goes into the hand, where that is something else (cream).
-- A modelled tool that has not been built yet comes empty (its parts table too) and is filled in a moment later: `ready` is called then.
function ToolDefs.build(id: string, held: boolean?, ready: ((Model) -> ())?): (Model, { [string]: any })
	local def = DEFS[id]
	def = if def.bench and not held then def.bench else def
	local m = Instance.new("Model")
	m.Name = id
	defOf[m] = def
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Size = Vector3.new(0.05, 0.05, 0.05)
	pivot.Transparency = 1
	pivot.Anchored, pivot.CanCollide, pivot.CanQuery, pivot.CanTouch = true, false, false, false
	pivot.CFrame = CFrame.identity
	pivot.Parent = m
	m.PrimaryPart = pivot
	local parts = {}
	local which = if held and def.heldModel then def.heldModel else def.model
	local function make()
		local cf = pivot.CFrame
		m:PivotTo(CFrame.identity) -- it may already lie on its bench
		for name, p in def.build(m) do
			parts[name] = p
		end
		for name in def.joints or {} do
			for _, p in m:GetChildren() do
				if p.Name == name then
					p:SetAttribute("Home", p.CFrame)
				end
			end
		end
		m:PivotTo(cf)
		ToolDefs.rest(m)
	end
	if def.build and (not def.ready or def.ready()) then
		make()
	elseif def.build then
		task.spawn(function()
			def.load()
			if not m.PrimaryPart then
				return -- as in fill
			end
			make()
			if ready then
				ready(m)
			end
		end)
	elseif ToolModels.ready(which) then
		ToolDefs.fill(m, which)
	else
		task.spawn(function()
			if ToolDefs.fill(m, which) and ready then
				ready(m)
			end
		end)
	end
	return m, parts
end

return ToolDefs
