-- The pore vacuum at work, run by the game's own Pores, PoreStream, Skin and CameraRig on a real head, for render_pores.py: it
-- puts faces_dump.luau (shims, stand-ins for Roblox) in front of this and sets SHOTS. Prints one "shot" per key frame.
local clock = 0
local function thing(class) -- a Part or Model that remembers what it is told
	local p = { ClassName = class, Transparency = 0 }
	function p.Clone() local c = thing(class) for k, v in p do if type(v) ~= "function" then c[k] = v end end return c end
	function p.GetPivot() return p.cf end
	function p.Destroy() end
	return p
end
local camera = { ViewportSize = { X = 1920, Y = 1080 } }
env.workspace = { CurrentCamera = camera }
env.Instance = { new = thing }
env.os = { clock = function() return clock end }
env.math = setmetatable({ noise = function() return 0 end }, { __index = math })
env.task = { spawn = function(f, ...) f(...) end, delay = function() end, wait = function() end }
services.Workspace.BulkMoveTo = function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end
services.AssetService.CreateEditableMesh = function() return nil end -- the renderer draws PoreStream.sausage() itself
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
local Config = requireShim(find("shared/Config"))
local PoreStream, Pores, CameraRig = requireShim(find("client/PoreStream")), requireShim(find("client/Pores")), requireShim(find("client/CameraRig"))
local V = State.VAC

local c = C3.fromRGB
local look = { skin = c(table.unpack(WHO.skin)), hair = c(table.unpack(WHO.hair)), eyes = c(60, 120, 200), shirt = c(90, 200, 255), scale = V3.one }
local order = { name = WHO.name, look = look, services = { { kind = "pores" } } }
local state = State.new(head, order, WHO.seed)
local d = Variety.morph(head, WHO.seed, look, WHO.name)
local skin = Skin.new(d, state, look, RandomShim.new(WHO.seed))
Variety.paint(skin, d, state, look)
skin:_dirty(0, 0, 511, 511)
local g = Pores.graft(d, state.poreAt)
local seat = Config.CHAIRS[1]
local view = { state = state, skin = skin, decoded = d, dom = {}, pts = {}, t = 0, chair = 1, iHead = 1, model = {} }
function view._world() return seat end
function view:_pt(p) return seat:PointToObjectSpace(p) end
local pores = Pores.new(view, g)
skin.pores = pores

-- the wand as Tools builds it (DEFS.suction), held the way init.client and Hands.grip_suction_wand hold it
local model, wand = thing("Model"), {}
model.cf, model.Parent = CF.new(0, 0, 0), true
env.Instance.new = function(class)
	local p = thing(class)
	table.insert(wand, p)
	return p
end
local tip = V3.new(0, 0, -0.82)
PoreStream.dress(model, tip)
local barrel = thing("Part")
barrel.Size, barrel.Color, barrel.CFrame, barrel.Shape = V3.new(0.42, 0.15, 0.15), c(250, 250, 255), CF.Angles(0, math.pi / 2, 0) + V3.new(0, 0, 0.05), "Cylinder"
barrel.Parent = model
table.insert(wand, barrel)
local PENCIL = CF.new(-0.12, 0.05, 0) * CF.lookAlong(V3.zero, V3.new(-0.25, -0.55, -0.8).Unit) * CF.new(0, 0, 0.15)
local shoulder = (CameraRig.eyeCFrame() * CF.new(2.5, -2.9, 0.3)).Position
local function hold(point, n)
	local fwd = point - shoulder
	fwd -= n * fwd:Dot(n)
	local r = CF.lookAlong(V3.zero, fwd.Unit, n) * CF.Angles(math.rad(-14), 0, 0) * PENCIL
	model.cf = r.Rotation + (point - r.Rotation * tip)
end

local function out(cf)
	return string.format("%.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f", cf.X, cf.Y, cf.Z, cf.RightVector.X, cf.RightVector.Y, cf.RightVector.Z, cf.UpVector.X, cf.UpVector.Y, cf.UpVector.Z)
end
local function show(p, cf)
	if p.Transparency < 1 and p.Size and cf then
		print("part", p.Shape or "Plug", string.format("%.4f %.4f %.4f", p.Size.X, p.Size.Y, p.Size.Z), out(cf), string.format("%.3f %.3f %.3f %.3f", p.Color.R, p.Color.G, p.Color.B, p.Transparency), if tostring(p.Material) == "Neon" then 1 else 0)
	end
end
local place = table.create(#d.positions)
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
local s = PoreStream.sausage()
print("sausage")
print(vec(s.positions)) print(vec(s.normals)) print(faces(s.tris))

local at, idle = seat * pores.center + V3.new(0.55, -0.1, -0.35), 0
local nrm = V3.new(0, 0, -1)
local all, flying = #state.pores * V.layers, 0
local function shot(name)
	local eye = camera.CFrame
	print("shot", name, out(eye), camera.FieldOfView, State.poresLeft(state), all, pores.top, pores.chain, pores.burst, #pores.stream.plugs, string.format("%.2f", view.t))
	for _, p in wand do
		if p.Parent == model then
			show(p, model.cf * p.CFrame)
		end
	end
	for _, pl in pores.stream.plugs do
		pl.part.Shape = "Plug"
		show(pl.part, pl.part.CFrame)
	end
	print("end")
	print((string.gsub(buffer.tostring(atlas), "(.)(.)(.).", function(r, gr, b)
		return string.format("%02x%02x%02x", string.byte(r), string.byte(gr), string.byte(b))
	end)))
end
local nextShot = 1
while SHOTS[nextShot] and view.t < 60 do
	clock += 1 / 60
	view.t += 1 / 60
	if view.t > 1 and pores.top > 0 then
		local goal, gd = nil, math.huge
		for i, sp in pores.spots do
			if state.pores[i] == pores.top and not pores.rise[i] then
				local far = (seat * sp.pos - at).Magnitude
				if far < gd then
					goal, gd = sp, far
				end
			end
		end
		if goal then
			at += (seat * goal.pos + goal.n * 0.02 - at) * math.min(1, 1.2 / 60 / math.max(gd, 1e-6))
			nrm = nrm:Lerp(goal.n, 0.12).Unit
		end
		local left = pores.top - 1
		local cells = pores:suck(at, 1 / 60)
		if #cells > 0 and State.apply(state, { t = "vac", cells = cells, left = left }) then
			pores:pull(cells)
		end
	elseif pores.top == 0 then
		at += V3.new(0.35, -0.3, -0.25) / 60
	end
	hold(at, nrm)
	local before = #wand
	local point, amount = pores:closeUp(seat * pores.center)
	CameraRig.setZoom(point or seat * pores.center, if point then amount else 0.45, nil)
	CameraRig.update(1 / 60)
	pores:update(1 / 60)
	for i = before + 1, #wand do
		if wand[i].Parent == model then -- a new bead: the parts of the wand are kept in tool space here
			wand[i].CFrame, wand[i].Shape = model.cf:Inverse() * wand[i].CFrame, "Plug"
		end
	end
	skin:update(1 / 60)
	flying = math.max(flying, #pores.stream.plugs)
	for _ = 1, 3 do
		local want = SHOTS[nextShot]
		if want and want.when(pores, view, state, all) then
			shot(want.name)
			nextShot += 1
		end
	end
end
print("stats", string.format("%.1f s, at most %d plugs in the air", pores.doneAt or view.t, flying), string.format("%.0f", skin.r))
