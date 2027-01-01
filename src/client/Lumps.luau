-- Lumps: plain parts riding on the customer's head, one per face or scalp cell. Always the foam (real, thick, white lather),
-- and everything Skin and Hair would have drawn when the device had no memory left for them: masks, cream, makeup, dirty
-- teeth, hair. Also always the water: clear beads that run a little and dry. Parts cost no editable budget,
-- so work stays visible. Like Skin, foam and makeup grow all over at once, never where they were rubbed. Private to CustomerView.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Orders = require(Shared:WaitForChild("Orders"))

local Quality = require(script.Parent:WaitForChild("Quality"))

local Lumps = {}
Lumps.__index = Lumps

local C = Color3.fromRGB
local FOAM, MASK, MASK_SET, CREAM, STAIN = C(235, 244, 255), C(100, 205, 125), C(178, 222, 172), C(255, 250, 236), C(196, 160, 70)
local TOO_LONG = C(235, 30, 25)
local WANTED = C(30, 170, 255) -- "cream here": a blue only the rare blue customer has; white on them
local WATER, DRY_FROM, DRY_FOR = C(205, 236, 255), 2, 4 -- seconds a bead sits, then shrinks away

local function step(k: number): number -- a dozen sizes, not new ones every frame
	return math.ceil(k * 12 - 0.01) / 12
