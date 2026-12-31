-- Phone call: they answer their phone and keep swinging that side of the head into your way. One smack and it is gone.
-- What it looks like and what the hands do (design/SURPRISES.md). Its rules: Shared.surprises.Phone; who moves how: Shared.PhoneMotion.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BodyPose = require(Shared:WaitForChild("BodyPose"))
local Config = require(Shared:WaitForChild("Config"))
local Motion = require(Shared:WaitForChild("PhoneMotion"))
local Client = script.Parent.Parent
local CameraRig = require(Client:WaitForChild("CameraRig"))
local Fx = require(Client:WaitForChild("Fx"))
local Input = require(Client:WaitForChild("Input"))
local Sfx = require(Client:WaitForChild("Sfx"))
local Tools = require(Client:WaitForChild("Tools"))
local Voice = require(Client:WaitForChild("Voice"))

local Phone = {}
Phone.__index = Phone

local PIECES = { "body", "lid", "light" }
local LIT, DIM = Color3.new(1, 1, 1), Color3.fromRGB(95, 75, 60) -- over the light's own yellow
local REACH, TOUCH = 0.6, 0.75 -- studs from the middle of the phone: a mouse, and a thumb or a stick
local FIRST, CALM, STEADY = 0.6, 0.3, 0.15 -- how much of a swing: in the lesson, with reduced motion, with their head in a hand
local RAD = math.pi / 180

local function flip(v: Vector3): Vector3 -- a turn, for the left ear
	return Vector3.new(v.X, -v.Y, -v.Z)
end

local ARMS = { R = Motion.ARMS, L = {} }
for name, a in Motion.ARMS do
	local function m(v: Vector3): Vector3
		return Vector3.new(-v.X, v.Y, v.Z)
	end
	ARMS.L[name] = { head = a.head, arm = BodyPose.mirror(a.arm), phone = CFrame.lookAlong(m(a.phone.Position), m(a.phone.LookVector), m(a.phone.UpVector)) }
end

function Phone.start(ctx)
	local view = ctx.view
	local cell = view.state.scalp[ctx.cell] or view.state.scalp[1]
	local self = setmetatable({
		ctx = ctx, view = view, ear = if view.decoded.positions[cell].X < 0 then "L" else "R", -- where the last snip was: the same for everybody
		calm = GuiService.ReducedMotionEnabled, facing = "swing", quiet = 1, o = {}, free = { arms = {} }, parts = {},
		last = if ctx.t < 1 then -1 else ctx.t, -- (whoever comes later has not missed the ringing)
		hit = if ctx.state.smacked then -100 else nil, -- when it was smacked
	}, Phone)
	self.size = (if ctx.teach then FIRST else 1) * (if self.calm then CALM else 1)
	for _, name in PIECES do
		local part = ctx:prop("PhoneCall:" .. name)
		self.parts[name] = { part = part, size = part.Size, off = part.PivotOffset.Position }
	end
	self.parts.light.part.Material = Enum.Material.Neon
	self.pose = function(dt: number)
		local head = view.bones[view.iHead]
		if self.o.from and not view.heldTilt and head and head.tr then -- the talking face tips the head to the left: away from a phone on the right
			head.tr *= Vector3.new(1, 1, 0)
		end
		if self.under then
			self.under(dt)
		end
		self:targets(dt)
	end
	self:layer()
	return self
end

-- On top of what Reactions does to the bones, also if that only starts later.
function Phone:layer()
	if self.view.onTargets ~= self.pose then
		self.under, self.view.onTargets = self.view.onTargets, self.pose
	end
end

function Phone:now()
	local t = self.ctx.t
	return if self.hit then Motion.after(t - self.hit, self.hit, self.facing, self.size, self.calm, self.o) else Motion.at(t, self.facing, self.size, self.calm, self.o)
end

-- How far the head or the chest has moved, whichever it rides on (data space).
function Phone:carrier(a): CFrame
	local view = self.view
	return view.bones[if a.head then view.iHead else view.iChest or view.iHead].dl
end

