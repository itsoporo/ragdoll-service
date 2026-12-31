-- MeshData: unpacks the generated mesh modules (Shared.meshes.HeadData / HandData, written by
-- tools/blender/*.py) into plain tables. Pure Luau, runs on server and client. Contract: design/ARCHITECTURE.md.
--
-- Blob layout (little endian, base64 in `data` chunks): positions u16x3 (quantised to lo..hi), normals
-- octahedral u8x2, uvs u16x2 (0..1, v down), palette colour u8, tag u8, bone ids u8x4 (0-based), weights u8x4
-- (sum 255), triangles u16x3 (0-based).
-- decode(data, pause?, unpack?): pause() is called every few hundred items, so a big set can be spread over frames.
-- unpack(text) -> buffer does the base64 instead (the engine's own is far faster, but this file runs without the engine).
local MeshData = {}

local cache = setmetatable({}, { __mode = "k" })

local B64 = {}
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do
		B64[string.byte(alphabet, i)] = i - 1
	end
end

local function base64(s: string, pause: (() -> ())?): buffer
	local n = #s
	local pad = 0
	if string.sub(s, -2) == "==" then
		pad = 2
	elseif string.sub(s, -1) == "=" then
		pad = 1
	end
	local out = buffer.create(n // 4 * 3 - pad)
	local o = 0
	local size = buffer.len(out)
	for i = 1, n, 4 do
		if pause and i % 4096 == 1 then
			pause()
		end
		local a, b, c, d = string.byte(s, i, i + 3)
		local v = bit32.bor(
			bit32.lshift(B64[a], 18),
			bit32.lshift(B64[b], 12),
			bit32.lshift(B64[c] or 0, 6),
			B64[d] or 0
		)
		buffer.writeu8(out, o, bit32.rshift(v, 16))
		if o + 1 < size then
			buffer.writeu8(out, o + 1, bit32.band(bit32.rshift(v, 8), 255))
		end
		if o + 2 < size then
			buffer.writeu8(out, o + 2, bit32.band(v, 255))
		end
		o += 3
	end
	return out
end

local function hexColor(h: string): Color3
	return Color3.fromHex(h)
end

function MeshData.decode(data, pause: (() -> ())?, unpack: ((string) -> buffer)?)
	local hit = cache[data]
	if hit then
		return hit
	end
	assert(data.format == 1, "MeshData: unknown format")
	local text = table.concat(data.data)
	local blob = if unpack then unpack(text) else base64(text, pause)
	local n, t = data.n, data.t
	local lo = Vector3.new(data.lo[1], data.lo[2], data.lo[3])
	local span = Vector3.new(data.hi[1], data.hi[2], data.hi[3]) - lo
	local sx, sy, sz = span.X / 65535, span.Y / 65535, span.Z / 65535

	local oPos, oNrm = 0, 6 * n
	local oUv = oNrm + 2 * n
	local oCol = oUv + 4 * n
	local oTag = oCol + n
	local oIds = oTag + n
	local oW = oIds + 4 * n
	local oTri = oW + 4 * n
	assert(buffer.len(blob) == oTri + 6 * t, "MeshData: blob size mismatch")

	local palette = {}
	for i, h in data.colors do
		palette[i - 1] = hexColor(h)
	end

	local readu16, readu8 = buffer.readu16, buffer.readu8
	local positions, normals, uvs, colors = table.create(n), table.create(n), table.create(n), table.create(n)
	local tags, skin = table.create(n), table.create(n)
	-- Most vertices belong entirely to one bone (every vertex of a rigid prop).
	-- Share immutable influences per bone instead of allocating three tables per vertex.
	local single = {}
	for i = 0, n - 1 do
		if pause and i % 256 == 0 then
			pause()
		end
		local p = oPos + i * 6
		positions[i + 1] = Vector3.new(
			lo.X + readu16(blob, p) * sx,
			lo.Y + readu16(blob, p + 2) * sy,
			lo.Z + readu16(blob, p + 4) * sz
		)
		local x = readu8(blob, oNrm + i * 2) / 255 * 2 - 1
		local y = readu8(blob, oNrm + i * 2 + 1) / 255 * 2 - 1
		local z = 1 - math.abs(x) - math.abs(y)
		if z < 0 then
			x, y = (1 - math.abs(y)) * (if x >= 0 then 1 else -1), (1 - math.abs(x)) * (if y >= 0 then 1 else -1)
		end
		normals[i + 1] = Vector3.new(x, y, z).Unit
		uvs[i + 1] = Vector2.new(readu16(blob, oUv + i * 4) / 65535, readu16(blob, oUv + i * 4 + 2) / 65535)
		colors[i + 1] = palette[readu8(blob, oCol + i)]
		tags[i + 1] = data.tags[readu8(blob, oTag + i) + 1]
		if buffer.readu32(blob, oW + i * 4) == 255 then -- little-endian {255, 0, 0, 0}
			local id = readu8(blob, oIds + i * 4) + 1
			if not single[id] then
				single[id] = table.freeze({ ids = table.freeze({ id }), weights = table.freeze({ 1 }) })
			end
			skin[i + 1] = single[id]
			continue
		end
		local ids, weights = {}, {}
		for k = 0, 3 do
			local w = readu8(blob, oW + i * 4 + k)
			if w > 0 then
				table.insert(ids, readu8(blob, oIds + i * 4 + k) + 1)
				table.insert(weights, w / 255)
			end
		end
		skin[i + 1] = { ids = ids, weights = weights }
	end
	local tris = table.create(t)
	for i = 0, t - 1 do
		if pause and i % 1024 == 0 then
			pause()
		end
		local p = oTri + i * 6
		tris[i + 1] = { readu16(blob, p) + 1, readu16(blob, p + 2) + 1, readu16(blob, p + 4) + 1 }
	end
	local bones = table.create(#data.bones)
	for i, b in data.bones do
		bones[i] = { name = b[1], parent = b[2], position = Vector3.new(b[3][1], b[3][2], b[3][3]) }
	end

	local decoded = {
		positions = positions, normals = normals, uvs = uvs, colors = colors, tris = tris,
		bones = bones, skin = skin, tags = tags,
	}
	cache[data] = decoded
	return decoded
end

return MeshData
