-- LapseFx: what the years do to the street in the opening film (client/Montage): clouds race over the roof, the neighbours' windows light
-- up in the night, leaves and snow lie on the pavement, a weed in a crack turns into a tree and a town grows up behind the roof.
-- Plain parts: no meshes, nothing to load, nothing see-through. All of it lives in the show's folder and goes with it.
local Quality = require(script.Parent:WaitForChild("Quality"))

local Fx = {}
Fx.__index = Fx

local V, C = Vector3.new, Color3.fromRGB
local PI = math.pi
local FRONT = -21.6 -- face of the shop front (shared/Street)
local TIERS = { high = { bits = 22, clouds = 4 }, mid = { bits = 14, clouds = 3 }, low = { bits = 8, clouds = 2 } }
local LEAVES = { C(226, 132, 44), C(204, 84, 40), C(236, 184, 66), C(160, 92, 48) }
local GREEN = { spring = C(126, 196, 92), summer = C(76, 150, 84), autumn = C(222, 122, 44), winter = C(240, 245, 252) }
local CLOUD = { V(-6, 0, 11), V(0, 2, 16), V(7, -0.5, 12) } -- three balls: across, up, how big
local TREE = V(-13.6, 0, -26.6)

function Fx.part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: string, shape: string?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, (Enum.Material :: any)[material]
	p.Shape = (Enum.PartType :: any)[shape or "Block"]
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local part = Fx.part

