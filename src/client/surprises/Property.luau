-- Lost property: a TV remote, half a sandwich and a tiny shoe are stuck in the hair. Hold one with an empty hand and drag: the hair holds on, the head
-- comes along, everything creaks and shakes, and out it pops. Scissors only clink on them.
-- What it looks like and what the hands do (design/SURPRISES.md, design/art/surprises/lostproperty/DESIGN.md).
-- Its rules, and how long a pull takes: Shared.surprises.Property. The pull is the gum's (Gum.luau) without its "too fast".
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local State = require(Shared:WaitForChild("CustomerState"))
local SPECS = require(Shared:WaitForChild("meshes"):WaitForChild("LostProperty")).items -- [name] = {lo, hi, found}
local Client = script.Parent.Parent
local CameraRig = require(Client:WaitForChild("CameraRig"))
local Fx = require(Client:WaitForChild("Fx"))
local Hands = require(Client:WaitForChild("Hands"))
local Input = require(Client:WaitForChild("Input"))
local Sfx = require(Client:WaitForChild("Sfx"))
local Tools = require(Client:WaitForChild("Tools"))

local Property = {}
Property.__index = Property

local SIZE = 1.3 -- of the meshes: they must read on a phone 390 points high
local LIFT = 0.12 -- studs they stand out of the hair further than the mesh's own mark (`found`)
local DEAD, FULL = 0.08, 0.5 -- studs of drag, in any direction: nothing yet, and as hard as it goes
local REACH, NICK = 0.45, 0.3 -- studs round the middle of what shows that a press may land in: a hand, and scissors
local FINGER = 24 -- ...and never less than this many points: 48 across
local THEIRS = 0.5 -- seconds after a partner's last move in which that one is theirs
local CLINK = 0.6 -- seconds between two clinks of a blade that keeps rubbing
local TUGS = 3 -- locks that hold on; one lets go at each third of the way

-- The way out of the head at each place: all three stand up over the hair from every side.
local SPOTS = { Vector3.new(-0.64, 0.74, -0.2).Unit, Vector3.new(0, 0.96, -0.28).Unit, Vector3.new(0.64, 0.74, -0.2).Unit }
local BACK = Vector3.zAxis -- of the head: the front of each thing looks the other way
local RAYS = { { 0, 0 }, { 0.12, 0.06 }, { -0.12, -0.06 }, { -0.05, 0.14 }, { 0.06, -0.13 } }
local NOISE = { remote = { "pick", 0.7, 1.4 }, sandwich = { "chomp", 0.6, 1 }, shoe = { "boing", 0.5, 1.5 } } -- as it comes out
local GOOD, TOUGH = Color3.fromRGB(255, 230, 90), Color3.fromRGB(190, 225, 255)
local G = Vector3.new(0, -26, 0)
local FLOOR, REST, GONE = 0.2, 0.7, 0.25 -- height it lies at; seconds it lies there, and takes to go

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

function Property.start(ctx)
	local view, state = ctx.view, ctx.state
	local P, N, scalp = view.decoded.positions, view.decoded.normals, view.state.scalp
	local look = view.order and view.order.look
	local self = setmetatable({
		ctx = ctx, view = view, hair = look and look.hair or Color3.fromRGB(90, 60, 40), calm = GuiService.ReducedMotionEnabled,
		things = {}, clinkAt = -10, clinks = 0, kickAt = -10,
	}, Property)
	local function piece(name: string)
		local part = ctx:prop(name)
		return { part = part, size = part.Size, off = part.PivotOffset.Position * -1 }
	end
	for i, want in SPOTS do
		local best, near = 1, -2
		for cell, v in scalp do
			local d = N[v].Unit:Dot(want)
			if d > near then
				best, near = cell, d
			end
		end
		local id = ctx.def.ITEMS[state.item[i]]
		local spec = SPECS[id]
		local thing = {
			i = i, id = id, cell = best, base = P[scalp[best]], out = N[scalp[best]].Unit, near = {}, piece = piece("LostProperty:" .. id), locks = {},
			lo = Vector3.new(table.unpack(spec.lo)) * SIZE, hi = Vector3.new(table.unpack(spec.hi)) * SIZE, found = spec.found * SIZE,
			p = state.p[i], off = Vector3.zero, v = Vector3.zero, tense = 0, theirsAt = -10, gone = state.p[i] >= 1,
		}
		thing.way = (thing.out * 0.6 + want * 0.4 + Vector3.yAxis * 0.35).Unit
		thing.dir = thing.way
		thing.reach = thing.found - thing.lo.Y -- how much of it is in the hair
		thing.tugs = math.floor(thing.p * TUGS + 1e-6)
		for cell, v in scalp do
			if (P[v] - thing.base).Magnitude < 0.5 then
				table.insert(thing.near, cell)
			end
		end
		for k = 1, TUGS do
			thing.locks[k] = piece("GumStrand")
			thing.locks[k].part.Color = self.hair
		end
		self.things[i] = thing
		thing.high = self:height(thing)
		thing.off = self:slack(thing)
	end
	self.pose = function(dt: number)
		if self.under then
			self.under(dt)
		end
		self:lean()
	end
	self:layer()
	self:draw()
	return self
