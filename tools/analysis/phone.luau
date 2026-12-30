-- Executed after tools/art/preview.luau's GUI shim by phone.py. Check actual module-created widgets, not
-- a second copy of their offsets. Static layout only: no font rasterization, hit testing or tween overshoot.
local noop = function() end
local guiObjects = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, TextBox = true }
function Inst:IsA(class)
	return self.ClassName == class or (class == "GuiObject" and guiObjects[self.ClassName] == true)
end
function Inst:GetPropertyChangedSignal(key)
	if key == "Visible" then
		self.visibleChanged = self.visibleChanged or signal()
		return self.visibleChanged
	end
	return signal()
end
function Inst:GetAttributeChangedSignal() return signal() end
function Inst:WaitForChild(k) return self:FindFirstChild(k) end
function Inst:GetGuiObjectsAtPosition() return {} end
function Inst:GetState() return nil end
for _, event in {"MouseButton1Down", "MouseButton1Up", "Focused", "FocusLost", "Pressed", "ReturnPressedFromOnScreenKeyboard", "TouchLongPress"} do
	EVENTS[event] = 1
end
v2Mt.__mul = function(a, n) return V2.new(a.X * n, a.Y * n) end
v2Mt.__div = function(a, n) return V2.new(a.X / n, a.Y / n) end
v2Mt.__add = function(a, b) return V2.new(a.X + b.X, a.Y + b.Y) end
v2Mt.__index.Lerp = function(a, b, t) return V2.new(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
env.ColorSequence, env.ColorSequenceKeypoint = plain("ColorSequence"), plain("ColorSequenceKeypoint")
env.Enum.RenderPriority.Camera.Value = 200
env.Random = { new = function() return { NextInteger = function(_, lo) return lo end, NextNumber = function(_, lo) return lo end } end }
services.UserInputService.PreferredInput = Enum.PreferredInput.Touch
services.UserInputService.GetPropertyChangedSignal = signal
services.GuiService.GetPropertyChangedSignal = signal
services.UserInputService.GetFocusedTextBox = noop
services.RunService.BindToRenderStep = noop
services.TextService = { GetTextSize = function(_, t, px) return V2.new(#t * px * 0.6, px) end }
services.GuiService.TopbarInset = { Max = V2.new(0, 58) }
local tween = services.TweenService.Create
services.TweenService.Create = function(...)
	local _, o, _, goal = ...
	for i = #tweens, 1, -1 do
		local old = tweens[i]
		if old.o == o and old.goal[next(goal)] ~= nil then table.remove(tweens, i) end
	end
	local t = tween(...)
	t.Cancel = noop
	return t
end
local remoteRoot = node("")
remoteRoot.kids = {}
local inputs = new("Folder")
remoteRoot.FindFirstChild = function(_, name) return if name == "Inputs" then inputs else nil end
remoteRoot.WaitForChild = function(_, name) return if name == "Inputs" then inputs else node(if name == "Shared" then "" else name) end
services.ReplicatedStorage = remoteRoot
-- A ScreenGui is a viewport. Its UIScale scales descendant offsets, not the safe viewport itself.
local index = instMt.__index
instMt.__index = function(o, key)
	if key == "AbsoluteSize" and o.ClassName == "ScreenGui" then return o.Parent.AbsoluteSize end
	if key == "AbsolutePosition" then return V2.zero end
	return index(o, key)
end
c3Mt.__index.ToHex = function() return "ffffff" end
local player = new("Player")
player.UserId = 1
services.Players = { LocalPlayer = player, GetPlayers = function()
	return {player, {UserId = 2, Name = "Somebody", DisplayName = "Jo"}, {UserId = 3, Name = "Another", DisplayName = "Alex"},
		{UserId = 4, Name = "Someone", DisplayName = "Pip"}, {UserId = 5, Name = string.rep("W", 20), DisplayName = string.rep("W", 20)}}
end }
local function find(o, name)
	if o.Name == name then return o end
	for _, k in o.kids do
		local match = find(k, name)
		if match then return match end
	end
end
local function tapLabel(o, text)
	if o.ClassName == "TextLabel" and o.Text == text and o.Name == "Label" then
		o.Parent.Parent.Activated.fire()
		return true
	end
	for _, k in o.kids do
		if tapLabel(k, text) then return true end
	end
	return false
end
local function click(o, name)
	local button = assert(find(o, name), name)
	button.Activated.fire()
end

-- Real Input with a finger starting on the scene. The shim only supplies coordinates and touch events.
local function aim(Input, w, h, top)
	local u = services.UserInputService
	local finger = {Position = V2.new(w/2, h/2)}
	u.TouchStarted.fire(finger, true)
	u.TouchStarted.fire(finger, false)
	Input.update(0.2)
	assert(Input.using and Input.aim.Y == top + h/2, "tap lifted off the tool")
	finger.Position = V2.new(w/2 + 32, h/2)
	u.TouchMoved.fire(finger)
	Input.update(0.2)
	assert(Input.aim.Y == top + h/2 - 56, "moving finger hides the stroke")
	finger.Position = V2.new(w/2, h - 1)
	u.TouchMoved.fire(finger)
	Input.update(0.2)
	assert(Input.aim.Y >= top + h - 2, "finger cannot reach bottom edge")
	u.TouchEnded.fire(finger)
	Input.twoThumb = true
	u.TouchStarted.fire(finger, false)
	Input.update(0.2)
	assert(not Input.using, "aiming alone uses a tool in two-thumb mode")
	u.TouchEnded.fire(finger)
	Input.twoThumb = false
end

-- Phones in landscape. Last three numbers reserve the horizontal cutouts (combined), top bar and home indicator.
-- The 780 case is the field measurement in the project's roblox-ui skill. The others are explicit stress insets.
local devices = {
	{568, 320, 0, 58, 0}, {667, 375, 0, 58, 0}, {780, 360, 95, 58, 22},
	{812, 375, 88, 58, 21}, {844, 390, 94, 58, 21}, {932, 430, 118, 58, 21},
}
local function audit(d, desktop)
	services.UserInputService.PreferredInput = if desktop then Enum.PreferredInput.KeyboardAndMouse else Enum.PreferredInput.Touch
	local w, h = d[1] - d[3], d[2] - d[4] - d[5]
	local pg = new("PlayerGui")
	pg.Name, pg.Parent, pg.Size = "PlayerGui", player, UD2.fromOffset(w, h)
	for _, event in {"TouchStarted", "TouchMoved", "TouchEnded"} do services.UserInputService[event] = signal() end
	services.GuiService.GetGuiInset = function() return V2.new(0, d[4]) end
	local cam = { ViewportSize = V2.new(w, h + d[4]), FieldOfView = 70, GetPropertyChangedSignal = signal,
		WorldToViewportPoint = function(_, p) return p, true end }
	env.workspace = { GetServerTimeNow = function() return 100000 end, CurrentCamera = cam, WaitForChild = function() return { DescendantAdded = signal() } end }
	env.Instance.new = function(kind, parent)
		local o = new(kind)
		o.Parent = parent
		if kind == "ScreenGui" then o.Size = UD2.fromScale(1, 1) end
		return o
	end
	local function load(name) return requireShim(node(name)) end
	local away, many, hosting = false, false, true
	local crew = {{id = 1, name = "You"}, {id = 2, name = "Jo"}, {id = 3, name = "Alex"}, {id = 4, name = "Pip"}}
	local remote = new("Folder")
	local net = { Op = { Parent = remote }, Shop = { OnClientEvent = signal() } }
	local mockOwner, held, furnish = nil, false, nil
	net.Request = { InvokeServer = function(_, kind, arg)
		if kind == "pause" then
			held = arg
			return true
		elseif kind == "dev" and arg == "check" then
			return mockOwner
		elseif kind == "furnish" then
			return furnish(arg)
		end
	end }
	local profile = { day = 5, served = 12, stars = 47, off = {}, unlocked = {starter = true}, decor = {}, cash = 92875 }
	loaded = {
		MeshBuilder = {}, Sfx = { play = noop }, PadFocus = { menu = noop, shortcut = noop, onHud = noop }, PadHints = {}, Music = { song = noop },
		PassKeys = { has = function() return false end, price = function() return "R$ 399" end, changed = function() return {Disconnect = noop} end }, Tools = {}, ToolDefs = {def = noop},
		Street = {}, StreetArt = {}, Seat = {at = noop}, CustomerView = {}, Gait = {}, FxArt = {},
		Logo = { new = noop, unpack = noop }, CardData = { sprites = {} }, Hands = {}, Jewelry = {show = noop}, Quality = { tier = "high" }, Reactions = {},
		CameraRig = { height = function() return 0.5 end, view = function() return if away then "left" else "front" end, revealing = function() return false end },
		Net = { get = function() return net end }, PoreStream = {}, CustomerState = { plugsLeft = function() return 7 end }, BrowCut = { slitsOf = noop },
		Faces = {}, Looks = {}, HudData1 = {}, HudData2 = {}, HudData3 = {},
		Orders = { MAKEUP = table.create(7, {name = "Rose"}), STYLES = {}, KIND_LABEL = {}, KINDS = {}, wantsTutorial = noop,
			guarded = function(id) return id == "clippers" end, nextFresh = noop, jobs = function(o) return o.services end,
			guardSteps = function() return {{guard = 1, guards = {1}, score = 12, place = "Sides"}} end,
			toolsFor = function(state, job)
				if job.kind == "wash" then return {"foam", "rinse"}, if state.soapy then 2 else 1 end
				return {"clippers"}, 1
			end,
			notAsked = function() return {"Wash", "Massage", "Face mask"} end,
			score = function() return {steps = table.create(7, {score = 5})} end, DONE = 90, nextStep = function() return 1, "foam" end, alsoDoes = noop },
		CatalogueArt = { show = noop, prepare = noop },
		Lobby = { shared = {}, stream = function() return 1 end, guests = {}, atDoor = function() return loaded.Lobby.guests[1] end, slot = 1, watch = false, hosting = function() return hosting end, mode = function() return "shop" end, crew = function() return crew end,
			many = function() return many end, ask = function(kind)
				if kind == "slots" then return {at = 1, list = {
					{tier = 1, day = 14, cash = 2000}, {tier = 4, day = 999, cash = 12345678}, false, false,
				}} end
				if kind == "salons" then return table.create(6, {id = 1, tier = 4, mode = "shop", day = 445, host = string.rep("W", 20), uid = -1, people = 4}) end
				if kind == "code" then return {text = "X4WH7P"} end
			end },
	}
	for name in loaded do SOURCES[name] = SOURCES[name] or "" end
	local art = load("HudArt")
	art.face = noop
	art.put = function(props, _, fallback)
		local img = loaded.Ui.new("ImageLabel", props)
		if fallback then fallback(img) end
		return img
	end
	if not desktop then aim(load("Input"), w, h, d[4]) end
	for _, name in {"CardRequest", "CardEvent", "MetaRequest", "MetaEvent"} do
		local o = new("RemoteEvent")
		o.Name, o.Parent, o.OnClientEvent, o.InvokeServer = name, remote, signal(), noop
	end
	remote.CardRequest.InvokeServer = function(_, kind, uid)
		if kind == "get" then
			return { userId = uid, name = string.rep("W", 20), stats = load("Stylist").stats(profile) }
		end
	end
	local Phone, HUD = load("Phone"), load("HUD")
	local Touch, Book, Card, Lobby = load("TouchKeys"), load("MetaUI"), load("StylistCard"), load("HudLobby")
	Touch.init()
	HUD.init()
	loaded.Input.bindButtons(HUD.touchButtons())
	local chosen = 0
	for i = 1, 7 do loaded.Input.on("Guard" .. i, function() chosen = i end) end
	HUD.setProfile(profile)
	Book.init()
	Card.init()
	Card.place("title")
	local ui, modal, lobby = pg.SalonHUD, pg.SalonModal, pg.SalonLobby
	if desktop then
		run(1)
		local order = {name = "Dolores", patience = 100, services = {{kind = "wash", label = "Face Wash"}}}
		HUD.setCustomer({order = order, seed = 123, continued = true}, nil, 1)
		assert(find(modal, "PunchIn").Face.Label.Text == "CONTINUE" and find(modal, "Waiting").Visible)
		click(modal, "PunchIn")
		click(lobby, "Slot1")
		run(1.2)
		assert(not find(modal, "Title") and not Lobby.up(), "resume should enter the salon")
		Card.place("game")
		local kit = {starter = true, wash = true}
		HUD.setUnlocked(kit)
		local ctx = {view = {state = {}}, order = order, held = {id = "foam"}, stone = 0}
		HUD.setCustomer({order = order, seed = 123}, ctx.view, 1)
		HUD.update(0.5, ctx)
		run(1)
		local s = ui.UIScale.Scale
		assert(s < math.clamp(h / 1080, 0.75, 1.3) and s == pg.MetaUI.UIScale.Scale, "desktop HUD scale")
		local root = find(ui, "Paper")
		local swapped, dropped, selected = false, false, nil
		loaded.Input.on("Swap", function() swapped = not swapped end)
		loaded.Input.on("Drop", function() dropped = true end)
		local Station, Config = load("Station"), load("Config")
		loaded.CameraRig.faceView = function(view) away = view ~= "front" end
		Station.init({grab = function(id) selected = id end})
		HUD.on("tool", function(id) Station.fetch(Config.rung(id, kit)) end)
		click(root, "Swap")
		ctx.left = swapped
		HUD.update(0.1, ctx)
		assert(swapped and root.Swap.Face.Left.ImageTransparency == 0, "left hand should light up")
		click(find(root, "Now"), "foam")
		assert(selected == "foam" and not away, "soap should leave the camera on the customer")
		away = true
		click(find(root, "Now"), "rinse")
		assert(selected == "rinse" and not away and not root.Drop.Visible, "washer should bring the camera back")
		ctx.view.state.soapy = true
		ctx.held.id = selected
		HUD.update(0.4, ctx)
		assert(not find(root, "Now").foam and find(root, "Now").rinse, "washer takes over")
		ctx.view.state.soapy, ctx.stone = false, 60
		HUD.update(0.4, ctx)
		assert(find(root, "Now").foam and find(root, "Now").rinse and root.Rewind.Face.Label.Text == "60",
			"rewinding the wash should restore both tools and start the cooldown")
		ctx.stone = 0
		HUD.update(0.1, ctx)
		assert(root.Rewind.Face.Label.Text == "REWIND", "Time Stone ready again")
		local function left(key)
			return w/s * key.Position.X.Scale + key.Position.X.Offset - key.AnchorPoint.X * key.Size.X.Offset
		end
		-- Account for the largest bell pulse and the picture's hover scale together.
		local bell = root.Bell
		local edge = left(bell) - 0.2 * bell.Size.X.Offset
		for _, key in {root.Station, root.Rewind} do
			assert(key.Visible and left(key) + key.Size.X.Offset < edge, "bell covers " .. key.Name)
			assert(left(root.Swap) + root.Swap.Size.X.Offset < left(key) - 20, "swap covers " .. key.Name)
		end
		assert(left(root.Tray) + root.Tray.Size.X.Offset < left(root.Swap) - 37, "tray covers swap")
		for _, a in inputs.SalonContext.kids do
			for _, b in a.kids do
				assert(b.KeyCode ~= Enum.KeyCode.LeftBracket and b.KeyCode ~= Enum.KeyCode.RightBracket, a.Name)
			end
		end
		local panel = root.ToolPanel
		local all = panel.Tools.AllTools
		click(panel, "AllTools")
		local panelBottom = panel.Position.Y.Offset + panel.Size.Y.Offset + all.Position.Y.Offset + all.Size.Y.Offset
		assert(panelBottom < h/s + bell.Position.Y.Offset - bell.Size.Y.Offset * 1.2, "tool grid covers bell")
		click(panel, "Fold")
		assert(not panel.Tools.Visible, "tool tab no longer folds")
		local gauge = pg.SalonOverlay.Squeeze
		HUD.meter(0.5, 0.3, 0.6, "pop")
		assert(gauge.Goal.Text == "POP!" and gauge.Warning.Text == "OUCH")
		HUD.meter(0.5, 0.85, 1, "rinse")
		assert(gauge.Action.Text == "RINSE" and gauge.Goal.Text == "CLEAN!" and gauge.Warning.Text == "", "pop message while washing")
		HUD.meter(nil)
		assert(not gauge.Visible, "stale reading")
		away = true
		HUD.update(0.1, ctx)
		assert(root.Station.Face.Customer.Visible and not root.Station.Face.Label.Visible, "customer icon at bench")
		assert(root.Drop.Visible and not root.Rewind.Visible, "release at the bench")
		assert(left(root.BenchLeft) + root.BenchLeft.Size.X.Offset < left(root.Drop) - 20 and
			left(root.Drop) + root.Drop.Size.X.Offset < left(root.BenchRight), "release covers a bench key")
		click(root, "Drop")
		assert(dropped, "release key should fire Drop")
		assert(left(root.BenchRight) + root.BenchRight.Size.X.Offset < left(root.Swap) - 37, "bench control covers swap")
		print(string.format("%dx%d laptop HUD at %.2f", w, h, s))
		pg:Destroy()
		return
	end
	assert(not services.GuiService.TouchControlsEnabled and pg.ScreenOrientation == Enum.ScreenOrientation.LandscapeSensor)
	for _, g in pg.kids do
		if g.ClassName == "ScreenGui" and g.Name ~= "SalonOverlay" then
			assert(g.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets, g.Name .. " unsafe canvas")
		end
	end
	local checked = 0
	local function check(scene, roots, minimum)
		run(0.6) -- (what has just sprung open is at its size)
		local boxes = {}
		local function walk(o, x, y, pw, ph, s, scroll, pos)
			if not o.Visible or o.ClassName:sub(1, 2) == "UI" then return end
			local size, anchor = o.Size, o.AnchorPoint
			local k = if o.UIScale then o.UIScale.Scale else 1
			if o.ClassName == "ScreenGui" then s *= k k = 1 end
			local dx, dy = (pw * size.X.Scale + s * size.X.Offset) * k, (ph * size.Y.Scale + s * size.Y.Offset) * k
			if pos then
				x, y = x + pos.X, y + pos.Y
			else
				x += pw * o.Position.X.Scale + s * o.Position.X.Offset - anchor.X * dx
				y += ph * o.Position.Y.Scale + s * o.Position.Y.Offset - anchor.Y * dy
			end
			s *= k
			local id = o.Name
			if scene == "title" and id == "Today" then
				-- The clock can reach into the free right side of the top bar.
				assert(y + d[4] >= 0 and (y >= 0 or x >= 240) and x + dx <= w, "today card under system controls")
			end
			if scene == "bench" and id == "Slip" then assert(x + dx <= 0, "bench covered by ticket") return end
			local button = o.ClassName == "TextButton" or o.ClassName == "TextBox" or o.ClassName == "ImageButton"
			local keyLabel = id == "Label" or button or (o.ClassName == "TextLabel" and o.Parent.ClassName == "ImageLabel")
			local fixed = o.ClassName == "TextLabel" and (scene:find("^shop page") or scene:find("keyboard")
				or scene == "decor help" or scene == "slots" or scene == "rules" or scene == "ask"
				or scene == "stylist" or scene == "WRIST" or scene == "TOOLS" or scene == "result" or scene == "closing"
				or scene == "cash" or scene == "truck" or scene == "invite" or scene == "invite guest"
				or scene == "door" or scene == "join" or scene == "watch" or scene == "scores" or scene == "reveal")
			if MEASURE and (keyLabel or fixed) and o.Text and #o.Text > 0 and not o.TextScaled and o.TextSize and dx > 0 and dy > 0 then
				local pad = o.UIPadding
				local width = dx/s - (if pad then pad.PaddingLeft.Offset + pad.PaddingRight.Offset else 0)
				print("label", scene, o.FontFace and o.FontFace.file or "", o.TextSize, width, dy/s,
					if keyLabel then "key" else "copy", if o.TextWrapped then "wrap" else "single", (o.Text:gsub("\n", "\f"):gsub("\t", " ")))
			end
			local hit = button and id ~= "Shade" and id ~= "DayShade" and id ~= "CashShade" and id ~= "Backdrop" and id ~= "Away" and id ~= "Sheet" and id ~= "Paper" and id ~= "Card"
			hit = hit and not (id == "BookKey" and find(pg.MetaUI, "SalonLife").Visible) -- behind the open book and its backdrop
			if hit or id == "Status" or id == "Slip" or id == "Choices" or id == "Spectators" then
				local detail = string.format("%dx%d %s %s (%.1f,%.1f %.1fx%.1f)", w, h, scene, id, x, y, dx, dy)
				if hit then assert(math.min(dx, dy) >= 43.99, "small target " .. detail) end
				if scene == "title" and (id == "Invite" or id == "Friends") then
					local plea = find(modal, "Plea")
					assert(y + dy + 2 < h + (plea.Position.Y.Offset - plea.Size.Y.Offset) * s, "title footer over " .. id)
				end
				local left, top, right, bottom = 0, 0, w, h
				if scroll then
					left, top, right, bottom = scroll[1], scroll[2], scroll[3], scroll[4]
				end
				assert(x >= left-0.1 and x + dx <= right+0.1 and y >= top-0.1 and y + dy <= bottom+0.1, "outside " .. detail)
				local peers = if scroll then scroll[5] else boxes
				for _, a in peers do
					assert(x >= a[3]-0.1 or x+dx <= a[1]+0.1 or y >= a[4]-0.1 or y+dy <= a[2]+0.1, "overlap " .. detail .. " with " .. a[5])
				end
				table.insert(peers, {x, y, x + dx, y + dy, id})
				checked += 1
				if id == "Status" then
					assert(o.Size.X.Offset >= 44 and dy >= 44, "missing room for cash and card actions")
					assert(x > w/2 + d[2]*0.24, "status over default head")
					for _, name in {"Look", "CashKey"} do
						local b = find(o, name)
						assert(math.min(b.Size.X.Offset, b.Size.Y.Offset) >= 44, "small " .. name)
						assert(b.Position.X.Offset + b.Size.X.Offset <= o.Size.X.Offset, "clipped " .. name)
					end
					return
				elseif id == "Slip" then
					assert(o.AutomaticCanvasSize == Enum.AutomaticSize.Y and dy >= (if find(o, "Timer").Visible then 86 else 58), "long ticket clipped")
					local strip = assert(find(o, "Now"))
					assert(strip.Size.Y.Offset >= 44 and dx + strip.Size.X.Offset * s > 44)
					local tab = find(strip, "Fold")
					assert(tab.Size.X.Offset >= 44 and tab.Size.Y.Offset >= 44, "fold target")
					for _, c in find(o, "Steps").kids do
						if c.ClassName == "TextButton" then assert(math.min(c.Size.X.Offset, c.Size.Y.Offset) >= 44, "small tool chip") end
					end
					return
				end
			end
			if o.ClassName == "ScrollingFrame" then
				local canvas = o.CanvasSize or UD2.new()
				dx, dy = math.max(dx, canvas.X.Offset * s), math.max(dy, canvas.Y.Offset * s)
				local sideways = o.AutomaticCanvasSize == Enum.AutomaticSize.X
				scroll = {x, y, if sideways then math.huge else x + dx, if o.AutomaticCanvasSize and not sideways then math.huge else y + dy, {}}
			end
			local list, cursor = o.UIListLayout, 0
			local horizontal = list and list.FillDirection == Enum.FillDirection.Horizontal
			for _, c in o.kids do
				if not c.Visible or c.ClassName:sub(1, 2) == "UI" then continue end
				local at = if list then (if horizontal then V2.new(cursor, 0) else V2.new(0, cursor)) else nil
				walk(c, x, y, dx, dy, s, scroll, at)
				if list then
					local axis = if horizontal then c.Size.X else c.Size.Y
					cursor += (axis.Offset + (list.Padding and list.Padding.Offset or 0)) * s + axis.Scale * (if horizontal then dx else dy)
				end
			end
		end
		local before = checked
		for _, g in roots do walk(g, 0, 0, w, h, 1) end
		assert(checked - before >= minimum, scene .. " missing controls: " .. (checked - before))
	end
	-- The builder with the real catalogue, rules, boxes and keys. No room geometry is drawn here.
	local loose = { env.Vector3, env.CFrame }
	env.Vector3, env.CFrame = REAL.Vector3, REAL.CFrame
	local ghost, room = nil, {}
	loaded.DecorView = { preview = function(piece) ghost = piece end, show = function(l) room.furniture = l end, mark = noop, picture = function() return noop end, unpictured = noop, update = noop, poke = noop }
	loaded.BuildCam = { open = noop, close = noop, update = noop, listen = noop, carry = noop, grid = noop, punch = noop, point = function() return V2.new(w * 0.4, h * 0.5) end, ray = function()
		return { Origin = REAL.Vector3.new(-18, 9, -12.5), Direction = REAL.Vector3.new(0, -1, 0) }
	end }
	SOURCES.DecorView, SOURCES.BuildCam = "", ""
	loaded.Lobby.shared, loaded.Lobby.station = room, function() return 1, 1 end
	local build, F = load("HudBuild"), load("Furnishings")
	local saved = { cash = 500, stamps = 3, furniture = { rabbit_block = 3, waiting_palm = 2, berry_jam = 1, last_appointment = 1 },
		placed = { a1 = { id = "rabbit_block", turn = 0 } } }
	local function refresh()
		build.layout(F.layout({ player }, { [player] = saved }))
		build.profile(saved)
	end
	furnish = function(arg)
		local ok, reply = F.request(saved, room.furniture, player.UserId, arg, { NextInteger = function(_, n) return n end }, true)
		refresh()
		return ok, reply
	end
	refresh()
	local function see(...)
		run(0.6) -- everything has sprung to its size
		check(...)
	end
	assert(build.open())
	local builder = pg.SalonBuilder
	assert(builder.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets)
	see("decor drawer", {builder}, 14)
	if not find(builder, "HowToClose") then click(builder, "Help") end
	see("decor help", {builder}, 15)
	click(builder, "HowToClose")
	click(builder, "GiftBoxes")
	see("gift boxes locked", {builder}, 5)
	player:SetAttribute("GiftBoxes", true)
	click(builder, "Details")
	see("gift odds", {builder}, 2)
	click(builder, "Back")
	see("gift boxes", {builder}, 5)
	click(builder, "Box3")
	see("gift opening", {builder}, 1)
	click(builder, "Skip")
	build.update(1)
	run(1)
	assert(saved.cash == 500 - F.boxById.grand.price)
	see("gift prize", {builder}, 3)
	click(builder, "Keep")
	click(builder, "Item1")
	see("decor in hand", {builder}, 4)
	click(builder, "Turn")
	build.update(0.1)
	assert(ghost.turn == 1 and ghost.ok)
	click(builder, "Place")
	assert(saved.placed[ghost and ghost.to or ""] == nil and find(builder, "Move"))
	see("decor picked", {builder}, 14)
	click(builder, "Move")
	see("decor move", {builder}, 5)
	click(builder, "Cancel")
	click(builder, "Fold")
	see("decor folded", {builder}, 3)
	build.close()
	assert(not ghost and not pg.SalonBuilder)
	env.Vector3, env.CFrame, player.props.GiftBoxes = loose[1], loose[2], nil
	run(1)
	assert(not find(ui, "DecorateKey"), "decor key over phone wallet")
	HUD.setCustomer({order = {name = "Gertrude", patience = 100, services = {{kind = "wash", label = "Moisturizing Treatment"}}}, seed = 122, continued = true}, nil, 1)
	assert(find(modal, "Waiting").Visible and find(modal, "PunchIn").Face.Label.Text == "CONTINUE")
	HUD.toast("The salon is still loading")
	HUD.toast("This is a long title notice that should stay clear of the clock and the Roblox menu.")
	check("title", {modal, pg.StylistCard}, 4)
	local notices = find(modal, "Toasts")
	assert(notices.Visible and #notices.kids == 2 and notices.Position.Y.Offset >= 0, "stacked or obscured title notices")
	assert(notices.Position.X.Offset + notices.Size.X.Offset < 486 - 1920 * (390 / 1080) / 2, "title notice over clock")
	click(modal, "PunchIn")
	check("punch in", {lobby}, 6)
	assert(not find(modal, "Saves") and find(lobby, "Slot1"), "save selection belongs on Punch In")
	click(lobby, "Slot1")
	run(1.2)
	assert(not find(modal, "Title") and not Lobby.up(), "resume should enter the salon")
	HUD.setCustomer(nil, nil, 1) -- switch from the resume preview to a new salon
	loaded.Orders.wantsTutorial = function(p) return p.served == 0 end
	HUD.setProfile({served = 0, cash = 0, day = 1})
	HUD.update(0.1, {})
	assert(find(ui, "Skip").Visible and not find(ui, "ShopKey").Visible, "skip and shop share a key")
	assert(find(ui, "Notice").Text:find("Boop") and not find(ui, "Wallet").Visible, "lesson over wallet")
	HUD.spectators(12) -- the eye stays clear of every key from here on
	assert(find(ui, "Spectators").Visible and find(find(ui, "Spectators"), "Count").Text == "12", "spectator eye")
	check("lesson", {ui, pg.SalonTouch, pg.HandsTouch}, 8)
	HUD.endTutorial()
	HUD.setProfile(profile)
	Card.place("game")
	local info = {seed = 10, order = {name = "Flossie Flo", patience = 100, services = table.create(7, {kind = "wash", label = "Wash"})}}
	info.order.services[2] = {kind = "haircut"}
	local view = {state = {}, headPosition = function() return {X = w / 2, Z = 5.8} end}
	HUD.setCustomer(info, view, 1)
	local ctx = {order = info.order, view = view, guard = 3, held = {id = "clippers"}}
	HUD.setDay({open = true, n = 12, size = 6, done = 2, cash = 75, target = 125})
	local screens = {ui, pg.SalonTouch, pg.HandsTouch, pg.StylistCard, pg.MetaUI}
	local picked
	HUD.on("tool", function(id) picked = id end)
	local strip = find(ui, "Now")
	click(strip, "foam")
	assert(picked == "foam", "current tool")
	click(strip, "rinse")
	assert(picked == "rinse" and strip.rinse.Size.X.Offset >= 44, "next tool")
	view.state.soapy = true
	HUD.update(0.5, ctx)
	assert(strip.rinse and not strip.foam, "rinse becomes the current tool")
	local gloves = find(pg.SalonTouch, "Swap").Face
	assert(gloves.Right.ImageTransparency == 0 and gloves.Left.ImageTransparency == 0.5, "the working glove is lit")
	ctx.left = true
	HUD.update(0.1, ctx)
	assert(gloves.Left.ImageTransparency == 0 and gloves.Right.ImageTransparency == 0.5, "and follows the swap")
	local head = find(find(ui, "Height"), "Head")
	loaded.CameraRig.height = function() return 0 end
	run(0.1)
	local chin = head.Face.Size.Y.Scale
	loaded.CameraRig.height = function() return 1 end
	run(0.1)
	assert(head.Position.Y.Scale == 0 and head.Face.Size.Y.Scale < chin, "looking down shows more crown")
	for _, two in {false, true} do
		if two then
			click(ui, "SettingsKey")
			run(0.2)
			check("pause", {lobby}, 8)
			local tile = find(lobby, "Invite")
			tile.TouchLongPress.fire(nil, Enum.UserInputState.Begin)
			assert(find(pg.Tips, "Tip") and pg.Tips.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets)
			tile.TouchLongPress.fire(nil, Enum.UserInputState.End)
			click(lobby, "Codes")
			check("promo codes", {lobby}, 3)
			local input = find(lobby, "Typed")
			assert(input.AutoLocalize == false, "promo codes must stay literal")
			input.Focused.fire()
			input.Text = string.rep("W", 20)
			assert(not Lobby.sheet.current().side.Visible and not find(lobby, "Clip").Visible and input.Position.Y.Offset <= 8)
			check("promo keyboard", {lobby}, 3)
			input.FocusLost.fire(false)
			assert(find(lobby, "Clip").Visible and Lobby.sheet.current().side.Visible)
			click(lobby, "Close")
			assert(held and not find(lobby, "Developer"), "ordinary player has no dev key")
			net.Shop.OnClientEvent.fire("profile", {meta = load("MetaConfig").new(), served = 12, cash = 1200})
			click(lobby, "Hands")
			local style = find(pg.MetaUI, "SalonLife")
			assert(held and not Lobby.up() and style.Visible, "hands open with timer stopped")
			check("paused hands", {pg.MetaUI}, 6)
			style.Visible = false
			style.visibleChanged.fire()
			run(0.2)
			assert(held and Lobby.up(), "back from hands still paused")
			click(lobby, "Build")
			assert(held and not Lobby.up() and build.isOpen(), "build mode takes over with timer stopped")
			build.close()
			assert(held and Lobby.up(), "back from build still paused")
			click(lobby, "Spectate")
			run(0.2)
			assert(held and find(lobby, "Watch1"))
			Lobby.sheet.close()
			click(lobby, "Resume")
			run(0.2)
			assert(not held)
			mockOwner = { slot = 1, cash = 10000, day = 2, passes = { timeStone = true } }
			click(ui, "SettingsKey")
			run(0.2)
			check("owner pause", {lobby}, 9)
			click(lobby, "Developer")
			check("test slot", {lobby}, 9)
			for _, id in { "Day", "Orders", "Passes" } do
				click(lobby, id)
				check("test " .. id, {lobby}, 7)
				click(lobby, "Back")
			end
			click(lobby, "Back")
			click(lobby, "Rules")
			run(0.6)
			assert(not held)
			assert(find(modal, "AddSong").Visible)
			check("rules", {modal}, 13)
			local tracks = find(modal, "Rules")
			local last = load("Config").MUSIC[#load("Config").MUSIC]
			local song = find(tracks, last.id)
			assert(song.Position.Y.Offset + song.Size.Y.Offset <= tracks.CanvasSize.Y.Offset, "last song below the scroll limit")
			click(modal, "twoThumb")
			Touch.setTwoThumb(true)
			find(modal, "HouseRules"):Destroy()
		end
		for _, id in {"clippers", "blush", "foam"} do
			ctx.held.id = id
			many = id ~= "foam"
			Touch.set(true, false, true, false, 0)
			HUD.update(0.5, ctx)
			run(0.6)
			assert(find(ui, "Chair2").Visible == many, "chair rail state")
			assert(find(ui, "cut1"), "missing guard on ticket")
			assert(find(pg.SalonTouch, "Use").Visible == two, "USE in wrong scheme")
			check(id, screens, 14)
			if id == "clippers" or id == "blush" then
				click(pg.SalonTouch, if id == "clippers" then "Guard5" else "Swatch7")
				run(0.1)
				assert(chosen == (if id == "clippers" then 5 else 7), "last palette tap routed to wrong tool")
			end
		end
	end
	click(ui, "Fold")
	run(0.4)
	assert(not find(ui, "Steps").Visible and find(ui, "Now").Visible, "fold hides the active tool")
	check("folded", screens, 12)
	click(ui, "Fold")
	local signs = load("Gesture")
	signs.init({ hands = {} })
	ctx.held.id = "blush"
	signs.toggle()
	HUD.update(0.5, ctx)
	assert(not find(pg.SalonTouch, "Choices").Visible, "signs over colours")
	check("signs", {ui, pg.SalonTouch, pg.HandsTouch, pg.HandSigns}, 16)
	signs.cancel()
	assert(not Phone.signs and not pg.HandSigns.Enabled, "signs still block bench keys")
	HUD.toast(string.rep("W", 40))
	HUD.update(0.1, ctx)
	for word in find(ui, "Notice").Text:gmatch("%S+") do
		assert(services.TextService:GetTextSize(word, 14).X <= Phone.width, "clipped long name")
	end
	HUD.toast("A long message about serving customers that wraps onto several lines on the smallest phone.")
	HUD.update(0.1, ctx)
	assert(not find(ui, "Wallet").Visible and find(ui, "Status").Visible, "notice competes with cash")
	for action, title in { pop = "SQUEEZE", rinse = "RINSE", peel = "PEEL", towel = "HEAT", pour = "POUR" } do
		HUD.meter(0.5, 0.3, 0.6, action)
		HUD.update(0.1, ctx)
		assert(find(ui, "Notice").Text == title, action .. " meter has wrong label")
	end
	assert(find(ui, "Squeeze").Visible and not find(ui, "Wallet").Visible, "gauge competes with cash")
	HUD.meter(nil)
	ctx.held.id = "cream"
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text == "7 dots left" and not find(pg.SalonOverlay, "DotsLeft").Visible, "dot count over customer")
	view.strip = {p = 0.5, count = 25, pulled = function() return 10 end}
	ctx.held.id = "foam"
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text:find("PORES EMPTIED") and not find(pg.SalonOverlay, "PoresLeft").Visible, "strip count over customer")
	view.strip = nil
	local oldHead = view.headPosition
	view.headPosition = function() return { X = w * 0.65, Z = 1.8 } end
	HUD.update(20, ctx)
	assert(not find(ui, "Status").Visible, "notice over head at zoom")
	view.headPosition = oldHead
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Visible and find(ui, "Notice").Text:find("long message"), "notice expired during close-up")
	for _ = 1, 4 do HUD.update(10, ctx) end
	local looked = false
	Phone.showCard(string.rep("W", 20), function() looked = true end)
	HUD.update(0.1, ctx)
	assert(find(ui, "Look").Visible and not find(ui, "Wallet").Visible, "card over wallet")
	assert(find(ui, "Look").Face.Label.TextScaled, "long name clipped on Look")
	assert(find(ui, "Look").Face.Label.AutoLocalize == false, "stylist name sent to text capture")
	click(ui, "Look")
	assert(looked, "card action did not open")
	ctx.order = {guide = "pimples", services = {{kind = "pimples", label = "Pimple Pop"}}}
	HUD.setCustomer({order = ctx.order, seed = 11}, view, 1)
	for _, id in {"foam", "rinse"} do
		ctx.held.id = id
		HUD.update(0.1, ctx)
		assert(find(ui, "Wallet").Visible, "empty-hand lesson during " .. id)
	end
	ctx.held = nil
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text:find("Pop it!"), "empty-hand lesson did not come back")
	HUD.endTutorial()
	ctx.order, ctx.held = info.order, {id = "foam"}
	HUD.setCustomer(info, view, 1)
	net.Shop.OnClientEvent.fire("profile", {meta = load("MetaConfig").new(), served = 12, cash = 1200})
	click(pg.MetaUI, "BookKey")
	run(0.6)
	for _, tab in {"GOALS", "REGULARS", "BOOK", "BOARDS", "STYLE", "WRIST", "RINGS", "TOOLS", "HANDS"} do
		assert(tapLabel(find(pg.MetaUI, "SalonLife"), tab), "missing " .. tab)
		check(tab, {pg.MetaUI}, 6)
	end
	-- A price in the list only puts its thing on the counter; BUY is there.
	local life = find(pg.MetaUI, "SalonLife")
	assert(tapLabel(life, "TOOLS"), "tools shelf")
	run(0.6)
	local asked, told = false, loaded.Phone.tell
	loaded.Phone.tell = function() asked = true end -- (no server here: a purchase is answered with a note)
	assert(tapLabel(life, "$250"), "no price in the list")
	run(0.6)
	local buy = find(life, "Buy")
	assert(not asked and buy.Visible and find(buy, "Label").Text == "BUY $250", "a row bought something, or the counter does not sell it")
	buy.Activated.fire()
	run(0.2)
	assert(asked, "BUY on the counter does nothing")
	loaded.Phone.tell = told
	find(pg.MetaUI, "SalonLife").Visible = false
	click(pg.StylistCard, "CardKey")
	run(0.6)
	check("stylist", {pg.StylistCard}, 16)
	local badges = find(pg.StylistCard, "BadgeList")
	assert(badges and badges.CanvasSize.X.Offset > badges.Parent.Size.X.Offset)
	click(badges, "chain_reaction")
	assert(find(badges.Parent, "Hint").Text:find("Chain Reaction"), "last badge unreachable")
	Card.close()
	away = true
	Touch.set(false, false, false, true)
	assert(Touch.button.Customer.Visible and Touch.button.Text == "", "tap the customer to return")
	HUD.update(0.5, ctx)
	run(0.5)
	check("bench", screens, 10)
	assert(not find(ui, "Height").Visible and not find(pg.SalonTouch, "Zoom").Visible, "bench controls over tier plates")
	assert(not find(ui, "Wallet").Parent.Visible and not find(ui, "Ticket").Visible, "counter covered by wallet or ticket")
	HUD.showStone()
	run(1)
	assert(find(modal, "Pass"), "counter did not open the Time Stone page")
	check("counter offer", {modal}, 5)
	click(modal, "Shade")
	away = false
	HUD.update(0.1, ctx)
	run(0.5)
	assert(find(ui, "Height").Visible and find(pg.SalonTouch, "Zoom").Visible, "customer controls not restored")
	assert(Phone.clear(cam, view:headPosition(), 192 * Phone.scale(V2.new(w, h))), "normal notice over head")
	assert(not Phone.clear(cam, {X = w * 0.64, Z = 2}, 192 * Phone.scale(V2.new(w, h))), "close-up notice over head")
	local H = {gui = modal, pocket = true, settings = HUD.settings, profile = function() return profile end,
		opensAt = function() return clock + 36 end, data = {n = 2, target = 50, cash = 42, visits = {4, 4}, best = {name = "Backflip Barry", stars = 4, total = 89}}, onClose = noop, onNext = noop}
	for _, scene in {"ask", "cash", "catalogue", "result", "closing"} do
		modal:ClearAllChildren()
		loaded.Ui.scaleOf(modal).Scale = Phone.paper(V2.new(w, h))
		if scene == "ask" then load("HudTitle").ask(H)
		elseif scene == "cash" then load("HudCash").new(H).show()
		elseif scene == "catalogue" then load("HudShop").new(H).show()
		elseif scene == "result" then load("HudCover").new(H).show({order = info.order, cash = 12345678, result = {total = 100, stars = 5, line = "Looks great!", cash = 29, tip = 5, steps = table.create(8, {label = "Pimple Popping", score = 100}), lost = table.create(3, {label = "Not ordered", points = 5})}})
		else load("HudDay").card(H) end
		run(if scene == "result" then 14 elseif scene == "closing" then 4 else 1.5)
		check(scene, {modal}, if scene == "closing" or scene == "result" then 2 else 3)
		if scene == "result" then
			local receipt = find(modal, "Receipt")
			local list = receipt.Face:FindFirstChildOfClass("Frame")
			local height = list.UIPadding.PaddingTop.Offset + list.UIPadding.PaddingBottom.Offset
			for _, child in list.kids do
				if child:IsA("GuiObject") and child.Visible then
					height += child.Size.Y.Offset + list.UIListLayout.Padding.Offset
				end
			end
			assert(height > 300 and (receipt.Position.Y.Offset + height + 11) * modal.UIScale.Scale <= h, "receipt clips its tear")
		elseif scene == "cash" then
			click(modal, "Gift")
			check("send gift", {lobby}, 16)
			local input = find(lobby, "Typed")
			input.Text = string.rep("W", 20)
			input.Focused.fire()
			assert(not Lobby.sheet.current().side.Visible and input.Position.Y.Offset + input.Size.Y.Offset <= 120)
			check("gift keyboard", {lobby}, 16)
			input.FocusLost.fire(false)
			click(lobby, "Person3")
			click(lobby, "Gift5")
			check("gift selected", {lobby}, 13)
			click(lobby, "Close")
		elseif scene == "catalogue" then
			local tab = find(modal, "Section_cuts")
			tab.MouseEnter.fire()
			check("raised shop tab", {modal}, 3)
			tab.MouseLeave.fire()
			assert(tab.ZIndex >= 40 and tab.Position.Y.Offset + tab.Size.Y.Offset > 0, "tabs stand on the book's edge, in front of its boards (38, 39)")
			-- Start at the first section and inspect every item's copy and buttons.
			tab.Activated.fire()
			run(1)
			local count = tonumber(find(modal, "PageNumber").Text:match("/ (%d+)"))
			for i = 1, count do
				check("shop page " .. i, {modal}, 3)
				assert(tonumber(find(modal, "PageNumber").Text:match("^%d+")) == i, "missed a catalogue page")
				if i < count then click(modal, "NextPage") end
			end
			click(modal, "Section_hq")
			run(1)
			click(modal, "NextPage")
			run(1)
			assert(find(modal, "Pass"), "missing Time Stone pass")
			check("Time Stone", {modal}, 5)
		end
		if scene == "closing" then
			services.UserInputService.InputBegan.fire({KeyCode = Enum.KeyCode.Return})
			run(1)
			check("truck", {modal}, 3)
		end
	end
	Lobby.slots()
	check("slots", {lobby}, 8)
	click(lobby, "Delete2")
	check("confirm delete", {lobby}, 3)
	click(lobby, "Keep")
	click(lobby, "Slot3")
	check("confirm fresh", {lobby}, 3)
	click(lobby, "Back")
	click(lobby, "Next")
	assert(find(lobby, "Slot8"))
	check("extra slots", {lobby}, 6)
	local box = load("HudBoombox")
	loaded.PassKeys.has = function(pass) return pass == "boombox" end
	box.open()
	check("Boombox", {lobby}, 4)
	box.song({id = 1, name = string.rep("A very long title ", 6), by = string.rep("W", 20)})
	check("Boombox playing", {lobby}, 4)
	local typed = find(lobby, "Typed")
	typed.Focused.fire()
	assert(typed.Parent.ZIndex > 6 and typed.Position.Y.Offset + typed.Size.Y.Offset <= 120, "Boombox obscured by keyboard")
	check("Boombox keyboard", {lobby}, 4)
	typed.FocusLost.fire(false)
	assert(typed.Parent.ZIndex == 3 and typed.Position.Y.Offset >= 150)
	Lobby.together()
	check("invite", {lobby}, 7)
	assert(find(lobby, "SalonCode").AutoLocalize == false, "invite code sent to text capture")
	Lobby.sheet.current().switch = load("Modes").BY_ID.compete
	Lobby.sheet.fill()
	check("change mode", {lobby}, 3)
	click(lobby, "Next")
	hosting = false
	Lobby.together()
	check("invite guest", {lobby}, 6)
	hosting = true
	click(lobby, "Code")
	check("join", {lobby}, 3)
	local code = find(lobby, "Typed")
	assert(code.AutoLocalize == false, "join codes must stay literal")
	code.Focused.fire()
	code.Text = "WWWWWWWWWWWW"
	assert(code.Parent.ZIndex > 6 and code.Position.Y.Offset + code.Size.Y.Offset <= 120, "code obscured by heading or keyboard")
	check("keyboard", {lobby}, 3)
	code.FocusLost.fire(false)
	assert(code.Parent.ZIndex == 3 and code.Position.Y.Offset >= 150, "code covers heading")
	Lobby.salons()
	check("salons", {lobby}, 2)
	local marks = {}
	for _, kind in {"haircut", "moisturize", "massage", "makeup", "teeth", "brows", "pores"} do
		table.insert(marks, {kind = kind, score = 100})
	end
	Lobby.duel({winner = 2, rows = {{id = 1, secs = 32, total = 50, steps = marks},
		{id = 2, name = string.rep("W", 20), secs = 124, total = 100, steps = marks},
		{id = 3, name = "Alex", secs = 0, total = 0, steps = {}, out = "left"}}})
	run(3)
	check("reveal", {lobby}, 4)
	click(lobby, "Scores")
	check("scores", {lobby}, 3)
	click(lobby, "Close")
	Lobby.push("knock", "Waiting for a reply")
	HUD.update(0.5, ctx)
	check("knock", {lobby, ui, pg.HandsTouch, pg.SalonTouch}, 10)
	Lobby.push("answer", false)
	Lobby.push("ask", {name = string.rep("W", 20), id = 2, tag = string.rep("W", 20)})
	assert(lobby.DisplayOrder < modal.DisplayOrder, "door covers paperwork")
	HUD.update(0.5, ctx)
	assert(not find(ui, "Ticket").Visible, "door covers ticket")
	check("door", {lobby, ui, pg.HandsTouch, pg.SalonTouch}, 12)
	Lobby.push("asked", 2)
	loaded.Lobby.watch = true
	Lobby.refresh()
	check("watch", {lobby}, 3)
	-- The intro can be skipped anywhere. Its full-bleed ScreenGui uses the raw viewport for its label.
	env.workspace.WaitForChild = noop
	local intro = load("Intro")
	intro.start(noop)
	intro.play(noop)
	local skip = assert(pg.SalonIntro:FindFirstChildOfClass("TextLabel"))
	assert(skip.Text == "tap to skip" and skip.Size.X.Offset <= w and -skip.Position.Y.Offset >= d[5], "skip under cutout")
	print(string.format("%dx%d -> %dx%d safe: %d rectangles", d[1], d[2], w, h, checked))
	pg:Destroy()
	timers, tweens, preRender.list = {}, {}, {}
	services.UserInputService.InputBegan.list = {}
end
for _, d in devices do audit(d) end
for _, size in {{1024, 768}, {1280, 720}, {1366, 768}, {1397, 1075}, {1920, 1080}} do
	audit({size[1], size[2], 0, 0, 0}, true)
end
