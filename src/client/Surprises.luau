-- Surprises, client side: runs whichever one the server starts (server/Surprises; the rules: Shared.Surprises; the contract:
-- design/SURPRISES.md). Tells the server when these hands are free, builds the props beforehand, predicts this player's own moves,
-- shows the lesson, and clears everything away however it ends. What each one looks like is client/surprises/<Name>.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local Rules = require(Shared:WaitForChild("Surprises"))
local Swing = require(Shared:WaitForChild("Swing"))
local Client = script.Parent
local HUD = require(Client:WaitForChild("HUD"))
local Input = require(Client:WaitForChild("Input"))
local Lobby = require(Client:WaitForChild("Lobby"))
local MeshBuilder = require(Client:WaitForChild("MeshBuilder"))
local Quality = require(Client:WaitForChild("Quality"))
local Sfx = require(Client:WaitForChild("Sfx"))
local ToolModels = require(Client:WaitForChild("ToolModels"))
local Tools = require(Client:WaitForChild("Tools"))

local Surprises = {}

local GREEN = Color3.fromRGB(120, 220, 140)
local REPORT = 0.3 -- seconds between two words about our hands
local SWEEP = 1.2 -- screen heights a second: a held sweep that fast is a smack (as client/HandInput has it for a slap)
local NEAR = 1.25 -- of its size: how close a swing must come
local HOLD = 0.2 -- seconds a hand stays where a surprise had it, however short the press
local SPENT = 0.5 -- seconds after a smack in which the same swing slaps nobody

local hooks -- {infos, view = function(chair): once they sit, coming = the same, also on their way in, send = function(chair, op), sendOnly = function(chair, op, visit)}
local runs = {} -- [chair] = the one going on there: what its module gets as ctx
local due = {} -- [chair] = {visit, id, ready?, said?, saidAt}
local grab -- {at, pose, till, asked}: where a surprise had the hand last. It keeps it for the rest of that press, also once it is over
local stroke, pointer, speed, spentUntil = {}, nil, 0, 0 -- the swing under way (Surprises.smack)
local props = {} -- [name of a mesh] = the frozen part every prop is a copy of, false = this device has no room for it

function Surprises.init(h)
	hooks = h
end

----------------------------------------------------------------------------------------------------
-- Props

-- name = a mesh of Shared.meshes, or "Mesh:tag" for the piece of it with that tag. Yields the first time. Frozen meshes only: they
-- hold none of the memory that customers are built from.
local function template(name: string): MeshPart?
	if props[name] ~= nil then
		return props[name] or nil
	end
	local ok, made = pcall(function()
		local mesh, tag = table.unpack(string.split(name, ":"))
		local data = MeshData.decode(table.clone(require(Shared:WaitForChild("meshes"):WaitForChild(mesh))), Quality.yieldSlice)
		local tris = if tag then {} else nil
		for _, t in if tag then data.tris else {} do
			if data.tags[t[1]] == tag then
				table.insert(tris, t)
			end
		end
		return MeshBuilder.build(data, { name = tag or mesh, tris = tris, rigid = true, static = true })
	end)
	if ok and made and made.mesh then -- could not be frozen
		made.part:Destroy()
		made.mesh:Destroy()
		made = nil
	end
	if not (ok and made) then
		warn("[Surprises]", name, made)
		props[name] = false
		return nil
	end
	made.part.CanQuery, made.part.CanTouch = false, false
	props[name] = made.part
	return made.part
end

Surprises.prop = template -- for whoever else holds one (client/Callers, client/Sandwich, client/NapStage); copy it

local function build(d)
	for _, name in Rules.BY_ID[d.id].props do
		if not template(name) then
			return -- never ready: the server gives this customer none
		end
	end
	for _, id in Rules.BY_ID[d.id].lends or {} do
		ToolModels.build(id):Destroy() -- (yields the first time; from then on it is there at once)
	end
	d.ready = true
end

----------------------------------------------------------------------------------------------------
-- What a module is given (ctx): visit, id, def, seed, cell, state, t, chair, view, folder, over, and these.

local Ctx = {}
Ctx.__index = Ctx

-- A place in the head's own space (as Shared.meshes.HeadData has it) -> the world, now.
function Ctx:place(p: Vector3): Vector3
	return self.view:_world(self.view.iHead) * p
end

