-- One frozen template per chair, in seat space. The stand stays put when the
-- customer turns. Keep the part-built version until the *whole* chair is ready.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Chairs = require(Shared:WaitForChild("Chairs"))
local Config = require(Shared:WaitForChild("Config"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local Seat = {}
local cache, waiting = {}, {}

local function load(id, parts)
	local data = MeshData.decode(table.clone(require(Shared.meshes:WaitForChild("Chair_" .. id))), Quality.yieldSlice)
	local groups = {}
	for _, tri in data.tris do
		local name = data.tags[tri[1]]
		groups[name] = groups[name] or {}
		table.insert(groups[name], tri)
	end
	for name, tris in groups do
		Quality.yieldSlice()
		local b = MeshBuilder.build(data, { name = "Chair", rigid = true, static = true, tris = tris })
		if not b or b.mesh then
			if b then
				b.mesh:Destroy()
				b.part:Destroy()
			end
			return false
		end
		b.part.CanQuery, b.part.CanTouch = false, false
		b.part.CastShadow = name == "Swivel"
		parts[name] = b.part
	end
	return true
end

local function show(parts, stand, swivel, frame)
	if not swivel.Parent then
		return -- renovation or salon change during the build
	end
	for name, template in parts do
		local target = if name == "Swivel" then swivel else stand
		local at = if target.PrimaryPart then target:GetPivot() else frame
		local part = template:Clone()
		part:PivotTo(at)
		target:ClearAllChildren()
		part.Parent = target
		target.PrimaryPart = part
	end
end

local function warm(id)
	local parts = {}
	local ok, ready = pcall(load, id, parts)
	local queue = waiting[id]
	waiting[id] = nil
	if not ok or not ready then
		for _, part in parts do
			part:Destroy()
		end
		warn("[Seat] keeping the parts for", id, ready)
		return
	end
	cache[id] = parts
	for _, request in queue do
		show(parts, request[1], request[2], request[3])
	end
end

function Seat.at(m: Model, id: string, frame: CFrame)
	id = if Chairs.BY_ID[id] then id else Chairs.DEFAULT
	for _, name in { "Stand", "Swivel" } do
		local old = m:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local stand, swivel = Kit.model(m, "Stand"), Kit.model(m, "Swivel")
	if cache[id] then
		show(cache[id], stand, swivel, frame)
		return
	end
	for _, p in Chairs.get(id).parts do
		local parent = if p.spin then swivel else stand
		local cf, material = frame * p.cf, (Enum.Material :: any)[p.material]
		local props = if p.shine then { Reflectance = p.shine } else nil
		local part
		if p.shape == "cyl" then
			part = Kit.cyl(parent, "Chair", p.size.X, p.size.Y, cf, p.color, material, props)
		elseif p.shape == "ball" then
			part = Kit.ball(parent, "Chair", p.size, cf, p.color, material, props)
		else
			part = Kit.box(parent, "Chair", p.size, cf, p.color, material, props)
		end
		if p.spin and not swivel.PrimaryPart then
			-- spinSwivels caches the original pivot. Both versions must pivot
			-- exactly at the seat even if it has turned while load was yielding.
			part.PivotOffset = part.CFrame:ToObjectSpace(frame)
			swivel.PrimaryPart = part
		end
	end
	local start = waiting[id] == nil
	waiting[id] = waiting[id] or {}
	table.insert(waiting[id], { stand, swivel, frame })
	if start then
		task.spawn(function() warm(id) end)
	end
end

function Seat.build(m: Model, id: string, i: number)
	Seat.at(m, id, Config.CHAIRS[i])
end

return Seat
