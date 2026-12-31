-- Variety: turns Shared.Looks traits into a distinct character at build time (client only).
--   Variety.morph(decoded, seed, look, name) -> copy of decoded with deformed positions/normals/bones, plus
--     .looks (traits, face by Shared.Faces), .base (the undeformed head) and .points (noseTip, underNose on this face).
--     Feed it to MeshBuilder/Skin/Hair; keep CustomerState on the base head so cells and scoring match the server exactly. Raycasts hit the built (morphed) mesh.
--   Variety.paint(skin, decoded, state, look) -> shirt pattern, clean skin on bald patches, painted stubble, Faces' marks.
-- The map is position-only (except brow shells), so twin vertices on UV seams stay welded.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Looks = require(Shared:WaitForChild("Looks"))
local Faces = require(Shared:WaitForChild("Faces"))
local Points = require(Shared:WaitForChild("ReactionRules")).POINTS
local Quality = require(script.Parent:WaitForChild("Quality"))

local Variety = {}

local clamp, exp, sqrt, rad, abs, floor, min, max = math.clamp, math.exp, math.sqrt, math.rad, math.abs, math.floor, math.min, math.max
local V = Vector3.new

local function smooth(e0: number, e1: number, x: number): number
	local t = clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function bell(x: number, c: number, s: number): number
	local d = (x - c) / s
	return exp(-d * d)
end

-- Landmarks of the base head (HeadData / rig.json, studs, data space).
local EYE_C = { V(-0.36, 3.06, -0.83), V(0.36, 3.06, -0.83) }
local EAR_R = { V(-0.98, 2.95, 0.1), V(0.98, 2.95, 0.1) }
local CHEEK_C = { V(-0.62, 2.62, -0.55), V(0.62, 2.62, -0.55) }
local HEAD_PIVOT = V(0, 2.0, 0.05)
local BROW_C = { V(-0.4, 3.545, 0), V(0.4, 3.545, 0) }