end

-- On top of what Reactions does to the bones, also if that only starts later.
function Property:layer()
	if self.view.onTargets ~= self.pose then
		self.under, self.view.onTargets = self.view.onTargets, self.pose
	end
end

----------------------------------------------------------------------------------------------------
-- Where they are

function Property:head(): CFrame
	return self.view:_world(self.view.iHead)
end

-- The top of the hair there, over the skin: the highest lock that a few rays from outside meet. Hair is cut under it, and it rides down.
function Property:height(o): number
	local view, sum = self.view, 0
	for _, cell in o.near do
		sum += view.state.hair[cell] or 0
	end
	if sum ~= o.sum then
		o.sum = sum
		local top = view:hairDepth(view.state.scalp[o.cell])
		local lay = frame(o.base, o.out, BACK)
		for _, r in if view.hair then RAYS else {} do
			local at = view.hair:hit(lay * Vector3.new(r[1], 1.5, r[2]), -o.out)
			top = if at then math.max(top, (at - o.base):Dot(o.out)) else top
		end
		o.top = math.min(top, 0.9)
	end
	return o.top
end

function Property:seat(o): Vector3
	return o.base + o.out * o.high
end

-- How far it is out by itself: hardly at first, then more and more. It never shows its lower end before it pops.
local function slid(o): number
	return o.reach * (0.12 * o.p + 0.5 * o.p ^ 3)
end

function Property:slack(o): Vector3
	return if o.p > 0 then o.dir * slid(o) else Vector3.zero
end

-- In there still, as far as this player knows.
local function stuck(o): boolean
	return not (o.gone or o.fly)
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

-- Which one is under the cursor? Measured on the screen: however far away they are, a finger can hit them. from = not the finger, but
-- Input.aim: a tool in the hand works up there, clear of a moving finger.
function Property:touched(studs: number, from: Vector2?)
	local camera, p = workspace.CurrentCamera, from or pointer()
	local best, near = nil, math.huge
	for _, o in self.things do
		local v = if stuck(o) then camera:WorldToViewportPoint(o.at) else nil
		if v and v.Z > 0 then
			local px = studs * camera.ViewportSize.Y / (2 * v.Z * math.tan(math.rad(camera.FieldOfView / 2)))
			local far = (Vector2.new(v.X, v.Y) - p).Magnitude
			if far <= math.max(px, FINGER) and far < near then
				best, near = o, far
			end
		end
	end
	return best
end

----------------------------------------------------------------------------------------------------
-- The hand

local function hush(self)
	if self.loud then
		self.loud = false
		Sfx.loop("mask_spread", false)
	end
end

function Property:letGo()
	local hold = self.hold
	if hold then
		self.hold = nil
		hush(self)
		local o = hold.o
		if stuck(o) then
			if o.p > self.ctx.state.p[o.i] then
				self.due = { k = "pull", i = o.i, p = o.p, at = self:slack(o), till = self.ctx.t + 0.5 } -- (two moves need a moment in between)
			end
			Sfx.play("squeeze", o.at, 0.3, 0.9)
		end
	end
