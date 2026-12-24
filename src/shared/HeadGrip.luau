-- HeadGrip: the rules of a hand holding a customer's head (pure, selfTest). client/Grip puts them on screen.
-- A tilt is a Vector3 in radians in the customer's seat frame: X = chin up (+) or down, Y = turn, Z = ear to shoulder.
local G = {}

local rad, deg, abs, clamp = math.rad, math.deg, math.abs, math.clamp

G.DOWN, G.BACK, G.TURN, G.ROLL = rad(40), rad(40), rad(70), rad(38) -- how far a held head goes, by itself on each axis
G.NECK = 0.4 -- the neck's share of the tilt, the head bone does the rest
G.SLIP = 2 -- pulling this many times past the limit slips the hand off
G.YANK = 7 -- rad/s: a normal tilt stays under 4
G.ROUGH = 0.35 -- what one yank adds to the strain
G.CALM = 0.35 -- share of the limits: at less than this nobody minds being held
G.FUSS = { ticklish = 9, vip = 14, chatty = 18 } -- seconds bent all the way before they wriggle; the others put up with it
G.WRIGGLE = 1.8 -- seconds of wriggling: ease the head back in that time or it is free

local GRAB, TAP, SLOP = 0.22, 0.25, 0.03 -- seconds held still to grip, longest click that lets go, screen heights that count as moving
local ARM = 1.2 -- studs of drag for a radian, when the pull is square to the grip
local PAD = 0.04 -- half a finger, less what sinks in

-- Keeps a tilt inside the limits. Also returns how far it was: 1 = at the limit, 2 = twice past it.
function G.limit(t: Vector3): (Vector3, number)
	local x, y, z = t.X / (if t.X < 0 then G.DOWN else G.BACK), t.Y / G.TURN, t.Z / G.ROLL
	local far = math.sqrt(x * x + y * y + z * z)
	return if far > 1 then t / far else t, far
end

-- What a drag does to the tilt. lever = from the neck to the grip, plus a bit toward the camera; both in the seat frame.
-- Pulling the crown sideways rolls the head, pulling the chin sideways turns it.
function G.turn(lever: Vector3, drag: Vector3): Vector3
	return lever:Cross(drag) / (math.max(lever.Magnitude, 0.1) * ARM)
end

-- The use button with an empty hand. p = a table kept between calls, far = screen heights from where the press began.
-- "grab": held still on the head. "drag": the holding hand pulls. "release": a click of the holding hand. A rub is none of them.
function G.press(p, on: boolean, far: number, onHead: boolean, holding: boolean, dt: number): string?
	local event
	if on and not p.on then
		p.t, p.far, p.made = 0, 0, false
	end
	if on then
		p.t += dt
		p.far = math.max(p.far, far)
		if holding then
			event = if p.far > SLOP or p.t > TAP then "drag" else nil
		elseif onHead and p.far <= SLOP and p.t >= GRAB then
			p.made, event = true, "grab" -- letting go of the button now keeps the grip
		end
	elseif p.on and holding and not p.made and p.far <= SLOP and p.t <= TAP then
		event = "release"
	end
	p.on = on
	return event
end

-- Patience with being held bent: 0 = fine, 1 = starts to wriggle. fuss = G.FUSS of the customer, or nil.
function G.strain(s: number, far: number, fuss: number?, dt: number): number
	if fuss and far > G.CALM then
		return math.min(1, s + dt / fuss * math.min(far, 1))
	end
	return math.max(0, s - dt * 0.25)
end

-- Right glove, from design/rig.json: x, then how far each joint and the tip lie in front of the wrist.
local FINGERS = {
	Index = { -0.225, 0.5, 0.679, 0.809, 0.919 },
	Middle = { 0, 0.53, 0.72, 0.86, 0.98 },
	Ring = { 0.225, 0.5, 0.67, 0.789, 0.889 },
}
local THUMB = { { -0.2, -0.15 }, { -0.38, -0.32 }, { -0.47, -0.46 }, { -0.53, -0.58 } }

-- Curls the fingers round a surface. height(x, z) = its height in the frame of a right hand (palm down), nil = nothing there.
-- Returns a pose like the ones in Hands.POSES (degrees).
function G.wrap(height: (number, number) -> number?): { [string]: Vector3 }
	local pose = {}
	for name, f in FINGERS do
		local y, z, last = 0.02, -f[2], 0
		for k = 1, 3 do
			local len, a = f[k + 2] - f[k + 1], last
			for _ = 1, 3 do -- where the segment ends depends on its angle: settles in a few rounds
				local h = height(f[1], z - len * math.cos(a))
				a = clamp(if h then math.asin(clamp((h + PAD - y) / len, -1, 1)) else -1.4, last - 1.4, 0.2)
			end
			pose[name .. k] = Vector3.new(deg(a - last), 0, 0)
			y, z, last = y + len * math.sin(a), z - len * math.cos(a), a
		end
	end
	local y, last = -0.05, 0
	for k = 1, 3 do
		local from, to = THUMB[k], THUMB[k + 1]
		local len, h = from[1] - to[1], height(to[1], to[2])
		local a = if h then math.asin(clamp((y - h - PAD) / len, 0, 0.9)) else 1.1
		pose["Thumb" .. k] = Vector3.new(0, 0, deg(a - last))
		y, last = y - len * math.sin(a), a
	end
	return pose
