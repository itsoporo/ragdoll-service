-- BodyPose: everything about the seated customer's body that needs no Instances: the key poses, the two-bone IK of arms
-- and legs, finger grips, the springs that fling them after a slap, silhouettes and builds (reshaped copies of the one mesh)
-- and outfit colours. client/Body.luau draws the result; design/gen_body.py and tools/blender/render_body.py run this very
-- file for the sheets and renders. How the body sits while nothing happens comes from the chair (Chairs.luau `sit`).
-- Space: customer data space (origin = Config.CHAIRS, 2.6 studs over the floor; faces -Z, studs).
local BodyPose = {}

local V = Vector3.new
local ZERO, UP = Vector3.zero, Vector3.yAxis
local RAD = math.pi / 180
local sin, clamp, exp, min, max, abs = math.sin, math.clamp, math.exp, math.min, math.max, math.abs
local SIDES = { R = 1, L = -1 }

-- Finger shapes, degrees: { first joint, second joint, spread, thumb in (+) or out (-) }
local GRIP = {
	relax = { 16, 24, 3, 8 },
	thigh = { 10, 20, 5, 4 }, -- laid over the leg
	limp = { 22, 30, 4, 4 }, -- hanging loose
	cup = { 40, 44, 1, 34 },
	fold = { 26, 34, 2, 12 },
	splay = { -10, 6, 13, -22 },
	open = { 2, 10, 9, -12 },
}
local FINGERS = { Index = { 0.9, -1.5 }, Middle = { 1, -0.4 }, Ring = { 1.08, 0.5 }, Little = { 1.2, 1.5 } } -- { curl, spread } share

-- One arm of a pose, drawn for the right arm (the left mirrors it unless the pose has its own L).
--   at = wrist, pole = where the elbow points, fingers / palm = hand direction and palm normal, grip = GRIP,
--   on = what `at` rides: the seat, the chest, or the cup (then `at` is the offset from it).
local function arm(at, pole, fingers, palm, grip, on: string?)
	return { at = at, pole = pole, fingers = fingers, palm = palm, grip = grip, on = on or "chest" }
end
BodyPose.arm, BodyPose.GRIP = arm, GRIP -- Motion's arms are drawn the same way
local function mirror(a)
	local function m(v)
		return V(-v.X, v.Y, v.Z)
	end
	return arm(m(a.at), m(a.pole), m(a.fingers), m(a.palm), a.grip, a.on)
end
BodyPose.mirror = mirror

local FLUNG = arm(V(2.3, 1.6, -0.55), V(0.3, -1, 0.4), V(0.75, 0.75, -0.1), V(0, 0.2, -1), GRIP.splay)
local GUARD = arm(V(1.26, 1.0, -1.0), V(0.6, -1, 0.35), V(-0.1, 1, 0.1), V(-0.5, 0, -0.8), GRIP.relax)
-- An arm left out = "rest", wherever this chair wants it. rise / fall = how fast the pose fades in and out (per second);
-- kick = how far the feet fly (1 = a full kick)
local POSES = {
	rest = {},
	flinch = { R = arm(V(1.34, 1.1, -0.95), V(0.6, -1, 0.35), V(0.12, 1, -0.08), V(-0.1, 0.1, -1), GRIP.splay), kick = 0.35, rise = 30, fall = 6 },
	recoilL = { R = FLUNG, L = mirror(GUARD), kick = 1, rise = 60, fall = 6 }, -- hit on the left cheek
	recoilR = { R = GUARD, L = mirror(FLUNG), kick = 1, rise = 60, fall = 6 },
	knocked = { R = FLUNG, kick = 1.3, rise = 60, fall = 5 },
	crossed = {
		R = arm(V(-0.32, 0.02, -0.9), V(1, -0.7, 0.4), V(-1, 0.18, 0.3), V(0, 0, 1), GRIP.fold),
		L = arm(V(0.3, 0.3, -1.02), V(-1, -0.7, 0.4), V(1, 0.05, 0.3), V(0, 0, 1), GRIP.fold),
		rise = 6, fall = 5,
	},
	cheer = { R = arm(V(1.8, 1.75, -0.4), V(1, -0.7, 0.3), V(0.2, 1, -0.1), V(-0.2, 0, -1), GRIP.open), kick = 0.3, rise = 11, fall = 5 },
	drink = { R = arm(V(0.44, -0.6, -0.02), V(0.45, -1, 0.1), V(-0.42, 0.9, -0.1), V(-1, -0.35, 0.1), GRIP.cup, "cup"), L = "rest", rise = 9, fall = 6 },
}
for _, p in POSES do
	p.L = p.L or (p.R and mirror(p.R)) or "rest"
	p.R = p.R or "rest"
	p.kick = p.kick or 0
end
BodyPose.POSES = POSES

