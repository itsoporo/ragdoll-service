-- VipWear: what the Daily VIP (Shared.Vip) wears over an ordinary customer: hat, monocle or pince-nez, bow tie. (The big moustache
-- is Accessories' own.) Pieces of client/Accessories, which makes the meshes, moves them and frees them; a phone without room goes without.
-- The eyewear is of kind "glasses", so everything that takes glasses off or knocks them off does the same here.
-- The hat is off for the whole visit: it rides in on the head, floats to a stand beside the chair once they sit, and hops back on
-- when they get up. It lives outside the customer's model: photos and the opening film's doubles never have it.
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent:WaitForChild("Sfx"))

local VipWear = {}
VipWear.__index = VipWear

local V, C = Vector3.new, Color3.fromRGB
local abs, cos, sin, pi, max, min, rad = math.abs, math.cos, math.sin, math.pi, math.max, math.min, math.rad
local STAND = CFrame.new(3, -2.6, 1.3) -- its foot from the seat: clear of the way in and out (Shared.Motion) and of every chair
local HIGH = 3.5 -- the stand, so that the hat stays below the head
local FLY = 1.15 -- seconds from head to stand
local CLEAR = 0.3 -- of the flight: by then it is off the head, and only then does it go aside
local GOLD, WOOD = C(236, 182, 52), C(96, 52, 38)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(min(c.R * k, 1), min(c.G * k, 1), min(c.B * k, 1))
end

----------------------------------------------------------------------------------------------------
-- Meshes. kit = Accessories' little mesh builder.

-- Surface of revolution round cf's Y axis: profile = { {radius, y, colour}, ... }.
local function lathe(kit, m, cf: CFrame, profile, sides: number)
	local first = {}
	for i, row in profile do
		local a, b = profile[i - 1] or row, profile[i + 1] or row
		local dr, dy = b[1] - a[1], b[2] - a[2]
		local len = max(math.sqrt(dr * dr + dy * dy), 1e-6)
		first[i] = #m.pos + 1
		for s = 0, sides - 1 do
			local c, sn = cos(s / sides * 2 * pi), sin(s / sides * 2 * pi)
			kit.vert(m, cf * V(row[1] * c, row[2], row[1] * sn), cf:VectorToWorldSpace(V(dy / len * c, -dr / len, dy / len * sn)), row[3])
		end
	end
	for i = 1, #profile - 1 do
		for s = 0, sides - 1 do
			local s1 = (s + 1) % sides
			kit.quad(m, first[i] + s, first[i] + s1, first[i + 1] + s1, first[i + 1] + s)
		end
	end
end

local function ball(kit, m, at: Vector3, r: number, color: Color3)
	local rows = {}
	for k = 0, 6 do
		local a = -pi / 2 + k / 6 * pi
		rows[k + 1] = { r * cos(a), r * sin(a), color }
	end
	lathe(kit, m, CFrame.new(at), rows, 8)
end

-- Flattens what was added after vertex `from` front to back, round z.
local function flatten(m, from: number, z: number, k: number)
	for i = from + 1, #m.pos do
		local p, n = m.pos[i], m.nrm[i]
		m.pos[i], m.nrm[i] = V(p.X, p.Y, z + (p.Z - z) * k), V(n.X, n.Y, n.Z / k).Unit
	end
end

