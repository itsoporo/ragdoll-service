-- For render_hair.py: the head, hair and glow the game's own code builds for each of PEOPLE, clipped by the same brush as the
-- game's clippers. Runs after the stand-ins at the top of faces_dump.luau.
local Quality = loaded["client/Quality"]
local Orders, State, MeshData = requireShim(find("shared/Orders")), requireShim(find("shared/CustomerState")), requireShim(find("shared/MeshData"))
local Variety, Skin, Hair = requireShim(find("client/Variety")), requireShim(find("client/Skin")), requireShim(find("client/Hair"))
local MeshBuilder = requireShim(find("client/MeshBuilder"))
local head = MeshData.decode(requireShim(find("shared/meshes/HeadData")))
services.GuiService = { ReducedMotionEnabled = false }

local bust = { neck = 0, torso = 1, collar = 1 }
local function part2(kind: string, em, at, colors)
	print(kind)
	local pos = table.create(#em.attr.Vertex)
	for i, p in em.attr.Vertex do
		pos[i] = p + at
	end
	print(vec(pos))
	print(vec(em.attr.Normal))
	print(vec(em.attr.Color or colors))
	print(faces(em.face.v))
end

for _, who in PEOPLE do
	Quality.tier = who.tier or "high"
	local order = Orders.generate(RandomShim.new(1), {}, true) -- Tilly
	local look = order.look
	if who.hair then
		look.hair = C3.fromRGB(table.unpack(who.hair))
	end
	local seed = 328 -- (Shift's Tilly)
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
	local hair = Hair.new(d, state, look, RandomShim.new(seed), false)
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
			local kind = if typeofShim(first) == "Color3" then "Color" elseif call % 3 == 1 then "Normal" else "Vertex"
			call += 1
			if em.glows then
				kind = if typeofShim(first) == "Color3" then "Color" else "Vertex"
			end
			for i, id in ids do
				index[kind][id] = list[i]
			end
		end
	end
	set(mesh)
	if who.glow then
		hair:addGlow()
		hair.glow.mesh.glows = true
		set(hair.glow.mesh)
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
		hair:_flushGlow()
	end
	print("head", who.name, #rest, #hair.mesh.face.v, #hair.strands, left)
	print(vec(drawn.positions))
	print(vec(drawn.normals))
	print(vec(drawn.uvs))
	print(faces(rest))
	print((string.gsub(buffer.tostring(skin.base), "(.)(.)(.).", function(r, g, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(g), string.byte(b))
	end)))
	part2("part", hair.mesh, hair.center)
	if who.glow then
		local white = table.create(#hair.glow.mesh.attr.Vertex, C3.new(1, 1, 1))
		part2("glow", hair.glow.mesh, hair.center, white)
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
