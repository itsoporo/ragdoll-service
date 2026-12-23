-- Hair: one sculpted cartoon silhouette per style (sheet: design/png/06_hair.png), smooth, with strand ridges, a highlight
-- band and tapered tips. A polar grid is wrapped round the crown whorl: columns run along the strands, rows from root to tip,
-- a few more rows hang free past the hairline and a dark underside closes the shape on the skin. Every grid point knows its
-- place in a short cut and in the full style; the lengths of the scalp cells under it pick between them, so a cut only moves
-- the touched points. One EditableMesh, rigid on the head bone. Private to CustomerView.
local AssetService = game:GetService("AssetService")
local Looks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Looks"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))

local Hair = {}
Hair.__index = Hair

local THICK = 0.46 -- studs of hair at length 1 in a plain cut
local KNEE = 0.65 -- lengths up to here look the same in every style (every haircut target is <= 0.65)
local CROWN = Vector3.new(0, 0.86, 0.5).Unit -- the whorl every strand starts from
local FRONT = CROWN:Cross(Vector3.xAxis).Unit -- grid angle 0; the nape is at pi
local SWIRL = 0.3 -- radians the strands turn per radian away from the whorl
local DOWN, ZERO, WHITE = -Vector3.yAxis, Vector3.zero, Color3.new(1, 1, 1)
local DEBRIS = 36
local LONG_TINT, SHORT_TINT = Color3.new(1, 0.25, 0.22), Color3.new(0.3, 0.55, 1)

local clamp, min, max, abs, floor, sqrt, sin, cos, pi = math.clamp, math.min, math.max, math.abs, math.floor, math.sqrt, math.sin, math.cos, math.pi

local function smooth(e0: number, e1: number, x: number): number
	local t = clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function scaled(c: Color3, k: number): Color3
	return Color3.new(min(c.R * k, 1), min(c.G * k, 1), min(c.B * k, 1))
end