end

function Property:hand(ray: Ray?, pressed: boolean, dt: number, glove): (Vector3?, string?)
	local ctx = self.ctx
	local state, t = ctx.state, ctx.t
	if not ray then
		self:letGo()
		if glove.held and State.CUT[glove.held.id] and Input.using then
			local o = self:touched(NICK, Input.aim)
			if o then
				self:clink(o, pressed)
			end
		end
		return nil
	end
	local camera = workspace.CurrentCamera
	if not self.hold then
		local o = if pressed then self:touched(REACH) else nil
		if not o then
			return nil
		elseif t - o.theirsAt < THEIRS then
			return o.grip, "pinch" -- (a partner has it. The press is for that all the same, not for the head behind it)
		end
		local deep = (o.at - camera.CFrame.Position):Dot(camera.CFrame.LookVector)
		self.hold = { o = o, deep = deep, from = onSheet(pointer(), deep), pull = 0, tick = 0 }
		Sfx.play("grab", o.at, 0.6, 1.3)
		Sfx.play("squeeze", o.at, 0.5)
		Input.haptic("grab")
		self.view:express("surprised", 0.4)
	end
	local hold = self.hold
	local o = hold.o
	if not stuck(o) then -- it popped: the glove stays up until the button is let go
		return nil
	end
	local drag = onSheet(pointer(), hold.deep) - hold.from
	hold.pull = ramp(DEAD, FULL, drag.Magnitude)
	if hold.pull > 0 then -- it leans after the hand, but always out of the hair
		local way = o.way + self:head():VectorToObjectSpace(drag.Unit) * 0.9
		local up = way:Dot(o.out)
		o.dir = (if up < 0.5 then way + o.out * (0.5 - up) else way).Unit
	end
	o.p = math.min(1, o.p + hold.pull * math.min(dt, 0.1) / ctx.def.SECS)
	if o.p > 1 - 1e-6 then
		o.p = 1
	end
	self.view:holdStill()
	local strain = hold.pull * (0.3 + 0.7 * o.p)
	self.loud = true
	Sfx.loop("mask_spread", true, o.at)
	Sfx.loopLevel("mask_spread", 0.05 + 0.55 * strain, 0.75 + 0.9 * o.p)
	hold.tick -= dt
	if hold.tick <= 0 and hold.pull > 0 then -- creaks, closer and closer together
		hold.tick = 0.36 - 0.26 * o.p
		Sfx.play("squeeze", o.at, 0.15 + 0.35 * strain, 1 + 0.9 * o.p)
		Input.haptic("tick")
		self.view:express(if o.p > 0.7 then "openwide" else "wince", 0.5)
	end
	if hold.pull > 0 and ctx:act({ k = "pull", i = o.i, p = o.p, at = o.dir * slid(o) }) then -- (as often as the rules let it)
		self.due = nil
	end
	return o.grip, "pinch"
end

-- Scissors on something hard. It stays, the hair round it is not cut from there, and it costs nothing.
function Property:clink(o, pressed: boolean)
	local r, now = self.view.reaction, os.clock()
	if r then -- (Tools: no blade cuts until then)
		r.settleUntil = math.max(r.settleUntil or 0, now + 0.12)
	end
	if now - self.clinkAt < (if pressed then 0.15 else CLINK) then
		return
	end
	self.clinkAt, self.clinks = now, self.clinks + 1
	Sfx.play("scissors", o.at, 0.5, 0.7)
	Sfx.play("drop", o.at, 0.8, 1.7)
	Fx.burst("sparkle", o.at, 4)
	Tools.popText(o.at + Vector3.new(0, 0.5, 0), if self.clinks % 2 == 1 then "CLINK!" else "PULL IT OUT!", TOUGH)
	self.view:express(if self.clinks % 2 == 1 then "surprised" else "wince", 0.6)
	Input.haptic("thud")
	CameraRig.bob(0.003)
	if not self.calm then
		o.v += o.way * 2.5
	end
end