-- In its own space: the middle of the brim's opening is the origin, R the opening.
local function hatMesh(kit, hat, R: number)
	local m, kind = kit.newMesh(), hat.kind
	local col, band = hat.color, hat.band
	local dark, light = shade(col, 0.72), shade(col, 1.18)
	if kind == "crown" then
		local N = 40 -- five sides to a point's slope
		local inner, low, high = {}, {}, {}
		for s = 0, N - 1 do
			local a = s / N * 2 * pi
			local out = V(cos(a), 0, sin(a))
			local tip = 1 - abs(s % 5 - 2.5) / 2.5
			local top = 0.34 + 0.4 * tip
			low[s] = kit.vert(m, out * R, out, dark)
			inner[s] = kit.vert(m, out * (R + 0.02) + V(0, 0.3, 0), out, col)
			high[s] = kit.vert(m, out * (R + 0.02 + 0.1 * tip) + V(0, top, 0), out, light)
		end
		for s = 0, N - 1 do
			local s1 = (s + 1) % N
			kit.quad(m, low[s], low[s1], inner[s1], inner[s])
			kit.quad(m, inner[s], inner[s1], high[s1], high[s])
		end
		for s = 0, 7 do -- a pearl on every point, a stone below it
			local a = (s * 5 + 2.5) / N * 2 * pi
			local out = V(cos(a), 0, sin(a))
			ball(kit, m, out * (R + 0.09) + V(0, 0.7, 0), 0.065, C(250, 246, 236))
			ball(kit, m, out * (R + 0.01) + V(0, 0.17, 0), 0.07, if s % 2 == 0 then band else C(70, 120, 210))
		end
		for _, y in { 0.02, 0.3 } do -- rolled edges
			local loop = {}
			for s = 0, 23 do
				loop[s + 1] = V((R + 0.02) * cos(s / 24 * 2 * pi), y, (R + 0.02) * sin(s / 24 * 2 * pi))
			end
			kit.tube(m, loop, true, 0.035, light, Vector3.yAxis, 5)
		end
		local cap = {}
		for k = 0, 5 do -- velvet
			local a = k / 5 * pi / 2
			cap[k + 1] = { (R - 0.03) * cos(a) ^ 0.6, 0.1 + 0.42 * sin(a), band }
		end
		lathe(kit, m, CFrame.identity, cap, 20)
		return kit.build(m, "Hat")
	end

	local wide = if kind == "top" then 0.4 elseif kind == "boater" then 0.46 else 0.32
	local rows = {
		{ R - 0.04, 0, dark }, { R + wide * 0.6, 0, dark }, { R + wide, 0.02, dark }, { R + wide + 0.03, 0.05, light }, { R + wide, 0.08, light }, -- the brim: under, edge, over
	}
	if kind == "boater" then -- rings of straw
		for k = 5, 1, -1 do
			table.insert(rows, { R + 0.03 + wide * k / 6, 0.08, if k % 2 == 0 then light else col })
		end
	end
	table.insert(rows, { R + 0.05, 0.09, col })
	local tall = if kind == "top" then 0.3 elseif kind == "boater" then 0.32 else 0.22 -- of the band
	for _, r in { { 0.02, 0.1, col }, { 0.035, 0.1, band }, { 0.035, tall, band }, { 0.01, tall + 0.005, dark } } do
		table.insert(rows, { R + r[1], r[2], r[3] })
	end
	if kind == "top" then -- drawn in at the waist, flared at the top
		for _, r in { { 0.98, 0.5, col }, { 0.97, 0.7, col }, { 1.0, 0.95, col }, { 1.05, 1.14, col }, { 1.06, 1.18, light }, { 1.03, 1.21, light }, { 0.6, 1.21, col }, { 0, 1.2, col } } do
			table.insert(rows, { R * r[1], r[2], r[3] })
		end
	elseif kind == "boater" then
		for _, r in { { 1.0, 0.56, col }, { 0.98, 0.6, light }, { 0.6, 0.61, col }, { 0.3, 0.61, light }, { 0, 0.61, col } } do
			table.insert(rows, { R * r[1], r[2], r[3] })
		end
	else
		for k = 1, 8 do
			local a = k / 8 * pi / 2
			table.insert(rows, { (R + 0.02) * cos(a) ^ 0.6, 0.22 + 0.64 * sin(a), if k > 5 then light else col })
		end
	end
	lathe(kit, m, CFrame.identity, rows, 28)
	if kind ~= "boater" then -- the brim curls up at the sides and dips in front and behind
		local edge = R + wide
		for i, p in m.pos do
			local r = Vector2.new(p.X, p.Z).Magnitude
			if r > R + 0.08 then
				local k = (r - R) / wide
				m.pos[i] = p + V(0, k * k * (0.2 * (p.X / edge) ^ 2 - 0.05), 0)
			end
		end
	end
	local side = V(R + 0.05, (0.1 + tall) / 2, 0) -- the band's bow
	for _, s in { -1, 1 } do
		local from = #m.pos
		lathe(kit, m, CFrame.new(side) * CFrame.Angles(rad(90 * s), 0, 0), { { 0.02, 0, band }, { 0.08, 0.1, band }, { 0.1, 0.17, shade(band, 1.2) }, { 0, 0.2, band } }, 8)
		for i = from + 1, #m.pos do
			m.pos[i] = V(side.X + (m.pos[i].X - side.X) * 0.4, m.pos[i].Y, m.pos[i].Z)
		end
	end
	return kit.build(m, "Hat")
