-- Reuse controller.luau's InputAction, UIS and HUD shims. Replay positions and times through
-- Input, HandInput, Grip.press/take and Tools.contact. The head is a sphere at the normal
-- working distance. The rendered glove deliberately lags, outside the old contact sphere.
local function trace(device, w, h)
	local m, action, user, _, hud, _, new = setup()
	local input, camera = m.Input, m.env.workspace.CurrentCamera
	local now, lastUse, lastPoint, finger = 10, false, nil, nil
	local function noop() end
	local function zero() return Vector3.zero end
	m.env.os = { clock = function() return now end }
	user.PreferredInput = device
	function user:GetMouseLocation() return lastPoint end
	input.haptic = noop
	local head = Vector3.new(0, 0, -6)
	camera.ViewportSize, camera.FieldOfView, camera.CFrame = Vector2.new(w, h), 70, CFrame.identity
	function camera:WorldToViewportPoint() return Vector3.new(w/2, h/2, 6) end
	function camera:ViewportPointToRay(x, y)
		local focal = h / (2 * math.tan(math.rad(35)))
		return { Origin = Vector3.zero, Direction = Vector3.new(x-w/2, h/2-y, -focal).Unit }
	end
	m.Hands = { calm = noop, shoulderFor = zero, overhead = zero, workOffset = zero,
		palmPosition = function() return head + Vector3.zAxis end, impulse = noop }
	m.CameraRig.eyeCFrame = function() return camera.CFrame end
	m.CameraRig.shake, m.CameraRig.punch = noop, noop
	m.Fx, m.ToolDefs = { burst = noop }, { DEFS = {} }
	for _, name in { "Grip", "HandInput", "Tools" } do
		m[name] = setfenv(assert(loadstring(src[name], "=" .. name)), m.env)()
	end
	local function bone() return { pos = Vector3.zero, xr = Vector3.zero } end
	local view = { state = { slaps = 0, mask = {} }, order = {}, cf = CFrame.identity,
		iHead = 1, iNeck = 2, iJaw = 3, bones = { bone(), bone(), bone() }, dom = {}, headC = head,
		_world = function() return CFrame.identity end, headPosition = function() return head end,
		blackheadAt = noop, pimpleAt = noop, foodAt = noop, push = noop, express = noop }
	function view:raycast(origin, dir)
		local d, delta = dir.Unit, head - origin
		local along = d:Dot(delta)
		local disc = along^2 - delta:Dot(delta) + 1
		if disc < 0 or along < 0 then return end
		local p = origin + d * (along - math.sqrt(disc))
		return { pos = p, normal = (p - head).Unit, tag = self.tag or "face", vertex = 1 }
	end
	local hand = { left = true, cf = CFrame.identity, vel = Vector3.zero }
	local t = { hand = hand, other = {}, view = view, hits = {}, m = m, user = user, action = action }
	m.Tools.popText = noop
	m.Tools.init({ send = function(chair, op)
		assert(chair == 1 and op.t == "slap" and op.at.Magnitude < 10 and op.v.Magnitude <= 61)
		table.insert(t.hits, op)
	end })
	function t:cover(on)
		hud.Parent.cover = if on then new("TextButton") else nil
	end
	function t:frame(dt, x, y, down)
		now += dt
		lastPoint = Vector2.new(x, y)
		if device == "Touch" then
			if down and not finger then
				finger = { Position = lastPoint }
				user.TouchStarted.fire(finger, false)
			elseif finger and down then
				finger.Position = lastPoint
				user.TouchMoved.fire(finger)
			elseif finger then
				user.TouchEnded.fire(finger)
				finger = nil
			end
		else
			action("Aim").state = lastPoint
			if down and not lastUse then action("Use").Pressed.fire() end
			action("Use").state = down == true
		end
		input.update(dt, not hand.held and not hand.grip)
		local pressed = input.using and not lastUse
		lastUse = input.using
		local ray = camera:ViewportPointToRay(input.aim.X, input.aim.Y)
		local hit = view:raycast(ray.Origin, ray.Direction)
		local _, using, began, strike = m.HandInput.step(hand, t.other, view, ray, hit, pressed, t.blocked, input.jumped, dt, m.Grip.take)
		m.Tools.contact(hand, view, 1, { head + Vector3.xAxis * 1.6 }, true, true, strike)
		return using, began
	end
	return t