end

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
		view = view, noSkin = noSkin, noHair = noHair, wanted = if Orders.rare(view.order) == "blue" then C(255, 255, 255) else WANTED,
		head = anchor(view.model), jaw = anchor(view.model),
		parts = {}, -- [key] = {part, weld, kind, size}
		maskStep = 0,
		washed = 0, -- 0..1 of the foam rinsed off (seen before the rinse op lands)
		beads = {}, -- [face cell] = {born, size, run}: water on the skin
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
	local P = view.decoded.positions
	local function spread(gap: number): { number }
		local cells, kept = {}, {}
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
				table.insert(cells, cell)
			end
		end
		return cells
	end
	self.foamCells = spread(if Quality.tier == "low" then 0.15 else 0.1)
	self.spread = {} -- [face cell] = true: a mask or cream takes as many
	for _, cell in self.foamCells do
		self.spread[cell] = true
	end
	self.wantCells = spread(if Quality.tier == "low" then 0.4 else 0.32) -- a few dots say where; more covers the face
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
		part.Shape = if shape == "ball" then Enum.PartType.Ball elseif shape == "drop" then Enum.PartType.Block else Enum.PartType.Cylinder
		part.Material = Enum.Material.SmoothPlastic
		part.Massless, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local n = d.normals[v]
		local up = n:Cross(if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
		if shape == "drop" then
			up = if math.abs(n.Y) > 0.9 then up else (Vector3.yAxis - n * n.Y).Unit -- long side up and down the skin
			local round = Instance.new("SpecialMesh") -- a Ball part is always a true sphere
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = part
			part.Material, part.Transparency, part.Reflectance = Enum.Material.Glass, 0.35, 0.15
		end
		local root = if view.dom[v] == view.iJaw then self.jaw else self.head
		local weld = Instance.new("Weld")
		weld.C0 = CFrame.fromMatrix(d.positions[v] + n * (lift or 0), n, up) -- X out of the skin: a cylinder's axis
		part.CFrame = root.CFrame * weld.C0
		weld.Part0, weld.Part1, weld.Parent = root, part, part
		part.Parent = if color == FOAM then self.foam else self.view.model
		e = { part = part, shape = shape, weld = weld, c0 = weld.C0 }
		if shape == "drop" then -- the glint is what says water
			local glint = Instance.new("Part")
			glint.Shape, glint.Size, glint.Color = Enum.PartType.Ball, Vector3.one * size * 0.3, Color3.new(1, 1, 1)
			glint.Material = Enum.Material.Neon
			glint.Massless, glint.CanCollide, glint.CanQuery, glint.CanTouch, glint.CastShadow = true, false, false, false, false
			local stick = Instance.new("Weld")
			stick.C0 = CFrame.new(size * 0.34, size * 0.28, -size * 0.18)
			glint.CFrame = part.CFrame * stick.C0
			stick.Part0, stick.Part1, stick.Parent = part, glint, glint
			glint.Parent = part
		end
		self.parts[key] = e
	end
	if e.size ~= size then
		e.size = size
		e.part.Size = if shape == "ball" then Vector3.one * size
			elseif shape == "drop" then Vector3.new(size * 0.7, size * 1.3, size)
			else Vector3.new(0.035, size, size)
	end
	e.part.Color = color
end

-- The lather, all of it at once: every bubble is as far along as the foam.
function Lumps:_foam()
	local st = self.view.state
	local left = if st.rinsed then 0 else step(st.wash * (1 - self.washed))
	if left == self.foamLeft then
		return
	end
	self.foamLeft = left
	for _, cell in self.foamCells do
		-- each bubble keeps its own size, hashed from the cell: many small, a few big
		local size = (0.14 + 0.2 * (math.sin(cell * 12.9898) * 43758.5453 % 1) ^ 2) * left
		self:_put("foam" .. cell, st.face[cell], "ball", if size > 0.05 then size else nil, FOAM, 0.03)
	end
	if self.glow then
		self.glow.Enabled = left > 0
	end
end

-- Rinse water: this much of the foam is gone, all over the face.
function Lumps:rinseTo(frac: number)
	self.washed = frac
	self:_foam()
end

-- Water on the skin: a few more beads, all over it or within `reach` of `at` (mesh data space).
function Lumps:splash(at: Vector3?, reach: number?)
	local P, st, near, n = self.view.decoded.positions, self.view.state, {}, 0
	for _, cell in self.foamCells do
		if not at or (P[st.face[cell]] - at).Magnitude < reach then
			table.insert(near, cell)
		end
	end
	for _ in self.beads do
		n += 1
	end
	for _ = 1, math.min(3, #near) do
		local cell = near[math.random(#near)]
		local bead = self.beads[cell]
		if bead then
			bead.born = self.view.t
		elseif n < (if Quality.tier == "low" then 14 else 36) then
			n += 1
			self.beads[cell] = { born = self.view.t, size = 0.035 + 0.05 * math.random() ^ 2, run = if math.random() < 0.3 then 1 else 0 }
		end
	end
end

-- What Hair and Skin say with red tips and stripes. goals = the ordered length of every scalp cell; cells = a makeup zone still to paint.
function Lumps:setGoals(goals: { number }?)
	if goals ~= self.goals then
		self.goals = goals
		self:sync()
	end
end

function Lumps:setGuide(left: { [number]: number }?)
	self.zone = left
	self:sync()
end

-- Dots all over the face, for a head without a skin image: left = 1 bare .. 0 creamed. Called every frame the jar is held: they go by themselves after.
function Lumps:want(left: number)
	self.left, self.wantAt = left, self.view.t
end

-- Draw the state as it is now.
function Lumps:sync()
	local view = self.view
	local st = view.state
	if st.rinsed then
		self.washed = 0 -- a second lather starts full
	end
	self:_foam()
	if self.noSkin then
		local maskColor = MASK:Lerp(MASK_SET, view:maskSetFraction())
		local looks = {} -- [cell of a shape of makeup] = {size, colour}
		for shape, coat in st.makeup do
			local k, shade = Orders.makeupLook(coat)
			for _, cell in if k > 0 then st.zones[shape] else {} do
				looks[cell] = { 0.13 * step(k), shade }
			end
		end
		for cell, v in st.face do
			local size, color = nil, nil
			if st.mask > 0 and not st.peeled then
				size, color = if self.spread[cell] then 0.2 * step(st.mask) else nil, maskColor
			elseif self.zone and self.zone[cell] then -- (also over the wrong colour) blue and white, as the stripes
				size, color = 0.08, if cell % 2 == 0 then C(120, 200, 255) else Color3.new(1, 1, 1)
			elseif looks[cell] then
				size, color = looks[cell][1], looks[cell][2]
			elseif st.cream > 0 and self.spread[cell] then
				size, color = 0.12 * step(st.cream), CREAM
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
			local long = self.goals and Orders.lengthOff(len, self.goals[cell]) > 0
			self:_put("hair" .. cell, v, "ball", if len >= 0.03 then 0.12 + 0.4 * len else nil, if long then color:Lerp(TOO_LONG, 0.6) else color)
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
	for cell, bead in self.beads do
		local age = view.t - bead.born
		local left = 1 - math.clamp((age - DRY_FROM) / DRY_FOR, 0, 1)
		local key = "drop" .. cell
		self:_put(key, view.state.face[cell], "drop", if left > 0.25 then bead.size * left else nil, WATER, 0.008)
		local e = self.parts[key]
		if not e then
			self.beads[cell] = nil
		elseif bead.run > 0 then
			e.weld.C0 = e.c0 * CFrame.new(0, -math.clamp((age - 0.4) * 0.05, 0, 0.09), 0)
		end
	end
	if self.left then
		local held = view.t - self.wantAt < 0.2
		local fade = 0.35 + 0.12 * math.sin(view.t * 2.4)
		for _, cell in self.wantCells do
			local key = "want" .. cell
			local left = if held then self.left else 0
			self:_put(key, view.state.face[cell], "disc", if left > 0 then 0.08 else nil, self.wanted, 0.02)
			local e = self.parts[key]
			if e then
				e.part.Material, e.part.Transparency = Enum.Material.Neon, 1 - fade * left
			end
		end
		if not held then
			self.left = nil
		end
	end
	local set = if self.noSkin and view.state.mask > 0 then math.floor(view:maskSetFraction() * 4) else 0
	if set ~= self.maskStep then -- a drying mask turns pale
		self.maskStep = set
		self:sync()
	end
end

return Lumps
