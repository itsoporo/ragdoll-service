-- Body: the seated customer below the neck (shirt, arms, hands, trousers, shoes). One data mesh, frozen once per build
-- (slim / regular / broad / round, with or without the barber's cape) and cloned for every chair, so it costs no editable memory while people sit. Colours
-- come from a tiny palette image per customer. Poses, IK and springs are shared/BodyPose. Owned and driven by CustomerView.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local BodyPose = require(Shared:WaitForChild("BodyPose"))
local Looks = require(Shared:WaitForChild("Looks"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))

local Body = {}
Body.__index = Body

local COLUMNS, TEXEL = 8, 4 -- palette image: 8 colours, 4x4 px each (BodyData's UVs point at the column centres)

local templates = {} -- build name .. cape -> { part, center, bones } shared by all chairs, never destroyed

local function template(build: string, cape: boolean)
	local name = build .. (if cape then "+cape" else "")
	if not templates[name] then
		local data = BodyPose.scaled(MeshData.decode(require(Shared:WaitForChild("meshes"):WaitForChild("BodyData"))), build, cape)
		local b = MeshBuilder.build(data, { name = "CustomerBody", static = true, tris = data.tris })
		if not b then
			return nil
		end
		if templates[name] then -- build yields: another chair got there first
			b.part:Destroy()
			if b.mesh then
				b.mesh:Destroy()
			end
		else
			templates[name] = { part = b.part, bones = data.bones, keep = b.mesh }
		end
	end
	return templates[name]
end

local function palette(colors: { Color3 }): Content?
	local ok, img = pcall(AssetService.CreateEditableImage, AssetService, { Size = Vector2.new(COLUMNS * TEXEL, TEXEL) })
	if not ok or not img then
		return nil
	end
	local px = buffer.create(COLUMNS * TEXEL * TEXEL * 4)
	for i = 0, COLUMNS * TEXEL * TEXEL - 1 do
		local c = colors[(i % (COLUMNS * TEXEL)) // TEXEL + 1] or colors[1]
		buffer.writeu8(px, i * 4, math.round(c.R * 255))
		buffer.writeu8(px, i * 4 + 1, math.round(c.G * 255))
		buffer.writeu8(px, i * 4 + 2, math.round(c.B * 255))
		buffer.writeu8(px, i * 4 + 3, 255)
	end
	img:WritePixelsBuffer(Vector2.zero, img.Size, px)
	-- frozen, not Object content: free of the editable budget, and HudCover's photo swaps every Object texture for the skin's
	local content = MeshBuilder.freeze(Content.fromObject(img))
	img:Destroy()
	return content
end

-- nil if the mesh does not fit in memory: the customer is then just the bust, as before.
function Body.new(look, seed: number, cape: boolean)
	local t = template(BodyPose.buildFor(Looks.get(seed).body), cape)
	if not t then
		return nil
	end
	local part = t.part:Clone()
	part.Material = Enum.Material.Rubber -- like the head
	part.CanQuery, part.CanTouch = false, false -- tools test the head's own mesh
	local colors = BodyPose.outfit(look, seed)
	local tex = palette(colors)
	if tex then
		part.TextureContent = tex
	else
		part.Color = colors[2] -- all shirt beats all white
	end
	local bones = {}
	for _, d in part:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name] = { inst = d, last = CFrame.identity }
		end
	end
	local chest
	for _, b in t.bones do
		if b.name == "Chest" then
			chest = CFrame.new(b.position)
		end
	end
	return setmetatable({ part = part, bones = bones, chest = chest, chestInv = chest:Inverse(), rig = BodyPose.new(t.bones, seed) }, Body)
end

local function write(b, cf: CFrame)
	-- Transform writes are the costly part: skip bones that moved < 0.1 degree / 0.001 stud since the last write
	local last = b.last
	if (cf.Position - last.Position).Magnitude > 0.001 or (cf.LookVector - last.LookVector).Magnitude > 0.0017
		or (cf.UpVector - last.UpVector).Magnitude > 0.0017 then
		b.inst.Transform, b.last = cf, cf
	end
end

-- cf = the seat frame; chest = the head rig's Chest movement (bind-pose data point -> posed); expr = the face's expression;
-- cup = where the cup is while they drink (data space).
function Body:update(dt: number, cf: CFrame, chest: CFrame, expr: string, cup: Vector3?)
	if self.cf ~= cf then
		self.cf = cf
		self.part:PivotTo(cf)
	end
	local bones = self.bones
	write(bones.Chest, self.chestInv * chest * self.chest)
	for name, t in self.rig:step(dt, chest, expr, cup) do
		write(bones[name], t)
	end
end

-- A slap or shove, velocity in the seat frame.
function Body:hit(vel: Vector3)
	self.rig:hit(vel)
end

return Body
