-- Runs the real client code (Variety, Skin, Accessories) headless and prints the posed heads of the catalogue's models, for cast.py,
-- which puts the Roblox shims (tools/analysis/selftest.luau, the top of tools/blender/faces_dump.luau) and PEOPLE in front of this.
for _, who in PEOPLE do
	local c = C3.fromRGB
	local look = { skin = c(table.unpack(who.skin)), hair = c(table.unpack(who.hair)), eyes = c(table.unpack(who.eyes)), shirt = c(200, 60, 80), scale = V3.new(1, 1, 1) }
	local order = { name = who.name, look = look, services = {} }
	local state = State.new(head, order, who.seed)
	for i in state.hair do
		state.hair[i] = 0 -- the picture has its own hair (draw.py)
	end
	state.pimples, state.blackheads = {}, {}
	local d = Variety.morph(head, who.seed, look, who.name)
	for k, v in who.looks or {} do -- brows, beard, glasses
		d.looks[k] = if v == "none" then nil else v
	end
	d.looks.hat, d.looks.earrings = nil, nil
	local skin = Skin.new(d, state, look, RandomShim.new(who.seed))
	Variety.paint(skin, d, state, look)
	local at, index, place = {}, {}, {}
	for i, b in d.bones do
		index[b.name] = i
		local p = who.pose[b.name] or { 0, 0, 0, 0, 0, 0 }
		local parent = b.parent and index[b.parent]
		at[i] = (if parent then at[parent] * CF.new(b.position - d.bones[parent].position) else CF.new(b.position))
			* CF.new(p[4], p[5], p[6]) * CF.Angles(math.rad(p[1]), math.rad(p[2]), math.rad(p[3]))
		place[i] = at[i] * CF.new(-b.position)
	end
	local pos, nrm = {}, {}
	for v, p in d.positions do
		local q, n = V3.zero, V3.zero
		for k, b in d.skin[v].ids do
			q += place[b] * p * d.skin[v].weights[k]
			n += (place[b] * d.normals[v] - place[b] * V3.zero) * d.skin[v].weights[k]
		end
		pos[v], nrm[v] = q, n.Unit
	end
	print("head", who.id)
	print(vec(pos))
	print(vec(nrm))
	print(vec(d.uvs))
	print(faces(d.tris))
	print(table.concat(d.tags, " "))
	print((string.gsub(buffer.tostring(skin.base), "(.)(.)(.).", function(r, g, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(g), string.byte(b))
	end)))
	-- glasses, beard: built in bind pose, carried by their bone
	local view = { decoded = d, order = order, state = state, model = nil, iHead = 1, boneIndex = {}, bones = {} }
	for i, b in d.bones do
		view.boneIndex[b.name], view.bones[i] = i, { insts = {} }
	end
	Accessories.update = function() end
	local extras = Accessories.new(view)
	for _, pc in extras and extras.pieces or {} do
		local em = rawget(pc.part, "em")
		if em then
			local cf = place[index.Head]
			local P, N = {}, {}
			for i, p in em.attr.Vertex do
				P[i], N[i] = cf * (p + pc.offset.Position), cf * em.attr.Normal[i] - cf * V3.zero
			end
			print("part")
			print(vec(P))
			print(vec(N))
			print(vec(em.attr.Color))
			print(faces(em.face.v))
		end
	end
	print("end")
end
