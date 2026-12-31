-- HudTitle: the title / join screen (UI_SPEC 6.17: the live salon, RAGDOLL SERVICE logo, a punch clock with today's card in its slot,
-- PUNCH IN, who is waiting and what for, FRIENDS and INVITE) and the House Rules settings card (6.18).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Art = require(script.Parent:WaitForChild("HudArt"))
local HudBoards = require(script.Parent:WaitForChild("HudBoards"))
local HudBoombox = require(script.Parent:WaitForChild("HudBoombox"))
local HudDaily = require(script.Parent:WaitForChild("HudDaily"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local HudNews = require(script.Parent:WaitForChild("HudNews"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Logo = require(script.Parent:WaitForChild("Logo"))
local Music = require(script.Parent:WaitForChild("Music"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MetaConfig = require(Shared:WaitForChild("MetaConfig"))
local Orders = require(Shared:WaitForChild("Orders"))

local C, F = Ui.C, Ui.F
local Title = {}

-- H.choose() opens the save picker. Only a successful choice calls api.punch() and then H.onPunch().
function Title.new(H)
	local pocket = H.pocket
	local k = if pocket then 390 / 1080 else 1
	local api = { open = true }
	local conns = {}
	local root = Ui.frame({ Name = "Title", Parent = H.gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = if pocket then 1 else 0.88, Active = true, ZIndex = 80 }) -- the live salon shows through: today's first customer is already in the chair
	-- design canvas: 1920x1080 desktop, the same picture at 0.36 on a phone (sizes kept readable by mins)
	local canvas = Ui.frame({ Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1920 * k, 1080 * k), ZIndex = 81 })
	local hudFloor = Ui.floor
	if not pocket then -- squarer than 16:9, or a short window: shrink the picture so all of it stays on screen, but not the small print with it
		local scale = H.scale or H.gui:FindFirstChildOfClass("UIScale")
		local size = workspace.CurrentCamera.ViewportSize / (if scale then scale.Scale else 1)
		local fit = math.min(1, size.X / 1920, size.Y / 1080)
		Ui.scaleOf(canvas).Scale = fit
		Ui.floor = math.ceil(15 / fit / (if scale then scale.Scale else 1))
	end
	local function px(x, y)
		return UDim2.fromOffset(x * k, y * k)
	end
	local function sz(n, min)
		return math.max(min or 12, math.floor(n * k))
	end

	-- A phone's safe area is wider than the picture: the logo and MY CARD's row stand at its left edge (client/StylistCard places MY CARD), 8 from it.
	local left = if pocket then Ui.frame({ Name = "Left", Parent = root, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -7, 0.5, 0), Size = canvas.Size, ZIndex = 82 }) else canvas
	-- logo top left, clear of the Roblox buttons (they reach further down the picture on a phone)
	local ly = if pocket then 118 else 66
	Logo.new({ Parent = left, Position = px(18, ly), width = 735 * k, ZIndex = 86 })
	local strapHolder = Ui.frame({ Parent = left, AnchorPoint = Vector2.new(0.5, 0), Position = px(330, ly + 378), Size = px(10, 44), ZIndex = 87 }, { Ui.list(0, true, Enum.HorizontalAlignment.Center) })
	Ui.dymo(strapHolder, "SALON · SPA · SLAPSTICK", sz(44, 22), sz(22, 12))

	-- Right side, laid out in 1920x1080 for a desktop. A phone draws it bigger than the rest of the picture (it is what you press) and tighter.
	local ck = if pocket then 0.41 else 1
	-- On a phone it also stands up into the top bar's strip (Roblox's buttons are all on the left): its keys were on the bottom edge.
	local function at(x, y, phoneX, phoneY)
		return if pocket then UDim2.fromOffset(phoneX, phoneY - 36) else UDim2.fromOffset(x, y)
	end
	local function box(w, h)
		return UDim2.fromOffset(w * ck, h * ck)
	end
	local LEFT = Enum.TextXAlignment.Left

	-- And this side stands at the right edge, with room for the pointing glove (43 past the picture).
	local right = if pocket then Ui.frame({ Name = "Right", Parent = root, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -47, 0.5, 0), Size = canvas.Size, ZIndex = 82 }) else canvas

	-- today's card, standing in the clock's slot: the day and what it should earn
	local card, cardFace = Ui.card({ Name = "Today", Parent = right, Position = at(1240, 54, 486, 6), Size = box(360, 300), corner = 3, shadow = 6 * ck, ZIndex = 83 })
	local dayText = Ui.comic({ AutoLocalize = false, Parent = cardFace, Position = box(24, 18), Size = UDim2.new(1, -48 * ck, 0, if pocket then 27 else 58 * ck), Text = "", TextSize = 58 * ck, TextColor3 = C.cuff, TextXAlignment = LEFT, ZIndex = 84 }, if pocket then 2 else 4)
	Ui.text({ Parent = cardFace, Position = box(24, 88), Size = box(80, 44), Text = "goal", TextSize = math.max(13, 28 * ck), TextColor3 = C.muted, TextXAlignment = LEFT, ZIndex = 84 })
	Art.put({ Parent = cardFace, Position = box(if pocket then 104 else 92, 86), Size = box(48, 48), ZIndex = 84 }, "coin")
	local goalText = Ui.text({ Parent = cardFace, Position = box(if pocket then 160 else 148, 88), Size = box(190, 44), Text = "", FontFace = F.key, TextSize = math.max(16, 40 * ck), TextXAlignment = LEFT, ZIndex = 84 })
	-- the appointment book: who is coming back, and when
	local bookText = Ui.text({ Parent = cardFace, Position = box(24, 134), Size = UDim2.new(1, -40 * ck, 0, if pocket then 28 else 60), Text = "", TextSize = math.max(12, 22 * ck), TextColor3 = C.tealLo, TextXAlignment = LEFT, ZIndex = 84 })

	if pocket then
		Ui.fitLabel(dayText)
		Ui.fitLabel(goalText)
		Ui.fitLabel(bookText)
	end
	local clock = Art.put({ Name = "Clock", Parent = right, Position = at(1196, 258, 474, 90), Size = box(560, 548), ZIndex = 85 }, "clock", function(label)
		Ui.frame({ Parent = label, Size = UDim2.fromScale(0.76, 1), BackgroundColor3 = C.teal, ZIndex = 85 }, { Ui.corner(24 * ck), Ui.stroke(4) })
	end)
	local punch = Ui.key({ Name = "PunchIn", Parent = right, Position = at(1176, 716, 446, 232), Size = if pocket then UDim2.fromOffset(222, 74) else UDim2.fromOffset(500, 140), text = "PUNCH IN", font = F.comic, textSize = if pocket then 34 else 74, labelStroke = if pocket then 3 else 5, ZIndex = 88 })
	if not pocket then
		Ui.keycap(right, Ui.forPad(Enum.KeyCode.ButtonA, "ENTER"), UDim2.fromOffset(1676, 862), 80, Vector2.new(1, 0), 92)
	end
	-- the glove that pokes at the key
	local pointer = Art.put({ Name = "Pointer", Parent = right, Position = at(1640, 700, 650, 226), Size = box(210, 152), ZIndex = 93 }, "pointer")
	local poke = TweenService:Create(pointer, TweenInfo.new(0.5, Ui.SINE, Enum.EasingDirection.InOut, -1, true), { Position = pointer.Position - box(26, 0) })
	poke:Play()

	-- who is already in the chair, and the haircut they want
	local note, noteFace = Ui.note({ Name = "Waiting", Parent = right, Position = at(900, 520, 306, 158), Size = if pocket then UDim2.fromOffset(120, 138) else UDim2.fromOffset(262, 312), Rotation = -2, ZIndex = 85, tape = 80 * ck })
	note.Visible = false
	local shownOrder = nil
	local function waiting()
		local o, seed, continued = H.order()
		punch.label.Text = if continued then "CONTINUE" else "PUNCH IN"
		if o == shownOrder then
			return
		end
		shownOrder, note.Visible = o, o ~= nil
		local old = noteFace:FindFirstChild("Who")
		if old then
			old:Destroy()
		end
		if not o then
			return
		end
		local who = Ui.frame({ Name = "Who", Parent = noteFace, Size = UDim2.fromScale(1, 1), ZIndex = 86 })
		local first, paint = o.services[1], {}
		local style = first and first.kind == "haircut" and first.style or nil
		local px = if pocket then 98 else 228
		local face = Ui.frame({ Parent = who, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(px, px), ZIndex = 86 })
		Art.face(face, o, seed, style, paint, 86, function() end)
		local name = string.match(o.name or "", "^%S+") or "Someone"
		local customer = Ui.text({ Parent = who, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, if pocket then -26 else -54), Size = UDim2.new(1, 0, 0, if pocket then 18 else 40), AutoLocalize = false, Text = if pocket then name else Ui.format("Customer", "%s is waiting", name), FontFace = if pocket then F.body else F.pen, TextSize = if pocket then 14 else 30, ZIndex = 88 })
		if pocket then Ui.fitLabel(customer) end
		local row = Ui.frame({ Parent = who, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, if pocket then -4 else -10), Size = UDim2.new(1, 0, 0, if pocket then 22 else 42), ZIndex = 88 }, { Ui.list(8 * ck, true, Enum.HorizontalAlignment.Center) })
		if first then
			local request = Ui.text({ Parent = row, LayoutOrder = 1, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = if style then Orders.STYLES[style] else first.label, FontFace = F.key, TextSize = if pocket then 13 else 24, TextColor3 = C.quote, ZIndex = 88 })
			if pocket then
				request.AutomaticSize = Enum.AutomaticSize.None
				request.Size = UDim2.new(1, -8, 1, 0)
				Ui.fitLabel(request)
			end
		end
	end

	-- friends: Roblox's own invite, our page with the code and the modes, and who is already here
	local wide, high = if pocket then 114 else 242, if pocket then 68 else 92
	local function small(id: string, text: string, pos: UDim2, onClick)
		return Ui.key({ Name = id, Parent = right, Position = pos, Size = UDim2.fromOffset(wide, high), text = text, font = F.comic, textSize = if pocket then 16 elseif #text > 8 then 28 else 34, labelStroke = if pocket then 2 else 3, ZIndex = 88, onClick = onClick })
	end
	local friends = small("Friends", "FRIENDS", at(1176, 924, 442, 316), HudLobby.friends) -- the pair stands square under PUNCH IN
	friends.label.Position, friends.label.Size = UDim2.fromScale(0.32, 0), UDim2.fromScale(0.66, 1)
	Art.put({ Parent = friends.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.03, 0.42), Size = UDim2.fromScale(0.33, 1.1), ZIndex = 92 }, "friends")
	small("Invite", "INVITE", at(1434, 924, 564, 316), HudLobby.together)
	local boards = small("Leaderboards", "LEADERBOARDS", at(918, 924, 320, 316), function() -- the third of the row, left of FRIENDS
		HudBoards.open(root, pocket)
	end)
	boards.label.TextSize = if pocket then 14 else 28
	boards.button.NextSelectionRight, friends.button.NextSelectionLeft = friends.button, boards.button
	local news = HudNews.mount(left, root, pocket)
	require(script.Parent:WaitForChild("HudStaff")).mount(left, root, pocket, boards.button, conns, function()
		local me = Players.LocalPlayer
		return (H.profile().served or 0) > 0 -- (0: not here yet, or a newcomer on the way to the film and the lesson)
			and not me:GetAttribute("Loading") and not me:GetAttribute("Knocking") and not GuiService.MenuIsOpen
			and not HudLobby.up() and not HudBoards.up() and not news.up() and PadFocus.alone(root)
	end, news.button)
	HudDaily.mount(right, pocket, at, punch.button, conns)
	local partners = Ui.plate({ Name = "Partners", AutoLocalize = false, Parent = right, AnchorPoint = Vector2.new(1, 0), Position = at(1156, 858, 436, 348), Text = "", TextSize = if pocket then 12 else 22, Visible = false, ZIndex = 88 })

	-- bare words in the screen's bottom right corner, edged so the street behind does not swallow them
	Ui.text({ Name = "Plea", Parent = root, AnchorPoint = Vector2.new(1, 1), Position = if pocket then UDim2.new(1, -8, 1, -2) else UDim2.new(1, -24, 1, -16), Size = UDim2.fromOffset(0, sz(44, 20)), AutomaticSize = Enum.AutomaticSize.X, Text = "KEEP COMING BACK? FAVORITE AND LIKE THE GAME!", FontFace = F.key, TextSize = sz(22, 11), TextColor3 = C.paper, TextStrokeColor3 = C.ink, TextStrokeTransparency = 0.15, ZIndex = 87 })

	local function fill()
		local pr, today = H.profile(), H.day()
		local n = if today then today.n else pr.day or 1
		dayText.Text = Ui.format("Day", "DAY %d", n)
		partners.Visible, partners.Text = not pocket and Lobby.many(), Ui.format("Here", "here: %s", HudLobby.names())
		goalText.Text = Ui.money(if today then today.target else Config.dayTarget(Config.tierFor(pr.unlocked or {}), n, 1))
		local reg, days = MetaConfig.nextBooking(pr.meta, MetaConfig.dayOf(workspace:GetServerTimeNow()))
		bookText.AutoLocalize = not reg
		bookText.Text = if reg then Ui.short(reg.name) .. "\n" .. Ui.translate(MetaConfig.bookedText(days))
			elseif (pr.served or 0) == 0 then "first day on the job!" else ""
		waiting()
	end
	fill()

	Ui.floor = hudFloor

	function api.refresh()
		if api.open then
			fill()
		end
	end

	function api.destroy() -- the layout changed under it (window resized, phone rotated): HUD builds a new one
		api.open = false
		news.close()
		for _, c in conns do
			c:Disconnect()
		end
		root:Destroy() -- (its pictures stay cached: the new one shows them again)
	end

	local punched = false
	local function punchIn()
		if punched then
			return
		end
		punched = true
		news.close()
		api.open = false
		for _, c in conns do
			c:Disconnect()
		end
		-- the card slides down into the slot, the clock jolts, then the whole title slides away
		poke:Cancel()
		Ui.tw(card, 0.25, { Position = card.Position + box(0, 190) }, Ui.QUAD, Ui.IN)
		Ui.sfx("chomp", 0.7)
		HudDaily.punch()
		task.delay(0.25, function()
			local rest = clock.Position
			clock.Position = rest + box(0, 14)
			Ui.tw(clock, 0.14, { Position = rest }, Ui.BACK)
			Ui.sfx("ding", 0.6)
			task.wait(0.15)
			Ui.tw(root, 0.35, { Position = UDim2.fromScale(0, -1.1) }, Ui.QUAD, Ui.IN)
			local lp = Players and Players.LocalPlayer
			local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
			local cardGui = pg and pg:FindFirstChild("StylistCard")
			local myCard = cardGui and cardGui:FindFirstChild("CardKey", true)
			if myCard then
				Ui.tw(myCard, 0.35, { Position = myCard.Position - UDim2.fromScale(0, 1.1) }, Ui.QUAD, Ui.IN)
			end
			task.wait(0.35)
			root:Destroy()
			Art.forget({ "clock", "pointer", "friends" })
			H.onPunch()
		end)
	end
	api.punch = punchIn
	punch.button.Activated:Connect(function()
		if not news.up() then H.choose() end
	end)
	table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
		local kc = input.KeyCode
		if news.up() then
			if not processed then news.key(kc) end
			return
		end
		if processed or HudLobby.up() or HudBoards.up() then
			return -- typing a code, picking a save or reading the boards
		elseif kc == Enum.KeyCode.Return or kc == Enum.KeyCode.KeypadEnter or (kc == Enum.KeyCode.ButtonA and not GuiService.SelectedObject) then
			H.choose()
		end
	end))
	punch.button.NextSelectionDown = friends.button
	PadFocus.menu(root, nil, punch.button, punch.button)
	return api
