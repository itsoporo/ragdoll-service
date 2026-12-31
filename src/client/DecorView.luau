-- The visible salon only. Two build workers, frozen rigid MeshParts shared by all
-- copies of a design. The builder (client/HudBuild) reuses them for the piece in hand and the pictures in its tray.
local EncodingService = game:GetService("EncodingService")
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local MeshData = require(Shared:WaitForChild("MeshData"))
local Pets = require(Shared:WaitForChild("Pets"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Life = require(script.Parent:WaitForChild("DecorLife"))

local View = {}
local meshes = Shared:WaitForChild("meshes")
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "SalonFurniture", workspace -- outside Salon: a new shop tier clears its children
local places, live, templates = {}, {}, {}
local preview, marked, hovered = nil, nil, nil
local WORKERS = 2 -- most of a build is waiting for the engine: one waits while the other works. (More would hold more editable memory at once.)
local workers, building, decoding = 0, {}, false -- how many run; [id] = one is on it; one decodes at a time, so they share a frame's slice
local icons, kept = {}, {} -- pictures still without a model: {id, frame}; [id] = its template stays while the tray is open
local soon = {} -- designs to build when nothing on screen waits (View.prepare)
local tries = {} -- [id] = how often its model failed: often only for lack of memory while a customer was being built
local GHOST = "ghost" -- its row in `live`; no site has that key
local GOOD, BAD = Color3.fromRGB(150, 80, 255), Color3.fromRGB(236, 76, 84) -- (not teal: the salon is)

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

-- One rigid, frozen part of a design. nil = no memory for it.
local function bake(d, name, tris)
	Quality.yieldSlice()
	local b = MeshBuilder.build(d, { name = name, rigid = true, static = true, tris = tris })
	if not b then
		return nil
	elseif b.mesh then -- baking failed. Never retain editables that a customer might need.
		b.part:Destroy()
		b.mesh:Destroy()
		return nil
	end
	local part = b.part
	part.CanQuery, part.CanTouch, part.CastShadow, part.DoubleSided = false, false, false, true
	return { part = part, center = CFrame.new(b.center) }
end

-- The mesh of a design, a slice a frame. Yields.
local function decode(raw)
	while decoding do
		task.wait()
	end
	decoding = true
	local ok, d = pcall(MeshData.decode, table.clone(raw), Quality.yieldSlice, function(text)
		return EncodingService:Base64Decode(buffer.fromstring(text))
	end)
	decoding = false
	return if ok then d else error(d, 0)
end

-- A salon pet: a piece for each of its joints, with where that joint is (design/art/pets/MESHES.md).
local function buildPet(pet, pieces)
	local folder = meshes:FindFirstChild("pets")
	local source = folder and folder:FindFirstChild(pet.id)
	if not source then -- not modelled yet: a block of its size
		local size = pet.size
		local part = box(nil, "body", size, CFrame.new(), Color3.fromRGB(217, 152, 78))
		table.insert(pieces, { part = part, center = CFrame.new(0, size.Y / 2, 0), pivot = Vector3.new(0, size.Y / 2, 0) })
		return true
	end
	local raw = require(source)
	local d = decode(raw)
	local groups = {}
	for _, tri in d.tris do
		local tag = d.tags[tri[1]]
		groups[tag] = groups[tag] or {}
		table.insert(groups[tag], tri)
	end
	for tag, tris in groups do
		local piece = bake(d, tag, tris)
		if not piece then
			return false
		end
		piece.pivot = Vector3.new(table.unpack(raw.pivots[tag]))
		table.insert(pieces, piece)
	end
	return true
end

local function build(id, pieces)
	if Pets.byId[id] then
		return buildPet(Pets.byId[id], pieces)
	end
	local decor = meshes:FindFirstChild("decor")
	local source = decor and decor:FindFirstChild(id)
	if not source then
		return false
	end
	local raw = require(source)
	local d = decode(raw)
	local motion = raw.motion or Life.sway(id)
	local body, moving = {}, {}
	for _, tri in d.tris do
		local moves = motion and (if motion.cut then Life.sways(motion, d.positions, tri) else d.tags[tri[1]] == motion.piece)
		table.insert(if moves then moving else body, tri)
	end
	for i, tris in { body, moving } do
		if #tris == 0 then
			continue
		end
		local piece = bake(d, if i == 1 then "body" else motion.piece, tris)
		if not piece then
			return false
		end
		local part = piece.part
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

-- The parts of one design for somebody else to place and destroy (client/Montage, client/Pet): rows as in `build`. nil if it fails. Yields.
function View.pieces(id: string)
	local pieces = {}
	local ok, built = pcall(build, id, pieces)
	if ok and built then
		return pieces
	end
	discard(pieces)
	return nil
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
	if not row.ghost then
		Life.add(row)
	end
end

local function missing()
	local function lacks(id)
		return templates[id] == nil and not building[id]
	end
	if preview and lacks(preview.id) then
		return preview.id
	end
	for _, list in { live, icons, soon } do
		for _, row in list do
			if lacks(row.id) then
				return row.id
			end
		end
	end
	return nil
end

-- Hangs up the pictures whose model is there.
local function picture()
	for i = #icons, 1, -1 do
		local icon, pieces = icons[i], templates[icons[i].id]
		if not icon.frame.Parent then
			table.remove(icons, i) -- its page was turned
		elseif pieces then
			table.remove(icons, i)
			for _, piece in pieces do
				local part = piece.part:Clone()
				part.CFrame, part.Parent = piece.center, icon.frame
			end
		end
	end
end

local refresh
local function populate()
	while true do
		local id = missing()
		if not id then
			workers -= 1
			return
		end
		building[id] = true
		local pieces = {}
		local ok, built = pcall(build, id, pieces)
		if not ok then
			warn("[DecorView]", id, built)
		end
		building[id] = nil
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
		if (needed or kept[id]) and ok and built then
			templates[id] = pieces
		else
			discard(pieces)
			if needed or kept[id] then
				templates[id] = false -- missing or out of memory, keep the sized box
				tries[id] = (tries[id] or 0) + 1
				if tries[id] < 5 then
					task.delay(3, function()
						if templates[id] == false then
							templates[id] = nil
							refresh()
						end
					end)
				end
			end
		end
		picture()
		Quality.yieldSlice()
	end
end

local function start()
	while workers < WORKERS and missing() do
		workers += 1
		task.defer(populate)
	end
end

function refresh()
	local want = table.clone(places)
	if preview then
		if preview.hide then
			want[preview.hide] = nil
		end
		want[GHOST] = preview
	end
	for key, row in live do
		local nextRow = want[key]
		if not nextRow or row.id ~= nextRow.id or row.turn ~= nextRow.turn or row.to ~= nextRow.to then
			Life.remove(row)
			row.model:Destroy()
			live[key] = nil
		end
	end
	local used = table.clone(kept)
	for key, data in want do
		used[data.id] = true
		if not live[key] then
			local site, item = F.site(data.to or key), F.byId[data.id]
			local at = F.pose(site, data.turn)
			local model = Instance.new("Model")
			model.Name = data.id
			stand(model, site)
			local placeholder = box(model, "Box", item.size, at * CFrame.new(F.offset(item)), Color3.fromRGB(75, 169, 162))
			local row = { id = data.id, turn = data.turn, to = data.to, at = at, model = model, box = placeholder, ghost = key == GHOST }
			live[key] = row
			install(row, templates[data.id])
			model.Parent = folder
		end
		-- the piece in hand: teal where it may stand, red where it may not; the one picked out: white
		local row = live[key]
		local color = if key == GHOST then (if data.ok then GOOD else BAD) elseif key == marked or key == hovered then Color3.new(1, 1, 1) else nil
		if color and not row.glow then
			row.glow = Instance.new("Highlight")
			row.glow.Parent = row.model
		elseif not color and row.glow then
			row.glow:Destroy()
			row.glow = nil
		end
		if color then
			row.glow.FillColor, row.glow.OutlineColor, row.glow.FillTransparency = color, color, if key == GHOST then 0.65 elseif key == marked then 0.8 else 1
		end
	end
	for id, pieces in templates do
		if not used[id] then
			if pieces then discard(pieces) end
			templates[id], tries[id] = nil, nil
		end
	end
	start()
end

function View.show(layout)
	places = if layout then layout.places else {}
	refresh()
end

-- The piece in hand: {id, turn, to = key, hide = the key it was lifted from, ok = it may stand there}
function View.preview(data)
	preview = data
	refresh()
end

-- The piece that is picked out, and the one under the pointer.
function View.mark(key, hover)
	if key ~= marked or hover ~= hovered then
		marked, hovered = key, hover
		refresh()
	end
end

-- A picture of a design in `frame` (a ViewportFrame), as soon as its model is built. Their models are kept until View.unpictured().
-- Returns turn(angle), which goes round it.
function View.picture(frame: ViewportFrame, id: string)
	local item = F.find(id)
	local camera = Instance.new("Camera")
	local middle, far = F.offset(item), item.size.Magnitude / 2 / math.sin(math.rad(15)) * (if Pets.byId[id] then 0.8 else 1) -- (pets are thin)
	local eye = Vector3.new(0.45, if item.mount == "ceiling" then -0.2 else 0.35, -1).Unit * far
	local function turn(angle: number)
		camera.CFrame = CFrame.lookAt(middle + CFrame.Angles(0, angle, 0) * eye, middle)
	end
	turn(0)
	camera.FieldOfView = 30
	camera.Parent, frame.CurrentCamera = frame, camera
	kept[id] = true
	table.insert(icons, { id = id, frame = frame })
	picture()
	start()
	return turn
end

-- Builds the models of `items` ({id}) ahead of their pictures, after everything that is on screen. Kept like those of pictures.
function View.prepare(items)
	soon = items
	for _, item in items do
		kept[item.id] = true
	end
	start()
end

-- Lets the models of all pictures go, but for one design's.
function View.unpictured(but: string?)
	table.clear(icons)
	table.clear(kept)
	soon = {}
	if but then
		kept[but] = true
	end
	refresh()
end

-- A tap: the piece answers, if it has anything to say.
function View.poke(key)
	if live[key] then
		Life.poke(live[key])
	end
end

-- The same for the first piece along a line of sight.
function View.pokeAt(from: Vector3, dir: Vector3)
	View.poke(F.pick({ places = places }, from, dir))
end

local elapsed = 0
function View.update(dt)
	elapsed += dt
	if elapsed < (if Quality.tier == "low" then 1/12 else 1/24) then return end
	local step, t = elapsed, os.clock()
	elapsed = 0
	Life.update(step)
	for _, row in live do
		local part, piece = row.moving, row.piece
		if not part then continue end
		local rests, ahead, shake = Life.stir(row, step)
		if rests then continue end
		local motion = piece.motion
		local phase = if GuiService.ReducedMotionEnabled then 0 else (t + ahead) * motion.speed
		local wave = math.sin(phase) * (motion.amplitude or 0)
		if motion.slide then
			part.CFrame = row.at * CFrame.new(piece.axis * wave) * piece.center
		else
			local angle = if motion.kind == "spin" then phase else wave + shake
			part.CFrame = row.at * piece.pivot * CFrame.fromAxisAngle(piece.axis, angle) * piece.tail
		end
		if motion.kind == "flicker" then
			local light = 0.9 + 0.07 * math.sin(phase) + 0.03 * math.sin(2.7 * phase)
			part.Color = Color3.new(light, light, light)
		end
	end
end

return View
