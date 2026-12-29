-- Run the client input, focus and page code on the same shims as selftest.luau.
-- Drive explicit links, selections and button events. Roblox's spatial search, rendering
-- and the console keyboard still need a real client.
local src, check, loaded = ...
local Config = loaded["shared/Config"]
local function signal()
	local listeners = {}
	return {
		Connect = function(_, f)
			listeners[f] = true
			return { Disconnect = function() listeners[f] = nil end }
		end,
		fire = function(...)
			for f in listeners do f(...) end
		end,
	}
end

local function setup()
	local actions, down, all = {}, {}, {}
	local base = {}
	local function new(class, props)
		local o = props or {}
		o.class, o.Name, o.Enabled, o.Interactable = class, o.Name or class, true, true
		o.Visible, o.Selectable = o.Visible ~= false, o.Selectable ~= false and (class == "TextButton" or class == "TextBox")
		o.AbsoluteSize, o.CanvasPosition = Vector2.new(1920, 1080), Vector2.zero
		for _, ev in { "Pressed", "InputBegan", "InputEnded", "TouchStarted", "TouchMoved", "TouchEnded", "InputChanged",
			"Activated", "SelectionGained", "SelectionLost", "Destroying", "FocusLost", "ReturnPressedFromOnScreenKeyboard" } do
			o[ev] = signal()
		end
		table.insert(all, o)
		if class == "InputAction" then table.insert(actions, o) end
		return setmetatable(o, { __index = function(_, k)
			if k == "Saves" or k == "Knock" or k == "Words" or k == "Door" then return o:FindFirstChild(k) end
			return base[k]
		end })
	end
	function base:IsDescendantOf(root)
		local o = self.Parent
		while o and o ~= root do o = o.Parent end
		return o ~= nil
	end
	function base:IsA(class)
		return self.class == class or (class == "LayerCollector" and self.class == "ScreenGui")
			or (class == "GuiButton" and self.class == "TextButton")
			or (class == "GuiObject" and self.class ~= "ScreenGui")
	end
	function base:GetDescendants()
		local t = {}
		for _, o in all do
			if o:IsDescendantOf(self) then table.insert(t, o) end
		end
		return t
	end
	function base:GetChildren()
		local t = {}
		for _, o in all do if o.Parent == self then table.insert(t, o) end end
		return t
	end
	function base:FindFirstChild(name, deep)
		for _, o in if deep then self:GetDescendants() else self:GetChildren() do
			if o.Name == name then return o end
		end
	end
	function base:FindFirstChildWhichIsA(class)
		for _, o in self:GetDescendants() do
			if o:IsA(class) then return o end
		end
	end
	base.FindFirstChildOfClass = base.FindFirstChildWhichIsA
	base.GetPropertyChangedSignal = signal
	function base:Destroy()
		self.Destroying.fire()
		self.Parent = nil
	end
	function base:GetState() return self.state or Vector2.zero end
	local data, gui, user = new("Game"), new("GuiService"), new("UserInputService")
	local pg = new("PlayerGui", { Parent = data })
	local hud = new("ScreenGui", { Parent = pg })
	local overlay = new("ScreenGui", { Parent = pg })
	local storage = new("ReplicatedStorage")
	local shared = { WaitForChild = function(_, name) return assert(loaded["shared/" .. name], name) end }
	function storage:WaitForChild(n) return if n == "Shared" then shared else self:FindFirstChild(n) end
	local beat = signal()
	local services = {
		Players = { LocalPlayer = { WaitForChild = function() return pg end, UserId = 1 } },
		GuiService = gui, UserInputService = user, ReplicatedStorage = storage, RunService = { Heartbeat = beat },
		TweenService = { Create = function() return { Play = function() end } end },
	}
	function data:GetService(n) return services[n] end
	function gui:GetGuiInset() return Vector2.zero end
	function gui:Select(root)
		local best
		for _, o in root:GetDescendants() do
			if o.Selectable and o.Visible and (not best or (o.SelectionOrder or 0) < (best.SelectionOrder or 0)) then best = o end
		end
		gui.SelectedObject = best
	end
	user.PreferredInput = "Gamepad"
	function user:GetMouseLocation() return Vector2.new(170, 200) end
	function user:GetFocusedTextBox() return user.typing end
	function user:IsGamepadButtonDown(_, key) return down[key] end
	function pg:GetGuiObjectsAtPosition() return if pg.cover then { pg.cover } else {} end
	local function noop() end
	local ui = setmetatable({ new = new, C = {}, F = {}, money = tostring, scaleOf = function() return {} end }, { __index = function() return noop end })
	function ui.frame(p) return new("Frame", p) end
	function ui.text(p) return new("TextLabel", p) end
	ui.comic, ui.plate = ui.text, ui.text
	function ui.card(p)
		local root = ui.frame(p)
		return root, ui.frame({ Parent = root })
	end
	ui.note = ui.card
	function ui.key(p)
		local b = new("TextButton", { Name = p.Name or p.text, Parent = p.Parent })
		local k = { button = b, face = ui.frame({ Parent = b }), label = {}, set = function(v) b.Selectable = v ~= "off" end }
		k.set(p.variant)
		if p.onClick then b.Activated:Connect(p.onClick) end
		return k
	end
	local view = "front"
	local modules = {
		Ui = ui, HudArt = { put = ui.frame }, HudShop = { illustrate = noop, adds = noop }, Logo = { new = noop }, Sfx = { play = noop },
		CameraRig = { view = function() return view end, arrived = function() return true end, faceView = function(id) view = id end },
		ToolIcon = { tile = function(parent, id, _, _, _, keyboard)
			assert(not keyboard, "keyboard key on a controller")
			return { button = new("TextButton", { Parent = parent, Name = id }), set = noop }
		end },
		Lobby = { slot = 1, hosting = function() return true end, many = function() return false end, crew = function() return {} end,
			mode = function() return "shop" end, ask = noop },
	}
	local enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end })
	local dims = { __sub = function(a) return a end, __add = function(a) return a end }
	local function xy(x, y) return setmetatable({ X = { Offset = x }, Y = { Offset = y } }, dims) end
	local env = setmetatable({
		game = data, Instance = { new = new }, Enum = enum, UDim2 = { fromScale = xy, fromOffset = xy, new = xy },
		UDim = { new = noop }, TweenInfo = { new = noop }, workspace = { CurrentCamera = { ViewportSize = hud.AbsoluteSize } },
		task = { delay = function(_, f, ...) f(...) end, defer = function(f, ...) f(...) end,
			spawn = function(f, ...) assert(coroutine.resume(coroutine.create(f), ...)) end, wait = coroutine.yield },
		script = { Parent = { WaitForChild = function(_, n) return assert(modules[n], n) end } }, require = function(m) return m end,
	}, { __index = getfenv() })
	for _, name in { "Input", "PadLayout", "PadFocus", "HudTools", "Station", "HudLobby", "HudTitle", "HudDay" } do
		modules[name] = setfenv(assert(loadstring(src[name], "=" .. name)), env)()
	end
	modules.PadFocus.init(hud)
	local function action(name)
		for _, a in actions do if a.Name == name then return a end end
		error(name)
	end
	local function step() beat.fire(1 / 60) end
	local function press(key) user.InputBegan.fire({ KeyCode = key }) end
	return modules, action, user, gui, hud, overlay, new, step, press, down
