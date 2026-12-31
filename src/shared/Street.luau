-- Street: the pavement in front of the shop, as data only: where the line waits, the title's camera and its flight in, and the
-- parts to draw (same shapes as shared/Chairs). client/Intro builds it for the title and takes it down again; Motion walks
-- people through it; tools/blender/render_walk.py draws the same list. Street.art is what hangs on it: dirt and SALE posters, drawn
-- by tools/street/art.py and put up by client/StreetArt. World space, the shop front faces -Z, pavement y = 0.
local Chairs = require(script.Parent:WaitForChild("Chairs"))
local Repairs = require(script.Parent:WaitForChild("Repairs"))

local Street = {}

local V, C = Vector3.new, Color3.fromRGB
local FRONT = -21.6 -- face of the wall

Street.DOOR = V(0, 0, -21.4) -- in the shop front
Street.INSIDE = V(0, 0, -19.2) -- just past the room's own door
Street.LEAF = V(2.95, 9.7, 0.16) -- one of the two door leaves, hung at x = +-HINGE
Street.HINGE = 3
-- The line, first come first: seat frames (the customer faces -Z, the street) and what they sit on (shared/Chairs ids).
Street.SEATS = {
	{ at = CFrame.new(6.4, 0, -23.6) * CFrame.Angles(0, -0.1, 0), chair = "high_wood" },
	{ at = CFrame.new(10, 0, -23.7), chair = "high_stool" },
	{ at = CFrame.new(13.6, 0, -23.6) * CFrame.Angles(0, 0.12, 0), chair = "high_salon" },
}
for _, seat in Street.SEATS do
	seat.at += V(0, -Chairs.get(seat.chair).floor, 0)
end

Street.POLE = V(4.35, 6.025, FRONT - 0.6) -- the barber's pole: the middle of its glass
Street.BOARD = CFrame.new(2.1, 0, -27.6) * CFrame.Angles(0, 0.12, 0) -- the A-board, clear of the way in

-- Per shop tier: wall, plinth, trim, awning stripe, door.
local LOOK = {
	{ wall = C(214, 190, 132), base = C(122, 142, 112), trim = C(150, 92, 58), stripe = C(214, 92, 74), door = C(150, 92, 58) },
	{ wall = C(232, 238, 234), base = C(74, 176, 168), trim = C(64, 88, 104), stripe = C(52, 160, 160), door = C(64, 88, 104) },
	{ wall = C(236, 200, 188), base = C(84, 70, 92), trim = C(62, 52, 70), stripe = C(228, 112, 128), door = C(62, 52, 70) },
	{ wall = C(38, 92, 78), base = C(24, 52, 48), trim = C(220, 176, 84), stripe = C(24, 72, 62), door = C(220, 176, 84), metal = true },
}
local CREAM, STONE, KERB, ROAD = C(250, 242, 222), C(188, 184, 178), C(222, 218, 208), C(84, 84, 98)

function Street.look(tier: number)
	return LOOK[tier] or LOOK[1]
end

