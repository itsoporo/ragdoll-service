-- Skin: one 512x512 EditableImage per customer. A baked base (skin tone, blush, freckles, lips, stubble,
-- eyes/teeth colours) plus 256x256 coverage layers (foam, mask, cream, makeup) composited into dirty
-- rectangles only. Private to CustomerView.
local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Quality = require(script.Parent:WaitForChild("Quality"))
local Variety = require(script.Parent:WaitForChild("Variety"))

local Skin = {}
Skin.__index = Skin

local SIZE, L = 512, 256
local FLIP_V = false -- set true if MeshData ever stores bottom-up V
local MAX_DIRTY = 8

local readu8, writeu8 = buffer.readu8, buffer.writeu8
local floor, clamp, min, max, sin, cos = math.floor, math.clamp, math.min, math.max, math.sin, math.cos

local C = Color3.fromRGB
local COLORS = {
	lip = C(205, 80, 95), eyewhite = C(248, 248, 244), pupil = C(18, 18, 26), mouth = C(112, 30, 42),
	tongue = C(236, 112, 124), tooth = C(252, 250, 240), blush = C(240, 110, 125), stain = C(196, 160, 70),
}
local MOUTH_DEEP = C(28, 5, 12)
local MAKEUP = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Orders")).MAKEUP
local EMPTY = table.freeze({})
local MAKEUP_ALPHA = { lips = 0.88, blush = 0.38, shadow = 0.92 }
local MAKEUP_REGION = { blush = 1, shadow = 1 } -- 1 = skin only; lipstick shows wherever it lands (a hidden smear cost score)
local LAYERS = { "wash", "mask", "cream" }

local function hash(x: number, y: number): number
	local n = sin(x * 12.9898 + y * 78.233) * 43758.5453
	return n - floor(n)
end

-- The mask once it has set, at a pixel of the image: pale, matte, with hairline cracks (MaskSheet paints the same).
local SET_R, SET_G, SET_B = 0.72, 0.86, 0.7
local function cracked(x: number, y: number): boolean
	return math.abs(sin(x * 0.11 + sin(y * 0.07) * 2.2) * sin(y * 0.1 + sin(x * 0.06) * 2.5)) < 0.03
end
function Skin.maskTexel(x: number, y: number): (number, number, number)
	local n = 0.94 + 0.06 * hash(x, y)
	if cracked(x, y) then
		return SET_R * n * 0.8, SET_G * n * 0.85, SET_B * n * 0.8
	end
	return SET_R * n, SET_G * n, SET_B * n
end

local function isSkinTag(tag)
	return tag == "face" or tag == "scalp" or tag == "ear" or tag == "nose" or tag == "neck"
end

function Skin.tagColor(tag: string, look): Color3
	if isSkinTag(tag) then
		return look.skin
	elseif tag == "lip" then
		return look.skin:Lerp(COLORS.lip, 0.5)
	elseif tag == "brow" then
		return look.hair:Lerp(Color3.new(), 0.25)
	elseif tag == "eye" then
		return look.eyes
	elseif string.sub(tag, 1, 5) == "tooth" then
		return COLORS.tooth
	elseif tag == "torso" then
		return look.shirt
	elseif tag == "collar" then
		return Color3.fromRGB(247, 244, 236)
	end
	return COLORS[tag] or look.skin
end

local function uvToPx(uv: Vector2): (number, number)
	return uv.X * SIZE, (if FLIP_V then 1 - uv.Y else uv.Y) * SIZE
end

local function gauss(dx, dy, s)
	return math.exp(-(dx * dx + dy * dy) / (2 * s * s))
end