end

check("pad: every salon binding, no directional keyboard bindings", function()
	local _, action = setup()
	for name, button in { AimStick = "Thumbstick1", Move = "Thumbstick2", Use = "ButtonR2", Zoom = "ButtonL2", Swap = "ButtonY",
		Station = "ButtonL1", Steady = "ButtonR1", Fringe = "ButtonA", Drop = "ButtonB", GuardCycle = "ButtonX", Finish = "ButtonSelect",
		Focus = "ButtonR3", Swing = "ButtonL3", FoldTicket = "DPadUp", Gesture = "DPadDown", BenchLeft = "DPadLeft", BenchRight = "DPadRight" } do
		local found = false
		for _, bind in action(name):GetChildren() do
			if bind.KeyCode == button then found = true end
		end
		assert(found, name)
	end
	for _, bind in action("Move"):GetChildren() do
		if bind.Up then assert(bind.Up == "W" and bind.Left == "A" and bind.Down == "S" and bind.Right == "D") end
	end
end)

check("pad: only a deliberate empty-hand flick can reach the same swing threshold as a mouse", function()
	local function flick(click, empty, using)
		local m, action = setup()
		m.Input.update(0)
		action("AimStick").state, action("Swing").state, action("Use").state = Vector2.new(-1, 0), click, using
		local swing = {}
		for _ = 1, 8 do
			local before = m.Input.aim
			m.Input.update(1 / 60, empty)
			if loaded["shared/Swing"].step(swing, (m.Input.aim - before) / 1080, 1 / 60, false) then return true end
		end
		return false
	end
	assert(flick(true, true, false))
	assert(not flick(false, true, false) and not flick(true, false, false) and not flick(true, true, true))
end)

