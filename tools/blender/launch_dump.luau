-- For render_launch.py, after faces_dump.luau's shims: the game's own customers, gloves, clippers and rooms as numbers.
-- ROOMS, DECOR and SCENES come from Python; emit(value) prints one JSON line. ToolDefs.luau's clippers (its plain Parts) are pasted in at CLIPPERS.
local BP, Chairs, Capes, Cloth, MD = requireShim(find("shared/BodyPose")), requireShim(find("shared/Chairs")), requireShim(find("shared/Capes")), requireShim(find("shared/Cloth")), requireShim(find("shared/MeshData"))
local function data(name) return requireShim(find("shared/meshes/" .. name)) end
local State, Orders = requireShim(find("shared/CustomerState")), requireShim(find("shared/Orders"))
local Variety, Skin, Hair, Accessories = requireShim(find("client/Variety")), requireShim(find("client/Skin")), requireShim(find("client/Hair")), requireShim(find("client/Accessories"))
Accessories.update = function() end
local headD, bodyD, capeD, handD = MD.decode(data("HeadData")), MD.decode(data("BodyData")), MD.decode(data("CapeData")), MD.decode(data("HandData"))

local function vec(a) return V3.new(a[1], a[2], a[3]) end
local function rot(a) return CF.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3])) end
local function turned(cf, n) return (cf * n - cf * V3.zero).Unit end

-- World CFrame of every bone, from a rig.json style pose { Bone = { rot, pos } }.
local function posed(bones, pose, root)
	local W, at = {}, {}
	for _, b in bones do
		local m = pose[b.name] or {}
		at[b.name] = b.position
		W[b.name] = (if b.parent then W[b.parent] * CF.new(b.position - at[b.parent]) else root * CF.new(b.position)) * CF.new(vec(m.pos or { 0, 0, 0 })) * rot(m.rot or { 0, 0, 0 })
	end
	return W
end
-- skin = { ids, weights } per vertex; bones = names and rest positions
local function skinned(skin, bones, W, P, N)
	local bind = {}
	for i, b in bones do bind[i] = W[b.name] * CF.new(-b.position) end
	local outP, outN = {}, {}
	for v, p in P do
		local q, n = V3.zero, V3.zero
		for k, b in skin[v].ids do
			local w = skin[v].weights[k]
			q += bind[b] * p * w
			n += (bind[b] * N[v] - bind[b] * V3.zero) * w
		end
		outP[v], outN[v] = q, n.Unit
	end
	return outP, outN
end
local function pairsOf(uvs)
	local uv = {}
	for i, u in uvs do uv[i] = { u.X, u.Y } end
	return uv
end
local function moved(em, cf)
	local P, N = {}, {}
	for i, p in em.attr.Vertex do P[i] = cf * p end
	for i, n in em.attr.Normal do N[i] = turned(cf, n) end
	return { P = P, N = N, C = em.attr.Color, T = em.face.v }
end

