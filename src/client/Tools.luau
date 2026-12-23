-- Tools: chunky Part-built tool models on each station, grab/drop, and each tool's behaviour turning
-- hand contact into CustomerState ops (applied locally at once, sent to the server in batches).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))

local Hands = require(script.Parent.Hands)
local Sfx = require(script.Parent.Sfx)
local CameraRig = require(script.Parent.CameraRig)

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
	rest = at(0, 0.16, 0) * CFrame.Angles(0, 0.3, 0),
	gap = 0.02,
	build = function(m)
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

local stations = {} -- [chair] = {[id] = entry}; entry = {id, chair, model, parts, restCF, locked, heldBy}
local unlocked = {}
local GREY = C(150, 150, 160)

local function isUnlocked(t)
	if not t.unlock or t.unlock == "" then
		return true
	end
	return unlocked[t.unlock] == true
end

local function setLocked(entry, locked)
	entry.locked = locked
	for _, p in entry.model:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Pivot" then
			if not p:GetAttribute("Color0") then
				p:SetAttribute("Color0", p.Color)
				p:SetAttribute("Transparency0", p.Transparency)
			end
			p.Color = if locked then (p:GetAttribute("Color0") :: Color3):Lerp(GREY, 0.8) else p:GetAttribute("Color0")
			p.Transparency = if locked then math.max(0.45, p:GetAttribute("Transparency0")) else p:GetAttribute("Transparency0")
		end
	end
	local tag = entry.model:FindFirstChild("LockTag")
	if locked and not tag then
		tag = Instance.new("BillboardGui")
		tag.Name = "LockTag"
		tag.Size = UDim2.fromOffset(70, 22)
		tag.StudsOffset = Vector3.new(0, 0.6, 0)
		tag.AlwaysOnTop = false
		tag.Adornee = entry.model.PrimaryPart
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = C(40, 40, 50)
		l.BackgroundTransparency = 0.2
		l.TextColor3 = C(255, 255, 255)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = "LOCKED"
		Instance.new("UICorner", l).CornerRadius = UDim.new(0.5, 0)
		l.Parent = tag
		tag.Parent = entry.model
	elseif not locked and tag then
		tag:Destroy()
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
				if def.decor then
					local decor = Instance.new("Model")
					decor.Name = t.id .. "Decor"
					def.decor(decor, spot)
					for _, p in decor:GetChildren() do
						p.CanQuery = false
					end
					decor.Parent = station
				end
				local entry = { id = t.id, chair = chair, model = model, parts = parts, restCF = restCF, tool = t }
				stations[chair][t.id] = entry
				if t.id == "suction" then
					entry.jarPos, entry.jar, entry.tube = (spot * JAR).Position, {}, {}
					for i = 1, 8 do
						entry.tube[i] = add(station, CYL, Vector3.new(0.2, 0.07, 0.07), CFrame.new(), C(200, 235, 255), GLASS, { Transparency = 0.45, CanQuery = false, CastShadow = false })
					end
					entry.tubeUntil = math.huge -- draw once at rest
				end
				setLocked(entry, not isUnlocked(t))
			end
		end
		station.Parent = folder
	end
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
function Tools.pick(origin: Vector3, dir: Vector3, chair: number)
	local list = {}
	local byModel = {}
	for _, entry in stations[chair] or {} do
		if not entry.heldBy then
			table.insert(list, entry.model)
			byModel[entry.model] = entry
		end
	end
	rayParams.FilterDescendantsInstances = list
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

function Tools.hover(entry)
	highlight.Adornee = entry and entry.model or nil
	highlight.OutlineColor = if entry and entry.locked then C(255, 90, 90) else C(255, 240, 120)
end

