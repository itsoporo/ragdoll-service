-- For render_hair.py: the head, hair and glow the game's own code builds for each of PEOPLE, clipped by the same brush as the
-- game's clippers. Runs after the stand-ins at the top of faces_dump.luau.
local Quality = loaded["client/Quality"]
loaded["client/Hair"] = nil
services.GuiService = { ReducedMotionEnabled = true } -- the glow stands still: the same picture every time
local Orders, State, MeshData = requireShim(find("shared/Orders")), requireShim(find("shared/CustomerState")), requireShim(find("shared/MeshData"))
local Variety, Skin, Hair = requireShim(find("client/Variety")), requireShim(find("client/Skin")), requireShim(find("client/Hair"))
local MeshBuilder = requireShim(find("client/MeshBuilder"))
local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))

local bust = { neck = 0, torso = 1, collar = 1 }
local function part2(kind: string, em, at)
	print(kind)
	local pos = table.create(#em.attr.Vertex)
	for i, p in em.attr.Vertex do
		pos[i] = p + at
	end
	print(vec(pos))
	print(vec(em.attr.Normal))
	print(vec(em.attr.Color))
	print(faces(em.face.v))
end

for _, who in PEOPLE do
	Quality.tier = who.tier or "high"
	local order = Orders.generate(RandomShim.new(1), {}, true) -- Tilly
	local seed = who.seed or 328 -- (Shift's Tilly)
	if who.vip then -- the Daily VIP of that day, in the hat
		local Vip = requireShim(find("shared/Vip"))
		order = { name = "", look = { scale = V3.one }, line = "", personality = "chill", price = 1, services = {} }
		Vip.dress(order, who.vip, "")
		seed = Vip.seed(who.vip)
	end
	local look = order.look
	if who.scale then
		look.scale = V3.new(table.unpack(who.scale))
	end
	if who.hair then
		look.hair = C3.fromRGB(table.unpack(who.hair))
	end
	local state = State.new(head, order, seed)
	if who.style ~= "" then -- another starting cut on the same head; nobody is bald
		for i in state.hair do
			state.hair[i], state.hair0[i] = 1, 1
		end
	end
	if who.bald then
		for i in state.hair do
			state.hair[i] = 0
		end
	end
	if who.cut ~= "" then
		state.minLen = 0
	end
	local d = Variety.morph(head, seed, look, order.name)
	if who.style ~= "" then
		d.looks = table.clone(d.looks)
		d.looks.hair = who.style
	end
	if who.glasses or who.vip then
		d.looks = table.clone(d.looks)
		d.looks.glasses = if who.glasses then { kind = who.glasses, color = C3.new(0.1, 0.1, 0.12) } else d.looks.glasses
		d.looks.beard, d.looks.earrings = nil, nil
	end
	local skin = Skin.new(d, state, look, RandomShim.new(seed))
	Variety.paint(skin, d, state, look)
	local rest = {}
	for _, t in d.tris do
		local a, b, c = d.tags[t[1]], d.tags[t[2]], d.tags[t[3]]
		if not (bust[a] == 1 and bust[b] == 1 and bust[c] == 1) and a ~= "brow" then
			table.insert(rest, t)
		end
	end
	local drawn = d
	if ROUND[Quality.tier] then
		drawn, rest = MeshBuilder.rounded(d, rest)
	end
	local hair = Hair.new(d, state, look, RandomShim.new(seed), true)
	local goals = {}
	for cell, v in state.scalp do
		goals[cell] = Orders.hairTarget(if who.cut ~= "" then who.cut else "buzz", d.positions[v], d.normals[v])
	end
	local mesh = hair.mesh
	local function set(em) -- the game edits meshes in place
		local index = {}
		for _, kind in { "Vertex", "Normal", "Color" } do
			index[kind] = em.attr[kind]
		end
		local call = 0
		em.BatchSetValues = function(_, ids, list)
			local first = list[1]
			local kind = "Color"
			if typeofShim(first) ~= "Color3" then -- Hair:_redraw writes the points, then their normals
				kind = if call % 2 == 1 then "Normal" else "Vertex"
				call += 1
			end
			for i, id in ids do
				index[kind][id] = list[i]
			end
		end
	end
	set(mesh)
	if who.glow then
		hair.part.Parent = "model"
		hair:setGuide(goals)
	end
	-- strokes of the clippers over the part of the head x < upTo
	local left, nape = 0, math.huge
	for _, v in state.scalp do
		nape = if d.positions[v].Z > 0 and math.abs(d.positions[v].X) < 0.13 then math.min(nape, d.positions[v].Y) else nape
	end
	if who.upTo > -9 then
		for cell, v in state.scalp do
			local p = d.positions[v]
			if p.X < who.upTo then
				local groups = {}
				for _, c in hair:cellsNear(p, 0.24) do
					local len = if who.cut ~= "" then goals[c] else 0.2
					local q = d.positions[state.scalp[c]]
					if state.hair[c] > len and not (who.keep and math.abs(q.X) < 0.13 and q.Y < nape + 0.15 and q.Z > 0) then
						groups[len] = groups[len] or {}
						table.insert(groups[len], c)
					end
				end
				for len, cells in groups do
					State.apply(state, { t = "cut", cells = cells, len = len })
					hair:refresh(cells)
				end
			end
		end
		for cell, v in state.scalp do
			if d.positions[v].X < who.upTo - 0.3 and Orders.lengthOff(state.hair[cell], goals[cell]) > 0 then
				left += 1
			end
		end
	end
	if who.held then -- a hand on the side of the head (client/Grip)
		local at = d.positions[state.scalp[1]]
		for _, v in state.scalp do
			local p = d.positions[v]
			at = if p.X > at.X then p else at
		end
		hair:press(at)
	end
	if who.glow then
		hair.beatAt = 0
		hair:update(0, CF.identity)
	end
	local worn = {}
	if who.glasses or who.vip then
		local Accessories = requireShim(find("client/Accessories"))
		Accessories.update = function() end
		local view = { seed = seed, decoded = d, order = order, state = state, hair = hair, iHead = 1, boneIndex = {}, bones = {}, seat = CF.identity, _world = function() return CF.identity end }
		for i, b in d.bones do
			view.boneIndex[b.name], view.bones[i] = i, { insts = {} }
		end
		local extras = Accessories.new(view, who.vip ~= nil)
		local function wear(pc, cf)
			local em, at, normal = rawget(pc.part, "em"), {}, {}
			for i, p in em.attr.Vertex do
				at[i], normal[i] = cf * p, cf * em.attr.Normal[i] - cf.Position
			end
			table.insert(worn, { attr = { Vertex = at, Normal = normal, Color = em.attr.Color }, face = em.face })
		end
		for _, pc in extras.pieces do
			if pc.kind ~= "hat" and pc.part.Name ~= "Beard" then
				wear(pc, pc.offset)
			end
		end
		if who.vip then
			hair:tuck(extras.vip.brim)
			wear(extras.vip.hat, extras.vip.on * extras.vip.hat.offset)
		end
	end
	print("head", who.name, #rest, #hair.mesh.face.v, #hair.strands, left)
	print(vec(drawn.positions))
	print(vec(drawn.normals))
	print(vec(drawn.uvs))
	print(faces(rest))
	print((string.gsub(buffer.tostring(skin.base), "(.)(.)(.).", function(r, g, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(g), string.byte(b))
	end)))
	if who.grow then -- nobody has cut it for months (client/Puppet)
		for i, p in hair:grown(who.grow) do
			hair.mesh.attr.Vertex[i] = p - hair.center
		end
	end
	if who.snow then -- (client/Montage)
		local V, N, C, T, at = {}, {}, {}, {}, hair.pos[1] + V3.new(0, 0.3, -0.6)
		for i = 0, 16 do for j = 0, 32 do
			local a, b = i / 16 * math.pi, j / 16 * math.pi
			local n = V3.new(math.sin(a) * math.cos(b), math.cos(a), math.sin(a) * math.sin(b))
			table.insert(V, at + V3.new(n.X * 1.05, n.Y * 0.55, n.Z * 1.1)) table.insert(N, n) table.insert(C, C3.new(0.95, 0.97, 1))
			if i < 16 and j < 32 then local v = i * 33 + j + 1 table.insert(T, { v, v + 1, v + 33 }) table.insert(T, { v + 1, v + 34, v + 33 }) end
		end end
		part2("part", { attr = { Vertex = V, Normal = N, Color = C }, face = { v = T } }, V3.zero)
	end
	part2("part", hair.mesh, hair.center)
	for _, em in worn do
		part2("part", em, V3.zero)
	end
	for _, name in { "BodyData", "CapeData" } do
		local b = MeshData.decode(requireShim(find("shared/meshes/" .. name)))
		local tris, colors = {}, {}
		for _, t in b.tris do
			if name == "BodyData" or b.tags[t[1]] == "towel" then
				table.insert(tris, t)
			end
		end
		for i, tag in b.tags do
			colors[i] = if tag == "skin" then look.skin elseif tag == "shirt" then look.shirt else C3.new(0.93, 0.92, 0.86)
		end
		part2("part", { attr = { Vertex = b.positions, Normal = b.normals, Color = colors }, face = { v = tris } }, V3.zero)
	end
	print("end")
end