-- Rasterise every triangle into the base buffer (Gouraud colours + per-pixel detail), plus the
-- region / tooth / blush helper buffers at layer resolution.
function Skin:_bake(decoded, look, rng)
	local P, UV, T = decoded.positions, decoded.uvs, decoded.tags
	local nv = #P
	local BP = (decoded.base or decoded).positions

	-- face box -> cheek / freckle centres (customer faces -Z, character left is -X)
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, nv do
		if T[i] == "face" then
			local p = P[i]
			x0, x1, y0, y1 = min(x0, p.X), max(x1, p.X), min(y0, p.Y), max(y1, p.Y)
		end
	end
	local fw, fh = max(x1 - x0, 0.1), max(y1 - y0, 0.1)
	local cheekY, midX = y0 + fh * 0.36, (x0 + x1) * 0.5
	rng:NextNumber() -- once decided the freckles; the hair's clumps still count on it
	local lipTone = if decoded.looks then decoded.looks.lipTone else 0.5
	local freckles = if decoded.looks then decoded.looks.freckles else 0

	local vr, vg, vb, vBlush, vFreck, vScalp, vRegion, vTooth = {}, {}, {}, {}, {}, {}, {}, {}
	for i = 1, nv do
		local tag, p = T[i], P[i]
		local c = Skin.tagColor(tag, look)
		vr[i], vg[i], vb[i] = c.R, c.G, c.B
		local skin = isSkinTag(tag)
		vRegion[i] = if skin then 1 elseif tag == "lip" then 2 elseif tag == "lid" then 3 else 0
		vScalp[i] = if tag == "scalp" then 1 else 0
		vTooth[i] = if string.sub(tag, 1, 5) == "tooth" then (tonumber(string.sub(tag, 6)) or 0) else 0
		local front = clamp((-p.Z - 0.25) / 0.45, 0, 1) -- by position: the normals in the eye sockets are crumpled and mottled the blush
		if (skin and tag ~= "scalp") or tag == "lip" then
			local s = fw * 0.15
			vBlush[i] = max(gauss(p.X - (x0 + fw * 0.2), p.Y - cheekY, s), gauss(p.X - (x1 - fw * 0.2), p.Y - cheekY, s)) * front
			vFreck[i] = if skin then freckles * gauss((p.X - midX) * 0.45, p.Y - (y0 + fh * 0.45), fh * 0.12) * front else 0
		else
			vBlush[i], vFreck[i] = 0, 0
		end
	end

	-- background = skin tone so seams bleed into skin, never into black
	local base = self.base
	local bg = bit32.bor(floor(look.skin.R * 255), bit32.lshift(floor(look.skin.G * 255), 8), bit32.lshift(floor(look.skin.B * 255), 16), 0xFF000000)
	for i = 0, SIZE - 1 do -- one row, then copy it onto itself doubling (a few calls instead of 262k writes)
		buffer.writeu32(base, i * 4, bg)
	end
	local filled, total = SIZE * 4, SIZE * SIZE * 4
	while filled < total do
		local n = min(filled, total - filled)
		buffer.copy(base, filled, base, 0, n)
		filled += n
	end

	local hr, hg, hb = look.hair.R * 0.75, look.hair.G * 0.75, look.hair.B * 0.75
	local blR, blG, blB = COLORS.blush.R, COLORS.blush.G, COLORS.blush.B
	local region, toothBuf, blushBuf = self.region, self.tooth, self.blush
	local toothBox, blushBox, lidBox = self.toothBox, { SIZE, SIZE, -1, -1 }, { SIZE, SIZE, -1, -1 }
	local tagArea, tagCells, E = {}, {}, -0.03
	for i = 1, nv do
		tagCells[T[i]] = (tagCells[T[i]] or 0) + 1
	end

	-- islands sit 2 px apart: lay each one's own colour round it first, or the skin tone between them shows as orange streaks in
	-- the dark of the mouth and along the teeth (blurred texels)
	local isle: { [string]: { number } } = {}
	for i = 1, nv do
		if vRegion[i] == 0 then
			local x, y = uvToPx(UV[i])
			local s = isle[T[i]]
			if not s then
				s = { x, y, x, y }
				isle[T[i]] = s
			end
			s[1], s[2], s[3], s[4] = min(s[1], x), min(s[2], y), max(s[3], x), max(s[4], y)
		end
	end
	for tag, s in isle do
		if tag == "mouth" or tag == "tongue" or string.sub(tag, 1, 5) == "tooth" then
			local c0 = Skin.tagColor(tag, look)
			for y = floor(s[2]) - 1, math.ceil(s[4]) do
				for x = floor(s[1]) - 1, math.ceil(s[3]) do
					local c = c0
					if tag == "mouth" then -- the tunnel seen from the front: red round the rim, black down the throat
						local u, v = (2 * x + 1 - s[1] - s[3]) / (s[3] - s[1]), (2 * y + 1 - s[2] - s[4]) / (s[4] - s[2])
						c = MOUTH_DEEP:Lerp(c0, clamp((math.sqrt(u * u + v * v) - 0.4) / 0.55, 0, 1))
					end
					buffer.writeu32(base, (y * SIZE + x) * 4, bit32.bor(floor(c.R * 255), bit32.lshift(floor(c.G * 255), 8), bit32.lshift(floor(c.B * 255), 16), 0xFF000000))
				end
			end
		end
	end

	-- lips go on last, and only ever add: under the lip's roll the atlas folds over itself, and skin drawn there later left flecks
	local lipDrawn, order, nearLip = buffer.create(SIZE * SIZE), {}, {}
	for i = 1, nv do
		nearLip[i] = T[i] == "lip" or (T[i] == "face" and Variety.lip(BP[i], 0.01) > 0)
	end
	for pass = 1, 2 do
		for _, t in decoded.tris do
			if T[t[1]] == "mouth" and T[t[2]] == "mouth" and T[t[3]] == "mouth" then
				continue -- painted above
			end
			if (nearLip[t[1]] or nearLip[t[2]] or nearLip[t[3]]) == (pass == 2) then
				table.insert(order, t)
			end
		end
	end
	for ti, t in order do
		if ti % 128 == 0 then
			Quality.yieldSlice() -- spread the bake over frames instead of one long hitch when a customer arrives
		end
		local a, b, c = t[1], t[2], t[3]
		local ax, ay = uvToPx(UV[a])
		local bx, by = uvToPx(UV[b])
		local cx, cy = uvToPx(UV[c])
		local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
		if math.abs(area) > 1e-6 then
			local rgA, rgB, rgC = vRegion[a], vRegion[b], vRegion[c]
			local tri_region = if rgA == rgB and rgB == rgC then rgA else max(rgA, rgB, rgC)
			if T[a] == T[b] and T[b] == T[c] then
				tagArea[T[a]] = (tagArea[T[a]] or 0) + math.abs(area) * 0.5
			end
			-- lips are drawn from their shape, pixel by pixel: colours fading over whole triangles put a smeared ring round
			-- every mouth. (Vertices are skin-coloured; the mouth wall ends in a line too.)
			local lipTri = nearLip[a] or nearLip[b] or nearLip[c]
			local wallA, wallB, wallC = T[a] == "mouth", T[b] == "mouth", T[c] == "mouth"
			local lipCol = COLORS.lip
			local tooth = if vTooth[a] == vTooth[b] and vTooth[b] == vTooth[c] then vTooth[a] else 0
			local inv = 1 / area
			local px0, px1 = max(0, floor(min(ax, bx, cx))), min(SIZE - 1, floor(max(ax, bx, cx)))
			local py0, py1 = max(0, floor(min(ay, by, cy))), min(SIZE - 1, floor(max(ay, by, cy)))
			for py = py0, py1 do
				local y = py + 0.5
				for px = px0, px1 do
					local x = px + 0.5
					local w0 = ((bx - x) * (cy - y) - (cx - x) * (by - y)) * inv
					local w1 = ((cx - x) * (ay - y) - (ax - x) * (cy - y)) * inv
					local w2 = 1 - w0 - w1
					if w0 >= E and w1 >= E and w2 >= E then
						local r = w0 * vr[a] + w1 * vr[b] + w2 * vr[c]
						local g = w0 * vg[a] + w1 * vg[b] + w2 * vg[c]
						local bl = w0 * vb[a] + w1 * vb[b] + w2 * vb[c]
						local li = (py // 2) * L + px // 2
						if lipTri then
							if (if wallA then w0 else 0) + (if wallB then w1 else 0) + (if wallC then w2 else 0) > 0.5 then
								r, g, bl = COLORS.mouth.R, COLORS.mouth.G, COLORS.mouth.B
								tri_region = 0
							else
								local k = Variety.lip(BP[a] * w0 + BP[b] * w1 + BP[c] * w2)
								k = max(k, readu8(lipDrawn, py * SIZE + px) / 255)
								writeu8(lipDrawn, py * SIZE + px, floor(k * 255))
								local s = look.skin
								r, g, bl = s.R + (lipCol.R - s.R) * lipTone * k, s.G + (lipCol.G - s.G) * lipTone * k, s.B + (lipCol.B - s.B) * lipTone * k
								tri_region = if k > 0.5 then 2 else 1
							end
						end
						if tri_region == 3 then
							lidBox[1], lidBox[2], lidBox[3], lidBox[4] = min(lidBox[1], px), min(lidBox[2], py), max(lidBox[3], px), max(lidBox[4], py)
						end
						if tri_region >= 1 then
							local n = 0.97 + 0.05 * hash(px, py)
							r, g, bl = r * n, g * n, bl * n
							local bw = w0 * vBlush[a] + w1 * vBlush[b] + w2 * vBlush[c]
							if bw > 0.02 then
								local k = bw * 0.3
								r, g, bl = r + (blR - r) * k, g + (blG - g) * k, bl + (blB - bl) * k
								writeu8(blushBuf, li, max(readu8(blushBuf, li), floor(bw * 255)))
								blushBox[1], blushBox[2] = min(blushBox[1], px), min(blushBox[2], py)
								blushBox[3], blushBox[4] = max(blushBox[3], px), max(blushBox[4], py)
							end
							local fr = w0 * vFreck[a] + w1 * vFreck[b] + w2 * vFreck[c]
							if fr > 0.08 then -- one round dot in some of the 7 px squares
								local gx, gy = px // 7, py // 7
								local roll = hash(gx, gy)
								if roll > 1 - 0.5 * fr then
									local dx, dy = px - gx * 7 - 2 - 2 * hash(gx + 31, gy), py - gy * 7 - 2 - 2 * hash(gx, gy + 17)
									local k = clamp(1.2 + 1.2 * hash(gx + 5, gy + 9) - math.sqrt(dx * dx + dy * dy), 0, 1)
									r, g, bl = r * (1 - 0.2 * k), g * (1 - 0.28 * k), bl * (1 - 0.34 * k)
								end
							end
							local sc = w0 * vScalp[a] + w1 * vScalp[b] + w2 * vScalp[c]
							if sc > 0.05 then -- stubble shading under the hair
								local k = sc * (if hash(px * 1.7, py * 1.3) > 0.55 then 0.5 else 0.22)
								r, g, bl = r + (hr - r) * k, g + (hg - g) * k, bl + (hb - bl) * k
							end
							writeu8(region, li, tri_region)
						end
						if tooth > 0 then
							writeu8(toothBuf, li, tooth)
							local box = toothBox[tooth]
							if not box then
								box = { px, py, px, py }
								toothBox[tooth] = box
							end
							box[1], box[2], box[3], box[4] = min(box[1], px), min(box[2], py), max(box[3], px), max(box[4], py)
						end
						local bi = (py * SIZE + px) * 4
						writeu8(base, bi, floor(clamp(r, 0, 1) * 255))
						writeu8(base, bi + 1, floor(clamp(g, 0, 1) * 255))
						writeu8(base, bi + 2, floor(clamp(bl, 0, 1) * 255))
					end
				end
			end
		end
	end
	for tag, px in decoded.solid or {} do -- Variety: flat eye colours
		local c = Skin.tagColor(tag, look)
		for y = px.Y - 3, px.Y + 3 do
			for x = px.X - 3, px.X + 3 do
				buffer.writeu32(base, (y * SIZE + x) * 4, bit32.bor(floor(c.R * 255), bit32.lshift(floor(c.G * 255), 8), bit32.lshift(floor(c.B * 255), 16), 0xFF000000))
			end
		end
	end
	self.blushBox, self.lidBox = blushBox, lidBox
	for tag, a in tagArea do -- texel area per cell -> brush radius that just covers the gaps between cells
		tagArea[tag] = math.sqrt(a / tagCells[tag]) * 1.15
	end
	return tagArea
end

-- decoded = MeshData result, state = CustomerState, look = order.look
function Skin.new(decoded, state, look, rng: Random)
	local self = setmetatable({
		state = state, look = look,
		base = buffer.create(SIZE * SIZE * 4),
		region = buffer.create(L * L), tooth = buffer.create(L * L), blush = buffer.create(L * L),
		wash = buffer.create(L * L), mask = buffer.create(L * L), cream = buffer.create(L * L),
		mkA = buffer.create(L * L), mkC = buffer.create(L * L * 3),
		wetBuf = buffer.create(L * L), -- client-only look: soaked skin
		wetBox = nil, wetClock = 0, wetRow = 0, wetAny = false, maskSet = 1, maskStep = 5, grill = false,
		toothBox = {}, box = {}, dotted = {}, dirty = {}, marks = {}, halos = {}, markClock = 0,
		have = { wash = {}, mask = {}, cream = {}, makeup = {}, teeth = {} }, redness = 0,
	}, Skin)

	local tagR = self:_bake(decoded, look, rng) -- yields in slices; the image is made after, so it can't leak

	local okImg, img = pcall(AssetService.CreateEditableImage, AssetService, { Size = Vector2.new(SIZE, SIZE) })
	if not okImg or not img then
		return nil -- memory budget (nil or thrown)
	end
	self.img = img
	local ok, err = pcall(function()
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(SIZE, SIZE), self.base) -- once, at creation

		-- face cells -> pixel centres; brush radius from skin texel area per cell
		self.cellX, self.cellY, self.cellPos = {}, {}, {}
		for cell, v in state.face do
			self.cellX[cell], self.cellY[cell] = uvToPx(decoded.uvs[v])
			self.cellPos[cell] = decoded.positions[v]
		end
		-- Each cell paints out to its own neighbours: one radius per tag left bare scales on the chin and forehead (cells far
		-- apart in the texture), one for the whole head painted the nose and lips (3 px per cell) four cells wide.
		self.cellR = {}
		local reach = {}
		for _, t in decoded.tris do
			for k = 1, 3 do
				local a, b = t[k], t[k % 3 + 1]
				local e = (decoded.uvs[a] - decoded.uvs[b]).Magnitude * SIZE
				reach[a], reach[b] = max(reach[a] or 0, e), max(reach[b] or 0, e)
			end
		end
		for cell, v in state.face do
			self.cellR[cell] = clamp((reach[v] or 6) * 0.8, 3, 28)
		end
		self.r = clamp(tagR.face or 6, 2, 28) -- 512 px
		self:sync()
	end)
	if not ok then
		warn("[Skin] build failed:", err)
		img:Destroy()
		return nil
	end
	return self
