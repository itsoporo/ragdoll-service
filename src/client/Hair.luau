-- Hair: locks you can cut one by one (sheets: design/png/06_hair.png for the silhouettes, 07_strands.png for the strands).
-- Two layers in one EditableMesh, rigid on the head bone:
--   undercoat = a polar grid wrapped round the crown whorl, a dark coat that fills the gaps and carries stubble and fades;
--   strands   = tapered locks in four tiers round the whorl, laid along the style's surface.
-- A strand belongs to the scalp cells round its root and is as long as they say, so scoring, sync and covers only know cells.
-- Private to CustomerView.
local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Looks = require(Shared:WaitForChild("Looks"))
local Orders = require(Shared:WaitForChild("Orders"))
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
local TUFT = 0.55 -- studs of strand left at length KNEE (less at the hairline)
local FRINGE = -0.35 -- hair whose hairline faces further forward than this hangs over the face: a hand can hold it back
local FOLD = 0.3 -- studs behind the hairline where held hair turns up
local SIGHT = 0.37 -- how steeply the stylist looks down at a brow (Shared.Orbit, the camera as far back as it goes)
local RAISE = 0.15 -- studs of forehead a fringe leaves over the brows: room to raise them
local BARE = 0.02 -- ... but it always reaches the hairline
local HOLD_WAIT = 1 / 30 -- seconds between mesh edits while it swings
local PRESS = 0.75 -- studs round a hand holding the head where the hair lies flat
local GONE = 0.4 -- strands on shorter cells are gone: only the undercoat is left (nearer to 0.3 they were thin as wire)
local UNDER = 0.08 -- studs the undercoat lies below the style's surface
local TIERS = { 0.87, 0.6, 0.33, 0.08 } -- where the strands root: share of the way from the whorl to the hairline
local FALL = 6 -- steps of a strand past the hairline
local RINGS = 1.35 -- how much closer together a strand's rings are at its tip (1 = evenly spread)
local DEBRIS = 36
local LONG_TINT, SHORT_TINT, LONG_ON_RED = Color3.new(1, 0.25, 0.22), Color3.new(0.3, 0.55, 1), Color3.new(1, 0.85, 0.1)
-- The glow: what is too long swings from deep red to coral and back (on any hair colour), in brightness too, so it reads without red vision.
local GLOW_DIM, GLOW_LIT = Color3.fromRGB(215, 10, 10), Color3.fromRGB(255, 150, 125) -- stays red at both ends: the lesson says "the red hair"
local GLOW_MIX = 0.8 -- a little of its own shading stays
local GLOW_BEAT = 1.5 -- seconds a pulse
local GLOW_WAIT = { high = 1 / 30, mid = 1 / 10 } -- seconds between colour edits: each one redraws the whole mesh. Low stands still, as with reduced motion (no memory of its own: a phone had none left for a second mesh)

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
--   hang(e) = studs it runs on past the hairline; away = how much the free ends leave the head; sway = sideways sweep of
--   the free ends; drop = gravity on them; tail = studs of braid at the nape
--   strands: n = in the widest tier, wide = half width in studs, even = where the shortest tips end (share of the way to the
--   hem), lift = studs the tips stand up, taper = low for points and high for blunt ends, coil = ringlets
local function front(e: Vector3): number
	return smooth(0.1, 0.6, -e.Z)
