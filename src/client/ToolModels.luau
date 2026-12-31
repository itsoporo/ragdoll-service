-- ToolModels: the modelled tools, the dishes they lie on and the Time Stone (client only). Data and its contract: the header of
-- Shared.meshes.ToolData. ToolDefs puts them on the benches and in the hands and animates them.
--   ToolModels.build(id) -> model, parts      yields unless ready(id); PrimaryPart "Pivot" at the tool-space origin, moving
--                                             parts at rest. parts[name] = { BasePart, ... }
--   ToolModels.move(model, name, amount)      poses a moving part, relative to the Pivot. 0..1 runs through its `range`; a
--                                             spinning part takes any number, 1 = one turn. Call it after model:PivotTo.
--   ToolModels.joints(id), motion(joint, amount)   the moving parts, and where one of them goes (tool space); ToolDefs' own
--                                             part-built tools describe theirs the same way: { kind, at, axis, range, rest }
--   ToolModels.info(id) -> { grip, rest: CFrame?, tip, icon: Vector3, gap, pose, name, ladder, tier, held, bench }
-- Meshes are frozen content (no editable budget), built once per tool and cloned. If one fails, that tool is built whole from
-- the plain Parts of `fallback`: same names, same moves, so callers need not know. Colours are baked into the meshes: Part.Color tints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Meshes = Shared:WaitForChild("meshes")
local MeshData = require(Shared:WaitForChild("MeshData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local catalogue = require(Meshes:WaitForChild("ToolData"))
local TOOLS = catalogue.tools

local ToolModels = {}

-- This tool is a single skinned mesh. Keep the same Pivot, tip, grip and
-- picking surface when it leaves its station or a partner picks one up.
local towel, loadingTowel
function ToolModels.towelReady()
	return towel ~= nil
end

function ToolModels.loadTowel()
	while loadingTowel do
		task.wait()
	end
	if towel ~= nil then
		return
	end
	loadingTowel = true
	local ok, built = pcall(function()
		local data = MeshData.decode(require(Meshes:WaitForChild("HotTowel")), Quality.yieldSlice)
		return MeshBuilder.build(data, { name = "HotTowel", tris = data.tris, static = true })
	end)
	loadingTowel = false
	if ok and built and not built.mesh then
		towel = built.part
		towel.CanTouch = false
		towel.CastShadow = false
		towel:PivotTo(CFrame.identity)
	else
		if ok and built then
			built.part:Destroy()
			built.mesh:Destroy()
		end
		towel = false
		warn("[ToolModels] using the folded towel fallback", if ok then "" else built)
	end
end

function ToolModels.towel(model: Model)
	if not towel then
		return nil
	end
	local part = towel:Clone()
	local bones = {}
	for _, b in part:GetDescendants() do
		if b:IsA("Bone") then
			bones[b.Name] = b
		end
	end
	part.Parent = model
	return bones
end

-- as Scenery's LOOK; Material.Glass renders blown-out white indoors
local MATERIAL = { matte = Enum.Material.SmoothPlastic, metal = Enum.Material.Metal, glow = Enum.Material.Neon, glass = Enum.Material.SmoothPlastic }
local GLASS = 0.5

local templates: { [string]: Model } = {}
local building = false -- one tool at a time: every mesh being built is an editable the customers may need
local decoded = setmetatable({}, { __mode = "v" }) :: { [string]: any } -- sets, for as long as someone is building from them

local function vec(a, i: number?): Vector3
	local o = i or 0
	return Vector3.new(a[o + 1], a[o + 2], a[o + 3])
end

local function angles(a, i: number): CFrame
	return CFrame.Angles(math.rad(a[i + 1]), math.rad(a[i + 2]), math.rad(a[i + 3]))
end

local function dress(part: BasePart, name: string, material: string, home: CFrame)
	part.Name = name
	part.Material = MATERIAL[material]
	part.Transparency = if material == "glass" then GLASS else 0
	part.Anchored, part.CanCollide, part.CanTouch, part.CastShadow = true, false, false, false
	part.CFrame = home
	part:SetAttribute("Home", home) -- its place at 0 degrees / 0 studs; an attribute survives Clone
end

local function geometry(set: string)
	if not decoded[set] then
		decoded[set] = MeshData.decode(table.clone(require(Meshes:WaitForChild(set))), Quality.yieldSlice)
	end
	return decoded[set]
end

local function meshes(t, model: Model): boolean
	local data = geometry(t.set)
	for name, p in t.parts do
		for _, g in p.groups do
			Quality.yieldSlice()
			local built = MeshBuilder.build(data, { name = name, tris = table.move(data.tris, g[2], g[3], 1, {}), rigid = true, static = true })
			if not built then
				return false
			end
			if built.mesh then -- not frozen: it would hold editable budget the customers need
				built.part:Destroy()
				built.mesh:Destroy()
				return false
			end
			dress(built.part, name, g[1], built.part.PivotOffset:Inverse())
			if t == TOOLS.vacwand and g[1] == "glass" then
				built.part.Transparency = 0.77
			end
			built.part.Parent = model
		end
	end
	return true
end

local function plain(t, model: Model)
	for _, f in t.fallback do
		local part = Instance.new("Part")
		part.Shape = (Enum.PartType :: any)[f[2]]
		part.Size = vec(f, 2)
		part.Color = Color3.fromHex(f[12])
		dress(part, f[1], f[13], CFrame.new(vec(f, 5)) * angles(f, 8))
		part.Parent = model
	end
end

local function template(id: string): Model
	while building and not templates[id] do
		task.wait()
	end
	if templates[id] then
		return templates[id]
	end
	local t = assert(TOOLS[id], "no tool model " .. id)
	building = true
	local model = Instance.new("Model")
	model.Name = id
	local ok, done = pcall(meshes, t, model)
	for _ = 1, 2 do -- mesh memory runs short for some seconds while the shop loads
		if ok and done then
			break
		end
		model:ClearAllChildren()
		building = false -- the other tools are not held up meanwhile
		task.wait(3)
		while building do
			task.wait()
		end
		if templates[id] then
			return templates[id]
		end
		building = true
		ok, done = pcall(meshes, t, model)
	end
	if not (ok and done) then
		warn("[ToolModels] no mesh for " .. id .. ", using parts", if ok then "" else done)
		model:ClearAllChildren()
		plain(t, model)
	end
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Size = Vector3.one * 0.05
	pivot.Transparency = 1
	pivot.Anchored, pivot.CanCollide, pivot.CanQuery, pivot.CanTouch = true, false, false, false
	pivot.CFrame = CFrame.identity
	pivot.Parent = model
	model.PrimaryPart = pivot
	model:SetAttribute("ToolModel", id)
	for name, p in t.parts do
		if p.kind then
			ToolModels.move(model, name, p.rest)
		end
	end
	templates[id] = model
	building = false
	return model
end

function ToolModels.build(id: string): (Model, { [string]: { BasePart } })
	local model = template(id):Clone()
	local parts = {}
	for _, part in model:GetChildren() do
		if part ~= model.PrimaryPart then
			parts[part.Name] = parts[part.Name] or {}
			table.insert(parts[part.Name], part)
		end
	end
	return model, parts
end

function ToolModels.ready(id: string): boolean
	return templates[id] ~= nil
end

-- The round stands World makes, as saucers of the same colour and size. Yields; without the mesh the plain stand stays.
function ToolModels.dish(stand: BasePart)
	local mesh = template("dish"):FindFirstChild("body")
	if not stand.Parent or not mesh or not mesh:IsA("MeshPart") then
		return
	end
	local part = mesh:Clone()
	local grow = Vector3.new(stand.Size.Y / part.Size.X, 1, stand.Size.Y / part.Size.X) -- (a cylinder lies on its side)
	part.Size *= grow
	part.PivotOffset = CFrame.new(part.PivotOffset.Position * grow)
	part.Name, part.Color, part.CanCollide = stand.Name, stand.Color, stand.CanCollide
	part:PivotTo(CFrame.new(stand.Position - Vector3.yAxis * stand.Size.X / 2))
	part.Parent = stand.Parent
	stand:Destroy()
end

-- Each well gets a single low-detail frozen mesh. Reuse the loader lock so only one editable
-- is built at a time. Failure just leaves the interactive tool in its place.
local docks: { [string]: BasePart } = {}
local function buildDock(id: string)
	local range = catalogue.docks[id]
	local data = geometry("ToolDataDock")
	local built = MeshBuilder.build(data, {
		name = "Dock", tris = table.move(data.tris, range[1], range[2], 1, {}), rigid = true, static = true,
	})
	if built and not built.mesh then
		dress(built.part, "Dock", "matte", built.part.PivotOffset:Inverse())
		docks[id] = built.part
	elseif built then
		built.part:Destroy()
		built.mesh:Destroy()
	end
end

local function loadDock(id: string)
	while building and not docks[id] do
		task.wait()
	end
	if not docks[id] then
		building = true
		local ok, why = pcall(buildDock, id)
		building = false
		if not ok then
			warn("[ToolModels] counter copy", id, why)
		end
	end
end

function ToolModels.hoseLink(): BasePart
	return if docks.hose then docks.hose:Clone() else Instance.new("Part")
end

-- Keep the same Model, pivot, lock, ray target and parts table. Its moving pieces leave the world
-- while parked and are back in place before the hand takes it. No mesh creation during a grab.
function ToolModels.park(entry, parked: boolean)
	local dock = entry.dock
	if not dock or not entry.model.PrimaryPart then
		return
	end
	local model = entry.model
	if parked then
		if not entry.stowed and entry.id ~= "suction" then
			entry.stowed = {}
			for _, p in model:GetChildren() do
				if p:IsA("BasePart") and p ~= model.PrimaryPart and p ~= dock then
					entry.stowed[p] = p.CFrame
					p.Parent = nil
				end
			end
		end
		dock:PivotTo(entry.dockCF)
		dock.Parent = model
	else
		dock.Parent = nil
		if entry.stowed then
			for p, cf in entry.stowed do
				p.CFrame = cf
				p.Parent = model
			end
			entry.stowed = nil
		end
	end
end

function ToolModels.prepareDock(entry, id: string)
	-- The jar and pump stay put. Warm their separate hand models while the station loads.
	local hand = if id == "vacwand" then id else TOOLS[id] and TOOLS[id].held
	if hand then
		template(hand)
	end
	if not catalogue.docks[id] then
		return
	end
	loadDock(id)
	if id == "vacwand" then
		loadDock("hose")
	end
	if not docks[id] or not entry.model.PrimaryPart then
		return
	end
	entry.dock = docks[id]:Clone()
	entry.dockCF = entry.restCF
	if id == "vacwand" then
		entry.dock.Size *= 0.82
		entry.dock.PivotOffset = CFrame.new(entry.dock.PivotOffset.Position * 0.82)
		entry.dockCF = entry.spot * CFrame.new(0, 0.182, 0.545)
	end
	if not entry.heldBy and not entry.returning then
		ToolModels.park(entry, true)
	end
end

function ToolModels.joints(id: string)
	local out = {}
	for name, p in TOOLS[id].parts do
		out[name] = if p.kind then p else nil
	end
	return out
end

function ToolModels.motion(joint, amount: number): CFrame
	local value = joint.range[1] + (joint.range[2] - joint.range[1]) * amount
	if joint.kind == "slide" then
		return CFrame.new(vec(joint.axis) * value)
	end
	return CFrame.new(vec(joint.at)) * CFrame.fromAxisAngle(vec(joint.axis), math.rad(value)) * CFrame.new(-vec(joint.at))
end

function ToolModels.move(model: Model, name: string, amount: number)
	local motion = (model.PrimaryPart :: BasePart).CFrame * ToolModels.motion(TOOLS[model:GetAttribute("ToolModel")].parts[name], amount)
	for _, part in model:GetChildren() do
		if part.Name == name then
			(part :: BasePart).CFrame = motion * part:GetAttribute("Home")
		end
	end
end

function ToolModels.info(id: string)
	local t = TOOLS[id]
	return {
		grip = if t.grip then CFrame.lookAlong(vec(t.grip), vec(t.grip, 3), vec(t.grip, 6)) else nil,
		rest = CFrame.new(vec(t.rest)) * angles(t.rest, 3),
		tip = vec(t.tip), icon = vec(t.icon), gap = t.gap, pose = t.pose,
		name = t.name, ladder = t.ladder, tier = t.tier, held = t.held, bench = t.bench,
	}
end

return ToolModels
