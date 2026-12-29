-- ToolModels: the modelled tools of the upgrade ladders (sweep, cut, skin; client only). Data and its contract: the header of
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
local TOOLS = require(Meshes:WaitForChild("ToolData")).tools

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

local function meshes(t, model: Model): boolean
	local data = decoded[t.set]
	if not data then
		data = MeshData.decode(table.clone(require(Meshes:WaitForChild(t.set))), Quality.yieldSlice)
		decoded[t.set] = data
	end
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
