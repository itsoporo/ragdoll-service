-- Executed after tools/art/preview.luau's GUI shim by phone.py. Check actual module-created widgets, not
-- a second copy of their offsets. Static layout only: no font rasterization, hit testing or tween overshoot.
local noop = function() end
do -- the lesson tables are local to HUD: the walk through every guide (walkGuides) needs them
	local n
	SOURCES.HUD, n = SOURCES.HUD:gsub("return HUD%s*$", "HUD.lesson = { guides = GUIDES, loans = LOANS, first = FIRST, noPointer = NO_POINTER, state = tutorial, L = function() return L end, ring = ring, word = ringWord, bars = arrowBars, spray = sprayRing, go = goTo, steps = function() return TUTORIAL end, set = function(steps) TUTORIAL, tutorial.active = steps, true end }\nreturn HUD\n")
	assert(n == 1, "HUD no longer ends with its return")
end
local guiObjects = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, TextBox = true }
function Inst:IsA(class)
	return self.ClassName == class or (class == "GuiObject" and guiObjects[self.ClassName] == true) or (class == "BasePart" and self.ClassName == "Part")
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
local flat = v2Mt.__index
v2Mt.__index = function(v, key) return if key == "Unit" then V2.new(v.X / v.Magnitude, v.Y / v.Magnitude) else flat[key] end
flat.Lerp = function(a, b, t) return V2.new(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
ud2Mt.__index.Lerp = function(a, b, t) return UD2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t, a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t) end
env.ColorSequence, env.ColorSequenceKeypoint = plain("ColorSequence"), plain("ColorSequenceKeypoint")
env.Enum.RenderPriority.Camera.Value = 200
env.Random = { new = function() return { NextInteger = function(_, lo) return lo end, NextNumber = function(_, lo) return lo end } end }
services.UserInputService.PreferredInput = Enum.PreferredInput.Touch
services.UserInputService.GetPropertyChangedSignal = signal
services.GuiService.GetPropertyChangedSignal = signal
services.UserInputService.GetFocusedTextBox = noop
services.RunService.BindToRenderStep = noop
services.RunService.IsStudio = function() return true end
services.PolicyService = { GetPolicyInfoForPlayerAsync = function() return { AreAdsAllowed = true } end }
services.AdService = { GetAdAvailabilityNowAsync = function() return { AdAvailabilityResult = Enum.AdAvailabilityResult.IsAvailable } end }
services.TextService = { GetTextSize = function(_, t, px, _, room) -- (wide letters, wrapped)
	local w, most = #t * px * 0.6, if room then room.X else 1e4
	return V2.new(math.min(w, most), px * 1.2 * math.ceil(w / most))
end }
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
-- What the device cuts off, and how far a ScreenGui reaches past the CoreUISafeInsets area (PlayerGui here), whose corner is AbsolutePosition 0, 0.
-- As measured in Studio on an iPhone 16 Pro, either way up: a camera point is counted from the DeviceSafeInsets corner, `side` right of the None one.
local cut = { side = 0, top = 0, bottom = 0 }
function cut.none(o): (any, any)
	local insets = rawget(o, "props").ScreenInsets
	local all = insets == Enum.ScreenInsets.None
	local top = if all or insets == Enum.ScreenInsets.DeviceSafeInsets then cut.top else 0
	return V2.new(if all then cut.side else 0, top), if all then V2.new(cut.side, cut.bottom) else V2.zero
end
-- Where a mark placed by offset is, as a camera point.
local function onCamera(mark)
	local corner, at = mark.Parent.AbsolutePosition, mark.Position
	return corner.X + at.X.Offset, corner.Y + at.Y.Offset + cut.top
end
-- A ScreenGui is a viewport. Its UIScale scales descendant offsets, not the safe viewport itself.
local index = instMt.__index
instMt.__index = function(o, key)
	if key == "AbsoluteSize" and o.ClassName == "ScreenGui" then
		local core, from, to = o.Parent.AbsoluteSize, cut.none(o)
		return V2.new(core.X + from.X + to.X, core.Y + from.Y + to.Y)
	end
	if key == "AbsolutePosition" and o.ClassName == "ScreenGui" then
		local from = cut.none(o)
		return V2.new(-from.X, -from.Y)
	end
	if key == "AbsolutePosition" then return if o.Name == "Kinds" then V2.new(o.Parent.Parent.AbsoluteSize.X * 0.6, 0) else V2.zero end -- (Kinds: the edge of the drawer)
	if key == "TextBounds" then return o.AbsoluteSize end -- the longest text its label can hold
	return index(o, key)
