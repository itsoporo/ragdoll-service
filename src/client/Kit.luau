-- Part helpers shared by World, ShopTiers and Decor. Every part is anchored and touch-free; only the room
-- shell and benches collide, and parts smaller than 1.5 studs never cast shadows (phone budget).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local FxArt = require(Shared:WaitForChild("FxArt"))

local Kit = {}

local C = Color3.fromRGB
Kit.C = C
Kit.M = Enum.Material
Kit.ROOM = { xMin = -34, xMax = 54, mid = 10, w = 88, zMin = -20, zMax = 10, h = 15 } -- four bays; the door stays at x = 0

-- x of the side wall toward side (-1 = west, 1 = east).
function Kit.wallX(side: number): number
	return if side < 0 then Kit.ROOM.xMin else Kit.ROOM.xMax
end
Kit.PARTITION_H = 7
Kit.PARTITION_T = 1
Kit.SPARKLE = "rbxasset://textures/particles/sparkles_main.dds" -- stand-ins, see Kit.emitter
Kit.SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local SOLID = { Floor = true, Wall = true, Bench = true, BenchTop = true, Partition = true }
local SMOOTH = Enum.SurfaceType.Smooth

function Kit.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.box(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = SMOOTH, SMOOTH
	p.CanCollide = SOLID[name] == true
	p.CanTouch = false
	if math.max(size.X, size.Y, size.Z) < 1.5 then
		p.CastShadow = false
	end
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function shaped(p: Part, shape: Enum.PartType): Part
	p.Shape = shape
	return p
end

-- Cylinder whose axis is the Y axis of `cf` (Roblox cylinders run along X).
function Kit.cyl(parent, name, d: number, h: number, cf: CFrame, color, mat, props)
	local p = Kit.box(parent, name, Vector3.new(h, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, mat, props)
	return shaped(p, Enum.PartType.Cylinder)
end

-- Disc on a wall: axis along the Z (facing) axis of `cf`.
function Kit.disc(parent, name, d: number, thick: number, cf: CFrame, color, mat, props)
	local p = Kit.box(parent, name, Vector3.new(thick, d, d), cf * CFrame.Angles(0, math.pi / 2, 0), color, mat, props)
	return shaped(p, Enum.PartType.Cylinder)
end

-- lookAt that stays valid when the direction is (nearly) parallel to up.
local function look(a: Vector3, b: Vector3, up: Vector3?): CFrame
	local u = up or Vector3.yAxis
	local dir = (b - a).Unit
	if math.abs(dir:Dot(u)) > 0.99 then
		u = if math.abs(dir.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	end
	return CFrame.lookAt((a + b) / 2, b, u)
end

-- Round rod from a to b.
function Kit.rod(parent, name, d: number, a: Vector3, b: Vector3, color, mat, props)
	local len = (b - a).Magnitude
	local cf = look(a, b) * CFrame.Angles(0, math.pi / 2, 0)
	local p = Kit.box(parent, name, Vector3.new(len, d, d), cf, color, mat, props)
	return shaped(p, Enum.PartType.Cylinder)
end

-- Flat strip from a to b (w wide, t thick); `up` orients the thin side's normal (default world Y).
function Kit.strip(parent, name, w: number, t: number, a: Vector3, b: Vector3, color, mat, up: Vector3?, props)
	return Kit.box(parent, name, Vector3.new(w, t, (b - a).Magnitude), look(a, b, up), color, mat, props)
end

-- Sphere, or an ellipsoid when d is a non-uniform Vector3 (Ball parts force a uniform size, so ellipsoids
-- are a block with a sphere SpecialMesh that stretches to the part size).
function Kit.ball(parent, name, d, pos: Vector3 | CFrame, color, mat, props)
	local size = if typeof(d) == "Vector3" then d else Vector3.one * d
	local cf = if typeof(pos) == "CFrame" then pos else CFrame.new(pos)
	local p = Kit.box(parent, name, size, cf, color, mat, props)
	if size.X == size.Y and size.Y == size.Z then
		return shaped(p, Enum.PartType.Ball)
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

function Kit.wedge(parent, name, size: Vector3, cf: CFrame, color, mat, props)
	return shaped(Kit.box(parent, name, size, cf, color, mat, props), Enum.PartType.Wedge)
end

-- CFrame at a point whose -Z (front) faces along dir.
function Kit.facing(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir)
end

-- Picture/panel frame: four strips around a w x h rectangle on cf (front = -Z of cf).
function Kit.frame(parent, name, cf: CFrame, w: number, h: number, bar: number, depth: number, color, mat)
	Kit.box(parent, name, Vector3.new(w + bar * 2, bar, depth), cf * CFrame.new(0, (h + bar) / 2, 0), color, mat)
	Kit.box(parent, name, Vector3.new(w + bar * 2, bar, depth), cf * CFrame.new(0, -(h + bar) / 2, 0), color, mat)
	Kit.box(parent, name, Vector3.new(bar, h, depth), cf * CFrame.new((w + bar) / 2, 0, 0), color, mat)
	Kit.box(parent, name, Vector3.new(bar, h, depth), cf * CFrame.new(-(w + bar) / 2, 0, 0), color, mat)
end

-- Text on a part face. opts: face, font, color, ppS, light (LightInfluence), glow (Brightness), rot, pad, align.
function Kit.text(p: BasePart, text: string, opts: { [string]: any }?)
	local o = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Face = o.face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.ppS or 40
	gui.LightInfluence = o.light or 0.7
	gui.Brightness = o.glow or 1
	gui.ClipsDescendants = true
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1 - (o.pad or 0.1), 1 - (o.pad or 0.1))
	label.Rotation = o.rot or 0
	label.BackgroundTransparency = 1
	label.AutoLocalize = o.autoLocalize ~= false
	label.Text = text
	label.TextColor3 = o.color or C(40, 30, 30)
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = o.font or Enum.Font.FredokaOne
	label.TextXAlignment = o.align or Enum.TextXAlignment.Center
	label.LineHeight = o.lineHeight or 1
	if o.stroke then
		label.TextStrokeColor3 = o.stroke
		label.TextStrokeTransparency = 0.2
	end
	label.Parent = gui
	return label
end

function Kit.light(p: Instance, class: string, color: Color3, range: number, brightness: number, props: { [string]: any }?)
	local l = Instance.new(class)
	l.Color = color
	l.Range = range
	-- room lights add up on the customer; at the engine's low quality levels there is no tone mapping and no shadowing,
	-- and the sum clipped the whole scene to white (the "transient washout": automatic quality dropping on a slow frame)
	l.Brightness = if range > 12 then brightness * 0.4 else brightness
	l.Shadows = false
	if props then
		for k, v in props do
			l[k] = v
		end
	end
	l.Parent = p
	return l
end

-- art = the sheet of Shared.FxArt it wears once that is uploaded; until then Texture (an emitter cannot show the drawn copy,
-- an EditableImage).
function Kit.emitter(p: Instance, art: string, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		e[k] = v
	end
	FxArt.dress(e, art)
	e.Parent = p
	return e
end

-- Invisible anchor for lights/emitters.
function Kit.anchor(parent, name, pos: Vector3, size: Vector3?)
	return Kit.box(parent, name, size or Vector3.one * 0.2, CFrame.new(pos), C(255, 255, 255), nil, {
		Transparency = 1, CastShadow = false, CanQuery = false,
	})
end

function Kit.seq(...): NumberSequence
	local pts = { ... }
	local keys = {}
	for i = 1, #pts, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(pts[i], pts[i + 1]))
	end
	return NumberSequence.new(keys)
end

-- Bays: chair x positions and the side surfaces seen from the left/right station views.
Kit.PARTITIONS = {}
do
	for i = 1, #Config.CHAIRS - 1 do
		for j = i + 1, #Config.CHAIRS do
			local a, b = Config.CHAIRS[i].X, Config.CHAIRS[j].X
			if math.abs(a - b) <= 20.5 then
				table.insert(Kit.PARTITIONS, (a + b) / 2)
			end
		end
	end
end

-- Surface seen when chair i looks toward +X (dir = 1) or -X (dir = -1): {x = face x, wall = bool, normal = -dir}.
function Kit.side(i: number, dir: number)
	local cx = Config.CHAIRS[i].X
	local best = Kit.wallX(dir)
	local wall = true
	for _, px in Kit.PARTITIONS do
		if (px - cx) * dir > 0 and math.abs(px - cx) < math.abs(best - cx) then
			best, wall = px, false
		end
	end
	local face = if wall then best else best - dir * Kit.PARTITION_T / 2
	return { x = face, wall = wall, normal = Vector3.new(-dir, 0, 0) }
end

-- CFrame on a side surface: z along the wall, y height, out = distance from the face. Front faces the chair.
function Kit.sideCF(i: number, dir: number, z: number, y: number, out: number?): CFrame
	local s = Kit.side(i, dir)
	return Kit.facing(Vector3.new(s.x - dir * (out or 0), y, z), s.normal)
end

-- Front wall (z = zMin, door wall, seen from the back views) and mirror wall (z = zMax) placements.
function Kit.frontCF(x: number, y: number, out: number?): CFrame
	return Kit.facing(Vector3.new(x, y, Kit.ROOM.zMin + (out or 0)), Vector3.zAxis)
end
function Kit.mirrorCF(x: number, y: number, out: number?): CFrame
	return Kit.facing(Vector3.new(x, y, Kit.ROOM.zMax - (out or 0)), -Vector3.zAxis)
end

-- Simple potted plant: pot + layered leaf balls. style: "dead" | "leafy" | "snake" | "palm"
function Kit.plant(parent, pos: Vector3, scale: number, potColor: Color3, potMat, style: string?, leaf: Color3?)
	local m = Kit.model(parent, "Plant")
	local s = scale
	Kit.cyl(m, "Pot", 1.5 * s, 1.5 * s, CFrame.new(pos + Vector3.new(0, 0.75 * s, 0)), potColor, potMat)
	Kit.cyl(m, "PotRim", 1.75 * s, 0.25 * s, CFrame.new(pos + Vector3.new(0, 1.5 * s, 0)), potColor:Lerp(C(255, 255, 255), 0.15), potMat)
	Kit.cyl(m, "Soil", 1.4 * s, 0.1 * s, CFrame.new(pos + Vector3.new(0, 1.55 * s, 0)), C(70, 50, 35), Enum.Material.Ground)
	local top = pos + Vector3.new(0, 1.6 * s, 0)
	local g = leaf or C(70, 150, 75)
	if style == "dead" then
		Kit.rod(m, "Stem", 0.12 * s, top, top + Vector3.new(0.3, 1.6, 0.1) * s, C(110, 85, 50))
		Kit.rod(m, "Stem", 0.1 * s, top + Vector3.new(0.2, 1, 0) * s, top + Vector3.new(0.9, 1.4, -0.2) * s, C(110, 85, 50))
		Kit.box(m, "DeadLeaf", Vector3.new(0.5, 0.05, 0.3) * s, CFrame.new(top + Vector3.new(0.9, 1.35, -0.2) * s) * CFrame.Angles(0.4, 0.3, 0.9), C(150, 120, 60))
		Kit.box(m, "DeadLeaf", Vector3.new(0.5, 0.05, 0.3) * s, CFrame.new(pos + Vector3.new(0.9, 0.03, 0.4) * s) * CFrame.Angles(0, 0.8, 0), C(140, 110, 55))
	elseif style == "snake" then
		for k = 0, 6 do
			local a = k / 7 * math.pi * 2
			local h = (2.2 + (k % 3) * 0.5) * s
			local base = top + Vector3.new(math.cos(a) * 0.3, 0, math.sin(a) * 0.3) * s
			Kit.wedge(m, "Leaf", Vector3.new(0.08 * s, h, 0.5 * s), CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(math.cos(a) * 0.12, a, math.sin(a) * 0.12), g:Lerp(C(200, 220, 90), (k % 2) * 0.25))
		end
	elseif style == "palm" then
		local trunkTop = top + Vector3.new(0, 4.5 * s, 0)
		for k = 0, 5 do
			local a, b = top:Lerp(trunkTop, k / 6), top:Lerp(trunkTop, (k + 1) / 6)
			Kit.cyl(m, "Trunk", (0.55 - k * 0.04) * s, (b - a).Magnitude * 1.05, CFrame.new((a + b) / 2), C(140, 105, 70):Lerp(C(110, 80, 55), k % 2), Enum.Material.Wood)
		end
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2 + 0.3
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local tip = trunkTop + dir * 2.6 * s + Vector3.new(0, -1.1 * s, 0)
			local mid = trunkTop + dir * 1.3 * s + Vector3.new(0, 0.35 * s, 0)
			Kit.strip(m, "Frond", 0.9 * s, 0.05, trunkTop, mid, g, Enum.Material.Grass, nil, { CastShadow = false })
			Kit.strip(m, "Frond", 0.7 * s, 0.05, mid, tip, g:Lerp(C(30, 80, 30), 0.25), Enum.Material.Grass, nil, { CastShadow = false })
		end
	else
		local leaves = { { 0, 1.1, 0, 2 }, { 0.6, 1.9, 0.2, 1.5 }, { -0.5, 1.7, -0.3, 1.4 }, { 0.1, 2.5, -0.1, 1.1 } }
		for k, l in leaves do
			Kit.ball(m, "Leaves", Vector3.new(l[4], l[4] * 0.8, l[4]) * s, top + Vector3.new(l[1], l[2] - 0.5, l[3]) * s, g:Lerp(C(180, 230, 120), (k % 2) * 0.18), Enum.Material.Grass)
		end
	end
	return m
end

return Kit
