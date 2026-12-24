-- Chairs: the customer chairs, cheapest first, as data only: where a body rests on each and the parts it is made of.
-- server/Seat.luau builds the parts, BodyPose reads `arm` and `sit`, tools/blender/render_body.py draws the same list.
-- Space: customer data space (origin = Config.CHAIRS, 2.6 studs over the floor; the customer faces -Z; +X = their right).
--   arm  = nil (hands rest on the thighs) | { x = pad centre, y = pad top, front = z of its front end }
--   floor = height of the floor: FLOOR inside; the raised chairs of the line outside (high_...) stand on a lower one
--   stand = z of the ankles of somebody standing in front of it, clear of any foot rest (shared/Motion)
--   sit  = how comfortable it is: what the body does here while nothing happens. Right side; the left mirrors it unless given.
--     legs = { R, L? } of { ankle, toes = degrees up, out = degrees outwards, knee = where the knee points,
--            tuck = ankle while the chair is turned (the benches start 2.6 studs from the axis; left out = ankle) }.
--            A flat shoe has its ankle 0.45 over the surface.
--     arms = { R, L? } of { at = wrist, or `thigh` = share of the way from hip to knee, pole = where the elbow points, fingers, palm,
--            grip = BodyPose's GRIP }
--     shoulder = both shoulder joints moved (x outwards), belly = the tummy moved
--     idle = { breath = studs, rate = radians/s, jig = nervous heel, fidget = shifting about, drum = fingers, bob = degrees a loose
--            foot swings, twirl = the left hand's circle }
-- Every seat has its top at SEAT: the head cannot move, so neither can the hips. That is 1.2 studs over the salon's floor, low for legs
-- of 4; the stylist's eye never sees it. Outside, where whole chairs are seen, Chairs.HIGH says how much higher each stands. Backs stay under the shoulders' top and
-- behind z 0.72, so hands and tools reach all of the head when the customer is spun round.
local Chairs = {}

Chairs.FLOOR, Chairs.SEAT = -2.6, -1.4
Chairs.ORDER = { "stool", "wood", "salon", "barber", "throne" }
Chairs.DEFAULT = "stool"

local V, C = Vector3.new, Color3.fromRGB
local FLOOR, SEAT = Chairs.FLOOR, Chairs.SEAT

-- A part: { shape = "box" | "cyl" (axis Y) | "ball" (ellipsoid), size, cf, color, material, shine?, spin = turns with the seat }
local function kit()
	local parts = {}
	local k = { parts = parts, spin = true }
	local function add(shape, size, cf, color, material, shine)
		table.insert(parts, { shape = shape, size = size, cf = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf, color = color, material = material, shine = shine, spin = k.spin })
	end
	function k.box(size, cf, color, material, shine)
		add("box", size, cf, color, material, shine)
	end
	function k.cyl(d, h, cf, color, material, shine)
		add("cyl", V(d, h, d), cf, color, material, shine)
	end
	function k.ball(size, cf, color, material, shine)
		add("ball", if typeof(size) == "number" then V(size, size, size) else size, cf, color, material, shine)
	end
	function k.rod(d, a, b, color, material, shine)
		local dir = (b - a).Unit
		local side = dir:Cross(if math.abs(dir.X) < 0.9 then Vector3.xAxis else Vector3.zAxis).Unit
		add("cyl", V(d, (b - a).Magnitude, d), CFrame.fromMatrix((a + b) / 2, side, dir), color, material, shine)
	end
	-- upholstered roll along Z
	function k.roll(d, length, cf, color, material)
		cf = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
		add("cyl", V(d, length - d, d), cf * CFrame.Angles(math.pi / 2, 0, 0), color, material)
		for _, s in { -1, 1 } do
			add("ball", V(d, d, d), cf * CFrame.new(0, 0, s * (length - d) / 2), color, material)
		end
	end
	-- upholstered slab with rounded long edges, `cf` at its centre, thin along Y
	function k.pad(size, cf, color, material)
		cf = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
		local r = size.Y
		add("box", V(size.X - r, r, size.Z - r), cf, color, material)
		for _, s in { -1, 1 } do
			add("cyl", V(r, size.X - r, r), cf * CFrame.new(0, 0, s * (size.Z - r) / 2) * CFrame.Angles(0, 0, math.pi / 2), color, material)
			add("cyl", V(r, size.Z - r, r), cf * CFrame.new(s * (size.X - r) / 2, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0), color, material)
			for _, t in { -1, 1 } do
				add("ball", V(r, r, r), cf * CFrame.new(s * (size.X - r) / 2, 0, t * (size.Z - r) / 2), color, material)
			end
		end
	end
	return k
end
Chairs.kit = kit -- shared/Street builds from the same shapes

local function both(f)
	f(-1)
	f(1)
end

local function stool(FLOOR: number)
	local k = kit()
	local wood, dark, paint = C(190, 142, 92), C(140, 98, 62), C(170, 80, 70)
	k.cyl(1.66, 0.2, V(0, SEAT - 0.1, 0.16), paint, "Wood") -- too small for anybody
	k.cyl(1.46, 0.1, V(0, SEAT - 0.24, 0.16), dark, "Wood")
	for i = 0, 3 do -- three legs still have their paint
		local a = math.pi / 4 + i * math.pi / 2
		local d = V(math.cos(a), 0, math.sin(a))
		local top, bottom = V(0, SEAT - 0.25, 0.16) + d * 0.52, V(0, if i == 1 then FLOOR + 0.1 else FLOOR, 0.16) + d * 0.95
		k.rod(0.2, top, bottom, if i == 2 then wood else paint, "Wood")
		local e = V(math.cos(a + math.pi / 2), 0, math.sin(a + math.pi / 2))
		local h = if i % 2 == 0 then 0.45 else 0.6
		k.rod(0.11, bottom:Lerp(top, h), (V(0, FLOOR, 0.16) + e * 0.95):Lerp(V(0, SEAT - 0.25, 0.16) + e * 0.52, h), dark, "Wood")
	end
	k.box(V(0.44, 0.1, 0.34), CFrame.new(-0.67, FLOOR + 0.05, 0.83) * CFrame.Angles(0, 0.4, 0), C(224, 206, 150), "Plastic") -- a folded flyer under the short leg
	k.box(V(0.34, 0.03, 0.5), CFrame.new(0.3, SEAT - 0.005, -0.34) * CFrame.Angles(0, 0.5, 0), C(186, 186, 180), "Plastic") -- duct tape
	local tape = C(172, 174, 170) -- and more of it: a splint on the front leg
	k.box(V(0.2, 0.9, 0.12), CFrame.new(-0.55, SEAT - 0.9, -0.42) * CFrame.Angles(0.24, 0, -0.24), C(224, 196, 140), "Wood")
	for i = 0, 1 do
		k.cyl(0.36, 0.16, CFrame.new(-0.5 - i * 0.12, SEAT - 0.66 - i * 0.5, -0.36 - i * 0.12) * CFrame.Angles(0.24, 0, -0.24), tape, "Plastic")
	end
	return k.parts
end

local function wood(FLOOR: number)
	local k = kit()
	local oak, edge, cloth = C(176, 118, 66), C(142, 90, 48), C(196, 74, 66)
	k.box(V(2.7, 0.2, 2.3), V(0, SEAT - 0.27, 0), oak, "Wood")
	k.box(V(2.8, 0.1, 2.4), V(0, SEAT - 0.4, 0), edge, "Wood")
	k.pad(V(2.4, 0.18, 2.05), V(0, SEAT - 0.09, 0), cloth, "Fabric") -- a tie-on cushion
	both(function(s)
		k.rod(0.26, V(s * 1.15, SEAT - 0.4, -0.95), V(s * 1.22, FLOOR, -1.05), oak, "Wood")
		k.rod(0.26, V(s * 1.15, SEAT - 0.4, 0.95), V(s * 1.22, FLOOR, 1.2), oak, "Wood")
		k.rod(0.24, V(s * 1.15, SEAT - 0.4, 0.95), V(s * 1.12, 0.95, 1.3), oak, "Wood")
		k.ball(0.3, V(s * 1.12, 1.0, 1.31), edge, "Wood")
		k.rod(0.13, V(s * 1.2, -2.2, -1.0), V(s * 1.2, -2.2, 1.08), edge, "Wood")
	end)
	k.rod(0.13, V(-1.2, -2.05, -1), V(1.2, -2.05, -1), edge, "Wood")
	for _, y in { -0.45, 0.1, 0.65 } do -- ladder back
		k.box(V(2.2, 0.34, 0.12), CFrame.new(0, y, 1.13 + (y + 1.4) * 0.06) * CFrame.Angles(-0.12, 0, 0), oak, "Wood")
	end
	return k.parts
end

local function salon(FLOOR: number)
	local k = kit()
	local vinyl, dark, chrome = C(214, 140, 142), C(96, 66, 78), C(206, 212, 220)
	k.spin = false
	k.cyl(2.7, 0.12, V(0, FLOOR + 0.06, 0.1), chrome, "Metal", 0.25)
	k.cyl(1.2, 0.14, V(0, FLOOR + 0.17, 0.1), chrome, "Metal", 0.25)
	k.cyl(0.46, SEAT - 0.5 - FLOOR, V(0, (SEAT - 0.3 + FLOOR) / 2, 0.1), chrome, "Metal", 0.25)
	k.spin = true
	k.box(V(2.3, 0.14, 2.0), V(0, SEAT - 0.5, 0.05), dark, "SmoothPlastic")
	k.pad(V(2.75, 0.44, 2.45), V(0, SEAT - 0.22, 0.05), vinyl, "Leather")
	k.pad(V(2.6, 0.4, 2.3), CFrame.new(0, 0.12, 1.12) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0), vinyl, "Leather")
	k.box(V(2.0, 0.05, 0.04), CFrame.new(0, 0.5, 0.94), dark, "SmoothPlastic") -- stitching
	k.box(V(2.0, 0.05, 0.04), CFrame.new(0, -0.05, 0.89), dark, "SmoothPlastic")
	both(function(s)
		local x = s * 1.75
		k.pad(V(0.62, 0.24, 2.2), V(x, -0.67, -0.2), dark, "Leather")
		k.rod(0.14, V(x, -0.75, -1.0), V(x, SEAT - 0.4, -0.75), chrome, "Metal", 0.25)
		k.rod(0.14, V(x, -0.75, 0.7), V(x, SEAT - 0.4, 0.5), chrome, "Metal", 0.25)
		k.rod(0.14, V(x, SEAT - 0.4, -0.75), V(x, SEAT - 0.4, 0.5), chrome, "Metal", 0.25)
		k.rod(0.16, V(s * 0.8, SEAT - 0.5, 0.8), V(s * 0.8, SEAT - 0.35, 1.42), chrome, "Metal", 0.25) -- holds the back
		k.rod(0.16, V(s * 0.8, SEAT - 0.35, 1.42), V(s * 0.8, 0.5, 1.42), chrome, "Metal", 0.25)
		k.rod(0.14, V(s * 1.1, SEAT - 0.45, -0.1), V(x, SEAT - 0.4, -0.1), chrome, "Metal", 0.25)
		k.rod(0.12, V(s * 0.8, SEAT - 0.5, -0.8), V(s * 0.95, FLOOR + 0.25, -1.85), chrome, "Metal", 0.25)
	end)
	k.pad(V(2.0, 0.28, 0.8), V(0, -0.72, 0.84), vinyl, "Leather") -- small of the back
	local plate = CFrame.new(0, FLOOR + 0.26, -2.02) * CFrame.Angles(0.3, 0, 0) -- foot plate, tipped towards the sitter
	k.box(V(2.1, 0.08, 1.0), plate, chrome, "Metal", 0.25)
	for i = -1, 1 do
		k.box(V(1.8, 0.05, 0.14), plate * CFrame.new(0, 0.05, i * 0.3), dark, "SmoothPlastic")
	end
	return k.parts
end

local function barber(FLOOR: number)
	local k = kit()
	local red, deep, enamel, chrome = C(196, 40, 50), C(134, 22, 34), C(246, 240, 226), C(222, 226, 232)
	k.spin = false
	k.cyl(3.0, 0.16, V(0, FLOOR + 0.08, 0.1), chrome, "Metal", 0.35)
	k.cyl(2.5, 0.14, V(0, FLOOR + 0.22, 0.1), enamel, "SmoothPlastic", 0.08)
	k.cyl(1.3, 0.12, V(0, FLOOR + 0.34, 0.1), chrome, "Metal", 0.35)
	k.cyl(0.8, 0.5, V(0, FLOOR + 0.6, 0.1), enamel, "SmoothPlastic", 0.08)
	k.spin = true
	k.box(V(2.9, 0.2, 2.5), V(0, SEAT - 0.56, 0.05), enamel, "SmoothPlastic", 0.08)
	k.box(V(2.96, 0.06, 2.56), V(0, SEAT - 0.56, 0.05), chrome, "Metal", 0.35)
	k.pad(V(2.8, 0.48, 2.5), V(0, SEAT - 0.24, 0.05), red, "Leather")
	both(function(s) -- deep upholstery: the sitter sinks in between
		k.roll(0.44, 2.2, V(s * 1.2, SEAT + 0.12, 0.0), red, "Leather")
		k.roll(0.44, 1.9, CFrame.new(s * 1.16, 0.12, 0.92) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0), red, "Leather")
	end)
	-- buttoned back in an enamel shell
	local back = CFrame.new(0, 0.2, 1.14) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0)
	k.pad(V(2.7, 0.44, 2.5), back, red, "Leather")
	k.pad(V(3.0, 0.24, 2.7), back * CFrame.new(0, 0.3, 0), enamel, "SmoothPlastic")
	for row = 0, 2 do
		for i = 0, 3 - row % 2 do
			k.ball(V(0.17, 0.08, 0.17), back * CFrame.new((i - 1.5 + (row % 2) * 0.5) * 0.66, -0.22, (row - 1) * 0.66), deep, "Leather")
		end
	end
	both(function(s)
		local x = s * 1.78
		k.box(V(0.24, 1.1, 1.5), V(x, -1.36, 0.05), enamel, "SmoothPlastic", 0.08) -- side panels with a chrome star
		k.box(V(0.5, 0.16, 1.3), V(s * 1.6, SEAT - 0.5, 0.05), enamel, "SmoothPlastic", 0.08)
		k.rod(0.2, V(s * 0.9, SEAT - 0.5, 1.1), V(s * 0.9, -0.6, 1.4), chrome, "Metal", 0.35)
		k.box(V(0.26, 0.05, 1.56), V(x, -1.2, 0.05), chrome, "Metal", 0.35)
		k.cyl(0.42, 0.28, CFrame.new(x, -1.12, 0.05) * CFrame.Angles(0, 0, math.pi / 2), chrome, "Metal", 0.35)
		k.box(V(0.6, 0.1, 2.2), V(x, -0.77, -0.2), chrome, "Metal", 0.35)
		k.pad(V(0.66, 0.26, 2.25), V(x, -0.68, -0.2), red, "Leather")
		k.ball(V(0.6, 0.34, 0.34), V(x, -0.72, -1.3), chrome, "Metal", 0.35)
		k.rod(0.16, V(s * 0.95, SEAT - 0.55, -1.1), V(s * 1.0, FLOOR + 0.3, -1.6), chrome, "Metal", 0.35)
		k.rod(0.14, V(s * 0.6, SEAT - 0.55, -1.0), V(s * 0.6, -1.66, -2.1), chrome, "Metal", 0.35)
	end)
	local calves = CFrame.new(0, -1.42, -2.02) * CFrame.Angles(-0.7, 0, 0) -- leg rest, folded out: the calves lie on it
	k.pad(V(1.9, 0.26, 1.15), calves, red, "Leather")
	k.box(V(1.96, 0.1, 1.2), calves * CFrame.new(0, -0.16, 0), chrome, "Metal", 0.35)
	k.box(V(2.1, 0.1, 0.8), CFrame.new(0, FLOOR + 0.25, -1.65), chrome, "Metal", 0.35) -- step plate
	for i = -2, 2 do
		k.box(V(1.8, 0.04, 0.07), V(0, FLOOR + 0.31, -1.65 + i * 0.14), enamel, "SmoothPlastic")
	end
	k.rod(0.14, V(1.35, FLOOR + 0.75, 0.6), V(2.05, -0.95, 1.0), chrome, "Metal", 0.35) -- pump lever
	k.ball(0.28, V(2.05, -0.93, 1.0), red, "SmoothPlastic", 0.1)
	return k.parts