function Street.parts(tier: number, withoutSeats: boolean?)
	local L, k = Street.look(tier), Chairs.kit()
	local box, cyl, ball = k.box, k.cyl, k.ball
	local wall = FRONT + 0.25
	local frame = if L.metal then "Metal" else "Wood"
	-- ground
	box(V(64, 1, 8.6), V(0, -0.5, -25.3), STONE, "Concrete")
	for i = -4, 4 do
		box(V(0.08, 0.02, 8.6), V(i * 6 + 3, 0.005, -25.3), C(150, 146, 142), "Concrete")
	end
	box(V(64, 1, 0.7), V(0, -0.48, -29.9), KERB, "Concrete")
	box(V(64, 1, 26), V(0, -0.85, -43.2), ROAD, "Asphalt")
	-- wall round the doorway, plinth, cornice
	for _, s in { -1, 1 } do
		box(V(18, 16.5, 0.5), V(s * 12.2, 8.25, wall), L.wall, "Plaster")
		box(V(17.8, 2.4, 0.3), V(s * 12.3, 1.2, FRONT - 0.1), L.base, "CeramicTiles")
		box(V(17.8, 0.25, 0.45), V(s * 12.3, 2.5, FRONT - 0.15), L.trim, frame)
		box(V(0.6, 10.4, 0.6), V(s * 3.3, 5.2, FRONT - 0.1), L.trim, frame)
		box(V(12, 24, 0.9), V(s * 27.3, 12, wall - 0.1), if s > 0 then C(176, 120, 104) else C(132, 142, 168), "Brick") -- the neighbours
		-- shop window: warm light, frame, sill, bars
		local x = s * 10
		box(V(9.6, 5.2, 0.12), V(x, 6.3, FRONT - 0.06), C(255, 226, 160), "Neon")
		box(V(10.2, 0.4, 0.4), V(x, 9.05, FRONT - 0.15), L.trim, frame)
		box(V(10.6, 0.4, 0.9), V(x, 3.6, FRONT - 0.35), L.trim, frame)
		for i = -1, 1 do
			box(V(0.34, 5.4, 0.36), V(x + i * 4.9, 6.3, FRONT - 0.15), L.trim, frame)
		end
		-- awning: eight stripes with a scalloped lip
		for i = 0, 7 do
			local cf = CFrame.new(x + (i - 3.5) * 1.35, 10.3, FRONT - 1.05) * CFrame.Angles(-0.5, 0, 0)
			local color = if i % 2 == 0 then L.stripe else CREAM
			box(V(1.36, 0.14, 2.4), cf, color, "Fabric")
			cyl(1.36, 0.12, cf * CFrame.new(0, -0.04, -1.2) * CFrame.Angles(0.5 + math.pi / 2, 0, 0), color, "Fabric")
		end
	end
	box(V(6.4, 6.2, 0.5), V(0, 13.4, wall), L.wall, "Plaster")
	box(V(7.6, 0.6, 0.7), V(0, 10.4, FRONT - 0.15), L.trim, frame)
	box(V(43, 0.7, 1), V(0, 16.3, FRONT - 0.2), L.trim, frame)
	box(V(6.4, 10.6, 0.05), V(0, 5.3, -21.05), C(255, 236, 190), "Neon") -- the light inside
	box(V(4.6, 0.06, 2.4), V(0, 0.03, -23.2), L.stripe, "Fabric") -- doormat
	-- barber's pole
	local pole = V(Street.POLE.X, 0, Street.POLE.Z)
	for i = 0, 7 do
		cyl(0.62, 0.42, pole + V(0, 4.6 + i * 0.4, 0), ({ CREAM, C(214, 62, 66), CREAM, C(70, 104, 190) })[i % 4 + 1], "SmoothPlastic")
		k.parts[#k.parts].pole = true -- stands in until client/Intro has the turning mesh (meshes/BarberPole)
	end
	cyl(0.8, 0.3, pole + V(0, 4.3, 0), L.trim, "Metal")
	cyl(0.8, 0.3, pole + V(0, 7.75, 0), L.trim, "Metal")
	ball(0.72, pole + V(0, 8.1, 0), C(255, 238, 204), "Neon") -- a lamp
	-- a bush by the door
	cyl(1.7, 1.5, V(-4.9, 0.75, FRONT - 1.4), C(196, 108, 78), "SmoothPlastic")
	for _, b in { { -4.9, 2.4, 0, 2.2 }, { -5.5, 2.1, -0.4, 1.5 }, { -4.3, 2.2, -0.3, 1.6 }, { -4.9, 3.5, 0.1, 1.6 } } do
		ball(b[4], V(b[1], b[2], FRONT - 1.4 + b[3]), C(86, 158, 92), "SmoothPlastic")
	end
	-- the A-board that says what the line is for
	for _, s in { -1, 1 } do
		box(V(2.5, 3.7, 0.12), Street.BOARD * CFrame.new(0, 1.8, s * 0.42) * CFrame.Angles(-s * 0.2, 0, 0), C(176, 118, 66), "Wood")
	end
	-- the seats
	if withoutSeats then
		return k.parts
	end
	for _, seat in Street.SEATS do
		for _, p in Chairs.get(seat.chair).parts do
			local q = table.clone(p)
			q.cf = seat.at * p.cf
			table.insert(k.parts, q)
		end
	end
	return k.parts
end

-- What hangs on the shop front: { art = picture in StreetData, size, cf = its middle, seen from -Z (leaf = a door leaf: from that
-- leaf's middle), text = what a poster says if the picture will not load }. fixed = the repairs that are done (Repairs.fixed; left out =
-- what the tier brings): each takes its own dirt down. A better shop is a cleaner one, but there is always a sale.
function Street.art(tier: number, fixed: { [string]: boolean }?)
	local done = fixed or Repairs.fixed(tier)
	local out = {}
	local function put(art: string, w: number, h: number, cf: CFrame, text: string?, leaf: number?)
		table.insert(out, { art = art, size = Vector2.new(w, h), cf = cf, text = text, leaf = leaf })
	end
	local up = CFrame.Angles(math.pi / 2, 0, 0) -- lying on the pavement
	local wall, glass, skirt, face = FRONT - 0.03, FRONT - 0.14, FRONT - 0.28, -Street.LEAF.Z / 2 - 0.02
	for i = -1, 1 do
		put("paving", 16.6, 7.9, CFrame.new(i * 16.6 + 1.5, 0.02, -25.6) * up)
	end
	for i, p in { { -7.4, -26.5, 6.4, 3.7, 0 }, { 6.1, -27, 5.6, 3.2, 3.3 }, { 13.6, -26.4, 4.4, 2.6, 0.2 } } do
		if not done.potholes then
			put("pothole", p[3], p[4], CFrame.new(p[1], 0.03 + i * 0.002, p[2]) * CFrame.Angles(0, p[5], 0) * up)
		elseif tier <= 2 then -- filled, not repaved
			put("patch", p[3], p[4], CFrame.new(p[1], 0.03 + i * 0.002, p[2]) * CFrame.Angles(0, p[5], 0) * up)
		end
	end
	if not done.drain then
		for i, p in { { -13.6, -25.2, 6.6, 3.2, 0 }, { -2.7, -25.8, 4, 1.9, 3 }, { 9.7, -26.2, 4.6, 2.3, 0.1 }, { -11.4, -28, 4, 1.9, 3.2 } } do
			put("puddle", p[3], p[4], CFrame.new(p[1], 0.04 + i * 0.002, p[2]) * CFrame.Angles(0, p[5], 0) * up)
		end
	end
	if not done.mold then
		for i = -2, 1 do
			put("drips", 10.6, 4.6, CFrame.new((i + 0.5) * 10.6, 13.65, wall))
		end
		for _, s in { -1, 1 } do
			for i = 0, 2 do
				put("grime", 5.86, 2.36, CFrame.new(s * (6.4 + i * 5.86), 1.2, skirt))
			end
		end
	end
	if not done.holes then
		put("peel", 5.4, 5.4, CFrame.new(5.9, 12.9, wall - 0.01) * CFrame.Angles(0, 0, 0.12))
		put("peel", 7, 7, CFrame.new(-16.2, 12.4, wall - 0.01) * CFrame.Angles(0, 0, math.pi))
		put("peel", 5, 5, CFrame.new(17.6, 12.2, wall - 0.01) * CFrame.Angles(0, 0, -0.1))
		put("peel", 2.6, 2.6, CFrame.new(-7.6, 1.1, skirt - 0.01))
	end
	if not done.graffiti then
		put("throwup", 6, 3.43, CFrame.new(-18.2, 5.6, wall - 0.02) * CFrame.Angles(0, 0, 0.05))
		put("doodle", 3.1, 3.75, CFrame.new(17.5, 5.6, wall - 0.02) * CFrame.Angles(0, 0, -0.1))
		put("handstyle", 5.6, 3.3, CFrame.new(-10.4, 13.6, wall - 0.02) * CFrame.Angles(0, 0, 0.04))
		put("throwup", 4.4, 2.5, CFrame.new(11.4, 13.4, wall - 0.02) * CFrame.Angles(0, 0, -0.06))
	end
	if not done.paint then
		put("doorwear", 2.95, 9.7, CFrame.new(0, 0, face), nil, 1)
		put("doorwear", 2.95, 9.7, CFrame.new(0, 0, face), nil, 2)
	end
	put("banner", 7.9, 3.1, CFrame.new(0.8, 12.85, wall - 0.04) * CFrame.Angles(0, 0, -0.03), "SALE!\neverything must go (especially hair)")
	put("oneside", 2.55, 3.45, CFrame.new(0.05, 1.5, face - 0.02) * CFrame.Angles(0, 0, 0.05), "BUY 1 SIDE\nGET 1 SIDE FREE!", 2)
	put("half", 2.4, 3.25, CFrame.new(0, 2.1, face - 0.02) * CFrame.Angles(0, 0, -0.04), "50% OFF\nall hair", 1)
	put("ends", 1.9, 2.4, CFrame.new(0.2, -1.1, face - 0.02) * CFrame.Angles(0, 0, 0.07), "SALE ENDS\nsomeday", 1)
	put("board", 2.2, 3.0, Street.BOARD * CFrame.new(0, 1.8, -0.42) * CFrame.Angles(0.2, 0, 0) * CFrame.new(0, 0.1, -0.08), "SALE\nthis is why there is a line")
	put("window", 8.4, 3.9, CFrame.new(-10, 6.4, glass), "SALE")
	if not done.windows then
		put("shopglass", 9.4, 5.1, CFrame.new(10, 6.3, glass))
		put("shopglass", 9.4, 5.1, CFrame.new(-10, 6.3, glass - 0.02) * CFrame.Angles(0, 0, math.pi))
	end
	put("half", 1.1, 1.5, CFrame.new(-2.9, 0.03, -27.4) * CFrame.Angles(0, 0.7, 0) * up) -- blown off
	put("oneside", 1.1, 1.5, CFrame.new(9.2, 0.03, -28.3) * CFrame.Angles(0, -0.5, 0) * up)
	return out
end

-- How far the barber's pole has turned about +Y after t seconds, in radians: its stripes climb. With the old wiring (not `fine`) it
-- hiccups now and then: it sticks, slips back a little and catches up, all in one smooth move.
local TURN, HICCUP, SLIP = 1.5, 6, 1.1 -- radians a second; seconds from one hiccup to the next, and how long one lasts
function Street.poleTurn(t: number, fine: boolean?): number
	local late = t % HICCUP - (HICCUP - SLIP)
	return -TURN * t + (if fine or late < 0 then 0 else math.sin(late / SLIP * math.pi) ^ 2)
end

-- Both door leaves in the shop front, `open` = 0..1 (they swing inwards).
function Street.leaves(open: number): { CFrame }
	local out = {}
	for i, s in { -1, 1 } do
		out[i] = CFrame.new(s * Street.HINGE, 4.9, Street.DOOR.Z) * CFrame.Angles(0, s * open * 1.5, 0) * CFrame.new(-s * Street.LEAF.X / 2, 0, 0)
	end
	return out
end

-- The title: the line's heads just under the logo, the posters on the door in the middle, the time clock right of it.
Street.FOV = 46
Street.CAMERA = CFrame.lookAt(V(-1, 7.4, -45), V(2.2, 6.9, -21.6))

-- Play: the camera waits for the first in line to get up, follows them in by the door and over the bench to the stylist's eye.
-- t = seconds since; `light` = how much of the screen the light in the doorway fills (it hides the lit panel and the two walls going by).
Street.FLY = 5.2
function Street.flight(t: number, eye: CFrame, fov: number): (CFrame, number, number)
	local k = math.clamp((t - 0.6) / (Street.FLY - 0.6), 0, 1)
	k = k * k * (3 - 2 * k)
	local e = eye.Position
	-- (one point just inside the door keeps the far chairs' flights in the doorway)
	local P = { Street.CAMERA.Position, V(0.5, 6.6, -28), V(0, 6.8, -17), V(0, 7.2, -15.5), V(math.clamp(e.X * 0.2, -4, 4), 10.5, -14), e }
	for n = #P - 1, 1, -1 do -- de Casteljau
		for i = 1, n do
			P[i] = P[i]:Lerp(P[i + 1], k)
		end
	end
	local at = P[1]
	local look = Street.CAMERA.LookVector:Lerp(eye.LookVector, k)
	return CFrame.lookAt(at, at + look), Street.FOV + (fov - Street.FOV) * k, math.min(math.clamp((at.Z + 25.2) / 3, 0, 1), math.clamp((-16.8 - at.Z) / 2.6, 0, 1))
end

function Street.selfTest(eyes: { CFrame }?)
	for tier = 1, 4 do
		local parts = Street.parts(tier)
		assert(#parts <= 260, "the street got heavy: " .. #parts)
		for _, p in parts do
			assert(p.cf.Position.Z < -21, "a street part inside the shop")
		end
		local sale = 0
		for _, a in Street.art(tier) do
			assert(a.leaf or a.cf.Position.Z < FRONT, a.art .. " hangs in the wall")
			sale += if a.text then 1 else 0
		end
		assert(sale >= 5, "nobody knows why there is a line")
	end
	local back = 0
	for i = 1, 60 * 12 do -- the pole: always up when it is fine, a hiccup now and then when it is not, never a jump
		local a, b = (i - 1) / 60, i / 60
		assert(Street.poleTurn(b, true) < Street.poleTurn(a, true), "the pole goes down")
		local step = Street.poleTurn(b) - Street.poleTurn(a)
		assert(math.abs(step) < 0.08, "the pole jumps")
		back += if step > 0 then 1 else 0
	end
	assert(back > 20 and back < 120, "the old wiring's hiccups: " .. back)
	local last = Street.DOOR.X + 3.4
	for i, seat in Street.SEATS do
		assert(seat.at.X - 1.6 > last and seat.at.Z + 1.7 < FRONT, "seat " .. i .. " stands in the wall, the door or its neighbour")
		last = seat.at.X + 1.6
	end
	local Config = require(script.Parent:WaitForChild("Config"))
	for i, chair in Config.CHAIRS do
		local eye, crossed = chair * Config.EYE, false
		for t = 0, Street.FLY, 0.02 do
			local cf, _, light = Street.flight(t, eye, 70)
			local p = cf.Position
			if p.Z > -22 and p.Z < -19.8 then
				crossed = true
				assert(p.Z < -21.3 or light == 1, "the walls show")
				assert(math.abs(p.X) < 2.4 and p.Y < 9.3 and p.Y > 1, "the camera flies through the wall on its way to chair " .. i)
			end
		end
		assert(crossed and (Street.flight(Street.FLY, eye, 70).Position - eye.Position).Magnitude < 1e-3, "the flight misses the eye")
	end
	return true
end

return Street
