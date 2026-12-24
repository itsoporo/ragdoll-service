-- ClipperModel: the modelled clippers and their five snap-on guards (Shared.meshes.ClipperData, made by
-- tools/blender/build_clippers.py; design/png/14..17). ToolDefs waits for load() and fills the clippers from here; if a piece
-- cannot be made it builds them from Parts instead. `cutter` and `switch` are pieces of their own: they move (ToolDefs' joints).
-- One frozen MeshPart per piece (no editable budget), cloned for every pair of clippers. The colour is the part's own and the
-- vertices only shade it, so tool skins, the locked grey and the light treat these like the Parts they replace.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshData = require(Shared:WaitForChild("MeshData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local ClipperModel = {}

local BASE = { "shell", "trim", "rubber", "steel", "light", "cutter", "switch" }
local RESTING = 2 -- the guard on clippers nobody has picked a guard for yet
local templates: { [string]: BasePart }? = nil
local state = "none" -- | "loading" | "done"

local function build(): boolean
	local data = require(Shared:WaitForChild("meshes"):WaitForChild("ClipperData")) :: any
	local decoded = MeshData.decode(table.clone(data), Quality.yieldSlice) -- a copy as the cache key, so the arrays can be collected
	local tris = {}
	for _, t in decoded.tris do
		local name = decoded.tags[t[1]]
		tris[name] = tris[name] or {}
		table.insert(tris[name], t)
	end
	local made = {}
	for name, piece in data.pieces do
		Quality.yieldSlice()
		local built = MeshBuilder.build(decoded, { name = name, tris = tris[name], rigid = true, static = true })
		if not built or built.mesh then -- one that would not freeze holds editable budget the customers need
			if built then
				built.part:Destroy()
				built.mesh:Destroy()
			end
			for _, part in made do
				part:Destroy()
			end
			warn("[ClipperModel] no mesh for " .. name .. ", keeping the parts")
			return false
		end
		local part = built.part
		part.Color, part.Material = Color3.fromHex(piece.color), Enum.Material[piece.material]
		part.CastShadow = piece.shadow == true
		part.CanTouch = false
		made[name] = part
	end
	templates = made
	return true
end

-- Yields until the pieces are there, or have turned out not to be possible. Every bench asks at once, one of them does the work.
function ClipperModel.load()
	if state == "none" then
		state = "loading"
		local ok, why = pcall(build)
		if not ok then
			warn("[ClipperModel]", why)
		end
		state = "done"
	end
	while state ~= "done" do
		task.wait()
	end
end

function ClipperModel.ready(): boolean
	return state == "done"
end

-- false = the meshes failed: build them from Parts
function ClipperModel.modelled(): boolean
	return templates ~= nil
end

local function put(model: Model, name: string, cf: CFrame): BasePart
	local part = (templates :: any)[name]:Clone()
	part:PivotTo(cf)
	part.Parent = model
	return part
end

-- Snaps guard #i (Config.GUARDS index) on; cf = the tool's pivot.
function ClipperModel.setGuard(model: Model, parts, i: number, cf: CFrame)
	if parts.guard then
		parts.guard:Destroy()
	end
	parts.guard, parts.guardIndex = put(model, "guard" .. i, cf), i
	parts.guard.CanQuery = false
end

-- Puts the clippers into a model, pivot at cf; returns the parts table ToolDefs keeps (light, guard, guardIndex, meshed).
function ClipperModel.fill(model: Model, cf: CFrame)
	local parts: any = { meshed = true }
	for _, name in BASE do
		parts[name] = put(model, name, cf)
	end
	ClipperModel.setGuard(model, parts, RESTING, cf)
	return parts
end

return ClipperModel
