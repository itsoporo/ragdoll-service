-- The nose strip, the raised dots, whiteheads and the gauze patch, by the game's own State, NoseStrip, Pores, Skin, CustomerView (its
-- attached bits) and CameraRig on a real head, for render_strip.py: it puts faces_dump.luau in front of this and sets WHO and SHOTS.
local clock = 0
local function thing(class) -- an Instance that remembers what it is told
	local p = { ClassName = class, Transparency = 0 }
	function p.Emit() end
	function p.Destroy() end
	return p
end
local camera = { ViewportSize = { X = 1920, Y = 1080 } }
env.workspace = { CurrentCamera = camera }
services.Workspace.CurrentCamera = camera
env.Instance = { new = thing }
env.os = { clock = function() return clock end }
env.math = setmetatable({ noise = function() return 0 end }, { __index = math })
env.task = { spawn = function(f, ...) f(...) end, delay = function() end, wait = function() end }
env.NumberRange, env.ColorSequence = { new = function() end }, { new = function() end }
env.NumberSequence, env.NumberSequenceKeypoint = { new = function() end }, { new = function() end }
services.RunService = {}
services.Workspace.BulkMoveTo = function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end
local atlas = buffer.create(512 * 512 * 4)
services.AssetService.CreateEditableImage = function()
	return { Destroy = function() end, WritePixelsBuffer = function(_, at, size, data)
		for y = 0, size.Y - 1 do
			buffer.copy(atlas, ((at.Y + y) * 512 + at.X) * 4, data, y * size.X * 4, size.X * 4)
		end
	end }
end
loaded["client/Quality"] = { tier = "high", yieldSlice = function() end, isFocus = function() return true end,
	get = function(k) return if k == "plugs" then 56 elseif k == "beads" then 42 else { 112, 22, 7 } end }
loaded["client/Sfx"] = { play = function() end }
loaded["shared/Net"] = { get = function() return { Op = { Parent = {} } } end }
for _, name in { "Body", "Voice", "Shed", "Brows", "SoftBody", "Lumps", "PlugsWear" } do -- the rest of CustomerView is not asked for anything
	loaded["client/" .. name] = {}
end
local Config = requireShim(find("shared/Config"))
local real = loaded["client/MeshBuilder"] or requireShim(find("client/MeshBuilder"))
local stripMesh
real.build = function(d) -- the renderer skins it itself
	if d.bones[1] and d.bones[1].name == "Col1" then
		stripMesh = d
		local bones = {}
		for _, b in d.bones do
			bones[b.name] = thing("Bone")
		end
		return { part = thing("MeshPart"), bones = bones, pivot = function() end }
	end
	return nil
end
local NoseStrip, Pores, CameraRig, CustomerView = requireShim(find("client/NoseStrip")), requireShim(find("client/Pores")), requireShim(find("client/CameraRig")), requireShim(find("client/CustomerView"))

