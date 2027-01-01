-- Tools: the tools on each station, grab/drop, and each tool's behaviour turning hand contact into CustomerState ops
-- (applied locally at once, sent to the server in batches). How they look and move is ToolDefs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local ToolDefs = require(script.Parent.ToolDefs)
local ToolModels = require(script.Parent.ToolModels)

local Tools = {}

local hooks = {
	send = function(_chair, _op) end, -- (chair, op): apply locally + send
	sendOnly = function(_chair, _op) end, -- (chair, op): send without local apply
	toast = function(_text) end,
	meter = function(_p, _lo, _hi, _action) end, -- p=nil hides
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
local unlocked, mine = {}, {} -- mine: this player's profile. The tools of services they switched off (`off`) are not on any bench

-- Not bought yet: a solid dark stand-in. The small lock lives on the tier plate (Counter).
local function eachLook(entry, f) -- its parts and those of its jar
	for _, m in { entry.model, entry.decor } do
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
		tag = Instance.new("BillboardGui")
		tag.Name = "LockTag"
		tag.Size = UDim2.fromOffset(400, 28)
		tag.StudsOffset = Vector3.new(0, 0.6, 0)
		tag.AlwaysOnTop = true -- the bottle next door stood in front of the words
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
	end
	if locked then
		local u = Config.UNLOCK_BY_ID[entry.tool.unlock]
		tag.TextLabel.Text = entry.tool.name .. (if u then " · supply truck, end of day " .. Config.sellDay(u, mine) else " · locked")
	end
end

local function place(chair: number, t)
	local def = DEFS[t.id]
	local spot = Config.toolCFrame(chair, t)
	local entry = { id = t.id, chair = chair, tool = t, spot = spot, restCF = spot * def.rest }
	local function arrived()
		if entry.model and entry.model.PrimaryPart then
			setLocked(entry, entry.locked)
			ToolModels.prepareDock(entry, def.model or t.id)
			if entry.model.PrimaryPart then
				setLocked(entry, entry.locked)
			end
		end
	end
	local waiting = true
	entry.model, entry.parts = ToolDefs.build(t.id, false, function()
		waiting = false
		task.defer(arrived)
	end)
	entry.model:PivotTo(entry.restCF)
	entry.model.Parent = places[chair]
	if waiting and #entry.model:GetChildren() > 1 then
		task.defer(arrived)
	end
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
	Tools.setUnlocked(unlocked, mine)
end

function Tools.setUnlocked(map, profile)
	unlocked, mine = map or {}, profile or {}
	for chair, list in stations do
		for _, t in Config.TOOLS do
			local entry = list[t.id]
			if Config.rung(t.id, unlocked) == t.id and not Config.hidesTool(t, mine.off) then
				entry = entry or place(chair, t)
				local locked = not Config.owns(t, unlocked)
				if locked and entry.heldBy then -- lent for the customer who just left (Shared.Taste)
					Tools.drop(entry.heldBy)
				end
				setLocked(entry, locked)
			elseif entry then -- something better took its place, or it was switched off
				if entry.heldBy then
					Tools.drop(entry.heldBy)
				end
				list[t.id] = nil
				ToolModels.park(entry, false)
				if entry.dock then
					entry.dock:Destroy()
				end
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

-- The tool of that name at a chair, if it is there.
function Tools.entry(chair: number, id: string)
	return stations[chair] and stations[chair][id]
end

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
		hooks.toast(entry.tool.name .. " is locked. " .. (if u then "The supply truck sells " .. u.name .. " at the end of day " .. Config.sellDay(u, mine) else "It comes with an upgrade") .. ".")
		Sfx.play("grumble", nil, 0.5)
		return false
	end
	if hand.held then
		Tools.drop(hand)
	end
	local def = DEFS[entry.id]
	entry.heldBy = hand
	entry.returning = false
	ToolModels.park(entry, false)
	if entry.dock then
		setLocked(entry, false) -- the detailed copy may have been put away before it was unlocked
	end
	hand.held = entry
	hand.pose = def.pose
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
	entry.returning = true
	if entry.parts and entry.parts.water then
		entry.parts.water.Transparency = 0.2 -- refill the cup
	end
	local from = entry.model:GetPivot()
	local to = entry.restCF
	dropPellets(entry)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.35 and not entry.heldBy and entry.model.PrimaryPart do
			local a = (os.clock() - t0) / 0.35
			local hop = math.sin(a * math.pi) * 0.8
			local at = from:Lerp(to, a * a * (3 - 2 * a)) + Vector3.new(0, hop, 0)
			if entry.id == "towel" then
				at += Hands.towelOffset(hand, at)
			end
			entry.model:PivotTo(at)
			task.wait()
		end
		if not entry.heldBy and entry.model.PrimaryPart then
			entry.model:PivotTo(to)
			ToolDefs.rest(entry.model)
			entry.returning = false
			ToolModels.park(entry, true)
		end
	end)
	Sfx.play("drop", to.Position, 0.7)
end

----------------------------------------------------------------------------------------------------
-- FX
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SalonFx"
fxFolder.Parent = workspace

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
local pending = {} -- [key] = {chair, op template, cells set or amt = rubbed so far}
local lastFlush = 0

local function queueCells(chair, visit, key, template, cells)
	key = visit .. ":" .. key
	local b = pending[key]
	if not b then
		b = { chair = chair, visit = visit, template = template, cells = {} }
		pending[key] = b
	end
	for _, c in cells do
		b.cells[c] = true
	end
end

