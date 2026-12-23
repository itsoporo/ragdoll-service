-- Builds the salon from Parts at runtime: bright, chunky, cubicle-style stations around each chair.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local World = {}

local C = Color3.fromRGB
local PALETTE = {
	wall = C(170, 225, 215), trim = C(255, 250, 240), tileA = C(255, 240, 220), tileB = C(250, 170, 160),
	ceiling = C(255, 252, 245), wood = C(205, 150, 95), pot = C(215, 110, 70), leaf = C(90, 190, 90),
	hair = C(110, 185, 255), skin = C(255, 150, 190), back = C(255, 215, 90),
}
local CHAIR_COLORS = { C(235, 70, 85), C(60, 190, 200), C(255, 180, 50) }

local ROOM = { x = 34, zMin = -20, zMax = 10, h = 15 }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Vertical cylinder (Roblox cylinders run along X).
local function cyl(parent, name, diameter: number, height: number, pos: Vector3, color: Color3, props: { [string]: any }?)
	local p = part(parent, name, Vector3.new(height, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), color, props)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent, name, d: number, pos: Vector3, color: Color3)
	local p = part(parent, name, Vector3.one * d, CFrame.new(pos), color)
	p.Shape = Enum.PartType.Ball
	return p
end

local function model(parent: Instance, name: string)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Poster on a wall: cf faces out of the wall (-Z of cf = front), size in studs.
local function poster(parent, cf: CFrame, w: number, h: number, bg: Color3, text: string, fg: Color3)
	local board = part(parent, "Poster", Vector3.new(w, h, 0.2), cf, bg)
	local frame = part(parent, "PosterFrame", Vector3.new(w + 0.4, h + 0.4, 0.15), cf * CFrame.new(0, 0, 0.08), PALETTE.trim)
	frame.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = fg
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextWrapped = true
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.08, 0), UDim.new(0.08, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.08, 0), UDim.new(0.08, 0)
	pad.Parent = label
	label.Parent = gui
	return board
end

local function plant(parent, pos: Vector3, scale: number)
	local m = model(parent, "Plant")
	cyl(m, "Pot", 1.6 * scale, 1.6 * scale, pos + Vector3.new(0, 0.8 * scale, 0), PALETTE.pot)
	cyl(m, "Rim", 1.9 * scale, 0.3 * scale, pos + Vector3.new(0, 1.6 * scale, 0), PALETTE.pot:Lerp(Color3.new(1, 1, 1), 0.2))
	ball(m, "Leaves", 2.2 * scale, pos + Vector3.new(0, 2.8 * scale, 0), PALETTE.leaf)
	ball(m, "Leaves", 1.6 * scale, pos + Vector3.new(0.6 * scale, 3.8 * scale, 0.3 * scale), PALETTE.leaf:Lerp(Color3.new(1, 1, 0.6), 0.2))
	ball(m, "Leaves", 1.4 * scale, pos + Vector3.new(-0.5 * scale, 3.5 * scale, -0.4 * scale), PALETTE.leaf:Lerp(Color3.new(0, 0.3, 0), 0.2))
end

local function mirror(parent, cf: CFrame, w: number, h: number, frameColor: Color3)
	part(parent, "MirrorFrame", Vector3.new(w + 0.6, h + 0.6, 0.3), cf * CFrame.new(0, 0, 0.17), frameColor)
	part(parent, "Mirror", Vector3.new(w, h, 0.1), cf, C(200, 225, 240), {
		Material = Enum.Material.Glass, Reflectance = 0.35, CastShadow = false,
	})
end

