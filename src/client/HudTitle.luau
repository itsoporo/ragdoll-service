-- HudTitle: the title / join screen (UI_SPEC 6.17: salon window, RAGDOLL SERVICE wordmark, time clock with your time
-- card, PUNCH IN, today's staff rack with INVITE) and the House Rules settings card (6.18).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent:WaitForChild("Ui"))
local MetaConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MetaConfig"))

local C, F = Ui.C, Ui.F
local Title = {}

local function loop(obj: Instance, t: number, goal)
	local tw = TweenService:Create(obj, TweenInfo.new(t, Ui.SINE, Enum.EasingDirection.InOut, -1, true), goal)
	tw:Play()
	return tw
end

local function colorFor(userId: number): Color3
	local hues = { C.glove, C.teal, C.cuff, C.star, C.pink, C.glass }
	return hues[userId % #hues + 1]
end

-- A waving glove (palm, four fingers, cuff).
local function glove(parent: Instance, pos: UDim2, size: number, rot: number)
	local g = Ui.frame({ Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(size, size * 1.3), Rotation = rot, ZIndex = 8 })
	for i, x in { 0.18, 0.38, 0.6, 0.8 } do
		Ui.frame({ Parent = g, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, if i == 1 then 0.2 else 0.02), Size = UDim2.fromScale(0.2, 0.42), Rotation = (x - 0.5) * 30, BackgroundColor3 = C.glove, ZIndex = 8 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	end
	Ui.frame({ Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.5), BackgroundColor3 = C.glove, ZIndex = 9 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = g, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62, 0.86), Size = UDim2.fromScale(0.7, 0.34), Rotation = -30, BackgroundColor3 = C.cuff, ZIndex = 10 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	return g
end

-- A customer waiting behind the glass.
local function customer(parent: Instance, pos: UDim2, s: number)
	local f = Ui.frame({ Parent = parent, AnchorPoint = Vector2.new(0.5, 1), Position = pos, Size = UDim2.fromOffset(s, s * 1.5), ZIndex = 4 })
	Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.4), BackgroundColor3 = C.teal, ZIndex = 4 }, { Ui.corner(UDim.new(0.4, 0)), Ui.stroke(3) })
	local head = Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.76, 0.6), BackgroundColor3 = Color3.fromRGB(245, 190, 150), ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = head, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.06), Size = UDim2.fromScale(0.9, 0.36), BackgroundColor3 = Color3.fromRGB(140, 80, 45), ZIndex = 6 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	for _, x in { 0.36, 0.64 } do
		local eye = Ui.circle(head, math.floor(s * 0.16), C.white, UDim2.fromScale(x, 0.5), 2, 7)
		Ui.circle(eye, math.floor(s * 0.07), C.ink, UDim2.fromScale(0.55, 0.55), 0, 8)
	end
	Ui.frame({ Parent = head, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromScale(0.36, 0.12), BackgroundColor3 = C.stamp, ZIndex = 7 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
	return f
end

-- Time card (yours in the clock slot, co-op players' on the staff rack).
local function timeCard(parent: Instance, w: number, h: number, pos: UDim2, name: string, stats: string, dot: Color3?, rot: number, k: number)
	local holder, face = Ui.card({ Parent = parent, Size = UDim2.fromOffset(w, h), Position = pos, AnchorPoint = Vector2.new(0.5, 0), Rotation = rot, corner = 3, stroke = 3, shadow = 5 * k, ZIndex = 3 })
	for i = 1, 3 do
		Ui.frame({ Parent = face, Position = UDim2.new(0, 16 * k, 0, h * (0.44 + i * 0.16)), Size = UDim2.new(1, -32 * k, 0, 2), BackgroundColor3 = C.paper2, ZIndex = 3 })
	end
	Ui.text({ Parent = face, Position = UDim2.fromOffset(14 * k, 8 * k), Size = UDim2.fromOffset(200 * k, 18 * k), Text = "TIME CARD", FontFace = F.till, TextSize = math.max(12, math.floor(15 * k)), TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	Ui.text({ Parent = face, Position = UDim2.fromOffset(14 * k, 26 * k), Size = UDim2.new(1, -70 * k, 0, 40 * k), Text = name, TextSize = math.max(16, math.floor(34 * k)), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	local statsLabel = Ui.text({ Parent = face, Position = UDim2.fromOffset(14 * k, 68 * k), Size = UDim2.new(1, -28 * k, 0, 20 * k), Text = stats, FontFace = F.till, TextSize = math.max(12, math.floor(17 * k)), TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local d = Ui.circle(face, math.floor(42 * k), dot or C.paper, UDim2.new(1, -30 * k, 0, 32 * k), 3, 4)
	return holder, face, statsLabel, d
end

-- H: {gui, pocket, profile(), onPunch()}
function Title.new(H)
	local pocket = H.pocket
	local k = if pocket then 390 / 1080 else 1
	local api = { open = true }
	local conns, loops = {}, {}
	local root = Ui.frame({ Name = "Title", Parent = H.gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.navy, Active = true, ZIndex = 80 })
	Ui.frame({ Parent = root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.35), BackgroundColor3 = Color3.fromRGB(58, 72, 116), ZIndex = 80 })
	-- design canvas: 1920x1080 desktop, the same picture at 0.36 on a phone (sizes kept readable by mins)
	local canvas = Ui.frame({ Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1920 * k, 1080 * k), ZIndex = 81 })
	local function px(x, y)
		return UDim2.fromOffset(x * k, y * k)
	end
	local function sz(n, min)
		return math.max(min or 12, math.floor(n * k))
	end

	-- salon window: round top, steel frame + ink, navy glass
	local win = Ui.frame({ Parent = canvas, Position = px(90, 80), Size = px(1060, 660), BackgroundColor3 = C.steel, ZIndex = 81 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(4) })
	Ui.frame({ Parent = win, Position = px(0, 330), Size = UDim2.new(1, 0, 0.5, 0), BackgroundColor3 = C.steel, ZIndex = 81 }, { Ui.corner(UDim.new(0, 30 * k)) })
	local glass = Ui.frame({ Parent = win, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10 * k), Size = UDim2.new(1, -20 * k, 1, -20 * k), BackgroundColor3 = Color3.fromRGB(46, 56, 98), ZIndex = 82 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(4) })
	Ui.frame({ Parent = glass, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0.5, 0), BackgroundColor3 = Color3.fromRGB(46, 56, 98), ZIndex = 82 }, { Ui.corner(UDim.new(0, 20 * k)) })
	Ui.frame({ Parent = glass, Position = UDim2.fromScale(0.1, 0.32), Size = UDim2.fromScale(0.9, 0.12), Rotation = -20, BackgroundColor3 = C.white, BackgroundTransparency = 0.9, ZIndex = 83 })
	customer(glass, UDim2.fromScale(0.85, 0.95), 190 * k)

	-- wordmark: RAGDOLL in glove over a cuff copy offset (+10,+10), SERVICE in star; both stroked
	local mark = Ui.frame({ Parent = canvas, Position = px(160, 260), Size = px(780, 300), ZIndex = 86 })
	loop(Ui.scaleOf(mark), 2.4, { Scale = 1.02 })
	for i, spec in { { C.cuff, 10 }, { C.glove, 0 } } do
		Ui.text({ Parent = mark, Position = UDim2.fromOffset(spec[2] * k, spec[2] * k), Size = px(780, 140), Text = "RAGDOLL", FontFace = F.rubber, TextSize = sz(138, 40), TextColor3 = spec[1], ZIndex = 86 + i }, { Ui.outline(math.max(1.5, 3 * k)) })
	end
	Ui.text({ Parent = mark, Position = px(0, 140), Size = px(780, 130), Text = "SERVICE", FontFace = F.mast, TextSize = sz(124, 36), TextColor3 = C.star, ZIndex = 89 }, { Ui.outline(math.max(1.5, 3 * k)) })
	local strapHolder = Ui.frame({ Parent = canvas, AnchorPoint = Vector2.new(0.5, 0), Position = px(560, 562), Size = px(10, 44), ZIndex = 89 }, { Ui.list(0, true, Enum.HorizontalAlignment.Center) })
	Ui.dymo(strapHolder, "SALON · SPA · SLAPSTICK", sz(44, 22), sz(22, 12))

	-- gloves waving from the bottom corners
	local g1 = glove(canvas, px(160, 860), 230 * k, 20)
	local g2 = glove(canvas, px(1120, 880), 210 * k, -15)
	for _, g in { g1, g2 } do
		g.ZIndex = 90
		local base = g.Rotation
		g.Rotation = base - 8
		table.insert(loops, loop(g, 1.6, { Rotation = base + 8 }))
	end

	-- time clock with your time card in the slot
	local p = H.profile()
	local clock, clockFace = Ui.card({ Parent = canvas, Position = px(1240, 210), Size = px(380, 460), color = C.teal, corner = 24 * k, shadow = 6 * k, ZIndex = 84 })
	local _ = clock
	Ui.frame({ Parent = clockFace, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -12 * k), Size = px(320, 28), BackgroundColor3 = C.ink, ZIndex = 87 }, { Ui.corner(8 * k) })
	local dial = Ui.circle(clockFace, math.floor(226 * k), C.paper, UDim2.new(0.5, 0, 0, 160 * k), 4, 86)
	for i = 0, 11 do
		local a = math.rad(i * 30)
		Ui.frame({ Parent = dial, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + 0.42 * math.sin(a), 0.5 - 0.42 * math.cos(a)), Size = UDim2.fromOffset(math.max(2, 4 * k), math.max(4, 14 * k)), Rotation = i * 30, BackgroundColor3 = C.ink, ZIndex = 87 })
	end
	local function hand(len, rot, col, w)
		local h = Ui.frame({ Parent = dial, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, math.max(2, w * k), len, 0), Rotation = rot, BackgroundColor3 = col, ZIndex = 88 }, { Ui.corner(UDim.new(0.5, 0)) })
		return h
	end
	local now = os.date("*t")
	hand(0.4, (now.min or 0) * 6, C.ink, 7)
	hand(0.26, ((now.hour or 0) % 12) * 30 + (now.min or 0) * 0.5, C.cuff, 6)
	Ui.circle(dial, math.max(6, math.floor(18 * k)), C.ink, UDim2.fromScale(0.5, 0.5), 0, 89)
	local card, _, cardStats = timeCard(canvas, 360 * k, 160 * k, px(1428, 44), "you", "", C.glove, -2, k)
	card.ZIndex = 83 -- behind the clock body: it slides down into the slot
	local function stats()
		local pr = H.profile()
		local served = pr.served or 0
		return string.format("chair 1 · %s · ★ %.1f", Ui.money(pr.cash or 0), if served > 0 then (pr.stars or 0) / served else 0)
	end
	cardStats.Text = stats()
	local punch = Ui.key({ Parent = clockFace, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 300 * k), Size = UDim2.fromOffset(math.max(200, 320 * k), math.max(60, 100 * k)), text = "PUNCH IN", textSize = sz(34, 20), ZIndex = 90 })
	if not pocket then
		Ui.keycap(clockFace, "ENTER", UDim2.new(1, -14, 1, -10), 80, Vector2.new(1, 1), 92)
	end
	local firstShift = (p.served or 0) == 0
	-- the appointment book: who is coming back, and when
	local bookNote, bookFace = Ui.note({ Parent = canvas, Position = px(1236, 690), Size = px(400, 150), Rotation = 2, ZIndex = 85, tape = 80 * k })
	local bookText = Ui.text({ Parent = bookFace, Position = px(18, 14), Size = UDim2.new(1, -36 * k, 1, -28 * k), Text = "", TextSize = sz(27, 13), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 87 })
	local function appointments()
		local reg, days = MetaConfig.nextBooking(H.profile().meta, MetaConfig.dayOf(os.time()))
		bookNote.Visible = reg ~= nil
		if reg then
			bookText.Text = "BOOKED " .. (if days == 0 then "TODAY" elseif days == 1 then "TOMORROW" else "SOON") .. "\n" .. reg.name .. (if days == 0 then " is on the way!" else " is coming back.")
		end
	end
	appointments()
	Ui.text({ Parent = canvas, Position = px(1250, 690), Size = px(400, 70), Text = "first shift? Tilly's cut\nis on the house", TextSize = sz(26, 14), TextColor3 = C.paper, TextXAlignment = Enum.TextXAlignment.Left, Visible = firstShift, ZIndex = 85 }, { Ui.outline(2) })

	-- today's staff rack (co-op players) with an INVITE card
	local rack = Ui.frame({ Parent = canvas, Position = px(1660, 60), Size = px(230, 600), ZIndex = 84 })
	Ui.frame({ Parent = rack, Size = UDim2.new(1, 0, 0, 14 * k), BackgroundColor3 = C.steel, ZIndex = 84 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.text({ Parent = rack, Position = px(0, 24), Size = px(230, 30), Text = "TODAY'S STAFF", FontFace = F.print, TextSize = sz(24, 13), TextColor3 = C.paper, ZIndex = 84 }, { Ui.outline(2) })
	local cards = Ui.frame({ Parent = rack, Position = px(0, 64), Size = px(230, 540), ZIndex = 84 })
	local shown = {}
	local function rebuildRack()
		cards:ClearAllChildren()
		local y = 0
		for _, pl in Players:GetPlayers() do
			if pl ~= Players.LocalPlayer then
				local h = timeCard(cards, 230 * k, 170 * k, UDim2.new(0.5, 0, 0, y), pl.DisplayName, "on shift", colorFor(pl.UserId), 2, k)
				if not shown[pl] then
					shown[pl] = true
					local rest = h.Position
					h.Position = rest + UDim2.fromOffset(300 * k, 0)
					Ui.tw(h, 0.3, { Position = rest }, Ui.BACK)
					Ui.sfx("pick", 0.4)
				end
				y += 190 * k
			end
		end
		local _, face = timeCard(cards, 230 * k, 170 * k, UDim2.new(0.5, 0, 0, y), "chair free", "", nil, 1, k)
		Ui.key({
			Parent = face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10 * k), Size = UDim2.fromOffset(math.max(120, 180 * k), math.max(44, 52 * k)),
			text = "INVITE", textSize = sz(18, 13), variant = "paper", ZIndex = 10,
			onClick = function()
				pcall(function()
					game:GetService("SocialService"):PromptGameInvite(Players.LocalPlayer)
				end)
			end,
		})
	end
	if not pocket then
		rebuildRack()
		table.insert(conns, Players.PlayerAdded:Connect(rebuildRack))
		table.insert(conns, Players.PlayerRemoving:Connect(function(pl)
			shown[pl] = nil
			task.defer(rebuildRack)
		end))
	else
		rack.Visible = false
	end

	function api.refresh()
		cardStats.Text = stats()
		appointments()
	end

	local punched = false
	local function punchIn()
		if punched then
			return
		end
		punched = true
		api.open = false
		for _, c in conns do
			c:Disconnect()
		end
		-- the card slides down into the slot, the clock jolts, then the whole title slides away
		Ui.tw(card, 0.25, { Position = card.Position + px(0, 150) }, Ui.QUAD, Ui.IN)
		Ui.sfx("chomp", 0.7)
		task.delay(0.25, function()
			clockFace.Position = UDim2.fromOffset(0, 4)
			Ui.tw(clockFace, 0.1, { Position = UDim2.fromOffset(0, 0) })
			Ui.sfx("ding", 0.6)
			task.wait(0.15)
			Ui.tw(root, 0.35, { Position = UDim2.fromScale(0, -1.1) }, Ui.QUAD, Ui.IN)
			task.wait(0.35)
			for _, tw in loops do
				tw:Cancel()
			end
			root:Destroy()
			H.onPunch()
		end)
	end
	punch.button.Activated:Connect(punchIn)
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		local kc = input.KeyCode
		if kc == Enum.KeyCode.Return or kc == Enum.KeyCode.KeypadEnter or kc == Enum.KeyCode.ButtonA then
			punchIn()
		end
	end))
	return api
