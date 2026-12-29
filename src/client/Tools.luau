-- Tools: the tools on each station, grab/drop, and each tool's behaviour turning hand contact into CustomerState ops
-- (applied locally at once, sent to the server in batches). How they look and move is ToolDefs.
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
local ToolDefs = require(script.Parent.ToolDefs)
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

local BALL = Enum.PartType.Ball
local C = Color3.fromRGB
local DEFS = ToolDefs.DEFS

function Tools.def(id)
	return DEFS[id]
end

local function ghost(model: Model) -- rays pass through what a partner holds
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
end

-- For remote hands: tool index (Config.TOOLS order) -> model, grip
function Tools.factory(index: number)
	local t = Config.TOOLS[index]
	if not t or not DEFS[t.id] then
		return nil
	end
	local m = ToolDefs.build(t.id, true, ghost)
	ghost(m)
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

-- [chair] = {[id] = entry}; entry = {id, chair, tool, model, decor, parts, spot, restCF, locked, heldBy}. Tools of one ladder share a spot:
-- only the best one owned is there (Config.rung).
local stations = {}
local places = {} -- [chair] = the Model its tools are in
local unlocked, off = {}, {} -- off: services this player switched off; their tools are not on any bench

-- Not bought yet: a solid dark stand-in with a padlock. No price: the supply truck sells it, once the day is over.
local function eachLook(entry, f) -- its parts and those of its jar
	for _, m in { entry.model, if entry.id ~= "cup" then entry.decor else nil } do -- (the water cooler is furniture)
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "Pivot" and p.Name ~= "Plug" then
				f(p)
			end
		end
	end
end
local function setLocked(entry, locked)
	entry.locked = locked
	eachLook(entry, function(p)
		if not p:GetAttribute("Color0") then
			p:SetAttribute("Color0", p.Color)
			p:SetAttribute("Transparency0", p.Transparency)
			p:SetAttribute("Material0", p.Material.Name)
		end
		local color: Color3 = p:GetAttribute("Color0")
		-- light and dark parts still tell the shape; a mesh has that in its vertices, which this only darkens
		local light = if p:IsA("MeshPart") then 0.38 else 0.3 + 0.35 * (0.3 * color.R + 0.59 * color.G + 0.11 * color.B)
		p.Color = if locked then Color3.new(light, light, light + 0.03) else color
		p.Transparency = if locked then 0 else p:GetAttribute("Transparency0")
		p.Material = if locked then Enum.Material.SmoothPlastic else Enum.Material[p:GetAttribute("Material0")]
	end)
	local tag = entry.model:FindFirstChild("LockTag")
	if locked and not tag then
		ToolDefs.padlock(entry.model, entry.spot)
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
		local pad = Instance.new("UIPadding", l)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
		Instance.new("UICorner", l).CornerRadius = UDim.new(0.5, 0)
		l.Parent = tag
		tag.Parent = entry.model
	elseif not locked and tag then
		tag:Destroy()
		entry.model.Padlock:Destroy()
	end
	if locked then
		local u = Config.UNLOCK_BY_ID[entry.tool.unlock]
		tag.TextLabel.Text = entry.tool.name .. (if u then " · supply truck, end of day " .. Config.truckDay(u, off) else " · locked")
	end
end

local function place(chair: number, t)
	local def = DEFS[t.id]
	local spot = Config.toolCFrame(chair, t)
	local entry = { id = t.id, chair = chair, tool = t, spot = spot, restCF = spot * def.rest }
	entry.model, entry.parts = ToolDefs.build(t.id, false, function()
		setLocked(entry, entry.locked) -- (its parts have only just arrived)
	end)
	entry.model:PivotTo(entry.restCF)
	entry.model.Parent = places[chair]
	if def.decor then
		local decor = Instance.new("Model")
		decor.Name = t.id .. "Decor"
		decor.Parent = places[chair]
		entry.decor = decor
		task.spawn(function()
			def.decor(decor, spot) -- may yield
			ghost(decor)
			setLocked(entry, entry.locked)
		end)
	end
	stations[chair][t.id] = entry
	return entry
end

function Tools.buildStations()
	for chair in Config.CHAIRS do
		stations[chair] = {}
		local station = Instance.new("Model")
		station.Name = "Station" .. chair
		station.Parent = folder
		places[chair] = station
	end
	Tools.setUnlocked(unlocked, off)
end

function Tools.setUnlocked(map, switchedOff)
	unlocked, off = map or {}, switchedOff or {}
	for chair, list in stations do
		for _, t in Config.TOOLS do
			local entry = list[t.id]
			if Config.rung(t.id, unlocked) == t.id and not Config.hidesTool(t, off) then
				entry = entry or place(chair, t)
				setLocked(entry, not Config.owns(t, unlocked))
			elseif entry then -- something better took its place, or it was switched off
				if entry.heldBy then
					Tools.drop(entry.heldBy)
				end
				list[t.id] = nil
				entry.model:Destroy()
				if entry.decor then
					entry.decor:Destroy()
				end
			end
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
		local best, bestD = nil, 0.7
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
local hoseTo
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
		hand.heldModel = ToolDefs.build(entry.id, true, ghost)
		hand.heldModel.Parent = folder
		Hands.attachTool(hand, hand.heldModel, def.grip, false)
		if entry.id == "suction" then
			hoseTo(hand)
		end
	else
		Hands.attachTool(hand, entry.model, def.grip, false)
	end
	Sfx.play("grab", entry.restCF.Position, 0.8, 0.95 + math.random() * 0.1)
	CameraRig.bob(0.03)
	Tools.onGrab(entry)
	hooks.event("grab:" .. entry.id)
	return true