-- The full styles. `e` = direction from the middle of the head (front is -Z, the customer's left is -X).
--   vol(e) = studs the hair stands off the scalp; close(e) = how much thinner it gets at the hairline (0..1);
--   hang(e) = studs it runs on past the hairline; away = how much the free ends leave the head; cols = strands per clump
--   (of 120); ridge = depth of the creases; coil = twisted clumps; blunt = 1 for a straight hem; sway = sideways sweep of
--   the free ends; drop = gravity on them
local function front(e: Vector3): number
	return smooth(0.1, 0.6, -e.Z)
end
local STYLES = {
	classic = {
		vol = function(e) return 0.32 + 0.16 * smooth(0.2, 0.9, e.Y) + 0.1 * front(e) * smooth(-0.6, 0.5, e.X) end,
		close = function(e) return 0.2 + 0.25 * front(e) end,
		hang = function(e) return 0.14 + 0.1 * front(e) * smooth(-0.3, 0.6, e.X) + 0.4 * smooth(0.1, 0.8, e.Z) end,
		cols = 8, ridge = 0.13, sway = 1.1, away = 0.1,
	},
	long = {
		vol = function(e) return 0.34 + 0.1 * smooth(0.2, 0.9, e.Y) - 0.2 * smooth(0.16, 0, abs(e.X)) * smooth(-0.3, 0.3, -e.Z) end, -- the parting
		close = function(e) return 0.55 * front(e) end,
		hang = function(e) return 0.06 + 1.1 * smooth(-0.7, -0.25, e.Z) end,
		cols = 10, ridge = 0.11, sway = 0, away = 0.05, drop = 0.4,
	},
	curly = {
		vol = function(e) return 0.5 + 0.14 * smooth(0, 0.8, e.Y) end,
		close = function(_) return 0.3 end,
		hang = function(e) return 0.24 + 0.16 * smooth(0.1, 0.8, e.Z) end,
		cols = 8.5, ridge = 0.2, coil = 0.12, sway = 0, away = 0.35, blunt = 0.6,
	},
	spiky = {
		vol = function(_) return 0.3 end,
		close = function(e) return 0.6 + 0.25 * front(e) end,
		hang = function(e) return 0.22 - 0.12 * front(e) + 0.24 * smooth(0, 0.8, e.Z) end,
		cols = 10, ridge = 0.05, sway = 0, away = 0.5, drop = -0.05, spikes = true,
	},
	horseshoe = {
		vol = function(e) return 0.36 + 0.16 * smooth(0.5, 0.95, abs(e.X)) end,
		close = function(_) return 0.35 end,
		hang = function(e) return 0.26 + 0.12 * smooth(0.5, 0.95, abs(e.X)) end,
		cols = 10, ridge = 0.1, sway = 0, away = 0.35, blunt = 0.4,
	},
	mullet = {
		vol = function(e) return 0.26 + 0.14 * smooth(0.3, 0.9, e.Y) end,
		close = function(e) return 0.6 * front(e) end,
		hang = function(e) return 0.12 + 1.15 * smooth(-0.05, 0.35, e.Z) end,
		cols = 8, ridge = 0.11, sway = 0.4, away = 0.1, drop = 0.4,
	},
	rattail = {
		vol = function(e) return 0.24 + 0.1 * smooth(0.3, 0.9, e.Y) end,
		close = function(_) return 0.5 end,
		hang = function(_) return 0.13 end,
		cols = 7, ridge = 0.09, sway = 0.6, away = 0.1, tail = 1.35,
	},
	quiff = {
		vol = function(e) return 0.24 + 0.74 * smooth(-0.15, 0.5, -e.Z) * smooth(0.2, 0.7, e.Y) end,
		close = function(e) return 0.4 + 0.42 * front(e) end,
		hang = function(e) return 0.13 - 0.06 * front(e) end,
		cols = 9, ridge = 0.13, sway = 0.2, away = 0.2,
	},
	bowl = {
		vol = function(e) return 0.38 + 0.06 * smooth(0.2, 0.9, e.Y) end,
		close = function(_) return 0.1 end,
		hang = function(e) return 0.22 + 0.2 * smooth(-0.6, 0.2, e.Z) end,
		cols = 6, ridge = 0.05, sway = 0, away = 0, blunt = 1,
	},
}
STYLES.crown = STYLES.classic

----------------------------------------------------------------------------------------------------
-- Where the grid lands on the scalp: the three cells round each point and their weights. The same for every customer (the
-- face morphs move the cells, not the triangles), so it is worked out once per grid size.
local grids = {}

local function axis(a: number, th: number): Vector3
	return CROWN * cos(a) + (FRONT * cos(th) + Vector3.xAxis * sin(th)) * sin(a)
end

-- head = undeformed HeadData, A columns x rows 0..R
local function gridOf(head, scalp: { number }, A: number, R: number)
	local key = A * 1000 + R
	if grids[key] then
		return grids[key]
	end
	local P = head.positions
	local lo, hi, cellOf = Vector3.one * math.huge, -Vector3.one * math.huge, {}
	for cell, v in scalp do
		cellOf[v] = cell
		lo, hi = lo:Min(P[v]), hi:Max(P[v])
	end
	local c = Vector3.new(0, hi.Y - (hi.X - lo.X) * 0.5, (lo.Z + hi.Z) * 0.5)
	-- scalp triangles, binned by direction from the centre
	local bins = {}
	local function bin(x, y, z)
		return x * 400 + y * 20 + z
	end
	for _, t in head.tris do
		local a, b, d = cellOf[t[1]], cellOf[t[2]], cellOf[t[3]]
		if a and b and d then
			local va, vb, vd = P[t[1]] - c, P[t[2]] - c, P[t[3]] - c
			local tri = { a, b, d, vb:Cross(vd), vd:Cross(va), va:Cross(vb) }
			local l, h = va.Unit:Min(vb.Unit):Min(vd.Unit), va.Unit:Max(vb.Unit):Max(vd.Unit)
			for x = floor(l.X * 4 - 0.02), floor(h.X * 4 + 0.02) do
				for y = floor(l.Y * 4 - 0.02), floor(h.Y * 4 + 0.02) do
					for z = floor(l.Z * 4 - 0.02), floor(h.Z * 4 + 0.02) do
						local k = bin(x, y, z)
						bins[k] = bins[k] or {}
						table.insert(bins[k], tri)
					end
				end
			end
		end
	end
	local function hit(e: Vector3)
		for _, tri in bins[bin(floor(e.X * 4), floor(e.Y * 4), floor(e.Z * 4))] or {} do
			local x, y, z = tri[4]:Dot(e), tri[5]:Dot(e), tri[6]:Dot(e)
			local s = x + y + z
			if abs(s) > 1e-9 and min(x / s, y / s, z / s) > -1e-3 and (tri[4] + tri[5] + tri[6]):Dot(e) * s > 0 then
				return tri, x / s, y / s, z / s
			end
		end
		return nil
	end
	-- the hairline: how far each strand runs before it leaves the scalp, evened out over its neighbours
	local reach = table.create(A)
	for j = 1, A do
		local a, miss = 0, 0
		while miss < 3 and a < 2.8 do
			a += 0.04
			local th = (j - 1) / A * 2 * pi + SWIRL * a
			miss = if hit(axis(a, th)) then 0 else miss + 1
		end
		reach[j] = a - miss * 0.04
		if j % 8 == 0 then
			Quality.yieldSlice()
		end
	end
	local even = table.create(A)
	local span = floor(A / 40 + 0.5)
	for j = 1, A do
		local sum = 0
		for k = -span, span do
			sum += reach[(j - 1 + k) % A + 1]
		end
		even[j] = min(sum / (2 * span + 1), reach[j] + 0.04)
	end
	local g = { A = A, R = R, reach = even, cells = {}, w = {}, e = {}, a = {}, vertsOf = {}, rep = {} }
	local best = {}
	for i = 0, R do
		for j = 1, A do
			local v = i * A + j
			local a = max(0.002, even[j] * i / R)
			local th = (j - 1) / A * 2 * pi
			local e = axis(a, th + SWIRL * a)
			local tri, x, y, z = hit(e)
			local back = a
			while not tri and back > 0.05 do
				back -= 0.03
				tri, x, y, z = hit(axis(back, th + SWIRL * back))
			end
			if not tri then
				return nil
			end
			g.cells[v], g.w[v] = { tri[1], tri[2], tri[3] }, { x, y, z }
			g.e[v], g.a[v] = e, a
			for k = 1, 3 do
				local cell, w = tri[k], g.w[v][k]
				if w > 0.01 then
					g.vertsOf[cell] = g.vertsOf[cell] or {}
					table.insert(g.vertsOf[cell], v)
					if w > (best[cell] or 0) then
						best[cell], g.rep[cell] = w, v
					end
				end
			end
		end
		Quality.yieldSlice()
	end
	grids[key] = g
	return g
end

----------------------------------------------------------------------------------------------------

function Hair.new(decoded, state, look, rng: Random, hatted: boolean?)
	local P, N, scalp = decoded.positions, decoded.normals, state.scalp
	local n = #scalp
	if n == 0 then
		return nil
	end
	local size = Quality.get("hairGrid")
	local A, R, H = size[1], size[2], size[3]
	local g = gridOf(decoded.base or decoded, scalp, A, R)
	if not g then
		return nil
	end
	local looks = decoded.looks
	local style, dye = STYLES[looks and looks.hair] or STYLES.classic, looks and looks.tips
	local rows = R + H + 2 -- 0..R on the scalp, H hanging, one back on the skin
	local count = A * rows
	local self = setmetatable({
		state = state, color = look.hair, skin = look.skin, n = n, grid = g, A = A, R = R, rows = rows,
		p = {}, nrm = {}, -- per cell
		base = {}, out = {}, tap = {}, knee = {}, full = {}, tone = {}, tint = {}, pos = {}, len = {}, -- per grid point
		debris = {}, debrisNext = 1, headCF = CFrame.identity,
	}, Hair)

	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for cell, v in scalp do
		self.p[cell], self.nrm[cell] = P[v], (N[v] or Vector3.yAxis).Unit
		lo, hi = lo:Min(P[v]), hi:Max(P[v])
	end
	-- head ellipsoid that keeps hanging hair outside the skull
	local radius = Vector3.new((hi.X - lo.X) * 0.5, (hi.X - lo.X) * 0.5, (hi.Z - lo.Z) * 0.5)
	local c = Vector3.new(0, hi.Y - radius.X, (lo.Z + hi.Z) * 0.5)

	-- clumps: runs of neighbouring strands, each with its own width, lift and length. x = -1..1 across the clump.
	local clump, x = table.create(A), table.create(A)
	local clumps = {}
	local tailAt = R * A
	do
		local j = 1
		local want = max(3, style.cols * A / 120)
		while j <= A do
			local w = clamp(floor(want * rng:NextNumber(0.75, 1.3) + 0.5), 3, A - j + 1)
			if A - j + 1 - w < max(3, want * 0.6) then
				w = A - j + 1
			end
			local k = { first = j, mid = j + floor(w / 2), raise = rng:NextNumber(-1, 1), len = rng:NextNumber(0.8, 1.15), phase = rng:NextNumber(), tail = false }
			table.insert(clumps, k)
			for i = 0, w - 1 do
				clump[j + i], x[j + i] = k, if w > 1 then (i + 0.5) / w * 2 - 1 else 0
			end
			j += w
		end
		if style.tail then
			local k = { mid = 1, raise = 1, len = 1, phase = 0, tail = true }
			for i = 1, A do
				local e = g.e[tailAt + i]
				if e.Z > 0.3 and abs(e.X) < 0.24 then
					clump[i], x[i] = k, e.X / 0.24
					k.mid = if abs(e.X) < abs(g.e[tailAt + k.mid].X) or g.e[tailAt + k.mid].Z < 0.3 then i else k.mid
				end
			end
		end
	end

	-- spikes: rows of big points round the whorl, each on a grid point so its tip is sharp
	local spikes = {}
	if style.spikes then
		for row, r in { { 0, 1 }, { 0.72, 6 }, { 1.3, 9 }, { 1.85, 9 } } do
			for i = 1, r[2] do
				local th = (i + row % 2 * 0.5 + rng:NextNumber(-0.12, 0.12)) / r[2] * 2 * pi
				local j = floor(th / (2 * pi) * A) % A + 1
				local row0 = floor(r[1] / g.reach[j] * R + 0.5)
				if row0 < R * 0.8 then -- the free ends make the points along the hairline
					local v = row0 * A + j
					local e = g.e[v]
					table.insert(spikes, { v = v, e = e, r = 0.46 * rng:NextNumber(0.9, 1.12), h = (0.55 + 0.2 * e.Y) * rng:NextNumber(0.85, 1.15),
						dir = (e + Vector3.new(0, 0.25, 0.3)).Unit })
				end
			end
		end
	end

	-- a ringlet: the clump winds round itself on its way down
	local function twist(s: number, across: number, k): number
		return sin((s * 3.2 + across * 0.3 + k.phase) * 2 * pi)
	end

	-- the rows on the scalp
	local base, out, full = self.base, self.out, self.full
	local color, vol, close = self.color, style.vol, style.close
	local flat = table.create(A * (R + 1), 1) -- 0 where a hat sits
	for i = 0, R do
		Quality.yieldSlice()
		for j = 1, A do
			local v = i * A + j
			local cs, w, e, a = g.cells[v], g.w[v], g.e[v], g.a[v]
			local p, nv = ZERO, ZERO
			for k = 1, 3 do
				p += self.p[cs[k]] * w[k]
				nv += self.nrm[cs[k]] * w[k]
			end
			-- rounded between the cells (Phong tessellation): flat facets show through short hair
			local q = ZERO
			for k = 1, 3 do
				local nk = self.nrm[cs[k]]
				q += (p - nk * (p - self.p[cs[k]]):Dot(nk)) * w[k]
			end
			p = p:Lerp(q, 0.7)
			local o = (nv.Unit + e * 1.5).Unit
			base[v], out[v] = p, o
			local s, k = i / R, clump[j]
			local m = smooth(0.08, 0.6, a) -- no creases at the whorl, where the strands meet
			local dome = 1 - abs(x[j]) ^ 2.4
			self.tap[v] = THICK * min(1, (1 - s) * g.reach[j] / 0.16) - 0.05 * m * (1 - dome)
			local lift = vol(e) * (1 - close(e) * s ^ 4) + m * (style.ridge * (dome - 1) + style.ridge * 0.35 * k.raise)
			local groove = m * (1 - dome)
			if style.coil then
				local turn = twist(s, x[j], k)
				lift += m * style.coil * turn * dome
				groove = m * clamp(0.8 * (1 - dome) + 0.45 - 0.45 * turn, 0, 1)
			end
			if hatted then
				flat[v] = 1 - smooth(-0.05, 0.15, e.Y)
				lift = lift * flat[v] + 0.05 * (1 - flat[v])
			end
			full[v] = p + o * lift
			self.tone[v] = 1 - 0.16 * groove
			-- the pale band rings the head at one height, its edge broken by the clumps
			local band = (e.Y - 0.63 - 0.05 * k.raise + 0.05 * abs(x[j])) / 0.085
			local shine = math.exp(-band * band) * (1 - groove) * m
			self.tint[v] = scaled(color, (1.05 - 0.4 * groove) * (0.9 + 0.12 * k.raise * m + 0.1 * s)):Lerp(WHITE, 0.45 * shine)
		end
	end
	for _, sp in spikes do
		sp.at = full[sp.v]
	end
	if #spikes > 0 then
		for v = 1, A * (R + 1) do
			local t, sp = 0, nil
			for _, q in spikes do
				local near = 1 - math.acos(clamp(q.e:Dot(g.e[v]), -1, 1)) / q.r
				if near > t then
					t, sp = near, q
				end
			end
			if sp then
				local side = sp.at - full[v]
				full[v] += sp.dir * sp.h * t ^ 1.2 + (side - sp.dir * side:Dot(sp.dir)) * 0.35 * t
				self.tint[v] = scaled(self.tint[v], 0.78 + 0.36 * t)
				if dye then
					self.tint[v] = self.tint[v]:Lerp(dye, smooth(0.45, 0.75, t))
				end
			end
		end
	end
	Quality.yieldSlice()

	-- the rows past the hairline: each strand runs on, falls, stays outside the head, and gathers into the tip of its clump
	local function wide(q: Vector3): Vector3 -- in ellipsoid radii; below the ears the head counts as a column
		local e = (q - c) / radius
		return if e.Y < 0 then Vector3.new(e.X, 0, e.Z) else e
	end
	local path = {}
	for j = 1, A do
		local v = R * A + j
		local e, k = g.e[v], clump[j]
		local reach = style.hang(e)
		if k.tail then
			reach = style.tail
		end
		if hatted then
			reach *= flat[v]
		end
		local along = (full[v] - full[v - A]).Unit -- on in the same line, so no crease shows where the scalp ends
		local side = out[v]:Cross(along).Unit
		local d = (along + (out[v] - along) * style.away + side * style.sway * (if e.Z < 0 then 1 else 0.3)).Unit
		local q, keep = full[v], wide(full[v]).Magnitude
		local step = reach * k.len * (1 - (if k.tail then 0 else 0.55 * (1 - (style.blunt or 0) * 0.8)) * abs(x[j]) ^ 1.5) / H -- longest in the middle of the clump: a point
		local line = { reach = reach }
		for u = 1, H do
			d = (d + DOWN * ((style.drop or 0.18) * (if k.tail then 2 else 1))).Unit
			q += d * step
			local at = wide(q)
			local need = keep - 0.05 * u / H + max(0, 1.75 - q.Y) * 0.45 -- over the shoulders
			if at.Magnitude < need then
				q += at.Unit * (need - at.Magnitude) * radius
			end
			line[u] = q
		end
		path[j] = line
	end
	for j = 1, A do
		local k = clump[j]
		local mid, root = path[k.mid], R * A + j
		local dome = 1 - abs(x[j]) ^ 2.4
		for u = 1, H + 1 do
			local v = (R + u) * A + j
			local f = u / H
			g.cells[v], g.w[v] = g.cells[root], g.w[root]
			base[v], out[v], self.tap[v] = base[root], out[root], 0
			self.tone[v] = self.tone[root]
			if u > H then
				full[v] = base[root] - out[root] * 0.02 -- the underside ends on the skin
				self.tint[v] = scaled(color, 0.4)
				continue
			end
			local gather = f ^ 2 * 0.5 * (1 - (style.blunt or 0))
			local q = path[j][u]:Lerp(mid[u], gather)
			if k.tail then -- a braid
				local knot = 0.5 + 0.5 * cos(f * 3 * 2 * pi)
				q = path[j][u]:Lerp(mid[u], clamp(0.2 + 0.5 * knot + 0.6 * f ^ 3, 0, 1)) + out[root] * dome * (0.2 - 0.12 * knot) * (1 - f ^ 3)
			end
			if style.coil then
				q += out[root] * style.coil * (twist(1 + 0.25 * f, x[j], k) * (1 - f) - twist(1, x[j], k)) * dome
			end
			full[v] = q
			local col = scaled(self.tint[root], if k.tail then 1.1 - 0.35 * (0.5 + 0.5 * cos(f * 3 * 2 * pi)) else 1 + 0.08 * f)
			self.tint[v] = if dye and path[j].reach > 0.3 then col:Lerp(dye, smooth(0.35, 0.7, f)) else col
		end
	end
	for v = 1, count do
		self.knee[v] = base[v] + out[v] * (KNEE * self.tap[v] + 0.004)
	end
	Quality.yieldSlice()

	-- mesh data
	local positions, colors, alphas = self.pos, table.create(count), table.create(count, 1)
	for v = 1, count do
		positions[v] = self:_point(v)
	end
	local normals = table.create(count)
	lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for v = 1, count do
		normals[v], colors[v] = self:_normal(v), self:_color(v)
		lo, hi = lo:Min(positions[v]), hi:Max(positions[v])
	end
	self.center = (lo + hi) * 0.5 -- the MeshPart is centred on the mesh bounds
	local centred = table.create(count)
	for v, p in positions do
		centred[v] = p - self.center
	end
	local faces = table.create(A * (rows - 1) * 2)
	for i = 0, rows - 2 do
		for j = 1, A do
			local a, b = i * A + j, i * A + j % A + 1
			if i > 0 then -- the first row is one point
				table.insert(faces, { a, b, a + A })
			end
			table.insert(faces, { b, b + A, a + A })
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
			local mapped = table.create(#faces)
			for i, f in faces do
				mapped[i] = { ids[f[1]], ids[f[2]], ids[f[3]] }
			end
			return mapped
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
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic -- no texture (Fabric's weave read as dirt)
	return self
end

-- Hair length at a grid point, blended from the three cells round it.
function Hair:_length(v: number, of: { number }?): number
	local cs, w, hair = self.grid.cells[v], self.grid.w[v], of or self.state.hair
	return (hair[cs[1]] or 0) * w[1] + (hair[cs[2]] or 0) * w[2] + (hair[cs[3]] or 0) * w[3]
end

function Hair:_point(v: number): Vector3
	local len = self:_length(v)
	if len < 0.03 then
		return self.base[v] - self.out[v] * 0.03 -- shaved or bald: tucked under the skin (stubble is painted by Skin)
	elseif len <= KNEE then
		return self.base[v] + self.out[v] * (len * self.tap[v] + 0.004)
	end
	return self.knee[v]:Lerp(self.full[v], (len - KNEE) / (1 - KNEE))
end

function Hair:_color(v: number): Color3
	local len = self:_length(v)
	local c = scaled(self.skin:Lerp(self.color, 0.55 + 0.45 * clamp(len / 0.35, 0, 1)), self.tone[v]) -- short hair lets the skin through: fades read
	c = c:Lerp(self.tint[v], smooth(KNEE - 0.2, 0.85, len))
	if self.guide then
		local d = len - self:_length(v, self.guide)
		c = if d > 0.12 then c:Lerp(LONG_TINT, 0.6) elseif d < -0.12 then c:Lerp(SHORT_TINT, 0.6) else c
	end
	return c
end

function Hair:_normal(v: number): Vector3
	local pos, A = self.pos, self.A
	local i, j = floor((v - 1) / A), (v - 1) % A
	if i == 0 then
		return self.out[v]
	end
	local down = pos[min(i + 1, self.rows - 1) * A + j + 1] - pos[v - A]
	local along = pos[i * A + (j + 1) % A + 1] - pos[i * A + (j - 1) % A + 1]
	local m = along:Cross(down)
	return if m.Magnitude > 1e-7 then m.Unit else self.out[v]
end

-- How far the hair stands off the scalp at a cell (studs), at its current or a given length.
function Hair:depth(cell: number, len: number?): number
	local v = self.grid.rep[cell]
	if not v then
		return 0
	end
	local l = len or self.state.hair[cell] or 0
	if l < 0.03 then
		return 0
	elseif l <= KNEE then
		return max(0, l * self.tap[v])
	end
	local short, long = max(0, KNEE * self.tap[v]), clamp((self.full[v] - self.base[v]):Dot(self.out[v]), 0, 0.6)
	return short + (long - short) * (l - KNEE) / (1 - KNEE)
end

local function segD2(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = clamp((p - a):Dot(ab) / max(ab:Dot(ab), 1e-9), 0, 1)
	local d = p - (a + ab * t)
	return d:Dot(d)
end

-- Cells whose hair (scalp to surface, and on the hairline down to the hanging tip) passes within radius of a data-space point.
function Hair:cellsNear(p: Vector3, radius: number): { number }
	local found, r2 = {}, radius * radius
	local rep, pos, A = self.grid.rep, self.pos, self.A
	local lastRow, tip = self.R * A, (self.rows - 2 - self.R) * A
	for cell = 1, self.n do
		local v = rep[cell]
		local top = if v then pos[v] else self.p[cell]
		if segD2(p, self.p[cell], top) <= r2 or (v and v > lastRow - A and segD2(p, top, pos[(v - 1) % A + 1 + lastRow + tip]) <= r2) then
			table.insert(found, cell)
		end
	end
	return found
end

-- Redraw the touched cells from state.hair; `old` = {[cell]=previousLength} spawns clippings.
function Hair:refresh(cells: { number }, old: { [number]: number }?)
	local grid, pos, A, spawned = self.grid, self.pos, self.A, 0
	local lastRow, count = self.R * A, #self.pos
	local dirty, near = {}, {}
	for _, cell in cells do
		for _, v in grid.vertsOf[cell] or {} do
			for u = v, if v > lastRow then count else v, A do -- the hanging rows follow the hairline
				dirty[u] = true
			end
		end
		local was, len = old and old[cell], self.state.hair[cell] or 0
		if was and was - len > 0.03 and spawned < 10 then
			spawned += 1
			self:_spawnClipping(self.p[cell] + self.nrm[cell] * self:depth(cell, was), (was - len) * 0.5)
		end
	end
	local vi, vp, ci, cc, ni, nn = {}, {}, {}, {}, {}, {}
	for v in dirty do
		pos[v] = self:_point(v)
		table.insert(vi, self.vid[v])
		table.insert(vp, pos[v] - self.center)
		table.insert(ci, self.cid[v])
		table.insert(cc, self:_color(v))
		local j = (v - 1) % A
		near[v], near[v - j + (j + 1) % A], near[v - j + (j - 1) % A] = true, true, true
		near[v - A], near[v + A] = true, true
	end
	for v in near do
		if v > 0 and v <= count then
			table.insert(ni, self.nid[v])
			table.insert(nn, self:_normal(v))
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