end

local function throne(FLOOR: number)
	local k = kit()
	local gold, pale, velvet, plum = C(232, 178, 58), C(255, 218, 118), C(120, 44, 138), C(80, 24, 94)
	k.spin = false
	k.cyl(4.0, 0.12, V(0, FLOOR + 0.06, 0), plum, "Fabric") -- round rug
	k.cyl(3.7, 0.05, V(0, FLOOR + 0.13, 0), pale, "Metal", 0.2)
	k.cyl(3.5, 0.05, V(0, FLOOR + 0.15, 0), velvet, "Fabric")
	k.spin = true
	k.box(V(3.0, 0.32, 2.6), V(0, SEAT - 0.58, 0.05), gold, "Metal", 0.2)
	k.pad(V(2.85, 0.5, 2.55), V(0, SEAT - 0.25, 0.05), velvet, "Fabric")
	both(function(s) -- cushions all round
		k.roll(0.42, 2.2, V(s * 1.24, SEAT + 0.12, 0.0), velvet, "Fabric")
		k.roll(0.5, 2.3, CFrame.new(s * 1.3, 0.3, 0.98) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0), velvet, "Fabric")
	end)
	for i = -3, 3 do -- gilt drops along the seat rail
		k.ball(V(0.26, 0.34, 0.16), V(i * 0.42, SEAT - 0.72, -1.27), pale, "Metal", 0.2)
	end
	local back = CFrame.new(0, 0.2, 1.16) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0)
	k.pad(V(2.6, 0.44, 2.5), back, velvet, "Fabric")
	k.pad(V(3.1, 0.3, 2.85), back * CFrame.new(0, 0.3, -0.02), gold, "Metal")
	for row = 0, 3 do
		for i = 0, 3 - row % 2 do
			k.ball(V(0.16, 0.1, 0.16), back * CFrame.new((i - 1.5 + (row % 2) * 0.5) * 0.62, -0.22, (row - 1.5) * 0.56), pale, "Metal", 0.2)
		end
	end
	-- crest: low in the middle, where the neck is
	for i = -4, 4 do
		k.ball(V(0.36, 0.3 + math.abs(i) * 0.07, 0.3), V(i * 0.33, 1.5 + math.abs(i) * 0.035, 1.5), if i % 2 == 0 then gold else pale, "Metal", 0.2)
	end
	both(function(s)
		local x = s * 1.8
		k.rod(0.34, V(s * 1.6, FLOOR + 0.3, 1.45), V(s * 1.6, 1.5, 1.55), gold, "Metal", 0.2) -- posts, finials and a jewel
		k.ball(0.56, V(s * 1.6, 1.72, 1.55), pale, "Metal", 0.2)
		k.ball(0.3, V(s * 1.6, 2.08, 1.55), C(220, 40, 70), "Glass", 0.3)
		k.box(V(0.5, 0.16, 2.2), V(x, -0.78, -0.15), gold, "Metal", 0.2)
		k.pad(V(0.52, 0.18, 1.95), V(x, -0.64, -0.1), velvet, "Fabric")
		k.cyl(0.56, 0.6, CFrame.new(x, -0.83, -1.2) * CFrame.Angles(0, 0, math.pi / 2), gold, "Metal", 0.2) -- scroll
		k.cyl(0.3, 0.66, CFrame.new(x, -0.83, -1.2) * CFrame.Angles(0, 0, math.pi / 2), pale, "Metal", 0.2)
		k.rod(0.3, V(x, -1.0, -1.05), V(s * 1.5, FLOOR + 0.45, -0.95), gold, "Metal", 0.2)
		for _, z in { -1.0, 1.35 } do -- lion paws
			k.ball(V(0.62, 0.42, 0.72), V(s * 1.52, FLOOR + 0.38, z - 0.08), gold, "Metal", 0.2)
			for t = -1, 1 do
				k.ball(V(0.2, 0.24, 0.3), V(s * 1.52 + t * 0.18, FLOOR + 0.29, z - 0.4), pale, "Metal", 0.2)
			end
		end
	end)
	-- footstool: tall and soft
	k.pad(V(1.7, 0.36, 1.0), V(-0.3, -2.28, -2.08), velvet, "Fabric")
	k.box(V(1.6, 0.1, 0.9), V(-0.3, FLOOR + 0.12, -2.08), gold, "Metal", 0.2)
	both(function(s)
		k.ball(0.22, V(-0.3 + s * 0.78, FLOOR + 0.12, -2.45), pale, "Metal", 0.2)
	end)
	return k.parts