local function makeMap(t, scale: Vector3)
	local f, eyes, ears, brows, body = t.face, t.eyes, t.ears, t.brows, t.body
	local eS = eyes.size - 1
	local earS, earA = ears.size - 1, rad(ears.out)
	local tilt = math.tan(rad(brows.tilt))
	local bLen = brows.len * (if brows.uni then 1.3 else 1)
	local mouthK = t.mouth - 1
	local sh = body.shoulders - 1

	return function(p: Vector3, tag: string?): Vector3
		local x, y, z = p.X, p.Y, p.Z
		if tag == "brow" then -- own shells: reshape freely, then slide along the forehead
			local s = if x < 0 then -1 else 1
			local c = BROW_C[if s < 0 then 1 else 2]
			local dx, dy = (x - c.X) * bLen, (y - c.Y) * brows.thick
			local u = clamp(dx / 0.32, -1, 1)
			dy += brows.arch * (1 - u * u) + dx * tilt * s -- arch, then tilt (inner end down = cross)
			local nx = c.X + dx + (if brows.uni then -0.07 * s else 0)
			local ny = c.Y + dy + brows.raise
			z += 0.5 * (nx * nx - x * x) + 0.69 * (ny - y) -- forehead curves back to the sides and upwards
			x, y = nx, ny
		end
		-- Local features: displacements are summed from the same input point (no compounding, so no folds;
		-- checked with every trait at its extreme: Jacobian determinant stays > 0.19 on every vertex).
		local X, Y, Z = x, y, z
		-- eyes: size about each eyeball centre plus spacing; sockets, lids and pupils move together
		for i = 1, 2 do
			local c = EYE_C[i]
			local w = 1 - smooth(0.3, 0.62, sqrt((X - c.X) ^ 2 + (Y - c.Y) ^ 2 + (Z - c.Z) ^ 2))
			if w > 0 then
				x += ((X - c.X) * eS + eyes.spacing * (if i == 1 then -1 else 1)) * w
				y += (Y - c.Y) * eS * w
				z += (Z - c.Z) * eS * w
			end
		end
		-- ears: scale about the root, swing the outer part (front edge) outwards
		for i = 1, 2 do
			local c, s = EAR_R[i], if i == 1 then -1 else 1
			local fo = 1 - smooth(0.25, 0.5, sqrt((X - c.X) ^ 2 + (Y - c.Y) ^ 2 + (Z - c.Z) ^ 2))
			local w = fo * smooth(0.86, 0.97, abs(X))
			if w > 0 then
				local k = 1 + earS * w
				local rx, ry, rz = (X - c.X) * k, (Y - c.Y) * k, (Z - c.Z) * k + c.Z - 0.28
				local a = -earA * s * fo * smooth(1.0, 1.12, abs(X))
				local ca, sa = math.cos(a), math.sin(a)
				x += c.X + rx * ca + rz * sa - X
				y += c.Y + ry - Y
				z += 0.28 - rx * sa + rz * ca - Z
			end
		end
		-- mouth width (lips, teeth rows, corners)
		do
			local dx, dy, dz = X / 0.62, (Y - 2.47) / 0.38, (Z + 0.6) / 0.6
			x += X * mouthK * (1 - smooth(0.7, 1.1, sqrt(dx * dx + dy * dy + dz * dz)))
		end
		-- chubby cheeks: bulge away from the head axis
		if f.cheek > 0 then
			for i = 1, 2 do
				local c = CHEEK_C[i]
				local g = exp(-((X - c.X) ^ 2 + (Y - c.Y) ^ 2 + (Z - c.Z) ^ 2) / 0.078)
				local r = Vector2.new(X, Z - 0.05)
				if g > 0.01 and r.Magnitude > 1e-3 then
					r = r.Unit * f.cheek * g
					x, z = x + r.X, z + r.Y
				end
			end
		end
		-- chin drop / jut (front of the lower face only; neck below 1.75 untouched)
		do
			local w = smooth(2.3, 2.0, y) * smooth(1.75, 2.0, y) * smooth(-0.2, -0.6, z)
			y -= f.chinDrop * w
			z -= f.chinJut * w
		end
		-- jaw and forehead width
		x *= 1 + f.jaw * bell(y, 2.25, 0.32) * smooth(1.7, 2.05, y) + f.forehead * bell(y, 3.7, 0.35)
		-- whole head (order.look.scale), pivot at the chin, fading out down the neck
		do
			local w = smooth(1.55, 2.05, y)
			x = HEAD_PIVOT.X + (x - HEAD_PIVOT.X) * (1 + (scale.X - 1) * w)
			y = HEAD_PIVOT.Y + (y - HEAD_PIVOT.Y) * (1 + (scale.Y - 1) * w)
			z = HEAD_PIVOT.Z + (z - HEAD_PIVOT.Z) * (1 + (scale.Z - 1) * w)
		end
		-- body: a barber's cape. The egg-shaped bust becomes sloping shoulders that flare to a hem over the lap
		-- (an egg in a striped shirt read as a melon, playtest r1)
		x *= 1 + sh * smooth(1.62, 1.3, y)
		if tag == "torso" and y < 1.5 then
			local down = 1 - clamp(y / 1.45, 0, 1)
			local f = (0.72 + 0.2 * smooth(0, 0.35, down) + 0.7 * smooth(0.45, 1, down)) * (1 + body.belly * 0.6 * bell(y, 0.6, 0.5))
			x, z = x * f, (z - 0.05) * f * 1.08 + 0.05
		end
		return V(x, y, z)
	end
end

-- Brows sit right over the eyelids, whatever the eyes, the brow and the head are like: up on the forehead every fringe hid
-- them (playtest). On average BROW_GAP studs above the lid; beside it an end dips no lower than this over the
-- middle of the eye (by the nose the skin falls away behind it).
local BROW_GAP, BY_NOSE, BY_TEMPLE = 0.05, 0.28, 0.18
local function lowerBrows(decoded, t, map, eyes: { Vector3 }, scale: Vector3)
	local top = { -math.huge, -math.huge } -- of either lid
	for v, tag in decoded.tags do
		if tag == "lid" then
			local q = map(decoded.positions[v], tag)
			local i = if decoded.positions[v].X < 0 then 1 else 2
			top[i] = max(top[i], q.Y)
		end
	end
	local free = math.huge -- studs between a brow and the lid under it
	for v, tag in decoded.tags do
		if tag == "brow" then
			local q = map(decoded.positions[v], tag)
			local i = if decoded.positions[v].X < 0 then 1 else 2
			local r = top[i] - eyes[i].Y
			local least = if abs(q.X) < abs(eyes[i].X) then BY_NOSE else BY_TEMPLE
			free = min(free, q.Y - eyes[i].Y - max(least * scale.Y, sqrt(max(0, r * r - (q.X - eyes[i].X) ^ 2))))
		end
	end
	t.brows.raise += (BROW_GAP + t.brows.raise - free) / scale.Y
end

local EPS = 0.01
local EX, EY, EZ = V(EPS, 0, 0), V(0, EPS, 0), V(0, 0, EPS)