end

----------------------------------------------------------------------------------------------------
-- A named toggle for s[key] at x, y: a track (teal when on) holding a rubber knob.
local LEFT = Enum.TextXAlignment.Left
local function switch(parent: Instance, s, key: string, name: string, about: string?, x: number, y: number, changed: () -> (), high: number?): TextButton
	Ui.text({ Parent = parent, Position = UDim2.fromOffset(x, y + (if about then 0 else 11)), Size = UDim2.fromOffset(310, 34), Text = name, FontFace = F.pen, TextSize = 30, TextXAlignment = LEFT, ZIndex = 72 })
	if about then
		-- wraps before the track (at x + 314)
		Ui.text({ Parent = parent, Position = UDim2.fromOffset(x, y + 31), Size = UDim2.fromOffset(300, 40), Text = about, TextSize = 18, TextColor3 = C.muted, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 72 })
	end
	local hit = Ui.new("TextButton", { Name = key, Parent = parent, Position = UDim2.fromOffset(x, y - 4), Size = UDim2.fromOffset(424, high or (if about then 68 else 64)), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 73 })
	local track = Ui.frame({ Parent = hit, Position = UDim2.fromOffset(314, 6), Size = UDim2.fromOffset(110, 52), ZIndex = 73 }, {
		Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3),
	})
	local word = Ui.text({ Parent = track, Size = UDim2.fromOffset(62, 52), FontFace = F.key, TextSize = 18, Text = "", ZIndex = 73 })
	local knob = Ui.frame({ Parent = track, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = C.glove, ZIndex = 74 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = knob, Position = UDim2.fromScale(0.2, 0.14), Size = UDim2.fromScale(0.5, 0.2), BackgroundColor3 = C.gloveHi, ZIndex = 75 }, { Ui.corner(UDim.new(0.5, 0)) })
	local function draw(animate: boolean)
		local on = s[key]
		track.BackgroundColor3 = if on then C.teal else C.paper2
		word.Text, word.Position = if on then "ON" else "OFF", UDim2.fromOffset(if on then 0 else 48, 0)
		Ui.tw(knob, if animate then 0.15 else 0, { Position = UDim2.new(if on then 1 else 0, if on then -26 else 26, 0.5, 0) })
	end
	draw(false)
	hit.Activated:Connect(function()
		s[key] = not s[key]
		draw(true)
		Ui.sfx("pick", 0.4)
		changed()
	end)
	return hit
