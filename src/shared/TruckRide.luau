-- TruckRide: how the supply truck arrives, opens and leaves, as numbers only: every value is a function of the time, so a skip is
-- just the last moment. client/Truck draws it; tools/blender/render_truck_ride.py draws the same. Contract: design/TRUCK.md.
-- mesh = Shared.meshes.SupplyTruck: its fields are read here, never copied. World studs, the player looks towards -Z.
local TruckRide = {}

export type Kind = "full" | "short" | "leave"
export type Pose = {
	x: number, -- truck origin
	z: number, -- truck origin Z (far lane into the kerb)
	yaw: number, -- radians about Y (under 0 = nose towards +Z / camera)
	roll: number, -- radians about X (body leans outward in the drift)
	steer: number, -- front wheel turn about Y, radians (counter-steer)
	drift: number, -- 0..1 tire slip intensity (smoke & skid marks)
	nod: number, -- radians about Z, under 0 = nose down
	shake: number, -- knock, studs along Z on slats and bar
	up: number, -- shutter 0..1
	out: number, -- counter 0..1
	lamp: number, -- 0..1
	goods: number, -- seconds since the first thing hopped on, under 0 before
	seller: number, -- Fringe 0 hidden .. 1 up (a little over 1 on the way)
}

TruckRide.LENGTH = { full = 4.2, short = 2, leave = 1.8 }
TruckRide.GOODS = 0.85 -- Pose.goods once everything is on the counter

local V, C = Vector3.new, Color3.fromRGB
local START, LANE_Z = -46, -46.5 -- full: enters fast from the far lane
local STOPPED, BRAKE = 2.2, 1.5 -- full: when it stands still, how long it brakes
local SLIDE, SLIDE_Z, SLID = 16, -2.6, 0.9 -- short: quick angled pull-in
local DROP, ACCEL, EXIT_SPEED = 0.35, 0.55, 34 -- leave: shutter drop, accel seconds, cruising speed (studs/s)
local STICK = 0.25 -- of the shutter's way: there it sticks
local HIGH = 3.2 -- of a place's height, what the browse camera has to show
local CUT_WIN = 2.3 -- full: cut from the hero drift shot to the shutter window

local function ease(t: number, from: number, to: number): number
	local k = math.clamp((t - from) / (to - from), 0, 1)
	return k * k * (3 - 2 * k)
end

-- Comes up a little too far and settles.
local function pop(t: number, from: number, to: number): number
	local k = math.clamp((t - from) / (to - from), 0, 1) - 1
	return 1 + 2.7 * k ^ 3 + 1.7 * k ^ 2
end

local function rattle(t: number, at: number): number
	local s = t - at
	return if s < 0 or s > 0.18 then 0 else 0.05 * (1 - s / 0.18) * math.cos(s * 90)
end

function TruckRide.stop(mesh): Vector3
	return V(-mesh.shutter.x, -0.35, -35.5) -- the window's middle at x = 0
end