end

function Skin:attach(part: MeshPart)
	part.TextureContent = Content.fromObject(self.img)
	part.Color = Color3.new(1, 1, 1)
end

function Skin:_dirty(x0, y0, x1, y1)
	x0, y0 = max(0, floor(x0)), max(0, floor(y0))
	x1, y1 = min(SIZE - 1, math.ceil(x1)), min(SIZE - 1, math.ceil(y1))
	if x1 < x0 or y1 < y0 then
		return
	end
	local list = self.dirty
	for _, d in list do
		if x0 <= d[3] + 8 and x1 >= d[1] - 8 and y0 <= d[4] + 8 and y1 >= d[2] - 8 then
			d[1], d[2], d[3], d[4] = min(d[1], x0), min(d[2], y0), max(d[3], x1), max(d[4], y1)
			return
		end
	end
	table.insert(list, { x0, y0, x1, y1 })
	if #list > MAX_DIRTY then
		local u = list[1]
		for i = 2, #list do
			local d = list[i]
			u[1], u[2], u[3], u[4] = min(u[1], d[1]), min(u[2], d[2]), max(u[3], d[3]), max(u[4], d[4])
			list[i] = nil
		end
	end
end

function Skin:_grow(name, x0, y0, x1, y1)
	local b = self.box[name]
	if b then
		b[1], b[2], b[3], b[4] = min(b[1], x0), min(b[2], y0), max(b[3], x1), max(b[4], y1)
	else
		self.box[name] = { x0, y0, x1, y1 }
	end
end

-- Soft disc into a coverage layer (or makeup colour) around a face cell, restricted to a region.
function Skin:_stamp(name, cell, color: Color3?, alpha: number, only: number?)
	local cx, cy = self.cellX[cell], self.cellY[cell]
	if not cx then
		return
	end
	local R = self.cellR[cell] * (if name == "makeup" and only == 1 then 1.25 else 1)
	local lx, ly, lr = cx * 0.5, cy * 0.5, R * 0.5
	local buf = if name == "makeup" then self.mkA else self[name]
	local region, mkC = self.region, self.mkC
	local cr, cg, cb = 0, 0, 0
	if color then
		cr, cg, cb = floor(color.R * 255), floor(color.G * 255), floor(color.B * 255)
	end
	for y = max(0, floor(ly - lr)), min(L - 1, math.ceil(ly + lr)) do
		for x = max(0, floor(lx - lr)), min(L - 1, math.ceil(lx + lr)) do
			local dx, dy = (x + 0.5 - lx) / lr, (y + 0.5 - ly) / lr
			local d2 = dx * dx + dy * dy
			if d2 < 1 then
				local i = y * L + x
				local rg = readu8(region, i)
				if rg > 0 and (only == nil or rg == only) then
					local v = floor(255 * alpha * min(1, (1 - d2) * 2.5))
					if color then
						local old = readu8(buf, i)
						local k = v / 255
						writeu8(mkC, i * 3, floor(readu8(mkC, i * 3) * (1 - k) + cr * k))
						writeu8(mkC, i * 3 + 1, floor(readu8(mkC, i * 3 + 1) * (1 - k) + cg * k))
						writeu8(mkC, i * 3 + 2, floor(readu8(mkC, i * 3 + 2) * (1 - k) + cb * k))
						writeu8(buf, i, max(old, v))
					elseif v > readu8(buf, i) then
						writeu8(buf, i, v)
					end
				end
			end
		end
	end
	self:_grow(name, cx - R - 1, cy - R - 1, cx + R + 1, cy + R + 1)
	self:_dirty(cx - R - 1, cy - R - 1, cx + R + 1, cy + R + 1)