end

check("hand: down on either screen grabs now, first up latches, next click releases, work keeps its press", function()
	for _, device in { "KeyboardAndMouse", "Touch" } do
		local t = trace(device, 1366, 768)
		local function frame(x, down) return t:frame(1/60, x, 385, down) end
		frame(64)
		local use, began = frame(651, true)
		assert(t.hand.grip and t.hand.left and not use and not began, "grab on the down edge")
		frame(656, true)
		frame(656)
		frame(1180)
		assert(t.hand.grip and not t.other.grip, "first up and motion leave the left hand holding")
		frame(650, true)
		frame(650)
		assert(not t.hand.grip, "second click releases")
		frame(644, true)
		use, began = frame(697, true)
		assert(t.hand.grip and not use and not began, "dragging the first press turns the head and keeps hold")
		frame(697)
		frame(650, true)
		frame(650)
		t.view.order = { services = { { kind = "massage" } } }
		frame(644, true)
		use, began = frame(697, true)
		assert(not t.hand.grip and use and began, "a massage is still a drag on the skin")
		frame(697)
		t.view.order = {}
		for _, tag in { "nose", "ear", "cloth" } do
			t.view.tag = tag
			use, began = frame(675, true)
			assert(use and began and not t.hand.grip, tag)
			frame(675)
		end
		t.view.tag, t.view.pimpleAt = nil, function() return 1 end
		use, began = frame(675, true)
		assert(use and began and not t.hand.grip and #t.hits == 0, "pimple press")
	end
end)

check("hand: a press with the right hand takes hold with neither hand", function()
	for _, device in { "KeyboardAndMouse", "Touch" } do
		local t = trace(device, 1366, 768)
		t.hand.left = false
		t.other.left, t.other.cf, t.other.vel = true, CFrame.identity, Vector3.zero
		local function frame(x, down) return t:frame(1/60, x, 385, down) end
		frame(64)
		local use, began = frame(651, true)
		assert(use and began and not t.hand.grip and not t.other.grip, "an ordinary press")
		frame(697, true)
		assert(not t.hand.grip and not t.other.grip, "nor on the drag")
	end
end)

check("hand: a press beside the head winds up; an easy sweep into it slaps, a slow one does not", function()
	for _, device in { "KeyboardAndMouse", "Touch" } do
		for _, case in { { step = 22, slaps = 1 }, { step = 6, slaps = 0 } } do -- about 1.7 and 0.5 screen heights a second
			local t = trace(device, 1366, 768)
			t:frame(1/60, 440, 385)
			for x = 440, 700, case.step do
				t:frame(1/60, x, 385, true)
			end
			t:frame(1/60, 700, 385)
			assert(#t.hits == case.slaps, device .. " step " .. case.step .. " slaps " .. #t.hits)
		end
	end
end)

check("hand: a sweep during a sneeze or its spring back is no slap, the next one is", function()
	for _, case in { { r = { sneeze = {} }, slaps = 0 }, { r = { settleUntil = 1e9 }, slaps = 0 }, { r = { settleUntil = 0 }, slaps = 1 } } do
		local t = trace("Touch", 1366, 768)
		t.view.reaction = case.r
		t:frame(1/60, 440, 385)
		for x = 440, 700, 22 do
			t:frame(1/60, x, 385, true)
		end
		t:frame(1/60, 700, 385)
		assert(#t.hits == case.slaps, "slaps " .. #t.hits)
	end
end)

check("hand: a fast mouse or touch entry lands once even with uneven frames, a held button, or a skipped face", function()
	-- Laptop, a 500 px flick over 110 ms, with a dip mid-flight and a slow tail.
	for _, down in { false, true } do
		local t = trace("KeyboardAndMouse", 1450, 1100)
		for _, p in { {16, 1220}, {15, 1200}, {17, 1147}, {16, 1040}, {18, 986}, {15, 860}, {19, 763}, {17, 720}, {17, 720} } do
			t:frame(p[1]/1000, p[2], 542, down)
		end
		assert(#t.hits == 1 and t.hits[1].v.X < -15, "mouse flick toward left")
	end
	-- A phone, one finger. A tap alone teleports the pointer hundreds of points.
	local t = trace("Touch", 780, 360)
	t:frame(1/60, 695, 180, true)
	t:frame(1/60, 695, 180, false)
	for _, x in { 182, 182, 196, 225, 271, 322, 366, 390, 392 } do
		t:frame(1/60, x, 202, true)
	end
	t:frame(1/60, 392, 202, false)
	assert(#t.hits == 1 and t.hits[1].v.X > 15, "touch sweep toward right")
	for _, hz in { 30, 60, 120, 144 } do
		local f = trace("KeyboardAndMouse", 1366, 768)
		for i = 0, math.ceil(hz * 0.14) do
			local a = math.min(1, i / (hz * 0.14))
			f:frame(1/hz, 245 + 438 * a*a*(3-2*a), 390)
		end
		assert(#f.hits == 1, "flick at " .. hz .. " Hz")
	end
	local skip = trace("KeyboardAndMouse", 1366, 768)
	for _, x in { 200, 314, 540, 819, 991 } do skip:frame(1/30, x, 395) end
	assert(#skip.hits == 1, "30 Hz crossed the entire face in a frame")
end)

check("hand: gamepad stick click swings from clear of the head, RT alone grabs", function()
	local pad = trace("Gamepad", 1920, 1080)
	local stick, swing = pad.action("AimStick"), pad.action("Swing")
	local function frame(use) pad:frame(1/60, 0, 0, use) end
	frame()
	frame(true)
	assert(pad.hand.grip)
	frame()
	frame(true)
	frame()
	assert(not pad.hand.grip)
	stick.state = Vector2.new(-1, 0)
	for _ = 1, 32 do frame() end
	assert(#pad.hits == 0)
	stick.state, swing.state = Vector2.new(1, 0), true
	for _ = 1, 8 do frame() end
	assert(#pad.hits == 1)
end)

check("input: mouse or touch down and up between renders still grabs once, a bench click waits for lift", function()
	for _, device in { "KeyboardAndMouse", "Touch" } do
		local t = trace(device, 1366, 768)
		t:frame(1/30, 651, 379)
		if device == "Touch" then
			local finger = { Position = Vector2.new(651, 379) }
			t.user.TouchStarted.fire(finger, false)
			t.user.TouchEnded.fire(finger)
		else
			t.action("Use").Pressed.fire()
		end
		t:frame(1/30, 651, 379)
		t:frame(1/30, 651, 379)
		assert(t.hand.grip and not t.m.Input.using)
		t.m.Grip.release(t.hand)
		t.blocked = true
		t:frame(1/60, 200, 384, true)
		t.m.Input.consumeUse()
		t.blocked = false
		t:frame(1/60, 650, 384, true)
		assert(not t.m.Input.using and not t.hand.grip)
		t:frame(1/60, 650, 384)
		t:frame(1/60, 650, 384, true)
		assert(t.hand.grip and #t.hits == 0)
	end
end)

check("hand: washing, UI, lag, missed swings, casual reaches, circles, pinches and touch-down never slap", function()
	for _, device in { "KeyboardAndMouse", "Touch" } do
		local down = device == "Touch"
		for _, kind in { "foam", "rinse", "towel", "cloth", "grip", "counter", "miss", "hud", "jump", "slow", "rub" } do
			local t = trace(device, 1366, 768)
			if kind == "foam" or kind == "rinse" or kind == "towel" then
				t.hand.held = { id = kind }
			elseif kind == "cloth" then t.view.tag = kind
			elseif kind == "grip" then t.other.grip = {}
			elseif kind == "counter" then t.blocked = true
			elseif kind == "hud" then t:cover(true) end
			for i = 0, 36 do
				local x, y = 220 + math.min(i, 6) * 78, 380
				if kind == "slow" then x = 220 + i*13
				elseif kind == "miss" then y = 150
				elseif kind == "jump" then x = if i < 2 then 220 else 687
				elseif kind == "rub" then x = 683 + 142 * math.sin(i * 0.65)
				elseif kind == "hud" and i == 5 then t:cover(false) end
				t:frame(1/60, x, y, down or t.hand.held ~= nil)
			end
			assert(#t.hits == 0, device .. " " .. kind)
		end
	end
end)

check("input: a phone watching another salon drags and pinches to look round it", function()
	local t = trace("Touch", 780, 360)
	local input = t.m.Input
	input.setEnabled(false)
	input.watch(true)
	local a, b = { Position = Vector2.new(390, 180) }, { Position = Vector2.new(500, 144) }
	t.user.TouchStarted.fire(a, false)
	a.Position = Vector2.new(426, 144)
	t.user.TouchMoved.fire(a)
	input.update(1/60)
	assert(input.left > 0 and input.up < 0 and input.away == 0, "a drag looks round")
	t.user.TouchStarted.fire(b, false)
	b.Position = Vector2.new(590, 144)
	t.user.TouchMoved.fire(b)
	input.update(1/60)
	assert(input.away < 0, "a pinch outwards comes nearer")
	t.user.TouchEnded.fire(a)
	t.user.TouchEnded.fire(b)
	input.setEnabled(false, "menu")
	t.user.TouchStarted.fire(a, false)
	a.Position = Vector2.new(300, 144)
	t.user.TouchMoved.fire(a)
	input.update(1/60)
	assert(input.left == 0 and input.up == 0, "not under a menu")
end)

check("input: pinch cancels a first-finger grab, wheel notches add once, HUD scroll and menus stay local", function()
	local t = trace("Touch", 780, 360)
	t:frame(1/60, 390, 180, true)
	assert(t.hand.grip)
	local other = { Position = Vector2.new(450, 180) }
	t.user.TouchStarted.fire(other, false)
	other.Position = Vector2.new(540, 180)
	t.user.TouchMoved.fire(other)
	t:frame(1/60, 390, 180, true)
	assert(not t.hand.grip and math.abs(t.m.Input.away + 0.45) < 0.001 and not t.m.Input.using)
	t.user.TouchEnded.fire(other)
	t:frame(1/60, 390, 180, false)
	assert(not t.hand.grip and #t.hits == 0 and t.m.Input.away == 0)
	local mouse = trace("KeyboardAndMouse", 1366, 768)
	mouse:frame(1/60, 685, 390)
	local function wheel(n, processed)
		mouse.user.InputChanged.fire({ UserInputType = "MouseWheel", Position = Vector3.new(0,0,n) }, processed)
	end
	wheel(1)
	wheel(1)
	mouse:frame(1/144, 685, 390)
	assert(mouse.m.Input.away == -0.2)
	mouse:frame(1/30, 685, 390)
	assert(mouse.m.Input.away == 0)
	mouse:cover(true)
	wheel(-1)
	mouse:cover(false)
	wheel(-1, true)
	mouse.m.Input.setEnabled(false)
	wheel(-1)
	mouse.m.Input.setEnabled(true)
	mouse:frame(1/60, 685, 390)
	assert(mouse.m.Input.away == 0)
end)

-- A surprise on the head, worked through everything between the finger and the server: Input, the claim on the press as init.client has
-- it (its own lines, cut out of the file), HandInput, client/Surprises and the surprise itself, from the start camera on a phone.
local function cutOut(from, to)
	local a = assert(string.find(src.Init, from, 1, true), from)
	return string.sub(src.Init, a, assert(string.find(src.Init, to, a, true), to) - 1)
end
local function haul(id, device, w, h, turn)
	local m, action, user, gui, hud, _, new = setup()
	local input, camera, env = m.Input, m.env.workspace.CurrentCamera, m.env
	local Config, Orbit, Rules, State = loaded["shared/Config"], loaded["shared/Orbit"], loaded["shared/Surprises"].BY_ID[id], loaded["shared/CustomerState"]
	local now, top, chair = 10, 58, Config.CHAIRS[1]
	local function noop() end
	local t = { m = m, user = user, action = action, pops = {}, glove = { left = true }, sent = {}, down = nil }
	env.os, env.warn = { clock = function() return now end }, function(...) error(table.concat({ ... }, " ")) end
	user.PreferredInput = device
	function gui:GetGuiInset() return Vector2.new(0, top) end
	camera.ViewportSize, camera.FieldOfView = Vector2.new(w, h), 70
	camera.CFrame = Orbit.eye(chair, 0, 0, 0) * CFrame.new(0, 0, Orbit.back(Orbit.START, 0, 0))
	local focal = h / (2 * math.tan(math.rad(35)))
	function camera:WorldToViewportPoint(p)
		local q = self.CFrame:PointToObjectSpace(p)
		return Vector3.new(w / 2 - q.X / q.Z * focal, h / 2 + q.Y / q.Z * focal, -q.Z)
	end
	function camera:ViewportPointToRay(x, y)
		return { Origin = self.CFrame.Position, Direction = self.CFrame:VectorToWorldSpace(Vector3.new(x - w / 2, h / 2 - y, -focal).Unit) }
	end
	input.haptic = noop
	m.Hands = { calm = noop, hitstop = noop, attachTool = function(g, model) g.tool = model end, toolCFrame = function() return CFrame.new(chair * Vector3.new(0, 4, -1)) end }
	m.CameraRig = { shake = noop, bob = noop, turning = noop, lookDown = function(on) t.bent = on end, eyeCFrame = function() return camera.CFrame end }
	m.Fx, m.Sfx, m.HUD = { burst = noop }, { play = noop, loop = noop, loopLevel = noop }, {
		surprise = function(steps, point) t.hints, t.point = steps, point end,
	}
	m.Tools = { popText = function(_, text) t.pops[text] = true end, tugStrip = noop, tugMask = function(view, _, ray) -- (as Tools has it: no press needed, only a finger on it)
		local hit = ray and t.masked and view:raycast(ray.Origin, ray.Direction * 30)
		t.peeled = t.peeled or hit and hit.tag == "face" and hit.pos.Y < view:headPosition().Y + 0.3
	end }
	m.ToolDefs = { def = function() return { tip = Vector3.zero, pose = "grip" } end, build = function()
		return { GetChildren = function() return { {}, {} } end, FindFirstChild = noop, PivotTo = noop, GetPivot = function() return CFrame.identity end, Destroy = noop }
	end }
	local function thing()
		return { Size = Vector3.one, PivotOffset = CFrame.identity, Clone = thing }
	end
	m.ToolModels = { build = function() return { Destroy = noop } end, ready = function() return true end }
	m.MeshBuilder, m.Quality = { build = function() return { part = thing() } end }, {}
	local client, inner = env.script.Parent, {}
	local mesh = assert(loadstring(src.LostProperty, "=LostProperty"))()
	loaded["shared/meshes"] = { WaitForChild = function() return mesh end } -- (nothing is drawn here: one mesh will do for all)
	for _, name in { "Grip", "HandInput", "Surprises" } do
		m[name] = setfenv(assert(loadstring(src[name], "=" .. name)), env)()
	end
	for _, name in { "Gum", "Property" } do
		local module = setfenv(assert(loadstring(src[name], "=" .. name)), setmetatable({ script = { Parent = { Parent = client } } }, { __index = env }))()
		inner[name] = { start = function(ctx)
			t.it = module.start(ctx)
			return t.it
		end }
	end
	m.surprises = { WaitForChild = function(_, name) return inner[name] end }

	local view = { iNeck = 1, iHead = 2, bones = { { pos = Vector3.new(0, 1.5, 0), tr = Vector3.zero }, { pos = Vector3.new(0, 2, 0), tr = Vector3.zero } }, headC = Vector3.new(0, 2.9, 0),
		state = { scalp = {}, hair = {}, mask = {} }, decoded = { positions = {}, normals = {} }, reaction = {}, order = {}, shed = { lying = 0 },
		hairDepth = function() return 0.3 end, blackheadAt = noop, pimpleAt = noop, foodAt = noop }
	for _, name in { "express", "lookAt", "holdStill", "vocal", "push" } do view[name] = noop end
	for a = 0, 330, 15 do
		for b = 10, 80, 7 do
			local x, y = math.rad(a), math.rad(b)
			local n = Vector3.new(math.cos(x) * math.cos(y), math.sin(y), math.sin(x) * math.cos(y))
			table.insert(view.decoded.normals, n)
			table.insert(view.decoded.positions, view.headC + n)
			view.state.scalp[#view.decoded.normals], view.state.hair[#view.decoded.normals] = #view.decoded.normals, 1
		end
	end
	function view:_world() return chair end
	function view:headPosition() return chair * self.headC end
	function view:raycast(origin, dir)
		local d, delta = dir.Unit, self:headPosition() - origin
		local along = d:Dot(delta)
		local p = origin + d * along
		if (p - self:headPosition()).Magnitude > 1 then
			return if p.Y < chair.Y + 1.8 then { pos = p, normal = -d, tag = "cloth", vertex = 1 } else nil
		end
		return { pos = p, normal = -d, tag = "face", vertex = 1 }
	end

	local S, other, was = m.Surprises, {}, false
	t.state = Rules.new({ NextInteger = function(_, _, to) return to end }, turn)
	S.init({ infos = { { visit = 1, order = {}, told = true } }, view = function() return view end, coming = function() return view end, send = error,
		sendOnly = function(_, op) if op.k == "act" then table.insert(t.sent, op.a) end end })
	S.onServer(1, { k = "start", visit = 1, id = id, seed = 1, cell = 1, t = 0, state = t.state, teach = {} })
	local claim = setmetatable({ Tools = m.Tools, Surprises = S, Input = input, HandInput = m.HandInput, Hands = m.Hands, CameraRig = m.CameraRig, State = State,
		surprised = false, lap = false, lastAimAt = now, otherHand = function() return other end, holdHead = function() t.grabbed = true end }, { __index = env })
	local frame = setfenv(assert(loadstring("local active, view, chair, camera, ray, hit, using, pressed, away, dt = ...\nlocal entry\n"
		.. cutOut("\tif not view or away or active.held or active.grip", "\tlocal atBench")
		.. cutOut("\tlocal free = if using", "\t-- A bench press owns") .. "\nreturn tug, using", "=init")), claim)
	function t:frame(dt)
		dt = dt or 1 / 60
		now += dt
		input.update(dt)
		local pressed = input.using and not was
		was = input.using
		local ray = camera:ViewportPointToRay(input.aim.X, input.aim.Y)
		local tug, using = frame(self.glove, view, 1, camera, ray, view:raycast(ray.Origin, ray.Direction * 30), input.using, pressed, false, dt)
		S.frame(dt, 1, true)
		return tug, using
	end
	function t:run(secs)
		for _ = 1, math.ceil(secs * 60) do self:frame() end
	end
	-- a finger: put down or moved there (viewport points), nil = lifted
	function t:touch(p, io)
		local at = p and p - Vector2.new(0, top)
		if io then
			io.Position = at
			user.TouchMoved.fire(io)
		elseif p then
			io = { Position = at }
			user.TouchStarted.fire(io, false)
		end
		return io
	end
	function t:lift(io) user.TouchEnded.fire(io) end
	function t:on() -- the thing on the screen
		local v = camera:WorldToViewportPoint((self.it.thing or self.it).at)
		return Vector2.new(v.X, v.Y)
	end
	t.view, t.other = view, other
	t:run(0.2)
	assert(t.it and m.HUD.reaching, "it is on the head, and the HUD makes room")
	return t
end
local PHONES = { { 568, 320 }, { 844, 390 }, { 932, 430 } }
-- One finger takes hold beside the middle and drags. Half way another lands and moves, then the first lifts and comes back.
local function pull(t, way, p, done)
	local function drag(secs, meddle)
		local from = t:on() + Vector2.new(if way.X > 0 then -20 else 20, 0)
		local io, palm = t:touch(from), nil
		assert(t:frame() and not t.grabbed, "24 points beside its middle: the finger has it, not the head behind it")
		local k = 0
		while k < secs and not done() do
			k += 1 / 60
			t:touch(from + way * math.min(1, k * 4), io)
			if meddle and k > 0.3 then
				palm = t:touch(Vector2.new(60 + 90 * k, 200), palm)
			end
			local tug, using = t:frame()
			assert((tug or done()) and not using and t.m.Input.left == 0 and t.m.Input.up == 0 and t.m.Input.away == 0 and not t.m.Input.pairing, "the press is the pull's: no camera, no other tool")
			assert(not t.bent and not t.peeled and not t.grabbed, "the view stays, the mask too")
		end
		t:lift(io)
		if palm then t:lift(palm) end
	end
	drag(0.9, true)
	t:run(0.6)
	local won = p()
	assert(won > 0.1 and won < 1, "lifted: nothing lost " .. won)
	t:run(1)
	assert(p() == won, "nor later")
	drag(9)
	assert(done(), "out")
	t:run(0.1)
end

check("touch: lost property comes out with one finger, on every phone, from beside it, with a palm on the glass", function()
	local Lost = loaded["shared/Surprises"].BY_ID.property
	for k, size in PHONES do
		local turn, way = ({ 1, 3, 5 })[k], ({ Vector2.new(-70, 10), Vector2.new(20, size[2] * 0.7), Vector2.new(70, -30) })[k]
		local t = haul("property", "Touch", size[1], size[2], turn)
		t.masked, t.view.shed.lying = true, 5
		local item = Lost.ITEMS[t.state.item]
		pull(t, way, function() return t.state.p end, function() return t.state.p >= 1 end)
		assert(Lost.done(t.state, 1) == item and #t.sent > 10, item)
		local a, b = t:touch(Vector2.new(100, 200)), nil
		t:frame()
		b = t:touch(Vector2.new(200, 200))
		t:frame()
		assert(t.m.Input.pairing, "with nothing in hand two fingers look round as ever")
		t:lift(a)
		t:lift(b)
	end
	-- backside item (turn 2, sandwich at PLACES[2]) cannot be grabbed or pulled through the head from the front camera
	local back = haul("property", "Touch", 844, 390, 2)
	local _, _, _, lesson, away = back.it:point()
	assert(back.it:behind(back.it.thing) and away and lesson == 3, "walk round first")
	assert(back.hints and #back.hints == 1 and back.hints[1].title == Lost.steps[3].title and select(5, back.point()), "returning players get the walk-around hint")
	local io = back:touch(back:on())
	local tug = back:frame()
	back:touch(back:on() + Vector2.new(80, 0), io)
	back:frame()
	back:lift(io)
	assert(not tug and back.grabbed and #back.sent == 0 and back.state.p == 0, "cannot pull backside item through the head")
	-- once the camera walks round behind them, one finger pulls it out
	back.grabbed = false
	local camera = back.m.env.workspace.CurrentCamera
	local Orbit, chair = loaded["shared/Orbit"], loaded["shared/Config"].CHAIRS[1]
	camera.CFrame = Orbit.eye(chair, math.pi, 0, 0) * CFrame.new(0, 0, Orbit.back(Orbit.START, 0, 0))
	back:run(0.1)
	assert(not back.it:behind(back.it.thing) and select(4, back.it:point()) == 1)
	assert(not back.hints, "once visible, the old pull tutorial stays dismissed")
	pull(back, Vector2.new(70, -20), function() return back.state.p end, function() return back.state.p >= 1 end)
	assert(Lost.done(back.state, 1) == "sandwich", "sandwich pulled from behind")
end)

check("touch: gum is soaped, pulled and rinsed with one finger, by the lent bottles or the player's own", function()
	for _, size in PHONES do
		for _, own in { false, true } do
			local t = haul("gum", "Touch", size[1], size[2])
			t.masked, t.view.shed.lying = true, 5
			local state = t.state
			local function rub(step, id, low) -- low = the finger goes that far under the gum: a bottle works above a moving finger
				t.glove.held = if own then { id = id } else nil
				for round = 1, 2 do
					local before, io, k = state.p, t:touch(t:on() + Vector2.new(0, if own then low else 0)), 0
					t:frame()
					while k < (if round == 1 then 0.6 else 9) and state.step == step and state.over == "" do
						k += 1 / 60
						t:touch(t:on() + Vector2.new(14 * math.sin(k * 12), low), io)
						t:frame()
					end
					t:lift(io)
					t:run(0.4)
					assert(round == 2 or state.step == step and state.p > before, "some of it, and it stays: " .. id .. " " .. low)
				end
				assert(state.step ~= step or state.over ~= "", id .. " " .. low)
				t.glove.held = nil
			end
			rub(1, "foam", if own then 56 else 0)
			pull(t, Vector2.new(80, 30), function() return state.p end, function() return state.step == 3 end)
			rub(3, "rinse", if own then 0 else 56)
			assert(state.over == "clean" and not t.peeled and not t.bent)
		end
	end
end)

check("touch: blades catch on a surprise where they cut, above the finger", function()
	for id, word in { gum = "GUMMED UP!", property = "CLINK!" } do
		local t = haul(id, "Touch", 844, 390, if id == "property" then 1 else nil)
		t.glove.held, t.glove.tool = { id = "scissors" }, {}
		local at = t:on()
		local io = t:touch(at + Vector2.new(-90, 56))
		if id == "gum" then -- (only a press that starts on it)
			t:lift(io)
			t:run(0.1)
			io = t:touch(at)
			t:frame()
		end
		for k = 1, 30 do
			t:touch(at + Vector2.new(if id == "gum" then 0 else -90 + 3 * k, 56), io)
			t:frame()
		end
		assert(t.pops[word] and #t.sent == 0, word)
	end
end)

check("two thumbs and pad: the same pulls with USE and with RT", function()
	for _, device in { "Touch", "Gamepad" } do
		for _, id in { "property", "gum" } do
			local t = haul(id, device, 844, 390, if id == "property" then 1 else nil)
			local use, state, io = t.action("Use"), t.state, nil
			t.m.Input.twoThumb = device == "Touch"
			if id == "gum" then
				state.step = 2
				t.it:onAct(nil, true)
			end
			local function aim(p) -- the glove goes there
				for _ = 1, 90 do
					if device == "Touch" then
						io = t:touch(p + Vector2.new(0, 56), io)
						t:touch(p + Vector2.new(12, 56), io)
						t:touch(p + Vector2.new(0, 56), io)
					else
						local way = p - t.m.Input.aim
						t.action("AimStick").state = if way.Magnitude < 4 then Vector2.zero else Vector2.new(way.X, -way.Y).Unit * 0.5
					end
					t:frame()
				end
			end
			local function out() return if id == "property" then state.p >= 1 else state.step == 3 end
			aim(t:on())
			assert(#t.sent == 0, "aiming alone pulls nothing")
			use.state = true
			assert(t:frame(), "held: " .. id .. " " .. device)
			local to = t:on() + Vector2.new(80, 0)
			for _ = 1, 5 do
				if not out() then aim(to) end
			end
			assert(out(), id .. " " .. device)
		end
	end
end)
loaded["shared/meshes"] = nil