end

-- Where a hat sits on this head: round the scalp, `down` below the crown. -> middle, radius
local function seatOf(d, down: number): (Vector3, number)
	local P, top = d.positions, 0
	for v, tag in d.tags do
		if tag == "scalp" then
			top = max(top, P[v].Y)
		end
	end
	local y, lo, hi = top - down, V(math.huge, 0, math.huge), V(-math.huge, 0, -math.huge)
	for v, tag in d.tags do
		if tag == "scalp" and abs(P[v].Y - y) < 0.08 then
			lo, hi = lo:Min(P[v]), hi:Max(P[v])
		end
	end
	if hi.X < lo.X then -- (no point at that height: the base head's)
		return V(0, y, 0.06), 0.85
	end
	return V((lo.X + hi.X) / 2, y, (lo.Z + hi.Z) / 2), max(hi.X - lo.X, hi.Z - lo.Z) / 2
end

-- The outermost skin of the face, looking along Z (from the front) or X (from the side `sx`): f(across, y) -> how far out, or -huge
local function skinOf(d, axis: string, sx: number)
	local across, P, near = if axis == "Z" then "X" else "Z", d.positions, {}
	for _, t in d.tris do
		local tag = d.tags[t[1]]
		local a, b, c = P[t[1]], P[t[2]], P[t[3]]
		if (tag == "nose" or tag == "face") and max(a.Y, b.Y, c.Y) > 2.2 and min(a.Y, b.Y, c.Y) < 3.5 and (a[axis] + b[axis] + c[axis]) * sx > 0 then
			table.insert(near, { a, b, c })
		end
	end
	return function(u: number, y: number): number
		local best = -math.huge
		for _, t in near do
			local a, b, c = t[1], t[2], t[3]
			local det = (b.Y - c.Y) * (a[across] - c[across]) + (c[across] - b[across]) * (a.Y - c.Y)
			if abs(det) > 1e-9 then
				local i = ((b.Y - c.Y) * (u - c[across]) + (c[across] - b[across]) * (y - c.Y)) / det
				local j = ((c.Y - a.Y) * (u - c[across]) + (a[across] - c[across]) * (y - c.Y)) / det
				if i >= 0 and j >= 0 and i + j <= 1 then
					best = max(best, (a[axis] * i + b[axis] * j + c[axis] * (1 - i - j)) * sx)
				end
			end
		end
		return best
	end
end

-- One round glass held in the eye, or two on the nose; no arms. A chain goes to the ear on its side.
local function eyeMesh(kit, d, L, eye)
	local m, both = kit.newMesh(), eye.kind == "pincenez"
	local front = skinOf(d, "Z", -1)
	local lean = { 0, 0 } -- a glass turns out from its outer edge as far as the nose beside it needs
	local z = min(L.eyeFront[1], L.eyeFront[2]) - 0.1
	local hung = eye.side or 1
	local r
	for s = 1, 2 do
		if both or s == hung then
			local e = L.eye[s]
			r = math.clamp(L.eyeR[s] + (if both then 0 else 0.05), 0.17, 0.32)
			local loop, glint = {}, {}
			local inward = if s == 1 then 1 else -1
			for k = 0, 23 do
				local a = k / 24 * 2 * pi
				local part = 1 + inward * cos(a)
				if part > 0.3 then
					lean[s] = max(lean[s], (front(e.X + r * cos(a), e.Y + r * sin(a)) + 0.045 + z) / part)
				end
			end
			for k = 0, 23 do
				local a = k / 24 * 2 * pi
				loop[k + 1] = V(e.X + r * cos(a), e.Y + r * sin(a), z - lean[s] * (1 + inward * cos(a)))
			end
			for k = 0, 5 do -- light on the glass
				local a = rad(110 + k * 9)
				glint[k + 1] = V(e.X + r * 0.74 * cos(a), e.Y + r * 0.74 * sin(a), z - lean[s] * (1 + inward * 0.74 * cos(a)))
			end
			kit.tube(m, loop, true, if both then 0.022 else 0.032, eye.color, Vector3.zAxis, 7)
			kit.tube(m, glint, false, { 0.003, 0.012, 0.015, 0.015, 0.012, 0.003 }, Color3.new(1, 1, 1), Vector3.zAxis, 5)
		end
	end
	if both then
		local a, b, arch = L.eye[1] + V(r, 0, 0), L.eye[2] - V(r, 0, 0), {}
		for k = 0, 8 do
			local p, up = a:Lerp(b, k / 8), sin(k / 8 * pi)
			local y = p.Y + 0.02 + 0.1 * up
			arch[k + 1] = V(p.X, y, min(z - 2 * (lean[1] + (lean[2] - lean[1]) * k / 8) - 0.05 * up, -front(p.X, y) - 0.035))
		end
		kit.tube(m, arch, false, 0.02, eye.color, Vector3.zAxis, 6)
	end
	local lobe, e, sx = L.lobe[hung], L.eye[hung], if hung == 1 then -1 else 1
	if lobe then
		local from, chain, cheek = V(e.X + sx * r * 0.8, e.Y - r * 0.62, z - lean[hung] * 0.2), {}, skinOf(d, "X", sx)
		kit.tube(m, { from + V(0, 0.03, 0), from, from - V(0, 0.03, 0) }, false, 0.03, eye.color, Vector3.zAxis, 6)
		for k = 0, 16 do -- hangs in front of the cheek, links as thick and thin
			local t = k / 16
			local p = from:Lerp(lobe, t)
			local y, deep = p.Y - 0.3 * sin(t * pi) * (1 - 0.3 * t), p.Z - 0.1 * sin(t * pi)
			local x = p.X + sx * 0.2 * sin(t * pi)
			chain[k + 1] = V(if t > 0.3 then sx * max(abs(x), cheek(deep, y) + 0.02) else x, y, deep) -- (over the cheekbone, not through it)
		end
		local links = {}
		for k = 1, 17 do
			links[k] = if k % 2 == 0 then 0.017 else 0.009
		end
		kit.tube(m, chain, false, links, eye.color, Vector3.zAxis, 5)
	end
	return kit.build(m, "Eyewear")
end

-- A plump bow tie. Its back half sinks into the neck band of every cape (their fronts lie at z -0.44 to -0.61, meshes/CapeData), and
-- its wings are wide enough to hide what fastens them: the towel's clothes peg (x 0.2 to 0.56, y 1.18 to 1.39) and the gold clasp.
local BOW = CFrame.new(0, 1.35, -0.6) * CFrame.Angles(rad(8), 0, 0) -- faces up a little, to the stylist
local WING = { -- from the knot out: x, half height, half depth
	{ 0.04, 0.1, 0.08 }, { 0.12, 0.135, 0.12 }, { 0.22, 0.18, 0.15 }, { 0.34, 0.225, 0.155 }, { 0.46, 0.255, 0.13 }, { 0.55, 0.268, 0.09 },
	{ 0.6, 0.262, 0.05 }, { 0.615, 0.245, 0.02 }, { 0.6, 0, 0 },
}
local function neckMesh(kit, neck)
	local m, col = kit.newMesh(), neck.color
	local dark, light = shade(col, 0.62), shade(col, 1.25)
	local N = 28
	-- rounded sections along X. dent = how far the outer edge curves in; crease(row) = how deep the folds are, tint(row) = its colour
	local function pillow(cf: CFrame, rows, side: number, dent: number, crease, tint)
		local P, first = {}, #m.pos + 1
		for i, r in rows do
			P[i] = {}
			for k = 0, N - 1 do
				local c, sn = cos(k / N * 2 * pi), sin(k / N * 2 * pi)
				local up, out = math.sign(sn) * abs(sn) ^ 0.75, math.sign(c) * abs(c) ^ 0.75
				local fold = crease(i) * (math.exp(-((up - 0.36) / 0.13) ^ 2) + math.exp(-((up + 0.36) / 0.13) ^ 2))
				P[i][k] = cf * V(side * (r[1] - dent * (r[1] / 0.6) ^ 3 * (1 - (r[2] * up / 0.27) ^ 2)), r[2] * up, -r[3] * out * (1 - 0.5 * fold))
				kit.vert(m, P[i][k], Vector3.yAxis, tint(i):Lerp(dark, fold * 0.8))
			end
		end
		for i = 1, #rows do
			local a, b = P[max(i - 1, 1)], P[min(i + 1, #rows)]
			for k = 0, N - 1 do
				local n = (P[i][(k + 1) % N] - P[i][(k - 1) % N]):Cross(b[k] - a[k])
				m.nrm[first + (i - 1) * N + k] = if n.Magnitude > 1e-7 then n.Unit * -side else cf:VectorToWorldSpace(V(side, 0, 0))
				if i < #rows then
					local at, k1 = first + (i - 1) * N, (k + 1) % N
					kit.quad(m, at + k, at + k1, at + N + k1, at + N + k)
				end
			end
		end
	end
	for _, s in { -1, 1 } do
		pillow(BOW * CFrame.new(0, -0.03, 0.05) * CFrame.Angles(0, 0, rad(-13 * s)), WING, s, 0.13, function()
			return 0
		end, function()
			return dark
		end) -- the loop behind
		pillow(BOW * CFrame.Angles(0, 0, rad(3 * s)), WING, s, 0.07, function(i)
			return math.clamp(1.1 - i * 0.17, 0, 1)
		end, function(i)
			return if i == 1 then dark elseif i >= 6 then light else col
		end)
	end
	pillow(BOW * CFrame.new(0, 0, -0.06), { { -0.115, 0, 0 }, { -0.11, 0.1, 0.07 }, { -0.085, 0.135, 0.115 }, { 0, 0.15, 0.14 }, { 0.085, 0.135, 0.115 }, { 0.11, 0.1, 0.07 }, { 0.115, 0, 0 } }, 1, 0, function()
		return 0
	end, function(i)
		return if i == 4 then light else col
	end)
	for _, r in { { 0.066, 0.2, GOLD }, { 0.046, 0.225, neck.pin } } do
		local from, at = #m.pos, BOW * V(0, 0, -r[2])
		ball(kit, m, at, r[1], r[3])
		flatten(m, from, at.Z, 0.45)
	end
	return kit.build(m, "Neckwear")
end

----------------------------------------------------------------------------------------------------

local cache, cachedFor = {}, nil -- the day's pieces: made once, cloned for every chair, rebuild and photo (clones share the frozen mesh)
local function cached(seed: number, name: string, make)
	if cachedFor ~= seed then
		cache, cachedFor = {}, seed
	end
	local mine = cache -- (making one yields)
	if not mine[name] then
		local piece = make()
		if not piece or piece.mesh then -- no room, or not frozen: an editable mesh belongs to the one customer who frees it
			return piece
		end
		mine[name] = piece
	end
	return { part = mine[name].part:Clone(), offset = mine[name].offset }
end

-- vip = the looks' own field, L = landmarks of the head, bare = the eyes must stay free, add(piece, bone, kind) = Accessories'. worn = the hat
-- is still on their head. nil if there is no hat to look after.
function VipWear.new(view, kit, vip, L, bare: boolean, worn: boolean, add)
	local d = view.decoded
	if not bare then
		add(cached(view.seed, "eye", function()
			return eyeMesh(kit, d, L, vip.eye)
		end), view.iHead, "glasses")
	end
	add(cached(view.seed, "neck", function()
		return neckMesh(kit, vip.neck)
	end), view.boneIndex.Chest or view.iHead, "neck")
	local kind = vip.hat.kind
	local c, r = seatOf(d, if kind == "crown" then 0.34 else 0.42)
	local hat = cached(view.seed, "hat", function()
		return hatMesh(kit, vip.hat, r + 0.07)
	end)
	if not hat then
		return nil
	end
	local self = setmetatable({
		view = view, hat = hat, parts = {}, t = if worn then 0 else FLY, to = if worn then 0 else 1, -- t: 0 = on the head, FLY = on the stand
		on = CFrame.new(c) * CFrame.Angles(rad(5), 0, rad(-5)), brim = c.Y, landed = not worn,
	}, VipWear)
	add(hat, view.iHead, "hat")
	hat.part.Parent, hat.part.CastShadow = Workspace, true
	hat.at = function(dt: number)
		return self:step(dt)
	end
	self:tuck(worn)
	return self
end

function VipWear:tuck(on: boolean)
	local hair = self.view.hair
	if hair then
		hair:tuck(if on then self.brim else nil)
	end
end

-- Off once they sit, on again when they get up. Safe to call twice.
function VipWear:wear(on: boolean)
	if (self.to == 0) == on then
		return
	end
	self.to, self.landed = if on then 0 else 1, false
	Sfx.play("whoosh", self.hat.part.Position, 0.5, 1.15)
end

function VipWear:stand(up: number)
	if up <= 0 then
		for _, p in self.parts do
			p:Destroy()
		end
		table.clear(self.parts)
		return
	end
	if #self.parts == 0 then
		for i, row in { { "Cylinder", 1.3, GOLD, "Metal" }, { "Cylinder", 0.2, WOOD, "Wood" }, { "Ball", 0.62, GOLD, "Metal" } } do
			local p = Instance.new("Part")
			p.Name, p.Shape, p.Color, p.Material = "HatStand", Enum.PartType[row[1]], row[3], Enum.Material[row[4]]
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, i == 1
			p.Parent = Workspace
			self.parts[i] = p
		end
	end
	local foot, high = self.view.seat * STAND, HIGH * up
	local upright = CFrame.Angles(0, 0, pi / 2) -- a cylinder lies along X
	self.parts[1].Size, self.parts[1].CFrame = V(0.14, 1.3, 1.3), foot * CFrame.new(0, 0.07, 0) * upright
	self.parts[2].Size, self.parts[2].CFrame = V(high, 0.2, 0.2), foot * CFrame.new(0, high / 2, 0) * upright
	self.parts[3].Size, self.parts[3].CFrame = Vector3.one * 0.62, foot * CFrame.new(0, high, 0)
end

-- One frame: where the hat is now (its part's CFrame).
function VipWear:step(dt: number): CFrame
	local goal = self.to * FLY
	if self.t ~= goal then
		self.t = if goal > self.t then min(goal, self.t + dt) else max(goal, self.t - dt)
	end
	local k = self.t / FLY
	local head = self.view:_world(self.view.iHead) * self.on
	if self.standing ~= k then -- (nothing to do while it is on either end)
		self.standing = k
		self:stand(smooth(k * 2.5))
	end
	local cf = head
	if k > 0 then
		local rest = self.view.seat * STAND * CFrame.new(0, HIGH + 0.02, 0) * CFrame.Angles(rad(-8), rad(-25), 0)
		local s, over = smooth((k - CLEAR * 0.7) / 0.48), head.Position.Y + 1.5 -- straight up, over the hair with a twirl, and down: never through the head
		local y = if k < 0.6 then head.Position.Y + 1.5 * smooth(k / CLEAR) else over + (rest.Position.Y - over) * smooth((k - 0.6) / 0.4)
		cf = head:Lerp(rest, s) * CFrame.Angles(0, 2 * pi * s, 0)
		cf += V(0, y - cf.Position.Y, 0)
	end
	self:tuck(k < CLEAR) -- the hair springs up once there is room for it, and lies down before the hat is back
	if self.t == goal and not self.landed then
		self.landed = true
		Sfx.play("drop", cf.Position, 0.35, 1.5)
	end
	return cf * self.hat.offset
end

function VipWear:destroy()
	self:stand(0) -- (the hat itself is one of Accessories' pieces)
end

return VipWear
