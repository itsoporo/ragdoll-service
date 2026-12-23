-- Motion: customers on their feet, without Instances: the way in from the door (or the seats outside) to the chair, sitting
-- down, getting up, the way out, and what people do in the line. A plan is made once; `plan.sample(t, o)` fills `o` for any
-- time t, so a late joiner only needs to know how long ago the walk began. client/Gait plays it on a CustomerView;
-- tools/blender/render_walk.py draws the sheets from this very file.
--   o.root  = where the customer's data space is in the world; nil = sitting in their chair
--   o.spin  = how far that chair is turned (the salon's own, also while they are elsewhere)
--   o.free  = what BodyPose's Rig takes as `rig.free`: { R / L = { foot = ankle, pole, turn }, arms = { R, L }? }, data space
--   o.chest / o.neck / o.head = extra turn of those joints (radians); the springs of the head rig carry them out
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
local RISE, SIT, SETTLE, SWIVEL = 0.85, 0.8, 0.95, 0.5

local HIP = V(0, -1.02, 0.25) -- hip line in data space
local ANKLE, FLOOR = BodyPose.ANKLE, Chairs.FLOOR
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
		local x = if at <= 0 and w.from then w.from.x elseif at >= len and w.to then w.to.x else 0.36
		return p + V(cos(yaw), 0, -sin(yaw)) * (x * SIDES[side]), yaw
	end
	local p, yaw = print_(a)
	local pitch = (16 * smooth(-0.3, -STANCE, d) - 30 * smooth(0.2, STANCE, d)) * g
	if d > STANCE and (2 * a + o) * L < len then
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
	local hip = V(0, lerp(HIP.Y, FLOOR + ANKLE + STAND, up), lerp(HIP.Z, chair.stand, back))
	return S * CFrame.new(hip) * CFrame.Angles(pitch * RAD, 0, 0) * CFrame.new(-HIP)
end

-- k: 0 = on the floor where they stand, 1 = the way they sit in this chair (its `sit`, as BodyPose has it), by way of the air
local function legs(o, chair, S: CFrame?, up: number, kR: number, kL: number, high: number)
	local inv = if S then o.root:Inverse() * S else CFrame.identity
	for name, m in SIDES do
		local k = if name == "R" then kR else kL
		local l, ankle, knee, tuck = BodyPose.legOf(chair.sit, name)
		local at = lerp(V(APART * m, FLOOR + ANKLE, chair.stand), ankle:Lerp(tuck, BodyPose.turned(o.spin)), k) + V(0, high, -0.5 * high) * sin(PI * k)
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
	local out = if way[2].X > Config.CHAIRS[i].X then 1 else -1
	return { way[2] + V(lane * out, 0, 0), way[3] + V(lane * out, 0, 0) }
end

local function styleFor(who: string?)
	return STYLES[who or "chatty"] or STYLES.chatty
end

-- chairId = shared/Chairs id. who = personality. queue = seat in Street.SEATS they start from, nil = the door.
function Motion.arrive(i: number, chairId: string?, who: string?, queue: number?)
	local chair, S = Chairs.get(chairId), seatOf(i, PI)
	local goal, to = stop(chair, S)
	local way = aisle(i, -0.6)
	local points = { Street.INSIDE, way[1], way[2], goal }
	local seat = queue and Street.SEATS[queue]
	local from, bench
	if seat then
		bench = Chairs.get(seat.chair)
		local p
		p, from = stop(bench, seat.at)
		points = { p, p + V(0, 0, -0.9), flat(Street.DOOR) + V(0, 0, -2.2), Street.INSIDE, way[1], way[2], goal }
	end
	local total, up = if seat then Motion.QUEUE else Motion.IN, if seat then RISE else 0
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
	local w = walk({ start, way[2], way[1], Street.INSIDE }, Motion.OUT - SWIVEL - RISE, styleFor(who), from, nil)
	local plan = { total = Motion.OUT, walk = w, chair = chairId }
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

----------------------------------------------------------------------------------------------------
-- In the line outside: small acts, one after another

local GRIP = BodyPose.GRIP
local function mirrored(R)
	return { R = R, L = BodyPose.mirror(R) }
end
-- seconds, arms (nil = hands on the thighs), chest / head in degrees, knee = the leg that cannot keep still, face = expression
local ACTS = {
	fidget = { time = 4.5, knee = 1, head = V(-4, 0, 3) },
	look = { time = 3.6, look = 1 },
	phone = {
		time = 8, prop = "phone", chest = V(-5, 0, 0), head = V(-24, -8, 0),
		arms = {
			R = BodyPose.arm(V(0.5, 0.15, -1.5), V(1, -0.8, 0.3), V(-0.25, 0.85, -0.5), V(-0.15, 0.45, 0.9), GRIP.cup),
			L = BodyPose.arm(V(-0.62, 0.0, -1.35), V(-1, -0.8, 0.3), V(0.45, 0.75, -0.4), V(0.7, 0.2, 0.5), GRIP.relax),
		},
	},
	yawn = {
		time = 2.8, face = "openwide", chest = V(8, 0, 0), head = V(10, 0, 5),
		arms = {
			R = BodyPose.arm(V(0.5, 1.45, -1.25), V(1, -0.6, 0.2), V(-0.75, 0.75, -0.1), V(-0.3, 0.1, 1), GRIP.relax),
			L = BodyPose.arm(V(-1.75, 2.5, 0.1), V(-1, 0.2, 0.6), V(-0.3, 1, 0), V(0.2, 0, -1), GRIP.open),
		},
	},
	stretch = {
		time = 2.6, face = "relaxed", chest = V(10, 0, 0), head = V(14, 0, -5),
		arms = mirrored(BodyPose.arm(V(1.35, 3.1, 0.1), V(1, 0.1, 0.5), V(-0.35, 1, 0), V(0, 0, -1), GRIP.open)),
	},
}
local LINE = { { "fidget", "yawn", "look" }, { "phone", "look", "phone", "yawn" }, { "look", "fidget", "stretch", "phone" } }
Motion.ACTS = ACTS
Motion.PHONE = V(0.5, 0.95, 0.09)

-- The body mesh was made sitting: it is open under the hips. A ball in the trousers' colour fills them on anybody who is up.
function Motion.hips(silhouette: string, build: string): (CFrame, Vector3) -- place, size
	local a, b = BodyPose.SILHOUETTES[silhouette], BodyPose.BUILDS[build]
	return CFrame.new(0, -1.08, 0.2), V(1.92 * a.hip * b.wide, 1.36, 1.38 * b.deep)
end

-- Where the phone is, given the arm that holds it (Rig.arms.R): data space, screen to -Z.
function Motion.phone(a): CFrame
	return CFrame.lookAt(a.p + a.fingers * 0.62 + a.palm * 0.2, a.p + a.fingers * 0.62 + a.palm * 1.2, a.fingers)
end

-- What seat n does at time t.
function Motion.wait(n: number)
	local acts, loop = LINE[(n - 1) % #LINE + 1], 0
	for _, a in acts do
		loop += ACTS[a].time
	end
	local chair = Chairs.get(Street.SEATS[n].chair)
	local plan = { total = math.huge, bench = Street.SEATS[n].chair, chair = Street.SEATS[n].chair }
	function plan.sample(t: number, o)
		clear(o)
		t += n * 1.7
		local x, name = t % loop, acts[1]
		for _, a in acts do
			name = a
			if x < ACTS[a].time then
				break
			end
			x -= ACTS[a].time
		end
		local act = ACTS[name]
		o.root, o.spin, o.landed, o.act, o.prop = Street.SEATS[n].at, PI, true, name, act.prop
		local fade = smooth(0, 0.4, x) * (1 - smooth(act.time - 0.4, act.time, x))
		o.face = if act.face and x > 0.35 and x < act.time - 0.7 then act.face else nil
		o.chest = (act.chest or Vector3.zero) * (RAD * fade)
		o.head = (act.head or Vector3.zero) * (RAD * fade) + V(0, (act.look or 0) * 42 * RAD * sin(x / act.time * 2 * PI) * fade, 0)
		legs(o, chair, nil, 0, 1, 1, 0)
		if act.knee then -- up and down on the ball of one foot
			local lift = 0.17 * abs(sin(t * 16)) * fade
			o.free.R.foot += V(0, lift, 0)
			o.free.R.turn *= CFrame.Angles(-lift * 1.9, 0, 0)
		end
		o.free.arms = if x < act.time - 0.3 then act.arms else nil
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
				assert(p.X == p.X and abs(p.X) < 34 and p.Y > 1.5 and p.Y < 7, where .. ": the body left the shop")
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
	for n in Street.SEATS do
		for t = 0, 40, 0.5 do
			Motion.wait(n).sample(t, o)
			assert(o.act and ACTS[o.act] and o.free.R.foot.Y >= FLOOR + ANKLE - 1e-6, "the line")
		end
	end
	return true
end

return Motion
