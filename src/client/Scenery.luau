-- Scenery: swaps the salon's part-built shell for the modelled one (client only; design/ARCHITECTURE.md).
-- The server keeps building the room from parts: they are the collision, the fallback, and everything this file does not
-- replace. World sets workspace.Salon's "Tier" attribute; for each tier the pieces in Shared.meshes.Shop<N> (and the shared
-- ones in ShopKit) are built one at a time into frozen content, which costs no editable budget, then cloned for repeats.
-- Only a complete room is shown: if any piece fails, everything built is destroyed and the part room stays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local Scenery = {}

local function set(names: string): { [string]: boolean }
	local s = {}
	for name in string.gmatch(names, "%a+") do
		s[name] = true
	end
	return s
end

-- Server parts the meshes stand in for: names of direct children per model (World, ShopTiers).
local REPLACED = {
	Partitions = set("Partition PartitionCap PartitionEnd TankFrame CabinetBand Column ColumnBase ColumnCap Finial"),
	Chair = set("MirrorFrame Mirror MirrorShine MirrorShelf Crest Bead CrestOrb Finial Crack MissingShard Tape"),
	Station = set("BenchTop Bench Kick Drawer DrawerBox Knob Riser MirrorFrame Mirror MirrorShine"),
}
local REPLACED_DRESSING = {
	set(""),
	set("Pinstripe PartitionBand PartitionRail Desk DeskTop"), -- DeskBand stays: it carries the lettering
	set("Slat Chip Counter Flute CounterTop"),
	set("PanelMould VelvetPanel Pilaster PilasterCap PilasterBase Desk DeskBand DeskTop"), -- Flute here = champagne glasses
}

local salon: Instance
local shown = 0 -- tier whose meshes are on screen, 0 = the part room
local folder: Folder? = nil
local run = 0 -- bumped by every tier change; a build that finds a newer number gives up

local function hide(part: Instance)
	local model = part.Parent
	if shown == 0 or not model or model.Parent ~= salon or not part:IsA("BasePart") then
		return
	end
	local kind = string.gsub(model.Name, "%d+$", "")
	local names = if kind == "Dressing" then REPLACED_DRESSING[shown] else REPLACED[kind]
	if kind == "Room" or (names and names[part.Name]) then
		part.LocalTransparencyModifier = 1
		part.CastShadow = false
	end
end

-- Every piece `place` uses as one MeshPart template, or nil when one could not be made.
local function templates(into: Folder, mine: number, shop): { [string]: BasePart }?
	local used, parts = {}, {}
	for _, p in shop.place do
		used[p[1]] = true
	end
	for _, data in { shop, require(Shared.meshes:WaitForChild("ShopKit")) } do
		local decoded = MeshData.decode(table.clone(data)) -- a copy as the cache key, so the arrays can be collected
		local tris = {}
		for _, t in decoded.tris do
			local name = decoded.tags[t[1]]
			if used[name] then
				tris[name] = tris[name] or {}
				table.insert(tris[name], t)
			end
		end
		for name, list in tris do
			Quality.yieldSlice()
			if run ~= mine then
				return nil
			end
			local built = MeshBuilder.build(decoded, { name = name, tris = list, rigid = true, static = true })
			if not built or built.mesh then -- could not be frozen: it would hold editable budget the customers need
				if built then
					built.part:Destroy()
					built.mesh:Destroy()
				end
				warn("[Scenery] no mesh for " .. name .. ", keeping the part-built room")
				return nil
			end
			local look, part = data.pieces[name], built.part
			part.Material = Enum.Material[look.material]
			part.Color = if look.color then Color3.fromHex(look.color) else Color3.new(1, 1, 1)
			part.Reflectance = look.reflectance or 0
			part.CastShadow = look.shadow == true
			part.CanQuery, part.CanTouch = false, false
			part.Parent = into -- parented now, so an abandoned build is freed with its folder
			parts[name] = part
		end
	end
	return parts
end

local function show(tier: number)
	run += 1
	local mine = run
	shown = 0
	if folder then
		folder:Destroy() -- the last references to the old tier's meshes
		folder = nil
	end
	local module = tier > 0 and Shared.meshes:WaitForChild("Shop" .. tier, 10)
	if not module or run ~= mine then
		return
	end
	local shop = require(module) :: any
	local store, room = Instance.new("Folder"), Instance.new("Folder")
	local ok, parts = pcall(templates, store, mine, shop)
	if not ok then
		warn("[Scenery]", parts)
	end
	if not ok or not parts or run ~= mine then
		store:Destroy()
		return
	end
	room.Name = "SalonScenery"
	for _, p in shop.place do
		local part = parts[p[1]]:Clone()
		if p[6] then
			part.Color = Color3.fromHex(p[6])
		end
		part:PivotTo(CFrame.new(p[2], p[3], p[4]) * CFrame.Angles(0, math.rad(p[5]), 0))
		part.Parent = room
	end
	store:Destroy()
	folder, shown = room, tier
	room.Parent = Workspace
	for _, model in salon:GetChildren() do
		for _, part in model:GetChildren() do
			hide(part)
		end
	end
end

function Scenery.init()
	task.spawn(function()
		salon = Workspace:WaitForChild("Salon")
		salon.DescendantAdded:Connect(hide)
		local function update()
			show(salon:GetAttribute("Tier") or 0)
		end
		salon:GetAttributeChangedSignal("Tier"):Connect(update)
		update()
	end)
end

return Scenery