-- The hair lets go.
function Property:popped(o, mine: boolean)
	if not stuck(o) then
		return
	end
	local head, at, t = self:head(), o.at, self.ctx.t
	local eye = (workspace.CurrentCamera.CFrame.Position - at) * Vector3.new(1, 0, 1)
	local side = head:VectorToWorldSpace(Vector3.new(if SPOTS[o.i].X ~= 0 then math.sign(SPOTS[o.i].X) else if o.dir.X < 0 then -1 else 1, 0, 0))
	o.fly = { at = o.cf.Position, turn = o.cf.Rotation, from = t, v = Vector3.new(0, 7.5, 0) + side * 3 + (if eye.Magnitude > 0.1 then eye.Unit * 2 else Vector3.zero) }
	o.p, self.kickAt = 1, t
	hush(self)
	local noise = NOISE[o.id]
	Sfx.play("pop", at, 1, 0.9)
	Sfx.play("suction_pop", at, 0.8, 1.2)
	Sfx.play("whoosh", at, 0.5, 1.3)
	Sfx.play(noise[1], at, noise[2], noise[3])
	local out = head:VectorToWorldSpace(o.dir)
	Fx.burst("hair", at, 16, out, self.hair)
	Fx.burst("steam", at, 5, out, self.hair:Lerp(Color3.new(1, 1, 1), 0.6))
	Fx.burst("stars", at, 12)
	Tools.popText(at + Vector3.new(0, 0.5, 0), "SHLOOP!", GOOD)
	Tools.popText(self.view:headPosition() + Vector3.new(0, 2.3, 0), self.ctx.def.count(self.ctx.state) .. "/" .. #self.things, GOOD)
	self.view.stillUntil = 0 -- (held still, the head would swallow the recoil)
	self.view:push(at, out * -9)
	self.view:express("surprised", 0.6, "happy", 1.2)
	self.view:vocal("ooh", 0.8)
	if mine then
		CameraRig.shake(0.3)
		Input.haptic("popPerfect")
		Hands.hitstop(60)
	end
end

function Property:onAct(a, mine: boolean)
	local state = self.ctx.state
	if not a then -- one of ours did not count: as the server has it
		self.due = nil
		for _, o in self.things do
			o.p = state.p[o.i]
			if o.p < 1 then
				o.fly, o.gone = nil, false
			else -- (an older refusal had put it back in there)
				self:popped(o, false)
			end
		end
		return
	end
	local o = self.things[a.i]
	if not mine then
		o.theirsAt, o.theirs = self.ctx.t, a.at
		if a.at and a.at.Magnitude > 0.01 then
			o.dir = a.at.Unit
		end
		if self.hold and self.hold.o == o and a.p > o.p then -- both had hold of it: whoever is further keeps it
			self.hold = nil
			hush(self)
		end
		o.p = if self.hold and self.hold.o == o then math.max(o.p, a.p) else a.p
	end
	if a.p >= 1 then
		self:popped(o, mine)
	end
end

function Property:point(): (Vector3?, number?, string?, number?)
	local ctx, hold = self.ctx, self.hold
	if hold and stuck(hold.o) then
		if hold.pull > 0.4 then
			return nil, nil, nil, 2
		end
		local right = workspace.CurrentCamera.CFrame.RightVector -- where to drag it: aside, that is always on the screen
		local x = right:Dot(hold.o.at - self.view:headPosition())
		return hold.o.at + (right * (if x < 0 then -0.9 else 0.9) + Vector3.new(0, 0.25, 0)), 0.3, "PULL", 2
	end
	for _, o in self.things do
		if stuck(o) and ctx.t - o.theirsAt >= THEIRS then
			return o.at, REACH, "PULL", if ctx.def.count(ctx.state) > 0 then 3 else 1
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- What it looks like

-- The head goes along with the pull, and trembles as it gets near.
function Property:lean()
	local view = self.view
	local neck = view.bones[view.iNeck or 0]
	if not (neck and neck.pos) then
		return
	end
	local turn, lift = Vector3.zero, Vector3.zero
	for _, o in self.things do
		if o.tense > 0.01 and stuck(o) then
			turn += Vector3.new(o.tense * 0.12, 0, 0) -- (tipped back a little: straight up there is nothing to turn)
			lift += o.dir * (o.tense * 0.1)
			turn += (self:seat(o) - neck.pos).Unit:Cross(o.dir) * (o.tense * (if self.calm then 0.08 else 0.22 + 0.2 * o.p))
			if not self.calm then
				turn += Vector3.new(0, 0, math.sin(self.ctx.t * 42) * 0.035 * o.tense * o.p)
			end
		end
	end
	for i, share in { [view.iNeck] = 0.4, [view.iHead] = 0.6 } do
		local e = view.bones[i]
		if e and e.tr then
			e.tr += turn * share
		end
	end
	local chest = view.bones[view.iChest or 0]
	if chest and chest.tp then -- half out of the chair
		chest.tp += lift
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

local function lock(piece, a: Vector3, b: Vector3, shown: boolean)
	local long = (b - a).Magnitude
	shown = shown and long > 0.06
	local wide = math.max(0.11, 0.2 * math.sqrt(0.2 / math.max(long, 0.2)))
	put(piece, if shown then frame(a, b - a, BACK) else CFrame.new(a), Vector3.new(wide, math.max(long, 0.05), wide), shown)
end

-- Up in an arc, over and over, once more off the floor, flat on its back, and away.
function Property:flying(o)
	local f, s = o.fly, self.ctx.t - o.fly.from
	local at = f.at + f.v * s + G * (s * s / 2)
	if at.Y < FLOOR and f.v.Y + G.Y * s < 0 then
		if f.lands then
			f.lies = f.lies or { from = self.ctx.t, at = Vector3.new(at.X, FLOOR, at.Z) }
		else
			f.lands = true
			Sfx.play("drop", at, 0.6, 1.2)
			f.at, f.from, f.v, f.base = Vector3.new(at.X, FLOOR, at.Z), self.ctx.t, Vector3.new(f.v.X * 0.4, 3.2, f.v.Z * 0.4), s
			at, s = f.at, 0
		end
	end
	local size, cf = 1, nil
	if f.lies then
		local since = self.ctx.t - f.lies.from
		size = 1 - ramp(REST, REST + GONE, since)
		cf = CFrame.new(f.lies.at) * CFrame.Angles(math.pi / 2, 0, 0) -- (its front up)
		o.gone = size <= 0
	else
		local turned = if self.calm then 0 else (f.base or 0) + s
		cf = CFrame.new(at) * CFrame.Angles(turned * 7, 0, turned * 3) * f.turn
		size = if f.lands or self.calm then 1 else 1 + 0.35 * math.sin(math.pi * ramp(0, 0.45, s))
	end
	o.cf, o.at = cf, cf.Position
	put(o.piece, cf, Vector3.one * (SIZE * math.max(size, 0.01)), not o.gone)
	for _, l in o.locks do
		lock(l, at, at, false)
	end
	if o.gone then
		o.fly = nil
	end
end

function Property:draw()
	local ctx, head = self.ctx, self:head()
	local t = ctx.t
	for _, o in self.things do
		if o.fly then
			self:flying(o)
			continue
		end
		local seat = self:seat(o)
		local shake = if self.calm then 0 else math.sin(t * 57 + o.i) * o.tense * (0.2 + 0.8 * o.p)
		local sway = 0
		if not self.calm and o.tense < 0.05 then -- "over here": a wiggle, one after the other
			local u = (t + o.i * 0.55) % 1.65
			sway = if u < 0.45 then math.sin(u / 0.45 * 2 * math.pi) * 0.14 else 0
		end
		local sink = if self.sinkAt then ramp(0, 0.4, t - self.sinkAt) else 0
		local lay = frame(seat + o.off - o.way * (sink * (o.hi.Y - o.found + LIFT + 0.3)), o.way + o.off * 0.7, BACK) * CFrame.Angles(shake * 0.05, 0, sway + shake * 0.09)
		local cf = lay * CFrame.new(shake * 0.02, LIFT - o.found, 0)
		o.cf = head * cf
		o.grip = o.cf.Position
		o.at = head * (lay * Vector3.new((o.lo.X + o.hi.X) / 2, (o.hi.Y - o.found + LIFT) / 2, 0))
		local shown = not o.gone and sink < 1
		put(o.piece, o.cf, Vector3.new(1 - 0.04 * o.tense, 1 + 0.08 * o.tense, 1 - 0.04 * o.tense) * SIZE, shown)
		local root = frame(seat, o.out, BACK)
		local held = o.found - 0.06
		for k, l in o.locks do -- left, right and in front of it
			local x = if k == 1 then o.lo.X * 0.85 elseif k == 2 then o.hi.X * 0.85 else (o.lo.X + o.hi.X) / 2
			local z = if k == 3 then o.lo.Z * 0.9 else 0
			lock(l, head * (root * Vector3.new(x * 1.15, -0.06, z * 1.3)), head * (cf * Vector3.new(x, held, z)), shown and k > o.tugs and o.off.Magnitude > 0.04)
		end
	end
end

function Property:update(dt: number)
	local ctx, view = self.ctx, self.view
	local state, t = ctx.state, ctx.t
	self:layer()
	local due = self.due
	if due and (ctx:act(due) or t > due.till) and self.due == due then
		self.due = nil
	end
	local step = math.min(dt, 0.1)
	for _, o in self.things do
		if not stuck(o) then
			o.tense = 0
			continue
		end
		local mine = self.hold ~= nil and self.hold.o == o
		local theirs = not mine and t - o.theirsAt < THEIRS
		if not mine and not (self.due and self.due.i == o.i) then
			o.p = state.p[o.i]
		end
		o.high += (self:height(o) - o.high) * math.min(1, dt * 10)
		local pull = if mine then self.hold.pull elseif theirs then 1 else 0
		o.tense += (pull * (0.35 + 0.65 * o.p) - o.tense) * math.min(1, dt * 12)
		local want = o.dir * (slid(o) + o.reach * 0.2 * pull)
		if self.calm then
			o.off = o.off:Lerp(want, 1 - math.exp(-dt * 14))
		else -- a spring: it stretches, and let go it wobbles back
			local k, zeta = 34, if mine or theirs then 0.55 else 0.2
			local n = math.ceil(step * 120)
			for _ = 1, n do
				local h = step / n
				o.v += ((want - o.off) * (k * k) - o.v * (2 * zeta * k)) * h
				o.off += o.v * h
			end
		end
		if view.hair and pull > 0 and not self.calm then -- the whole head of hair is tugged along
			view.hair:blow(self:head():VectorToWorldSpace(o.dir), 0.12 + 0.5 * o.tense)
		end
		local tugs = math.floor(o.p * TUGS + 1e-6)
		if tugs > o.tugs and tugs < TUGS then -- one lock lets go
			Sfx.play("suction_pop", o.at, 0.7, 1 + 0.2 * tugs)
			Fx.burst("hair", o.at, 5, nil, self.hair)
			o.v += o.dir * (if self.calm then 0 else 3)
			if mine then
				Input.haptic("pop")
				CameraRig.bob(0.004)
			end
		end
		o.tugs = tugs
	end
	if not view.dead and t - self.kickAt > 0.6 then
		if self.hold and stuck(self.hold.o) then
			view:lookAt(self.hold.o.at)
		elseif self:touched(REACH) then
			view:holdStill() -- (their head follows the hand: it would turn it away from under it)
		end
	end
	self:draw()
	self.glint = (self.glint or 0.3) - dt
	if self.glint <= 0 and not self.sinkAt then
		self.glint = 0.8
		self.turn = (self.turn or 0) % #self.things + 1
		local o = self.things[self.turn]
		if stuck(o) and o.tense < 0.05 then
			Fx.burst("sparkle", o.at, 2)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- The end

function Property:finish(outcome: string): number
	self.hold, self.due = nil, nil
	hush(self)
	if outcome == "found" then
		for _, o in self.things do
			self:popped(o, false) -- (if its last move never got here)
		end
		return 2.6
	end
	self.sinkAt = self.ctx.t -- they keep the rest
	return 1.6
end

function Property:cancel()
	hush(self)
	if self.view.onTargets == self.pose then
		self.view.onTargets = self.under
	end
	for _, o in self.things do
		o.tense = 0 -- (somebody may have layered on top of it since)
	end
end

return Property