check("pad: dead zone, precise movement, full travel, edges and device changes", function()
	local m, action, user, _, hud, _, new = setup()
	local input, stick = m.Input, action("AimStick")
	action("Aim").state, stick.state = Vector2.new(100, 200), Vector2.new(0.14, 0)
	input.update(1)
	assert(input.aim.X == 960 and input.aim.Y == 540)
	stick.state = Vector2.new(0.2, 0)
	input.update(1)
	assert(input.aim.X > 960 and input.aim.X < 965)
	stick.state = Vector2.new(-1, 0)
	input.update(1)
	assert(input.aim.X == 0)
	stick.state = Vector2.new(0, 1)
	input.update(0.1)
	assert(input.aim.X == 0 and math.abs(input.aim.Y - 421.2) < 0.01)
	hud.Parent.cover = new("TextButton")
	action("Use").state = true
	input.update(0)
	assert(input.using, "RT through HUD")
	action("Use").state = false
	user.PreferredInput = "KeyboardAndMouse"
	input.update(0)
	action("Use").state = true
	input.update(0)
	assert(not input.using and input.pointer.X == 100, "mouse click on HUD")
	hud.Parent.cover, user.PreferredInput, action("Use").state = nil, "Touch", false
	local finger = { Position = Vector2.new(240, 120) }
	user.TouchStarted.fire(finger, false)
	input.update(0)
	assert(input.using and input.aim.X == 240 and input.aim.Y == 120)
end)

check("pad: one push per bench, all benches reachable both ways", function()
	local m, action = setup()
	local move = action("Move")
	m.Station.init({ next = function() return "scissors" end })
	m.Station.toggle()
	local visited = {}
	for _, x in { 0.6, 0.46, 0.54, 0.1, 0.6, 0.1, -1, 0.1, -1 } do
		move.state = Vector2.new(x, 0)
		m.Input.update(1 / 60)
		local d = m.Input.step
		assert(d == (if math.abs(x) >= 0.6 then math.sign(x) else 0))
		m.Station.step(d)
		visited[m.CameraRig.view()] = true
	end
	assert(visited.left and visited.right and visited.back and not visited.front)
end)

check("pad: R3 grid gets every available tool from its own bench, including replacements", function()
	local m, _, _, _, hud = setup()
	local got, seen = nil, {}
	m.Station.init({ grab = function(id)
		assert(m.Station.open() and m.CameraRig.view() == Config.TOOL_BY_ID[id].view)
		got = id
	end })
	local panel = m.HudTools.new(hud, 200, 660, m.Station.fetch, true, nil, true)
	local kit = { starter = true }
	for _, tool in Config.TOOLS do
		local unlocked = { starter = true, [tool.unlock] = true }
		kit[tool.unlock] = true
		panel.setUnlocked(unlocked)
		panel.set(true, "hands", tool.id, {})
		local tile = assert(panel.tiles[tool.id], tool.id)
		tile.button.Activated.fire()
		m.Station.frame()
		assert(got == tool.id)
		seen[got] = true
		m.Station.close()
	end
	panel.setUnlocked(kit)
	for _, t in Config.TOOLS do
		assert(seen[t.id] and (panel.tiles[t.id] ~= nil) == Config.usable(t, kit), t.id)
	end
end)

check("pad: TV safe area scales from 720p through 4K, mouse and touch unchanged", function()
	local m, _, user, _, hud = setup()
	for _, size in { Vector2.new(1280, 720), Vector2.new(1920, 1080), Vector2.new(3840, 2160), Vector2.new(1240, 630) } do
		hud.AbsoluteSize = size
		local scale = m.PadLayout.fit(hud, 1)
		assert(1920 * scale <= size.X * 0.901 and 1080 * scale <= size.Y * 0.901)
		assert(m.PadLayout.margin() == 0.05)
	end
	for _, pref in { "KeyboardAndMouse", "Touch" } do
		user.PreferredInput = pref
		assert(m.PadLayout.fit(hud, 1.3) == 1.3 and m.PadLayout.margin() == 0)
	end
end)

check("pad: title, separate card key, nested sheets, keyboard and Back", function()
	local m, _, user, gui, hud, screen, new, step, press = setup()
	local card = new("TextButton", { Parent = hud })
	m.PadFocus.shortcut(card, true)
	local function none() end
	m.HudLobby.init({ hold = none, toast = none })
	m.HudTitle.new({ gui = screen, profile = function() return {} end, day = none, order = none })
	step()
	local punch = gui.SelectedObject
	assert(punch.Name == "PunchIn" and punch.NextSelectionDown.Name == "Friends")
	local saves = punch.NextSelectionLeft
	assert(saves.Name == "Saves" and saves.NextSelectionLeft == card and card.NextSelectionRight == saves)
	gui.SelectedObject = card
	step()
	assert(gui.SelectedObject == card)
	gui.SelectedObject = screen:FindFirstChild("Invite", true)
	step()
	local invite = gui.SelectedObject
	invite.Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "Friends")
	screen.Parent:FindFirstChild("Code", true).Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "Typed" and gui.SelectedObject.Selectable)
	user.typing = gui.SelectedObject
	press("ButtonB")
	assert(m.HudLobby.up())
	user.typing = nil
	press("ButtonB")
	step()
	assert(not m.HudLobby.up() and gui.SelectedObject == invite)
