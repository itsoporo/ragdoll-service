-- For render_hands.py, put into launch_dump.luau before its scenes: a stylist's hands from the game's own Hands, ArmPath and CameraRig,
-- aimed the way init.client aimFrame does it. A scene's `play` = { orbit, distance, zoom, using, hands = { { left, at = direction from
-- the middle of the head | spot = seat point | gesture = a sign (Gestures) held up, tool, pose, ghost, toolGhost, overhead,
-- remote, fringe = holds the hair back } } }; `frames` = when to look, `letGo` = the frame the fringe is dropped.
local clock = 0
local camera = { ViewportSize = { X = 1920, Y = 1080 }, FieldOfView = 70, CFrame = CF.identity }
env.workspace = { CurrentCamera = camera }
env.os = { clock = function() return clock end }
env.math = setmetatable({ noise = function() return 0 end }, { __index = math })
env.task = { spawn = function(f, ...) f(...) end, delay = function() end, wait = function() end, defer = function() end }
local Config, Orbit, CameraRig = requireShim(find("shared/Config")), requireShim(find("shared/Orbit")), requireShim(find("client/CameraRig"))
local Gestures = requireShim(find("shared/Gestures"))
local PoreStream = requireShim(find("client/PoreStream"))
local DEFS = setmetatable({}, { __index = function(_, id) return loaded.tools.def(id) end })
loaded.tools = requireShim(find("client/ToolDefs"))
loaded["client/ToolDefs"] = { step = function() end }
loaded["client/Input"], loaded["client/Sfx"].play = { haptic = function() end }, function() end
local Hands = requireShim(find("client/Hands"))
local Grip = requireShim(find("client/Grip"))
local LINK = Hands.linkMesh()
local seat = Config.CHAIRS[1]
local home = seat:Inverse()
local HEAD = V3.new(0, 3.05, -0.05)

local function onHead(dir) -- the skin the ray from outside meets, seat frame
	local o, d, best, hit = HEAD + dir.Unit * 4, -dir.Unit, math.huge, nil
	for _, t in headD.tris do
		local a, b, c = headD.positions[t[1]], headD.positions[t[2]], headD.positions[t[3]]
		local e1, e2 = b - a, c - a
		local h = d:Cross(e2)
		local det = e1:Dot(h)
		if det > 1e-9 then
			local s = o - a
			local u, q = s:Dot(h) / det, s:Cross(e1)
			local w, k = d:Dot(q) / det, e2:Dot(q) / det
			if u >= 0 and w >= 0 and u + w <= 1 and k > 0 and k < best then
				best, hit = k, { pos = o + d * k, normal = headD.normals[t[1]], tag = headD.tags[t[1]] }
			end
		end
	end
	return hit
end