-- Every frame, on the bone targets, before they move.
function Phone:targets(dt: number)
	local view, o, left = self.view, self:now(), self.ear == "L"
	self.quiet += ((if view.heldTilt or view.steady then STEADY else 1) - self.quiet) * math.min(1, dt * 8)
	for i, turn in { [view.iChest or 0] = o.chest, [view.iNeck or 0] = o.neck, [view.iHead or 0] = o.head } do
		local e = view.bones[i]
		if e and e.tr then
			e.tr += (if left then flip(turn) else turn) * (RAD * self.quiet)
		end
	end
	for name, side in if o.cross > 0 then { BrowL = -1, BrowR = 1 } else {} do
		local e = view.bones[view.boneIndex[name] or 0]
		if e and e.tr then
			e.tr += Vector3.new(0, 0, side * 20 * RAD * o.cross)
			e.tp += Vector3.new(0, -0.03 * o.cross, 0)
		end
	end
	if o.face == "happy" then
		if self.face ~= "happy" then
			view:express("happy", 0.8)
		end
		self.face = o.face
	elseif o.face == "idle" then
		self.face = nil -- (their line may still be on)
	elseif view.expr == "idle" or view.expr == self.face then -- (not over a real wince)
		self.face = o.face
		view:express(o.face, 0.25)
	end

	local rig = view.body and view.body.rig
	if not rig or view.motion then
		return
	elseif not o.from then
		self:letGo()
		return
	end
	local ends = {}
	for i, name in { o.from, o.to } do
		local a = ARMS[self.ear][name]
		local on, q = self:carrier(a), a.arm
		local r = on.Rotation
		ends[i] = { on * q.at, r * q.pole, r * q.fingers, r * q.palm, q.grip }
	end
	local a, b, k = ends[1], ends[2], o.k
	local grip = {}
	for i, g in a[5] do
		grip[i] = g + (b[5][i] - g) * k
	end
	self.free.arms[self.ear] = BodyPose.arm(a[1]:Lerp(b[1], k), a[2]:Lerp(b[2], k), a[3]:Lerp(b[3], k), a[4]:Lerp(b[4], k), grip, "seat")
	rig.free = self.free
	if o.to == "EAR" then -- on its own spring the hand trails the ear in a swing
		local own = rig.arms[self.ear]
		local pin = if o.from == "EAR" then 1 else k * k
		own.p, own.v = own.p:Lerp(b[1], pin), own.v * (1 - pin)
	end
end

function Phone:letGo()
	local rig = self.view.body and self.view.body.rig
	if rig and rig.free == self.free then
		rig.free = nil
	end
end

-- The phone in the hand (the world).
function Phone:held(o): CFrame
	local ends = {}
	for i, name in { o.from or "SHOW", o.from and o.to or "SHOW" } do
		local a = ARMS[self.ear][name]
		ends[i] = self:carrier(a) * a.phone
	end
	return self.view.cf * ends[1]:Lerp(ends[2], o.k) * CFrame.Angles(0, 0, o.shake * RAD)
end

function Phone:place(cf: CFrame, lid: number, size: number, lit: boolean)
	local turned = cf * CFrame.Angles(lid * RAD, 0, 0)
	for name, p in self.parts do
		if p.k ~= size then
			p.k = size
			p.part.Size, p.part.Transparency = p.size * math.max(size, 0.01), if size > 0 then 0 else 1
			p.part.PivotOffset = CFrame.new(p.off * math.max(size, 0.01))
		end
		p.part:PivotTo(if name == "body" then cf else turned)
	end
	self.parts.light.part.Color = if lit then LIT else DIM
	self.cf, self.lid = cf, lid
end

-- Their hinge is at the ear; shut, the phone hangs below it.
function Phone:middle(): Vector3
	return if self.lid < -90 then self.cf * Vector3.new(0, -0.45, 0) else self.cf.Position
end

function Phone:there(): boolean
	local t, rules = self.ctx.t, self.ctx.def
	return not self.hit and self.cf ~= nil and t >= rules.FROM and t < rules.TILL
end

-- Where this player's camera is, seen from them: which way to swing so that the phone is in the way.
function Phone:pick()
	local eye = self.view.cf:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
	local side = if self.ear == "L" then -eye.X else eye.X
	self.facing = if side > math.abs(eye.Z) then "swing_side" elseif eye.Z > 0 then "swing_back" else "swing"
end

local function settle(view, secs: number) -- no blade on them and no hand is a slap until then
	local r = view.reaction
	if r then
		r.settleUntil = math.max(r.settleUntil or 0, os.clock() + secs)
	end
end

