-- Jewelry: what the gloves wear (Shared.JewelryList, meshes in Shared.meshes.jewelry). A piece is a skinned mesh on the glove's own
-- skeleton: it is frozen once per design and side, cloned per hand, and copies the glove's bone transforms every frame, so it
-- follows the joints in every pose and costs no editable memory. Metal and stone (or cloth) are two parts, two materials.
--   Jewelry.apply(hand, equip)   what this hand should wear (MetaConfig equip table); comes in when built
--   Jewelry.update()             every frame, after the hands are posed
--   Jewelry.show(viewport, id, make?)   one piece turning in a ViewportFrame; nil clears it. make() -> {instances}, middle, size:
--                                something else than a piece, under that name (client/MetaUI: a glove, a few tools)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MC = require(Shared:WaitForChild("MetaConfig"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local Body = require(script.Parent:WaitForChild("Body"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))

local Jewelry = {}

local OXIDE = 98 -- red of the blackened silver in JewelryList: it does not shine

local knitImage: Content? = nil
local function knit(): Content? -- ribs along u; the left edge is white, where everything that is not knitted points
	if not knitImage then
		local px = buffer.create(256 * 4 * 4)
		for i = 0, 256 * 4 - 1 do
			local x = i % 256
			local v = if x < 8 or x > 250 or x % 6 < 3 then 255 else 222
			buffer.writeu32(px, i * 4, bit32.bor(v, bit32.lshift(v, 8), bit32.lshift(v, 16), 0xFF000000))
		end
		knitImage = Body.image(256, 4, px)
	end
	return knitImage
end

local function breather() -- decoding is spread over frames: putting a watch on must not drop one
	local since = os.clock()
	return function()
		if os.clock() - since > 0.003 then
			task.wait()
			since = os.clock()
		end
	end
end

local templates = {} -- [id .. side] = { parts = {{part, center}}, center, size }
-- Yields. nil = no memory for it right now.
local function template(id: string, left: boolean)
	local it = MC.ITEM_BY_ID[id]
	left = left and it.kind ~= "watch" -- a dial reads the same on either wrist
	local key = id .. (if left then "L" else "R")
	if templates[key] then
		return templates[key]
	end
	-- (a copy of the table: the decode cache is by table, and this one is only needed once)
	local d = MeshData.decode(table.clone(require(Shared:WaitForChild("meshes"):WaitForChild("jewelry"):WaitForChild(id))), breather())
	if left then
		d = Hands.mirror(d)
	end
	local tris = { metal = {}, soft = {} }
	for _, t in d.tris do
		table.insert(tris[d.tags[t[1]]], t)
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in d.positions do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local out = { parts = {}, center = (lo + hi) / 2, size = hi - lo }
	for tag, list in tris do
		if #list == 0 then
			continue
		end
		local b = MeshBuilder.build(d, { name = "Jewel", static = true, tris = list })
		if not b then
			return nil
		elseif b.mesh then -- not frozen: kept, it would hold memory the customers need all session
			b.part:Destroy()
			b.mesh:Destroy()
			return nil
		end
		local part = b.part
		part.CanQuery, part.CanTouch, part.CastShadow, part.DoubleSided = false, false, false, true
		if tag == "metal" then
			part.Material = Enum.Material.Metal
			part.Reflectance = if it.rgb[1] == OXIDE then 0 else 0.08
		else
			part.Reflectance = if it.kind == "mitt" or it.kind == "watch" then 0 else 0.04
			if id == "mitt_cashmere_rib" then
				local img = knit()
				if img then
					part.TextureContent = img
				end
			end
		end
		table.insert(out.parts, { part = part, center = b.center })
	end
	templates[key] = templates[key] or out
	return templates[key]
end

-- The end of the sleeve, over the open back of the glove where the cuff was: rings of {Z, radius} from under the glove's skin to
-- inside the first link.
local HEM = { { 0.151, 0.166 }, { 0.158, 0.181 }, { 0.165, 0.185 }, { 0.201, 0.191 }, { 0.25, 0.186 }, { 0.3, 0.165 } }
local HEM_SIDES = 24
local function hem()
	if not templates.hem then
		local d = { positions = {}, normals = {}, uvs = {}, colors = {}, tris = {}, tags = {}, bones = {} }
		for r, ring in HEM do
			local before, after = HEM[math.max(r - 1, 1)], HEM[math.min(r + 1, #HEM)]
			local slope = (before[2] - after[2]) / (after[1] - before[1])
			for i = 0, HEM_SIDES - 1 do
				local a = i / HEM_SIDES * 2 * math.pi
				local out = Vector3.new(math.cos(a), math.sin(a), 0)
				table.insert(d.positions, out * ring[2] + Vector3.new(0, 0, ring[1]))
				table.insert(d.normals, (out + Vector3.new(0, 0, slope)).Unit)
				table.insert(d.uvs, Vector2.zero)
				table.insert(d.colors, Color3.new(1, 1, 1))
				table.insert(d.tags, "sleeve")
				if r > 1 then
					local v, w = (r - 1) * HEM_SIDES + i + 1, (r - 1) * HEM_SIDES + (i + 1) % HEM_SIDES + 1
					table.insert(d.tris, { v - HEM_SIDES, w - HEM_SIDES, v })
					table.insert(d.tris, { v, w - HEM_SIDES, w })
				end
			end
		end
		local b = MeshBuilder.build(d, { name = "Hem", rigid = true, static = true })
		if not b then
			return nil
		elseif b.mesh then
			b.part:Destroy()
			b.mesh:Destroy()
			return nil
		end
		b.part.CanQuery, b.part.CanTouch, b.part.CastShadow = false, false, false
		templates.hem = templates.hem or { parts = { { part = b.part, center = b.center } } }
	end
	return templates.hem
end

-- The cuff goes while something is on the wrist, and with bare skin: its vertices fold up inside the wrist (one edit; the mesh
-- stays the same, so whoever holds it notices nothing).
local INSIDE = Vector3.new(0, 0, 0.1)
local function setCuff(h, on: boolean)
	local m = h.mesh
	if not m.mesh or (h.cuffOff == true) == not on then
		return
	end
	h.cuffOff = not on
	for i, tag in m.decoded.tags do
		if tag == "cuff" then
			m.mesh:SetPosition(m.vertexId[i], if on then m.decoded.positions[i] else INSIDE)
		end
	end
end

local worn = {} -- [hand] = {[id or "hem"] = { {part, at = CFrame, bones = {[name] = Bone}} }}

local function build(h, id: string, piece)
	for _ = 1, 10 do -- a phone may be out of mesh memory while a customer is built
		local t = if id == "hem" then hem() else template(id, h.left)
		if not (worn[h] and worn[h][id] == piece and h.model.Parent) then
			return -- taken off, or the partner left, meanwhile
		end
		for _, p in if t then t.parts else {} do
			local part, bones = p.part:Clone(), {}
			for _, b in part:GetDescendants() do
				if b:IsA("Bone") then
					bones[b.Name] = b
				end
			end
			if id == "hem" then
				part.Color = h.sleeve
			end
			part.LocalTransparencyModifier = h.ghost or 0
			part.Parent = h.model
			table.insert(piece, { part = part, at = CFrame.new(p.center), bones = bones })
		end
		if t then
			return
		end
		task.wait(3)
	end
	warn("[Jewelry] could not build", id)
end

function Jewelry.apply(h, equip)
	if not (h.mesh and h.mesh.bones) then
		return -- the plain glove made of parts wears nothing
	end
	local side = if h.left then "L" else "R"
	local want = {}
	for _, place in MC.PLACES do
		local id = equip[place .. side]
		if id then
			want[id] = true
		end
	end
	local cuff = not equip["wrist" .. side] and not MC.ITEM_BY_ID[equip.glove].skin
	if not cuff then
		want.hem = true
	end
	setCuff(h, cuff)
	local has = worn[h] or {}
	worn[h] = has
	for id, piece in has do
		if not want[id] then
			has[id] = nil
			for _, p in piece do
				p.part:Destroy()
			end
		end
	end
	for id in want do
		if not has[id] then
			has[id] = {}
			task.spawn(build, h, id, has[id])
		end
	end
end

local showing = nil -- {camera, center, distance}

function Jewelry.update()
	local list, cfs = {}, {}
	local tick6 = CFrame.Angles(0, -math.rad(os.clock() % 60 * 6), 0) -- a watch's second hand
	for h, pieces in worn do
		if not h.model.Parent then
			worn[h] = nil -- a partner's hands were removed (the parts went with the model)
			continue
		end
		for _, piece in pieces do
			for _, p in piece do
				table.insert(list, p.part)
				table.insert(cfs, h.cf * p.at)
				for name, bone in p.bones do
					local from = h.mesh.bones[name]
					if from then
						bone.Transform = from.Transform
					elseif not h.remote then
						bone.Transform = tick6
					end
				end
			end
		end
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if showing then -- turns a little to and fro, seen as the wearer sees it
		local from = CFrame.Angles(0, math.sin(os.clock() * 0.7) * 0.8, 0) * Vector3.new(0, 0.75, 0.66)
		showing.camera.CFrame = CFrame.lookAt(showing.center + from * showing.distance, showing.center)
	end
end

function Jewelry.show(vf: ViewportFrame, id: string?, make: (() -> ({ Instance }?, Vector3, Vector3))?)
	if vf:GetAttribute("Piece") == id then
		return
	end
	vf:SetAttribute("Piece", id)
	for _, o in vf:GetChildren() do
		if not o:IsA("UIBase") then -- (its outline and its spring stay)
			o:Destroy()
		end
	end
	showing = nil
	if not id then
		return
	end
	task.spawn(function()
		local world = Instance.new("WorldModel") -- skinned parts keep their bones only in one
		local center, size
		if make then
			local things
			things, center, size = make()
			for _, o in things or {} do
				o.Parent = world
			end
		else
			local t = template(id, false)
			for _, p in if t then t.parts else {} do
				local part = p.part:Clone()
				part.CFrame = CFrame.new(p.center)
				part.Parent = world
			end
			if t then
				center, size = t.center, t.size
			end
		end
		if not center or vf:GetAttribute("Piece") ~= id then
			world:Destroy() -- something else was picked meanwhile
			return
		end
		world.Parent = vf
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.Parent = vf
		vf.CurrentCamera = camera
		showing = { camera = camera, center = center, distance = size.Magnitude / 2 / math.sin(math.rad(15)) * 0.9 }
	end)
end

return Jewelry
