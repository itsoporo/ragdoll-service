-- MaskSheet: the clay mask as one sheet that is peeled off the face, held in the fingers and thrown away. Private to CustomerView
-- (exposed as view.sheet; nil until the mask has all but set, on a face without a skin image, or on a full memory budget: Skin and
-- Tools then show the flat peel they always had).
-- Contract:
--   MaskSheet.shape(cast, lo, hi, fine, plugs) -> decoded, sh     pure: the painted part of the face as a skinned sheet; sh = its lattice
--   MaskSheet.toward(spots, grab, drag) -> unit                   pure: which way to peel what covers these spots, taken hold of here and dragged so
--   MaskSheet.aim(sh, u, grab)                                    pure: which way it is peeled (u, unit) and the spot it is held at, both in
--                                                                 angles as seen from the middle of the head (MaskSheet.angles)
--   MaskSheet.pose(sh, p, bend) -> { CFrame | false }, Vector3    pure: where each lattice point goes, peeled this far; false = still stuck.
--                                                                 And where the fingers are
--   MaskSheet.new(view) -> sheet | nil                            yields
--   sheet:pull(frac, hand, grab)   peeled this far by a hand at this world point; nil = let go. grab = the point of the skin it took hold of
--   sheet:lay()                all of it back on the face (the wand let go too early)
--   sheet:off()                the op came: whatever is left rips off, it dangles, then it is thrown
--   sheet:carry(hand)          while it dangles: from here. nil = throw it now
--   sheet:edge() -> Vector3    world point the fingers have hold of
--   sheet:update(dt)           `gone` when done
-- One frozen mesh, one part, one draw call. Peeling moves the bones of a lattice laid over the face (about 0.2 studs apart): no mesh is
-- edited, and a frame in which neither the hand nor the skin under it moved writes nothing.
local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Skin = require(script.Parent:WaitForChild("Skin"))

local MaskSheet = {}
MaskSheet.__index = MaskSheet
MaskSheet.MAX_TRIS = 7000
MaskSheet.FINE = { -- by Quality.tier: radians between the sheet's own points and between its bones, share of the plugs drawn
	high = { step = 0.068, bone = 0.23, plugs = 1 },
	mid = { step = 0.085, bone = 0.26, plugs = 1 },
	low = { step = 0.11, bone = 0.31, plugs = 0.5 },
}

local MIDDLE = Vector3.new(0, 2.85, 0) -- of the head, as seen from where every point of the face has a direction of its own
local UNDER, OVER = 0.008, 0.036 -- its two sides, off the skin
local GRIP = 0.7 -- studs from that line the fingers have hold of it at the most: the rest of a long flap hangs free
local CURL = 0.5 -- studs of sheet that bend where it lets go
local ROLL, SAG = 0.45, 0.25 -- beyond that a flap rolls on (radians a stud), and droops when it is pulled sideways
local BOW = 0.1 -- how far the line where it lets go runs ahead under the fingers
local WAYS, NEAR = 32, 14 -- directions to choose from, and how much more the spot that was taken hold of counts than the way it is dragged
local AGAIN, APART = 0.15, 0.35 -- peeled no further than this, taken hold of this far (radians) from there: it starts over from the new spot
local HOLD, THROW = 1.2, 0.85 -- seconds dangling from the fingers at the most, seconds falling
local C, V = Color3.fromRGB, Vector3.new
local WHITE, RIM, BACK = C(255, 255, 255), C(201, 233, 199), C(206, 228, 186)
local PIXELS, PLAIN = 512, 8 -- of its picture (the same layout as the skin's); the corner that is plain white, for what has a colour of its own
local BLANK = Vector2.one * (1 - PLAIN / 2 / PIXELS)
local ROOT, WAX, HEAD = C(186, 134, 70), C(255, 240, 184), C(74, 52, 38)
local clamp, sin, cos, max, min, floor = math.clamp, math.sin, math.cos, math.max, math.min, math.floor
local ZERO = Vector3.zero

local function hash(i: number, k: number): number
	local n = sin(i * 12.9898 + k * 78.233) * 43758.5453
	return n - floor(n)
end
local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

function MaskSheet.angles(p: Vector3): Vector2
	local d = p - MIDDLE
	return Vector2.new(math.atan2(d.X, -d.Z), math.asin(clamp(d.Y / max(d.Magnitude, 1e-6), -1, 1)))
end
local function outward(x: number, y: number): Vector3
	return V(sin(x) * cos(y), sin(y), -cos(x) * cos(y))
end

local BESIDE = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }

