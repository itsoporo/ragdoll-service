-- NoseStrip: the peel-off strip over the nose (state.strip). Private to CustomerView (exposed as view.strip).
-- Contract:
--   NoseStrip.shape(state, morphed, fine) -> decoded, cols     pure: the strip and everything stuck under it as one skinned mesh; fine = small plugs per pore
--   NoseStrip.pose(cols, side, p) -> { CFrame }                pure: where each column of it goes when it is peeled this far
--   NoseStrip.new(view) -> strip | nil                         nil on a full memory budget: the pores still open, without a strip to look at
--   strip:update(dt)      strip:setness() -> 0..1              damp to stiff over State.STRIP.set (as this client saw it go on)
--   strip:edge(side) -> Vector3                                world point of the end that is pulled at, for the hand
--   strip:pulled() -> number                                   pores and blackheads it has emptied so far, of strip.count
--   strip:off()                                                all the way: it turns its underside to the camera, then drops; `gone` when done
-- One frozen mesh, one part, one draw call: a sheet of COLS columns, each with a bone for the paper and one for the plugs that hang on it.
-- Peeling is bones only: no mesh is edited, no part is made. The plugs wait inside the head until their column lifts (on a thin nose
-- they would stick out of the other side).
-- Budget: 1 part, at most NoseStrip.MAX_TRIS triangles (high 6.2k, mid 5.1k, low 2.8k).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomerState"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local NoseStrip = {}
NoseStrip.__index = NoseStrip
NoseStrip.MAX_TRIS = 6500
NoseStrip.FINE = { high = 2, mid = 1, low = 0 } -- by Quality.tier

local COLS, ROWS = 29, 9
local THICK, OFF = 0.01, 0.012 -- of the sheet, and how far its underside is from the skin (blackheads stand out a little)
local CURL = 0.17 -- studs of strip that bend where it lets go
local FOLD = math.rad(38) -- how far the folded flap stands off the face: its underside looks at the camera
local INSIDE = CFrame.new(0, 3.3, 0)
local SHOW, DROP = 1.9, 0.6 -- seconds held up to be admired, seconds falling
local C, V = Color3.fromRGB, Vector3.new
local DAMP, DRY = C(232, 214, 200), C(255, 255, 255)
local SHEET, HEM, DOT, GLUE = C(252, 252, 252), C(150, 232, 212), C(206, 238, 230), C(252, 240, 208)
local ROOT, FLESH = C(186, 134, 70), { C(255, 240, 184), C(255, 228, 140), C(252, 210, 104), C(255, 244, 206) }
local clamp, sin, cos, pi, sqrt = math.clamp, math.sin, math.cos, math.pi, math.sqrt

local function hash(i: number, k: number): number
	local n = sin(i * 12.9898 + k * 78.233) * 43758.5453
	return n - math.floor(n)