end

----------------------------------------------------------------------------------------------------
-- House rules card: steady hands toggle, volume slider, CLOSE. H: {gui, pocket, settings, changed()}
function Title.rules(H)
	local s = H.settings
	local api = { open = true }
	local conns = {}
	local REST = if H.pocket then UDim2.new(1, -16, 0.5, 0) else UDim2.new(1, -60, 0.5, 0)
	local holder, face = Ui.card({ Name = "HouseRules", Parent = H.gui, AnchorPoint = Vector2.new(1, 0.5), Position = REST, Size = UDim2.fromOffset(480, if H.touch then 460 else 380), corner = 6, shadow = 6, ZIndex = 70 })
	if H.pocket then
		Ui.scaleOf(holder).Scale = 0.82
	end
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 18), Size = UDim2.fromOffset(400, 44), Text = "HOUSE RULES", FontFace = F.print, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	Ui.frame({ Parent = face, Position = UDim2.fromOffset(28, 64), Size = UDim2.new(1, -56, 0, 3), BackgroundColor3 = C.ink, ZIndex = 72 })
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 84), Size = UDim2.fromOffset(260, 34), Text = "Steady hands", TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 116), Size = UDim2.fromOffset(260, 22), Text = "less wobble, easier aim", FontFace = F.gloss, TextSize = 17, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	-- toggle: a track (teal when on) holding a rubber knob
	local function toggle(y: number, key: string)
		local track = Ui.new("TextButton", { Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, y), Size = UDim2.fromOffset(110, 52), Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 72 }, {
			Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3),
		})
		local knob = Ui.frame({ Parent = track, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = C.glove, ZIndex = 73 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
		Ui.frame({ Parent = knob, Position = UDim2.fromScale(0.2, 0.14), Size = UDim2.fromScale(0.5, 0.2), BackgroundColor3 = C.gloveHi, ZIndex = 74 }, { Ui.corner(UDim.new(0.5, 0)) })
		local function drawToggle(animate)
			track.BackgroundColor3 = if s[key] then C.teal else C.paper2
			local goal = { Position = UDim2.new(if s[key] then 1 else 0, if s[key] then -26 else 26, 0.5, 0) }
			if animate then
				Ui.tw(knob, 0.15, goal)
			else
				knob.Position = goal.Position
			end
		end
		drawToggle(false)
		track.Activated:Connect(function()
			s[key] = not s[key]
			drawToggle(true)
			Ui.sfx("pick", 0.4)
			H.changed()
		end)
	end
	toggle(86, "steady")
	local vy = 176
	if H.touch then
		vy = 256
		Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 164), Size = UDim2.fromOffset(300, 34), Text = "Two-thumb controls", TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
		Ui.text({ Parent = face, Position = UDim2.fromOffset(28, 196), Size = UDim2.fromOffset(300, 22), Text = "drag aims, USE button works", FontFace = F.gloss, TextSize = 17, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
		toggle(166, "twoThumb")
	end
	-- volume
	Ui.text({ Parent = face, Position = UDim2.fromOffset(28, vy), Size = UDim2.fromOffset(260, 34), Text = "Volume", TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	local vtrack = Ui.new("TextButton", { Parent = face, Position = UDim2.fromOffset(28, vy + 50), Size = UDim2.new(1, -56, 0, 14), Text = "", AutoButtonColor = false, BackgroundColor3 = C.paper2, BorderSizePixel = 0, ZIndex = 72 }, {
		Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3),
	})
	local vfill = Ui.frame({ Parent = vtrack, Size = UDim2.fromScale(s.volume, 1), BackgroundColor3 = C.glove, ZIndex = 73 }, { Ui.corner(UDim.new(0.5, 0)) })
	local vknob = Ui.frame({ Parent = vtrack, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(s.volume, 0.5), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C.glove, ZIndex = 74 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = vknob, Position = UDim2.fromScale(0.2, 0.14), Size = UDim2.fromScale(0.5, 0.2), BackgroundColor3 = C.gloveHi, ZIndex = 75 }, { Ui.corner(UDim.new(0.5, 0)) })
	local vlabel = Ui.text({ Parent = face, Position = UDim2.fromOffset(28, vy + 76), Size = UDim2.fromOffset(100, 28), Text = "", FontFace = F.till, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 72 })
	local function drawVolume()
		vfill.Size = UDim2.fromScale(s.volume, 1)
		vknob.Position = UDim2.fromScale(s.volume, 0.5)
		vlabel.Text = math.round(s.volume * 100) .. "%"
	end
	drawVolume()
	local dragging = false
	local function setFrom(x: number)
		local f = math.clamp((x - vtrack.AbsolutePosition.X) / math.max(vtrack.AbsoluteSize.X, 1), 0, 1)
		local v = math.round(f * 10) / 10 -- steps of 0.1
		if v ~= s.volume then
			s.volume = v
			drawVolume()
			H.changed()
		end
	end
	vtrack.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFrom(input.Position.X)
		end
	end)
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFrom(input.Position.X)
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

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
	end
	Ui.key({ Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -22), Size = UDim2.fromOffset(154, 54), text = "CLOSE", textSize = 20, ZIndex = 76, onClick = api.close })
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonB then
			api.close()
		end
	end))

	-- slides in from the right
	holder.Position = REST + UDim2.fromOffset(700, 0)
	Ui.tw(holder, 0.3, { Position = REST }, Ui.BACK)
	Ui.sfx("whoosh", 0.4)
	return api
