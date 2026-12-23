-- Chairs: the customer chairs, cheapest first, as data only: where a body rests on each and the parts it is made of.
-- server/Seat.luau builds the parts, BodyPose reads `arm` and `foot`, tools/blender/render_body.py draws the same list.
-- Space: customer data space (origin = Config.CHAIRS, 2.6 studs over the floor; the customer faces -Z; +X = their right).
--   arm  = nil (hands rest on the thighs) | { x = pad centre, y = pad top, front = z of its front end }
--   foot = { x, y = the surface under the shoe, z = ankle }
-- Every seat has its top at SEAT: the head cannot move, so neither can the hips. Backs stay under the shoulders' top and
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

local function stool()
	local k = kit()
	local wood, dark, paint = C(190, 142, 92), C(140, 98, 62), C(170, 80, 70)
	k.cyl(2.1, 0.22, V(0, SEAT - 0.11, 0.1), paint, "Wood")
	k.cyl(1.9, 0.1, V(0, SEAT - 0.26, 0.1), dark, "Wood")
	for i = 0, 3 do -- three legs still have their paint
		local a = math.pi / 4 + i * math.pi / 2
		local d = V(math.cos(a), 0, math.sin(a))
		local top, bottom = V(0, SEAT - 0.25, 0.1) + d * 0.7, V(0, FLOOR, 0.1) + d * 1.15
		k.rod(0.24, top, bottom, if i == 2 then wood else paint, "Wood")
		local e = V(math.cos(a + math.pi / 2), 0, math.sin(a + math.pi / 2))
		local h = if i % 2 == 0 then 0.45 else 0.6
		k.rod(0.13, bottom:Lerp(top, h), (V(0, FLOOR, 0.1) + e * 1.15):Lerp(V(0, SEAT - 0.25, 0.1) + e * 0.7, h), dark, "Wood")
	end
	k.box(V(0.34, 0.03, 0.5), CFrame.new(0.55, SEAT - 0.005, -0.45) * CFrame.Angles(0, 0.5, 0), C(186, 186, 180), "Plastic") -- duct tape
	return k.parts
end

local function wood()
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

local function salon()
	local k = kit()
	local vinyl, dark, chrome = C(214, 140, 142), C(96, 66, 78), C(206, 212, 220)
	k.spin = false
	k.cyl(2.7, 0.12, V(0, FLOOR + 0.06, 0.1), chrome, "Metal", 0.25)
	k.cyl(1.2, 0.14, V(0, FLOOR + 0.17, 0.1), chrome, "Metal", 0.25)
	k.cyl(0.46, 0.7, V(0, FLOOR + 0.45, 0.1), chrome, "Metal", 0.25)
	k.spin = true
	k.box(V(2.3, 0.14, 2.0), V(0, SEAT - 0.5, 0.05), dark, "SmoothPlastic")
	k.pad(V(2.75, 0.44, 2.45), V(0, SEAT - 0.22, 0.05), vinyl, "Leather")
	k.pad(V(2.6, 0.4, 2.3), CFrame.new(0, 0.12, 1.12) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0), vinyl, "Leather")
	k.box(V(2.0, 0.05, 0.04), CFrame.new(0, 0.35, 0.89), dark, "SmoothPlastic") -- stitching
	k.box(V(2.0, 0.05, 0.04), CFrame.new(0, -0.25, 0.83), dark, "SmoothPlastic")
	both(function(s)
		local x = s * 1.75
		k.pad(V(0.5, 0.2, 2.2), V(x, -0.65, -0.2), dark, "Leather")
		k.rod(0.14, V(x, -0.75, -1.0), V(x, SEAT - 0.4, -0.75), chrome, "Metal", 0.25)
		k.rod(0.14, V(x, -0.75, 0.7), V(x, SEAT - 0.4, 0.5), chrome, "Metal", 0.25)
		k.rod(0.14, V(x, SEAT - 0.4, -0.75), V(x, SEAT - 0.4, 0.5), chrome, "Metal", 0.25)
		k.rod(0.16, V(s * 0.8, SEAT - 0.5, 0.8), V(s * 0.8, SEAT - 0.35, 1.42), chrome, "Metal", 0.25) -- holds the back
		k.rod(0.16, V(s * 0.8, SEAT - 0.35, 1.42), V(s * 0.8, 0.5, 1.42), chrome, "Metal", 0.25)
		k.rod(0.14, V(s * 1.1, SEAT - 0.45, -0.1), V(x, SEAT - 0.4, -0.1), chrome, "Metal", 0.25)
		k.rod(0.12, V(s * 0.8, SEAT - 0.5, -0.8), V(s * 1.05, FLOOR + 0.2, -1.9), chrome, "Metal", 0.25)
	end)
	k.rod(0.2, V(-1.15, FLOOR + 0.18, -1.95), V(1.15, FLOOR + 0.18, -1.95), chrome, "Metal", 0.25) -- foot bar
	return k.parts