-- A patch of scalp (state.hair[cell]): there, looking straight out of the head. lift = that far off the skin.
function Ctx:spot(cell: number, lift: number?): CFrame
	local view = self.view
	local v = view.state.scalp[cell] or view.state.scalp[1]
	local head = view:_world(view.iHead)
	local out = head:VectorToWorldSpace(view.decoded.normals[v]).Unit
	return CFrame.lookAlong(head * view.decoded.positions[v] + out * (lift or 0), out, if math.abs(out.Y) > 0.9 then head.LookVector else Vector3.yAxis)
end

function Ctx:prop(name: string): MeshPart?
	local from = props[name]
	if not from then
		return nil
	end
	local part = from:Clone()
	part.Parent = self.folder
	return part
end

-- False: not now, or not allowed by its own rules.
function Ctx:act(a): boolean
	local clean, now = Rules.clean(a), os.clock()
	if self.over or not clean or Lobby.watch or now - (self.actedAt or -10) < self.def.every or not self.def.act(self.state, clean, self.t) then
		return false
	end
	self.actedAt = now
	hooks.sendOnly(self.chair, { t = "surprise", k = "act", a = clean }, self.visit)
	Surprises.call(self, "onAct", clean, true)
	return true
end

-- Work on the customer, as a tool would do it: the server checks and scores it like any other. (It comes back as a stroke, too.)
function Ctx:send(op)
	hooks.send(self.chair, op)
end

-- One of the module's functions. If it breaks, that surprise is put away here and runs out on the server.
function Surprises.call(run, name: string, ...)
	local it = run.it
	local f = it and it[name]
	if not f then
		return nil
	end
	local out = table.pack(pcall(f, it, ...))
	if out[1] then
		return table.unpack(out, 2, out.n)
	end
	warn("[Surprises]", run.id, name, out[2])
	run.broken = true
	return nil
end

----------------------------------------------------------------------------------------------------
-- Coming and going

-- Off the head it was on: that one is gone, or built again.
local function detach(run)
	local it = run.it
	if it then
		run.it, run.held, run.target = nil, false, false
		local ok, err = pcall(it.cancel, it)
		if not ok then
			warn("[Surprises]", run.id, "cancel", err)
		end
		run.folder:Destroy()
	end
end

local function attach(run, view)
	run.view, run.folder = view, Instance.new("Folder")
	run.folder.Name = "Surprise"
	run.folder.Parent = workspace
	local ok, it = pcall(function()
		local name = string.upper(string.sub(run.id, 1, 1)) .. string.sub(run.id, 2) -- "gum": surprises/Gum
		return require(Client:WaitForChild("surprises"):WaitForChild(name)).start(run)
	end)
	if ok then
		run.it = it
	else
		warn("[Surprises]", run.id, "start", it)
		run.broken = true
		run.folder:Destroy()
	end
end

local function endLesson(run)
	if run.lesson then
		run.lesson = false
		HUD.surprise(nil)
	end
end

local function stop(chair: number)
	local run = runs[chair]
	if run then
		runs[chair], run.over = nil, true
		endLesson(run)
		detach(run)
	end
end

local function lesson(run)
	local steps = {}
	for _, s in run.def.steps do
		if not run.teach and not s.walk then continue end
		local step = table.clone(s)
		step.key = "surprise"
		if s.empty then -- the press to show beside the words
			step.mouse, step.button = true, Enum.KeyCode.ButtonR2
		elseif s.walk then
			step.button = Enum.KeyCode.Thumbstick2
			step.aside = run.teach -- detour in the full lesson, standalone for a returning player
		end
		table.insert(steps, step)
	end
	run.taught, run.lesson = true, true
	HUD.surprise(steps, function()
		if run.over or not run.it or run.view.dead then
			return nil
		end
		return Surprises.call(run, "point")
	end)
end

local function begin(chair: number, m)
	stop(chair)
	due[chair] = nil
	local run = setmetatable({
		visit = m.visit, id = m.id, def = Rules.BY_ID[m.id], seed = m.seed, cell = m.cell, state = m.state, t = m.t, chair = chair, over = false,
		teach = table.find(m.teach, Players.LocalPlayer.UserId) ~= nil,
	}, Ctx)
	runs[chair] = run
	for _, name in run.def.props do -- (came in the middle of it: they were never announced here)
		run.waiting = run.waiting or props[name] == nil
	end
	for _, id in run.def.lends or {} do
		run.waiting = run.waiting or not ToolModels.ready(id)
	end
	if run.waiting then
		task.spawn(function()
			build({ id = m.id })
			run.waiting = false
		end)
	end
end