end)

check("pad: first visit switches, House Rules toggles, sliders and long lists", function()
	local m, action, _, gui, _, screen, _, step, press = setup()
	local settings, done = { volume = 1, distance = 0.4 }, false
	m.HudTitle.ask({ gui = screen, settings = settings, onDone = function() done = true end })
	step()
	local key = gui.SelectedObject
	key.Activated.fire()
	assert(settings[key.Name])
	press("ButtonR2")
	press("ButtonR2")
	gui.SelectedObject.Activated.fire()
	assert(done)
	local rules = m.HudTitle.rules({ gui = screen, settings = settings, changed = function() end })
	step()
	assert(gui.SelectedObject.Name == "steady")
	local list = screen:FindFirstChild("Rules", true)
	list.AbsoluteWindowSize, list.AbsoluteCanvasSize = Vector2.new(400, 300), Vector2.new(400, 700)
	action("ScrollPage").state = Vector2.new(0, -1)
	step()
	assert(list.CanvasPosition.Y > 0)
	local visited = {}
	for _ = 1, 40 do
		local b = gui.SelectedObject
		if visited[b] then break end
		visited[b], visited[b.Name] = true, true
		if b.Name == "TextButton" then b.Activated.fire({ UserInputType = { Name = "Gamepad1" } }) end
		press("ButtonR2")
	end
	assert(settings.volume == 0 and settings.distance == 0.5)
	assert(visited.SAVES and visited.INVITE and visited[Config.MUSIC[#Config.MUSIC].id])
	press("ButtonB")
	step()
	assert(not rules.open and gui.SelectedObject == nil)
end)

check("pad: HUD mode can reach detached keys, rejects hidden and disabled controls, releases safely", function()
	local m, action, user, gui, hud, screen, new, step, press, down = setup()
	local gear = new("TextButton", { Parent = hud })
	new("TextButton", { Parent = hud, Visible = false })
	new("TextButton", { Parent = hud, Selectable = false })
	local book = new("TextButton", { Parent = screen })
	m.PadFocus.shortcut(book)
	action("Focus").Pressed.fire()
	step()
	assert(gui.SelectedObject == gear and m.PadFocus.onHud() and not m.Input.inPlay())
	press("ButtonR2")
	assert(gui.SelectedObject == book)
	press("ButtonL2")
	assert(gui.SelectedObject == gear)
	action("Use").state, action("Move").state = true, Vector2.new(1, 1)
	m.Input.update(0.1)
	assert(not m.Input.using and m.Input.up == 0 and m.Input.left == 0)
	down.ButtonB, down.ButtonR2 = true, true
	press("ButtonB")
	step()
	assert(gui.SelectedObject == nil and not m.Input.inPlay())
	down.ButtonB = false
	step()
	assert(not m.Input.inPlay())
	down.ButtonR2 = false
	step()
	assert(m.Input.inPlay())
	action("Focus").Pressed.fire()
	step()
	user.PreferredInput = "KeyboardAndMouse"
	step()
	assert(m.Input.inPlay() and gui.SelectedObject == nil)
end)

check("pad: door starts at Decline and the last answer frees the controller", function()
	local m, action, _, gui, _, screen, _, step, press = setup()
	local answered
	m.Lobby.ask = function(kind, arg)
		if kind == "answer" then answered = arg end
	end
	m.HudLobby.init({ hold = function() end, toast = function() end })
	m.HudLobby.push("ask", { id = 17, name = "Guest", tag = "guest" })
	local answer = action("Answer")
	assert(answer.Parent.Enabled)
	answer.Pressed.fire()
	step()
	assert(gui.SelectedObject.Name == "Decline")
	press("ButtonB")
	step()
	assert(not answered and not m.HudLobby.up())
	answer.Pressed.fire()
	step()
	gui.SelectedObject.Activated.fire()
	step()
	assert(answered.id == 17 and answered.yes == false)
	assert(not screen.Parent:FindFirstChild("Door", true) and gui.SelectedObject == nil and m.Input.inPlay())
end)

check("pad: shift end advances through Supplies and Next Day without buying", function()
	local m, _, _, gui, _, screen, _, step = setup()
	local opened, bought = 0, 0
	local profile = { unlocked = { starter = true }, day = 1, cash = 10000 }
	local day = m.HudDay.card({ gui = screen, data = { n = 1, visits = {} }, profile = function() return profile end,
		buy = function() bought += 1 end, onNext = function() opened += 1 end, opensAt = function() end, onClose = function() end })
	step()
	assert(gui.SelectedObject.Name == "SUPPLIES")
	gui.SelectedObject.Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "NEXT DAY" and gui.SelectedObject.NextSelectionUp)
	day.refresh()
	step()
	gui.SelectedObject.Activated.fire()
	assert(opened == 1 and bought == 0)
end)
