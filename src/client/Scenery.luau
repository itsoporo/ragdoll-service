-- Scenery: swaps the salon's part-built room and furniture for the modelled ones (client only; design/ARCHITECTURE.md).
-- The server keeps building everything from parts: they are the collision, the lights, the fallback, and whatever this file
-- does not replace. World sets workspace.Salon's "Tier" attribute; the shell of that tier (Shared.meshes.Shop<N>, ShopKit) is
-- laid over the room first, then the props (Shared.meshes.PropData, whose header is their contract). Every mesh is built on
-- its own into frozen content, which costs no editable budget, then cloned for repeats.
-- The shell is all or nothing: if a piece fails, the part room stays. Props are swapped in one by one, a decor always
-- whole; the first one that fails ends the work, and it and the rest stay part-built.
-- Repairs (Shared.Repairs; Salon's "Fixed" attribute): a place row with fix = id shows once that is done, unless = id until it is,
-- paint = hex is its colour after "paint". All of them are placed from the start, so a repair only flips transparency and colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local Repairs = require(Shared:WaitForChild("Repairs"))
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

-- Server parts the shell stands in for: names of direct children per model (World, ShopTiers). Props name theirs in PropData.
local REPLACED = {
	Partitions = set("Partition PartitionCap PartitionEnd TankFrame CabinetBand Column ColumnBase ColumnCap Finial"),
	Chair = set("MirrorFrame Mirror MirrorShine MirrorShelf Crest Bead CrestOrb Finial Crack MissingShard MirrorTape"),
}
local REPLACED_DRESSING = {
	set(""),
	set("Pinstripe PartitionBand PartitionRail"),
	set("Slat Chip"),
	set("PanelMould VelvetPanel Pilaster PilasterCap PilasterBase"),
}
-- How each kind of triangle group in PropData looks. The colours are in the vertices, so the part stays white.
local LOOK = {
	matte = { material = "SmoothPlastic" },
	metal = { material = "Metal" },
	glow = { material = "Neon" },
	glass = { material = "SmoothPlastic", transparency = 0.5 }, -- Material.Glass renders blown-out white indoors
	mirror = { material = "SmoothPlastic", reflectance = 0.25 },
}
local NEAR = 0.35 -- studs outside a prop's box where the parts it replaces may have their middle

local salon: Instance
local shown = 0 -- tier whose meshes are on screen, 0 = the part room
local folder: Model? = nil
local run = 0 -- bumped by every tier change; a build that finds a newer number gives up
local props: { [string]: { any } } = {} -- prop name or decor id -> the PropData pieces of it that are on screen
local fixed: { [string]: boolean } = {} -- what is in order (Repairs)
local rows: { { part: BasePart, at: any, color: Color3, clear: number } } = {} -- shell pieces a repair changes
local furnishing = 0 -- the run whose props are being built, 0 = none
local linens = {}

-- A07. The hooks stay fixed. Pitch away from the wall only, with a shorter
-- swing at the pin. Each pair of chains carries one woven drop.
local function hang(part: BasePart)
	local bones = {}
	for _, b in part:GetDescendants() do
		if b:IsA("Bone") then
			local side, row, drop = string.match(b.Name, "^Rail([LR])(%d)(%d)$")
			if row then
				table.insert(bones, { bone = b, lag = tonumber(row) * 0.31 + tonumber(drop) * 1.67 + (if side == "L" then 0.17 else 0) })
			end
		end
	end
	table.insert(linens, { part = part, bones = bones })
end

local linenTime = 0
function Scenery.step(dt: number)
	if #linens == 0 then
		return
	end
	linenTime += dt
	local camera = Workspace.CurrentCamera
	for _, item in linens do
		if camera and (camera.CFrame.Position - item.part.Position).Magnitude < 14 then
			for _, link in item.bones do
				local a = 0.019 * (1 + math.sin(linenTime * 2.4 - link.lag))
				link.bone.Transform = CFrame.Angles(a, 0, 0)
			end
		end
	end
end

local function placeOf(at): CFrame
	return CFrame.new(at[1], at[2], at[3]) * CFrame.fromEulerAnglesYXZ(math.rad(at[5] or 0), math.rad(at[4] or 0), math.rad(at[6] or 0))
end

local function inside(piece, pos: Vector3): boolean
	local size, center = piece.size, piece.center
	for _, at in piece.at do
		local p, s = placeOf(at):PointToObjectSpace(pos), at[7] or 1
		if math.abs(p.X - center[1] * s) <= size[1] * s / 2 + NEAR and math.abs(p.Y - center[2] * s) <= size[2] * s / 2 + NEAR
			and math.abs(p.Z - center[3] * s) <= size[3] * s / 2 + NEAR then
			return true
		end
	end
	return false
end

-- Chair2 -> Chair
local function kindOf(model: Instance): string
	return (string.gsub(model.Name, "%d+$", ""))
end

local function replaced(part: BasePart, top: Instance): (boolean, boolean) -- and whether its lettering stays
	local model, kind = part.Parent :: Instance, kindOf(top)
	if model == top then
		local names = if kind == "Dressing" then REPLACED_DRESSING[shown] else REPLACED[kind]
		if kind == "Room" or (names and names[part.Name]) then
			return true, false
		end
	end
	for _, pieces in props do
		for _, p in pieces do
			if p.into == kind and table.find(p.hides, part.Name) and (if p.decor then model.Name == p.decor else inside(p, part.Position)) then
				return true, p.keepText ~= nil and table.find(p.keepText, part.Name) ~= nil
			end
		end
	end
	return false, false
end

local function hide(inst: Instance)
	if shown == 0 then
		return
	end
	local part = if inst:IsA("SurfaceGui") then inst.Parent else inst -- lettering replicates after its part
	if not part or not part:IsA("BasePart") then
		return
	end
	local top = part.Parent
	if top and top.Parent ~= salon then -- Decor.<id>
		top = top.Parent
	end
	if not top or top.Parent ~= salon then
		return
	end
	local gone, keepText = replaced(part, top)
	if not gone then
		return
	end
	part.LocalTransparencyModifier = 1
	part.CastShadow = false
	for _, gui in part:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui.Enabled = keepText
		end
	end
end

local function hideAll(kind: string?)
	for _, model in salon:GetChildren() do
		if not kind or kindOf(model) == kind then
			for _, inst in model:GetDescendants() do
				hide(inst)
			end
		end
	end
end

-- These triangles as one frozen MeshPart in `into`, or nil: one that could not be frozen would hold editable budget the customers need.
local function mesh(decoded, name: string, tris, look, into: Instance, skinned: boolean?): BasePart?
	local built = MeshBuilder.build(decoded, { name = name, tris = tris, rigid = not skinned, static = true })
	if not built or built.mesh then
		if built then
			built.part:Destroy()
			built.mesh:Destroy()
		end
		warn("[Scenery] no mesh for " .. name .. ", keeping the parts")
		return nil
	end
	local part = built.part
	part.Material = Enum.Material[look.material]
	part.Color = if look.color then Color3.fromHex(look.color) else Color3.new(1, 1, 1)
	part.Reflectance = look.reflectance or 0
	part.Transparency = look.transparency or 0
	part.CastShadow = look.shadow == true
	part.CanQuery, part.CanTouch = false, false
	part.Parent = into -- parented now, so an abandoned build is freed with its folder
	return part
end

-- A copy as the cache key, so the arrays can be collected.
local function decode(data)
	return MeshData.decode(table.clone(data), Quality.yieldSlice)
end

-- Every piece `place` uses as one MeshPart template, or nil when one could not be made.
local function templates(into: Folder, mine: number, shop): { [string]: BasePart }?
	local used, parts = {}, {}
	for _, p in shop.place do
		used[p[1]] = true
	end
	for _, data in { shop, require(Shared.meshes:WaitForChild("ShopKit")) } do
		local decoded = decode(data)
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
			local part = mesh(decoded, name, list, data.pieces[name], into)
			if not part then
				return nil
			end
			parts[name] = part
		end
	end
	return parts
end

-- Every piece of one prop or decor at its places, in a folder of its own. nil = a mesh failed, or the tier changed meanwhile.
local function buildProp(pieces: { any }, mine: number, decodeSet: (string) -> any): Model?
	local into = Instance.new("Model") -- (a Highlight takes no folder: client/Upgrade)
	into.Name = pieces[1].decor or pieces[1].name
	for _, p in pieces do
		local decoded = decodeSet(p.set)
		for _, g in p.groups do
			Quality.yieldSlice()
			local look = table.clone(LOOK[g[1]])
			look.shadow = g[1] == "matte" and math.max(p.size[1], p.size[2], p.size[3]) >= 1.5 -- Kit's rule for parts
			local data, tris = decoded, table.move(decoded.tris, g[2], g[3], 1, {})
			local cloth = p.name == "TowelHooks_clean" and g[1] == "matte"
			if p.name == "TowelHooks_clean" then
				data = decode(require(Shared.meshes:WaitForChild(if cloth then "HangingTowels" else "LinenRail")))
				tris = data.tris
				look.material = "SmoothPlastic"
			end
			local part = run == mine and mesh(data, p.name, tris, look, into, cloth)
			if not part then
				into:Destroy()
				return nil
			end
			local size, pivot = part.Size, part.PivotOffset.Position -- the mesh is centred on its box
			for _, at in p.at do
				local copy, s = part:Clone(), at[7] or 1
				copy.Size = size * s
				copy.CFrame = placeOf(at) * CFrame.new(pivot * -s)
				copy.Parent = into
			end
			part:Destroy()
		end
	end
	return into
end

local TRIES = 3 -- for a prop or the shell, 3 s apart; then it keeps its plain parts

-- Swaps in the props of the tier on screen and of the decor that stands in the salon; called again when decor is added.
local function furnish()
	local mine, tier, room = run, shown, folder
	if furnishing == mine or not room then
		return
	end
	furnishing = mine
	local list = {}
	for name, p in require(Shared.meshes:WaitForChild("PropData")).pieces do
		if table.find(p.tiers, tier) then
			local piece = table.clone(p)
			piece.name = name
			table.insert(list, piece)
		end
	end
	table.sort(list, function(a, b) -- furniture first; then as they lie in the data
		if (a.decor == nil) ~= (b.decor == nil) then
			return a.decor == nil
		end
		return a.groups[1][2] < b.groups[1][2]
	end)
	local setName, setData
	local function decodeSet(name: string)
		if name ~= setName then
			setData = nil -- only one set is held at a time
			setName, setData = name, decode(require(Shared.meshes:WaitForChild(name)))
		end
		return setData
	end
	local decor = salon:WaitForChild("Decor")
	local failed = {} -- [key] = times: memory is short while the customers are being built
	while true do
		local key, pieces = nil, {}
		for _, p in list do
			local k = p.decor or p.name
			if not props[k] and (failed[k] or 0) < TRIES and (key == nil or key == k) and (not p.decor or decor:FindFirstChild(k)) and not fixed[Repairs.PROPS[k] or ""] then
				key = k
				table.insert(pieces, p)
			end
		end
		if not key then
			break
		end
		local ok, built = pcall(buildProp, pieces, mine, decodeSet)
		if not ok then
			warn("[Scenery]", built)
			built = nil
		end
		if run ~= mine then
			if built then
				built:Destroy()
			end
			return
		end
		if not built then
			failed[key] = (failed[key] or 0) + 1
			task.wait(3)
			if run ~= mine then
				return
			end
			continue
		end
		if fixed[Repairs.PROPS[key] or ""] or (pieces[1].decor and not decor:FindFirstChild(key)) then -- gone while it was being built
			built:Destroy()
		else
			props[key] = pieces
			built.Parent = room
			if key == "TowelHooks_clean" then
				for _, part in built:GetChildren() do
					if part:FindFirstChild("TowelRoot") then
						hang(part)
					end
				end
			end
			hideAll(pieces[1].into)
		end
	end
	furnishing = 0
end

local function drop(name: string)
	local old = props[name] and folder and folder:FindFirstChild(name)
	if old then
		props[name] = nil
		old:Destroy()
	end
end

-- Shell and props as the repairs have them.
local function repair()
	fixed = Repairs.decode(salon:GetAttribute("Fixed"))
	for _, r in rows do
		local on = (not r.at.fix or fixed[r.at.fix]) and not (r.at.unless and fixed[r.at.unless])
		r.part.Transparency = if on then r.clear else 1
		r.part.Color = if r.at.paint and fixed.paint then Color3.fromHex(r.at.paint) else r.color
	end
	for name, id in Repairs.PROPS do
		if fixed[id] then
			drop(name)
		end
	end
end

local function show(tier: number)
	table.clear(linens)
	run += 1
	local mine = run
	shown, props, rows = 0, {}, {}
	if folder then
		folder:Destroy() -- the last references to the old tier's meshes
		folder = nil
	end
	local module = tier > 0 and Shared.meshes:WaitForChild("Shop" .. tier, 10)
	if not module or run ~= mine then
		return
	end
	local shop = require(module) :: any
	local store, room, ok, parts
	for try = 1, TRIES do
		store = Instance.new("Folder")
		ok, parts = pcall(templates, store, mine, shop)
		if not ok then
			warn("[Scenery]", parts)
		end
		if ok and parts and run == mine then
			break
		end
		store:Destroy()
		if try < TRIES and run == mine then
			task.wait(3)
		end
		if try == TRIES or run ~= mine then
			return
		end
	end
	room = Instance.new("Model")
	room.Name = "SalonScenery"
	for _, p in shop.place do
		local part = parts[p[1]]:Clone()
		if p[6] then
			part.Color = Color3.fromHex(p[6])
		end
		part:PivotTo(CFrame.new(p[2], p[3], p[4]) * CFrame.Angles(0, math.rad(p[5]), 0))
		if p.fix or p.unless or p.paint then
			table.insert(rows, { part = part, at = p, color = part.Color, clear = part.Transparency })
		end
		part.Parent = room
	end
	store:Destroy()
	folder, shown = room, tier
	repair()
	room.Parent = Workspace
	hideAll()
	furnish()
end

function Scenery.init()
	task.spawn(function()
		salon = Workspace:WaitForChild("Salon")
		salon.DescendantAdded:Connect(hide)
		local decor = salon:WaitForChild("Decor")
		decor.ChildAdded:Connect(furnish)
		decor.ChildRemoved:Connect(function(model)
			drop(model.Name)
		end)
		salon:GetAttributeChangedSignal("Fixed"):Connect(function()
			repair()
			furnish() -- in co-op an owner who leaves takes their repairs along
		end)
		local function update()
			show(salon:GetAttribute("Tier") or 0)
		end
		salon:GetAttributeChangedSignal("Tier"):Connect(update)
		update()
	end)
end

return Scenery