end

local PAD = { x = 1.75, y = -0.55, front = -1.3 }
local DOWN = V(0, -1, 0)
Chairs.BY_ID = {
	-- perched: on tiptoe with the knees together, shoulders at the ears, elbows out, and never still
	stool = { stand = -1.85, floor = FLOOR, parts = stool(FLOOR), sit = {
		legs = { R = { ankle = V(0.66, -1.93, -1.12), toes = -18, out = -16, knee = V(-0.12, 1, -0.5) } },
		arms = { R = { thigh = 0.62, pole = V(1, 0.25, 0.35), fingers = V(-0.12, -0.1, -1), grip = "thigh" } },
		shoulder = V(-0.02, 0.17, -0.08), belly = V(0, 0, 0.05), idle = { breath = 0.012, rate = 2.6, jig = 1, fidget = 1 },
	} },
	-- upright: both feet flat, hands on the thighs
	wood = { stand = -1.9, floor = FLOOR, parts = wood(FLOOR), sit = {
		legs = { R = { ankle = V(0.66, -2.15, -1.66), toes = 0, out = 9, knee = V(0.15, 1, -0.4) } },
		arms = { R = { thigh = 0.5, pole = V(0.6, -0.1, 1), fingers = V(-0.12, -0.05, -1), grip = "thigh" } },
		shoulder = V(0, 0.02, 0), belly = V(0, 0, 0), idle = { breath = 0.015, rate = 1.5, fidget = 0.15 },
	} },
	-- relaxed: forearms on the pads, one foot ahead of the other on the plate, a finger drumming
	salon = { arm = PAD, stand = -2.85, floor = FLOOR, parts = salon(FLOOR), sit = {
		legs = {
			R = { ankle = V(0.72, -1.9, -1.98), toes = 17, out = 16, knee = V(0.5, 1, -0.2) },
			L = { ankle = V(-0.6, -1.98, -1.72), toes = 17, out = 16, knee = V(-0.45, 1, -0.2) },
		},
		arms = { R = { at = V(1.72, -0.41, -0.94), pole = V(0.4, 0, 1), fingers = V(-0.12, -0.12, -1), palm = DOWN, grip = "relax" } },
		shoulder = V(0.02, -0.07, 0.04), belly = V(0, 0, -0.03), idle = { breath = 0.022, rate = 1.25, drum = 1 },
	} },
	-- sunk in: legs out on the rest, toes up and swaying, hands hanging off the ends of the arms
	barber = { arm = PAD, stand = -3, floor = FLOOR, parts = barber(FLOOR), sit = {
		legs = {
			R = { ankle = V(0.5, -1.72, -3.0), toes = 44, out = 20, knee = V(0.25, 1, 0), tuck = V(0.5, -1.72, -1.98) },
			L = { ankle = V(-0.44, -1.7, -3.08), toes = 48, out = 16, knee = V(-0.2, 1, 0), tuck = V(-0.5, -1.72, -1.98) },
		},
		arms = { R = { at = V(1.78, -0.4, -1.14), pole = V(0.5, -0.1, 1), fingers = V(0.05, -0.75, -0.7), palm = V(0, -0.7, 0.75), grip = "limp" } },
		shoulder = V(0.03, -0.14, 0.06), belly = V(0, -0.02, -0.07), idle = { breath = 0.034, rate = 0.95, bob = 6 },
	} },
	-- royalty: right leg thrown over the left, one arm draped over the scroll, the other hand waving the world away
	throne = { arm = { x = 1.8, y = -0.55, front = -1.35 }, stand = -2.9, floor = FLOOR, parts = throne(FLOOR), sit = {
		legs = {
			R = { ankle = V(-0.78, -0.95, -2.3), toes = -12, out = -14, knee = V(-0.1, 1, -0.1), tuck = V(-0.72, -0.98, -1.95) },
			L = { ankle = V(-0.42, -1.67, -1.98), toes = 6, out = 8, knee = V(-0.3, 1, -0.2) },
		},
		arms = {
			R = { at = V(1.84, -0.4, -1.2), pole = V(0.7, -0.1, 1), fingers = V(0.15, -0.9, -0.5), palm = V(0, -0.5, 0.85), grip = "limp" },
			L = { at = V(-1.98, 0.62, -0.72), pole = V(-0.3, -1, 0.6), fingers = V(0.1, -0.15, -1), palm = V(0.2, -1, 0.1), grip = "limp" },
		},
		shoulder = V(0.05, -0.1, 0.08), belly = V(0, -0.02, -0.08), idle = { breath = 0.03, rate = 0.85, bob = 13, twirl = 0.09 },
	} },
}