-- Shop("surprise", chair, m), and what comes with a customer (info.surprise).
function Surprises.onServer(chair: number, m)
	if m.k == "due" then
		local d = { visit = m.visit, id = m.id, saidAt = -10 }
		due[chair] = d
		task.spawn(build, d)
		return
	elseif m.k == "start" then
		return begin(chair, m)
	end
	local run = runs[chair]
	if not run or run.visit ~= m.visit or run.over then
		return
	elseif m.k == "act" then
		-- somebody else's move, on top of our own that are still on the way; if it does not fit there, the server's word goes
		if not run.def.act(run.state, m.a, run.t) then
			run.state = m.state
		end
		Surprises.call(run, "onAct", m.a, false)
	elseif m.k == "state" then
		run.state = m.state
		Surprises.call(run, "onAct", nil, true)
	elseif m.k == "end" then
		run.over, run.held, run.target = true, false, false
		endLesson(run)
		if not m.outcome or not run.it then
			return stop(chair)
		end
		if m.bonus > 0 then
			local at = run.view:headPosition() + Vector3.new(0, 1.5, 0)
			Tools.popText(at, "+$" .. m.bonus, GREEN)
			Sfx.play("ding", at, 0.8, 1.3)
		end
		run.linger = Surprises.call(run, "finish", m.outcome, m.bonus) or 0
	end
end

----------------------------------------------------------------------------------------------------
-- Every frame

-- From the aim, for the hand that works. ray = where an empty hand presses (nil: it does not). Where the surprise has hold of the hand, or nil.
-- glove.wish = the pose it asked for (Tools.use sets it),
-- glove.lent = the id of the tool it has put in that glove (Hands.attachTool): the hand holds it as if it were the player's own.
function Surprises.hand(chair: number, ray: Ray?, pressed: boolean, dt: number, glove): Vector3?
	local run = runs[chair]
	local now = os.clock()
	glove.wish, glove.lent = nil, nil -- (also after one that ended in the middle of a pull)
	if grab and (now - grab.asked > 0.25 or pressed or not ray and now > grab.till) then
		grab = nil
	end
	local at, pose
	if run and not run.over and run.it and not run.view.dead and hooks.view(chair) then
		run.asked = true
		at, pose = Surprises.call(run, "hand", ray, pressed, dt, glove)
		run.held, run.glove = at ~= nil, glove
	end
	if at then
		grab = { at = at, pose = pose, till = if grab then grab.till else now + HOLD, asked = now }
	elseif grab and (ray or now <= grab.till) then -- or the rest of a click on the phone would go to the face
		grab.asked, at, pose = now, grab.at, grab.pose
	end
	glove.wish = pose
	return at
end

-- How far a point is from the line between two others, on the screen.
local function off(p: Vector2, a: Vector2, b: Vector2): number
	local way = b - a
	return (a + way * math.clamp((p - a):Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1) - p).Magnitude
end

-- From the aim, after HandInput: did this swing of an empty hand go for the surprise (the phone, a tiny table)? strike = the slap it would
-- be, or nil. True: it was a smack, so there is no slap: nothing is sent for one, scored or remembered. busy = the hand is not free to swing.
function Surprises.smack(chair: number, strike, glove, busy: boolean, dt: number): boolean
	local now, from, before = os.clock(), pointer or Input.pointer, speed
	pointer = Input.pointer
	local run = runs[chair]
	local at, r, any
	if run and not run.over and run.it and not run.view.dead then
		at, r, any = Surprises.call(run, "smackable")
		run.target = at ~= nil
	end
	if now < spentUntil then
		Swing.reset(stroke)
		return strike ~= nil
	end
	busy = busy or glove.held ~= nil or glove.grip ~= nil or not Input.inPlay() or Input.overUI or Input.pairing
	local camera = workspace.CurrentCamera
	local high = camera.ViewportSize.Y
	local swung = Swing.step(stroke, (pointer - from) / high, dt, busy or at == nil)
	speed = if busy then 0 else (pointer - from).Magnitude / high / math.max(dt, 1e-3)
	local spot = at and camera:WorldToViewportPoint(at)
	if not spot or spot.Z <= 0 or not strike and busy then
		return false
	end
	local span = 2 * spot.Z * math.tan(math.rad(camera.FieldOfView / 2)) -- studs from top to bottom of the screen, that far away
	local p, reach = Vector2.new(spot.X, spot.Y), r * NEAR / span * high
	local way = pointer - from
	local hit = false
	if strike and any then -- it takes every slap, wherever that lands
		hit = true
	elseif strike and way.Magnitude > 0 then -- it met the head first: was it on its way to the thing, or just past it?
		local far = way.Unit * high * 0.5
		hit = off(p, pointer - far, pointer + far) <= reach
	elseif swung then
		way = stroke.path * high
		hit = off(p, pointer - way, pointer) <= reach
	elseif Input.using and speed >= SWEEP and before >= SWEEP / 4 then -- (one jump from a standstill is lag)
		hit = off(p, from, pointer) <= reach
	end
	if not hit then
		return false
	end
	Swing.reset(stroke)
	spentUntil, glove.swingUntil = now + SPENT, now + 0.12
	local v = way.Unit * math.max(speed, Swing.FAST) * span
	Surprises.call(run, "smack", if strike then strike.v else camera.CFrame:VectorToWorldSpace(Vector3.new(v.X, -v.Y, 0)), glove)
	return true