-- CustomerView expression -> body pose; anything else sits relaxed.
local EXPR = {
	surprised = "flinch", wince = "flinch", slapL = "recoilL", slapR = "recoilR", knocked = "knocked",
	annoyed = "crossed", happy = "cheer", drink = "drink",
}
BodyPose.CUP = V(0, 2.36, -1.32) -- where a cup is while they drink, if nobody says
local STRETCH = 1.15 -- cartoon limbs: this much past full reach
local THIGH, WRIST = 0.38, 0.13 -- half the thickness of the leg and of the wrist: a hand rests on top
BodyPose.ANKLE = 0.45 -- ankle joint over the sole
local DT = 1 / 120

----------------------------------------------------------------------------------------------------
-- Geometry

local function unit(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-5 then v.Unit else fallback
end

local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Joint S, wanted end T, bone lengths, bend direction -> middle joint, reached end, stretch factor (1 = none).
function BodyPose.ik(S: Vector3, T: Vector3, l1: number, l2: number, pole: Vector3): (Vector3, Vector3, number)
	local u = unit(T - S, V(0, 0, -1))
	local d = (T - S).Magnitude
	local k = clamp(d / ((l1 + l2) * 0.999), 1, STRETCH)
	l1, l2 = l1 * k, l2 * k
	d = clamp(d, abs(l1 - l2) + 0.05, l1 + l2 - 1e-4)
	local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
	local side = pole - u * pole:Dot(u)
	if side.Magnitude < 1e-3 then
		side = u:Cross(if abs(u.X) < 0.9 then Vector3.xAxis else UP)
	end
	return S + u * a + side.Unit * math.sqrt(max(l1 * l1 - a * a, 0)), S + u * d, k
end

-- How a shoe is turned: toes = degrees up, out = degrees outwards.
function BodyPose.shoe(s: string, toes: number, out: number): CFrame
	return CFrame.Angles(0, -out * SIDES[s] * RAD, 0) * CFrame.Angles(toes * RAD, 0, 0)
end

-- How far legs are pulled in while the chair points at the benches, 0..1.
function BodyPose.turned(spin: number): number
	return min(1, abs(sin(spin)) * 1.4)
end

-- One leg of a chair's `sit`, the left mirrored from the right unless it has its own: that table, ankle, knee pole, tucked ankle.
function BodyPose.legOf(sit, s: string): (any, Vector3, Vector3, Vector3)
	local own = sit.legs[s]
	local l = own or sit.legs.R
	local function side(v: Vector3): Vector3
		return if own then v else V(-v.X, v.Y, v.Z)
	end
	return l, side(l.ankle), side(l.knee), side(l.tuck or l.ankle)
end

-- Smallest rotation taking direction a to direction b.
local function swing(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
end

local function frame(dir: Vector3, up: Vector3): CFrame
	local x = unit(dir, V(0, 0, -1))
	local z = unit(x:Cross(up), Vector3.xAxis)
	return CFrame.fromMatrix(ZERO, x, z:Cross(x), z)
end
local HAND_BIND = frame(V(0, 0, -1), V(0, -1, 0)):Inverse() -- fingers forward, palm down

----------------------------------------------------------------------------------------------------
-- Rig: springs + solve. `out[bone]` is the Bone.Transform of every bone it moves.

local Rig = {}
Rig.__index = Rig

-- bones = decoded.bones (reshaped or not), chair = Chairs.get(id)
function BodyPose.new(bones, chair, seed: number?)
	local at = {}
	for _, b in bones do
		at[b.name] = b.position
	end
	local self = setmetatable({ out = {}, arms = {}, legs = {}, drape = {}, shrug = {}, w = {}, t = ((seed or 0) % 97) * 0.37, belly = ZERO, bellyV = ZERO, kick = 0, kickV = 0 }, Rig)
	for name in POSES do
		self.w[name] = if name == "rest" then 1 else 0
	end
	for s in SIDES do
		local S, E, W = at["UpperArm" .. s], at["LowerArm" .. s], at["Hand" .. s]
		local d1, d2 = E - S, W - E
		self.arms[s] = { S = S, d1 = d1, d2 = d2, l1 = d1.Magnitude, l2 = d2.Magnitude, side = d2.Unit:Cross(UP).Unit, v = ZERO, flop = ZERO, flopV = ZERO }
		local H, K, A = at["Thigh" .. s], at["Shin" .. s], at["Foot" .. s]
		self.legs[s] = { H = H, d1 = K - H, d2 = A - K, l1 = (K - H).Magnitude, l2 = (A - K).Magnitude }
		self.drape[s] = at["Drape" .. s]
	end
	self:setChair(chair)
	for s, a in self.arms do
		a.p = self.rest[s].at
		self.legs[s].at, self.legs[s].toes, self.legs[s].out = self.legs[s].ankle, self.legs[s].want.toes, self.legs[s].want.out
	end
	self:step(0, CFrame.identity, "idle")
	return self
end

-- Where hands and feet rest. On a live rig they travel to the new chair.
function Rig:setChair(chair)
	self.chair, self.sit, self.rest = chair, chair.sit, {}
	for s, k in SIDES do
		local function side(v: Vector3): Vector3 -- the left mirrors the right unless the chair gives its own
			return V(v.X * k, v.Y, v.Z)
		end
		local leg = self.legs[s]
		leg.want, leg.ankle, leg.pole, leg.tuck = BodyPose.legOf(self.sit, s)
		leg.knee = BodyPose.ik(leg.H, leg.ankle, leg.l1, leg.l2, leg.pole)
		local a = self.sit.arms[s]
		if a then
			self.rest[s] = arm(a.at, a.pole, a.fingers, a.palm, GRIP[a.grip], "seat")
		end
		a = a or self.sit.arms.R
		if a.thigh then -- palms on the thighs
			local u = (leg.knee - leg.H).Unit
			local n = (UP - u * u.Y).Unit
			self.rest[s] = arm(leg.H:Lerp(leg.knee, a.thigh) + n * (THIGH + WRIST), side(a.pole), side(a.fingers) + UP * u.Y, -n, GRIP[a.grip], "seat")
		elseif not self.rest[s] then
			self.rest[s] = mirror(arm(a.at, a.pole, a.fingers, a.palm, GRIP[a.grip], "seat"))
		end
	end
end

-- A slap, knock or push at a point, velocity in studs/s, both in data space.
function Rig:hit(vel: Vector3)
	local m = min(vel.Magnitude, 40)
	if m < 0.5 then
		return
	end
	local push = vel.Unit * m
	for s, a in self.arms do
		-- arms are thrown along and up; the one on the far side of the blow goes further
		local far = if (s == "R") == (vel.X > 0) then 1 else 0.6
		a.v += push * 0.2 * far + V(0, m * 0.12, 0)
	end
	self.bellyV += push * 0.06
	self.kickV += m * 0.2
end

-- Accelerate x (velocity v) toward goal: f in Hz, z = damping ratio.
local function spring(x, v, goal, f: number, z: number, dt: number)
	local w = 2 * math.pi * f
	v += ((goal - x) * (w * w) - v * (2 * z * w)) * dt
	return x + v * dt, v
end

local function clampLen(v: Vector3, m: number): Vector3
	return if v.Magnitude > m then v.Unit * m else v
end

-- p and v of a wrist, kept r off the limb a..b: legs move (toes tap, feet swing), and a hand goes round them, not through.
local function clear(p: Vector3, v: Vector3, a: Vector3, b: Vector3, r: number): (Vector3, Vector3)
	local ab = b - a
	local q = a + ab * math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	if (p - q).Magnitude >= r then
		return p, v
	end
	local n = unit(p - q, UP)
	return q + n * r, v - n * min(v:Dot(n), 0)
end

-- Lowest a wrist may go at p: the top of the armrest or of the resting thigh. nil = nothing under it.
local function under(self, s: string, p: Vector3): number?
	if self.free and self.free.arms then
		return nil -- not in the chair
	end
	local pad = self.chair.arm
	if pad then
		return if abs(abs(p.X) - pad.x) < 0.35 and p.Z > pad.front then pad.y + WRIST else nil
	end
	local leg = self.legs[s]
	local t = (p.Z - leg.H.Z) / (leg.knee.Z - leg.H.Z)
	if t < 0 or t > 1 or abs(p.X - (leg.H.X + (leg.knee.X - leg.H.X) * t)) > 0.4 then
		return nil
	end
	local u = (leg.knee - leg.H).Unit
	return leg.H.Y + (leg.knee.Y - leg.H.Y) * t + (THIGH + WRIST) / (UP - u * u.Y).Magnitude - 0.03
end

-- chest = the Chest joint's movement (bind-pose data point -> posed), expr = the face expression, cup = data-space point,
-- spin = how far the chair is turned (radians): legs that stick out are pulled in while it points at the benches.
-- rig.free (Motion): { R / L = { foot = ankle, pole, turn }, arms = { R, L }? } while they are not simply sitting: the legs follow it,
-- its arms (either may be missing) stand in for the resting ones, and expressions still go on top.
function Rig:step(dt: number, chest: CFrame, expr: string, cup: Vector3?, spin: number?)
	self.t += dt
	local t, w = self.t, self.w
	local want = EXPR[expr]
	local others = 0
	for name, p in POSES do
		if name ~= "rest" then
			local on = name == want
			w[name] += ((if on then 1 else 0) - w[name]) * (1 - exp(-dt * (if on then p.rise else p.fall)))
			others += w[name]
		end
	end
	w.rest = max(0, 1 - others)
	local total = w.rest + others
	local rot = chest.Rotation
	local free = self.free
	local rest = free and free.arms or self.rest

	-- idle life, as much of it as this chair gives
	local sit, idle = self.sit, self.sit.idle
	local breath = sin(t * idle.rate)
	local shift = (idle.fidget or 0) * w.rest * sin(t * 0.9) * smooth(-0.2, 0.5, sin(t * 0.37 + 1)) -- cannot find a good spot
	local jig = (idle.jig or 0) * w.rest * smooth(0.1, 0.5, sin(t * 0.7)) * sin(t * 27) -- one heel, now and then
	local drum = (idle.drum or 0) * w.rest * smooth(0.3, 0.7, sin(t * 0.55))
	for s, k in SIDES do
		local d = sit.shoulder
		self.shrug[s] = V((d.X + 0.02 * shift * k) * k, d.Y + idle.breath * breath + 0.07 * shift * k, d.Z)
	end

	-- blend the pose targets
	local kick = 0
	for s, a in self.arms do
		local at, pole, fingers, palm = ZERO, ZERO, ZERO, ZERO
		local grip = { 0, 0, 0, 0 }
		for name, p in POSES do
			local k = w[name] / total
			if k > 0.002 then
				local q = if p[s] == "rest" then rest[s] or self.rest[s] else p[s]
				local pt, pl, fi, pa = q.at, q.pole, q.fingers, q.palm
				if q.on == "chest" then
					pt, pl, fi, pa = chest * pt, rot * pl, rot * fi, rot * pa
				elseif q.on == "cup" then
					pt += cup or BodyPose.CUP
				end
				if name == "rest" then
					local u = (self.legs[s].knee - self.legs[s].H).Unit
					pt += u * (0.09 * shift * SIDES[s]) + UP * (0.04 * abs(shift))
					if s == "L" and idle.twirl then
						pt += V(sin(t * 1.9), 0.5 * math.cos(t * 1.9), 0) * idle.twirl
						fi += V(0.4 * math.cos(t * 1.9), 0.2 * sin(t * 1.9), 0)
					end
				elseif name == "cheer" then -- waving, the two hands out of step
					local wave = sin(t * 13.8 + (if s == "R" then 0 else 1.7))
					pt += V(wave * 0.12, 0, 0)
					fi += V(wave * 0.35, 0, 0)
				end
				at, pole, fingers, palm = at + pt * k, pole + pl * k, fingers + fi * k, palm + pa * k
				for i = 1, 4 do
					grip[i] += q.grip[i] * k
				end
				if s == "R" then
					kick += p.kick * k
				end
			end
		end
		a.goal, a.pole, a.fingers, a.palm, a.grip = at, pole, fingers, palm, grip
	end

	-- springs, in small fixed steps (a hitch loses time instead of blowing up)
	local n = min(math.ceil(dt / DT - 1e-6), 8)
	local h = if n > 0 then min(dt / n, DT) else 0
	for _ = 1, n do
		for s, a in self.arms do
			local v0 = a.v
			a.p, a.v = spring(a.p, a.v, a.goal, 4, 0.45, h)
			local floor = under(self, s, a.p)
			if floor and a.p.Y < floor then
				a.p = V(a.p.X, floor, a.p.Z)
				a.v = V(a.v.X, abs(a.v.Y) * 0.3, a.v.Z)
			end
			for _, leg in self.legs do -- (where they were last step). Resting hands only: a pose knows where it goes
				if leg.K then
					a.p, a.v = clear(a.p, a.v, leg.H, leg.K, (THIGH + WRIST - 0.04) * w.rest)
					a.p, a.v = clear(a.p, a.v, leg.K, leg.A, (THIGH + WRIST - 0.08) * w.rest)
				end
			end
			-- the hand is heavy: it lags behind whatever the wrist just did
			a.flopV += unit(a.fingers, V(0, 0, -1)):Cross(v0 - a.v) * 0.5
			a.flop, a.flopV = spring(a.flop, a.flopV, ZERO, 4, 0.3, h)
			a.flop = clampLen(a.flop, 0.7)
		end
		self.belly, self.bellyV = spring(self.belly, self.bellyV, ZERO, 3.2, 0.18, h)
		self.belly = clampLen(self.belly, 0.12)
		self.kick, self.kickV = spring(self.kick, self.kickV, kick, 1.8, 0.35, h)
		if self.kick < 0 then -- feet land
			self.kick, self.kickV = 0, abs(self.kickV) * 0.25
		end
	end
	self.kick = min(self.kick, 1.5)

	-- solve
	local out = self.out
	out.Belly = CFrame.new(self.belly + sit.belly + V(0.05 * shift, 0, -idle.breath * breath))
	for s, a in self.arms do
		local mir = SIDES[s]
		local S = chest * (a.S + self.shrug[s])
		local E, W, k = BodyPose.ik(S, a.p, a.l1, a.l2, a.pole)
		local upper = swing((rot * a.d1).Unit, (E - S).Unit) * rot
		local lower = swing((upper * a.d2).Unit, (W - E).Unit) * upper
		local flop = a.flop.Magnitude
		local hand = frame(a.fingers, a.palm) * HAND_BIND
		if flop > 1e-4 then
			hand = CFrame.fromAxisAngle(a.flop / flop, flop) * hand
		end
		-- the forearm takes half of the hand's twist, or the wrist would wring like a sweet wrapper
		local axis = a.d2.Unit
		local side = (lower:Inverse() * hand) * a.side
		local twist = math.atan2(axis:Dot(a.side:Cross(side)), a.side:Dot(side))
		lower *= CFrame.fromAxisAngle(axis, twist * 0.5)
		out["UpperArm" .. s] = CFrame.new(self.shrug[s]) * (rot:Inverse() * upper)
		-- the cape's side: carried by the upper arm, but it hangs straight down whichever way the arm points
		local hang = self.drape[s]
		out["Drape" .. s] = CFrame.new(chest:Inverse() * (S + upper * (hang - a.S)) - hang)
		out["LowerArm" .. s] = CFrame.new(a.d1 * (k - 1)) * (upper:Inverse() * lower)
		out["Hand" .. s] = CFrame.new(a.d2 * (k - 1)) * (lower:Inverse() * hand)
		local g = a.grip
		for name, share in FINGERS do
			local stir = sin(t * 1.5 + share[2] + mir) * 2.5 -- never quite still
			if s == "R" then
				stir -= drum * 16 * max(0, sin(t * 11 + share[2] * 1.1))
			end
			out[name .. "1" .. s] = CFrame.Angles(0, -share[2] * g[3] * mir * RAD, 0) * CFrame.Angles(-(g[1] * share[1] + stir) * RAD, 0, 0)
			out[name .. "2" .. s] = CFrame.Angles(-g[2] * share[1] * RAD, 0, 0)
		end
		out["Thumb1" .. s] = CFrame.Angles(-g[4] * 0.6 * RAD, -g[4] * mir * RAD, 0)
		out["Thumb2" .. s] = CFrame.Angles(0, -max(g[4], 0) * mir * RAD, 0)
	end
	local turned = BodyPose.turned(spin or 0)
	local go = 1 - exp(-dt * 9)
	for s, leg in self.legs do
		local mir = SIDES[s]
		local f = free and free[s]
		local lift = if f then 0 else self.kick * (if s == "R" then 1 else 0.6)
		leg.at += (leg.ankle:Lerp(leg.tuck, turned) - leg.at) * go
		leg.toes += (leg.want.toes - leg.toes) * go
		leg.out += (leg.want.out - leg.out) * go
		local toes, yaw = leg.toes + lift * 22, leg.out
		local at = leg.at + V(0.12 * mir, 0.95, -0.7) * lift
		if s == "R" then
			toes += max(0, sin(t * 15)) * 14 * w.crossed + jig * 5 -- the annoyed foot, the nervous heel
			at += UP * (0.045 * jig)
		end
		local loose = (idle.bob or 0) * sin(t * 1.7 + mir * 0.6)
		if leg.want.tuck then -- a foot in the air: it swings
			toes, yaw = toes + loose, yaw + loose * 0.6
		end
		local K, A, k = BodyPose.ik(leg.H, if f then f.foot else at, leg.l1, leg.l2, if f then f.pole else leg.pole)
		local thigh = swing(leg.d1.Unit, (K - leg.H).Unit)
		local shin = swing((thigh * leg.d2).Unit, (A - K).Unit) * thigh
		leg.K, leg.A = K, A
		out["Thigh" .. s] = thigh
		out["Shin" .. s] = CFrame.new(leg.d1 * (k - 1)) * (thigh:Inverse() * shin)
		out["Foot" .. s] = CFrame.new(leg.d2 * (k - 1)) * (shin:Inverse() * (if f then f.turn else BodyPose.shoe(s, toes, yaw)))
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- Silhouettes, builds and outfits

-- Widths against the drawn body (design/png/07): chest, waist, hip; limb = arm and leg thickness; bust in studs.
BodyPose.SILHOUETTES = {
	classic = { chest = 1, waist = 1, hip = 1, limb = 1, bust = 0 },
	broad = { chest = 1.18, waist = 1.04, hip = 0.97, limb = 1.12, bust = 0.04 },
	curvy = { chest = 0.9, waist = 0.84, hip = 1.13, limb = 0.93, bust = 0.2 },
}
-- wide = across, deep = front to back, belly = extra studs of tummy
BodyPose.BUILDS = {
	slim = { wide = 0.93, deep = 0.92, limb = 0.9, belly = 0 },
	regular = { wide = 1, deep = 1, limb = 1, belly = 0 },
	broad = { wide = 1.08, deep = 1.08, limb = 1.1, belly = 0.06 },
	round = { wide = 1.1, deep = 1.14, limb = 1.12, belly = 0.3 },
}
local SIL = { men = { "classic", "broad" }, women = { "classic", "curvy" }, any = { "classic", "broad", "curvy" } }

-- body = Looks.get(seed).body, the traits that already shape the bust. woman = what the face is (Shared.Faces), nil = either.
function BodyPose.buildFor(body, seed: number, woman: boolean?): (string, string)
	local build = if body.belly > 0 then "round" elseif body.shoulders < 0.96 then "slim" elseif body.shoulders > 1.07 then "broad" else "regular"
	local list = if woman == nil then SIL.any elseif woman then SIL.women else SIL.men
	return list[Random.new((seed * 911 + 13) % 2147483647):NextInteger(1, #list)], build
end

-- How each bone's flesh moves for a silhouette and build. Heights stay: the seat, the armrests and the neck do not move.
local function flesh(bones, silhouette: string, build: string)
	local a, b = BodyPose.SILHOUETTES[silhouette], BodyPose.BUILDS[build]
	local chest, waist, hip, limb = a.chest * b.wide, a.waist * b.wide, a.hip * b.wide, a.limb * b.limb
	local at, map = {}, {}
	for _, bone in bones do
		at[bone.name] = bone.position
	end
	local function torso(p: Vector3): Vector3
		local y = p.Y
		local up = 1 - smooth(1.05, 1.32, y) -- the neck fits the head's
		local kx = if y > -0.25 then waist + (chest - waist) * smooth(-0.25, 0.8, y) else hip + (waist - hip) * smooth(-0.95, -0.25, y)
		local z = 0.1 + (p.Z - 0.1) * (1 + (b.deep - 1) * up)
		local front = smooth(0.1, -0.25, p.Z) * up
		z -= front * a.bust * exp(-((y - 0.5) / 0.3) ^ 2) * (exp(-((abs(p.X) - 0.4) / 0.3) ^ 2) + 0.15)
		z -= front * b.belly * exp(-((y + 0.4) / 0.45) ^ 2 - (p.X / 0.75) ^ 2)
		return V(p.X + clamp(p.X, -1.12, 1.12) * (kx - 1) * up, y, z) -- past the shoulder joint cloth moves along, as the arm does
	end
	for name in at do
		map[name] = torso
	end
	for s, k in SIDES do
		local arm, leg = V(at["UpperArm" .. s].X * (chest - 1), 0, 0), V(at["Thigh" .. s].X * (hip - 1), 0, 0)
		for _, seg in { { "UpperArm", "LowerArm", arm }, { "LowerArm", "Hand", arm }, { "Thigh", "Shin", leg }, { "Shin", "Foot", leg } } do
			local from, move = at[seg[1] .. s], seg[3]
			local dir = (at[seg[2] .. s] - from).Unit
			map[seg[1] .. s] = function(p: Vector3): Vector3
				local on = from + dir * (p - from):Dot(dir)
				return on + (p - on) * limb + move
			end
		end
		local function shift(move)
			return function(p: Vector3): Vector3
				return p + move
			end
		end
		map["Hand" .. s], map["Foot" .. s], map["Drape" .. s] = shift(arm), shift(leg), shift(arm)
		for name in FINGERS do
			map[name .. "1" .. s], map[name .. "2" .. s] = map["Hand" .. s], map["Hand" .. s]
		end
		map["Thumb1" .. s], map["Thumb2" .. s] = map["Hand" .. s], map["Hand" .. s]
	end
	return map
end

-- A reshaped copy of the decoded mesh (body or cape). body = decoded BodyData.bones, which has every joint the maps need.
-- only = tags to draw (nil = all).
function BodyPose.shape(decoded, body, silhouette: string, build: string, only: { [string]: boolean }?)
	local map = flesh(body, silhouette, build)
	local out = table.clone(decoded)
	local P = table.create(#decoded.positions)
	for i, p in decoded.positions do
		local s, q = decoded.skin[i], ZERO
		for j, id in s.ids do
			q += map[decoded.bones[id].name](p) * s.weights[j]
		end
		P[i] = q
	end
	out.positions, out.bones, out.tris = P, {}, {}
	for _, t in decoded.tris do
		if not only or only[decoded.tags[t[1]]] then
			table.insert(out.tris, t)
		end
	end
	-- normals: turned by as much as the surface under them turned, but not in the lap's fold, where the triangles overlap
	local before, after = table.create(#P, ZERO), table.create(#P, ZERO)
	for _, t in decoded.tris do
		for q, into in { [decoded.positions] = before, [P] = after } do
			local a = q[t[1]]
			local n = (q[t[2]] - a):Cross(q[t[3]] - a)
			for _, v in t do
				into[v] += n
			end
		end
	end
	out.normals = table.create(#P)
	for i, n in decoded.normals do
		out.normals[i] = if before[i].Magnitude > 1e-9 and after[i].Magnitude > 1e-9 and before[i].Unit:Dot(n) > 0.5 then swing(before[i].Unit, after[i].Unit) * n else n
	end
	for i, bone in decoded.bones do
		local p = bone.position
		local limb = string.match(bone.name, "[RL]$")
		out.bones[i] = { name = bone.name, parent = bone.parent, position = if limb then map[bone.name](p) else p }
	end
	return out
end

local C = Color3.fromRGB
local PANTS = { C(74, 92, 158), C(58, 62, 84), C(176, 141, 98), C(96, 74, 130), C(70, 118, 92), C(150, 72, 66), C(214, 204, 186) }
local SHOES = { C(217, 72, 75), C(247, 244, 236), C(60, 54, 70), C(140, 88, 54), C(35, 181, 166), C(255, 200, 70) }
local LIGHT, DARK = C(250, 246, 238), C(52, 46, 62)

local function apart(a: Color3, b: Color3): number
	return abs(a.R - b.R) + abs(a.G - b.G) + abs(a.B - b.B)
end

-- Colours in the order of the mesh's tags (palette column = tag index): skin shirt trim pants shoe sole.
function BodyPose.outfit(look, seed: number): { Color3 }
	local r = Random.new((seed * 7331 + 101) % 2147483647)
	local pants, shoe = PANTS[r:NextInteger(1, #PANTS)], SHOES[r:NextInteger(1, #SHOES)]
	if apart(pants, look.shirt) < 0.45 then -- no jumpsuits
		pants = if apart(PANTS[1], look.shirt) < 0.45 then PANTS[3] else PANTS[1]
	end
	return { look.skin, look.shirt, if apart(look.shirt, LIGHT) < 0.5 then DARK else LIGHT, pants, shoe, if apart(shoe, LIGHT) < 0.3 then C(196, 190, 200) else LIGHT }
end

----------------------------------------------------------------------------------------------------

function BodyPose.selfTest()
	-- IK: reaches what it can, keeps the bone lengths, stretches a little, never returns NaN
	local r = Random.new(7)
	local S = V(1.12, 1, 0.1)
	for _ = 1, 300 do
		local dir = V(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1))
		local dist = r:NextNumber(0.2, 5)
		local T = S + unit(dir, UP) * dist
		local E, W, k = BodyPose.ik(S, T, 1.5, 1.35, V(r:NextNumber(-1, 1), -1, r:NextNumber(-1, 1)))
		assert(abs((E - S).Magnitude - 1.5 * k) < 1e-3 and abs((W - E).Magnitude - 1.35 * k) < 1e-3, "bone length changed")
		assert(k >= 1 and k <= STRETCH + 1e-6, "stretch out of range")
		assert(dist > 2.85 * STRETCH * 0.998 or (W - T).Magnitude < 5e-3, "missed a target in reach: " .. dist)
	end
	for _, bad in { S, S + UP } do -- on the shoulder; along the pole
		local E = BodyPose.ik(S, bad, 1.5, 1.35, UP)
		assert(E.Magnitude == E.Magnitude, "NaN elbow")
	end

	-- the mesh and its skeleton
	local meshes = script.Parent:WaitForChild("meshes")
	local decoded = require(script.Parent:WaitForChild("MeshData")).decode(require(meshes:WaitForChild("BodyData")))
	assert(#decoded.tris < 9000, "the body got heavy: " .. #decoded.tris)
	local parentOf = {}
	for _, b in decoded.bones do
		assert(b.parent == nil or parentOf[b.parent] ~= nil, "parents come first")
		parentOf[b.name] = b.parent or false
	end
	local column = {}
	for v, tag in decoded.tags do
		local u = decoded.uvs[v].X * 8 - 0.5
		column[tag] = column[tag] or math.floor(u + 0.5)
		assert(abs(u - column[tag]) < 1e-3, "a vertex off its palette column")
		local sum = 0
		for _, k in decoded.skin[v].weights do
			sum += k
		end
		assert(abs(sum - 1) < 0.01, "weights")
	end
	for i, tag in { "skin", "shirt", "trim", "pants", "shoe", "sole" } do
		assert(column[tag] == i - 1, "palette order: " .. tag)
	end

	-- every silhouette, build and chair: joints meet the pose targets through the real bone chain, before and after a slap
	local Chairs = require(script.Parent:WaitForChild("Chairs"))
	local IDLE = 0.16 -- how far a resting hand wanders
	local function run(silhouette, build, id)
		local bones = {}
		do -- only the joints: reshaping all the flesh 60 times over is slow here
			local map = flesh(decoded.bones, silhouette, build)
			for i, b in decoded.bones do
				bones[i] = { name = b.name, parent = b.parent, position = if string.match(b.name, "[RL]$") then map[b.name](b.position) else b.position }
			end
		end
		local pos, chair = {}, Chairs.get(id)
		for _, b in bones do
			pos[b.name] = b.position
		end
		local rig = BodyPose.new(bones, chair, 3)
		local where = silhouette .. " " .. build .. " on " .. id
		local function joint(name)
			local chain, n = {}, name
			while n do
				table.insert(chain, 1, n)
				n = parentOf[n]
			end
			local cf = CFrame.identity
			for i, b in chain do
				cf = cf * CFrame.new(pos[b] - (if i > 1 then pos[chain[i - 1]] else ZERO)) * (rig.out[b] or CFrame.identity)
			end
			return cf
		end
		local function play(expr, seconds, cup)
			for _ = 1, seconds * 60 do
				rig:step(1 / 60, CFrame.identity, expr, cup)
				for name, cf in rig.out do
					assert(cf.Position.Magnitude < 2, "bone flew off: " .. name) -- also false for NaN
				end
				for s in SIDES do
					local p = joint("Hand" .. s).Position
					local floor = under(rig, s, p)
					assert(not floor or p.Y > floor - 0.09, where .. ": hand through what it rests on")
				end
			end
		end
		local function near(name, want, what, slack: number?)
			local p = joint(name).Position
			assert((p - want).Magnitude < (slack or 0.06), string.format("%s, %s: %s is at %s, want %s", where, what, name, tostring(p), tostring(want)))
		end
		play("idle", 1)
		for s in SIDES do
			near("Hand" .. s, rig.rest[s].at, "rest", IDLE)
			near("Foot" .. s, rig.legs[s].ankle, "rest")
		end
		assert(joint("HandR"):VectorToWorldSpace(V(0, -1, 0)).Y < -0.4, "palm down")
		for s in SIDES do -- the shoe stays out of the floor, and clear of the benches (2.6 off the axis) once the chair is turned
			local toe, foot = V(pos["Foot" .. s].X, -2.6, pos["Foot" .. s].Z - 0.8), joint("Foot" .. s)
			assert((foot * (toe - pos["Foot" .. s])).Y > Chairs.FLOOR - 0.06, where .. ": toes in the floor")
		end
		for _ = 1, 90 do
			rig:step(1 / 60, CFrame.identity, "idle", nil, math.pi / 2)
		end
		for s in SIDES do
			local toe = joint("Foot" .. s) * V(0, -0.2, -0.8)
			assert(toe.Z > -2.85, where .. ": toes in the bench: " .. toe.Z)
		end
		play("annoyed", 1.5)
		near("HandR", POSES.crossed.R.at, "crossed")
		play("drink", 1.5, V(0.1, 2.3, -1.3))
		near("HandR", V(0.1, 2.3, -1.3) + POSES.drink.R.at, "cup")
		near("HandL", rig.rest.L.at, "cup", IDLE)
		rig:hit(V(30, 0, 0))
		local before = joint("HandR").Position
		play("slapL", 0.2)
		assert((joint("HandR").Position - before).Magnitude > 0.5, "a slap throws the arm")
		play("idle", 3)
		near("HandR", rig.rest.R.at, "after a slap", IDLE)
		assert(rig.kick < 0.03 and rig.belly.Magnitude < 0.01, "legs and belly settle")
	end
	for _, id in Chairs.ORDER do
		run("classic", "regular", id)
		run("curvy", "slim", id)
		run("broad", "round", id)
	end

	-- reshaping: the neck still fits, the pieces asked for go, normals stay unit
	local m = BodyPose.shape(decoded, decoded.bones, "curvy", "round", { skin = true })
	assert(#m.tris < #decoded.tris and #m.positions == #decoded.positions, "only")
	for i, p in m.positions do
		assert(p.Y < 1.33 or decoded.positions[i].Y < 1.33 or (p - decoded.positions[i]).Magnitude < 0.01, "the neck moved")
		assert(abs(m.normals[i].Magnitude - 1) < 0.02, "normal")
	end

	for seed = 1, 60 do
		for _, shirt in { C(255, 90, 90), C(70, 70, 80), C(245, 245, 245), C(90, 200, 255) } do
			local o = BodyPose.outfit({ skin = C(240, 195, 150), shirt = shirt }, seed)
			assert(#o == 6 and apart(o[4], shirt) >= 0.4 and apart(o[3], shirt) >= 0.4, "outfit contrast")
		end
	end
	return true
end

return BodyPose