local function customer(who)
	local c, out = C3.fromRGB, {}
	local look = { skin = c(table.unpack(who.skin)), hair = c(table.unpack(who.hair)), eyes = c(table.unpack(who.eyes)), shirt = c(table.unpack(who.shirt)), scale = V3.one }
	local order = { name = who.name, look = look, services = {} }
	local state = State.new(headD, order, who.seed)
	local d = Variety.morph(headD, who.seed, look, who.name)
	d.looks = table.clone(d.looks)
	d.looks.beard, d.looks.earrings, d.looks.hat, d.looks.tips, d.looks.hair = nil, nil, nil, nil, who.style
	if not who.glasses then d.looks.glasses = nil end
	for cell, v in state.scalp do -- `cut` = that style as the game grades it; `side` = done only there, a cut in progress
		local p, n = headD.positions[v], headD.normals[v]
		state.hair[cell] = 1
		if who.cut and (not who.side or p.X * who.side > (who.from or 0)) then
			state.hair[cell] = Orders.hairTarget(who.cut, p, n)
		end
	end
	local skin = Skin.new(d, state, look, RandomShim.new(who.seed))
	Variety.paint(skin, d, state, look)
	local W = posed(d.bones, who.face, CF.identity)
	local P, N = skinned(d.skin, d.bones, W, d.positions, d.normals)
	local hex = string.gsub(buffer.tostring(skin.base), "(.)(.)(.).", function(r, g, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(g), string.byte(b))
	end)
	out.head = { P = P, N = N, uv = pairsOf(d.uvs), T = d.tris, tags = d.tags, skin = hex }

	local bind, index = {}, {}
	for i, b in d.bones do
		bind[i], index[b.name] = W[b.name] * CF.new(-b.position), i
	end
	local hair = Hair.new(d, state, look, RandomShim.new(who.seed), false)
	out.extras = { moved(hair.mesh, bind[index.Head] * CF.new(hair.center)) }
	local view = { decoded = d, order = order, state = state, model = nil, iHead = index.Head, boneIndex = index, bones = {} }
	for i in d.bones do view.bones[i] = { insts = {} } end
	local extras = Accessories.new(view)
	for _, pc in extras and extras.pieces or {} do
		table.insert(out.extras, moved(rawget(pc.part, "em"), bind[pc.bone] * pc.offset))
	end

	-- the seated body, settled the way render_body.py does it
	local b = BP.shape(bodyD, bodyD.bones, who.sil, who.build)
	local rig, chestAt = BP.new(b.bones, Chairs.get(who.chair), 3, who.sil, who.build), CF.new(V3.new(0, 0.6, 0.05))
	local m = who.face.Chest or {}
	local chest = chestAt * CF.new(vec(m.pos or { 0, 0, 0 })) * rot(m.rot or { 0, 0, 0 }) * chestAt:Inverse()
	local cs = who.cape and Cloth.rig(BP.shape(capeD, bodyD.bones, who.sil, who.build, Capes.BY_ID[who.cape].shape))
	local cape = cs and Cloth.new(cs.net)
	rig.wrap = if cs then Cloth.WRAP else 0
	for _ = 1, 150 do
		rig:step(1 / 60, chest, who.body)
		if cape then cape:step(1 / 60, rig, chest) end
	end
	local BW, rest = world(b.bones, rig.out, chest), {}
	for _, x in b.bones do rest[x.name] = x.position end
	local function cloth(src, shaped, tris)
		local shade = {}
		for i, x in src.colors do shade[i] = x.R end
		local Q, M = skinned(shaped.skin, shaped.bones, BW, shaped.positions, shaped.normals)
		return { P = Q, N = M, T = tris, uv = pairsOf(src.uvs), shade = shade }
	end
	out.body = cloth(bodyD, b, bodyD.tris)
	out.body.outfit = BP.outfit(look, who.seed)
	if cs then
		for name, at in world(cs.bones, rig.out, chest) do BW[name] = at end
		out.cape = cloth(capeD, cs, cs.tris)
		local px, hexes = Capes.pixels(who.cape), {}
		for i = 0, buffer.len(px) / 4 - 1 do
			hexes[i + 1] = string.format("%02x%02x%02x", buffer.readu8(px, i * 4), buffer.readu8(px, i * 4 + 1), buffer.readu8(px, i * 4 + 2))
		end
		out.cape.cloth = table.concat(hexes)
	end
	out.chair = Chairs.get(who.chair).parts
	return out
end

local function clippers()
	local parts, DEFS = {}, {}
	local BLOCK, BALL, CYL, NEON, METAL = "box", "ball", "cyl", "Neon", "Metal"
	local C, Vector3, CFrame, FWDCYL = C3.fromRGB, V3, CF, CF.Angles(0, math.pi / 2, 0)
	local function add(_, shape, size, cf, color, material, extra)
		local p = { shape = shape, size = size, cf = cf, color = color, material = material or "SmoothPlastic", alpha = extra and extra.Transparency or 0 }
		table.insert(parts, p)
		return p
	end
	local function at(x, y, z) return CF.new(x, y, z) end
	local function aim(dir, up) return CF.lookAt(V3.zero, dir.Unit, up or V3.yAxis) end
	local ClipperModel = { modelled = function() return false end }
	--CLIPPERS--
	DEFS.clippers.build(nil)
	return parts, DEFS.clippers.grip
end
local CLIP, GRIP = clippers()

