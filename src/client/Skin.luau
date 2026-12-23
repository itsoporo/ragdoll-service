-- Skin: one 512x512 EditableImage per customer. A baked base (skin tone, blush, freckles, lips, stubble,
-- eyes/teeth colours) plus 256x256 coverage layers (foam, mask, cream, makeup) composited into dirty
-- rectangles only. Private to CustomerView.
local AssetService = game:GetService("AssetService")

local Skin = {}
Skin.__index = Skin

local SIZE, L = 512, 256
local FLIP_V = false -- set true if MeshData ever stores bottom-up V
local MAX_DIRTY = 8

local readu8, writeu8 = buffer.readu8, buffer.writeu8
local floor, clamp, min, max, sin, cos = math.floor, math.clamp, math.min, math.max, math.sin, math.cos

local C = Color3.fromRGB
local COLORS = {
	lip = C(205, 80, 95), eyewhite = C(248, 248, 244), pupil = C(18, 18, 26), mouth = C(110, 28, 40),
	tongue = C(236, 112, 124), tooth = C(252, 250, 240), blush = C(240, 110, 125), stain = C(196, 160, 70),
}
local MAKEUP = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Orders")).MAKEUP
local EMPTY = table.freeze({})
local MAKEUP_ALPHA = { lips = 0.88, blush = 0.38, shadow = 0.6 }
local MAKEUP_REGION = { lips = 2, blush = 1, shadow = 1 } -- 1 skin, 2 lips
local LAYERS = { "wash", "mask", "cream" }

