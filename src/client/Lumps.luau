-- Lumps: plain parts riding on the customer's head, one per face or scalp cell. Always the foam (real, thick, white lather),
-- and everything Skin and Hair would have drawn when the device had no memory left for them: masks, cream, makeup, dirty
-- teeth, hair. Parts cost no editable budget, so work stays visible. Private to CustomerView.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MAKEUP = require(Shared:WaitForChild("Orders")).MAKEUP
local Quality = require(script.Parent:WaitForChild("Quality"))

local Lumps = {}
Lumps.__index = Lumps

local C = Color3.fromRGB
local FOAM, MASK, MASK_SET, CREAM, STAIN = C(235, 244, 255), C(100, 205, 125), C(178, 222, 172), C(255, 250, 236), C(196, 160, 70)

local function anchor(model: Model)
	local p = Instance.new("Part")
	p.Name = "Lumps"
	p.Size = Vector3.one * 0.05
	p.Transparency = 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = model
	return p
end

-- view = a CustomerView with its geometry ready; noSkin / noHair = stand in for those too
function Lumps.new(view, noSkin: boolean, noHair: boolean)
	local self = setmetatable({
		view = view, noSkin = noSkin, noHair = noHair,
		head = anchor(view.model), jaw = anchor(view.model),
		parts = {}, -- [key] = {part, weld, kind, size}
		maskStep = 0,
		wiped = {}, -- [face cell] = 0..1 of its foam rinsed off (seen before the rinse op lands)
		foamCells = {},
	}, Lumps)
	self.foam = Instance.new("Model")
	self.foam.Name = "Foam"
	if Quality.tier ~= "low" then -- the salon's warm lamps turn white foam beige: a white wash over the shading
		local glow = Instance.new("Highlight")
		glow.FillColor, glow.FillTransparency, glow.OutlineTransparency = C(255, 255, 255), 0.55, 1
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Enabled = false
		glow.Parent = self.foam
		self.glow = glow
	end
	self.foam.Parent = view.model
	-- lather sits on a spread of cells: the nose and lips are ten times denser than the forehead
	local P, gap, kept = view.decoded.positions, if Quality.tier == "low" then 0.15 else 0.1, {}
	for cell, v in view.state.face do
		local free = true
		for _, q in kept do
			if (P[v] - q).Magnitude < gap then
				free = false
				break
			end
		end
		if free then
			table.insert(kept, P[v])
			table.insert(self.foamCells, cell)
		end
	end
	self:update()
	self:sync()
	return self
end

-- One lump: a ball ("ball") or a flat disc on the skin ("disc") of `size` studs at vertex v. size nil removes it.
function Lumps:_put(key, v: number, shape: string, size: number?, color: Color3?, lift: number?)
	local e = self.parts[key]
	if not size or (e and e.shape ~= shape) then
		if e then
			e.part:Destroy()
			self.parts[key], e = nil, nil
		end
		if not size then
			return
		end
	end
	if not e then
		local d, view = self.view.decoded, self.view
		local part = Instance.new("Part")
		part.Name = "Lump"
		part.Shape = if shape == "ball" then Enum.PartType.Ball else Enum.PartType.Cylinder
		part.Material = Enum.Material.SmoothPlastic
		part.Massless, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local n = d.normals[v]
		local up = n:Cross(if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
		local root = if view.dom[v] == view.iJaw then self.jaw else self.head
		local weld = Instance.new("Weld")
		weld.C0 = CFrame.fromMatrix(d.positions[v] + n * (lift or 0), n, up) -- X out of the skin: a cylinder's axis
		part.CFrame = root.CFrame * weld.C0
		weld.Part0, weld.Part1, weld.Parent = root, part, part
		part.Parent = if color == FOAM then self.foam else self.view.model
		e = { part = part, shape = shape }
		self.parts[key] = e
	end
	if e.size ~= size then
		e.size = size
		e.part.Size = if shape == "ball" then Vector3.one * size else Vector3.new(0.035, size, size)
	end
	e.part.Color = color
end

function Lumps:_foam(cell: number)
	local st = self.view.state
	local left = if st.wash[cell] and not st.rinsed then 1 - (self.wiped[cell] or 0) else 0
	-- each bubble keeps its own size, hashed from the cell: many small, a few big
	local size = (0.14 + 0.2 * (math.sin(cell * 12.9898) * 43758.5453 % 1) ^ 2) * left
	self:_put("foam" .. cell, st.face[cell], "ball", if size > 0.05 then size else nil, FOAM, 0.03)
end

-- Rinse water on foam: gone after two or three passes, like Skin:wipe.
function Lumps:wipe(cells: { number }, radiusScale: number?)
	local P, st = self.view.decoded.positions, self.view.state
	local reach = 0.1 * (radiusScale or 1)
	for _, cell in self.foamCells do
		local p = P[st.face[cell]]
		for _, c in cells do
			if (P[st.face[c]] - p).Magnitude < reach then
				self.wiped[cell] = math.min(1, (self.wiped[cell] or 0) + 0.45)
				self:_foam(cell)
				break
			end
		end
	end
end

-- Draw the state as it is now.
function Lumps:sync()
	local view = self.view
	local st = view.state
	if st.rinsed then
		self.wiped = {} -- a second lather starts full
	end
	for _, cell in self.foamCells do
		self:_foam(cell)
	end
	if self.glow then
		self.glow.Enabled = next(st.wash) ~= nil and not st.rinsed
	end
	if self.noSkin then
		local maskColor = MASK:Lerp(MASK_SET, view:maskSetFraction())
		for cell, v in st.face do
			local size, color = nil, nil
			local shade = st.makeup.lips[cell] or st.makeup.shadow[cell] or st.makeup.blush[cell]
			if st.mask[cell] and not st.peeled then
				size, color = 0.2, maskColor
			elseif shade then
				size, color = 0.13, (MAKEUP[tonumber(shade) or 1] or MAKEUP[1]).color
			elseif st.cream[cell] then
				size, color = 0.09, CREAM
			end
			self:_put("face" .. cell, v, "disc", size, color)
		end
		for n, stain in st.teeth do -- a stain in front of each dirty tooth, shrinking as it is brushed
			local at = view.toothC[n]
			local v = at and self:_nearest("tooth" .. n, at)
			if v then
				self:_put("tooth" .. n, v, "disc", if stain > 0.1 then 0.12 * stain else nil, STAIN, 0.02)
			end
		end
	end
	if self.noHair then
		local color = view.order.look.hair
		for cell, v in st.scalp do
			local len = st.hair[cell] or 0
			self:_put("hair" .. cell, v, "ball", if len >= 0.03 then 0.12 + 0.4 * len else nil, color)
		end
	end
end

function Lumps:_nearest(key: string, at: Vector3): number?
	self.near = self.near or {}
	if not self.near[key] then
		local d = self.view.decoded
		local best = math.huge
		for v, tag in d.tags do
			if string.find(tag, "^tooth") and d.normals[v].Z < -0.5 and (d.positions[v] - at).Magnitude < best then
				best = (d.positions[v] - at).Magnitude
				self.near[key] = v
			end
		end
	end
	return self.near[key]
end

function Lumps:update()
	local view = self.view
	self.head.CFrame = view:_world(view.iHead)
	self.jaw.CFrame = view:_world(view.iJaw)
	local set = if self.noSkin and next(view.state.mask) then math.floor(view:maskSetFraction() * 4) else 0
	if set ~= self.maskStep then -- a drying mask turns pale
		self.maskStep = set
		self:sync()
	end
end

return Lumps