local function flush()
	for key, b in pending do
		if b.amt then
			if b.amt < State.MIN_RUB and b.amt ~= b.seen then
				b.seen = b.amt -- too little for the server: wait for more, and round it up once the hand has stopped
				continue
			end
			local op = table.clone(b.template)
			op.amt = math.max(b.amt, State.MIN_RUB)
			hooks.sendOnly(b.chair, op, b.visit)
			pending[key] = nil
			continue
		end
		local list = {}
		for c in b.cells do
			table.insert(list, c)
		end
		for i = 1, #list, 200 do
			local op = table.clone(b.template)
			op.cells = table.move(list, i, math.min(#list, i + 199), 1, {})
			hooks.sendOnly(b.chair, op, b.visit)
		end
		pending[key] = nil
	end
end

-- Rubbing makes a whole shape (State.LAYERS, State.SHAPES) more solid: how much, never where. The same: here at once, to the server in batches.
local function rubOp(view, chair, key, template, amt: number): boolean
	local op = table.clone(template)
	op.amt = amt
	if amt <= 0 or not view:apply(op) then
		return false
	end
	key = view.visit .. ":" .. key
	local b = pending[key] or { chair = chair, visit = view.visit, template = template, amt = 0 }
	b.amt += amt
	pending[key] = b
	return true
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
		queueCells(chair, view.visit, key, template, cells)
	end
	return changed
end

----------------------------------------------------------------------------------------------------
-- Behaviours. Every service has its own hands-on skill (design/research/gamefeel.md juice sheet):
-- scissors = one bite per snap of the jaws, foam = pump then lather,
-- rinse = sweep, towel = cool to the green then press still, cream / tweezers / vacuum = work a spot until it lets go,
-- brush (or bare hands) = strokes, fan and leaf blower = wind on the clothes (and in the face), pressure blower = hold, let go, FWOOMP,
-- pimple = hold until it pops, mask = brush, wait for it to set, peel slowly,
-- cream = rub in, massage = steady circles, teeth = scrub back and forth + pinch spinach + gems,
-- makeup = steady strokes in the zone, cup = hold it at their mouth,
-- brow trimmer = one straight pull per slit (the pencil fills a slip back in); scissors take brows too, but wide.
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

local lending = false -- the tool in the hand is only lent for this customer (Shared.Taste): it can do no wrong
local function mistake(_view, chair, kind, text)
	if not lending and every("mistake:" .. kind, 2.5) then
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
	Fx.burst("stars", pos + Vector3.new(0, 0.8, 0), 30)
	Fx.burst("sparkle", pos, 24)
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

-- Studs of rubbing that make a shape solid: what covering all of it with the brush took while strokes still left marks
-- (measured on the real head, rows a brush apart). Cream: seconds, sped up by the stroke.
local RUB = { wash = 8.5, rinse = 10, mask = 9, cream = 32, lips = 2.2, blush = 1.1, shadow = 2.8 }

local function hairColor(ctx)
	local order = ctx.order
	return order and order.look and order.look.hair or C(90, 60, 40)
end

local function ordered(order, kind: string): boolean
	for _, s in order and order.services or {} do
		if s.kind == kind then
			return true
		end
	end
	return false
end

local function orderedColor(ctx, kind: string): number?
	for _, s in ctx.order and ctx.order.services or {} do
		if s.kind == "makeup" and s.style == kind then
			return s.color
		end
	end
	return if lending and kind == "lips" then ctx.color or 1 else nil -- (a lent lipstick: whatever they picked)
end

-- Per-tool working state. `perView` parts reset whenever the customer changes.
local tip = { last = nil, vel = Vector3.zero, speed = 0 }
local scis = { t = 0, combo = 0, over = { n = 0, at = 0 } } -- over: State.overBite
local towel = { temp = 1, press = 0 }
local foam = { view = nil, dollops = {} }
local rinse = { view = nil, dry = 0, frac = 0 } -- frac: of the foam that is washed off
-- skin: the spot being worked on ("blackheads" / "pimples" + index) and for how long; small pores due; time since the last pinch
local spot = { key = nil, t = 0, budget = 0, count = 0, flow = 0, saved = 0, linger = 0, mask = 0 }
local tongue = { stuck = nil }
local squeeze = { i = nil, p = 0, core = 0, center = 0.6, width = 0.08, lastHold = 0, pos = nil }
local massage = { last = nil, acc = 0, t0 = 0, center = nil }
local PEEL_SECS = 1.2 -- a set mask takes at least this long to come off, by hand or with the vacuum
local peel = { view = nil, active = false, progress = 0, tears = 0, last = nil, speed = 0, sheet = nil }
local cream = { glowed = false }
local brush = { dir = nil, still = 0, acc = {}, cleanSaid = nil }
local coat = { again = false, foam = false } -- this customer got a second coat of mask, more foam after a rinse
local pick = { active = false, start = nil }
local mk = { done = {}, view = nil, shapeOf = nil, astray = 0, smears = 0 } -- shapeOf: [face cell] = the shape of makeup it lies in; astray: studs rubbed beside it
local brow = { last = nil, best = 0, done = false, rows = {} } -- slits: where the blade was, best score so far, [slit] = {[row] = true} this pull went through
local cup = { level = 1, tilt = 0, drunk = 0, spill = 0, said = false } -- drunk: 0..1 of the cup, never goes back; spill: since the last word about it
local strip = { view = nil, side = 1, base = 0, x = 0, p = 0, sent = 0, sentAt = 0 } -- the pull on a nose strip that is under way (view = nil: none)
local pinch = { soft = nil, view = nil } -- bare-hand pinch-and-stretch of the jelly face (view.soft)
-- The SoftBody the local hand is stretching, or nil (sent in the hands stream; co-op pinches yield to it).
function Tools.pinching()
	return pinch.soft
end

function Tools.onGrab(entry)
	local id = entry.id
	if id == "towel" then
		towel.temp, towel.press = 1, 0
		hooks.toast("Wave it to cool, then press it on!", "wait")
	elseif id == "cup" then
		cup.level, cup.tilt, cup.drunk, cup.spill, cup.said = 1, 0, 0, 0, false
		cup.sipAt, cup.missAt = nil, nil
	elseif id == "airblower" then
		hooks.toast("One press. Everything goes.")
	elseif id == "lipstick" then
		play("lipstick", entry.restCF.Position, 0.5, 1.2) -- cap pop
	end
end

----------------------------------------------------------------------------------------------------
-- The skin vacuum's clear hose sags from the wand in your hand to the machine on the bench, which runs along with it. Blackheads and
-- pimples rattle through it into the glass tank and whirl round in there until the wand is put down.
local TANK, PORT = Vector3.new(-0.203, 0.3, 0.259), Vector3.new(0.432, 0.3, 0)
local function hoseAt(entry, s: number): Vector3
	local a = (entry.heldBy.heldModel:GetPivot() * CFrame.new(0, -0.14, 0.236)).Position
	local b = entry.model:GetPivot() * PORT
	local m = a:Lerp(b, 0.2) - Vector3.new(0, 1.4, 0) -- straight down from the hand first: it ran across the face it was cleaning
	local u = 1 - s
	return a * (u * u) + m * (2 * u * s) + b * (s * s)
end

function hoseTo(hand)
	hand.hose = {}
	for i = 1, 8 do
		local p = ToolModels.hoseLink()
		if p:IsA("Part") then
			p.Shape = Enum.PartType.Cylinder
			p.Color = C(37, 46, 82)
		end
		p.Name, p.Material, p.Transparency = "Plug", Enum.Material.SmoothPlastic, 0.42 -- ("Plug": no tool skin)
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
		local r = 0.024 + 0.041 * pl.seed
		local at = pl.entry.model:GetPivot() * (TANK + Vector3.new(math.cos(round) * r, math.sin(round) * r, (pl.seed * 7 % 1 - 0.5) * 0.045))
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

local BLACKHEAD_GRACE = 0.14 -- studs past the tool's own reach: those in the folds beside the nostrils were very hard to hit
-- The skin ladder. What sticks in the skin under the tool comes out for as long as it works there: small pores in a stream, a
-- blackhead or a pimple after a moment each (State.SKIN). Returns whether it is busy with a spot, and whether pores came.
local function clearSkin(ctx, dt: number): (boolean, boolean)
	local entry, view, state, chair = ctx.hand.held, ctx.view, ctx.view.state, ctx.chair
	local T = State.SKIN[entry.id]
	local fast = if state.steamed then State.VAC.steamed else 1
	if view:maskOver(ctx.hit.vertex) then
		if every("undermask", 6) then
			hooks.toast("It is under the mask. Let that set, then peel it off.")
		end
		return false, false
	end
	-- one spot at a time, the nearest
	local list, i, need = "blackheads", view:blackheadAt(ctx.tip, T.radius + BLACKHEAD_GRACE), T.out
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
				if every("poptxt", 0.6) then
					Tools.popText(ctx.tip + ctx.hit.normal * 0.4 + Vector3.new(0, 0.4, 0), if entry.id == "suction" then "THWIP!" elseif entry.id == "extractor" then "PLUCK!" else "pop.", C(255, 250, 180))
				end
				hooks.event("pop")
			end
			if entry.id == "suction" then
				launchPellet(entry)
			end
			Fx.burst("sparkle", ctx.tip, 5)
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
	local count, touching
	if entry.id == "suction" then
		count, touching = pores:suck(ctx.tip, dt)
		left = top - 1
	else
		count, touching = pores:pluck(ctx.tip, dt, T)
	end
	if not rubOp(view, chair, "vac:" .. left, { t = "vac", left = left }, count) then
		return i ~= nil, touching
	end
	haptic("tick")
	CameraRig.bob(0.0012 * count)
	if State.poresLeft(state) <= #state.pores * State.VAC.layers * 0.1 then
		hooks.event("vac")
	end
	if pores.top == 0 then
		Fx.burst("stars", ctx.tip, 16)
		Fx.burst("sparkle", ctx.tip, 24)
		CameraRig.punch(7)
		haptic("popPerfect")
		view:express("happy", 1.6)
		view:vocal("ooh", 0.8)
	elseif pores.top < top then -- layer clear
		Fx.burst("sparkle", ctx.tip, 10)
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
-- Shave (to = 0) or fill (to = 2) the brow under the tip, always by a shape made in advance (BrowCut.preset): the trimmer opens an ordered slit once
-- it is pulled through it, scissors leave their one gap, the pencil fills all of a brow with a gap under it. Where the tip went never shows.
-- pitch = of the bite's sound (nil: the tool makes its own). Returns how many cells changed and whether the tip is on a brow at all.
local function browStroke(ctx, to: number, pitch: number?): (number, boolean)
	local view, chair = ctx.view, ctx.chair
	local slits = BrowCut.slitsOf(view.order)
	local under = view.brows:cellsAt(brow.last or ctx.tip, ctx.tip, BrowCut.BLADE[ctx.hand.held.id])
	local near = #under > 0 or ctx.hit.tag == "brow"
	local function takes(cells: { number }?): boolean
		for _, c in cells or {} do
			if BrowCut.takes(view.state.brow[c], to) then
				return true
			end
		end
		return false
	end
	local side, slit, cells = nil, nil, nil
	if ctx.hand.held.id == "trimmer" then
		local astray, todo = #under > 0, slits == nil
		for k, s in slits or {} do
			local zone, rows, passed = BrowCut.near({ s }), brow.rows[k] or {}, 0
			brow.rows[k] = rows
			for _, c in under do
				if zone[c] then
					rows[select(3, BrowCut.at(c))] = true
				end
			end
			for _ in rows do
				passed += 1
			end
			astray = astray and passed == 0
			local shape = BrowCut.preset(slits, 0, s.side, k)
			if takes(shape) then
				todo = true
				if passed >= BrowCut.ROWS - 1 then
					side, slit, cells = s.side, k, shape
				end
			end
		end
		if astray and todo and every("browslip", 8) then
			hooks.toast(if slits then "Only the red part of the brow!" else "Nobody ordered that.")
		end
	else
		for _, c in under do
			if BrowCut.takes(view.state.brow[c], to) then
				side = BrowCut.at(c)
				cells = BrowCut.preset(slits, to, side)
				break
			end
		end
	end
	brow.last = ctx.tip
	if view.soft then
		view.soft:touch(ctx.tip, 0.12, tip.vel, 0.4) -- the skin under the blade gives and drags along
	end
	if not cells or not view:apply({ t = "brow", to = to, cells = cells }) then
		return 0, near
	end
	hooks.sendOnly(chair, { t = "brow", to = to, side = side, slit = slit }, view.visit)
	if to == 0 and every("browcut", 0.09) then
		if pitch then
			play("clipper_cut", ctx.tip, 0.4 + math.min(#cells, 12) * 0.03, pitch) -- crunchier the more it bites off
		end
		haptic("tick")
		CameraRig.bob(0.004)
	end
	if to == 0 and not slits then
		if every("browslip", 8) then
			hooks.toast("Oops, that was an eyebrow! " .. (if unlocked.brows then "The brow pencil fills it back in." else "Nobody ordered that."))
		end
	elseif slits then
		local score = BrowCut.score(view.state.brow, slits)
		if to == 0 and (score < brow.best - 0.08 or BrowCut.slipped(view.state.brow, slits)) then
			brow.best = score
			if every("browslip", 8) then
				view:vocal("gasp", 0.6)
				hooks.toast("Slipped! The brow pencil fills hair back in.")
			end
		end
		brow.best = math.max(brow.best, score)
	end
	hooks.event("brow")
	return #cells, near
end

local function tooShort(ctx)
	if every("tooshort", 1) then
		Tools.popText(ctx.tip + Vector3.new(0, 0.5, 0), "TOO SHORT!", C(255, 90, 80))
		ctx.view:vocal("gasp", 0.7)
		ctx.view:express("wince", 0.8)
	end
end

Tools.guardHint = nil -- the level that fits the hair under the cursor (the HUD marks its card)

-- Levelled scissors go down to the level that was picked, right or wrong. Hair it takes too short is spared while other hair is under the
-- blades; right on top of it there is a warning first and then it goes, as with the others (State.overBite).
-- groups = CustomerView:hairSnip's; returns what is cut of them.
local function levelBite(ctx, groups, trim: number, level: number)
	local view = ctx.view
	local goals, low, high = view:_goals()
	if not goals then
		return groups
	end
	local fits, short, waits = {}, false, false
	for len, cells in groups do
		for _, c in cells do
			if Orders.lengthOff(len, low[c]) == -1 then
				short = true
				waits = waits or Orders.lengthOff(view.state.hair[c], low[c], high[c]) == 1 -- (nobody has cut it yet)
			else
				fits[len] = fits[len] or {}
				table.insert(fits[len], c)
			end
		end
	end
	if next(fits) then
		State.overBite(scis.over, os.clock(), true)
		return fits
	end
	local _, here = nil, nil -- the shortest that will do under the blades
	if ctx.hit.vertex then
		_, here = view:hairTargetAt(ctx.hit.vertex)
	end
	if not short or not here or Orders.lengthOff(level, here) ~= -1 then
		return fits
	end
	local what = State.overBite(scis.over, os.clock(), false)
	if what == "warn" and every("shortenough", 1) then
		play("ding", ctx.tip, 0.6, 0.6)
		Tools.popText(ctx.tip + Vector3.new(0, 0.5, 0), "TOO SHORT HERE!", C(255, 220, 120))
		view:express("surprised", 0.8)
		if every("guardhint", 20) then
			hooks.toast("Too short here! Use the blinking number.")
		end
	elseif what == "cut" and ctx.order and ctx.order.overcut and not (waits and Orders.asksGuard(ctx.order, ctx.guard)) then -- the short lengths come first: hair that waits for a longer one is spared
		tooShort(ctx)
		return view:hairSnip(ctx.tip, State.OVERCUT.radius, trim, level, nil, true)
	end
	return fits
end

-- A cut on somebody who wants none is said while it happens, not only on the receipt.
local function unasked(view): boolean
	if view:_goals() then
		return false
	end
	if every("unasked", 8) then
		hooks.toast("Oops! They did not ask for a haircut.")
		view:vocal("gasp", 0.6)
		view:express("wince", 0.8)
	end
	return true
end

-- The blade is off the brow: all slits in place earns a little reward (a happy face lifts the brows, so never mid-cut).
local function browLifted(view)
	brow.last, brow.rows = nil, {}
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
		Fx.burst("sparkle", at - Vector3.new(0, 0.8, 0), 20)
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
				Fx.burst("hair", ctx.tip, 1, tip.vel, hairColor(ctx))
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
		if s.blasts ~= (s.heard or 0) then -- FWOOMP: one press takes everything off the clothes
			s.heard = s.blasts
			play("air_blast", from, 1)
			Fx.burst("wind", from, 20, dir)
			Fx.burst("steam", from, 14, dir)
			Tools.popText(from + dir * 1.2 + Vector3.new(0, 0.5, 0), "FWOOOMP!", C(170, 235, 255))
			CameraRig.shake(0.5)
			CameraRig.punch(9)
			Hands.impulse(hand, -dir * 9)
			haptic("thud")
			if view then
				view.shed.wind = { dir = dir, power = 9, at = view.t }
				for heap, h in view.shed.heaps do
					if h.want then
						table.insert(loose, heap)
					end
				end
				windInFace(ctx, from, dir, WIND[id])
				if not cloth then
					view:express("knocked", 0.5, "surprised", 0.8)
				end
			end
		end
	elseif s.on > 0.05 then
		local big = id == "leafblower"
		loop("blower_loop", from, s.on * (if big then 0.7 else 0.25), if big then 0.6 + 0.4 * s.on else 1 + 0.6 * s.on)
		if big then
			hand.jitter = 0.03 * s.on
		end
		if ctx.using then
			if every("windfx", if big then 0.04 else 0.1) then
				Fx.burst("wind", from, if big then 3 else 1, dir)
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
-- goes as far as the drag does and no faster than STRIP_SPEED, and stays where it is when you let go. Held near the middle, the drag says
-- which end comes off.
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
	view:brace()
	local hold = if drawn then drawn:edge(strip.side) else glass * at
	if drawn and drawn:setness() < 1 then
		if every("damp", 2) then
			hooks.toast("Still damp! Wait until it is white and stiff.", "wait")
			play("squeeze", hold, 0.3, 1.5)
		end
		strip.x = at.X
		return hold
	end
	if s.side == 0 and math.abs(strip.x) < State.STRIP.halfWidth / 2 then
		if math.abs(at.X - strip.x) < 0.07 then
			return glass * at
		end
		strip.side = if at.X < strip.x then 1 else -1
		hold = if drawn then drawn:edge(strip.side) else hold
	elseif s.side ~= 0 then
		strip.side = s.side -- (a partner was first)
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
		Fx.burst("stars", hold, 18)
		Tools.popText(hold, "SHHHRIP!", C(255, 230, 90))
		hooks.event("tug")
	end
	return hold
end

-- The clay mask, the same way: from anywhere on it, along the pull, and it stays where it is when you let go. A yank tears it.
function Tools.tugMask(view, chair: number, ray: Ray?, dt: number): Vector3?
	if not view or peel.view ~= view then
		return nil
	end
	local state = view.state
	local glass = view:_world(view.iHead)
	local at
	if ray then
		local from, dir = glass:PointToObjectSpace(ray.Origin), glass:VectorToObjectSpace(ray.Direction)
		at = from + dir * ((-1.2 - from.Z) / (if math.abs(dir.Z) < 0.05 then 0.05 else dir.Z))
	end
	if peel.sheet then -- off, and dangling from the fingers
		local sheet = peel.sheet
		sheet:carry(at and glass * at)
		if at and not sheet.gone and not sheet.thrownAt then
			return sheet:edge()
		end
		peel.sheet = nil
		return nil
	end
	local set = view:maskSetFraction()
	if not at or state.mask == 0 or state.peeled or (peel.active and set < 1) then -- (a partner's fresh stroke is wet: let go until it dries)
		if peel.active then
			peel.active = false -- the flap stays lifted, take hold again to carry on
			if view.sheet then
				view.sheet:pull(nil)
			end
		end
		return nil
	end
	if not peel.active then
		if set < 1 or pinch.soft or squeeze.i or pick.active then
			return nil
		end
		local hit = view:raycast(ray.Origin, ray.Direction * 30)
		local flap = view.sheet and view.sheet.shown and glass:PointToObjectSpace(view.sheet:edge())
		local on = hit and FACE_TAGS[hit.tag] and not view:foodAt(hit.pos)
		peel.grab = if on then hit.pos else nil
		if not (on or flap and Vector2.new(at.X - flap.X, at.Y - flap.Y).Magnitude < 0.35) then
			return nil
		end
		peel.active, peel.last, peel.speed, peel.from, peel.base = true, at, 0, at, peel.progress
		play("mask_peel", glass * at, 0.4, 1.2)
	end
	view:holdStill()
	local step = (at - peel.last).Magnitude
	peel.last = at
	peel.speed += (step / math.max(dt, 1e-3) - peel.speed) * math.min(1, dt * 14)
	local speed = peel.speed
	view:peelTo(peel.progress, glass * at, peel.grab)
	local hold = if view.sheet then view.sheet:edge() else glass * at
	if speed > 9 then
		if every("tear", 0.5) then
			peel.tears += 1
			Tools.popText(hold, "RIIIP!", C(255, 110, 110))
			Fx.burst("goo", hold, 4, nil, C(185, 225, 180))
			play("mask_peel", hold, 0.7, 1.6)
			view:express("wince", 0.4)
		end
	else
		local before = peel.progress
		-- how far it is dragged, so a jiggle does not add up; the mask follows a quick hand at its own pace
		peel.progress = math.max(peel.progress, math.min(1, peel.base + (at - peel.from).Magnitude / 2.6, peel.progress + math.min(dt, 0.1) / PEEL_SECS))
		if math.floor(peel.progress * 24) > math.floor(before * 24) then
			haptic("tick")
			CameraRig.bob(0.003)
		end
	end
	loop("mask_spread", hold, math.clamp(speed / 6, 0.1, 0.8), 0.7 + speed * 0.04) -- sticky crackle
	if peel.progress >= 1 then
		local q, sheet = math.clamp(1 - 0.25 * peel.tears, 0.1, 1), view.sheet
		hooks.send(chair, { t = "peel", q = q })
		if q >= 0.95 then
			Tools.popText(hold, "ONE-PIECE PEEL!", C(255, 230, 90))
			Fx.burst("stars", hold, 26)
			CameraRig.shake(0.3)
		else
			Tools.popText(hold, if peel.tears > 0 then "torn..." else "peeled", C(185, 225, 180))
			play("mask_peel", hold, 0.9)
		end
		if not sheet then
			play("peel_long", hold, 0.9, 1)
			flySheet(view:headPosition() - view.cf.LookVector * 0.6, -view.cf.LookVector)
		end
		Hands.hitstop(30)
		haptic(if q >= 0.95 then "popPerfect" else "pop")
		peel.active, peel.progress, peel.tears, peel.sheet = false, 0, 0, sheet
		hooks.event("peel")
	end
	return hold
end

local WET = { secs = 25, radius = 1.25, trim = 1.4, sprays = 3 } -- sprays to fully damp; how long, wider and stronger scissors become
-- The gauge beside the hand while the hair is damp: what is left of it, draining (or filling up, spray by spray).
local function dampMeter(view)
	local left = ((view and view.hairWetUntil) or 0) - os.clock()
	if left > 0 then
		return { left / WET.secs, 0, 1, "damp" }
	elseif view and (view.hairSprays or 0) > 0 then
		return { view.hairSprays / WET.sprays, 0, 1, "damp" }
	end
	return nil
end

----------------------------------------------------------------------------------------------------
local SIP = { catch = 1.2, keep = 1.7 } -- studs from the mouth to the cursor's line: the face, and how far it may wander off once there
-- The cup finds the mouth by itself: the hit to use instead of the one under the cursor, or nil (too far off, or their back is turned).
-- It is on the mouth, not on the skin under the cursor, so it goes along as the head tips back to drink.
function Tools.sipHit(view, origin: Vector3, dir: Vector3, sipping: boolean?)
	local mouth, face = view:mouthPosition(), view:_world(view.iHead).LookVector
	local to, ahead = mouth - origin, dir.Unit
	if (to - ahead * math.max(0, to:Dot(ahead))).Magnitude > (if sipping then SIP.keep else SIP.catch) or face:Dot(to.Unit) > 0.35 then
		return nil
	end
	local hit = view:raycast(mouth + face * 2, face * -4)
	if hit then
		hit.pos, hit.normal, hit.tag, hit.dist = mouth, face, "mouth", to.Magnitude -- (not the tip of a big nose)
	end
	return hit
end

-- ctx = {hand, view, chair, order, hit, tip, using, pressed, guard, color, dt}; sipping = hit is Tools.sipHit's
function Tools.use(ctx)
	local hand, view, chair, dt = ctx.hand, ctx.view, ctx.chair, ctx.dt
	local entry = hand.held
	local id = entry and entry.id
	lending = id ~= nil and unlocked.lent == id
	local hit = ctx.hit
	local touching = view ~= nil and hit ~= nil and ctx.using and (ctx.tip - hit.pos).Magnitude < 0.45
	-- A sneeze winding up or kicking back moves the head under the blade. Never trace that as a stroke: while the wind-up lasts it
	-- cuts only where the player moves it (not resting).
	local reaction = view and view.reaction
	local sneeze = reaction and reaction.sneeze
	if reaction and ((sneeze and ctx.resting) or os.clock() < (reaction.settleUntil or 0)) and (State.CUT[id] or id == "trimmer") then
		touching = false
	end
	-- a press made while the hand was still on its way counts when the tip arrives (quick click-and-drag)
	if ctx.pressed then
		hand.pressAt = os.clock()
	end
	local landed = touching and not hand.wasTouching and os.clock() - (hand.pressAt or -10) < 1
	hand.wasTouching = touching
	local state = view and view.state
	local meter = nil -- {p, lo, hi, action} shown this frame
	hand.jitter = 0
	hand.brushing = false
	hand.using = ctx.using or hand.lent ~= nil -- ToolDefs.step moves the tool's parts by it
	local cutter = State.CUT[id]

	-- tip velocity (smoothed) drives strokes, scrubs, flicks and tears
	local raw = ctx.rawTip or ctx.tip
	if tip.last and dt > 0 then
		tip.vel = tip.vel:Lerp((raw - tip.last) / dt, math.min(1, dt * 14))
	end
	tip.last = raw
	local speed = tip.vel.Magnitude
	-- studs rubbed this frame by a brush this wide: setting it down counts too, a head that lolls under a resting hand does not
	local function rubbed(radius: number): number
		return (if landed then 1.5 * radius else 0) + (if speed > 0.4 and not ctx.resting then math.min(speed, 10) * dt else 0)
	end

	-- new customer: forget per-customer progress
	if view ~= peel.view then
		if peel.view then
			peel.view:peelTo(nil)
		end
		peel.view, peel.active, peel.progress, peel.tears, peel.sheet = view, false, 0, 0, nil
		brow.last, brow.best, brow.done, brow.rows = nil, 0, false, {}
		table.clear(brush.acc)
		brush.still, brush.dir, massage.acc = 0, nil, 0
		foam.dollops, cream.glowed, brush.cleanSaid, mk.done, mk.shapeOf, mk.astray, mk.smears = {}, false, nil, {}, nil, 0, 0
		rinse.frac, rinse.dry = 0, 0 -- no stale meter or splash penalty after a rewind or chair change
		coat.again, coat.foam = false, false
		cup.level, cup.drunk, cup.spill, cup.said = 1, 0, 0, false
	end
	if state and state.rinsed then
		rinse.frac = 0 -- a partner may have finished it
	end
	if brow.last and not (touching and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag])) then
		browLifted(view)
	end
	if tongue.stuck and (id ~= "suction" or tongue.stuck.view ~= view) then
		tongue.stuck.view:tongueTo(nil)
		tongue.stuck = nil
	end
	if view then
		view:setHairGuide(cutter ~= nil)
		view:setHairPick(if Orders.guarded(id) then ctx.guard else nil)
		local part = if id == "lipstick" then "lips" elseif id == "blush" or id == "shadow" then id else nil
		local want = part and orderedColor(ctx, part) or nil
		view:setMakeupGuide(if want then part else nil, want)
		view:setBrowGuide(id == "trimmer")
		view:setDotGuide(id == "cream" or id == "extractor" or id == "maskbrush")
		if ((want and part == "shadow") or (id == "trimmer" and BrowCut.slitsOf(view.order))) and view:takeOffGlasses() then
			Tools.popText(view:headPosition() + Vector3.new(0, 0.9, 0), "GLASSES OFF!", C(255, 230, 90))
			hooks.toast(if id == "trimmer" then "Glasses off! Now slit the red part of the brow." else "Glasses off! Now paint the striped lids.")
		end
	end
	Tools.guardHint = nil
	if view and hit and (hit.tag == "scalp" or hit.tag == "hair") and Orders.guarded(id) then
		local target, low, high = view:hairTargetAt(hit.vertex)
		if target and target < 1 then -- (1: left as it came)
			local fits = Orders.lengthOff(Config.GUARDS[ctx.guard] or 0, low, high) == 0 -- in a blend the one in hand often does too
			Tools.guardHint = if fits then ctx.guard else Orders.nearestGuard(target)
		end
	end

	if id == "trimmer" then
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
				hooks.toast("The pencil fills gaps: rub where hair is missing.")
			end
		end
	elseif cutter then
		-- the jaws snap by themselves for as long as you hold (ToolDefs); every time they meet is one bite
		local jaws = ToolDefs.state(entry.model)
		if jaws.bites ~= (jaws.heard or 0) then
			jaws.heard = jaws.bites
			local now, wet = os.clock(), view ~= nil and (view.hairWetUntil or 0) > os.clock()
			local n = 0
			if touching and state and (hit.tag == "scalp" or hit.tag == "neck" or hit.tag == "hair") then
				local trim = cutter.trim * (if wet then WET.trim else 1)
				local radius = cutter.radius * (if wet then WET.radius else 1)
				local level = if Orders.guarded(id) then Config.GUARDS[ctx.guard] or 0.4 else nil
				local groups = view:hairSnip(ctx.tip, radius, trim, level or 0.25, nil, level ~= nil)
				for len, cells in if level then levelBite(ctx, groups, trim, level) else groups do
					if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, cells) then
						n += #cells
					end
				end
				local O = State.OVERCUT
				local more = if n == 0 and not level and ctx.order and ctx.order.overcut then view:hairSnip(ctx.tip, O.radius, O.step, 0, O.depth) else {}
				if not level and (n > 0 or next(more)) then
					local what = State.overBite(scis.over, now, n > 0)
					if what == "warn" and every("shortenough", 1) then -- all of it is short enough: said while there is still time to move on
						play("ding", ctx.tip, 0.6, 0.6)
						Tools.popText(ctx.tip + Vector3.new(0, 0.5, 0), "SHORT ENOUGH!", C(255, 220, 120))
						view:express("surprised", 0.8)
						if every("overcuthint", 45) then
							hooks.toast("That spot is done! Move on.")
						end
					elseif what == "cut" then
						for len, list in more do
							if cellsOp(view, chair, "cut:" .. len, { t = "cut", len = len }, list) then
								n += #list
							end
						end
						tooShort(ctx)
					end
				end
				if n > 0 then
					Fx.burst("hair", ctx.tip, math.min(5, n), nil, hairColor(ctx))
					if wet then
						Fx.burst("water", ctx.tip, 4) -- every bite of damp hair splashes
					end
					hooks.event("cut")
					if id == "safetyscissors" then
						view:push(hit.pos, hit.normal * 1.6) -- blunt: they pull before they cut
					end
				end
			elseif touching and (hit.tag == "ear" or FACE_TAGS[hit.tag]) then
				local near
				n, near = browStroke(ctx, 0)
				if n == 0 and not near then
					mistake(view, chair, "nick", "Snip snip... that was skin!")
				end
			end
			if n > 0 then
				scis.combo = if now - scis.t < 0.6 then scis.combo + 1 else 1 -- keep moving and every bite lands: the pitch climbs
				scis.t = now
				haptic("tick")
				Hands.hitstop(16)
				CameraRig.bob(0.006)
				if (hit.tag == "ear" or FACE_TAGS[hit.tag] or not unasked(view)) and scis.combo % 10 == 0 then
					Tools.popText(ctx.tip + Vector3.new(0, 0.4, 0), "RHYTHM x" .. scis.combo, C(255, 220, 120))
				end
			end
			play("scissors", ctx.tip, if n > 0 then 0.75 else 0.4,
				(if id == "safetyscissors" then 1.25 else 1) * SEMI ^ (math.min(scis.combo, 16) // 2))
		end
	elseif State.SWEEP[id] then
		sweepWith(ctx, speed)
	elseif id == "spray" then
		if ctx.pressed then
			local tipCF = Hands.toolCFrame(hand)
			Fx.burst("water", ctx.tip, 14, tipCF.LookVector)
			play("spray", ctx.tip, 0.8)
			hand.squeeze = 1
			haptic("soft")
			CameraRig.bob(0.01)
			if view and hit and EYE_TAGS[hit.tag] then
				mistake(view, chair, "splash", "Right in the eyes!")
			elseif view and hit and (hit.tag == "scalp" or hit.tag == "neck" or hit.tag == "hair") then
				local now = os.clock()
				local alreadyWet = (view.hairWetUntil or 0) > now
				local sprays = if alreadyWet then WET.sprays else (view.hairSprays or 0) + 1
				if sprays < WET.sprays then
					view.hairSprays = sprays
					local more = WET.sprays - sprays
					Tools.popText(ctx.tip + Vector3.new(0, 0.7, 0), if more == 1 then "1 MORE SPRAY!" else more .. " MORE SPRAYS!", C(150, 220, 255))
					if every("wethint", 30) then
						hooks.toast(if more == 1 then "Spray once more!" else "Spray " .. more .. " more times!")
					end
				else
					view.hairSprays = 0
					if not alreadyWet and every("wethint", 30) then
						hooks.toast("Damp hair: scissors take off more for a while.")
					end
					if every("wetpop", 1.5) then
						Tools.popText(ctx.tip + Vector3.new(0, 0.7, 0), "DAMP! SCISSORS +40%", C(110, 200, 255))
					end
					view.hairWetUntil = now + WET.secs
					hooks.event("spray")
				end
			elseif view and hit and FACE_TAGS[hit.tag] then
				view:soak(0.6)
				view:express("surprised", 0.6)
				view:vocal("gasp", 0.5)
			end
		else
			hand.squeeze = math.max(0, (hand.squeeze or 0) - dt * 8)
		end
		meter = dampMeter(view)
	elseif id == "towel" then
		-- hot towel: waving it about cools it; press it still on the face inside the green band
		towel.temp = math.max(0, towel.temp - dt * (0.03 + math.min(speed, 20) * 0.018))
		meter = { towel.temp, 0.45, 0.7, "towel" }
		if towel.temp > 0.3 and every("steam", 0.15) then
			Fx.burst("steam", ctx.tip + Vector3.new(0, 0.15, 0), math.ceil(towel.temp * 3))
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
				if towel.press > 1 and not state.steamed then
					hooks.send(chair, { t = "towel" })
					Fx.burst("steam", hit.pos, 20)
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
			coat.foam = coat.foam or state.rinsed -- (as coat.again below)
			local lather, was = { t = "paint", layer = "wash", again = coat.foam or nil }, state.wash
			if ctx.pressed or landed or (not near and every("autopump", 0.4)) then
				rubOp(view, chair, "paint:wash", lather, 0.02)
				table.insert(foam.dollops, { p = here, budget = 0.36 }) -- a third of a faceful
				if #foam.dollops > 6 then
					table.remove(foam.dollops, 1)
				end
				play("spray", ctx.tip, 0.5, 0.6)
				Fx.burst("foam", ctx.tip, 12)
				entry.parts.bubble.Size = Vector3.one * 0.24
				haptic("soft")
			else
				local d = near
				if d and speed > 0.5 then
					local amt = math.min(rubbed(0.34) / RUB.wash, d.budget)
					if rubOp(view, chair, "paint:wash", lather, amt) then
						d.budget -= amt
						hooks.event("wash")
						if every("foamtick", 0.33) then
							haptic("tick")
						end
					end
					if every("foambub", 0.06) then
						Fx.burst("foam", ctx.tip, 1 + math.floor(math.min(speed, 12) / 4))
					end
				end
				local lv = math.clamp(speed / 6, 0, 1)
				loop("foam_loop", ctx.tip, 0.15 + 0.75 * lv, 0.95 + 0.1 * lv)
			end
			if rinse.frac > 0 and state.wash > was then -- fresh soap on a half rinsed face
				rinse.frac *= was / state.wash
				view:rinseTo(rinse.frac / 0.85)
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Foam in the eye! Blink blink!", "splash")
		end
		local b = entry.parts.bubble
		if b and b.Size.X > 0.16 then
			b.Size = Vector3.one * math.max(0.16, b.Size.X - dt * 0.4)
		end
	elseif id == "rinse" then
		-- sweep the stream across the foam: it thins out all over
		if ctx.using then
			local tipCF = Hands.toolCFrame(hand)
			Fx.burst("water", ctx.tip, 3, tipCF.LookVector)
			local onSkin = view and hit and (FACE_TAGS[hit.tag] or EYE_TAGS[hit.tag])
			loop("rinse_loop", ctx.tip, 0.8, if onSkin then 0.97 else 1.03)
			if onSkin and state then
				if state.wash > 0 and not state.rinsed then
					rinse.frac += math.max(rubbed(0.35), 1.2 * dt) / RUB.rinse -- a stream held still gets there too, slower
					view:rinseTo(math.min(1, rinse.frac / 0.85))
					meter = { rinse.frac, 0.85, 1, "rinse" }
					rinse.dry = 0
					if rinse.frac >= 0.85 then
						hooks.send(chair, { t = "rinse" })
						rinse.frac = 0
						Tools.popText(hit.pos + hit.normal * 0.4, "SQUEAKY CLEAN!", C(140, 210, 255))
						Fx.burst("sparkle", hit.pos, 12)
						view:vocal("happy")
						haptic("pop")
						hooks.event("rinse")
					end
				else
					rinse.dry += dt
					if rinse.dry > 2.5 then
						rinse.dry = 0
						hooks.toast(if state.wash * 100 < Orders.DONE then "Put on more soap first!" else "All clean!")
					end
				end
				if every("rinsewet", 0.2) then
					view:soak(0.7)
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
							spot.mask += math.min(dt, 0.1) / PEEL_SECS -- how far, 0..1
							hand.jitter = 0.02 + 0.05 * spot.mask
							view:peelTo(0.6 * math.min(1, spot.mask), ctx.tip, hit.pos)
							if spot.mask >= 1 then
								spot.mask = 0
								local sheet = view.sheet
								hooks.send(chair, { t = "peel", q = 1 })
								Tools.popText(ctx.tip + hit.normal * 0.5, "SHLOOORP!", C(185, 225, 180))
								if not sheet then
									play("peel_long", ctx.tip, 0.9, 1.4)
									flySheet(view:headPosition() - view.cf.LookVector * 0.6, -view.cf.LookVector)
								end
								CameraRig.shake(0.3)
								haptic("pop")
								hooks.event("peel")
							end
						elseif every("wetmask", 3) then
							hooks.toast("Still wet! Wait until the mask goes pale and matte.", "wait")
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
						view:push(hit.pos, hit.normal * (if ctx.resting then 0.3 else 1.5))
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
				if (busy or pouring) and not ctx.resting then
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
			local amt = rubbed(0.32) / RUB.mask
			if state.peeled and not State.mayRecoat(state) then
				amt = 0
				if every("maskdone", 6) then
					hooks.toast("One mask did it: there is nothing left to pull.")
				end
			elseif state.peeled then
				coat.again = true -- on every op from now on: whichever the server gets first starts the new coat
			end
			if rubOp(view, chair, "paint:mask", { t = "paint", layer = "mask", again = coat.again or nil }, amt) then
				hooks.event("mask")
				if every("masktick", 0.33) then
					haptic("tick")
				end
			end
			loop("mask_spread", ctx.tip, math.clamp(speed / 6, 0, 0.8), 0.85 + 0.1 * math.clamp(speed / 6, 0, 1))
			if not state.peeled and state.mask == 1 and every("maskset", 20) then
				hooks.toast("Wait until it turns pale, then peel slowly.", "wait")
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Eyes closed, please!")
		end
	elseif id == "cream" then
		-- rub it in until the whole face melts and glows; the dollop on the fingers fades with it
		local left = 1
		if view and state and ordered(ctx.order, "moisturize") then
			view:wantCream(1 - state.cream)
		end
		if touching and state and FACE_TAGS[hit.tag] then
			if speed > 0.4 and not ctx.resting then
				-- (an unhurried stroke moves ~1.4 studs/s)
				if rubOp(view, chair, "paint:cream", { t = "paint", layer = "cream" }, dt * (2.4 + math.min(speed, 10)) / RUB.cream) then
					hooks.event("cream")
					if every("creamglint", 0.2) then
						Fx.burst("sparkle", ctx.tip, 1)
						haptic("tick")
					end
				end
			end
			left = 1 - state.cream
			-- rubbed in, it lifts what sticks in the skin
			if speed > 0.4 and not lending then
				clearSkin(ctx, dt)
			end
			loop("cream_rub", ctx.tip, math.clamp(speed / 6, 0, 0.7), 0.8 + 0.1 * math.clamp(speed / 6, 0, 1))
			if not cream.glowed and every("glowcheck", 0.5) and state.cream == 1 then
				cream.glowed = true
				Tools.popText(view:headPosition() + Vector3.new(0, 0.9, 0), "GLOW UP!", C(255, 240, 160))
				Fx.burst("sparkle", view:headPosition(), 26)
				Sfx.play("ding", view:headPosition(), 0.7, combo("zone"))
				view:express("happy", 1.5)
			end
		elseif touching and EYE_TAGS[hit.tag] then
			eyePoke(view, chair, dt, "Eyes closed, please!")
		end
		cream.shown = math.min(left, (cream.shown or 1) + dt * 4) -- goes with the rubbing, comes back softly
		for _, p in hand.heldModel:GetChildren() do
			if p.Name == "body" then
				p.Transparency = 1 - (1 - ToolDefs.CREAM_CLEAR) * cream.shown
			end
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
								brush.acc[n] = (brush.acc[n] or 0) + dt * (0.25 + math.min(speed, 6) * 0.1) + (if scrub then 0.05 else 0)
							end
							if scrub and every("brushfoam", 0.15) then
								Fx.burst("foam", ctx.tip, 3)
								hooks.event("brush")
							end
							brush.dir = dir
						end
						loop("brush_teeth", ctx.tip, math.clamp(speed / 6, 0, 0.9), 0.95 + 0.1 * math.clamp(speed / 6, 0, 1))
						hand.jitter = 0.015
						if state.food == tooth and every("spinachhint", 5) then
							hooks.toast("Pull the spinach out of their teeth with an empty hand!")
						end
						-- bling: hold the brush still on a sparkling tooth
						if (state.teeth[tooth] or 1) <= 0 and speed < 0.8 and not state.gems[tooth] and not lending then
							brush.still += dt
							if brush.still > 0.8 then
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
						hooks.toast(if state.food then "Pull the spinach out of their teeth with an empty hand!" elseif lending then "Sparkling!" else "Sparkling! (Hold the brush still on a clean tooth for some bling...)")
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
				local radius = if id == "blush" then 0.25 elseif id == "shadow" then (if hit.tag == "lid" or EYE_TAGS[hit.tag] then 0.42 else 0.2) else 0.13
				if not mk.shapeOf then
					mk.shapeOf = {}
					for shape in State.MAKEUP do
						for _, c in state.zones[shape] do
							mk.shapeOf[c] = shape
						end
					end
				end
				-- a stroke that touches a shape of this kind colours all of it in; one wholly outside leaves nothing but a cross face
				local under, shape, amt = view:faceCells(ctx.tip, radius), nil, rubbed(radius) / RUB[kind]
				for _, c in under do
					shape = shape or (if table.find(State.SHAPES[kind], mk.shapeOf[c]) then mk.shapeOf[c] else nil)
				end
				if shape and rubOp(view, chair, "makeup:" .. shape .. ":" .. color, { t = "makeup", kind = shape, color = color }, amt) then
					hooks.event("makeup")
					local asked = orderedColor(ctx, kind)
					if asked and asked ~= color and every("shade", 4) then
						hooks.toast("Wrong color! Match the ticket.")
					end

					if id ~= "lipstick" then
						if every("mkpowder", 0.2) then
							play("powder", ctx.tip, 0.4)
						end
						if every("mksparkle", 0.07) then
							Fx.burst("sparkle", ctx.tip, 1)
						end
					end
				-- (a big nose hangs over the lips: brushing past its tip is not a smear)
				elseif not shape and #under > 3 and amt > 0 and not (kind == "lips" and hit.tag == "nose") then
					if every("spill" .. kind, 3) then
						hooks.toast(if id == "blush" then "Blush goes on the cheeks!" else "Outside the lines!")
						view:express("annoyed", 0.6)
					end
					mk.astray += amt * RUB[kind]
					if mk.astray > 0.5 and mk.smears < 3 and not lending and every("smear", 4) then -- a real stroke, and three at most: it must not drain the score
						mk.astray, mk.smears = 0, mk.smears + 1
						hooks.send(chair, { t = "mistake", kind = "smear" })
					end
				end
				if id == "lipstick" then
					loop("lipstick", ctx.tip, math.clamp(speed / 6, 0, 0.7), 0.95 + 0.1 * math.clamp(speed / 6, 0, 1))
				end
			end
		end
		-- zone complete in the ordered colour: a little reward, once per zone
		local want = orderedColor(ctx, kind)
		if view and state and want and not mk.done[kind] and every("mkdone", 0.5) then
			if not next(Orders.makeupLeft(state, kind, want)) then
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
		-- just hold: the cup tips as far as they can gulp and no further, so it only spills away from the mouth. What is spilled
		-- is not missing from the cup: a miss only pauses the drink
		local water = entry.parts.water
		ToolDefs.state(entry.model).level = cup.level
		if view then
			view.drink = cup -- DrinkGauge shows it
		end
		local threshold = 0.18 + (1 - cup.level) * 0.55 -- where the water reaches the rim
		local GULP = 0.36 -- a second
		cup.tilt = math.clamp(cup.tilt + (if ctx.using then dt * 1.2 else -dt * 1.4), 0, threshold + GULP / 2.4)
		hand.toolGrip = DEFS.cup.grip * CFrame.Angles(-cup.tilt * 1.7, 0, 0)
		if water then
			water.Transparency = if cup.level > 0.02 then 0.2 else 1
		end
		if cup.level > 0.01 then
			local flow = math.max(0, cup.tilt - threshold) * 2.4
			if flow > 0 then
				local poured = 2 * flow * dt -- a cup is gone in a second and a half
				if view and ctx.sipping then
					local mouth = view:mouthPosition()
					cup.level = math.max(0, cup.level - poured)
					cup.drunk = 1 - cup.level
					cup.sipAt, cup.missAt = os.clock(), nil
					view:holdStill()
					view:express("drink", 0.4)
					view.cupAt = entry.model:GetPivot().Position -- their hand comes up to help
					if every("gulp", 0.9) then
						play("gulp", mouth, 0.45)
						haptic("soft")
					end
					loop("rinse_loop", mouth, 0.25, 1.25)
					if every("pour", 0.05) then
						local rim = ctx.tip + Vector3.new(0, 0.12, 0)
						Fx.burst("pour", rim, 2, mouth - rim)
					end
					if every("slosh", 0.2) then
						view:slosh(7) -- more than they can swallow
					end
				else
					cup.spill += poured
					cup.missAt, cup.sipAt = os.clock(), nil
					if every("pour", 0.05) then -- (one a frame left no room for the splutter: Quality's fx.sprites)
						Fx.burst("water", ctx.tip, 3, Hands.toolCFrame(hand).LookVector)
					end
					loop("rinse_loop", ctx.tip, 0.25, 1.25)
					if view and hit and FACE_TAGS[hit.tag] and every("pourwet", 0.2) then
						view:soak(0.8)
						view:express("surprised", 0.4)
					end
					if view and hit and every("splutter", 2) then -- (hit: it lands on them, not on the floor)
						Fx.burst("spray", view:mouthPosition(), 14, view.cf.LookVector)
						view:slosh(8)
						play("spill_splash", hit.pos, 0.6)
						view:vocal("gasp", 0.6)
						view:express("surprised", 0.6)
					end
				end
			end
			if cup.spill > 0.3 and view and every("spilled", 4) then
				cup.spill = 0
				hooks.toast("Splash! Hold the cup at their mouth.")
			end
			if cup.level <= 0.01 and not cup.said then
				cup.said = true
				if state and not state.watered then
					hooks.send(chair, { t = "water" })
					hooks.event("water")
					hooks.toast("Ahh, refreshing!")
					haptic("thud")
				end
				hooks.event("cupdone") -- the cup goes back by itself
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
		and not view:pimpleAt(hit.pos, 0.22) and not (state.mask > 0 and not state.peeled) and not view:foodAt(hit.pos)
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
		local leaf = view:foodPosition()
		if nearMouth and every("handopen", 0.5) and (state.food or pick.active) then
			view:express("bite", 0.8) -- teeth bared and still: a jaw that dropped took the leaf from under the finger
		end
		local pimple = if hit and hit.tag ~= "scalp" then view:pimpleAt(hit.pos, 0.22) else nil

		if leaf and (pick.active or (ctx.using and (ctx.tip - leaf).Magnitude < 0.45)) then
			-- pinch the spinach and pull: it stretches like a noodle, then lets go
			pose = "pinch"
			hand.squeeze = 0.8
			if ctx.using then
				if not pick.active then
					pick.active, pick.start = true, ctx.tip
				end
				view:express("bite", 0.4)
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
					Fx.burst("goo", ctx.tip, 3, nil, C(90, 200, 90))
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
			-- two-finger squeeze: just hold. The needle stops in the green, and time there ripens the head (less once steamed).
			local i = squeeze.i or pimple
			if squeeze.i ~= i then
				squeeze.i, squeeze.p, squeeze.core = i, 0, 0
				squeeze.center = 0.5 + ((i * 37) % 10) / 40 -- each pimple wants its own pressure
				squeeze.width = if state.steamed then 0.19 else 0.14
			end
			local on = hit and view:pimpleAt(hit.pos, 0.5) == i -- the hand is still on it: taken away, the bar falls
			if on then
				squeeze.pos, squeeze.n = hit.pos, hit.normal
			end
			pose = "pinch"
			local lo, hi = squeeze.center - squeeze.width, squeeze.center + squeeze.width
			local ripe = squeeze.p >= lo and squeeze.p <= hi -- in the green everything slows down, so a person can ride it
			if ctx.using and on then
				squeeze.p = math.min(squeeze.center, squeeze.p + dt * (if ripe then 0.3 else 0.7) * (1 + 0.2 * math.sin(os.clock() * 9)))
				squeeze.lastHold = os.clock()
			else
				squeeze.p = math.max(0, squeeze.p - dt * (if ripe and on then 0.45 else 1.5))
			end
			if on and squeeze.p >= lo and squeeze.p <= hi then
				squeeze.core += dt
				if every("ripen", 0.3) then
					play("squeeze", squeeze.pos, 0.35, 0.6 + squeeze.core * 0.5)
				end
			end
			meter = { squeeze.p, lo, hi, "pop" }
			view:setSqueeze(i, 0.4 * squeeze.p + squeeze.core)
			hand.squeeze = squeeze.p
			hand.jitter = squeeze.p * 0.02
			if ctx.using and on and every("squeeze", 0.16) then
				play("squeeze", squeeze.pos, 0.2 + 0.4 * squeeze.p, 0.8 + squeeze.p * 0.6)
				haptic("tick")
			end
			local pos, n = squeeze.pos or ctx.tip, squeeze.n or Vector3.yAxis
			if squeeze.core >= (if state.steamed then 0.4 else 0.6) then
				squeeze.i = nil
				view:setSqueeze(i, 0)
				hooks.send(chair, { t = "pop", i = i, q = 1 })
				play("pop", pos, 1, 1.8 * combo("pop"))
				play("squeeze", pos, 0.35, 0.6)
				Fx.burst("sparkle", pos, 5)
				Tools.popText(pos + n * 0.4 + Vector3.new(0, 1, 0), "PERFECT POP!", C(255, 250, 180))
				CameraRig.shake(0.45)
				CameraRig.punch(9)
				lensSplat()
				Fx.burst("stars", view:headPosition() + Vector3.new(0, 1.3, 0), 10) -- over the head: glare on the face hid the pop
				task.delay(0.18, Sfx.play, "ding", pos, 0.5, combo("zone"))
				hooks.event("pop")
			elseif os.clock() - squeeze.lastHold > 0.8 then
				squeeze.i = nil -- wandered off: start again later
				view:setSqueeze(i, 0)
			end
		elseif hit and ctx.using and state.mask > 0 and not state.peeled and FACE_TAGS[hit.tag] then
			pose = "pinch" -- (once it has set, Tools.tugMask has the hand)
			if view:maskSetFraction() < 1 and every("wetmask", 2) then
				hooks.toast("Still wet! Wait until the mask goes pale and matte.", "wait")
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
					-- A finger can brush the cheek on the way off a popped spot.
					-- Keep optional rubs, but coach only a requested massage.
					for _, service in ctx.order and ctx.order.services or {} do
						if service.kind == "massage" and every("tooFast", 4) then
							hooks.toast("Slower... big, gentle circles.")
							break
						end
					end
				else
					local before = state.massage
					if before < 1 then
						hooks.send(chair, { t = "massage", amt = math.min(massage.acc / (2 * math.pi) * 0.4, 0.1) }) -- server caps at 0.1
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
		pose = hand.wish or "pinch"
		meter = if peel.active then { math.min(peel.speed / 12, 1), 0, 0.75, "peel" } else nil
	end
	if os.clock() < (hand.swingUntil or 0) and not hand.brushing then
		pose = "swat"
	end
	if pinch.soft then
		pose = "pinch"
	end
	hand.pose = pose
	stepLoops(dt)
	Tools.meter(meter)
end

-- Is there a spot under the cursor that this hand can pop or pluck right now? (The aim ring turns green.)
function Tools.ready(hand, view, hit): boolean
	if not (view and view.state and hit) or hit.tag == "scalp" or (view.state.mask > 0 and not view.state.peeled) then
		return false
	end
	local id = hand.held and hand.held.id
	if not id then
		return view:pimpleAt(hit.pos, 0.22) ~= nil
	end
	local T = State.SKIN[id]
	if not T then
		return false
	end
	return view:blackheadAt(hit.pos, T.radius + BLACKHEAD_GRACE) ~= nil
		or (unlocked.pimples and view:pimpleAt(hit.pos, T.radius + 0.06) ~= nil)
		or (view.pores ~= nil and view.pores.top > 0 and view.pores:near(hit.pos, T.radius, true) > 0)
end

local meterShown = false
function Tools.meter(m)
	if m then
		hooks.meter(m[1], m[2], m[3], m[4])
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
	for _, n in { "clipper_loop", "suction_loop", "blower_loop", "rinse_loop", "foam_loop" } do
		Sfx.loop(n, false)
	end
	Tools.meter(nil)
end

----------------------------------------------------------------------------------------------------
-- A stroke has already hit the mesh when HandInput reports a strike. The spring's
-- trailing fingers can still nudge the customer, but never decide slap intent.
local HEAD_R = 1.05

-- Ops carry head-local points: the customer's spun seat frame (CustomerView.cf when available).
local function seatFrame(view, chair)
	return view.cf or (Config.CHAIRS[chair] * CFrame.Angles(0, view.state.spin or 0, 0))
end

-- points = {Vector3}; returns true if touching the head
function Tools.contact(hand, view, chair, points, steady, active, strike, resting)
	if not view then
		return false
	end
	local c = view:headPosition()
	-- a sneeze throws the head about: a finger rushing to the nose is no slap (wind-up, kick and spring back)
	local reaction = view.reaction
	local sneezing = reaction and (reaction.sneeze or os.clock() < (reaction.settleUntil or 0))
	if strike and active and not (sneezing or hand.held or hand.grip or hand.brushing or hand.sign or pinch.soft) then
		local seat = seatFrame(view, chair)
		local p, n = strike.hit.pos, strike.hit.normal
		local speed = math.min(strike.v.Magnitude, 60)
		local v = seat:VectorToObjectSpace(strike.v.Unit * speed)
		hooks.send(chair, { t = "slap", at = seat:PointToObjectSpace(p), v = v })
		Fx.burst("slap", p, nil, n)
		Fx.burst("dazed", c + Vector3.new(0, 0.9, 0))
		play("slap", p, 1, 0.9 + 0.2 * math.clamp((speed - 20) / 30, 0, 1))
		task.delay(0.08, Sfx.play, "boing", p, 0.9, 0.9 + math.random() * 0.3)
		Tools.popText(p + n * 0.5, "SLAP!", C(255, 90, 90))
		CameraRig.shake(0.6)
		CameraRig.punch(10)
		Hands.impulse(hand, n * speed * 0.6)
		local cost = Orders.slapCost(math.max(1, view.state.slaps), view.order.tutorial)
		hooks.toast("SLAP! The customer will remember that..." .. (if cost > 0 then string.format(" (-%d%%)", cost) else "")) -- (of the score, not of the pay)
		hooks.event("slap")
		return true
	end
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
				view.soft:touch(p, r, if resting then Vector3.zero else hand.vel, if hand.pose == "massage_knead" then 1 else 0.2)
			end
			if vIn > 2 and not resting then
				-- a tool rests on the skin, however quick the stroke, and fingers rub it: neither shoves the head about
				local k = if hand.held then 0.05 elseif steady then 0.15 else 0.3
				local push = hand.vel * 0.25 * k - n * (HEAD_R - dist) * 6 * k
				view:push(p, push)
				if every("bump", 0.15) then
					local seat = seatFrame(view, chair)
					hooks.sendOnly(chair, { t = "bump", at = seat:PointToObjectSpace(p), v = seat:VectorToObjectSpace(push) })
					if vIn > 8 and not hand.held and every("boing", 0.4) then
						Sfx.play("boing", p, 0.6, 1.2)
					end
				end
			end
		end
	end
	return touching
end

return Tools