local function hash(x: number, y: number): number
	local n = sin(x * 12.9898 + y * 78.233) * 43758.5453
	return n - floor(n)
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
	local P, N, UV, T = decoded.positions, decoded.normals, decoded.uvs, decoded.tags
	local nv = #P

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
	local freckles = rng:NextNumber() < 0.45

	local vr, vg, vb, vBlush, vFreck, vScalp, vRegion, vTooth = {}, {}, {}, {}, {}, {}, {}, {}
	for i = 1, nv do
		local tag, p = T[i], P[i]
		local c = Skin.tagColor(tag, look)
		vr[i], vg[i], vb[i] = c.R, c.G, c.B
		local skin = isSkinTag(tag)
		vRegion[i] = if skin then 1 elseif tag == "lip" then 2 else 0
		vScalp[i] = if tag == "scalp" then 1 else 0
		vTooth[i] = if string.sub(tag, 1, 5) == "tooth" then (tonumber(string.sub(tag, 6)) or 0) else 0
		local front = clamp(-(N[i] and N[i].Z or -1), 0, 1)
		if skin and tag ~= "scalp" then
			local s = fw * 0.15
			vBlush[i] = max(gauss(p.X - (x0 + fw * 0.2), p.Y - cheekY, s), gauss(p.X - (x1 - fw * 0.2), p.Y - cheekY, s)) * front
			vFreck[i] = if freckles then gauss((p.X - midX) * 0.45, p.Y - (y0 + fh * 0.45), fh * 0.12) * front else 0
		else
			vBlush[i], vFreck[i] = 0, 0
		end
	end

	-- background = skin tone so seams bleed into skin, never into black
	local base = self.base
	local bg = bit32.bor(floor(look.skin.R * 255), bit32.lshift(floor(look.skin.G * 255), 8), bit32.lshift(floor(look.skin.B * 255), 16), 0xFF000000)
	for i = 0, SIZE * SIZE - 1 do
		buffer.writeu32(base, i * 4, bg)
	end

	local hr, hg, hb = look.hair.R * 0.75, look.hair.G * 0.75, look.hair.B * 0.75
	local blR, blG, blB = COLORS.blush.R, COLORS.blush.G, COLORS.blush.B
	local region, toothBuf, blushBuf = self.region, self.tooth, self.blush
	local toothBox, blushBox = self.toothBox, { SIZE, SIZE, -1, -1 }
	local skinArea, E = 0, -0.03

	for _, t in decoded.tris do
		local a, b, c = t[1], t[2], t[3]
		local ax, ay = uvToPx(UV[a])
		local bx, by = uvToPx(UV[b])
		local cx, cy = uvToPx(UV[c])
		local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
		if math.abs(area) > 1e-6 then
			local rgA, rgB, rgC = vRegion[a], vRegion[b], vRegion[c]
			local tri_region = if rgA == rgB and rgB == rgC then rgA else max(rgA, rgB, rgC)
			if tri_region == 1 then
				skinArea += math.abs(area) * 0.5
			end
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
							if fr > 0.08 and hash(px // 3, py // 3) > 1 - 0.13 * fr then
								r, g, bl = r * 0.8, g * 0.72, bl * 0.66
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
	self.blushBox = blushBox
	return skinArea
end

-- decoded = MeshData result, state = CustomerState, look = order.look
function Skin.new(decoded, state, look, rng: Random)
	local img = AssetService:CreateEditableImage({ Size = Vector2.new(SIZE, SIZE) })
	if not img then
		return nil
	end
	local self = setmetatable({
		img = img, state = state, look = look,
		base = buffer.create(SIZE * SIZE * 4),
		region = buffer.create(L * L), tooth = buffer.create(L * L), blush = buffer.create(L * L),
		wash = buffer.create(L * L), mask = buffer.create(L * L), cream = buffer.create(L * L),
		mkA = buffer.create(L * L), mkC = buffer.create(L * L * 3),
		toothBox = {}, box = {}, dirty = {}, marks = {}, markClock = 0,
		have = { wash = {}, mask = {}, cream = {}, makeup = {}, teeth = {} }, redness = 0,
	}, Skin)

	local skinArea = self:_bake(decoded, look, rng)
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(SIZE, SIZE), self.base) -- once, at creation

	-- face cells -> pixel centres; brush radius from skin texel area per cell
	self.cellX, self.cellY, self.cellPos = {}, {}, {}
	for cell, v in state.face do
		self.cellX[cell], self.cellY[cell] = uvToPx(decoded.uvs[v])
		self.cellPos[cell] = decoded.positions[v]
	end
	local r = math.sqrt(skinArea / max(#state.face, 1)) * 0.85
	self.r = clamp(r, 2, 28) -- 512 px
	self:sync()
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
	local R = self.r * (if name == "makeup" and only == 1 then 1.6 else 1)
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
	local entry = MAKEUP[tonumber(value) or 1] or MAKEUP[1]
	return entry.color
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
		if removed and not (name == "mask" and self.peelY) then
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
function Skin:mark(cell: number?, radiusScale: number, amount: number)
	if not cell or not self.cellX[cell] then
		return
	end
	local m = { x = self.cellX[cell], y = self.cellY[cell], r = self.r * radiusScale, a = amount }
	table.insert(self.marks, m)
	if #self.marks > 8 then
		table.remove(self.marks, 1)
	end
	self:_dirty(m.x - m.r, m.y - m.r, m.x + m.r, m.y + m.r)
end

function Skin:startPeel()
	local b = self.box.mask
	if b and not self.peelY then
		self.peelY, self.peelT = b[2], 0
	end
end

function Skin:_composite(x0, y0, x1, y1)
	local w, h = x1 - x0 + 1, y1 - y0 + 1
	local out = buffer.create(w * h * 4)
	local base, region, toothBuf, blushBuf = self.base, self.region, self.tooth, self.blush
	local wash, mask, cream, mkA, mkC = self.wash, self.mask, self.cream, self.mkA, self.mkC
	local teeth, red, marks, peelY = self.state.teeth or {}, self.redness * 0.55, self.marks, self.peelY
	local nm = #marks
	local sR, sG, sB = COLORS.stain.R, COLORS.stain.G, COLORS.stain.B
	local o = 0
	for y = y0, y1 do
		local row = (y // 2) * L
		for x = x0, x1 do
			local bi = (y * SIZE + x) * 4
			local r, g, b = readu8(base, bi) / 255, readu8(base, bi + 1) / 255, readu8(base, bi + 2) / 255
			local li = row + x // 2
			if readu8(region, li) > 0 then
				local rd = readu8(blushBuf, li) / 255 * red
				for k = 1, nm do
					local m = marks[k]
					local dx, dy = x - m.x, y - m.y
					local d2 = (dx * dx + dy * dy) / (m.r * m.r)
					if d2 < 1 then
						rd += m.a * (1 - d2)
					end
				end
				if rd > 0 then
					rd = min(rd, 0.75)
					r, g, b = r + (0.88 - r) * rd, g + (0.22 - g) * rd, b + (0.28 - b) * rd
				end
				local a = readu8(mkA, li)
				if a > 0 then
					local k = a / 255
					r = r + (readu8(mkC, li * 3) / 255 - r) * k
					g = g + (readu8(mkC, li * 3 + 1) / 255 - g) * k
					b = b + (readu8(mkC, li * 3 + 2) / 255 - b) * k
				end
				local cr = readu8(cream, li)
				if cr > 0 then -- glossy sheen: lighten and slightly desaturate
					local k = cr / 255 * 0.32
					r, g, b = r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
				end
				local f = readu8(wash, li)
				if f > 0 then
					local k = f / 255 * 0.93
					local s = 0.9 + 0.1 * sin(x * 0.8 + sin(y * 0.45) * 2) * cos(y * 0.7 - x * 0.2)
					r, g, b = r + (0.97 * s - r) * k, g + (0.98 * s - g) * k, b + (1.0 * s - b) * k
				end
				local m = readu8(mask, li)
				if m > 0 then
					local k = m / 255 * 0.95
					local mr, mg, mb = 0.55, 0.82, 0.62
					if peelY then
						if y < peelY then
							k = 0
						elseif y < peelY + 6 then -- curled lifted edge
							mr, mg, mb = 0.78, 0.94, 0.82
						end
					end
					local n = 0.94 + 0.06 * hash(x, y)
					r, g, b = r + (mr * n - r) * k, g + (mg * n - g) * k, b + (mb * n - b) * k
					if peelY and y < peelY and y >= peelY - 4 then -- shadow under the peeling sheet
						r, g, b = r * 0.85, g * 0.85, b * 0.85
					end
				end
			end
			local tid = readu8(toothBuf, li)
			if tid > 0 then
				local s = (teeth[tid] or 0) * 0.75
				r, g, b = r + (sR - r) * s, g + (sG - g) * s, b + (sB - b) * s
			end
			writeu8(out, o, floor(clamp(r, 0, 1) * 255))
			writeu8(out, o + 1, floor(clamp(g, 0, 1) * 255))
			writeu8(out, o + 2, floor(clamp(b, 0, 1) * 255))
			writeu8(out, o + 3, 255)
			o += 4
		end
	end
	self.img:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, h), out)
end

function Skin:update(dt: number)
	if self.peelY then
		local b = self.box.mask
		self.peelT += dt
		local t = min(self.peelT / 0.9, 1)
		local prev = self.peelY
		self.peelY = b[2] + (b[4] - b[2] + 8) * (1 - (1 - t) * (1 - t))
		self:_dirty(b[1], prev - 6, b[3], self.peelY + 8)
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
				m.a -= self.markClock * 0.18
				self:_dirty(m.x - m.r, m.y - m.r, m.x + m.r, m.y + m.r)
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
	end
end

function Skin:destroy()
	self.img:Destroy()
end

return Skin