-- A glove. tool = where the clippers are (the hand is found from the grip), else at / to / up = the cuff itself.
local function glove(g)
	local flip = if g.left then -1 else 1
	local function mx(p) return V3.new(p.X * flip, p.Y, p.Z) end
	local bones, pose, parts = {}, {}, {}
	for i, b in handD.bones do bones[i] = { name = b.name, parent = b.parent, position = mx(b.position) } end
	for name, r in g.pose do pose[name] = { rot = { r[1], r[2] * flip, r[3] * flip } } end
	local root, tool
	if g.tool then
		tool = CF.lookAt(vec(g.tool.at), vec(g.tool.to), vec(g.tool.up or { 0, 1, 0 })) * CF.Angles(0, 0, math.rad(g.tool.roll or 0))
		local R, U, B = GRIP.RightVector, GRIP.UpVector, -GRIP.LookVector
		local grip = if g.left then CF.fromMatrix(mx(GRIP.Position), V3.new(R.X, -R.Y, -R.Z), mx(U), mx(B)) else GRIP -- Hands.luau mirrorCF
		root = tool * (posed(bones, pose, CF.identity).Palm * CF.new(0, -0.25, -0.3) * grip):Inverse()
	else
		root = CF.lookAt(vec(g.at), vec(g.to), vec(g.up or { 0, 1, 0 }))
	end
	local P, N = {}, {}
	for i, q in handD.positions do P[i], N[i] = mx(q), mx(handD.normals[i]) end
	P, N = skinned(handD.skin, bones, posed(bones, pose, root), P, N)
	-- the rubber-hose arm other players see, bent round the elbow instead of folded there
	local back, s, elbow = root * V3.new(0, 0.02, 0.22), vec(g.shoulder), vec(g.elbow)
	local arm = {}
	for i = 0, 24 do
		local t = i / 24
		arm[i + 1] = s * (1 - t) ^ 2 + elbow * (2 * t * (1 - t)) + back * t ^ 2
	end
	table.insert(parts, { shape = "cyl", size = V3.new(0.24, 0.44, 0.44), cf = CF.lookAt(back, back + root.LookVector) * CF.Angles(0, math.pi / 2, 0), color = C3.fromRGB(250, 250, 255) })
	for _, c in tool and CLIP or {} do
		local p = table.clone(c)
		p.cf = tool * c.cf
		table.insert(parts, p)
	end
	return { P = P, N = N, T = handD.tris, C = handD.colors, arm = arm, parts = parts }
end

for _, tier in ROOMS do
	local shop, used = data("Shop" .. tier), {}
	for _, p in shop.place do used[p[1]] = true end
	for _, src in { shop, data("ShopKit") } do
		local d, tris = MD.decode(table.clone(src)), {}
		for _, t in d.tris do
			local name = d.tags[t[1]]
			if used[name] then
				tris[name] = tris[name] or {}
				table.insert(tris[name], t)
			end
		end
		emit({ P = d.positions, N = d.normals, C = d.colors, tris = tris, looks = src.pieces })
	end
	local rows = {}
	for i, p in shop.place do rows[i] = { p[1], p[2], p[3], p[4], p[5], p[6] or "" } end
	emit(rows)
	local sets, list = {}, {}
	for name, p in data("PropData").pieces do
		if table.find(p.tiers, tier) and (not p.decor or table.find(DECOR[tier] or {}, p.decor)) then
			local d = sets[p.set] or MD.decode(table.clone(data(p.set)))
			sets[p.set] = d
			for _, g in p.groups do
				local ids, P, N, C, T = {}, {}, {}, {}, {}
				for k = g[2], g[3] do
					local t = {}
					for j, v in d.tris[k] do
						if not ids[v] then
							table.insert(P, d.positions[v])
							table.insert(N, d.normals[v])
							table.insert(C, d.colors[v])
							ids[v] = #P
						end
						t[j] = ids[v]
					end
					table.insert(T, t)
				end
				table.insert(list, { kind = g[1], at = p.at, P = P, N = N, C = C, T = T })
			end
		end
	end
	emit(list)
end
for _, s in SCENES do
	local out = { customers = {}, gloves = {} }
	for i, w in s.customers do out.customers[i] = customer(w) end
	for i, g in s.gloves do out.gloves[i] = glove(g) end
	emit(out)
end
