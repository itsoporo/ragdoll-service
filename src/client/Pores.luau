-- Pores: the field of small pores the Pore Vacuum clears (state.pores). Private to CustomerView (exposed as view.pores).
-- Contract:
--   Pores.graft(decoded, spots) -> copy of decoded with a little pentagon lying on the skin per pore; `poreTris` go to
--     whoever builds the soft face, `riders` tell SoftBody how they follow the jelly
--   Pores.new(view, grafted?) -> pores | nil      nil when pores were not ordered; without `grafted` (no skin image) nothing is drawn
--   pores:near(worldPos, radius) -> {pore}        plugged ones, nearest first
--   pores:pull(cells)                             after State.apply of a "vac" op: plugs lift out, tick, and leave red skin that calms
--   pores:shade(x0, y0, x1, y1, out)  pores:flush()    called by Skin   pores:update(dt)    once per frame
-- The skin image has about 1 px per pore, far too coarse to zoom in on. So every pore is geometry in the face's own meshes
-- (no parts, no draw calls) and wears its own 5x5 px of the same image, in a corner of the atlas nothing uses since Variety
-- gave the eyes flat colours. Clearing one repaints 25 pixels.
local Workspace = game:GetService("Workspace")
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Pores = {}
Pores.__index = Pores

local SIZE, PX = 512, 5
local X0, Y0, COLS, ROWS = 452, 390, 12, 24 -- the free corner under the eye colours: 288 sprites = State.MAX_PORES
Pores.AREA = { X0, Y0, X0 + COLS * PX - 1, Y0 + ROWS * PX - 1 }
local CORNERS, LIFT = 5, 0.006
local SOFT = { face = true, nose = true }
local HEAL, POOL, PLUG_TIME = 2.5, 16, 0.22 -- seconds red, plugs in the air at once, seconds one takes to lift out
local readu8, floor, clamp, sqrt, max = buffer.readu8, math.floor, math.clamp, math.sqrt, math.max

local function hash(i: number, k: number): number
	local n = math.sin(i * 12.9898 + k * 78.233) * 43758.5453
	return n - floor(n)
end