end

function G.selfTest()
	-- hold and release
	local p, holding, log = {}, false, {}
	local function run(on: boolean, seconds: number, far: number, onHead: boolean)
		for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
			local e = G.press(p, on, far, onHead, holding, 1 / 60)
			if e then
				holding = if e == "grab" then true elseif e == "release" then false else holding
				log[#log + 1] = e
			end
		end
	end
	run(true, 0.1, 0, true)
	run(false, 0.1, 0, true)
	assert(#log == 0, "a click on the head is not a grip")
	run(true, 0.1, 0.1, true)
	run(true, 1, 0, true)
	run(false, 0.1, 0, true)
	assert(#log == 0, "a rub is not a grip, even when it pauses")
	run(true, 1, 0, false)
	run(false, 0.1, 0, false)
	assert(#log == 0, "holding the button beside the head grips nothing")
	run(true, 0.24, 0, true)
	assert(holding and log[1] == "grab", "held still on the head: grips")
	run(false, 0.5, 0, true)
	assert(holding and #log == 1, "the grip stays when the button comes up")
	run(true, 0.1, 0.2, true)
	run(false, 0.1, 0, true)
	assert(holding and log[#log] == "drag", "a quick drag tilts and keeps the grip")
	run(true, 0.6, 0, true)
	run(false, 0.1, 0, true)
	assert(holding, "a long press keeps the grip")
	run(true, 0.1, 0, true)
	run(false, 0.1, 0, true)
	assert(not holding and log[#log] == "release", "a click lets go")
	run(false, 1, 0, true)
	assert(not holding, "and it does not grip again by itself")

	-- limits: whatever the drag, the tilt stays inside, and each bone inside its rig.json limits (degrees)
	local NECK, HEAD = { -25, 30, 35, 25 }, { -30, 35, 60, 30 }
	for i = 0, 400 do
		local a, b = i * 2.4, i * 0.77
		local want = Vector3.new(math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)) * (i / 50)
		local t, far = G.limit(want)
		local _, again = G.limit(t)
		assert(again <= 1 + 1e-6 and (far > 1 or t == want), "limit() only touches what is past it")
		for bone, share in { [NECK] = G.NECK, [HEAD] = 1 - G.NECK } do
			local x = deg(t.X) * share
			assert(x >= bone[1] and x <= bone[2] and abs(deg(t.Y)) * share <= bone[3] and abs(deg(t.Z)) * share <= bone[4], "held past what the bone can do")
		end
	end

	-- directions, seen from the front (the customer faces -Z, so the camera's right is -X)
	local chin, crown = Vector3.new(0, 1, -2.2), Vector3.new(0, 1.8, -1.2)
	assert(G.turn(chin, Vector3.yAxis).X > 0, "lifting the chin tilts the head back")
	assert(G.turn(crown, -Vector3.yAxis).X < 0, "pulling the crown down bows the head")
	assert(G.turn(chin, Vector3.xAxis).Y < 0 and abs(G.turn(chin, Vector3.xAxis).Y) > abs(G.turn(chin, Vector3.xAxis).Z), "chin sideways: turns")
	assert(G.turn(crown, Vector3.xAxis).Z < 0 and abs(G.turn(crown, Vector3.xAxis).Z) > abs(G.turn(crown, Vector3.xAxis).Y), "crown sideways: rolls")
	assert(G.turn(Vector3.new(0, 1.8, 1.2), Vector3.yAxis).X < 0, "from behind, lifting bares the nape")

	-- patience
	local function until1(fuss: number?, far: number): number
		local s, t = 0, 0
		while s < 1 and t < 100 do
			s = G.strain(s, far, fuss, 0.1)
			t += 0.1
		end
		return t
	end
	assert(abs(until1(G.FUSS.ticklish, 1) - G.FUSS.ticklish) < 0.3 and until1(G.FUSS.ticklish, 0.5) > G.FUSS.ticklish * 1.5, "bent further, out of patience sooner")
	assert(until1(G.FUSS.ticklish, 0.2) >= 100 and until1(nil, 1) >= 100, "a comfortable head and a calm customer stay put")
	assert(G.strain(1, 0, 9, 1) < 1, "easing the head back calms them")

	-- fingers follow a head-sized ball under the palm, and close all the way where there is nothing
	local R = 1.05
	local function ball(x: number, z: number): number?
		local d = R * R - x * x - (z + 0.3) ^ 2
		return if d > 0 then math.sqrt(d) - R - 0.16 else nil
	end
	local pose = G.wrap(ball)
	for name, f in FINGERS do
		local y, z, a = 0.02, -f[2], 0
		for k = 1, 3 do
			a += rad(pose[name .. k].X)
			y, z = y + (f[k + 2] - f[k + 1]) * math.sin(a), z - (f[k + 2] - f[k + 1]) * math.cos(a)
		end
		local off = math.sqrt(f[1] ^ 2 + (z + 0.3) ^ 2 + (y + R + 0.16) ^ 2) - R
		assert(off > -0.03 and off < 0.12, name .. " tip is " .. off .. " off the ball")
	end
	local fist = G.wrap(function()
		return nil
	end)
	assert(fist.Middle1.X < -60 and fist.Thumb1.Z > 40, "nothing to hold: the hand closes")
	return true
end

return G
