-- Motion: customers on their feet, without Instances: the way in from the door (or the seats outside) to the chair, sitting
-- down, getting up, the way out, and what people do in the line. A plan is made once; `plan.sample(t, o)` fills `o` for any
-- time t, so a late joiner only needs to know how long ago the walk began. client/Gait plays it on a CustomerView;
-- tools/blender/render_walk.py draws the sheets from this very file.
--   o.root  = where the customer's data space is in the world; nil = sitting in their chair
--   o.spin  = how far that chair is turned (the salon's own, also while they are elsewhere)
--   o.free  = what BodyPose's Rig takes as `rig.free`: { R / L = { foot = ankle, pole, turn }, arms = { R, L }? }, data space
--   o.chest / o.neck / o.head = extra turn of those joints (radians); the springs of the head rig carry them out
--   in the line outside also o.act (its name), o.face = expression, o.look = the point they look at, o.prop = what the right hand holds
--   o.steps = footfalls so far, o.s = studs walked, o.landed = in the chair, o.done = over
-- The chair meets people with its back to the stylist (spin pi): they come round behind it, drop in and are swung to the front.
local BodyPose = require(script.Parent:WaitForChild("BodyPose"))
local Chairs = require(script.Parent:WaitForChild("Chairs"))
local Config = require(script.Parent:WaitForChild("Config"))
local Street = require(script.Parent:WaitForChild("Street"))

local Motion = {}

local V = Vector3.new
local RAD, PI = math.pi / 180, math.pi
local sin, cos, clamp, min, max, abs, floor = math.sin, math.cos, math.clamp, math.min, math.max, math.abs, math.floor
local SIDES = { R = 1, L = -1 }

-- Seconds. IN and QUEUE are what the server waits before the clock starts (Shift).
Motion.IN, Motion.QUEUE, Motion.OUT = 6.6, 8.2, 5.6

-- From setting off to sitting at chair i (queue = from a seat in the line): the far bay's longer aisle takes longer, at the
-- pace of the others.
function Motion.walkSecs(i: number, queue: any?): number
	local way = Config.walkPath(i)
	local extra = math.max(0, math.abs(way[#way - 2].X) - 13.5) / 8
	return (if queue then Motion.QUEUE else Motion.IN) + extra
end
local RISE, SIT, SETTLE, SWIVEL = 0.85, 0.8, 0.95, 0.5

local HIP = V(0, -1.02, 0.25) -- hip line in data space
local ANKLE = BodyPose.ANKLE
local STAND = 3.8 -- hip over ankle on straight-ish legs (4.12 long)
local STANCE = 0.58 -- a foot is down from 0.58 of a step before the body is over it to 0.58 after
local ROUND = 2.4 -- how early corners are cut
local HEEL, BALL = V(0, -0.45, 0.3), V(0, -0.45, -0.5) -- what a tilted shoe turns about, from the ankle

-- How somebody walks: foot lift, bob and sway in studs, roll / lean / hunch in degrees, arm swing, elbows out, step length.
local STYLES = {
	chatty = { lift = 0.75, bob = 0.17, sway = 0.2, roll = 5, lean = -3, hunch = 0, arm = 1, out = 0.1, step = 3 },
	ticklish = { lift = 1.05, bob = 0.28, sway = 0.14, roll = 7, lean = -4, hunch = 4, arm = 1.25, out = 0.45, step = 2.6 }, -- skips
	chill = { lift = 0.55, bob = 0.12, sway = 0.34, roll = 9, lean = 7, hunch = -3, arm = 0.75, out = 0.15, step = 3.3 }, -- leans back
	sleepy = { lift = 0.3, bob = 0.1, sway = 0.36, roll = 8, lean = -7, hunch = -14, arm = 0.3, out = -0.05, step = 2.5 }, -- shuffles
	vip = { lift = 1.15, bob = 0.14, sway = 0.12, roll = 3, lean = 4, hunch = 6, arm = 0.6, out = 0.75, step = 2.8 }, -- prances
	angry = { lift = 1.0, bob = 0.24, sway = 0.24, roll = 8, lean = -10, hunch = -4, arm = 1.2, out = 0.3, step = 2.7 }, -- stomps
}

local function lerp(a, b, k: number)
	return a + (b - a) * k
end

local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function wrap(a: number): number
	return (a + PI) % (2 * PI) - PI
end

----------------------------------------------------------------------------------------------------
-- The way: a polyline with its corners rounded by averaging it over 2w studs, exactly (J is its running integral), so the
-- heading never jumps.

local function track(points: { Vector3 })
	local at, J = { 0 }, { Vector3.zero }
	for i = 2, #points do
		local d = (points[i] - points[i - 1]).Magnitude
		at[i] = at[i - 1] + d
		J[i] = J[i - 1] + (points[i] + points[i - 1]) * (d / 2)
	end
	return { P = points, at = at, J = J, len = at[#at] }
end

local function on(tr: any, s: number): (Vector3, Vector3) -- the point s studs along, and the integral up to it
	s = clamp(s, 0, tr.len)
	local i = 1
	while i < #tr.at - 1 and tr.at[i + 1] < s do
		i += 1
	end
	local p, d = tr.P[i], s - tr.at[i]
	local dir = (tr.P[i + 1] - p) / (tr.at[i + 1] - tr.at[i])
	return p + dir * d, tr.J[i] + p * d + dir * (d * d / 2)
end

local function along(tr: any, s: number): (Vector3, number) -- place, heading (yaw of someone facing along it)
	s = clamp(s, 0, tr.len)
	local w = clamp(min(s, tr.len - s), 0.05, ROUND)
	local a, ja = on(tr, s - w)
	local b, jb = on(tr, s + w)
	local d = b - a
	return if w > 0.05 then (jb - ja) / (2 * w) else (on(tr, s)), math.atan2(-d.X, -d.Z) -- the very ends are straight
end

----------------------------------------------------------------------------------------------------
-- Walking: everything is a function of s, how far the body has got, so feet stay put on the floor at any speed.

-- points = floor waypoints; T = seconds; from / to = { yaw, x = feet apart } when that end is a standstill, nil = full stride
local function walk(points: { Vector3 }, T: number, style, from, to)
	local tr = track(points)
	local A, D = if from then 1.4 else 0, if to then 2.2 else 0
	local n = max(2, math.round(tr.len / style.step))
	return { tr = tr, T = T, A = A, D = D, v = (tr.len + A + D) / T, step = tr.len / n, style = style, from = from, to = to }
end

local function heading(w: any, s: number): number
	local _, yaw = along(w.tr, s)
	if w.from then
		yaw = w.from.yaw + wrap(yaw - w.from.yaw) * smooth(0, 2.6, s)
	end
	if w.to then
		yaw += wrap(w.to.yaw - yaw) * smooth(w.tr.len - 3, w.tr.len - 0.3, s)
	end
	return yaw
end

local function progress(w: any, t: number): (number, number) -- studs, share of full speed
	local t1, t2 = 2 * w.A / w.v, w.T - 2 * w.D / w.v
	if t < t1 then
		local r = max(t, 0) / t1
		return w.A * r * r, r
	elseif t < t2 then
		return w.A + w.v * (t - t1), 1
	elseif w.D == 0 then
		return w.tr.len, 1
	end
	local r = max(w.T - t, 0) / (w.T - t2)
	return w.tr.len - w.D * r * r, r
end

-- Where the ankle of a side is when the body is s along: world place, yaw, pitch.
local function footAt(w: any, side: string, s: number, g: number): (Vector3, number, number)
	local L, len, st = w.step, w.tr.len, w.style
	local o = if side == "R" then 0 else 1
	local u = (s / L - o) / 2
	local a = floor(u + 0.5)
	local d = (u - a) * 2 -- steps the body is past this foot's nearest print
	if d < -STANCE then
		a, d = a - 1, d + 2
	end
	local function print_(k: number): (Vector3, number)
		local at = clamp((2 * k + o) * L, 0, len)
		local p, yaw = along(w.tr, at), heading(w, at)
		local x = if at <= 0 and w.from then w.from.x elseif at >= len - 1e-6 and w.to then w.to.x else 0.36 -- (2k + o) L can land a hair short of len
		return p + V(cos(yaw), 0, -sin(yaw)) * (x * SIDES[side]), yaw
	end
	local p, yaw = print_(a)
	local pitch = (16 * smooth(-0.3, -STANCE, d) - 30 * smooth(0.2, STANCE, d)) * g
	if d > STANCE and (2 * a + o) * L < len - 1e-6 then
		local q, yaw2 = print_(a + 1)
		local lo, hi = max((2 * a + o + STANCE) * L, 0), min((2 * a + o + 2 - STANCE) * L, len)
		local k = clamp((s - lo) / (hi - lo), 0, 1)
		local lift = st.lift * min(1, (q - p).Magnitude / L) -- a little shuffle does not need a big one
		p = lerp(p, q, smooth(0, 1, k)) + V(0, lift * sin(PI * k ^ 0.85), 0)
		yaw += wrap(yaw2 - yaw) * k
		pitch = (lerp(-30, 16, smooth(0.15, 0.9, k)) - 12 * sin(PI * k)) * g
	elseif d > STANCE then
		pitch = 0
	end
	-- a tilted shoe stands on its heel or its ball
	local pivot = if pitch > 0 then HEEL else BALL
	local turn = CFrame.Angles(0, yaw, 0)
	return p + V(0, ANKLE, 0) + turn * (pivot - CFrame.Angles(pitch * RAD, 0, 0) * pivot), yaw, pitch
end

local function hang(side: string, fwd: number, st)
	local k = SIDES[side]
	return BodyPose.arm(
		V(k * (1.46 + st.out), -1.55 + 0.42 * abs(fwd) + st.out * 0.5, -0.05 - 1.25 * fwd),
		V(k * (0.35 + st.out), -0.3, 1),
		V(k * st.out * 0.8, -1, -0.15 - 0.5 * fwd), V(-k, -st.out * 0.6, 0.1), BodyPose.GRIP.relax)
end

local function stride(w: any, t: number, o: any)
	local s, g = progress(w, t)
	local st = w.style
	local a = PI * s / w.step -- one step = pi; right foot under the body at a = 0
	local sway, swing = cos(a), sin(a)
	local p, yaw = along(w.tr, s), heading(w, s)
	local side = V(cos(yaw), 0, -sin(yaw))
	local hip = p + side * (g * st.sway * sway) + V(0, ANKLE + STAND - 0.14 * g + g * st.bob * cos(2 * a), 0)
	o.root = CFrame.new(hip) * CFrame.Angles(0, yaw - g * swing * 7 * RAD, 0) * CFrame.Angles(g * st.lean * RAD, 0, -g * st.roll * sway * RAD) * CFrame.new(-HIP)
	local inv = o.root:Inverse()
	for name in SIDES do
		local at, turn, pitch = footAt(w, name, s, g)
		o.free[name] = {
			foot = inv * at, pole = V(0.12 * SIDES[name], 0.1, -1),
			turn = inv.Rotation * CFrame.Angles(0, turn, 0) * CFrame.Angles(pitch * RAD, 0, 0),
		}
	end
	o.free.arms = { R = hang("R", g * swing * st.arm, st), L = hang("L", -g * swing * st.arm, st) }
	-- the shoulders turn against the hips, the head bobs a beat late and stays roughly level
	o.chest = V(st.hunch * 0.6 * RAD, g * swing * 16 * RAD, g * st.roll * sway * 0.9 * RAD)
	o.neck = V(st.hunch * 0.5 * RAD, -g * swing * 6 * RAD, g * st.roll * sway * 0.7 * RAD)
	o.head = V((-st.lean * 0.5 * g + g * st.bob * 40 * cos(2 * a - 1.1)) * RAD, 0, -g * st.roll * cos(a - 0.9) * RAD)
	o.steps, o.s = floor(s / w.step + STANCE), s
end

----------------------------------------------------------------------------------------------------
-- Down and up. S = the seat frame, facing where they get off.

local APART = 0.62 -- feet of somebody standing in front of a chair

local function raised(chair): boolean -- it has a foot rest to step down from
	return chair.stand < -2.5
end

-- Hips between seat (up = 0) and standing (up = 1): back = 0 on the seat .. 1 over the feet; pitch in degrees, + = back.
local function bend(chair, S: CFrame, up: number, back: number, pitch: number): CFrame
	local hip = V(0, lerp(HIP.Y, chair.floor + ANKLE + STAND, up), lerp(HIP.Z, chair.stand, back))
	return S * CFrame.new(hip) * CFrame.Angles(pitch * RAD, 0, 0) * CFrame.new(-HIP)
end

-- k: 0 = on the floor where they stand, 1 = the way they sit in this chair (its `sit`, as BodyPose has it), by way of the air
local function legs(o, chair, S: CFrame?, up: number, kR: number, kL: number, high: number)
	local inv = if S then o.root:Inverse() * S else CFrame.identity
	for name, m in SIDES do
		local k = if name == "R" then kR else kL
		local l, ankle, knee, tuck = BodyPose.legOf(chair.sit, name)
		local at = lerp(V(APART * m, chair.floor + ANKLE, chair.stand), ankle:Lerp(tuck, BodyPose.turned(o.spin)), k) + V(0, high, -0.5 * high) * sin(PI * k)
		o.free[name] = {
			foot = inv * at,
			pole = lerp(knee, V(0.12 * m, 0.1, -1), up),
			turn = inv.Rotation * BodyPose.shoe(name, l.toes * k + high * 26 * sin(PI * k), l.out * k),
		}
	end
end

local function reach(k: number, side: string, a: number) -- arms out in front for balance, a = 0..1
	return BodyPose.arm(
		V(k * lerp(1.5, 1.25, a), lerp(-1.4, 0.75, a), lerp(-0.1, -1.95, a)), V(k * 0.8, -0.7, 0.5),
		V(k * 0.25, lerp(-1, 0.35, a), lerp(-0.2, -1, a)), V(-k * (1 - a), -a, 0), if a > 0.4 then BodyPose.GRIP.splay else BodyPose.GRIP.relax)
end

local function sit(chair, S: CFrame, x: number, o) -- x = 0..1 over SIT; the seat comes at 0.7
	local f = clamp((x - 0.14) / 0.56, 0, 1)
	local after = clamp((x - 0.7) / 0.3, 0, 1)
	local bounce = abs(sin(after * 2 * PI)) * (1 - after)
	local up = 1 - 0.1 * smooth(0, 0.14, x) -- a small dip first, then gravity
	up = up * (1 - f ^ 1.8) + 0.05 * bounce
	local pitch = -34 * sin(PI * min(f, 1) ^ 0.8) + 9 * sin(PI * after)
	o.root = bend(chair, S, up, 1 - smooth(0, 0.92, f), pitch)
	local kick = max(0, x - 0.7) * SIT / 0.5 -- the legs fly up as the seat hits, and land where the chair wants them
	legs(o, chair, S, up, clamp(kick, 0, 1), clamp(kick - 0.16, 0, 1), 0.75)
	local a = sin(PI * clamp(f * 0.9, 0, 1))
	o.free.arms = if x < 0.7 then { R = reach(1, "R", a), L = reach(-1, "L", a) } else nil
	o.chest = V(-pitch * 0.25 * RAD, 0, 0)
	o.neck = V(-pitch * 0.2 * RAD, 0, 0)
	o.head = V(-pitch * 0.3 * RAD, 24 * RAD * (1 - smooth(0.2, 0.5, x)), 0) -- a look over the shoulder for the seat
	o.landed = x >= 0.7
end

local function rise(chair, S: CFrame, x: number, o) -- x = 0..1 over RISE
	local lean = smooth(0.08, 0.4, x) * (1 - smooth(0.45, 0.95, x))
	local rock = sin(PI * clamp(x / 0.2, 0, 1)) -- winds up backwards first
	local up = smooth(0.34, 0.9, x) + 0.045 * sin(PI * clamp((x - 0.8) / 0.2, 0, 1))
	local pitch = 7 * rock - 38 * lean
	o.root = bend(chair, S, up, smooth(0.22, 0.8, x), pitch)
	local down = clamp(x / 0.24, 0, 1) -- the feet hop down first
	legs(o, chair, S, up, 1 - down, 1 - clamp((x - 0.07) / 0.24, 0, 1), if raised(chair) then 0.4 else 0.12)
	local a = sin(PI * clamp((x - 0.2) / 0.75, 0, 1))
	o.free.arms = if x > 0.2 then { R = reach(1, "R", a), L = reach(-1, "L", a) } else nil
	o.chest = V(-6 * lean * RAD, 0, 0)
	o.neck = V(10 * lean * RAD, 0, 0)
	o.head = V(16 * lean * RAD, 0, 0)
end

----------------------------------------------------------------------------------------------------
-- Plans

local function clear(o)
	o.root, o.free, o.spin, o.steps, o.s, o.landed, o.done = nil, { arms = nil }, nil, 0, nil, false, false
	o.chest, o.neck, o.head = Vector3.zero, Vector3.zero, Vector3.zero
end

local function seatOf(i: number, spin: number): CFrame
	return Config.CHAIRS[i] * CFrame.Angles(0, spin, 0)
end

local function flat(p: Vector3): Vector3
	return V(p.X, 0, p.Z)
end

-- The floor under somebody standing in front of a chair, and what walk() needs to stop or start there.
local function stop(chair, S: CFrame): (Vector3, { yaw: number, x: number })
	return flat(S * V(0, 0, chair.stand)), { yaw = math.atan2(-S.LookVector.X, -S.LookVector.Z), x = APART }
end

-- Down the aisle beside chair i and round behind it. lane: + = out of the way of whoever comes the other way.
local function aisle(i: number, lane: number): { Vector3 }
	local way = Config.walkPath(i)
	local out = if way[#way - 2].X > Config.CHAIRS[i].X then 1 else -1
	local list = {}
	for k = 2, #way - 2 do -- between the door and the turn behind the chair
		list[k - 1] = way[k] + V(lane * out, 0, 0)
	end
	return list
end

local function styleFor(who: string?)
	return STYLES[who or "chatty"] or STYLES.chatty
end

-- chairId = shared/Chairs id. who = personality. queue = seat in Street.SEATS they start from, nil = the door.
function Motion.arrive(i: number, chairId: string?, who: string?, queue: number?)
	local chair, S = Chairs.get(chairId), seatOf(i, PI)
	local goal, to = stop(chair, S)
	local way = aisle(i, -0.6)
	local points = { Street.INSIDE }
	table.move(way, 1, #way, 2, points)
	table.insert(points, goal)
	local seat = queue and Street.SEATS[queue]
	local from, bench
	if seat then
		bench = Chairs.get(seat.chair)
		local p
		p, from = stop(bench, seat.at)
		points = { p, p + V(0, 0, -0.9), flat(Street.DOOR) + V(0, 0, -2.2), Street.INSIDE }
		table.move(way, 1, #way, 5, points)
		table.insert(points, goal)
	end
	local total, up = Motion.walkSecs(i, seat), if seat then RISE else 0
	local w = walk(points, total - up - SIT - SETTLE, styleFor(who), from, to)
	local plan = { total = total, walk = w, chair = chairId, bench = seat and seat.chair, up = up } -- they stand on the bench's terms until `up`
	function plan.sample(t: number, o)
		clear(o)
		o.spin = PI
		if t < up then
			rise(bench, seat.at, max(t, 0) / RISE, o)
		elseif t < up + w.T then
			stride(w, t - up, o)
		elseif t < up + w.T + SIT then
			o.steps = 1e3
			sit(chair, S, (t - up - w.T) / SIT, o)
		else
			local x = t - up - w.T - SIT
			local kick = (x + SIT * 0.3) / 0.5
			o.landed, o.done, o.steps = true, t >= total, 1e3
			o.spin = PI * (1 - smooth(0.05, 0.75, x))
			legs(o, chair, nil, 0, clamp(kick, 0, 1), clamp(kick - 0.16, 0, 1), 0.75)
		end
	end
	return plan
end

-- shortcut: whoever comes in to chair 2 or 3 meanwhile passes 1.2 studs off and brushes shoulders; widen the aisles in
-- Config.walkPath if it shows.
function Motion.leave(i: number, chairId: string?, who: string?)
	local chair, S = Chairs.get(chairId), seatOf(i, PI)
	local start, from = stop(chair, S)
	local way = aisle(i, 0.6)
	if Config.CHAIRS[i].X == 0 then -- the middle chair has an aisle on both sides: in by one, out by the other
		for k, p in way do
			way[k] = V(-p.X, 0, p.Z)
		end
	end
	local out = Motion.OUT + Motion.walkSecs(i) - Motion.IN
	local points = { start }
	for k = #way, 1, -1 do
		table.insert(points, way[k])
	end
	table.insert(points, Street.INSIDE)
	local w = walk(points, out - SWIVEL - RISE, styleFor(who), from, nil)
	local plan = { total = out, walk = w, chair = chairId }
	function plan.sample(t: number, o)
		clear(o)
		o.spin = PI * smooth(0, SWIVEL * 0.7, t) -- (the chair's spring runs a little behind)
		if t < SWIVEL then
			o.free, o.landed = nil, true
		elseif t < SWIVEL + RISE then
			rise(chair, S, (t - SWIVEL) / RISE, o)
		else
			stride(w, t - SWIVEL - RISE, o)
			o.done = t >= plan.total
		end
	end
	return plan
end

-- Somebody the salon never served (client/Montage): stands at points[1], turned to `yaw`, until t = 0, then goes along the points.
function Motion.stroll(points: { Vector3 }, secs: number, who: string?, yaw: number)
	local w = walk(points, secs, styleFor(who), { yaw = yaw, x = APART }, nil)
	local plan = { total = secs, walk = w }
	function plan.sample(t: number, o)
		clear(o)
		stride(w, max(t, 0), o)
		o.done = t >= secs
	end
	return plan
end

----------------------------------------------------------------------------------------------------
-- In the line outside: small acts, alone and with whoever sits beside you

local GRIP = BodyPose.GRIP
local arm = BodyPose.arm
local function mirrored(R)
	return { R = R, L = BodyPose.mirror(R) }
end
local PHONE = {
	R = arm(V(0.5, 0.15, -1.5), V(1, -0.8, 0.3), V(-0.25, 0.85, -0.5), V(-0.15, 0.45, 0.9), GRIP.cup),
	L = arm(V(-0.62, 0.0, -1.35), V(-1, -0.8, 0.3), V(0.45, 0.75, -0.4), V(0.7, 0.2, 0.5), GRIP.relax),
}
local HIDDEN = { -- the phone held to the chest, away from the neighbour on the left
	R = arm(V(1.0, 0.75, -1.05), V(1, -0.8, 0.5), V(-0.35, 0.9, -0.1), V(-0.1, 0.1, 1), GRIP.cup),
	L = arm(V(0.05, 0.65, -1.25), V(-1, -0.6, 0.2), V(0.8, 0.5, 0), V(0.1, 0, 1), GRIP.open),
}
local TALK = mirrored(arm(V(0.95, 0.3, -1.5), V(1, -0.8, 0.4), V(0.25, 0.3, -1), V(-0.3, 1, 0.1), GRIP.open))
local POINT = { L = arm(V(-2.55, 0.75, -1.75), V(-0.4, -1, 0.3), V(-0.72, -0.1, -0.7), V(0, -1, 0), GRIP.open) }
local WATCH = { L = arm(V(-0.12, 0.75, -1.4), V(-1, -0.5, 0.2), V(1, 0.05, -0.1), V(0.05, -0.35, 0.95), GRIP.fold) }
local WATCH2 = { L = WATCH.L, R = arm(V(0.5, 1.2, -1.85), V(1, -0.4, 0.3), V(-0.75, -0.5, 0.3), V(-0.2, -0.8, 0.5), GRIP.relax) }
local FIVE_R = arm(V(1.72, 1.75, -0.95), V(0.6, -1, 0.3), V(0, 1, -0.1), V(1, 0, 0), GRIP.open) -- half way to the next seat
local BACK_R = arm(V(1.0, 2.0, -0.5), V(1, -0.8, 0.3), V(-0.2, 1, 0.1), V(1, 0, -0.2), GRIP.open)

-- An act is a row of beats, each from `at` seconds on until the next. In a beat (all optional):
--   chest / neck / head = degrees: + pitch = back, + yaw = to their left, + roll = leaning left; head also swings by `nod` at `rate`
--   arms (a side left out, or none = at rest), pat = how far both hands go up and down in turns, rub = the right hand alone, at `rate`
--   face = expression, to = what they look at (TO), prop = in the right hand, feet = "jig" (one heel), "tap" (toes), "swing" (both, dangling)
-- with = the neighbour it is played with (+1 = the next seat, on their right); if nobody sits there they do something else.
local ACTS = {
	fidget = { time = 4.5, { at = 0, feet = "jig", head = V(-4, 0, 3) } },
	look = { time = 3.6, { at = 0, nod = V(0, 42, 0), rate = 2 * PI / 3.6 } },
	phone = { time = 8, { at = 0, prop = "phone", chest = V(-5, 0, 0), head = V(-24, -8, 0), arms = PHONE } },
	yawn = { time = 2.8, { at = 0, face = "openwide", chest = V(8, 0, 0), head = V(10, 0, 5), arms = {
		R = arm(V(0.5, 1.45, -1.25), V(1, -0.6, 0.2), V(-0.75, 0.75, -0.1), V(-0.3, 0.1, 1), GRIP.relax),
		L = arm(V(-1.75, 2.5, 0.1), V(-1, 0.2, 0.6), V(-0.3, 1, 0), V(0.2, 0, -1), GRIP.open),
	} } },
	stretch = { time = 2.6, { at = 0, face = "relaxed", chest = V(10, 0, 0), head = V(14, 0, -5),
		arms = mirrored(arm(V(1.35, 3.1, 0.1), V(1, 0.1, 0.5), V(-0.35, 1, 0), V(0, 0, -1), GRIP.open)) } },
	-- hands drumming on the knees, toes along with them
	drum = { time = 4.6, { at = 0, chest = V(-4, 0, 0), nod = V(5, 0, 3), rate = 9, pat = V(0, 0.3, 0), feet = "tap",
		arms = mirrored(arm(V(0.6, -0.3, -1.35), V(1, 0.1, 0.5), V(-0.1, -0.1, -1), V(0, -1, 0), GRIP.thigh)) } },
	-- a song in the head
	bop = { time = 5.6, { at = 0, face = "relaxed", nod = V(9, 0, 5), rate = 6, feet = "tap" } },
	swing = { time = 5, { at = 0, feet = "swing", head = V(4, 0, 0), nod = V(0, 12, 7), rate = 2.2 } },
	-- arms crossed (the expression does that), toes tapping, a look at the door
	huff = { time = 4.2, { at = 0, face = "annoyed", feet = "tap", rate = 9 }, { at = 1.6, face = "annoyed", feet = "tap", rate = 9, head = V(4, 36, 0), to = "door" } },
	watch = { time = 4.4, { at = 0, arms = WATCH, chest = V(-4, 0, 0), head = V(-22, 2, 0) }, { at = 1.3, arms = WATCH2, rub = V(-0.05, 0.14, 0.05), rate = 11, chest = V(-6, 0, 0), head = V(-26, 2, 4) },
		{ at = 2.7, face = "talk", head = V(2, 0, 0), nod = V(0, 16, 0), rate = 8 } },
	scratch = { time = 3, { at = 0, head = V(-4, 6, 9), rub = V(0.05, 0.14, 0.16), rate = 17,
		arms = { R = arm(V(1.28, 3.3, -0.15), V(1, -0.1, 0.4), V(-0.8, 0.55, 0), V(-0.6, -0.8, 0), GRIP.cup) } } },
	-- seat 1 reads along on 2's phone until 2 notices
	peek = { time = 8, with = 1, { at = 0, head = V(0, -14, 0), to = "next" }, { at = 1.3, chest = V(-8, -16, -15), neck = V(0, 0, -7), head = V(-12, -24, -10), to = "nextPhone" },
		{ at = 5.2, chest = V(5, 8, 7), head = V(18, 24, 4), to = "sky" } },
	peeked = { time = 8, with = -1, { at = 0, prop = "phone", chest = V(-5, 0, 0), head = V(-24, -8, 0), arms = PHONE },
		{ at = 4.7, prop = "phone", chest = V(-3, 4, 0), head = V(-4, 40, 0), arms = PHONE, to = "previous" },
		{ at = 5.2, prop = "phone", chest = V(3, -16, -10), head = V(0, 48, 0), arms = HIDDEN, face = "talk", to = "previous" } },
	-- 1 and 2 have a chat, and agree
	chat = { time = 10, with = 1, { at = 0, chest = V(0, -14, -3), head = V(0, -32, 0), arms = TALK, pat = V(0, 0.32, 0), rate = 5, face = "talk", to = "next" },
		{ at = 2.8, chest = V(0, -10, -4), head = V(0, -32, -5), nod = V(8, 0, 0), rate = 6, to = "next" },
		{ at = 5.4, chest = V(-6, -14, -5), head = V(-2, -32, 0), arms = { R = TALK.R }, pat = V(0, 0.4, 0), rate = 7, face = "talk", to = "next" },
		{ at = 7.4, chest = V(0, -10, 0), head = V(4, -28, 0), arms = { R = BACK_R }, to = "next" }, { at = 7.8, chest = V(0, -10, -4), head = V(4, -28, 0), arms = { R = FIVE_R }, to = "next" },
		{ at = 8.4, chest = V(8, -4, 0), head = V(14, -12, 0), nod = V(5, 0, 0), rate = 15, face = "happy", to = "next" } },
	chatted = { time = 10, with = -1, { at = 0, chest = V(0, 10, 3), head = V(0, 32, 5), nod = V(8, 0, 0), rate = 5, to = "previous" },
		{ at = 2.8, chest = V(0, 14, 3), head = V(0, 32, 0), arms = TALK, pat = V(0, 0.36, 0), rate = 6, face = "talk", to = "previous" },
		{ at = 5.4, chest = V(3, 10, 4), head = V(4, 32, 4), nod = V(6, 0, 4), rate = 4, to = "previous" },
		{ at = 7.4, chest = V(0, 10, 0), head = V(4, 28, 0), arms = { L = BodyPose.mirror(BACK_R) }, to = "previous" }, { at = 7.8, chest = V(0, 10, 4), head = V(4, 28, 0), arms = { L = BodyPose.mirror(FIVE_R) }, to = "previous" },
		{ at = 8.4, chest = V(8, 4, 0), head = V(14, 12, 0), nod = V(5, 0, 0), rate = 13, face = "happy", to = "previous" } },
	-- 3 nods off on 2's shoulder
	doze = { time = 9.4, with = -1, { at = 0, face = "relaxed", chest = V(-5, 0, 0), neck = V(-9, 0, 0), head = V(-16, 0, -5) }, { at = 1.7, chest = V(4, 0, 0), head = V(8, 0, 0) },
		{ at = 2.4, face = "relaxed", chest = V(-3, 6, 20), neck = V(-4, 0, 13), head = V(-6, 0, 16), nod = V(1.5, 0, 0), rate = 1.6 },
		{ at = 7.4, face = "surprised", chest = V(7, 0, -6), head = V(8, 0, 0) }, { at = 8.2, head = V(2, 30, 0), to = "previous" } },
	dozedOn = { time = 9.4, with = 1, { at = 0 }, { at = 3.1, chest = V(0, 0, 6), head = V(-2, -30, 6), to = "next" }, { at = 4.3, chest = V(0, 0, 6), head = V(0, 0, 0) }, -- deadpan, to the camera
		{ at = 5.8, chest = V(0, 0, 6), head = V(-2, -30, 6), to = "next" }, { at = 6.9, chest = V(0, 4, 13), head = V(0, -24, -8), to = "next" }, -- winds up
		{ at = 7.25, chest = V(0, -6, -9), head = V(0, -14, 6), to = "next" }, { at = 7.8, chest = V(3, 5, 3), head = V(16, 26, 4), to = "sky" } },
	-- 3 sneezes, 2 is in the way
	sneeze = { time = 4.4, { at = 0, face = "openwide", chest = V(9, 0, 0), head = V(16, 0, 0), nod = V(3, 0, 0), rate = 18 }, { at = 1.5, face = "wince", chest = V(-26, 10, 4), head = V(-16, 8, 0) },
		{ at = 2.3, chest = V(-4, 0, 0), head = V(-6, 0, 6), rub = V(0.12, 0.03, 0), rate = 16, arms = { R = arm(V(0.55, 2.0, -1.55), V(1, -0.7, 0.2), V(-0.85, 0.4, 0.2), V(-0.2, 0.1, 1), GRIP.relax) } } },
	sneezedOn = { time = 4.4, with = 1, { at = 0.4, head = V(0, -26, 0), to = "next" }, { at = 1.55, face = "surprised", chest = V(6, 8, 10), head = V(4, -30, 3), to = "next" },
		{ at = 2.6, face = "annoyed", chest = V(0, 6, 5), head = V(0, -34, 0), to = "next" } },
	lean = { time = 3.6, { at = 0, chest = V(-13, -10, -8), neck = V(-4, 0, -4), head = V(2, -28, -4), to = "nextButOne" } }, -- what was that?
	-- "that is why": 1 shows 2 the sale on the A-board
	point = { time = 5.4, with = 1, { at = 0, chest = V(-3, 13, 4), head = V(-3, 34, 0), arms = POINT, face = "talk", to = "board" }, { at = 1.7, chest = V(0, 2, 0), head = V(0, -32, 0), arms = POINT, nod = V(7, 0, 0), rate = 8, face = "talk", to = "next" },
		{ at = 3.4, chest = V(4, -4, 0), head = V(6, -20, 0), face = "happy", to = "next" } },
	pointed = { time = 5.4, with = -1, { at = 0.5, chest = V(-8, 10, 6), head = V(-4, 28, 0), to = "board" }, { at = 1.7, chest = V(-6, 10, 5), head = V(0, 26, 0), face = "surprised", to = "board" },
		{ at = 3.4, chest = V(4, 4, 0), head = V(6, 24, 0), nod = V(6, 0, 0), rate = 14, face = "happy", to = "previous" } },
}
-- What they do outside, scene by scene: one row per seat, played in turn; a number = seconds of just sitting there.
local SHOW = {
	{ { "fidget" }, { 0.7, "bop" }, { 1.3, "drum" } },
	{ { "yawn" }, { 1.3, "yawn" }, { 2.6, "yawn" } }, -- catching
	{ { "peek" }, { "peeked" }, { 1, "look", 0.6, "scratch" } },
	{ { 0.5, "huff", "watch" }, { "swing", 0.8, "look" }, { 1.4, "phone" } },
	{ { "chat" }, { "chatted" }, { 1.8, "stretch", 0.7, "fidget" } },
	{ { 0.6, "drum", 0.8, "scratch" }, { "dozedOn" }, { "doze" } },
	{ { 1.7, "lean" }, { "sneezedOn" }, { "sneeze" } },
	{ { "point" }, { "pointed" }, { 0.8, "drum" } },
	{ { 0.4, "drum", "look" }, { "phone" }, { 0.9, "huff", "look" } },
}
Motion.ACTS = ACTS
Motion.PHONE = V(0.5, 0.95, 0.09)

-- Everybody's acts on one clock, so neighbours stay in step: { act = name, from, to } per seat, and how long it all lasts.
local score, SCORE = {}, 0
for n in Street.SEATS do
	score[n] = {}
end
for _, scene in SHOW do
	local last = SCORE
	for n, row in score do
		local t = SCORE
		for _, x in scene[n] do
			if type(x) == "number" then
				t += x
			else
				table.insert(row, { act = x, from = t, to = t + ACTS[x].time })
				t += ACTS[x].time
			end
		end
		last = max(last, t)
	end
	SCORE = last + 0.6
end

-- What a beat's `to` means for seat n, in the world.
local function gaze(to: string, n: number): Vector3
	local at = Street.SEATS[n].at
	if to == "sky" then
		return at * V(-3, 7, -8)
	elseif to == "door" then
		return Street.DOOR + V(0, 5, 0)
	elseif to == "board" then
		return Street.BOARD * V(0, 2, 0)
	end
	local other = Street.SEATS[n + (if to == "previous" then -1 elseif to == "nextButOne" then 2 else 1)]
	return if other then other.at * (if to == "nextPhone" then V(0.4, 0.8, -1.5) else V(0, 2.95, -0.9)) else at * V(0, 3, -9)
end

-- Where the phone is, given the arm that holds it (Rig.arms.R): data space, screen to -Z.
function Motion.phone(a): CFrame
	return CFrame.lookAt(a.p + a.fingers * 0.62 + a.palm * 0.2, a.p + a.fingers * 0.62 + a.palm * 1.2, a.fingers)
end

local function moved(a, by: Vector3)
	return a and arm(a.at + by, a.pole, a.fingers, a.palm, a.grip, a.on)
end

-- What seat n does. t = any clock, the same one for everybody in the line. there(m) = somebody sits on seat m (nil = always).
function Motion.wait(n: number, there: ((m: number) -> boolean)?)
	local row, bench = score[n], Street.SEATS[n].chair
	local chair = Chairs.get(bench)
	local plan = { total = math.huge, bench = bench, chair = bench }
	function plan.sample(t: number, o)
		clear(o)
		t %= SCORE
		o.root, o.spin, o.landed, o.act, o.prop, o.face, o.look = Street.SEATS[n].at, PI, true, nil, nil, nil, nil
		legs(o, chair, nil, 0, 1, 1, 0)
		local act, x = nil, 0
		for _, e in row do
			if t >= e.from and t < e.to then
				o.act, act, x = e.act, ACTS[e.act], t - e.from
			end
		end
		if act and act.with and there and not there(n + act.with) then
			o.act, act = "fidget", ACTS.fidget
		end
		if not act or x >= act.time then
			return
		end
		local b, before = nil, nil
		for _, beat in act do
			if type(beat) == "table" and x >= beat.at then
				before, b = b, beat
			end
		end
		if not b then
			return
		end
		local into = x - b.at
		local k, out = smooth(0, 0.4, into), 1 - smooth(act.time - 0.4, act.time, x)
		local swing = sin(into * (b.rate or 0)) * k * out
		for _, joint in { "chest", "neck", "head" } do
			local from = before and before[joint] or Vector3.zero
			o[joint] = (from + ((b[joint] or Vector3.zero) - from) * k) * (out * RAD)
		end
		o.head += (b.nod or Vector3.zero) * (swing * RAD)
		o.look, o.prop = b.to and gaze(b.to, n), b.prop
		if b.face and (into > 0.35 or before) and x < act.time - 0.7 then
			o.face = b.face
		end
		local R, L = o.free.R, o.free.L
		if b.feet == "jig" then -- up and down on the ball of one foot
			local lift = 0.17 * abs(sin(t * 16)) * k * out
			R.foot += V(0, lift, 0)
			R.turn *= CFrame.Angles(-lift * 1.9, 0, 0)
		elseif b.feet == "tap" then -- the heel stays down
			local up = CFrame.Angles(0.42 * abs(sin(into * (b.rate or 6) / 2)) * k * out, 0, 0)
			R.foot += R.turn * (HEEL - up * HEEL)
			R.turn *= up
		elseif b.feet == "swing" then
			for side, leg in { [1] = R, [-1] = L } do
				local a = sin(into * 4.6 + side * 0.7)
				leg.foot += V(0, 0.3 + 0.12 * a * a, -0.1 - 0.5 * a) * (k * out)
				leg.turn *= CFrame.Angles(0.35 * a * k * out, 0, 0)
			end
		end
		local arms = if x < act.time - 0.3 then b.arms else nil
		if arms and (b.pat or b.rub) then
			local beat = into * b.rate / 2
			arms = { R = moved(arms.R, if b.pat then b.pat * abs(sin(beat)) else b.rub * sin(beat * 2)), L = moved(arms.L, if b.pat then b.pat * abs(cos(beat)) else Vector3.zero) }
		end
		o.free.arms = arms
	end
	return plan
end

----------------------------------------------------------------------------------------------------

function Motion.selfTest()
	local o = {}
	local function world(side: string): Vector3
		return (o.root or CFrame.identity) * o.free[side].foot
	end
	local function check(plan, what: string)
		local w = plan.walk
		local last, lastRoot = {}, nil
		local dt, t, slid = 1 / 60, 0, 0
		while t <= plan.total + 0.05 do
			plan.sample(t, o)
			local where = string.format("%s at %.2f s", what, t)
			if o.root then
				local p = o.root.Position
				assert(p.X == p.X and p.X > -34 and p.X < 54 and p.Y > 1.5 and p.Y < 7, where .. ": the body left the shop")
				local b = Street.BOARD:PointToObjectSpace(p)
				assert(abs(b.X) > 1.9 or abs(b.Z) > 1.4, string.format("%s: walks into the A-board (%.2f, %.2f)", where, b.X, b.Z))
				if lastRoot then
					assert((p - lastRoot).Magnitude < 0.3, where .. ": the body jumps " .. (p - lastRoot).Magnitude)
				end
				for name, m in SIDES do
					local at = world(name)
					assert(at.Y > ANKLE - 0.02, where .. ": a foot in the floor")
					-- the hip can reach it, within the cartoon stretch
					local far = (o.free[name].foot - V(0.44 * m, HIP.Y, HIP.Z)).Magnitude
					assert(far < 4.12 * 1.12, string.format("%s: leg %s would need to be %.2f long", where, name, far))
					if last[name] then
						local d = (at - last[name]).Magnitude
						assert(d < 0.75, where .. ": a foot jumps " .. d)
						if at.Y < ANKLE + 5e-4 and last[name].Y < ANKLE + 5e-4 then
							slid += d -- flat on the floor: it may not move
						end
					end
					last[name] = at
				end
				lastRoot = p
			else
				lastRoot = nil
				table.clear(last)
			end
			t += dt
		end
		assert(o.done, what .. ": never ends")
		assert(slid < 0.05, what .. ": the feet slide " .. slid)
		assert(w.v > 5 and w.v < 11, string.format("%s: walks at %.1f studs/s", what, w.v))
	end
	for i in Config.CHAIRS do
		for _, id in Chairs.ORDER do
			for who in STYLES do
				local what = who .. " to chair " .. i .. " " .. id
				check(Motion.arrive(i, id, who), what)
				check(Motion.leave(i, id, who), what .. ", leaving")
			end
		end
		for n in Street.SEATS do
			check(Motion.arrive(i, "salon", "chill", n), "from seat " .. n .. " to chair " .. i)
		end
	end
	-- the parts of a plan meet: standing up ends as the walk begins, sitting ends in the seat
	for _, id in Chairs.ORDER do
		local plan = Motion.arrive(1, id, "chatty")
		plan.sample(plan.total, o)
		local chair = Chairs.get(id)
		assert(o.root == nil and o.landed and abs(o.spin) < 1e-6, id .. ": not in the seat")
		for name in SIDES do
			local _, ankle = BodyPose.legOf(chair.sit, name)
			assert((o.free[name].foot - ankle).Magnitude < 1e-4, id .. ": feet off their place")
		end
		plan.sample(plan.total - SETTLE - SIT * 0.3 + 1e-3, o)
		assert(o.landed and (o.root.Position - Config.CHAIRS[1].Position).Magnitude < 0.4, id .. ": lands beside the seat")
	end
	assert(SCORE > 45, "the line repeats itself")
	local seen = {}
	for n, seat in Street.SEATS do
		local plan, alone = Motion.wait(n), Motion.wait(n, function() return false end)
		local last = {}
		for t = 0, SCORE, 1 / 30 do
			plan.sample(t, o)
			for name in SIDES do
				local foot = o.free[name].foot
				assert(foot.Y >= Chairs.get(seat.chair).floor + ANKLE - 1e-6 and foot.Y == foot.Y, "the line: a foot in the pavement")
				assert(not last[name] or (foot - last[name]).Magnitude < 0.2, "the line: a foot jumps in " .. tostring(o.act))
				last[name] = foot
			end
			if o.act then
				seen[o.act] = true
			end
			local mate = o.act and ACTS[o.act].with
			alone.sample(t, o)
			assert(not (o.act and ACTS[o.act].with), "talking to an empty chair")
			if mate then -- the neighbour starts and ends the matching act at the same time
				Motion.wait(n + mate).sample(t, o)
				assert(o.act and (ACTS[o.act].with == -mate or o.act == "sneeze"), "nobody plays along at " .. t)
			end
		end
	end
	for name in ACTS do
		assert(seen[name], "nobody ever does " .. name)
	end
	return true
end

return Motion