end
c3Mt.__index.ToHex = function() return "ffffff" end
local player = new("Player")
player.UserId = 1
services.Players = { LocalPlayer = player, GetPlayerByUserId = function(_, id) return if id == player.UserId then player else nil end, GetPlayers = function()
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
	cut.side, cut.top, cut.bottom = d[3] / 2, d[4], d[5]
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
	-- a place in the room; this camera reads it as pixels, so sums leave it where it is
	local function spot3(x, y, z)
		local same = function(at) return at end
		return setmetatable({ X = x, Y = y, Z = z }, { __add = same, __sub = same })
	end
	-- Nose Plugs from the tap to the draining circle: Roblox's window, the wait for the receipt, the plugs up the nose, the clock.
	local function circle(ui, HUD, ctx)
		load("HudPause")
		local nose, left, asked = find(ui, "Plugs"), find(ui, "PlugsLeft"), 0
		local function step(t)
			run(t)
			HUD.update(t, ctx)
		end
		step(0.1)
		assert(nose.Visible and find(nose, "Price").Visible and not left.Visible, "nothing to buy")
		local swell = nose.kids[1]:FindFirstChildOfClass("UIScale")
		load("HudPlugs").sneeze("sneeze", 1.6)
		step(0.1)
		assert(swell.Scale > 1.1, "the bubble swells with the sneeze")
		step(2)
		assert(swell.Scale == 1, "and shrinks back")
		loaded.PassKeys.buy = function(pass) asked += if pass == "nosePlugs" then 1 else 0 end
		click(ui, "Plugs")
		step(0.1)
		assert(asked == 1 and nose.Visible and not find(nose, "Price").Visible, "a tap opens Roblox's window once")
		services.MarketplaceService.PromptProductPurchaseFinished.fire(1, load("Config").PLUGS.product, true)
		step(2)
		assert(nose.Visible and not left.Visible and not find(nose, "Price").Visible, "it waits for the receipt, and nobody pays twice")
		loaded.Lobby.shared.plugs = 100000 + 1800 -- (server/NosePlugs: the receipt is in the account)
		step(0.01)
		step(0.1)
		assert(nose.Visible and find(nose, "plugs_blown").Visible and not left.Visible, "the plugs go up the nose first")
		step(0.2)
		assert(nose.Visible and not find(nose, "plugs_blown").Visible, "the bubble pops")
		step(0.2)
		assert(not nose.Visible and left.Visible and left.UIScale.Scale > 1, "it shrinks into the clock")
		step(1)
		assert(not nose.Visible and left.Visible and left.UIScale.Scale == 1 and find(left, "Time").Text == "30:00", "the clock")
		local function cuts()
			local out = {}
			for _, half in left.kids do
				if half.ClipsDescendants then table.insert(out, find(half, "UIGradient").Rotation) end
			end
			return out[1], out[2]
		end
		local a, b = cuts()
		assert(a == -180 and b == 0, "a whole ring")
		loaded.Lobby.shared.plugs = 100000 + 450
		step(0.1)
		a, b = cuts()
		assert(a == 0 and b == 90 and find(left, "Time").Text == "7:30", "a quarter of it left")
		loaded.Lobby.shared.plugs = 100000 + 60
		step(0.1)
		a, b = cuts()
		assert(a == -180 and b == 0 and find(left, "plugs_last").Visible, "whole again, and red, for the last minute")
		loaded.Lobby.shared.plugs = nil
		step(0.1)
		assert(not left.Visible, "worn off")
		clock += 1800 -- (until then nobody pays again)
		step(0.1)
		assert(nose.Visible and find(nose, "Price").Visible, "for sale again")
	end
	-- The playtime gift from the countdown to the wallet: no press before its time, one while it is asked for, and hidden in lessons and menus.
	local function stayGift(ui, HUD, ctx)
		local gift, net = find(ui, "StayGift"), loaded.Net.get().Daily
		local real, asked, answer = net.InvokeServer, 0, nil
		net.InvokeServer = function(_, action)
			assert(action == "stay")
			asked += 1
			return answer
		end
		local function step(at)
			player:SetAttribute("StayCash", 40)
			player:SetAttribute("StayAt", at)
			run(0.1)
			HUD.update(0.1, ctx)
		end
		step(nil)
		assert(not gift.Visible, "a gift the server knows nothing of")
		step(100000 + 754)
		assert(gift.Visible and find(gift, "Time").Text == "12:34" and find(gift, "Amount").Text == "$40" and not find(gift, "Dot").Visible and not gift.Selectable, "the countdown and what is in it")
		local settled = HUD.settled
		HUD.settled = function() return false end
		step(100000 + 754)
		assert(gift.Visible, "no playtime gift before the shop: the second customer should see it")
		HUD.settled = settled
		click(ui, "StayGift")
		assert(asked == 0, "opened before its time")
		loaded.Lobby.watch = true
		step(100000)
		assert(not gift.Visible, "a gift for a spectator")
		loaded.Lobby.watch = false
		local view = loaded.CameraRig.view
		loaded.CameraRig.view = function() return "left" end
		step(100000)
		assert(not gift.Visible, "a gift over the bench")
		loaded.CameraRig.view = view
		step(100000)
		assert(gift.Visible and gift.Selectable and find(gift, "Time").Text == "CLAIM" and find(gift, "Dot").Visible and find(gift, "Card").BackgroundColor3 == loaded.Ui.C.star, "ready")
		click(ui, "StayGift")
		run(1)
		step(100000)
		assert(asked == 1 and gift.Visible, "refused: it is still there")
		answer = 40
		click(ui, "StayGift")
		click(ui, "StayGift")
		assert(asked == 2, "a double press asks twice")
		run(0.5)
		assert(gift.Visible and find(gift, "Amount").Text == "+$40" and not find(gift, "Time").Visible, "what it paid")
		run(1.2)
		step(nil)
		assert(not gift.Visible, "opened, and still there")
		run(6)
		net.InvokeServer = real
	end
	load("Config").STARTER.off = nil -- shelved in the game; its screens are still checked
	local away, many, hosting = false, false, true
	local scored -- what Orders.score says of every job
	local sent, slotAt = nil, 1
	local crew = {{id = 1, name = "You"}, {id = 2, name = "Jo"}, {id = 3, name = "Alex"}, {id = 4, name = "Pip"}}
	local remote = new("Folder")
	local net = { Op = { Parent = remote }, Shop = { OnClientEvent = signal() } }
	local prompts, checks, opens, response = 0, 0, 0, nil
	player.props.Staff, player.props.StaffGift = false, "none"
	services.TeleportService = { GetTeleportSetting = noop, SetTeleportSetting = noop }
	services.GroupService = { PromptJoinAsync = function()
		prompts += 1
		assert(response, "prompt unavailable")
		return response
	end }
	net.Staff = { InvokeServer = function(_, action)
		if action == "check" then
			checks += 1
			return "missing"
		end
		assert(action == "open" and player.props.StaffGift == "wrapped")
		opens += 1
		player.props.StaffGift = "opened"
		return "opened"
	end }
	-- the punch card: a present waits, and every translated word is long
	local daily = { day = 1, punched = 2, done = false, first = 1234, firstDone = false, streak = 365, from = "reginald",
		goals = table.create(3, { k = "serve", n = 100, c = 88, r = 1234, done = false }), holes = table.create(7, { kind = "stamp", n = 3, cash = 1234 }) }
	daily.holes[1], daily.holes[7] = { kind = "cash", cash = 123456 }, { kind = "item", id = "bracelet_flat_curb" }
	local dailySent = {}
	net.Daily = { InvokeServer = function(_, action)
		table.insert(dailySent, action)
		if action == "punch" then return false end
		if action == "open" then
			if daily.stuck then
				env.task.wait(1)
				return daily, nil, "The door is stuck. Try again in a moment!"
			end
			daily.from = nil
			return daily, { from = "reginald", kind = "treat", n = 1 }
		end
		return daily
	end }
	local mockOwner, held, furnish, devAsked = nil, false, nil, nil
	net.Request = { InvokeServer = function(_, kind, arg)
		if kind == "pause" then
			held = arg
			return true
		elseif kind == "dev" then
			devAsked = arg
			return mockOwner
		elseif kind == "furnish" then
			return furnish(arg)
		end
	end }
	local profile = { day = 5, served = 12, stars = 47, off = {}, unlocked = {starter = true}, decor = {}, cash = 92875 }
	loaded = {
		MeshBuilder = {}, Sfx = { play = noop, has = noop, loop = noop, loopLevel = noop }, PadFocus = { menu = noop, alone = function() return false end, shortcut = noop, onHud = noop }, PadHints = {}, Music = { song = noop, rush = noop },
		PassKeys = { has = function() return false end, price = function() return "R$ 399" end, offered = noop, changed = function() return {Disconnect = noop} end }, Tools = {}, ToolDefs = {def = noop},
		Street = {}, StreetArt = {}, Seat = {at = noop}, CustomerView = {}, Gait = {}, FxArt = {},
		Logo = { new = noop, unpack = noop }, CardData = { sprites = {} }, CardData2 = { sprites = {} }, Hands = {}, Jewelry = {show = noop}, Quality = { tier = "high" }, Reactions = {},
		CameraRig = { height = function() return 0.5 end, view = function() return if away then "left" else "front" end, revealing = function() return false end },
		Net = { get = function() return net end }, PoreStream = {}, CustomerState = { plugsLeft = function() return 7, 0 end, mayRecoat = noop, CUT = { proscissors = true, safetyscissors = true } }, BrowCut = { slitsOf = noop },
		Faces = {}, Looks = {}, HudData1 = {}, HudData2 = {}, HudData3 = {}, PlugsData = {},
		Orders = { MAKEUP = table.create(7, {name = "Rose"}), STYLES = {}, KIND_LABEL = {}, KINDS = {}, kit = {starter = true}, wantsTutorial = noop,
			guarded = function(id) return id == "proscissors" end, nextFresh = noop, jobs = function(o) return o.services end, jobKey = function(s) return if s.kind == "makeup" then s.style else s.kind end, relearns = function(p, key) return p.poor ~= nil and (p.poor[key] or 0) >= 2 end,
			guardSteps = function() return {{guard = 1, guards = {1}, score = 12, place = "Sides"}} end,
			guardProgress = function(state) return state.bars or {} end,
			toolsFor = function(state, job)
				if job.kind == "wash" then return {"foam", "rinse"}, if state.soapy then 2 else 1 end
				return {"proscissors"}, 1
			end,
			score = function() return {steps = table.create(7, {score = scored or 5})} end, DONE = 80, nextStep = function() return 1, "foam" end, alsoDoes = noop, makeupLeft = function() return { true } end },
		CatalogueArt = { show = noop, prepare = noop }, Body = { image = function() return "stripes" end },
		Lobby = { shared = {}, hint = noop, stream = function() return 1 end, guests = {}, atDoor = function() return loaded.Lobby.guests[1] end, slot = 1, watch = false, hosting = function() return hosting end, mode = function() return "shop" end, crew = function() return crew end,
			many = function() return many end, ask = function(kind, arg)
				sent = kind .. tostring(arg)
				if kind == "slot" or kind == "delete" then return true end
				if kind == "slots" then return {at = slotAt, list = {
					{tier = 1, day = 14, cash = 2000}, {tier = 4, day = 999, cash = 12345678}, false, false,
				}, coop = {{tier = 1, day = 3, cash = 900}, false, false, {tier = 4, day = 999, cash = 12345678}}} end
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
	local pinned
	remote.CardRequest.InvokeServer = function(_, kind, uid)
		if kind == "get" then
			return { userId = uid, name = string.rep("W", 20), staff = true, stats = load("Stylist").stats(profile), edition = 7, pin = pinned }
		elseif kind == "pin" then
			assert(uid.edition == 7)
			pinned = if uid.on then uid.id else nil
			return true, pinned
		end
	end
	do -- (these do real sums as they load)
		local v, c = env.Vector3, env.CFrame
		env.Vector3, env.CFrame = REAL.Vector3, REAL.CFrame
		load("Furnishings")
		env.Vector3, env.CFrame = v, c
	end
	local Phone, HUD = load("Phone"), load("HUD")
	local Touch, Book, Card, Lobby = load("TouchKeys"), load("MetaUI"), load("StylistCard"), load("HudLobby")
	Touch.init()
	HUD.init()
	loaded.Input.bindButtons(HUD.touchButtons())
	local chosen = 0
	for i = 1, 7 do loaded.Input.on("Guard" .. i, function() chosen = i end) end
	HUD.setProfile(profile)
	local crowd = {} -- as init.client's infos, for the Book
	Book.init({ customers = crowd })
	Card.init()
	Card.place("title")
	local ui, modal, lobby = pg.SalonHUD, pg.SalonModal, pg.SalonLobby
	-- WARNING VIP (HudVip): two seconds behind everything, takes no input, leaves nothing
	local function warning()
		local gs, vip = services.GuiService, load("HudVip")
		cam.ViewportSize = V2.new(d[1], d[2])
		local heard, silent = {}, loaded.Sfx.play
		loaded.Sfx.play = function(name, _, volume, _, fade)
			if name == "vip_arrival" then table.insert(heard, fade) end
		end
		assert(loaded.Config.SFX.vip_arrival ~= "", "the sting has no id")
		local chairs = {} -- as init.client's infos: `visit` in chair 1
		local function comes(visit, news, continued)
			chairs[1] = { visit = visit, setOff = 0, news = news, continued = continued, order = { vip = 20000 } }
		end
		local function step(secs)
			for _ = 1, math.round(secs * 60) do
				vip.update(1 / 60, chairs)
				run(1 / 60)
			end
		end
		vip.update(1 / 60, nil)
		for visit = 1, 4 do -- ordinary customers, walking in as we watch
			local info = { visit = visit, setOff = 0, order = {} }
			vip.heard(info, chairs[1])
			assert(info.news, "seen coming in")
			chairs[1] = info
			step(1)
		end
		assert(#heard == 0 and not pg:FindFirstChild("SalonVip"), "a warning for an ordinary customer")
		comes(5, true)
		local wait = 0
		repeat step(1 / 60) wait += 1 until pg.SalonVip.Enabled or wait > 90
		assert(wait <= 90, "the card never comes")
		assert(#heard == 1 and heard[1] >= 1 and heard[1] < 1.7, "one sting, up before its horns")
		local card = pg.SalonVip
		local sign, top, bottom = card.Sign, card.Top, card.Bottom
		local function still(o)
			assert(not o.Active and not o.Selectable and not o.ClassName:find("Button") and not o.ClassName:find("Box"), "the card takes input")
			for _, k in o.kids do still(k) end
		end
		still(card)
		for _, gui in pg.kids do
			assert(gui == card or gui.ClassName ~= "ScreenGui" or (gui.DisplayOrder or 0) > card.DisplayOrder, gui.Name .. " is behind the card")
		end
		step(0.5)
		local runs = {}
		for _ = 1, 3 do -- in place: from edge to edge wherever the stripes have run to
			for _, band in { top, bottom } do
				local lo, hi = math.huge, -math.huge
				for _, o in band.kids do
					if o.Name == "Tape" then
						lo, hi = math.min(lo, o.Position.X.Offset), math.max(hi, o.Position.X.Offset + o.Size.X.Offset)
					end
				end
				assert(band.ClipsDescendants and lo <= 0 and hi >= d[1], "a gap in the stripes")
				assert(band.Position.X.Scale == 0 and band.Position.Y.Offset == 0 and band.Size.Y.Offset >= 20 and band.Size.Y.Offset <= d[2] * 0.08, "a band out of place")
				runs[lo] = true
			end
			step(0.2)
		end
		assert(next(runs, next(runs)), "the stripes stand still")
		local tall, wide, most = sign.Size.Y.Offset, sign.Size.X.Offset * sign.Title.Size.X.Scale, 0
		assert(tall * sign.Title.Size.Y.Scale >= 24 and wide < d[1] * 0.8, "the words are too small or too wide")
		for _ = 1, 90 do -- off: the top one to the right, the bottom one to the left, the triangle big and then nothing
			step(1 / 60)
			most = math.max(most, sign.UIScale.Scale)
			assert(top.Position.X.Scale >= 0 and bottom.Position.X.Scale <= 0, "a band runs the wrong way")
			if not card.Enabled then break end
		end
		assert(most > 1.3 and tall * most / 2 <= d[2] * math.min(sign.Position.Y.Scale, 1 - sign.Position.Y.Scale), "the triangle does not swell, or off the screen")
		assert(desktop or sign.Position.Y.Scale * d[2] + tall / 2 <= d[2] * 0.56, "the words are down among the keys")
		assert(not card.Enabled and top.Position.X.Scale == 1 and bottom.Position.X.Scale == -1 and sign.UIScale.Scale < 0.01, "something is left of the card")
		step(3)
		assert(not card.Enabled and #heard == 1, "said once")
		gs.ReducedMotionEnabled = true -- it fades instead
		comes(6, true)
		step(0.1)
		local at, dim = top.kids[1].Position.X.Offset, sign.Triangle.ImageTransparency
		step(0.6)
		assert(card.Enabled and dim > 0.3 and sign.Triangle.ImageTransparency == 0 and top.kids[1].Position.X.Offset == at and sign.UIScale.Scale == 1, "it moves although motion is reduced")
		step(1.4)
		assert(top.kids[1].ImageTransparency > 0.3 and top.Position.X.Scale == 0, "it does not fade out")
		step(0.5)
		assert(not card.Enabled, "something is left of the faded card")
		gs.ReducedMotionEnabled = false
		heard = {}
		comes(7, nil) -- we joined while they were in the chair: told, but in silence, nor when they are drawn again
		step(0.5)
		local again = { visit = 7, order = { vip = 20000 } }
		vip.heard(again, chairs[1])
		assert(card.Enabled and card.Sign.Triangle.ImageTransparency == 0 and not again.news and #heard == 0, "the sting for a late joiner")
		step(3)
		local on = { visit = 8, continued = true, order = { vip = 20000 } }
		vip.heard(on, nil)
		assert(not on.news, "a day carried on is no arrival")
		comes(8, nil, true)
		step(1)
		assert(not card.Enabled and #heard == 0, "a day carried on is announced again")
		loaded.Sfx.play = silent
		cam.ViewportSize = V2.new(w, h + d[4])
	end
	local function person()
		return {state = {mask = 0}, headPosition = function() return spot3(w / 2, h / 2, 5.8) end, pimplePosition = function() return nil end,
			mouthPosition = function() return spot3(w / 2, h / 2 + 20, 5) end, foodPosition = noop, makeupPosition = function() return spot3(w / 2, h / 2, 5) end, maskSetFraction = function() return 0 end,
			cf = {LookVector = setmetatable({}, {__mul = function(a) return a end})}}
	end
	-- every step of every lesson, however the player stands: a ring with an arrow to it, or a reason why not (HUD's NO_POINTER), and nothing
	-- else that asks for a press
	local function walkGuides(view, ctx, info)
		local lesson, L, Config, keycap = HUD.lesson, HUD.lesson.L(), loaded.Config, loaded.Ui.keycap
		local kit, benchOf, toolsFor, owned = loaded.Orders.kit, Config.toolCFrame, loaded.Orders.toolsFor, { starter = true }
		for _, u in Config.UNLOCKS do owned[u.id] = true end
		loaded.Orders.kit = owned
		Config.toolCFrame = function() return { Position = spot3(w / 3, h / 2, 5) } end
		local yaw, headY, at, seed = 0, h / 2, view.headPosition, 7000
		loaded.CameraRig.orbit = function() return yaw end
		view.headPosition = function() return spot3(w / 2, headY, 5.8) end
		local step -- what a lesson works on is what the ticket is at
		loaded.Orders.toolsFor = function() return { if step and step.key == "pop" then "hands" else "proscissors" }, 1 end
		local cases = {}
		for name in lesson.guides do table.insert(cases, { name = name, guide = name }) end
		for name in lesson.loans do table.insert(cases, { name = "loan " .. name, lent = name }) end
		table.insert(cases, { name = "first" })
		assert(#cases > 25, "lessons are missing from the walk")
		local allDone, nextTool, bell, pointed = L.allDone, L.nextTool, find(ui, "Bell"), 0
		local function walk(case, how)
			seed += 1
			HUD.endTutorial()
			HUD.setUnlocked(if case.lent then table.clone(owned) else owned)
			local order = { name = "Lee", price = 10, guide = case.guide, lent = case.lent, tutorial = case.name == "first" or nil, services = { { kind = "haircut", style = "trim", label = "Trim" } } }
			HUD.setCustomer({ seed = seed, order = order }, view, 1)
			ctx.order, ctx.guard = order, 5
			local steps = if case.name == "first" then lesson.first else lesson.steps()
			local own = case.guide and lesson.guides[case.guide]
			if own and own.afterCut then steps = own end -- (the ticket brings the sweeping in later)
			lesson.set(steps)
			HUD.update(0.5, ctx) -- (so that no update below is the one that moves the lesson on)
			local tool = nil
			for i, s in ipairs(steps) do
				step = s
				local grab = s.key:match("^grab:(.+)")
				tool = grab or tool
				local where = `{case.name} step {i} ({s.key}), {how}`
				for _, words in { s.text, s.touch or s.text, s.pad or s.text } do
					assert(select(2, words:gsub("%S+", "")) <= 11, where .. ": too many words: " .. words)
				end
				assert(s.key ~= "peel" or s.pad:find("Press B", 1, true), where .. ": no button to drop the brush with")
				local hand = s.key == "peel" or s.key == "tug" or s.key == "massage" or s.key == "pop"
				for _, held in { "right", "none", "wrong" } do
					ctx.held = if held == "wrong" then { id = "foam" } elseif held == "right" and tool and not grab and not hand then { id = Config.rung(tool, owned) } else nil
					away, yaw, headY = how:find("counter") ~= nil, if how:find("behind") then 3 else 0, if how:find("off the screen") then -400 else h / 2
					lesson.go(i)
					L.allDone, L.nextTool = s.key == "finish", if hand then "hands" else "proscissors"
					HUD.update(0, ctx)
					HUD.update(0, ctx)
					local say = where .. ", hand: " .. held
					local why = lesson.noPointer[s.key]
					assert(lesson.ring.Visible == (why == nil) and lesson.word.Visible == (why == nil), say .. if why then ": a ring while there is nothing to press" else ": no ring")
					for _, bar in lesson.bars do assert(bar.Visible == (why == nil), say .. ": the arrow") end
					if not why then
						pointed += 1
						local c, bar = lesson.ring.Position, lesson.bars[1]
						local a, reach = math.rad(bar.Rotation), bar.Size.X.Offset / 2
						local gap = V2.new(bar.Position.X.Offset + math.cos(a) * reach - c.X.Offset, bar.Position.Y.Offset + math.sin(a) * reach - c.Y.Offset).Magnitude
						assert(c.X.Offset >= 0 and c.X.Offset <= cam.ViewportSize.X and c.Y.Offset >= 0 and c.Y.Offset <= cam.ViewportSize.Y, say .. ": the ring is off the screen")
						local word = lesson.word.Position
						assert(math.abs(word.Y.Offset - c.Y.Offset) > lesson.ring.Size.Y.Offset / 2 or math.abs(word.X.Offset - c.X.Offset) > lesson.ring.Size.X.Offset / 2 or lesson.ring.Size.X.Offset > 200, say .. ": the word covers what the ring is round")
						assert(math.abs(gap - lesson.ring.Size.X.Offset / 2) < 40, say .. ": the arrow points past the ring")
					end
					assert(HUD.teaching() == (s.key ~= "over"), say .. ": other prompts are not held back")
					if held == "right" and how == "in front" then -- the word under the ring is what the hand does with this tool
						local pad = services.UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
						local drag = if pad then "MOVE!" else "DRAG!"
						local want = if s.key == "cut" or s.key == "check" then drag
							elseif s.key == "mask" then "PAINT!" elseif s.key == "rinse" then "POUR!"
							elseif s.key == "wash" or s.key == "cream" then "RUB!"
							elseif s.key == "vac" then ({ tweezers = "HOLD!", skinvac = drag })[case.name] or "RUB!"
							elseif s.key == "sweep" then ({ brush = "RUB!", fan = "HOLD!", leafblower = "HOLD!", airblower = if desktop then "CLICK!" else "TAP!" })[case.name]
							else nil
						if want and not (pad and case.name == "airblower") then -- (the shim has no names for a pad's buttons)
							assert(lesson.word.Text == want, say .. ": the ring says " .. lesson.word.Text .. ", not " .. want)
						end
						if s.key == "cut" or s.key == "glow" or s.key == "rest" or s.key == "check" then
							for _, words in { s.title, s.text, s.touch or s.text, s.pad or s.text, lesson.word.Text } do
								assert(not words:lower():find("%f[%a]rub"), say .. ": scissors do not rub: " .. words)
							end
						end
					end
					assert(not lesson.spray.Visible, say .. ": the spray bottle has a second ring")
					local grabBox = find(ui, "Grab")
					assert(s.key == "over" or not (grabBox and grabBox.Visible), say .. ": the ticket asks for a click too")
				end
			end
			HUD.endTutorial()
			run(0.5) -- (or a thousand notes are still sliding in)
		end
		for _, pad in if desktop then { false, true } else { false } do
			if pad then
				services.UserInputService.PreferredInput = Enum.PreferredInput.Gamepad
				services.UserInputService.GetStringForKeyCode = function() return "" end
				loaded.Ui.keycap = function(parent) return loaded.Ui.frame({ Parent = parent }) end -- (this shim has no pictures of a pad's buttons)
			end
			for _, how in { "in front", "counter", "behind", "off the screen", "folded" } do
				if how == "folded" then click(ui, "Fold") run(0.4) end
				for _, case in cases do walk(case, how .. if pad then ", gamepad" else "") end
				if how == "folded" then click(ui, "Fold") run(0.4) end
			end
		end
		services.UserInputService.PreferredInput = if desktop then Enum.PreferredInput.KeyboardAndMouse else Enum.PreferredInput.Touch
		-- what has to set, stiffen or cool first: no ring until it has, and none again when it has not after all
		away, yaw, headY, ctx.held, step = false, 0, h / 2, nil, nil
		if not desktop then
			seed += 1
			HUD.setCustomer({ seed = seed, order = { name = "Lee", price = 10, guide = "pores", services = { { kind = "wash", label = "Wash" } } } }, view, 1)
			ctx.order = HUD.order
			lesson.go(#lesson.steps())
			L.allDone = false
			HUD.update(0, ctx)
			assert(not find(ui, "Skip").Visible and not lesson.ring.Visible, "SKIP stays when its note has gone")
			L.allDone = true
			HUD.update(0, ctx)
			assert(find(ui, "Skip").Visible, "no SKIP under the last note")
		end
		local ready, enough, was = false, 2, { view.maskSetFraction, view.state }
		view.state = { mask = 1, strip = true }
		view.maskSetFraction = function() return if ready then 1 else 0.4 end
		view.strip = { p = 0, setness = function() return if ready then 1 else 0.4 end }
		loaded.Orders.toolsFor = function() return { "maskbrush", "hands" }, enough end
		local function shows(text, o)
			if o.ClassName == "TextLabel" and o.Text and o.Text:gsub("\n", " "):find(text, 1, true) then return true end
			for _, k in o.kids do
				if shows(text, k) then return true end
			end
			return false
		end
		for _, c in { { "mask", "mask", "peel" }, { "clay", "pores", "peel" }, { "maskbrush", "mask", "peel", true }, { "strips", "pores", "tug" }, { "hottowel", "pores", "towel" } } do
			seed += 1
			HUD.endTutorial()
			local towel = c[1] == "hottowel"
			loaded.CustomerState.plugsLeft = function() return 7, if c[1] == "clay" then 7 else 0 end
			local order = { name = "Lee", price = 10, guide = if c[4] then nil else c[1], lent = if c[4] then c[1] else nil, services = { { kind = c[2], label = "Job" } } }
			HUD.setCustomer({ seed = seed, order = order }, view, 1)
			ctx.order = order
			local at, steps = nil, lesson.steps()
			for i, s in ipairs(steps) do at = at or lesson.noPointer[s.key] and i end
			assert(steps[at + 1].key == c[3], c[1] .. ": the wait is not right before the " .. c[3])
			lesson.go(if towel then at else at - 1) -- the painting or the sticking, done
			if not towel then HUD.event(steps[at - 1].key) end
			local function look(key, on)
				for _ = 1, 3 do
					if towel then
						ctx.held = { id = "towel" }
						HUD.meter(if ready then 0.5 else 0.95, 0.4, 0.7, "towel")
					end
					HUD.update(0.5, ctx)
				end
				local now = steps[lesson.state.step]
				assert(now and now.key == key and lesson.ring.Visible == on and lesson.bars[1].Visible == on, `{c[1]}: at {now and now.key}, ring {lesson.ring.Visible}, when it should be {key}`)
			end
			ready = false
			look(steps[at].key, false)
			HUD.toast("Wait for it, slowly!", "wait")
			run(0.2)
			HUD.update(0.1, ctx)
			assert(not shows("Wait for it", pg), c[1] .. ": the wait is said twice")
			ready = true
			look(c[3], true)
			if c[1] ~= "strips" then -- (a strip that is stiff stays stiff)
				ready = false
				look(steps[at].key, false)
			end
			HUD.meter(nil)
			ctx.held = nil
		end
		HUD.endTutorial()
		view.maskSetFraction, view.state, view.strip, loaded.CustomerState.plugsLeft = was[1], was[2], nil, function() return 7, 0 end
		loaded.Ui.keycap = keycap
		assert(pointed > 1000, "the walk pointed at next to nothing")
		away, step, L.allDone, L.nextTool, view.headPosition, loaded.CameraRig.orbit = false, nil, allDone, nextTool, at, nil
		loaded.Orders.kit, loaded.Orders.toolsFor, Config.toolCFrame = kit, toolsFor, benchOf
		HUD.setUnlocked({ starter = true })
		HUD.setCustomer(info, view, 1)
		ctx.order, ctx.guard, ctx.held = info.order, 3, { id = "proscissors" }
		HUD.update(0.5, ctx)
	end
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
		local ctx = {view = {state = {mask = 0}}, order = order, held = {id = "foam"}, stone = 0}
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
		-- HOLD HEAD: the phone's HEAD key for a mouse, over the Time Stone's key or in its place
		local steady, holds = root.Steady, 0
		loaded.Input.on("Steady", function() holds += 1 end)
		click(root, "Steady")
		assert(holds == 1 and steady.Face.Label.Text == "HOLD HEAD" and find(steady, "Keycap"), "HOLD HEAD fires Steady and shows its key")
		local function bottom(key) return key.Position.Y.Offset end
		for _, stone in {0, false} do
			ctx.stone, ctx.headHeld = stone or nil, stone == 0
			HUD.update(0.1, ctx)
			assert(steady.Visible and (steady.Face.BackgroundColor3 == loaded.Ui.C.star) == (stone == 0), "HOLD HEAD is yellow while held")
			assert(left(steady) > w/s/2 + 0.24 * h/s and left(steady) + steady.Size.X.Offset < edge, "HOLD HEAD over the customer or the bell")
			assert(left(root.Swap) + root.Swap.Size.X.Offset < left(steady) - 20, "HOLD HEAD over the hands key")
			local under = if stone then root.Rewind else root.Station
			assert(under.Visible and bottom(steady) < bottom(under) - under.Size.Y.Offset - 20, "HOLD HEAD over " .. under.Name)
		end
		ctx.stone, ctx.headHeld = 0, nil
		HUD.update(0.1, ctx)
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
		assert(panelBottom < h/s + bottom(steady) - steady.Size.Y.Offset - 20 or left(panel) > left(steady) + steady.Size.X.Offset, "tool grid covers HOLD HEAD")
		click(panel, "Fold")
		assert(not panel.Tools.Visible, "tool tab no longer folds")
		local gauge = pg.SalonOverlay.Squeeze
		HUD.meter(0.5, 0.3, 0.6, "pop")
		assert(gauge.Goal.Text == "POP!" and gauge.Warning.Text == "", "popping has no way to fail")
		HUD.meter(0.5, 0.85, 1, "rinse")
		assert(gauge.Action.Text == "RINSE" and gauge.Goal.Text == "CLEAN!" and gauge.Warning.Text == "", "pop message while washing")
		HUD.meter(nil)
		assert(not gauge.Visible, "stale reading")
		away = true
		HUD.update(0.1, ctx)
		assert(root.Station.Face.Customer.Visible and not root.Station.Face.Label.Visible, "customer icon at bench")
		assert(root.Drop.Visible and not root.Rewind.Visible and not steady.Visible, "release at the bench")
		assert(left(root.BenchLeft) + root.BenchLeft.Size.X.Offset < left(root.Drop) - 20 and
			left(root.Drop) + root.Drop.Size.X.Offset < left(root.BenchRight), "release covers a bench key")
		click(root, "Drop")
		assert(dropped, "release key should fire Drop")
		assert(left(root.BenchRight) + root.BenchRight.Size.X.Offset < left(root.Swap) - 37, "bench control covers swap")
		away = false
		HUD.update(0.1, ctx)
		local plugs, tray, list = root.Plugs, root.Tray, root.Legend
		assert(plugs.Visible and left(plugs) + plugs.Size.X.Offset < left(tray), "the Nose Plugs under the level cards")
		assert(not list.Visible or plugs.Position.Y.Offset <= -52 or left(plugs) > left(list) + 384 * list.UIScale.Scale, "the Nose Plugs on the key list")
		player:SetAttribute("StayAt", 100000 + 754)
		HUD.update(0.1, ctx)
		local gift = root.StayGift
		assert(gift.Visible and left(gift) + gift.Size.X.Offset <= w/s - 350 and gift.Position.Y.Offset + gift.Size.Y.Offset <= root.Wallet.Position.Y.Offset, "the playtime gift on the card key or the wallet")
		assert(left(gift) > w/s/2 + 0.24 * h/s, "the playtime gift over the customer")
		stayGift(root, HUD, ctx)
		circle(root, HUD, ctx)
		HUD.toast("A long message about serving customers that wraps onto several lines on the smallest phone.")
		HUD.update(0.1, ctx)
		warning()
		if h == 720 then -- (mouse and gamepad; half a minute, so on one size only)
			local who = person()
			local lesson, asks = HUD.lesson, nil -- "Hold them still!" rings the HOLD HEAD key, not the head
			for i, s in ipairs(lesson.first) do asks = if s.key == "hold" then i else asks end
			lesson.set(lesson.first)
			lesson.go(asks)
			HUD.update(0, {order = order, view = who})
			HUD.update(0, {order = order, view = who})
			local mid = steady.AbsolutePosition + steady.AbsoluteSize / 2
			assert(math.abs(lesson.ring.Position.X.Offset - mid.X) < 1 and math.abs(lesson.ring.Position.Y.Offset - mid.Y) < 1 and lesson.word.Text == "CLICK!", "the lesson rings HOLD HEAD")
			HUD.endTutorial()
			walkGuides(who, {order = order, view = who}, {order = order, seed = 124})
		end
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
				or scene == "decor help" or scene:find("slots$") or scene == "rules" or scene == "ask"
				or scene == "stylist" or scene == "WRIST" or scene == "TOOLS" or scene == "result" or scene == "closing"
				or scene == "cash" or scene == "starter pack" or scene == "fancy card" or scene == "truck" or scene == "invite" or scene == "invite guest"
				or scene == "gift odds" or scene == "door" or scene == "join" or scene == "watch" or scene == "watch shop" or scene == "scores" or scene == "reveal")
			if MEASURE and (keyLabel or fixed) and o.Text and #o.Text > 0 and not o.TextScaled and o.TextSize and dx > 0 and dy > 0 then
				local pad = o.UIPadding
				local width = dx/s - (if pad then pad.PaddingLeft.Offset + pad.PaddingRight.Offset else 0)
				print("label", scene, o.FontFace and o.FontFace.file or "", o.TextSize, width, dy/s,
					if keyLabel then "key" else "copy", if o.TextWrapped then "wrap" else "single", (o.Text:gsub("\n", "\f"):gsub("\t", " ")))
			end
			local hit = button and id ~= "Shade" and id ~= "PhoneLeft" and id ~= "PhoneRight" and id ~= "DayShade" and id ~= "CashShade" and id ~= "Backdrop" and id ~= "Away" and id ~= "Sheet" and id ~= "Paper" and id ~= "Card"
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
				if scene:find("^news ") and id == "Title" and c.Name ~= "NewsShade" then continue end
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
		-- What a surprise puts on the head at the start camera (design/art/surprises/lostproperty/phone_size.png), from the middle of the screen in
		-- screen heights: the lost things, the gum and the bottle beside it on either side. No key within a finger (24 points) of them. (Status and Spectators let a touch
		-- through, StayGift is away then: HUD.reaching.) On the smallest phone a tall head comes close to the ticket and the card key: there only the middle is free.
		if not desktop and (scene:find("^foam") or scene:find("^proscissors") or scene == "lesson") then
			for _, at in { {-0.18, 0.36}, {0, 0.25}, {0, 0.205}, {0.17, 0.305}, {0.206, 0.28}, {-0.09, 0.3}, {0.09, 0.3}, {-0.25, 0.3}, {0.25, 0.3} } do
				local x, y, r = w/2 + at[1] * d[2], at[2] * d[2] - d[4], if w < 600 then 4 else 24
				for _, a in boxes do
					assert(a[5] == "Spectators" or a[5] == "Status" or a[5] == "StayGift" or x+r <= a[1] or x-r >= a[3] or y+r <= a[2] or y-r >= a[4], string.format("%dx%d %s: %s (%d,%d,%d,%d) over a surprise at %d,%d", w, h, scene, a[5], a[1], a[2], a[3], a[4], x, y))
				end
			end
		end
	end
	-- The builder with the real catalogue, rules, boxes and keys. No room geometry is drawn here.
	local loose = { env.Vector3, env.CFrame }
	env.Vector3, env.CFrame = REAL.Vector3, REAL.CFrame
	local ghost, room = nil, {}
	loaded.DecorView = { preview = function(piece) ghost = piece end, show = function(l) room.furniture = l end, mark = noop, picture = function() return noop end, unpictured = noop, prepare = noop, update = noop, poke = noop }
	local hands, drag, spot = nil, nil, REAL.Vector3.new(-18, 9, -12.5)
	loaded.BuildCam = { open = function(on) hands = on end, pull = function(_, take) drag = take end, close = noop, update = noop, listen = noop, carry = noop, grid = noop, punch = noop, point = function() return V2.new(w * 0.4, h * 0.5) end, ray = function()
		return { Origin = spot, Direction = REAL.Vector3.new(0, -1, 0) }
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
	do
		-- the first visit: the drawer explains itself, in the words of what is in the player's hands
		local function at(o) -- in the builder's own px
			if o.Name == "Builder" then return 0, 0, o.Size.X.Offset, o.Size.Y.Offset end
			local x, y, pw, ph = at(o.Parent)
			local bw, bh = pw * o.Size.X.Scale + o.Size.X.Offset, ph * o.Size.Y.Scale + o.Size.Y.Offset
			return x + pw * o.Position.X.Scale + o.Position.X.Offset - o.AnchorPoint.X * bw, y + ph * o.Position.Y.Scale + o.Position.Y.Offset - o.AnchorPoint.Y * bh, bw, bh
		end
		local input = services.UserInputService
		local held, said = input.PreferredInput, {}
		input.GetStringForKeyCode = function() return "" end
		for _, pref in { Enum.PreferredInput.KeyboardAndMouse, Enum.PreferredInput.Gamepad, held } do
			input.PreferredInput, saved.builderSeen = pref, nil
			build.close()
			assert(build.open())
			builder = pg.SalonBuilder
			for i, name in { "GiftBoxes", "Drawer", "TourRoom", "TourRoom", "Close" } do
				if i == 2 then refresh() end -- (a profile that comes in must not start it over)
				run(0.7)
				local _, _, W, H = at(find(builder, "Builder"))
				local nx, ny, nw, nh = at(assert(find(builder, "TourNote"), name))
				local rx, ry, rw, rh = at(find(builder, "TourRing"))
				local x, y, bw, bh = at(find(builder, name))
				assert(rx <= x and ry <= y and rx + rw >= x + bw and ry + rh >= y + bh and bh > 40, name .. " is not in the ring")
				assert(nx >= 0 and ny >= 0 and nx + nw <= W and ny + nh <= H, name .. ": the note is off the screen")
				assert(nx + nw <= rx or ny + nh <= ry or ny >= ry + rh, name .. ": the note lies over what it explains")
				assert(not find(builder, "HowTo"), "the how-to card fights the tour")
				assert(not builder:FindFirstChild("Walk") or not builder.Walk.Visible, "the stick shows through the tour")
				local text = find(builder, "TourText").Text
				if i == 3 or i == 4 then
					assert(not said[text], "the same words for every device")
					said[text] = true
				end
				hands.tray()
				assert(find(builder, "Drawer") and not saved.builderSeen, "the fold key works behind the tour")
				click(builder, if pref ~= held and i == 2 then "TourSkip" else "TourNext")
				if pref ~= held and i == 2 then break end
				assert(i < 5 or not find(builder, "Tour"))
			end
			assert(saved.builderSeen and not find(builder, "Tour"), "read or skipped, it is over")
			if pref ~= held then -- the rest of its words
				saved.builderSeen = nil
				build.close()
				assert(build.open())
				builder = pg.SalonBuilder
				click(builder, "TourNext")
				for _ = 3, 4 do
					click(builder, "TourNext")
					local text = find(builder, "TourText").Text
					assert(not said[text], "the same words for every device")
					said[text] = true
				end
			end
		end
	end
	build.close()
	assert(build.open())
	builder = pg.SalonBuilder
	assert(not find(builder, "Tour") and not find(builder, "HowTo"), "explained twice")
	see("decor drawer", {builder}, 14)
	click(builder, "Help")
	see("decor help", {builder}, 15)
	click(builder, "HowToClose")
	click(builder, "GiftBoxes")
	see("gift boxes locked", {builder}, 5)
	player:SetAttribute("GiftBoxes", true)
	click(builder, "Details")
	local first, designs, pages = find(builder, "Count").Text, 0, 0
	local nextKey, all = find(builder, "Next"), #load("Pets").items
	for _, item in F.items do
		if not item.retired then all += 1 end
	end
	repeat -- every page once round: every design has a tile, every box its chance
		local n, line = 0, find(builder, "Odds").Text
		while find(builder, "Design" .. n + 1) do n += 1 end
		see("gift odds", {builder}, 4 + n)
		if line ~= "" then
			for _, box in F.boxes do assert(line:find(box.name .. " [%d.]+%%"), box.name .. " odds") end
		end
		designs, pages = designs + n, pages + 1
		nextKey.Activated.fire()
		assert(find(builder, "Next") == nextKey, "turning a page took the pad's key away")
	until find(builder, "Count").Text == first or pages > 50
	assert(pages > 1 and designs == all, "odds pages leave a design out")
	click(builder, "Design1")
	assert(find(pg, "Tip"), "a tap names the design")
	click(builder, "Back")
	see("gift boxes", {builder}, 5)
	click(builder, "Box3")
	see("gift opening", {builder}, 1)
	click(builder, "Skip")
	build.update(1)
	run(1)
	assert(saved.cash == 500 - F.boxById.grand.price)
	see("gift prize", {builder}, 3)
	click(builder, "More")
	click(builder, "Pets")
	see("pets, too dear", {builder}, 15)
	saved.cash, saved.pets = 9000, { biscuit = true, gala = true, miso = true }
	saved.pet = "gala"
	refresh()
	see("pets", {builder}, 15)
	click(builder, "Pet_biscuit")
	assert(saved.pet == "biscuit")
	click(builder, "Pet_biscuit")
	assert(saved.pet == nil)
	click(builder, "PetBox")
	see("pet opening", {builder}, 1)
	click(builder, "Skip")
	build.update(1)
	run(1)
	assert(saved.cash == 9000 - 1500 and saved.pets.bristle, "the first ticket of what was left")
	see("pet prize", {builder}, 3)
	click(builder, "LetOut")
	assert(saved.pet == "bristle" and find(builder, "PetBox"))
	click(builder, "Close")
	click(builder, "GiftBoxes")
	see("gift boxes again", {builder}, 5)
	assert(not find(builder, "OpenAll"), "OPEN ALL without free boxes")
	saved.stamps = 3 * 32
	refresh()
	assert(find(builder, "OpenAll"), "OPEN ALL at the counter while more than one box is free")
	see("gift boxes, open all", {builder}, 6)
	click(builder, "Box2")
	click(builder, "Skip")
	build.update(1)
	run(1)
	assert(find(builder, "OpenAll"), "OPEN ALL under the three keys while boxes are free")
	see("gift prize, open all", {builder}, 4)
	local cash, whole, roll = saved.cash, furnish, 0
	furnish = function(arg) -- a different design each time: the fullest screen
		local ok, reply = F.request(saved, room.furniture, player.UserId, arg, { NextInteger = function(_, _, n) roll += 37; return roll % n + 1 end }, true)
		refresh()
		return ok, reply
	end
	click(builder, "OpenAll")
	click(builder, "Skip")
	build.update(1)
	run(1)
	furnish = whole
	assert(saved.stamps == 0 and saved.cash == cash and not find(builder, "OpenAll"), "only free boxes")
	see("gift prize, one of many", {builder}, 3)
	for _ = 1, 40 do -- the middle key goes through them all, and the last one leaves
		if not find(builder, "Keep") then break end
		click(builder, "Keep")
	end
	assert(not find(builder, "Keep"), "the last prize closes")
	click(builder, "GiftBoxes")
	saved.stamps, cash = 2 * F.COST, saved.cash
	refresh()
	click(builder, "OpenAll")
	click(builder, "Skip")
	build.update(1)
	run(1)
	assert(saved.stamps == 0 and saved.cash == cash, "the counter's OPEN ALL takes only the free boxes")
	click(builder, "More")
	assert(not find(builder, "OpenAll"), "nothing free is left to open")
	saved.furniture = { rabbit_block = 3, waiting_palm = 2, berry_jam = 1, last_appointment = 1 }
	refresh()
	click(builder, "Close")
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
	-- drag and drop: a piece out of the drawer, then the same one straight to another spot
	click(builder, "Close")
	assert(build.open())
	builder = pg.SalonBuilder
	local function above(k)
		local row = room.furniture.places[k]
		local lo, hi = F.box(F.byId[row.id], F.site(k), row.turn)
		return REAL.Vector3.new((lo.X + hi.X) / 2, 14, (lo.Z + hi.Z) / 2)
	end
	local before, over, off = table.clone(saved.placed), V2.new(w - 20, h / 2), V2.new(w * 0.3, h / 2)
	spot = REAL.Vector3.new(-10, 9, -8)
	find(builder, "Item1").InputBegan.fire({})
	assert(not drag(over) and not ghost, "a drag inside the drawer lifts nothing")
	assert(drag(off) and ghost, "a drag out of the drawer takes the piece along")
	hands.drop(off)
	assert(ghost and not ghost.ok, "let go where it may not stand, it stays in hand")
	if find(builder, "Kinds") then hands.drop(over) else click(builder, "Cancel") end -- (a phone hides the drawer meanwhile)
	assert(not ghost and find(builder, "Item1"), "let go over the drawer, it is back in it")
	find(builder, "Item1").InputBegan.fire({})
	assert(drag(off))
	spot = REAL.Vector3.new(-24, 9, -12.5)
	hands.drop(off)
	local put
	for k in saved.placed do put = if before[k] then put else k end
	assert(put, "let go over the room, it stands there")
	spot = above(put)
	click(builder, "Close")
	assert(build.open())
	builder = pg.SalonBuilder
	local take = assert(hands.hold(), "an own piece can be dragged without picking it out")
	assert(take(off) and ghost)
	hands.drop(off)
	assert(saved.placed[put] and not ghost and find(builder, "Move"), "let go where it was, it is picked out")
	take = hands.hold()
	assert(take(off))
	spot = REAL.Vector3.new(-28, 9, -12.5)
	hands.drop(off)
	assert(not saved.placed[put], "it moved")
	for k, row in room.furniture.places do
		if before[k] then continue end
		spot = above(k)
		assert(hands.hold())
		row.uid = 2
		assert(not hands.hold(), "a partner's piece stays put")
	end
	refresh()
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
	local news = find(modal, "WhatsNew")
	local cardEnabled = pg.StylistCard.Enabled
	assert(news.Visible)
	click(modal, "WhatsNew")
	local sheet = find(modal, "NewsShade")
	assert(not pg.StylistCard.Enabled)
	assert(find(sheet, "Heading").Text == "UPDATE 1")
	check("news all", {modal}, 1) -- one page: its only key is the cross
	click(sheet, "CloseNews")
	assert(pg.StylistCard.Enabled == cardEnabled)
	local staff = find(modal, "StaffGift")
	assert(not staff.Visible, "the card waits for the gift button")
	assert(find(modal, "Leaderboards").NextSelectionLeft == news and news.NextSelectionLeft == find(modal, "StaffIcon"), "the row: gift, i, boards")
	click(modal, "StaffIcon")
	assert(staff.Visible and news.Visible)
	check("title with staff card", {modal, pg.StylistCard}, 4)
	local function face(word, tag) -- the card's key, and what the gift button says
		local icon = find(modal, "StaffIcon")
		assert(find(staff, "Prize").Visible == (word ~= "") and find(staff, "Word").Text == word and find(icon, "Tag").Text == tag)
		assert((icon.Face.BackgroundColor3 == loaded.Ui.C.star) == (tag == "CLAIM"), "gold only when it is theirs to open")
	end
	face("JOIN", "$150")
	assert(find(staff, "Amount").Text == "$150" and find(staff, "Perks").Visible and prompts == 0)
	local function shaken() -- the boxes, over one round
		local most = 0
		for _ = 1, 32 do
			run(0.1)
			most = math.max(most, math.abs(find(find(modal, "StaffIcon"), "GiftBox").Rotation))
		end
		return most > 0
	end
	assert(shaken(), "nothing moves on a reward to be had")
	reduced = true
	run(1)
	assert(not shaken(), "a shake under Reduced Motion")
	reduced = false
	click(modal, "StaffGift") -- API error
	response = Enum.GroupMembershipStatus.None
	click(modal, "StaffGift") -- closed or ineligible
	assert(checks == 0 and opens == 0 and prompts == 2)
	response = if w == 568 then Enum.GroupMembershipStatus.JoinRequestPending elseif w == 667 then Enum.GroupMembershipStatus.AlreadyMember else Enum.GroupMembershipStatus.Joined
	click(modal, "StaffGift")
	click(modal, "StaffGift")
	assert(staff.Face.Label.Text == "Check membership" and prompts == 3 and checks == 2 and opens == 0)
	player.props.Staff, player.props.StaffGift = true, "wrapped"
	click(modal, "StaffIcon") -- away and back: drawn again
	click(modal, "StaffIcon")
	face("CLAIM", "CLAIM")
	click(modal, "StaffGift")
	click(modal, "StaffGift")
	assert(opens == 1 and prompts == 3 and staff.Face.Label.Text == "Group reward claimed")
	face("", "")
	assert(staff.Visible, "it leaves without a move") -- (that second click put it away)
	run(0.1)
	click(modal, "StaffIcon") -- called back before it has gone: the old way out must not take it along
	run(0.6)
	assert(staff.Visible and staff.UIScale.Scale == 1, "a card that was called back is gone")
	click(modal, "StaffIcon")
	run(0.6)
	assert(not staff.Visible and staff.UIScale.Scale == 1, "the card stays up")
	local notices = find(modal, "Toasts")
	assert(notices.Visible and #notices.kids == 2 and notices.Position.Y.Offset >= 0, "stacked or obscured title notices")
	assert(notices.Position.X.Offset + notices.Size.X.Offset < 486 - 1920 * (390 / 1080) / 2, "title notice over clock")
	assert(find(modal, "PunchCard").Visible and find(modal, "Present").Visible and dailySent[1] == "get", "punch card on the title")
	local dot = find(find(modal, "PunchCard"), "Dot")
	assert(dot.Visible, "a hole to punch and a present, and no dot")
	local punchCard, tag = find(modal, "PunchCard"), find(modal, "Daily")
	local gold, tagWord = loaded.Ui.C.star, tag:FindFirstChildOfClass("TextLabel")
	assert(punchCard.Face.BackgroundColor3 == gold and punchCard.Face.Label.Text == "Free gift box" and tagWord.Text == "DAILY REWARDS", "today's prize is not on the card")
	assert(find(find(modal, "Present"), "Dot").Visible and find(modal, "Present").Face.Label.Text == "CLAIM", "the present does not ask to be claimed")
	env.Vector3, env.CFrame = REAL.Vector3, REAL.CFrame
	click(modal, "PunchCard")
	local translate = loaded.Ui.translate
	loaded.Ui.translate = function(text) return translate(text) .. string.rep("W", 40) end
	run(0.6)
	loaded.HudLobby.sheet.fill()
	check("today", {lobby}, 2)
	click(lobby, "OpenPresent")
	run(0.6)
	check("today opened", {lobby}, 1)
	assert(dailySent[#dailySent] == "open" and not find(lobby, "OpenPresent"), "one press opens it")
	local function fitted(o)
		if o.ClassName == "TextLabel" and o.Text ~= "" then assert(o.TextScaled, "today: " .. o.Text) end
		for _, c in o.kids do fitted(c) end
	end
	for _, name in {"Hole1", "Hole2", "Hole3", "Hole7"} do fitted(find(lobby, name)) end
	loaded.Ui.translate = translate
	click(lobby, "Close")
	run(0.3)
	assert(not find(modal, "Present").Visible and find(modal, "Title"), "back on the title, the present is gone")
	assert(dot.Visible, "today's hole is still to punch")
	daily.done = true
	click(modal, "PunchCard")
	run(0.3)
	assert(not dot.Visible, "a dot with nothing to do")
	assert(punchCard.Face.BackgroundColor3 ~= gold and tagWord.Text == "TOMORROW", "tomorrow's prize looks like today's")
	daily.done = false
	click(lobby, "Close")
	daily.from = "reginald"
	click(modal, "Present")
	run(0.3)
	assert(dailySent[#dailySent] == "open", "a press on the present opens it")
	click(lobby, "Close")
	run(0.3)
	-- a slow no: it is told on the sheet that asked, never on the next one
	daily.from, daily.stuck = "reginald", true
	click(modal, "PunchCard")
	click(lobby, "OpenPresent")
	run(1.3)
	assert(loaded.HudLobby.sheet.current().status.Text:find("stuck"), "why it did not open")
	click(lobby, "OpenPresent")
	click(lobby, "Close")
	click(modal, "PunchIn")
	run(1.3)
	assert(find(lobby, "Slot1") and not loaded.HudLobby.sheet.current().status.Text:find("stuck"), "the present's answer on the saves")
	click(lobby, "Close")
	run(0.3)
	env.Vector3, env.CFrame = loose[1], loose[2]
	click(modal, "PunchIn")
	check("punch in", {lobby}, 6)
	assert(not find(modal, "Saves") and find(lobby, "Slot1"), "save selection belongs on Punch In")
	click(lobby, "Slot1")
	run(1.2)
	assert(not find(modal, "Title") and not Lobby.up(), "resume should enter the salon")
	assert(dailySent[#dailySent] == "punch", "PUNCH IN punches the card")
	HUD.setCustomer(nil, nil, 1) -- switch from the resume preview to a new salon
	loaded.Orders.wantsTutorial = function(p) return p.served == 0 end
	local newcomer = {served = 0, cash = 0, day = 1}
	HUD.setProfile(newcomer)
	HUD.update(0.1, {})
	assert(find(ui, "Skip").Visible and not find(ui, "ShopKey").Visible, "skip and shop share a key")
	assert(find(ui, "Notice").Text:find("Boop") and not find(ui, "Wallet").Visible, "lesson over wallet")
	HUD.spectators(12) -- the eye stays clear of every key from here on
	assert(find(ui, "Spectators").Visible and find(find(ui, "Spectators"), "Count").Text == "12", "spectator eye")
	check("lesson", {ui, pg.SalonTouch, pg.HandsTouch}, 8)
	local steps = 0
	local quarter = { view = { state = { mask = 0 }, headPosition = function() return spot3(w / 2, h / 2, 5.8) end }, order = { tutorial = true, services = { { kind = "haircut", style = "trim", label = "Trim" } } } }
	for key, title in SOURCES.HUD:match("local FIRST = (%b{})"):gmatch('key = "([^"]+)", title = "([^"]+)"') do
		HUD.update(0.1, {})
		local text = find(ui, "Notice").Text:gsub("\n", " ")
		assert(text:find(title, 1, true), "lesson step " .. key .. " says " .. text)
		HUD.event(key)
		steps += 1
		if key == "cut" then -- goes on until 25% is cut, then the spray bottle
			for _, got in { 5, 15, 30 } do
				assert(find(ui, "Notice").Text:find("red hair"), "moved on at " .. got)
				scored = got
				HUD.update(0.5, quarter)
			end
		end
	end
	assert(newcomer.spraySeen, "it would be taught again")
	HUD.endTutorial() -- once more: somebody who never touches the bottle is not held up, nor is one who sprays before being told
	local taught, teach = nil, loaded.Phone.teach
	loaded.Phone.teach = function(text) taught = text or taught end
	for _, wet in { false, true } do
		HUD.setProfile({served = 0, cash = 0, day = 1})
		HUD.enter()
		HUD.setProfile({served = 0, cash = 0, day = 1})
		scored = 5
		HUD.event("grab:safetyscissors")
		HUD.event("cut")
		HUD.update(0.5, quarter)
		quarter.view.hairWetUntil = if wet then os.clock() + 99 else nil
		scored = 30
		HUD.update(0.5, quarter)
		assert(taught:find(if wet then "Hold them still" else "Spray to cut faster"), taught)
		scored = 60
		HUD.update(0.5, quarter)
		assert(taught:find(if wet then "Hold them still" else "Spray to cut faster"), "overwrote spray step at 60: " .. taught)
		scored = 80
		HUD.update(0.5, quarter)
		assert(taught:find(if wet then "Look around" else "Hold them still"), "stuck at " .. taught)
		HUD.endTutorial()
	end
	scored, loaded.Phone.teach = nil, teach
	assert(steps >= 7 and not find(ui, "Skip").Visible, "the lesson did not reach its end")
	HUD.endTutorial()
	do -- what the lesson asks for stays readable whatever else is said: a notice goes under it, or waits (a small phone, a gauge)
		HUD.setProfile({served = 0, cash = 0, day = 1})
		HUD.enter()
		HUD.setProfile({served = 0, cash = 0, day = 1})
		local status, notice, under = find(ui, "Status"), find(ui, "Notice"), find(ui, "Under")
		local function lesson(o, why)
			assert(status.Visible and o.Visible and o.Text:gsub("\n", " "):find("Boop the nose! Tap their nose!", 1, true), why .. ": " .. o.Text)
		end
		HUD.update(0.1, {})
		lesson(notice, "no lesson")
		HUD.toast("Both hands are full")
		loaded.Phone.showCard("Jo", noop)
		HUD.meter(0.5, 0.3, 0.6, "pop")
		HUD.update(9, {})
		lesson(under, "a notice over the lesson under a gauge")
		HUD.meter(nil)
		HUD.update(0.1, {})
		lesson(notice, "a notice over the lesson")
		assert(not find(ui, "Look").Visible, "a card over the lesson")
		local rows = select(2, notice.Text:gsub("\n", "")) + 1
		local room = status.AbsoluteSize.Y * loaded.Phone.width / status.AbsoluteSize.X
		if under.Visible then
			assert(under.Text:find("Both") and under.Position.Y.Offset >= 17 * rows and under.Position.Y.Offset + 17 <= room, "the notice on the lesson")
		else
			assert(room < 17 * (rows + 1), "the notice waits though there is room")
			HUD.endTutorial()
			HUD.update(0.1, {})
			assert(notice.Text:find("Both"), "the notice that waited is lost")
		end
		HUD.endTutorial()
		local looked = false
		for _ = 1, 8 do
			HUD.update(10, {})
			looked = looked or find(ui, "Look").Visible
		end
		assert(looked, "the card that waited is lost")
	end
	do -- coins come out of the camera point they are given, below no top bar
		local at = V2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.36)
		load("Reward").collect("coin", at, 10)
		local icon, k = find(pg.SalonReward, "Icon"), pg.SalonReward.UIScale.Scale
		assert(math.abs(icon.Position.X.Offset * k - at.X) < 1 and math.abs(icon.Position.Y.Offset * k + cut.top - at.Y) < 1, "coins start at " .. icon.Position.Y.Offset * k + cut.top .. ", not " .. at.Y)
		run(6)
		pg.SalonReward:Destroy()
	end
	HUD.setProfile(profile)
	Card.place("game")
	local info = {seed = 10, order = {name = "Flossie Flo", patience = 100, services = table.create(7, {kind = "wash", label = "Wash"})}}
	info.order.services[2] = {kind = "haircut"}
	local view = person()
	HUD.setCustomer(info, view, 1)
	local ctx = {order = info.order, view = view, guard = 3, held = {id = "proscissors"}}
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
			local rest = input.Position.Y.Offset
			run(0.5)
			assert(input.Position.Y.Offset == rest and Lobby.sheet.current().side.Visible and find(lobby, "Clip").Visible, "the card keeps its shape over the keyboard")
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
			click(lobby, "Saves")
			run(0.2)
			assert(held and Lobby.sheet.current().name == "Slots", "my salons, straight from the pause")
			Lobby.sheet.close()
			run(0.2)
			click(lobby, "Spectate")
			run(0.2)
			assert(held and find(lobby, "Watch1"))
			Lobby.sheet.close()
			click(lobby, "Resume")
			run(0.2)
			assert(not held)
			do -- the salon paused itself (server/Room.asleep)
				local pause, shared = load("HudPause"), loaded.Lobby.shared
				shared.idle, shared.paused, held, many = true, true, true, true
				pause.idle(false, false, HUD.pause)
				assert(held and not Lobby.up(), "no room for the sheet, nobody back")
				pause.idle(false, true, HUD.pause)
				run(0.2)
				assert(not held, "back at the controls under another screen")
				held = true
				pause.idle(true, false, HUD.pause)
				run(0.2)
				local sheet = Lobby.sheet.current()
				assert(sheet.name == "Pause" and sheet.side.Text == "TIMER PAUSED" and string.find(sheet.status.Text, "nobody touched", 1, true), "the pause sheet says why, in company too")
				check("idle pause", {lobby}, 8)
				click(lobby, "Resume")
				run(0.2)
				assert(not held and not Lobby.up(), "one of them resumes")
				pause.idle(true, false, HUD.pause)
				held, shared.idle, shared.paused = "untouched", nil, false
				pause.refresh()
				run(0.2)
				assert(held == "untouched" and not Lobby.up() and not pause.held(), "a partner resumed: the sheet goes by itself")
				held, many = false, false
			end
			mockOwner = { slot = 1, cash = 10000, day = 2, passes = { timeStone = true } }
			click(ui, "SettingsKey")
			run(0.2)
			check("owner pause", {lobby}, 9)
			click(lobby, "Developer")
			check("test slot", {lobby}, 9)
			for _, id in { "Day", "Orders", "Passes", "Skin", "Daily", "Closing", "Salon" } do
				click(lobby, id)
				check("test " .. id, {lobby}, if id == "Skin" then 12 elseif id == "Orders" then 9 else 8)
				if id == "Daily" then
					click(lobby, "dailyNext")
					run(0.2)
					assert(Lobby.sheet.current().name == "Today" and held, "the card, over the held salon")
					Lobby.sheet.close()
					run(0.2)
					assert(find(lobby, "dailyNext") and held, "and back to the same keys")
				end
				click(lobby, "Back")
			end
			click(lobby, "Back")
			click(lobby, "Rules")
			run(0.6)
			assert(held, "the clock waits while the rules are open")
			assert(find(modal, "AddSong").Visible)
			check("rules", {modal}, 13)
			local tracks = find(modal, "Rules")
			local last = load("Config").MUSIC[#load("Config").MUSIC]
			local song = find(tracks, last.id)
			assert(song.Position.Y.Offset + song.Size.Y.Offset <= tracks.CanvasSize.Y.Offset, "last song below the scroll limit")
			-- a finger that lands on a slider and goes up scrolls the page; sideways, or a tap, sets it
			local users, slider = services.UserInputService, find(modal, "distance")
			local was = HUD.settings.distance
			local function drag(x, y)
				local finger = {UserInputType = Enum.UserInputType.Touch, Position = V2.new(5000, 100)}
				slider.InputBegan.fire(finger)
				finger.Position = V2.new(5000 + x, 100 + y)
				users.InputChanged.fire(finger)
				users.InputEnded.fire(finger)
			end
			drag(3, -40)
			assert(HUD.settings.distance == was and tracks.ScrollingEnabled ~= false, "scrolling moved a slider")
			drag(20, 3)
			assert(HUD.settings.distance == 1 and tracks.ScrollingEnabled, "a slider does not follow the finger")
			HUD.settings.distance = was
			click(modal, "twoThumb")
			Touch.setTwoThumb(true)
			click(modal, "CloseRules")
			run(0.6)
			assert(not held, "and runs again once they are shut")
			do -- a new save in the middle of the game: the title, and PUNCH IN there goes through "play" (the film) with the clock held until it says so
				local log = {}
				HUD.on("title", function(fresh) table.insert(log, if fresh then "fresh" else "visit") end)
				HUD.on("back", function() table.insert(log, "back") end)
				HUD.on("play", function(go, release)
					table.insert(log, "play")
					assert(held and release, "the new salon's clock runs during the film")
					release()
					go()
				end)
				local function punch(want, why)
					run(0.6)
					assert(HUD.titled() and held, "no title: " .. why)
					click(modal, "PunchIn")
					run(0.3)
					click(lobby, "Slot1")
					run(1.5)
					assert(not HUD.titled() and not held and table.concat(log, " ") == want, why .. ": " .. table.concat(log, " "))
					table.clear(log)
				end
				HUD.enter()
				HUD.newSalon()
				punch("fresh back play", "from the game")
				click(ui, "SettingsKey")
				run(0.2)
				click(lobby, "MainMenu")
				run(0.2)
				loaded.HudPause.enter() -- (as init.client's enterSalon)
				held = false
				HUD.enter()
				HUD.newSalon()
				punch("visit back fresh back play", "from the title gone back to")
				mockOwner = { day = 2, cash = 0, passes = {} } -- the owner's key: a blank test slot, then the same way
				click(ui, "SettingsKey")
				run(0.2)
				click(lobby, "Developer")
				check("owner start", {lobby}, 4)
				click(lobby, "Film")
				assert(devAsked == "film", "the key asks for something else")
				punch("fresh back play", "from the owner's key")
				for _, name in { "title", "back", "play" } do HUD.on(name, nil) end
				mockOwner = nil
			end
		end
		for _, id in {"proscissors", "blush", "foam"} do
			ctx.held.id = id
			many = id ~= "foam"
			Touch.set(true, false, true, false, 0)
			local Lobby = loaded.Lobby
			local mode, crewOf, manyOf = Lobby.mode, Lobby.crew, Lobby.many
			local rivals, on = {{id = 1, seat = 1}, {id = 2, seat = 2}}, "compete"
			Lobby.mode, Lobby.crew = function() return on end, function() return rivals end
			Lobby.many = function() return not Lobby.watch and #rivals > 1 end
			local seated = { [2] = if many then { order = { name = "Bo" } } else nil, [3] = { order = { name = "Bo" } } }
			local function chairs(want, why)
				HUD.bindChairs(seated, {})
				for i = 1, 4 do
					assert(find(ui, "Chair" .. i).Visible == (want and i <= 2), "chair " .. i .. ": " .. why)
				end
			end
			for _, other in {"shop", "coop"} do
				on = other
				chairs(false, "chairs outside Compete: " .. other)
			end
			on = "compete"
			Lobby.watch = true
			chairs(false, "chairs for a spectator")
			Lobby.watch = false
			local gone = table.remove(rivals)
			chairs(false, "alone, the duel not yet over")
			table.insert(rivals, gone)
			chairs(many, "Compete (3: a customer nobody works on)")
			if many then
				local here, there = find(ui, "Chair1"), find(ui, "Chair2")
				assert(find(here, "You").Visible and not find(here, "Who") and find(there, "Who") and not find(there, "You").Visible, "who is in which chair")
			end
			HUD.update(0.5, ctx)
			run(0.6)
			player:SetAttribute("StayAt", 100000 + 754)
			HUD.update(0.1, ctx)
			assert(find(ui, "StayGift").Visible, "no playtime gift with " .. id)
			HUD.reaching = true
			HUD.update(0.1, ctx)
			assert(desktop or not find(ui, "StayGift").Visible, "the gift over what is in the hair")
			HUD.reaching = false
			HUD.update(0.1, ctx)
			check(id .. ", Compete", screens, 14)
			Lobby.mode, Lobby.crew, Lobby.many = mode, crewOf, manyOf
			HUD.bindChairs({ [2] = { order = { name = "Bo" } } }, {}) -- (solo, somebody left in another chair)
			HUD.update(0.5, ctx)
			run(0.6)
			assert(find(ui, "cut1"), "missing haircut on ticket")
			assert(find(pg.SalonTouch, "Use").Visible == two, "USE in wrong scheme")
			local plugs, left = find(ui, "Plugs"), find(ui, "PlugsLeft")
			assert(plugs.Visible == (id == "foam") and not left.Visible and find(plugs, "Price").Visible and find(plugs, "Minutes").Text == "30 MIN", "the Nose Plugs with " .. id)
			check(id, screens, 14)
			loaded.Lobby.shared.plugs = 100000 + 1798
			HUD.update(0.1, ctx)
			run(1)
			HUD.update(0.1, ctx)
			assert(not plugs.Visible and left.Visible == (id == "foam" or not two) and (not left.Visible or find(left, "Time").Text == "29:58"), "the Nose Plugs' clock with " .. id)
			check(id .. ", plugged", screens, 14)
			loaded.Lobby.shared.plugs = nil
			loaded.Lobby.watch = true
			HUD.update(0.1, ctx)
			assert(not plugs.Visible and not left.Visible, "nose plugs for a spectator")
			loaded.Lobby.watch = false
			HUD.update(0.1, ctx)
			if id == "proscissors" or id == "blush" then
				click(pg.SalonTouch, if id == "proscissors" then "Guard5" else "Swatch7")
				run(0.1)
				assert(chosen == (if id == "proscissors" then 5 else 7), "last palette tap routed to wrong tool")
			end
		end
	end
	stayGift(ui, HUD, ctx)
	circle(ui, HUD, ctx)
	-- the bar under each level: half cut, cut too short, done, a customer who does not need it
	local function patch(good, short, done, spoilt) return {cells = 10, good = good, short = short, long = 10 - good - short, done = done, spoilt = spoilt} end
	ctx.held.id = "proscissors"
	view.state.bars = {patch(5, 0, false, false), patch(4, 6, true, true), patch(9, 0, true, false), patch(0, 0, false, false), {cells = 0, good = 0, short = 0, long = 0, done = false, spoilt = false}}
	HUD.update(0.5, ctx)
	run(0.6)
	local rack = find(pg.SalonTouch, "Guards")
	local function part(i, name) return find(rack.kids[i], name) end
	local function filled(i) return part(i, "Bar").kids[3].Size.X.Scale end
	assert(math.abs(filled(1) - 0.5) < 0.01 and not part(1, "Mark").Visible and not part(1, "NoNeed").Visible, "half a patch is half a bar")
	assert(part(2, "Mark").Visible and find(part(2, "Mark"), "TextLabel").Visible and part(2, "Short").Visible and part(2, "Short").Size.X.Scale == 1 and not part(1, "Short").Visible, "cut too short is not shown")
	assert(part(3, "Mark").Visible and part(3, "Mark").Glyph.Visible and not part(3, "Short").Visible, "a finished level has no tick")
	assert(filled(4) == 0 and part(4, "Bar").Visible, "an untouched level still has its bar")
	assert(part(5, "NoNeed").Visible and not part(5, "Bar").Visible and not part(5, "Mark").Visible, "a level nobody needs has a bar")
	local tray = find(pg.SalonTouch, "Choices")
	for _, holder in rack.kids do
		if holder.ClassName ~= "TextButton" then continue end
		local y = tray.Size.Y.Offset + rack.Position.Y.Offset - rack.Size.Y.Offset + holder.Position.Y.Offset
		for _, name in {"Bar", "Mark"} do
			local o = find(holder, name)
			assert(y + o.Position.Y.Offset + (1 - o.AnchorPoint.Y) * o.Size.Y.Offset + 2 <= tray.Size.Y.Offset, name .. " cut off by the tray")
		end
	end
	check("level bars", screens, 14)
	part(1, "Short").Visible = true
	HUD.update(0.5, ctx)
	run(0.6)
	assert(part(1, "Short").Visible, "a bar that did not change was drawn again")
	view.state.bars = nil
	-- the lesson about levels: pick the number, cut what glows until its bar is full, what the bars say, the rest
	do
		local taught, was = nil, loaded.Phone.teach
		loaded.Phone.teach = function(text) taught = text or taught end
		local function says(words) assert(taught and taught:find(words, 1, true), words .. " is not what it teaches: " .. tostring(taught)) end
		HUD.setCustomer({ seed = 990, order = { name = "Lee", price = 10, guide = "clippers", services = { { kind = "haircut", style = "buzz", label = "Buzz Cut" } } } }, view, 1)
		ctx.order, ctx.guard = HUD.order, 5
		says("Spray first!")
		HUD.event("grab:proscissors") -- (nor by cutting with what they hold)
		HUD.event("cut")
		says("Spray first!")
		HUD.event("grab:spray")
		says("Tap the hair until it is wet!")
		HUD.event("spray")
		says("Pro Scissors")
		HUD.event("grab:proscissors")
		says("Pick the length!")
		HUD.update(0.5, ctx)
		HUD.update(0.5, ctx)
		assert(find(ui.Parent, "Ring").Visible, "no ring round the number")
		assert(HUD.picking(), "the level is theirs to pick")
		HUD.update(0.5, ctx)
		HUD.event("cut")
		HUD.update(0.5, ctx)
		says("Pick the length!")
		away = true -- (no ring: this view has no head to put it round)
		ctx.guard = 1 -- (the one the ticket is at)
		HUD.update(0.5, ctx)
		HUD.update(0.5, ctx)
		says("Cut what glows!")
		HUD.event("cut")
		HUD.update(0.5, ctx)
		says("Cut what glows!")
		view.state.bars = {patch(9, 0, true, false)}
		HUD.update(0.5, ctx)
		HUD.update(0.5, ctx)
		says("Watch the bars!")
		away = false
		HUD.update(0.5, ctx)
		assert(find(ui.Parent, "RingWord").Text == "LOOK!", "nothing points at the bar")
		run(1) -- (the ticket slides in)
		check("level lesson", screens, 14)
		run(13)
		away = true
		HUD.update(0.5, ctx)
		says("Fill every bar!")
		view.state.bars = nil
		HUD.endTutorial()
		local lesson, saw = { seed = 991, order = { name = "Lee", price = 10, services = { { kind = "haircut", style = "trim", label = "Trim" } } } }, profile.spraySeen
		local benchOf = loaded.Config.toolCFrame
		loaded.Config.toolCFrame = function() return { Position = { X = 0, Y = 0, Z = 5 } } end
		-- the spray bottle, for whoever skipped the tutorial: still day 1, a quarter into a haircut, and once
		HUD.setDay({open = true, n = 1, size = 6, done = 2, cash = 75, target = 125})
		profile.spraySeen, scored = nil, 20
		HUD.setCustomer(lesson, view, 1)
		ctx.order, taught = HUD.order, nil
		HUD.update(0.5, ctx)
		local tools = find(ui, "Now")
		assert(tools.spray and tools.proscissors and find(tools, "Guard1"), "haircut must keep both tools and the level")
		assert(tools.spray.Size.X.Offset >= 44 and tools.spray.Size.Y.Offset >= 44, "small spray bottle")
		click(tools, "spray")
		assert(picked == "spray", "the second tool must take the bottle")
		click(tools, "proscissors")
		assert(picked == "proscissors", "can switch straight back to scissors")
		scored = 38
		HUD.update(0.5, ctx)
		assert(not taught and not profile.spraySeen, "too early: " .. tostring(taught))
		scored = 41
		HUD.update(0.5, ctx)
		says("Spray to cut faster!")
		assert(not profile.spraySeen, "told is not sprayed")
		scored = 75
		HUD.update(0.5, ctx)
		HUD.event("cut")
		HUD.event("grab:proscissors")
		says("Spray to cut faster!")
		HUD.event("grab:spray")
		says("Tap the hair until it is wet!")
		HUD.event("spray")
		says("Now cut!")
		HUD.update(0.5, ctx)
		assert(profile.spraySeen, "it would be taught again")
		HUD.event("grab:proscissors")
		HUD.endTutorial()
		taught, lesson = nil, table.clone(lesson)
		lesson.seed, scored = 992, 20
		HUD.setCustomer(lesson, view, 1)
		HUD.update(0.5, ctx)
		scored = 60
		HUD.update(0.5, ctx)
		assert(not taught, "the spray bottle is explained once")
		-- from day 2: before the first snip, scissors in hand or not, told on day 1 or not
		HUD.setDay({open = true, n = 2, size = 6, done = 2, cash = 75, target = 125})
		for i, tool in { "proscissors", "none" } do
			HUD.endTutorial()
			profile.spraySeen, taught, lesson = nil, nil, table.clone(lesson)
			lesson.seed, scored, ctx.held = 980 + i, 0, if tool == "none" then nil else { id = tool }
			HUD.setCustomer(lesson, view, 1)
			ctx.order = HUD.order
			HUD.update(0.5, ctx)
			says("Spray first!")
			HUD.event("cut")
			says("Spray first!")
			view.hairWetUntil = os.clock() + 99
			HUD.update(0.5, ctx)
			view.hairWetUntil = nil
			says("Now cut!")
			assert(profile.spraySeen, "it would be taught again")
		end
		ctx.held = { id = "proscissors" }
		HUD.setDay({open = true, n = 12, size = 6, done = 2, cash = 75, target = 125})
		-- the first lesson about levels has the spraying in it, and goes on where it was
		HUD.endTutorial()
		lesson = { seed = 993, order = { name = "Lee", price = 10, guide = "mohawk", services = { { kind = "haircut", style = "trim", label = "Trim" } } } }
		scored = 20
		HUD.setCustomer(lesson, view, 1)
		ctx.order = HUD.order
		says("Spray first!")
		HUD.event("grab:spray")
		HUD.event("spray")
		HUD.event("grab:safetyscissors")
		says("Cut! Hold and drag") -- (nothing has levels here)
		scored = 45
		HUD.update(0.5, ctx)
		says("Cut! Hold and drag")
		HUD.endTutorial()
		-- the mask is off: over to the haircut, unless it is done or the mask tore
		local real, mask = loaded.Orders.score, 100
		loaded.Orders.score = function() return { steps = { { kind = "haircut", score = scored }, { kind = "mask", score = mask } } } end
		local tool = ctx.held
		for i, case in { { 20, 100, true }, { 90, 100, false }, { 20, 40, false } } do
			lesson = { seed = 993 + i, order = { name = "Lee", price = 10, services = { { kind = "haircut", style = "trim", label = "Trim" }, { kind = "mask", label = "Mask" } } } }
			HUD.setCustomer(lesson, view, 1)
			ctx.order, ctx.held, taught, scored, mask = HUD.order, nil, nil, case[1], case[2]
			view.state.mask, view.state.peeled = 1, false
			HUD.update(0.5, ctx)
			assert(not taught, "the mask is still on")
			view.state.peeled = 1
			HUD.update(0.5, ctx)
			assert((taught ~= nil and taught:find("Nice peel! They still want a trim!", 1, true) ~= nil) == case[3], "peeled, case " .. i .. ": " .. tostring(taught))
			assert(not case[3] or HUD.nextTool() == "spray", "peeled, hair dry: " .. tostring(HUD.nextTool()))
			HUD.endTutorial()
		end
		view.state.mask, view.state.peeled = 0, nil
		-- the make-up on loan is on. What comes next is what the customer needs, not always the scissors: water when they are thirsty,
		-- the bottle while the hair is dry; then on with the lesson where it was
		mask = 100
		HUD.setUnlocked({ starter = true, cooler = true })
		for i, case in { { true, false }, { false, false }, { true, true }, { false, true } } do
			local thirsty, wet = case[1], case[2]
			lesson = { seed = 1010 + i, order = { name = "Lee", price = 10, lent = "lipstick", services = { { kind = "haircut", style = "trim", label = "Trim" } } } }
			HUD.setCustomer(lesson, view, 1)
			ctx.order, ctx.held, scored, view.state.watered = HUD.order, { id = "lipstick" }, 20, nil
			view.hairWetUntil = if wet then os.clock() + 99 else nil
			HUD.event("grab:lipstick")
			HUD.event("makeup")
			says("Like it?")
			HUD.lesson.go(HUD.lesson.state.step + 1) -- (read for 10 s)
			ctx.order.thirsty = thirsty or nil
			for _ = 1, 2 do HUD.update(0.5, ctx) end
			if thirsty then
				says("They are thirsty! Tap TOOLS, then the Water Cup!")
				assert(HUD.nextTool() == "cup", "thirsty, and it points at " .. tostring(HUD.nextTool()))
				ctx.held = { id = "cup" }
				HUD.update(0.5, ctx)
				says("Water!")
				view.state.watered = true
				for _ = 1, 3 do HUD.update(0.5, ctx) end
			end
			if not wet then
				says("Spray first!")
				assert(HUD.nextTool() == "spray", "dry hair, and it points at " .. tostring(HUD.nextTool()))
				view.hairWetUntil = os.clock() + 99
				HUD.update(0.5, ctx)
			end
			says("Now the real job!")
			view.hairWetUntil = nil
			HUD.endTutorial()
		end
		-- the wrong tool taken by accident, or theirs put down, in the middle of any lesson: the note stays and points back at the right one
		do
			local L, tools, steps, toolOf = HUD.lesson, loaded.Orders.toolsFor, nil, nil
			local next0, also, set = loaded.Orders.nextStep, loaded.Orders.alsoDoes, view.maskSetFraction
			local seed, owned = 5000, { starter = true }
			mask = 0 -- (that job is not done)
			for _, u in loaded.Config.UNLOCKS do owned[u.id] = true end
			HUD.setUnlocked(owned)
			loaded.Orders.toolsFor = function() return { "proscissors" }, 1 end -- (the ticket itself asks for the scissors)
			loaded.Orders.nextStep = function() return 1, "proscissors" end
			loaded.Orders.alsoDoes = function() return false end
			local cases = {}
			for name in L.guides do table.insert(cases, { guide = name }) end
			for name in L.loans do table.insert(cases, { lent = name }) end
			table.insert(cases, { guide = "wash", lent = "toothbrush" }) -- what they bought and a loan in one visit
			table.insert(cases, { first = true })
			for _, case in cases do
				seed += 1
				HUD.endTutorial()
				local order = { name = "Lee", price = 10, guide = case.guide, lent = case.lent, services = { { kind = "haircut", style = "trim", label = "Trim" } } }
				view.hairWetUntil, view.state.mask = os.clock() + 9999, 0
				HUD.setCustomer({ seed = seed, order = order }, view, 1)
				ctx.order, ctx.held = order, nil
				local own = case.guide and L.guides[case.guide]
				steps = if case.first then L.first elseif own and (own.afterCut or own.quarter) then own else L.steps()
				L.set(steps)
				toolOf = nil
				for i, s in ipairs(steps) do
					toolOf = s.key:match("^grab:(.+)") or toolOf
					local work = not s.key:find("^grab:") and not s.secs and not s.wet and not s.aside and s.key ~= "finish"
					if work and not (toolOf and toolOf:find("scissors")) then
						for _, wrong in { "proscissors", "spray", "cream", "cup", "none" } do
							if wrong ~= "none" and toolOf and loaded.Config.TOOL_KEY[wrong] == loaded.Config.TOOL_KEY[toolOf] then continue end
							L.go(i)
							local key = steps[i].key
							ctx.held = if wrong == "none" then nil else { id = wrong }
							if wrong ~= "none" then HUD.event("grab:" .. wrong) end
							scored = 20
							view.maskSetFraction = function() return if key == "dry" then 0 else 1 end -- (a dab that has dried)
							view.state.mask = if key == "mask" then 1 else 0
							view.state.strip = if case.guide == "strips" then true else nil
							HUD.update(0.5, ctx)
							HUD.update(0.5, ctx)
							local say = `{case.guide or case.lent or "first"} + {case.lent or ""} step {i} ({key}), took {wrong}`
							assert(L.state.active and L.steps()[L.state.step].key == key, say .. ": now at " .. tostring(L.state.active and L.steps()[L.state.step].key))
							if toolOf and not L.noPointer[key] and not ({ peel = 1, tug = 1, massage = 1, pop = 1 })[key] then
								assert(HUD.nextTool() == loaded.Config.rung(toolOf, loaded.Orders.kit), say .. ": points at " .. tostring(HUD.nextTool()))
							end
						end
					end
				end
			end
			-- nor does the loan's own work finish the wash before it
			seed += 1
			local order = { name = "Lee", price = 10, guide = "wash", lent = "toothbrush", services = { { kind = "wash", label = "Face Wash" } } }
			HUD.setCustomer({ seed = seed, order = order }, view, 1)
			ctx.order = order
			HUD.event("grab:foam")
			HUD.event("grab:toothbrush")
			HUD.event("brush")
			assert(L.steps()[L.state.step].key == "wash", "brushing teeth is not soap: " .. L.steps()[L.state.step].key)
			HUD.endTutorial()
			view.hairWetUntil, view.state.mask, view.maskSetFraction, scored = nil, 0, set, 20
			view.state.strip = nil
			loaded.Orders.toolsFor, loaded.Orders.nextStep, loaded.Orders.alsoDoes = tools, next0, also
			HUD.setUnlocked({ starter = true, cooler = true })
		end
		-- thirsty in the middle of a cut: the cup, then back to the same note. Skipped: it does not come back.
		lesson = { seed = 1020, order = { name = "Lee", price = 10, guide = "mohawk", services = { { kind = "haircut", style = "trim", label = "Trim" } } } }
		HUD.setCustomer(lesson, view, 1)
		ctx.order, ctx.held, view.state.watered = HUD.order, { id = "safetyscissors" }, nil
		view.hairWetUntil = os.clock() + 99
		for _ = 1, 3 do HUD.update(0.5, ctx) end
		says("Cut! Hold and drag")
		ctx.order.thirsty = true
		HUD.update(0.5, ctx)
		says("They are thirsty!")
		view.state.watered = true
		for _ = 1, 3 do HUD.update(0.5, ctx) end
		says("Cut! Hold and drag")
		view.state.watered = nil
		HUD.update(0.5, ctx)
		says("They are thirsty!")
		HUD.endTutorial()
		taught = nil
		for _ = 1, 3 do HUD.update(0.5, ctx) end
		assert(not taught and not HUD.teaching(), "a skipped lesson came back: " .. tostring(taught))
		view.hairWetUntil, view.state.watered = nil, nil
		HUD.setUnlocked({ starter = true })
		-- makeup: taught once for each kind, on its own part of the ticket; with the wrong colour picked the ring goes to the right one
		local cheeks, leftOf = { true }, loaded.Orders.makeupLeft
		loaded.Orders.makeupLeft = function(_, kind) return if kind == "blush" then cheeks else {} end
		loaded.Orders.score = function() return { steps = { { kind = "makeup", style = "lips", score = 100 }, { kind = "makeup", style = "blush", score = 90 } } } end
		lesson = { seed = 999, order = { name = "Lee", price = 10, services = { { kind = "makeup", style = "lips", color = 1, label = "" }, { kind = "makeup", style = "blush", color = 4, label = "" } } } }
		HUD.setCustomer(lesson, view, 1)
		away = false
		ctx.order, ctx.held, ctx.color, taught = HUD.order, { id = "blush" }, 2, nil
		for _ = 1, 3 do HUD.update(0.5, ctx) end
		says("Paint the cheeks! Rub until the stripes are gone!")
		assert(not profile.blushSeen, "only begun: not saved as taught")
		assert(find(ui.Parent, "RingWord").Text == "TAP!", "the wrong colour: the ring is on the right one")
		ctx.color = 4
		HUD.update(0.5, ctx)
		assert(find(ui.Parent, "RingWord").Text == "RUB!", "the right colour: the ring is on the cheek")
		HUD.event("makeup")
		HUD.update(0.5, ctx)
		says("Paint the cheeks!")
		cheeks = {}
		HUD.update(0.5, ctx)
		assert(not HUD.teaching(), "done")
		assert(profile.blushSeen and not profile.lipsSeen, "blush is the one that was explained")
		cheeks, taught = { true }, nil
		HUD.update(0.5, ctx)
		assert(not taught, "blush is explained once")
		-- bad at it twice in a row: that lesson comes again with the next customer who wants it, once, and never in Compete
		local mode, sort = loaded.Lobby.mode, 990
		local function sits(poor, extra)
			sort -= 1
			HUD.endTutorial()
			profile.poor, taught, ctx.held = poor, nil, nil
			local o = { name = "Lee", price = 10, services = { { kind = "wash", label = "" }, { kind = "makeup", style = "blush", color = 4, label = "" } } }
			for k, v in extra or {} do o[k] = v end
			HUD.setCustomer({ seed = sort, order = o }, view, 1)
			ctx.order = HUD.order
		end
		sits({ blush = 1 })
		assert(not HUD.teaching(), "one bad score is no pattern")
		loaded.Lobby.mode = function() return "compete" end
		sits({ blush = 2 })
		assert(not HUD.teaching() and profile.poor.blush == 2, "not in Compete, and still owed")
		loaded.Lobby.mode = mode
		sits({ blush = 2 }, { guide = "wash" })
		assert(profile.poor.blush == 2, "a purchase's lesson goes first")
		sits({ blush = 2 })
		says("Let's try that again!")
		assert(HUD.lesson.steps()[1].key == "grab:blush" and not profile.poor.blush, "blush, and off the count")
		sits(profile.poor)
		assert(not HUD.teaching(), "only once")
		for key, first in { haircut = "grab:spray", wash = "grab:foam" } do
			sits({ [key] = 2 }, { services = { { kind = "haircut", style = "trim", label = "" }, { kind = "wash", label = "" } } })
			assert(HUD.lesson.steps()[1].key == first, key .. ": " .. HUD.lesson.steps()[1].key)
		end
		sits({ thirst = 2 })
		assert(not HUD.teaching(), "nobody is thirsty yet")
		ctx.order.thirsty = true
		HUD.update(0.5, ctx)
		says("They are thirsty!")
		assert(not profile.poor.thirst, "the water, off the count")
		HUD.endTutorial()
		profile.poor = nil
		ctx.color, away, loaded.Orders.makeupLeft = nil, true, leftOf
		ctx.held, loaded.Orders.score = tool, real
		loaded.Config.toolCFrame = benchOf
		profile.spraySeen, scored = saw, nil
		HUD.endTutorial()
		loaded.Phone.teach, away = was, false
		HUD.setCustomer(info, view, 1)
		ctx.order, ctx.guard = info.order, 3
		HUD.update(0.5, ctx)
	end
	walkGuides(view, ctx, info)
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
	warning()
	assert(find(ui, "Notice").Text:find("long message") and find(ui, "Status").Visible, "a notice goes on beside the warning")
	for action, title in { pop = "HOLD!", rinse = "RINSE", peel = "PEEL", towel = "HEAT" } do
		HUD.meter(0.5, 0.3, 0.6, action)
		HUD.update(0.1, ctx)
		assert(find(ui, "Notice").Text == title, action .. " meter has wrong label")
		assert(find(ui, "Under").Visible and find(ui, "Under").Text:find("long message"), "notice hidden by the " .. action .. " gauge")
	end
	assert(find(ui, "Squeeze").Visible and not find(ui, "Wallet").Visible, "gauge competes with cash")
	HUD.meter(nil)
	ctx.held.id = "cream"
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text:find("long message") and not find(ui, "Under").Visible, "notice hidden by the dot count")
	ctx.held.id = "foam"
	local oldHead = view.headPosition
	view.headPosition = function() return spot3(w * 0.65, h / 2, 1.8) end
	HUD.update(20, ctx)
	assert(not find(ui, "Status").Visible, "notice over head at zoom")
	view.headPosition = oldHead
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Visible and find(ui, "Notice").Text:find("long message"), "notice expired during close-up")
	for _ = 1, 4 do HUD.update(10, ctx) end
	ctx.held.id = "cream"
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text == "7 dots left" and not find(pg.SalonOverlay, "DotsLeft").Visible, "dot count over customer")
	view.strip = {p = 0.5, count = 25, pulled = function() return 10 end}
	ctx.held.id = "foam"
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text:find("PORES EMPTIED") and not find(pg.SalonOverlay, "PoresLeft").Visible, "strip count over customer")
	view.strip = nil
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
	HUD.meter(0.5, 0.3, 0.6, "pop")
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text == "HOLD!" and find(ui, "Under").Text:find("Pop it!"), "lesson hidden by its gauge")
	HUD.meter(nil)
	HUD.update(0.1, ctx)
	assert(find(ui, "Notice").Text:find("Pop it!") and not find(ui, "Under").Visible, "lesson left under no gauge")
	HUD.endTutorial()
	-- the mud lesson waits for enough mud, then for it to dry
	local toolsFor, painted, set = loaded.Orders.toolsFor, 1, 0
	loaded.Orders.toolsFor = function() return {"maskbrush", "hands"}, painted end
	view.maskSetFraction = function() return set end
	away = true -- (no ring: this view has no face to put it round)
	HUD.setCustomer({order = {guide = "mask", services = {{kind = "mask", label = "Face Mask"}}}, seed = 12}, view, 1)
	ctx.order = {guide = "mask", services = {{kind = "mask", label = "Face Mask"}}}
	HUD.event("grab:maskbrush")
	HUD.event("mask")
	local function note(want)
		HUD.update(1, ctx)
		HUD.update(1, ctx)
		local text = find(ui, "Notice").Text
		assert(text:find(want), "mud lesson says " .. text .. ", not " .. want)
	end
	note("Paint!")
	painted = 2
	note("Wait!")
	set = 1
	note("Peel!")
	local State = loaded.CustomerState
	State.mayRecoat, painted, set = function() return true end, 1, 0
	note("Paint!") -- it tore
	State.mayRecoat = noop
	HUD.endTutorial()
	-- the drying gauge beside the face: fills, says what to do, goes with the first pull, and stays clear of the notices
	local dry, head = find(pg.SalonOverlay, "Drying"), view.headPosition
	away, view.state.mask, view.headPosition = false, 1, function() return spot3(w / 2, h / 2, 3) end
	for _, c in {{0, nil}, {0.5, "DRYING"}, {1, "PEEL!"}} do
		set = c[1]
		HUD.update(0.1, ctx)
		assert(dry.Visible == (c[2] ~= nil) and (not c[2] or dry.Action.Text == c[2]), "drying gauge at " .. set)
	end
	local k = dry.UIScale.Scale
	assert(dry.Position.X.Offset + 30 * k < w - Phone.width and dry.Position.Y.Offset - 164 * k >= 0 and dry.Position.Y.Offset + 110 * k <= h + cut.top, "drying gauge off the screen")
	view.headPosition = function() return spot3(w / 2, h / 2, 5.3) end -- (as far as they sit)
	HUD.update(0.1, ctx)
	local stud = cam.ViewportSize.Y / (2 * 5.3 * math.tan(math.rad(35)))
	assert(w < 600 or onCamera(dry) - 41 * k > w / 2 + 0.85 * stud, string.format("%dx%d: the drying gauge over the face", d[1], d[2])) -- (its needle is 82 wide)
	do -- under SKIP and the row of keys, over the level cards
		local skip, tray, u = find(ui, "Skip"), find(pg.SalonTouch, "Choices"), ui.UIScale.Scale
		local tool = ctx.held
		for _, id in {"foam", "proscissors"} do
			for _, taught in {false, true} do
				HUD.endTutorial()
				if taught then
					local order = {name = "Lee", price = 10, guide = "pores", services = {{kind = "wash", label = "Wash"}}}
					HUD.setCustomer({seed = 7000, order = order}, view, 1)
					ctx.order = order
				end
				ctx.held = {id = id}
				HUD.update(0.1, ctx)
				HUD.update(0.1, ctx)
				run(1)
				HUD.update(0.1, ctx)
				assert(dry.Visible and skip.Visible == taught and tray.Visible == (id == "proscissors"), "not the scene that was meant")
				local g = dry.UIScale.Scale
				local top, bottom = dry.Position.Y.Offset - 164 * g - cut.top, dry.Position.Y.Offset + 110 * g - cut.top
				assert(g > 0.2 and top >= ((if taught then skip.Position.Y.Offset else 6) + 44) * u, string.format("%dx%d: the drying gauge on SKIP or the keys", d[1], d[2]))
				assert(bottom <= h - (if tray.Visible then 78 * u else 0), string.format("%dx%d: the drying gauge on the level cards", d[1], d[2]))
			end
			HUD.setCustomer(info, view, 1)
			ctx.order = info.order
		end
		ctx.held = tool
		HUD.endTutorial()
	end
	view.sheet = {p = 0.1}
	HUD.update(0.1, ctx)
	assert(not dry.Visible, "the gauge stands in the way of the peel")
	away, view.sheet, view.state.mask, view.headPosition = true, nil, 0, head
	-- clay: the dots under the mud count, whatever better tool is owned
	ctx.order = {guide = "clay", services = {{kind = "pores", label = "Pore Clean"}}}
	HUD.setCustomer({order = ctx.order, seed = 13}, view, 1)
	HUD.event("grab:maskbrush")
	HUD.event("mask")
	note("Paint!")
	local plugsLeft = State.plugsLeft
	State.plugsLeft = function() return 7, 7 end
	note("Wait!")
	State.plugsLeft = plugsLeft
	HUD.endTutorial()
	-- a late tool on loan (Shared.Taste): take it, try it, when it can be theirs, and out of the way again
	HUD.setUnlocked({starter = true, lent = "toothbrush"})
	ctx.order, ctx.held = {lent = "toothbrush", services = {{kind = "haircut", style = "trim", label = "Trim"}}}, nil
	HUD.setCustomer({order = ctx.order, seed = 14}, view, 1)
	local toolCFrame = loaded.Config.toolCFrame
	loaded.Config.toolCFrame = function() return { Position = { Z = 99 } } end -- (out of sight: no ring to place in this shim)
	note("On loan: Toothbrush!")
	loaded.Config.toolCFrame = function() return { Position = spot3(w * 0.4, h / 2, 5) } end
	do -- turned to its bench
		local rig = loaded.CameraRig
		local view = rig.view
		rig.view = function() return loaded.Config.TOOL_BY_ID.toothbrush.view end
		HUD.update(0.1, ctx)
		rig.view = view
		local rx = onCamera(HUD.lesson.ring)
		assert(HUD.lesson.ring.Visible and math.abs(rx - w * 0.4) < 0.01, string.format("%dx%d: the ring is %.0f px off the lent tool", d[1], d[2], rx - w * 0.4))
	end
	loaded.Config.toolCFrame = function() return { Position = { Z = 99 } } end
	HUD.event("grab:toothbrush")
	note("Try it!")
	HUD.event("brush")
	HUD.update(1, ctx)
	local said = "" -- (two lines to a page)
	for _ = 1, 8 do
		said ..= find(ui, "Notice").Text:gsub("\n", " ") .. " "
		HUD.update(1, ctx)
	end
	assert(said:find("Like it%?") and said:find("Teeth Cleaning") and said:find("after day %d"), "teaser says " .. said)
	check("loan", {ui, pg.SalonTouch, pg.HandsTouch}, 6)
	run(11)
	HUD.update(1, ctx)
	HUD.update(1, ctx)
	local panel = find(ui, "Status") -- (a phone hides the empty panel)
	assert(panel and not panel.Visible or not find(ui, "Notice").Text:find("Like it"), "the teaser stays for ever")
	HUD.endTutorial()
	loaded.Config.toolCFrame = toolCFrame
	HUD.setUnlocked({starter = true})
	-- a surprise's lesson (client/Surprises) goes before the one that is on, points where it is told, and gives that one back
	ctx.order, ctx.held = {guide = "clay", services = {{kind = "pores", label = "Pore Clean"}}}, nil
	HUD.setCustomer({order = ctx.order, seed = 15, visit = 15}, view, 1)
	HUD.event("grab:maskbrush")
	HUD.event("mask")
	note("Paint!")
	local at, wasAway = 1, away
	away = false
	HUD.surprise({{key = "surprise", title = "Gum in the hair!", text = "Peel it off slowly.", empty = true}, {key = "surprise", title = "Keep going!", text = "Nearly there."}},
		function() return spot3(w / 2, h / 2, 3), 0.5, "PULL", at end)
	note("Gum in the hair!")
	local word = find(pg.SalonOverlay, "RingWord")
	assert(HUD.teaching() and word.Visible and word.Text == "PULL!", "the ring says " .. tostring(word.Text))
	local function ringOn(x, y, what)
		local rx, ry = onCamera(HUD.lesson.ring)
		assert(math.abs(rx - x) < 0.01 and math.abs(ry - y) < 0.01, string.format("%dx%d: the ring is %.0f, %.0f px off %s", d[1], d[2], rx - x, ry - y, what))
	end
	ringOn(w / 2, h / 2, "what it is round")
	ctx.held = {id = "foam"}
	HUD.update(1, ctx)
	assert(word.Text:find("DROP"), "a full hand is told to drop it, not " .. word.Text)
	ctx.held, at = nil, 2
	note("Keep going!")
	away = wasAway
	HUD.surprise(nil)
	note("Paint!")
	away = false
	HUD.surprise({{key = "surprise", title = "Walk round them!", text = "Press A or D!", touch = "Push the stick!", walk = true}},
		function() return spot3(w / 2, h / 2, 3), 0.45, "PULL", 3, true end)
	note("Walk round them!")
	assert(word.Visible and (word.Text == "HOLD!" or word.Text == "A OR D!" or word.Text == "RIGHT STICK!"), "rear item must point to the orbit control, got " .. word.Text)
	HUD.surprise(nil)
	away = wasAway
	note("Paint!")
	HUD.surprise({{key = "surprise", title = "Gum in the hair!", text = "Peel it off slowly."}}, function() return nil end)
	note("Gum in the hair!")
	HUD.setCustomer({order = {services = {{kind = "haircut", style = "trim", label = "Trim"}}}, seed = 16, visit = 16}, view, 1)
	HUD.surprise(nil)
	HUD.update(1, ctx)
	assert(not HUD.teaching(), "the last customer's lesson came back")
	-- spinach in the teeth, nothing in the hand: the ring is round the leaf, not the middle of the mouth
	HUD.endTutorial()
	away, ctx.order, ctx.held = false, {guide = "teeth", services = {{kind = "teeth", label = "Teeth Clean"}}}, nil
	HUD.setCustomer({order = ctx.order, seed = 17, visit = 17}, view, 1)
	HUD.event("grab:toothbrush")
	view.state.food, view.foodPosition = 1, function() return spot3(w / 2 + 30, h / 2 + 35, 5) end
	note("Brush!")
	ringOn(w / 2 + 30, h / 2 + 35, "the spinach")
	assert(word.Visible and word.Text == "PULL!", "the leaf's ring says " .. word.Text)
	view.state.food, view.foodPosition = nil, noop
	HUD.endTutorial()
	loaded.Orders.toolsFor, away = toolsFor, false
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
	life.Visible = false
	do -- cover photos: paper on a phone while somebody is in the salon; else each customer made for one is given back, whatever fails
		local built, freed, kept = 0, 0, loaded.MetaConfig.new()
		local View, State, Data, complain = loaded.CustomerView, loaded.CustomerState, loaded.MeshData, env.warn
		env.warn = noop -- (the fault below is reported)
		loaded.CustomerView = { new = function()
			built += 1
			return { express = function() error("a fault in the pose") end, destroy = function() freed += 1 end }
		end }
		loaded.CustomerState = { new = function() return { scalp = {}, zones = { lips = {} } } end, snapshot = noop }
		loaded.MeshData, loaded.HeadData, loaded.Orders.STYLES.trim = { decode = noop }, {}, "Simple Trim"
		for _, reg in loaded.MetaConfig.REGULARS do
			if reg.finale then
				kept.regs[reg.id] = { visits = 9, hearts = 5, slaps = 0, stars = 5, beat = #reg.beats, cover = { before = "09", after = "05", style = "trim", stars = 5 } }
				break
			end
		end
		net.Shop.OnClientEvent.fire("profile", { meta = kept, served = 12, cash = 1200 })
		crowd[1] = info
		click(pg.MetaUI, "BookKey")
		assert(tapLabel(life, "BOOK"), "book tab")
		run(2)
		assert(find(life, "Photo"), "no cover on the wall")
		assert(built == (if desktop then 2 else 0) and freed == built, "with a customer: " .. built .. " photo customers, " .. freed .. " given back")
		life.Visible = false
		life.visibleChanged.fire()
		assert(not find(life, "Photo"), "the closed book keeps its photos")
		crowd[1], built, freed = nil, 0, 0
		click(pg.MetaUI, "BookKey")
		run(2)
		assert(built == 2 and freed == 2, "an empty salon: " .. built .. " photo customers, " .. freed .. " given back")
		life.Visible = false
		life.visibleChanged.fire()
		loaded.CustomerView, loaded.CustomerState, loaded.MeshData, loaded.HeadData, loaded.Orders.STYLES.trim = View, State, Data, nil, nil
		env.warn = complain
		net.Shop.OnClientEvent.fire("profile", { meta = loaded.MetaConfig.new(), served = 12, cash = 1200 })
	end
	-- a picture that cannot be frozen is there while a card is open, and is given back with the last one
	local raw, createImage = 0, services.AssetService.CreateEditableImage
	services.AssetService.CreateEditableImage = function(...)
		local img = createImage(...)
		raw += 1
		img.Destroy = function() raw -= 1 end
		return img
	end
	loaded.CardData.sprites[1], loaded.MeshBuilder.freeze = { name = "mirror", w = 1, h = 1 }, noop
	loaded.Logo.unpack = function() return function() return buffer.create(4) end end
	click(pg.StylistCard, "CardKey")
	run(0.6)
	assert(raw == 1, "no live picture")
	check("stylist", {pg.StylistCard}, 16)
	local badges = find(pg.StylistCard, "BadgeList")
	assert(badges and badges.CanvasSize.X.Offset > badges.Parent.Size.X.Offset)
	badges.pop_star.SelectionGained.fire()
	assert(not pinned and find(badges.Parent, "Hint").Text:find("Pop Star"), "pad preview must not pin")
	local touch = { UserInputType = Enum.UserInputType.Touch }
	badges.pop_star.Activated.fire(touch)
	assert(not pinned and find(badges.Parent, "Hint").Text:find("Tap again to pin it", 1, true), "the first tap only reads")
	badges.pop_star.Activated.fire(touch)
	assert(pinned == "pop_star" and badges.pop_star.Pinned.Visible)
	badges.hand_slipped.Activated.fire(touch)
	assert(pinned == "pop_star", "reading another stamp keeps the pin")
	click(badges, "hand_slipped") -- mouse and gamepad: one press
	assert(pinned == "hand_slipped" and not badges.pop_star.Pinned.Visible and badges.hand_slipped.Pinned.Visible)
	click(badges, "hand_slipped")
	assert(not pinned and not badges.hand_slipped.Pinned.Visible)
	click(badges, "walk_in")
	assert(not pinned, "an earned stamp")
	assert(find(badges.Parent, "Hint").Text:find("Walk into the salon"), "earned stamp description")
	local list = load("Config").BADGES
	local last = list[#list]
	local translate = loaded.Ui.translate
	loaded.Ui.translate = function(text) return if text == last.name then string.rep("W", 64) else translate(text) end
	find(badges, last.id).SelectionGained.fire()
	local hint = find(badges.Parent, "Hint")
	assert(hint.TextScaled and hint.Text:find(string.rep("W", 64)), "last stamp fits a long translated name")
	loaded.Ui.translate = translate
	assert(tapLabel(pg.StylistCard, "Jo"))
	run(0.6)
	local other = find(pg.StylistCard, "BadgeList")
	click(other, "pop_star")
	assert(not pinned and not find(other.pop_star, "Pinned"), "another stylist's stamps are read-only")
	-- the bought border and seal: tried on before anybody pays, off the card until then
	assert(not find(pg.StylistCard, "Seal"), "an unbought seal")
	assert(raw == 1, "another card uses the same picture")
	Card.close()
	assert(raw == 0, "raw pixels kept after the last card")
	click(pg.StylistCard, "CardKey")
	run(0.6)
	assert(raw == 1, "the next card has no picture")
	click(pg.StylistCard, "Trim")
	click(pg.SalonLobby, "bordercandy")
	click(pg.SalonLobby, "sealpaw")
	assert(find(find(pg.SalonLobby, "Preview"), "Seal") and find(find(pg.SalonLobby, "Preview"), "Border"), "nothing tried on")
	for _, k in find(pg.SalonLobby, "Preview").kids do assert(k.Text ~= "FancyCard", "the sheet's id for a name") end
	check("fancy card", {pg.SalonLobby}, 13)
	click(pg.SalonLobby, "Close")
	run(0.5)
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
	HUD.crew({done = 1, need = 3, met = false, by = {-5}}) -- the crew goal takes turns with the day
	local lines = {}
	for _ = 1, 9 do
		run(1)
		HUD.update(0.1, ctx)
		for _, child in find(ui, "Wallet").kids do
			if child.ClassName == "TextLabel" then lines[child.Text] = true end
		end
	end
	assert(lines["CREW 1/3: HELP OUT!"] and lines["Day 12   2/6   $75/125"], "the crew goal or the day is not under the cash")
	HUD.crew(nil)
	local H = {gui = modal, pocket = true, settings = HUD.settings, profile = function() return profile end,
		opensAt = function() return clock + 36 end, data = {n = 2, target = 50, cash = 42, visits = {4, 4}, best = {name = "Backflip Barry", stars = 4, total = 89}, crew = {done = 1, need = 1, met = true, helped = true, cash = 20}}, onClose = noop, onNext = noop}
	for _, scene in {"ask", "boards", "cash", "catalogue", "result", "closing"} do
		modal:ClearAllChildren()
		loaded.Ui.scaleOf(modal).Scale = Phone.paper(V2.new(w, h))
		if scene == "ask" then load("HudTitle").ask(H)
		elseif scene == "boards" then 
			remote.MetaRequest.InvokeServer = function()
				local rows = {}
				for i = 1, 25 do rows[i] = {id = if i == 14 then 1 else -i, name = string.rep("W", 20), username = if i ~= 5 then string.rep("w", 20) else nil, value = 1e9 - i, plus = i == 2 or i == 5 or i == 6} end
				return rows
			end
			load("HudBoards").open(modal, true)
			run(0.1)
			local card, list = find(modal, "BoardsCard"), find(modal, "Rows")
			assert(h - card.Size.Y.Offset * modal.UIScale.Scale >= 16, "the board touches the phone's edge")
			assert(list.Row1.UIGradient and list.Row3.UIGradient and not list.Row4.UIGradient, "three metal rows")
			assert(list.Row1.Handle.Text == "@" .. string.rep("w", 20) and list.Row5.Handle.Text == "", "usernames")
			for _, i in {2, 5, 6} do
				local row, sign, s = list["Row" .. i], find(list["Row" .. i], "Plus"), modal.UIScale.Scale
				assert(math.min(sign.Size.X.Offset, sign.Size.Y.Offset) * s >= 44 and row.Size.Y.Offset >= sign.Size.Y.Offset, "the Plus sign is under 44 pt")
				assert(sign.Position.X.Offset + sign.Size.X.Offset <= row.AbsoluteSize.X * row.Size.Y.Offset / row.AbsoluteSize.Y + row.Score.Position.X.Offset - row.Score.Size.X.Offset, "the Plus sign runs into the score")
			end
			assert(list.Row1.Face.Image:find("AvatarHeadShot") and find(modal, "MyRank").Visible and find(modal, "MyRank").Text == "YOU: #14", "our own place")
			assert(pg.StylistCard.Enabled == false, "MY CARD lies over the open board")
			check("boards", {modal}, 7)
			-- friends only: the same tabs, and a way to ask somebody in when nobody else is there
			local sent, others, invited = nil, {}, 0
			remote.MetaRequest.InvokeServer = function(_, what, kind, friends)
				sent = {what, kind, friends}
				return others
			end
			loaded.HudLobby.friends = function() invited += 1 end
			click(modal, "FriendsOnly")
			run(0.1)
			assert(sent[2] == "daily" and sent[3] == true and find(modal, "InviteFriends"), "friends of the tab that is open")
			click(modal, "InviteFriends")
			assert(invited == 1)
			others = {{id = 1, name = "Me", username = "me", value = 5}}
			click(modal, "rating")
			run(0.1)
			assert(sent[2] == "rating" and sent[3] == true and list.Row1 and find(modal, "InviteFriends"), "you alone")
			check("boards alone", {modal}, 8)
			others[2] = {id = 9, name = "Casey", username = "casey", value = 3}
			click(modal, "time")
			run(0.1)
			assert(list.Row2 and not find(modal, "InviteFriends") and not find(modal, "Words"), "a friend on the board")
			click(modal, "FriendsOnly")
			run(0.1)
			assert(sent[2] == "time" and sent[3] == false, "back to everybody")
		elseif scene == "cash" then load("HudCash").new(H).show()
		elseif scene == "catalogue" then load("HudShop").new(H).show()
		elseif scene == "result" then H.last = function() return w < 600 end load("HudCover").new(H).show({order = info.order, cash = 12345678, result = {total = 100, stars = 5, line = "Looks great!", cash = 29, tip = 5, vip = 12345678, steps = table.create(8, {label = "Pimple Popping", score = 100}), lost = table.create(3, {label = "Not ordered", points = 5})}})
		else
			local pin = if w < 600 then { id = "number_one" } elseif w > 800 then { id = "pop_star", have = 100, earned = true } else { id = "buzz_kill", have = 2 }
			H.data.pin = pin
			local asked = 0
			H.onAfter = function() asked += 1 end
			H.busy = function() return false end
			-- the first closing time: the card explains itself, step by step, and only then offers the minigame
			local seen, product = 0, load("Config").AFTER.product
			load("Config").AFTER.product = 0
			H.onToured = function()
				seen += 1
				profile.closingSeen = true
			end
			local function box(o) -- in the card's own px
				if o.Name == "DayCard" then return 0, 0, o.Size.X.Offset, o.Size.Y.Offset end
				local x, y, pw, ph = box(o.Parent)
				local bw, bh = pw * o.Size.X.Scale + o.Size.X.Offset, ph * o.Size.Y.Scale + o.Size.Y.Offset
				return x + pw * o.Position.X.Scale + o.Position.X.Offset - o.AnchorPoint.X * bw, y + ph * o.Position.Y.Scale + o.Position.Y.Offset - o.AnchorPoint.Y * bh, bw, bh
			end
			local function shows() return find(modal, "AfterHours") ~= nil and find(modal, "AfterHours").Visible end
			local function look(name) -- the note is on the screen, off what it points at, and that is inside the ring
				run(0.7)
				local s = modal.UIScale.Scale
				local nx, ny, nw, nh = box(assert(find(modal, "TourNote"), name))
				local rx, ry, rw, rh = box(find(modal, "TourRing"))
				assert(find(modal, "TourArrow").Visible, name .. ": no arrow")
				assert(nx >= 0 and nx + nw <= 780 and ny + nh <= ry or ny >= ry + rh, name .. ": the note lies over what it explains")
				assert(h / 2 + (ny - 168) * s >= 0 and h / 2 + (ny + nh - 168) * s <= h, name .. ": the note is off the screen")
				assert(rx >= -10 and rx + rw <= 790 and rw > 40 and rh > 30, name .. ": the ring")
				if find(modal, name) then
					local x, y, bw, bh = box(find(modal, name))
					assert(rx <= x and ry <= y and rx + rw >= x + bw and ry + rh >= y + bh, name .. " is not in the ring")
				end
				for _, key in { "TourSkip", "TourNext" } do
					local k = find(modal, key)
					assert(not k.Visible or math.min(k.Size.X.Offset, k.Size.Y.Offset) * s >= 43.99, "small " .. key)
				end
			end
			local press = services.UserInputService.InputBegan
			local function open()
				modal:ClearAllChildren()
				loaded.Ui.scaleOf(modal).Scale = Phone.paper(V2.new(w, h))
				return load("HudDay").card(H)
			end
			profile.afterFree = 1
			for round = 1, 3 do -- read to the end; skipped at the truck; the next day opens in the middle
				profile.closingSeen, seen = nil, 0
				local leaving = clock + 10 -- (a partner is waiting: the card must not turn its page under the tour)
				H.opensAt = function() return leaving end
				local card = open()
				local said = {}
				for i, name in { "faces", "money", "News", "Decorate", "NEXT", "crates", "NEXT DAY", "Invite", "Decorate", "AfterHours" } do
					look(name)
					local words = find(modal, "TourText").Text
					assert(not said[words] and shows() == (i == 10), name .. ": said twice, or the minigame is there too early")
					said[words] = true
					if i == 4 then assert(words:find("You have " .. (profile.stamps or 0) .. "."), "the gift stamps are not counted") end
					if name == "Decorate" and not words:find("DECORATE") then error("out of step: " .. words) end
					assert(not find(modal, "DayCard"):GetAttribute("Truck"), "the starter pack would open over the tour")
					if round == 2 and i == 6 then
						click(modal, "TourSkip")
						break
					elseif round == 3 and i == 6 then
						card.close()
						break
					elseif i == 2 then
						press.fire({ KeyCode = Enum.KeyCode.Return }) -- the keyboard goes on too
					else
						click(modal, "TourNext")
					end
				end
				H.opensAt = function() end -- (the tour is over: a waiting partner may turn the page again, and would, here)
				run(0.1)
				if round == 3 then
					run(1)
					assert(seen == 0 and not find(modal, "DayCard"), "cut short: it is explained the next evening")
				else
					assert(seen == 1 and not find(modal, "Tour"), "the tour ends once")
					assert(shows() and find(modal, "News"), "back on the first page, with the minigame")
					assert(find(modal, "PinnedStamp"), "the tour must not use up the pinned stamp")
				end
			end
			H.opensAt = function() return clock + 36 end
			profile.closingSeen = true
			open()
			assert(not find(modal, "Tour"), "explained twice")
			local function tile() -- its words
				local words = {}
				local function read(o)
					for _, child in o:GetChildren() do
						if child.ClassName == "TextLabel" then
							assert(child.TextScaled, "pinned stamp copy must fit")
							words[child.Text] = true
						end
						read(child)
					end
				end
				read(assert(find(modal, "PinnedStamp")))
				return words
			end
			local badge = load("Stylist").badge(pin.id)
			local words = tile()
			assert(words[badge.name] and words[if pin.earned then "STAMP EARNED!" else "PINNED STAMP"], "pinned stamp title")
			assert(words[if pin.earned then "Done!" elseif pin.have then pin.have .. "/" .. badge.n else badge.how], "pinned stamp progress")
			if pin.id == "buzz_kill" then -- played from this very card
				local life, card = load("Stylist").life(profile), open()
				local was = life.fly
				life.fly = 4
				card.refresh()
				assert(tile()["4/6"], "a minigame moves the pinned stamp")
				life.fly = 6
				card.refresh()
				assert(tile()["STAMP EARNED!"] and tile()["Done!"], "a minigame earns the pinned stamp")
				life.fly = was
			end
			local after = find(modal, "AfterHours")
			assert(after.Face.Label.Text == "PLAY MINIGAME" and after.Face.Note.Text == "Win more stamps!" and after.Face.Label.TextScaled)
			click(modal, "AfterHours")
			assert(asked == 1, "the minigame key")
			assert(not find(after, "Number").Parent.Visible)
			profile.afterFree, profile.plays = 2, 1
			run(0.6)
			assert(find(after, "Number").Parent.Visible and find(after, "Number").Text == "x3", "plays that wait are counted")
			check("closing with plays waiting", {modal}, 4)
			local config = load("Config").AFTER
			local nap, again = config.nap, config.again
			profile.afterFree, profile.plays, profile.afterWait = nil, nil, 2
			if nap and again then -- none left: Nap Raid can still be played, for nothing, and the key promises no stamp
				run(0.6)
				assert(after.Face.Label.Text == "NAP RAID" and after.Face.Note.Text == "Free! Beat your best score" and find(after, "Free").Visible, "the free minigame")
				check("closing with the free minigame", {modal}, 4)
				click(modal, "AfterHours")
				assert(asked == 2, "the free minigame key")
				asked = 1
			end
			config.again = false
			run(0.6)
			click(modal, "AfterHours")
			assert(asked == 1 and after.Face.Note.Text == "Free again in 2 salon days", "a play that is not there")
			load("Config").AFTER.product = 7
			run(0.6)
			click(modal, "AfterHours")
			assert(asked == 2 and after.Face.Note.Text == "Get another play", "a play to buy")
			profile.plays = 1
			run(0.6)
			assert(after.Face.Note.Text == "Win more stamps!" and not find(after, "Free").Visible, "a play that was bought")
			config.again = again
			profile.afterWait, profile.plays, profile.afterFree, load("Config").AFTER.product = nil, nil, 1, product
			run(0.6)
		end
		if scene == "result" then assert(find(modal, "Next").Face.Label.Text == "SKIP ANIMATION", "no way past the show") end
		run(if scene == "result" then 14 elseif scene == "closing" then 4 else 1.5)
		check(scene, {modal}, if scene == "closing" or scene == "result" then 2 else 3)
		if scene == "result" then
			assert(find(modal, "Next").Face.Label.Text == (if w < 600 then "CLOSE UP" else "NEXT CUSTOMER"), "the show is over and the key does not say so")
			local receipt = find(modal, "Receipt")
			local list = receipt.Face:FindFirstChildOfClass("Frame")
			local height = list.UIPadding.PaddingTop.Offset + list.UIPadding.PaddingBottom.Offset
			for _, child in list.kids do
				if child:IsA("GuiObject") and child.Visible then
					height += child.Size.Y.Offset + list.UIListLayout.Padding.Offset
				end
			end
			local vip
			for _, child in list.kids do
				if child.Text == "VIP PAYS 2x  +$12,345,678" then vip = child end
			end
			assert(vip and vip.Visible and vip.TextScaled, "the VIP's double pay is not on the receipt")
			assert(height > 300 and (receipt.Position.Y.Offset + height + 11) * modal.UIScale.Scale <= h, "receipt clips its tear")
		elseif scene == "cash" then
			assert(find(modal, "Starter") and not find(modal, "BuyPlugs"), "no way back to the starter pack")
			local offered = load("HudStarter").offered
			load("HudStarter").offered = function() return false end
			click(modal, "Close")
			load("HudCash").new(H).show()
			assert(find(modal, "BuyPlugs"), "no Nose Plugs where the starter pack is not for sale")
			check("cash", {modal}, 6)
			load("HudStarter").offered = offered
			click(modal, "Close")
			load("HudCash").new(H).show()
			load("HudStarter").open()
			check("starter pack", {lobby}, 3)
			click(lobby, "Later")
			-- it opens by itself only over the truck's page: not once they are on to the next day, decorating or buying cash
			local truck, day = env.Instance.new("ScreenGui"), env.Instance.new("Frame")
			truck.Name, truck.Enabled, truck.Parent, day.Name, day.Parent = "Truck", true, pg, "DayCard", truck
			local function offer(leave)
				local mine = { day = 5 }
				day:SetAttribute("Truck", true)
				truck.Enabled = true
				load("HudStarter").afterDay(function() return mine end)
				run(0.5)
				leave()
				run(0.6)
				return mine.starterSeen, Lobby.sheet.current()
			end
			for _, leave in { function() day:SetAttribute("Truck", nil) end, function() truck.Enabled = false end } do
				local told, up = offer(leave)
				assert(not told and not up, "the starter pack over a page that is gone")
			end
			local told, up = offer(noop)
			assert(told and up and up.name == "Starter", "no starter pack at the truck")
			click(lobby, "Later")
			truck:Destroy()
			-- from the decorator: over it and over the cash form
			local builder = env.Instance.new("ScreenGui")
			builder.Name, builder.Parent = "SalonBuilder", pg
			click(modal, "Gift")
			assert(lobby.DisplayOrder > 25, "the gift sheet is behind the decorator")
			builder:Destroy()
			check("send gift", {lobby}, 16)
			local input = find(lobby, "Typed")
			input.Text = string.rep("W", 20)
			local rest = input.Position.Y.Offset
			input.Focused.fire()
			run(0.5)
			assert(input.Position.Y.Offset == rest and Lobby.sheet.current().side.Visible, "the card keeps its shape over the keyboard")
			check("gift keyboard", {lobby}, 16)
			input.FocusLost.fire(false)
			input.Text = "Zed"
			Lobby.sheet.current().chips()
			check("gift find", {lobby}, 12)
			assert(find(lobby, "Find"), "no way to look a name up without Enter")
			input.Text = ""
			Lobby.sheet.current().chips()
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
			-- the licence takes every unlock, so it asks once; a double tap is one press
			local kept, cash, sold = profile.unlocked, profile.cash, 0
			profile.unlocked, profile.cash = {}, 1e7
			for _, u in load("Config").UNLOCKS do profile.unlocked[u.id] = true end
			H.franchise = function() sold += 1 end
			click(modal, "Section_hq")
			check("shop page licence", {modal}, 4)
			assert(tapLabel(modal, "ORDER") and tapLabel(modal, "SURE?") and sold == 0, "one press sold the salon")
			run(5)
			assert(tapLabel(modal, "ORDER") and sold == 0, "SURE? does not go away")
			run(1)
			assert(tapLabel(modal, "SURE?") and sold == 1, "the licence cannot be ordered")
			profile.unlocked, profile.cash = kept, cash
		end
		if scene == "closing" then
			local nights = 0
			H.onNext = function() nights += 1 end
			assert(tapLabel(modal, "NEXT") and tapLabel(modal, "NEXT DAY") and nights == 0, "a double tap skipped the truck")
			run(1)
			check("truck", {modal}, 3)
			assert(tapLabel(modal, "NEXT DAY") and nights == 1)
			-- a long goal stamp stays clear of DECORATE beside it
			modal:ClearAllChildren()
			local data, format = H.data, loaded.Ui.format
			H.data = {n = 2, target = 50, cash = 60, hit = true, bonus = 150, visits = {4, 4}}
			loaded.Ui.format = function(key, ...) return if key == "GoalBonus" then "ZIEL ERREICHT!  +$150" else format(key, ...) end
			load("HudDay").card(H)
			run(4)
			local stamp, menu = assert(find(modal, "GoalStamp")), find(modal, "Decorate")
			local card = find(modal, "DayCard").Size.X.Offset
			assert(18 + stamp.Position.X.Offset + stamp.Size.X.Offset < card + menu.Position.X.Offset - menu.Size.X.Offset, "the goal stamp runs behind DECORATE")
			assert(tapLabel(modal, "NEXT"), "the card works")
			H.data, loaded.Ui.format = data, format
		end
	end
	modal:ClearAllChildren()
	Inst.Clone = Inst.Clone or function(o)
		local c = new(o.ClassName)
		for k, v in o.props do if k ~= "Parent" then c[k] = v end end
		return c
	end
	do -- two phones (client/HudCall): the longest lines there are, whoever was hung up on, and every moment of it
		local picks, list = {}, load("Callers").LIST
		local long = table.clone(list)
		table.sort(long, function(a, b) return #a.line > #b.line end)
		for n, at in {1, 2} do
			local over = load("HudCall").open({lines = {long[1].line, long[2].line}, snub = at, secs = 8, pick = function(i) table.insert(picks, i) end, look = noop})
			local screen = assert(pg.SalonCall, "its own screen")
			check("call ring " .. n, {screen}, 0)
			over.says(1)
			check("call one " .. n, {screen}, 0)
			over.says(2)
			over.time(8, nil)
			over.time(1.5, at)
			run(1)
			check("call both " .. n, {screen}, 0)
			assert(not find(screen, "Ring").Visible and find(screen, "Ask").Visible and find(screen, "Snub"), "what to do, and who was hung up on")
			click(screen, "PhoneLeft")
			click(screen, "PhoneRight")
			local root = find(screen, "Call")
			for i = 1, 2 do -- clear of the other one and of the words in the middle, and in the picture
				local b = find(root, "Bubble" .. i)
				local wide = math.min(0.43 * root.Size.X.Offset, 420)
				assert(b.Position.X.Scale * root.Size.X.Offset + wide / 2 <= (if i == 1 then root.Size.X.Offset / 2 else root.Size.X.Offset), `{w}x{h} call: bubble {i} is too wide`)
				assert(b.Position.Y.Scale * root.Size.Y.Offset - b.Size.Y.Offset >= 0, `{w}x{h} call: bubble {i} sticks out at the top`)
			end
			over.word(at, "Coming NOW.")
			over.word(3 - at, "Hello? HELLO?!")
			over.closed()
			over.crash(3 - at, "SPLASH!")
			check("call picked " .. n, {screen}, 0)
			over.word(3 - at, nil)
			run(2)
			over.close()
			assert(not pg.SalonCall or not pg.SalonCall.Parent, "gone")
		end
		assert(table.concat(picks) == "1212", table.concat(picks))
	end
	for _, kind in load("AfterHours").ORDER do
		local said = {}
		local A = {game = kind, best = 12, leave = function() table.insert(said, "leave") end, play = function() table.insert(said, "play") end, buy = function() table.insert(said, "buy") end, press = noop, out = function() table.insert(said, "out") end}
		local state = {ready = true, count = 2, wait = 2}
		A.state = function() return state end
		local over = load("HudAfter").open(A)
		local screen = assert(pg.SalonAfterHours, "its own screen")
		local film = over.intro()
		over.wait("")
		check("after intro " .. kind, {screen}, 2)
		assert(film.ClassName == "ViewportFrame" and find(screen, "Start").Face.Label.Text == "START  x2" and find(screen, "Goal").Text == load("AfterHours").GAMES[kind].how)
		click(screen, "Start")
		state = {ready = false, count = 0, wait = 2, buy = "R$ 15"}
		over.wait("")
		assert(find(screen, "Start").Face.Label.Text:find("R$ 15", 1, true))
		click(screen, "Start")
		state = {ready = false, count = 0, wait = 1, paying = true}
		over.wait("")
		click(screen, "Start") -- (on its way: nobody pays twice)
		state = {ready = false, count = 0, wait = 1}
		over.wait("")
		assert(not find(screen, "Start").Visible, "nothing to play and nothing for sale")
		click(screen, "Back")
		assert(table.concat(said, " ") == "play buy leave", table.concat(said, " "))
		over.clear()
		assert(not find(screen, "Intro") and find(screen, "Leave").Visible)
		table.clear(said)
		state = {ready = true, count = 1, wait = 1}
		over.say("GET READY", true)
		over.set(1, 12, 20)
		over.others({{name = string.rep("W", 20), score = 28}, {name = "Bo", score = 3}, {name = "Cy", score = 0}})
		over.float(V2.new(w / 2, h / 2), "GOLD! +3", loaded.Ui.C.yellow)
		over.aim(V2.new(w / 2, h / 2))
		check("after " .. kind, {screen}, 1)
		local root = find(screen, "Game")
		local function apart(a, b) -- on the smallest phone too: neither lies over the other
			local function box(name)
				local o = assert(find(root, name), name)
				local x = root.Size.X.Offset * o.Position.X.Scale + o.Position.X.Offset - o.AnchorPoint.X * o.Size.X.Offset
				local y = root.Size.Y.Offset * o.Position.Y.Scale + o.Position.Y.Offset - o.AnchorPoint.Y * o.Size.Y.Offset
				return x, y, x + o.Size.X.Offset, y + o.Size.Y.Offset
			end
			local ax, ay, aX, aY = box(a)
			local bx, by, bX, bY = box(b)
			assert(aX <= bx or bX <= ax or aY <= by or bY <= ay, `{w}x{h} after {kind}: {a} over {b}`)
			assert(aY <= root.Size.Y.Offset and bY <= root.Size.Y.Offset, `{w}x{h} after {kind}: {a} or {b} off the screen`)
		end
		apart("Big", "How")
		apart("Others", "How")
		apart("Others", "Score")
		apart("Others", "Big")
		click(screen, "Leave")
		over.result({score = 40, best = 40, was = 0, stamp = true})
		run(3.1) -- three new stamps: they pop in, then the first is on its way to the card
		assert(find(root, "Flyer") and find(root, "MyCard"), "no stamp flies")
		local top = find(root, "MyCard")
		assert(root.Size.X.Offset - 12 - top.Size.X.Offset >= root.Size.X.Offset / 2 + 185, `{w}x{h} after {kind}: the title under the stylist card`)
		run(2.5)
		assert(find(root, "Tally").Text == "+3" and not find(root, "Flyer") and not find(root, "Halo"), "all of them arrive, with their rings gone")
		assert(find(root, "GiftStamp").Visible, "the gift box stamp is not shown")
		check("after result " .. kind, {screen}, 2)
		apart("Others", "Result")
		do -- its title sticks out above it
			local card, title, list = find(root, "Result"), find(root, "Banner"), find(root, "Others")
			local left = root.Size.X.Offset / 2 - card.Size.X.Offset / 2 + title.Position.X.Offset - title.Size.X.Offset / 2
			assert(left >= list.Position.X.Offset + list.Size.X.Offset, `{w}x{h} after {kind}: the title over the others' scores`)
		end
		if kind ~= "nap" then apart("Score", "Result") end -- (that one's score is at the bottom, and hidden by now)
		if kind == "nap" then
			over.clear()
			state = {ready = false, count = 0, wait = 1, again = true} -- (the free one again and again: no stamp, no play, and never "AGAIN IN 2 DAYS")
			local mid, big = V2.new(w / 2, h * 0.58), h * 0.28 -- the sleeper's face, and half its width (tools/blender/render_nap_raid.py)
			for _, side in {-1, 1} do
				for n, s in {
					{state = "sleep", u = 0.3, breath = 1, stirs = 0, score = 0},
					{state = "tell", u = 0.5, breath = 0, stirs = 1, score = 8, pull = {at = mid + V2.new(side * h * 0.35, -h * 0.25), p = 0.6, tight = 0.5}},
					{state = "look", u = 1, breath = 0, stirs = 2, score = 128, pull = {at = mid + V2.new(-side * h * 0.35, -h * 0.25), p = 1, tight = 1}},
					{state = "look", u = 1, breath = 0, stirs = 3, score = 128, pull = {at = mid - V2.new(0, h * 0.25), p = 1, tight = 1}},
				} do
					s.on, s.side, s.cheek, s.pupil = n > 1, side, mid + V2.new(side * big, 0), V2.new(0, -1)
					over.raid(s)
					over.say("THEY WOKE UP!")
					check("after nap " .. n, {screen}, 1)
					assert(find(screen, "Leave").Visible == (n == 1) and find(screen, "Out").Visible == (n > 1), "one way out at a time")
					apart("Score", "Out")
					assert(find(screen, "Out").Size.X.Offset >= 180, "room for the way out")
					local eye, scale = find(screen, "Eye"), loaded.Ui.scaleOf(root).Scale
					local out = math.abs(eye.Position.X.Offset * scale - w / 2) - eye.Size.X.Offset * scale * 1.1 / 2
					assert(out > big, `{w}x{h} nap: the eye over the face`)
					assert((eye.BackgroundColor3 == loaded.Ui.C.star) == (s.state == "tell"), "the warning is to be seen")
					local words = find(screen, "Big")
					assert((words.Position.X.Offset + words.Size.X.Offset / 2) * scale <= w / 2 - big or words.Position.Y.Offset + words.Size.Y.Offset / 2 < 0, `{w}x{h} nap: the big words over the face`)
				end
			end
			click(screen, "Out")
			assert(table.remove(said) == "out", "the way out")
			over.raid(nil)
			over.result({score = 7, best = 40, was = 40, ended = "They woke up, and half of it fell. Tiptoe out in time!"})
			over.wait("")
			run(1)
			check("after nap woke", {screen}, 2)
			assert(find(screen, "Again").Face.Label.Text == "AGAIN" and find(screen, "Ended"), "the free round's result")
		end
		click(screen, "Again")
		click(screen, "Done")
		assert(table.concat(said, " ") == "leave play leave", table.concat(said, " "))
		over.clear()
		over.wait("WAIT")
		over.close()
		run(1)
	end
	Lobby.slots()
	check("slots", {lobby}, 10)
	local function apart(where)
		local slot, bin = find(lobby, "Slot2"), find(lobby, "Delete2")
		assert(slot.Position.Y.Offset + slot.Size.Y.Offset <= bin.Position.Y.Offset, where .. ": a tap beside the bin opens the save")
	end
	apart("phone")
	pg.Size = UD2.fromOffset(1024, 710) -- a tablet: big enough that the bin needs no extra height
	loaded.HudLobby.sheet.fill()
	apart("tablet")
	pg.Size = UD2.fromOffset(w, h)
	loaded.HudLobby.sheet.fill()
	click(lobby, "Delete2")
	check("confirm delete", {lobby}, 3)
	click(lobby, "Keep")
	click(lobby, "Slot3")
	check("confirm fresh", {lobby}, 3)
	click(lobby, "Back")
	click(lobby, "Next")
	assert(find(lobby, "Slot8"))
	check("extra slots", {lobby}, 8)
	click(lobby, "Tab2")
	assert(find(lobby, "Slot9") and find(lobby, "Slot12") and not find(lobby, "Slot1") and not find(lobby, "Next"), "four co-op saves on one page")
	assert(find(lobby, "Tab2").Face.BackgroundColor3 == loaded.Ui.C.glove and find(lobby, "Tab1").Face.BackgroundColor3 == loaded.Ui.C.paper, "the open tab is lit")
	check("co-op slots", {lobby}, 9)
	local function says(o, text)
		if o.Text and o.Text:find(text, 1, true) then return true end
		for _, k in o.kids do
			if says(k, text) then return true end
		end
		return false
	end
	assert(says(lobby, "01") and says(lobby, "04") and not says(lobby, "09") and not says(lobby, "012"), "co-op saves read 01 to 04")
	click(lobby, "Delete12")
	assert(says(lobby, "DELETE CO-OP SAVE 04?"))
	click(lobby, "Destroy")
	assert(sent ~= "delete12", "a double tap deleted a save")
	check("confirm co-op delete", {lobby}, 3)
	run(0.2)
	click(lobby, "Destroy")
	assert(sent == "delete12", "co-op delete sends its own number")
	assert(find(lobby, "Slot12") and not find(lobby, "Delete12"), "co-op delete")
	click(lobby, "Slot10")
	assert(says(lobby, "NEW SALON IN CO-OP SAVE 02?"))
	check("confirm co-op fresh", {lobby}, 3)
	run(0.2)
	click(lobby, "Fresh")
	assert(sent == "slot10" and not Lobby.up(), "starting a co-op save")
	slotAt = 9
	Lobby.slots()
	assert(find(lobby, "Slot9") and find(lobby, "Delete9"), "opens on the tab of the save being played, which can be deleted too")
	click(lobby, "Delete9")
	check("confirm current delete", {lobby}, 3)
	run(0.2)
	click(lobby, "Destroy")
	assert(sent == "delete9" and says(lobby, "Save 01 is empty now."))
	local nine = find(lobby, "Slot9")
	assert(says(nine, "New salon") and not says(nine, "Day ") and says(nine, "START") and not says(nine, "RESUME") and not says(nine, "CURRENT") and not find(lobby, "Delete9"), "the slot being played looks empty once deleted")
	check("current slot emptied", {lobby}, 7)
	click(lobby, "Slot9")
	assert(not Lobby.up(), "START goes straight in")
	Lobby.slots()
	loaded.Lobby.shared.testSlot = 9
	Lobby.sheet.fill()
	check("test co-op slots", {lobby}, 7)
	assert(says(lobby, "TEST ONLY"), "test saves say so")
	loaded.Lobby.shared.testSlot = nil
	click(lobby, "Tab1")
	assert(find(lobby, "Slot1") and find(lobby, "Next"), "back to the solo saves")
	click(lobby, "Slot1")
	assert(sent == "slot1", "a solo save from the co-op one")
	slotAt = 1
	local box = load("HudBoombox")
	loaded.PassKeys.has = function(pass) return pass == "boombox" end
	box.open()
	check("Boombox", {lobby}, 4)
	box.song({id = 1, name = string.rep("A very long title ", 6), by = string.rep("W", 20)})
	check("Boombox playing", {lobby}, 4)
	local typed = find(lobby, "Typed")
	typed.Focused.fire()
	run(0.5)
	assert(typed.Position.Y.Offset >= 150, "the Boombox field keeps its place on the card")
	check("Boombox keyboard", {lobby}, 4)
	typed.FocusLost.fire(false)
	Lobby.together()
	check("invite", {lobby}, 7)
	assert(find(lobby, "SalonCode").AutoLocalize == false, "invite code sent to text capture")
	loaded.Lobby.member = function(id) return crew[id] end
	local four = crew
	crew = {four[1], {id = 2, name = string.rep("W", 20)}, four[3], four[4]}
	Lobby.sheet.fill()
	click(lobby, "Kick2")
	check("kick a guest", {lobby}, 3)
	click(lobby, "Kick")
	assert(sent ~= "kick2", "a double tap kicked a guest")
	click(lobby, "Stay")
	assert(find(lobby, "Kick4"), "thought better of it")
	crew = four
	Lobby.sheet.fill()
	Lobby.sheet.current().switch = load("Modes").BY_ID.compete
	Lobby.sheet.fill()
	check("change mode", {lobby}, 3)
	click(lobby, "Next")
	sent = nil
	click(lobby, "Leave")
	check("invite leave", {lobby}, 3)
	assert(sent == nil, "the host leaves without being asked")
	run(0.2)
	click(lobby, "Stop")
	assert(sent == "leavenil")
	hosting = false
	Lobby.together()
	check("invite guest", {lobby}, 6)
	hosting = true
	click(lobby, "Code")
	check("join", {lobby}, 3)
	local code = find(lobby, "Typed")
	assert(code.AutoLocalize == false, "join codes must stay literal")
	local users, board = services.UserInputService, Lobby.sheet.current().board
	users.OnScreenKeyboardVisible, users.OnScreenKeyboardPosition = true, V2.new(0, 0) -- keys over everything: the card must give way
	code.Focused.fire()
	code.Text = "WWW WWW"
	run(0.5)
	assert(board.Position.Y.Offset < 0 and code.Position.Y.Offset >= 150, "card not lifted clear of the keys")
	code.FocusLost.fire(false)
	run(0.3)
	assert(board.Position.Y.Offset == 0, "card left up after typing")
	users.OnScreenKeyboardVisible = nil
	check("keyboard", {lobby}, 3)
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
	-- four players: every head on the card, every score above the keys
	local four = {}
	for i = 1, 4 do four[i] = {id = i, name = string.rep("W", 20), secs = 124, total = 100 - i, steps = marks} end
	Lobby.duel({winner = 1, rows = four})
	run(3)
	check("reveal", {lobby}, 4)
	local edge = 0
	for i = 1, 4 do
		local head = find(lobby, "Head" .. i)
		assert(head.Position.X.Offset >= edge and head.Position.X.Offset + head.Size.X.Offset <= 1088, "head off the card")
		edge = head.Position.X.Offset + head.Size.X.Offset
	end
	click(lobby, "Scores")
	check("scores", {lobby}, 3)
	local row = find(lobby, "Score4")
	assert(row.Position.Y.Offset + row.Size.Y.Offset <= find(lobby, "Next").Position.Y.Offset, "fourth score under the keys")
	click(lobby, "Close")
	Lobby.push("knock", "Waiting for a reply")
	HUD.update(0.5, ctx)
	check("knock", {lobby, ui, pg.HandsTouch, pg.SalonTouch}, 10)
	Lobby.push("answer", false, string.rep("W", 20) .. " can't take anybody right now.", "CDF346")
	HUD.update(0.5, ctx)
	assert(find(lobby, "Knock").Visible, "no second knock")
	check("knock again", {lobby, ui, pg.HandsTouch, pg.SalonTouch}, 11)
	click(lobby, "Dismiss")
	assert(not find(lobby, "Knock").Visible, "a refused knock cannot be closed")
	Lobby.push("answer", false)
	Lobby.push("ask", {name = string.rep("W", 20), id = 2, tag = string.rep("W", 20)})
	assert(lobby.DisplayOrder > modal.DisplayOrder, "a guest waits unseen behind paperwork")
	HUD.update(0.5, ctx)
	assert(not find(ui, "Ticket").Visible, "door covers ticket")
	check("door", {lobby, ui, pg.HandsTouch, pg.SalonTouch}, 12)
	Lobby.push("asked", 2)
	loaded.Lobby.watch = true
	Lobby.refresh()
	assert(not find(lobby, "InShop").Visible, "nobody is shopping")
	check("watch", {lobby}, 3)
	loaded.Lobby.shared.inShop = { crew[2].id }
	Lobby.refresh()
	assert(find(lobby, "InShop").Visible and find(find(lobby, "InShop"), "Words").Text:find(crew[2].name, 1, true), "who is in the shop")
	check("watch shop", {lobby}, 3)
	loaded.Lobby.shared.inShop = {}
	Lobby.refresh()
	assert(not find(lobby, "InShop").Visible, "out of the shop again")
	-- The intro can be skipped anywhere. Its full-bleed ScreenGui uses the raw viewport for its label.
	env.workspace.WaitForChild = noop
	env.workspace.kids = {} -- the film builds its street into it
	local rough = { env.Vector3, env.CFrame, env.Random }
	env.Vector3, env.CFrame, env.Random = REAL.Vector3, REAL.CFrame, REAL.Random -- the film's camera and people do real sums
	env.warn = function(...) error(table.concat({ ... }, " ")) end -- (it gives up quietly in the game)
	local pretends = nil -- what the room was last told to look like
	loaded.Orders.generate = function() return { look = {} } end
	loaded.Orders.SKIN, loaded.Orders.HAIR = {}, {}
	for name, list in { SKIN = loaded.Orders.SKIN, HAIR = loaded.Orders.HAIR } do -- the game's own colours
		for r, g, b in SOURCES.Orders:match("local " .. name .. " = (%b{})"):gmatch("fromRGB%((%d+), (%d+), (%d+)%)") do
			table.insert(list, env.Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b)))
		end
	end
	Inst.PivotTo = Inst.PivotTo or function(o, at) o.CFrame = at end
	env.workspace.GetChildren = function(o) return table.clone(o.kids) end
	loaded.World = { pretend = function(fixed) pretends = fixed end }
	local V = env.Vector3.new
	local function block(size)
		local p = env.Instance.new("Part")
		p.Size, p.PivotOffset, p.CFrame = size, env.CFrame.new(0, -1, 0), env.CFrame.new()
		return p
	end
	loaded.MeshData = { decode = function() return { tris = {} } end }
	loaded.MeshBuilder = { build = function(_, o) local p = block(V(1.3, 1.8, 1.1)) p.Name = o and o.name or "Mesh" return { part = p } end }
	loaded.BarberPole = {}
	loaded.PropDataLuckyCat, loaded.PropData = {}, { pieces = { DecorLuckyCat_clean = { groups = { { 1, 1 }, { 1, 2, 2 } } }, DecorLuckyCat_dump = { groups = { { 1, 1 }, { 1, 2, 2 } } } } }
	loaded.ToolModels = { build = function() return block(V(1, 1, 1)) end }
	local hurried = false
	loaded.Quality.yieldSlice, loaded.Quality.hurry = noop, function(on) hurried = on end
	if not REPAINTED then -- one head on another skin (client/Puppet): the skin turns into the new one, lips stay redder than it, eyes stay
		REPAINTED = true
		loaded.Body = {}
		SOURCES.Body = SOURCES.Body or ""
		local N, SKIN = 512, loaded.Orders.SKIN
		local function pack(c) return 0xFF000000 + math.floor(c.R * 255) + math.floor(c.G * 255) * 256 + math.floor(c.B * 255) * 65536 end
		local lip, eye = env.Color3.fromRGB(205, 80, 95), 0xFFC87832
		for _, pair in { { 1, 12 }, { 12, 7 }, { 6, 1 }, { 4, 4 } } do
			local from, to = SKIN[pair[1]], SKIN[pair[2]]
			local base, region = buffer.create(N * N * 4), buffer.create(N * N / 4)
			for i = 0, N * N - 1 do buffer.writeu32(base, i * 4, pack(from)) end
			buffer.writeu32(base, 0, pack(from:Lerp(lip, 0.5)))
			buffer.writeu8(region, 0, 2)
			buffer.writeu32(base, 40, eye)
			local out = load("Puppet").repaint({ base = base, region = region, tone = from, lipTone = 0.5 }, to)
			local want = to:Lerp(lip, 0.5)
			for i, c in { want.R, want.G, want.B } do assert(math.abs(buffer.readu8(out, i - 1) - c * 255) <= 2, "lips on another skin") end
			assert(buffer.readu32(out, 40) == eye, "the eyes change with the skin")
			assert(buffer.readu32(out, N * N * 4 - 4) == pack(to), "the skin is not the one asked for")
			assert(buffer.readu32(base, 80) == pack(from), "the customer's own picture was painted over")
		end
	end
	-- people who only remember where they were put, and whether at the speed of life (step) or by the shutter (snap)
	local crowd = {}
	loaded.Puppet = { recolour = function(mould, tone)
		for _, m in crowd do assert(m.tone ~= tone, "a skin the cast has already") end
		table.insert(mould.skins, tone)
	end, mould = function(view) return { crown = V(0, 4, 0.4), uses = 0, skins = {}, model = { Destroy = noop }, look = view.order.look } end, new = function(mould, _, _, k)
		local hair = { part = block(V(2, 1.6, 2)), at = env.CFrame.new(0, 3.4, 0) }
		local one = { mould = mould, tone = mould.skins[(k - 1) % (#mould.skins + 1)] or mould.look.skin, look = { hair = env.Color3.new() }, o = {}, model = {}, worn = 0, body = { setOut = noop, rig = { arms = { R = { W = V(0, 1, -1), fingers = V(0, 0, -1), palm = V(0, -1, 0) } } } } }
		function one:step(_, root) self.at, self.steps, hair.part.CFrame = root, (self.steps or 0) + 1, root * hair.at end
		function one:snap(root) self.at, self.snaps = root, (self.snaps or 0) + 1 end
		function one:show(parent) self.model.Parent = parent end
		function one:grow(k) self.long = k end
		function one:wear(p) p:Destroy() self.worn += 1 end
		function one:bare() self.worn = 0 end
		function one:hair() return hair end
		function one:destroy() self.gone = true end
		table.insert(crowd, one)
		return one
	end }
	loaded.CustomerView = { new = function(_, info) return { model = {}, order = info.order, destroy = noop } end }
	for _, name in {"World", "MeshData", "Puppet", "ToolModels", "PropData", "PropDataLuckyCat"} do SOURCES[name] = SOURCES[name] or "" end
	services.Lighting = { Ambient = env.Color3.new(), OutdoorAmbient = env.Color3.new(), FindFirstChildOfClass = noop }
	loaded.Street, loaded.Config, loaded.Chairs, loaded.Lapse, loaded.StreetArt = nil, nil, nil, nil, { load = noop, drop = noop, hang = function(parent) return env.Instance.new("Part", parent) end }
	-- what is to be heard: { when, name } of every sound, the loops that run, the sounds nobody has cut off
	local heard, loops, sounding, hushed = {}, {}, {}, false
	local quiet = loaded.Sfx
	loaded.Sfx = setmetatable({ hush = function(on) hushed = on end, loop = function(name, on) loops[name] = on or nil end, play = function(name, at)
		assert(loaded.Config.SFX[name], "no sound called " .. name)
		if hushed and at then return nil end
		table.insert(heard, { clock, name })
		local holder = {}
		sounding[holder] = true
		function holder.Destroy() sounding[holder] = nil end
		return holder
	end }, { __index = quiet })
	local intro = load("Intro")
	intro.start(noop)
	-- the film before a new salon opens: one tap, or two far apart, leave it running; a double tap anywhere or one click on SKIP ends it
	env.workspace.FindFirstChild = function() return { GetAttribute = function(_, name) return if name == "Tier" then 1 else nil end } end
	local ran, flown, began
	local function film()
		ran, flown, began, heard = nil, nil, 0, {}
		table.clear(sounding)
		for _, one in crowd do assert(one.gone, "an actor stays behind") end
		table.clear(crowd)
		intro.montage(function(skipped, t) ran, flown = skipped or false, t end, function() began += 1 end)
	end
	-- nothing of it is left in the game; cut = not a sound either
	local function over(cut, where)
		for _, k in env.workspace.kids do assert(k.Name ~= "Montage", "the film stays " .. where) end
		assert(pretends == nil and not hushed and next(loops) == nil and not pg:FindFirstChild("SalonIntro") and not pg:FindFirstChild("SalonIntroWords") and not hurried, "not everything is put back " .. where)
		assert(not cut or next(sounding) == nil, "it goes on sounding " .. where)
	end
	-- the barber's pole: the drum in place of the flat bands turns every frame, but not with the lamps off or with Reduced Motion
	do
		film()
		local street, moving = nil, 0
		for _, k in env.workspace.kids do street = if k.Name == "Street" then k else street end
		local function turned(): number
			local was, n = {}, 0
			for _, p in street.kids do was[p] = p.CFrame end
			advance(0.1)
			for p, cf in was do n += if p.Parent == street and p.CFrame ~= cf then 1 else 0 end
			return n
		end
		street:SetAttribute("Shut", nil)
		moving = turned()
		assert(moving == 1, "one part turns, not " .. moving)
		street:SetAttribute("Shut", true)
		advance(0.1)
		assert(turned() == 0, "the pole of a shut shop turns")
		street:SetAttribute("Shut", nil)
		services.GuiService.ReducedMotionEnabled = true
		advance(0.1)
		assert(turned() == 0, "the pole turns with Reduced Motion")
		services.GuiService.ReducedMotionEnabled = nil
		advance(0.1)
		assert(turned() == 1, "the pole stays stuck")
		intro.update(0.016)
		advance(5) -- wait for the film's hold-to-skip control to accept the press
		intro.update(0.016)
		assert(pg.SalonIntro.Skip.Visible, "the film has no skip key after the pole")
		pg.SalonIntro.Skip.InputBegan.fire({ UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown })
		intro.update(1.6)
		intro.update(0.016)
		assert(ran == true, "the film goes on after the pole")
	end
	-- the dark card before the film: words in the middle, clear of the top bar; it goes by itself soon after 1.2 s even if nobody is ready, and at a tap
	local cast = loaded.CustomerView.new
	loaded.CustomerView.new = function() coroutine.yield() end -- (never ready)
	for _, tap in { false, true } do
		film()
		intro.update(0.016)
		local words, curtain = find(pg.SalonIntroWords, "Words"), find(pg.SalonIntro, "Curtain")
		assert(pg.SalonIntroWords.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets and words.Position.Y.Scale == 0.5 and curtain.BackgroundTransparency == 0 and hurried, "the card before the film")
		if tap then
			services.UserInputService.InputBegan.fire({ UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown })
			intro.update(0.016)
		else
			advance(1.1)
			intro.update(0.016)
			assert(curtain.BackgroundTransparency == 0, "the card is gone too early")
			for _ = 1, 6 do
				advance(0.1)
				intro.update(0.1)
			end
		end
		assert(curtain.BackgroundTransparency == 1 and words.Position.Y.Scale == 0 and words.Text ~= "" and not hurried and ran == nil, "the card stays, tap = " .. tostring(tap))
		advance(5)
		intro.update(0.016)
		pg.SalonIntro.Skip.InputBegan.fire({ UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown })
		intro.update(1.6)
		intro.update(0.016)
		assert(ran == true, "the film goes on")
		over(true, "after the card")
	end
	loaded.CustomerView.new = cast
	-- the montage is hard to skip: no double tap, button hidden for 5 s, must be held for 1.5 s
	film()
	intro.update(0.016)
	local touch = { UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown }
	services.UserInputService.InputBegan.fire(touch)
	advance(0.1)
	services.UserInputService.InputBegan.fire(touch)
	intro.update(0.016)
	local btn = pg.SalonIntro:FindFirstChild("Skip")
	assert(ran == nil and not btn.Visible, "the montage skipped early or showed SKIP immediately")
	btn.InputBegan.fire(touch)
	advance(1.6)
	intro.update(1.6)
	assert(ran == nil, "holding an invisible SKIP button skipped the montage")
	btn.InputEnded.fire(touch)
	advance(4)
	intro.update(0.016)
	assert(btn.Visible and ran == nil, "hold-to-skip did not appear after 5 s")
	btn.InputBegan.fire(touch)
	advance(0.5)
	intro.update(0.5)
	assert(ran == nil, "a short hold skipped the montage")
	btn.InputEnded.fire(touch)
	advance(0.5)
	intro.update(0.5)
	assert(ran == nil and btn:FindFirstChild("Fill").Size.X.Scale == 0, "letting go did not reset hold")
	btn.InputBegan.fire(touch)
	for _ = 1, 10 do
		advance(0.16)
		intro.update(0.16)
	end
	assert(ran == true and flown == nil, "holding SKIP for 1.5 s did not skip the montage")
	-- a pad holds A: letting go or the Roblox menu ends the hold
	film()
	local held, padA, input = services.UserInputService.PreferredInput, { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = Enum.KeyCode.ButtonA }, services.UserInputService
	input.PreferredInput = Enum.PreferredInput.Gamepad
	for _, wait in { 0.016, 1.6, 4 } do
		advance(wait)
		intro.update(0.016)
	end
	assert(pg.SalonIntro:FindFirstChild("Skip"):FindFirstChild("Label").Text == "HOLD A TO SKIP", "the pad is not told which button")
	for _, stop in { function() input.InputEnded.fire(padA) end, function() services.GuiService.MenuIsOpen = true end } do
		input.InputBegan.fire(padA)
		intro.update(0.5)
		stop()
		intro.update(1.6)
		services.GuiService.MenuIsOpen = false
		intro.update(1.6)
		assert(ran == nil, "the hold goes on after A was let go or the menu opened")
	end
	input.InputBegan.fire(padA)
	intro.update(1.6)
	intro.update(0.016)
	assert(ran == true, "holding A did not skip the montage")
	input.PreferredInput = held
	-- all of it: with a phone's small cast, on a slow computer with everybody, and with reduced motion
	for _, run in { { 1 / 60 }, { 1 / 10, big = true }, { 1 / 30, calm = true } } do
		local dt, start = run[1], clock
		services.GuiService.ReducedMotionEnabled = run.calm
		services.UserInputService.PreferredInput = if run.big then Enum.PreferredInput.KeyboardAndMouse else Enum.PreferredInput.Touch
		film()
		local dates, texts, was, stills, jumps, cat, place = {}, {}, {}, 0, 0, nil, nil
		local ORDER = { DAY = 1, MONTH = 2, YEAR = 3 }
		local seat = env.CFrame.lookAt(V(0, 8, -4), V(0, 5, 0)) -- (the stylist's eye: client/CameraRig puts the camera there every frame)
		local saw = nil
		while ran == nil and clock - start < 60 do
			saw = cam.CFrame
			cam.CFrame, cam.FieldOfView = seat, 70
			intro.update(dt)
			local gui = pg:FindFirstChild("SalonIntro")
			if not gui then break end
			local words, page = find(pg.SalonIntroWords, "Words"), find(gui, "Calendar")
			if words.Text ~= texts[#texts] and words.Text ~= "" then table.insert(texts, words.Text) end
			if not page.Visible then
				table.clear(was)
				place = nil
			else -- time-lapse: the camera is nailed down, and between two dates nobody and nothing stirs
				local unit, n = page.Unit.Text, tonumber(page.Number.Text)
				local last = dates[#dates]
				local turned = not last or last[1] ~= unit or last[2] ~= n
				if turned then
					assert(not last or ORDER[unit] > ORDER[last[1]] or unit == last[1] and n > last[2], "the calendar goes back")
					table.insert(dates, { unit, n })
				end
				assert(not place or (cam.CFrame.Position - place).Magnitude < 1e-6, "the camera moves in the time-lapse")
				place = cam.CFrame.Position
				local moved = 0
				for i, one in crowd do
					local at = if one.model.Parent then one.at.Position else nil
					if was[i] ~= nil and (at or false) ~= was[i] then moved += 1 end
					was[i] = at or false
				end
				assert(moved == 0 or turned, "somebody stirs between two exposures")
				stills += if moved == 0 then 1 else 0
				jumps += moved
				if unit == "YEAR" and n == 10 then
					assert(next(sounding, next(sounding)) == nil and next(loops) == nil, "something rings on after the halt")
					for _, one in crowd do assert(not one.model.Parent, "somebody is still there") end
				elseif unit == "DAY" and crowd[1] then
					assert((crowd[1].at.Position - V(4.9, crowd[1].at.Position.Y, -25.7)).Magnitude < 1e-3, "the one who waits leaves their mark")
				end
			end
			advance(dt)
		end
		local long = clock - start
		assert(ran == false and flown == 2.2 and began == 1 and long > 20 and long < (if dt > 0.05 then 26 else 24), string.format("the film: %s, %.1f s, begun %d times", tostring(ran), long, began))
		over(false, "in the end")
		assert((saw.Position - loaded.Street.flight(2.2, seat, 70).Position).Magnitude < 0.2 + 20 * dt, "a jump into the flight")
		assert(table.concat(texts, "|") == "This used to be one of the busiest salons of the century.|Then came THE haircut.|It closed.|It closed. For years.|Only the cat stayed.|So I bought it.|I'm fixing it up myself, one customer at a time.", "captions: " .. table.concat(texts, "|"))
		assert(dates[1][1] == "DAY" and dates[#dates][1] == "YEAR" and dates[#dates][2] == 10 and #dates >= (if run.calm then 9 elseif dt > 0.05 then 18 else 25) and jumps > 12, string.format("%d dates, %d jumps", #dates, jumps))
		assert(#crowd == (if run.big then 12 else 6), #crowd .. " actors")
		for i = 2, 4 do -- (nobody at the haircut is the same person twice)
			for j = 1, i - 1 do assert(crowd[i].tone ~= crowd[j].tone, "two of the first four have one skin") end
		end
		-- it comes to a dead stop, and then it is quiet for a moment
		local kinds, halt = {}, nil
		for _, h in heard do
			if halt then
				assert(h[1] - halt > 0.7, h[2] .. " in the silence")
				halt = nil
			end
			kinds[h[2]] = true
			if h[2] == "lapse_halt" then halt = h[1] end
		end
		local many = 0
		for _ in kinds do many += 1 end
		assert(many >= (if run.calm then 28 else 38), many .. " different sounds")
		intro.update(dt)
	end
	services.GuiService.ReducedMotionEnabled = nil
	-- skipped at any moment (once hold-to-skip is unlocked), everything is put back
	for _, frames in {310, 420, 600, 770, 880, 960, 1030, 1160} do
		film()
		for _ = 1, frames do
			intro.update(1/60)
			advance(1/60)
		end
		assert(ran == nil and hushed, "the film is not on")
		local skipBtn = pg.SalonIntro:FindFirstChild("Skip")
		skipBtn.InputBegan.fire(touch)
		for _ = 1, 10 do
			if ran ~= nil then break end
			advance(0.16)
			intro.update(0.16)
		end
		assert(ran == true, "it does not stop at " .. frames .. " ran=" .. tostring(ran))
		over(true, "after " .. frames .. " frames")
	end
	for _, one in crowd do assert(one.gone, "an actor stays behind") end
	-- its captions and its calendar stay clear of the SKIP key
	local calendar = 72 + math.max(112, math.min(0.15 * w, 0.48 * h, 260))
	assert(calendar < w - 272, "the calendar runs into the SKIP key")
	loaded.Sfx = quiet
	intro.play(noop)
	env.Vector3, env.CFrame, env.Random = rough[1], rough[2], rough[3]
	local skip = assert(pg.SalonIntro:FindFirstChild("Skip"))
	assert(skip:FindFirstChild("Label").Text == "SKIP" and pg.SalonIntro:FindFirstChild("SkipHint") and skip.Size.X.Offset <= w and -skip.Position.Y.Offset >= d[5], "skip under cutout")
	print(string.format("%dx%d -> %dx%d safe: %d rectangles", d[1], d[2], w, h, checked))
	pg:Destroy()
	timers, tweens, preRender.list = {}, {}, {}
	services.UserInputService.InputBegan.list = {}
end
do -- the levels on a portrait: those the ticket asks for, inside its box and clear of each other
	local function read(name, source) return assert(loadstring("return " .. assert(source:match(name .. " = (%b{})"))))() end
	local pins, steps = read("Art%.PINS", SOURCES.HudArt), read("Orders%.GUARD_STEPS", SOURCES.Orders)
	for style, list in steps do
		local want = {}
		for _, step in list do
			for _, g in step.guards do table.insert(want, g) end
		end
		local own = assert(pins[style], "no levels on the portrait: " .. style)
		assert(#own == #want, style .. ": levels on the portrait")
		for i, p in own do
			assert(p[1] == want[i], style .. ": wrong level on the portrait")
			for _, box in {74, 98, 228, 246} do -- (ticket and title, phone and desktop)
				local px = math.max(15, math.floor(box * 0.14))
				for k = 2, 3 do assert(p[k] * box - px / 2 >= 2 and (1 - p[k]) * box - px / 2 >= 2, style .. ": level outside the portrait") end
				for j = 1, i - 1 do
					assert(math.sqrt((p[2] - own[j][2]) ^ 2 + (p[3] - own[j][3]) ^ 2) * box >= px * 0.95, style .. ": levels on top of each other at " .. box)
				end
			end
		end
	end
end
for _, d in devices do audit(d) end
for _, size in {{1024, 768}, {1280, 720}, {1366, 768}, {1397, 1075}, {1920, 1080}} do
	audit({size[1], size[2], 0, 0, 0}, true)
end
-- The loading screen (src/first): inside every screen, up until client/Boot says 6, gone by itself if that never comes.
local function loading(w, h, top, comes, skips)
	Inst.GetDescendants = Inst.GetDescendants or function(o)
		local all = {}
		for _, k in o.kids do
			table.insert(all, k)
			for _, below in k:GetDescendants() do table.insert(all, below) end
		end
		return all
	end
	local pg, arrived, chat, dropped = new("PlayerGui"), false, true, 0
	pg.Name, pg.Parent, pg.Size = "PlayerGui", player, UD2.fromOffset(w, h)
	services.GuiService.GetGuiInset = function() return V2.new(0, top) end
	services.ReplicatedFirst = { RemoveDefaultLoadingScreen = function() dropped += 1 end }
	services.StarterGui = { GetCoreGuiEnabled = function() return chat end, SetCoreGuiEnabled = function(_, _, on) chat = on end }
	env.game.IsLoaded = function() return arrived end
	env.workspace = { FindFirstChild = noop }
	local was = env.warn
	env.warn = noop
	player:SetAttribute("Boot", nil)
	local art, encoding, assets, drawn = loadstring(SOURCES.LoadingArt)(), services.EncodingService, services.AssetService, 0
	local by = {}
	for _, d in art do by[d.data] = d end
	services.EncodingService = { Base64Decode = function(_, b) return b end, DecompressBuffer = function(_, b)
		local d = by[buffer.tostring(b)]
		return buffer.create(256 + d.w * d.h)
	end }
	services.AssetService = { CreateEditableImage = function(_, p)
		drawn += 1
		return { Size = p.Size, WritePixelsBuffer = noop, Destroy = function() drawn -= 1 end }
	end }
	env.script, env.require = { WaitForChild = function() return art end }, function(x) return x end
	local run = assert(loadstring(SOURCES.Loading, "Loading"))
	setfenv(run, env)()
	local gui = assert(find(pg, "LoadingScreen"), "no loading screen")
	local canvas, fill = find(gui, "Canvas"), find(gui, "Fill")
	local k = find(canvas, "UIScale").Scale
	assert(dropped == 1 and not chat and player:GetAttribute("Loading"), "loading: the screen is not covered")
	assert(800 * k <= w + 0.01 and 450 * k <= h - top + 0.01, "loading: off the screen at " .. w)
	assert(24 * k >= 13, "loading: small print at " .. w)
	advance(1)
	local full = fill.Size.X.Scale
	arrived = true
	for stage = 4, if comes then 5 else 4 do
		player:SetAttribute("Boot", stage)
		advance(1)
		advance(1)
		assert(fill.Size.X.Scale > full, "loading: the bar stands still")
		full = fill.Size.X.Scale
	end
	assert(player:GetAttribute("Loading"), "loading: gone too early")
	local corner = assert(find(pg, "LoadingSkip"), "loading: no skip")
	local enter = { KeyCode = env.Enum.KeyCode.Return, UserInputState = env.Enum.UserInputState.Begin }
	services.UserInputService.InputBegan.fire(enter)
	advance(0.1)
	assert(not corner.Enabled and find(gui, "Fill").Parent, "loading: skipped before the title works")
	player:SetAttribute("Skippable", true)
	advance(0.1)
	assert(corner.Enabled, "loading: no skip once the title works")
	do -- clear of the tip, big enough for a thumb
		local key, tip = find(corner, "Skip"), find(gui, "Tip")
		assert(key.Size.X.Offset >= 44 and key.Size.Y.Offset >= 44, "loading: skip too small")
		assert(w - 14 - key.Size.X.Offset >= w / 2 + (tip.Position.X.Offset + tip.Size.X.Offset - 400) * k, "loading: skip on the tip at " .. w)
	end
	assert(drawn == 5, "loading: tools not drawn")
	for _, o in find(gui, "Shelf").kids do -- beside the mirror, clear of SKIP
		local pic = find(o, "ImageLabel")
		if o.Visible then
			local left = o.Position.X.Scale * w + o.Position.X.Offset - pic.AnchorPoint.X * pic.Size.X.Offset * k
			local right, foot = left + pic.Size.X.Offset * k, o.Position.Y.Scale * h + o.Position.Y.Offset + (1 - pic.AnchorPoint.Y) * pic.Size.Y.Offset * k
			assert(right <= w / 2 - 268 * k or left >= w / 2 + 268 * k, "loading: " .. o.Name .. " behind the mirror at " .. w)
			assert(right < w - 118 or foot <= h - 60, "loading: " .. o.Name .. " on SKIP at " .. w)
		end
	end
	if skips then
		services.UserInputService.InputBegan.fire(enter)
		advance(0.1)
		assert(find(pg, "LoadingScreen") and player:GetAttribute("Loading"), "loading: nothing to catch the second click")
		advance(0.7)
		advance(0.1)
		assert(not find(pg, "LoadingScreen") and player:GetAttribute("Loading"), "loading: the title hears the key that skipped")
		enter.UserInputState = env.Enum.UserInputState.End
	elseif comes then
		player:SetAttribute("Boot", 6)
		advance(0.1)
	else
		advance(46)
	end
	advance(0.7)
	for _ = 1, 3 do advance(0.1) end
	assert(chat and not player:GetAttribute("Loading"), "loading: a player is trapped")
	assert(not find(pg, "LoadingScreen") and not find(pg, "LoadingSkip"), "loading: left lying about")
	assert(drawn == 0, "loading: pictures left in memory")
	services.EncodingService, services.AssetService, env.script, env.require = encoding, assets, nil, requireShim
	player:SetAttribute("Skippable", nil)
	player:SetAttribute("Boot", nil)
	env.warn = was
	pg:Destroy()
	timers, tweens, preRender.list = {}, {}, {}
end
-- client/NosePlugs with a product and without one: what is offered, never paid for twice, and no ad while they are switched off.
local function plugs(product: number, studio: boolean)
	local taps, bought, done, watched, time, ads = 0, signal(), 0, 0, 1000, 0
	local lobby = { shared = {}, mode = function() return "shop" end }
	local me = { GetAttribute = function(self, name) return name == "TestingSalon" and self.testing end }
	local config = { ads = false, product = product, plugs = 1800 }
	local modules = {
		Config = { PLUGS = config }, Lobby = lobby, Ui = { format = function(_, words, ...) return string.format(words, ...) end },
		Net = { get = function() return { Plugs = { InvokeServer = function() watched += 1 return true end } } end },
		PassKeys = { price = function() return if product > 0 then "R$ 12" else nil end, buy = function() taps += 1 end },
	}
	local found = { WaitForChild = function(_, name) return modules[name] end }
	local of = {
		ReplicatedStorage = { WaitForChild = function() return found end }, Players = { LocalPlayer = me }, RunService = { IsStudio = function() return studio end },
		MarketplaceService = { PromptProductPurchaseFinished = bought }, PolicyService = { GetPolicyInfoForPlayerAsync = function() return { AreAdsAllowed = true } end },
		AdService = { GetAdAvailabilityNowAsync = function() return { AdAvailabilityResult = "IsAvailable" } end },
	}
	local names = setmetatable({}, { __index = function(_, k) return k end })
	local m = setfenv(assert(loadstring(SOURCES.NosePlugs, "=NosePlugs")), setmetatable({
		game = { GetService = function(_, name) return of[name] end }, script = { Parent = found }, require = function(x) return x end,
		Enum = setmetatable({}, { __index = function() return names end }), os = { clock = function() return time end },
		task = { spawn = function(f, ...) f(...) end }, workspace = { GetServerTimeNow = function() return 5000 end },
	}, { __index = env }))()
	m.pause = { refresh = noop }
	local function ad()
		ads = 0
		m.check(function() ads += 1 end)
		return ads == 1
	end
	local function shut() done += 1 end
	assert(not ad(), "an ad's key with ads switched off")
	if product <= 0 then
		assert((m.price(noop) == "TEST") == studio, "no product: only in Studio")
		me.testing = true
		assert(m.price(noop) == "TEST" and not ad(), "and in a test slot, without an ad")
		return
	end
	assert(m.price(noop) == "R$ 12" and string.find(m.words("R$ 12"), "30 min"), "the price, and for how long")
	m.buy(shut)
	bought.fire(7, 99, true)
	assert(taps == 1 and done == 0, "another product's window")
	bought.fire(7, product, false)
	assert(done == 1 and m.price(noop), "closed unpaid: still for sale")
	config.ads = true
	assert(ad(), "the switch brings the ad back")
	lobby.mode = function() return "compete" end
	assert(not ad(), "no ad in Compete")
	lobby.mode, lobby.watch = function() return "shop" end, true
	assert(not m.price(noop), "nothing while watching others")
	lobby.watch, lobby.shared.plugs = nil, 5100
	assert(not m.price(noop) and m.left() == 100, "nothing while they hold")
	lobby.shared.plugs, me.testing = nil, true
	m.buy(shut)
	assert(taps == 1 and watched == 1 and done == 2, "a test slot never asks for Robux")
	me.testing = nil
	m.buy(shut)
	bought.fire(7, product, true)
	m.buy(shut)
	assert(m.coming(), "the receipt is on its way")
	assert(taps == 2 and done == 4 and not ad() and not m.price(noop), "paid: nobody pays twice while the receipt is on its way")
end
plugs(0, false)
plugs(0, true)
plugs(515151, false)
for _, d in devices do loading(d[1], d[2], d[4], true) end
for _, size in {{1024, 768}, {1280, 720}, {1920, 1080}} do loading(size[1], size[2], 58, true) end
loading(844, 390, 58, false)
loading(844, 390, 58, true, true)
print("loading screen ok")
do -- a ticket too long for its place has a scroll bar that follows it and can be dragged; one that fits has none
	local grab
	local pad = requireShim(node("ViewPad"))
	local drag = pad.drag
	pad.drag = function(_, _, moved) grab = moved end
	local gui = new("Frame")
	gui.Size = UD2.fromOffset(700, 300)
	requireShim(node("HudSlip")).new(gui, true, 6, 110, false, noop, false, noop)
	pad.drag = drag
	local slip, bar = gui:FindFirstChild("Slip"), gui:FindFirstChild("SlipBar")
	slip.CanvasPosition = V2.zero
	local function see(canvas)
		slip.AbsoluteCanvasSize, slip.AbsoluteWindowSize = V2.new(0, canvas), V2.new(0, 200)
		slip.Visible = true
		slip:GetPropertyChangedSignal("Visible").fire()
	end
	see(200)
	assert(not bar.Visible, "a scroll bar on a ticket that fits")
	see(400)
	assert(bar.Visible and bar.Track.Thumb.Size.Y.Scale == 0.5, "no scroll bar on a long ticket")
	assert(bar.Track.Size.X.Offset == 7 and bar.Size.X.Offset >= 14 and bar.Active, "the bar is thin, the place to take it is not")
	local tall = bar.AbsoluteSize.Y
	grab(V2.new(0, tall * 0.1))
	assert(math.abs(slip.CanvasPosition.Y) < 0.01, "the ticket jumps when the thumb is taken")
	grab(V2.new(0, tall * 0.35))
	assert(math.abs(slip.CanvasPosition.Y - 100) < 0.01, "the ticket does not follow the thumb")
	grab(V2.new(0, tall * 3))
	assert(math.abs(slip.CanvasPosition.Y - 200) < 0.01, "past the end")
	see(400)
	assert(bar.Track.Thumb.Position.Y.Scale == 0.5, "the thumb is not at the foot")
	print("ticket scroll bar ok")
end

do -- the drink gauge above their head: fills with each swallow, says so when it misses and stands still, pops when full
	local at = V2.new(400, 300)
	at.Z = 3
	local room = new("Folder")
	env.workspace = { Terrain = room, CurrentCamera = { ViewportSize = V2.new(800, 600), FieldOfView = 70, WorldToViewportPoint = function() return at end } }
	services.GuiService.ReducedMotionEnabled = false
	local plain3 = env.Vector3
	env.Vector3 = REAL.Vector3
	local rig = requireShim(node("CameraRig"))
	local side, dings, sfx = rig.view, 0, requireShim(node("Sfx"))
	local ding = sfx.play
	rig.view = function() return "front" end
	sfx.play = function() dings += 1 end
	local gauge, drink = requireShim(node("DrinkGauge")), { drunk = 0 }
	local view = { headPosition = noop }
	local function gui() return find(room, "Box").Parent end
	local function word(secs, held)
		run(secs)
		gauge.frame(view, held ~= false)
		return if gui().Enabled then find(room, "Word").Text else nil
	end
	gauge.frame(view, false)
	assert(not room:FindFirstChild("DrinkGauge"), "no cup, no gauge")
	view.drink = drink
	assert(word(1) == "HYDRATION")
	drink.drunk, drink.sipAt = 0.4, env.os.clock()
	assert(word(0.1) == "GLUG GLUG!" and find(room, "Fill").Size.X.Scale == 0.4, "it does not follow the drink")
	drink.sipAt, drink.missAt = nil, env.os.clock()
	local wet = find(room, "Fill").BackgroundColor3
	assert(word(0.1) == "MISSED!" and find(room, "Fill").Size.X.Scale == 0.4 and find(room, "Fill").BackgroundColor3 ~= wet, "a miss looks like a drink")
	assert(word(1) == "HYDRATION" and dings == 0)
	assert(word(0.1, false) == nil and word(0.1) == "HYDRATION", "it stays when the cup is put down")
	drink.drunk, drink.said = 0.99, true
	assert(word(0.01) == "HYDRATED!" and find(room, "Fill").Size.X.Scale == 1 and dings == 1 and find(room, "Box").UIScale.Scale > 1, "no pop")
	assert(word(0.6, false) == "HYDRATED!", "gone with the cup") -- (it drops by itself after 0.6 s)
	assert(word(1, false) == nil and word(1) == nil and dings == 1, "it never goes away")
	drink.drunk, drink.said = 0, false
	at.Y = 60 -- a close-up
	assert(word(0.1) == "HYDRATION" and gui().StudsOffset.Y < 0, "off the top of the screen")
	rig.view, sfx.play, env.Vector3 = side, ding, plain3
	print("drink gauge ok")
end