function Pores.graft(decoded, spots: { number })
	local P, N, UV, tags = decoded.positions, decoded.normals, decoded.uvs, decoded.tags
	local d = table.clone(decoded)
	d.positions, d.normals, d.uvs, d.colors, d.tags = table.clone(P), table.clone(N), table.clone(UV), table.clone(decoded.colors), table.clone(tags)
	d.skin = if decoded.skin then table.clone(decoded.skin) else nil
	d.poreTris, d.riders, d.poreAt = {}, {}, {}

	local wanted, around = {}, {}
	for _, v in spots do
		wanted[v], around[v] = true, {}
	end
	for _, t in decoded.tris do
		if SOFT[tags[t[1]]] and SOFT[tags[t[2]]] and SOFT[tags[t[3]]] then
			for _, v in t do
				if wanted[v] then
					table.insert(around[v], t)
				end
			end
		end
	end

	local used = {}
	for i, v in spots do
		-- the roomiest triangle at that vertex, one pore each, and not one round the corner of a crease
		local tri, cross, room = nil, nil, 0
		for _, t in around[v] do
			local c = (P[t[2]] - P[t[1]]):Cross(P[t[3]] - P[t[1]])
			local area = c.Magnitude * (if used[t] then 1e-3 else 1) * max(math.abs(c.Unit:Dot(N[v])), 0.5) ^ 4
			if area > room then
				tri, cross, room = t, c, area
			end
		end
		if not tri then
			continue -- counted, but not seen; the self-check makes sure the head has none
		end
		used[tri] = true
		local a, b, c = tri[1], tri[2], tri[3]
		-- inside the circle that fits the triangle: never over an edge, where the skin bends and would swallow it
		local la, lb, lc = (P[b] - P[c]).Magnitude, (P[c] - P[a]).Magnitude, (P[a] - P[b]).Magnitude
		local rim = la + lb + lc
		local wa, wb, wc = la / rim, lb / rim, lc / rim
		local r = math.min(cross.Magnitude / rim, 0.02) * (0.78 + 0.2 * hash(i, 3))
		local n = cross.Unit
		if n:Dot(N[a] + N[b] + N[c]) < 0 then
			n = -n
		end
		local center = P[a] * wa + P[b] * wb + P[c] * wc
		local right = Vector3.yAxis:Cross(n)
		right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis:Cross(n).Unit
		local up = n:Cross(right)
		local uv = UV[a] * wa + UV[b] * wb + UV[c] * wc
		d.poreAt[i] = { pos = center, n = n, px = floor(uv.X * SIZE), py = floor(uv.Y * SIZE) }

		local skin
		if d.skin then -- the bones of the three corners, blended: a pore moves as one piece
			local sum, ids, weights, total = {}, {}, {}, 0
			for k, w in { wa, wb, wc } do
				local s = d.skin[tri[k]]
				for j, id in s.ids do
					sum[id] = (sum[id] or 0) + s.weights[j] * w
				end
			end
			for id in sum do
				table.insert(ids, id)
			end
			table.sort(ids, function(x, y)
				return if sum[x] == sum[y] then x < y else sum[x] > sum[y]
			end)
			for j = #ids, 5, -1 do
				ids[j] = nil
			end
			for j, id in ids do
				weights[j] = sum[id]
				total += sum[id]
			end
			for j in weights do
				weights[j] /= total
			end
			skin = { ids = ids, weights = weights }
		end

		-- barycentric weights of the corners: u, v along two edges of the triangle, so they also hold on the dented skin
		local e1, e2 = P[b] - P[a], P[c] - P[a]
		local d11, d12, d22 = e1:Dot(e1), e1:Dot(e2), e2:Dot(e2)
		local det = d11 * d22 - d12 * d12
		local bx, by = X0 + (i - 1) % COLS * PX + PX / 2, Y0 + (i - 1) // COLS * PX + PX / 2
		local first, turn = #d.positions + 1, hash(i, 4) * 2 * math.pi
		local normal, lift = (N[a] * wa + N[b] * wb + N[c] * wc).Unit, n * LIFT
		for k = 0, CORNERS - 1 do
			local ang = turn + k * 2 * math.pi / CORNERS
			local x, y = math.cos(ang), math.sin(ang)
			local off = (right * x + up * y) * r
			local f1, f2 = off:Dot(e1), off:Dot(e2)
			local db, dc = (d22 * f1 - d12 * f2) / det, (d11 * f2 - d12 * f1) / det
			local at = first + k
			d.positions[at] = center + off + lift
			d.normals[at], d.colors[at], d.tags[at] = normal, d.colors[a], "pore"
			d.uvs[at] = Vector2.new((bx + 2 * x) / SIZE, (by - 2 * y) / SIZE) -- outermost texel centres: neighbours never bleed in
			if skin then
				d.skin[at] = skin
			end
			table.insert(d.riders, { at, a, b, c, wa - db - dc, wb + db, wc + dc, lift })
		end
		for k = 1, CORNERS - 2 do
			table.insert(d.poreTris, { first, first + k, first + k + 1 })
		end
	end
	return d
end

