-- Gum: a wad is stuck in the hair. Rub soap on it until it foams, hold it and pull until it lets go, rinse the pink smear off. The soap and the
-- water hang beside it for whoever has none. Scissors only get gummed up.
-- What it looks like and what the hands do (design/SURPRISES.md; the numbers: design/art/surprises/gum/DESIGN.md).
-- Its rules, and how long each step takes: Shared.surprises.Gum. The pull is the one of the lost property (Property.luau), with a wad that stretches.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = require(Shared:WaitForChild("CustomerState"))
local Client = script.Parent.Parent
local CameraRig = require(Client:WaitForChild("CameraRig"))
local Fx = require(Client:WaitForChild("Fx"))
local Hands = require(Client:WaitForChild("Hands"))
local Input = require(Client:WaitForChild("Input"))
local Sfx = require(Client:WaitForChild("Sfx"))
local ToolDefs = require(Client:WaitForChild("ToolDefs"))
local Tools = require(Client:WaitForChild("Tools"))

local Gum = {}
Gum.__index = Gum

local LENT = { "foam", nil, "rinse" } -- [step] = the tool that hangs there for it
local OWN = { { foam = true }, {}, { rinse = true, spray = true } } -- [step] = what does it as well, of the player's own
local IDLE = 0.4 -- soap that is only held on it, not rubbed: this share of the full pace

-- The pull, in studs (feel_check.py plays it with made-up hands; its shortest time is SECS in the rules)
local DEAD, FULL = 0.08, 0.5 -- of drag, in any direction: nothing yet, and as hard as it goes
local SHORT, LONG = 0.35, 1.9 -- how far it stretches at first, and how much farther once it is nearly out
local WHIP = 0.22 -- seconds a strand that snapped takes to fly back to the wad

local REACH, NICK = 0.5, 0.3 -- studs round the gum that a press may land in: a hand, and scissors
local FINGER = 24 -- ...and never less than this many points from its middle: 48 across
local THEIRS = 0.5 -- seconds after a partner's last move in which the pull is theirs
local STICKY = 0.6 -- seconds the scissors trail a string of gum

local SPOT = Vector3.new(0.36, 0.86, -0.36).Unit -- the way out of the head where it sits (X: which side)
local HEAD_UP = Vector3.new(0, 0.86, 0.5)
local SINK = 0.03
local FEET = { Vector3.new(-0.215, 0.007, -0.11), Vector3.new(0.226, 0.007, 0.11), Vector3.new(-0.035, 0.007, 0.215) } -- on the wad; the first lets go first
local RAYS = { { 0, 0 }, { 0.093, 0.046 }, { -0.093, -0.046 }, { -0.029, 0.104 }, { 0.046, -0.099 } }
local LUMPS = { { 0.2, 0.02, 0.26 }, { 1.3, 0.05, 0.22 }, { 2.3, 0.01, 0.27 }, { 3.3, 0.06, 0.24 }, { 4.4, 0.02, 0.22 }, { 5.4, 0.05, 0.27 }, { 0.8, 0.13, 0.1 } } -- of foam: angle, height, how far out
local PINK, TAUT, SUDS = Color3.fromRGB(255, 134, 184), Color3.fromRGB(255, 211, 230), Color3.fromRGB(255, 205, 225)
local GOOD, TOUGH, BAD = Color3.fromRGB(255, 230, 90), Color3.fromRGB(190, 225, 255), Color3.fromRGB(255, 110, 110)
local G = Vector3.new(0, -26, 0)
local FLOOR = 0.1

