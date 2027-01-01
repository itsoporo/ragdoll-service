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
		o.AbsoluteSize, o.AbsolutePosition, o.CanvasPosition = Vector2.new(1920, 1080), Vector2.zero, Vector2.zero
		for _, ev in { "Pressed", "InputBegan", "InputEnded", "TouchStarted", "TouchMoved", "TouchEnded", "InputChanged",
			"Activated", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "Destroying", "Focused", "FocusLost", "ReturnPressedFromOnScreenKeyboard" } do
			o[ev] = signal()
		end
		table.insert(all, o)
		if class == "InputAction" then table.insert(actions, o) end
		return setmetatable(o, { __index = function(_, k)
			if k == "Knock" or k == "Words" or k == "Door" then return o:FindFirstChild(k) end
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
	function base:SetAttribute() end
	function base:Destroy()
		self.Destroying.fire()
		self.Parent = nil
	end
	function base:ClearAllChildren()
		for _, child in self:GetChildren() do child:Destroy() end
	end
	function base:GetState() return self.state or Vector2.zero end
	local data, gui, user = new("Game"), new("GuiService"), new("UserInputService")
	local pg = new("PlayerGui", { Parent = data })
	local hud = new("ScreenGui", { Parent = pg })
	local overlay = new("ScreenGui", { Parent = pg })
	local storage = new("ReplicatedStorage")
	local requests = {}
	local net = { get = function()
		return { Request = { InvokeServer = function(_, ...)
			table.insert(requests, table.pack(...))
			return true
		end } }
	end }
	local shared = { WaitForChild = function(_, name) return if name == "Net" then net else assert(loaded["shared/" .. name], name) end }
	storage.Shared = shared
	function storage:WaitForChild(n) return if n == "Shared" then shared else self:FindFirstChild(n) end
	local beat, attributes = signal(), { Staff = false, StaffGift = "none" }
	local services = {
		Players = { LocalPlayer = { WaitForChild = function() return pg end, UserId = 1, GetAttribute = function(_, k) return attributes[k] end, GetAttributeChangedSignal = signal } },
		GroupService = {}, TeleportService = { GetTeleportSetting = function(t, k) return t[k] end, SetTeleportSetting = function(t, k, v) t[k] = v end },
		GuiService = gui, UserInputService = user, TextService = { GetTextSize = function(_, text, px) return Vector2.new(#text * px / 2, px) end }, ReplicatedStorage = storage, RunService = { Heartbeat = beat },
		TweenService = { Create = function() return { Play = function() end, Cancel = function() end } end },
	}
	local market = { PromptProductPurchaseFinished = signal(), windows = {} }
	services.MarketplaceService = market
	function market:GetProductInfoAsync(product)
		if market.down then error("outage") end
		return { IsForSale = not market.closed, PriceInRobux = 49 }
	end
	function market:PromptProductPurchase(_, product) table.insert(market.windows, product) end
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
	function user:GetStringForKeyCode(key) return if user.sony and key == "ButtonA" then "ButtonCross" else key end
	function user:GetFocusedTextBox() return user.typing end
	function user:IsGamepadButtonDown(_, key) return down[key] end
	function pg:GetGuiObjectsAtPosition() return if pg.cover then { pg.cover } else {} end
	local function noop() end
	local ui = setmetatable({ new = new, playFloor = 0, C = setmetatable({}, { __index = function() return { Lerp = function(c) return c end } end }), F = {}, money = tostring, floor = 0, short = function(name) return name end, scaleOf = function() return {} end }, { __index = function() return noop end })
	function ui.translate(source) return source end
	function ui.format(_, fallback, ...) return string.format(fallback, ...) end
	function ui.frame(p) return new("Frame", p) end
	function ui.glyph(parent) return ui.frame({ Parent = parent }) end
	function ui.text(p) return new("TextLabel", p) end
	ui.comic, ui.plate = ui.text, ui.text
	function ui.fitLabel(label) return label end
	function ui.circle(parent) return ui.frame({ Parent = parent }) end
	function ui.burst(parent) return { frame = ui.frame({ Parent = parent }) } end
	function ui.dashed(parent) return ui.frame({ Parent = parent }) end
	function ui.card(p)
		local root = ui.frame(p)
		return root, ui.frame({ Parent = root })
	end
	ui.note, ui.dymo = ui.card, function(parent) return ui.frame({ Parent = parent }) end
	function ui.key(p)
		local b = new("TextButton", { Name = p.Name or p.text, Parent = p.Parent })
		local k = { button = b, face = ui.frame({ Parent = b }), base = ui.frame({ Parent = b }), label = {}, shake = noop, set = function(v) b.Selectable = v ~= "off" end }
		k.set(p.variant)
		if p.onClick then b.Activated:Connect(p.onClick) end
		return k
	end
	function ui.tip() return noop end
	function ui.stroke() return new("UIStroke", {}) end
	function ui.bar(parent) return { frame = ui.frame({ Parent = parent }), set = noop } end
	function ui.outline() return {} end
	function ui.keycap(parent)
		local cap = ui.frame({ Parent = parent })
		cap.Size = { X = { Offset = 38 } }
		return cap
	end
	local view = "front"
	local guests, owned = {}, {}
	local modules = {
		Net = net, DecorView = { show = noop, prepare = noop, preview = noop, mark = noop, picture = function() return noop end, unpictured = noop, update = noop, poke = noop }, attributes = attributes,
		Reward = { collect = noop }, Phone = {}, HudCover = { photo = noop }, Music = { song = noop }, requests = requests, owned = owned,
		PassKeys = { has = function(name) return owned[name] end, price = function() return "R$" end, offered = function() end,
			changed = function() return { Disconnect = noop } end, buy = function(name) table.insert(requests, { "buy", name }) end },
		Ui = ui, HudArt = { put = ui.frame, on = function(k) return k end, count = ui.frame }, Quality = { tier = "high" }, CatalogueArt = { show = noop, prepare = noop }, Logo = { new = noop }, Sfx = { play = noop },
		CameraRig = { view = function() return view end, arrived = function() return true end, faceView = function(id) view = id end },
		ToolIcon = { tile = function(parent, id, _, _, _, keyboard)
			assert(not keyboard, "keyboard key on a controller")
			return { button = new("TextButton", { Parent = parent, Name = id }), set = noop }
		end },
		Lobby = { slot = 1, shared = {}, hint = function() end, guests = guests, atDoor = function() return guests[1] end, stream = function() return 11 end, hosting = function() return true end, many = function() return false end, station = function() return 1, 1 end, crew = function() return {} end,
			mode = function() return "shop" end, ask = noop },
	}
	-- Skip only the paper animation. HudShop draws and replaces the real controls for each spread.
	modules.PageTurn = { new = function(p)
		local spread
		local function turn(i)
			if spread then spread:Destroy() end
			spread = ui.frame({ Parent = p.root })
			if p.left then p.draw(i, "L", spread) end
			p.draw(i, "R", spread)
		end
		turn(p.at)
		return { turn = turn }
	end }
	local enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end })
	local dims = { __sub = function(a) return a end, __add = function(a) return a end }
	local function xy(x, y) return setmetatable({ X = { Offset = x, Scale = 0 }, Y = { Offset = y, Scale = 0 } }, dims) end
	local env = setmetatable({
		game = data, Instance = { new = new }, Enum = enum, UDim2 = { fromScale = xy, fromOffset = xy, new = xy },
		UDim = { new = noop }, NumberSequence = { new = function(keys) return { Keypoints = keys } end },
		NumberSequenceKeypoint = { new = function(t, value) return { Time = t, Value = value } end },
		TweenInfo = { new = noop }, workspace = { GetServerTimeNow = function() return 100000 end, FindFirstChild = noop, CurrentCamera = { ViewportSize = hud.AbsoluteSize,
			WorldToViewportPoint = function() return Vector3.new(960, 540, 10) end,
			ViewportPointToRay = function() return modules.look or { Origin = Vector3.new(-18, 9, -12.5), Direction = Vector3.new(0, -1, 0) } end } }, ColorSequence = { new = noop },
		task = { cancel = noop, delay = function(_, f, ...) f(...) end, defer = function(f, ...) f(...) end,
			spawn = function(f, ...) assert(coroutine.resume(coroutine.create(f), ...)) end, wait = coroutine.yield },
		script = { Parent = setmetatable({ WaitForChild = function(_, n) return assert(modules[n], n) end }, { __index = modules }) }, require = function(m) return m end,
		RaycastParams = { new = function() return {} end },
	}, { __index = getfenv() })
	for _, name in { "Input", "PadLayout", "PadFocus", "HudTools", "Station", "HudLobby", "HudBoombox", "HudBoards", "HudDaily", "HudStaff", "HudNews", "HudTitle", "HudShop", "HudTour", "HudDay" } do
		modules[name] = setfenv(assert(loadstring(src[name], "=" .. name)), env)()
	end
	modules.env, modules.market = env, market
	modules.CashPrompt = setfenv(assert(loadstring(src.CashPrompt, "=CashPrompt")), env)()
	modules.actions = actions
	for _, name in { "BuildCam", "HudReel", "HudGifts", "HudBuild" } do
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
	local m, action = setup()
	for _, a in m.actions do
		for _, bind in a:GetChildren() do
			for _, key in { "KeyCode", "Up", "Down", "Left", "Right" } do
				assert(not table.find({ "Left", "Right", "Up", "Down" }, bind[key]), "arrow bound by " .. a.Name)
			end
		end
	end
	for name, button in { AimStick = "Thumbstick1", Move = "Thumbstick2", Use = "ButtonR2", Zoom = "ButtonL2", Swap = "ButtonY",
		Station = "ButtonL1", Steady = "ButtonR1", Fringe = "ButtonA", Drop = "ButtonB", GuardCycle = "ButtonX", Finish = "ButtonSelect",
		Focus = "ButtonR3", Swing = "ButtonL3", FoldTicket = "DPadUp", Gesture = "DPadDown", BenchLeft = "DPadLeft", BenchRight = "DPadRight" } do
		local found = false
		for _, bind in action(name):GetChildren() do
			if bind.KeyCode == button then found = true end
		end
		assert(found, name)
	end
	for _, bind in action("Rewind"):GetChildren() do
		assert(bind.KeyCode ~= "ButtonL3", "a swing must not spend a rewind")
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

check("pad: R3 grid gets every available tool immediately and faces the customer, including replacements", function()
	local m, _, _, _, hud = setup()
	local got, seen = nil, {}
	m.Station.init({ grab = function(id)
		assert(m.CameraRig.view() == "front")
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
		if #tool.id % 2 == 0 then m.CameraRig.faceView("back") end
		tile.button.Activated.fire()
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
	local started = false
	m.Lobby.ask = function(kind)
		if kind == "slots" then return { at = 1, list = table.create(4, false) } end
	end
	m.HudTitle.new({ gui = screen, profile = function() return {} end, day = none, order = none,
		choose = function() m.HudLobby.slots(function() started = true end) end })
	step()
	local punch = gui.SelectedObject
	assert(punch.Name == "PunchIn" and punch.NextSelectionDown.Name == "Friends")
	local boards = punch.NextSelectionDown.NextSelectionLeft
	assert(boards.NextSelectionLeft.Name == "WhatsNew" and boards.NextSelectionLeft.NextSelectionLeft.Name == "StaffIcon")
	assert(not screen:FindFirstChild("Saves", true) and punch.NextSelectionLeft == card and card.NextSelectionRight == punch)
	local news = screen:FindFirstChild("WhatsNew", true)
	assert(news.Visible and boards.NextSelectionLeft == news)
	gui.SelectedObject = news
	step()
	news.Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "CloseNews")
	press("Return")
	assert(not m.HudLobby.up())
	press("ButtonB")
	step()
	assert(not screen:FindFirstChild("NewsShade", true) and gui.SelectedObject == news)
	gui.SelectedObject = punch
	step()
	punch.Activated.fire()
	step()
	assert(m.HudLobby.up() and not started)
	press("ButtonB")
	step()
	assert(not started and gui.SelectedObject == punch)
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

check("pad: the punch card is above PUNCH IN, A on the present opens it, B goes back to the title", function()
	local m, _, _, gui, _, screen, _, step, press = setup()
	m.HudLobby.init({ hold = function() end, toast = function() end })
	local asked = {}
	local view = { day = 1, punched = 1, done = false, first = 20, firstDone = false, streak = 0, from = "kevin", goals = {}, holes = table.create(7, { kind = "cash", cash = 20 }) }
	local real = m.Net.get
	m.Net.get = function()
		return { Daily = { InvokeServer = function(_, action)
			table.insert(asked, action)
			return view
		end } }
	end
	m.HudTitle.new({ gui = screen, profile = function() return {} end, day = function() end, order = function() end, choose = function() end })
	step()
	local punch = gui.SelectedObject
	local card, present = screen:FindFirstChild("PunchCard", true), screen:FindFirstChild("Present", true)
	assert(punch.Name == "PunchIn" and punch.NextSelectionUp == card and card.NextSelectionDown == punch and card.Visible and present.Visible)
	assert(card.NextSelectionUp == present and present.NextSelectionDown == card)
	view = false -- (an answer in the very same frame does not happen)
	gui.SelectedObject = card
	step()
	card.Activated.fire()
	step()
	assert(m.HudLobby.up() and gui.SelectedObject.Name == "OpenPresent", "the present is the first key")
	press("ButtonB")
	step()
	assert(not m.HudLobby.up() and gui.SelectedObject == card and not table.find(asked, "open"), "back where they were, nothing opened")
	m.Net.get = real
end)

check("title: Roblox's join prompt comes up by itself once a visit, only over a bare title and never for members", function()
	local function title(served)
		local m, _, _, gui, _, screen, new = setup()
		local groups, threads, seen, asked = m.env.game:GetService("GroupService"), {}, { prompts = 0, answer = "None" }, {}
		groups.PromptJoinAsync = function()
			seen.prompts += 1
			return assert(seen.answer, "Roblox is down")
		end
		m.Net.get = function() return { Staff = { InvokeServer = function(_, action)
			table.insert(asked, action)
			m.attributes.Staff, m.attributes.StaffGift = true, "wrapped"
			return "member"
		end }, Daily = { InvokeServer = function() end } } end
		m.env.task.delay = function() end -- (timeouts and the slide away)
		m.env.task.spawn = function(f, ...)
			local co = coroutine.create(f)
			assert(coroutine.resume(co, ...))
			table.insert(threads, co)
		end
		local function build()
			return m.HudTitle.new({ gui = screen, profile = function() return { served = served } end, day = function() end, order = function() end, choose = function() end })
		end
		local function wait(halves)
			for _ = 1, halves do
				for _, co in table.clone(threads) do
					if coroutine.status(co) == "suspended" then assert(coroutine.resume(co)) end
				end
			end
			return seen.prompts
		end
		return m, wait, seen, asked, build, gui, screen, new, build()
	end
	local m, wait, seen, asked, build, gui, screen, new, api = title(3)
	for _, name in { "Loading", "Knocking", "TestingSalon" } do
		m.attributes[name] = true
		assert(wait(10) == 0, name)
		m.attributes[name] = nil
	end
	gui.MenuIsOpen = true
	assert(wait(10) == 0, "the Roblox menu")
	gui.MenuIsOpen = false
	local sheet = new("Frame", { Parent = screen })
	m.PadFocus.menu(sheet)
	assert(wait(10) == 0, "a sheet")
	sheet:Destroy()
	assert(wait(3) == 0 and wait(1) == 1, "two calm seconds first")
	api.destroy() -- the window was resized, or they went back to the title
	build()
	assert(wait(20) == 1 and #asked == 0, "once a visit, and a no is a no")
	screen:FindFirstChild("StaffGift", true).Activated.fire()
	assert(seen.prompts == 2, "their own press still asks")

	for _, who in { { served = 0, staff = false }, { served = 3, staff = true }, { served = 3 } } do -- a newcomer, a member, no answer yet
		m, wait = title(who.served)
		m.attributes.Staff = who.staff
		assert(wait(20) == 0)
	end
	m, wait, seen, asked, build, gui, screen, new, api = title(3)
	api.punch()
	assert(wait(20) == 0, "gone from the title")

	m, wait, seen = title(3)
	seen.answer = nil
	assert(wait(20) == 1, "a failure is quiet and final")

	m, wait, seen, asked, build, gui, screen = title(3)
	seen.answer = "Joined"
	assert(wait(4) == 1 and asked[1] == "check" and #asked == 1, "joined: the server looks again at once")
	assert(screen:FindFirstChild("StaffGift", true).Visible, "and the reward is out")
end)

check("pad: first visit switches, House Rules toggles, sliders and long lists", function()
	local m, action, _, gui, _, screen, _, step, press = setup()
	local settings, done = { volume = 1, voiceVolume = 1, musicVolume = 1, distance = 0.4 }, false
	m.HudTitle.ask({ gui = screen, settings = settings, onDone = function() done = true end })
	step()
	assert(gui.SelectedObject.Name == "OPEN", "A opens, it does not switch a service off")
	press("ButtonL2")
	local key = gui.SelectedObject
	key.Activated.fire()
	assert(settings[key.Name])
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
		if b.Name == "distance" or b.Name == "volume" then b.Activated.fire({ UserInputType = { Name = "Gamepad1" } }) end
		press("ButtonR2")
	end
	assert(settings.volume == 0 and settings.distance == 0.5)
	assert(visited.SAVES and not visited.INVITE and visited[Config.MUSIC[#Config.MUSIC].id])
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
	m.HudLobby.push("ask", { id = 17, ticket = 35, name = "Guest", tag = "guest" })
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
	assert(answered.id == 17 and answered.ticket == 35 and answered.yes == false)
	assert(not screen.Parent:FindFirstChild("Door", true) and gui.SelectedObject == nil and m.Input.inPlay())
end)

check("pad: shift end advances through Supplies and Next Day without buying", function()
	local m, _, _, gui, _, screen, _, step = setup()
	local opened, bought = 0, 0
	local profile = { unlocked = { starter = true }, day = 1, cash = 10000, closingSeen = true }
	local now = 0
	m.env.os = { clock = function() return now end }
	local day = m.HudDay.card({ gui = screen, data = { n = 1, visits = {} }, profile = function() return profile end,
		buy = function() bought += 1 end, onNext = function() opened += 1 end, opensAt = function() end, onClose = function() end })
	step()
	assert(gui.SelectedObject.Name == "NEXT")
	gui.SelectedObject.Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "NEXT DAY" and gui.SelectedObject.NextSelectionUp)
	day.refresh()
	step()
	gui.SelectedObject.Activated.fire()
	assert(opened == 0, "a double press skipped the truck")
	now = 1
	gui.SelectedObject.Activated.fire()
	assert(opened == 1 and bought == 0)
end)

check("pad: the closing card's first tour has the pad, and hands it to the card when it is over", function()
	for _, way in { "read", "skip" } do
		local m, _, _, gui, _, screen, new, step, press = setup()
		local blank = { X = { Offset = 0, Scale = 0 }, Y = { Offset = 0, Scale = 0 } }
		local plain = m.env.Instance.new -- (the tour works out where the parts stand)
		m.Ui.new = function(...)
			local o = plain(...)
			o.Position, o.Size, o.AnchorPoint = o.Position or blank, o.Size or blank, o.AnchorPoint or Vector2.zero
			return o
		end
		m.Ui.key = function(p)
			local b = m.Ui.new("TextButton", { Name = p.Name or p.text, Parent = p.Parent, Position = p.Position, Size = p.Size, AnchorPoint = p.AnchorPoint })
			local face = m.Ui.new("Frame", { Parent = b })
			b.Selectable = p.variant ~= "off"
			b.Activated:Connect(function() if p.onClick then p.onClick() end end)
			return { button = b, face = face, label = {}, set = function(v) b.Selectable = v ~= "off" end }
		end
		m.Ui.frame = function(p) return m.Ui.new("Frame", p) end
		m.Ui.text = function(p) return m.Ui.new("TextLabel", p) end
		local read, opened = 0, 0
		m.HudDay.card({ gui = screen, data = { n = 1, visits = { 4 } }, profile = function() return { unlocked = { starter = true }, day = 1, cash = 10000, afterFree = 1 } end,
			buy = function() error("bought") end, onNext = function() opened += 1 end, opensAt = function() end, onClose = function() end, onToured = function() read += 1 end })
		step()
		assert(gui.SelectedObject.Name == "TourNext", "the pad is on NEXT")
		assert(not screen:FindFirstChild("AfterHours", true).Visible, "the minigame waits for the tour")
		if way == "skip" then
			press("ButtonB")
		else
			for _ = 1, 10 do
				assert(read == 0 and gui.SelectedObject.Name == "TourNext")
				gui.SelectedObject.Activated.fire()
				step()
			end
		end
		step()
		assert(read == 1 and opened == 0 and not screen:FindFirstChild("Tour", true), way)
		assert(gui.SelectedObject.Name == "NEXT" and screen:FindFirstChild("AfterHours", true).Visible, "back on the card")
	end
end)

-- Use the same trigger route as a player, including after replacing a sheet's buttons.
local function reach(gui, press, name)
	for _ = 1, 48 do
		local key = gui.SelectedObject
		if key and key.Name == name then return key end
		press("ButtonR2")
	end
	error("unreachable: " .. name)
end

check("pad: buy a gift box, open it, place, turn, move, store and leave the builder", function()
	local m, action, user, gui, _, _, _, step, press = setup()
	local F, build = loaded["shared/Furnishings"], m.HudBuild
	local blank = { X = { Offset = 0, Scale = 0 }, Y = { Offset = 0, Scale = 0 } }
	local function laid(o) -- (the tour works out where the parts stand)
		o.Position, o.Size, o.AnchorPoint = o.Position or blank, o.Size or blank, o.AnchorPoint or Vector2.zero
		return o
	end
	local frame, key = m.Ui.frame, m.Ui.key
	m.Ui.frame = function(p) return laid(frame(p)) end
	m.Ui.key = function(p)
		local k = key(p)
		laid(k.button)
		return k
	end
	local profile, me = { cash = 100, stamps = 0, furniture = {}, placed = {} }, { UserId = 1 }
	local told = 0
	local room = { furniture = F.layout({}, {}) }
	m.Lobby.shared, m.Lobby.id = room, 8
	local now, ghost, marked, closed = 100, nil, nil, false
	m.env.os = setmetatable({ clock = function() return now end }, { __index = os })
	m.DecorView.preview = function(piece) ghost = piece end
	m.DecorView.mark = function(k) marked = k end
	m.Net.get = function()
		return { Request = { InvokeServer = function(_, name, arg, id)
			if name == "builderSeen" then
				told += 1
				return true
			end
			assert(name == "furnish" and id == 8)
			local ok, reply = F.request(profile, room.furniture, 1, arg, { NextInteger = function() return 1 end }, m.attributes.GiftBoxes)
			room.furniture = F.layout({ me }, { [me] = profile })
			build.layout(room.furniture)
			build.profile(profile)
			return ok, reply
		end } }
	end
	local function wait(t)
		now += t
		build.update(1 / 60)
		step()
	end
	local function activate(name)
		reach(gui, press, name).Activated.fire()
		wait(0.5)
	end
	local function push(name) -- a button of the builder itself: heard only while it listens
		assert(action(name).Parent.Enabled, name .. " is not heard")
		action(name).Pressed.fire()
		wait(0.5)
	end
	build.profile(profile)
	for _, way in { "skip", "read" } do -- the first visit: the tour has the pad, and B only skips it
		profile.builderSeen = nil
		assert(build.open(function() closed = true end) and not build.open())
		wait(0.5)
		if way == "skip" then
			assert(gui.SelectedObject.Name == "TourNext" and not action("BuildPick").Parent.Enabled)
			press("ButtonB")
			step()
			assert(profile.builderSeen and told == 1 and build.isOpen() and gui.SelectedObject.Name ~= "TourNext")
			build.close()
			closed = false
		else
			for _ = 1, 5 do
				assert(told == 1 and gui.SelectedObject.Name == "TourNext")
				activate("TourNext")
			end
			assert(told == 2 and build.isOpen())
		end
	end
	activate("OpenGift") -- nothing to place yet: the drawer's own words lead to the gift counter
	for _ = 1, 48 do -- nobody has been told that boxes may be sold here
		press("ButtonR2")
		assert(not gui.SelectedObject.Name:find("^Box"), "sold before Roblox allowed it")
	end
	activate("Close")
	m.attributes.GiftBoxes = true
	activate("GiftBoxes")
	activate("Details")
	activate("Back")
	activate("Box1")
	assert(profile.cash == 100 - F.boxById.little.price and profile.furniture.rabbit_block == 1, "saved before the show")
	wait(1) -- the box shakes, bursts, and the reel runs
	assert(not reach(gui, press, "Skip"):FindFirstChild("Place"))
	press("ButtonB") -- back hurries it up; it never throws the prize away
	wait(0.1)
	activate("More")
	activate("Close")
	profile.cash, profile.furniture = 100, {}
	activate("GiftBoxes")
	activate("Box1")
	for _ = 1, 16 do wait(0.5) end -- all the way to the end this time
	assert(profile.cash == 100 - F.boxById.little.price and profile.furniture.rabbit_block == 1)
	activate("Place")
	assert(ghost.id == "rabbit_block" and ghost.ok and action("BuildPick").Parent.Enabled)
	push("BuildTurn")
	local first = ghost.to
	assert(ghost.turn == 1 and not next(profile.placed))
	push("BuildPick")
	assert(profile.placed[first].turn == 1 and not ghost and marked == first)
	push("BuildTurnBack")
	assert(profile.placed[first].turn == 0)
	push("BuildPick") -- the crosshair is on it: up again
	assert(ghost.hide == first)
	m.look = { Origin = Vector3.new(20, 9, -16), Direction = Vector3.new(0, -1, 0) } -- clear of the way to the fourth bay
	wait(0.1)
	local second = ghost.to
	assert(second ~= first)
	push("BuildPick")
	assert(profile.placed[second] and not profile.placed[first])
	-- dragging it with a mouse: a press on it takes it along, letting go puts it down on the coarse grid
	local left = { UserInputType = "MouseButton1" }
	push("BuildGrid")
	user.InputBegan.fire(left, false)
	assert(ghost and ghost.hide == second)
	m.look = { Origin = Vector3.new(22.6, 9, -15.6), Direction = Vector3.new(0, -1, 0) }
	wait(0.3)
	local third = ghost.to
	user.InputEnded.fire(left)
	wait(0.1)
	assert(third ~= second and profile.placed[third] and not profile.placed[second] and not ghost and marked == third)
	assert(F.site(third).at.X % 2 == 0 and F.site(third).at.Z % 2 == 0, "off the coarse grid")
	push("BuildGrid")
	push("BuildStore")
	assert(not next(profile.placed) and not ghost)
	activate("Item1")
	push("BuildCancel")
	assert(not ghost and build.isOpen())
	push("BuildTray") -- the same key folds the drawer and brings it back
	assert(action("BuildPick").Parent.Enabled, "folded, the pad flies")
	push("BuildTray")
	assert(not action("BuildPick").Parent.Enabled)
	press("ButtonB")
	step()
	assert(closed and not build.isOpen() and gui.SelectedObject == nil and not action("BuildPick").Parent.Enabled)
	m.Lobby.watch = true
	assert(not build.open())
end)

check("builder: a piece stands in the middle of a grid cell, over filled cells that say whether it fits", function()
	local m = setup()
	local F, new, made = loaded["shared/Furnishings"], m.env.Instance.new, {}
	m.env.Instance.new = function(...)
		local o = new(...)
		table.insert(made, o)
		return o
	end
	local function named(name)
		for i = #made, 1, -1 do
			if made[i].Name == name then return made[i] end
		end
		error(name)
	end
	local id = "rabbit_block"
	for _, step in { F.CELL, 2 } do
		for _, k in { "c-48_16", "c-44_12" } do
			m.BuildCam.grid(id, 0, k, true, step)
			local sheet, cells, site = named("SalonGrid"), named("Cells"), F.site(k)
			local off = sheet.CFrame:PointToObjectSpace(site.at.Position)
			for _, n in { off.X, off.Y } do -- (lines run at whole steps from the middle of the sheet)
				assert(math.abs((n / step) % 1 - 0.5) < 1e-3, k .. " is not in the middle of a cell of " .. step)
			end
			local lo, hi = F.box(F.byId[id], site, 0)
			assert(cells.Size.X.Offset / 40 >= hi.X - lo.X + 0.4 and cells.Size.X.Offset / 40 <= hi.X - lo.X + 1.5, "the filled cells show round the piece")
			assert(cells.Size.X.Offset % 20 == 0 and (cells.Position.X.Offset - cells.Size.X.Offset / 2) % 20 == 0, "whole cells")
			local good = cells.BackgroundColor3
			m.BuildCam.grid(id, 0, k, false, step)
			assert(cells.BackgroundColor3 ~= good, "blocked looks the same")
		end
	end
	m.BuildCam.grid()
end)

check("builder: the whole faded grid stops at the room, door, reception board and side windows", function()
	local m = setup()
	local F, new, sheet = loaded["shared/Furnishings"], m.env.Instance.new, nil
	m.env.Instance.new = function(class)
		local o = new(class)
		if class == "Part" then sheet = o end
		return o
	end
	local function test(k, id, step, turn)
		local site = F.site(k)
		local wall = site.mount == "wall"
		local ok = not F.check({ furniture = { [id] = 1 } }, F.layout({}, {}), 1, id, nil, k, turn)
		m.BuildCam.grid(id, turn, k, ok, step)
		local at, cf = site.at.Position, sheet.CFrame
		local function point(x, y)
			return cf:PointToWorldSpace(Vector3.new(sheet.Size.X / 2 - x / 40, sheet.Size.Y / 2 - y / 40, 0))
		end
		local visible = {}
		for _, mask in sheet:FindFirstChild("SurfaceGui"):GetChildren() do
			if not mask.Visible then continue end
			assert(mask.ClipsDescendants and mask.Name == "GridClip")
			local l, t = mask.Position.X.Offset, mask.Position.Y.Offset
			local r, b = l + mask.Size.X.Offset, t + mask.Size.Y.Offset
			local canvas = mask:FindFirstChild("Canvas")
			assert(canvas.Position.X.Offset == -l and canvas.Position.Y.Offset == -t and canvas:FindFirstChild("Cells"), "grid moved inside its clip")
			local p, q = point(l, t), point(r, b)
			local lo, hi = p:Min(q), p:Max(q)
			assert((lo:Min(F.LO) - F.LO).Magnitude < 0.001 and (hi:Max(F.HI) - F.HI).Magnitude < 0.001, k .. " spills outside the room")
			for _, box in if wall then F.blocked.wall else {} do
				local overlap = hi:Min(box.hi) - lo:Max(box.lo)
				local across = if cf.LookVector.Z > 0.5 then overlap.X else overlap.Z
				local depth = if cf.LookVector.Z > 0.5 then overlap.Z else overlap.X
				assert(depth < -0.001 or across < 0.001 or overlap.Y < 0.001, k .. " covers a fixture")
			end
			for _, other in visible do
				assert(r <= other.l or l >= other.r or b <= other.t or t >= other.b, k .. " doubles the backing")
			end
			table.insert(visible, { l = l, r = r, t = t, b = b })
		end
		local center = cf:PointToObjectSpace(at)
		local x, y = (sheet.Size.X / 2 - center.X) * 40, (sheet.Size.Y / 2 - center.Y) * 40
		for _, q in visible do
			if q.l <= x and x <= q.r and q.t <= y and y <= q.b then return true end
		end
		return false
	end
	for _, step in { 0.5, 2 } do
		for turn = 0, 2 do
			for _, k in { "n0_25", "n-64_26", "n104_26", "w-10_22", "e16_18", "n20_26", "West3" } do
				assert(test(k, "sunny_shelf", step, turn), k .. " lost its grid")
			end
			for _, k in { "n0_14", "n30_25", "e-24_15", "w4_15" } do
				assert(not test(k, "sunny_shelf", step, turn), k .. " covers an opening")
			end
			assert(test("c-64_16", "rabbit_block", step, turn))
		end
	end
	m.BuildCam.grid()
	assert(not sheet.Parent, "the grid survived put-away")
end)

check("pad: the Pets page: see the odds, buy one, let it out and put it away", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	local F, Pets, build = loaded["shared/Furnishings"], loaded["shared/Pets"], m.HudBuild
	local profile = { builderSeen = true, cash = Pets.BOX.price + 5, stamps = 0, furniture = {}, placed = {}, pets = {} }
	m.Lobby.shared, m.Lobby.id, m.attributes.GiftBoxes = { furniture = F.layout({}, {}) }, 8, true
	local now = 100
	m.env.os = setmetatable({ clock = function() return now end }, { __index = os })
	m.Net.get = function()
		return { Request = { InvokeServer = function(_, _, arg)
			local ok, reply = F.request(profile, nil, 1, arg, { NextInteger = function() return 1 end }, m.attributes.GiftBoxes)
			build.profile(profile)
			return ok, reply
		end } }
	end
	local function activate(name)
		reach(gui, press, name).Activated.fire()
		now += 0.5
		build.update(1 / 60)
		step()
	end
	build.profile(profile)
	assert(build.open())
	step()
	activate("GiftBoxes")
	activate("Pets")
	press("ButtonB") -- back is one page, not out of the builder
	step()
	assert(build.isOpen())
	activate("Pets")
	activate("Pet_gala") -- not theirs: nothing happens
	assert(not profile.pet)
	activate("PetBox")
	assert(profile.cash == 5 and profile.pets.biscuit and not profile.pet, "saved before the show")
	now += 1
	build.update(1 / 60)
	step()
	press("ButtonB")
	now += 0.1
	build.update(1 / 60)
	step()
	activate("LetOut")
	assert(profile.pet == "biscuit")
	if not gui.SelectedObject or gui.SelectedObject.Name ~= "Pet_biscuit" then
		reach(gui, press, "Pet_biscuit")
	end
	activate("Pet_biscuit")
	assert(profile.pet == nil, "put away")
	build.close()
end)

check("pad: Boombox opens safely from House Rules, then allows purchase, typing, Play and Stop", function()
	local m, _, _, gui, _, screen, _, step, press = setup()
	m.HudLobby.init({ hold = function() end, toast = function() end })
	local function open()
		m.HudTitle.rules({ gui = screen, settings = { volume = 1, voiceVolume = 1, musicVolume = 1, distance = 0.4 }, changed = function() end })
		step()
		reach(gui, press, "AddSong").Activated.fire()
		step()
	end
	open()
	assert(m.requests[1][2] == "boombox" and not m.HudLobby.up(), "without the pass ADD SONG only asks Roblox to sell it")
	press("ButtonB")
	step()
	m.owned.boombox = true
	open()
	local typed = gui.SelectedObject
	assert(typed.Name == "Typed" and typed.Selectable)
	typed.Text = "123456"
	reach(gui, press, "Play").Activated.fire()
	assert(m.requests[2][1] == "song" and m.requests[2][2] == "123456" and m.requests[2][3] == 11)
	reach(gui, press, "Stop").Activated.fire()
	assert(m.requests[3][1] == "song" and m.requests[3][2] == nil)
	press("ButtonB")
	step()
	assert(gui.SelectedObject == nil and m.Input.inPlay())
end)

check("pad: rebuilding the title behind the picker keeps focus on the picker", function()
	local m, _, _, gui, _, screen, _, step, press = setup()
	m.HudLobby.init({ hold = function() end })
	local played = 0
	m.Lobby.ask = function() return nil, "Still loading" end
	m.HudLobby.slots(function() played += 1 end)
	step()
	m.HudTitle.new({ gui = screen, profile = function() return {} end, day = function() end, order = function() end, choose = function() end })
	step()
	assert(gui.SelectedObject.Name ~= "PunchIn")
	reach(gui, press, "Continue").Activated.fire()
	assert(played == 1 and not m.HudLobby.up())
end)

check("pad: mode icons select the matching mode", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	m.HudLobby.init({ hold = function() end })
	local selected
	m.Lobby.ask = function(kind, arg) if kind == "mode" then selected = arg end end
	m.HudLobby.together()
	step()
	local button = reach(gui, press, "Mode_compete")
	button.SelectionGained.fire()
	assert(selected ~= "compete", "focus changed the mode")
	button.Activated.fire()
	assert(selected == "compete")
	selected = nil
	reach(gui, press, "Mode_coop").Activated.fire()
	assert(selected == nil, "alone is Co-op already")
end)

check("pad: the host kicks a guest only after a confirm that starts on the safe key", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	m.HudLobby.init({ hold = function() end, toast = function() end })
	local crew, kicked = { { id = 1, name = "Me", seat = 1 }, { id = 2, name = "Pip", seat = 2 }, { id = 3, name = "Sam", seat = 3 } }, nil
	m.Lobby.crew = function() return crew end
	m.Lobby.member = function(id) for _, p in crew do if p.id == id then return p end end return nil end
	m.Lobby.ask = function(kind, arg)
		if kind == "kick" then
			kicked = arg
			table.remove(crew, 3)
			return true, "Sam was removed."
		end
		return nil
	end
	m.HudLobby.together()
	step()
	reach(gui, press, "Kick3").Activated.fire()
	assert(not kicked and gui.SelectedObject.Name == "Stay", "asked first, on GO BACK")
	gui.SelectedObject.Activated.fire()
	assert(not kicked)
	reach(gui, press, "Kick3").Activated.fire()
	reach(gui, press, "Kick").Activated.fire()
	assert(kicked == 3)
	reach(gui, press, "Kick2")
	m.Lobby.hosting = function() return false end
	m.HudLobby.refresh()
	assert(not m.HudLobby.sheet.current().page:FindFirstChild("Kick2", true), "a guest has no such key")
end)

check("pad: a failed save switch can be retried, and only success punches in", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	m.HudLobby.init({ hold = function() end })
	local played, requests = 0, 0
	m.Lobby.ask = function(kind, n)
		if kind == "slots" then return { at = 1, list = table.create(4, false) } end
		assert(kind == "slot" and n == 3)
		requests += 1
		return requests == 2, "Try again"
	end
	m.HudLobby.slots(function() played += 1 end)
	step()
	reach(gui, press, "Slot3").Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "Back" and requests == 0, "an empty slot asks first, and starts on the way out")
	gui.SelectedObject.Activated.fire()
	step()
	reach(gui, press, "Slot3").Activated.fire()
	step()
	local start = reach(gui, press, "Fresh")
	start.Activated.fire()
	assert(m.HudLobby.up() and played == 0)
	start.Activated.fire()
	assert(not m.HudLobby.up() and played == 1)
end)

check("pad: deleting a save asks first, and keeping it asks the server nothing", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	m.HudLobby.init({ hold = function() end, toast = function() end })
	local deleted = {}
	local line = { tier = 1, day = 3, cash = 10 }
	m.Lobby.ask = function(kind, n)
		if kind == "slots" then return { at = 1, list = { line, line, false, false } } end
		assert(kind == "delete", kind)
		table.insert(deleted, n)
		return true
	end
	m.HudLobby.slots()
	step()
	reach(gui, press, "Delete2").Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "Keep" and #deleted == 0, "the safe key first")
	gui.SelectedObject.Activated.fire()
	step()
	reach(gui, press, "Delete2").Activated.fire()
	step()
	reach(gui, press, "Destroy").Activated.fire()
	step()
	assert(#deleted == 1 and deleted[1] == 2)
end)

check("pad: the song title mutes and restores that song only", function()
	local m, _, _, gui, _, screen, _, step, press = setup()
	local changes, settings = 0, { volume = 1, voiceVolume = 1, musicVolume = 1, distance = 0.4, music_dump = true, music_clean = true }
	m.HudTitle.rules({ gui = screen, settings = settings, changed = function() changes += 1 end })
	step()
	local track = reach(gui, press, "music_dump")
	track.Activated.fire()
	assert(not settings.music_dump and settings.music_clean and changes == 1)
	track.Activated.fire()
	assert(settings.music_dump and changes == 2)
end)

check("pad: save pass and slots 5-8 can be reached without defaulting to a purchase", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	m.HudLobby.init({ hold = function() end, toast = function() end })
	local selected
	m.Lobby.ask = function(kind, arg)
		if kind == "slots" then return { at = 1, list = table.create(if m.owned.moreSlots then 8 else 4, false) } end
		if kind == "slot" then selected = arg return true end
	end
	m.HudLobby.slots()
	step()
	assert(gui.SelectedObject.Name == "Close")
	reach(gui, press, "Next").Activated.fire()
	step()
	reach(gui, press, "Slot5").Activated.fire()
	assert(m.requests[1][2] == "moreSlots", "a locked save offers the pass")
	press("ButtonB")
	step()
	m.owned.moreSlots = true
	m.HudLobby.slots()
	step()
	reach(gui, press, "Next").Activated.fire()
	step()
	for n = 5, 8 do reach(gui, press, "Slot" .. n) end
	gui.SelectedObject.Activated.fire()
	step()
	reach(gui, press, "Fresh").Activated.fire()
	step()
	assert(selected == 8 and m.Input.inPlay())
end)

check("pad: Compete photo reveal, scores and Next return the right ticket", function()
	local m, _, _, gui, _, _, _, step, press = setup()
	local ready
	m.Lobby.ask = function(kind, ticket) if kind == "ready" then ready = ticket end end
	m.HudLobby.init({ hold = function() end, toast = function() end, free = function() return true end })
	m.HudLobby.duel({ ticket = 35, winner = 1, rows = {
		{ id = 1, name = "A", total = 90, steps = {}, secs = 10 },
		{ id = 2, name = "B", total = 80, steps = {}, secs = 20 },
	} })
	step()
	assert(gui.SelectedObject.Name == "Next")
	reach(gui, press, "Scores").Activated.fire()
	step()
	assert(gui.SelectedObject.Name == "Next" and not ready)
	gui.SelectedObject.Activated.fire()
	step()
	assert(ready == 35 and m.Input.inPlay())
end)

check("pad: an affordable supply upgrade can be ordered and focus returns after the show", function()
	local m, _, _, gui, _, screen, _, step = setup()
	local bought
	local profile = { unlocked = { starter = true }, day = 2, cash = 10000, closingSeen = true }
	local day = m.HudDay.card({ gui = screen, data = { n = 1, visits = {}, served = 1 }, profile = function() return profile end,
		buy = function(id) bought = id end, onNext = function() end, opensAt = function() end, onClose = function() end })
	step()
	gui.SelectedObject.Activated.fire()
	step()
	gui.SelectedObject = gui.SelectedObject.NextSelectionUp
	step()
	gui.SelectedObject.Activated.fire()
	assert(bought and Config.UNLOCK_BY_ID[bought], "ordered the first supply")
	screen.Enabled = false
	step()
	assert(gui.SelectedObject == nil)
	day.refresh()
	screen.Enabled = true
	step()
	assert(gui.SelectedObject and gui.SelectedObject.Name ~= "NEXT DAY")
	local crate = screen:FindFirstChild(bought, true)
	gui.SelectedObject = crate
	step()
	profile.unlocked[bought] = true
	day.refresh()
	step()
	assert(Config.UNLOCK_BY_ID[gui.SelectedObject.Name], "still among the crates after buying one")
end)

check("client/CashPrompt: the smallest pack that covers it, one window at a time, never in Compete, a lesson or a test slot", function()
	local packs = Config.CASH_PACKS
	for i = 2, #packs do assert(packs[i].cash > packs[i - 1].cash, "the packs go up") end
	for short, i in { [1] = 1, [250] = 1, [251] = 2, [700] = 2, [701] = 3, [2000] = 3, [2001] = 4, [5000] = 4, [9999] = 4 } do
		assert(Config.cashPack(short) == packs[i], "$" .. short)
		local m = setup()
		local line = m.CashPrompt.offer(short)
		assert(#m.market.windows == 1 and m.market.windows[1] == packs[i].product and line:find(packs[i].name, 1, true), "the window and its reason")
	end
	local m = setup()
	local now, offer, windows, over = 100, m.CashPrompt.offer, m.market.windows, m.market.PromptProductPurchaseFinished
	m.env.os = { clock = function() return now end }
	assert(not offer(nil) and not offer(0) and #windows == 0, "something else was in the way")
	m.market.down = true
	assert(not offer(10) and #windows == 0, "no price: no window")
	m.market.down, m.market.closed = nil, true
	assert(not offer(10) and #windows == 0, "not for sale")
	m.market.closed = nil
	local mode = m.Lobby.mode
	m.Lobby.mode = function() return "compete" end
	assert(not offer(10))
	m.Lobby.mode, m.Lobby.watch = mode, true
	assert(not offer(10))
	m.Lobby.watch, m.attributes.TestingSalon = nil, true
	assert(not offer(10))
	m.attributes.TestingSalon, m.CashPrompt.lesson = nil, function() return true end
	assert(not offer(10) and #windows == 0)
	m.CashPrompt.lesson = function() return false end
	assert(offer(10) and not offer(10) and #windows == 1, "a double tap")
	over.fire(1, windows[1], false)
	assert(offer(10) and #windows == 2, "closed unpaid: another press may ask again")
	over.fire(1, windows[1], true)
	assert(not offer(10) and #windows == 2, "paid: the cash is on its way")
	now += 16
	assert(offer(10) and #windows == 3)
end)

check("server rules: missing cash is only told when nothing else is in the way", function()
	local MC, Repairs, F, Pets = loaded["shared/MetaConfig"], loaded["shared/Repairs"], loaded["shared/Furnishings"], loaded["shared/Pets"]
	local meta, early, plain = { owned = {} }, nil, nil
	for _, it in MC.ITEMS do
		if not (it.pass or it.staff or it.book or it.price == 0) then
			if (it.served or 0) > 0 then early = early or it else plain = plain or it end
		end
	end
	assert(select(3, MC.canBuy(meta, 0, early.id, 0)) == 0, "too early")
	assert(select(3, MC.canBuy(meta, 0, early.id, early.served)) == early.price)
	assert(select(3, MC.canBuy(meta, plain.price - 1, plain.id, 0)) == 1)
	assert(select(3, Repairs.buy({ cash = 0 }, "mold", 1)) == Repairs.BY_ID.mold.price and not select(3, Repairs.buy({ cash = 0, repairs = { mold = true } }, "mold", 1)))
	for box, price in { little = F.boxById.little.price, pet = Pets.BOX.price } do
		local arg = { action = "open", box = box, revision = 0 }
		local ok, _, short = F.request({ cash = 1 }, nil, 1, arg, nil, true)
		assert(not ok and short == price - 1, box)
		assert(not select(3, F.request({ cash = 1 }, nil, 1, arg, nil, false)), "not sold to them: " .. box)
	end
	local all = {}
	for _, pet in Pets.items do all[pet.id] = true end
	assert(not select(3, F.request({ cash = 1, pets = all }, nil, 1, { action = "open", box = "pet", revision = 0 }, nil, true)), "every pet")
end)

check("pad: a key they cannot afford yet can be reached and pressed: the truck, the licence, a gift box", function()
	local m, _, _, gui, _, screen, _, step, press = setup()
	local bought, touring
	local profile = { unlocked = { starter = true }, day = 2, cash = 0, closingSeen = true }
	m.HudDay.card({ gui = screen, data = { n = 1, visits = {}, served = 1 }, profile = function() return profile end,
		buy = function(id, tour) bought, touring = id, tour end, onNext = function() end, opensAt = function() end, onClose = function() end })
	step()
	gui.SelectedObject.Activated.fire()
	step()
	local crate = gui.SelectedObject.NextSelectionUp
	assert(crate.Selectable and Config.UNLOCK_BY_ID[crate.Name], "past the crates to INVITE")
	crate.Activated.fire()
	assert(bought == crate.Name and touring == false)

	m, _, _, gui, _, screen, _, step, press = setup()
	profile = { unlocked = {}, day = 60, cash = Config.FRANCHISE.fee - 40, served = 500 }
	for _, u in Config.UNLOCKS do profile.unlocked[u.id] = true end
	local short
	local book = m.HudShop.new({ gui = screen, pocket = false, profile = function() return profile end, onClose = function() end,
		buy = function() error("ordered") end, franchise = function() error("the unlocks were sold") end, short = function(n) short = n end })
	book.show("franchise")
	step()
	reach(gui, press, "ORDER").Activated.fire()
	assert(short == 40, "the licence says what is missing and orders nothing")

	m, _, _, gui, _, screen, _, step, press = setup()
	local F, build = loaded["shared/Furnishings"], m.HudBuild
	profile = { builderSeen = true, cash = 1, stamps = 0, furniture = {}, placed = {}, pets = {} }
	m.Lobby.shared, m.Lobby.id, m.attributes.GiftBoxes = { furniture = F.layout({}, {}) }, 8, true
	local says = {}
	local text = m.Ui.text
	m.Ui.text = function(p)
		says[p.Text or ""] = true
		return text(p)
	end
	m.Net.get = function()
		return { Request = { InvokeServer = function(_, _, arg)
			return F.request(profile, nil, 1, arg, nil, true)
		end } }
	end
	build.profile(profile)
	assert(build.open())
	step()
	reach(gui, press, "GiftBoxes").Activated.fire()
	step()
	reach(gui, press, "Box1").Activated.fire()
	step()
	local need = F.boxById.little.price - 1
	local pack = Config.cashPack(need)
	assert(#m.market.windows == 1 and m.market.windows[1] == pack.product and profile.cash == 1, "one window, nothing taken")
	local line = m.Ui.format("", "Need %s more. %s adds %s.", m.Ui.money(need), pack.name, m.Ui.money(pack.cash))
	assert(says[line] and reach(gui, press, "Box1"), "the reason is on the counter, and they are still at it")
	build.close()
end)

check("pad: a page drawn again keeps the pad where it was, and buttons go by the pad's own names", function()
	local m, _, user, gui, _, screen, new, step = setup()
	local root = new("Frame", { Parent = screen })
	local function key(name, y)
		local k = new("TextButton", { Parent = root, Name = name })
		k.AbsolutePosition = Vector2.new(0, y)
		return k
	end
	local tab, far, old = key("Tab", 0), key("Far", 100), key("Row", 300)
	m.PadFocus.menu(root, nil, tab)
	step()
	assert(gui.SelectedObject == tab and far)
	gui.SelectedObject = old
	step()
	old:Destroy()
	gui.SelectedObject = nil
	local again = key("Row", 0) -- (laid out only by the next frame)
	step()
	again.AbsolutePosition = Vector2.new(0, 290)
	step()
	assert(gui.SelectedObject == again)
	assert(m.Input.label("ButtonR2") == "RT" and m.Input.label("ButtonSelect") == "View" and m.Input.names().fringe == "A")
	user.sony = true
	assert(m.Input.label("ButtonR2") == "R2" and m.Input.names().fringe == "Cross")
end)

check("pad: the catalogue starts on Close and HQ offers both ways to get a Time Stone", function()
	for _, pocket in { false, true } do
		local m, _, _, gui, _, screen, _, step, press = setup()
		local order
		local profile = { unlocked = { starter = true }, day = 2, cash = Config.TIME_STONE.price }
		local shop = m.HudShop.new({ gui = screen, pocket = pocket, profile = function() return profile end,
			buy = function(id) order = id end, onClose = function() end })
		shop.show()
		step()
		gui.SelectedObject.Activated.fire()
		step()
		assert(not shop.open and not order and #m.requests == 0 and m.Input.inPlay())
		shop.show()
		step()
		reach(gui, press, "Section_hq").Activated.fire()
		if pocket then press("ButtonR1") end
		step()
		reach(gui, press, "Pass").Activated.fire()
		assert(m.requests[1][2] == "timeStone" and not order)
		reach(gui, press, "ORDER").Activated.fire()
		assert(order == Config.TIME_STONE.id and #m.requests == 1)
		press("ButtonB")
		step()
		assert(m.Input.inPlay() and not shop.open)
		-- The counter goes straight to the stone. No charge or Roblox prompt just for looking.
		order = nil
		shop.show(Config.TIME_STONE.id)
		step()
		assert(reach(gui, press, "Pass") and reach(gui, press, "ORDER"))
		assert(not order and #m.requests == 1)
		press("ButtonB")
		step()
		assert(m.Input.inPlay() and not shop.open)
	end
end)