local SHAPE = { Cylinder = "cyl", Ball = "ball", Block = "box" }
local function drawn(h, g, parts)
	local P, N, C, T = {}, {}, {}, table.clone(handD.tris)
	local bones, W, bind = h.rig.bones, h.boneWorld, {}
	for i, b in bones do bind[i] = home * W[b.name] * CF.new(-b.pos) end
	for v, p in handD.positions do
		local n0 = handD.normals[v]
		if h.left then p, n0 = V3.new(-p.X, p.Y, p.Z), V3.new(-n0.X, n0.Y, n0.Z) end
		local q, n = V3.zero, V3.zero
		for k, b in handD.skin[v].ids do
			local w = handD.skin[v].weights[k]
			q += bind[b] * p * w
			n += turned(bind[b], n0) * w
		end
		P[v], N[v], C[v] = q, n.Unit, handD.colors[v]
	end
	local soft = {}
	for _, l in h.links do
		if l.Transparency == 0 or h.remote and l.Transparency < 1 then
			local first, cf = #P, home * l.CFrame
			if l.Transparency > 0 then -- a partner's shoulder end
				table.insert(soft, { shape = "cyl", size = l.Size, cf = cf, color = l.Color, material = "SmoothPlastic", alpha = l.Transparency })
				continue
			end
			for i, p in LINK.positions do
				table.insert(P, cf * (p * l.Size))
				table.insert(N, turned(cf, LINK.normals[i] / l.Size))
				table.insert(C, l.Color)
			end
			for _, t in LINK.tris do table.insert(T, { t[1] + first, t[2] + first, t[3] + first }) end
		end
	end
	for _, p in soft do table.insert(parts, p) end
	return { P = P, N = N, C = C, T = T, parts = parts, see = 1 - (g.ghost or 0), hand = #handD.positions }
end

-- The shipped mesh of a held tool, resting, at `cf`: ToolData's.
local TOOLS = data("ToolData").tools
local function toolMesh(id, cf, see, stroke)
	local def, P, N, C, T = DEFS[id], {}, {}, {}, {}
	local function add(d, name, tris, tint)
		local joint = def.joints and def.joints[name]
		local to, new = if joint then cf * loaded["client/ToolModels"].motion(joint, stroke or joint.rest) else cf, {}
		for _, t in tris do
			local out = {}
			for i, v in t do
				if not new[v] then
					local c = d.colors[v]
					table.insert(P, to * d.positions[v])
					table.insert(N, turned(to, d.normals[v]))
					table.insert(C, C3.new(c.R * tint[1], c.G * tint[2], c.B * tint[3]))
					new[v] = #P
				end
				out[i] = new[v]
			end
			table.insert(T, out)
		end
	end
	local tool = TOOLS[def.heldModel or def.model]
	local d = MD.decode(data(tool.set))
	for name, part in tool.parts do
		for _, g in part.groups do add(d, name, table.move(d.tris, g[2], g[3], 1, {}), { 1, 1, 1 }) end
	end
	return { P = P, N = N, C = C, T = T, parts = {}, see = see }
end

local function playing(s)
	local pl = s.play
	local out, list = {}, {}
	camera.ViewportSize = { X = pl.size[1], Y = pl.size[2] }
	local orbit = math.rad(pl.orbit or 0)
	CameraRig.setDistance(pl.distance or 0.5)
	CameraRig.move(orbit - CameraRig.orbit(), 0, 0)
	for i, g in pl.hands do
		local h = Hands.new(g.left, if g.remote then C3.fromRGB(110, 200, 255) else nil)
		h.remote = g.remote
		list[i] = h
		if g.tool then
			h.pose = DEFS[g.tool].pose
			local m = { Name = g.tool, PivotTo = function() end, GetPivot = function() return h.cf end, GetDescendants = function() return {} end }
			Hands.attachTool(h, m, DEFS[g.tool].grip)
		else
			h.pose = if g.gesture then "sign_" .. g.gesture else g.pose or "hover"
		end
	end
	local h1 = HAIR -- (of the scene's last customer: render_hands.py)
	local view = {
		hair = h1.hair, iHead = 1, iNeck = 1, headC = HEAD, chair = 1, spin = 0, state = { spin = 0 }, order = {}, cf = seat, setHeld = function() end,
		_world = function() return seat * h1.head end, headPosition = function() return seat * h1.head * HEAD end,
	}
	h1.hair.mesh.BatchSetValues = function() end
	for frame = 1, pl.frames or 150 do
		clock += 1 / 60
		if pl.field then CameraRig.setZoom(seat * vec(pl.field), pl.zoom, nil) else CameraRig.setZoom(seat * HEAD, pl.zoom or 0, seat * HEAD) end
		CameraRig.update(1 / 60)
		local eye = CameraRig.eyeCFrame()
		Hands.setObstacle(seat * HEAD, 0.72)
		for i, g in pl.hands do
			local h = list[i]
			local def = g.tool and DEFS[g.tool]
			local from = if g.remote then Orbit.eye(seat, math.rad(g.remote), 0) else eye
			local shoulder, target = Hands.shoulderFor(from, g.left), nil
			h.overhead = g.overhead or 0
			shoulder = shoulder:Lerp(Hands.overhead(from, g.left, seat * HEAD), h.overhead)
			if g.fringe and g.remote then -- (what their packets say)
				h.hold, h.wire, h.heardAt, h.chair = { fringe = true, tilt = V3.zero, point = V3.zero }, CF.lookAlong(V3.zero, from.RightVector * (if g.left then 1 else -1)), clock, 1
			elseif g.fringe and frame == 20 then assert(Grip.fringe(h, view), "no fringe")
			elseif frame == pl.letGo then Grip.release(h) end
			if g.parked or g.fringe then
				local wide = 1 + CameraRig.distance() * Orbit.FAR * 0.33
				target = CF.new((eye * CF.new((if g.left then -1.1 else 1.1) * wide, -1.2 * wide, -2)).Position) * eye.Rotation
			elseif g.gesture and Gestures.BY_ID[g.gesture].aims then -- as client/Gesture.aim
				local hit = onHead(vec(g.at))
				local point = seat * hit.pos + turned(seat, hit.normal) * (g.gap or 0.35)
				local rot3 = CF.lookAlong(V3.zero, (point - shoulder).Unit, V3.yAxis)
				target = CF.new(point - (rot3 * Hands.workOffset(h, "IndexTip"))) * rot3
			elseif g.gesture then
				local vp = camera.ViewportSize
				target = Gestures.place(Gestures.BY_ID[g.gesture], g.left, camera.CFrame, math.rad(camera.FieldOfView), vp.X / vp.Y, CameraRig.back(), frame / 60 - (pl.at or 1.6))
				local wide = 1 + CameraRig.distance() * Orbit.FAR * 0.33
				target = CF.new((eye * CF.new((if g.left then -1.1 else 1.1) * wide, -1.2 * wide, -2)).Position) * eye.Rotation
			else
				local point, normal
				if g.at then
					local hit = onHead(vec(g.at))
					normal = turned(seat, hit.normal)
					point = seat * hit.pos + normal * ((if pl.using then (if def then def.gap else 0.02) else 0.35) + math.max(if hit.tag == "scalp" then 0.25 else 0, if def and def.lift and pl.using then def.lift(2) else 0))
				else
					point, normal = seat * vec(g.spot), V3.yAxis
				end
				local n = if normal.Y < -0.4 then (normal + V3.yAxis).Unit else normal
				local reach, up = point - shoulder, camera.CFrame.UpVector
				local fwd = reach - n * reach:Dot(n) + (up - n * up:Dot(n)) * reach.Magnitude * 0.5
				local rot3 = if def and def.points then Hands.level(reach, if def.bottle then normal else nil) else CF.lookAlong(V3.zero, fwd.Unit, n)
				if def and def.dip then rot3 = Hands.along(h, fwd, n, def.dip) end
				if def and def.aside then rot3 = Hands.pointing(h, def.tip, PoreStream.lean(from, g.left, point - seat * HEAD, normal), from.UpVector) end
				local work = if def then Hands.workOffset(h, nil, def.tip) else Hands.workOffset(h, "IndexTip")
				target = CF.new(point - (rot3 * work)) * rot3
			end
			Hands.setTarget(h, target, shoulder)
		end
		Grip.frame(1 / 60, list, { view }, function() return view end)
		for _, h in list do Hands.step(h, 1 / 60, false) end
		h1.hair:update(1 / 60, view._world())
	end
	local hair, P, N, C = h1.hair, table.clone(h1.hair.pos), {}, {}
	for v = 1, hair.A * hair.rows do N[v], C[v] = hair:_normal(v), hair:_color(v) end
	for _, st in hair.strands do hair:_draw(st, P, N, C) end
	h1.extras[1] = moved({ attr = { Vertex = P, Normal = N, Color = C }, face = hair.mesh.face }, h1.head)
	for i, g in pl.hands do
		table.insert(out, drawn(list[i], g, {}))
		if g.tool then table.insert(out, toolMesh(g.tool, home * Hands.toolCFrame(list[i]), 1 - (g.toolGhost or 0), g.stroke)) end
	end
	local eye = home * camera.CFrame
	return out, { eye = eye.Position, look = eye * V3.new(0, 0, -5), fov = camera.FieldOfView }
end
