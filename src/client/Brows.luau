-- Brows: the two eyebrows as meshes of their own, one vertex per cell of Shared.BrowCut, so a slit opens exactly where the
-- blade crossed. The only place that knows what a brow looks like: whoever changes brow shapes or colours passes them in.
-- Contract (design/ARCHITECTURE.md):
--   Brows.new(view, shapes?, color?)  shapes[side] = { stations = {{ c, n, up, d, skin }}, inner, outer }, side 1 = +X (stylist's
--   left): centre line from the nose to the temple (data space), outward normal, half height as a vector, thickness, height of
--   the forehead over the centre line at the lower edge, middle and upper edge; inner / outer = the pointed ends.
--   Without them the brow shells of view.decoded are measured (so the shapes of Faces and Variety carry over).
--   :cellsAt(from, to, radius) -> cells under a tip that moved from -> to (world) | :apply(cells, was) after State.apply
--   :setGuide(slits?) tints what is still to be cut | :update(dt, world of each brow bone) | :destroy()
-- A brow nobody asked to cut is frozen (no editable memory) and only becomes editable when something bites into it.
local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BrowCut = require(Shared:WaitForChild("BrowCut"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))

local Brows = {}
Brows.__index = Brows

local COLS, ROWS = BrowCut.COLS, BrowCut.ROWS
local LINE = ROWS + 2 -- a column of vertices: skirt, one per row, skirt
local COUNT = (COLS + 2) * LINE -- and a tapered end on either side
local SKIRT, SHAVED, DRAWN = -0.025, -0.04, 0.02 -- height over the skin
local FLOAT = 0.02 -- the centre line's usual height over it
local REACH_IN, REACH_OUT = 0.14, 0.2 -- how far under / over the brow a tip still counts as on it
local HAIRS, HAIR_LIFE = 48, 1.4
local BRIGHT = Color3.fromRGB(255, 110, 90) -- the same on ginger and pink brows, where GUIDE hardly showed
local GUIDE, PENCIL = Color3.fromRGB(255, 80, 80), Color3.fromRGB(80, 55, 45)

-- Height of the forehead over a point of the centre line: a bushy or slanted brow leaves its curve, and a slit has to reach it.
local function skinUnder(tris, p: Vector3, n: Vector3): number
	local from, best = p + n * 0.3, nil
	for _, t in tris do
		local e1, e2 = t[2] - t[1], t[3] - t[1]
		local h = e2:Cross(n)
		local det = e1:Dot(h)
		if math.abs(det) > 1e-9 then
			local s = from - t[1]
			local u = s:Dot(h) / det
			if u >= 0 and u <= 1 then
				local q = s:Cross(e1)
				local v = -n:Dot(q) / det
				if v >= 0 and u + v <= 1 then
					local far = e2:Dot(q) / det
					if far > 0 and (not best or far < best) then
						best = far
					end
				end
			end
		end
	end
	return if best then math.clamp(0.3 - best, -0.2, 0) else -FLOAT
end