local function ramp(from: number, to: number, x: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

-- Y along `up`, Z as near to `toward` as it goes.
local function frame(at: Vector3, up: Vector3, toward: Vector3): CFrame
	local y = up.Unit
	local z = toward - y * toward:Dot(y)
	z = if z.Magnitude > 1e-3 then z.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

function Gum.start(ctx)
	local view, state = ctx.view, ctx.state
	local P, N, scalp = view.decoded.positions, view.decoded.normals, view.state.scalp
	local want = Vector3.new(SPOT.X * state.side, SPOT.Y, SPOT.Z)
	local best, near = 1, -2
	for cell, v in scalp do
		local d = N[v].Unit:Dot(want)
		if d > near then
			best, near = cell, d
		end
	end
	local base, out = P[scalp[best]], N[scalp[best]].Unit
	local look = view.order and view.order.look
	local self = setmetatable({
		ctx = ctx, view = view, cell = best, base = base, out = out, hair = look and look.hair or Color3.fromRGB(90, 60, 40),
		calm = GuiService.ReducedMotionEnabled, near = {}, strands = {}, whips = {}, lather = {}, tools = {}, step = state.step, p = state.p, feet = 0,
		off = Vector3.zero, -- the wad, from where it is stuck (the head's own space)
		tense = 0, swell = 0, rub = 0, theirsAt = -10, fxAt = 0, kickAt = -10,
	}, Gum)
	for cell, v in scalp do
		if (P[v] - base).Magnitude < 0.5 then
			table.insert(self.near, cell)
		end
	end
	local function piece(name: string)
		local part = ctx:prop(name)
		return { part = part, size = part.Size, off = part.PivotOffset.Position * -1 }
	end
	self.wad = { piece("GumWad:gum"), piece("GumWad:hair") }
	self.wad[2].part.Color = self.hair
	self.smear = piece("GumWad:gum")
	self.glows = {}
	local h = self.hair
	if Vector3.new(h.R - PINK.R, h.G - PINK.G, h.B - PINK.B).Magnitude < 0.35 then -- pink on pink: a thin white line round it
		for _, on in { self.wad[1], self.smear } do
			local glow = Instance.new("Highlight")
			glow.OutlineColor, glow.FillTransparency, glow.OutlineTransparency = Color3.new(1, 1, 1), 1, 0.25
			glow.DepthMode, glow.Parent = Enum.HighlightDepthMode.Occluded, on.part
			table.insert(self.glows, glow)
		end
	end
	for i = 1, #FEET + 1 do -- (the last one is for the scissors)
		self.strands[i] = piece("GumStrand")
	end
	self.high = self:height()
	self.feet = if self.step == 2 then ctx.def.off(state.p) else 0
	self.off = self:slack()
	self.pose = function(dt: number)
		if self.under then
			self.under(dt)
		end
		self:lean()
	end
	self:layer()
	self:draw()
	for step, id in LENT do
		self:borrow(step, id)
	end
	return self
end

-- On top of what Reactions does to the bones, also if that only starts later.
function Gum:layer()
	if self.view.onTargets ~= self.pose then
		self.under, self.view.onTargets = self.view.onTargets, self.pose
	end
end

-- A bottle to lend. Its mesh may come later: until then it is not there, and a bare hand does the same.
function Gum:borrow(step: number, id: string)
	local tool = { id = id, def = ToolDefs.def(id) }
	local function settle(model)
		local bubble = model:FindFirstChild("bubble")
		if self.dead or tool.ready or #model:GetChildren() < 2 then
			return
		end
		tool.ready = true
		for _, part in model:GetChildren() do
			part.CanQuery, part.CanTouch = false, false
		end
		if step == 1 and bubble then
			for i in LUMPS do
				local part = bubble:Clone()
				part.Parent = self.ctx.folder
				self.lather[i] = { part = part, size = Vector3.one, off = Vector3.zero }
			end
		end
	end
	self.tools[step] = tool
	tool.model = ToolDefs.build(id, true, settle)
	settle(tool.model)
end

----------------------------------------------------------------------------------------------------
-- Where it is

-- The top of the hair there, over the skin: the highest lock that a few rays from outside meet. Hair is cut under it, and it rides down.
function Gum:height(): number
	local view, sum = self.view, 0
	for _, cell in self.near do
		sum += view.state.hair[cell] or 0
	end
	if sum ~= self.sum then
		self.sum = sum
		local top = view:hairDepth(view.state.scalp[self.cell])
		local lay = frame(self.base, self.out, HEAD_UP)
		for _, r in if view.hair then RAYS else {} do
			local at = view.hair:hit(lay * Vector3.new(r[1], 1.5, r[2]), -self.out)
			top = if at then math.max(top, (at - self.base):Dot(self.out)) else top
		end
		self.top = math.min(top, 0.9) - SINK
	end
	return self.top
end

function Gum:seat(): Vector3
	return self.base + self.out * self.high
end

function Gum:head(): CFrame
	return self.view:_world(self.view.iHead)
end

-- Half way out and let go: it hangs over that way, on the hair.
function Gum:slack(): Vector3
	if self.step ~= 2 or self.p <= 0 then
		return Vector3.zero
	end
	local seat, middle = self:seat(), self.view.headC
	local way = self.way or (self.out + Vector3.new(self.ctx.state.side, 0, 0)).Unit
	local at = seat + way * (self.p) - Vector3.new(0, 0.25 * self.p, 0)
	local from, round = at - middle, (seat - middle).Magnitude
	return if from.Magnitude < round then middle + from.Unit * round - seat else at - seat
end

-- The finger itself: the aim eases up from under a moving one, and that is no pull.
local function pointer(): Vector2
	return if Input.twoThumb then Input.aim else Input.pointer
end

-- That point of the screen, on the sheet that faces the camera `deep` studs away.
local function onSheet(p: Vector2, deep: number): Vector3
	local camera = workspace.CurrentCamera
	local ray = camera:ViewportPointToRay(p.X, p.Y)
	return ray.Origin + ray.Direction * (deep / math.max(ray.Direction:Dot(camera.CFrame.LookVector), 0.05))
end

-- Is the cursor on it (or on a bottle)? Measured on the screen: however far away it is, a finger can hit it. from = not the finger, but
-- Input.aim: a tool in the hand works up there, clear of a moving finger.
function Gum:touched(studs: number, at: Vector3?, from: Vector2?): boolean
	local camera = workspace.CurrentCamera
	local v = camera:WorldToViewportPoint(at or self.at)
	if v.Z <= 0 then
		return false
	end
	local px = studs * camera.ViewportSize.Y / (2 * v.Z * math.tan(math.rad(camera.FieldOfView / 2)))
	return (Vector2.new(v.X, v.Y) - (from or pointer())).Magnitude <= math.max(px, FINGER)
end

-- Held in front of the face, not inside it: along the line of sight to this side of the head.
function Gum:clear(p: Vector3): Vector3
	local eye, middle = workspace.CurrentCamera.CFrame.Position, self.view:headPosition()
	local way, round = (p - eye).Unit, (self:seat() - self.view.headC).Magnitude + 0.1
	local along = (middle - eye):Dot(way)
	local miss = (middle - eye - way * along).Magnitude
	return if miss < round then eye + way * math.min((p - eye).Magnitude, along - math.sqrt(round * round - miss * miss)) else p
end

----------------------------------------------------------------------------------------------------
-- The hand

local function noise(self, name: string, at: Vector3, volume: number, pitch: number)
	if self.loud and self.loud ~= name then
		Sfx.loop(self.loud, false)
	end
	self.loud = name
	Sfx.loop(name, true, at)
	Sfx.loopLevel(name, volume, pitch)
end

local function hush(self)
	if self.loud then
		Sfx.loop(self.loud, false)
		self.loud = nil
	end
end

-- The bottle hops into the glove...
function Gum:lend(glove)
	local tool = self.tools[self.step]
	if not tool.ready then
		return
	end
	if glove.tool ~= tool.model then
		self:putDown()
		Hands.attachTool(glove, tool.model, tool.def.grip, false)
		self.lentTo = { glove = glove, tool = tool }
	end
	glove.lent = tool.id
end

-- ...and back to where it hung (draw).
function Gum:putDown()
	local lent = self.lentTo
	if lent then
		self.lentTo, lent.glove.lent = nil, nil
		if lent.glove.tool == lent.tool.model then
			Hands.attachTool(lent.glove, nil)
		end
	end
end

function Gum:letGo()
	if self.hold then
		self.hold = nil
		if self.p > self.ctx.state.p then
			self:tell(0.5)
		end
	end
	self:putDown()
	hush(self)
end

-- How far we are, as often as the rules let it. secs = and go on trying for so long.
function Gum:tell(secs: number?)
	local a = { k = self.ctx.def.WORK[self.step], p = self.p, at = if self.step == 2 then self:seat() + self.off else nil }
	if secs then
		a.till = self.ctx.t + secs
		self.due = a
	elseif self.ctx:act(a) then
		self.due = nil
	end
end

function Gum:gain(share: number, dt: number)
	local rules, state = self.ctx.def, self.ctx.state
	local p = math.max(self.p, state.p) + share * math.min(dt, 0.1) / rules.SECS[self.step]
	p = math.min(p, state.p + rules.ROOM * 0.95) -- (two at once: no further ahead than the server takes)
	self.p = if p > 1 - 1e-6 then 1 else p
end

-- Soap or water on it. from = where that comes from, if we are to show it.
function Gum:work(dt: number, from: Vector3?)
	local t = self.ctx.t
	local here = onSheet(pointer(), (self.at - workspace.CurrentCamera.CFrame.Position).Magnitude)
	local speed = if self.last and dt > 0 then (here - self.last).Magnitude / dt else 0
	self.last, self.lastAt = here, t
	self.rub += (ramp(0, 1.5, speed) - self.rub) * math.min(1, dt * 6)
	self.view:holdStill()
	local tick = t >= self.fxAt
	if self.step == 1 then
		self:gain(IDLE + (1 - IDLE) * self.rub, dt)
		noise(self, "foam_loop", self.at, 0.3 + 0.6 * self.rub, 0.95 + 0.25 * self.p)
		if tick then
			self.fxAt = t + 0.09
			Fx.burst("foam", self.at, 1 + math.floor(3 * self.rub))
		end
	else
		self:gain(1, dt)
		noise(self, "rinse_loop", self.at, 0.8, 0.95 + 0.15 * self.p)
		if from then
			Fx.burst("water", from, 3, self.at - from)
		end
		if tick then
			self.fxAt = t + 0.12
			Fx.burst("goo", self.at, 1, nil, PINK)
			Fx.burst("foam", self.at, 1)
		end
	end
	if t >= (self.tickAt or 0) then
		self.tickAt = t + 0.25
		Input.haptic("tick")
	end
	self:tell()
end

function Gum:hand(ray: Ray?, pressed: boolean, dt: number, glove): (Vector3?, string?)
	local ctx = self.ctx
	local t, held = ctx.t, glove.held and glove.held.id
	if t - (self.lastAt or -10) > 0.2 then
		self.last = nil -- (put down in between: that was no rub)
	end
	self.own = held ~= nil and OWN[self.step][held] == true
	local tool = self.tools[self.step]
	if held and pressed and not self.own and ctx.state.over == "" and tool and tool.at and self:touched(REACH, tool.at) then
		Tools.drop(glove) -- the scissors go home, and this press takes the bottle
		self.fetch = true
		return tool.at, "rest_open"
	end
	pressed, self.fetch = pressed or self.fetch == true, nil
	if ctx.state.over ~= "" or not ray then
		self.wait = false
		if held and Input.using and ctx.state.over == "" then
			if self.own and (self:touched(REACH) or self:touched(REACH, nil, Input.aim)) then
				self:work(dt)
				return nil
			elseif pressed and State.CUT[held] and self.step < 3 and self:touched(NICK) then
				self:gummed(glove)
			end
		end
		self:letGo()
		return nil
	elseif self.wait then -- one press, one step
		if not pressed then
			return nil
		end
		self.wait = false
	end
	if not self.hold then
		if not pressed or not (self:touched(REACH) or tool and tool.at and self:touched(REACH, tool.at)) then
			return nil
		elseif self.step == 2 and t - self.theirsAt < THEIRS then
			return self.at, "pinch" -- (a partner has it. The press is for the gum all the same, not for the head behind it)
		end
		local camera = workspace.CurrentCamera.CFrame
		local deep = (self.at - camera.Position):Dot(camera.LookVector)
		self.hold = { t = t, deep = deep, from = onSheet(pointer(), deep), start = self.at, pull = 0, tick = 0 }
		Sfx.play(if tool then "grab" else "squeeze", self.at, 0.6)
		Input.haptic("grab")
		self.view:express("surprised", 0.5)
	end
	if tool then
		return self:pour(dt, glove, tool)
	end
	self:pull(dt)
	return self.at, "pinch"
end

-- A borrowed bottle: it goes where the cursor goes, but never far from the gum.
function Gum:pour(dt: number, glove, tool): (Vector3, string?)
	local camera = workspace.CurrentCamera.CFrame
	self:lend(glove)
	local aside = onSheet(Input.aim, self.hold.deep) - self.at
	local at = self.at + (if aside.Magnitude > 0.45 then aside.Unit * 0.45 else aside)
	at += if self.step == 1 then -camera.LookVector * 0.12 else camera.UpVector * 0.25 - camera.LookVector * 0.4
	if self:touched(REACH * 1.5) or self:touched(REACH * 1.5, nil, Input.aim) then
		local tip = if self.lentTo then (Hands.toolCFrame(glove) * CFrame.new(tool.def.tip)).Position else at
		self:work(dt, tip)
	else
		hush(self)
	end
	return at, if tool.ready then tool.def.pose else "massage_flat"
end

function Gum:pull(dt: number)
	local hold = self.hold
	local drag = onSheet(pointer(), hold.deep) - hold.from
	hold.pull = ramp(DEAD, FULL, drag.Magnitude)
	self:gain(hold.pull, dt)
	local far = math.min(drag.Magnitude, SHORT + LONG * self.p) -- it gives more and more
	hold.at = if drag.Magnitude > 0.01 then hold.start + drag.Unit * math.max(far, 0.8 * self.p * hold.pull) else hold.start
	self.view:holdStill()
	local strain = self:strain()
	noise(self, "mask_spread", self.at, 0.05 + 0.6 * strain, 0.8 + 0.5 * self.p + 0.5 * strain)
	hold.tick -= dt
	if hold.tick <= 0 and hold.pull > 0 then -- creaks, closer and closer together
		hold.tick = 0.36 - 0.26 * strain
		Sfx.play("squeeze", self.at, 0.1 + 0.35 * strain, 1 + 0.9 * self.p)
		Input.haptic("tick")
		self.view:express(if self.p > 0.7 then "openwide" else "wince", 0.5)
	end
	if hold.pull > 0 then
		self:tell()
	end
end

-- How hard it pulls back: it builds up until the next strand snaps, and higher every time.
function Gum:strain(): number
	local pull = if self.hold and self.step == 2 then self.hold.pull else 0
	return pull * (0.25 + 0.45 * (self.p * #FEET % 1) + 0.3 * self.p)
end

-- Scissors: the blades stick in it, it stays, and it costs nothing.
function Gum:gummed(glove)
	local r = self.view.reaction
	if r then -- (Tools: no blade cuts until then)
		r.settleUntil = math.max(r.settleUntil or 0, os.clock() + 0.35)
	end
	self.sticky = { glove = glove, t = self.ctx.t }
	self.gums = (self.gums or 0) + 1
	Sfx.play("squeeze", self.at, 0.8, 0.8)
	Sfx.play("boing", self.at, 0.6, 1.3)
	Fx.burst("goo", self.at, 3, nil, PINK)
	Tools.popText(self.at + Vector3.new(0, 0.5, 0), if self.gums % 2 == 1 then "GUMMED UP!" elseif self.step == 1 then "SOAP IT FIRST!" else "PULL IT OUT!", TOUGH)
	self.view:express("surprised", 0.3, "happy", 0.8)
	self.view:vocal("giggle", 0.7)
	Input.haptic("thud")
	CameraRig.bob(0.003)
end

----------------------------------------------------------------------------------------------------
-- From one step to the next

-- The soap is in: it slides.
function Gum:foamed(mine: boolean)
	Sfx.play("suction_pop", self.at, 0.8, 1.3)
	Sfx.play("spray", self.at, 0.5, 0.6)
	Fx.burst("foam", self.at, 16)
	Tools.popText(self.at + Vector3.new(0, 0.5, 0), "SLIPPERY! PULL IT!", GOOD)
	self.swellAt = self.ctx.t
	self.view:express("happy", 0.8)
	if mine then
		Input.haptic("pop")
	end
end

-- The last strand is off: away it flies.
function Gum:freed(mine: boolean)
	local head, at, t = self:head(), self.at, self.ctx.t
	local way = head:VectorToWorldSpace(if self.off.Magnitude > 0.1 then self.off.Unit else (self.out + Vector3.new(self.ctx.state.side, 0, 0)).Unit)
	local eye = (workspace.CurrentCamera.CFrame.Position - at) * Vector3.new(1, 0, 1)
	self.falls = { from = t, at = at, turn = head.Rotation, v = way * Vector3.new(3.5, 0, 3.5) + Vector3.new(0, 6.5, 0) + (if eye.Magnitude > 0.1 then eye.Unit * 1.5 else Vector3.zero) }
	self.kickAt, self.whips = t, {}
	Sfx.play("pop", at, 1, 0.9)
	Sfx.play("suction_pop", at, 0.8, 1.6)
	Sfx.play("whoosh", at, 0.5, 1.3)
	Fx.burst("pop", at, 14, way, PINK)
	Fx.burst("steam", at, 8, way, SUDS)
	Fx.burst("foam", at, 12)
	Fx.burst("stars", at, 12)
	Tools.popText(at + Vector3.new(0, 0.5, 0), "CLEAN PULL!", GOOD)
	self.view.stillUntil = 0 -- (held still, the head would swallow the recoil)
	self.view:push(self:head() * self:seat(), way * -9)
	self.view:express("surprised", 0.6, "happy", 1.2)
	self.view:vocal("ooh", 0.8)
	if mine then
		CameraRig.shake(0.35)
		Input.haptic("popPerfect")
		Hands.hitstop(60)
	end
end

function Gum:onAct(a, mine: boolean)
	local state = self.ctx.state
	if not mine and a.k == "pull" then
		self.theirs = a.at or self.theirs
	end
	if not mine then
		self.theirsAt = self.ctx.t
		if self.hold and self.step == 2 and state.step == 2 and a.p > self.p then -- both had hold of it: whoever is further keeps it
			self:letGo()
		end
	end
	if state.step ~= self.step then
		self.wait = self.hold ~= nil
		self.hold, self.due = nil, nil
		self:putDown()
		hush(self)
		local before = self.step
		self.step, self.p, self.feet = state.step, state.p, 0
		if not a or state.step < before then -- one of ours did not count: as the server has it
			self.falls = nil
		elseif self.step == 2 then
			self:foamed(mine)
		else
			self:freed(mine)
		end
	elseif not a then
		self.p, self.due = state.p, nil
	end
end

function Gum:point(): (Vector3?, number?, string?, number?)
	local hold = self.hold
	if self.ctx.state.over ~= "" then
		return nil
	elseif self.step ~= 2 then
		local word = if self.step == 1 then "SOAP" else "RINSE"
		return if hold then nil else self.at, REACH, word, if self.own then (if self.step == 1 then 5 else 6) else self.step
	elseif hold and hold.pull <= 0.4 then
		local right = workspace.CurrentCamera.CFrame.RightVector -- where to drag it: aside, that is always on the screen
		local x = right:Dot(self.at - self.view:headPosition())
		return self.at + right * (if x < 0 then -0.9 else 0.9) + Vector3.new(0, 0.25, 0), 0.3, "PULL", 4
	end
	return if hold then nil else self.at, REACH, "PULL", if hold then 4 else 2
end

----------------------------------------------------------------------------------------------------
-- What it looks like

-- They go along with the pull, and tremble as the next strand gets near.
function Gum:lean()
	local view = self.view
	local neck = view.bones[view.iNeck or 0]
	if self.tense < 0.01 or self.off.Magnitude < 0.05 or not (neck and neck.pos) then
		return
	end
	local turn = (self:seat() - neck.pos).Unit:Cross(self.off.Unit) * (self.tense * (if self.calm then 0.08 else 0.34))
	if not self.calm then
		turn += Vector3.new(0, 0, math.sin(self.ctx.t * 42) * 0.03 * self.tense ^ 2)
	end
	for i, share in { [view.iNeck] = 0.4, [view.iHead] = 0.6 } do
		local e = view.bones[i]
		if e and e.tr then
			e.tr += turn * share
		end
	end
end

local function put(piece, cf: CFrame, scale: Vector3, shown: boolean)
	local size = piece.size * scale
	if piece.part.Size ~= size then
		piece.part.Size = size
	end
	piece.part.Transparency = if shown then 0 else 1
	piece.part.CFrame = cf * CFrame.new(piece.off * scale) -- (PivotTo has the mesh's own middle only at its own size)
end

function Gum:strand(i: number, a: Vector3, b: Vector3, pale: number, shown: boolean)
	local s = self.strands[i]
	local long = (b - a).Magnitude
	shown = shown and long > 0.08
	local wide = math.max(0.09, 0.15 * math.sqrt(0.25 / math.max(long, 0.25))) * (1 - 0.2 * pale)
	s.part.Color = PINK:Lerp(TAUT, pale)
	put(s, if shown then frame(a, b - a, HEAD_UP) else CFrame.new(a), Vector3.new(wide, math.max(long, 0.05), wide), shown)
end

-- Out: up in an arc, down past them, and flat on the floor.
function Gum:fall()
	local fall = self.falls
	local s = if fall then self.ctx.t - fall.from else 0
	local at, down = self.at, false
	if fall then
		at = fall.landed or fall.at + fall.v * s + G * (s * s / 2)
		down = at.Y <= FLOOR
		if down and not fall.landed then
			at = Vector3.new(at.X, FLOOR, at.Z)
			fall.landed = at
			Sfx.play("suction_pop", at, 0.5, 0.7)
		end
	end
	local cf = if down then CFrame.new(at) else CFrame.new(at) * (if fall then fall.turn else CFrame.identity) * CFrame.Angles(if self.calm then 0 else s * 9, 0, if self.calm then 0 else s * 5)
	local size = if down or self.calm then 1 else 1 + 0.35 * math.sin(math.pi * ramp(0, 0.45, s))
	put(self.wad[1], cf, if down then Vector3.new(1.3, 0.5, 1.3) else Vector3.one * size, fall ~= nil)
	put(self.wad[2], cf, Vector3.one, false) -- (not one hair lost)
	for i in FEET do
		self:strand(i, at, at, 0, false)
	end
end

function Gum:draw()
	local ctx, head, seat = self.ctx, self:head(), self:seat()
	local t = ctx.t
	local lay = frame(seat, self.out, HEAD_UP)
	local gone = if self.goneAt then 1 - ramp(0.3, 1.2, t - self.goneAt) else 1
	local strain = self:strain()
	local shake = if self.calm then 0 else math.sin(t * 60)
	if self.step == 3 then
		self.at = head * (seat + self.out * 0.05)
		self:fall()
	else
		local toward = if self.off.Magnitude > 1e-3 then self.out * 0.15 + self.off else self.out
		local cf = frame(seat + self.off + self.out * (0.06 * ramp(0, 0.3, self.off.Magnitude)), toward, HEAD_UP)
		if not self.calm then -- it wobbles under the soap, and trembles on the last of each strand
			cf *= CFrame.Angles(0, (if self.loud == "foam_loop" then math.sin(t * 14) * 0.14 * self.rub else 0) + shake * 0.1 * strain, 0)
		end
		local flat = self.swell
		local s = if self.swellAt then t - self.swellAt else 1
		if s < 0.3 then
			flat = math.cos(1.5 * math.pi * s / 0.3) * (1 - s / 0.3)
		end
		local scale = Vector3.new(1 + 0.22 * flat, 1 - 0.38 * flat, 1 + 0.22 * flat) * math.max(gone, 0.01)
		for _, piece in self.wad do
			put(piece, head * cf, scale, gone > 0)
		end
		self.at = head * (cf * Vector3.new(0, 0.08, 0))
		local off = if self.step == 2 then ctx.def.off(self.p) else 0
		for i, foot in FEET do
			local a = head * (lay * (foot - Vector3.new(0, SINK, 0)))
			local b = head * (cf * Vector3.new(foot.X * 0.62, foot.Y + SINK, foot.Z * 0.62))
			local u = if i > off then 0 elseif self.whips[i] then ramp(0, WHIP, t - self.whips[i]) else 1
			local pale = if i > off then strain else 0
			self:strand(i, a:Lerp(b, u ^ 0.5), b + Vector3.new(0, shake * 0.02 * pale, 0), pale, u < 1 and gone > 0 and self.off.Magnitude > 0.05)
		end
	end
	local pink = if self.step == 3 then (1 - self.p) * gone else 0 -- what it leaves behind
	put(self.smear, head * lay, Vector3.new(0.5 + 0.55 * pink, 0.1 + 0.16 * pink, 0.5 + 0.55 * pink), pink > 0.02)
	for _, glow in self.glows do
		glow.Enabled = glow.Parent.Transparency < 1
	end

	local lather = (if self.step == 1 then math.sqrt(self.p) elseif self.step == 2 then 1 - 0.6 * self.p else 0.4 * (1 - self.p)) * gone
	for i, piece in self.lather do
		local l = LUMPS[i]
		local size = lather * (0.13 + 0.05 * math.sin(i * 2.4)) * (if self.calm then 1 else 1 + 0.12 * math.sin(t * 9 + i * 2) * self.rub)
		local wide = l[3] * (if self.step == 1 then 0.75 + 0.25 * self.p else 1 + 0.35 * self.p)
		piece.part.Color = if self.step == 3 then SUDS else Color3.new(1, 1, 1)
		put(piece, head * (lay * CFrame.new(math.cos(l[1]) * wide, l[2] * (1 - (if self.step == 1 then 0 else 0.5)), math.sin(l[1]) * wide)), Vector3.one * math.max(size, 0.01), size > 0.015)
	end

	local stuck = self.sticky
	local long = stuck and t - stuck.t
	local held = stuck and stuck.glove.held
	if stuck and long < STICKY and held and stuck.glove.tool then -- a string from the gum to the blades
		local tip = (Hands.toolCFrame(stuck.glove) * CFrame.new(ToolDefs.def(held.id).tip)).Position
		self:strand(#FEET + 1, self.at, self.at:Lerp(tip, 1 - ramp(STICKY - 0.15, STICKY, long)), 0.4, (tip - self.at).Magnitude < 3)
	else
		self:strand(#FEET + 1, self.at, self.at, 0, false)
	end
end

-- The bottles: beside the gum, on the side of it that is away from the head, while it is their turn.
function Gum:hang(dt: number)
	local ctx, camera = self.ctx, workspace.CurrentCamera.CFrame
	for step, tool in self.tools do
		local lent = self.lentTo and self.lentTo.tool == tool
		local shown = tool.ready and (lent or step == self.step and not self.own and ctx.state.over == "" and not self.goneAt and not ctx.over)
		tool.model.Parent = if shown then ctx.folder else nil
		if not shown then
			tool.at, tool.cf = nil, nil
		elseif lent then
			tool.at, tool.cf = nil, tool.model:GetPivot()
		else
			local side = if camera.RightVector:Dot(self.at - self.view:headPosition()) < 0 then -1 else 1
			local at = self.at + camera.RightVector * (1.15 * side) - camera.LookVector * 0.3 + Vector3.new(0, 0.05 + (if self.calm then 0 else 0.06 * math.sin(ctx.t * 3)), 0)
			if ctx.t - self.theirsAt < THEIRS then -- a partner is at it
				at = self.at - camera.LookVector * 0.7 + Vector3.new(0, 0.45, 0)
			end
			local want = CFrame.lookAt(at, self.at) -- (its nozzle on the gum)
			tool.cf = if tool.cf then tool.cf:Lerp(want, 1 - math.exp(-dt * 9)) else want + Vector3.new(0, 1, 0)
			tool.at = tool.cf.Position
			tool.model:PivotTo(tool.cf)
		end
	end
end

function Gum:update(dt: number)
	local ctx, view = self.ctx, self.view
	local state, t = ctx.state, ctx.t
	self:layer()
	local due = self.due
	if due and (ctx:act(due) or t > due.till) and self.due == due then
		self.due = nil
	end
	if not self.hold and not self.due and not self.loud then
		self.p = state.p
	end
	if not self.loud then
		self.rub *= math.exp(-dt * 6)
	end
	self.high += (self:height() - self.high) * math.min(1, dt * 10)

	local pulls = self.hold ~= nil and self.step == 2
	local theirs = self.step == 2 and not self.hold and self.theirs and t - self.theirsAt < THEIRS
	if pulls and self.hold.at then
		local at, eye = self.hold.at, workspace.CurrentCamera.CFrame.Position
		local near = self:clear(at + (eye - at).Unit * (0.35 * ramp(0, 0.15, t - self.hold.t))) -- (nearer, and still under the cursor)
		self.off = self.off:Lerp(self:head():PointToObjectSpace(near) - self:seat(), 1 - math.exp(-dt * 25))
	else
		self.off = self.off:Lerp(if theirs then self.theirs - self:seat() else self:slack(), 1 - math.exp(-dt * (if theirs then 14 else 8)))
	end
	if (pulls or theirs) and self.off.Magnitude > 0.2 then
		self.way = self.off.Unit
	end
	self.tense += ((if theirs then 0.5 else self:strain()) - self.tense) * math.min(1, dt * 10)
	self.swell += ((if pulls then -0.3 else 0) - self.swell) * math.min(1, dt * 18)
	if view.hair and pulls and not self.calm then -- the whole head of hair is tugged along
		view.hair:blow(self:head():VectorToWorldSpace(self.off), 0.5 * self.tense)
	end

	local feet = if self.step == 2 then ctx.def.off(self.p) else 0
	if feet > self.feet and feet < #FEET then -- snap!
		local at = self:head() * self:seat()
		self.whips[feet] = t
		Sfx.play("suction_pop", at, 0.9, 1 + 0.2 * feet)
		Sfx.play("mask_peel", at, 0.5, 1.5)
		Fx.burst("goo", at, 5, nil, PINK)
		Fx.burst("foam", at, 5)
		view:express("surprised", 0.4)
		if self.hold then
			Input.haptic("pop")
			CameraRig.bob(0.006)
		end
	end
	self.feet = feet
	if state.over == "" and t - self.kickAt > 0.6 then
		if pulls then
			view:lookAt(self.at)
		elseif self:touched(REACH) then
			view:holdStill() -- (their head follows the hand: it would turn the gum away from under it)
		end
	end
	self:draw()
	self:hang(dt)
end

----------------------------------------------------------------------------------------------------
-- The end

function Gum:finish(outcome: string): number
	self.hold, self.due = nil, nil
	self:putDown()
	hush(self)
	local at = self.at + Vector3.new(0, 0.5, 0)
	if outcome == "late" then -- they keep it
		self.goneAt = self.ctx.t
		Tools.popText(at, "TOO LATE!", BAD) -- (or it looks as if the last click had done it)
		return 1.3
	end
	self.step, self.p = 3, 1
	Sfx.play("pop", self.at, 0.6, 1.4)
	Fx.burst("sparkle", self.at, 14)
	Tools.popText(at, "SQUEAKY CLEAN!", TOUGH)
	self.view:express("happy", 1.5)
	self.view:vocal("happy")
	return 1.3
end

function Gum:cancel()
	self.dead = true
	self:putDown()
	hush(self)
	if self.view.onTargets == self.pose then
		self.view.onTargets = self.under
	end
	self.tense = 0 -- (somebody may have layered on top of it since)
	for _, tool in self.tools do
		tool.model:Destroy()
	end
end

return Gum