end
local STYLES = {
	classic = {
		vol = function(e) return 0.32 + 0.16 * smooth(0.2, 0.9, e.Y) + 0.1 * front(e) * smooth(-0.6, 0.5, e.X) end,
		close = function(e) return 0.2 + 0.25 * front(e) end,
		hang = function(e) return 0.14 + 0.1 * front(e) * smooth(-0.3, 0.6, e.X) + 0.4 * smooth(0.1, 0.8, e.Z) end,
		sway = 1.1, away = 0.1,
		n = 15, wide = 0.33, even = 0.74, lift = 0.06, taper = 2.6,
	},
	long = {
		vol = function(e) return 0.34 + 0.1 * smooth(0.2, 0.9, e.Y) - 0.2 * smooth(0.16, 0, abs(e.X)) * smooth(-0.3, 0.3, -e.Z) end, -- the parting
		close = function(e) return 0.55 * front(e) end,
		hang = function(e) return 0.06 + 1.1 * smooth(-0.7, -0.25, e.Z) end,
		sway = 0, away = 0.05, drop = 0.4,
		n = 14, wide = 0.35, even = 0.8, lift = 0.02, taper = 3,
	},
	curly = {
		vol = function(e) return 0.5 + 0.14 * smooth(0, 0.8, e.Y) end,
		close = function(e) return 0.3 + 0.25 * front(e) end,
		hang = function(e) return 0.24 + 0.16 * smooth(0.1, 0.8, e.Z) end,
		sway = 0, away = 0.2,
		n = 17, wide = 0.31, even = 0.7, lift = 0.12, taper = 3.5, coil = 0.07,
	},
	spiky = {
		vol = function(_) return 0.3 end,
		close = function(e) return 0.6 + 0.25 * front(e) end,
		hang = function(e) return 0.22 - 0.12 * front(e) + 0.24 * smooth(0, 0.8, e.Z) end,
		sway = 0, away = 0.5, drop = -0.05,
		n = 11, wide = 0.4, even = 0.5, lift = 0.5, taper = 1.5,
	},
	horseshoe = {
		vol = function(e) return 0.36 + 0.16 * smooth(0.5, 0.95, abs(e.X)) end,
		close = function(_) return 0.35 end,
		hang = function(e) return 0.26 + 0.12 * smooth(0.5, 0.95, abs(e.X)) end,
		sway = 0, away = 0.35,
		n = 13, wide = 0.34, even = 0.7, lift = 0.12, taper = 3,
	},
	mullet = {
		vol = function(e) return 0.26 + 0.14 * smooth(0.3, 0.9, e.Y) end,
		close = function(e) return 0.6 * front(e) end,
		hang = function(e) return 0.12 + 1.15 * smooth(-0.05, 0.35, e.Z) end,
		sway = 0.4, away = 0.1, drop = 0.4,
		n = 14, wide = 0.34, even = 0.72, lift = 0.04, taper = 2.8,
	},
	rattail = {
		vol = function(e) return 0.24 + 0.1 * smooth(0.3, 0.9, e.Y) end,
		close = function(_) return 0.5 end,
		hang = function(_) return 0.13 end,
		sway = 0.6, away = 0.1, tail = 1.35,
		n = 15, wide = 0.32, even = 0.8, lift = 0.03, taper = 3,
	},
	quiff = {
		vol = function(e) return 0.24 + 0.74 * smooth(-0.15, 0.5, -e.Z) * smooth(0.2, 0.7, e.Y) end,
		close = function(e) return 0.4 + 0.42 * front(e) end,
		hang = function(e) return 0.13 - 0.06 * front(e) end,
		sway = 0.2, away = 0.2,
		n = 14, wide = 0.34, even = 0.78, lift = 0.08, taper = 2.6,
	},
	bowl = {
		vol = function(e) return 0.38 + 0.06 * smooth(0.2, 0.9, e.Y) end,
		close = function(e) return 0.1 + 0.3 * front(e) end,
		hang = function(e) return 0.22 + 0.2 * smooth(-0.6, 0.2, e.Z) end,
		sway = 0, away = 0,
		n = 17, wide = 0.3, even = 0.97, lift = 0, taper = 9,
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
	local g = { A = A, R = R, reach = even, cells = {}, w = {}, e = {}, a = {}, vertsOf = {}, rep = {}, beside = {} }
	local best = {}
	for i = 0, R do
		for j = 1, A do
			local v = i * A + j
			local a = even[j] * i / R -- (the first row is one point: a hole there, however small, showed skin)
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
	for cell, v in scalp do -- cells between the points of a coarse grid: the nearest point glows for them too (_wants)
		if not g.vertsOf[cell] then
			local e, near, most = (P[v] - c).Unit, 1, -2
			for u, at in g.e do
				local d = at:Dot(e)
				if d > most then
					near, most = u, d
				end
			end
			g.vertsOf[cell] = { near }
			g.beside[near] = g.beside[near] or {}
			table.insert(g.beside[near], cell)
		end
	end
	grids[key] = g
	return g
end

----------------------------------------------------------------------------------------------------
-- The lock that falls off: one frozen mesh shared by every piece (they batch into one draw call). Unit size, along -Z.
local template: MeshPart? = nil
local asked = false
local function lockTemplate()
	if asked then
		return
	end
	asked = true
	local ok, em = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not em then
		return -- plain parts fall instead
	end
	local made, err = pcall(function()
		local ids, S, M = {}, 5, 4
		for k = 0, S do
			local t = k / S
			local w = 0.5 * max(0.02, 1 - t ^ 3) ^ 0.75
			for m = 0, M do
				local x = m / M * 2 - 1
				local v = em:AddVertex(Vector3.new(x * w, 0.5 * (1 - x * x) * (w * 2) - 0.6 * (2 * t - 1) ^ 2, 0.5 - t))
				ids[k * (M + 1) + m] = { v, em:AddNormal(Vector3.new(x, 1, 0).Unit) }
			end
		end
		for k = 0, S - 1 do
			for m = 0, M - 1 do
				local a = k * (M + 1) + m
				for _, f in { { a, a + 1, a + M + 1 }, { a + 1, a + M + 2, a + M + 1 } } do
					local id = em:AddTriangle(ids[f[1]][1], ids[f[2]][1], ids[f[3]][1])
					em:SetFaceNormals(id, { ids[f[1]][2], ids[f[2]][2], ids[f[3]][2] })
				end
			end
		end
		local part = AssetService:CreateMeshPartAsync(assert(MeshBuilder.freeze(Content.fromObject(em)), "freeze failed"), { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.DoubleSided = true
		template = part
	end)
	if not made then
		warn("[Hair] no lock mesh:", err)
	end
	em:Destroy()
end

-- Triangles of the grid and the strands, as vertex indices.
local function facesOf(self): { { number } }
	local A, rows, S, M = self.A, self.rows, self.S, self.M
	local faces = table.create(A * (rows * 2 - 3) + #self.strands * (S * 2 - 1) * (M - 1))
	for i = 0, rows - 2 do
		for j = 1, A do
			local a, b = i * A + j, i * A + j % A + 1
			if i > 0 then -- the first row is one point
				table.insert(faces, { a, b, a + A })
			end
			table.insert(faces, { b, b + A, a + A })
		end
	end
	for _, st in self.strands do
		for k = 0, S - 1 do
			for m = 1, M - 1 do
				local a = st.at + k * M + m
				table.insert(faces, { a, a + 1, a + M })
				if k < S - 1 then -- the last ring is one point
					table.insert(faces, { a + 1, a + M + 1, a + M })
				end
			end
		end
	end
	return faces
end

local function mapFaces(faces: { { number } }, ids: { number }): { { number } }
	local mapped = table.create(#faces)
	for i, f in faces do
		mapped[i] = { ids[f[1]], ids[f[2]], ids[f[3]] }
	end
	return mapped
end

local function dress(part: MeshPart)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.DoubleSided = true -- strands are open on the side of the head
end

-- "Too long" is red, except on hair that is nearly that red already: yellow there.
function Hair.longTint(hair: Color3): Color3
	local function far(c: Color3): number
		return Vector3.new(c.R - hair.R, c.G - hair.G, c.B - hair.B).Magnitude
	end
	return if far(LONG_TINT) < 0.6 and far(LONG_ON_RED) > far(LONG_TINT) then LONG_ON_RED else LONG_TINT
end

-- near = it is on the chair the player is at: as many strands as one mesh holds.
function Hair.new(decoded, state, look, rng: Random, near: boolean?)
	local P, N, scalp = decoded.positions, decoded.normals, state.scalp
	local n = #scalp
	if n == 0 then
		return nil
	end
	local size = not near and Quality.get("hairFar") or Quality.get("hairGrid")
	local A, R, H, S, M, dense = size[1], size[2], size[3], size[4], size[5], size[6]
	local g = gridOf(decoded.base or decoded, scalp, A, R)
	if not g then
		return nil
	end
	local looks = decoded.looks
	local style, dye = STYLES[looks and looks.hair] or STYLES.classic, looks and looks.tips
	local rows = R + H + 2 -- 0..R on the scalp, H hanging, one back on the skin
	local self = setmetatable({
		state = state, color = look.hair, long = Hair.longTint(look.hair), skin = look.skin, dye = dye, style = style, n = n, grid = g, A = A, R = R, rows = rows, beside = floor(A / 28), S = S, M = M,
		ring = {}, arch = {}, -- how far down its strand each ring lies (0..1, closer together at the tip); {across, up} per point of a ring
		p = {}, nrm = {}, -- per cell
		base = {}, out = {}, tap = {}, knee = {}, full = {}, coat = {}, tone = {}, pos = {}, -- per grid point (pos: strands follow)
		hem = {}, -- where the free ends hang to, per column
		strands = {}, touches = {}, -- touches[cell] = the strands it can change
		swing = { hz = 2.9, w = 0, v = 0 }, front = {}, fringed = {}, held = false, holdAt = 0, -- held back by a hand (hold): springs 0..1, the undercoat's and one a strand
		debris = {}, debrisNext = 1, headCF = CFrame.identity, over = {}, needs = {}, lit = {}, beatAt = 0, glow = { ids = {}, own = {}, now = {}, stale = true }, -- by colour id, what is too long: its own colour, the guards it needs (_wants), and (those that glow) its colour again
	}, Hair)

	for k = 0, S do
		self.ring[k] = 1 - (1 - k / S) ^ RINGS
	end
	for m = 1, M do
		local x = -cos((m - 1) / (M - 1) * pi) * 0.5 + (m - 1) / (M - 1) - 0.5 -- halfway to even angles, so the rounded edges get the points
		self.arch[m] = { x, sqrt(max(0, 1 - x * x)) * 0.5 + (1 - x * x) * 0.5 }
	end

	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for cell, v in scalp do
		self.p[cell], self.nrm[cell] = P[v], (N[v] or Vector3.yAxis).Unit
		lo, hi = lo:Min(P[v]), hi:Max(P[v])
	end
	-- head ellipsoid that keeps hanging hair outside the skull
	local radius = Vector3.new((hi.X - lo.X) * 0.5, (hi.X - lo.X) * 0.5, (hi.Z - lo.Z) * 0.5)
	local c = Vector3.new(0, hi.Y - radius.X, (lo.Z + hi.Z) * 0.5)

	self.middle = c

	-- creases: uneven runs of columns, so clipped hair still shows which way it grows
	local crease = table.create(A)
	do
		local j = 1
		while j <= A do
			local w = min(rng:NextInteger(floor(A / 18), floor(A / 11)), A - j + 1)
			for i = 0, w - 1 do
				crease[j + i] = abs((i + 0.5) / w * 2 - 1) ^ 2.4
			end
			j += w
		end
	end

	-- the rows on the scalp
	local base, out, full = self.base, self.out, self.full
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
			local s = i / R
			local groove = smooth(0.08, 0.6, a) * crease[j] -- none at the whorl, where the columns meet
			self.tap[v] = THICK * min(1, (1 - s) * g.reach[j] / 0.3) - 0.05 * groove
			self.tone[v] = 1 - 0.16 * groove
			local lift = style.vol(e) * (1 - style.close(e) * s ^ 4)
			full[v] = p + o * lift
			self.coat[v] = p + o * max(lift - UNDER, 0.02)
		end
	end
	Quality.yieldSlice()

	-- the way a strand goes on past the hairline: it runs on, falls and stays outside the head
	local function wide(q: Vector3): Vector3 -- in ellipsoid radii; below the ears the head counts as a column
		local e = (q - c) / radius
		return if e.Y < 0 then Vector3.new(e.X, 0, e.Z) else e
	end
	local function fall(j: number, steps: number, reach: number, drop: number): { Vector3 }
		local v = R * A + j
		local along = (full[v] - full[v - A]).Unit -- on in the same line, so no crease shows where the scalp ends
		local side = out[v]:Cross(along).Unit
		local d = (along + (out[v] - along) * style.away + side * style.sway * (if g.e[v].Z < 0 then 1 else 0.3)).Unit
		local q, keep = full[v], wide(full[v]).Magnitude
		local tuck = max(0, 1 - 2 * style.away) * 0.85 -- the ends lie against the head, so a fringe has no thick underside
		local line = table.create(steps)
		for u = 1, steps do
			d = (d + (DOWN * drop - out[v] * 0.3 * tuck) * FALL / steps).Unit
			q += d * reach / steps
			local at = wide(q)
			local need = keep + (min(keep, 1.09) - keep) * tuck * u / steps + max(0, 1.75 - q.Y) * 0.45 -- over the shoulders
			if at.Magnitude < need then
				q += at.Unit * (need - at.Magnitude) * radius
			end
			line[u] = q
		end
		return line
	end
	local brow, temple = nil, 0 -- the highest point of the brows, and how far they reach to the sides
	for v, tag in decoded.tags do
		if tag == "brow" then
			local p = decoded.positions[v]
			brow, temple = if brow and brow.Y > p.Y then brow else p, max(temple, abs(p.X))
		end
	end
	local function hang(j: number): number
		local v = R * A + j
		local e, q = g.e[v], full[v]
		local reach = style.hang(e) + 0.3 * front(e) * min(1, 2 * max(0, 1 - 2 * style.away)) -- a fringe comes down over the hairline
		if brow and q.Z < c.Z then -- but stops above the brows as the stylist sees them, whatever the haircut and the head
			local room = max(BARE, q.Y - brow.Y - RAISE - (style.coil or 0) - SIGHT * max(0, brow.Z - q.Z))
			reach = min(reach, room + smooth(temple + 0.25, temple + 0.5, abs(q.X)))
		end
		return reach
	end
	for j = 1, A do
		local root = R * A + j
		local line = fall(j, FALL, hang(j), style.drop or 0.18)
		self.hem[j] = line[FALL]
		for u = 1, H + 1 do
			local v = root + u * A
			g.cells[v], g.w[v] = g.cells[root], g.w[root]
			base[v], out[v], self.tap[v], self.tone[v] = base[root], out[root], 0, self.tone[root]
			-- the undercoat stops short of the tips, in points; its underside ends on the skin
			local f = max(u / H * FALL * (0.8 - 0.45 * crease[j]), 0.01)
			local a, b = line[floor(f)] or full[root], line[math.ceil(f)]
			local q = if u > H then base[root] - out[root] * 0.02 else a:Lerp(b, f % 1) - out[root] * UNDER
			full[v], self.coat[v] = q, q
		end
	end
	local grown = A * rows
	for j = 1, A do
		if g.e[R * A + j].Z < FRINGE then
			for v = (R + 1) * A + j, grown, A do
				self.front[v] = true
			end
		end
	end
	do -- where a hand gathers the fringe: over the middle of the forehead, up on the hair and back from the hairline
		local function middle(i: number): number -- the point of a row over the nose (the columns swirl)
			local best = i * A + 1
			for v = i * A + 1, (i + 1) * A do
				best = if full[v].Z < c.Z and abs(full[v].X) < abs(full[best].X) then v else best
			end
			return best
		end
		local v = middle(floor(R * 0.62 + 0.5))
		local o = (out[v] * Vector3.new(0, 1, 1)).Unit
		local hem = middle(R + 2)
		self.knot = { at = full[v] * Vector3.new(0, 1, 1) + o * 0.24, out = o, back = (CROWN - o * o:Dot(CROWN)).Unit, hem = full[hem] * Vector3.new(0, 1, 1) }
	end
	for v = 1, grown do
		self.knee[v] = base[v] + out[v] * (KNEE * self.tap[v] + 0.004)
	end
	Quality.yieldSlice()

	-- the strands
	local function strand(j: number, row0: number, tier: number, tail: number?)
		local st = {
			tier = tier, j = j, cells = {}, root = g.e[min(R, row0 + 1) * A + j], tail = tail ~= nil,
			tone = rng:NextNumber(0.88, 1.1), raise = rng:NextNumber(-0.015, 0.015), wide = (if tail then 0.17 else style.wide / dense ^ 0.6) * rng:NextNumber(0.88, 1.14), phase = rng:NextNumber(),
			full = {}, knee = {}, out = {}, arc = {}, over = {}, line = {}, len = 0, run = 0, wants = 0,
			samples = table.create(2 * S),
		}
		local arc = 0
		local function add(q: Vector3, kn: Vector3, o: Vector3, v: number?)
			local k = #st.full
			arc += if k > 0 then (q - st.full[k]).Magnitude else 0
			table.insert(st.full, q)
			table.insert(st.knee, kn)
			table.insert(st.out, o)
			table.insert(st.arc, arc)
			table.insert(st.over, v or 0)
		end
		for i = row0, R do
			local v = i * A + j
			add(full[v], self.knee[v], out[v], v)
		end
		st.tuft = min(TUFT, arc) -- cropped hair ends at the hairline
		local root = R * A + j
		for _, q in fall(j, FALL * 2, tail or hang(j), (if tail then 2 else 1) * (style.drop or 0.18)) do
			local at = wide(q)
			add(q, q + self.knee[root] - full[root], (out[root] + Vector3.new(at.X, 0, at.Z).Unit * 2).Unit)
		end
		if self.front[root + A] and not tail then
			st.fold, st.w, st.v, st.hz = max(0.08, st.arc[R - row0 + 1] - FOLD), 0, 0, 2.9 * (0.85 + #self.strands * 0.618 % 1 * 0.3)
			table.insert(self.fringed, st)
		end
		st.L = max(st.tuft + 0.05, arc * (if tail then 1 else rng:NextNumber(if tier == 0 then 0.92 else style.even, 1)))
		table.insert(self.strands, st)
	end
	for t, share in TIERS do
		local count = floor(dense * (if share < 0.2 then 7 else max(5, style.n * sin(share * 1.5) ^ 0.8 * (if t == 1 then 1.35 else 1))) + 0.5)
		for i = 1, count do
			local th = (i + (t % 2) * 0.5 + rng:NextNumber(-0.2, 0.2)) / count
			local up = if dense > 2 and i % 2 == 0 then 0.13 else 0 -- so many: every other one roots between two tiers, or cropped hair is combed in rows
			strand(floor(th * A) % A + 1, max(0, floor((share - 0.07 - up) * R + 0.5)), t - 1) -- (the last tier starts on the whorl itself)
		end
	end
	if style.tail then
		strand(floor(A / 2) + 1, floor(R * 0.85), 1, style.tail)
	end
	for cell = 1, n do
		local v = g.rep[cell]
		local best, near = -2, nil
		local e = if v then g.e[v] else (self.p[cell] - c).Unit
		for _, st in self.strands do
			local d = st.root:Dot(e)
			if d > best and not st.tail then
				best, near = d, st
			end
		end
		table.insert(near.cells, cell)
	end
	for _, st in self.strands do
		if #st.cells == 0 then
			st.cells[1] = g.cells[min(R, floor((TIERS[st.tier + 1]) * R)) * A + st.j][1]
		end
		local seen = {}
		local function touch(cell)
			if not seen[cell] then
				seen[cell] = true
				self.touches[cell] = self.touches[cell] or {}
				table.insert(self.touches[cell], st)
			end
		end
		for _, cell in st.cells do
			touch(cell)
		end
		for _, v in st.over do
			for _, cell in if v > 0 then g.cells[v] else {} do
				touch(cell)
			end
		end
	end
	Quality.yieldSlice()

	-- mesh data: the grid, then S + 1 rings of M points per strand
	local count = grown + #self.strands * (S + 1) * M
	local positions, normals, colors, alphas = self.pos, table.create(count), table.create(count), table.create(count, 1)
	for v = 1, grown do
		positions[v] = self:_point(v)
	end
	for v = 1, grown do
		normals[v], colors[v] = self:_normal(v), self:_color(v)
	end
	for i, st in self.strands do
		st.at = grown + (i - 1) * (S + 1) * M
		self:_draw(st, positions, normals, colors)
		if i % 8 == 0 then
			Quality.yieldSlice()
		end
	end
	lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in positions do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	self.center = (lo + hi) * 0.5 -- the MeshPart is centred on the mesh bounds
	local centred = table.create(count)
	for v, p in positions do
		centred[v] = p - self.center
	end
	local faces = facesOf(self)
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
		local fid = em:BatchAdd(Enum.MeshAttribute.Face, mapFaces(faces, self.vid))
		em:BatchSetFaceAttributes(fid, mapFaces(faces, self.nid))
		em:BatchSetFaceAttributes(fid, mapFaces(faces, self.cid))
		em = MeshBuilder.compact(em)
		self.mesh = em
		assert(em, "no memory for the fixed-size copy")
		self.part = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok then
		warn("[Hair] build failed:", err)
		if em then
			em:Destroy()
		end
		return nil
	end
	local part = self.part
	part.Name = "Hair"
	dress(part)
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic -- no texture (Fabric's weave read as dirt)
	lockTemplate()
	return self
end

-- The levels these cells still have to be cut to, one bit each. Cell by cell, as Orders.guardProgress counts them: blended with the
-- hair beside it, a narrow patch glowed nowhere while the ticket still waited for it. w = weights (a corner that hardly counts is left out).
function Hair:_wants(cells: { number }, w: { number }?): number
	local bits, guide = 0, self.guide
	for i, cell in if guide then cells else {} do
		if (not w or w[i] > 0.01) and Orders.lengthOff(self.state.hair[cell] or 0, self.low[cell] or 1, self.high[cell] or 1) == 1 then
			bits = bit32.bor(bits, bit32.lshift(1, Orders.nearestGuard(guide[cell])))
		end
	end
	return bits
end

function Hair:_wantsAt(v: number): number -- of an undercoat point
	local g = self.grid
	local bits, more = self:_wants(g.cells[v], g.w[v]), g.beside[v]
	return if more then bit32.bor(bits, self:_wants(more)) else bits
end

-- Keeps the colour `c` of a point that needs these levels (_wants), if it is one to light. Returns what to draw it in now.
function Hair:_mark(id, c: Color3, needs: number): Color3
	local long = needs ~= 0
	local lit = long and (not self.pick or bit32.btest(needs, bit32.lshift(1, self.pick)))
	self.over[id], self.needs[id], self.lit[id] = if long then c else nil, if long then needs else nil, if lit then c else nil
	self.glow.stale = true
	return if lit and self.glowTo then c:Lerp(self.glowTo, GLOW_MIX) else c -- (in the plain one it flashed until the next beat)
end

-- The level on the scissors (nil = none): only its patches glow, in its colour.
function Hair:setPick(guard: number?, color: Color3?)
	if guard == self.pick then
		return
	end
	self.pick, self.pickColor, self.beatAt = guard, color, 0
	self.glowTo, self.glow.stale = nil, true -- (all of it is written again)
	local ids, colors = {}, {}
	for id, c in self.over do -- (lengths and goals stay: only which of them glow)
		local lit = not guard or bit32.btest(self.needs[id], bit32.lshift(1, guard))
		if self.lit[id] and not lit then
			table.insert(ids, id)
			table.insert(colors, c)
		end
		self.lit[id] = if lit then c else nil
	end
	if #ids > 0 then
		self.mesh:BatchSetValues(ids, colors)
	end
end

-- Hair length at a grid point, blended from the three cells round it.
function Hair:_length(v: number, of: { number }?): number
	local cs, w, hair = self.grid.cells[v], self.grid.w[v], of or self.state.hair
	return (hair[cs[1]] or 0) * w[1] + (hair[cs[2]] or 0) * w[2] + (hair[cs[3]] or 0) * w[3]
end

-- Shorter than the guide allows here?
function Hair:_short(v: number): boolean
	return Orders.lengthOff(self:_length(v), self:_length(v, self.low)) < 0
end

-- A hand holds the head there (data space, nil = gone): the hair under it is squashed flat and stands up round the edge.
-- Sprayed hair goes slightly darker with a soft sheen until it dries (client/Tools: scissors take more off meanwhile).
function Hair:damp(on: boolean)
	if on ~= (self.wet or false) then
		self.wet = on
		self.part.Color = if on then Color3.new(0.76, 0.78, 0.84) else Color3.new(1, 1, 1)
		self.part.Reflectance = if on then 0.04 else 0
	end
end

function Hair:press(p: Vector3?)
	local was = self.pressed
	if p == was then
		return
	end
	self.pressed = p
	local cells = if p then self:cellsNear(p, PRESS) else {}
	if was then
		table.move(self:cellsNear(was, PRESS), 1, self.n, #cells + 1, cells)
	end
	self:refresh(cells)
end

-- A hat goes on at this height, or comes off (nil): all the hair above its brim lies flat (client/VipWear).
function Hair:tuck(y: number?)
	if y ~= self.under then
		self.under = y
		local all = table.create(#self.state.scalp)
		for cell in self.state.scalp do
			all[cell] = cell
		end
		self:refresh(all)
	end
end

-- How flat the hair is squashed at a point, 0..1.
function Hair:_flat(p: Vector3): number
	if self.under and p.Y > self.under - 0.3 then
		return 0.97 * smooth(self.under - 0.3, self.under - 0.05, p.Y)
	end
	return if self.pressed then 0.85 * smooth(PRESS, PRESS * 0.45, (p - self.pressed).Magnitude) else 0
end

function Hair:_point(v: number): Vector3
	local p = self:_stand(v)
	local flat = self:_flat(p)
	return if flat > 0 then p:Lerp(self.base[v] + self.out[v] * 0.03, flat) else p
end

function Hair:_stand(v: number): Vector3
	local len = self:_length(v)
	local root = self.R * self.A
	if v > root + self.A then -- the coat hangs down only where the hair beside it does too: a few missed cells made a red ribbon
		local j = (v - 1) % self.A
		for k = -self.beside, self.beside do
			len = min(len, self:_length(root + (j + k) % self.A + 1))
		end
	end
	if len < 0.03 then
		return self.base[v] - self.out[v] * 0.03 -- shaved or bald: tucked under the skin (stubble is painted by Skin)
	elseif len <= KNEE then
		return self.base[v] + self.out[v] * (len * self.tap[v] + 0.004)
	end
	local p = self.knee[v]:Lerp(self.coat[v], (len - KNEE) / (1 - KNEE))
	if self.front[v] and self.swing.w ~= 0 and v <= self.A * (self.rows - 1) then -- held back: the hanging rows go up to the hairline
		return p:Lerp(self:_stand(root + (v - 1) % self.A + 1), min(abs(self.swing.w), 1))
	end
	return p
end

function Hair:_color(v: number): Color3
	local len = self:_length(v)
	local c = scaled(self.skin:Lerp(self.color, 0.55 + 0.45 * clamp(len / 0.35, 0, 1)), self.tone[v]) -- short hair lets the skin through: fades read
	c = c:Lerp(scaled(self.color, if v > self.A * (self.rows - 1) then 0.45 else 0.76), smooth(KNEE - 0.15, KNEE + 0.1, len)) -- shade under the strands
	if self.guide then
		c = if self:_wantsAt(v) ~= 0 then c:Lerp(self.long, 0.6) elseif self:_short(v) then c:Lerp(SHORT_TINT, 0.6) else c
	end
	if len < KNEE - 0.15 then
		-- cropped right beside long hair: the coat climbs a wall there, and blending both colours up it was a smear.
		-- Its foot takes the shade under the long hair, so the step reads as a shadow.
		local j, step = (v - 1) % self.A, 0
		for _, u in { v - self.A, v + self.A, v - j + (j + 1) % self.A, v - j + (j - 1) % self.A } do
			if u > 0 and u <= self.A * self.rows then
				step = max(step, self:_length(u) - len)
			end
		end
		c = c:Lerp(scaled(self.color, 0.8), smooth(0.12, 0.3, step))
	end
	return c
end

function Hair:_normal(v: number): Vector3
	local pos, A = self.pos, self.A -- (undercoat only)
	local i, j = floor((v - 1) / A), (v - 1) % A
	if i == 0 then
		return self.out[v]
	end
	local down = pos[min(i + 1, self.rows - 1) * A + j + 1] - pos[v - A]
	local along = pos[i * A + (j + 1) % A + 1] - pos[i * A + (j - 1) % A + 1]
	local m = along:Cross(down)
	-- (leaning outwards: the wall between clipped and long hair turned its back on every light and went black)
	return if m.Magnitude > 1e-7 then (m.Unit + self.out[v] * 0.5).Unit else self.out[v]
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

-- How long a strand is drawn (studs), from the cells it belongs to and the ones it lies over.
function Hair:_run(st): (number, number)
	local hair, sum, low = self.state.hair, 0, 1
	for _, cell in st.cells do
		sum += hair[cell] or 0
		low = min(low, hair[cell] or 0)
	end
	local len = sum / #st.cells
	-- mown at the root, half mown (a pale chip on the shaved skin) or rooted on a bald patch
	if len < GONE or (low < 0.15 and len < KNEE) or self:_length(st.over[2]) < 0.15 then
		return 0, len
	end
	local run = if len <= KNEE then st.tuft * len / KNEE else st.tuft + (st.L - st.tuft) * (len - KNEE) / (1 - KNEE)
	for i, v in st.over do -- scissors under a hanging strand take it off there
		if st.arc[i] >= run then
			break
		elseif v > 0 and st.arc[i] > 0.12 and self:_length(v) < 0.5 then
			return if st.arc[i] < 0.25 then 0 else st.arc[i], len -- (a shorter stub is a thorn, not hair)
		end
	end
	return if run < 0.12 then 0 else run, len -- (nothing but edges sticking out of the coat)
end

-- The point `s` studs down a strand: surface when cropped, surface when full, outward.
local function along(st, s: number, from: number): (Vector3, Vector3, Vector3, number)
	local arc, i = st.arc, from
	while i < #arc - 1 and arc[i + 1] < s do
		i += 1
	end
	local f = clamp((s - arc[i]) / max(arc[i + 1] - arc[i], 1e-4), 0, 1)
	return st.knee[i]:Lerp(st.knee[i + 1], f), st.full[i]:Lerp(st.full[i + 1], f), st.out[i]:Lerp(st.out[i + 1], f).Unit, i
end

-- A point of the fringe `u` studs past the fold, on its way (st.w) from p on the face up to the hand and back over it. The
-- way along the strand stays the same, so a blade that closes on held hair still cuts the length it closes on.
function Hair:_lifted(st, u: number, p: Vector3, o: Vector3): (Vector3, Vector3)
	local knot, w = self.knot, abs(st.w) -- (coming down it bounces off the forehead, not into it)
	local _, from, out, i = along(st, st.fold, 1)
	local on = (st.full[i + 1] - st.full[i]).Unit
	local to = knot.at + Vector3.xAxis * from.X * 0.24 + knot.out * (st.raise * 3 + 0.03 * st.tier)
	local far = (to - from).Magnitude
	local t = min(u / (far * 1.15), 1)
	local a, b = (on * 0.5 + out).Unit * far * 0.75, knot.back * far * 0.8 -- it turns up, then lies back
	local q = from * (2 * t ^ 3 - 3 * t ^ 2 + 1) + a * (t ^ 3 - 2 * t ^ 2 + t) + to * (3 * t ^ 2 - 2 * t ^ 3) + b * (t ^ 3 - t ^ 2)
	local past = max(0, u - far * 1.15)
	q += knot.back * past - knot.out * 0.35 * past * past
	return p:Lerp(q, w) + o * sin(pi * min(w, 1)) * min(u, 0.5), o:Lerp((q - self.middle).Unit, min(w, 1)).Unit
end

-- Writes a strand's points: a low arch, wide at a third and closing to a tip (a blunter one the more was cut off).
function Hair:_draw(st, P: { Vector3 }, N: { Vector3 }, C: { Color3 })
	local S, M, style = self.S, self.M, self.style
	local run, len = self:_run(st)
	st.run, st.len = run, len
	local grow = if run > 0 then smooth(0.3, 0.5, len) else 0
	local lie = clamp((len - KNEE) / 0.15, 0, 1)
	local blunt = style.taper + 5 * (1 - run / st.L)
	local stand = 0.03 + 0.022 * st.tier * lie + st.raise * lie
	local coil = if len > KNEE then style.coil else nil
	local tint
	st.wants = self:_wants(st.cells)
	if self.guide then
		local want = 0
		for _, cell in st.cells do
			want += self.low[cell] or 0
		end
		tint = if st.wants ~= 0 then self.long elseif Orders.lengthOff(len, want / #st.cells) < 0 then SHORT_TINT else nil
	end
	local mids, outs, from = {}, {}, 1
	local sink = if st.tier == #TIERS - 1 then 0 else -0.06 -- roots tuck under the lock above; at the whorl there is none
	for k = 0, S do
		local t = self.ring[k]
		local kn, fu, o, i = along(st, run * t, from)
		from = i
		local f = run * t / st.L
		local p = kn:Lerp(fu, lie) + o * (sink + (stand - sink) * smooth(0, 0.3, t) - 0.09 * (1 - lie) * smooth(0.45, 1, t) + -- short tips melt into the coat
			style.lift * f * f * lie)
		if (self.pressed or self.under) and run > 0 then
			p = p:Lerp(kn - o * 0.12, self:_flat(p)) -- (kn stands a crop's length off the scalp)
		end
		if st.fold and st.w ~= 0 and run * t > st.fold then
			p, o = self:_lifted(st, run * t - st.fold, p, o)
		end
		mids[k], outs[k] = p, o
	end
	local across = st.wide * grow * (if len > KNEE then 1 else 0.85) * min(1, run / st.wide * 0.6) -- (a stub wider than long was a bow tie)
	local rounded = if style.taper < 2 then 0.75 else 0.55 -- how round the tip closes
	for k = 0, S do
		local t = self.ring[k]
		local f = run * t / st.L
		local o = outs[k]
		local dir = mids[min(k + 1, S)] - mids[max(k - 1, 0)]
		local side = dir:Cross(o)
		side = if side.Magnitude > 1e-5 then side.Unit else Vector3.xAxis
		local p = mids[k]
		local w = across * (0.62 + 0.38 * sin(pi * min(1, t * 1.4) ^ 0.8)) * max(0, 1 - t ^ blunt) ^ rounded
		if coil then
			local turn = (f * 1.6 + st.phase) * 2 * pi
			p += side * sin(turn) * coil * smooth(0, 0.3, f)
			w *= 0.85 + 0.15 * cos(turn)
		elseif st.tail then -- a braid
			w *= 0.75 + 0.45 * abs(cos(f * 3 * pi))
		end
		if self.under and p.Y > self.under - 0.16 then
			p = Vector3.new(p.X, self.under - 0.16, p.Z) -- under a hat: nothing climbs over the brim
		end
		if grow <= 0 then
			p = st.knee[1] - st.out[1] * 0.35 -- gone: folded up inside the head
		end
		st.line[k] = p
		-- The ray visits every midpoint and endpoint each frame a cutting tool is held.
		-- They change only when this strand is redrawn.
		if k > 0 and len > KNEE + 0.02 then
			st.samples[2 * k - 1] = st.line[k - 1]:Lerp(p, 0.5)
			st.samples[2 * k] = p
		end
		local band = ((p - self.middle).Unit.Y - 0.63 - st.raise * 3) / 0.1
		local shine = 0.4 * math.exp(-band * band) * smooth(0, 0.25, t) * lie
		local c = scaled(self.color, st.tone * (0.78 + 0.3 * smooth(0, 0.6, t)))
		if self.dye then
			c = c:Lerp(self.dye, smooth(0.5, 0.72, f))
		end
		local arch = (if style.coil then 0.7 else 0.46) * w * (0.55 + 0.45 * lie)
		local tip = if dir.Magnitude > 1e-5 then dir.Unit * 0.8 * smooth(0.75, 1, t) else ZERO -- the end is rounded too
		for m, a in self.arch do
			local x, up = a[1], a[2]
			local v = st.at + k * M + m
			P[v] = p + side * x * w + o * (arch * up - (x * w) ^ 2 * 0.4 - x ^ 4 * stand * 0.7)
			N[v] = (o * (0.3 + 0.7 * up) + side * x * 0.95 + tip).Unit
			local col = scaled(c, 1 - 0.26 * x * x):Lerp(WHITE, shine * up)
			C[v] = if tint then col:Lerp(tint, 0.6) else col
		end
	end
	st.mid, st.far = st.line[S // 2], 0 -- a ball round it: most rays miss it (hit)
	for _, q in st.line do
		st.far = max(st.far, (q - st.mid).Magnitude + st.wide)
	end
end

-- Cells whose hair (scalp to surface, and on the hairline down to the hanging tip) passes within radius of a data-space point.
function Hair:cellsNear(p: Vector3, radius: number): { number }
	local found, r2 = {}, radius * radius
	local rep, A = self.grid.rep, self.A
	local lastRow = self.R * A
	for cell = 1, self.n do
		local v, len = rep[cell], self.state.hair[cell] or 0
		local top = self.p[cell] + self.nrm[cell] * self:depth(cell)
		if segD2(p, self.p[cell], top) <= r2 or (v and v > lastRow - A and len > KNEE and not (self.held and self.front[lastRow + A + (v - 1) % A + 1])
			and segD2(p, top, top:Lerp(self.hem[(v - 1) % A + 1], (len - KNEE) / (1 - KNEE))) <= r2) then
			table.insert(found, cell)
		end
	end
	return found
end

-- The strand a data-space ray meets first: its point, the way out of the hair there, and its first cell; nil = none.
function Hair:hit(origin: Vector3, dir: Vector3): (Vector3?, Vector3?, number?)
	local best, at, out, cell = math.huge, nil, nil, nil
	for _, st in self.strands do
		if st.len > KNEE + 0.02 and (origin + dir * (st.mid - origin):Dot(dir) - st.mid).Magnitude < st.far then
			for k, q in st.samples do
				local t = (q - origin):Dot(dir)
				if t > 0 and t < best and (origin + dir * t - q).Magnitude < st.wide * 0.7 then
					best, at, out, cell = t, q, st.out[min(#st.out, k // 2 + 1)], st.cells[1]
				end
			end
		end
	end
	return at, out, cell
end

-- What the scissors do with the blades closed at p: every strand between them ends there, and hair that is already short
-- loses `trim` (nil = all of it: a trimmer). least = the length nothing goes below, or one for each cell.
-- Returns {[new length] = cells}, in steps of 0.05: every length is a message of its own.
function Hair:snip(p: Vector3, radius: number, trim: number?, least: number | { number }): { [number]: { number } }
	local groups, hair, done = {}, self.state.hair, {}
	local function cut(cell: number, len: number)
		len = max(floor((if type(least) == "table" then least[cell] else least) * 20 + 0.5), floor(len * 20 + 1e-6)) / 20
		if not done[cell] and (hair[cell] or 0) > len + 0.005 then
			done[cell] = true
			groups[len] = groups[len] or {}
			table.insert(groups[len], cell)
		end
	end
	for _, st in self.strands do
		if trim and st.len > KNEE + 0.01 then
			local best, s = radius * radius, nil
			for k = 1, self.S do
				local a, b = st.line[k - 1], st.line[k]
				local t = clamp((p - a):Dot(b - a) / max((b - a):Dot(b - a), 1e-9), 0, 1)
				local d = p - a:Lerp(b, t)
				if d:Dot(d) < best then
					best, s = d:Dot(d), (self.ring[k - 1] + (self.ring[k] - self.ring[k - 1]) * t) * st.run
				end
			end
			if s then
				local len = KNEE + (1 - KNEE) * clamp((s - st.tuft) / (st.L - st.tuft), 0, 1)
				for _, cell in st.cells do
					cut(cell, len)
				end
			end
		end
	end
	local missed = next(groups) == nil -- the blades are down at the roots, between the strands
	for _, cell in self:cellsNear(p, radius) do
		local len = hair[cell] or 0
		if not trim or len <= KNEE + 0.01 then
			cut(cell, len - (trim or 1))
		elseif missed then
			cut(cell, KNEE)
		end
	end
	return groups
end

-- Redraw the touched cells from state.hair; `old` = {[cell]=previousLength}: what came off falls.
function Hair:refresh(cells: { number }, old: { [number]: number }?)
	local grid, A, spawned = self.grid, self.A, 0
	local lastRow, count = self.R * A, self.rows * A
	local dirty, strands = {}, {}
	for _, cell in cells do
		for _, v in grid.vertsOf[cell] or {} do
			dirty[v] = true
			if v > lastRow and v <= lastRow + A then -- the hanging rows follow the hairline
				for k = -self.beside, self.beside do
					for u = lastRow + (v - 1 + k) % A + 1 + A, count, A do
						dirty[u] = true
					end
				end
			end
		end
		for _, st in self.touches[cell] or {} do
			strands[st] = true
		end
		local was, len = old and old[cell], self.state.hair[cell] or 0
		if was and was <= KNEE + 0.01 and was - len > 0.03 and spawned < 5 then
			spawned += 1
			local out = self.nrm[cell]
			self:_drop(self.p[cell] + out * self:depth(cell, was), out, out, clamp((was - len) * 0.6, 0.1, 0.3), 0.05)
		end
	end
	self:_redraw(dirty, strands, old ~= nil, spawned)
end

-- dirty = undercoat points, strands = sets of what changed; falling = what got shorter drops (spawned = locks that already do).
function Hair:_redraw(dirty, strands, falling: boolean, spawned: number)
	local pos, A, count, near = self.pos, self.A, self.rows * self.A, {}
	local vi, vp, ci, cc, ni, nn = {}, {}, {}, {}, {}, {}
	for v in dirty do
		pos[v] = self:_point(v)
		table.insert(vi, self.vid[v])
		table.insert(vp, pos[v] - self.center)
		local j = (v - 1) % A
		near[v], near[v - j + (j + 1) % A], near[v - j + (j - 1) % A] = true, true, true
		near[v - A], near[v + A] = true, true
	end
	for v in near do
		if v > 0 and v <= count then
			table.insert(ni, self.nid[v])
			table.insert(nn, self:_normal(v))
			table.insert(ci, self.cid[v])
			table.insert(cc, self:_mark(self.cid[v], self:_color(v), self:_wantsAt(v))) -- (depends on the neighbours too)
		end
	end
	local N, C = {}, {}
	for st in strands do
		local was, line = st.run, table.clone(st.line)
		self:_draw(st, pos, N, C)
		if falling and was - st.run > 0.06 and spawned < 12 then -- the lock that came off, where it hung
			spawned += 1
			local a = line[floor((1 - (1 - st.run / was) ^ (1 / RINGS)) * self.S)]
			local b = line[self.S]
			self:_drop(a:Lerp(b, 0.5), (b - a), st.out[#st.out], was - st.run, st.wide)
		end
		for v = st.at + 1, st.at + (self.S + 1) * self.M do
			table.insert(vi, self.vid[v])
			table.insert(vp, pos[v] - self.center)
			table.insert(ci, self.cid[v])
			table.insert(cc, self:_mark(self.cid[v], C[v], st.wants))
			table.insert(ni, self.nid[v])
			table.insert(nn, N[v])
		end
	end
	if #vi > 0 then
		self.mesh:BatchSetValues(vi, vp)
		self.mesh:BatchSetValues(ni, nn)
		self.mesh:BatchSetValues(ci, cc)
	end
end

-- The fringe, if there is any to hold back: where a hand gathers it (the middle of the fist), the way out of the head there, and
-- where it takes hold of it. Data space. nil = cut away or it never reached past the hairline.
function Hair:fringe(): (Vector3?, Vector3?, Vector3?)
	for _, st in self.fringed do
		if st.run > st.fold + FOLD + 0.12 then
			return self.knot.at, self.knot.out, self.knot.hem
		end
	end
	return nil
end

-- A hand holds the fringe up and back, or not: call it when that changes (or every frame). Only looks: lengths do not change.
function Hair:hold(on: boolean)
	if on ~= self.held then
		self.held, self.swinging = on, true
	end
end

function Hair:_swing(dt: number)
	local to, still = if self.held then 1 else 0, true
	local zeta = if self.held then 0.5 else 0.22 -- flops back looser than it goes up
	for i = 0, #self.fringed do
		local s = self.fringed[i] or self.swing
		local k = 2 * pi * s.hz
		for _ = 1, math.ceil(dt * 60) do
			local h = dt / math.ceil(dt * 60)
			s.v += ((to - s.w) * k * k - s.v * 2 * zeta * k) * h
			s.w += s.v * h
		end
		still = still and abs(s.w - to) < 0.01 and abs(s.v) < 0.1
	end
	local now = os.clock()
	if still then
		for i = 0, #self.fringed do
			local s = self.fringed[i] or self.swing
			s.w, s.v = to, 0
		end
		self.swinging = false
	elseif now < self.holdAt then
		return
	end
	self.holdAt = now + HOLD_WAIT
	local strands = {}
	for _, st in self.fringed do
		strands[st] = true
	end
	self:_redraw(self.front, strands, false, 0)
end

-- targets = {[cell] = target length 0..1} tints hair longer than its target red (yellow on red hair) and shorter blue; nil = natural.
-- low, high = the lengths that will do for each (Orders.hairPlan); without them only the target does.
function Hair:setGuide(targets: { number }?, low: { number }?, high: { number }?)
	if targets == self.guide then
		return
	end
	self.guide, self.low, self.high = targets, low or targets, high or targets
	local all = table.create(self.n)
	for cell = 1, self.n do
		all[cell] = cell
	end
	self:refresh(all)
end

-- A lock of hair comes off: pos, the way it points and the way out of the head in data space; length and half width in studs.
function Hair:_drop(pos: Vector3, dir: Vector3, out: Vector3, length: number, wide: number)
	if not self.part.Parent then
		return
	end
	local d = self.debris[self.debrisNext]
	if not d then
		local p = if template then template:Clone() else Instance.new("Part")
		p.Name = "Clipping"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = self.color
		p.Parent = self.part.Parent
		d = { part = p }
		self.debris[self.debrisNext] = d
	end
	self.debrisNext = self.debrisNext % DEBRIS + 1
	d.part.Size = Vector3.new(wide * 1.7, max(0.03, wide * 0.6), length)
	d.pos = self.headCF * pos
	local away = self.headCF:VectorToWorldSpace(out)
	local way = self.headCF:VectorToWorldSpace(dir)
	d.rot = CFrame.lookAlong(ZERO, if way.Magnitude > 1e-3 then way.Unit else DOWN, away)
	d.vel = away * (0.8 + math.random() * 1.2) + Vector3.new(math.random() - 0.5, math.random() * 1.5, math.random() - 0.5)
	d.spin = Vector3.new(math.random() * 8 - 4, math.random() * 6 - 3, math.random() * 8 - 4)
	-- it comes to rest on whatever is under it: the clothes (catch; Shed's heap grows there as it melts in), the chair, the floor
	local cloth = self.catch and self.catch(d.pos + away * 0.4)
	local under = if cloth then nil else workspace:Raycast(d.pos + away * 0.6, DOWN * 12)
	d.rest = cloth or (if under then under.Position.Y + d.part.Size.Y * 0.5 + 0.01 else -math.huge)
	d.melts = cloth ~= nil
	d.life = 4
	d.part.Transparency = 0
	d.part.CFrame = CFrame.new(d.pos) * d.rot
end

-- The middle of the mesh goes back to the middle of what is left of the hair; nothing on show moves. Before a photo: a frozen copy
-- (HudCover.snapshot) is centred on its own box, and where a tail or a mullet came off that lies half a stud higher up. The
-- strip of a mohawk was drawn that far down, inside the head.
function Hair:recentre()
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in self.pos do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local center = (lo + hi) * 0.5
	local moved = center - self.center
	if moved.Magnitude < 1e-3 then
		return
	end
	self.center = center
	local at = table.create(#self.pos)
	for v, p in self.pos do
		at[v] = p - center
	end
	self.mesh:BatchSetValues(self.vid, at)
	self.part.CFrame *= CFrame.new(moved)
end

-- Where every point is when nobody has cut it for a while: each lock k times as long, from its own root. The undercoat and the roots stay on
-- the scalp (the whole mesh made bigger came off the head), and a fringe grows out, not down into the eyes.
function Hair:grown(k: number): { Vector3 }
	local at, fringe = table.clone(self.pos), {}
	for _, st in self.fringed do
		fringe[st] = true
	end
	for _, st in self.strands do
		local root = st.line[0]
		for v = st.at + 1, st.at + (self.S + 1) * self.M do
			local more = (at[v] - root) * (k - 1)
			at[v] += if fringe[st] then Vector3.new(more.X * 0.6, max(more.Y, 0), more.Z * 0.6) else more
		end
	end
	return at
end

-- Air catches it: the whole head of hair lifts and flutters for a moment. dir = world, power 0..1.
function Hair:blow(dir: Vector3, power: number)
	self.gust, self.gustDir = max(self.gust or 0, power), dir
end

-- headCF = world CFrame of the posed head frame in data space (dataCF * boneDelta).
function Hair:update(dt: number, headCF: CFrame)
	self.headCF = headCF
	local lift = CFrame.identity
	if (self.gust or 0) > 0.01 then
		self.gust *= max(0, 1 - 5 * dt)
		local t = os.clock() * 40
		local axis = headCF:VectorToObjectSpace(Vector3.yAxis:Cross(self.gustDir) + Vector3.xAxis * 0.01).Unit
		lift = CFrame.fromAxisAngle(axis, self.gust * (0.1 + 0.05 * sin(t))) + Vector3.yAxis * self.gust * (0.05 + 0.03 * sin(t * 1.3))
	end
	if self.swinging then
		self:_swing(dt)
	end
	self.part.CFrame = headCF * lift * CFrame.new(self.center)
	local now = os.clock()
	if self.guide and now >= self.beatAt and next(self.lit) then -- the glow: what is to be cut swings bright and back
		local still = GuiService.ReducedMotionEnabled or Quality.tier == "low"
		self.beatAt = now + (if still then 0.25 else GLOW_WAIT[Quality.tier] or GLOW_WAIT.mid)
		local beat = if still then 0.6 else 0.5 - 0.5 * cos(now * 2 * pi / GLOW_BEAT)
		local pick = self.pickColor -- (from dark to pale: level 1 is white, and from white to white nothing pulsed)
		local to = if pick then scaled(pick, 0.55):Lerp(pick:Lerp(WHITE, 0.6), beat) else GLOW_DIM:Lerp(GLOW_LIT, beat)
		if to ~= self.glowTo then -- (what is redrawn between two beats is already in this colour: _mark)
			self.glowTo = to
			local glow = self.glow
			if glow.stale then
				glow.stale = false
				table.clear(glow.ids)
				table.clear(glow.own)
				table.clear(glow.now)
				for id, c in self.lit do
					table.insert(glow.ids, id)
					table.insert(glow.own, c)
				end
			end
			for i, c in glow.own do
				glow.now[i] = c:Lerp(to, GLOW_MIX)
			end
			self.mesh:BatchSetValues(glow.ids, glow.now)
		end
	end
	for _, d in self.debris do
		if d.life and d.life > 0 then
			d.life -= dt
			if d.pos.Y > d.rest then
				d.vel += Vector3.new(0, -28, 0) * dt
				d.vel *= max(0, 1 - 3 * dt) -- air drag: hair floats down
				d.pos += d.vel * dt
				d.rot *= CFrame.Angles(d.spin.X * dt, d.spin.Y * dt, d.spin.Z * dt)
				if d.pos.Y <= d.rest then
					d.pos = Vector3.new(d.pos.X, d.rest, d.pos.Z)
					d.life = if d.melts then min(d.life, 0.5) else d.life
					local flat = d.rot.LookVector * Vector3.new(1, 0, 1)
					d.rot = CFrame.lookAlong(ZERO, if flat.Magnitude > 0.05 then flat.Unit else Vector3.xAxis) -- lies down
				end
				d.part.CFrame = CFrame.new(d.pos) * d.rot
			end
			d.part.Transparency = if d.life > 0 then clamp(1 - d.life * 2, 0, 1) else 1
		end
	end
end

function Hair:destroy()
	for _, d in self.debris do
		d.part:Destroy()
	end
	self.dead = true
	self.part:Destroy()
	self.mesh:Destroy()
end

return Hair
