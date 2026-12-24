-- Body: the seated customer below the neck (shirt, arms, hands, trousers, shoes) and the cape over it. Two data meshes, frozen
-- once per silhouette and build and cloned for every chair, so they cost no editable memory while people sit. Colours are small
-- frozen images: a palette per customer, a cloth pattern per cape (shared/Capes). Poses, IK and springs are shared/BodyPose.
-- Owned and driven by CustomerView.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local BodyPose = require(Shared:WaitForChild("BodyPose"))
local Capes = require(Shared:WaitForChild("Capes"))
local Clippings = require(Shared:WaitForChild("Clippings"))
local Chairs = require(Shared:WaitForChild("Chairs"))
local Looks = require(Shared:WaitForChild("Looks"))
local Motion = require(Shared:WaitForChild("Motion"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))

local Body = {}
Body.__index = Body

local COLUMNS, TEXEL = 8, 4 -- palette image: 8 colours, 4x4 px each (BodyData's UVs point at the column centres)
local KEEP = 12 -- shapes kept for the next customer; three chairs use six at most

local function decode(name: string)
	return MeshData.decode(require(Shared:WaitForChild("meshes"):WaitForChild(name)))
end

local templates, count = {}, 0 -- key -> { part, bones, cloth: what cut hair can lie on }
local function template(name: string, silhouette: string, build: string, key: string, only)
	key = name .. key .. silhouette .. build
	if not templates[key] then
		local decoded = decode(name)
		local data = BodyPose.shape(decoded, if name == "BodyData" then decoded.bones else decode("BodyData").bones, silhouette, build, only)
		local b = MeshBuilder.build(data, { name = if name == "BodyData" then "CustomerBody" else "CustomerCape", static = true, tris = data.tris })
		if not b then
			return nil
		end
		if templates[key] then -- build yields: another chair got there first
			b.part:Destroy()
			if b.mesh then
				b.mesh:Destroy()
			end
		else
			if count >= KEEP then -- customers hold clones, which share the frozen mesh
				templates, count = {}, 0
			end
			templates[key] = { part = b.part, bones = data.bones, keep = b.mesh, cloth = Clippings.cloth(data, name == "CapeData") }
			count += 1
		end
	end
	return templates[key]
end

local function image(w: number, h: number, px: buffer): Content?
	local ok, img = pcall(AssetService.CreateEditableImage, AssetService, { Size = Vector2.new(w, h) })
	if not ok or not img then
		return nil
	end
	img:WritePixelsBuffer(Vector2.zero, img.Size, px)
	-- frozen, not Object content: free of the editable budget, and HudCover's photo swaps every Object texture for the skin's
	local content = MeshBuilder.freeze(Content.fromObject(img))
	img:Destroy()
	return content
end

local function palette(colors: { Color3 }): Content?
	local px = buffer.create(COLUMNS * TEXEL * TEXEL * 4)
	for i = 0, COLUMNS * TEXEL * TEXEL - 1 do
		local c = colors[(i % (COLUMNS * TEXEL)) // TEXEL + 1] or colors[1]
		buffer.writeu8(px, i * 4, math.round(c.R * 255))
		buffer.writeu8(px, i * 4 + 1, math.round(c.G * 255))
		buffer.writeu8(px, i * 4 + 2, math.round(c.B * 255))
		buffer.writeu8(px, i * 4 + 3, 255)
	end
	return image(COLUMNS * TEXEL, TEXEL, px)
end

local cloth = {} -- cape id -> its pattern
local function pattern(id: string): Content?
	cloth[id] = cloth[id] or image(Capes.WIDTH, Capes.HEIGHT, Capes.pixels(id))
	return cloth[id]
end

local function clone(t, tex: Content?, plain: Color3): MeshPart
	local part = t.part:Clone()
	part.CanQuery, part.CanTouch = false, false -- tools test the head's own mesh
	if tex then
		part.TextureContent = tex
	else
		part.Color = plain
	end
	return part
end

local function bonesOf(part: MeshPart)
	local bones = {}
	for _, d in part:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name] = { inst = d, last = CFrame.identity }
		end
	end
	return bones
end

-- chair, cape = ids from Chairs and Capes (nil = stool, towel); woman = looks.woman, so the build goes with the face. Yields.
-- nil if the mesh does not fit in memory: the customer is then just the bust, as before.
function Body.new(look, seed: number, chair: string?, cape: string?, woman: boolean?)
	local silhouette, build = BodyPose.buildFor(Looks.get(seed).body, seed, woman)
	local t = template("BodyData", silhouette, build, "", nil)
	if not t then
		return nil
	end
	local colors = BodyPose.outfit(look, seed)
	local part = clone(t, palette(colors), colors[2]) -- without the image: all shirt beats all white
	part.Material = Enum.Material.Rubber -- like the head
	local chest
	for _, b in t.bones do
		if b.name == "Chest" then
			chest = CFrame.new(b.position)
		end
	end
	local self = setmetatable({
		part = part, bones = bonesOf(part), shape = t, chest = chest, chestInv = chest:Inverse(), silhouette = silhouette, build = build,
		trousers = colors[4], chair = chair, rig = BodyPose.new(t.bones, Chairs.get(chair), seed),
	}, Body)
	self:setCape(cape)
	return self
end

-- Sit on another chair: hands and feet travel to their new places.
function Body:setChair(id: string?)
	if id ~= self.chair then
		self.chair = id
		self.rig:setChair(Chairs.get(id))
	end
end

-- Change the cape. Yields; the old one stays on until the new one is ready.
function Body:setCape(id: string?)
	id = Capes.get(id)
	if id == self.capeId then
		return
	end
	self.capeId, self.capeSet = id, false
	local style = Capes.BY_ID[id]
	local shape = {}
	for tag in style.shape do
		table.insert(shape, tag)
	end
	table.sort(shape)
	local t = template("CapeData", self.silhouette, self.build, table.concat(shape), style.shape)
	local tex = t and pattern(id)
	if self.capeId ~= id then
		return -- changed again meanwhile
	end
	if self.cape then
		self.cape:Destroy()
		self.cape, self.capeBones = nil, nil
	end
	self.capeShape, self.capeSet = t, true
	if t then
		local cape = clone(t, tex, style.strip[3])
		cape.Material = (Enum.Material :: any)[style.material]
		cape.Reflectance = style.shine or 0
		cape.Transparency = if self.bare then 1 else 0
		self.cape, self.capeBones = cape, bonesOf(cape)
		if self.cf then
			cape:PivotTo(self.cf)
		end
		cape.Parent = self.part.Parent -- a sibling: HudCover copies poses part by part
	end
end

-- bare = no cape (on the way in and out); up = off the seat, where the open underside of the mesh would show.
function Body:setOut(bare: boolean, up: boolean)
	self.bare = bare
	if self.cape then
		self.cape.Transparency = if bare then 1 else 0
	end
	if up and not self.hips then
		local at, size = Motion.hips(self.silhouette, self.build)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = "Hips", size, self.trousers, self.part.Material
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		Instance.new("SpecialMesh", p).MeshType = Enum.MeshType.Sphere
		p.CFrame = (self.cf or self.part.CFrame) * at
		p.Parent = self.part.Parent
		self.hips, self.hipsAt = p, at
	elseif self.hips and not up then
		self.hips:Destroy()
		self.hips = nil
	end
end

function Body:show(parent: Instance)
	self.part.Parent = parent
	if self.cape then
		self.cape.Parent = parent
	end
end

function Body:destroy()
	self.capeId = nil -- a cape still being built is dropped
	self:setOut(true, false)
	self.part:Destroy()
	if self.cape then
		self.cape:Destroy()
	end
end

local function write(b, cf: CFrame, turn: number)
	-- Transform writes are the costly part: skip bones that moved < 0.001 stud or < turn (radians) since the last write
	local last = b.last
	if (cf.Position - last.Position).Magnitude > 0.001 or (cf.LookVector - last.LookVector).Magnitude > turn
		or (cf.UpVector - last.UpVector).Magnitude > turn then
		b.inst.Transform, b.last = cf, cf
	end
end

-- cf = the seat frame; chest = the head rig's Chest movement (bind-pose data point -> posed); expr = the face's expression;
-- cup = where the cup is while they drink (data space); spin = how far the chair is turned.
function Body:update(dt: number, cf: CFrame, chest: CFrame, expr: string, cup: Vector3?, spin: number?)
	if self.cf ~= cf then
		self.cf = cf
		self.part:PivotTo(cf)
		if self.cape then
			self.cape:PivotTo(cf)
		end
		if self.hips then
			self.hips.CFrame = cf * self.hipsAt
		end
	end
	local bones, cape = self.bones, self.capeBones
	local out = self.rig:step(dt, chest, expr, cup, spin)
	out.Chest = self.chestInv * chest * self.chest
	for name, t in out do
		if bones[name] then -- the Drape bones are the cape's alone
			write(bones[name], t, if string.find(name, "%d") then 0.012 else 0.0017) -- 20 finger bones: coarser
		end
		if cape and cape[name] and not self.bare then
			write(cape[name], t, 0.0017)
		end
	end
end

-- The cloth as it lies now, for Clippings: { { cloth, moves } }, the body and then the cape.
function Body:cloths()
	local out = { { cloth = self.shape.cloth, moves = Clippings.moves(self.shape.bones, self.rig.out) } }
	if self.capeShape then
		out[2] = { cloth = self.capeShape.cloth, moves = Clippings.moves(self.capeShape.bones, self.rig.out) }
	end
	return out
end

-- A slap or shove, velocity in the seat frame.
function Body:hit(vel: Vector3)
	self.rig:hit(vel)
end

return Body