function TruckRide.pose(mesh, kind: Kind, t: number): Pose
	t = math.clamp(t, 0, TruckRide.LENGTH[kind])
	local stop = TruckRide.stop(mesh)
	local x, z = stop.X, stop.Z
	local p: Pose = { x = x, z = z, yaw = 0, roll = 0, steer = 0, drift = 0, nod = 0, shake = 0, up = 0, out = 0, lamp = 0, goods = -1, seller = 0 }
	if kind == "full" then
		local v = (x - START) / (STOPPED - BRAKE / 2)
		local left = math.max(0, STOPPED - t)
		p.x = if left > BRAKE then START + v * t else x - v * left * left / (2 * BRAKE)
		local u = math.clamp(t / STOPPED, 0, 1)
		-- One sweeping drift across from the far lane to the kerb: tail swings out, nose aims toward the camera,
		-- then a crisp counter-steer whips the body dead parallel right as it stops.
		p.z = LANE_Z + (z - LANE_Z) * ease(u, 0.12, 0.94)
		local slide = ease(u, 0.06, 0.36) * (1 - ease(u, 0.44, 0.78))
		local kick = ease(u, 0.72, 0.85) * (1 - ease(u, 0.86, 0.99))
		p.yaw = -0.46 * slide + 0.07 * kick
		p.steer = 0.50 * slide - 0.18 * kick
		p.roll = -0.055 * ease(u, 0.10, 0.40) * (1 - ease(u, 0.52, 0.84)) + 0.028 * ease(u, 0.70, 0.86) * (1 - ease(u, 0.88, 1.0))
		p.drift = ease(u, 0.14, 0.32) * (1 - ease(u, 0.78, 0.98))
		if t < STOPPED then
			p.nod = -0.044 * ease(t, STOPPED - BRAKE, STOPPED - BRAKE + 0.35) + 0.005 * math.sin(t * 19) * math.min(1, left / BRAKE)
		else -- rocks back once on the suspension
			p.nod = -0.044 * (1 - ease(t, STOPPED, STOPPED + 0.32)) * math.cos((t - STOPPED) * 16)
			p.roll = 0.018 * (1 - ease(t, STOPPED, STOPPED + 0.30)) * math.sin((t - STOPPED) * 14)
		end
		p.shake = rattle(t, 2.38) + rattle(t, 2.54) + rattle(t, 2.88)
		p.up = STICK * ease(t, 2.70, 2.86) + (1 - STICK) * math.clamp((t - 2.92) / 0.46, 0, 1) ^ 1.4
		p.lamp = math.clamp((t - 2.70) / 0.08, 0, 1)
		p.goods = math.min(t - 3.35, TruckRide.GOODS)
		p.seller = pop(t, 3.70, TruckRide.LENGTH.full)
	elseif kind == "short" then
		local left = math.max(0, 1 - t / SLID)
		local u = math.clamp(t / SLID, 0, 1)
		local flick = math.sin(math.pi * ease(u, 0, 1)) * left
		p.x = x - SLIDE * left * left
		p.z = z + SLIDE_Z * left * left
		p.yaw = -0.20 * flick
		p.steer = 0.24 * flick
		p.roll = -0.026 * flick
		p.drift = if u < 1 then 0.72 * math.sin(math.pi * u) else 0
		p.nod = if left > 0 then -0.032 * ease(t, 0, 0.25) else -0.032 * (1 - ease(t, SLID, SLID + 0.3)) * math.cos((t - SLID) * 16)
		p.up = math.clamp((t - 0.9) / 0.6, 0, 1) ^ 1.4
		p.lamp = math.clamp((t - 0.9) / 0.08, 0, 1)
		p.goods = math.min(t - 1.1, TruckRide.GOODS)
		p.seller = pop(t, 1.5, 2)
	else
		p.up = 1 - math.clamp(t / DROP, 0, 1) ^ 2
		p.goods = TruckRide.GOODS * (1 - t / 0.15) -- the hops, backwards
		p.seller = 1 - ease(t, 0, 0.2)
		p.lamp = 1 - math.clamp((t - DROP) / 0.05, 0, 1)
		p.shake = rattle(t, DROP)
		local gone = math.max(0, t - DROP)
		-- Smooth brisk launch up to cruising speed so it leaves even ultrawide screens cleanly without jumping.
		local dist = if gone < ACCEL then (EXIT_SPEED / (2 * ACCEL)) * gone * gone else (EXIT_SPEED * ACCEL / 2) + EXIT_SPEED * (gone - ACCEL)
		p.x = x + dist
		p.drift = if gone > 0 and gone < 0.55 then 0.68 * (1 - ease(gone, 0.12, 0.55)) else 0
		p.nod = 0.038 * ease(t, DROP, DROP + 0.18) * (1 - 0.6 * ease(t, DROP + ACCEL, DROP + ACCEL + 0.4))
	end
	p.out = math.clamp((p.up - 0.75) / 0.25, 0, 1) -- shut, the slats stand in its way
	return p
end

----------------------------------------------------------------------------------------------------
-- Cameras. An angle that shows a certain width: narrower screens look wider up and down.

local DRIFT_EYE_0, DRIFT_EYE_1 = V(-2.0, 4.0, -23.2), V(16.0, 4.6, -22.8)
local DRIFT_LOOK_0, DRIFT_LOOK_1 = V(-26.0, 5.2, -45.5), V(2.5, 5.4, -35.5)
local WINDOW = { V(0, 6, -22.4), V(0, 6.7, -31), 48 }
local EYE, LOOK = V(0, 7, -22.4), V(0, 5.1, -31)

