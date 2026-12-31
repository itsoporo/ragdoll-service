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
