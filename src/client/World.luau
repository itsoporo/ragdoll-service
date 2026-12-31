-- Builds the salon this client is in (its own, or the one it watches) from Parts at runtime and re-dresses it per shop tier
-- (design/SHOP.md). The server only says what it should look like (Shop("room", "look")): every salon stands in the same place, so
-- nobody ever has more than one of them.
-- shell (floor, walls, ceiling, door, windows), chairs, stations, work lights and Lighting come from the tier
-- style in ShopTiers; ShopTiers adds the tier's own props, Decor adds bought decorations.
-- workspace.Salon children are rebuilt on renovation: look parts up by name, never cache them.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Repairs = require(Shared:WaitForChild("Repairs"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Tiers = require(script.Parent:WaitForChild("ShopTiers"))
local Decor = require(script.Parent:WaitForChild("Decor"))
local ToolModels = require(script.Parent:WaitForChild("ToolModels"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local World = {}

-- (kind, a, b): "renovate", tier, name | "decor", what, where. Set by init.client, for the sounds.
World.changed = function(_kind: string, _a: any, _b: any) end

local C, M = Kit.C, Kit.M
local ROOM = Kit.ROOM
local box, cyl, ball, disc = Kit.box, Kit.cyl, Kit.ball, Kit.disc
local WHITE = C(255, 255, 255)
local GLASS = { Material = M.SmoothPlastic, Reflectance = 0.25, CastShadow = false } -- Glass renders blown-out white indoors
local MIRROR = C(118, 142, 158)

-- Cartoon mirror cue: two diagonal highlight streaks (front = -Z of cf).
local function shine(m, cf: CFrame, s: number)
	for _, k in { { -0.9, 0.7, 2.4, 0.32 }, { -0.1, 0.3, 1.3, 0.16 } } do
		box(m, "MirrorShine", Vector3.new(k[4], k[3], 0.02) * Vector3.new(s, s, 1), cf * CFrame.new(k[1] * s, k[2] * s, -0.07) * CFrame.Angles(0, 0, -0.65), WHITE, nil, { Transparency = 0.45, CastShadow = false })
	end
end

local root: Model
local current = { tier = 0, decor = {}, chair = "stool", fixed = {} } -- what is built
local desired = nil
local busy = false
local flickers = {} -- {part, light, on = Color3, off = Color3}
local steady = false -- new light tubes (Repairs "bulb"): nothing flickers
local cash = 0 -- this player's own, shown on the registers

----------------------------------------------------------------------------------------------------
-- Shell

local function buildFloor(m, S)
	local f = S.floor
	local w, d = ROOM.w, ROOM.zMax - ROOM.zMin
	local zMid = (ROOM.zMin + ROOM.zMax) / 2
	if f.tile then
		local rng = Random.new(7)
		for ix = 0, math.ceil(w / f.tile) - 1 do
			for iz = 0, math.ceil(d / f.tile) - 1 do
				local x = ROOM.xMin + f.tile * (ix + 0.5)
				local z = ROOM.zMin + f.tile * (iz + 0.5)
				local color = if (ix + iz) % 2 == 0 then f.a else f.b
				local y = -0.5
				if f.worn then
					local r = rng:NextNumber()
					if r < 0.08 then
						color, y = C(95, 88, 78), -0.58 -- missing tile, subfloor shows
					elseif r < 0.22 then
						color = color:Lerp(C(150, 140, 95), 0.45) -- mismatched replacement
					end
				end
				box(m, "Floor", Vector3.new(f.tile, 1, f.tile), CFrame.new(x, y, z), color, f.mat)
			end
		end
	else
		box(m, "Floor", Vector3.new(w, 1, d), CFrame.new(ROOM.mid, -0.5, zMid), f.a, f.mat)
	end
	if f.inlay then -- thin strips on the tile seams
		for ix = 1, math.ceil(w / f.tile) - 1 do
			box(m, "Inlay", Vector3.new(0.14, 0.04, d), CFrame.new(ROOM.xMin + ix * f.tile, 0.01, zMid), f.inlay, M.Metal)
		end
		for iz = 1, math.ceil(d / f.tile) - 1 do
			box(m, "Inlay", Vector3.new(w, 0.04, 0.14), CFrame.new(ROOM.mid, 0.01, ROOM.zMin + iz * f.tile), f.inlay, M.Metal)
		end
	end
end

local function buildWalls(m, S)
	local w, d = ROOM.w, ROOM.zMax - ROOM.zMin
	local zMid = (ROOM.zMin + ROOM.zMax) / 2
	local dado, h = S.dado, ROOM.h
	local walls = {
		{ name = "mirror", len = w + 2, pos = Vector3.new(ROOM.mid, 0, ROOM.zMax + 0.5), alongX = true, inward = -Vector3.zAxis },
		{ name = "front", len = w + 2, pos = Vector3.new(ROOM.mid, 0, ROOM.zMin - 0.5), alongX = true, inward = Vector3.zAxis },
		{ name = "left", len = d, pos = Vector3.new(ROOM.xMin - 0.5, 0, zMid), alongX = false, inward = Vector3.xAxis },
		{ name = "right", len = d, pos = Vector3.new(ROOM.xMax + 0.5, 0, zMid), alongX = false, inward = -Vector3.xAxis },
	}
	for _, wl in walls do
		local function slab(name, y0, y1, out, depth, spec)
			local size = if wl.alongX then Vector3.new(wl.len, y1 - y0, depth) else Vector3.new(depth, y1 - y0, wl.len)
			return box(m, name, size, CFrame.new(wl.pos + Vector3.new(0, (y0 + y1) / 2, 0) + wl.inward * out), spec[1], spec[2])
		end
		slab("Wall", dado, h, 0, 1, if wl.name == "mirror" and S.accent then S.accent else S.upper)
		slab("Wall", 0, dado, 0, 1, S.lower)
		slab("Baseboard", 0, 0.6, 0.55, 0.15, S.base)
		slab("ChairRail", dado - 0.15, dado + 0.15, 0.58, 0.2, S.rail)
		slab("Crown", h - 0.5, h, 0.6, 0.25, S.crown)
	end
	box(m, "Ceiling", Vector3.new(w + 2, 1, d + 2), CFrame.new(ROOM.mid, h + 0.5, zMid), S.ceiling[1], S.ceiling[2])
end

local function buildDoorAndWindows(m, S)
	local door = Config.DOOR.Position
	local zd = ROOM.zMin
	local trim, tmat = S.trim[1], S.trim[2]
	box(m, "DoorFrame", Vector3.new(0.8, 10, 0.5), CFrame.new(door.X - 3.4, 5, zd + 0.2), trim, tmat)
	box(m, "DoorFrame", Vector3.new(0.8, 10, 0.5), CFrame.new(door.X + 3.4, 5, zd + 0.2), trim, tmat)
	box(m, "DoorFrame", Vector3.new(7.6, 0.8, 0.5), CFrame.new(door.X, 10.4, zd + 0.2), trim, tmat)
	for _, k in { -1, 1 } do -- double doors: glass panes in a frame, push bar
		local cx = door.X + k * 1.5
		box(m, "Door", Vector3.new(2.9, 9.9, 0.12), CFrame.new(cx, 4.95, zd + 0.12), S.glass, M.SmoothPlastic, { Transparency = 0.2, CastShadow = false }) -- (Material.Glass drew jagged shadow lines across the panes)
		Kit.frame(m, "DoorRail", CFrame.new(cx, 4.95, zd + 0.15), 2.6, 9.6, 0.15, 0.2, trim, tmat)
		box(m, "DoorHandle", Vector3.new(0.15, 1.6, 0.15), CFrame.new(door.X + k * 0.4, 4.2, zd + 0.35), S.handle, M.Metal)
	end
	box(m, "Street", Vector3.new(6, 9.8, 0.1), CFrame.new(door.X, 4.9, zd - 0.05), S.sky, M.Neon, { CastShadow = false })

	for _, side in { -1, 1 } do
		for _, z in { -12, 2 } do
			local cf = Kit.facing(Vector3.new(Kit.wallX(side), 7.5, z), Vector3.new(-side, 0, 0))
			box(m, "WindowSky", Vector3.new(6, 4.5, 0.1), cf, S.sky, M.Neon, { CastShadow = false })
			box(m, "WindowSill", Vector3.new(7.2, 0.3, 0.8), cf * CFrame.new(0, -2.5, -0.3), trim, tmat)
			Kit.frame(m, "WindowFrame", cf * CFrame.new(0, 0, -0.1), 6, 4.5, 0.35, 0.3, trim, tmat)
			box(m, "WindowMullion", Vector3.new(0.2, 4.5, 0.2), cf * CFrame.new(0, 0, -0.1), trim, tmat)
		end
	end
end

local function buildPartitions(m, S, tier)
	local z0, z1 = -9, ROOM.zMax
	local h = Kit.PARTITION_H
	for _, x in Kit.PARTITIONS do
		local custom = Tiers[tier].partition
		if custom then
			custom(m, x, z0, z1, S)
		else
			box(m, "Partition", Vector3.new(Kit.PARTITION_T, h, z1 - z0), CFrame.new(x, h / 2, (z0 + z1) / 2), S.partition[1], S.partition[2])
			box(m, "PartitionCap", Vector3.new(Kit.PARTITION_T + 0.3, 0.3, z1 - z0 + 0.3), CFrame.new(x, h + 0.15, (z0 + z1) / 2), S.partitionCap[1], S.partitionCap[2])
			box(m, "PartitionEnd", Vector3.new(Kit.PARTITION_T + 0.3, h, 0.3), CFrame.new(x, h / 2, z0 - 0.05), S.partitionCap[1], S.partitionCap[2])
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Chairs, mirrors, work lights

local function buildMirror(m, S, cx: number)
	local cf = Kit.mirrorCF(cx, 7, 0.25)
	local frame, fmat = S.mirrorFrame[1], S.mirrorFrame[2]
	local kind = S.mirror
	if kind == "arch" or kind == "ornate" then
		local ornate = kind == "ornate"
		local w = if ornate then 5 else 4.6
		local rectH = if ornate then 3.5 else 4.5
		local base = cf * CFrame.new(0, if ornate then 0.3 else -1, 0)
		local topC = base * CFrame.new(0, rectH / 2, 0)
		local botC = base * CFrame.new(0, -rectH / 2, 0)
		box(m, "MirrorFrame", Vector3.new(w + 0.6, rectH, 0.25), base * CFrame.new(0, 0, 0.15), frame, fmat)
		disc(m, "MirrorFrame", w + 0.6, 0.25, topC * CFrame.new(0, 0, 0.15), frame, fmat)
		box(m, "Mirror", Vector3.new(w, rectH, 0.1), base, MIRROR, nil, GLASS)
		disc(m, "Mirror", w, 0.1, topC * CFrame.new(0, 0, -0.01), MIRROR, nil, GLASS)
		shine(m, base * CFrame.new(0, 0.6, 0), 0.85)
		if ornate then
			disc(m, "MirrorFrame", w + 0.6, 0.25, botC * CFrame.new(0, 0, 0.15), frame, fmat)
			disc(m, "Mirror", w, 0.1, botC * CFrame.new(0, 0, -0.01), MIRROR, nil, GLASS)
			-- crest: a fan peeking above the frame, beading and an orb; finial below
			local crown = topC * CFrame.new(0, w / 2 + 0.2, 0.3)
			disc(m, "Crest", 2.2, 0.15, crown, frame, fmat)
			for k = -3, 3 do
				local a = k * 0.4
				ball(m, "Bead", 0.28, (crown * CFrame.new(math.sin(a) * 1.25, math.cos(a) * 1.25, -0.05)).Position, frame, fmat)
			end
			ball(m, "CrestOrb", 0.55, (crown * CFrame.new(0, 1.6, -0.05)).Position, frame, fmat)
			ball(m, "Finial", 0.5, (botC * CFrame.new(0, -w / 2 - 0.45, 0.05)).Position, frame, fmat)
		else
			box(m, "MirrorShelf", Vector3.new(w + 1.4, 0.2, 0.7), botC * CFrame.new(0, -0.45, -0.3), frame, fmat)
		end
	else
		local w, h = 5.4, 6
		box(m, "MirrorFrame", Vector3.new(w + 0.6, h + 0.6, 0.25), cf * CFrame.new(0, 0, 0.15), frame, fmat)
		box(m, "Mirror", Vector3.new(w, h, 0.1), cf, if kind == "cracked" then C(160, 172, 160) else MIRROR, nil, GLASS)
		if kind ~= "cracked" then
			shine(m, cf, 1)
		else
			local hit = cf * CFrame.new(1.2, 1.1, -0.07)
			local rng = Random.new(3)
			for k = 0, 8 do
				local a = k / 9 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
				local len = rng:NextNumber(1, 2.4)
				local dir = Vector3.new(math.cos(a), math.sin(a), 0)
				local bend = Vector3.new(-dir.Y, dir.X, 0) * rng:NextNumber(-0.3, 0.3)
				local p1 = (hit * CFrame.new(dir * len * 0.5)).Position
				local p2 = (hit * CFrame.new(dir * len + bend)).Position
				Kit.strip(m, "Crack", 0.05, 0.02, hit.Position, p1, C(60, 60, 55), nil, cf.LookVector)
				Kit.strip(m, "Crack", 0.04, 0.02, p1, p2, C(60, 60, 55), nil, cf.LookVector)
			end
			-- missing shard in the top-right corner (backing board shows), duct tape X bottom-left
			local shard = cf * CFrame.new(w / 2 - 0.6, h / 2 - 0.6, -0.06) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, math.pi / 2, 0)
			Kit.wedge(m, "MissingShard", Vector3.new(0.05, 1.2, 1.2), shard, C(105, 85, 65))
			for _, a in { 0.7, -0.7 } do
				box(m, "MirrorTape", Vector3.new(2.2, 0.35, 0.03), cf * CFrame.new(-2.1, -2.3, -0.08) * CFrame.Angles(0, 0, a), C(178, 178, 172), M.Plastic)
			end
		end
	end
end

local function buildWorkLight(m, S, i: number)
	local W = S.work
	local p = (Config.stylistCFrame(i) * CFrame.new(0, 0, -Config.STYLIST_DIST / 2)).Position
	local pos = Vector3.new(p.X, 11, p.Z)
	Kit.rod(m, "LampCord", 0.08, pos + Vector3.new(0, 0.4, 0), Vector3.new(pos.X, ROOM.h, pos.Z), C(40, 40, 40))
	if W.kind == "bulb" then -- bare bulb on a cord
		cyl(m, "Socket", 0.35, 0.5, CFrame.new(pos + Vector3.new(0, 0.3, 0)), C(60, 55, 50), M.Metal)
		local bulb = ball(m, "Bulb", Vector3.new(0.55, 0.7, 0.55), pos - Vector3.new(0, 0.15, 0), W.color, M.Neon)
		local light = Kit.light(bulb, "PointLight", W.color, 17, W.brightness, { Shadows = true })
		if W.flicker == i then
			table.insert(flickers, { part = bulb, light = light, on = W.color, off = C(90, 85, 70) })
		end
		return
	end
	local shade, smat = (W.shade or {})[1], (W.shade or {})[2]
	if W.kind == "dome" then
		ball(m, "LampShade", Vector3.new(2.6, 1.4, 2.6), pos + Vector3.new(0, 0.2, 0), shade, smat)
	elseif W.kind == "cone" then
		for k = 0, 3 do -- stacked rings read as a cone
			cyl(m, "LampShade", 1.0 + k * 0.55, 0.3, CFrame.new(pos + Vector3.new(0, 0.6 - k * 0.3, 0)), shade, smat)
		end
		cyl(m, "LampRim", 2.75, 0.08, CFrame.new(pos + Vector3.new(0, -0.35, 0)), W.rim, M.Metal)
	else -- crystal: gold ring with hanging drops
		cyl(m, "LampRing", 2.4, 0.15, CFrame.new(pos + Vector3.new(0, 0.3, 0)), W.rim, M.Metal)
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			local d = Vector3.new(math.cos(a), 0, math.sin(a)) * 1.1
			Kit.rod(m, "Chain", 0.04, pos + d + Vector3.new(0, 0.3, 0), pos + Vector3.new(0, 1.3, 0), W.rim, M.Metal)
			ball(m, "Crystal", Vector3.new(0.2, 0.4, 0.2), pos + d + Vector3.new(0, -0.1 - (k % 2) * 0.25, 0), C(230, 240, 255), M.Glass, { Transparency = 0.25, Reflectance = 0.3 })
		end
	end
	local bulb = ball(m, "Bulb", 0.7, pos - Vector3.new(0, 0.3, 0), W.color, M.Neon)
	Kit.light(bulb, "PointLight", W.color, 17, W.brightness, { Shadows = true })
end

local buildSeat = require(script.Parent:WaitForChild("Seat")).build

local function buildChair(parent, S, i: number, id: string)
	local m = Kit.model(parent, "Chair" .. i)
	buildSeat(m, id, i)
	buildMirror(m, S, Config.CHAIRS[i].X)
	buildWorkLight(m, S, i)
end

----------------------------------------------------------------------------------------------------
-- Stations: benches keep their exact Config positions; only the finish changes per tier.

local function buildStation(parent, S, i: number)
	local m = Kit.model(parent, "Station" .. i)
	local B = S.bench
	local stylist = Config.stylistCFrame(i)
	cyl(m, "StylistMat", 3.4, 0.06, CFrame.new(stylist.X, 0.03, stylist.Z), B.mat, M.Fabric)

	local needsRiser = {}
	for _, t in Config.TOOLS do
		if t.slot > 6 then
			needsRiser[t.view] = true
		end
	end
	for _, view in { "left", "right", "back" } do
		local color = B.body[view]
		local top = Config.benchCFrame(i, view)
		local h = top.Y -- floor is y = 0
		box(m, "BenchTop", Vector3.new(7.6, 0.35, 2.4), top * CFrame.new(0, -0.175, -0.1), B.top, B.topMat)
		box(m, "Bench", Vector3.new(7.2, h - 0.35, 2.1), top * CFrame.new(0, -0.35 - (h - 0.35) / 2, -0.15), color, B.bodyMat)
		box(m, "Kick", Vector3.new(7, 0.5, 0.1), top * CFrame.new(0, -h + 0.25, 0.92), B.kick)
		for _, k in { -1, 1 } do -- two drawers, clear of the corners where benches meet
			local drawer = top * CFrame.new(k * 1.3, -1.3, 0.92)
			if B.worn and view == "right" and k == 1 then
				drawer *= CFrame.new(0, 0, 0.5) * CFrame.Angles(0, 0, 0.06) -- hanging open
				box(m, "DrawerBox", Vector3.new(2.1, 1.2, 1), drawer * CFrame.new(0, 0.1, -0.5), color:Lerp(C(0, 0, 0), 0.3))
			end
			box(m, "Drawer", Vector3.new(2.3, 1.6, 0.1), drawer, color:Lerp(WHITE, 0.25), B.bodyMat)
			if not (B.worn and view == "left" and k == -1) then -- the dump lost a knob
				ball(m, "Knob", 0.3, (drawer * CFrame.new(0, 0.3, 0.1)).Position, B.knob, B.knobMat)
			end
		end
		if needsRiser[view] then
			box(m, "Riser", Vector3.new(7.2, 0.7, 0.8), top * CFrame.new(0, 0.35, -0.65), B.riser, B.topMat)
		end
		if view == "back" then
			-- Water cooler (left end) and register (right end), mirror between them for the reveal.
			local cooler = top * CFrame.new(-2.75, 0, -0.65)
			box(m, "CoolerBase", Vector3.new(1.3, 1.2, 1.2), cooler * CFrame.new(0, 0.6, 0), B.cooler)
			cyl(m, "CoolerJug", 1.1, 1.5, cooler * CFrame.new(0, 1.95, 0), C(120, 190, 255), M.Glass, { Transparency = 0.3 })
			ball(m, "CoolerTapHot", 0.25, (cooler * CFrame.new(-0.25, 0.8, 0.62)).Position, C(240, 70, 70))
			ball(m, "CoolerTapCold", 0.25, (cooler * CFrame.new(0.25, 0.8, 0.62)).Position, C(70, 140, 240))
			local reg = top * CFrame.new(2.5, 0, -0.57)
			box(m, "Register", Vector3.new(1.8, 0.8, 1.4), reg * CFrame.new(0, 0.4, 0), B.register, B.registerMat)
			box(m, "RegisterScreen", Vector3.new(1.2, 0.8, 0.12), reg * CFrame.new(0, 1.2, -0.3) * CFrame.Angles(math.rad(-15), 0, 0), B.screen, M.Neon)
			-- a part of its own: client/Scenery hides RegisterScreen and its gui; this one lies on the modelled screen
			local display = box(m, "RegisterDisplay", Vector3.new(1.14, 0.64, 0.01), reg * CFrame.new(0, 1.18, -0.3) * CFrame.Angles(-0.26, 0, 0) * CFrame.new(0, 0, 0.09), WHITE, nil, { Transparency = 1, CanQuery = false, CastShadow = false })
			Kit.text(display, Ui.money(cash), { face = Enum.NormalId.Back, ppS = 100, light = 0, color = C(20, 45, 30), pad = 0.16 })
			local sign = box(m, "Poster", Vector3.new(2.2, 0.5, 0.1), top * CFrame.new(0.2, 3.3, -1.0) * CFrame.Angles(0, math.pi, 0), B.signBg)
			Kit.text(sign, B.signText, { color = B.signFg, font = B.signFont })
			local mcf = top * CFrame.new(0.2, 1.6, -1.0) * CFrame.Angles(0, math.pi, 0)
			box(m, "MirrorFrame", Vector3.new(2.5, 2.9, 0.15), mcf * CFrame.new(0, 0, 0.08), B.top, B.topMat)
			box(m, "Mirror", Vector3.new(2.0, 2.4, 0.1), mcf, MIRROR, nil, GLASS)
			shine(m, mcf, 0.4)
		end
	end
	for _, t in Config.TOOLS do
		if not t.after then -- (an upgrade takes the stand of the tool it replaces)
			-- (the riser is 0.8 deep)
			local stand = cyl(m, "Stand_" .. t.id, if t.slot > 6 then 0.76 else 0.95, 0.08, Config.toolCFrame(i, t) * CFrame.new(0, 0.04, 0), B.stand)
			task.spawn(ToolModels.dish, stand)
		end
	end
	return m
end

----------------------------------------------------------------------------------------------------
-- Lighting per tier. Lighting.Technology is set to Future in default.project.json (not script-writable).

local function effect(class: string)
	local e = Lighting:FindFirstChildOfClass(class)
	if not e then
		e = Instance.new(class)
		e.Parent = Lighting
	end
	return e
end

local function applyLighting(L, seconds: number)
	pcall(function() -- newer property; ignore if this server does not have it
		Lighting.LightingStyle = Enum.LightingStyle.Realistic
	end)
	Lighting.GlobalShadows = true
	Lighting.ClockTime = 13
	Lighting.ShadowSoftness = 0.5
	local function set(obj, props)
		if seconds > 0 then
			TweenService:Create(obj, TweenInfo.new(seconds, Enum.EasingStyle.Sine), props):Play()
		else
			for k, v in props do
				obj[k] = v
			end
		end
	end
	-- soft fill instead of strong lamps: looks the same with and without the engine's high-quality pipeline (Kit.light)
	set(Lighting, {
		Ambient = L.ambient:Lerp(C(255, 255, 255), 0.08), OutdoorAmbient = L.outdoor, Brightness = 1,
		ExposureCompensation = L.dim or 0, EnvironmentDiffuseScale = L.diffuse, EnvironmentSpecularScale = math.min(L.specular, 0.35),
	})
	set(effect("ColorCorrectionEffect"), { TintColor = L.tint:Lerp(C(255, 255, 255), 0.35), Saturation = L.saturation, Contrast = math.min(L.contrast, 0.06), Brightness = L.brightness or 0 })
	set(effect("BloomEffect"), { Intensity = L.bloom[1], Size = L.bloom[2], Threshold = L.bloom[3] })
	set(effect("Atmosphere"), { Density = L.haze[1], Haze = L.haze[2], Color = L.haze[3], Decay = L.haze[3]:Lerp(C(0, 0, 0), 0.3), Glare = 0, Offset = 0 })
end

----------------------------------------------------------------------------------------------------
-- Rebuild

-- What stands about in the room, less what is repaired (Repairs.PARTS: damage by the name of its parts).
-- shortcut: the part-built walls and floor of the fallback room show no repairs, the modelled ones do (client/Scenery).
local function dress(tier: number, fixed: { [string]: boolean })
	root:SetAttribute("Fixed", Repairs.encode(fixed)) -- first: Scenery must know before the new parts arrive
	local old = root:FindFirstChild("Dressing")
	if old then
		old:Destroy()
		for i = #flickers, 1, -1 do
			if not flickers[i].part.Parent then
				table.remove(flickers, i)
			end
		end
	end
	local m = Kit.model(root, "Dressing")
	Tiers[tier].dress(m, {
		fixed = fixed,
		flicker = function(part, light, off)
			table.insert(flickers, { part = part, light = light, on = part.Color, off = off or C(60, 60, 60) })
		end,
	})
	for _, part in m:GetChildren() do
		if fixed[Repairs.PARTS[part.Name]] then
			part:Destroy()
		end
	end
	for i = 1, #Config.CHAIRS do
		for _, part in root:FindFirstChild("Chair" .. i):GetChildren() do
			if Repairs.PARTS[part.Name] == "mirror" then
				part.Transparency = if fixed.mirror then 1 else 0
			end
		end
	end
	steady = fixed.bulb == true
end

local function buildTier(tier: number, chair: string, fixed: { [string]: boolean })
	local spec = Tiers[tier]
	local S = spec.style
	for _, c in root:GetChildren() do
		if c.Name ~= "Decor" and c.Name ~= "Fx" then
			c:Destroy()
		end
	end
	table.clear(flickers)
	root:SetAttribute("Fixed", Repairs.encode(fixed))
	root:SetAttribute("Tier", tier) -- clients lay the modelled room over this one (client/Scenery)
	local room = Kit.model(root, "Room")
	buildFloor(room, S)
	buildWalls(room, S)
	buildDoorAndWindows(room, S)
	buildPartitions(Kit.model(root, "Partitions"), S, tier)
	for i = 1, #Config.CHAIRS do
		buildChair(root, S, i, chair)
		buildStation(root, S, i)
	end
	dress(tier, fixed)
end

local function fxFolder()
	local fx = root:FindFirstChild("Fx")
	if not fx then
		fx = Instance.new("Folder")
		fx.Name = "Fx"
		fx.Parent = root
	end
	return fx
end

-- Box-volume emitter for a short burst.
local function burst(pos: Vector3, size: Vector3, art: string, props, seconds: number)
	local a = Kit.anchor(fxFolder(), "Burst", pos, size)
	props.Shape = Enum.ParticleEmitterShape.Box
	props.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	local e = Kit.emitter(a, art, props)
	task.delay(seconds, function()
		e.Enabled = false
	end)
	task.delay(seconds + 4, function()
		a:Destroy()
	end)
end

local ROOM_MID = Vector3.new(ROOM.mid, ROOM.h / 2, (ROOM.zMin + ROOM.zMax) / 2)
local ROOM_SIZE = Vector3.new(ROOM.w, ROOM.h, ROOM.zMax - ROOM.zMin)

local function dust()
	burst(ROOM_MID, ROOM_SIZE, "puff", {
		Texture = Kit.SMOKE, Rate = 260, Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(1, 4),
		SpreadAngle = Vector2.new(180, 180), Drag = 1.5, Acceleration = Vector3.new(0, -1, 0),
		Size = Kit.seq(0, 2, 0.4, 5, 1, 7), Transparency = Kit.seq(0, 1, 0.2, 0.35, 1, 1),
		Color = ColorSequence.new(C(225, 210, 185), C(190, 175, 150)), RotSpeed = NumberRange.new(-40, 40),
		Rotation = NumberRange.new(0, 360), LightInfluence = 1,
	}, 1.0)
end

local function sparkle(pos: Vector3, size: Vector3, rate: number, seconds: number)
	burst(pos, size, "glint", {
		Texture = Kit.SPARKLE, Rate = rate, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180), Drag = 2, Size = Kit.seq(0, 0.2, 0.3, 0.6, 1, 0),
		Color = ColorSequence.new(C(255, 245, 200), C(255, 200, 90)), LightEmission = 1, LightInfluence = 0,
		RotSpeed = NumberRange.new(-180, 180),
	}, seconds)
end

local function buildDecor(id: string, tier: number, animate: boolean)
	local folder = root:FindFirstChild("Decor")
	local old = folder:FindFirstChild(id)
	if old then
		old:Destroy()
	end
	local m, focus = Decor.build(id, folder, tier)
	if not (m and animate) then
		return
	end
	-- drop in from above with a bounce
	local target = m:GetPivot()
	local v = Instance.new("NumberValue")
	v.Value = 1
	v.Changed:Connect(function(t)
		if m.Parent then
			m:PivotTo(target + Vector3.new(0, 2 * t, 0))
		end
	end)
	m:PivotTo(target + Vector3.new(0, 2, 0))
	local tw = TweenService:Create(v, TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Value = 0 })
	tw.Completed:Connect(function()
		v:Destroy()
	end)
	tw:Play()
	sparkle(focus, Vector3.new(4, 3, 4), 80, 0.5)
	World.changed("decor", id, focus)
end

local function apply(want)
	local folder = root:FindFirstChild("Decor")
	if want.tier ~= current.tier then
		local first = current.tier == 0 or want.instant
		if not first then
			if want.tier > current.tier then -- (down: the owner of a better one left)
				World.changed("renovate", want.tier, Config.SHOP_TIERS[want.tier].name)
			end
			dust()
			task.wait(0.9) -- swap at peak dust
		end
		buildTier(want.tier, want.chair, want.fixed)
		folder:ClearAllChildren()
		for id in want.decor do
			if Config.DECOR_BY_ID[id] then
				buildDecor(id, want.tier, false)
			end
		end
		applyLighting(Tiers[want.tier].lighting, if first then 0 else 1.5)
		if not first then
			sparkle(ROOM_MID, ROOM_SIZE - Vector3.new(0, 4, 0), 160, 1.2)
		end
	else
		for id in current.decor do
			local m = not want.decor[id] and folder:FindFirstChild(id)
			if m then
				m:Destroy()
			end
		end
		for id in want.decor do
			if not current.decor[id] and Config.DECOR_BY_ID[id] then
				buildDecor(id, want.tier, not want.instant)
			end
		end
		if want.chair ~= current.chair then
			for i, seat in Config.CHAIRS do
				buildSeat(root:FindFirstChild("Chair" .. i), want.chair, i)
				if not want.instant then
					sparkle(seat.Position, Vector3.new(4, 3, 4), 80, 0.5)
				end
			end
			if not want.instant then
				World.changed("decor", want.chair, Config.CHAIRS[1].Position)
			end
		end
		if Repairs.encode(want.fixed) ~= Repairs.encode(current.fixed) then
			local better = false -- not when a partner takes their repairs home
			for id in want.fixed do
				better = better or (not current.fixed[id] and not want.instant)
			end
			if better then
				dust()
				task.wait(0.7)
			end
			dress(want.tier, want.fixed)
			if better then
				sparkle(ROOM_MID, ROOM_SIZE - Vector3.new(0, 4, 0), 120, 0.8)
				World.changed("decor", "repair", ROOM_MID)
			end
		end
	end
	current = want
end

function World.setCash(n: number)
	cash = n
	for i in Config.CHAIRS do
		local station = root and root:FindFirstChild("Station" .. i)
		local display = station and station:FindFirstChild("RegisterDisplay")
		if display then
			display.SurfaceGui.TextLabel.Text = Ui.money(n)
		end
	end
end

-- Show this tier, decor set ({[id] = true}), chair (Config.GEAR.chair id) and bought repairs ({[id] = true}, shared/Repairs).
-- Safe to call often: updates are applied in order and a renovation in progress finishes before the next state is applied.
-- instant = this is another salon, not a change to the one on screen: no builders, no dust.
function World.setShop(tier: number, decor: { [string]: boolean }?, chair: string?, repairs: { [string]: boolean }?, instant: boolean?)
	local d = {}
	for id in decor or {} do
		d[id] = true
	end
	desired = { tier = math.clamp(tier, 1, #Tiers), decor = d, chair = chair or "stool", fixed = Repairs.fixed(tier, repairs),
		instant = instant or (desired ~= nil and desired.instant) } -- (the other salon may not be up yet when it changes)
	if busy then
		return
	end
	busy = true
	root:SetAttribute("Busy", true) -- client/Intro waits for the last builders before it shows the front
	task.spawn(function()
		while desired do
			local want = desired
			desired = nil
			local ok, err = pcall(apply, want)
			if not ok then
				warn("[World] shop update failed:", err)
				current = want
			end
		end
		busy = false
		root:SetAttribute("Busy", nil)
	end)
end

local function flickerLoop()
	local rng = Random.new()
	while true do
		task.wait(rng:NextNumber(0.05, 0.6))
		for _, f in flickers do
			if f.part.Parent then
				local on = steady or rng:NextNumber() > 0.3
				f.light.Enabled = on
				f.part.Color = if on then f.on else f.off
			end
		end
	end
end

-- client/Montage shows the shop on another day: with only these repairs done. nil = damage and light as they really are.
function World.pretend(fixed: { [string]: boolean }?)
	if current.tier == 0 then
		return
	end
	root:SetAttribute("Pretend", if fixed then true else nil)
	dress(current.tier, fixed or current.fixed)
	if not fixed then
		applyLighting(Tiers[current.tier].lighting, 0)
	end
end

-- An empty plot, lit like the first shop, until setShop says what stands on it.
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
	root = Instance.new("Model")
	root.Name = "Salon"
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = root
	current = { tier = 0, decor = {}, chair = "stool", fixed = {} }
	applyLighting(Tiers[1].lighting, 0)
	root.Parent = workspace
	task.spawn(flickerLoop)
	return root
end

return World