function Pores.new(view, grafted)
	local st, skin = view.state, view.skin
	if #st.pores == 0 then
		return nil
	end
	local d, n = view.decoded, #st.pores
	local self = setmetatable({
		view = view, spots = {}, plugged = table.clone(st.pores), heal = {}, healClock = 0,
		plugs = {}, spare = {}, chain = 0, lastPull = -10, nextTick = 0, nextMark = 0, dirty = false,
	}, Pores)
	for i, v in st.poreAt do
		local s = grafted and grafted.poreAt[i]
		self.spots[i] = { v = v, pos = if s then s.pos else d.positions[v], n = if s then s.n else d.normals[v] }
	end
	if skin and grafted then
		local w, h = COLS * PX, math.ceil(n / COLS) * PX
		self.w, self.h, self.buf = w, h, buffer.create(w * h * 4)
		for i, s in self.spots do
			local at = grafted.poreAt[i]
			if at then
				local o = (at.py * SIZE + at.px) * 4
				s.px, s.py, s.hidden = at.px, at.py, false
				s.r, s.g, s.b = readu8(skin.base, o), readu8(skin.base, o + 1), readu8(skin.base, o + 2) -- the skin under it
				self:_draw(i)
			end
		end
	end
	return self
end

-- One sprite, round. Plugged: a dark (or on dark skin, creamy) head in a shaded rim, a glint up left. Clear: the skin itself, red at first.
function Pores:_draw(i: number)
	local s, w, buf = self.spots[i], self.w, self.buf
	local plugged, heal = self.plugged[i] == 1 and not s.hidden, if s.hidden then 0 else self.heal[i] or 0
	local cream = 0.3 * s.r + 0.59 * s.g + 0.11 * s.b < 105 or hash(i, 5) > 0.85
	local cr, cg, cb = 58, 42, 34
	if cream then
		cr, cg, cb = 236, 214, 160
	end
	local o0 = ((i - 1) // COLS * PX * w + (i - 1) % COLS * PX) * 4
	for y = 0, PX - 1 do
		for x = 0, PX - 1 do
			local r, g, b = s.r, s.g, s.b
			local dist = sqrt((x - 2) ^ 2 + (y - 2) ^ 2)
			if plugged then
				local shadow = 1 - clamp(1.9 - dist, 0, 1) * 0.45 -- fades out before the edge: the corners of the pentagon must not show
				r, g, b = r * shadow, g * shadow * shadow, b * shadow * shadow
				local k = clamp(1.8 - dist, 0, 1)
				r, g, b = r + (cr - r) * k, g + (cg - g) * k, b + (cb - b) * k
				if x == 1 and y == 1 then
					r, g, b = r + (255 - r) * 0.35, g + (255 - g) * 0.35, b + (255 - b) * 0.35
				end
			elseif heal > 0 then
				local k = heal * clamp(1.9 - dist, 0, 1) * 0.8
				r, g, b = r + (205 - r) * k, g + (50 - g) * k, b + (60 - b) * k
			end
			buffer.writeu32(buf, o0 + (y * w + x) * 4, bit32.bor(floor(r), bit32.lshift(floor(g), 8), bit32.lshift(floor(b), 16), 0xFF000000))
		end
	end
	self.dirty = true
end

-- Skin has just drawn this rectangle of the image (`out`): the pores in it take the new colour under them.
function Pores:shade(x0: number, y0: number, x1: number, y1: number, out: buffer)
	if not self.buf then
		return
	end
	if x1 >= X0 and y1 >= Y0 then
		self.dirty = true -- it drew over the sprites
	end
	local skin, w = self.view.skin, x1 - x0 + 1
	for i, s in self.spots do
		local x, y = s.px, s.py
		if x and x >= x0 and x <= x1 and y >= y0 and y <= y1 then
			local o = ((y - y0) * w + x - x0) * 4
			s.r, s.g, s.b = readu8(out, o), readu8(out, o + 1), readu8(out, o + 2)
			local li = y // 2 * (SIZE // 2) + x // 2
			-- under foam, or a mask not peeled this far
			s.hidden = readu8(skin.wash, li) > 90 or (readu8(skin.mask, li) > 90 and not (skin.peelY and y < skin.peelY))
			self:_draw(i)
		end
	end
end

function Pores:flush()
	if self.dirty and self.buf then
		self.dirty = false
		self.view.skin.img:WritePixelsBuffer(Vector2.new(X0, Y0), Vector2.new(self.w, self.h), self.buf)
	end
end

function Pores:near(worldPos: Vector3, radius: number): { number }
	local view = self.view
	table.clear(view.pts)
	local out, dist = {}, {}
	for i, s in self.spots do
		if view.state.pores[i] == 1 then
			local d = view:_pt(worldPos, view.dom[s.v]) - s.pos
			local over = d:Dot(s.n)
			local across = (d - s.n * over).Magnitude -- the nozzle hovers: only the distance along the skin counts
			if across <= radius and math.abs(over) < 0.2 then
				table.insert(out, i)
				dist[i] = across
			end
		end
	end
	table.sort(out, function(a, b)
		return dist[a] < dist[b]
	end)
	return out
end

local function world(view, s): CFrame
	return view:_world(view.dom[s.v]) * CFrame.new(if view.soft then view.soft:offset(s.v) else Vector3.zero)
end

function Pores:pull(cells: { number })
	local view = self.view
	local st, now, first = view.state, view.t, nil
	for _, i in cells do
		if self.plugged[i] == 1 and st.pores[i] == 0 then
			self.plugged[i], self.heal[i] = 0, 1
			first = first or self.spots[i]
			if self.spots[i].px then
				self:_draw(i)
			end
			if #self.plugs < POOL then
				local p = table.remove(self.spare)
				if not p then
					p = Instance.new("Part")
					p.Shape, p.Color, p.Material = Enum.PartType.Cylinder, Color3.fromRGB(238, 216, 164), Enum.Material.SmoothPlastic
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
					p.Parent = view.model
				end
				p.Transparency = 0
				table.insert(self.plugs, { part = p, spot = self.spots[i], t0 = now + #self.plugs % 4 * 0.02 })
			end
		end
	end
	if not first then
		return
	end
	self.chain = if now - self.lastPull > 0.8 then 0 else self.chain + 1
	self.lastPull = now
	if now >= self.nextTick then -- a run of ticks that climbs for as long as plugs keep coming
		self.nextTick = now + 0.06
		local pos = world(view, first) * first.pos
		Sfx.play("pick", pos, 0.3, 1.1 + math.min(self.chain, 60) * 0.012 + math.random() * 0.12)
		if self.chain % 9 == 4 then
			Sfx.play("suction_pop", pos, 0.28, 1.5 + math.random() * 0.3)
		end
	end
	if view.skin and now >= self.nextMark then -- few and short: every fading step of a mark redraws its patch of the image
		self.nextMark = now + 0.3
		view.skin:mark(view.skin:nearestCell(first.pos), 1.3, 0.4, nil, 0.5)
	end
end

local parts, cfs = {}, {}
function Pores:update(dt: number)
	self.healClock += dt
	if self.healClock > 0.1 then
		for i, k in self.heal do
			k -= self.healClock / HEAL
			self.heal[i] = if k > 0 then k else nil
			if self.spots[i].px then
				self:_draw(i)
			end
		end
		self.healClock = 0
	end
	if #self.plugs == 0 then
		return
	end
	table.clear(parts)
	table.clear(cfs)
	for q = #self.plugs, 1, -1 do
		local pl = self.plugs[q]
		local k = max((self.view.t - pl.t0) / PLUG_TIME, 0)
		if k >= 1 then
			pl.part.Transparency = 1
			table.insert(self.spare, pl.part)
			table.remove(self.plugs, q)
		else -- drawn out long and thin, then gone up the nozzle
			local s, len = pl.spot, 0.015 + 0.07 * k
			local n = s.n
			local side = n:Cross(if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
			pl.part.Size = Vector3.new(len, 0.02 - 0.008 * k, 0.02 - 0.008 * k)
			table.insert(parts, pl.part)
			table.insert(cfs, world(self.view, s) * CFrame.fromMatrix(s.pos + n * (len * 0.5 + 0.12 * k * k), n, side))
		end
	end
	Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return Pores