end

local function makeupColor(_kind, value): Color3
	local c = (MAKEUP[tonumber(value) or 1] or MAKEUP[1]).color
	-- the salon's warm light eats blue (Sky turned grey-green on a face): cool colours give up red and green to match their swatch
	local cool = c.B / math.max(c.R, c.G, c.B)
	return Color3.new(c.R * (1 - 0.42 * cool), c.G * (1 - 0.26 * cool), c.B)
end

-- "Paint here": soft blue and white stripes on the cells of a makeup zone that are in `left`, over whatever is there; nil clears them.
-- They lie in the glow (_glow), so they breathe with it.
-- Every pixel belongs to its nearest cell, so a cell's stripes go when that cell is painted, not when a neighbour's brush mark reaches it.
-- Two cells on one pixel share it: striped until both are done.
function Skin:setGuide(kind: string?, zone: { number }?, left: { [number]: boolean }?)
	local X, Y, only = self.cellX, self.cellY, MAKEUP_REGION[kind]
	local function reach(c)
		return self.cellR[c] * (if only == 1 then 1.25 else 1) -- (as _stamp paints it)
	end
	local b, was = self.box.guide, self.guideLeft
	if zone ~= self.guideZone then
		if b then
			self:_dirty(b[1], b[2], b[3], b[4])
			self.box.guide = nil
		end
		self.guide = self.guide or buffer.create(L * L * 2)
		buffer.fill(self.guide, 0, 0)
		for _, c in zone or EMPTY do
			local cx, cy, R = X[c], Y[c], reach(c)
			for y = max(0, floor((cy - R) / 2)), min(L - 1, math.ceil((cy + R) / 2)) do
				for x = max(0, floor((cx - R) / 2)), min(L - 1, math.ceil((cx + R) / 2)) do
					local px, py, i = x * 2 + 1, y * 2 + 1, y * L + x
					local d2, rg = (px - cx) ^ 2 + (py - cy) ^ 2, readu8(self.region, i)
					if d2 < R * R and rg > 0 and (only == nil or rg == only) then
						local owner = buffer.readu16(self.guide, i * 2)
						if owner == 0 or d2 < (px - X[owner]) ^ 2 + (py - Y[owner]) ^ 2 then
							buffer.writeu16(self.guide, i * 2, c)
						end
					end
				end
			end
			self:_grow("guide", cx - R - 1, cy - R - 1, cx + R + 1, cy + R + 1)
		end
		b = self.box.guide
		if b then
			self:_dirty(b[1], b[2], b[3], b[4])
		end
		self.guideShare = {}
		for _, c in zone or EMPTY do
			local owner = buffer.readu16(self.guide, (Y[c] // 2 * L + X[c] // 2) * 2)
			self.guideShare[c] = if owner ~= c and owner > 0 then owner else nil
		end
	end
	local shown = table.clone(left or EMPTY)
	for c in left or EMPTY do
		shown[self.guideShare[c] or c] = true
	end
	if zone == self.guideZone then
		for _, c in zone or EMPTY do
			if was[c] ~= shown[c] then
				local cx, cy, R = X[c], Y[c], reach(c)
				self:_dirty(cx - R - 1, cy - R - 1, cx + R + 1, cy + R + 1)
			end
		end
	end
	self.guideZone, self.guideLeft = zone, shown
	self:_glowOver()
end

-- A soft blue glow on everything still to do (level[cell] = 1 all of it .. 0 done, nil = 1). An empty list clears it.
-- Only what changed is redrawn. `under` = the skin without the glow, so that the pulse (update) only has to blend.
function Skin:setDots(cells: { number }, level: { [number]: number }?)
	self.dots = self.dots or buffer.create(L * L)
	local function size(c)
		return max(1.3, 9 / self.cellR[c]) * 1.6
	end
	local X, Y, R = self.cellX, self.cellY, self.cellR
	local was, now, stamp = self.dotted, {}, {} -- [cell] = how bright, 1..255
	for _, c in cells do
		if X[c] then
			now[c] = max(1, floor(255 * (level and level[c] or 1)))
			stamp[c] = if was[c] == now[c] then nil else true
		end
	end
	for c, k in was do
		if now[c] ~= k then
			self:_disc(self.dots, c, size(c), k, "sub", true)
			for d in now do -- the hole it left in the dots over it
				local dx, dy, reach = X[c] - X[d], Y[c] - Y[d], size(c) * R[c] + size(d) * R[d]
				if dx * dx + dy * dy < reach * reach then
					stamp[d] = true
				end
			end
		end
	end
	for c in stamp do
		self:_disc(self.dots, c, size(c), now[c], "max", true)
	end
	self.dotted = now
	local x0, y0, x1, y1 = SIZE, SIZE, 0, 0
	for c in now do
		local r = size(c) * R[c] + 3
		x0, y0, x1, y1 = min(x0, floor(X[c] - r)), min(y0, floor(Y[c] - r)), max(x1, math.ceil(X[c] + r)), max(y1, math.ceil(Y[c] + r))
	end
	self.dotBox = if next(now) then { x0, y0, x1, y1 } else nil
	self:_glowOver()
end

-- The rectangle that glows: the dots and the stripes together.
function Skin:_glowOver()
	local x0, y0, x1, y1 = SIZE, SIZE, 0, 0
	for _, r in { self.dotBox or EMPTY, self.guideLeft and next(self.guideLeft) and self.box.guide or EMPTY } do
		if r[1] then
			x0, y0, x1, y1 = min(x0, floor(r[1])), min(y0, floor(r[2])), max(x1, math.ceil(r[3])), max(y1, math.ceil(r[4]))
		end
	end
	if x1 < x0 then
		self.under, self.glowBox = nil, nil
		return
	end
	local b = self.glowBox
	x0, y0, x1, y1 = max(0, x0), max(0, y0), min(SIZE - 1, x1), min(SIZE - 1, y1)
	if not b or x0 < b[1] or y0 < b[2] or x1 > b[3] or y1 > b[4] then
		self.under = self.under or buffer.create(SIZE * SIZE * 4)
		self:_dirty(x0, y0, x1, y1) -- `under` has to know all of it
	end
	self.glowBox = { x0, y0, x1, y1 }
end

-- What a layer should show: rinsed foam and peeled masks stay in the state for scoring but are gone.
local function visible(st, name)
	if (name == "wash" and st.rinsed) or (name == "mask" and st.peeled) then
		return EMPTY
	end
	return st[name] or EMPTY
end

function Skin:_rebuild(name)
	local b = self.box[name]
	if b then
		self:_dirty(b[1], b[2], b[3], b[4])
	end
	self.box[name] = nil
	local st = self.state
	if name == "makeup" then
		buffer.fill(self.mkA, 0, 0)
		table.clear(self.have.makeup)
		for kind, cells in st.makeup do
			for cell, value in cells do
				self:_stamp("makeup", cell, makeupColor(kind, value), MAKEUP_ALPHA[kind] or 0.6, MAKEUP_REGION[kind])
				self.have.makeup[kind .. cell] = value
			end
		end
	else
		buffer.fill(self[name], 0, 0)
		local have = self.have[name]
		table.clear(have)
		for cell in visible(st, name) do
			self:_stamp(name, cell, nil, 1)
			have[cell] = true
		end
	end
end

-- Diff the state against what is drawn; stamp additions, rebuild a layer on removals.
function Skin:sync()
	local st = self.state
	for _, name in LAYERS do
		local want, have = visible(st, name), self.have[name]
		local removed = false
		for cell in have do
			if not want[cell] then
				removed = true
				break
			end
		end
		if removed and name == "mask" and self.lifted and next(want) == nil then
			self:_unmask()
		elseif removed and not (name == "mask" and self.peelY) then
			self:_rebuild(name)
		else
			for cell in want do
				if not have[cell] then
					have[cell] = true
					self:_stamp(name, cell, nil, 1)
				end
			end
		end
	end

	local mk, haveMk, count = st.makeup, self.have.makeup, 0
	local removed = false
	if mk then
		for kind, cells in mk do
			for cell, value in cells do
				count += 1
				local key = kind .. cell
				if haveMk[key] ~= value then
					if haveMk[key] ~= nil then
						removed = true -- recolour: restamp cleanly
					else
						haveMk[key] = value
						self:_stamp("makeup", cell, makeupColor(kind, value), MAKEUP_ALPHA[kind] or 0.6, MAKEUP_REGION[kind])
					end
				end
			end
		end
	end
	local haveCount = 0
	for _ in haveMk do
		haveCount += 1
	end
	if removed or haveCount ~= count then
		self:_rebuild("makeup")
	end

	for n, stain in st.teeth or {} do
		if math.abs((self.have.teeth[n] or -1) - stain) > 0.01 then
			self.have.teeth[n] = stain
			local b = self.toothBox[n]
			if b then
				self:_dirty(b[1], b[2], b[3], b[4])
			end
		end
	end

	-- every upper tooth (tooth01..06) gemmed = a gold grill
	local gems, grill = st.gems or EMPTY, true
	for n = 1, 6 do
		grill = grill and gems[n] == true
	end
	if grill ~= self.grill then
		self.grill = grill
		for _, b in self.toothBox do
			self:_dirty(b[1], b[2], b[3], b[4])
		end
	end

	-- eyelids take the eyeshadow as the arch above them fills in
	local shades, lidColor = 0, nil
	for _, c in mk and mk.shadow or EMPTY do
		shades += 1
		lidColor = c
	end
	local lid = floor(clamp(shades / max(#(st.zones and st.zones.shadow or EMPTY), 1) * 1.4, 0, 1) * 5)
	if lid ~= (self.lidStep or 0) or lidColor ~= self.lidShade then
		self.lidStep, self.lidShade = lid, lidColor
		local b = self.lidBox
		self:_dirty(b[1], b[2], b[3], b[4])
	end

	local red = clamp(tonumber(st.redness) or 0, 0, 1)
	if math.abs(red - self.redness) > 0.03 then
		self.redness = red
		local b = self.blushBox
		self:_dirty(b[1], b[2], b[3], b[4])
	end
end

function Skin:nearestCell(localPos: Vector3): number?
	local best, bd = nil, math.huge
	for cell, p in self.cellPos do
		local d = (p - localPos).Magnitude
		if d < bd then
			best, bd = cell, d
		end
	end
	return best
end

-- Temporary red splat (slaps, pops) that fades out.
function Skin:mark(cell: number?, radiusScale: number, amount: number, seg: { number }?, fade: number?)
	if not cell or not self.cellX[cell] then
		return
	end
	local s, r = seg or { 0, 0, 0, 0 }, self.r -- a dot, or a capsule from (1,2) to (3,4) in brush radii off the cell
	local m = {
		x = self.cellX[cell] + s[1] * r, y = self.cellY[cell] + s[2] * r, r = r * radiusScale, a = amount, fade = fade or 0.18,
		ux = (s[3] - s[1]) * r, uy = (s[4] - s[2]) * r,
	}
	table.insert(self.marks, m)
	if #self.marks > 12 then
		table.remove(self.marks, 1)
	end
	self:_dirtyMark(m)
end

-- The soft red ring round pimple i, until calm(i): then it fades like any mark.
function Skin:halo(i: number, cell: number?, radiusScale: number)
	if cell and self.cellX[cell] then
		local m = { x = self.cellX[cell], y = self.cellY[cell], r = self.r * radiusScale, a = 0.62, fade = 0.1, ux = 0, uy = 0, soft = 1.1 }
		self.halos[i] = m
		self:_dirtyMark(m)
	end
end

function Skin:calm(i: number)
	local m = self.halos[i]
	if m then
		self.halos[i] = nil
		table.insert(self.marks, m)
	end
end

function Skin:_dirtyMark(m)
	self:_dirty(m.x + min(m.ux, 0) - m.r, m.y + min(m.uy, 0) - m.r, m.x + max(m.ux, 0) + m.r, m.y + max(m.uy, 0) + m.r)
end

-- A slap leaves a whole hand on that cheek: palm by the mouth, fingers to the ear, thumb up. Always the same spot: it is
-- the one patch of skin big and flat enough in the texture for a hand to read as one. side = -1 / 1 (sign of X).
function Skin:handprint(side: number)
	local cell = self:nearestCell(Vector3.new(0.6 * side, 2.55, -0.95))
	self:mark(cell, 2, 0.75, { 0, -0.9, 0, 0.9 }, 0.09)
	for i = 1, 4 do
		local y = i - 2.5
		self:mark(cell, 0.75, 0.75, { side * 1.5, y * 1.35, side * (6 - 0.7 * math.abs(i - 2.3)), y * 1.9 }, 0.09)
	end
	self:mark(cell, 0.8, 0.75, { -side * 0.6, -2, side * 1.6, -4.2 }, 0.09)
end

function Skin:startPeel()
	local b = self.box.mask
	if b and self.peelManual then
		self.peelT = 0.6 -- the finishing op takes over from a hand-driven peel and whips the rest off
	elseif b and not self.peelY then
		self.peelU, self.peelV, self.peelY, self.peelT = 0, 1, b[2], 0
	end
	self.peelManual = nil
end

-- Peeled = where x * peelU + y * peelV < peelY, in pixels. This much is off: from its first edge on, or all of it at 1. Draws what changed.
function Skin:_peelAt(frac: number)
	local b, u, v = self.box.mask, self.peelU, self.peelV
	local first, last = min(b[1] * u, b[3] * u) + min(b[2] * v, b[4] * v), max(b[1] * u, b[3] * u) + max(b[2] * v, b[4] * v)
	local now = first + (last - first + 8) * frac
	local prev = self.peelY or first
	local from, to = min(prev, now) - 6, max(prev, now) + 8
	self.peelY = now
	if v ~= 0 then
		self:_dirty(b[1], min(from * v, to * v), b[3], max(from * v, to * v))
	else
		self:_dirty(min(from * u, to * u), b[2], max(from * u, to * u), b[4])
	end
end

-- Hand-driven peel: frac 0..1 of the mask lifted (visual only until the peel op). way = towards where, X to the head's +X and Y up.
-- shortcut: straight across or down only, so a frame redraws a narrow band; tilt it if phones without a sheet can redraw the whole mask.
function Skin:peelTo(frac: number?, way: Vector2?)
	local b = self.box.mask
	if not b then
		return
	end
	if not frac then
		if self.peelManual then
			self.peelManual, self.peelY = nil, nil
			self:_dirty(b[1], b[2] - 8, b[3], b[4] + 8)
		end
		return
	end
	if not self.peelManual then
		local across = way ~= nil and math.abs(way.X) > math.abs(way.Y)
		self.peelU, self.peelV = if across then math.sign(way.X) else 0, if across then 0 elseif way and way.Y > 0 then -1 else 1
		self.peelY = nil
	end
	self.peelManual = true
	self:_peelAt(clamp(frac, 0, 1))
end

-- The face as it is under the mask, drawn ahead of time (yields): MaskSheet takes the painted mask off the skin in the one frame it
-- lies down in its place. Kept up to date by update().
local BARE_ROWS = 6
function Skin:prepBare()
	local b = self.box.mask
	if not b then
		return
	end
	local x0, y0, x1, y1 = max(0, floor(b[1])), max(0, floor(b[2])), min(SIZE - 1, math.ceil(b[3])), min(SIZE - 1, math.ceil(b[4]))
	local bare = { x0 = x0, y0 = y0, x1 = x1, y1 = y1, buf = buffer.create((x1 - x0 + 1) * (y1 - y0 + 1) * 4), ready = false }
	self.bare = bare
	for y = y0, y1, BARE_ROWS do
		self:_drawBare(x0, y, x1, min(y1, y + BARE_ROWS - 1))
		Quality.yieldSlice()
		if self.bare ~= bare then
			return
		end
	end
	bare.ready = true
end

function Skin:_drawBare(x0, y0, x1, y1)
	local bare = self.bare
	x0, y0, x1, y1 = max(x0, bare.x0), max(y0, bare.y0), min(x1, bare.x1), min(y1, bare.y1)
	if x0 > x1 or y0 > y1 then
		return
	end
	local out, w, wide = self:_composite(x0, y0, x1, y1, true), x1 - x0 + 1, bare.x1 - bare.x0 + 1
	for y = y0, y1 do
		buffer.copy(bare.buf, ((y - bare.y0) * wide + x0 - bare.x0) * 4, out, (y - y0) * w * 4, w * 4)
	end
end

-- The mask is off the skin from now on (a sheet has it); the state still says it is on.
function Skin:lift()
	local bare = self.bare
	self.lifted, self.bare, self.peelY, self.peelManual = true, nil, nil, nil
	if bare and bare.ready then
		self:_show(bare.x0, bare.y0, bare.x1, bare.y1, bare.buf)
	else
		self:_dirtyMask()
	end
end

function Skin:unlift()
	if self.lifted then
		self.lifted = false
		self:_dirtyMask()
	end
end

function Skin:_dirtyMask()
	local b = self.box.mask
	if b then
		self:_dirty(b[1], b[2], b[3], b[4])
	end
end

-- The op came for a mask that a sheet has already taken off: nothing to draw but the pores it hid.
function Skin:_unmask()
	buffer.fill(self.mask, 0, 0)
	table.clear(self.have.mask)
	self.box.mask, self.lifted = nil, false
	if self.pores then
		self.pores:unmask()
	end
end

-- How thick the mask is painted at this point of the texture, 0..1.
function Skin:maskAt(uv: Vector2): number
	local px, py = uvToPx(uv)
	local x, y = clamp(px / 2 - 0.5, 0, L - 1.001), clamp(py / 2 - 0.5, 0, L - 1.001)
	local i, fx, fy = floor(y) * L + floor(x), x % 1, y % 1
	local m = self.mask
	return ((readu8(m, i) * (1 - fx) + readu8(m, i + 1) * fx) * (1 - fy) + (readu8(m, i + L) * (1 - fx) + readu8(m, i + L + 1) * fx) * fy) / 255
end

-- 0 = freshly brushed (glossy), 1 = set (matte, crackled). Redraws in a few steps only.
function Skin:setMaskSet(f: number)
	local step = floor(clamp(f, 0, 1) * 5)
	self.maskSet = clamp(f, 0, 1)
	if step ~= self.maskStep then
		self.maskStep = step
		local b = self.box.mask
		if b then
			self:_dirty(b[1], b[2], b[3], b[4])
			self.sameBare = true -- only the mask looks different
		end
	end
end

-- Soft disc around a face cell into a client-only buffer: mode "max" raises to v, "sub" lowers by v.
function Skin:_disc(buf, cell: number, radiusScale: number, v: number, mode: string, soft: boolean?)
	local cx, cy = self.cellX[cell], self.cellY[cell]
	if not cx then
		return nil
	end
	local R = self.cellR[cell] * radiusScale
	local lx, ly, lr = cx * 0.5, cy * 0.5, R * 0.5
	local region = self.region
	local x0, y0 = max(0, floor(lx - lr)), max(0, floor(ly - lr))
	local x1, y1 = min(L - 1, math.ceil(lx + lr)), min(L - 1, math.ceil(ly + lr))
	local changed = false
	for y = y0, y1 do
		for x = x0, x1 do
			local dx, dy = (x + 0.5 - lx) / lr, (y + 0.5 - ly) / lr
			local d2 = dx * dx + dy * dy
			if d2 < 1 then
				local i = y * L + x
				if readu8(region, i) > 0 then
					local old = readu8(buf, i)
					local k = if soft then (1 - d2) * (1 - d2) else min(1, (1 - d2) * 2.5)
					local new = if mode == "max" then max(old, floor(v * k)) else max(0, old - floor(v * k))
					if new ~= old then
						writeu8(buf, i, new)
						changed = true
					end
				end
			end
		end
	end
	if changed then -- (water runs over clean patches every frame)
		self:_dirty(cx - R - 1, cy - R - 1, cx + R + 1, cy + R + 1)
	end
	return x0, y0, x1, y1
end

-- Rinse water clearing foam ("wash"), cell by cell.
function Skin:wipe(name: string, cells: { number }, radiusScale: number?)
	local buf = self[name]
	if not buf then
		return
	end
	for _, c in cells do
		self:_disc(buf, c, radiusScale or 1.2, 120, "sub")
	end
end

-- Soaked skin (spilled water, rinse): a shade darker, dries over ~9 s. The water itself is beads (Lumps:splash).
function Skin:wet(cell: number?, radiusScale: number, amount: number)
	if not cell then
		return
	end
	local x0, y0, x1, y1 = self:_disc(self.wetBuf, cell, radiusScale, 255 * clamp(amount, 0, 1), "max")
	if x0 then
		self.wetAny = true
		local b = self.wetBox
		self.wetBox = if b then { min(b[1], x0), min(b[2], y0), max(b[3], x1), max(b[4], y1) } else { x0, y0, x1, y1 }
	end
end

local scratch, scratchCount = {}, 0 -- [byteSize] = buffer, shared by every skin (composites never overlap)

-- bare = without the mask, and only returned: the image stays as it is.
function Skin:_composite(x0, y0, x1, y1, bare: boolean?)
	local w, h = x1 - x0 + 1, y1 - y0 + 1
	-- WritePixelsBuffer wants an exact-size buffer: reuse one per byte size (brush rects repeat), small ones only
	local n = w * h * 4
	local out = scratch[n]
	if not out then
		out = buffer.create(n)
		if n <= 65536 then
			scratchCount += 1
			if scratchCount > 32 then
				table.clear(scratch)
				scratchCount = 1
			end
			scratch[n] = out
		end
	end
	local base, region, toothBuf, blushBuf = self.base, self.region, self.tooth, self.blush
	local wash, mask, cream, mkA, mkC = self.wash, self.mask, self.cream, self.mkA, self.mkC
	local teeth, red, marks, peelY = self.state.teeth or {}, self.redness * 0.55, self.marks, self.peelY
	local peelU, peelV = self.peelU, self.peelV
	local wetBuf, grill = self.wetBuf, self.grill
	-- mask colour: glossy wet green while setting, pale matte (with hairline cracks) once set
	local set = self.maskStep / 5
	local mR, mG, mB = 0.42 + (SET_R - 0.42) * set, 0.78 + (SET_G - 0.78) * set, 0.5 + (SET_B - 0.5) * set
	if next(self.halos) then
		marks = table.clone(marks)
		for _, m in self.halos do
			table.insert(marks, m)
		end
	end
	local nm = #marks
	local lidC, lidK = self.lidShade and makeupColor("shadow", self.lidShade), (self.lidStep or 0) * 0.184
	local sR, sG, sB = COLORS.stain.R, COLORS.stain.G, COLORS.stain.B
	-- coverage layers are half size: blend with the nearest neighbours (9:3:3:1) so brush edges are smooth, not stepped
	local box, sx, sy = self.box, 0, 0
	local masked = box.mask ~= nil and not (bare or self.lifted)
	local function up(buf, i)
		local a, b, c, d = readu8(buf, i), readu8(buf, i + sx), readu8(buf, i + sy), readu8(buf, i + sx + sy)
		return if a == b and a == c and a == d then a else (9 * a + 3 * b + 3 * c + d) // 16
	end
	local o = 0
	for y = y0, y1 do
		local row = (y // 2) * L
		sy = if y % 2 == 0 then (if row > 0 then -L else 0) else (if row < L * (L - 1) then L else 0)
		for x = x0, x1 do
			sx = if x % 2 == 0 then (if x > 1 then -1 else 0) else (if x < SIZE - 1 then 1 else 0)
			local bi = (y * SIZE + x) * 4
			local r, g, b = readu8(base, bi) / 255, readu8(base, bi + 1) / 255, readu8(base, bi + 2) / 255
			local li = row + x // 2
			if lidC and readu8(region, li) == 3 then
				r, g, b = r + (lidC.R - r) * lidK, g + (lidC.G - g) * lidK, b + (lidC.B - b) * lidK
			elseif readu8(region, li) > 0 then
				local rd = readu8(blushBuf, li) / 255 * red
				for k = 1, nm do
					local m = marks[k]
					local dx, dy = x - m.x, y - m.y
					local ux, uy = m.ux, m.uy
					if ux ~= 0 or uy ~= 0 then
						local t = clamp((dx * ux + dy * uy) / (ux * ux + uy * uy), 0, 1)
						dx, dy = dx - ux * t, dy - uy * t
					end
					local d2 = (dx * dx + dy * dy) / (m.r * m.r)
					if d2 < 1 then
						rd = max(rd, m.a * min(1, (m.soft or 2.5) * (1 - d2)))
					end
				end
				if rd > 0 then
					rd = min(rd, 0.75)
					r, g, b = r + (0.88 - r) * rd, g + (0.22 - g) * rd, b + (0.28 - b) * rd
				end
				local a = if box.makeup then up(mkA, li) else 0
				if a > 0 then
					local k, ci = a / 255, li -- colour from the painted neighbour when only the blend reaches this pixel
					if readu8(mkA, li) == 0 then
						ci = if readu8(mkA, li + sx) > 0 then li + sx elseif readu8(mkA, li + sy) > 0 then li + sy else li + sx + sy
					end
					r = r + (readu8(mkC, ci * 3) / 255 - r) * k
					g = g + (readu8(mkC, ci * 3 + 1) / 255 - g) * k
					b = b + (readu8(mkC, ci * 3 + 2) / 255 - b) * k
				end
				local cr = if box.cream then up(cream, li) else 0
				if cr > 0 then -- rubbed-in glow: lighten, warm, and a dewy speckle
					local k = cr / 255 * (0.3 + (if hash(x // 2, y // 2) > 0.92 then 0.25 else 0))
					r, g, b = r + (1 - r) * k, g + (0.97 - g) * k, b + (0.9 - b) * k
				end
				local wt = readu8(wetBuf, li)
				if wt > 0 then -- soaked: a shade darker (white specks on top of that read as grit)
					local k = wt / 255
					r, g, b = r * (1 - 0.09 * k), g * (1 - 0.07 * k), b * (1 - 0.03 * k)
				end
				local f = if box.wash then up(wash, li) else 0
				if f > 0 then
					local k = f / 255 * 0.93
					r, g, b = r + (0.98 - r) * k, g + (0.99 - g) * k, b + (1 - b) * k -- plain white: Lumps pile the lather on top
				end
				local m = if masked then up(mask, li) else 0
				if m > 0 then
					local k = m / 255 * 0.95
					local mr, mg, mb = mR, mG, mB
					if set >= 1 and cracked(x, y) then -- dried hairline cracks
						mr, mg, mb = mr * 0.8, mg * 0.85, mb * 0.8
					end
					local off = if peelY then x * peelU + y * peelV - peelY else 0
					if peelY then
						if off < 0 then
							k = 0
						elseif off < 6 then -- curled lifted edge
							mr, mg, mb = 0.78, 0.94, 0.82
						end
					end
					local n = 0.94 + 0.06 * hash(x, y)
					r, g, b = r + (mr * n - r) * k, g + (mg * n - g) * k, b + (mb * n - b) * k
					if off < 0 and off >= -4 then -- shadow under the peeling sheet
						r, g, b = r * 0.85, g * 0.85, b * 0.85
					end
				end
			end
			local tid = readu8(toothBuf, li)
			if tid > 0 then
				local s = (teeth[tid] or 0) * 0.75
				r, g, b = r + (sR - r) * s, g + (sG - g) * s, b + (sB - b) * s
				if grill and tid <= 6 then
					local sh = 0.85 + 0.3 * hash(x // 2, y)
					r, g, b = 1.0 * sh, 0.8 * sh, 0.25 * sh
				end
			end
			writeu8(out, o, floor(clamp(r, 0, 1) * 255))
			writeu8(out, o + 1, floor(clamp(g, 0, 1) * 255))
			writeu8(out, o + 2, floor(clamp(b, 0, 1) * 255))
			writeu8(out, o + 3, 255)
			o += 4
		end
	end
	if bare then
		return out
	end
	self:_show(x0, y0, x1, y1, out)
	return out
end

local GLOW, SWING, PERIOD = 0.42, 0.2, 2.6 -- how strong, how far it breathes either way, seconds a breath
local STRIPE, STRIPE_SWING = 0.54, 0.12 -- the same for the makeup stripes: see-through, but their dimmest still shows on pale skin
local STRIPES = {} -- [(x + y) % 12] = 0 white .. 1 the blue of the glow and back, no hard edge
for i = 0, 11 do
	STRIPES[i] = 0.5 - 0.5 * math.cos(i / 6 * math.pi)
end
-- Blend the glow over `out`, a rectangle of the image as it is without.
function Skin:_glow(x0, y0, x1, y1, out: buffer, strength: number)
	local dots, wash, mask = self.dots, self.box.wash and self.wash, self.box.mask and not self.lifted and self.mask
	local guide, left = self.guide, self.guideLeft
	left = if left and next(left) then left else nil
	local stripe = STRIPE + (strength - GLOW) / SWING * STRIPE_SWING
	local o = 0
	for y = y0, y1 do
		local row = (y // 2) * L
		local sy = if y % 2 == 0 then (if row > 0 then -L else 0) else (if row < L * (L - 1) then L else 0)
		for x = x0, x1 do
			local i = row + x // 2
			local sx = if x % 2 == 0 then (if x > 1 then -1 else 0) else (if x < SIZE - 1 then 1 else 0)
			local d = if dots then 9 * readu8(dots, i) + 3 * (readu8(dots, i + sx) + readu8(dots, i + sy)) + readu8(dots, i + sx + sy) else 0
			local s = left and left[buffer.readu16(guide, i * 2)] and STRIPES[(x + y) % 12]
			if d > 0 or s then
				local k = if s then stripe else d / 4080 * strength
				local tr, tg, tb = 90, 195, 255
				if s then
					tr, tg = 255 - 165 * s, 255 - 60 * s
				end
				if wash then
					k *= 1 - readu8(wash, i) / 255
				end
				if mask and not (self.peelY and x * self.peelU + y * self.peelV < self.peelY) then
					k *= 1 - readu8(mask, i) / 255
				end
				local r, g, b = readu8(out, o), readu8(out, o + 1), readu8(out, o + 2)
				writeu8(out, o, floor(r + (tr - r) * k))
				writeu8(out, o + 1, floor(g + (tg - g) * k))
				writeu8(out, o + 2, floor(b + (tb - b) * k))
			end
			o += 4
		end
	end
end

-- A freshly drawn rectangle goes on the skin. The pores take the glow half way: redrawing them with every beat costs more than it shows.
function Skin:_show(x0, y0, x1, y1, out: buffer)
	local under, w = self.under, x1 - x0 + 1
	if under then
		for y = y0, y1 do
			buffer.copy(under, (y * SIZE + x0) * 4, out, (y - y0) * w * 4, w * 4)
		end
		self:_glow(x0, y0, x1, y1, out, self.glowNow or GLOW)
	end
	self.img:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, y1 - y0 + 1), out)
	if self.pores then
		self.pores:shade(x0, y0, x1, y1, out)
	end
end

-- The glow breathes: a few times a second, over the skin `under` remembers, a band of rows a frame so that no frame pays for a whole face.
function Skin:_breathe(dt: number)
	self.glowT, self.glowClock = (self.glowT or 0) + dt, (self.glowClock or 0) + dt
	local b, low = self.glowBox, Quality.tier ~= "high" -- (the makeup stripes breathe on phones too)
	local x0, x1 = b[1], b[3]
	local y0: number = self.glowRow or -1
	if y0 < b[2] or y0 > b[4] then -- the next beat
		if self.glowClock < (if low then 0.25 else 0.1) or GuiService.ReducedMotionEnabled then
			return
		end
		self.glowClock, y0 = 0, b[2]
		self.glowNow = GLOW + SWING * sin(self.glowT * 2 * math.pi / PERIOD)
	end
	local w = x1 - x0 + 1
	local y1 = min(b[4], y0 + max(1, (if low then 4000 else 12000) // w) - 1)
	local n = w * (y1 - y0 + 1) * 4
	if not self.glowOut or buffer.len(self.glowOut) ~= n then
		self.glowOut = buffer.create(n)
	end
	for y = y0, y1 do
		buffer.copy(self.glowOut, (y - y0) * w * 4, self.under, (y * SIZE + x0) * 4, w * 4)
	end
	self:_glow(x0, y0, x1, y1, self.glowOut, self.glowNow)
	self.img:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, y1 - y0 + 1), self.glowOut)
	self.glowRow = if y1 < b[4] then y1 + 1 else nil
end

function Skin:update(dt: number)
	local wb = self.wetBox
	if wb then -- drying: a few rows a frame, once round the soaked patch in half a second (all at once was a hitch)
		local h = wb[4] - wb[2] + 1
		self.wetClock = min(self.wetClock + dt * 2 * h, h)
		local rows = floor(self.wetClock)
		if rows > 0 then
			self.wetClock -= rows
			local buf, any = self.wetBuf, false
			local y0 = if self.wetRow > wb[4] then wb[2] else max(self.wetRow, wb[2])
			local y1 = min(y0 + rows - 1, wb[4])
			for y = y0, y1 do
				for x = wb[1], wb[3] do
					local i = y * L + x
					local v = readu8(buf, i)
					if v > 0 then
						writeu8(buf, i, max(0, v - 14))
						any = true
					end
				end
			end
			if any then
				self.wetAny = true
				self:_dirty(wb[1] * 2, y0 * 2, wb[3] * 2 + 1, y1 * 2 + 1)
			end
			self.wetRow = y1 + 1
			if y1 == wb[4] then -- once round: dry if nothing in it was wet
				self.wetRow = 0
				if not self.wetAny then
					self.wetBox = nil
				end
				self.wetAny = false
			end
		end
	end
	if self.peelY and not self.peelManual then
		self.peelT += dt
		local t = min(self.peelT / 0.9, 1)
		self:_peelAt(1 - (1 - t) * (1 - t))
		if t >= 1 then
			self.peelY = nil
			self:_rebuild("mask")
		end
	end
	if #self.marks > 0 then
		self.markClock += dt
		if self.markClock > 0.1 then
			for i = #self.marks, 1, -1 do
				local m = self.marks[i]
				m.a -= self.markClock * m.fade
				self:_dirtyMark(m)
				if m.a <= 0.01 then
					table.remove(self.marks, i)
				end
			end
			self.markClock = 0
		end
	end
	local list = self.dirty
	for i = #list, 1, -1 do
		local d = list[i]
		list[i] = nil
		self:_composite(d[1], d[2], d[3], d[4])
		if self.bare and not self.sameBare then
			self:_drawBare(d[1], d[2], d[3], d[4])
		end
	end
	self.sameBare = false
	if self.under then
		self:_breathe(dt)
	end
	if self.pores then -- Pores.luau, set by CustomerView
		self.pores:flush()
	end
end

function Skin:destroy()
	self.img:Destroy()
end

return Skin