-- cast(direction) -> point on the skin, head vertex next to it, coverage 0..1, UV; nil = nothing there.
-- lo, hi = the painted part, in angles. plugs = { { p = point on the skin, dark = blackhead } }.
function MaskSheet.shape(cast, lo: Vector2, hi: Vector2, fine, plugs)
	local size = hi - lo
	local nx, ny = max(4, math.ceil(size.X / fine.step) + 1), max(4, math.ceil(size.Y / fine.step) + 1)
	local kx, ky = max(3, math.ceil(size.X / fine.bone) + 1), max(3, math.ceil(size.Y / fine.bone) + 1)
	local far, near, cover, uvs = table.create(nx * ny, 0), {}, table.create(nx * ny, 0), {} -- distance, head vertex, coverage
	local function id(i: number, j: number): number
		return j * nx + i + 1
	end
	local function angle(i: number, j: number): (number, number)
		return lo.X + size.X * i / (nx - 1), lo.Y + size.Y * j / (ny - 1)
	end
	local known = {}
	for j = 0, ny - 1 do
		for i = 0, nx - 1 do
			local k = id(i, j)
			local p, v, c, uv = cast(outward(angle(i, j)))
			if p then
				far[k], near[k], cover[k], uvs[k] = (p - MIDDLE).Magnitude, v, c, uv
				known[k] = c > 0.25 -- (over an eye it goes on from the skin around it)
			end
		end
		Quality.yieldSlice()
	end
	local edge = {} -- the holes and the outside: level with what is around them, spreading from what is known
	for k, yes in known do
		if yes then
			table.insert(edge, k)
		end
	end
	while #edge > 0 do
		local add = {}
		for _, k in edge do
			for _, o in BESIDE do
				local i, j = (k - 1) % nx + o[1], (k - 1) // nx + o[2]
				local q = id(i, j)
				if i >= 0 and i < nx and j >= 0 and j < ny and not known[q] and not add[q] then
					local sum, n = 0, 0
					for _, u in BESIDE do
						local a, b = i + u[1], j + u[2]
						if a >= 0 and a < nx and b >= 0 and b < ny and known[id(a, b)] then
							sum, n = sum + far[id(a, b)], n + 1
							near[q] = near[q] or near[id(a, b)]
						end
					end
					add[q] = sum / n
				end
			end
		end
		table.clear(edge)
		for k, r in add do
			far[k], known[k] = r, true
			table.insert(edge, k)
		end
		Quality.yieldSlice()
	end
	do -- a clean outline, not one that follows every dab of the brush
		local raw = table.clone(cover)
		for j = 1, ny - 2 do
			for i = 1, nx - 2 do
				local k = id(i, j)
				cover[k] = raw[k] * 0.4 + (raw[k - 1] + raw[k + 1] + raw[k - nx] + raw[k + nx]) * 0.15
			end
		end
	end
	for _ = 1, 3 do -- it spans a crease like a tent, it does not go down into it
		for j = 1, ny - 2 do
			for i = 1, nx - 2 do
				local k = id(i, j)
				far[k] = max(far[k], (far[k - 1] + far[k + 1]) / 2, (far[k - nx] + far[k + nx]) / 2)
			end
		end
	end
	local at, N = table.create(nx * ny), table.create(nx * ny)
	for j = 0, ny - 1 do
		for i = 0, nx - 1 do
			at[id(i, j)] = MIDDLE + outward(angle(i, j)) * far[id(i, j)]
		end
	end
	for j = 0, ny - 1 do
		for i = 0, nx - 1 do
			local x = at[id(min(i + 1, nx - 1), j)] - at[id(max(i - 1, 0), j)]
			local y = at[id(i, min(j + 1, ny - 1))] - at[id(i, max(j - 1, 0))]
			N[id(i, j)] = y:Cross(x).Unit
		end
	end

	local d = { positions = {}, normals = {}, uvs = {}, colors = {}, tags = {}, tris = {}, skin = {}, bones = {} }
	-- the lattice: bone (a, b) is number b * kx + a + 1
	local sh = { kx = kx, ky = ky, lo = lo, size = size, rest = {}, near = {}, used = {}, spots = {}, reach = 0 } -- used = the bones with something on them
	for b = 0, ky - 1 do
		for a = 0, kx - 1 do
			local i, j = a / (kx - 1) * (nx - 1), b / (ky - 1) * (ny - 1)
			local i0, j0 = min(floor(i), nx - 2), min(floor(j), ny - 2)
			local k, x, y = id(i0, j0), i - i0, j - j0
			local p = at[k]:Lerp(at[k + 1], x):Lerp(at[k + nx]:Lerp(at[k + nx + 1], x), y)
			table.insert(sh.rest, p)
			table.insert(sh.near, near[id(floor(i + 0.5), floor(j + 0.5))])
			table.insert(d.bones, { name = "Sheet" .. #sh.rest, position = p })
		end
	end
	local function vertex(i: number, j: number, p: Vector3, n: Vector3, color: Color3, uv: Vector2?): number
		local a, b = i / (nx - 1) * (kx - 1), j / (ny - 1) * (ky - 1)
		local a0, b0 = min(floor(a), kx - 2), min(floor(b), ky - 2)
		local x, y, k = a - a0, b - b0, b0 * kx + a0 + 1
		local ids, weights = {}, {}
		for o, w in { [0] = (1 - x) * (1 - y), [1] = x * (1 - y), [kx] = (1 - x) * y, [kx + 1] = x * y } do
			if w > 1e-3 then
				sh.used[k + o] = true
				table.insert(ids, k + o)
				table.insert(weights, w)
			end
		end
		local v = #d.positions + 1
		d.positions[v], d.normals[v], d.uvs[v], d.colors[v], d.tags[v] = p, n, uv or BLANK, color, "sheet"
		d.skin[v] = { ids = ids, weights = weights }
		return v
	end
	local function tri(a: number, b: number, c: number, out: Vector3)
		local P = d.positions
		table.insert(d.tris, if (P[b] - P[a]):Cross(P[c] - P[a]):Dot(out) > 0 then { a, b, c } else { a, c, b })
	end

	-- a point of the sheet: { its vertex on top, underneath, i, j }. Along the outline it is where the coverage passes one half.
	local points = {}
	local function node(i: number, j: number)
		local k = id(i, j)
		if not points[k] then
			points[k] = {
				vertex(i, j, at[k] + N[k] * (OVER + 0.006 * hash(k, 2)), N[k], WHITE, uvs[k]),
				vertex(i, j, at[k] + N[k] * UNDER, -N[k], BACK:Lerp(RIM, hash(k, 3))), i, j,
			}
			local x, y = angle(i, j)
			table.insert(sh.spots, Vector2.new(x, y))
			sh.reach += far[k]
		end
		return points[k]
	end
	local function crossing(i: number, j: number, i2: number, j2: number)
		local k, k2 = id(i, j), id(i2, j2)
		local key = min(k, k2) * 65536 + max(k, k2)
		if not points[key] then
			local t = clamp((0.5 - cover[k]) / (cover[k2] - cover[k]), 0.05, 0.95)
			local p, n = at[k]:Lerp(at[k2], t), N[k]:Lerp(N[k2], t).Unit
			local x, y = i + (i2 - i) * t, j + (j2 - j) * t
			points[key] = { vertex(x, y, p + n * (OVER - 0.01), n, WHITE, uvs[if cover[k] > cover[k2] then k else k2]), vertex(x, y, p + n * UNDER, -n, RIM), x, y }
		end
		return points[key]
	end
	for j = 0, ny - 2 do
		for i = 0, nx - 2 do
			local odd = (i + j) % 2
			for half = 0, 1 do
				local corners = if odd == 0
					then (if half == 0 then { { i, j }, { i + 1, j }, { i + 1, j + 1 } } else { { i, j }, { i + 1, j + 1 }, { i, j + 1 } })
					else (if half == 0 then { { i, j }, { i + 1, j }, { i, j + 1 } } else { { i + 1, j }, { i + 1, j + 1 }, { i, j + 1 } })
				local ring, cut = {}, {}
				for c, a in corners do
					local b = corners[c % 3 + 1]
					local inA, inB = cover[id(a[1], a[2])] >= 0.5, cover[id(b[1], b[2])] >= 0.5
					if inA then
						table.insert(ring, node(a[1], a[2]))
					end
					if inA ~= inB then
						local x = crossing(a[1], a[2], b[1], b[2])
						table.insert(ring, x)
						table.insert(cut, x)
					end
				end
				local n = N[id(i, j)]
				for c = 3, #ring do
					tri(ring[1][1], ring[c - 1][1], ring[c][1], n)
					tri(ring[1][2], ring[c - 1][2], ring[c][2], -n)
				end
				if #cut == 2 then -- its edge
					local a, b = cut[1], cut[2]
					local P = d.positions
					local middle = ZERO
					for _, r in ring do
						middle += P[r[1]] / #ring
					end
					local out = (P[a[1]] + P[b[1]]) / 2 - middle
					tri(a[1], b[1], b[2], out)
					tri(a[1], b[2], a[2], out)
				end
			end
		end
		Quality.yieldSlice()
	end
	if #sh.spots < 6 then
		return nil, nil -- a dab, not a mask
	end
	sh.reach /= #sh.spots

	for n, plug in plugs do -- what it pulls out of the skin sticks to its underside; until then it points into the head
		if hash(n, 4) > fine.plugs and not plug.dark then
			continue
		end
		local g = MaskSheet.angles(plug.p)
		local i, j = (g.X - lo.X) / size.X * (nx - 1), (g.Y - lo.Y) / size.Y * (ny - 1)
		if i < 0 or j < 0 or i > nx - 1 or j > ny - 1 or cover[id(floor(i + 0.5), floor(j + 0.5))] < 0.5 then
			continue
		end
		local i0, j0 = min(floor(i), nx - 2), min(floor(j), ny - 2)
		local k, x, y = id(i0, j0), i - i0, j - j0
		local inward = -N[id(floor(i + 0.5), floor(j + 0.5))]
		local from = at[k]:Lerp(at[k + 1], x):Lerp(at[k + nx]:Lerp(at[k + nx + 1], x), y) - inward * UNDER
		local side = inward:Cross(Vector3.yAxis).Unit
		local other = inward:Cross(side)
		local r, long = if plug.dark then 0.022 else 0.011 + 0.006 * hash(n, 5), if plug.dark then 0.12 else 0.03 + 0.05 * hash(n, 6)
		local tip = vertex(i, j, from + inward * long + (side * (hash(n, 7) - 0.5) + other * (hash(n, 8) - 0.5)) * long * 0.8, inward, WAX)
		local ring = {}
		for s = 0, 2 do
			local out = side * cos(s * 2.0944) + other * sin(s * 2.0944)
			ring[s + 1] = vertex(i, j, from + out * r, (out + inward * 0.3).Unit, if plug.dark then HEAD else ROOT)
		end
		for s = 1, 3 do
			tri(ring[s], ring[s % 3 + 1], tip, d.normals[ring[s]] + d.normals[ring[s % 3 + 1]])
		end
	end
	return d, sh
end

-- A right-handed frame on the head: X across the pull, Y along it, Z out of the face.
local function frame(n: Vector3, along: Vector3): (Vector3, Vector3)
	local u = (along - n * along:Dot(n)).Unit
	return u:Cross(n), u
end

-- It lets go along a line that starts at the far end from u, and the hand has to be at that end: near the rim the drag only tilts the
-- line, in the middle it decides alone. As seen from the front: the cheeks turn away long before the mask ends beside the ears.
function MaskSheet.toward(spots, grab: Vector2, drag: Vector2): Vector2
	local flat, at, deep, least = {}, outward(grab.X, grab.Y), {}, 0.5
	for i, g in spots do
		flat[i] = outward(g.X, g.Y)
	end
	for i = 0, WAYS - 1 do
		local u = V(cos(i * 2 * math.pi / WAYS), sin(i * 2 * math.pi / WAYS), 0)
		local first, last = math.huge, -math.huge
		for _, p in flat do
			local s = p:Dot(u)
			first, last = min(first, s), max(last, s)
		end
		deep[i] = max(0, at:Dot(u) - first) / max(last - first, 1e-3) -- how far behind the hand it would start, 0..1
		least = min(least, deep[i])
	end
	local best, most = nil, -math.huge
	for i = 0, WAYS - 1 do
		local u = Vector2.new(cos(i * 2 * math.pi / WAYS), sin(i * 2 * math.pi / WAYS))
		local good = max(0, u:Dot(drag)) - NEAR * (1 - 2 * least) ^ 2 * deep[i] -- (pulled outwards it comes off all the same)
		if good > most then
			best, most = u, good
		end
	end
	return best
end

function MaskSheet.aim(sh, u: Vector2, grab: Vector2)
	local mid = sh.lo + sh.size / 2
	sh.u, sh.normal = u, outward(mid.X, mid.Y)
	local n = sh.normal
	local east = V(cos(mid.X), 0, sin(mid.X))
	sh.across, sh.along = frame(n, east * u.X + east:Cross(n) * u.Y)
	local side = Vector2.new(-u.Y, u.X)
	local first, last, wide = math.huge, -math.huge, 0
	for _, g in sh.spots do
		first = min(first, g:Dot(u))
	end
	sh.s, sh.a, sh.back, sh.lat, sh.g = {}, {}, {}, {}, {}
	local best = math.huge
	for k, p in sh.rest do
		local a, b = (k - 1) % sh.kx, (k - 1) // sh.kx
		local g = sh.lo + Vector2.new(sh.size.X * a / (sh.kx - 1), sh.size.Y * b / (sh.ky - 1))
		local out = (p - MIDDLE).Unit
		local x, y = frame(out, sh.along)
		sh.g[k], sh.s[k], sh.a[k], sh.lat[k] = g, g:Dot(u), (g - grab):Dot(side), (p - MIDDLE):Dot(sh.across)
		sh.back[k] = CFrame.fromMatrix(ZERO, x, y, out):Inverse()
		local off = math.abs(sh.s[k] - first) + 0.5 * math.abs(sh.a[k])
		if sh.used[k] then
			last, wide = max(last, sh.s[k]), max(wide, math.abs(sh.a[k])) -- (peeled all the way, no bone may hold a corner back)
			if off < best then -- the fingers are here
				best, sh.edge = off, k
			end
		end
	end
	sh.first, sh.length, sh.wide = first, last - first, wide
	sh.line = side * grab:Dot(side) -- (where the fingers go along)
	sh.lineLat = (sh.rest[sh.edge] - MIDDLE):Dot(sh.across)
end

-- The skin (smoothed: the lattice) at an angle.
local function surface(sh, x: number, y: number): Vector3
	local a = clamp((x - sh.lo.X) / sh.size.X, 0, 1) * (sh.kx - 1)
	local b = clamp((y - sh.lo.Y) / sh.size.Y, 0, 1) * (sh.ky - 1)
	local a0, b0 = min(floor(a), sh.kx - 2), min(floor(b), sh.ky - 2)
	local k, R = b0 * sh.kx + a0 + 1, sh.rest
	return R[k]:Lerp(R[k + 1], a - a0):Lerp(R[k + sh.kx]:Lerp(R[k + sh.kx + 1], a - a0), b - b0)
end

local BENDS = 12
-- bend = { fold = how far the flap is folded back (radians), lean = how much it swings across, pull = how hard it is pulled, 0..1 }
function MaskSheet.pose(sh, p: number, bend): ({ any }, Vector3)
	local out, front = table.create(#sh.rest, false), sh.first + (sh.length + BOW * sh.wide * sh.wide + 0.01) * p
	if p <= 0 then
		return out, sh.rest[sh.edge]
	end
	-- the way the flap runs from the line where it lets go: { back along the face, out of it, angle }
	local path, px, py = { { 0, 0, 0 } }, 0, 0
	for i = 1, BENDS do
		local a = bend.fold * smooth((i - 0.5) / BENDS)
		px, py = px + cos(a) * CURL / BENDS, py + sin(a) * CURL / BENDS
		path[i + 1] = { px, py, bend.fold * smooth(i / BENDS) }
	end
	local cf, sf = cos(bend.fold), sin(bend.fold)
	local droop = Vector3.yAxis * (SAG * math.abs(sh.across.Y))
	local thin, u, along, across = 1 + 0.12 * bend.pull, sh.u, sh.along, sh.across
	-- a point of the sheet that lay at the angle g, `off` behind the line: where it is, and its frame
	local function place(g: Vector2, off: number, lat: number): (Vector3, Vector3, Vector3, number)
		local from = surface(sh, g.X + u.X * off, g.Y + u.Y * off)
		local d = off * sh.reach * thin
		local n = (from - MIDDLE).Unit:Lerp(sh.normal, 0.6 * smooth(d / 1.2)).Unit -- it flattens the longer it gets
		local _, y = frame(n, along)
		local bx, by, a
		if d >= CURL then
			local last = path[BENDS + 1]
			a = bend.fold + ROLL * (d - CURL)
			bx, by = last[1] + (sin(a) - sf) / ROLL, last[2] + (cf - cos(a)) / ROLL
		else
			local i = floor(d / CURL * BENDS)
			local q, r, t = path[i + 1], path[i + 2], d / CURL * BENDS - i
			bx, by, a = q[1] + (r[1] - q[1]) * t, q[2] + (r[2] - q[2]) * t, q[3] + (r[3] - q[3]) * t
		end
		local at = from - y * bx + n * by
		local want = lat * (1 - 0.2 * smooth(d / 1.4)) + bend.lean * d -- as wide as it was, gathered a little towards the fingers
		local free = max(0, d - GRIP)
		return at + across * ((want - (at - MIDDLE):Dot(across)) * smooth(d / CURL)) - droop * (free * free / (1 + 0.3 * free)), n, y, a
	end
	for k, s in sh.s do
		local off = front - BOW * sh.a[k] * sh.a[k] - s
		if off > 0 then
			local at, n, y, a = place(sh.g[k], off, sh.lat[k])
			local ca, sa = cos(a), sin(a)
			out[k] = CFrame.fromMatrix(at, y:Cross(n), y * ca - n * sa, n * ca + y * sa) * sh.back[k]
		end
	end
	local rim = sh.s[sh.edge]
	front = max(front, rim)
	local off = min(front - rim, GRIP / sh.reach)
	return out, (place(sh.line + u * (front - off), off, sh.lineLat))
end

-- Dangling from the fingers at `top` (a frame: X across, Y down the sheet, Z = the way its painted side looks).
local function hang(sh, top: CFrame): { CFrame }
	local out = {}
	local mid = CFrame.fromMatrix(ZERO, sh.across, sh.along, sh.normal)
	for k, p in sh.rest do
		local v = (sh.s[k] - sh.first) * sh.reach
		local x = sh.lat[k] - sh.lat[sh.edge]
		local deep = 0.45 * ((p - MIDDLE):Dot(sh.normal) - sh.reach) + 0.1 * v * v
		local gather = 0.55 + 0.45 * smooth(v / 0.9)
		local own = mid:Inverse() * sh.back[k]:Inverse()
		out[k] = top * CFrame.new(x * gather, v, deep) * CFrame.identity:Lerp(own, 0.45) * sh.back[k]
	end
	return out
end

----------------------------------------------------------------------------------------------------

-- Its painted side, in the skin's own layout so that the cracks stay where they were: drawn once, the same for every face. Yields.
local picture = nil
local function paint(box)
	if picture then
		return picture
	end
	local ok, img = pcall(AssetService.CreateEditableImage, AssetService, { Size = Vector2.new(PIXELS, PIXELS) })
	if not ok or not img then
		return nil
	end
	local pixels = buffer.create(PIXELS * PIXELS * 4)
	buffer.fill(pixels, 0, 255)
	for y = floor(PIXELS * box[2]), floor(PIXELS * box[4]) do
		for x = floor(PIXELS * box[1]), floor(PIXELS * box[3]) do
			local r, g, b = Skin.maskTexel(x, y)
			buffer.writeu32(pixels, (y * PIXELS + x) * 4, bit32.bor(floor(r * 255), bit32.lshift(floor(g * 255), 8), bit32.lshift(floor(b * 255), 16), 0xFF000000))
		end
		Quality.yieldSlice()
	end
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(PIXELS, PIXELS), pixels)
	picture = picture or MeshBuilder.freeze(Content.fromObject(img))
	img:Destroy()
	return picture
end

local STUCK = { face = true, nose = true, lip = true }
local SKIN = { face = true, nose = true, lip = true, lid = true, eye = true, eyewhite = true, pupil = true, scalp = true, ear = true }

function MaskSheet.new(view)
	local st, skin, d = view.state, view.skin, view.decoded
	local P, T, UV = d.positions, d.tags, d.uvs
	local lo, hi = Vector2.one * 9, Vector2.one * -9
	for _, v in st.face do
		local g = MaskSheet.angles(P[v])
		lo, hi = lo:Min(g), hi:Max(g)
	end
	lo, hi = (lo - Vector2.one * 0.14):Max(Vector2.new(-1.75, -1.05)), (hi + Vector2.one * 0.14):Min(Vector2.new(1.75, 1.15))
	if hi.X - lo.X < 0.3 or hi.Y - lo.Y < 0.3 then
		return nil
	end
	local function cast(dir: Vector3)
		if view.dead then
			return nil
		end
		local from = MIDDLE + dir * 1.8
		for _ = 1, 4 do -- past the brows and the clothes
			local face, p, bary, a, b, c = view.mesh:RaycastLocal(from, -dir * 1.7)
			if not face then
				return nil
			end
			local ia, ib, ic = view.idToIndex[a], view.idToIndex[b], view.idToIndex[c]
			if SKIN[T[ia]] then
				local uv = UV[ia] * bary.X + UV[ib] * bary.Y + UV[ic] * bary.Z
				return p, if bary.X >= bary.Y and bary.X >= bary.Z then ia elseif bary.Y >= bary.Z then ib else ic, if STUCK[T[ia]] then skin:maskAt(uv) else 0, uv
			end
			from = p - dir * 0.004
		end
		return nil
	end
	local plugs = {}
	for i, left in st.pores do
		if left > 0 then
			table.insert(plugs, { p = P[st.poreAt[i]] })
		end
	end
	for _, b in st.blackheads do
		if not b.out then
			table.insert(plugs, { p = P[b.v], dark = true })
		end
	end
	local shaped, sh = MaskSheet.shape(cast, lo, hi, MaskSheet.FINE[Quality.tier] or MaskSheet.FINE.low, plugs)
	if not shaped or view.dead then
		return nil
	end
	local art = paint({ 0.1, 0.1, 0.9, 0.7 }) -- all of the face, whatever is painted today
	if not art then
		return nil
	end
	local built = MeshBuilder.build(shaped, { name = "MaskSheet", static = true })
	if not built then
		return nil
	end
	local part = built.part
	part.CanQuery, part.CanTouch, part.CastShadow, part.DoubleSided = false, false, false, true
	part.Material, part.Transparency = Enum.Material.Rubber, 1 -- like the skin; not seen until it is pulled
	part.TextureContent = art
	part.Parent = view.model
	local self = setmetatable({
		view = view, sh = sh, built = built, bones = {}, was = {}, ride = {}, rides = {}, moved = {}, at = {},
		p = 0, goal = 0, slip = false, shown = false, gone = false, calm = GuiService.ReducedMotionEnabled,
		bend = { fold = 1.9, lean = 0, pull = 0 }, foldV = 0, leanV = 0, tug = 0,
	}, MaskSheet)
	for k, v in sh.near do
		self.bones[k] = built.bones["Sheet" .. k] -- nil where nothing hangs on it
		if self.bones[k] then
			self.ride[k] = if STUCK[T[v]] then view.dom[v] else view.iHead -- (not on a lid: they blink)
			self.rides[self.ride[k]] = true
		end
	end
	return self
end

function MaskSheet:_head(world: Vector3): Vector3
	return self.view:_invOf(self.view.iHead) * world
end

-- Which way: from the spot that was taken hold of, and with the pull.
function MaskSheet:_start(drag: Vector2)
	local sh = self.sh
	MaskSheet.aim(sh, MaskSheet.toward(sh.spots, self.grab, if drag.Magnitude > 0.02 then drag.Unit else Vector2.zero), self.grab)
	self.p, self.flap, self.again, self.grip = 0, nil, false, sh.rest[sh.edge]
	if not self.shown then
		self.shown = true
		self.thin = 1 - self.view.skin.drawn.mask -- as see-through as it is on the face
		self.built.part.Transparency = self.thin
		self.view.skin:lift()
	end
end

function MaskSheet:pull(frac: number?, hand: Vector3?, grab: Vector3?)
	if self.offAt then
		return
	end
	local fresh = not self.held
	self.held = frac ~= nil
	if not frac or not hand then
		return
	end
	local h = self:_head(hand)
	if fresh and grab then
		local g = MaskSheet.angles(self:_head(grab)) -- (not the hand's: that is in front of the face, and seen from above it looks higher)
		self.again = self.shown and self.p < AGAIN and (g - self.grab).Magnitude > APART
		if self.again or not self.shown then
			self.grab, self.from = g, h
		end
	end
	if not self.shown or self.again then
		self.from = self.from or h
		self.grab = self.grab or MaskSheet.angles(h)
		local drag = Vector2.new(h.X - self.from.X, h.Y - self.from.Y)
		if drag.Magnitude > 0.07 or frac > 0.06 and not self.shown then
			self:_start(drag)
		end
	end
	self.hand, self.goal, self.laying = h, clamp(frac, 0, 1), false
end

function MaskSheet:lay()
	self.goal, self.held, self.laying = 0, false, self.shown
	if not self.shown then
		self.grab, self.from, self.hand = nil, nil, nil
	end
end

function MaskSheet:off()
	if self.offAt then
		return
	end
	if not self.shown then -- a partner's: nobody here saw it begin
		self.grab = self.sh.lo + self.sh.size * Vector2.new(0.5, 0.95) -- (the op does not say where from)
		self:_start(Vector2.zero)
	end
	self.offAt, self.goal, self.laying = self.view.t, 1, false
	self.carried = if self.held and self.hand then self.view:_world(self.view.iHead) * self.hand else nil
	Sfx.play("peel_long", self:edge(), 0.9, 1)
end

function MaskSheet:edge(): Vector3
	if self.top then
		return self.top
	end
	return self.view:_world(self.view.iHead) * (self.grip or self.from or self.sh.rest[1])
end

function MaskSheet:carry(hand: Vector3?)
	if hand then
		self.carried = hand
	elseif self.hangAt and not self.thrownAt then
		self.thrownAt = self.view.t
	elseif not self.hangAt then
		self.carried, self.letGo = nil, true
	end
end

function MaskSheet:_write(k: number, cf: CFrame)
	local was = self.was[k]
	self.at[k] = cf
	if not was or (cf.Position - was.Position).Magnitude > 7e-4 or cf.RightVector:Dot(was.RightVector) < 0.99998 or cf.UpVector:Dot(was.UpVector) < 0.99998 then
		self.was[k] = cf
		self.bones[k].Transform = CFrame.new(-self.sh.rest[k]) * cf
	end
end

function MaskSheet:_peel(dt: number)
	local view, sh, bend = self.view, self.sh, self.bend
	local before = self.p
	if self.offAt then -- the rest rips off, faster and faster
		self.rip = (self.rip or 0.6) + dt * 7
		self.p = min(1, self.p + self.rip * dt)
	elseif self.goal < self.p then
		self.p += (self.goal - self.p) * min(1, dt * 9)
		self.p = if self.p < 0.004 then 0 else self.p
	else -- it sticks, then a bit of it lets go at once
		self.slip = self.calm or self.goal - self.p > (if self.slip then 0.002 else 0.02)
		if self.slip then
			self.p += (self.goal - self.p) * min(1, dt * 20)
		end
	end
	if floor(self.p * 26) > floor(before * 26) then
		Sfx.play("pick", self:edge(), 0.22, (0.7 + 0.6 * self.p) * (0.85 + 0.3 * math.random()))
	end
	if self.laying and self.p == 0 then
		self.laying, self.shown, self.grab, self.from, self.hand, self.grip, self.flap = false, false, nil, nil, nil, nil, nil
		self.built.part.Transparency = 1
		view.skin:unlift()
		return
	end
	-- the flap: folded over the hand's way while it is pulled, hanging where its weight takes it when not
	if self.hand then
		self.tug = clamp((self.hand - (self.handWas or self.hand)).Magnitude / max(dt, 1e-3) / 5, self.tug - dt * 3, 1)
		self.handWas = self.hand
	end
	local held = self.held or self.offAt
	local fold = if held then 2.15 + 0.35 * self.tug else 1.75 - 0.6 * sh.u.Y
	local lean = 0
	if held and self.hand then
		local flap = max(0.4, self.p * sh.length * sh.reach)
		lean = clamp(((self.hand - MIDDLE):Dot(sh.across) - sh.lat[sh.edge]) / flap, -0.4, 0.4)
	end
	local fold0, lean0, pull0 = bend.fold, bend.lean, bend.pull
	if self.calm then
		bend.fold += (fold - bend.fold) * min(1, dt * 8)
		bend.lean += (lean - bend.lean) * min(1, dt * 8)
	else -- loose springs: it flops
		local h = min(dt, 1 / 30)
		self.foldV += ((fold - bend.fold) * 170 - self.foldV * 9) * h
		self.leanV += ((lean - bend.lean) * 130 - self.leanV * 8) * h
		bend.fold += self.foldV * h
		bend.lean += self.leanV * h
	end
	bend.pull += (self.tug - bend.pull) * min(1, dt * 10)
	if self.p ~= before or math.abs(bend.fold - fold0) + math.abs(bend.lean - lean0) + math.abs(bend.pull - pull0) > 5e-4 or not self.flap then
		self.flap, self.grip = MaskSheet.pose(sh, self.p, bend)
		for k in self.bones do
			if self.flap[k] then
				self:_write(k, self.flap[k])
			end
		end
	end
	-- what still sticks goes along with the skin under it: the jaw, the lips, the jelly
	local head, soft = view:_invOf(view.iHead), view.soft
	local loose = soft and soft.core.awakeN > 0
	local moved = self.flap ~= self.last or loose
	self.last = self.flap
	local rides = self.rides
	for bone in rides do
		local rel = if bone == view.iHead then CFrame.identity else head * view:_world(bone)
		local was = self.moved[bone]
		if not was or (rel.Position - was.Position).Magnitude > 7e-4 or rel.UpVector:Dot(was.UpVector) < 0.99998 then
			self.moved[bone], moved = rel, true
		end
	end
	if moved then
		for k in self.bones do
			if not self.flap[k] then
				local v = sh.near[k]
				local cf = self.moved[self.ride[k]] * CFrame.new(sh.rest[k])
				self:_write(k, if loose then cf + soft:offset(v) else cf)
			end
		end
	end
	self.built.pivot(view:_world(view.iHead))
	if self.p >= 1 then
		self:_dangle()
	end
end

-- Off: from here on it is in the salon, not on the head.
function MaskSheet:_dangle()
	local view, sh = self.view, self.sh
	self.hangAt = view.t
	self.base = view:_world(view.iHead)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else self.base * V(0, 3, -5)
	local from = if self.carried then self:edge() else self.base * (MIDDLE + V(0, -0.3, -1.1)) -- a partner's hand is not known: under the nose
	local top = (self.carried or from) + (eye - from).Unit * 0.45
	local look = V(from.X - eye.X, 0, from.Z - eye.Z).Unit -- the painted side looks away from the camera: the underside is the thing to see
	local down = -Vector3.yAxis
	self.top, self.pivotAt, self.ahead = top, top, top - (self.carried or from)
	self.drift = ZERO
	self.start = table.clone(self.at)
	self.goalAt = hang(sh, self.base:Inverse() * CFrame.fromMatrix(top, down:Cross(look), down, look))
end

function MaskSheet:_loose(dt: number)
	local view = self.view
	local t = view.t - self.hangAt
	local k = smooth(t / 0.3)
	if not self.hung then
		for i in self.bones do
			self:_write(i, self.start[i]:Lerp(self.goalAt[i], k))
		end
		self.hung = k >= 1
	end
	if self.carried and not self.thrownAt then
		local step = (self.carried + self.ahead - self.top) * min(1, dt * 14)
		self.top += step
		self.drift = self.drift:Lerp(step / max(dt, 1e-3), min(1, dt * 8))
	else
		self.drift = self.drift:Lerp(ZERO, min(1, dt * 3))
	end
	if not self.thrownAt and (t > HOLD or (self.letGo and t > 0.35)) then
		self.thrownAt = view.t
	end
	local cf = CFrame.new(self.top)
	local camera = Workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
	if not self.calm then
		cf *= CFrame.fromAxisAngle(right:Cross(Vector3.yAxis), clamp(self.drift:Dot(right) * 0.12, -0.6, 0.6) + 0.05 * sin(t * 7))
	end
	if self.thrownAt then
		local f = view.t - self.thrownAt
		if f > THROW then
			return self:destroy()
		end
		if not self.throw then
			local side = if self.drift:Dot(right) < -0.4 then -1 else 1
			self.throw = right * side
			Sfx.play("whoosh", self.top, 0.35, 0.9)
		end
		if self.calm then
			self.built.part.Transparency = self.thin + (1 - self.thin) * smooth(f / 0.35)
		else
			cf = CFrame.new(self.throw * 3.4 * f + V(0, 1.8 * f - 8 * f * f, 0)) * cf * CFrame.fromAxisAngle(self.throw:Cross(Vector3.yAxis), -2.6 * f) * CFrame.Angles(0, 1.8 * f, 0)
			self.built.part.Transparency = self.thin + (1 - self.thin) * smooth((f - THROW + 0.25) / 0.25)
		end
	end
	self.built.pivot(cf * CFrame.new(-self.pivotAt) * self.base)
end

function MaskSheet:update(dt: number)
	if self.gone or not self.shown then
		return
	elseif self.hangAt then
		self:_loose(dt)
	else
		self:_peel(dt)
	end
end

function MaskSheet:destroy()
	self.gone = true
	self.built.part:Destroy()
	if self.built.mesh then
		self.built.mesh:Destroy()
	end
end

return MaskSheet
