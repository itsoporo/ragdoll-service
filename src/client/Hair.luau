-- Hair: one EditableMesh of tapered hair cards grown from the scalp vertices, rigidly following the
-- head bone. Cutting rewrites only the touched cards with one BatchSetValues call. Private to CustomerView.
local AssetService = game:GetService("AssetService")
local Looks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Looks"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local Hair = {}
Hair.__index = Hair

local TRIS_PER_CARD, VERTS_PER_CARD = 3, 5
local MAX_LEN = 0.55 -- studs at hair = 1
local GRAVITY = Vector3.new(0, -0.9, 0.18) -- droop per stud^2 (slightly backwards: customers face -Z)
local COMB = Vector3.new(0, -1, 0.7).Unit
local ZERO = Vector3.zero
local DEBRIS = 36

function Hair.new(decoded, state, look, rng: Random, hatted: boolean?)
	local P, N = decoded.positions, decoded.normals
	local scalp = state.scalp
	local nCells = #scalp
	if nCells == 0 then
		return nil
	end
	-- card width from scalp area per cell
	local isScalp = {}
	for _, v in scalp do
		isScalp[v] = true
	end
	local area = 0
	for _, t in decoded.tris do
		if isScalp[t[1]] and isScalp[t[2]] and isScalp[t[3]] then
			area += (P[t[2]] - P[t[1]]):Cross(P[t[3]] - P[t[1]]).Magnitude * 0.5
		end
	end
	local spacing = math.clamp(math.sqrt(area / nCells), 0.03, 0.25)
	local perCell = math.clamp(math.floor(Quality.get("hairTris") / (nCells * TRIS_PER_CARD)), 1, 4)

	local self = setmetatable({
		state = state, perCell = perCell, color = look.hair,
		root = {}, side = {}, dir = {}, len = {}, -- per card
		ids = {}, -- per card: first vertex id index into self.vid
		vid = {}, scratchIds = {}, scratchPos = {}, debris = {}, debrisNext = 1, headCF = CFrame.identity,
	}, Hair)

	-- hairstyle from Shared.Looks (decoded.looks is set by Variety.morph); styles read the bind-pose normal
	local looks = decoded.looks
	local style, dye = looks and looks.hair or "classic", looks and looks.tips
	local BN = if decoded.base then decoded.base.normals else N
	self.vis, self.stiff, self.curl, self.curlAxis = {}, {}, {}, {}

	local positions, normals, colors, alphas = {}, {}, {}, {}
	local card = 0
	for cell, v in scalp do
		Quality.yieldSlice()
		local n = (N[v] or Vector3.yAxis).Unit
		local t1 = n:Cross(if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
		local t2 = n:Cross(t1)
		local _, S, stiff, curl, lift, comb0 = Looks.hairCell(style, P[v], BN[v] or n)
		-- combed along the scalp (default down and back) so long hair lies on the head instead of spiking out
		local comb = (comb0 or COMB) - n * n:Dot(comb0 or COMB)
		comb = if comb.Magnitude > 1e-3 then comb.Unit else ZERO
		local len = state.hair[cell] or 1
		for _ = 1, perCell do
			card += 1
			local a = rng:NextNumber() * math.pi * 2
			local jitter = (t1 * math.cos(a) + t2 * math.sin(a)) * rng:NextNumber() * spacing * 0.45
			local b = rng:NextNumber() * math.pi
			self.root[card] = P[v] + jitter
			self.side[card] = (t1 * math.cos(b) + t2 * math.sin(b)) * spacing * 0.55
			self.dir[card] = (n * lift + comb * (1 - lift) + (t1 * (rng:NextNumber() - 0.5) + t2 * (rng:NextNumber() - 0.5)) * 0.35).Unit
			self.len[card] = 0.85 + rng:NextNumber() * 0.3
			if hatted and n.Y > 0.15 then -- under the hat: short and flat, or it spikes through the crown and brim
				self.len[card] *= 0.3
				self.dir[card] = if comb.Magnitude > 0 then comb else self.dir[card]
			end
			self.vis[card], self.stiff[card], self.curl[card] = S, stiff, curl
			local ca = rng:NextNumber() * math.pi * 2
			self.curlAxis[card] = t1 * math.cos(ca) + t2 * math.sin(ca)
			self:_cardPositions(card, len, positions, (card - 1) * VERTS_PER_CARD)
			normals[card] = n
			local shade = 0.82 + rng:NextNumber() * 0.28
			local c = look.hair
			local root, tip = shade * 0.7, math.min(shade * 1.15, 1.4)
			local base = (card - 1) * VERTS_PER_CARD
			for k = 1, VERTS_PER_CARD do
				local s = if k <= 2 then root elseif k <= 4 then shade else tip
				colors[base + k] = if k == 5 and dye then dye else Color3.new(math.min(c.R * s, 1), math.min(c.G * s, 1), math.min(c.B * s, 1))
				alphas[base + k] = 1
			end
		end
	end
	self.cards = card

	-- recentre so the MeshPart (centred on the mesh bounds) has its origin at our local origin
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in positions do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	self.center = (lo + hi) * 0.5
	for i, p in positions do
		positions[i] = p - self.center
	end

	-- created only now, so nothing above can leak it
	local okMesh, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not okMesh or not em then
		return nil -- memory budget (nil or thrown)
	end
	self.mesh = em
	local ok, err = pcall(function()
		local vid = em:BatchAdd(Enum.MeshAttribute.Vertex, positions)
		local nid = em:BatchAdd(Enum.MeshAttribute.Normal, normals)
		local cid = em:BatchAdd(Enum.MeshAttribute.Color, colors, alphas)
		local faces, fNormals, fColors = {}, {}, {}
		for c = 1, card do
			local o = (c - 1) * VERTS_PER_CARD
			local r0, r1, m0, m1, tp = o + 1, o + 2, o + 3, o + 4, o + 5
			for _, f in { { r0, r1, m1 }, { r0, m1, m0 }, { m0, m1, tp } } do
				table.insert(faces, { vid[f[1]], vid[f[2]], vid[f[3]] })
				table.insert(fNormals, { nid[c], nid[c], nid[c] })
				table.insert(fColors, { cid[f[1]], cid[f[2]], cid[f[3]] })
			end
		end
		local fid = em:BatchAdd(Enum.MeshAttribute.Face, faces)
		em:BatchSetFaceAttributes(fid, fNormals)
		em:BatchSetFaceAttributes(fid, fColors)
		self.vid = vid
		-- cut guide: faces of cards that are too long / too short point at one shared colour each (pulsed)
		local gid = em:BatchAdd(Enum.MeshAttribute.Color, { Color3.new(1, 0.35, 0.3), Color3.new(0.35, 0.6, 1) }, { 1, 1 })
		self.fid, self.fColors, self.longId, self.shortId = fid, fColors, gid[1], gid[2]
		self.guideState = {}
		self.part = AssetService:CreateMeshPartAsync(Content.fromObject(em), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
	end)
	if not ok then
		warn("[Hair] build failed:", err)
		em:Destroy()
		return nil
	end
	local part = self.part
	part.Name = "Hair"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.DoubleSided = Quality.get("hairDoubleSided")
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.Fabric -- matte: plastic mirrors the sky onto card backs
	return self
end

-- Positions of one card at hair length `len` (0..1), written into out[base+1..base+5] (data space).
-- Card shape at hair length `len` (0..1): visual length l, mid point, tip (data space). Lengths up to KNEE
-- look the same in every style (every haircut target is <= 0.65); above it the uncut style shows (S at 1).
local KNEE = 0.65
local function sag(x: number): number
	return math.min(x * x, 0.6 * x) -- quadratic droop, linear for long hair so rat tails don't hit the floor
end

function Hair:_shape(card, len)
	local root, dir = self.root[card], self.dir[card]
	local S = self.vis[card] or 1
	local v = if len <= KNEE or S <= KNEE then len else KNEE + (len - KNEE) / (1 - KNEE) * (S - KNEE)
	local l = v * self.len[card] * MAX_LEN
	local g = GRAVITY * (1 - (self.stiff[card] or 0))
	local curl = self.curl[card] or 0
	local bend = if curl > 0 then self.curlAxis[card] * (curl * l * 0.4) else ZERO
	local m = l * 0.55
	return l, root + dir * m + g * sag(m) + bend, root + dir * (l * (1 - 0.35 * curl)) + g * sag(l) - bend * 0.3
end

function Hair:_cardPositions(card, len, out, base)
	local root, side = self.root[card], self.side[card]
	local l, pm, tip = self:_shape(card, len)
	if l < 0.012 then -- shaved: collapse to an invisible point, stubble is painted by Skin
		for k = 1, VERTS_PER_CARD do
			out[base + k] = root
		end
		return
	end
	out[base + 1], out[base + 2] = root - side, root + side
	out[base + 3], out[base + 4] = pm - side * 0.75, pm + side * 0.75
	out[base + 5] = tip
end

-- Data-space tip of a cell's first card at its current length.
function Hair:tip(cell: number): Vector3
	local _, _, tip = self:_shape((cell - 1) * self.perCell + 1, self.state.hair[cell] or 0)
	return tip
end

local function segD2(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-9), 0, 1)
	local d = p - (a + ab * t)
	return d:Dot(d)
end

-- Cells whose hair (root - mid - tip, as drawn) passes within radius of a data-space point.
function Hair:cellsNear(p: Vector3, radius: number): { number }
	local out, r2, per = {}, radius * radius, self.perCell
	local hair = self.state.hair
	for cell = 1, #self.state.scalp do
		local card = (cell - 1) * per + 1
		local _, pm, tip = self:_shape(card, hair[cell] or 0)
		local root = self.root[card]
		if segD2(p, root, pm) <= r2 or segD2(p, pm, tip) <= r2 then
			table.insert(out, cell)
		end
	end
	return out
end

-- Rebuild the touched cells from state.hair; `old` = {[cell]=previousLength} spawns clippings.
function Hair:refresh(cells: { number }, old: { [number]: number }?)
	local ids, pos = self.scratchIds, self.scratchPos
	table.clear(ids)
	table.clear(pos)
	local per, hair, vid = self.perCell, self.state.hair, self.vid
	local spawned = 0
	for _, cell in cells do
		local len = hair[cell] or 0
		for k = 1, per do
			local card = (cell - 1) * per + k
			local base = #pos
			self:_cardPositions(card, len, pos, base)
			for j = 1, VERTS_PER_CARD do
				pos[base + j] -= self.center
				ids[base + j] = vid[(card - 1) * VERTS_PER_CARD + j]
			end
		end
		local was = old and old[cell]
		if was and was - len > 0.03 and spawned < 10 then
			spawned += 1
			local card = (cell - 1) * per + 1
			local cutLen = self:_shape(card, was) - self:_shape(card, len)
			self:_spawnClipping(self:tip(cell) + self.dir[card] * cutLen * 0.5, cutLen)
		end
	end
	if #ids > 0 then
		self.mesh:BatchSetValues(ids, pos)
	end
	if self.guide then
		self:_guide(cells)
	end
end

local GUIDE_TOL = 0.12

-- targets = {[cell] = target length 0..1} tints hair longer than its target warm red and shorter blue;
-- nil restores the natural colours.
function Hair:setGuide(targets: { number }?)
	if targets == self.guide then
		return
	end
	self.guide = targets
	local all = table.create(#self.state.scalp)
	for cell = 1, #self.state.scalp do
		all[cell] = cell
	end
	self:_guide(all)
end

function Hair:_guide(cells: { number })
	if not self.fid then
		return
	end
	local faceIds, attrs = {}, {}
	local hair, per, guide, st = self.state.hair, self.perCell, self.guide, self.guideState
	for _, cell in cells do
		local want = 0
		if guide and guide[cell] then
			local d = (hair[cell] or 0) - guide[cell]
			want = if d > GUIDE_TOL then 1 elseif d < -GUIDE_TOL then 2 else 0
		end
		if (st[cell] or 0) ~= want then
			st[cell] = want
			local shared = if want == 1 then self.longId elseif want == 2 then self.shortId else nil
			for k = 1, per do
				local f0 = ((cell - 1) * per + k - 1) * TRIS_PER_CARD
				for j = 1, TRIS_PER_CARD do
					table.insert(faceIds, self.fid[f0 + j])
					table.insert(attrs, if shared then { shared, shared, shared } else self.fColors[f0 + j])
				end
			end
		end
	end
	if #faceIds > 0 then
		self.mesh:BatchSetFaceAttributes(faceIds, attrs)
	end
end

function Hair:_spawnClipping(dataPos: Vector3, length: number)
	if not self.part.Parent then
		return
	end
	local d = self.debris[self.debrisNext]
	if not d then
		local p = Instance.new("Part")
		p.Name = "Clipping"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = self.color
		p.Parent = self.part.Parent
		d = { part = p }
		self.debris[self.debrisNext] = d
	end
	self.debrisNext = self.debrisNext % DEBRIS + 1
	local world = self.headCF * dataPos
	d.part.Size = Vector3.new(0.03, 0.03, math.clamp(length, 0.05, 0.3))
	d.pos = world
	d.vel = Vector3.new((math.random() - 0.5) * 3, math.random() * 2, (math.random() - 0.5) * 3)
	d.spin = Vector3.new(math.random() * 10 - 5, math.random() * 10 - 5, math.random() * 10 - 5)
	d.rot = CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	d.life = 1.3
	d.part.Transparency = 0
end

-- headCF = world CFrame of the posed head frame in data space (dataCF * boneDelta).
function Hair:update(dt: number, headCF: CFrame)
	self.headCF = headCF
	self.part.CFrame = headCF * CFrame.new(self.center)
	if self.guide then
		self.pulseT = (self.pulseT or 0) + dt
		if self.pulseT > 0.1 then -- 10 Hz is plenty for a slow throb and keeps mesh uploads down
			self.pulseT = 0
			local k = 0.5 + 0.5 * math.sin(os.clock() * 5)
			self.mesh:SetColor(self.longId, Color3.new(1, 0.25 + 0.3 * k, 0.2 + 0.2 * k))
			self.mesh:SetColor(self.shortId, Color3.new(0.3 + 0.2 * k, 0.55 + 0.2 * k, 1))
		end
	end
	for _, d in self.debris do
		if d.life and d.life > 0 then
			d.life -= dt
			d.vel += Vector3.new(0, -28, 0) * dt
			d.vel *= 1 - 1.5 * dt -- air drag: clippings flutter
			d.pos += d.vel * dt
			d.rot *= CFrame.Angles(d.spin.X * dt, d.spin.Y * dt, d.spin.Z * dt)
			d.part.CFrame = CFrame.new(d.pos) * d.rot
			if d.life <= 0 then
				d.part.Transparency = 1
			end
		end
	end
end

function Hair:destroy()
	for _, d in self.debris do
		d.part:Destroy()
	end
	self.part:Destroy()
	self.mesh:Destroy()
end

return Hair