-- How much of the truck the counter shot shows, studs at the counter. ROOMY = the whole window, its awning and Fringe with air round them.
-- Small screens come closer, down to CLOSE, so that a place stays PLACE pixels wide for a finger and its label. (The eye cannot back off: the salon.)
local ROOMY, CLOSE, PLACE = V(18.5, 9.6, 0), V(14.8, 7, 0), 100
local SPACING, AWAY = 1.6, 7.9 -- studs from one place to the next, from the eye to the counter

local function browse(aspect: number, across: number): (Vector3, Vector3, number)
	local far = math.clamp((across * SPACING / PLACE - CLOSE.X) / (ROOMY.X - CLOSE.X), 0, 1)
	local need = CLOSE:Lerp(ROOMY, far)
	return EYE, LOOK, math.deg(2 * math.atan(math.max(need.Y, need.X / aspect) / 2 / AWAY))
end

-- Eye, look, vertical field of view in degrees. across = the screen's width in pixels.
function TruckRide.camera(kind: Kind, t: number, aspect: number, across: number): (Vector3, Vector3, number)
	if kind ~= "full" or t >= TruckRide.LENGTH.full then
		return browse(aspect, across)
	end
	local wide = math.max(1, 16 / 9 / aspect)
	if t < CUT_WIN then
		-- One sweeping low hero shot across the entire drift, no hard cuts while driving.
		local k = ease(t, 0, STOPPED)
		local eye = DRIFT_EYE_0:Lerp(DRIFT_EYE_1, k)
		local look = DRIFT_LOOK_0:Lerp(DRIFT_LOOK_1, k)
		local baseFov = 54 - 4 * ease(t, 1.0, STOPPED)
		local fov = math.deg(2 * math.atan(math.tan(math.rad(baseFov / 2)) * wide))
		return eye, look, fov
	end
	local fov = math.deg(2 * math.atan(math.tan(math.rad(WINDOW[3] / 2)) * wide))
	local e = ease(t, 3.38, TruckRide.LENGTH.full)
	if e == 0 then
		return WINDOW[1], WINDOW[2], fov
	end
	local eye, look, open = browse(aspect, across)
	return WINDOW[1]:Lerp(eye, e), WINDOW[2]:Lerp(look, e), fov + (open - fov) * e
end

----------------------------------------------------------------------------------------------------
-- The shutter

-- A point h studs up the track: straight up to the drum's axle, then round it, inwards.
local function track(s, h: number): (number, number)
	local a = math.max(0, h - s.top) / s.radius
	return math.min(h, s.top) + s.radius * math.sin(a), s.z - s.radius + s.radius * math.cos(a)
end

-- Slat i (1 = the lowest): y and z of its top edge, turn about X.
function TruckRide.slat(mesh, i: number, up: number): (number, number, number)
	local s = mesh.shutter
	local h = s.bottom + s.bar + i * s.pitch + up * s.travel
	local y, z = track(s, h)
	local y0, z0 = track(s, h - s.pitch)
	return y, z, math.atan2(z - z0, y - y0)
end

-- Sounds (Config.SFX ids), in order. shutter_stop ends shutter_up; truck_loop ends when the truck stands still.
local CUES = {
	full = {
		{ at = 0, sfx = "truck_loop" }, { at = 0.15, sfx = "truck_horn" }, { at = 0.65, sfx = "truck_brake" }, { at = 2.38, sfx = "truck_knock" },
		{ at = 2.70, sfx = "shutter_up" }, { at = 2.86, sfx = "shutter_stop" }, { at = 2.92, sfx = "shutter_up" }, { at = 3.40, sfx = "shutter_stop" },
		{ at = 3.70, sfx = "pop" },
	},
	short = {
		{ at = 0, sfx = "truck_loop" }, { at = 0.10, sfx = "truck_horn" }, { at = 0.20, sfx = "truck_brake" }, { at = 0.90, sfx = "shutter_up" },
		{ at = 1.50, sfx = "shutter_stop" },
	},
	leave = {
		{ at = 0, sfx = "shutter_up" }, { at = DROP, sfx = "shutter_stop" }, { at = DROP, sfx = "truck_loop" }, { at = 0.45, sfx = "truck_horn" },
		{ at = 0.45, sfx = "truck_brake" },
	},
}
function TruckRide.cues(kind: Kind): { { at: number, sfx: string } }
	return CUES[kind]
end

