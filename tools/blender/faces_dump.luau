-- Runs the real client code (Variety, Skin, Hair, Accessories) headless and prints what it built, for render_faces.py, which
-- puts the Roblox shims of tools/analysis/selftest.luau and the sources in front of this file and sets PEOPLE.
local env, plainEnv = {}, makeEnv
makeEnv = function(node)
	local e = plainEnv(node)
	for k, v in env do
		e[k] = v
	end
	return e
end
local function any() -- an Instance nobody looks at: remembers properties, answers every call with nothing
	return setmetatable({}, { __index = function(_, k)
		return if k == "Magnitude" then 0 else function() end
	end })
end
local function editable()
	local em, sets = { attr = {}, face = {} }, 0
	function em.BatchAdd(_, kind, list)
		local ids = table.create(#list)
		if kind == "Face" then
			em.face.v = list
		else
			em.attr[kind] = list
		end
		for i in list do
			ids[i] = i
		end
		return ids
	end
	function em.BatchSetFaceAttributes(_, _, list)
		sets += 1
		em.face[sets] = list
	end
	local function add(kind)
		return function(_, v)
			em.attr[kind] = em.attr[kind] or {}
			table.insert(em.attr[kind], v)
			return #em.attr[kind]
		end
	end
	em.AddVertex, em.AddNormal, em.AddColor = add("Vertex"), add("Normal"), add("Color")
	em.face.v = {}
	function em.AddTriangle(_, a, b, c)
		table.insert(em.face.v, { a, b, c })
		return #em.face.v
	end
	for _, name in { "SetFaceNormals", "SetFaceColors", "Destroy", "AddBone", "SetVertexBones", "SetVertexBoneWeights" } do
		em[name] = function() return 1 end
	end
	return em
end
local services = {
	AssetService = {
		CreateEditableMesh = editable,
		CreateEditableMeshAsync = function(_, em) return em end,
		CreateMeshPartAsync = function(_, em) return setmetatable({ em = em }, { __index = function() return function() end end }) end,
		CreateDataModelContentAsync = function() error("not here") end,
		CreateEditableImage = function() return { WritePixelsBuffer = function() end, Destroy = function() end } end,
	},
	ReplicatedStorage = { WaitForChild = function() return find("shared") end },
	Workspace = {},
}
env.game = { GetService = function(_, name) return services[name] end }
env.Content = { fromObject = function(em) return em end }
env.Enum = setmetatable({}, { __index = function(_, _) return setmetatable({}, { __index = function(_, k) return k end }) end })
env.Instance = { new = any }
env.warn = function() end -- "freeze failed" is expected here and would land among the numbers
loaded["client/Quality"] = { tier = "high", yieldSlice = function() end, get = function() return GRIDS[loaded["client/Quality"].tier] end } -- GRIDS: the hairGrid rows of Quality.luau
loaded["client/Sfx"] = {}

local function vec(list)
	local out = table.create(#list)
	for i, p in list do
		local kind = typeofShim(p)
		out[i] = if kind == "Color3" then string.format("%.4f %.4f %.4f", p.R, p.G, p.B) elseif kind == "Vector3" then string.format("%.4f %.4f %.4f", p.X, p.Y, p.Z) else string.format("%.6f %.6f", p.X, p.Y)
	end
	return table.concat(out, " ")
end
local function faces(list)
	local out = table.create(#list)
	for i, t in list do
		out[i] = t[1] - 1 .. " " .. t[2] - 1 .. " " .. t[3] - 1
	end
	return table.concat(out, " ")
end
local function part(em, at)
	local pos = table.create(#em.attr.Vertex)
	for i, p in em.attr.Vertex do
		pos[i] = p + at
	end
	print("part")
	print(vec(pos))
	print(vec(em.attr.Normal))
	print(vec(em.attr.Color))
	print(faces(em.face.v))
end

local NOSES = requireShim(find("shared/Faces")).NOSES
local allNoses = table.clone(NOSES)
local head = loaded["shared/MeshData"] or requireShim(find("shared/MeshData"))
head = head.decode(requireShim(find("shared/meshes/HeadData")))
local State = requireShim(find("shared/CustomerState"))
local Variety, Skin, Hair, Accessories = requireShim(find("client/Variety")), requireShim(find("client/Skin")), requireShim(find("client/Hair")), requireShim(find("client/Accessories"))
local Faces, sitter = requireShim(find("shared/Faces")), nil
local traits = Faces.traits
function Faces.traits(...) -- who.traits: their own values over the ones picked from the name
	local t = traits(...)
	for k, v in sitter and sitter.traits or {} do
		if type(v) == "table" and t[k] then
			for f, x in v do
				t[k][f] = x
			end
		else
			t[k] = v
		end
	end
	return t
end
for _, who in PEOPLE do
	sitter = who
	local c = C3.fromRGB
	local look = { skin = c(table.unpack(who.skin)), hair = c(table.unpack(who.hair)), eyes = c(table.unpack(who.eyes)), shirt = c(table.unpack(who.shirt)), scale = V3.new(table.unpack(who.scale)) }
	local order = { name = who.name, look = look, services = {} }
	local state = State.new(head, order, who.seed)
	if who.bald then -- the bare face
		for i in state.hair do
			state.hair[i] = 0
		end
	end
	if who.cut then -- fresh from the chair: every cell at its target (tools/hud/heads.py)
		for c, v in state.scalp do
			state.hair[c] = requireShim(find("shared/Orders")).hairTarget(who.cut, head.positions[v], head.normals[v])
		end
	end
	if who.wears then -- a hairstyle of Looks.HAIR, uncut (tools/hud/heads.py)
		state.hair = requireShim(find("shared/Looks")).startHair(head, state.scalp, who.wears)
	end
	if who.nose then -- the only one to pick from
		table.clear(NOSES)
		for _, no in allNoses do
			if no.name == who.nose then
				NOSES[1] = no
			end
		end
	end
	local d = Variety.morph(head, who.seed, look, who.name)
	if who.style then -- everything uncut, in this style (render_faces.py --seen)
		d.looks.hair, d.looks.hat = who.style, nil
		if who.style ~= "horseshoe" and who.style ~= "crown" then
			for i in state.hair do
				state.hair[i] = 1
			end
		end
	end
	if who.beard then -- whatever the seed says (tools/hud/heads.py)
		d.looks.beard = who.beard
	end
	d.looks.hair = who.wears or d.looks.hair
	if d.looks.glasses then
		d.looks.glasses.color = d.looks.glasses.color or C3.new(1, 1, 1)
	end
	local skin = Skin.new(d, state, look, RandomShim.new(who.seed))
	Variety.paint(skin, d, state, look)
	if who.pose then -- the widest the game goes: eyes shut (CustomerView LID_CLOSED), jaw down
		local turn, at = { LidUpperL = -78, LidUpperR = -78, LidLowerL = 17.6, LidLowerR = 17.6, Jaw = -30 }, {}
		local place, index = {}, {}
		for i, b in d.bones do
			index[b.name] = i
			local parent = b.parent and index[b.parent]
			at[i] = (if parent then at[parent] * CF.new(b.position - d.bones[parent].position) else CF.new(b.position)) * CF.Angles(math.rad(turn[b.name] or 0), 0, 0)
			place[i] = at[i] * CF.new(-b.position)
		end
		for v, p in d.positions do
			local q, n = V3.zero, V3.zero
			for k, b in d.skin[v].ids do
				q += place[b] * p * d.skin[v].weights[k]
				n += (place[b] * d.normals[v] - place[b] * V3.zero) * d.skin[v].weights[k]
			end
			d.positions[v], d.normals[v] = q, n.Unit
		end
	end
	print("head", who.name, d.looks.woman, string.format("%.2f", d.looks.age), d.looks.nose.name, who.yaw or 0)
	print(vec(d.positions))
	print(vec(d.normals))
	print(vec(d.uvs))
	print(faces(d.tris))
	print(table.concat(d.tags, " "))
	print((string.gsub(buffer.tostring(skin.base), "(.)(.)(.).", function(r, g, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(g), string.byte(b))
	end)))
	if who.cut or who.wears then
		local at, len = {}, {}
		for c, v in state.scalp do
			at[c], len[c] = d.positions[v], string.format("%.3f", state.hair[c])
		end
		print("cut")
		print(vec(at))
		print(table.concat(len, " "))
	end
	if not who.bald then
		local hair = Hair.new(d, state, look, RandomShim.new(who.seed))
		part(hair.mesh, hair.center)
		local view = { decoded = d, order = order, state = state, model = nil, iHead = 1, boneIndex = {}, bones = {} }
		for i, b in d.bones do
			view.boneIndex[b.name], view.bones[i] = i, { insts = {} }
		end
		Accessories.update = function() end
		d.looks.earrings = nil
		local extras = Accessories.new(view)
		for _, pc in extras and extras.pieces or {} do
			part(rawget(pc.part, "em"), if pc.part.Name == "Beard" then V3.zero else pc.offset.Position) -- a beard has bones: its points are where they belong
		end
	end
	if who.plugs then -- the golden nose plugs (render_faces.py --plugs)
		loaded["client/NosePlugs"] = { left = function() return 60 end }
		local gold = requireShim(find("shared/MeshData")).decode(requireShim(find("shared/meshes/NosePlug")))
		local view = { decoded = d, bones = {} }
		for i in d.bones do
			view.bones[i] = { dl = CF.new(0, 0, 0) }
		end
		local wear = requireShim(find("client/PlugsWear")).new(view)
		for side, cf in wear:frames() do
			local pos, nrm = {}, {}
			for i, p in gold.positions do
				pos[i], nrm[i] = cf * (p * wear.scale[side]), cf:VectorToWorldSpace(gold.normals[i])
			end
			part({ attr = { Vertex = pos, Normal = nrm, Color = gold.colors }, face = { v = gold.tris } }, V3.zero)
		end
	end
	print("end")
end