end
-- The services a player can switch off (Config.SWITCHES), in words that show nothing.
local SKIN = {
	{ "pimples", "Pimple popping", "Keeps pimple orders from customers." },
	{ "pores", "Pore cleaning", "nose dots, strips, skin vacuum" },
}

-- Before the first salon: the two services some people would rather not see. H: {gui, pocket, settings, onDone()}
function Title.ask(H)
	local shade = Ui.frame({ Name = "Ask", Parent = H.gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400), BackgroundColor3 = C.ink, BackgroundTransparency = 0.35, Active = true, ZIndex = 80 })
	local holder, face = Ui.card({ Name = "AskCard", Parent = shade, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(500, if H.pocket then 368 else 440), corner = 6, shadow = 6, ZIndex = 81 })
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 18), Size = UDim2.fromOffset(440, 44), Text = "GROSS BITS", FontFace = F.print, TextSize = 34, TextXAlignment = LEFT, ZIndex = 72 })
	Ui.frame({ Parent = face, Position = UDim2.fromOffset(28, 64), Size = UDim2.new(1, -56, 0, 3), BackgroundColor3 = C.ink, ZIndex = 72 })
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, if H.pocket then 68 else 84), Size = UDim2.new(1, -56, 0, 56), Text = "Skin care gets close-up. Switch off anything you would rather not see.", TextSize = 20, TextWrapped = true, TextXAlignment = LEFT, ZIndex = 72 })
	for i, w in SKIN do
		switch(face, H.settings, w[1], w[2], w[3], 28, if H.pocket then 58 + i * 70 else 82 + i * 78, function() end)
	end
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, if H.pocket then 260 else 312), Size = UDim2.new(1, -56, 0, 26), Text = "You can change this any time in the House Rules.", TextSize = 18, TextColor3 = C.muted, TextXAlignment = LEFT, ZIndex = 72 })
	local done = false
	local open = Ui.key({ Parent = face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if H.pocket then -10 else -20), Size = UDim2.fromOffset(300, 68), text = "OPEN", textSize = 24, ZIndex = 76, onClick = function()
		if not done then
			done = true
			shade:Destroy()
			H.onDone()
		end
	end })
	PadFocus.menu(shade, nil, open.button)
