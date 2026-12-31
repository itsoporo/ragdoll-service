-- Rigid MeshBuilder inputs, drawn in thousandths of a stud from the feet. Nose is -Z.
local V, rgb = Vector3.new, Color3.fromRGB

return function(gold: boolean, scale: number)
	local function surface()
		return { positions = {}, normals = {}, colors = {}, uvs = {}, tris = {}, bones = {} }
	end
	local shell, wings = surface(), surface()
	local ink = rgb(32, 33, 56)
	local coat = if gold then rgb(255, 188, 34) else rgb(57, 83, 119)
	local shade = if gold then rgb(175, 80, 10) else ink
	local shine = if gold then rgb(255, 239, 148) else rgb(89, 187, 202)
	local function vertex(d, p, n, color)
		local i = #d.positions + 1
		d.positions[i], d.normals[i] = p * (scale / 1000), n
		d.colors[i], d.uvs[i] = color, Vector2.zero
		return i
	end

	-- Join successive cross sections, including a single vertex at either pole.
	local function join(a, b)
		for i = 1, math.max(#a, #b) do
			local x, y = a[i] or a[1], b[i] or b[1]
			local u, v = a[i % #a + 1], b[i % #b + 1]
			if x ~= u then table.insert(shell.tris, { x, u, y }) end
			if y ~= v then table.insert(shell.tris, { u, v, y }) end
		end
	end

	local ruby = rgb(222, 24, 56)
	local function lobe(center, radius, base, light, sides, profile)
		local prev = { vertex(shell, center - V(0, 0, radius.Z), -Vector3.zAxis, base) }
		for row, section in profile do
			local z, width, tint = section[1], section[2], section[3] or base
			local ring = {}
			for i = 1, sides do
				local angle = i * 2 * math.pi / sides
				local p = V(math.cos(angle) * width, math.sin(angle) * width, z)
				local n = (p / radius).Unit
				local color = tint:Lerp(light, math.max(0, n.Y) ^ 3 * 0.85)
				if base == ruby and (row + i) % 2 == 0 then
					color = color:Lerp(rgb(255, 98, 68), 0.32)
				end
				table.insert(ring, vertex(shell, center + p * radius, n, color))
			end
			join(prev, ring)
			prev = ring
		end
		join(prev, { vertex(shell, center + V(0, 0, radius.Z), Vector3.zAxis, base) })
	end

	-- A tapered triangular tube, with a shared ring at each bend.
	local function stroke(points, widths, color)
		local prev
		for i, p in points do
			local axis = ((points[i + 1] or p) - (points[i - 1] or p)).Unit
			local u = axis:Cross(Vector3.yAxis).Unit
			local v = axis:Cross(u)
			local ring = {}
			for j = 1, 3 do
				local a = j * 2 * math.pi / 3
				local n = u * math.cos(a) + v * math.sin(a)
				table.insert(ring, vertex(shell, p + n * widths[i], n, color))
			end
			if prev then join(prev, ring) end
			prev = ring
		end
	end

	local round = { { -0.81, 0.59 }, { -0.31, 0.95 }, { 0.31, 0.95 }, { 0.81, 0.59 } }
	lobe(V(0, 110, -110), V(77, 64, 63), shade, coat, 10, round)
	lobe(V(0, 106, -6), V(84, 76, 88), coat, shine, 10, round)
	lobe(V(0, 96, 101), V(71, 62, 81), coat, shine, 10, {
		{ -0.78, 0.7 }, { -0.42, 1 }, { -0.28, 0.91, shade }, { -0.19, 1 },
		{ 0.15, 0.97 }, { 0.27, 0.85, shade }, { 0.36, 0.9 }, { 0.69, 0.69 }, { 0.88, 0.42, shade },
	})
	for _, s in { -1, 1 } do
		lobe(V(54*s, 130, -150), V(46, 51, 42), ruby, rgb(255, 130, 94), 10, round)
		local white = rgb(255, 248, 225)
		lobe(V(55*s, 162, -180), V(11, 10, 8), white, white, 6, { { 0, 1 } })
		stroke({ V(16*s, 153, -139), V(23*s, 190, -168), V(43*s, 205, -177) }, { 6, 5, 3 }, ink)
		for k = -1, 1 do
			stroke({
				V(46*s, 86, 40*k), V((112-15*k*k)*s, 68, 83*k),
				V((122-12*k*k)*s, 5, 116*k), V((139-13*k*k)*s, 3, 135*k),
			}, { 9, 8, 6, 3 }, ink)
		end

		-- Both membranes share one translucent part. The opaque ribs belong to the shell.
		local function wing(x, z)
			return V(x*s, 153 + 0.19*z + 0.1*x, z)
		end
		local root, tip = wing(34, -18), wing(176, 241)
		local rim = { root, wing(106, 21), wing(175, 99), wing(203, 165), wing(201, 214),
			tip, wing(141, 235), wing(103, 199), wing(64, 112) }
		local normal = V(-0.1*s, 1, -0.19).Unit
		local hub = wing(127, 129)
		local center = vertex(wings, hub, normal, rgb(193, 238, 255))
		local edge = {}
		for _, p in rim do
			table.insert(edge, vertex(wings, p, normal, rgb(247, 252, 255)))
		end
		for i, a in edge do
			local b = edge[i % #edge + 1]
			table.insert(wings.tris, if s == 1 then { center, b, a } else { center, a, b })
		end
		local vein = if gold then coat else rgb(91, 147, 178)
		stroke({ root, rim[2], rim[3], rim[4], rim[5], tip }, { 5, 4, 4, 3, 3, 2 }, vein)
		stroke({ root, hub, tip }, { 4, 3, 2 }, vein)
		stroke({ rim[8], hub, rim[3] }, { 2, 3, 2 }, vein)
	end
	return shell, wings
end