-- hand.held = entry; entry.heldBy = hand
function Tools.grab(hand, entry)
	if entry.locked then
		local u = Config.UNLOCK_BY_ID[entry.tool.unlock]
		hooks.toast(entry.tool.name .. " is locked. Buy " .. (if u then u.name else "the upgrade") .. " in the shop!")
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
-- Behaviours
local throttle = {}
local function every(name: string, seconds: number)
	local now = os.clock()
	if (throttle[name] or 0) + seconds <= now then
		throttle[name] = now
		return true
	end
	return false
end

local FACE_TAGS = { face = true, nose = true, lip = true, mouth = true }
local EYE_TAGS = { eye = true, eyewhite = true, pupil = true, brow = true }

local function mistake(view, chair, kind, text)
	if every("mistake:" .. kind, 2.5) then
		hooks.send(chair, { t = "mistake", kind = kind }) -- the view frowns and grumbles
		hooks.toast(text)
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

local bh = { i = nil, t = 0 } -- blackhead hold
local squeeze = { i = nil, p = 0, center = 0.7, width = 0.09, vel = 0 }
local massage = { last = nil, acc = 0 }
local peel = { start = nil }
local pinch = { soft = nil, view = nil } -- bare-hand pinch-and-stretch of the jelly face (view.soft)
local PINCH_TAGS = { face = true, nose = true, lip = true, ear = true }
local rinseTime = 0
local brushAcc = {}
local foodTime = 0
local drinkT = 0
local snip = 0

local function hairColor(ctx)
	local order = ctx.order
	return order and order.look and order.look.hair or C(90, 60, 40)
end

