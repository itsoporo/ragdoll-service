-- The visible salon only. One build worker, frozen rigid MeshParts shared by all
-- copies of a design. The editor reuses them for its local placement preview.
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local View = {}
local meshes = Shared:WaitForChild("meshes")
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "SalonFurniture", workspace -- outside Salon: a new shop tier clears its children
local places, live, templates = {}, {}, {}
local preview, worker = nil, false

-- Offsets from the handoff origin to the centre of the swept box.
local function offset(item)
	local size = item.size
	if item.mount == "wall" then
		return Vector3.new(0, 0, -size.Z / 2)
	end
	return Vector3.new(0, if item.mount == "ceiling" then -size.Y / 2 else size.Y / 2, 0)
end

local function box(model, name, size, cf, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = model
	return p
end

local function stand(model, site)
	local at = site.at
	local walnut = Color3.fromRGB(100, 67, 57)
	if site.mount == "counter" then
		box(model, "Counter", Vector3.new(2.22, 2.58, 2.22), at * CFrame.new(0, -1.51, 0), walnut).Material = Enum.Material.Wood
		box(model, "Inlay", Vector3.new(2.32, 0.07, 2.32), at * CFrame.new(0, -0.19, 0), Color3.fromRGB(219, 162, 76))
		box(model, "Top", Vector3.new(2.44, 0.16, 2.44), at * CFrame.new(0, -0.08, 0), Color3.fromRGB(236, 219, 189))
	elseif site.mount == "wall" then
		box(model, "Bracket", Vector3.new(0.6, 0.6, 0.5), at * CFrame.new(0, 0, 0.25), walnut)
	elseif site.mount == "ceiling" then
		box(model, "Rosette", Vector3.new(0.6, 0.2, 0.6), at * CFrame.new(0, 0.1, 0), walnut)
	end
end

local function build(id, pieces)
	local decor = meshes:FindFirstChild("decor")
	local source = decor and decor:FindFirstChild(id)
	if not source then
		return false
	end
	local raw = require(source)
	local d = MeshData.decode(table.clone(raw), Quality.yieldSlice)
	local motion = raw.motion
	local body, moving = {}, {}
	for _, tri in d.tris do
		table.insert(if motion and d.tags[tri[1]] == motion.piece then moving else body, tri)
	end
	for i, tris in { body, moving } do
		if #tris == 0 then
			continue
		end
		Quality.yieldSlice()
		local b = MeshBuilder.build(d, { name = if i == 1 then "body" else motion.piece, rigid = true, static = true, tris = tris })
		if not b then
			return false
		elseif b.mesh then -- baking failed. Never retain editables that a customer might need.
			b.part:Destroy()
			b.mesh:Destroy()
			return false
		end
		local part = b.part
		part.CanQuery, part.CanTouch, part.CastShadow, part.DoubleSided = false, false, false, true
		local piece = { part = part, center = CFrame.new(b.center) }
		table.insert(pieces, piece)
		if i == 2 then
			piece.motion = motion
			piece.axis = Vector3.new(table.unpack(motion.axis)).Unit
			piece.pivot = CFrame.new(table.unpack(motion.pivot))
			piece.tail = piece.pivot:Inverse() * piece.center
			if motion.kind == "flicker" or motion.kind == "screen" then
				part.Material = Enum.Material.Neon
			end
		end
	end
	return #pieces > 0
end

local function discard(pieces)
	for _, piece in pieces do
		piece.part:Destroy()
	end
end

local function install(row, pieces)
	if not pieces or not row.box then
		return
	end
	for _, piece in pieces do
		local part = piece.part:Clone()
		part.CFrame, part.Parent = row.at * piece.center, row.model
		if piece.motion then
			row.moving, row.piece = part, piece
		end
	end
	row.box:Destroy()
	row.box = nil
end

local function missing()
	if preview and templates[preview.id] == nil then
		return preview.id
	end
	for _, row in live do
		if templates[row.id] == nil then
			return row.id
		end
	end
	return nil
end

local function populate()
	while true do
		local id = missing()
		if not id then
			worker = false
			return
		end
		local pieces = {}
		local ok, built = pcall(build, id, pieces)
		if not ok then
			warn("[DecorView]", id, built)
		end
		-- The client could have changed salons (or cancelled its preview) during any bake.
		local needed = false
		for _, row in live do
			if row.id == id then
				needed = true
				if ok and built then
					install(row, pieces)
				end
			end
		end
		if needed and ok and built then
			templates[id] = pieces
		else
			discard(pieces)
			if needed then
				templates[id] = false -- missing or out of memory, keep the sized box
			end
		end
		task.wait()
	end
end

local function refresh()
	local want = table.clone(places)
	if preview then
		if preview.hide then
			want[preview.hide] = nil
		end
		want[preview.to] = preview
	end
	for key, row in live do
		local nextRow = want[key]
		if not nextRow or row.id ~= nextRow.id or row.turn ~= nextRow.turn then
			row.model:Destroy()
			live[key] = nil
		end
	end
	local used = {}
	for key, data in want do
		used[data.id] = true
		if not live[key] then
			local site, item = F.bySpot[key], F.byId[data.id]
			local at = F.pose(site, data.turn)
			local model = Instance.new("Model")
			model.Name = data.id
			stand(model, site)
			local placeholder = box(model, "Box", item.size, at * CFrame.new(offset(item)), Color3.fromRGB(75, 169, 162))
			local row = { id = data.id, turn = data.turn, at = at, model = model, box = placeholder }
			live[key] = row
			install(row, templates[data.id])
			model.Parent = folder
		end
	end
	for id, pieces in templates do
		if not used[id] then
			if pieces then discard(pieces) end
			templates[id] = nil
		end
	end
	if not worker and missing() then
		worker = true
		task.defer(populate)
	end
end

function View.show(layout)
	places = if layout then layout.places else {}
	refresh()
end

function View.preview(data)
	preview = data
	refresh()
end

-- Camera sits in front of the mounting plane even when the player rotates the item.
-- Give the ceiling an underside view, and look down over the benches at floor pieces.
function View.camera(root)
	if not preview then return end
	local site, item = F.bySpot[preview.to], F.byId[preview.id]
	local center = (site.at * CFrame.new(offset(item))).Position
	local s = item.size
	local radius = s.Magnitude / 2
	local lift = if site.mount == "ceiling" then -1.25 elseif site.mount == "wall" then 0 else 0.55
	local dir = site.at:VectorToWorldSpace(Vector3.new(0.14, lift, -1).Unit)
	local camera = workspace.CurrentCamera
	local dist = math.max(3.6, radius * 2.15)
	-- Frame the swept bounding sphere in the opening between the two paper bars.
	-- The interactive region starts below the top bar, so its centre can be lower
	-- than the optical centre of a phone's camera.
	local h = math.max(1, camera.ViewportSize.Y)
	local safe = root.AbsoluteSize.Y
	local centre = GuiService:GetGuiInset().Y + root.AbsolutePosition.Y + safe * 0.5
	local fraction = math.clamp(0.48 * safe / h, 0.34, 0.48)
	local slope = math.clamp(radius / math.sqrt(dist * dist - radius * radius) / fraction, 0.25, 1.42)
	local tilt = math.atan((2 * centre / h - 1) * slope)
	camera.CFrame = CFrame.lookAt(center + dir * dist, center) * CFrame.Angles(tilt, 0, 0)
	camera.FieldOfView = math.deg(2 * math.atan(slope))
end

local elapsed = 0
function View.update(dt)
	elapsed += dt
	if elapsed < (if Quality.tier == "low" then 1/12 else 1/24) then return end
	elapsed = 0
	local t = os.clock()
	for _, row in live do
		local part, piece = row.moving, row.piece
		if not part then continue end
		local motion = piece.motion
		local phase = if GuiService.ReducedMotionEnabled then 0 else t * motion.speed
		local wave = math.sin(phase) * (motion.amplitude or 0)
		if motion.slide then
			part.CFrame = row.at * CFrame.new(piece.axis * wave) * piece.center
		else
			local angle = if motion.kind == "spin" then phase else wave
			part.CFrame = row.at * piece.pivot * CFrame.fromAxisAngle(piece.axis, angle) * piece.tail
		end
		if motion.kind == "flicker" then
			local light = 0.9 + 0.07 * math.sin(phase) + 0.03 * math.sin(2.7 * phase)
			part.Color = Color3.new(light, light, light)
		end
	end
end

return View
