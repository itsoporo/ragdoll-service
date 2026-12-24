-- Pores: the field of small pores the Pore Vacuum clears (state.pores). Private to CustomerView (exposed as view.pores).
-- Contract:
--   Pores.graft(decoded, spots) -> copy of decoded with a little pentagon lying on the skin per pore; `poreTris` go to
--     whoever builds the soft face, `riders` tell SoftBody how they follow the jelly
--   Pores.new(view, grafted?) -> pores | nil      nil when pores were not ordered; without `grafted` (no skin image) nothing is drawn
--   pores:suck(tip, dt) -> cells, touching        what the nozzle draws out this frame (see State.VAC); send it as a "vac" op with
--                                                 left = pores.top - 1. touching = there is something under it, due or not
--   pores:pluck(tip, dt, T) -> cells, touching    the same for cream and tweezers: whole pores, left = 0
--   pores:pull(cells)                             after State.apply of a "vac" op: plugs stretch, snap and fly (PoreStream), holes stay
--                                                 open, the skin flushes; a layer that is clear lets the next one come up
--   pores:closeUp(hitPos) -> point?, amount       where the camera should be while there is work here (nil = nothing special)
--   pores.top, chain, burst, burstAt, doneAt      for the HUD: State.poreTop, plugs in a row, size and time of the last beat, view.t of the end
--   pores:shade(x0, y0, x1, y1, out)  pores:flush()    called by Skin   pores:update(dt)    once per frame
-- The skin image has about 1 px per pore, far too coarse to zoom in on. So every pore is geometry in the face's own meshes
-- (no parts, no draw calls) and wears its own 5x5 px of the same image, in a corner of the atlas nothing uses since Variety
-- gave the eyes flat colours. Clearing one repaints 25 pixels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomerState"))
local PoreStream = require(script.Parent:WaitForChild("PoreStream"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Pores = {}
Pores.__index = Pores

local SIZE, PX = 512, 5
local X0, Y0, COLS, ROWS = 452, 390, 12, 24 -- the free corner under the eye colours: 288 sprites = State.MAX_PORES
Pores.AREA = { X0, Y0, X0 + COLS * PX - 1, Y0 + ROWS * PX - 1 }
local CORNERS, LIFT = 5, 0.006
local SOFT = { face = true, nose = true }
local V = State.VAC
local HEAL, BEAT, RISE = 3, 0.11, 0.2 -- seconds red, seconds between bursts, seconds a new plug takes to come up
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
		view = view, spots = {}, had = table.clone(st.pores), heal = {}, rise = {}, clock = 0, open = 1, dirty = false,
		top = State.poreTop(st), rest = 0, budget = 0, nextBeat = 0, chain = 0, burst = 0, burstAt = -10, nextTick = 0, nextLand = 0, nextMark = 0,
		stream = PoreStream.new(view),
	}, Pores)
	local sum = Vector3.zero
	for i, v in st.poreAt do
		local s = grafted and grafted.poreAt[i]
		self.spots[i] = { v = v, pos = if s then s.pos else d.positions[v], n = if s then s.n else d.normals[v] }
		self.rest += if st.pores[i] == self.top then 1 else 0
		sum += self.spots[i].pos
	end
	self.center = sum / n
	self.world = function(s): CFrame
		return view:_world(view.dom[s.v]) * CFrame.new(if view.soft then view.soft:offset(s.v) else Vector3.zero)
	end
	-- plugs let go one after the other: a run of ticks that climbs a semitone every dozen
	self.stream.onSnap = function(pos: Vector3, layer: number)
		if view.t >= self.nextTick then
			self.nextTick = view.t + (if Quality.tier == "low" then 0.1 else 0.055)
			local up = 2 ^ (math.min(self.chain // 12, 14) / 12)
			Sfx.play("pick", pos, 0.32, (1.15 - 0.06 * layer) * up * (0.94 + math.random() * 0.12))
		end
	end
	self.stream.onLand = function(pos: Vector3)
		if view.t >= self.nextLand then
			self.nextLand = view.t + 0.12
			Sfx.play("drop", pos, 0.1, 2 + math.random() * 0.5) -- a tink in the chamber
		end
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

-- One sprite, round. Plugged: the head of the plug in a shaded rim, a glint up left: blackheads on the first layer (creamy on dark
-- skin), then the colour of what is coming, bigger every time. Pulled: an open hole with a lit lower lip, red round it at first.
function Pores:_draw(i: number)
	local s, w, buf = self.spots[i], self.w, self.buf
	if not s.px then
		return
	end
	local layer = V.layers + 1 - self.top
	local up = if s.hidden or self.top == 0 or self.view.state.pores[i] ~= self.top then 0 else clamp(1 - (self.rise[i] or 0), 0, 1)
	local heal, open = 0, 0
	if not s.hidden and self.view.state.pores[i] < V.layers then
		heal, open = self.heal[i] or 0, self.open
	end
	local cr, cg, cb = 58, 42, 34
	if layer > 1 and up > 0 then
		local c = PoreStream.color(i, layer)
		cr, cg, cb = c.R * 255, c.G * 255, c.B * 255
	elseif 0.3 * s.r + 0.59 * s.g + 0.11 * s.b < 105 or hash(i, 5) > 0.85 then
		cr, cg, cb = 236, 214, 160
	end
	local wide = 2 + 0.05 * layer
	local o0 = ((i - 1) // COLS * PX * w + (i - 1) % COLS * PX) * 4
	for y = 0, PX - 1 do
		for x = 0, PX - 1 do
			local r, g, b = s.r, s.g, s.b
			local dist = sqrt((x - 2) ^ 2 + (y - 2) ^ 2)
			local rim = clamp(1.9 - dist, 0, 1) -- fades out before the edge: the corners of the pentagon must not show
			if heal > 0 then
				local k = heal * rim * 0.8
				r, g, b = r + (205 - r) * k, g + (50 - g) * k, b + (60 - b) * k
			end
			if open > 0 then
				local k = 1 - open * clamp(1.4 - dist, 0, 1) * 0.55 -- small and in the colour of the skin: a blackhead must not look like one
				r, g, b = r * k, g * k * k, b * k * k
				if x + y == 6 and x > 1 and y > 1 then
					k = 0.3 * open
					r, g, b = r + (255 - r) * k, g + (255 - g) * k, b + (255 - b) * k
				end
			end
			if up > 0 then
				local shadow = 1 - rim * 0.45 * up
				r, g, b = r * shadow, g * shadow * shadow, b * shadow * shadow
				local k = clamp(wide * up - dist, 0, 1)
				r, g, b = r + (cr - r) * k, g + (cg - g) * k, b + (cb - b) * k
				if x == 1 and y == 1 then
					k = (if layer > 1 then 0.6 else 0.35) * up
					r, g, b = r + (255 - r) * k, g + (255 - g) * k, b + (255 - b) * k
				end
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

-- Pores of the layer being cleared within `radius` of the nozzle, nearest first.
-- whole = any pore that has something in it, whatever its layer.
function Pores:near(worldPos: Vector3, radius: number, whole: boolean?): { number }
	local view, plugs = self.view, self.view.state.pores
	table.clear(view.pts)
	local out, dist = {}, {}
	for i, s in self.spots do
		if if whole then plugs[i] > 0 else plugs[i] == self.top and not self.rise[i] then
			local d = view:_pt(worldPos, view.dom[s.v]) - s.pos
			local over = d:Dot(s.n)
			local across = (d - s.n * over).Magnitude -- the nozzle hovers: only the distance along the skin counts
			if across <= radius and (math.abs(over) < 0.2 or radius == math.huge) then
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

-- The pressure builds between beats, so a crowded patch lets go in bursts; a nozzle that finds nothing keeps some for the next patch.
function Pores:suck(tip: Vector3, dt: number): ({ number }, boolean)
	if self.top == 0 then
		return {}, false
	end
	local now = self.view.t
	local rate = V.rate[V.layers + 1 - self.top] * (if self.view.state.steamed then V.steamed else 1)
	self.budget = math.min(self.budget + dt * rate, rate * 0.3)
	local near = self:near(tip, V.radius * (1 + V.reach * (V.layers - self.top)))
	if #near == 0 and next(self.rise) == nil and self.rest > V.finale then
		return {}, false
	end
	if now < self.nextBeat then
		return {}, true
	end
	if self.rest <= V.finale then -- no hunting for the last few
		near = self:near(tip, math.huge)
	end
	local n = math.min(#near, floor(self.budget))
	if n == 0 then
		return {}, true
	end
	self.budget -= n
	self.nextBeat = now + BEAT
	return table.move(near, 1, n, 1, {}), true
end

-- The hand tools of the ladder (T = State.SKIN[id]) empty whole pores, a few at a time.
function Pores:pluck(tip: Vector3, dt: number, T): ({ number }, boolean)
	local st, left = self.view.state, 0
	for _, plugs in st.pores do
		left += if plugs > 0 then 1 else 0
	end
	self.budget = math.min(self.budget + dt * T.rate * (if st.steamed then V.steamed else 1), 9)
	local near = self:near(tip, if left <= V.finale then T.radius * 1.8 else T.radius, true) -- no hunting for the last few
	if #near == 0 then
		self.budget = math.min(self.budget, 1)
		return {}, false
	end
	local n = math.min(#near, floor(self.budget))
	self.budget -= n
	return table.move(near, 1, n, 1, {}), true
end

function Pores:closeUp(hitPos: Vector3): (Vector3?, number)
	local view = self.view
	if self.top == 0 and view.t - (self.doneAt or -10) > 1.6 then -- (stay for the payoff)
		return nil, 0
	end
	local at = view:_world(view.iHead) * self.center
	if (hitPos - at).Magnitude > 0.8 then
		return nil, 0
	end
	-- in two stages: close when the nozzle arrives (under 1: CameraRig waits a moment first), right in once it bites, nearer every layer
	return at + Vector3.new(0, 0.1, 0), if view.t - self.burstAt > 2 then 0.9 else 1.2 + 0.05 * (V.layers - math.max(self.top, 1))
end

function Pores:pull(cells: { number })
	local view = self.view
	local st, now = view.state, view.t
	local total, left, n = #st.pores * V.layers, State.poresLeft(st), 0
	local first, layer = nil, 1
	for _, i in cells do
		local plugs = st.pores[i]
		if plugs < self.had[i] then
			first, layer = first or self.spots[i], V.layers + 1 - self.had[i] -- (the plug on top: a hand tool takes the rest with it)
			self.had[i], self.heal[i], self.rise[i] = plugs, 1, nil
			self:_draw(i)
			if Quality.isFocus(view.chair) then
				self.stream:launch(self.spots[i], i, layer, n * 0.01, 1 - left / total)
			end
			n += 1
		end
	end
	if not first then
		return
	end
	local pos = self.world(first) * first.pos
	self.chain = if now - self.burstAt > 0.8 then n else self.chain + n
	self.burst, self.burstAt = n, now
	if n >= 4 then -- the thup under the ticks: deeper with every layer, and a wet one now and then
		Sfx.play("suction_pop", pos, 0.16 + 0.012 * math.min(n, 20), 1.75 - 0.2 * layer + math.random() * 0.2)
		if n >= 9 then
			Sfx.play(if math.random() < 0.5 then "pop_2" else "pop_3", pos, 0.22, 1.5 - 0.12 * layer + math.random() * 0.15)
		end
	end
	if view.skin and now >= self.nextMark then -- the whole field is a few dozen pixels wide in the skin image: marks are cheap here
		self.nextMark = now + 0.3
		view.skin:mark(view.skin:nearestCell(first.pos), 2, 0.55, nil, 0.18)
	end

	local top = State.poreTop(st)
	self.rest = 0
	for _, plugs in st.pores do
		self.rest += if plugs == top then 1 else 0
	end
	if top == self.top then
		return
	end
	self.top = top
	if top > 0 then -- the next layer comes up in a ring that spreads from the nozzle
		for i, s in self.spots do
			if st.pores[i] == top then
				self.rise[i] = 1 + ((s.pos - first.pos).Magnitude * 0.35 + 0.15) / RISE
			end
		end
		Sfx.play("ding", pos, 0.45, 1 + 0.12 * layer)
		Sfx.play("squeeze", pos, 0.45, 0.95 - 0.1 * layer)
	else
		self.doneAt = now
		for k, pitch in { 1.2, 1.5, 1.8 } do
			task.delay(0.12 * k, Sfx.play, "ding", pos, 0.5, pitch)
		end
		task.delay(0.5, Sfx.play, "tooth_sparkle", pos, 0.6, 1.1)
	end
end

function Pores:update(dt: number)
	self.clock += dt
	if self.clock > (if next(self.rise) then 0.045 else 0.1) then
		for i, k in self.heal do
			k -= self.clock / HEAL
			self.heal[i] = if k > 0 then k else nil
			self:_draw(i)
		end
		for i, k in self.rise do
			k -= self.clock / RISE
			self.rise[i] = if k > 0 then k else nil
			if k < 1 then
				self:_draw(i)
			end
		end
		if self.top == 0 and self.open > 0.2 then -- all clean: the holes close to fine dots
			self.open = max(self.open - self.clock / HEAL, 0.2)
			for i in self.spots do
				self:_draw(i)
			end
		end
		self.clock = 0
	end
	self.stream:update(self.world)
end

return Pores