function Phone:noises(from: number, to: number)
	local view = self.view
	local function at(when: number): boolean
		return when > from and when <= to
	end
	if to < Motion.ANSWER + 0.1 then
		for _, ring in { 0, 0.8, 1.6 } do
			if at(ring) then
				Sfx.play("phone_ring", self.cf.Position, 0.55)
			end
		end
	end
	if at(Motion.ANSWER) then
		Sfx.play("phone_open", self.cf.Position, 1.6)
	elseif at(Motion.CALL) then
		Tools.popText(view:headPosition() + Vector3.new(0, 1.3, 0), "HELLO?!")
	elseif at(Motion.DONE + 0.38) then
		Sfx.play("phone_shut", self.cf.Position, 1.2)
	end
	for i = 0, Motion.SWINGS - 1 do
		local start = Motion.CALL + i * Motion.EACH
		if at(start) then
			self:pick()
			Sfx.play("whoosh", self.cf.Position, 0.3, 0.8)
			Voice.say(view, nil, 0.9)
			settle(view, 0.35)
		elseif at(start + Motion.BACK) then
			settle(view, 0.45)
			self.line = Sfx.play("phone_talk", self.cf.Position, 0.6, 0.9 + 0.08 * (i % 4)) -- the other end answers
		end
	end
end

-- After the smack.
function Phone:clatter(from: number, to: number)
	local p = self.cf.Position
	if from < Motion.LAND and to >= Motion.LAND then
		Sfx.play("phone_clatter", p, 1.4)
		Tools.popText(p + Vector3.new(0, 0.6, 0), "CLACK!")
	elseif from < Motion.HOP and to >= Motion.HOP then
		Sfx.play("phone_clatter", p, 0.6, 1.3)
	end
end

function Phone:update(dt: number)
	local ctx, view = self.ctx, self.view
	self:layer()
	local o, t = self:now(), ctx.t
	if self.hit then
		local s = t - self.hit
		if self.from then
			local cf, lid, size = Motion.fall(self.from, s, self.calm)
			self:place(Config.CHAIRS[ctx.chair] * cf, lid, size, true)
			self:clatter(self.last - self.hit, s)
		else
			self:place(view.cf, 0, 0, false) -- (redrawn just after it)
		end
		if s > 0.35 and s < Motion.UP then
			view:lookAt(self:held(o).Position)
		end
	else
		self:place(self:held(o), o.lid, o.phone, o.light)
		if t < Motion.CALL or t >= Motion.DONE then
			view:lookAt(self.cf.Position)
		end
		self:noises(self.last, t)
	end
	self.last = t
end

function Phone:hush() -- the other end stops mid-word
	if self.line then
		self.line:Destroy()
		self.line = nil
	end
end

function Phone:smacked(mine: boolean)
	if self.hit then
		return
	end
	self.hit, self.last = self.ctx.t, self.ctx.t
	settle(self.view, 0.6)
	self:hush()
	if not self.cf then
		return
	end
	self.from = Config.CHAIRS[self.ctx.chair]:ToObjectSpace(self.cf)
	local at = self:middle()
	Sfx.play("phone_smack", at, 1.8)
	Sfx.play("drop", at, 0.9, 1.7) -- (its body: the smack alone is one click of 20 ms)
	Sfx.play("whoosh", at, 0.25, 1.4) -- (quiet: at 0.6 it covered the smack)
	Fx.burst("stars", at, 6)
	Tools.popText(at, "SMACK!")
	if mine then
		CameraRig.shake(0.25)
		Input.haptic("soft")
	end
end

function Phone:onAct(a, mine: boolean)
	if a then
		self:smacked(mine)
	elseif not self.ctx.state.smacked then -- it did not count: back to the ear
		self.hit, self.from = nil, nil
	end
end

-- A click, a tap or RT on it, or a held sweep across it.
function Phone:hand(ray: Ray?, pressed: boolean, dt: number, glove): (Vector3?, string?)
	if not ray or not self:there() then
		return nil
	end
	local at = self:middle()
	local reach = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then REACH else TOUCH
	if (ray:ClosestPoint(at) - at).Magnitude > reach or not self.ctx:act({ k = "smack" }) then
		return nil
	end
	return at, "slap_follow_through"
end

-- Every slap goes to the phone while it is out, wherever on them it lands.
function Phone:smackable(): (Vector3?, number?, boolean?)
	if self:there() then
		return self:middle(), REACH, true
	end
	return nil
end

function Phone:smack()
	self.ctx:act({ k = "smack" })
end

function Phone:point(): (Vector3?, number?, string?, number?)
	if self:there() then
		return self:middle(), REACH, "SMACK", 1
	end
	return nil
end

function Phone:finish(outcome: string): number
	if outcome == "smacked" then
		self:smacked(false) -- (if its move never got here)
		return math.max(0, 2.7 - (self.ctx.t - self.hit))
	end
	return math.max(0, Motion.OVER - self.ctx.t)
end

function Phone:cancel()
	if self.view.onTargets == self.pose then
		self.view.onTargets = self.under
	end
	self:hush()
	self.targets = function() end -- (somebody may have layered on top of it since)
	self:letGo()
end

return Phone