local function buildRoom(root)
	local room = model(root, "Room")
	local w, d = ROOM.x * 2, ROOM.zMax - ROOM.zMin
	local zMid = (ROOM.zMin + ROOM.zMax) / 2
	-- Checker floor.
	local tile = 6
	for ix = 0, math.ceil(w / tile) - 1 do
		for iz = 0, math.ceil(d / tile) - 1 do
			local x = -ROOM.x + tile * (ix + 0.5)
			local z = ROOM.zMin + tile * (iz + 0.5)
			part(room, "Floor", Vector3.new(tile, 1, tile), CFrame.new(x, -0.5, z), if (ix + iz) % 2 == 0 then PALETTE.tileA else PALETTE.tileB)
		end
	end
	-- Walls with baseboard and a colourful top stripe.
	local walls = {
		{ Vector3.new(w + 2, ROOM.h, 1), Vector3.new(0, ROOM.h / 2, ROOM.zMax + 0.5) },
		{ Vector3.new(w + 2, ROOM.h, 1), Vector3.new(0, ROOM.h / 2, ROOM.zMin - 0.5) },
		{ Vector3.new(1, ROOM.h, d), Vector3.new(ROOM.x + 0.5, ROOM.h / 2, zMid) },
		{ Vector3.new(1, ROOM.h, d), Vector3.new(-ROOM.x - 0.5, ROOM.h / 2, zMid) },
	}
	for _, wl in walls do
		part(room, "Wall", wl[1], CFrame.new(wl[2]), PALETTE.wall)
		local thin = Vector3.new(math.max(wl[1].X - 0.6, 1.4), 1, math.max(wl[1].Z - 0.6, 1.4))
		part(room, "Baseboard", thin, CFrame.new(wl[2].X, 0.5, wl[2].Z), PALETTE.trim)
		part(room, "Stripe", Vector3.new(thin.X, 0.8, thin.Z), CFrame.new(wl[2].X, 9.5, wl[2].Z), PALETTE.skin)
	end
	part(room, "Ceiling", Vector3.new(w + 2, 1, d + 2), CFrame.new(0, ROOM.h + 0.5, zMid), PALETTE.ceiling)

	-- Entrance: door frame and glass door on the front wall, welcome mat inside.
	local door = Config.DOOR.Position
	local zd = ROOM.zMin
	part(room, "DoorFrame", Vector3.new(1, 10, 1.6), CFrame.new(door.X - 3.5, 5, zd), PALETTE.trim)
	part(room, "DoorFrame", Vector3.new(1, 10, 1.6), CFrame.new(door.X + 3.5, 5, zd), PALETTE.trim)
	part(room, "DoorFrame", Vector3.new(8, 1, 1.6), CFrame.new(door.X, 10.5, zd), PALETTE.trim)
	part(room, "Door", Vector3.new(6, 9.8, 0.3), CFrame.new(door.X, 4.95, zd + 0.2), C(190, 235, 255), {
		Material = Enum.Material.Glass,
	})
	part(room, "WelcomeMat", Vector3.new(6, 0.1, 3.5), CFrame.new(door.X, 0.05, zd + 2.5), C(120, 90, 200))
	poster(room, CFrame.new(door.X, 12.6, zd + 0.65) * CFrame.Angles(0, math.pi, 0), 9, 2.2, C(255, 90, 120), "WELCOME!", PALETTE.trim)

	-- Windows on the side walls.
	for _, side in { -1, 1 } do
		for _, z in { -12, 2 } do
			local cf = CFrame.new(side * (ROOM.x - 0.05), 7.5, z) * CFrame.Angles(0, side * math.pi / 2, 0)
			part(room, "WindowSky", Vector3.new(6, 4.5, 0.1), cf, C(150, 215, 255), { Material = Enum.Material.Neon, CastShadow = false })
			part(room, "WindowFrame", Vector3.new(6.8, 0.5, 0.4), cf * CFrame.new(0, 2.4, 0), PALETTE.trim)
			part(room, "WindowFrame", Vector3.new(6.8, 0.5, 0.4), cf * CFrame.new(0, -2.4, 0), PALETTE.trim)
			part(room, "WindowFrame", Vector3.new(0.4, 4.5, 0.4), cf * CFrame.new(-3.2, 0, 0), PALETTE.trim)
			part(room, "WindowFrame", Vector3.new(0.4, 4.5, 0.4), cf * CFrame.new(3.2, 0, 0), PALETTE.trim)
			part(room, "WindowFrame", Vector3.new(0.3, 4.5, 0.3), cf, PALETTE.trim)
		end
	end

	-- Posters.
	local back = function(x, y) -- on the mirror wall, facing into the room
		return CFrame.new(x, y, ROOM.zMax - 0.15)
	end
	local sideL = function(z, y)
		return CFrame.new(-ROOM.x + 0.15, y, z) * CFrame.Angles(0, -math.pi / 2, 0)
	end
	local sideR = function(z, y)
		return CFrame.new(ROOM.x - 0.15, y, z) * CFrame.Angles(0, math.pi / 2, 0)
	end
	local front = function(x, y)
		return CFrame.new(x, y, ROOM.zMin + 0.15) * CFrame.Angles(0, math.pi, 0)
	end
	poster(room, back(0, 12.6), 16, 3, C(255, 90, 120), "FLOPPY SALON", PALETTE.trim)
	poster(room, back(-10, 12.4), 6, 2.2, C(90, 200, 255), "FADES  *  FACIALS  *  FUN", PALETTE.trim)
	poster(room, back(10, 12.4), 6, 2.2, C(255, 200, 60), "TIPS MAKE THE CLIPPERS GO BRRR", C(90, 50, 30))
	poster(room, sideL(-5, 7.5), 4, 5, C(255, 245, 200), "PLEASE DO NOT SLAP THE CUSTOMERS", C(220, 60, 70))
	poster(room, sideL(8, 7.5), 3.5, 4.5, C(150, 110, 255), "TODAY'S SPECIAL:\nMOHAWK", PALETTE.trim)
	poster(room, sideR(-5, 7.5), 4, 5, C(110, 225, 170), "HYDRATE!\n(the customers)", C(30, 80, 60))
	poster(room, sideR(8, 7.5), 3.5, 4.5, C(255, 150, 60), "EMPLOYEE OF THE MONTH:\nYOU", PALETTE.trim)
	poster(room, front(-14, 8), 5, 4, C(90, 200, 255), "LOW FADE\nHIGH FADE\nBURST FADE\nWE FADE IT ALL", PALETTE.trim)
	poster(room, front(14, 8), 5, 4, C(255, 110, 180), "PORES? POPPED.\nTEETH? GLEAMING.", PALETTE.trim)

	-- Waiting corner by the door: sofa, coffee table, plants.
	local sofa = model(room, "Sofa")
	local sx, sz = -10, ROOM.zMin + 2.2
	part(sofa, "Seat", Vector3.new(7, 1.4, 2.6), CFrame.new(sx, 1.2, sz), C(150, 110, 255))
	part(sofa, "Back", Vector3.new(7, 2.4, 0.9), CFrame.new(sx, 2.6, sz - 1.1), C(150, 110, 255))
	part(sofa, "Arm", Vector3.new(0.9, 2.2, 2.6), CFrame.new(sx - 3.9, 1.6, sz), C(125, 90, 225))
	part(sofa, "Arm", Vector3.new(0.9, 2.2, 2.6), CFrame.new(sx + 3.9, 1.6, sz), C(125, 90, 225))
	cyl(room, "CoffeeTable", 3, 0.3, Vector3.new(sx, 1.5, sz + 3.2), PALETTE.wood)
	cyl(room, "CoffeeTableLeg", 0.5, 1.4, Vector3.new(sx, 0.7, sz + 3.2), PALETTE.trim)
	part(room, "Magazine", Vector3.new(1, 0.08, 1.3), CFrame.new(sx - 0.4, 1.7, sz + 3.1) * CFrame.Angles(0, 0.3, 0), C(255, 90, 120))
	for _, p in { Vector3.new(-ROOM.x + 2, 0, ROOM.zMin + 2), Vector3.new(ROOM.x - 2, 0, ROOM.zMin + 2),
		Vector3.new(-ROOM.x + 2, 0, ROOM.zMax - 2), Vector3.new(ROOM.x - 2, 0, ROOM.zMax - 2), Vector3.new(5, 0, ROOM.zMin + 2) } do
		plant(room, p, 1.2)
	end

	-- Ceiling fill lights.
	for _, x in { -24, -8, 8, 24 } do
		for _, z in { -13 } do
			local panel = part(room, "CeilingLight", Vector3.new(5, 0.2, 2.5), CFrame.new(x, ROOM.h - 0.1, z), C(255, 245, 225), {
				Material = Enum.Material.Neon, CastShadow = false,
			})
			local light = Instance.new("SurfaceLight")
			light.Face = Enum.NormalId.Bottom
			light.Range = 18
			light.Brightness = 1.2
			light.Angle = 120
			light.Color = C(255, 230, 200)
			light.Parent = panel
		end
	end