end

-- Only raise the view once the object actually exists, and release it on the pull, before the farewell animation.
function Surprises.inHair(chair: number): boolean
	local run = runs[chair]
	if not run or run.id ~= "property" or not run.it or run.over or run.broken or run.view.dead then
		return false
	end
	local item = run.it.thing
	return item ~= nil and not item.fly and not item.gone
end

-- A surprise has the hand, or waits for a smack: nobody ducks from it, bites it or takes it for a boop.
function Surprises.holding(chair: number): boolean
	local run = runs[chair]
	return grab ~= nil and os.clock() - grab.asked < 0.25 or run ~= nil and (run.held or run.target) == true
end

-- This player worked on the customer (any op of init.client's send, after it was done here).
function Surprises.stroke(chair: number, op)
	local run = runs[chair]
	if run and not run.over then
		Surprises.call(run, "stroke", op)
	end
end

-- After the customers have moved. here = our chair; free = no lesson, menu or minigame, and nothing in hand but what cuts.
function Surprises.frame(dt: number, here: number, free: boolean)
	for chair, info in hooks.infos do
		if info.surprise then
			local m = info.surprise
			info.surprise = nil
			Surprises.onServer(chair, m)
		end
	end
	local now = os.clock()
	for chair, d in due do
		local info = hooks.infos[chair]
		if not info or info.visit ~= d.visit or info.served then
			due[chair] = nil
			continue
		end
		local on = free and d.ready == true and chair == here and hooks.view(chair) ~= nil and not Lobby.watch and not Lobby.shared.paused
		if on ~= (d.said or false) and (not on or now - d.saidAt > REPORT) then
			d.said, d.saidAt = on, now
			hooks.sendOnly(chair, { t = "surprise", k = "free", on = on }, d.visit)
		end
	end
	HUD.reaching = false
	for chair, run in runs do
		local info, view = hooks.infos[chair], hooks.view(chair)
		if run.def.sits and info and not info.order.vip then -- (a VIP takes the hat off first, as they sit)
			view = hooks.coming(chair)
		end
		if not info or info.visit ~= run.visit or info.served then
			stop(chair)
			continue
		end
		if run.broken then
			endLesson(run)
		end
		if run.it and (run.broken or view ~= run.view or view.dead) then
			detach(run)
		end
		if not run.it and not run.over and not run.broken and not run.waiting and view and not view.dead then
			attach(run, view)
		end
		if run.over then
			run.linger -= dt
			if run.linger <= 0 or not run.it then
				stop(chair)
				continue
			end
		end
		if Lobby.shared.paused then
			continue
		end
		run.t += dt
		if run.glove and not run.asked then -- a sign, a menu, another bench: nobody asks the hand any more
			local glove = run.glove
			run.held, run.glove, glove.wish, glove.lent, grab = false, nil, nil, nil, nil
			Surprises.call(run, "hand", nil, false, dt, glove)
		end
		run.asked = false
		HUD.reaching = HUD.reaching or chair == here and run.it ~= nil and not run.over
		Surprises.call(run, "update", dt)
		if run.lesson and not run.teach then
			if chair ~= here or not select(5, Surprises.call(run, "point")) then
				endLesson(run)
			end
		elseif not run.taught and run.it and chair == here and not Lobby.watch and (not run.def.sits or free and info.told and not run.over) then
			if run.teach then
				lesson(run)
			elseif run.id == "property" then
				-- The head can still be bowing on the first seated frame.
				run.lookUntil = run.lookUntil or run.t + 2
				if select(5, Surprises.call(run, "point")) then
					lesson(run)
				elseif run.t >= run.lookUntil or run.held then
					run.taught = true
				end
			end
		end
	end
end

return Surprises