-- ctx = {hand, view, chair, order, hit, tip, using, pressed, guard, color, dt}
function Tools.use(ctx)
	local hand, view, chair, dt = ctx.hand, ctx.view, ctx.chair, ctx.dt
	local entry = hand.held
	local id = entry and entry.id
	local hit = ctx.hit
	local touching = view ~= nil and hit ~= nil and ctx.using and (ctx.tip - hit.pos).Magnitude < 0.45
	local state = view and view.state
	hand.jitter = 0

	if id ~= "clippers" then
		Sfx.loop("clipper_loop", false)
	end
	if id ~= "suction" then
		Sfx.loop("suction_loop", false)
	end
	if not (id == "rinse" and ctx.using) then
		Sfx.loop("rinse_loop", false)
	end
	if not (id == "foam" and touching) then
		Sfx.loop("foam_loop", false)
	end

	if id == "clippers" then
		local cutting = false
		Sfx.loop("clipper_loop", true, ctx.tip)
		if touching and state then
			if hit.tag == "scalp" or hit.tag == "neck" then
				local len = Config.GUARDS[ctx.guard] or 0.4
				local cells = filterHair(state, view:hairCells(ctx.tip, 0.24), len)
				if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, cells) then
					cutting = true
					bits(ctx.tip, hairColor(ctx), math.min(4, #cells), 0.05)
					if every("clipcut", 0.1) then
						Sfx.play("clipper_cut", ctx.tip, 0.6, 0.9 + math.random() * 0.2)
					end
					CameraRig.bob(0.006)
					hooks.event("cut")
				end
			elseif hit.tag == "ear" or FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag] then
				mistake(view, chair, "nick", "Ouch! Clippers belong on hair!")
			end
		end
		Sfx.loopLevel("clipper_loop", if cutting then 0.9 else 0.35, if cutting then 0.88 else 1)
		hand.jitter = if cutting then 0.035 else 0.012
		if entry.parts.light then
			entry.parts.light.Color = if cutting then C(255, 200, 60) else C(90, 255, 120)
		end
	elseif id == "scissors" then
		snip = math.max(0, snip - dt * 6)
		if ctx.using and every("snip", 0.22) then
			snip = 1
			Sfx.play("scissors", ctx.tip, 0.7, 0.95 + math.random() * 0.15)
			if touching and state and (hit.tag == "scalp" or hit.tag == "neck") then
				local len = math.max(Config.GUARDS[ctx.guard] or 0.4, 0.3)
				local cells = filterHair(state, view:hairCells(ctx.tip, 0.32), len)
				if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, cells) then
					bits(ctx.tip, hairColor(ctx), math.min(6, #cells), 0.07)
					hooks.event("cut")
				end
			elseif touching and (hit.tag == "ear" or FACE_TAGS[hit.tag]) then
				mistake(view, chair, "nick", "Snip snip... that was skin!")
			end
		end
		DEFS.scissors.animate(entry.parts, entry.model:GetPivot(), snip)
	elseif id == "towel" then
		if touching and (FACE_TAGS[hit.tag] or hit.tag == "scalp") and every("towel", 0.35) then
			Sfx.play("towel", ctx.tip, 0.7, 0.9 + math.random() * 0.2)
			view:express("relaxed", 1)
			emit("foam", ctx.tip, 3)
		end
	elseif id == "foam" then
		if touching and state and FACE_TAGS[hit.tag] then
			local cells = filterSet(state.wash, view:faceCells(ctx.tip, 0.3))
			cellsOp(view, chair, "paint:wash", { t = "paint", layer = "wash" }, cells)
			Sfx.loop("foam_loop", true, ctx.tip)
			emit("foam", ctx.tip, 2)
			if #cells > 0 then
				hooks.event("wash")
			end
		elseif touching and EYE_TAGS[hit.tag] then
			mistake(view, chair, "splash", "Foam in the eye! Blink blink!")
		end
	elseif id == "rinse" then
		if ctx.using then
			local tipCF = Hands.toolCFrame(hand)
			emit("water", ctx.tip, 3, tipCF.LookVector)
			Sfx.loop("rinse_loop", true, ctx.tip)
			if view and hit and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag]) then
				rinseTime += dt
				if state and next(state.wash) and not state.rinsed and rinseTime > 1.2 then
					hooks.send(chair, { t = "rinse" })
					Sfx.play("happy", view:headPosition(), 0.8)
					hooks.event("rinse")
				end
				view:express("surprised", 0.3)
			end
		else
			rinseTime = math.max(0, rinseTime - dt)
		end
	elseif id == "spray" then
		if ctx.pressed then
			local tipCF = Hands.toolCFrame(hand)
			emit("water", ctx.tip, 14, tipCF.LookVector)
			Sfx.play("spray", ctx.tip, 0.8, 0.95 + math.random() * 0.1)
			CameraRig.bob(0.01)
			if view and hit and EYE_TAGS[hit.tag] then
				mistake(view, chair, "splash", "Right in the eyes!")
			elseif view and hit and FACE_TAGS[hit.tag] then
				view:express("surprised", 0.6)
				Sfx.play("gasp", view:headPosition(), 0.5, 1.2)
			end
		end
	elseif id == "suction" or id == "extractor" then
		local working = false
		if touching and state then
			if EYE_TAGS[hit.tag] then
				mistake(view, chair, "eye", "Not the eyeball!")
			else
				local i = view:blackheadAt(ctx.tip, if id == "suction" then 0.2 else 0.15)
				if i and state.blackheads[i] and not state.blackheads[i].out then
					working = true
					if bh.i ~= i then
						bh.i, bh.t = i, 0
					end
					bh.t += dt
					hand.jitter = 0.01 + bh.t * 0.03
					if bh.t > (if id == "suction" then 0.55 else 0.3) then
						hooks.send(chair, { t = "suck", i = i }) -- the view plays suction_pop
						bits(ctx.tip, C(60, 45, 40), 1, 0.05, (Hands.palmPosition(hand) - ctx.tip) * 4)
						emit("sparkle", ctx.tip, 6)
						CameraRig.bob(0.02)
						bh.i = nil
						hooks.event("suck")
					end
				end
			end
		end
		if not working then
			bh.i = nil
		end
		if id == "suction" then
			Sfx.loop("suction_loop", ctx.using, ctx.tip)
			Sfx.loopLevel("suction_loop", if working then 1 else 0.4, if working then 1.15 else 1)
		end
	elseif id == "maskbrush" or id == "cream" then
		if touching and state and FACE_TAGS[hit.tag] then
			local layer = if id == "maskbrush" then "mask" else "cream"
			local cells = filterSet(state[layer], view:faceCells(ctx.tip, if id == "cream" then 0.3 else 0.26))
			if cellsOp(view, chair, "paint:" .. layer, { t = "paint", layer = layer }, cells) then
				if every(layer .. "snd", 0.3) then
					Sfx.play(if id == "maskbrush" then "mask_spread" else "cream_rub", ctx.tip, 0.6, 0.9 + math.random() * 0.2)
				end
				hooks.event(layer)
			end
		elseif touching and EYE_TAGS[hit.tag] then
			mistake(view, chair, "eye", "Eyes closed, please!")
		end
	elseif id == "toothbrush" then
		if view and state then
			local mouth = view:mouthPosition()
			if (ctx.tip - mouth).Magnitude < 0.8 then
				if every("openwide", 0.5) then
					view:express("openwide", 0.8)
				end
				if ctx.using then
					local tooth = view:toothAt(ctx.tip, 0.28)
					if tooth then
						brushAcc[tooth] = (brushAcc[tooth] or 0) + dt * 0.9
						hand.jitter = 0.015
						if every("brushsnd", 0.3) then
							Sfx.play("brush_teeth", ctx.tip, 0.7, 0.9 + math.random() * 0.2)
							emit("foam", ctx.tip, 2)
						end
						if state.food == tooth then
							foodTime += dt
							if foodTime > 0.6 then
								hooks.send(chair, { t = "pick" })
								Sfx.play("pick", ctx.tip, 0.9)
								bits(ctx.tip, C(60, 160, 60), 2, 0.06, Vector3.new(0, 3, 0))
								hooks.toast("Spinach evicted!")
								foodTime = 0
							end
						end
					end
				end
			end
			if every("brushflush", 0.15) then
				for tooth, amt in brushAcc do
					if amt > 0.01 then
						hooks.send(chair, { t = "brush", tooth = tooth, amt = math.min(amt, 0.5) }) -- server caps at 0.5
					end
				end
				table.clear(brushAcc)
			end
		end
	elseif id == "lipstick" or id == "blush" or id == "shadow" then
		local kind = if id == "lipstick" then "lips" else id
		local color = ctx.color or 1
		for _, p in entry.parts.colorParts or {} do
			p.Color = (Orders.MAKEUP[color] or Orders.MAKEUP[1]).color
		end
		if touching and state and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag]) then
			if id ~= "shadow" and EYE_TAGS[hit.tag] then
				mistake(view, chair, "eye", "That's an eyeball, not a canvas!")
			else
				local radius = if id == "blush" then 0.26 else 0.12
				local cells = filterZone(state, kind, view:faceCells(ctx.tip, radius), color)
				if cellsOp(view, chair, "makeup:" .. kind .. ":" .. color, { t = "makeup", kind = kind, color = color }, cells) then
					if every("mk" .. kind, 0.3) then
						Sfx.play(if id == "lipstick" then "lipstick" else "powder", ctx.tip, 0.6, 0.9 + math.random() * 0.2)
					end
					if id ~= "lipstick" then
						emit("sparkle", ctx.tip, 1)
					end
				end
			end
		end
	elseif id == "cup" then
		local water = entry.parts.water
		if view and state and water and water.Transparency < 0.9 then
			if (ctx.tip - view:mouthPosition()).Magnitude < 0.9 then
				drinkT += dt
				view:express("drink", 0.5)
				if drinkT > 0.8 then
					drinkT = 0
					water.Transparency = 1
					Sfx.play("gulp", view:mouthPosition(), 1)
					if not state.watered then
						hooks.send(chair, { t = "water" })
						hooks.toast("Ahh, refreshing!")
					end
				end
			else
				drinkT = 0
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
	elseif not id and ctx.pressed and view and view.soft and hit and state and PINCH_TAGS[hit.tag]
		and not view:pimpleAt(hit.pos, 0.22) and not (next(state.mask) and not state.peeled)
		and view.soft:grab(hit.pos, 0.3)
	then
		pinch.soft, pinch.view = view.soft, view
		Sfx.play("grab", hit.pos, 0.5, 1.5)
	end

	if id then
		hand.pose = DEFS[id].pose
		return
	end

	-- bare hand ------------------------------------------------------------------------------------
	local pose = "rest_open"
	if view and hit and state then
		local pimple = if hit.tag ~= "scalp" then view:pimpleAt(hit.pos, 0.22) else nil
		if squeeze.i and not ctx.using then
			-- release: judge the squeeze
			local p, i = squeeze.p, squeeze.i
			squeeze.i = nil
			view:setSqueeze(i, 0)
			hooks.meter(nil)
			if p > 0.3 then
				local off = math.abs(p - squeeze.center)
				local q = if off <= squeeze.width then 1 else math.clamp(1 - (off - squeeze.width) / 0.3, 0.1, 1)
				hooks.send(chair, { t = "pop", i = i, q = q })
				Sfx.play("pop", hit.pos, 1, 0.8 + q * 0.4)
				emit("sparkle", hit.pos, if q > 0.8 then 18 else 6)
				bits(hit.pos, C(255, 245, 170), if q > 0.8 then 4 else 2, 0.05, hit.normal * 3)
				Tools.popText(hit.pos + hit.normal * 0.4, if q > 0.8 then "PERFECT POP!" else "pop.", C(255, 250, 180))
				CameraRig.shake(if q > 0.8 then 0.35 else 0.15)
				hooks.event("pop")
			end
		elseif ctx.using and (pimple or squeeze.i) then
			local i = squeeze.i or pimple
			if squeeze.i ~= i then
				squeeze.i, squeeze.p, squeeze.vel = i, 0, 0
				squeeze.center = 0.55 + ((i * 37) % 10) / 40 -- per-pimple sweet spot
				squeeze.width = 0.08
			end
			-- pressure rises with a wobble so the sweet spot takes timing
			squeeze.vel = 0.5 + math.sin(os.clock() * 7) * 0.25
			squeeze.p = math.min(1, squeeze.p + squeeze.vel * dt)
			view:setSqueeze(i, squeeze.p)
			hooks.meter(squeeze.p, squeeze.center - squeeze.width, squeeze.center + squeeze.width)
			hand.squeeze = squeeze.p
			hand.jitter = squeeze.p * 0.02
			if every("squeeze", 0.25) then
				Sfx.play("squeeze", hit.pos, 0.6, 0.8 + squeeze.p * 0.6)
			end
			if squeeze.p >= 1 then
				squeeze.i = nil
				view:setSqueeze(i, 0)
				hooks.meter(nil)
				hooks.send(chair, { t = "pop", i = i, q = 0.15 })
				mistake(view, chair, "pinch", "Too hard! Gentle fingers!")
				Sfx.play("pop", hit.pos, 1, 0.7)
				bits(hit.pos, C(255, 245, 170), 3, 0.06, hit.normal * 5)
			end
			pose = "pinch"
		elseif ctx.using and next(state.mask) and not state.peeled and FACE_TAGS[hit.tag] then
			pose = "pinch"
			peel.start = peel.start or ctx.tip
			if (ctx.tip - peel.start).Magnitude > 0.9 then
				hooks.send(chair, { t = "peel" })
				Sfx.play("mask_peel", ctx.tip, 1)
				view:express("relaxed", 1.5)
				Tools.popText(ctx.tip, "SHHHLURP", C(150, 240, 140))
				peel.start = nil
				hooks.event("peel")
			end
		elseif ctx.using and (hit.tag == "scalp" or FACE_TAGS[hit.tag]) then
			pose = "massage_knead"
			-- circling: accumulate the angle swept around the touch centre
			local n = hit.normal
			local u = n:Cross(Vector3.yAxis)
			if u.Magnitude < 0.1 then
				u = n:Cross(Vector3.xAxis)
			end
			u = u.Unit
			local w = n:Cross(u)
			massage.center = massage.center and massage.center:Lerp(ctx.tip, dt * 1.5) or ctx.tip
			local d = ctx.tip - massage.center
			local ang = math.atan2(d:Dot(w), d:Dot(u))
			if massage.last and d.Magnitude > 0.05 then
				local da = (ang - massage.last + math.pi) % (2 * math.pi) - math.pi
				massage.acc += math.abs(da)
			end
			massage.last = ang
			if massage.acc > 1.5 and every("massage", 0.3) then
				hooks.send(chair, { t = "massage", amt = math.min(massage.acc / (2 * math.pi) * 0.06, 0.05) }) -- server caps at 0.05
				massage.acc = 0
				view:express("relaxed", 1.2)
				if every("hum", 2.5) then
					Sfx.play("hum", view:headPosition(), 0.7)
				end
				hooks.event("massage")
			end
		else
			peel.start = nil
			massage.last, massage.center = nil, nil
			pose = if (ctx.tip - hit.pos).Magnitude < 1.2 then "hover" else "rest_open"
		end
	else
		if squeeze.i and view then
			view:setSqueeze(squeeze.i, 0)
		end
		squeeze.i = nil
		hooks.meter(nil)
	end
	if not squeeze.i then
		hand.squeeze = 0
	end
	if hand.vel.Magnitude > 14 then
		pose = "swat"
	end
	if pinch.soft then
		pose = "pinch"
	end
	hand.pose = pose
