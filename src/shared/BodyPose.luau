-- BodyPose: everything about the seated customer's body that needs no Instances: the key poses, the two-bone arm IK, the
-- springs that fling arms, legs and belly after a slap, builds (scaled copies of the one mesh) and outfit colours.
-- client/Body.luau draws the result. Sheets: design/png/07..09. Poses are a copy of design/rig.json `poses.body` (keep in step;
-- design/gen_body.py draws them with this same IK). Space: customer data space (origin = seat, faces -Z, studs).
local BodyPose = {}

local V = Vector3.new
local ZERO, UP = Vector3.zero, Vector3.yAxis
local RAD = math.pi / 180
local sin, cos, clamp, exp, min, max = math.sin, math.cos, math.clamp, math.exp, math.min, math.max

-- One arm of a pose, drawn for the right arm (the left mirrors it unless the pose has its own L).
--   at = wrist, pole = where the elbow points, fingers / palm = hand direction and palm normal, curl = degrees,
--   on = what `at` rides: the seat, the chest, or the cup (then `at` is the offset from it).
local function arm(at, pole, fingers, palm, curl, on: string?)
	return { at = at, pole = pole, fingers = fingers, palm = palm, curl = curl, on = on or "seat" }
end
local function mirror(a)
	local function m(v)
		return V(-v.X, v.Y, v.Z)
	end
	return arm(m(a.at), m(a.pole), m(a.fingers), m(a.palm), a.curl, a.on)
end

local REST = arm(V(1.6, 0.64, -0.43), V(0.2, -0.1, 1), V(0, -0.12, -1), V(0, -1, 0), 30)
local FLUNG = arm(V(2.1, 1.85, -0.45), V(0.4, -1, 0.3), V(0.7, 0.8, -0.1), V(0, 0.2, -1), -8, "chest")
local GUARD = arm(V(1.18, 1.4, -0.8), V(0.5, -1, 0.3), V(-0.1, 1, 0.1), V(-0.5, 0, -0.8), 25, "chest")
-- rise / fall = how fast the pose fades in and out (per second); kick = degrees the feet swing up
local POSES = {
	rest = { R = REST },
	flinch = { R = arm(V(1.2, 1.45, -0.75), V(0.5, -1, 0.3), V(0.15, 1, -0.1), V(-0.1, 0.1, -1), 10, "chest"), kick = 14, rise = 30, fall = 6 },
	recoilL = { R = FLUNG, L = mirror(GUARD), kick = 34, rise = 60, fall = 6 }, -- hit on the left cheek
	recoilR = { R = GUARD, L = mirror(FLUNG), kick = 34, rise = 60, fall = 6 },
	knocked = { R = FLUNG, kick = 45, rise = 60, fall = 5 },
	crossed = {
		R = arm(V(-0.16, 0.56, -0.98), V(0.7, -0.9, 0.1), V(-1, 0.1, 0.25), V(0, 0, 1), 18, "chest"),
		L = arm(V(0.14, 0.8, -1.06), V(-0.7, -0.9, 0.1), V(1, 0.05, 0.2), V(0, 0, 1), 18, "chest"),
		rise = 6, fall = 5,
	},
	cheer = { R = arm(V(1.6, 2.1, -0.45), V(1, -0.6, 0.2), V(0.25, 1, -0.1), V(-0.3, 0, -1), 0, "chest"), kick = 10, rise = 11, fall = 5 },
	drink = { R = arm(V(0.36, -0.42, -0.05), V(1, -0.8, 0), V(-0.45, 0.9, -0.1), V(-1, -0.3, 0), 38, "cup"), L = mirror(REST), rise = 9, fall = 6 },
}
for _, p in POSES do
	p.L = p.L or mirror(p.R)
	p.kick = p.kick or 0
end
BodyPose.POSES = POSES