-- The same chairs for the line outside, seats this much higher: thighs level, feet under the knees.
Chairs.HIGH = { stool = 1.05, wood = 0.85, salon = 0.9 }
local BUILD = { stool = stool, wood = wood, salon = salon }
for id, h in Chairs.HIGH do
	local low = Chairs.BY_ID[id]
	local c, sit = table.clone(low), table.clone(low.sit)
	c.floor, c.parts, c.sit, sit.legs = FLOOR - h, BUILD[id](FLOOR - h), sit, {}
	for s, leg in low.sit.legs do
		sit.legs[s] = table.clone(leg)
		sit.legs[s].ankle = leg.ankle - V(0, h, 0)
	end
	Chairs.BY_ID["high_" .. id] = c
end

-- Unknown or missing id (an older save, a client ahead of the shop) = the stool.
function Chairs.get(id: string?)
	return Chairs.BY_ID[id or Chairs.DEFAULT] or Chairs.BY_ID[Chairs.DEFAULT]
end

function Chairs.selfTest()
	assert(#Chairs.ORDER == 5 and Chairs.get(nil) == Chairs.BY_ID.stool and Chairs.get("nope") == Chairs.BY_ID.stool, "ids")
	local last = 0
	for _, id in Chairs.ORDER do
		local c = Chairs.BY_ID[id]
		assert(#c.parts > last and #c.parts <= 150, id .. ": each tier is richer than the one before, and a phone can draw three: " .. #c.parts)
		last = #c.parts
		for _, leg in c.sit.legs do -- turned, the toes stay off the benches: the shoe reaches 0.8 ahead of its ankle
			local a = leg.tuck or leg.ankle
			assert(math.abs(a.X) < 1 and -a.Z + 0.8 * math.cos(math.rad(leg.toes)) < 2.8, id .. ": the toes hit the benches when it spins")
		end
		for _, p in c.parts do
			local at, r = p.cf.Position, math.max(p.size.X, p.size.Y, p.size.Z) / 2
			assert(p.size.X > 0 and p.size.Y > 0 and p.size.Z > 0 and at.Y > FLOOR - 0.01, id .. ": bad part")
			assert(at.Y < 2.2 and (at.Y < 0.9 or at.Z > 0.8), id .. ": in the way of the head")
			local out = V(math.abs(at.X), 0, math.abs(at.Z)) -- its farthest corner from the axis
			if p.shape == "box" then
				local x, z = p.cf.RightVector * p.size.X / 2, p.cf.LookVector * p.size.Z / 2
				out += V(math.abs(x.X) + math.abs(z.X), 0, math.abs(x.Z) + math.abs(z.Z))
			end
			assert(not p.spin or out.Magnitude < 2.8, id .. ": hits the benches when it spins")
			assert(r < 2.1, id .. ": part too big")
		end
	end
	for id, h in Chairs.HIGH do
		local c = Chairs.get("high_" .. id)
		local low = math.huge
		for _, p in c.parts do
			low = math.min(low, p.cf.Position.Y - (math.abs(p.cf.RightVector.Y) * p.size.X + math.abs(p.cf.UpVector.Y) * p.size.Y + math.abs(p.cf.LookVector.Y) * p.size.Z) / 2)
		end
		assert(c.floor == FLOOR - h and math.abs(low - c.floor) < 0.1, id .. ": the raised one does not reach the pavement")
	end
	return true
end

return Chairs
