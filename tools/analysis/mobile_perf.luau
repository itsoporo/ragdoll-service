-- Run with mobile_perf.py. No frame waits, renderer, network, datastore or editable allocation.
-- Measure the work of the current implementation. Never use CLI timings as device thresholds.
local function log(fmt, ...)
	emit(string.format(fmt, ...))
end

local function sample(n, f)
	local times = {}
	for i = 1, n do
		local start = os.clock()
		f()
		times[i] = (os.clock() - start) * 1000
	end
	table.sort(times)
	return times[math.ceil(n / 2)], times[math.ceil(n * 0.95)]
end

local function heap()
	collectgarbage("collect")
	collectgarbage("collect")
	return gcinfo()
end

local MD = load("shared/MeshData")
local function mesh(name)
	return MD.decode(load("shared/meshes/" .. name))
end

local paths = {}
for key, source in SOURCES do
	if key:find("/meshes/") and source:find("format%s*=") then
		table.insert(paths, key)
	end
end
table.sort(paths)
local vertices, faces, bytes, records = 0, 0, 0, 0
for _, key in paths do
	local raw = load(key)
	local name = key:sub(#"shared/meshes/" + 1)
	vertices += raw.n
	faces += raw.t
	bytes += 22 * raw.n + 6 * raw.t
	local jewelry = name:find("/") ~= nil
	-- A fresh cache key per trial. Retain just one decode across collection for the heap delta.
	local ms = sample(if jewelry then 1 else 7, function() MD.decode(table.clone(raw)) end)
	local k = table.clone(raw)
	local before = heap()
	local d = MD.decode(k)
	local kib = heap() - before
	assert(MD.decode(k) == d)
	local seen = {}
	for _, s in d.skin do
		if not seen[s] then
			records += 1
			seen[s] = true
		end
	end
	if not jewelry then
		log("%s %d vertices %d tris %d bones, %.3f ms, %.0f KiB", name, raw.n, raw.t, #d.bones, ms, kib)
	end
end
log("%d sets, %d vertices, %d tris, %d packed bytes, %d distinct skin records", #paths, vertices, faces, bytes, records)

local head, Orders, State = mesh("HeadData"), load("shared/Orders"), load("shared/CustomerState")
local order = Orders.generate(RandomShim.new(1), {}, true)
local state = State.new(head, order, 328)
local snap = State.snapshot(state)
log("State.new %.3f ms", sample(101, function() State.new(head, order, 328) end))
log("State.snapshot %.3f ms", sample(101, function() State.snapshot(state) end))
log("State.restore %.3f ms", sample(101, function() State.restore(head, snap) end))
log("Orders.score %.3f ms", sample(101, function() Orders.score(state, order, 0) end))
do
	local many, before = {}, heap()
	for i = 1, 64 do
		many[i] = State.new(head, order, i)
	end
	log("State.new retained %.1f KiB per chair", (heap() - before) / #many)
end

local Street = load("shared/Street")
log("Tier 1 street %d parts + 2 doors, %d pictures, parts list %.3f ms", #Street.parts(1), #Street.art(1, {}), sample(15, function() Street.parts(1) end))

local BP, Chairs, Capes, Cloth = load("shared/BodyPose"), load("shared/Chairs"), load("shared/Capes"), load("shared/Cloth")
local body = mesh("BodyData")
local shaped = BP.shape(body, body.bones, "classic", "regular")
local net = Cloth.rig(BP.shape(mesh("CapeData"), body.bones, "classic", "regular", Capes.BY_ID.towel.shape)).net
log("Towel %d nodes %d points %d threads", #net.nodes, #net.points, #net.threads)
for _, expr in { "idle", "annoyed" } do
	local rig = BP.new(shaped.bones, Chairs.get("stool"), 3, "classic", "regular")
	rig.wrap = Cloth.WRAP
	local cloth = Cloth.new(net)
	local bodies, cloths, awake = {}, {}, 0
	for i = 1, 300 do
		local t = os.clock()
		rig:step(1 / 30, CF.identity, expr, nil, 0)
		local posed = os.clock()
		cloth:step(1 / 30, rig, CF.identity)
		local dressed = os.clock()
		bodies[i], cloths[i] = (posed - t) * 1000, (dressed - posed) * 1000
		if cloth.awake >= 0 then awake += 1 end
	end
	table.sort(bodies)
	table.sort(cloths)
	log("%s body p50/p95 %.3f/%.3f ms, cloth %.3f/%.3f ms, awake %d/300", expr, bodies[150], bodies[285], cloths[150], cloths[285], awake)
end

-- Only count mesh writes. The real API and image upload costs must be measured in a client.
local grid, batches, entries = grids[2], 0, 0
local function nop() end
local function newMesh()
	return {
		BatchAdd = function(em, kind, list)
			if kind == "Face" then em.tris = #list elseif kind == "Vertex" then em.num = #list end
			local ids = table.create(#list)
			for i = 1, #list do ids[i] = i end
			return ids
		end,
		BatchSetFaceAttributes = nop,
		BatchSetValues = function(_, ids)
			batches += 1
			entries += #ids
		end,
		Destroy = nop,
	}
end
local Config = load("shared/Config")
local eye = Config.CHAIRS[1] * Config.EYE
local fakes = {
	ReplicatedStorage = { Shared = find("shared"), WaitForChild = function() return find("shared") end },
	CameraRig = { eyeCFrame = function() return eye end, turning = function() return false end, chair = function() return 1 end },
	GuiService = { ReducedMotionEnabled = false },
	AssetService = {
		CreateEditableMesh = newMesh,
		CreateMeshPartAsync = function() return { Destroy = nop } end,
		CreateEditableImage = function() return { WritePixelsBuffer = nop, Destroy = nop } end,
	},
	Quality = { tier = "high", get = function() return grid end, yieldSlice = nop },
	MeshBuilder = {
		compact = function(em) return em end, freeze = function(content) return content end,
		build = function(d, opts)
			if opts.rigid then return nil end
			local bones = {}
			for _, b in d.bones do bones[b.name] = {} end
			return { part = {}, bones = bones, pivot = nop }
		end,
	},
}
local function module(name)
	local fn = assert(loadstring(modules[name], "=" .. name))
	setfenv(fn, setmetatable({
		game = { GetService = function(_, s) return fakes[s] end },
		script = { Parent = { WaitForChild = function(_, s) return fakes[s] end } },
		require = function(m) return if getmetatable(m) == Node then requireShim(m) else m end,
		Content = { fromObject = function(m) return m end },
		Instance = { new = function() return { Destroy = nop } end },
		workspace = { CurrentCamera = { CFrame = eye, ViewportSize = V2.new(1600, 900), FieldOfView = 70 } },
		Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, item) return item end }) end }),
	}, { __index = makeEnv(root) }))
	return fn()
end

local Room = module("Room")
Room.start({ Shop = { FireClient = nop } })
for _, n in { 1, 16, 64 } do
	local rooms, players = {}, {}
	for i = 1, n do
		local s, p = Room.new(), { UserId = i, DisplayName = "P" }
		Room.join(s, p)
		Room.look(p, s)
		rooms[i], players[i] = s, p
	end
	local elapsed = sample(13, function()
		local count = 0
		for i = 1, 50000 do count += #Room.viewers(rooms[i % n + 1]) end
		assert(count == 50000)
	end)
	log("%d solo salons, 50k audience lookups %.3f ms", n, elapsed)
	for _, p in players do Room.leave(p) end
end

local Variety = module("Variety")
fakes.Variety = Variety
local Skin, Hair = module("Skin"), module("Hair")
local tilly
log("Morph %.3f ms", sample(7, function() tilly = Variety.morph(head, 328, order.look, order.name) end))
log("Skin %.3f ms", sample(7, function() assert(Skin.new(tilly, state, order.look, RandomShim.new(1))):destroy() end))
for i, g in grids do
	grid = g
	local hair
	local build = sample(5, function() hair = assert(Hair.new(tilly, state, order.look, RandomShim.new(1))) end)
	local samples = 0
	for _, strand in hair.strands do
		if strand.len > 0.67 then samples += 2 * hair.S end
	end
	local idle = sample(151, function() hair:update(1 / 30, CF.identity) end)
	local origin = V3.new(0, 3, -5)
	local hit = sample(151, function() hair:hit(origin, V3.zAxis) end)
	local cells = { 1, 2, 3, 4, 5, 6, 7, 8 }
	batches, entries = 0, 0
	local redraw = sample(51, function() hair:refresh(cells) end)
	log("Hair %s %d vertices %d tris %d strands %d samples, build %.3f idle %.4f hit %.3f refresh8 %.3f ms, %d batches %d entries",
		({ "high", "mid", "low", "high, other chairs" })[i], hair.mesh.num, hair.mesh.tris, #hair.strands, samples, build, idle, hit, redraw, batches / 51, entries / 51)
	-- 3 s with the clippers out and nothing cut: what the glow writes
	fakes.Quality.tier = ({ "high", "mid", "low", "high" })[i]
	hair:setGuide(table.create(hair.n, 0.2))
	batches, entries = 0, 0
	local begun, last = os.clock(), 0
	while os.clock() - begun < 3 do
		if os.clock() - last >= 1 / 60 then
			last = os.clock()
			hair:update(1 / 60, CF.identity)
		end
	end
	log("  glow: %.1f writes a second, %d colours a second", batches / 3, entries / 3)
end

local SoftBody = module("SoftBody")
local ids, dom, skull = {}, {}, nil
for i, b in tilly.bones do if b.name == "Head" then skull = i end end
for _, t in tilly.tris do
	if SoftBody.TAGS[tilly.tags[t[1]]] and SoftBody.TAGS[tilly.tags[t[2]]] and SoftBody.TAGS[tilly.tags[t[3]]] then
		for _, v in t do ids[v] = v end
	end
end
for v, s in tilly.skin do
	local best = -1
	for k, id in s.ids do
		if s.weights[k] > best then best, dom[v] = s.weights[k], id end
	end
end
for _, coarse in { true, false } do
	local shell = { decoded = tilly, vertexId = ids, normalId = ids }
	local soft = SoftBody.new(shell, {}, dom, assert(skull), function() return CF.identity end, coarse)
	log("Jelly %s %d nodes, %d blended slots, %d attribute entries per active write", if coarse then "coarse" else "fine", soft.core.n, #soft.bend, #soft.pIds + #soft.nIds)
end

local Hands = module("Hands")
local l, r = Hands.new(true), Hands.new(false)
Hands.setTarget(l, eye * CF.new(-1, 0, -2), eye.Position)
Hands.setTarget(r, eye * CF.new(1, 0, -2), eye.Position)
local p50, p95 = sample(301, function()
	Hands.step(l, 1 / 30, true)
	Hands.step(r, 1 / 30, true)
end)
log("Pair %d bones %d links, p50/p95 %.3f/%.3f ms", #l.rig.bones + #r.rig.bones, #l.links + #r.links, p50, p95)