----------------------------------------------------------------------------------------------------
-- The street it drives down. No camera here sees the shop front, so it is not in it.
-- Ground spans x = -72..110 (width 182, center 19) to match meshes/TruckStreet (WEST=-68, EAST=106).

-- From the right: width, height, wall.
local HOUSES = {
	{ 22, 19, C(196, 132, 116) }, { 18, 15, C(140, 152, 180) }, { 22, 22, C(212, 188, 142) }, { 17, 16, C(132, 168, 148) },
	{ 19, 20, C(178, 134, 156) }, { 17, 15, C(206, 156, 122) }, { 17, 21, C(134, 146, 178) }, { 14, 17, C(196, 166, 128) },
	{ 18, 19, C(168, 144, 184) }, { 16, 16, C(198, 152, 128) },
}
local LIT, CORNICE = C(255, 226, 160), C(96, 82, 104)

-- withHouses = false returns only the road, kerbs, pavements and lane dashes (when meshes/TruckStreet supplies the buildings).
function TruckRide.set(withHouses: boolean?): { { cf: CFrame, size: Vector3, color: Color3, material: string } }
	local parts = {}
	local function box(size: Vector3, at: Vector3, color: Color3, material: string)
		table.insert(parts, { cf = CFrame.new(at), size = size, color = color, material = material })
	end
	box(V(182, 1, 8.6), V(19, -0.5, -25.3), C(188, 184, 178), "Concrete") -- pavement
	box(V(182, 1, 0.7), V(19, -0.48, -29.9), C(222, 218, 208), "Concrete") -- kerb
	box(V(182, 1, 26), V(19, -0.85, -43.2), C(84, 84, 98), "Asphalt") -- road
	box(V(182, 1, 6), V(19, -0.45, -59), C(188, 184, 178), "Concrete") -- far pavement
	for i = 0, 6 do
		box(V(7, 0.04, 0.45), V(-50 + i * 20, -0.34, -43.2), C(232, 226, 206), "SmoothPlastic")
	end
	if withHouses == false then
		return parts
	end
	local right = 108
	for i, h in HOUSES do
		local x = right - h[1] / 2
		right -= h[1]
		box(V(h[1], h[2], 4), V(x, h[2] / 2, -64), h[3], "SmoothPlastic")
		box(V(h[1] * 0.62, 3.6, 0.2), V(x, 5.2, -61.95), LIT, "Neon") -- lit inside
		box(V(h[1] + 0.6, 0.9, 4.8), V(x, h[2] + (i % 2) * 0.1, -64), CORNICE, "SmoothPlastic")
	end
	box(V(4, 26, 38), V(-70, 13, -45), C(150, 136, 158), "SmoothPlastic") -- west end block
	box(V(4, 26, 38), V(108, 13, -45), C(172, 154, 138), "SmoothPlastic") -- east end block
	return parts
end

----------------------------------------------------------------------------------------------------