end
local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Where each node of the sheet lies on the base head: three vertices and their weights. The head is the same for everybody, so once is enough.
local laid = nil
local function lay(base)
	if laid then
		return laid
	end
	local P, T, W = base.positions, base.tags, State.STRIP.halfWidth
	local near = {}
	for _, t in base.tris do
		local a, b, c = P[t[1]], P[t[2]], P[t[3]]
		if (T[t[1]] == "face" or T[t[1]] == "nose") and a.Z < -0.7 and math.min(a.Y, b.Y, c.Y) < 3 and math.max(a.Y, b.Y, c.Y) > 2.55 and math.abs(a.X) < W + 0.15 then
			table.insert(near, { t = t, a = a, b = b, c = c, det = (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X) })
		end
	end
	laid = table.create(COLS * ROWS)
	for i = 0, COLS - 1 do
		local x = (2 * i / (COLS - 1) - 1) * W * 0.999
		local y0, y1 = State.stripSpan(x)
		for j = 0, ROWS - 1 do
			local y = y0 + (y1 - y0) * j / (ROWS - 1)
			local front, node = math.huge, nil
			for _, t in near do
				if math.abs(t.det) > 1e-9 then
					local a, b, c = t.a, t.b, t.c
					local wb = ((x - a.X) * (c.Y - a.Y) - (y - a.Y) * (c.X - a.X)) / t.det
					local wc = ((b.X - a.X) * (y - a.Y) - (b.Y - a.Y) * (x - a.X)) / t.det
					local z = a.Z + wb * (b.Z - a.Z) + wc * (c.Z - a.Z)
					if wb >= -1e-3 and wc >= -1e-3 and wb + wc <= 1.001 and z < front then
						front, node = z, { t.t[1], t.t[2], t.t[3], 1 - wb - wc, wb, wc }
					end
				end
			end
			table.insert(laid, node or laid[#laid])
		end
	end
	return laid
end

function NoseStrip.shape(state, morphed, fine: number)
	local Q, base, held = morphed.positions, state.head, state.strip
	local nodes = lay(base)
	local at, top = table.create(#nodes), {}
	for k, n in nodes do
		at[k] = Q[n[1]] * n[4] + Q[n[2]] * n[5] + Q[n[3]] * n[6]
	end
	local function node(i: number, j: number): number
		return i * ROWS + j + 1
	end
	-- paper does not go down into a crease: it spans it like a tent
	for _ = 1, 10 do
		for i = 0, COLS - 1 do
			for j = 0, ROWS - 1 do
				local k, sum, n = node(i, j), 0, 0
				if i > 0 and i < COLS - 1 then
					sum, n = sum + at[k - ROWS].Z + at[k + ROWS].Z, n + 2
				end
				if j > 0 and j < ROWS - 1 then
					sum, n = sum + at[k - 1].Z + at[k + 1].Z, n + 2
				end
				if n > 0 and sum / n < at[k].Z then
					at[k] = V(at[k].X, at[k].Y, sum / n)
				end
			end
		end
	end
	local N = table.create(#at)
	for i = 0, COLS - 1 do
		for j = 0, ROWS - 1 do
			local along = at[node(math.min(i + 1, COLS - 1), j)] - at[node(math.max(i - 1, 0), j)]
			local up = at[node(i, math.min(j + 1, ROWS - 1))] - at[node(i, math.max(j - 1, 0))]
			N[node(i, j)] = up:Cross(along).Unit -- out of the face
		end
	end

	local d = { positions = {}, normals = {}, uvs = {}, colors = {}, tags = {}, tris = {}, skin = {}, bones = {} }
	local plugs = 0 -- COLS while the plugs are made: the second set of bones
	local function vertex(p: Vector3, n: Vector3, color: Color3, col: number): number
		local v = #d.positions + 1
		d.positions[v], d.normals[v], d.uvs[v], d.colors[v], d.tags[v] = p, n, Vector2.zero, color, "strip"
		d.skin[v] = { ids = { plugs + col + 1 }, weights = { 1 } }
		return v
	end
	local function quad(a: number, b: number, c: number, e: number)
		table.insert(d.tris, { a, b, c })
		table.insert(d.tris, { a, c, e })
	end
	local cols, arc = {}, 0
	local under = table.create(#at)
	for i = 0, COLS - 1 do
		local mid = at[node(i, ROWS // 2)] + N[node(i, ROWS // 2)] * OFF
		if i > 0 then
			local before = cols[i].pos
			arc += sqrt((mid.X - before.X) ^ 2 + (mid.Z - before.Z) ^ 2)
		end
		cols[i + 1] = { pos = mid, arc = arc, v = nodes[node(i, ROWS // 2)][1] }
		d.bones[i + 1] = { name = "Col" .. i + 1, position = mid }
		d.bones[COLS + i + 1] = { name = "Plugs" .. i + 1, position = mid }
		for j = 0, ROWS - 1 do
			local k = node(i, j)
			under[k] = at[k] + N[k] * OFF
			vertex(under[k], -N[k], GLUE, i)
		end
		for j = 0, ROWS - 1 do
			local k = node(i, j)
			top[k] = vertex(under[k] + N[k] * THICK, N[k], if i < 2 or i > COLS - 3 or j == 0 or j == ROWS - 1 then HEM else SHEET, i)
		end
	end
	for i, c in cols do -- the way the sheet runs, as an angle from +X towards the camera
		local a, b = cols[math.max(i - 1, 1)].pos, cols[math.min(i + 1, COLS)].pos
		c.slope = math.atan2(a.Z - b.Z, b.X - a.X)
	end
	local low = function(i: number, j: number)
		return i * 2 * ROWS + j + 1
	end
	for i = 0, COLS - 2 do
		for j = 0, ROWS - 2 do
			quad(low(i, j), low(i, j + 1), low(i + 1, j + 1), low(i + 1, j))
			quad(low(i, j) + ROWS, low(i + 1, j) + ROWS, low(i + 1, j + 1) + ROWS, low(i, j + 1) + ROWS)
		end
		for _, j in { 0, ROWS - 1 } do -- its cut edge
			quad(low(i, j), low(i + 1, j), low(i + 1, j) + ROWS, low(i, j) + ROWS)
		end
	end
	for _, i in { 0, COLS - 1 } do
		for j = 0, ROWS - 2 do
			quad(low(i, j), low(i, j + 1), low(i, j + 1) + ROWS, low(i, j) + ROWS)
		end
	end

	for i = 2, COLS - 3 do -- pressed dots, like any strip from a box
		for j = if i % 2 == 0 then 1.5 else 2, ROWS - 2, 1 do
			local a, b = node(i, math.floor(j)), node(i, math.ceil(j))
			local p, n = (under[a] + under[b]) / 2, (N[a] + N[b]).Unit
			p += n * (THICK + 0.002)
			local x, y = Vector3.yAxis:Cross(n).Unit * 0.009, Vector3.yAxis * 0.009
			quad(vertex(p - x, n, DOT, i), vertex(p - y, n, DOT, i), vertex(p + x, n, DOT, i), vertex(p + y, n, DOT, i))
		end
	end

	-- A plug: a worm on the underside, thick and dark at the root, creamy, tapering to a bent tip.
	local function worm(u: number, y: number, x: number, seed: number, r: number, long: number, sides: number, rings: number, root: Color3)
		local fi = clamp(u, 0, 1) * (COLS - 1)
		local i = clamp(math.floor(fi + 0.5), 0, COLS - 1)
		local i0 = math.min(math.floor(fi), COLS - 2)
		local y0, y1 = State.stripSpan(x)
		local fj = clamp((y - y0) / (y1 - y0), 0.03, 0.97) * (ROWS - 1)
		local j0 = math.min(math.floor(fj), ROWS - 2)
		local a, b = fi - i0, fj - j0
		local function mix(list)
			return (list[node(i0, j0)] * (1 - b) + list[node(i0, j0 + 1)] * b) * (1 - a) + (list[node(i0 + 1, j0)] * (1 - b) + list[node(i0 + 1, j0 + 1)] * b) * a
		end
		local from, n = mix(under), -mix(N).Unit
		local side = n:Cross(Vector3.yAxis).Unit
		local other = n:Cross(side)
		local lean, bend = hash(seed, 1) * 2 * pi, hash(seed, 2) * 2 * pi
		local dir = (n + (side * cos(lean) + other * sin(lean)) * 0.3 * hash(seed, 3)).Unit
		local curl = (side * cos(bend) + other * sin(bend)) * long * (0.15 + 0.35 * hash(seed, 4))
		local flesh = FLESH[math.floor(hash(seed, 5) * #FLESH) + 1]
		local last
		for k = 0, rings do
			local h = k / rings
			local fat = r * (1.15 - 0.55 * h) * (1 + 0.18 * sin(seed + k * 2.4))
			local mid = from + dir * long * h * 0.9 + curl * h * h
			local ring = {}
			for s = 0, sides - 1 do
				local ang = (s + 0.5 * k) / sides * 2 * pi
				local out = side * cos(ang) + other * sin(ang)
				ring[s + 1] = vertex(mid + out * fat, (out + dir * 0.35 * h).Unit, root:Lerp(flesh, smooth(h * 3)), i)
			end
			for s = 1, if last then sides else 0 do
				quad(last[s], last[s % sides + 1], ring[s % sides + 1], ring[s])
			end
			last = ring
		end
		local tip = vertex(from + dir * long + curl * 1.1, (dir + curl).Unit, flesh:Lerp(DRY, 0.3), i)
		for s = 1, sides do
			table.insert(d.tris, { last[s], last[s % sides + 1], tip })
		end
	end
	plugs = COLS
	local P = base.positions
	for _, i in held.pores do
		local p = P[state.poreAt[i]]
		local fat = 0.7 + 0.6 * hash(i, 6)
		worm(State.alongStrip(p), p.Y, p.X, i, 0.0115 * fat, 0.06 + 0.08 * hash(i, 7), 4, if fine > 0 then 2 else 1, ROOT)
		for k = 1, fine do -- small ones between them: a forest, not a plantation
			local x, y = p.X + (hash(i, 7 + k) - 0.5) * 0.09, p.Y + (hash(i, 9 + k) - 0.5) * 0.09
			if State.stripSpan(x) then
				worm(0.5 + x / (2 * State.STRIP.halfWidth), y, x, i + 500 * k, 0.0075, 0.035 + 0.05 * hash(i, 11 + k), 3, 1, ROOT)
			end
		end
	end
	for _, i in held.heads do
		local p = P[state.blackheads[i].v]
		worm(State.alongStrip(p), p.Y, p.X, i + 1900, 0.022, 0.15 + 0.05 * hash(i, 11), if fine > 0 then 6 else 4, 3, C(74, 52, 38))
	end
	return d, cols
end

-- Column i ends up at the i-th CFrame (of the point cols[i].pos). side = the end it is peeled from.
function NoseStrip.pose(cols, side: number, p: number): { CFrame }
	local out, n, total = table.create(#cols), #cols, cols[#cols].arc
	if p <= 0 then
		for i, c in cols do
			out[i] = CFrame.new(c.pos)
		end
		return out
	end
	-- the line where it lets go: as far across the face as p says, wherever that is along the paper
	local f = 1 + (n - 1) * (if side > 0 then 1 - p else p)
	local i0 = clamp(math.floor(f), 1, n - 1)
	local a, b, k = cols[i0], cols[i0 + 1], f - i0
	local from, front = a.pos:Lerp(b.pos, k), a.arc + (b.arc - a.arc) * k
	local slope = side * (a.slope + (b.slope - a.slope) * k) -- towards the end that is pulled
	local fold = pi - math.min(FOLD + 0.35 * math.max(0, -slope), math.rad(75)) -- it has to clear the nose
	local x, z, gone = from.X, from.Z, 0
	for step = 0, n - 1 do -- outwards from the line
		local i = if side > 0 then i0 + 1 + step else i0 - step
		local c = cols[i]
		if not c then
			break
		end
		local far = math.abs(c.arc - front)
		local mid = (gone + far) / 2
		local turn = slope + (fold - slope) * smooth(mid / CURL)
		x, z = x + side * cos(turn) * (far - gone), z - sin(turn) * (far - gone)
		gone = far
		turn = slope + (fold - slope) * smooth(far / CURL)
		out[i] = CFrame.new(x, c.pos.Y + 0.3 * (from.Z - z), z) * CFrame.Angles(0, side * turn - c.slope, 0) -- (a little up: the camera looks down)
	end
	for i, c in cols do
		out[i] = out[i] or CFrame.new(c.pos)
	end
	return out
end

-- Flat, seen from below, in a frame that looks at the camera (-Z).
local function flat(cols, side: number, i: number): CFrame
	local c, total = cols[i], cols[#cols].arc
	local q = if side > 0 then c.arc - total / 2 else total / 2 - c.arc
	return CFrame.new(-side * q * 0.95, c.pos.Y - 2.74, 0.3 * q * q) * CFrame.Angles(0, side * (pi + math.atan(0.6 * q)) - c.slope, 0)
end

----------------------------------------------------------------------------------------------------

function NoseStrip.new(view)
	local d, cols = NoseStrip.shape(view.state, view.decoded, NoseStrip.FINE[Quality.tier] or 0)
	local built = MeshBuilder.build(d, { name = "NoseStrip", static = true })
	if not built then
		return nil
	end
	local s = view.state.strip
	built.part.CanQuery, built.part.CanTouch, built.part.CastShadow, built.part.DoubleSided = false, false, false, true
	built.part.Material = Enum.Material.Plastic
	built.part.Parent = view.model
	local self = setmetatable({
		view = view, held = s, cols = cols, built = built, bones = {}, side = if s.side == 0 then 1 else s.side, p = s.p, was = {},
		laidAt = view.t, count = #s.pores + #s.heads, gone = false,
	}, NoseStrip)
	self.front = 0
	for i, c in cols do
		self.bones[i], self.bones[#cols + i] = built.bones["Col" .. i], built.bones["Plugs" .. i]
		self.front = math.min(self.front, c.pos.Z)
	end
	self:update(0)
	return self
end

function NoseStrip:setness(): number
	return if self.p > 0 then 1 else clamp((self.view.t - self.laidAt) / State.STRIP.set, 0, 1)
end

function NoseStrip:edge(side: number): Vector3
	local i = if side > 0 then #self.cols else 1
	return self.view:_world(self.view.iHead) * self.at[i].Position
end

function NoseStrip:pulled(): number
	local st, s, n = self.view.state, self.held, 0
	for _, i in s.pores do
		n += if st.pores[i] == 0 then 1 else 0
	end
	for _, i in s.heads do
		n += if st.blackheads[i].out then 1 else 0
	end
	return n
end

function NoseStrip:off()
	if not self.offAt then
		self.offAt, self.from = self.view.t, self.at
		self.p = 1
		Sfx.play("peel_long", self:edge(self.side), 0.8, 1.1)
		Sfx.play("mask_peel", self:edge(self.side), 0.5, 1.4)
	end
end

function NoseStrip:update(dt: number)
	local view, cols = self.view, self.cols
	local head = view:_world(view.iHead)
	local toHead = view:_invOf(view.iHead)
	local s = view.state.strip
	local at
	if self.offAt then
		local t = view.t - self.offAt
		if t > SHOW + DROP then
			self.gone = true
			return self:destroy()
		end
		-- held up to the camera with its underside showing, just in front of the nose
		local camera = Workspace.CurrentCamera
		local eye = if camera then toHead * camera.CFrame.Position else V(0, 4, -4)
		local nose = V(0, 2.8, self.front)
		local fall = math.max(t - SHOW, 0) / DROP
		local front = nose:Lerp(eye, 0.1)
		local look = if camera then toHead.Rotation * camera.CFrame.LookVector else Vector3.zAxis
		local middle = eye + look * ((front - eye):Dot(look)) - front -- to the middle of the screen, if that is near the face
		front += if middle.Magnitude < 0.5 then middle else Vector3.zero
		local hold = CFrame.lookAt(front, eye) * CFrame.new(0, 0.02 * sin(t * 4) - 1.6 * fall * fall, 0) * CFrame.Angles(0.8 * fall, 0.12 * sin(t * 2.6), 0.06 * sin(t * 2.1) + 0.7 * fall)
		local k = smooth(t / 0.45)
		at = table.create(#cols)
		for i in cols do
			at[i] = self.from[i]:Lerp(hold * flat(cols, self.side, i), k)
		end
		self.built.part.Transparency = clamp(fall * 2 - 1, 0, 1)
	else
		if s then
			self.side = if s.side == 0 then self.side else s.side
			local before = self.p
			self.p += (s.p - self.p) * math.min(1, dt * 22) -- a partner's tugs come ten a second
			if math.floor(self.p * 30) > math.floor(before * 30) then -- crackle: plug after plug lets go, everybody hears it
				Sfx.play("pick", head * V(0, 2.8, -1.3), 0.3, (0.75 + 0.75 * self.p) * (0.85 + 0.3 * math.random()))
			end
		end
		at = NoseStrip.pose(cols, self.side, self.p)
		-- what still sticks moves with the skin under it: the nose jiggles, the cheeks dent
		for i, c in cols do
			local along = (i - 1) / (#cols - 1)
			if (if self.side > 0 then 1 - along else along) >= self.p then
				local bone = view.dom[c.v]
				local rel = if bone == view.iHead then at[i] else toHead * view:_world(bone) * at[i]
				at[i] = if view.soft then rel + view.soft:offset(c.v) else rel
			end
		end
	end
	for i in cols do -- the plugs: along with the paper once it is off the skin
		local along = (i - 1) / (#cols - 1)
		at[#cols + i] = if self.offAt or (if self.side > 0 then 1 - along else along) < self.p then at[i] else INSIDE
	end
	self.at = at
	local set = self:setness()
	self.built.part.Color = DAMP:Lerp(DRY, set)
	if not self.offAt then
		self.built.part.Transparency = 0.22 * (1 - set) -- wet paper shows the skin
	end
	self.built.pivot(head)
	for i, bone in self.bones do
		local cf, was = at[i], self.was[i]
		if not was or (cf.Position - was.Position).Magnitude > 5e-4 or cf.RightVector:Dot(was.RightVector) < 0.99999 or cf.UpVector:Dot(was.UpVector) < 0.99999 then
			self.was[i] = cf
			bone.Transform = CFrame.new(-cols[(i - 1) % #cols + 1].pos) * cf
		end
	end
end

function NoseStrip:destroy()
	self.gone = true
	self.built.part:Destroy()
	if self.built.mesh then
		self.built.mesh:Destroy()
	end
end

return NoseStrip