end

local function barber()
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
		k.pad(V(0.56, 0.2, 2.25), V(x, -0.65, -0.2), red, "Leather")
		k.ball(V(0.6, 0.34, 0.34), V(x, -0.72, -1.3), chrome, "Metal", 0.35)
		k.rod(0.16, V(s * 0.95, SEAT - 0.55, -1.1), V(s * 1.05, FLOOR + 0.3, -1.85), chrome, "Metal", 0.35)
	end)
	k.box(V(2.3, 0.1, 0.9), CFrame.new(0, FLOOR + 0.25, -1.95), chrome, "Metal", 0.35) -- step plate
	for i = -2, 2 do
		k.box(V(2.0, 0.04, 0.07), V(0, FLOOR + 0.31, -1.95 + i * 0.16), enamel, "SmoothPlastic")
	end
	k.rod(0.14, V(1.35, FLOOR + 0.75, 0.6), V(2.05, -0.95, 1.0), chrome, "Metal", 0.35) -- pump lever
	k.ball(0.28, V(2.05, -0.93, 1.0), red, "SmoothPlastic", 0.1)
	return k.parts
end

local function throne()
	local k = kit()
	local gold, pale, velvet, plum = C(232, 178, 58), C(255, 218, 118), C(120, 44, 138), C(80, 24, 94)
	k.spin = false
	k.cyl(4.0, 0.12, V(0, FLOOR + 0.06, 0), plum, "Fabric") -- round rug
	k.cyl(3.7, 0.05, V(0, FLOOR + 0.13, 0), pale, "Metal", 0.2)
	k.cyl(3.5, 0.05, V(0, FLOOR + 0.15, 0), velvet, "Fabric")
	k.spin = true
	k.box(V(3.0, 0.32, 2.6), V(0, SEAT - 0.58, 0.05), gold, "Metal", 0.2)
	k.pad(V(2.85, 0.5, 2.55), V(0, SEAT - 0.25, 0.05), velvet, "Fabric")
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
	-- footstool
	k.pad(V(2.1, 0.22, 1.1), V(0, FLOOR + 0.33, -1.95), velvet, "Fabric")
	k.box(V(2.0, 0.1, 1.0), V(0, FLOOR + 0.2, -1.95), gold, "Metal", 0.2)
	both(function(s)
		k.ball(0.24, V(s * 1.0, FLOOR + 0.24, -2.42), pale, "Metal", 0.2)
	end)
	return k.parts
end

local PAD = { x = 1.75, y = -0.55, front = -1.3 }
Chairs.BY_ID = {
	stool = { foot = { x = 0.86, y = FLOOR, z = -1.75 }, parts = stool() },
	wood = { foot = { x = 0.74, y = FLOOR, z = -1.8 }, parts = wood() },
	salon = { arm = PAD, foot = { x = 0.6, y = FLOOR + 0.28, z = -1.75 }, parts = salon() },
	barber = { arm = PAD, foot = { x = 0.6, y = FLOOR + 0.33, z = -1.75 }, parts = barber() },
	throne = { arm = { x = 1.8, y = -0.55, front = -1.35 }, foot = { x = 0.62, y = FLOOR + 0.44, z = -1.72 }, parts = throne() },
}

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
		assert(c.foot.z >= -1.8, id .. ": the toes hit the benches when it spins")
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
	return true
end

return Chairs
