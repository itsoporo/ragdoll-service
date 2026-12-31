-- Gait: plays a shared/Motion plan on a CustomerView: in by the door or out of the line, down into the chair, up and away.
-- Goes by the clock, so every client shows the same step and a late joiner starts in the middle. view.motion = the one playing;
-- CustomerView asks it for the root and the spin, everything on the customer (hair, jelly, hat) follows from there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Motion = require(Shared:WaitForChild("Motion"))
local Net = require(Shared:WaitForChild("Net"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Gait = {}
Gait.__index = Gait

local room = Net.get().Op.Parent -- "Chair" = the chair everybody works with

local function play(view, plan, elapsed: number, kind: string, done: (() -> ())?)
	local self = setmetatable({ plan = plan, start = os.clock() - elapsed, kind = kind, done = done, o = {}, steps = 0 }, Gait)
	if kind ~= "leave" then -- (whoever leaves is swung round from where they face)
		plan.sample(elapsed, self.o)
		view.spin, view.spinV, self.steps = self.o.spin, 0, self.o.steps
	end
	if view.motion then
		view.motion:stop(view)
	end
	view.motion = self
	view:_frame(0, 1, false) -- there at once: they were built sitting in the chair
end

-- Without a body there is nobody to walk: the bust just appears, as before. elapsed = seconds since they set off;
-- queue = the seat outside they came from (nil = in by the door).
function Gait.arrive(view, elapsed: number, queue: number?)
	local plan = Motion.arrive(view.chair, room:GetAttribute("Chair"), view.personality, queue)
	if view.body and elapsed < plan.total then
		play(view, plan, elapsed, "arrive")
		view.motion.outside = queue ~= nil
	end
end

-- In the line, on seat n; there(m) = somebody waits on seat m. All go by the same clock, so neighbours act together.
function Gait.wait(view, n: number, there: ((m: number) -> boolean)?)
	if view.body then
		play(view, Motion.wait(n, there), os.clock(), "wait")
		view.motion.outside = true
	end
end

-- Up and out; done() when they are through the door, or at once if they never sat down.
function Gait.leave(view, angry: boolean?, done: () -> ())
	if view.dead or not view.body or view.motion then
		done()
		return
	end
	play(view, Motion.leave(view.chair, room:GetAttribute("Chair"), if angry then "angry" else view.personality), 0, "leave", done)
	if view.extras then
		view.extras:hat(true)
	end
end

-- From CustomerView:_frame, after the bone targets.
function Gait:step(view)
	local plan, o, body = self.plan, self.o, view.body
	local t = os.clock() - self.start
	local sat, rooted = o.landed, o.root ~= nil
	plan.sample(t, o)
	self.root, self.spin = o.root, o.spin
	self.sits = if plan.bench and t < (plan.up or math.huge) then plan.bench else plan.chair
	body.rig.free = o.free

	for i, turn in { [view.iChest or 0] = o.chest, [view.iNeck or 0] = o.neck, [view.iHead or 0] = o.head } do
		local e = view.bones[i]
		if e and e.tr then
			e.tr += turn
		end
	end

	-- the cape goes on as the chair swings them round, and stays behind when they get up
	local bare = if self.kind == "arrive" then o.spin > 1.6 else self.kind == "wait" or o.root ~= nil
	local up = o.root ~= nil and not o.landed
	if bare ~= self.bare then
		if self.bare ~= nil then
			Sfx.play("whoosh", view:headPosition(), 0.5, 1.2)
		end
		self.bare = bare
		body:setOut(bare)
	end

	if o.face then
		view:express(o.face, 0.25)
	end
	if o.prop then
		if not self.phone then
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = "Phone", Motion.PHONE, Color3.fromRGB(44, 42, 58), Enum.Material.SmoothPlastic
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = view.model
			self.phone = p
		end
		self.phone.CFrame = view.cf * Motion.phone(body.rig.arms.R)
		view:lookAt(o.look or self.phone.Position)
	elseif self.phone then
		self.phone:Destroy()
		self.phone = nil
	end
	if up then
		view:lookAt(o.root * Vector3.new(0, 2.4, -9)) -- where they are going
	elseif self.watch and not o.prop and not self.watch.dead then
		view:lookAt(self.watch:headPosition())
	elseif o.look then
		view:lookAt(o.look)
	end

	if o.steps > self.steps and o.steps < 1000 then
		Sfx.play("drop", (o.root or view.cf) * Vector3.new(0, -2.6, 0), 0.16, 1.5 + (o.steps % 2) * 0.12)
	end
	self.steps = o.steps
	if self.kind == "arrive" then
		if o.landed and not sat then -- plop: the head carries on down, the arms fly up
			Sfx.play("boing", view:headPosition(), 0.5, 0.8)
			view:_impulse(view.headC, Vector3.new(0, -7, 6), 1)
		end
		if rooted and not o.root and view.soft then
			view.soft:shock(view:headPosition(), Vector3.new(0, -9, 0))
		end
	end
	if o.done and self.kind == "leave" then
		if self.done then
			task.defer(self.done) -- it destroys the view, which is in the middle of a frame
			self.done = nil
		end
	elseif o.done then
		self:stop(view)
	end
end

-- Whoever is on the way in sits there now.
function Gait.finish(view)
	local m = view.motion
	if m and m.kind == "arrive" then
		m.start = os.clock() - m.plan.total - 0.01
		view.spin, view.spinV = 0, 0
		view:_frame(0, 1, false)
	end
end

-- Hand them back to the chair (or to the next plan).
function Gait:stop(view)
	view.motion, view.body.rig.free = nil, nil
	if self.phone then
		self.phone:Destroy()
	end
	view.body:setOut(false)
end

return Gait