end

local dropPellets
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
	dropPellets(entry)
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
			ToolDefs.rest(entry.model)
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

emitter("wind", {
	Color = ColorSequence.new(C(235, 245, 255)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.4, 0.16), NumberSequenceKeypoint.new(1, 0) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
	Lifetime = NumberRange.new(0.2, 0.35),
	Speed = NumberRange.new(9, 14),
	SpreadAngle = Vector2.new(9, 9),
	EmissionDirection = Enum.NormalId.Front,
	Drag = 2,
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
-- clippers = guard + grain + flick-blend, scissors and hand trimmer = one bite per snap of the jaws, foam = pump then lather,
-- rinse = sweep, towel = cool to the green then press still, cream / tweezers / vacuum = work a spot until it lets go,
-- brush (or bare hands) = strokes, fan and leaf blower = wind on the clothes (and in the face), pressure blower = hold, let go, FWOOMP,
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
local scis = { t = 0, combo = 0, over = { n = 0, at = 0 } } -- over: State.overBite
local towel = { temp = 1, press = 0 }
local foam = { view = nil, dollops = {} }
local rinse = { view = nil, done = {}, dry = 0, frac = 0 }
-- skin: the spot being worked on ("blackheads" / "pimples" + index) and for how long; small pores due; time since the last pinch
local spot = { key = nil, t = 0, budget = 0, count = 0, flow = 0, saved = 0, linger = 0, mask = 0 }
local tongue = { stuck = nil }
local squeeze = { i = nil, p = 0, core = 0, strain = 0, center = 0.6, width = 0.08, lastHold = 0, pos = nil }
local massage = { last = nil, acc = 0, t0 = 0, center = nil }
local peel = { view = nil, active = false, progress = 0, tears = 0, last = nil }
local CREAM_DOLLOP = 2200 -- cells per dip: one good dip covers a face (300 needed seven)
local cream = { view = nil, budget = 0, rub = {}, glowed = false }
local brush = { dir = nil, still = 0, acc = {}, cleanSaid = nil }
local coat = { again = false } -- mask: this customer got a second coat
local pick = { active = false, start = nil }
local mk = { still = 0, done = {}, view = nil, zoneSets = nil }
local brow = { last = nil, best = 0, done = false } -- slits: where the blade was, best score so far
local cup = { level = 1, tilt = 0, drunk = 0, spill = 0, splashed = false, said = false }
local strip = { view = nil, side = 1, base = 0, x = 0, p = 0, sent = 0, sentAt = 0 } -- the pull on a nose strip that is under way (view = nil: none)
local pinch = { soft = nil, view = nil } -- bare-hand pinch-and-stretch of the jelly face (view.soft)
-- The SoftBody the local hand is stretching, or nil (sent in the hands stream; co-op pinches yield to it).
function Tools.pinching()
	return pinch.soft
end
Tools.guardHint = nil -- guard index matching the scalp under the cursor (the HUD marks its card)

function Tools.onGrab(entry)
	local id = entry.id
	if id == "towel" then
		towel.temp, towel.press = 1, 0
		hooks.toast("Fresh from the steamer: wave it to cool, then press it still on the face.")
	elseif id == "cup" then
		cup.level, cup.tilt, cup.drunk, cup.spill, cup.splashed, cup.said = 1, 0, 0, 0, false, false
	elseif id == "cream" then
		cream.budget = CREAM_DOLLOP
	elseif id == "airblower" then
		hooks.toast("Hold to build up pressure, then let go.")
	elseif id == "lipstick" then
		play("lipstick", entry.restCF.Position, 0.5, 1.2) -- cap pop
	end
end

----------------------------------------------------------------------------------------------------
-- The skin vacuum's clear hose sags from the wand in your hand to the machine on the bench, which runs along with it. Blackheads and
-- pimples rattle through it into the glass tank and whirl round in there until the wand is put down.
local TANK, PORT = Vector3.new(0, 0.62, 0.4), Vector3.new(0, 0.62, 0.72)
local function hoseAt(entry, s: number): Vector3
	local a = (entry.heldBy.heldModel:GetPivot() * CFrame.new(0, 0, 0.36)).Position
	local b = entry.model:GetPivot() * PORT
	local m = a:Lerp(b, 0.2) - Vector3.new(0, 1.4, 0) -- straight down from the hand first: it ran across the face it was cleaning
	local u = 1 - s
	return a * (u * u) + m * (2 * u * s) + b * (s * s)
end

function hoseTo(hand)
	hand.hose = {}
	for i = 1, 8 do
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Material, p.Color, p.Transparency = "Plug", Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, C(200, 235, 255), 0.6 -- ("Plug": no tool skin)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Parent = hand.heldModel
		hand.hose[i] = p
	end
end

local hoseParts, hoseCFs = {}, {}
local function updateHoses(dt: number)
	table.clear(hoseParts)
	table.clear(hoseCFs)
	for _, list in stations do
		local hand = list.suction and list.suction.heldBy
		if hand then
			ToolDefs.step(list.suction.model, hand.using == true, dt)
			local prev = hoseAt(list.suction, 0)
			for i, part in hand.hose do
				local p = hoseAt(list.suction, i / #hand.hose)
				part.Size = Vector3.new((p - prev).Magnitude + 0.03, 0.07, 0.07)
				table.insert(hoseParts, part)
				table.insert(hoseCFs, CFrame.lookAt((p + prev) * 0.5, p) * CFrame.Angles(0, math.pi / 2, 0))
				prev = p
			end
		end
	end
	if #hoseParts > 0 then
		workspace:BulkMoveTo(hoseParts, hoseCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local pellets = {}

local function launchPellet(entry)
	local p = Instance.new("Part")
	p.Shape = BALL
	p.Size = Vector3.one * 0.07
	p.Color = C(55, 42, 36)
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Position = hoseAt(entry, 0)
	p.Parent = fxFolder
	table.insert(pellets, { part = p, entry = entry, t0 = os.clock(), seed = math.random() })
	if #pellets > 30 then
		table.remove(pellets, 1).part:Destroy()
	end
end

function dropPellets(entry)
	for i = #pellets, 1, -1 do
		if pellets[i].entry == entry then
			table.remove(pellets, i).part:Destroy()
		end
	end
end

local function updatePellets()
	local now = os.clock()
	for _, pl in pellets do
		local t = now - pl.t0
		local round = pl.seed * 6.28 + ToolDefs.state(pl.entry.model).turns * 6.28 * (0.6 + 0.5 * pl.seed)
		local r = 0.05 + 0.05 * pl.seed
		local at = pl.entry.model:GetPivot() * (TANK + Vector3.new(math.cos(round) * r, math.sin(round) * r, (pl.seed * 7 % 1 - 0.5) * 0.14))
		if t < 0.7 then
			local s = t / 0.7
			at = hoseAt(pl.entry, s * s * (3 - 2 * s)) + Vector3.new(math.noise(now * 30, pl.seed * 10), math.noise(pl.seed * 10, now * 30), 0) * 0.025
			if every("hosetick", 0.16) then
				play("pick", at, 0.18, 1.8)
			end
		elseif not pl.landed then
			pl.landed = true
			if every("tink", 0.09) then
				play("drop", at, 0.2, 2.2) -- glass tink
			end
		end
		pl.part.CFrame = CFrame.new(at)
	end
end

-- The skin ladder. What sticks in the skin under the tool comes out for as long as it works there: small pores in a stream, a
-- blackhead or a pimple after a moment each (State.SKIN). Returns whether it is busy with a spot, and whether pores came.
local function clearSkin(ctx, dt: number): (boolean, boolean)
	local entry, view, state, chair = ctx.hand.held, ctx.view, ctx.view.state, ctx.chair
	local T = State.SKIN[entry.id]
	local fast = if state.steamed then State.VAC.steamed else 1
	if next(state.mask) and not state.peeled and view:maskOver(ctx.hit.vertex) then
		if every("undermask", 6) then
			hooks.toast("It is under the mask. Let that set, then peel it off.")
		end
		return false, false
	end
	-- one spot at a time, the nearest
	local list, i, need = "blackheads", view:blackheadAt(ctx.tip, T.radius + 0.06), T.out
	if not i then
		list, i, need = "pimples", view:pimpleAt(ctx.hit.pos, T.radius + 0.06), T.pop
	end
	if i and list == "pimples" and not unlocked.pimples then
		i = nil -- (nobody can have ordered it)
	end
	local key = if i then list .. i else nil
	if key ~= spot.key then
		spot.key, spot.t = key, 0
	end
	if i then
		spot.t += dt * fast
		local k = math.min(1, spot.t / need)
		if list == "blackheads" then
			view:setSuck(i, k)
		else
			view:setSqueeze(i, k)
		end
		ctx.hand.jitter = 0.01 + 0.02 * k
		if every("suctick", 0.15) then
			haptic("tick")
			play("squeeze", ctx.tip, 0.25, 0.8 + 0.7 * k)
		end
		if k >= 1 then
			spot.key = nil
			if list == "blackheads" then
				hooks.send(chair, { t = "suck", i = i }) -- the view plays suction_pop
				play("pick", ctx.tip, 0.5, 1.4 * combo("pore"))
				hooks.event("suck")
			else
				view:setSqueeze(i, 0)
				hooks.send(chair, { t = "pop", i = i, q = if entry.id == "cream" then 0.9 else 1 })
				play("pop", ctx.tip, 0.9, combo("pop"))
				bits(ctx.tip, C(255, 245, 170), 2, 0.05, ctx.hit.normal * 3)
				if every("poptxt", 0.6) then
					Tools.popText(ctx.tip + ctx.hit.normal * 0.4 + Vector3.new(0, 0.4, 0), if entry.id == "suction" then "THWIP!" elseif entry.id == "extractor" then "PLUCK!" else "pop.", C(255, 250, 180))
				end
				hooks.event("pop")
			end
			if entry.id == "suction" then
				launchPellet(entry)
			end
			emit("sparkle", ctx.tip, 5)
			CameraRig.bob(0.02)
			CameraRig.shake(0.1)
			Hands.hitstop(35)
			haptic("pop")
		end
	end

	-- the pore field: Pores decides which let go, shows and sounds them
	local pores = view.pores
	if not pores or pores.top == 0 then
		return i ~= nil, false
	end
	local top, left = pores.top, 0
	local cells, touching
	if entry.id == "suction" then
		cells, touching = pores:suck(ctx.tip, dt)
		left = top - 1
	else
		cells, touching = pores:pluck(ctx.tip, dt, T)
	end
	if #cells == 0 or not cellsOp(view, chair, "vac:" .. left, { t = "vac", left = left }, cells) then
		return i ~= nil, touching
	end
	haptic("tick")
	CameraRig.bob(0.0012 * #cells)
	if State.poresLeft(state) <= #state.pores * State.VAC.layers * 0.1 then
		hooks.event("vac")
	end
	if pores.top == 0 then
		emit("stars", ctx.tip, 16)
		emit("sparkle", ctx.tip, 24)
		CameraRig.punch(7)
		haptic("popPerfect")
		view:express("happy", 1.6)
		view:vocal("ooh", 0.8)
	elseif pores.top < top then -- layer clear
		emit("sparkle", ctx.tip, 10)
		CameraRig.punch(4)
		haptic("pop")
		view:express("surprised", 0.4, "relaxed", 0.8)
	end
	return i ~= nil, true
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
-- Sweeping: heaps that have come loose leave the clothes, along the view's `wind`.
local function sweepOff(ctx, spots: { number })
	if #spots == 0 then
		return
	end
	flush() -- first the cuts this hair came from: the server lets nobody sweep what has not fallen
	local op = { t = "sweep", spots = spots, upto = {} }
	local fallen = State.fallen(ctx.view.state)
	for k, s in spots do
		op.upto[k] = fallen[s]
	end
	hooks.send(ctx.chair, op)
	hooks.event("sweep")
	haptic("soft")
	if ctx.view.shed.lying == 0 and every("spotless", 3) then
		local at = ctx.view:headPosition()
		Tools.popText(at + Vector3.new(0, 0.9, 0), "SPOTLESS!", C(150, 240, 255))
		emit("sparkle", at - Vector3.new(0, 0.8, 0), 20)
		Sfx.play("ding", at, 0.7, combo("zone"))
		ctx.view:express("happy", 1.4)
	end
end

-- Air from a nozzle at `from` in direction `dir`: whatever part of the head is in the way gets shoved, and the face flaps.
-- power = studs a second. A single blast is one big knock, a steady wind many small ones (0.1 s apart).
local function windInFace(ctx, from: Vector3, dir: Vector3, power: number)
	local view = ctx.view
	local to = view:headPosition() - from
	local along = to:Dot(dir)
	local off = (to - dir * along).Magnitude
	if along < 0 or along > 5 or off > 1.6 then
		return
	end
	local v = dir * power * (1 - off / 1.7)
	local p = view:headPosition() - dir * 0.8 + (dir * along - to) * 0.5 -- the side of the head the air meets
	view:push(p, v)
	if view.soft then
		view.soft:shock(p, v * 1.5)
	end
	if view.hair then
		view.hair:blow(dir, math.min(1, power / 12) * (1 - off / 1.7))
	end
	if every("windbump", 0.2) or power > 12 then
		hooks.sendOnly(ctx.chair, { t = "bump", at = view.cf:PointToObjectSpace(p), v = view.cf:VectorToObjectSpace(v) })
	end
end

local WIND = { fan = 0.8, leafblower = 5, airblower = 24 } -- how hard each blows on a head

local function sweepWith(ctx, speed: number)
	local hand, view, dt = ctx.hand, ctx.view, ctx.dt
	local entry = hand.held
	local id = if entry then entry.id else "hands"
	local T, s = State.SWEEP[id], entry and ToolDefs.state(entry.model)
	local cloth = if view and ctx.hit and ctx.hit.tag == "cloth" then ctx.hit else nil
	local near = if cloth then view.shed:near(cloth, T.radius) else {}
	local loose = {}
	local function work(share: number)
		for _, heap in near do
			if view.shed:work(heap, share) then
				table.insert(loose, heap)
			end
		end
	end
	if id == "hairbrush" or not entry then
		if cloth and ctx.using and (ctx.tip - cloth.pos).Magnitude < 1.1 and speed > 0.15 then
			view.shed.wind = { dir = tip.vel.Unit, power = 2.5, at = view.t }
			work(dt / T.time * math.clamp(speed / 2, 0.7, 1.4))
			loop("brush_teeth", ctx.tip, math.clamp(speed / 7, 0.1, 0.7), if entry then 0.7 else 0.45)
			if #near > 0 and every("brushbits", 0.12) then
				bits(ctx.tip, hairColor(ctx), 1, 0.05, tip.vel * 0.4)
			end
		end
		sweepOff(ctx, loose)
		return
	end

	local nozzle = Hands.toolCFrame(hand)
	local from, dir = (nozzle * CFrame.new(DEFS[id].tip)).Position, nozzle.LookVector
	if cloth then
		dir = (dir + (cloth.pos - from).Unit).Unit -- the wind goes where you point, however the wrist flops
	end
	if id == "airblower" then
		if s.blasts ~= (s.heard or 0) then -- FWOOMP
			s.heard = s.blasts
			local k = s.power
			play("spray", from, 1, 0.45)
			play("slap", from, 0.7, 0.6)
			emit("wind", from, 40, dir)
			emit("steam", from, 14, dir)
			Tools.popText(from + dir * 1.2 + Vector3.new(0, 0.5, 0), if k > 0.9 then "FWOOOMP!" else "pfft!", C(170, 235, 255))
			CameraRig.shake(0.5 * k)
			CameraRig.punch(9 * k)
			Hands.impulse(hand, -dir * 9 * k)
			haptic("thud")
			if view then
				view.shed.wind = { dir = dir, power = 9 * k, at = view.t }
				near = if cloth then view.shed:near(cloth, T.radius * (0.45 + 0.55 * k)) else near
				work(1)
				windInFace(ctx, from, dir, WIND[id] * k)
				if k > 0.6 and not cloth then
					view:express("knocked", 0.5, "surprised", 0.8)
				end
			end
		elseif ctx.using then
			hand.jitter = 0.01 + 0.04 * s.pressure ^ 2
			loop("suction_loop", from, 0.3 + 0.5 * s.pressure, 0.6 + 1.1 * s.pressure)
			if cloth and #near > 0 then
				view.shed.wind = view.shed.wind or { dir = dir, power = 0, at = -10 }
			end
		end
	elseif s.on > 0.05 then
		local big = id == "leafblower"
		loop(if big then "clipper_loop" else "suction_loop", from, s.on * (if big then 0.8 else 0.35), if big then 0.5 + 0.35 * s.on else 1.1 + 0.5 * s.on)
		if big then
			hand.jitter = 0.03 * s.on
		end
		if ctx.using then
			if every("windfx", if big then 0.04 else 0.1) then
				emit("wind", from, if big then 3 else 1, dir)
			end
			if view then
				if cloth then
					view.shed.wind = { dir = dir, power = if big then 6 else 3, at = view.t }
					work(dt / T.time * s.on)
				end
				if every("windface", 0.1) then
					windInFace(ctx, from, dir, WIND[id] * s.on)
					if big then
						Hands.impulse(hand, -dir * 0.6)
					end
				end
			end
		end
	end
	sweepOff(ctx, loose)
end

----------------------------------------------------------------------------------------------------
-- The nose strip. Pressed on with the tool; peeled with an empty hand: press on it (or on the flap) and drag towards the other end. It
-- goes as far as the drag does and no faster than STRIP_SPEED, and stays where it is when you let go.
local STRIP_PULL, STRIP_SPEED = 1.3, 0.75 -- studs of drag for the whole strip; share of it a second at the most
local STRIP_BATCH = 0.1 -- seconds between ops (State.OP_RATE.tug)

local function stickStrip(ctx)
	local view, state = ctx.view, ctx.view.state
	local p = state.head.positions[ctx.hit.vertex]
	if state.strip then
		hooks.toast("One at a time! Peel that one off first.")
	elseif math.abs(p.X) > State.STRIP.halfWidth + 0.1 or p.Y < 2.45 or p.Y > 3.1 then
		hooks.toast("It goes across the nose.")
	elseif State.mayStrip(state) then
		hooks.send(ctx.chair, { t = "strip" })
		play("towel", ctx.hit.pos, 0.6, 1.5)
		haptic("thud")
		Tools.popText(ctx.hit.pos + ctx.hit.normal * 0.5, "STICK!", C(150, 232, 212))
		Tools.drop(ctx.hand) -- the next thing it needs is a pair of empty fingers
		hooks.event("strip")
	else
		local pores, heads = State.underStrip(state)
		hooks.toast(if #pores + #heads == 0 then "Nothing left to pull out there." else "It will not stick to that. Get the face clean first.")
	end
end

local function sendTug(chair: number)
	if strip.p > strip.sent then
		strip.sent, strip.sentAt = strip.p, os.clock()
		hooks.sendOnly(chair, { t = "tug", side = strip.side, p = strip.p })
	end
end

-- Every frame with the ray through the cursor (nil: this hand is not free to pull). Returns where the fingers are while they have hold
-- of the strip: the press belongs to it then, and to nothing else on the face.
function Tools.tugStrip(view, chair: number, ray: Ray?, pressed: boolean, dt: number): Vector3?
	local s = view and view.state.strip
	if strip.view and (strip.view ~= view or not s or not ray) then
		sendTug(strip.chair)
		strip.view = nil
	end
	if not s or not ray then
		return nil
	end
	-- the cursor on a sheet of glass in front of the nose: it need not be on the face
	local glass = view:_world(view.iHead)
	local from, dir = glass:PointToObjectSpace(ray.Origin), glass:VectorToObjectSpace(ray.Direction)
	local at = from + dir * ((-1.2 - from.Z) / (if math.abs(dir.Z) < 0.05 then 0.05 else dir.Z))
	local drawn = view.strip
	if not strip.view then
		local flap = drawn and s.side ~= 0 and glass:PointToObjectSpace(drawn:edge(s.side))
		local on = math.abs(at.X) < State.STRIP.halfWidth + 0.2 and at.Y > 2.45 and at.Y < 3.1
			or flap and (Vector3.new(at.X, at.Y, 0) - Vector3.new(flap.X, flap.Y, 0)).Magnitude < 0.35
		if not (pressed and on) then
			return nil
		end
		strip.view, strip.chair, strip.x, strip.base, strip.p, strip.sent = view, chair, at.X, s.p, s.p, s.p
		strip.side = if s.side ~= 0 then s.side elseif at.X >= 0 then 1 else -1
		play("grab", drawn and drawn:edge(strip.side), 0.4, 1.6)
	end
	local hold = if drawn then drawn:edge(strip.side) else glass * at
	if drawn and drawn:setness() < 1 then
		if every("damp", 2) then
			hooks.toast("Still damp! Wait until it is white and stiff.")
			play("squeeze", hold, 0.3, 1.5)
		end
		strip.x = at.X
		return hold
	end
	strip.p = math.max(strip.p, s.p) -- (a partner pulls at the same end)
	local want = strip.base + math.max(0, (strip.x - at.X) * strip.side) / STRIP_PULL
	local step = math.clamp(want - strip.p, 0, STRIP_SPEED * dt)
	if step < 1e-4 then
		return hold
	end
	local before = strip.p
	strip.p = if before + step > 0.995 then 1 else before + step
	local pace = step / dt / STRIP_SPEED
	loop("mask_spread", hold, 0.15 + 0.6 * pace, 0.8 + 0.5 * pace) -- sticky crackle, on top of the ticks of NoseStrip
	if math.floor(strip.p * 24) > math.floor(before * 24) then
		haptic("tick")
		CameraRig.bob(0.003)
	end
	view:apply({ t = "tug", side = strip.side, p = strip.p })
	if strip.p >= 1 or os.clock() - strip.sentAt > STRIP_BATCH then
		sendTug(chair)
	end
	if strip.p >= 1 then
		strip.view = nil
		CameraRig.shake(0.3)
		CameraRig.punch(7)
		Hands.hitstop(60)
		haptic("popPerfect")
		emit("stars", hold, 18)
		Tools.popText(hold, "SHHHRIP!", C(255, 230, 90))
		hooks.event("tug")
	end
	return hold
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
	hand.brushing = false
	hand.using = ctx.using -- ToolDefs.step moves the tool's parts by it
	local cutter = State.CUT[id]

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
		coat.again = false
	end
	if brow.last and not (touching and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag])) then
		browLifted(view)
	end
	if tongue.stuck and (id ~= "suction" or tongue.stuck.view ~= view) then
		tongue.stuck.view:tongueTo(nil)
		tongue.stuck = nil
	end
	if view then
		view:setHairGuide(id == "clippers" or cutter ~= nil)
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
	if view and hit and hit.tag == "scalp" and Orders.guarded(id) then
		local target = view:hairTargetAt(hit.vertex)
		if target then
			Tools.guardHint = Orders.nearestGuard(target)
		end
	end

	if id == "clippers" then
		local guardLen = Config.GUARDS[ctx.guard] or 0.4
		local parts = entry.parts
		if parts.guard and parts.guardIndex ~= ctx.guard then -- snap on the chosen guard: taller comb = longer hair left
			if parts.meshed then
				ClipperModel.setGuard(entry.model, parts, ctx.guard, entry.model:GetPivot())
			else
				parts.guardIndex = ctx.guard
				local h = 0.03 + guardLen * 0.3
				parts.guard.Size = Vector3.new(0.42, h, 0.3)
				parts.guard.CFrame = entry.model:GetPivot() * CFrame.new(0, -0.08 - h / 2, -0.6)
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
	elseif cutter then
		-- the jaws snap by themselves for as long as you hold (ToolDefs); every time they meet is one bite
		local jaws = ToolDefs.state(entry.model)
		if jaws.bites ~= (jaws.heard or 0) then
			jaws.heard = jaws.bites
			local trims = cutter.trim == nil
			local now, wet = os.clock(), view ~= nil and (view.hairWetUntil or 0) > os.clock()
			local n = 0
			if touching and state and (hit.tag == "scalp" or hit.tag == "neck" or hit.tag == "hair") then
				local trim = if trims then nil else cutter.trim * (if wet then 1.4 else 1)
				for len, list in view:hairSnip(ctx.tip, cutter.radius, trim, if trims then Config.GUARDS[ctx.guard] or 0.4 else 0.25) do
					if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, list) then
						n += #list
					end
				end
				local O = State.OVERCUT
				local more = if n == 0 and not trims and ctx.order and ctx.order.overcut then view:hairSnip(ctx.tip, cutter.radius, O.step, 0, O.depth) else {}
				if n > 0 or next(more) then
					local what = State.overBite(scis.over, now, n > 0)
					if what == "warn" and every("shortenough", 1) then -- all of it is short enough: said while there is still time to move on
						play("ding", ctx.tip, 0.6, 0.6)
						Tools.popText(ctx.tip + Vector3.new(0, 0.5, 0), "SHORT ENOUGH!", C(255, 220, 120))
						view:express("surprised", 0.8)
						if every("overcuthint", 45) then
							hooks.toast("That spot is done! Keep snipping there and it gets too short.")
						end
					elseif what == "cut" then
						for len, list in more do
							if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, list) then
								n += #list
							end
						end
						if every("tooshort", 1) then
							Tools.popText(ctx.tip + Vector3.new(0, 0.5, 0), "TOO SHORT!", C(255, 90, 80))
							view:vocal("gasp", 0.7)
							view:express("wince", 0.8)
						end
					end
				end
				if n > 0 then
					bits(ctx.tip, hairColor(ctx), math.min(5, n), 0.07)
					hooks.event("cut")
					if id == "safetyscissors" then
						view:push(hit.pos, hit.normal * 1.6) -- blunt: they pull before they cut
					end
				end
			elseif touching and (hit.tag == "ear" or FACE_TAGS[hit.tag]) then
				local near
				n, near = browStroke(ctx, 0)
				if n == 0 and not near then
					mistake(view, chair, "nick", if trims then "Ouch! That was skin!" else "Snip snip... that was skin!")
				end
			end
			if n > 0 then
				scis.combo = if now - scis.t < 0.6 then scis.combo + 1 else 1 -- keep moving and every bite lands: the pitch climbs
				scis.t = now
				haptic("tick")
				Hands.hitstop(16)
				CameraRig.bob(0.006)
				if scis.combo % 10 == 0 then
					Tools.popText(ctx.tip + Vector3.new(0, 0.4, 0), "RHYTHM x" .. scis.combo, C(255, 220, 120))
				end
			end
			play(if trims then "clipper_cut" else "scissors", ctx.tip, if n > 0 then 0.75 else 0.4,
				(if id == "safetyscissors" then 1.25 elseif trims then 0.8 else 1) * SEMI ^ (math.min(scis.combo, 16) // 2))
		end
	elseif State.SWEEP[id] then
		sweepWith(ctx, speed)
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
					hooks.toast("Damp hair: scissors take off more for a while.")
				end
				view.hairWetUntil = os.clock() + 25
				hooks.event("spray")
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
					hooks.toast("All warmed up: the skin work is easier now.")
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
					hooks.toast("SHLUUP! The tongue is stuck to the vacuum. Pull it free!")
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
					local busy
					if view:maskOver(hit.vertex) and not state.peeled then
						-- a mask that has set comes off in one slurp, with everything under it
						if view:maskSetFraction() >= 1 then
							spot.mask += dt
							hand.jitter = 0.02 + 0.05 * spot.mask
							view:peelTo(math.min(0.6, spot.mask))
							if spot.mask > 0.6 then
								spot.mask = 0
								hooks.send(chair, { t = "peel", q = 1 })
								Tools.popText(ctx.tip + hit.normal * 0.5, "SHLOOORP!", C(185, 225, 180))
								play("peel_long", ctx.tip, 0.9, 1.4)
								flySheet(view:headPosition() - view.cf.LookVector * 0.6, -view.cf.LookVector)
								CameraRig.shake(0.3)
								haptic("pop")
								hooks.event("peel")
							end
						elseif every("wetmask", 3) then
							hooks.toast("Still wet! Wait until the mask goes pale and matte.")
						end
						busy = true
					else
						busy, pouring = clearSkin(ctx, dt)
					end
					spot.linger = if busy or pouring then 0 elseif speed < 1 then spot.linger + dt else math.max(0, spot.linger - dt * 2)
					if spot.linger > 2.5 then
						spot.linger = 0
						view:markAt(hit.pos, 1.1, 0.45)
						mistake(view, chair, "pinch", "Suction hickey! Keep the vacuum moving.")
					end
					if every("suctug", 0.08) then -- the wand tugs the skin toward it
						view:push(hit.pos, hit.normal * 1.5)
					end
				end
			end
		end
		if not sealed then
			spot.key = nil
			if spot.mask > 0 and view then -- let go too early: the mask drops back
				spot.mask = 0
				view:peelTo(nil)
			end
		end
		if ctx.using then
			spot.flow += ((if pouring then 0.6 else 0) - spot.flow) * math.min(1, dt * 8)
			local build = math.max(if spot.key then math.min(spot.t / 0.3, 1) else 0, spot.flow)
			loop("suction_loop", ctx.tip, if sealed then 0.95 else 0.45, if sealed then 0.88 + 0.37 * build else 1.05)
		end
	elseif id == "extractor" then
		-- tweezers: every pinch pulls what is between the tips
		local pinches = ToolDefs.state(entry.model)
		spot.saved = math.min(spot.saved + dt, 0.3)
		if touching and not EYE_TAGS[hit.tag] and FACE_TAGS[hit.tag] then
			if pinches.bites ~= (pinches.heard or 0) then
				pinches.heard = pinches.bites
				local busy, pouring = clearSkin(ctx, spot.saved)
				spot.saved = 0
				play("pick", ctx.tip, if busy or pouring then 0.5 else 0.2, 1.3)
				if busy or pouring then
					view:push(hit.pos, hit.normal * 0.8)
				end
			end
		else
			spot.key = nil
			if touching and EYE_TAGS[hit.tag] then
				eyePoke(view, chair, dt, "Not the eyeball!")
			end
		end
	elseif id == "maskbrush" then
		if touching and state and FACE_TAGS[hit.tag] then
			local cells = view:faceCells(ctx.tip, 0.32)
			if state.peeled and not State.mayRecoat(state) then
				cells = {}
				if every("maskdone", 6) then
					hooks.toast("One mask did it: there is nothing left to pull.")
				end
			elseif state.peeled then
				coat.again = true -- on every op from now on: whichever the server gets first starts the new coat
			else
				cells = filterSet(state.mask, cells)
			end
			if cellsOp(view, chair, "paint:mask", { t = "paint", layer = "mask", again = coat.again or nil }, cells) then
				hooks.event("mask")
				if every("masktick", 0.33) then
					haptic("tick")
				end
			end
			loop("mask_spread", ctx.tip, math.clamp(speed / 6, 0, 0.8), 0.85 + 0.1 * math.clamp(speed / 6, 0, 1))
			if not state.peeled and count(state.mask) >= #state.face * 0.75 and every("maskset", 20) then
				hooks.toast("Now let it set: wait until it goes pale and matte, then peel from an edge.")
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Eyes closed, please!")
		end
	elseif id == "cream" then
		-- dip in the jar for a dollop, streak it on, then rub until it melts in and glows
		if ctx.pressed and (ctx.tip - entry.restCF.Position).Magnitude < 0.9 then
			cream.budget = CREAM_DOLLOP
			play("cream_rub", ctx.tip, 0.5, 1.4)
			haptic("soft")
		end
		-- the dollop on the fingers gets smaller as it is used up
		local k = 0.4 + 0.6 * math.clamp(cream.budget / CREAM_DOLLOP, 0, 1)
		for _, p in if hand.heldModel then hand.heldModel:GetChildren() else {} do
			if p:IsA("BasePart") and p.Name ~= "Pivot" then
				local full = p:GetAttribute("Full")
				if not full then
					full = p.Size
					p:SetAttribute("Full", full)
				end
				p.Transparency = if cream.budget <= 0 then 1 else 0
				p.Size = full * k
			end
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
			-- rubbed in, it lifts what sticks in the skin
			local creamed = false
			for _, c in cells do
				creamed = creamed or state.cream[c] ~= nil or cream.rub[c] ~= nil
			end
			if creamed and speed > 0.4 then
				clearSkin(ctx, dt)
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
		ToolDefs.state(entry.model).level = cup.level
		cup.tilt = math.clamp(cup.tilt + (if ctx.using then dt * 0.6 else -dt * 1.4), 0, 1)
		hand.toolGrip = DEFS.cup.grip * CFrame.Angles(-cup.tilt * 1.7, 0, 0)
		if water then
			water.Transparency = if cup.level > 0.02 then 0.2 else 1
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

	if id == "strip" and landed and FACE_TAGS[hit.tag] then
		stickStrip(ctx)
		if not hand.held then
			stepLoops(dt)
			return
		end
	end
	if id then
		hand.pose = DEFS[id].pose
		stepLoops(dt)
		Tools.meter(meter)
		return
	end

	-- bare hand ------------------------------------------------------------------------------------
	local pose = "rest_open"
	if view and hit and hit.tag == "cloth" and not (pinch.soft or squeeze.i or pick.active or peel.active) then -- hair on the clothes: brush it off by hand
		hand.brushing = true
		sweepWith(ctx, speed)
	end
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
			pose = if hand.brushing then "massage_flat" elseif hit and (ctx.tip - hit.pos).Magnitude < 1.2 then "hover" else "rest_open"
		end
	elseif squeeze.i and view then
		view:setSqueeze(squeeze.i, 0)
		squeeze.i = nil
	end
	if not squeeze.i and pose ~= "massage_knead" and pose ~= "pinch" then
		hand.squeeze = 0
	end
	if ctx.tugging then
		hand.brushing = true -- (a quick pull across the face is no slap)
		pose = "pinch"
	end
	if hand.vel.Magnitude > 14 and not hand.brushing then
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

function Tools.step(dt: number)
	if os.clock() - lastFlush >= BATCH then
		lastFlush = os.clock()
		flush()
	end
	updateHoses(dt)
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
			if vIn > slapSpeed and not hand.held and not hand.brushing and now - lastSlap > 0.6 then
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
				hooks.toast(string.format("SLAP! The customer will remember that... (-%d)", Orders.slapCost(math.max(1, view.state.slaps), view.order.tutorial)))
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