end

-- House rules card: toggles (steady hands, zoom, the skin services, two thumbs on touch) and the camera distance slider, then SOUND EFFECTS
-- (volume, customer voices, the room's hum) and MUSIC (volume, a playlist). On a phone it is two columns. H: {gui, pocket, touch, settings, changed(), menu()}
function Title.rules(H)
	local s = H.settings
	local api = { open = true }
	local conns = {}
	local REST = if H.pocket then UDim2.new(1, -16, 0.5, 0) else UDim2.new(1, -60, 0.5, 0)
	local holder, face = Ui.card({ Name = "HouseRules", Parent = H.gui, AnchorPoint = Vector2.new(1, 0.5), Position = REST, Size = if H.pocket then UDim2.fromOffset(932, 448) else UDim2.fromOffset(480, 580), corner = 6, shadow = 6, ZIndex = 70 })
	if H.pocket then
		Ui.scaleOf(holder).Scale = 0.84
	end
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 18), Size = UDim2.fromOffset(400, 44), Text = "HOUSE RULES", FontFace = F.print, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	Ui.frame({ Parent = face, Position = UDim2.fromOffset(28, if H.pocket then 90 else 64), Size = UDim2.new(1, -56, 0, 3), BackgroundColor3 = C.ink, ZIndex = 72 })
	-- everything under the headline scrolls: with the music list it is longer than a phone, or a small window, is high
	local top, foot = if H.pocket then 96 else 68, if H.pocket then 14 else 88
	local body = Ui.new("ScrollingFrame", { Name = "Rules", Parent = face, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, -6, 1, -top - foot), BackgroundTransparency = 1, BorderSizePixel = 0, Active = true, ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 8, ScrollBarImageColor3 = C.ink, ZIndex = 72 })
	local y = if H.pocket then 8 else 16
	local first
	local function toggle(key: string, name: string, about: string)
		local track = switch(body, s, key, name, about, 28, y, H.changed, if H.pocket then 82 else nil)
		first = first or track
		y += if H.pocket then 84 else 80
	end
	toggle("steady", "Steady hands", "less wobble, easier aim")
	toggle("zoomHold", "Hold to zoom", "off: press to zoom, again to leave")
	if H.touch then
		toggle("twoThumb", "Two-thumb controls", "drag aims, USE button works")
	end
	for _, w in SKIN do
		toggle(w[1], w[2], w[3])
	end
	local x, vy = if H.pocket then 480 else 28, if H.pocket then 16 else y + 12
	local function slider(x: number, vy: number, key: string, name: string)
		Ui.text({ Parent = body, Position = UDim2.fromOffset(x, vy), Size = UDim2.fromOffset(300, 34), Text = name, FontFace = F.pen, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
		local hit = Ui.new("TextButton", { Name = key, Parent = body, Position = UDim2.fromOffset(x, vy + 24), Size = UDim2.fromOffset(424, 82), Text = "", AutoButtonColor = false, BackgroundTransparency = 1, ZIndex = 72 })
		local vtrack = Ui.frame({ Parent = hit, Position = UDim2.fromOffset(0, 26), Size = UDim2.fromOffset(424, 14), BackgroundColor3 = C.paper2, ZIndex = 72 }, {
			Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3),
		})
		local vfill = Ui.frame({ Parent = vtrack, Size = UDim2.fromScale(s[key], 1), BackgroundColor3 = C.glove, ZIndex = 73 }, { Ui.corner(UDim.new(0.5, 0)) })
		local vknob = Ui.frame({ Parent = vtrack, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(s[key], 0.5), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C.glove, ZIndex = 74 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
		Ui.frame({ Parent = vknob, Position = UDim2.fromScale(0.2, 0.14), Size = UDim2.fromScale(0.5, 0.2), BackgroundColor3 = C.gloveHi, ZIndex = 75 }, { Ui.corner(UDim.new(0.5, 0)) })
		local vlabel = Ui.text({ Parent = body, Position = UDim2.fromOffset(x, vy + 76), Size = UDim2.fromOffset(100, 28), Text = "", FontFace = F.till, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			Ui.text({ Parent = body, Position = UDim2.fromOffset(x + 110, vy + 76), Size = UDim2.fromOffset(314, 28), Text = "A +10%   ·   wraps to 0%", TextSize = 20, ZIndex = 72 })
		end
		local function draw()
			vfill.Size = UDim2.fromScale(s[key], 1)
			vknob.Position = UDim2.fromScale(s[key], 0.5)
			vlabel.Text = math.round(s[key] * 100) .. "%"
		end
		draw()
		local dragging, from = nil, nil -- from = where a finger landed, until it goes sideways (drag) or up and down (the page scrolls)
		local function put(share: number)
			local v = math.round(share * 10) / 10 -- steps of 0.1
			if v ~= s[key] then
				s[key] = v
				draw()
				H.changed()
			end
		end
		local function setFrom(x: number)
			put(math.clamp((x - vtrack.AbsolutePosition.X) / math.max(vtrack.AbsoluteSize.X, 1), 0, 1))
		end
		hit.Activated:Connect(function(input)
			if string.find(input.UserInputType.Name, "Gamepad", 1, true) then -- A: a step up, from the top back to nothing
				put(if s[key] > 0.95 then 0 else s[key] + 0.1)
			end
		end)
		hit.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = input
				from = if input.UserInputType == Enum.UserInputType.Touch then input.Position else nil
				if not from then
					body.ScrollingEnabled = false
					setFrom(input.Position.X)
				end
			end
		end)
		table.insert(conns, UserInputService.InputChanged:Connect(function(input)
			if from and input == dragging then
				local dx, dy = math.abs(input.Position.X - from.X), math.abs(input.Position.Y - from.Y)
				if math.max(dx, dy) < 8 then
					return
				elseif dy >= dx then
					dragging, from = nil, nil
					return
				end
				from, body.ScrollingEnabled = nil, false
			end
			if dragging and (input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
				setFrom(input.Position.X)
			end
		end))
		table.insert(conns, UserInputService.InputEnded:Connect(function(input)
			if input == dragging then
				if from then -- a tap
					setFrom(input.Position.X)
				end
				dragging, from, body.ScrollingEnabled = nil, nil, true
			end
		end))
	end
	slider(x, vy, "distance", "Camera distance")
	Ui.key({ Name = "SAVES", Parent = body, Position = UDim2.fromOffset(x, vy + 116), Size = UDim2.fromOffset(206, if H.pocket then 82 else 60), text = "SAVES", textSize = 20, ZIndex = 76, onClick = function()
		api.close()
		HudLobby.slots()
	end })
	Ui.key({ Name = "MainMenu", Parent = body, Position = UDim2.fromOffset(x + 218, vy + 116), Size = UDim2.fromOffset(206, if H.pocket then 82 else 60), text = "MAIN MENU", textSize = 20, ZIndex = 76, onClick = function()
		api.close()
		H.menu()
	end })

	local function section(title: string)
		Ui.text({ Parent = body, Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(200, 40), Text = title, FontFace = F.print, TextSize = 28, TextXAlignment = LEFT, ZIndex = 72 })
		Ui.frame({ Parent = body, Position = UDim2.fromOffset(28, y + 40), Size = UDim2.fromOffset(if H.pocket then 876 else 424, 3), BackgroundColor3 = C.ink, ZIndex = 72 })
		y += 52
	end

	y = math.max(y, vy + 210) + 20
	section("SOUND EFFECTS")
	slider(28, y, "volume", "Effects volume")
	slider(28, y + 116, "voiceVolume", "Voice volume")
	if not H.pocket then
		y += 232
	end
	local col = if H.pocket then 480 else 28
	for _, w in { { "voices", "Customer voices", "off: bubbles only, no talking" }, { "ambient", "Room hum", "fan, buzzing light, flies, drips" } } do
		switch(body, s, w[1], w[2], w[3], col, y, H.changed, if H.pocket then 82 else nil)
		y += if H.pocket then 84 else 80
	end

	y += if H.pocket then 56 else 32
	local boom = Ui.key({ Name = "AddSong", Parent = body, Position = UDim2.fromOffset(if H.pocket then 698 else 246, y - (if H.pocket then 44 else 28)), Size = UDim2.fromOffset(206, if H.pocket then 82 else 60), text = "ADD SONG", textSize = 20, ZIndex = 76, onClick = function()
		if PassKeys.has("boombox") then
			api.close()
			HudBoombox.open()
		else
			PassKeys.buy("boombox") -- your own song is the Boombox pass
		end
	end })
	local function offered() -- for whoever has it or can buy it
		boom.button.Visible = PassKeys.has("boombox") or PassKeys.price("boombox", offered) ~= nil
	end
	offered()
	PassKeys.offered("boombox")
	section("MUSIC")
	slider(28, y, "musicVolume", "Music volume")
	y += 112
	Ui.text({ Parent = body, Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(424, 34), Text = "PLAY hears it now, its name mutes it.", TextSize = 22, TextColor3 = C.muted, TextXAlignment = LEFT, ZIndex = 72 })
	y += 44
	local cols = if H.pocket then 2 else 1
	local pitch = if H.pocket then 94 else 63
	local play = if H.pocket then 96 else 84 -- the width of a song's PLAY key
	for i, m in Config.MUSIC do
		local left, top = 28 + (i - 1) % cols * 452, y + (i - 1) // cols * pitch
		local k = Ui.key({ Name = m.id, Parent = body, Position = UDim2.fromOffset(left, top),
			Size = UDim2.fromOffset(if m.id == "boombox" then 424 else 416 - play, pitch - 12), text = m.name, font = F.key, textSize = if H.pocket then 26 else 23, variant = "paper", ZIndex = 73 })
		k.label.Position, k.label.Size, k.label.TextXAlignment = UDim2.fromOffset(18, 0), UDim2.new(1, -108, 1, 0), LEFT
		local status = Ui.text({ Parent = k.face, Position = UDim2.new(1, -92, 0, 0), Size = UDim2.new(0, 80, 1, 0), TextSize = 21, FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 76 })
		local function draw()
			k.face.BackgroundColor3 = if s[m.id] then C.white else C.paper2
			k.label.TextColor3 = if s[m.id] then C.ink else C.muted
			status.Text, status.TextColor3 = if s[m.id] then "ON" else "MUTED", if s[m.id] then C.tealLo else C.quote
		end
		draw()
		k.button.Activated:Connect(function()
			s[m.id] = not s[m.id]
			draw()
			H.changed()
		end)
		if m.id ~= "boombox" then -- (that one is no track: only the switch)
			local has = (Config.SFX[m.id] or "") ~= "" -- greyed until its sound is uploaded
			Ui.key({ Name = m.id .. "_play", Parent = body, Position = UDim2.fromOffset(left + 424 - play, top),
				Size = UDim2.fromOffset(play, pitch - 12), text = "PLAY", textSize = 20, variant = if has then nil else "off", ZIndex = 73, onClick = function()
					if not s[m.id] then
						s[m.id] = true
						draw()
						H.changed()
					end
					Music.pick(m.id)
				end })
		end
	end
	y += math.ceil(#Config.MUSIC / cols) * pitch + 6
	body.CanvasSize = UDim2.fromOffset(0, y)
	if not H.pocket then -- as long as what is in it, up to the height of the window
		local scale = H.scale or H.gui:FindFirstChildOfClass("UIScale")
		local room = workspace.CurrentCamera.ViewportSize.Y / (if scale then scale.Scale else 1) - 130
		holder.Size = UDim2.fromOffset(480, math.min(top + y + foot, room, 860))
	end

	function api.close()
		if not api.open then
			return
		end
		api.open = false
		for _, c in conns do
			c:Disconnect()
		end
		Ui.tw(holder, 0.2, { Position = REST + UDim2.fromOffset(700, 0) }, Ui.QUAD, Ui.IN)
		task.delay(0.2, function()
			holder:Destroy()
		end)
		if H.closed then
			H.closed()
		end
	end
	Ui.key({ Parent = face, AnchorPoint = Vector2.new(1, if H.pocket then 0 else 1), Position = if H.pocket then UDim2.new(1, -28, 0, 6) else UDim2.new(1, -28, 1, -18), Size = UDim2.fromOffset(154, if H.pocket then 82 else 54), Name = "CloseRules", text = "CLOSE", textSize = 20, ZIndex = 76, onClick = api.close })
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.X then
			api.close()
		end
	end))
	PadFocus.menu(holder, api.close, first)

	-- slides in from the right
	holder.Position = REST + UDim2.fromOffset(700, 0)
	Ui.tw(holder, 0.3, { Position = REST }, Ui.BACK)
	Ui.sfx("whoosh", 0.4)
	return api
end

return Title
