-- ToolDefs: what every tool looks like, how it sits in the hand and on the bench, and how it moves while it is used (client
-- only). All are modelled (ToolModels); the Parts here only stand in for the towel until its mesh is
-- there. All list their moving parts the same way (`joints`, drawn exploded on design/png/15, 24-26 and design/art/bench_tools/25-28)
-- and one driver, ToolDefs.step, animates them, for your own hands and for a partner's: all it needs to know is whether the tool is
-- being used. Key frames: design/png/32-34.
local ToolModels = require(script.Parent:WaitForChild("ToolModels"))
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

local BALL, BLOCK = Enum.PartType.Ball, Enum.PartType.Block
local C = Color3.fromRGB
local function at(x, y, z)
	return CFrame.new(x, y, z)
end

local DEFS = {}
-- def fields: build(model) -> parts table | grip (tool pivot in hand-grip space) | tip (tool space) |
-- rest (pivot on the bench spot) | stays = it stays there and something else goes into the hand (bench = the def of what stays) | pose | gap (hover distance from the surface while touching) | points = held like a pistol, barrel along the arm | bottle = and its nozzle turns to face the skin (Hands.level) | dip = lies along the skin, nose this many radians into it (Hands.along) | lift() = drawn this much farther off the skin than it works at | aside(eye, left, from the head's middle, normal) = the direction it points in, instead of along the skin
-- joints[name] = moving parts of that name (as in ToolData): { kind = "turn" (degrees) | "slide" (studs), at, axis, range, rest }
-- works = the part Tools changes by hand, tint = { part, its colour until one is chosen }: parts[works], parts.colorParts
-- load() = build has to wait for this (yields), unless ready() | play(move, s) poses them: move(name, amount), s = the driver's state (ToolDefs.step). beat = strokes a second while used
local PI2 = 2 * math.pi
local function shuttle(s, hz: number): number -- back and forth while the motor runs, 0..1
	return 0.5 + 0.5 * math.sin(s.t * PI2 * hz) * s.on
end
local towels = setmetatable({}, { __mode = "k" })
DEFS.towel = {
	ready = ToolModels.towelReady,
	load = ToolModels.loadTowel,
	pose = "massage_knead",
	grip = at(0, 0.12, 0.05),
	tip = Vector3.new(0, -0.1, -0.35),
	rest = at(0, 0.184, 0),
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

----------------------------------------------------------------------------------------------------
-- The modelled tools: where they sit and what moves comes from ToolData, only the motion is written here.
local function snips(move, s)
	move("bladeA", s.shut)
	move("bladeB", s.shut)
end
local function modelled(id: string, model: string, def)
	local on = ToolModels.info(model)
	local held = if on.held then ToolModels.info(on.held) else on
	def.model, def.heldModel, def.stays = model, on.held, on.held ~= nil
	def.pose, def.grip, def.tip, def.gap, def.rest, def.joints = held.pose, held.grip, held.tip, held.gap, on.rest, ToolModels.joints(on.held or model)
	def.points = id ~= "cup" and (def.pose == "hold_glass" or def.pose == "grip_post" or def.bottle)
	DEFS[id] = def
	return def
end
modelled("safetyscissors", "safetyscissors", { beat = State.CUT.safetyscissors.beat, jaw = "bladeA", play = snips })
modelled("scissors", "kitchenscissors", { beat = State.CUT.scissors.beat, jaw = "bladeA", play = snips })
modelled("barberscissors", "barberscissors", { beat = State.CUT.barberscissors.beat, jaw = "bladeA", play = snips })
modelled("proscissors", "proscissors", { beat = State.CUT.proscissors.beat, jaw = "bladeA", play = snips })
modelled("hairbrush", "hairbrush", {
	play = function(move, s)
		move("bristles", shuttle(s, 3))
	end,
})
modelled("fan", "fan", {
	up = 8, down = 0.9, spin = 5, -- turns a second at full speed; it coasts down
	play = function(move, s)
		move("rotor", s.turns)
	end,
})
modelled("leafblower", "leafblower", {
	up = 10, down = 0.8, spin = 3.4,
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
modelled("cream", "creamjar", {}).tip = Vector3.new(0, -0.18, -0.26) -- the underside of DOLLOP: it lies on the skin, not in it
modelled("maskbrush", "maskspreader", {
	decor = function(m, spot) -- the tub stays on the bench
		ToolDefs.fill(m, "masktub", spot * at(0.225, 0.08, 0.16))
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
local wand = modelled("suction", "vacwand", {
	bench = machine,
	aside = PoreStream.lean,
	up = 4, down = 1.2, spin = 4,
	play = function(move, s)
		move("rotor", s.turns)
		move("button", if s.using then 1 else 0)
	end,
})
machine.rest = CFrame.new(0, 0, 0.19) * machine.rest -- the deepest thing on the bench: clear of the riser
wand.stays, wand.rest = true, machine.rest
modelled("spray", "spray", {
	bottle = true,
	up = 25, down = 7, -- one pull a press
	play = function(move, s)
		move("trigger", s.on)
	end,
})
modelled("foam", "foam", {
	bottle = true,
	lift = function(): number -- the knuckles clear the nose
		return 0.15
	end,
	beat = 2.5, jaw = "pump", works = "bubble", -- as often as a held can puffs (Tools "autopump")
	play = function(move, s)
		move("pump", s.shut)
		move("bubble", s.shut)
	end,
})
modelled("rinse", "rinse", {
	aside = PoreStream.lean,
	play = function(move, s)
		move("lever", s.on)
	end,
})
modelled("strip", "stripbox", {}) -- the box stays on the bench, what you take is one strip, flat under the fingers
modelled("toothbrush", "toothbrush", {
	play = function(move, s)
		move("bristles", shuttle(s, 9))
	end,
})
modelled("lipstick", "lipstick", {
	color = true, tint = { "bullet", C(205, 30, 60) },
	play = function(move, s) -- twists up when it is taken
		move("bullet", math.min(1, s.held / 0.4))
	end,
})
modelled("blush", "blush", {
	color = true, tint = { "head", C(255, 110, 180) },
	play = function(move, s)
		move("head", shuttle(s, 2.2))
	end,
})
modelled("shadow", "shadow", {
	color = true, tint = { "head", C(125, 40, 110) },
	play = function(move, s)
		move("head", shuttle(s, 2.8))
	end,
})
modelled("trimmer", "trimmer", {
	idle = 0.5,
	play = function(move, s)
		move("blade", shuttle(s, 13))
	end,
})
modelled("browpencil", "browpencil", {})
modelled("cup", "cup", {
	down = 1, works = "water",
	play = function(move, s) -- s.level: what is left in your own cup (Tools); a partner's just drains while it is tipped
		move("water", s.level or math.max(0, 1 - s.t / 3))
	end,
})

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
-- The cream on the fingertips: bigger than the modelled dab (creamdollop), which was hidden behind them. Diameter, then where.
local DOLLOP = { { 0.36, at(0.03, -0.06, -0.27) }, { 0.29, at(-0.13, -0.06, -0.17) }, { 0.27, at(0.15, -0.05, -0.14) }, { 0.2, at(-0.04, -0.01, -0.41) } }

ToolDefs.CREAM_CLEAR = 0.4 -- see-through from the start; Tools fades it from here as it is rubbed in

function ToolDefs.fill(model: Model, id: string, to: CFrame?)
	if id == "creamdollop" and model.PrimaryPart then
		for _, b in DOLLOP do
			local ball = add(model, BALL, Vector3.one * b[1], model.PrimaryPart.CFrame * b[2], C(255, 253, 246))
			ball.Name, ball.Transparency = "body", ToolDefs.CREAM_CLEAR
		end
		return true
	end
	local from = ToolModels.build(id) -- may yield
	local root = model.PrimaryPart
	if not root and not (to and model.Parent) then -- destroyed while the mesh was on its way: a better rung took its place on the bench
		from:Destroy()
		return false
	end
	local pivot = to or (root :: BasePart).CFrame
	for _, p in from:GetChildren() do
		if p ~= from.PrimaryPart then
			p.CFrame = pivot * p.CFrame
			p.Parent = model
		end
	end
	from:Destroy()
	if id == "vacwand" then
		PoreStream.dress(model, wand.tip, true)
	end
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
	if def.works then
		parts[def.works] = Instance.new("Part") -- until the mesh is there
	end
	local function filled(): boolean
		if not ToolDefs.fill(m, which) then
			return false
		end
		parts.colorParts = {}
		for _, p in m:GetChildren() do
			if p.Name == def.works then
				parts[p.Name] = p
			elseif def.tint and p.Name == def.tint[1] then
				p.Color = def.tint[2]
				table.insert(parts.colorParts, p)
			end
		end
		return true
	end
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
		filled()
	else
		task.spawn(function()
			if filled() and ready then
				ready(m)
			end
		end)
	end
	return m, parts
end

return ToolDefs