function TruckRide.selfTest(): boolean
	local mesh = require(script.Parent:WaitForChild("meshes"):WaitForChild("SupplyTruck"))
	local L, stop = TruckRide.LENGTH, TruckRide.stop(mesh)
	local open = TruckRide.pose(mesh, "full", L.full)
	for name, v in TruckRide.pose(mesh, "short", L.short) do
		assert(math.abs(v - open[name]) < 1e-6, "full and short end differently: " .. name)
		assert(math.abs(v - TruckRide.pose(mesh, "leave", 0)[name]) < 1e-6, "leaving starts with a jump: " .. name)
	end
	assert(open.up == 1 and open.out == 1 and open.lamp == 1 and open.x == stop.X and open.z == stop.Z and open.yaw == 0 and open.roll == 0 and open.steer == 0 and open.drift == 0, "not parked open at the end")
	for kind, length in L do
		local last = TruckRide.pose(mesh, kind, 0)
		for i = 1, math.ceil(length * 60) do
			local p = TruckRide.pose(mesh, kind, i / 60)
			assert(p.x >= last.x - 1e-9, kind .. ": it rolls backwards")
			assert(p.x - last.x < 0.6, kind .. ": it jumps at " .. i / 60)
			assert(p.up >= 0.5 or p.out == 0, kind .. ": the counter goes through the shutter")
			assert(math.abs(p.nod) < 0.05 and math.abs(p.shake) <= 0.1 and math.abs(p.roll) < 0.08 and math.abs(p.yaw) < 0.55, kind .. ": wild suspension at " .. i / 60)
			assert(p.x == last.x or p.up == 0, kind .. ": it drives with the window open")
			-- Verify all 4 body corners stay on the asphalt (z -56.2..-30.0)
			local s, c = math.sin(p.yaw), math.cos(p.yaw)
			for _, bx in { -11.5, 11.5 } do
				for _, bz in { -4.5, 4.5 } do
					local wz = p.z - bx * s + bz * c
					assert(wz >= -56.2 and wz <= -30.0, string.format("%s: corner (%g,%g) left road (z=%.2f) at %.2fs", kind, bx, bz, wz, i / 60))
				end
			end
			last = p
		end
		local at = 0
		for _, cue in TruckRide.cues(kind) do
			assert(cue.at >= at and cue.at < length, kind .. ": a sound out of turn: " .. cue.sfx)
			at = cue.at
		end
	end
	for t = STOPPED, L.full, 0.05 do
		local p = TruckRide.pose(mesh, "full", t)
		assert(p.x == stop.X and p.z == stop.Z and p.yaw == 0, "it still moves at " .. t)
	end
	-- Leaving drives the rear bumper completely past ultrawide right edge (+27 at z=-41).
	local exit = TruckRide.pose(mesh, "leave", L.leave)
	assert(exit.x - 11.9 > 27, "leave does not clear the frame: rear bumper at " .. (exit.x - 11.9))
	local s = mesh.shutter
	local y, z, turn = TruckRide.slat(mesh, 1, 0)
	assert(math.abs(y - (s.bottom + s.bar + s.pitch)) < 1e-6 and z == s.z and turn == 0, "the lowest slat does not hang on the bar")
	for i = 1, s.count do
		y, z = TruckRide.slat(mesh, i, 1)
		assert(y >= s.top - s.radius and z <= s.z and z >= s.z - 2 * s.radius, "slat " .. i .. " is not on the drum")
	end
	-- everything for sale and Fringe's curls are on the screen; on a computer with air round them, and the window with its awning too
	for _, size in { { 568, 320 }, { 667, 375 }, { 844, 390 }, { 1024, 768 }, { 1280, 720 }, { 1366, 768 }, { 1440, 900 }, { 2000, 1046 }, { 2560, 1440 }, { 3440, 1440 } } do
		local aspect = size[1] / size[2]
		local eye, look, fov = TruckRide.camera("short", 0, aspect, size[1])
		local view = CFrame.lookAt(eye, look)
		local tall = math.tan(math.rad(fov / 2))
		local function seen(at: Vector3, part: number, what: string)
			local p = view:PointToObjectSpace(stop + at)
			assert(p.Z < 0 and math.abs(p.Y) <= -p.Z * tall * part and math.abs(p.X) <= -p.Z * tall * aspect * part, string.format("%s is at the edge of %dx%d", what, size[1], size[2]))
		end
		local roomy = size[1] >= 1280
		for _, side in { -1.6, 1.6 } do
			seen(V(mesh.seller[1] + side, mesh.seller[2] + 1.6, mesh.seller[3]), if roomy then 0.85 else 1, "Fringe's hair")
			if roomy then
				seen(V(mesh.shutter.x + side * 4.5, mesh.shutter.top + 0.5, mesh.shutter.z), 1, "the window")
			end
		end
		for i, slot in mesh.slots do
			for corner = 0, 7 do
				local w, h, d = mesh.slot[1] * (corner % 2 - 0.5), math.min(mesh.slot[2], HIGH) * (corner // 2 % 2), mesh.slot[3] * (corner // 4 - 0.5)
				local p = view:PointToObjectSpace(stop + V(slot[1] + w, slot[2] + h, slot[3] + d))
				assert(p.Z < 0 and math.abs(p.Y) <= -p.Z * tall and math.abs(p.X) <= -p.Z * tall * aspect,
					string.format("place %d is cut off at %.2f:1 (%.2f, %.2f of half the screen)", i, aspect, p.X / (-p.Z * tall * aspect), p.Y / (-p.Z * tall)))
			end
		end
	end
	for _, houses in { true, false } do
		local parts = TruckRide.set(houses)
		assert(#parts <= 45, "the street got heavy: " .. #parts)
		for _, p in parts do
			assert(p.cf.Position.Z + p.size.Z / 2 <= -20.9, "a piece of the street in the salon")
		end
	end
	return true
end

return TruckRide
