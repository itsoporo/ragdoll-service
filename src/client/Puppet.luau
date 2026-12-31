-- Puppet: a crowd made of the game's own customers, cheap enough for a phone (client/Montage). One CustomerView is copied once
-- (Puppet.mould): its head, face and hair as frozen content, which costs no editable memory. Every puppet is a clone of such a
-- head on a real Body in a shirt of its own, moved by the same plans (shared/Motion) and the same rig (shared/BodyPose) as a
-- customer. No jelly, no hair physics, no rays: they are only there to be seen.
local AssetService = game:GetService("AssetService")
local Orders = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Orders"))
local Body = require(script.Parent:WaitForChild("Body"))
local Cover = require(script.Parent:WaitForChild("HudCover"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local Puppet = {}
Puppet.__index = Puppet

local FACES = { "idle", "happy", "annoyed", "surprised" }
local SKIP = { CustomerBody = true, CustomerCape = true, Phone = true }
local TINTED = { Hair = true, BrowL = true, BrowR = true, Beard = true, FacialHair = true }
local GROWN = { 1.2, 1.45, 1.7 } -- the lengths of hair nobody has cut (Hair:grown), each a frozen mesh of its own
local SIZE = 512 -- of client/Skin's image; its `region` buffer (1 = skin, 2 = lip, 3 = lid) is half as wide

local function bend(at: Vector3, turn: Vector3): CFrame
	return CFrame.new(at) * CFrame.Angles(turn.X, turn.Y, turn.Z) * CFrame.new(-at)
end

-- client/Skin's picture on a skin of another colour, as pixels: darker than the skin gets darker with it, and what is lighter (blush, shine)
-- keeps its share of the way to white. Lips are part skin, so only that part moves. Eyes, teeth and mouth stay. Yields.
function Puppet.repaint(skin, to: Color3): buffer
	local was, out = skin.tone, buffer.create(SIZE * SIZE * 4)
	buffer.copy(out, 0, skin.base)
	local face, lips, bare, k = {}, {}, 0xFF000000, 1 - skin.lipTone
	for i, c in { "R", "G", "B" } do
		local a, b = math.floor((was :: any)[c] * 255), math.floor((to :: any)[c] * 255)
		local f, l = {}, {}
		for v = 0, 255 do
			f[v] = math.floor(if v <= a then v * b / math.max(a, 1) else b + (v - a) * (255 - b) / (255 - a)) * 256 ^ (i - 1)
			l[v] = math.clamp(math.floor(v + (b - a) * k), 0, 255) * 256 ^ (i - 1)
		end
		face[i], lips[i] = f, l
		bare += a * 256 ^ (i - 1) -- (what Skin lays under everything: no region, but skin at the seams)
	end
	for y = 0, SIZE - 1 do
		if y % 16 == 0 then
			Quality.yieldSlice()
		end
		for x = 0, SIZE - 1 do
			local at = (y * SIZE + x) * 4
			local region, px = buffer.readu8(skin.region, (y // 2) * (SIZE // 2) + x // 2), buffer.readu32(out, at)
			if region > 0 or px == bare then
				local map = if region == 2 then lips else face
				buffer.writeu32(out, at, 0xFF000000 + map[1][px % 256] + map[2][px // 256 % 256] + map[3][px // 65536 % 256])
			end
		end
	end
	return out
end

-- One more skin for the clones of a head (mould.skins). It costs a frozen picture (1 MB) and, for a moment, an editable one. Yields.
function Puppet.recolour(mould, to: Color3)
	local ok, picture = pcall(function()
		return mould.skin and Body.image(SIZE, SIZE, Puppet.repaint(mould.skin, to))
	end)
	table.insert(mould.skins, if ok and picture then { tone = to, picture = picture } else false) -- (false: no memory, they keep the skin they have)
end

-- The hair of clone k: one of the game's colours. A tint can only darken, so black hair stays black.
local function tint(hair: Color3, k: number): (Color3, Color3)
	local list = {}
	for _, c in Orders.HAIR do
		if math.max(c.R - hair.R, c.G - hair.G, c.B - hair.B) < 0.05 and hair.R + hair.G + hair.B - c.R - c.G - c.B > 0.2 then
			table.insert(list, c)
		end
	end
	local c = list[(k - 2) % math.max(#list, 1) + 1]
	if not c then
		return hair, Color3.new(1, 1, 1)
	end
	return c, Color3.new(math.min(c.R / math.max(hair.R, 0.01), 1), math.min(c.G / math.max(hair.G, 0.01), 1), math.min(c.B / math.max(hair.B, 0.01), 1))
end

-- The same hair, longer and longer: { k, part, at = where it is in the space of the head }. It costs an editable copy for a moment; without
-- the memory for one, fewer of them or none. Yields.
function Puppet.lengths(hair)
	local list = {}
	local ok, em = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(hair.mesh))
	if not ok or not em then
		return list
	end
	local fine, err = pcall(function()
		for _, k in GROWN do
			Quality.yieldSlice()
			local points, lo, hi = hair:grown(k), Vector3.one * math.huge, -Vector3.one * math.huge
			for _, p in points do
				lo, hi = lo:Min(p), hi:Max(p)
			end
			local center = (lo + hi) * 0.5 -- (a MeshPart is centred on the mesh bounds)
			for v, p in points do
				points[v] = p - center
			end
			em:BatchSetValues(hair.vid, points)
			local mesh = assert(MeshBuilder.freeze(Content.fromObject(em)), "no memory for longer hair")
			local part = AssetService:CreateMeshPartAsync(mesh, { CollisionFidelity = Enum.CollisionFidelity.Box })
			part.Name, part.Material, part.DoubleSided = "Hair", hair.part.Material, true
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			table.insert(list, { k = k, part = part, at = CFrame.new(center) })
		end
	end)
	if not fine then
		warn("[Puppet]", err)
	end
	em:Destroy()
	return list
end

-- A head to make puppets of, out of a CustomerView, which stays as it was. grows = its hair can get longer than it is (Puppet:grow).
-- nil if it does not work out. Yields.
function Puppet.mould(view, grows: boolean?)
	if not view.body then
		return nil
	end
	local faces = {}
	for _, name in FACES do
		view:express(name, 2)
		for _ = 1, 8 do -- (0.8 s for the springs to settle)
			view:_frame(0.1, 12, false)
		end
		local pose = {}
		for _, bones in { view.build.bones, view.face.bones } do
			for id, bone in bones do
				pose[id] = bone.Transform
			end
		end
		faces[name] = pose
		task.wait() -- one face a frame: all four at once is a hitch on a phone
	end
	view:express("idle", 0)
	view:_frame(0.1, 12, false)
	local head, root = view:_world(view.iHead):Inverse(), view.cf:Inverse()
	local at = {}
	for _, name in { "Chest", "Neck", "Head" } do
		at[name] = view.bones[view.boneIndex[name]].pos
	end
	local model = Cover.snapshot(view.model) -- (copies the pose before it yields)
	if not model then
		return nil
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local skinned = part:FindFirstChildWhichIsA("Bone") ~= nil
			if SKIP[part.Name] or part.Transparency >= 1 then
				part:Destroy()
			else
				part:SetAttribute("Skinned", skinned)
				part:SetAttribute("At", (if skinned then root else head) * part.CFrame)
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, skinned
			end
		end
	end
	local look, looks, skin = view.order.look, view.decoded.looks, view.skin
	local hair = view.hair
	return {
		crown = hair and hair.pos[1], -- the whorl, in the space of the head: whatever grows, this stays
		long = if grows and hair and not hair.under then Puppet.lengths(hair) else {}, -- (under a hat it lies flat)
		model = model, faces = faces, at = at, seed = view.seed, look = look, woman = looks.woman, uses = 0, skins = {},
		skin = skin and { base = skin.base, region = skin.region, tone = look.skin, lipTone = looks.lipTone or 0.5 }, -- (plain buffers: no editable memory)
	}
end

-- k = how many this head has made with this one. The first looks as the customer came; the others take turns with the skins of the head
-- (Puppet.recolour), wear other hair colours and no glasses, and every other one has no beard.
-- On the first chair and in the first cape (shared/Chairs, shared/Capes). nil if the body does not fit in memory. Yields.
function Puppet.new(mould, shirt: Color3, seed: number, k: number)
	local look, dye = table.clone(mould.look), Color3.new(1, 1, 1)
	local skin = mould.skins[(k - 1) % (#mould.skins + 1)]
	look.shirt = shirt
	if skin then
		look.skin = skin.tone
	end
	if k > 1 then
		look.hair, dye = tint(look.hair, k)
	end
	local body = Body.new(look, seed, nil, nil, mould.woman)
	if not body then
		return nil
	end
	local self = setmetatable({ mould = mould, look = look, body = body, model = mould.model:Clone(), parts = {}, bones = {}, o = {} }, Puppet)
	self.model.Name = "Puppet"
	for _, part in self.model:GetDescendants() do
		if k > 1 and part:IsA("BasePart") then
			local name = part.Name
			if name == "Glasses" or k % 2 == 0 and (name == "Beard" or name == "FacialHair") or skin and name == "Part" then -- ("Part": pimples and the like, in the old skin)
				part:Destroy()
				continue
			elseif TINTED[name] then
				part.Color = dye
			elseif skin and part:IsA("MeshPart") and part.TextureContent.SourceType ~= Enum.ContentSourceType.None then
				part.TextureContent = skin.picture
			end
		end
		if part:IsA("BasePart") then
			table.insert(self.parts, { part = part, at = part:GetAttribute("At"), skinned = part:GetAttribute("Skinned") })
		elseif part:IsA("Bone") then
			self.bones[part.Name] = self.bones[part.Name] or {}
			table.insert(self.bones[part.Name], part)
		end
	end
	body:setOut(true) -- (Body.setOut(false) puts the cape on)
	body:show(self.model)
	self:express("idle")
	return self
end

function Puppet:express(name: string)
	if self.face == name then
		return
	end
	self.face = name
	for id, cf in self.mould.faces[name] do
		if id ~= "Chest" and id ~= "Neck" and id ~= "Head" then
			for _, bone in self.bones[id] or {} do
				bone.Transform = cf
			end
		end
	end
end

-- One frame. root = where their data space is; o = what a Motion plan filled in (free, chest, neck, head, spin); face = FACES;
-- calm = the arms stay with the plan, whatever the face says.
function Puppet:step(dt: number, root: CFrame, o, face: string, calm: boolean?)
	local at = self.mould.at
	local none = Vector3.zero
	local chest = bend(at.Chest, o.chest or none)
	local head = chest * bend(at.Neck, o.neck or none) * bend(at.Head, o.head or none)
	for name, turn in { Chest = o.chest or none, Neck = o.neck or none, Head = o.head or none } do
		for _, bone in self.bones[name] or {} do
			bone.Transform = CFrame.Angles(turn.X, turn.Y, turn.Z)
		end
	end
	self:express(face)
	for _, p in self.parts do
		p.part.CFrame = root * (if p.skinned then p.at else head * p.at)
	end
	self.body.rig.free = o.free
	self.body:update(dt, root, chest, if calm then "idle" else face, nil, o.spin or 0)
end

-- One exposure of a time-lapse: the pose is there at once, without the arms' springy way into it.
function Puppet:snap(root: CFrame, o, face: string, calm: boolean?)
	self:step(1, root, o, face, calm) -- (the expression's pose settles, and the wrists know where they belong)
	local none = Vector3.zero
	for _, a in self.body.rig.arms do
		a.p, a.v, a.flop, a.flopV = a.goal, none, none, none
	end
	self:step(0, root, o, face, calm)
end

-- How much hair: 1 = as they came, 0 = none at all, more = nobody has cut it for months (the nearest length the head was made with).
-- Seen from the next step on.
function Puppet:grow(k: number)
	local p = self:hair()
	if not p then
		return
	end
	self.own = self.own or { k = 1, part = p.part, at = p.at }
	local want = self.own
	for _, long in self.mould.long do
		want = if math.abs(long.k - k) < math.abs(want.k - k) then long else want
	end
	if want.k ~= (p.k or 1) then
		if p.part == self.own.part then
			p.part.Parent = nil
		else
			p.part:Destroy()
		end
		p.k, p.at, p.part = want.k, want.at, if want == self.own then want.part else want.part:Clone()
		p.part.Color, p.part.Parent = self.own.part.Color, self.model
	end
	p.part.LocalTransparencyModifier = if k > 0 then 0 else 1
end

-- Something on their head, `at` in the space of the head, until Puppet:bare.
function Puppet:wear(part: BasePart, at: CFrame)
	part.Parent = self.model
	table.insert(self.parts, { part = part, at = at, worn = true })
end

function Puppet:bare()
	for i = #self.parts, 1, -1 do
		if self.parts[i].worn then
			table.remove(self.parts, i).part:Destroy()
		end
	end
end

-- Their hair: { part, at = where it is in the space of the head }, nil for a bald one.
function Puppet:hair()
	for _, p in self.parts do
		if p.part.Name == "Hair" then
			return p
		end
	end
	return nil
end

function Puppet:show(parent: Instance?)
	if self.model.Parent ~= parent then
		self.model.Parent = parent
	end
end

function Puppet:destroy()
	self.body:destroy()
	self.model:Destroy()
end

return Puppet