end

Tools.flush = flush -- send queued cells now (before Finish, so the last strokes count)

function Tools.step()
	if os.clock() - lastFlush >= BATCH then
		lastFlush = os.clock()
		flush()
	end
end

-- Stop loops when nothing is held (or the hand switched).
function Tools.silence()
	for _, n in { "clipper_loop", "suction_loop", "rinse_loop", "foam_loop" } do
		Sfx.loop(n, false)
	end
end

----------------------------------------------------------------------------------------------------
-- Contact: hand or tool tip overlapping the head pushes it; a fast swipe is a slap.
local HEAD_R = 1.05
local SLAP_SPEED = 20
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
	local touching = false
	for i, p in points do
		local d = p - c
		local dist = d.Magnitude
		if dist < HEAD_R and dist > 1e-3 then
			touching = true
			local n = d / dist
			local vIn = -hand.vel:Dot(n)
			if not active then
				continue
			end
			-- dent the jelly face (fingertips, palm = 3rd point, tool tip); a pinching hand only pulls
			if view.soft and pinch.soft ~= view.soft then
				local r = if hand.held then 0.07 elseif i == 3 then 0.16 else 0.1
				view.soft:touch(p, r, hand.vel, if hand.pose == "massage_knead" then 1 else 0.2)
			end
			local now = os.clock()
			if vIn > SLAP_SPEED and not hand.held and now - lastSlap > 0.6 then
				lastSlap = now
				local seat = seatFrame(view, chair)
				local v = seat:VectorToObjectSpace(hand.vel)
				local op = { t = "slap", at = seat:PointToObjectSpace(p), v = if v.Magnitude > 150 then v.Unit * 150 else v }
				hooks.send(chair, op)
				emit("stars", p, 20)
				Sfx.play("slap", p, 1, 0.9 + math.random() * 0.2)
				task.delay(0.08, Sfx.play, "boing", p, 0.9, 0.9 + math.random() * 0.3)
				Tools.popText(p + n * 0.5, "SLAP!", C(255, 90, 90))
				CameraRig.shake(0.7)
				Hands.impulse(hand, n * vIn * 0.6) -- recoil
				hooks.toast("SLAP! The customer will remember that... (-10)")
				hooks.event("slap")
			elseif vIn > 2 then
				local k = if steady then 0.25 else 0.6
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