end

----------------------------------------------------------------------------------------------------
-- End-of-shift time card: clocked out, the shift's numbers on till lines, a target stamp, NEXT SHIFT.
-- H: {gui, pocket, data = {n, cash, bonus, target, hit, served, walkouts, stars, best?, nextIn}, onNext()}
function Title.summary(H)
	local d = H.data
	local api = { open = true }
	local conns = {}
	local REST = UDim2.fromScale(0.5, 0.5)
	local holder, face = Ui.card({ Name = "ShiftCard", Parent = H.gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = REST, Size = UDim2.fromOffset(460, 0), auto = true, Rotation = -2, corner = 3, shadow = 7, ZIndex = 75 })
	if H.pocket then
		Ui.scaleOf(holder).Scale = 0.62
	end
	Ui.scallops(holder, 460, 22)
	local body = Ui.frame({ Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 76 }, { Ui.list(4), Ui.pad(28, 22, 28, 26) })
	local n = 0
	local function line(text, font, size, color, h, align)
		n += 1
		return Ui.text({
			Parent = body, LayoutOrder = n, Size = UDim2.new(1, 0, 0, h or size + 8), Text = text, FontFace = font, TextSize = size, TextColor3 = color or C.ink,
			TextXAlignment = align or Enum.TextXAlignment.Left, RichText = true, ZIndex = 77,
		})
	end
	local function rule()
		n += 1
		Ui.frame({ Parent = body, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.ink, BackgroundTransparency = 0.5, ZIndex = 77 })
	end
	line("TIME CARD", F.till, 16, C.muted)
	line(string.format("SHIFT %d · CLOCKED OUT", tonumber(d.n) or 0), F.print, 34, C.ink, 44)
	rule()
	local function row(label, value)
		line(string.format("%s %s %s", label, string.rep(".", math.max(2, 26 - #label - #value)), value), F.till, 21)
	end
	row("earned", Ui.money(tonumber(d.cash) or 0))
	row("target", Ui.money(tonumber(d.target) or 0))
	row("served", tostring(tonumber(d.served) or 0))
	row("walkouts", tostring(tonumber(d.walkouts) or 0))
	row("stars", string.format("%.1f", tonumber(d.stars) or 0))
	rule()
	-- target stamp
	n += 1
	local stampRow = Ui.frame({ Parent = body, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 70), ZIndex = 77 })
	local hit = d.hit == true
	local stamp = Ui.frame({ Parent = stampRow, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 50), AutomaticSize = Enum.AutomaticSize.X, Rotation = -7, ZIndex = 78 }, {
		Ui.corner(4), Ui.stroke(3, if hit then C.tealLo else C.stamp), Ui.pad(14, 0),
	})
	Ui.text({ Parent = stamp, Size = UDim2.fromOffset(0, 50), AutomaticSize = Enum.AutomaticSize.X, Text = if hit then "TARGET HIT  +" .. Ui.money(tonumber(d.bonus) or 0) else "TARGET MISSED", FontFace = F.print, TextSize = 28, TextColor3 = if hit then C.tealLo else C.stamp, ZIndex = 78 })
	local ss = Ui.scaleOf(stamp)
	ss.Scale = 2.2
	Ui.tw(ss, 0.16, { Scale = 1 }, Ui.QUAD, Ui.IN)
	task.delay(0.16, function()
		Ui.sfx(if hit then "register" else "boing", 0.7)
	end)
	local countdown = line("", F.pen, 21, C.muted, 30, Enum.TextXAlignment.Center)
	n += 1
	local keyRow = Ui.frame({ Parent = body, LayoutOrder = n, Size = UDim2.new(1, 0, 0, 74), ZIndex = 77 })

	function api.close()
		if not api.open then
			return
		end
		api.open = false
		H.onClose()
		for _, c in conns do
			c:Disconnect()
		end
		Ui.tw(holder, 0.3, { Position = REST - UDim2.fromScale(0, 1.2), Rotation = -12 }, Ui.QUAD, Ui.IN)
		task.delay(0.3, function()
			holder:Destroy()
		end)
	end
	local function goNext()
		if api.open then
			H.onNext()
			api.close()
		end
	end
	Ui.key({ Parent = keyRow, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(280, 70), text = "NEXT SHIFT", textSize = 24, ZIndex = 80, onClick = goNext })
	table.insert(conns, UserInputService.InputBegan:Connect(function(input)
		local kc = input.KeyCode
		if kc == Enum.KeyCode.Return or kc == Enum.KeyCode.Space or kc == Enum.KeyCode.ButtonA then
			goNext()
		end
	end))
	-- the break runs out by itself; the card goes when it does
	local endsAt = os.clock() + (tonumber(d.nextIn) or 20)
	task.spawn(function()
		while api.open do
			local left = math.ceil(endsAt - os.clock())
			if left <= 0 then
				api.close()
				break
			end
			countdown.Text = string.format("next shift starts in %ds", left)
			task.wait(0.25)
		end
	end)

	-- drops in like the cover
	holder.Position = REST - UDim2.fromScale(0, 1.2)
	holder.Rotation = -12
	Ui.tw(holder, 0.5, { Position = REST, Rotation = -2 }, Ui.BACK)
	Ui.sfx("drop", 0.6)
	return api
end

return Title