function Variety.morph(decoded, seed: number, look, name: string?)
	local t = Faces.traits(Looks.get(seed), look, name or tostring(seed))
	t.eyes.size = max(0.76, t.eyes.size * 0.9) -- the base head's eyes read as huge (playtest); 0.76 = smallest checked for folds
	local scale = if look and typeof(look.scale) == "Vector3" then look.scale else Vector3.one
	local warp, fit = Faces.warp(t), makeMap(t, scale)
	local eyeAt, eyeTo = {}, {}
	for i, c in EYE_C do
		eyeAt[i] = warp(c)
		eyeTo[i] = fit(eyeAt[i])
	end
	-- eyeballs and lids turn rigidly on their bones, so they stay spheres on a stretched head: turned ellipsoids cut each other
	local round = t.eyes.size * (scale.X * scale.Y * scale.Z) ^ (1 / 3)
	local function map(p: Vector3, tag: string?): Vector3
		if tag == "lid" or tag == "eye" or tag == "eyewhite" or tag == "pupil" then -- stay round: bent by the nose, shut lids left a gap
			local i = if p.X < 0 then 1 else 2
			return eyeTo[i] + (warp(p, tag) - eyeAt[i]) * round
		end
		return fit(warp(p, tag), tag)
	end
	lowerBrows(decoded, t, map, eyeTo, scale)
	local P, N, T = decoded.positions, decoded.normals, decoded.tags
	local np, nn = table.create(#P), table.create(#P)
	for i, p in P do
		local tag = T[i]
		local q = map(p, tag)
		-- normal through the inverse-transpose Jacobian (finite differences)
		local a, b, c = map(p + EX, tag) - q, map(p + EY, tag) - q, map(p + EZ, tag) - q
		local n = N[i]
		local m = b:Cross(c) * n.X + c:Cross(a) * n.Y + a:Cross(b) * n.Z
		np[i], nn[i] = q, if m.Magnitude > 1e-12 then m.Unit else n
		if i % 256 == 0 then
			Quality.yieldSlice()
		end
	end
	local bones = table.create(#decoded.bones)
	for i, b in decoded.bones do
		local tag = if string.sub(b.name, 1, 4) == "Brow" then "brow" else nil
		bones[i] = { name = b.name, parent = b.parent, position = map(b.position, tag) }
	end
	local out = table.clone(decoded)
	out.positions, out.normals, out.bones = np, nn, bones
	out.looks, out.base = t, decoded
	out.points = { noseTip = map(Points.noseTip), underNose = map(Points.underNose) }
	-- eyes are a few texels wide in the atlas and rendered as blocks: point each flat-coloured eye part at its own solid
	-- patch instead (Skin fills it), so the mesh edge draws a crisp iris and pupil
	local lo = Vector2.one
	for v, tag in T do
		if tag == "eye" or tag == "eyewhite" or tag == "pupil" then
			lo = lo:Min(decoded.uvs[v])
		end
	end
	out.uvs, out.solid = table.clone(decoded.uvs), {}
	for i, tag in { "eye", "eyewhite", "pupil" } do
		local px = Vector2.new(math.floor(lo.X * 512) + i * 8 - 3, math.floor(lo.Y * 512) + 5)
		out.solid[tag] = px
		for v, vt in T do
			if vt == tag then
				out.uvs[v] = (px + Vector2.one * 0.5) / 512
			end
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- Texture pass (writes the Skin's baked base buffer + image once at build)

local SIZE = 512

local function hash(x: number, y: number): number
	local n = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
	return n - floor(n)
end

local function lum(c: Color3): number
	return 0.3 * c.R + 0.59 * c.G + 0.11 * c.B
end

-- Rasterise triangles accepted by `want` into base; shade(px, py, w0, w1, w2, a, b, c, r, g, b) -> r, g, b (0..1).
local function raster(base: buffer, decoded, want, shade)
	local UV, box = decoded.uvs, { SIZE, SIZE, -1, -1 }
	local readu8, writeu8 = buffer.readu8, buffer.writeu8
	for _, t in decoded.tris do
		local a, b, c = t[1], t[2], t[3]
		if want(a, b, c) then
			local ax, ay = UV[a].X * SIZE, UV[a].Y * SIZE
			local bx, by = UV[b].X * SIZE, UV[b].Y * SIZE
			local cx, cy = UV[c].X * SIZE, UV[c].Y * SIZE
			local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
			if abs(area) > 1e-6 then
				local inv = 1 / area
				local x0, x1 = max(0, floor(min(ax, bx, cx))), min(SIZE - 1, floor(max(ax, bx, cx)))
				local y0, y1 = max(0, floor(min(ay, by, cy))), min(SIZE - 1, floor(max(ay, by, cy)))
				for py = y0, y1 do
					local yy = py + 0.5
					for px = x0, x1 do
						local xx = px + 0.5
						local w0 = ((bx - xx) * (cy - yy) - (cx - xx) * (by - yy)) * inv
						local w1 = ((cx - xx) * (ay - yy) - (ax - xx) * (cy - yy)) * inv
						local w2 = 1 - w0 - w1
						if w0 >= -0.03 and w1 >= -0.03 and w2 >= -0.03 then
							local i = (py * SIZE + px) * 4
							local r, g, bl = shade(px, py, w0, w1, w2, a, b, c, readu8(base, i) / 255, readu8(base, i + 1) / 255, readu8(base, i + 2) / 255)
							writeu8(base, i, floor(clamp(r, 0, 1) * 255))
							writeu8(base, i + 1, floor(clamp(g, 0, 1) * 255))
							writeu8(base, i + 2, floor(clamp(bl, 0, 1) * 255))
							box[1], box[2], box[3], box[4] = min(box[1], px), min(box[2], py), max(box[3], px), max(box[4], py)
						end
					end
				end
			end
		end
	end
	return box
end

local function flush(skin, box)
	if box[3] < box[1] then
		return
	end
	local w, h = box[3] - box[1] + 1, box[4] - box[2] + 1
	local out = buffer.create(w * h * 4)
	for row = 0, h - 1 do
		buffer.copy(out, row * w * 4, skin.base, ((box[2] + row) * SIZE + box[1]) * 4, w * 4)
	end
	skin.img:WritePixelsBuffer(Vector2.new(box[1], box[2]), Vector2.new(w, h), out)
end

-- Painted lips on the base head: 1 inside, 0 outside, a crisp edge between (`grow` studs wider for keep-clear zones).
-- Follows tools/blender/build_head.py's lip band, tapering to a point at each corner: as wide as its cells there, the lip
-- was pulled into a red panel every time the jaw dropped.
function Variety.lip(p: Vector3, grow: number?): number
	if p.Z > -0.72 then
		return 0
	end
	local g = grow or 0
	local ym = p.Y - 0.25 * p.X * p.X - 2.47
	if p.Z - 0.55 * p.X * p.X > -0.975 and abs(ym - 0.01) < 0.12 and abs(p.X) < 0.38 then
		return 1 -- rolled in behind the lip line: all lip, right into the corners
	end
	local u = clamp(1 - (p.X / (0.375 + g)) ^ 2, 0, 1)
	local d = if ym >= 0 then 0.078 * u ^ 0.8 + g - ym else 0.088 * u + g + ym
	return smooth(-0.004, 0.006, if u > 0 then d else -1)
end

-- Beard zone on the base head (stubble paint and Accessories' cards share it).
function Variety.beardZone(kind: string, p: Vector3, n: Vector3, tag: string): number
	if tag ~= "face" and tag ~= "neck" then
		return 0
	end
	local x, y, z, ax = p.X, p.Y, p.Z, abs(p.X)
	local stache = if ax < 0.46 and y > 2.5 and y < 2.7 and z < -0.7 then 1 else 0
	if kind == "moustache" or kind == "handlebar" then
		return stache
	elseif kind == "goatee" then
		return max(stache, if ax < 0.28 and y < 2.37 and y > 1.9 and z < -0.5 then 1 else 0)
	elseif kind == "chinstrap" then
		local under = n.Y < -0.45 and y > 1.9 -- along the underside of the jaw
		local strap = abs(n.X) > 0.85 and z > -0.3 and z < 0.15 -- thin strip up the back of the jaw
		return if y < 2.95 and z < 0.3 and (under or strap) then 1 else 0
	end
	-- full / stubble: lower face, cheeks below the cheekbones, sideburns, under the chin
	if tag == "neck" then
		return if y > 1.85 and z < -0.3 then 1 else 0
	end
	if ax < 0.46 and y > 2.37 and y < 2.5 and z < -0.75 then
		return 0 -- under the lower lip stays clear of the mouth
	end
	local cheek = y < 2.72 - 0.25 * smooth(0.5, 0.0, ax) and z < 0.3
	local burns = ax > 0.85 and y < 3.0 and z > -0.35 and z < 0.25
	return if cheek or burns or stache > 0 then 1 else 0
end

function Variety.paint(skin, decoded, state, look)
	local t = decoded.looks
	if not (t and skin and typeof(skin.base) == "buffer" and buffer.len(skin.base) == SIZE * SIZE * 4 and skin.img) then
		return
	end
	local base, P, T = skin.base, decoded.positions, decoded.tags
	local B = decoded.base or decoded

	-- the cape: customer colour, a little darker towards a contrasting hem
	local c1, c2 = look.shirt, t.shirt.color2
	if abs(lum(c1) - lum(c2)) < 0.18 then
		c2 = if lum(c1) > 0.5 then Color3.fromRGB(43, 43, 51) else Color3.new(1, 1, 1)
	end
	flush(skin, raster(base, decoded, function(a, b, c)
		return T[a] == "torso" and T[b] == "torso" and T[c] == "torso"
	end, function(_, _, w0, w1, w2, a, b, c)
		local p = P[a] * w0 + P[b] * w1 + P[c] * w2
		local col = c1:Lerp(c2, smooth(0.36, 0.32, p.Y))
		local k = 0.86 + 0.14 * smooth(0.2, 1.3, p.Y)
		return col.R * k, col.G * k, col.B * k
	end))

	-- bald patches: clean skin with a little shine instead of the stubble shading
	local hair0 = state and state.hair0
	if hair0 then
		local hairy, anyBald = {}, false
		for cell, v in state.scalp do
			hairy[v] = hair0[cell] or 1
			anyBald = anyBald or hairy[v] == 0
		end
		if anyBald then
			local s = look.skin
			flush(skin, raster(base, decoded, function(a, b, c)
				local ha, hb, hc = hairy[a], hairy[b], hairy[c]
				return ha ~= nil and hb ~= nil and hc ~= nil and (ha + hb + hc) < 3
			end, function(px, py, w0, w1, w2, a, b, c, r, g, bl)
				local h = hairy[a] * w0 + hairy[b] * w1 + hairy[c] * w2
				local n = B.normals[a] * w0 + B.normals[b] * w1 + B.normals[c] * w2
				local shine = 0.12 * smooth(0.75, 0.98, n.Y) + 0.02 * hash(px, py)
				local sr, sg, sb = s.R + (1 - s.R) * shine, s.G + (1 - s.G) * shine, s.B + (1 - s.B) * shine
				return sr + (r - sr) * h, sg + (g - sg) * h, sb + (bl - sb) * h
			end))
		end
	end

	-- painted shadow under every beard (a lone moustache is a solid roll: speckles beside it read as dirt); stubble is paint only
	if t.beard and t.beard ~= "moustache" and t.beard ~= "handlebar" then
		local zone, hr = {}, look.hair
		local any = false
		for v, tag in T do
			if tag == "face" or tag == "neck" then
				local z = Variety.beardZone(if t.beard == "stubble" then "full" else t.beard, B.positions[v], B.normals[v], tag)
				if z > 0 then
					zone[v], any = z, true
				end
			end
		end
		if any then
			local amt = if t.beard == "stubble" then 0.55 else 0.35
			flush(skin, raster(base, decoded, function(a, b, c)
				return (zone[a] or zone[b] or zone[c]) ~= nil
			end, function(px, py, w0, w1, w2, a, b, c, r, g, bl)
				local k = ((zone[a] or 0) * w0 + (zone[b] or 0) * w1 + (zone[c] or 0) * w2) * amt
				if hash(px * 1.7, py * 1.3) > 0.45 then
					k *= 1.5
				end
				k *= 1 - Variety.lip(B.positions[a] * w0 + B.positions[b] * w1 + B.positions[c] * w2, 0.03) -- never on the lips
				return r + (hr.R * 0.7 - r) * k, g + (hr.G * 0.7 - g) * k, bl + (hr.B * 0.7 - bl) * k
			end))
		end
	end

	-- moles, wrinkles, lash lines (Shared.Faces), over everything else
	local marked, done = table.create(#T, false), buffer.create(SIZE * SIZE) -- triangles overlap by a hair: one coat each pixel
	for v, tag in T do
		marked[v] = Faces.near(t, B.positions[v], tag)
	end
	flush(skin, raster(base, decoded, function(a, b, c)
		return marked[a] or marked[b] or marked[c]
	end, function(px, py, w0, w1, w2, a, b, c, r, g, bl)
		if buffer.readu8(done, py * SIZE + px) > 0 then
			return r, g, bl
		end
		buffer.writeu8(done, py * SIZE + px, 1)
		local lash
		r, g, bl, lash = Faces.tint(t, B.positions[a] * w0 + B.positions[b] * w1 + B.positions[c] * w2, T[a], r, g, bl)
		if lash then -- no skin: eyeshadow stays off it
			buffer.writeu8(skin.region, (py // 2) * (SIZE // 2) + px // 2, 0)
		end
		return r, g, bl
	end))
end

return Variety