-- CustomerView expression -> body pose; anything else sits relaxed.
local EXPR = {
	surprised = "flinch", wince = "flinch", slapL = "recoilL", slapR = "recoilR", knocked = "knocked",
	annoyed = "crossed", happy = "cheer", drink = "drink",
}
local CUP = V(0, 2.36, -1.32) -- where a cup is while they drink, if nobody says
local STRETCH = 1.15 -- cartoon arms: this much past full reach
local ARMREST = { x0 = 1.3, x1 = 2, z = -0.75, y = 0.62 } -- a wrist over the pad never sinks below y
local DT = 1 / 120

----------------------------------------------------------------------------------------------------
-- Geometry

local function unit(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-5 then v.Unit else fallback
end

-- Shoulder S, wanted wrist T, bone lengths, elbow direction -> elbow, reached wrist, stretch factor (1 = none).
function BodyPose.ik(S: Vector3, T: Vector3, l1: number, l2: number, pole: Vector3): (Vector3, Vector3, number)
	local u = unit(T - S, V(0, 0, -1))
	local d = (T - S).Magnitude
	local k = clamp(d / ((l1 + l2) * 0.999), 1, STRETCH)
	l1, l2 = l1 * k, l2 * k
	d = clamp(d, math.abs(l1 - l2) + 0.05, l1 + l2 - 1e-4)
	local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
	local side = pole - u * pole:Dot(u)
	if side.Magnitude < 1e-3 then
		side = u:Cross(if math.abs(u.X) < 0.9 then Vector3.xAxis else UP)
	end
	return S + u * a + side.Unit * math.sqrt(max(l1 * l1 - a * a, 0)), S + u * d, k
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

function BodyPose.new(bones, seed: number?)
	local at = {}
	for _, b in bones do
		at[b.name] = b.position
	end
	local self = setmetatable({ out = {}, arms = {}, w = {}, t = ((seed or 0) % 97) * 0.37, belly = ZERO, bellyV = ZERO, kick = 0, kickV = 0 }, Rig)
	for name in POSES do
		self.w[name] = if name == "rest" then 1 else 0
	end
	for _, s in { "R", "L" } do
		local S, E, W = at["UpperArm" .. s], at["LowerArm" .. s], at["Hand" .. s]
		local d1, d2 = E - S, W - E
		self.arms[s] = {
			S = S, d1 = d1, d2 = d2, l1 = d1.Magnitude, l2 = d2.Magnitude, side = d2.Unit:Cross(UP).Unit,
			p = POSES.rest[s].at, v = ZERO, flop = ZERO, flopV = ZERO,
		}
	end
	self:step(0, CFrame.identity, "idle")
	return self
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
	self.kickV += m * 0.12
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

-- chest = the Chest joint's movement (bind-pose data point -> posed), expr = the face expression, cup = data-space point.
function Rig:step(dt: number, chest: CFrame, expr: string, cup: Vector3?)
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

	-- blend the pose targets
	local kick = 0
	for s, a in self.arms do
		local at, pole, fingers, palm, curl = ZERO, ZERO, ZERO, ZERO, 0
		for name, p in POSES do
			local k = w[name] / total
			if k > 0.002 then
				local q = p[s]
				local pt, pl, fi, pa = q.at, q.pole, q.fingers, q.palm
				if q.on == "chest" then
					pt, pl, fi, pa = chest * pt, rot * pl, rot * fi, rot * pa
				elseif q.on == "cup" then
					pt += cup or CUP
				end
				if name == "cheer" then -- waving, the two hands out of step
					local wave = sin(t * 13.8 + (if s == "R" then 0 else 1.7))
					pt += V(wave * 0.12, 0, 0)
					fi += V(wave * 0.35, 0, 0)
				end
				at, pole, fingers, palm, curl = at + pt * k, pole + pl * k, fingers + fi * k, palm + pa * k, curl + q.curl * k
				if s == "R" then
					kick += p.kick * k
				end
			end
		end
		a.goal, a.pole, a.fingers, a.palm = at, pole, fingers, palm
		a.curl = curl + sin(t * 1.5 + (if s == "R" then 0 else 2)) * 4 -- fingers never quite still
	end

	-- springs, in small fixed steps (a hitch loses time instead of blowing up)
	local n = min(math.ceil(dt / DT - 1e-6), 8)
	local h = if n > 0 then min(dt / n, DT) else 0
	for _ = 1, n do
		for _, a in self.arms do
			local v0 = a.v
			a.p, a.v = spring(a.p, a.v, a.goal, 4, 0.45, h)
			local x = math.abs(a.p.X)
			if a.p.Y < ARMREST.y and x > ARMREST.x0 and x < ARMREST.x1 and a.p.Z > ARMREST.z then
				a.p = V(a.p.X, ARMREST.y, a.p.Z)
				a.v = V(a.v.X, math.abs(a.v.Y) * 0.3, a.v.Z)
			end
			-- the hand is heavy: it lags behind whatever the wrist just did
			a.flopV += unit(a.fingers, V(0, 0, -1)):Cross(v0 - a.v) * 0.5
			a.flop, a.flopV = spring(a.flop, a.flopV, ZERO, 4, 0.3, h)
			a.flop = clampLen(a.flop, 0.7)
		end
		self.belly, self.bellyV = spring(self.belly, self.bellyV, ZERO, 3.2, 0.18, h)
		self.belly = clampLen(self.belly, 0.12)
		self.kick, self.kickV = spring(self.kick, self.kickV, kick * RAD, 1.8, 0.35, h)
		if self.kick < 0 then -- feet land on the footrest
			self.kick, self.kickV = 0, math.abs(self.kickV) * 0.25
		end
	end
	self.kick = min(self.kick, 55 * RAD)

	-- solve
	local out = self.out
	out.Belly = CFrame.new(self.belly + V(0, 0, -0.012 * sin(t * 1.5)))
	for s, a in self.arms do
		local S = chest * a.S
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
		out["UpperArm" .. s] = rot:Inverse() * upper
		out["LowerArm" .. s] = CFrame.new(a.d1 * (k - 1)) * (upper:Inverse() * lower)
		out["Hand" .. s] = CFrame.new(a.d2 * (k - 1)) * (lower:Inverse() * hand)
		out["Fingers" .. s] = CFrame.Angles(-a.curl * RAD, 0, 0)
		out["Thumb" .. s] = CFrame.Angles(0, (if s == "R" then -0.6 else 0.6) * a.curl * RAD, 0)
		local up = self.kick * (if s == "R" then 1 else 0.6)
		local tap = if s == "R" then max(0, sin(t * 15)) * 14 * RAD * w.crossed else 0 -- the annoyed foot
		out["Shin" .. s] = CFrame.Angles(up, 0, 0)
		out["Foot" .. s] = CFrame.Angles(tap - up * 0.5, 0, 0)
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- Builds and outfits

-- wide = whole body across, deep = shirt front to back, belly = extra studs of tummy
BodyPose.BUILDS = {
	slim = { wide = 0.9, deep = 0.9, belly = 0 },
	regular = { wide = 1, deep = 1, belly = 0 },
	broad = { wide = 1.12, deep = 1.06, belly = 0 },
	round = { wide = 1.06, deep = 1.08, belly = 0.16 },
}

-- body = Looks.get(seed).body, the traits that already shape the cape.
function BodyPose.buildFor(body): string
	return if body.belly > 0 then "round" elseif body.shoulders < 0.96 then "slim" elseif body.shoulders > 1.07 then "broad" else "regular"
end

-- A scaled copy of the decoded mesh. Heights stay: the seat, the armrests and the neck do not move.
-- cape = draw the barber's cape. It hides the sleeve cuffs, so they go, and the shirt is drawn in a little or a raised arm
-- pushes it through (tools/blender/build_body.py `tucked` previews the same).
function BodyPose.scaled(decoded, build: string, cape: boolean?)
	local b = BodyPose.BUILDS[build]
	local out = table.clone(decoded)
	out.positions, out.normals, out.bones = table.create(#decoded.positions), table.create(#decoded.normals), {}
	for i, p in decoded.positions do
		local tag, n = decoded.tags[i], decoded.normals[i]
		if cape and tag == "shirt" then
			local k = clamp((p.Y - 0.35) / 0.35, 0, 1)
			p -= n * (0.075 * k * k * (3 - 2 * k))
		end
		local z, deep = p.Z, 1
		if tag == "shirt" or tag == "cape" or tag == "hem" then
			deep = b.deep
			z = (z - 0.05) * deep + 0.05
			if n.Z < 0 then
				z -= b.belly * exp(-((p.Y - 0.35) / 0.4) ^ 2 - (p.X / 0.7) ^ 2)
			end
		end
		out.positions[i] = V(p.X * b.wide, p.Y, z)
		out.normals[i] = V(n.X / b.wide, n.Y, n.Z / deep).Unit
	end
	local hidden = if cape then { trim = true } else { cape = true, hem = true }
	out.tris = {}
	for _, t in decoded.tris do
		if not hidden[decoded.tags[t[1]]] then
			table.insert(out.tris, t)
		end
	end
	for i, bone in decoded.bones do
		local p = bone.position
		out.bones[i] = { name = bone.name, parent = bone.parent, position = V(p.X * b.wide, p.Y, p.Z) }
	end
	return out
end

local C = Color3.fromRGB
local PANTS = { C(74, 92, 158), C(58, 62, 84), C(176, 141, 98), C(96, 74, 130), C(70, 118, 92), C(150, 72, 66), C(214, 204, 186) }
local SHOES = { C(217, 72, 75), C(247, 244, 236), C(60, 54, 70), C(140, 88, 54), C(35, 181, 166), C(255, 200, 70) }
local LIGHT, DARK = C(250, 246, 238), C(52, 46, 62)
local CAPE, HEM = C(35, 181, 166), C(247, 244, 236) -- the salon's, whoever wears it

local function apart(a: Color3, b: Color3): number
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
end

-- Colours in the order of the mesh's tags (palette column = tag index): skin shirt trim pants shoe sole cape hem.
function BodyPose.outfit(look, seed: number): { Color3 }
	local r = Random.new((seed * 7331 + 101) % 2147483647)
	local pants, shoe = PANTS[r:NextInteger(1, #PANTS)], SHOES[r:NextInteger(1, #SHOES)]
	if apart(pants, look.shirt) < 0.45 then -- no jumpsuits
		pants = if apart(PANTS[1], look.shirt) < 0.45 then PANTS[3] else PANTS[1]
	end
	return { look.skin, look.shirt, if apart(look.shirt, LIGHT) < 0.5 then DARK else LIGHT, pants, shoe, if apart(shoe, LIGHT) < 0.3 then C(196, 190, 200) else LIGHT, CAPE, HEM }
end

----------------------------------------------------------------------------------------------------

function BodyPose.selfTest()
	-- IK: reaches what it can, keeps the bone lengths, stretches a little, never returns NaN
	local r = Random.new(7)
	local S = V(0.9, 1.02, 0.08)
	for _ = 1, 300 do
		local dir = V(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1))
		local dist = r:NextNumber(0.1, 3)
		local T = S + unit(dir, UP) * dist
		local E, W, k = BodyPose.ik(S, T, 0.86, 0.84, V(r:NextNumber(-1, 1), -1, r:NextNumber(-1, 1)))
		assert(math.abs((E - S).Magnitude - 0.86 * k) < 1e-3 and math.abs((W - E).Magnitude - 0.84 * k) < 1e-3, "bone length changed")
		assert(k >= 1 and k <= STRETCH + 1e-6, "stretch out of range")
		assert(dist > 1.7 * STRETCH * 0.998 or (W - T).Magnitude < 5e-3, "missed a target in reach: " .. dist)
	end
	for _, bad in { S, S + UP } do -- on the shoulder; along the pole
		local E = BodyPose.ik(S, bad, 0.86, 0.84, UP)
		assert(E.Magnitude == E.Magnitude, "NaN elbow")
	end

	-- the mesh and its skeleton
	local decoded = require(script.Parent:WaitForChild("MeshData")).decode(require(script.Parent:WaitForChild("meshes"):WaitForChild("BodyData")))
	assert(#BodyPose.scaled(decoded, "slim").tris < 4000 and #BodyPose.scaled(decoded, "slim", true).tris < 5600, "the body got heavy")
	local parentOf, posOf = {}, {}
	for _, b in decoded.bones do
		assert(b.parent == nil or posOf[b.parent], "parents come first")
		parentOf[b.name], posOf[b.name] = b.parent or false, b.position
	end
	local column = {}
	for v, tag in decoded.tags do
		local u = decoded.uvs[v].X * 8 - 0.5
		column[tag] = column[tag] or math.floor(u + 0.5)
		assert(math.abs(u - column[tag]) < 1e-3, "a vertex off its palette column")
		local sum = 0
		for _, k in decoded.skin[v].weights do
			sum += k
		end
		assert(math.abs(sum - 1) < 0.01, "weights")
	end
	for i, tag in { "skin", "shirt", "trim", "pants", "shoe", "sole", "cape", "hem" } do
		assert(column[tag] == i - 1, "palette order: " .. tag)
	end

	-- every build: joints meet the pose targets through the real bone chain, before and after a slap
	local function joint(out, bones, name)
		local pos = {}
		for _, b in bones do
			pos[b.name] = b.position
		end
		local chain, n = {}, name
		while n do
			table.insert(chain, 1, n)
			n = parentOf[n]
		end
		local cf = CFrame.identity
		for i, b in chain do
			cf = cf * CFrame.new(pos[b] - (if i > 1 then pos[chain[i - 1]] else ZERO)) * (out[b] or CFrame.identity)
		end
		return cf
	end
	for build in BodyPose.BUILDS do
		local bones = BodyPose.scaled(decoded, build).bones
		local rig = BodyPose.new(bones, 3)
		local function run(expr, seconds, cup)
			for _ = 1, seconds * 60 do
				rig:step(1 / 60, CFrame.identity, expr, cup)
				for name, cf in rig.out do
					assert(cf.Position.Magnitude < 2, "bone flew off: " .. name) -- also false for NaN
				end
				for _, s in { "R", "L" } do
					local p = joint(rig.out, bones, "Hand" .. s).Position
					assert(p.Y > 0.55 or math.abs(p.X) < 1.3 or math.abs(p.X) > 2 or p.Z < -0.75, build .. ": hand through the armrest")
				end
			end
		end
		local function near(name, want, what)
			local p = joint(rig.out, bones, name).Position
			assert((p - want).Magnitude < 0.06, string.format("%s %s: %s is at %s, want %s", build, what, name, tostring(p), tostring(want)))
		end
		run("idle", 1)
		near("HandR", REST.at, "rest")
		near("HandL", mirror(REST).at, "rest")
		local palm = joint(rig.out, bones, "HandR"):VectorToWorldSpace(V(0, -1, 0))
		assert(palm.Y < -0.95, "palm lies on the armrest")
		run("annoyed", 2)
		near("HandR", POSES.crossed.R.at, "crossed")
		run("drink", 2, V(0.1, 2.3, -1.3))
		near("HandR", V(0.1, 2.3, -1.3) + POSES.drink.R.at, "cup")
		near("HandL", mirror(REST).at, "cup")
		rig:hit(V(30, 0, 0))
		local before = joint(rig.out, bones, "HandR").Position
		run("slapL", 0.2)
		assert((joint(rig.out, bones, "HandR").Position - before).Magnitude > 0.5, "a slap throws the arm")
		run("idle", 4)
		near("HandR", REST.at, "after a slap")
		assert(rig.kick < 0.02 and rig.belly.Magnitude < 0.01, "legs and belly settle")
	end

	for seed = 1, 60 do
		for _, shirt in { C(255, 90, 90), C(70, 70, 80), C(245, 245, 245), C(90, 200, 255) } do
			local o = BodyPose.outfit({ skin = C(240, 195, 150), shirt = shirt }, seed)
			assert(#o == 8 and apart(o[4], shirt) >= 0.4 and apart(o[3], shirt) >= 0.4, "outfit contrast")
		end
	end
	return true
end

return BodyPose
