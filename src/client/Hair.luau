-- Hair: sculpted like modelling clay so it reads as one clean cartoon shape (round 1's thin cards read as noise).
-- A shell of the scalp raised by each cell's length (a fade is a visible slope), covered on long hair by overlapping
-- locks laid in staggered rows round the crown, like roof tiles. One EditableMesh, rigid on the head bone; a cut rewrites only the touched cells. Private to CustomerView.
local AssetService = game:GetService("AssetService")
local Looks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Looks"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))

local Hair = {}
Hair.__index = Hair

local THICK = 0.46 -- studs of shell at hair = 1
local KNEE = 0.65 -- lengths up to here look the same in every style (every haircut target is <= 0.65)
local LOCK_FROM = 0.67 -- locks grow out of the shell above this length, so a finished cut is smooth
local SIDES = 8
local RINGS = { 0, 0.3, 0.62, 0.88 } -- where along a lock its cross-sections sit
local LOCK_VERTS = SIDES * #RINGS + 1
-- half-width, half-height and brightness per ring: a leaf lying on its neighbours, a spike, a curl
local LEAF = { w = { 0.8, 1.15, 0.95, 0.42 }, h = { 0.25, 0.5, 0.5, 0.24 }, shade = { 0.74, 0.95, 1.06, 1.12 }, tip = 1.14 }
local SPIKE = { w = { 1.35, 1.05, 0.65, 0.28 }, h = { 1.2, 0.9, 0.55, 0.25 }, shade = { 0.78, 0.94, 1.06, 1.14 }, tip = 1.18 }
local CURL = { w = { 0.85, 1.12, 0.95, 0.5 }, h = { 0.85, 1.12, 0.95, 0.5 }, shade = { 0.7, 0.9, 1.06, 1.12 }, tip = 1.14 }
local CROWN = Vector3.new(0, 0.86, 0.5).Unit -- the whorl every row circles
local FRINGE = Vector3.new(0.9, -0.15, -0.1).Unit -- front hair sweeps sideways, clear of the eyes
local ZERO = Vector3.zero
local DEBRIS = 36
local LONG_TINT, SHORT_TINT = Color3.new(1, 0.25, 0.22), Color3.new(0.3, 0.55, 1)

local function scaled(c: Color3, k: number): Color3
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

function Hair.new(decoded, state, look, rng: Random, hatted: boolean?)
	local P, N, scalp = decoded.positions, decoded.normals, state.scalp
	local n = #scalp
	if n == 0 then
		return nil
	end
	local looks = decoded.looks
	local style, dye = looks and looks.hair or "classic", looks and looks.tips
	local BN = if decoded.base then decoded.base.normals else N
	local self = setmetatable({
		state = state, color = look.hair, skin = look.skin, n = n,
		p = {}, nrm = {}, comb = {}, S = {}, weld = {}, border = {}, flat = {}, rim = {}, -- per cell
		tris = {}, trisOf = {}, locks = {}, lockOf = {}, pos = {},
		debris = {}, debrisNext = 1, headCF = CFrame.identity,
	}, Hair)

	-- cells: position, normal and style traits; twins on the UV seam are welded for normals
	local cellOf, byKey = {}, {} :: { [string]: number }
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local traits = {}
	for cell, v in scalp do
		local p, nv = P[v], (N[v] or Vector3.yAxis).Unit
		cellOf[v] = cell
		self.p[cell], self.nrm[cell] = p, nv
		lo, hi = lo:Min(p), hi:Max(p)
		local key = string.format("%.3f,%.3f,%.3f", p.X, p.Y, p.Z)
		byKey[key] = byKey[key] or cell
		self.weld[cell] = byKey[key]
		local _, S, stiff, curl, lift, comb0 = Looks.hairCell(style, p, BN[v] or nv)
		local want = comb0 or (nv * nv:Dot(CROWN) - CROWN):Lerp(FRINGE * 1.2, math.clamp((-nv.Z - 0.2) * 2, 0, 1))
		local comb = want - nv * nv:Dot(want)
		self.comb[cell] = if comb.Magnitude > 1e-3 then comb.Unit else ZERO
		self.S[cell] = S
		self.flat[cell] = hatted and nv.Y > 0.1 or false
		traits[cell] = { stiff = stiff, curl = curl, lift = lift }
	end
	Quality.yieldSlice()
	-- head ellipsoid that keeps drooping locks outside the skull
	self.c, self.r = (lo + hi) * 0.5, (hi - lo) * 0.5
	self.c = Vector3.new(0, hi.Y - self.r.X, self.c.Z)
	self.r = Vector3.new(self.r.X, self.r.X, self.r.Z)

	-- shell triangles; an edge used once is the hairline
	local edges = {}
	for _, t in decoded.tris do
		local a, b, c = cellOf[t[1]], cellOf[t[2]], cellOf[t[3]]
		if a and b and c then
			table.insert(self.tris, { a, b, c })
			for k = 1, 3 do
				local w0, w1 = self.weld[({ a, b, c })[k]], self.weld[({ b, c, a })[k]]
				local e = math.min(w0, w1) * 10000 + math.max(w0, w1)
				edges[e] = (edges[e] or 0) + 1
				self.trisOf[w0] = self.trisOf[w0] or {}
				table.insert(self.trisOf[w0], #self.tris)
			end
		end
	end
	for e, k in edges do
		if k == 1 then
			self.border[math.floor(e / 10000)], self.border[e % 10000] = true, true
		end
	end
	-- neighbours by weld: relax the outward directions so the shell swells evenly instead of pleating, and lay down
	-- cells hemmed in by the hairline (one raised cell between bare ones is a thorn, not hair)
	local near: { [number]: { [number]: boolean } } = {}
	for _, t in self.tris do
		for k = 1, 3 do
			local a, b = self.weld[t[k]], self.weld[t[k % 3 + 1]]
			near[a], near[b] = near[a] or {}, near[b] or {}
			near[a][b], near[b][a] = true, true
		end
	end
	for _ = 1, 3 do
		local out = {}
		for w, set in near do
			local sum = self.nrm[w]
			for o in set do
				sum += self.nrm[o]
			end
			out[w] = sum.Unit
		end
		for cell = 1, n do
			self.nrm[cell] = out[self.weld[cell]] or self.nrm[cell]
		end
	end
	for cell = 1, n do
		local open, all = 0, 0
		for o in near[self.weld[cell]] or {} do
			open, all = open + (if self.border[o] then 0 else 1), all + 1
		end
		self.rim[cell] = if all > 0 then math.clamp(open / all * 2, 0.15, 1) else 1
	end
	Quality.yieldSlice()

	-- lock seeds: staggered rows round the crown, each snapped to the nearest cell that can grow one
	local gap = (if Quality.get("hairTris") <= 5000 then 0.36 else 0.29) * (if style == "spiky" then 1.2 else 1) -- radians between neighbours
	local ax, az = CROWN:Cross(Vector3.xAxis).Unit, Vector3.xAxis
	local rows = math.floor(2.3 / gap)
	for row = 0, rows do
		Quality.yieldSlice()
		local a = (row + 0.35) * gap
		local count = math.max(1, math.floor(2 * math.pi * math.sin(a) / gap + 0.5))
		for i = 1, count do
			local b = (i + row % 2 * 0.5) / count * 2 * math.pi
			local e = CROWN * math.cos(a) + (az * math.cos(b) + ax * math.sin(b)) * math.sin(a)
			local cell, best = nil, 0.985 -- cos of the furthest snap
			for c = 1, n do
				local d = (self.p[c] - self.c).Unit:Dot(e)
				if d > best then
					cell, best = c, d
				end
			end
			if not cell or self.lockOf[cell] or self.flat[cell] or (state.hair0 and state.hair0[cell] == 0) then
				continue
			end
			local tr, nv, S = traits[cell], self.nrm[cell], self.S[cell]
			local shape = if tr.curl > 0.5 then CURL elseif tr.stiff > 0.6 then SPIKE else LEAF
			local edge = self.border[self.weld[cell]] or self.rim[cell] < 0.4
			if edge and (shape == LEAF or nv.Z > -0.35) then
				continue -- only curls and spikes run down to the fringe: they hide the step up from the forehead
			end
			local wild = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * 0.07
			table.insert(self.locks, {
				cell = cell, p = self.p[cell], shape = shape,
				len = if shape == CURL then 0.5 elseif shape == SPIKE then 0.35 + S * 0.35 else (0.45 + S * 0.5) * rng:NextNumber(0.85, 1.15),
				w = gap * (if shape == LEAF then 1.05 else 1) * rng:NextNumber(0.94, 1.06) * math.min(1, 0.55 + 0.5 * self.rim[cell]), -- smaller at the hairline
				dir = (nv * tr.lift + self.comb[cell] * (1 - tr.lift) + wild).Unit, droop = (1 - tr.stiff) * 0.25,
				shade = rng:NextNumber(0.94, 1.05), first = n + #self.locks * LOCK_VERTS,
			})
			self.lockOf[cell] = self.locks[#self.locks]
		end
	end

	-- mesh data
	local positions, colors, alphas = self.pos, {}, {}
	for cell = 1, n do
		positions[cell], colors[cell] = self:_shell(cell), self:_color(cell)
	end
	local normals = table.create(n)
	for cell = 1, n do
		normals[cell] = self:_normal(cell)
	end
	for _, l in self.locks do
		self:_lock(l, positions, normals, colors)
		l.dye = dye
	end
	if dye then
		for _, l in self.locks do
			colors[l.first + LOCK_VERTS] = dye
		end
	end
	for i = 1, #positions do
		alphas[i] = 1
	end
	local lo2, hi2 = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in positions do
		lo2, hi2 = lo2:Min(p), hi2:Max(p)
	end
	self.center = (lo2 + hi2) * 0.5 -- the MeshPart is centred on the mesh bounds
	local centred = table.create(#positions)
	for i, p in positions do
		centred[i] = p - self.center
	end
	local faces = table.clone(self.tris)
	for _, l in self.locks do
		local f = l.first
		local function face(a, b, c)
			table.insert(faces, { f + a, f + c, f + b })
		end
		for ring = 0, #RINGS - 2 do
			for k = 1, SIDES do
				local a, b = ring * SIDES + k, ring * SIDES + k % SIDES + 1
				face(a, b, b + SIDES)
				face(a, b + SIDES, a + SIDES)
			end
		end
		for k = 1, SIDES do
			local last = (#RINGS - 1) * SIDES
			face(last + k, last + k % SIDES + 1, LOCK_VERTS)
		end
	end
	Quality.yieldSlice()

	-- created only now, so nothing above can leak it
	local okMesh, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not okMesh or not em then
		return nil -- memory budget (nil or thrown)
	end
	self.mesh = em
	local ok, err = pcall(function()
		self.vid = em:BatchAdd(Enum.MeshAttribute.Vertex, centred)
		self.nid = em:BatchAdd(Enum.MeshAttribute.Normal, normals)
		self.cid = em:BatchAdd(Enum.MeshAttribute.Color, colors, alphas)
		local function map(ids)
			local out = table.create(#faces)
			for i, f in faces do
				out[i] = { ids[f[1]], ids[f[2]], ids[f[3]] }
			end
			return out
		end
		local fid = em:BatchAdd(Enum.MeshAttribute.Face, map(self.vid))
		em:BatchSetFaceAttributes(fid, map(self.nid))
		em:BatchSetFaceAttributes(fid, map(self.cid))
		em = MeshBuilder.compact(em)
		self.mesh = em
		self.part = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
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
	part.Material = Enum.Material.SmoothPlastic -- no texture (Fabric's weave read as dirt)
	return self
end

-- How far the shell stands off the scalp at a cell (studs), at its current or a given length.
function Hair:depth(cell: number, len: number?): number
	local l = len or self.state.hair[cell] or 0
	if l < 0.03 or self.border[self.weld[cell]] then
		return 0
	end
	local S = math.min(self.S[cell], 1.25)
	local v = if l <= KNEE or S <= KNEE then l else KNEE + (l - KNEE) / (1 - KNEE) * (S - KNEE)
	v = if self.flat[cell] then math.min(v, 0.1) else v
	return v * THICK * self.rim[cell]
end

function Hair:_shell(cell: number): Vector3
	local p, nv, d = self.p[cell], self.nrm[cell], self:depth(cell)
	if d == 0 and (self.state.hair[cell] or 0) >= 0.03 then
		return p + nv * 0.004 -- hairline: starts right at the skin
	elseif d == 0 then
		return p - nv * 0.03 -- shaved or bald: tucked under the skin (stubble is painted by Skin)
	end
	return p + nv * d + self.comb[cell] * d * 0.25
end

function Hair:_color(cell: number): Color3
	local len = self.state.hair[cell] or 0
	local c = self.skin:Lerp(self.color, 0.55 + 0.45 * math.clamp(len / 0.35, 0, 1)) -- short hair lets the skin through: fades read
	c = scaled(c, 1 - 0.2 * math.clamp((len - LOCK_FROM) / (1 - LOCK_FROM), 0, 1)) -- under the locks the shell is their shadow
	local want = self.guide and self.guide[cell]
	if want then
		local d = len - want
		c = if d > 0.12 then c:Lerp(LONG_TINT, 0.6) elseif d < -0.12 then c:Lerp(SHORT_TINT, 0.6) else c
	end
	return c
end

function Hair:_normal(cell: number): Vector3
	local sum, pos = ZERO, self.pos
	for _, ti in self.trisOf[self.weld[cell]] or {} do
		local t = self.tris[ti]
		sum += (pos[t[2]] - pos[t[1]]):Cross(pos[t[3]] - pos[t[1]])
	end
	return if sum.Magnitude > 1e-9 then sum.Unit else self.nrm[cell]
end

-- One lock: rings and a tip along a line that hugs the head (or, lifted, leaves it). Writes LOCK_VERTS vertices.
function Hair:_lock(l, positions, normals, colors)
	local cell, f, shape = l.cell, l.first, l.shape
	local len = self.state.hair[cell] or 0
	local grow = math.clamp((len - LOCK_FROM) / (1 - LOCK_FROM), 0, 1)
	local nv = self.nrm[cell]
	local root = l.p + nv * self:depth(cell) * (if shape == LEAF then 0.96 else 0.8)
	local L = l.len * grow
	local tint = self:_color(cell)
	l.tip = root
	if grow <= 0 then
		for i = 1, LOCK_VERTS do
			positions[f + i], normals[f + i], colors[f + i] = l.p - nv * 0.05, nv, tint -- folded away inside the head
		end
		return
	end
	-- distance from the head in ellipsoid radii; below the ears the head counts as a column, so long hair hangs straight
	local function flat(q: Vector3): Vector3
		local e = (q - self.c) / self.r
		return if e.Y < 0 then Vector3.new(e.X, 0, e.Z) else e
	end
	local k0 = flat(root).Magnitude
	local function at(u: number): Vector3
		local q = root + l.dir * L * u - Vector3.yAxis * l.droop * (L * u) ^ 2
		local e = flat(q)
		local k = k0 + (if shape == LEAF then 0.16 * u - 0.03 else 0.1 * math.sin(math.pi * u)) * grow -- tips lie over the next row
		return if e.Magnitude < k or shape == LEAF then q + e.Unit * (k - e.Magnitude) * self.r else q
	end
	for ring, u in RINGS do
		local c, axis = at(u), at(u + 0.05) - at(u - 0.05)
		local e = flat(c)
		local out = if shape == LEAF then (e / self.r).Unit else nv
		local side = axis:Cross(out)
		side = if side.Magnitude > 1e-3 then side.Unit else axis:Cross(Vector3.xAxis).Unit
		local up = side:Cross(axis).Unit
		local w = l.w * (0.5 + 0.5 * grow)
		local a, b = w * shape.w[ring], w * shape.h[ring]
		for k = 1, SIDES do
			local t = (k - 1) / SIDES * 2 * math.pi
			local x, y = math.cos(t), math.sin(t)
			local i = f + (ring - 1) * SIDES + k
			positions[i] = c + side * x * a + up * y * b
			normals[i] = ((side * x * b + up * y * a).Unit + out * 0.5 + axis.Unit * ((ring - 1) / #RINGS) ^ 2 * 0.6).Unit
			colors[i] = scaled(tint, l.shade * shape.shade[ring] * (1.1 + 0.18 * y))
		end
	end
	local tip = at(1)
	positions[f + LOCK_VERTS], normals[f + LOCK_VERTS] = tip, (tip - at(0.8)).Unit
	colors[f + LOCK_VERTS] = l.dye or scaled(tint, l.shade * shape.tip * 1.2)
	l.tip = tip
end

local function segD2(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-9), 0, 1)
	local d = p - (a + ab * t)
	return d:Dot(d)
end

-- Cells whose hair (root to shell, or along their lock) passes within radius of a data-space point.
function Hair:cellsNear(p: Vector3, radius: number): { number }
	local out, r2 = {}, radius * radius
	for cell = 1, self.n do
		local l = self.lockOf[cell]
		if segD2(p, self.p[cell], self.pos[cell]) <= r2 or (l and l.tip and segD2(p, self.pos[cell], l.tip) <= r2) then
			table.insert(out, cell)
		end
	end
	return out
end

-- Rebuild the touched cells from state.hair; `old` = {[cell]=previousLength} spawns clippings.
function Hair:refresh(cells: { number }, old: { [number]: number }?)
	local pos, vid = self.pos, self.vid
	local vi, vp, ci, cc, ni, nn = {}, {}, {}, {}, {}, {}
	local spawned, touched = 0, {}
	for _, cell in cells do
		pos[cell] = self:_shell(cell)
		table.insert(vi, vid[cell])
		table.insert(vp, pos[cell] - self.center)
		table.insert(ci, self.cid[cell])
		table.insert(cc, self:_color(cell))
		for _, ti in self.trisOf[self.weld[cell]] or {} do
			for _, c in self.tris[ti] do
				touched[c] = true
			end
		end
		local was, len = old and old[cell], self.state.hair[cell] or 0
		if was and was - len > 0.03 and spawned < 10 then
			spawned += 1
			self:_spawnClipping(self.p[cell] + self.nrm[cell] * self:depth(cell, was), (was - len) * 0.5)
		end
	end
	for c in touched do
		table.insert(ni, self.nid[c])
		table.insert(nn, self:_normal(c))
	end
	local lp, ln, lc = {}, {}, {}
	for _, cell in cells do
		local l = self.lockOf[cell]
		if l then
			self:_lock(l, lp, ln, lc)
			for i = l.first + 1, l.first + LOCK_VERTS do
				pos[i] = lp[i]
				table.insert(vi, vid[i])
				table.insert(vp, lp[i] - self.center)
				table.insert(ni, self.nid[i])
				table.insert(nn, ln[i])
				table.insert(ci, self.cid[i])
				table.insert(cc, lc[i])
			end
		end
	end
	if #vi > 0 then
		self.mesh:BatchSetValues(vi, vp)
		self.mesh:BatchSetValues(ni, nn)
		self.mesh:BatchSetValues(ci, cc)
	end
end

-- targets = {[cell] = target length 0..1} tints hair longer than its target red and shorter blue; nil = natural.
function Hair:setGuide(targets: { number }?)
	if targets == self.guide then
		return
	end
	self.guide = targets
	local all = table.create(self.n)
	for cell = 1, self.n do
		all[cell] = cell
	end
	self:refresh(all)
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
	d.part.Size = Vector3.new(0.05, 0.05, math.clamp(length, 0.08, 0.3))
	d.pos = self.headCF * dataPos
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
