-- HudDaily: the daily punch card. A small card beside the title's punch clock, with a present next to it when a regular left one, and
-- the TODAY sheet behind both: the seven holes, the daily goals, the first shift bonus and the doorstep. Never opens by itself.
-- server/Daily decides everything; this only draws its answer (shared/Daily.view). No answer, a test salon (until its owner asks for one) or the first lesson: no card.
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MetaConfig = require(Shared:WaitForChild("MetaConfig"))
local Net = require(Shared:WaitForChild("Net"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Sheet = require(script.Parent:WaitForChild("HudLobby")).sheet
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local HudDaily = {}
local HOLES = 7 -- shared/Daily.HOLES (that module brings the whole furniture catalogue: only for a present's note)
local view = nil -- the server's last answer
local opened = nil -- the present opened on this visit to the sheet
local busy = false
local refresh, stamp = nil, nil -- the title's: draw the small card again; punch today's hole in it

-- What moves for as long as it is there: a nudge now and then, a glow. wait = the rest between two. Returns it, to stop it sooner.
local function idle(obj: Instance, seconds: number, wait: number, goal): Tween?
	if not GuiService.ReducedMotionEnabled then
		local t = TweenService:Create(obj, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, wait), goal)
		t:Play()
		obj.Destroying:Connect(function()
			t:Cancel()
		end)
		return t
	end
	return nil
end

-- Springs up in its turn, `at` seconds after the sheet came. The page is drawn again when the server answers: whoever is up stays up.
local function enter(s, obj: GuiObject, at: number, from: number)
	local since = os.clock() - s.since
	if since < at + 0.3 then
		Ui.pop(obj, from, math.max(0, at - since))
	end
end

-- A hole's or a present's worth goes to where it is kept.
local function pay(got, from: GuiObject | Vector2, screen: Instance?)
	local Reward = require(script.Parent:WaitForChild("Reward"))
	Ui.sfx("register", 0.7)
	if got.id then
		Reward.collect("gift", from, 1, { screen = screen })
	end
	if got.n then
		Reward.collect("stamp", from, got.n, { screen = screen })
	end
	if got.cash then
		Reward.collect("coin", from, got.cash, { screen = screen })
	end
end

local function draw()
	if refresh then
		refresh()
	end
	local s = Sheet.current()
	if s and s.name == "Today" then
		Sheet.fill()
	end
end

-- "get" or "open". Yields. Returns whether the server answered, what was in the present and what went wrong.
local function ask(action: string)
	local ok, v, gift, why = pcall(function()
		return Net.get().Daily:InvokeServer(action)
	end)
	if ok and v ~= false then
		view = v
	end
	return ok and v ~= false, gift, why
end

local function nameOf(id: string): string
	local it = MetaConfig.ITEM_BY_ID[id]
	return Ui.translate(if it then it.name else require(Shared:WaitForChild("Furnishings")).find(id).name)
end

-- A hole's prize in a word or three, without its name ("Midnight" says nothing by itself) or what comes on top.
local PIECE = { ring = "New ring", watch = "New watch", bracelet = "New bracelet" }
local function short(got): string
	local it = got.id and MetaConfig.ITEM_BY_ID[got.id]
	return if it then Ui.translate(PIECE[it.kind] or "New gloves")
		elseif got.n then Ui.translate(if got.n > 1 then "Free gift box" else "Gift box stamp")
		else Ui.money(got.cash)
end

local function worth(got): string
	local text = if got.id and MetaConfig.ITEM_BY_ID[got.id] then short(got) .. ": " .. nameOf(got.id) elseif got.id then nameOf(got.id) elseif got.n then short(got) else nil
	local cash = got.cash and Ui.money(got.cash)
	return if text and cash then text .. " + " .. cash else text or cash or ""
end

local function line(parent, text: string, x: number, y: number, w: number, h: number, size: number, props) -- one that is translated here and shrinks to fit
	local p = props or {}
	p.AutoLocalize = false
	local label = Sheet.words(parent, text, x, y, w, h, size, p)
	Ui.fitLabel(label)
	return label
end

local function comic(label: TextLabel) -- an amount to look at: big, white, outlined
	label.FontFace, label.TextColor3 = F.comic, C.white
	Ui.outline(3).Parent = label
end

-- A hole's prize as a picture that fills `parent`.
local function picture(parent: Instance, got, z: number)
	for i, name in if got.id then { "gift_grand", "gift_grand_lid" } elseif got.n then { if got.n > 1 then "gift_grand" else "stamp", if got.n > 1 then "gift_grand_lid" else nil } else { "coin" } do
		Art.put({ Parent = parent, Size = UDim2.fromScale(1, 1), ZIndex = z + i }, name)
	end
end

local function openPresent()
	if busy then
		return
	end
	busy = true
	draw()
	local asked = Sheet.current()
	task.spawn(function()
		local ok, gift, why = ask("open")
		busy = false
		opened = gift or opened
		if asked and gift then
			asked.reveal = true -- (the next page drawn lifts the lid)
		end
		draw()
		if Sheet.current() ~= asked then
			return -- closed meanwhile: whatever is open now is not about the present
		elseif gift then
			Ui.sfx("suction_pop", 0.6, 1.1)
			task.delay(0.45, function() -- it is out of the box
				local prize = Sheet.current() == asked and asked.prize
				if prize and prize.Parent then
					pay(gift, prize, asked.board)
				end
			end)
		else
			Sheet.tell(if ok then why else "Couldn't reach the salon. Try again!")
		end
	end)
end

local MIDDLE = Enum.TextXAlignment.Center

local function doorstep(page, s)
	local box = Sheet.box(page, 624, 278, 424, 210, C.note)
	enter(s, box, 0.4, 0.7)
	local from = if opened then opened.from else view.from
	local reg = from and MetaConfig.REG_BY_ID[from]
	if not reg then
		line(box, Ui.translate("Nothing on the doorstep today."), 20, 24, 384, 64, 26, { FontFace = F.pen, TextXAlignment = MIDDLE })
		line(box, Ui.translate("Regulars who like you sometimes leave a present."), 20, 100, 384, 80, 22, { TextColor3 = C.muted, TextXAlignment = MIDDLE })
		return
	end
	local who = Ui.format("PresentFrom", "From %s", Ui.translate(reg.name))
	if not opened then
		local wrapped = require(script.Parent:WaitForChild("HudGifts")).box(box, "little", 84, 96, 128, 6)
		wrapped.frame.Rotation = -5
		idle(wrapped.frame, if busy then 0.07 else 0.16, if busy then 0 else 0.5, { Rotation = 6 })
		idle(wrapped.lid, if busy then 0.07 else 0.32, if busy then 0 else 0.34, { Position = UDim2.fromScale(0.5, 0.45) })
		line(box, who, 164, 12, 244, 40, 26, { FontFace = F.pen })
		line(box, Ui.translate("Cash? Decor? A pet treat?"), 164, 54, 244, 46, 21, { FontFace = F.key, TextColor3 = C.tealLo })
		s.first = Sheet.key(box, "OpenPresent", if busy then "OPENING..." else "OPEN", 164, 112, 240, 78, openPresent, if busy then "off" else nil, true).button
		return
	end
	Ui.burst(box, 124, C.star, UDim2.fromOffset(74, 74), Vector2.new(0.5, 0.5), 4)
	if opened.kind == "decor" then
		s.prize = require(script.Parent:WaitForChild("HudGifts")).picture(box, opened.id, UDim2.fromOffset(18, 18), UDim2.fromOffset(112, 112), 6)
	else
		s.prize = Art.put({ Parent = box, Position = UDim2.fromOffset(24, 24), Size = UDim2.fromOffset(100, 100), ZIndex = 6 }, if opened.kind == "treat" then "paw" else "coin")
	end
	if s.reveal and not GuiService.ReducedMotionEnabled then -- the lid flies off, the box drops away, and there it is
		Ui.pop(s.prize, 0, 0.12)
		local was = require(script.Parent:WaitForChild("HudGifts")).box(box, "little", 84, 96, 128, 8)
		Ui.tw(was.lid, 0.4, { Position = UDim2.fromScale(0.9, -0.7), Rotation = 130 })
		Ui.tw(Ui.scaleOf(was.frame), 0.4, { Scale = 0 }, Ui.QUAD, Ui.IN)
		task.delay(0.42, was.frame.Destroy, was.frame)
	end
	s.reveal = nil
	line(box, Ui.translate(require(Shared:WaitForChild("Daily")).NOTES[from][opened.kind]), 146, 12, 262, 92, 24, { FontFace = F.pen })
	line(box, who, 146, 104, 262, 30, 19, { TextColor3 = C.muted })
	local what = worth(opened)
	local said = line(box, if opened.kind == "decor" then Ui.format("PresentDecor", "%s is yours. Choose Decorate to place it.", what)
		elseif opened.kind == "treat" then Ui.format("PresentTreat", "A pet treat! Your happy pet found this: %s", what)
		else Ui.format("PresentCash", "%s for your till.", what), 18, 144, 390, 54, if opened.kind == "cash" then 34 else 22, { FontFace = F.key, TextColor3 = C.tealLo })
	if opened.kind == "cash" then
		comic(said)
	end
end

local function page(face, s)
	s.side.Text = if view and not view.done then "Play now to get today's prize!" else "Miss a day? Your card waits."
	if not view then
		Sheet.words(face, if busy then "One moment..." else "Your punch card starts after your first day.", 40, 220, 1008, 80, 28, { TextXAlignment = MIDDLE })
		return
	end
	s.since, s.bars = s.since or os.clock(), s.bars or {}
	for i, prize in view.holes do
		local punched, next = i <= view.punched, i == view.punched + 1
		local ready = next and not view.done
		local cell = Sheet.box(face, 40 + (i - 1) * 146, 114, 132, 150, if punched then C.teal elseif ready then C.star elseif next then C.wax else C.paper2)
		cell.Name = "Hole" .. i
		enter(s, cell, 0.1 + 0.05 * i, 0)
		line(cell, if next then Ui.translate(if ready then "TODAY" else "TOMORROW") else tostring(i), 10, 4, 112, 28, 22, { FontFace = F.key, TextColor3 = if punched then C.paper elseif next then C.ink else C.muted })
		if punched then
			Ui.circle(cell, 74, C.ink, UDim2.fromOffset(66, 62), 3, 5) -- the hole itself
			Ui.glyph(cell, "tick", 40, C.paper, UDim2.fromOffset(66, 62), 6)
			line(cell, Ui.translate("PUNCHED"), 6, 106, 120, 38, 20, { FontFace = F.key, TextColor3 = C.paper, TextXAlignment = MIDDLE })
		else
			local art = Ui.frame({ Parent = cell, Position = UDim2.fromOffset(32, 31), Size = UDim2.fromOffset(68, 68), ZIndex = 5 })
			picture(art, prize, 5)
			if ready then -- today's: it glows and gives a nudge
				local glow = Ui.stroke(3, C.white)
				glow.Parent = Ui.frame({ Name = "Glow", Parent = cell, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = 4 }, { Ui.corner(6) })
				idle(glow, 0.7, 0, { Transparency = 0.8 })
				art.Rotation = -6
				idle(art, 0.18, 0.7, { Rotation = 8 })
			end
			local money = prize.kind == "cash"
			local label = line(cell, worth(prize), 6, 100, 120, 46, if money then (if ready then 40 else 32) else 20, { FontFace = F.key, TextXAlignment = MIDDLE })
			if money then
				comic(label)
			end
		end
	end
	line(face, Ui.translate("Daily goals"), 40, 278, 340, 34, 26, { FontFace = F.print })
	line(face, Ui.format("GoalStreak", "Streak: %d", view.streak), 390, 278, 214, 34, 22, { FontFace = F.key, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Right })
	local y = 316
	local function row(text: string, value: string, done: boolean, part: number)
		line(face, text, 40, y, 420, 30, 23)
		line(face, if done then Ui.translate("Done!") else value, 466, y, 138, 30, 23, { FontFace = F.key, TextColor3 = if done then C.tealLo else C.ink, TextXAlignment = Enum.TextXAlignment.Right })
		local bar, key = Ui.bar(face, UDim2.fromOffset(564, 7), UDim2.fromOffset(40, y + 31), 4), y
		local was = s.bars[key] or 0
		bar.set(if GuiService.ReducedMotionEnabled then part else was, false, done)
		if part ~= was and not GuiService.ReducedMotionEnabled then -- fills from where it was, one bar after the other
			task.delay(math.max(0, 0.45 + (y - 316) / 43 * 0.1 - (os.clock() - s.since)), function()
				if bar.frame.Parent then
					s.bars[key] = part
					bar.set(part, true, done)
				end
			end)
		end
		y += 43
	end
	for _, g in view.goals do
		row(Ui.translate(MetaConfig.goalText(g)), g.c .. "/" .. g.n .. "  " .. Ui.money(g.r), g.done, if g.done then 1 else g.c / math.max(g.n, 1))
	end
	row(Ui.translate("First shift of the day"), Ui.money(view.first), view.firstDone, if view.firstDone then 1 else 0)
	doorstep(face, s)
end

-- present = the one on the doorstep was pressed: opens it at once.
function HudDaily.open(present: boolean?)
	opened = nil
	local s = Sheet.open("Today", "TODAY", page, nil)
	if not GuiService.ReducedMotionEnabled then -- the card drops in
		s.board.Position, s.board.Rotation = UDim2.fromScale(0.5, -0.3), -7
		Ui.tw(s.board, 0.42, { Position = UDim2.fromScale(0.5, 0.5), Rotation = 0 }, Ui.BACK)
	end
	if present then
		openPresent()
	else
		task.spawn(function() -- (it may be past midnight, or another device was quicker)
			if ask("get") then
				draw()
			end
		end)
	end
end

-- The server's word after a punch: what it shows now, what the hole paid, and whether that went to their own salon while they visit
-- another. Returns the line to toast.
function HudDaily.got(v, got, away: boolean?): string?
	view = v
	draw()
	if not got or not v then
		return nil
	end
	task.spawn(function()
		local s = Sheet.current()
		local cell = s and s.name == "Today" and s.board:FindFirstChild("Hole" .. got.hole, true)
		if cell then
			Ui.pop(cell, 1.4)
			pay(got, cell, s.board)
			return
		end
		local hud = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("SalonHUD")
		for _ = 1, 60 do -- (punched on the title: it is told in the salon, where the till is)
			if not hud or hud.Enabled then
				break
			end
			task.wait(0.25)
		end
		pay(got, workspace.CurrentCamera.ViewportSize * Vector2.new(0.5, 0.36))
	end)
	if away then
		return Ui.format("PunchedAway", "Punch card, day %d of 7: %s, for your own salon.", got.hole, worth(got))
	end
	return Ui.format("Punched", "Daily reward, day %d of 7: %s! Tomorrow: %s", got.hole, worth(got), worth(v.holes[got.hole % HOLES + 1]))
end

-- PUNCH IN was pressed and the title is leaving: today's hole goes with the clock's ding.
function HudDaily.punch()
	if stamp then
		stamp()
	end
	refresh, stamp = nil, nil
	task.spawn(ask, "punch")
end

-- The title's two keys, left of the clock: what the next punch pays (gold: today's, PUNCH IN takes it; paper: tomorrow's), and the present. at(x, y, phoneX, phoneY) as in client/HudTitle; punch = the PUNCH IN button under them.
function HudDaily.mount(canvas, pocket: boolean, at, punch: TextButton, conns)
	local px = UDim2.fromOffset
	local wide, high = if pocket then 116 else 240, if pocket then 54 else 120
	local card = Ui.key({ Name = "PunchCard", Parent = canvas, Position = at(911, 384, 300, 100), Size = px(wide, high), autoLocalize = false, variant = "paper", font = F.comic, textSize = if pocket then 27 else 50, labelStroke = if pocket then 2 else 4, ZIndex = 88, onClick = function()
		HudDaily.open()
	end })
	Ui.fitLabel(card.label)
	card.label.Position, card.label.Size = UDim2.fromScale(0.32, if pocket then 0.13 else 0.19), UDim2.fromScale(0.65, if pocket then 0.58 else 0.5)
	local prize = Ui.frame({ Name = "Prize", Parent = card.face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.18, 0.42), Size = if pocket then px(27, 27) else px(56, 56), ZIndex = 90 })
	-- the label rides the card's top edge, and moves with it
	local tag = Ui.frame({ Name = "Daily", Parent = card.face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, if pocket then 4 else 14), Size = if pocket then px(120, 23) else px(250, 46), BackgroundColor3 = C.cuff, ZIndex = 94 }, { Ui.corner(if pocket then 6 else 12), Ui.stroke(3) })
	local word = Ui.comic({ Parent = tag, Position = px(5, 0), Size = UDim2.new(1, -10, 1, 0), Text = "DAILY REWARDS", TextSize = if pocket then 16 else 32, ZIndex = 95 }, if pocket then 2 else 3)
	Ui.fitLabel(word)
	local function waits(parent, x: number, y: number) -- the dot on what is still to be had today
		local dot = Ui.circle(parent, if pocket then 18 else 30, C.stamp, UDim2.new(1, x, 0, y), if pocket then 2 else 3, 96)
		dot.Name = "Dot"
		return dot
	end
	local dot = waits(tag, 3, -2)
	local holes = {}
	for i = 1, HOLES do
		local size = if pocket then 7 else 20
		holes[i] = Ui.circle(card.face, size, C.white, UDim2.fromScale((i - 0.5) / HOLES * 0.9 + 0.05, if pocket then 0.83 else 0.79), 2, 92)
	end
	local gift = Ui.key({ Name = "Present", Parent = canvas, Position = at(966, 200, 420, 100), Size = if pocket then px(high, high) else px(130, 140), text = "CLAIM", font = F.comic, textSize = if pocket then 17 else 36, labelStroke = if pocket then 2 else 4, variant = "paper", ZIndex = 88, onClick = function()
		HudDaily.open(true)
	end })
	local function gold(key, on: boolean)
		key.face.BackgroundColor3, key.base.BackgroundColor3 = if on then C.star else C.paper, if on then C.starInk else C.paper2
	end
	gold(gift, true)
	Ui.fitLabel(gift.label)
	gift.label.Position, gift.label.Size = UDim2.fromScale(0.04, 0.66), UDim2.fromScale(0.92, 0.33)
	waits(gift.face, -6, 4)
	local present = Art.put({ Parent = gift.face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromScale(0.7, 0.7), ZIndex = 90 }, "gift_little", function(o)
		Ui.frame({ Parent = o, Position = UDim2.fromScale(0.12, 0.3), Size = UDim2.fromScale(0.76, 0.62), BackgroundColor3 = C.teal, ZIndex = 90 }, { Ui.corner(4), Ui.stroke(2) })
	end)
	Art.put({ Parent = present, Size = UDim2.fromScale(1, 1), ZIndex = 91 }, "gift_little_lid")
	card.button.Visible, gift.button.Visible = false, false
	present.Rotation = -6
	idle(present, 0.16, 2.6, { Rotation = 7 })

	local nudge: Tween?, drawn: string? = nil, nil
	local function offer() -- what the card shows, and whether it can be had now
		local ready, got = not view.done, view.holes[view.punched % HOLES + 1]
		card.label.Text = short(got)
		word.Text = if ready then "DAILY REWARDS" else "TOMORROW"
		tag.BackgroundColor3 = if ready then C.cuff else C.teal
		gold(card, ready)
		local kind = tostring(ready) .. card.label.Text
		if kind == drawn then
			return
		end
		drawn = kind
		if nudge then
			nudge:Cancel()
		end
		prize:ClearAllChildren()
		picture(prize, got, 90)
		prize.Rotation = if ready then -6 else 0
		nudge = if ready then idle(prize, 0.16, 2.6, { Rotation = 10 }) else nil
	end
	local function show()
		local on = view ~= nil
		local came = {} -- springs up when it comes, once it is in its place
		for key, up in { [card] = on, [gift] = on and view.from ~= nil } do
			if up and not key.button.Visible then
				table.insert(came, key.button)
			end
			key.button.Visible = up
		end
		dot.Visible = on and not view.done
		if on then
			offer()
		end
		if pocket then -- on the note's top edge (118), the present beside it, left of the clock (470). A small phone's are taller: 44 points to press
			card.button.AnchorPoint, gift.button.AnchorPoint = Vector2.zero, Vector2.zero -- (Ui.pop moves it to the middle)
			local tall = math.clamp(math.ceil(44 * canvas.Size.Y.Offset / canvas.AbsoluteSize.Y), high, 68)
			card.button.Position, card.button.Size = px(466 - tall - wide, 108 - tall), px(wide, tall + 10) -- (10 more for a prize in two lines)
			gift.button.Position, gift.button.Size = px(470 - tall, 118 - tall), px(tall, tall)
		end
		for i, hole in holes do
			hole.BackgroundColor3 = if on and i <= view.punched then C.teal elseif on and not view.done and i == view.punched + 1 then C.cuff else C.white
		end
		punch.NextSelectionUp = if on then card.button else nil
		for _, button in came do
			Ui.pop(button, 0.6)
		end
	end
	card.button.NextSelectionDown, card.button.NextSelectionRight = punch, punch
	gift.button.NextSelectionDown = if pocket then punch else card.button
	if pocket then
		gift.button.NextSelectionLeft = card.button
	else
		card.button.NextSelectionUp = gift.button
	end
	refresh = show
	stamp = function()
		local hole = view and not view.done and holes[view.punched % HOLES + 1]
		if hole then
			task.delay(0.25, function()
				hole.BackgroundColor3 = C.teal
				dot.Visible = false
				Ui.pop(hole, 2)
				Ui.pop(prize, 1.8)
			end)
		end
	end
	local function fetch()
		if refresh == show and ask("get") then
			draw()
		end
	end
	show()
	task.spawn(fetch)
	local now = workspace:GetServerTimeNow()
	local midnight = task.delay(86400 - now % 86400 + 2, fetch) -- still on the title at midnight UTC: another day, another hole
	table.insert(conns, { Disconnect = function()
		task.cancel(midnight)
		if refresh == show then
			refresh = nil
		end
	end })
end

return HudDaily