function Fx.smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- attic = where what comes later waits, by the names of Lapse.ROLL.
function Fx.new(folder: Instance, attic: Instance)
	local tier = TIERS[Quality.tier]
	local self = setmetatable({ rng = Random.new(5), bits = {}, clouds = {}, snow = {}, windows = {}, bush = {}, crown = {}, drift = 0 }, Fx)
	for n = 1, tier.clouds do
		local puffs = {}
		for i, b in CLOUD do
			puffs[i] = part(folder, "Cloud", V(b.Z, b.Z, b.Z), CFrame.new(0, -60, 0), C(255, 255, 255), "SmoothPlastic", "Ball")
		end
		self.clouds[n] = { puffs = puffs, x = n * 47, y = 58 + n * 17 % 23, z = 62 + n * 6, pace = 0.8 + n * 0.13 }
	end
	for i, p in { { 25, 13, 18.2 }, { 29.5, 18.5, 19.1 }, { -25, 18.5, 18.6 }, { -29.5, 13, 19.6 } } do -- next door they are at home: x, y, since when
		self.windows[i] = { part = part(folder, "Window", V(3, 3.6, 0.1), CFrame.new(p[1], p[2], FRONT - 0.34), C(70, 82, 104), "SmoothPlastic"), from = p[3] }
	end
	local lid = CFrame.Angles(-0.5, 0, 0)
	for i, s in { -- snow: its size, and the frame of its foot
		{ V(64, 0.42, 8.6), CFrame.new(0, 0, -25.3) }, { V(64, 0.3, 26), CFrame.new(0, -0.35, -43.2) }, { V(43.4, 0.7, 1.4), CFrame.new(0, 16.65, FRONT - 0.2) },
		{ V(10.9, 0.5, 2.3), CFrame.new(10, 10.37, FRONT - 1.05) * lid }, { V(10.9, 0.5, 2.3), CFrame.new(-10, 10.37, FRONT - 1.05) * lid },
	} do
		self.snow[i] = { part = part(folder, "Snow", s[1], CFrame.new(0, -60, 0), C(244, 248, 255), "SmoothPlastic"), at = s[2] * CFrame.new(0, s[1].Y / 2, 0) }
	end
	for i = 1, tier.bits do
		self.bits[i] = part(folder, "Bit", V(0.7, 0.06, 0.5), CFrame.new(0, -60, 0), LEAVES[i % #LEAVES + 1], "SmoothPlastic")
	end
	self.trunk = part(folder, "Trunk", V(1, 1, 1), CFrame.new(0, -60, 0), C(122, 84, 56), "Wood")
	for i = 1, 3 do
		self.crown[i] = part(folder, "Crown", V(1, 1, 1), CFrame.new(0, -60, 0), GREEN.spring, "SmoothPlastic", "Ball")
	end
	-- both shop windows nailed shut
	for i, x in { -10, 10 } do
		for k, b in { { 7.4, 0.06 }, { 5.2, -0.05 }, { 6.3, 0.5 } } do
			part(attic, "boards" .. i, V(if k == 3 then 11 else 10.8, 1.1, 0.2), CFrame.new(x, b[1], FRONT - 0.5 - k * 0.12) * CFrame.Angles(0, 0, b[2]), C(172 - k * 9, 126 - k * 8, 78 - k * 6), "WoodPlanks")
		end
	end
	for i, x in { -6.9, -3.4, 7.2, 10.6, 2.9, -10.4, 13.4 } do -- grass in the cracks
		for k = -1, 1 do
			part(attic, "weeds", V(0.28, 1.5 + (i + k) % 3 * 0.45, 0.14), CFrame.new(x + k * 0.36, 0.7, -23.2 - i % 3 * 1.6) * CFrame.Angles(0, 0, -k * 0.35), C(104, 156, 66), "Grass")
		end
	end
	for i, t in { { 17, 15, 82, C(168, 178, 196) }, { -21, 17, 96, C(196, 170, 150) }, { -2, 13, 88, C(150, 166, 182) } } do -- and the town grows: x, how wide, how high
		part(attic, "tower" .. i, V(t[2], t[3], 10), CFrame.new(t[1], t[3] / 2, 52), t[4], "Concrete")
		for k = 1, 6 do
			part(attic, "tower" .. i, V(t[2] * 0.8, 1.9, 0.4), CFrame.new(t[1], t[3] - k * 5.2, 46.9), C(74, 92, 116), "SmoothPlastic")
		end
	end
	return self
end

-- The street has just been built: its bush is the one that grows.
function Fx:street(street: Instance)
	self.bush = {}
	for _, p in street:GetChildren() do
		if p:IsA("BasePart") and (p.CFrame.Position - V(-4.9, 2.6, FRONT - 1.4)).Magnitude < 1.6 then
			table.insert(self.bush, { part = p, size = p.Size, at = p.CFrame.Position })
		end
	end
end

-- Every frame: speed = how much faster than life the sky goes.
function Fx:frame(dt: number, speed: number)
	self.drift += dt * 2.2 * speed
	for _, c in self.clouds do
		local x = 85 - (c.x + self.drift * c.pace) % 170
		for i, at in CLOUD do
			c.puffs[i].CFrame = CFrame.new(x + at.X, c.y + at.Y, c.z)
		end
	end
end

function Fx:night(hour: number)
	for _, w in self.windows do
		local lit = hour % 24 > w.from or hour % 24 < 5
		w.part.Color, w.part.Material = if lit then C(255, 212, 120) else C(70, 82, 104), if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

-- One exposure of the street. age = 0..1, how much of it all is over; calm = nothing in the air (reduced motion).
function Fx:expose(season: string, age: number, calm: boolean)
	local rng = self.rng
	local cold, fall = season == "winter", season == "autumn"
	for _, s in self.snow do
		s.part.CFrame = if cold then s.at else CFrame.new(0, -60, 0)
	end
	for i, p in self.bits do
		local flat = fall and i % 4 > 0 -- most leaves lie about
		if (cold or fall) and (flat or not calm) then
			p.Size, p.Color = if cold then V(0.3, 0.3, 0.3) else V(0.7, 0.06, 0.5), if cold then C(255, 255, 255) else LEAVES[i % #LEAVES + 1]
			p.CFrame = CFrame.new(rng:NextNumber(-17, 17), if flat then 0.08 else rng:NextNumber(2, 14), rng:NextNumber(-29, -24))
				* CFrame.Angles(if flat then 0 else rng:NextNumber(-2, 2), rng:NextNumber(0, 2 * PI), 0)
		else
			p.CFrame = CFrame.new(0, -60, 0)
		end
	end
	for _, b in self.bush do
		b.part.Color, b.part.Size = GREEN[season], b.size * (1 + 0.7 * age)
		b.part.CFrame = CFrame.new(b.at + V(0, b.size.Y * 0.2 * age, 0))
	end
	-- the tree: a sprout in the first spring, up to the roof in the end
	local g = Fx.smooth(0.5, 1, age)
	local high = if g > 0 then 2 + 9.5 * g else 0
	self.trunk.Size = V(0.3 + 0.9 * g, math.max(high, 0.1), 0.3 + 0.9 * g)
	self.trunk.CFrame = CFrame.new(TREE + V(0, if g > 0 then high / 2 else -60, 0))
	for i, p in self.crown do
		local size = (1.4 + 6.4 * g) * (1 - i * 0.12)
		p.Color, p.Size = GREEN[season]:Lerp(C(40, 70, 50), if cold then 0 else i * 0.07), V(size, size, size)
		p.CFrame = CFrame.new(TREE + V((i - 2) * size * 0.42, if g > 0 then high + size * (if i == 2 then 0.45 else 0.1) else -60, 0))
	end
end

return Fx