end

local function buildChair(root, i: number)
	local seat = Config.CHAIRS[i]
	local floor = CFrame.new(seat.X, 0, seat.Z) * seat.Rotation
	local color = CHAIR_COLORS[(i - 1) % #CHAIR_COLORS + 1]
	local m = model(root, "Chair" .. i)
	cyl(m, "Base", 3.2, 0.3, (floor * CFrame.new(0, 0.15, 0.2)).Position, C(70, 70, 80))
	cyl(m, "Column", 0.8, 1.4, (floor * CFrame.new(0, 1, 0.2)).Position, C(200, 200, 210), { Material = Enum.Material.Metal })
	local swivel = model(m, "Swivel")
	-- Kept below the shoulders and behind the bust so a spun customer never clips through it.
	part(swivel, "Seat", Vector3.new(3, 0.6, 2.6), floor * CFrame.new(0, 1.9, 0.2), color)
	part(swivel, "Back", Vector3.new(3, 2, 0.5), floor * CFrame.new(0, 3.1, 1.6), color)
	part(swivel, "BackTrim", Vector3.new(3.2, 0.3, 0.6), floor * CFrame.new(0, 4.15, 1.6), PALETTE.trim)
	for _, sx in { -1.65, 1.65 } do
		part(swivel, "Arm", Vector3.new(0.5, 0.35, 2.2), floor * CFrame.new(sx, 2.9, 0.4), PALETTE.trim)
		part(swivel, "ArmPost", Vector3.new(0.3, 0.7, 0.3), floor * CFrame.new(sx, 2.4, 0.9), C(200, 200, 210))
	end
	part(swivel, "Footrest", Vector3.new(2.4, 0.25, 0.8), floor * CFrame.new(0, 0.7, -1.4), C(200, 200, 210), { Material = Enum.Material.Metal })
	swivel.PrimaryPart = swivel:FindFirstChild("Seat")

	-- Big wall mirror behind the customer and a pendant lamp over the work area.
	mirror(m, CFrame.new(seat.X, 7, ROOM.zMax - 0.2), 6, 6, color)
	local lampPos = (Config.stylistCFrame(i) * CFrame.new(0, 0, -Config.STYLIST_DIST / 2)).Position
	lampPos = Vector3.new(lampPos.X, 11, lampPos.Z)
	part(m, "LampCord", Vector3.new(0.1, ROOM.h - 11.5, 0.1), CFrame.new(lampPos + Vector3.new(0, (ROOM.h - 11.5) / 2 + 0.5, 0)), C(60, 60, 60))
	local shade = cyl(m, "LampShade", 2.4, 1, lampPos, color)
	local bulb = ball(m, "Bulb", 0.8, lampPos - Vector3.new(0, 0.5, 0), C(255, 240, 200))
	bulb.Material = Enum.Material.Neon
	bulb.CastShadow = false
	shade.CastShadow = false
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 1.4
	light.Color = C(255, 225, 185)
	light.Shadows = true
	light.Parent = bulb
end

local BENCH_COLOR = { left = PALETTE.hair, right = PALETTE.skin, back = PALETTE.back }

local function buildStation(root, i: number)
	local m = model(root, "Station" .. i)
	local stylist = Config.stylistCFrame(i)
	local mat = cyl(m, "StylistMat", 3.4, 0.06, Vector3.new(stylist.X, 0.03, stylist.Z), C(255, 255, 255))
	mat.CastShadow = false

	local needsRiser = {}
	for _, t in Config.TOOLS do
		if t.slot > 6 then
			needsRiser[t.view] = true
		end
	end
	for view, color in BENCH_COLOR do
		local top = Config.benchCFrame(i, view)
		local h = top.Y -- floor is y = 0
		part(m, "BenchTop", Vector3.new(7.6, 0.35, 2.4), top * CFrame.new(0, -0.175, -0.1), PALETTE.trim)
		part(m, "Bench", Vector3.new(7.2, h - 0.35, 2.1), top * CFrame.new(0, -0.35 - (h - 0.35) / 2, -0.15), color)
		for _, k in { -1, 1 } do -- two drawers, clear of the corners where benches meet
			local drawer = top * CFrame.new(k * 1.3, -1.3, 0.92)
			part(m, "Drawer", Vector3.new(2.3, 1.6, 0.1), drawer, color:Lerp(Color3.new(1, 1, 1), 0.35))
			ball(m, "Knob", 0.35, (drawer * CFrame.new(0, 0, 0.1)).Position, PALETTE.trim)
		end
		if needsRiser[view] then
			part(m, "Riser", Vector3.new(7.2, 0.7, 0.8), top * CFrame.new(0, 0.35, -0.65), color:Lerp(Color3.new(1, 1, 1), 0.5))
		end
		if view == "back" then
			-- Water cooler (left end) and register (right end), mirror between them for the reveal.
			local cooler = top * CFrame.new(-2.75, 0, -0.3)
			part(m, "CoolerBase", Vector3.new(1.3, 1.2, 1.2), cooler * CFrame.new(0, 0.6, 0), PALETTE.trim)
			cyl(m, "CoolerJug", 1.1, 1.5, (cooler * CFrame.new(0, 1.95, 0)).Position, C(120, 190, 255), {
				Material = Enum.Material.Glass, Transparency = 0.3,
			})
			ball(m, "CoolerTapHot", 0.25, (cooler * CFrame.new(-0.25, 0.8, 0.62)).Position, C(240, 70, 70))
			ball(m, "CoolerTapCold", 0.25, (cooler * CFrame.new(0.25, 0.8, 0.62)).Position, C(70, 140, 240))
			local reg = top * CFrame.new(2.5, 0, -0.2)
			part(m, "Register", Vector3.new(1.8, 0.8, 1.4), reg * CFrame.new(0, 0.4, 0), C(80, 80, 95))
			local screen = part(m, "RegisterScreen", Vector3.new(1.2, 0.8, 0.12), reg * CFrame.new(0, 1.2, -0.3) * CFrame.Angles(math.rad(-15), 0, 0), C(60, 220, 140), {
				Material = Enum.Material.Neon,
			})
			screen.CastShadow = false
			poster(m, top * CFrame.new(0.2, 3.3, -1.0) * CFrame.Angles(0, math.pi, 0), 2.2, 0.5, C(255, 90, 120), "LOOKING GOOD!", PALETTE.trim)
			mirror(m, top * CFrame.new(0.2, 1.6, -1.0) * CFrame.Angles(0, math.pi, 0), 2.0, 2.4, PALETTE.back)
		end
	end
	for _, t in Config.TOOLS do
		local cf = Config.toolCFrame(i, t)
		local stand = cyl(m, "Stand_" .. t.id, 0.95, 0.08, (cf * CFrame.new(0, 0.04, 0)).Position, BENCH_COLOR[t.view]:Lerp(Color3.new(0, 0, 0), 0.15))
		stand.CastShadow = false
	end
end

local function buildPartitions(root)
	local m = model(root, "Partitions")
	local xs = {}
	for i = 1, #Config.CHAIRS - 1 do
		for j = i + 1, #Config.CHAIRS do
			local a, b = Config.CHAIRS[i].X, Config.CHAIRS[j].X
			if math.abs(a - b) <= 20.5 then
				table.insert(xs, (a + b) / 2)
			end
		end
	end
	for _, x in xs do
		local z0, z1 = -9, ROOM.zMax
		part(m, "Partition", Vector3.new(0.8, 7, z1 - z0), CFrame.new(x, 3.5, (z0 + z1) / 2), PALETTE.trim)
		cyl(m, "PartitionCap", 1.2, 1.2, Vector3.new(x, 7.6, z0), PALETTE.skin)
		part(m, "PartitionStripe", Vector3.new(0.9, 0.6, z1 - z0), CFrame.new(x, 5.5, (z0 + z1) / 2), PALETTE.hair)
		plant(m, Vector3.new(x, 0, z0 - 1.6), 0.9)
	end
end

local function setupLighting()
	Lighting.Technology = Enum.Technology.Future
	Lighting.Ambient = C(105, 90, 80)
	Lighting.OutdoorAmbient = C(150, 135, 120)
	Lighting.Brightness = 1.5
	Lighting.ClockTime = 13
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.6
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.ExposureCompensation = 0.25
	for _, c in Lighting:GetChildren() do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") then
			c:Destroy()
		end
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.TintColor = C(255, 245, 232)
	cc.Saturation = 0.12
	cc.Contrast = 0.05
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

function World.build()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local existing = workspace:FindFirstChild("Salon")
	if existing then
		existing:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "Salon"
	buildRoom(root)
	for i = 1, #Config.CHAIRS do
		buildChair(root, i)
		buildStation(root, i)
	end
	buildPartitions(root)
	root.Parent = workspace
	setupLighting()
	return root
end

return World