-- The brow shells of build_head.py: rings of 8 vertices from the nose end out (0 = outermost, 2 and 6 = the two edges,
-- 4 = innermost), then the two end points.
function Brows.measure(decoded)
	local runs, last = {}, nil
	for v, tag in decoded.tags do
		if tag == "brow" then
			if last ~= v - 1 then
				table.insert(runs, {})
			end
			table.insert(runs[#runs], decoded.positions[v])
			last = v
		end
	end
	local P, T, forehead = decoded.positions, decoded.tags, {}
	for _, t in decoded.tris do
		local a, tag = P[t[1]], T[t[1]]
		if a.Z < 0 and a.Y > 3 and (tag == "face" or tag == "scalp" or tag == "nose") then
			table.insert(forehead, { a, P[t[2]], P[t[3]] })
		end
	end
	local shapes = {}
	for _, run in runs do
		local stations = {}
		for ring = 0, (#run - 2) // 8 - 1 do
			local out, a, inn, b = run[ring * 8 + 1], run[ring * 8 + 3], run[ring * 8 + 5], run[ring * 8 + 7]
			local c, n, up = (out + inn) * 0.5, (out - inn).Unit, (if a.Y > b.Y then a - b else b - a) * 0.5
			stations[ring + 1] = {
				c = c, n = n, d = (out - inn).Magnitude * 0.5, up = up,
				skin = Vector3.new(skinUnder(forehead, c - up, n), skinUnder(forehead, c, n), skinUnder(forehead, c + up, n)),
			}
		end
		shapes[if run[#run].X > 0 then 1 else 2] = { stations = stations, inner = run[#run - 1], outer = run[#run] }
	end
	return shapes
end

local function vertex(col: number, row: number): number
	return col * LINE + row + 1
end

-- Cross-section at 0 (nose end) .. 1 (temple end): centre, normal, half height, thickness, skin.
local function section(shape, u: number)
	local list = shape.stations
	local f = math.clamp(u, 0, 1) * (#list - 1)
	local i = math.min(math.floor(f), #list - 2)
	local a, b, t = list[i + 1], list[i + 2], f - i
	return a.c:Lerp(b.c, t), a.n:Lerp(b.n, t).Unit, a.up:Lerp(b.up, t), a.d + (b.d - a.d) * t, a.skin:Lerp(b.skin, t)
end

-- Data-space point over a vertex and its outward direction; value = what the cell holds.
local function surface(shape, col: number, row: number, value: number): (Vector3, Vector3)
	local ending = col < 1 or col > COLS
	local c, n, up, d, k = section(shape, (col - 0.5) / COLS)
	local s = math.clamp((row - (ROWS + 1) / 2) / (ROWS / 2), -1, 1)
	local skin = k.Y + s * (k.Z - k.X) * 0.5 + s * s * ((k.Z + k.X) * 0.5 - k.Y) -- a curve through the three heights
	if ending then
		return (if col < 1 then shape.inner else shape.outer) + up * s * 0.4 + n * (skin + SKIRT), n
	elseif row < 1 or row > ROWS then
		return c + up * s + n * (skin + SKIRT), n
	end
	return c + up * s + n * (if value == 0 then skin + SHAVED elseif value == 2 then skin + DRAWN else d * math.sqrt(1 - s * s)), n
end

-- Where each cell of one brow sits while it is whole: {{ p, n }}.
function Brows.rest(shape)
	local rest = table.create(BrowCut.SIDE)
	for i = 1, BrowCut.SIDE do
		local _, col, row = BrowCut.at(i)
		local p, n = surface(shape, col, row, 1)
		rest[i] = { p = p, n = n }
	end
	return rest
end

function Brows.new(view, shapes, color: Color3?)
	local self = setmetatable({
		view = view, brow = view.state.brow, shapes = shapes or Brows.measure(view.decoded),
		color = color or view.order.look.hair:Lerp(Color3.new(), 0.25), sides = {}, hairs = {}, nextHair = 1,
	}, Brows)
	local c = self.color
	self.mark, self.markMix = GUIDE, 0.6
	if c.R > 0.45 and c.R > 1.5 * c.G then
		self.mark, self.markMix = BRIGHT, 0.9
	end
	local ordered = false
	for _, s in view.order.services do
		ordered = ordered or s.kind == "brows"
	end
	for side = 1, 2 do
		local s = { bone = view.boneIndex[if side == 1 then "BrowR" else "BrowL"] or view.iHead, rest = Brows.rest(self.shapes[side]) }
		self.sides[side] = s
		self:_build(side, ordered)
	end
	return self
end

function Brows:_value(side: number, col: number, row: number): number
	return self.brow[BrowCut.cell(side, math.clamp(col, 1, COLS), math.clamp(row, 1, ROWS))]
end

-- Positions, normals and colours of one brow as it is now.
function Brows:_shape(side: number)
	local shape = self.shapes[side]
	local pos, nrm, col = table.create(COUNT), table.create(COUNT), table.create(COUNT)
	for c = 0, COLS + 1 do
		for r = 0, ROWS + 1 do
			local value = self:_value(side, c, r)
			local v = vertex(c, r)
			pos[v], nrm[v] = surface(shape, c, r, value)
			-- strands: neighbouring columns differ a little, brighter along the top
			local tint = self.color:Lerp(Color3.new(1, 1, 1), 0.07 + 0.07 * math.noise(c * 0.83 + side * 9, r * 0.37) + 0.02 * r)
			if value == 2 then
				tint = tint:Lerp(PENCIL, 0.45)
			end
			if value ~= 0 and self.guide and self.guide[BrowCut.cell(side, math.clamp(c, 1, COLS), math.clamp(r, 1, ROWS))] then
				tint = tint:Lerp(self.mark, self.markMix)
			end
			col[v] = tint
		end
	end
	local flat = nrm
	nrm = table.create(COUNT)
	for c = 0, COLS + 1 do
		for r = 0, ROWS + 1 do
			local along = pos[vertex(math.min(c + 1, COLS + 1), r)] - pos[vertex(math.max(c - 1, 0), r)]
			local across = pos[vertex(c, math.min(r + 1, ROWS + 1))] - pos[vertex(c, math.max(r - 1, 0))]
			local v = vertex(c, r)
			local n = along:Cross(across)
			nrm[v] = if n.Magnitude < 1e-7 then flat[v] elseif n:Dot(flat[v]) < 0 then -n.Unit else n.Unit
		end
	end
	return pos, nrm, col
end

local function centred(pos: { Vector3 }, center: Vector3): { Vector3 }
	local out = table.create(#pos)
	for i, p in pos do
		out[i] = p - center
	end
	return out
end

-- One brow as a MeshPart, editable or frozen; nil when the memory for it is not there. Yields.
function Brows:_mesh(side: number, live: boolean)
	local pos, nrm, col = self:_shape(side)
	local lo, hi = pos[1], pos[1]
	for _, p in pos do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local center = (lo + hi) * 0.5 -- the MeshPart is centred on the mesh bounds
	local shape = self.shapes[side]
	local faces = table.create(COLS * LINE * 2)
	local _, n, up = section(shape, 0.5)
	local flip = (shape.outer - shape.inner):Cross(up):Dot(n) < 0 -- the two brows run opposite ways: keep both facing out
	for c = 0, COLS do
		for r = 0, ROWS do
			local a, b, d, e = vertex(c, r), vertex(c + 1, r), vertex(c + 1, r + 1), vertex(c, r + 1)
			table.insert(faces, if flip then { a, d, b } else { a, b, d })
			table.insert(faces, if flip then { a, e, d } else { a, d, e })
		end
	end
	local ok, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not em then
		return nil
	end
	local vid, nid, cid, part, frozen
	local built, err = pcall(function()
		vid = em:BatchAdd(Enum.MeshAttribute.Vertex, centred(pos, center))
		nid = em:BatchAdd(Enum.MeshAttribute.Normal, nrm)
		cid = em:BatchAdd(Enum.MeshAttribute.Color, col, table.create(COUNT, 1))
		local function map(ids)
			local mapped = table.create(#faces)
			for i, f in faces do
				mapped[i] = { ids[f[1]], ids[f[2]], ids[f[3]] }
			end
			return mapped
		end
		local fid = em:BatchAdd(Enum.MeshAttribute.Face, map(vid))
		em:BatchSetFaceAttributes(fid, map(nid))
		em:BatchSetFaceAttributes(fid, map(cid))
		frozen = if live then nil else MeshBuilder.freeze(Content.fromObject(em))
		if not frozen then
			em = MeshBuilder.compact(em)
			assert(em, "no memory for the fixed-size copy")
		end
		part = AssetService:CreateMeshPartAsync(frozen or Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if em and (not built or frozen) then
		em:Destroy()
	end
	if not built then
		warn("[Brows] build failed:", err)
		return nil
	end
	part.Name = if side == 1 then "BrowR" else "BrowL"
	part.Color = Color3.new(1, 1, 1) -- vertex colours multiply it
	return { part = part, mesh = if frozen then nil else em, vid = vid, nid = nid, cid = cid, center = center }
end

local function still(part)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	return part
end

-- (Re)make one brow. Out of memory: a row of little blocks, one per column, that shrink as they are cut.
function Brows:_build(side: number, live: boolean)
	local s = self.sides[side]
	s.building = true
	local made = self:_mesh(side, live)
	s.building = false
	if self.dead then
		if made then
			made.part:Destroy()
			if made.mesh then
				made.mesh:Destroy()
			end
		end
		return
	end
	if s.made then
		s.made.part:Destroy()
	end
	s.made = made
	if made then
		still(made.part)
		self:_place(s)
		made.part.Parent = self.view.model
	else
		s.blocks = {}
		for col = 1, COLS do
			local p = still(Instance.new("Part"))
			p.Name, p.Color = "BrowHair", self.color
			p.Parent = self.view.model
			s.blocks[col] = p
		end
	end
	if live or not made then
		self:_refresh(side) -- it may have been cut again meanwhile
	end
end

-- Redraw one brow from the state.
function Brows:_refresh(side: number)
	local s = self.sides[side]
	if s.blocks then
		for col, p in s.blocks do
			local n, sum, drawn, cut = 0, 0, false, false
			for row = 1, ROWS do
				local value = self:_value(side, col, row)
				if value ~= 0 then
					n, sum, drawn = n + 1, sum + row, drawn or value == 2
					cut = cut or (value == 1 and self.guide ~= nil and self.guide[BrowCut.cell(side, col, row)] == true)
				end
			end
			local c, out, up, d = section(self.shapes[side], (col - 0.5) / COLS)
			local shape = self.shapes[side]
			p.Transparency = if n == 0 then 1 else 0
			p.Color = if cut then self.color:Lerp(self.mark, self.markMix) elseif drawn then self.color:Lerp(PENCIL, 0.45) else self.color
			p.Size = Vector3.new((shape.outer - shape.inner).Magnitude / COLS, math.max(0.02, up.Magnitude * 1.8 * n / ROWS), d * 1.5)
			local at = c + up * (if n > 0 then (sum / n - (ROWS + 1) / 2) / (ROWS / 2) else 0)
			s.offsets = s.offsets or {}
			s.offsets[col] = CFrame.fromMatrix(at, up:Cross(out).Unit, up.Unit)
		end
	elseif s.made and s.made.mesh then
		local pos, nrm, col = self:_shape(side)
		local m = s.made
		m.mesh:BatchSetValues(m.vid, centred(pos, m.center))
		m.mesh:BatchSetValues(m.nid, nrm)
		m.mesh:BatchSetValues(m.cid, col)
	elseif not s.building then
		task.spawn(self._build, self, side, true)
	end
end

function Brows:cellsAt(from: Vector3, to: Vector3, radius: number): { number }
	local out = {}
	for side, s in self.sides do
		local inv = self.view:_invOf(s.bone)
		local a, b = inv * from, inv * to
		local ab = b - a
		local len2 = math.max(ab:Dot(ab), 1e-9)
		for i, e in s.rest do
			local p = a + ab * math.clamp((e.p - a):Dot(ab) / len2, 0, 1) - e.p
			local over = p:Dot(e.n)
			if over > -REACH_IN and over < REACH_OUT and (p - e.n * over).Magnitude <= radius then
				table.insert(out, (side - 1) * BrowCut.SIDE + i)
			end
		end
	end
	return out
end

-- Cells the state just changed; was[cell] = what they held. Every client runs this, so partners see the hairs fall too.
function Brows:apply(cells: { number }, was: { [number]: number })
	local touched, fell = {}, 0
	for _, cell in cells do
		local before, now = was[cell], self.brow[cell]
		if before ~= now then
			local side = BrowCut.at(cell)
			touched[side] = true
			if before == 1 and now == 0 then
				fell += 1
				if fell % 2 == 1 and fell < 16 then -- every other one, or a wide pass reuses hairs that are still in the air
					self:_fall(side, self.sides[side].rest[(cell - 1) % BrowCut.SIDE + 1])
				end
			end
		end
	end
	for side in touched do
		self:_refresh(side)
	end
end

function Brows:_fall(side: number, from)
	local h = self.hairs[self.nextHair]
	if not h then
		h = { part = still(Instance.new("Part")) }
		h.part.Name, h.part.Color = "BrowHair", self.color
		h.part.Size = Vector3.new(0.024, 0.024, 0.11)
		h.part.Parent = self.view.model
		self.hairs[self.nextHair] = h
	end
	self.nextHair = self.nextHair % HAIRS + 1
	local world = self.view:_world(self.sides[side].bone)
	h.pos = world * (from.p + from.n * 0.03)
	h.vel = world:VectorToWorldSpace(from.n) * (0.6 + math.random()) + Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5)
	h.rot, h.spin, h.left = CFrame.Angles(math.random() * 6, math.random() * 6, 0), Vector3.new(math.random() * 8 - 4, math.random() * 8 - 4, 0), HAIR_LIFE
	h.part.Transparency = 0
end

function Brows:setGuide(slits)
	if slits == self.slits then
		return
	end
	self.slits = slits
	self.guide = if slits then BrowCut.target(slits) else nil
	for side, s in self.sides do
		if s.blocks or (s.made and s.made.mesh) then -- (frozen brows carry no tint)
			self:_refresh(side)
		end
	end
end

function Brows:_place(s)
	local world = self.view:_world(s.bone)
	if s.made then
		s.made.part.CFrame = world * CFrame.new(s.made.center)
	elseif s.blocks and s.offsets then
		local cfs = table.create(#s.blocks)
		for col, offset in s.offsets do
			cfs[col] = world * offset
		end
		Workspace:BulkMoveTo(s.blocks, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Brows:update(dt: number)
	for _, s in self.sides do
		self:_place(s)
	end
	for _, h in self.hairs do
		if h.left > 0 then
			h.left -= dt
			h.vel = h.vel * math.max(0, 1 - 1.5 * dt) - Vector3.new(0, 7 * dt, 0) -- light: they drift down
			h.pos += h.vel * dt
			h.rot *= CFrame.Angles(h.spin.X * dt, h.spin.Y * dt, 0)
			h.part.CFrame = CFrame.new(h.pos) * h.rot
			h.part.Transparency = if h.left <= 0 then 1 else math.clamp(1 - h.left * 3, 0, 1)
		end
	end
end

function Brows:destroy()
	self.dead = true
	for _, s in self.sides do
		if s.made and s.made.mesh then
			s.made.mesh:Destroy()
		end
	end
end

return Brows