local c = C3.fromRGB
local look = { skin = c(table.unpack(WHO.skin)), hair = c(table.unpack(WHO.hair)), eyes = c(60, 120, 200), shirt = c(90, 200, 255), scale = V3.one }
local order = { name = WHO.name, look = look, services = { { kind = "pores" }, { kind = "pimples" } } }
local state = State.new(head, order, WHO.seed)
local d = Variety.morph(head, WHO.seed, look, WHO.name)
local skin = Skin.new(d, state, look, RandomShim.new(WHO.seed))
Variety.paint(skin, d, state, look)
skin:_dirty(0, 0, 511, 511)
local g = Pores.graft(d, state.poreAt)
local seat = Config.CHAIRS[1]
local view = setmetatable({ state = state, order = order, skin = skin, decoded = d, dom = table.create(#d.positions, 1), pts = {}, t = 0, chair = 1, iHead = 1, model = {},
	toothC = {}, toothFront = {}, toothBone = {}, squeeze = {}, squeezeT = {}, suckP = {}, suckPT = {}, suckAnim = {}, popAnim = {}, gemBits = {}, moveParts = {}, moveCFs = {} }, CustomerView)
function view._world() return seat end
function view._invOf() return seat:Inverse() end
function view:_pt(p) return seat:PointToObjectSpace(p) end
view:_initBits()
local bits = { view.spinach }
view.spinach.Transparency = 1
for _, b in view.pimpleBits do
	table.insert(bits, b.bump) table.insert(bits, b.tip)
end
for _, b in view.blackBits do
	table.insert(bits, b)
end
for _, b in view.gauze do
	table.insert(bits, b[1])
end
local pores = Pores.new(view, g)
view.pores, skin.pores = pores, pores

local function out(cf)
	return string.format("%.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f", cf.X, cf.Y, cf.Z, cf.RightVector.X, cf.RightVector.Y, cf.RightVector.Z, cf.UpVector.X, cf.UpVector.Y, cf.UpVector.Z)
end
local place = table.create(#g.positions)
for i, p in g.positions do
	place[i] = seat * p
end
local shell = {}
for _, t in d.tris do
	if d.tags[t[1]] ~= "torso" then
		table.insert(shell, t)
	end
end
print("mesh", #d.positions)
print(vec(place)) print(vec(g.normals)) print(vec(g.uvs)) print(faces(shell)) print(faces(g.poreTris))
print("sausage")
print("0 0 0 0 1 0 1 0 0") print("0 0 1 0 0 1 0 0 1") print("0 1 2")
local function drawStrip()
	local s, m = view.strip, stripMesh
	local P, N, K = {}, {}, {}
	for v, p in m.positions do
		local i = m.skin[v].ids[1]
		local cf = seat * s.at[i]
		P[v], N[v] = cf * (p - m.bones[i].position), cf * m.normals[v] - cf * V3.zero
		local col, tint = m.colors[v], s.built.part.Color
		K[v] = C3.new(col.R * tint.R, col.G * tint.G, col.B * tint.B)
	end
	print("strip", #m.tris, #m.positions)
	print(vec(P)) print(vec(N)) print(vec(K)) print(faces(m.tris))
end
local function shot(name)
	local eye = camera.CFrame
	local gaping = 0
	for _ in pores.gape do
		gaping += 1
	end
	print("shot", name, out(eye), camera.FieldOfView, string.format("%.2f", view.t), if view.strip then view.strip.count else 0)
	for _, p in bits do
		if p.Transparency < 1 and p.CFrame then
			print("part", p.Shape, string.format("%.4f %.4f %.4f", p.Size.X, p.Size.Y, p.Size.Z), out(p.CFrame), string.format("%.3f %.3f %.3f %.3f", p.Color.R, p.Color.G, p.Color.B, p.Transparency), 0)
		end
	end
	if view.strip then
		drawStrip()
	end
	print("end")
	print((string.gsub(buffer.tostring(atlas), "(.)(.)(.).", function(r, gr, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(gr), string.byte(b))
	end)))
end

local function apply(op) -- what CustomerView:apply does with it, without the voice and the faces
	local was = table.clone(state.pores)
	if not State.apply(state, op) then
		return
	end
	if op.t == "strip" then
		view.strip = NoseStrip.new(view)
	elseif op.t == "tug" then
		local cells = {}
		for i, n in was do
			if n ~= state.pores[i] then
				table.insert(cells, i)
			end
		end
		pores:pull(cells, true)
		if not state.strip then
			view.strip:off()
		end
	elseif op.t == "pop" then
		view.popAnim[op.i] = view.t
		skin:calm(op.i)
	end
end
local nextShot, started = 1, {}
while SHOTS[nextShot] and view.t < 60 do
	clock += 1 / 60
	view.t += 1 / 60
	local want = SHOTS[nextShot]
	if not started[nextShot] then
		started[nextShot] = view.t
	end
	for _, op in want.ops(view.t - started[nextShot]) do
		apply(op)
	end
	local spot = d.positions[state.pimples[1].v]
	local point, amount = pores:closeUp(seat * pores.center)
	CameraRig.setZoom(if want.wide then seat * (spot * 0.6 + pores.center * 0.4) else point or seat * pores.center, if want.wide then 0.9 else if view.strip and view.strip.offAt then amount else math.max(amount or 0, 1.2), nil)
	CameraRig.update(1 / 60)
	pores:update(1 / 60)
	view:_bits(1 / 60)
	if view.strip then
		view.strip:update(1 / 60)
		if view.strip.gone then
			view.strip = nil
		end
	end
	skin:update(1 / 60)
	if view.t - started[nextShot] >= want.after then
		shot(want.name)
		nextShot += 1
	end
end
print("stats", #state.poreAt .. " dots", stripMesh and #stripMesh.tris .. " triangles, " .. #stripMesh.positions .. " vertices, " .. #stripMesh.bones .. " bones in the strip")
