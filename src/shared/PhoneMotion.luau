-- PhoneMotion: the phone call as numbers (Shared.surprises.Phone; the drawings: design/art/surprises/phonecall). Pure: what the
-- customer's chest, neck and head, the arm, the phone, its lid and its light do t seconds into the call, and how it flies once smacked.
-- Drawn for the right ear; client/surprises/Phone mirrors it, puts it on a customer and adds the noise.
-- Poses: degrees added to the bone targets. Arms and phone: data space of the head or the chest they ride on (BodyPose's).
local BodyPose = require(script.Parent:WaitForChild("BodyPose"))

local M = {}

local V = Vector3.new
local ZERO = Vector3.zero
local clamp, sin, cos, pi = math.clamp, math.sin, math.cos, math.pi

M.ANSWER, M.CALL, M.DONE, M.OVER = 2.2, 2.7, 23.5, 25 -- seconds: it rings from 0; they pick up; the first swing; they shut it; gone
M.EACH, M.SWINGS = 2.6, 8 -- seconds a swing takes with the gap after it
M.IN, M.BACK, M.GAP = 0.35, 1.25, 1.7 -- within one: there; starts back; out of the way again
M.STOP, M.LAND, M.HOP, M.SLIDE, M.GONE = 0.05, 0.9, 1.26, 1.46, 2.6 -- after a smack: off it goes; lands; second landing; slides; gone
M.UP = 1.75 -- after a smack: they give up, the arm goes down
local FLOOR, SIDE, BACK, G, BOW = -2.5, 3.6, 3, 32, 0.8 -- where it lands (chair space), gravity, how far it goes round the head
local HOPS = { { 0.36, 0.9 }, { 0.2, 0.35 } } -- seconds, studs further
local OPEN, AJAR, SHUT = -14, -95, -180 -- the lid, degrees

-- chest, neck, head (-z = tipped to the phone; what CustomerView lets the bones do: 20, 25 and 30 degrees)
local POSES = {
	none = { ZERO, ZERO, ZERO },
	ring = { V(-3, 0, 0), V(0, -8, 0), V(-8, -18, -4) },
	answer = { V(2, 0, 0), V(0, -6, -4), V(2, -14, -12) },
	gap = { V(0, -4, -1), V(0, -10, -5), V(3, -18, -12) },
	swing = { V(0, 8, -4), V(0, 18, -10), V(-2, 36, -22) }, -- the stylist in front of them...
	swing_side = { V(0, -4, -5), V(0, -6, -11), V(-2, -8, -22) }, -- ...on the side of the phone...
	swing_back = { V(0, -10, -3), V(0, -22, -10), V(2, -44, -20) }, -- ...and behind
	still = { ZERO, V(0, 4, -5), V(0, 10, -14) },
	hey = { V(-2, 0, 0), V(0, -8, 0), V(-6, -22, 8) },
	done = { ZERO, V(0, -8, 0), V(-4, -18, 4) },
}
local function held(hinge: Vector3, up: Vector3, face: Vector3): CFrame -- +Y to the earpiece, -Z the side with the keys
	return CFrame.lookAlong(hinge, face, up)
end
local GRIP = BodyPose.GRIP
local SHOW = held(V(1.04, 2.3, -1.92), V(-0.05, 1, -0.05), V(-0.12, 0, -1))
-- head = rides the head, not the chest
M.ARMS = {
	EAR = { head = true, arm = BodyPose.arm(V(1.66, 2.04, -0.36), V(0.75, -1, -0.1), V(-0.12, 0.86, -0.5), V(-1, -0.12, 0.05), GRIP.cup, "seat"), phone = held(V(1.4, 2.66, -0.3), V(0.1, 0.72, 0.69), V(-1, 0.1, 0.04)) },
	SHOW = { arm = BodyPose.arm(V(1.12, 1.12, -1.42), V(1, -0.8, 0.3), V(-0.05, 1, -0.05), V(-0.12, 0, -1), GRIP.relax, "seat"), phone = SHOW },
	FLICK = { arm = BodyPose.arm(V(1.42, 1.32, -1.12), V(1, -0.8, 0.2), V(0.05, 0.95, -0.3), V(-0.75, 0.1, -0.65), GRIP.relax, "seat"), phone = held(V(1.1, 2.24, -1.56), V(0.05, 0.95, -0.3), V(-0.75, 0.1, -0.65)) },
	LOOK = { arm = BodyPose.arm(V(1.12, 1.12, -1.42), V(1, -0.8, 0.3), V(-0.05, 1, -0.05), V(-0.35, 0.1, 1), GRIP.relax, "seat"), phone = SHOW }, -- the empty hand
}

local function ramp(t: number, from: number, secs: number): number
	return clamp((t - from) / secs, 0, 1)
end
local function out(k: number): number -- Quad Out
	return 1 - (1 - k) ^ 2
end
local function soft(k: number): number -- Sine InOut
	return 0.5 - 0.5 * cos(pi * k)
end
local function backOut(k: number): number
	return 1 + 2.7 * (k - 1) ^ 3 + 1.7 * (k - 1) ^ 2
end

-- How far into a swing the head is, 0 to 1.
function M.swung(t: number): number
	if t < M.CALL or t >= M.CALL + M.EACH * M.SWINGS then
		return 0
	end
	local q = (t - M.CALL) % M.EACH
	return if q < M.BACK then out(ramp(q, 0, M.IN)) else 1 - soft(ramp(q, M.BACK, M.GAP - M.BACK))
end

local function pose(o, a: string, b: string, k: number)
	local A, B = POSES[a], POSES[b]
	o.chest, o.neck, o.head = A[1]:Lerp(B[1], k), A[2]:Lerp(B[2], k), A[3]:Lerp(B[3], k)
end
local function arm(o, a: string?, b: string?, k: number?)
	o.from, o.to, o.k = a, b or a, k or 0
end

-- Into o. facing = which of the swings, size = how much of it (1 = all), calm = no shaking and flashing.
--   chest, neck, head; from, to, k = between which of M.ARMS the arm and the phone are (from nil: the arm is their own);
--   phone = its size (0: there is none in the hand), shake and lid in degrees, light = lit; face = an expression; cross = brows down, 0 to 1
function M.at(t: number, facing: string, size: number, calm: boolean, o)
	o.phone, o.shake, o.lid, o.light, o.face, o.cross = 1, 0, OPEN, false, "talk", 0
	if t < M.ANSWER then
		pose(o, "none", "ring", out(ramp(t, 0, 0.3)))
		arm(o, "SHOW")
		o.phone, o.lid, o.face = math.max(backOut(ramp(t, 0, 0.3)), 0.01), SHUT, "openwide"
		o.shake = if calm then 0 else 3 * sin(t * 14 * 2 * pi)
		o.light = calm or t * 8 % 2 < 1
	elseif t < M.CALL then
		local s = t - M.ANSWER
		local ear = soft(ramp(s, 0.2, 0.3))
		if s < 0.2 then
			pose(o, "ring", "answer", ramp(s, 0, 0.15))
			arm(o, "SHOW", "FLICK", out(ramp(s, 0, 0.15)))
		else
			pose(o, "answer", "gap", ear)
			arm(o, "FLICK", "EAR", ear)
		end
		o.lid = SHUT + (AJAR - SHUT) * out(ramp(s, 0, 0.12)) + (OPEN - AJAR) * ear
	elseif t < M.DONE then
		pose(o, "gap", facing, M.swung(t) * size)
		arm(o, "EAR")
	else
		local s = t - M.DONE
		if s < 1 then
			local k = soft(ramp(s, 0, 0.3))
			pose(o, "gap", "done", k)
			arm(o, "EAR", "SHOW", k)
		else
			pose(o, "done", "none", soft(ramp(s, 1, 0.4)))
			arm(o, nil)
		end
		o.lid = OPEN + (SHUT - OPEN) * ramp(s, 0.3, 0.08) ^ 2
		o.phone = 1 - ramp(s, 0.85, 0.15)
		o.face = if s < 1 then "idle" else "happy"
	end
	return o
end

-- The same after a smack: s seconds since, hit = when it was.
function M.after(s: number, hit: number, facing: string, size: number, calm: boolean, o)
	M.at(math.min(hit, M.DONE - 0.01), facing, size, calm, o)
	local ear = o.to == "EAR"
	o.phone, o.face, o.light = 0, if s < 0.6 then "talk" else "idle", true
	if s < 0.35 then
		if ear then -- they talk on, into the empty hand
			local k, still = soft(ramp(s, M.STOP, 0.3)), POSES.still
			o.chest, o.neck, o.head = o.chest:Lerp(still[1], k), o.neck:Lerp(still[2], k), o.head:Lerp(still[3], k)
		end
	elseif s < M.UP then
		pose(o, if ear then "still" else "ring", "hey", soft(ramp(s, 0.35, 0.25)))
		arm(o, if ear then "EAR" else "SHOW", "LOOK", soft(ramp(s, 0.35, 0.25)))
		o.cross = ramp(s, 0.5, 0.15)
	else
		pose(o, "hey", "none", soft(ramp(s, M.UP, 0.5)))
		arm(o, nil)
		o.cross = 1 - ramp(s, M.UP, 0.3)
	end
	return o
end

-- The smacked phone: where its hinge is s seconds after the hit, from p0 (chair space). Always the same free bit of floor, beside the
-- chair and behind the benches, on the side it was on.
function M.flight(p0: Vector3, s: number): Vector3
	local side = if p0.X >= 0 then 1 else -1
	local from, to = V(p0.X, 0, p0.Z), V(SIDE * side, 0, BACK)
	local way = (to - from).Unit
	s = math.max(0, s - M.STOP)
	local fly = M.LAND - M.STOP
	if s < fly then
		local k = s / fly
		local round = from - way * from:Dot(way) -- level and away from the neck
		round = if round.Magnitude > 1e-3 then round.Unit else ZERO
		local vy = (FLOOR - p0.Y) / fly + G * fly / 2
		return from:Lerp(to, k) + round * (BOW * 4 * k * (1 - k)) + V(0, p0.Y + vy * s - G * s * s / 2, 0)
	end
	s -= fly
	local gone = 0
	for _, hop in HOPS do
		if s < hop[1] then
			return to + way * (gone + hop[2] * s / hop[1]) + V(0, FLOOR + G * s * (hop[1] - s) / 2, 0)
		end
		s, gone = s - hop[1], gone + hop[2]
	end
	return to + way * (gone + 0.3 * out(ramp(s, 0, 0.3))) + V(0, FLOOR, 0)
end

-- The whole of it: from = how it was held (chair space). Its lid (degrees) and size, too. It ends flat, shut, with the light up.
function M.fall(from: CFrame, s: number, calm: boolean): (CFrame, number, number)
	local at, start = M.flight(from.Position, s), from.Rotation
	local size = 1 - ramp(s, M.GONE - 0.2, 0.2)
	if s < M.STOP then
		return CFrame.new(at) * start * CFrame.Angles(math.rad(10), 0, 0), OPEN, size
	end
	local k = ramp(s, M.STOP, M.LAND - M.STOP)
	local flat = CFrame.lookAlong(ZERO, Vector3.yAxis, V(if from.X >= 0 then 1 else -1, 0, 1).Unit)
	local spin = if calm then 0 else 2 * 2 * pi * k -- (the quarter turn is in the lerp)
	local lid = if s < M.LAND then (if calm then OPEN else -67 + 53 * cos((s - M.STOP) * 6 * 2 * pi)) else math.max(SHUT, -67 - 113 * ramp(s, M.LAND, 0.06))
	return CFrame.new(at) * start:Lerp(flat, k) * CFrame.Angles(-spin, 0, 0), lid, size
end

function M.selfTest()
	local function finite(v: Vector3): boolean
		return v.Magnitude < 100 -- (nan is not)
	end
	local o, last = {}, nil
	for i = 0, 2600 do -- all of it: whole, and nothing jumps but the phone changing hands
		local t = i / 100
		M.at(t, "swing", 1, false, o)
		assert(finite(o.chest) and finite(o.neck) and finite(o.head) and (o.from == nil or M.ARMS[o.from] and M.ARMS[o.to]) and o.lid <= OPEN and o.lid >= SHUT, "at " .. t)
		assert(not last or (o.head - last).Magnitude < 6, "the head jumps at " .. t)
		last = o.head
	end
	assert(M.CALL + M.EACH * M.SWINGS == M.DONE and M.swung(M.CALL + 0.5) == 1 and M.swung(M.CALL + 2) == 0, "eight swings, each with a gap to cut in")
	assert(M.at(3.2, "swing", 0, false, {}).head == M.at(5, "swing", 1, false, {}).head, "no size, no swing")
	for _, hit in { 0.4, 2.3, 3.2, 5, 23.4 } do
		for i = 0, 300 do
			M.after(i / 100, hit, "swing_back", 1, false, o)
			assert(finite(o.head) and o.phone == 0 and (o.from == nil) == (i / 100 >= M.UP), "smacked at " .. hit)
		end
		assert(o.head.Magnitude < 1e-3 and o.cross == 0, "and forgotten")
	end
	for _, x in { 1.4, -1.4 } do
		for _, z in { -1.9, -0.3, 1.2 } do
			local from = CFrame.new(x, 2.66, z)
			assert((M.flight(from.Position, 0) - from.Position).Magnitude < 1e-6, "from the ear")
			local was
			for i = 4, 260 do
				local cf, lid = M.fall(from, i / 100, false)
				local p = cf.Position
				assert(finite(p) and p.Y > FLOOR - 1e-3 and (not was or (p - was).Magnitude < 0.25), "in one piece")
				assert(Vector3.new(p.X, p.Y - 2.9, p.Z).Magnitude > 1.3, "round the head, not through it")
				assert(lid >= SHUT and lid <= OPEN, "the lid")
				was = p
			end
			local cf, lid = M.fall(from, 2.2, false)
			assert(math.abs(cf.Y - FLOOR) < 1e-3 and cf.X * x > 0 and cf.LookVector.Y > 0.999 and lid == SHUT, "flat, shut, the light up, on its own side")
		end
	end
	return true
end

return M
