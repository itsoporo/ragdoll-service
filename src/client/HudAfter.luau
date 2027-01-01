-- What is drawn over an After Hours game (client/AfterHours plays it): the card before it (what to do, what for, a little film of it), score,
-- clock and the way out, everybody else's score, the big words in the middle, and the result with the three stamps. The whole screen behind them is one key that takes the slaps (`press`).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("AfterHours"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local HudNap = require(script.Parent:WaitForChild("HudNap"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Reward = require(script.Parent:WaitForChild("Reward"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local px = UDim2.fromOffset
local LEFT, TOP, MID = Enum.TextXAlignment.Left, Vector2.new(0.5, 0), Vector2.new(0.5, 0.5)
local rgb = Color3.fromRGB
-- name, metal, its light middle
local MEDAL = { { "BRONZE", rgb(214, 146, 92), rgb(240, 186, 140) }, { "SILVER", rgb(176, 188, 208), rgb(226, 233, 243) }, { "GOLD", C.star, rgb(255, 228, 138) } }
local TINT = { fly = rgb(170, 232, 214), wig = rgb(255, 196, 212), nap = rgb(176, 184, 236) } -- behind the picture of each game

local HudAfter = {}

local function oval(parent, x: number, y: number, w: number, h: number, color: Color3, turn: number, z: number)
	return Ui.frame({ Parent = parent, AnchorPoint = MID, Position = px(x, y), Size = px(w, h), Rotation = turn, BackgroundColor3 = color, ZIndex = z }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
end

-- What each game is about, at the left of the result's scene.
local PICTURE = {
	fly = function(scene)
		Art.put({ Parent = scene, AnchorPoint = MID, Position = px(42, 72), Size = px(64, 96), Rotation = -14, ZIndex = 3 }, "hands")
		local f = Ui.frame({ Name = "Fly", Parent = scene, AnchorPoint = MID, Position = px(74, 32), Size = px(56, 52), Rotation = 18, ZIndex = 6 })
		oval(f, 12, 32, 14, 32, C.glass, 38, 1)
		oval(f, 44, 32, 14, 32, C.glass, -38, 1)
		oval(f, 28, 30, 21, 32, rgb(46, 52, 74), 0, 2)
		oval(f, 21, 13, 14, 14, rgb(226, 70, 76), 0, 3)
		oval(f, 35, 13, 14, 14, rgb(226, 70, 76), 0, 3)
	end,
	wig = function(scene)
		Art.put({ Parent = scene, AnchorPoint = MID, Position = px(46, 66), Size = px(66, 100), ZIndex = 3 }, "hands")
		Art.put({ Parent = scene, AnchorPoint = MID, Position = px(46, 40), Size = px(78, 66), ImageColor3 = rgb(255, 150, 60), ZIndex = 4 }, "own_curly_front")
	end,
	nap = function(scene) -- a face asleep under a lot of hair, with something in it
		local stick = Ui.frame({ Parent = scene, AnchorPoint = MID, Position = px(64, 26), Size = px(18, 44), Rotation = 16, BackgroundColor3 = C.ink, ZIndex = 3 }, { Ui.corner(5), Ui.stroke(2) })
		for i, color in { C.stamp, C.star, C.glass } do
			Ui.circle(stick, 7, color, px(9, 3 + i * 8), 0, 4)
		end
		oval(scene, 48, 76, 60, 58, rgb(255, 214, 176), 0, 4)
		Art.put({ Parent = scene, AnchorPoint = MID, Position = px(48, 56), Size = px(90, 66), ImageColor3 = rgb(150, 96, 62), ZIndex = 5 }, "own_curly_front")
		for _, x in { 37, 59 } do
			Ui.frame({ Parent = scene, AnchorPoint = MID, Position = px(x, 82), Size = px(13, 4), BackgroundColor3 = C.ink, ZIndex = 6 }, { Ui.corner(2) })
		end
		Ui.comic({ Parent = scene, AutoLocalize = false, AnchorPoint = MID, Position = px(88, 42), Size = px(30, 30), Text = "Z", TextSize = 26, TextColor3 = C.glass, ZIndex = 7 })
	end,
}

-- An earned medal: two ribbon tails, a toothed edge, the score it took, its name on a band.
local function medal(parent, i: number, n: number, at: UDim2)
	local coin = Ui.frame({ Name = "Medal" .. i, Parent = parent, AnchorPoint = MID, Position = at, Size = px(100, 84), ZIndex = 5 })
	for _, side in { -1, 1 } do
		Ui.frame({ Parent = coin, AnchorPoint = TOP, Position = px(50 + side * 26, 54), Size = px(20, 42), Rotation = side * -20, BackgroundColor3 = C.stamp }, { Ui.corner(2), Ui.stroke(2) })
	end
	Ui.burst(coin, 78, MEDAL[i][2], px(50, 40), MID, 2)
	Ui.circle(coin, 46, MEDAL[i][3], px(50, 40), 2, 4)
	Ui.comic({ Parent = coin, AutoLocalize = false, Position = px(20, 16), Size = px(60, 46), Text = tostring(n), TextSize = 30, ZIndex = 5 })
	local band = Ui.frame({ Parent = coin, Position = px(6, 69), Size = px(88, 21), BackgroundColor3 = C.ink, ZIndex = 6 }, { Ui.corner(6) })
	Ui.fitLabel(Ui.text({ Parent = band, Position = px(4, 0), Size = px(80, 21), Text = MEDAL[i][1], FontFace = F.key, TextSize = 16, TextColor3 = C.paper }))
	return coin
end

-- H: {game, golden = the day's golden fly is among them (Shared.SalonEvents), best, leave(), press(io), play(), buy(), state() -> {ready = a play is there, count = how many, buy = the price of
-- one, paying, wait = salon days until the next free one, again = Nap Raid without a play}, out() = TIPTOE OUT}. One at a time.
function HudAfter.open(H)
	local rules, medals = Rules.GAMES[H.game], Rules.medals(H.game)
	local raid, raidHud, side = H.game == "nap", nil, 1 -- side: see HudNap.frame
	local mission = if H.golden then "Golden fly on the nose: cash once a day!" else rules.how
	local gui = Ui.new("ScreenGui", {
		Name = "SalonAfterHours", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = false,
		DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, -- (under a knock at the door: HudLobby)
	})
	-- wider than the screen: a tap beside the notch counts too
	local shade = Ui.new("TextButton", { Name = "Shade", Parent = gui, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400),
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 1 })
	shade.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			H.press(io)
		end
	end)
	local root = Ui.frame({ Name = "Game", Parent = gui, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local place -- what has to make room on a small phone: the others' scores keep the left edge, the big words stay under the card
	local function fit()
		local area = gui.AbsoluteSize
		local scale = math.clamp(math.min(area.X / 1000, area.Y / 600), 0.74, 1.3)
		root.Size = px(area.X / scale, area.Y / scale)
		Ui.scaleOf(root).Scale = scale
		place()
	end

	local function text(parent, props)
		props.Parent = parent
		return Ui.text(props)
	end
	-- a point of the viewport, on this screen
	local function here(at: Vector2): UDim2
		local corner = gui.AbsolutePosition + GuiService:GetGuiInset()
		return px(at.X - corner.X, at.Y - corner.Y)
	end

	local _, bar = Ui.card({ Name = "Score", Parent = root, AnchorPoint = TOP, Position = UDim2.new(0.5, 0, 0, 8), Size = px(380, 66), corner = 16, shadow = 4 })
	local score = text(bar, { AutoLocalize = false, Position = px(10, 0), Size = px(84, 66), Text = "0", FontFace = F.comic, TextSize = 46, TextColor3 = C.glove })
	local goal = Ui.fitLabel(text(bar, { AutoLocalize = false, Position = px(100, 7), Size = px(190, 28), Text = "", FontFace = F.key, TextSize = 20, TextXAlignment = LEFT }))
	local best = Ui.fitLabel(text(bar, { AutoLocalize = false, Position = px(100, 35), Size = px(190, 24), Text = "", FontFace = F.key, TextSize = 18, TextColor3 = C.muted, TextXAlignment = LEFT }))
	local clock = text(bar, { AutoLocalize = false, Position = px(296, 0), Size = px(78, 66), Text = "", FontFace = F.till, TextSize = 44 })
	local leave = Ui.key({ Name = "Leave", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = px(110, 62), text = "LEAVE", textSize = 20, font = F.key, variant = "paper", ZIndex = 5, onClick = H.leave })
	leave.button.Selectable = false -- (a pad has B for it; its focus stays off the game)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		Ui.keycap(leave.button, Enum.KeyCode.ButtonB, px(-6, -6), nil, nil, 9)
	end
	local others = Ui.frame({ Name = "Others", Parent = root, Position = px(12, 8), Size = px(170, 82) }, { Ui.list(2) })

	local big = text(root, { Name = "Big", AutoLocalize = false, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.45), Size = px(600, 130), Text = "", FontFace = F.comic, TextSize = 90, TextColor3 = C.white, ZIndex = 4 })
	Ui.outline(5).Parent = big
	local howBox, how = Ui.card({ Name = "How", Parent = root, AnchorPoint = TOP, Position = UDim2.new(0.5, 0, 0, 86), Size = px(460, 44), color = C.note, corner = 10, shadow = 3 })
	Ui.fitLabel(text(how, { Position = px(10, 0), Size = UDim2.new(1, -20, 1, 0), Text = mission, TextSize = 24 }))
	local ring = Ui.frame({ Name = "Ring", Parent = gui, AnchorPoint = MID, Size = px(44, 44), Visible = false, ZIndex = 3 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(4, C.white) })

	local ui = {}
	if raid then
		big.TextSize, big.TextWrapped = 58, true
		raidHud = HudNap.new(root, function(at: Vector2): Vector2
			local scale, p = Ui.scaleOf(root).Scale, here(at)
			return Vector2.new(p.X.Offset / scale, p.Y.Offset / scale)
		end, H.out)
		-- Every frame of it (HudNap.frame), nil when it is over: from GO on the way out is its own key.
		function ui.raid(s)
			leave.button.Visible = s ~= nil and not s.on
			if s then
				if s.side ~= side then
					side = s.side
					place()
				end
				raidHud.frame(s)
			else
				raidHud.hide()
			end
		end
	end
	local result, wait, plays, stamps -- the card that is up, its line about the next day, the key that plays (playKey), and what flies over it (collect)
	function place()
		local w, h = root.Size.X.Offset, root.Size.Y.Offset
		howBox.Size = px(math.min(460, w - 2 * 192), 44)
		if raid then -- all that happens is at the top: score and way out are at the bottom, beside the glove with the pile
			local room = w * 0.76 - 8
			local out = math.min(290, room - 380 - 10)
			local from = if side > 0 then w * 0.24 else 8
			bar.Parent.AnchorPoint, bar.Parent.Position = Vector2.new(0.5, 1), UDim2.new(0, from + 190, 1, -8)
			raidHud.place(from + 390 + out / 2, out)
			howBox.Position = UDim2.new(0.5, 0, 0, 12)
			-- the big words: beside the face, which has to be watched
			local free = w / 2 - h * 0.28 - 8
			local wide = math.min(300, free)
			big.Size, big.Position = px(wide, 150), px(math.min(w * 0.2, free - wide / 2), math.max(h * 0.42, 90 + 76))
		else
			big.Position = UDim2.new(0.5, 0, 0, math.max(h * 0.45, 86 + 44 + 72))
		end
		if result then
			result.Position = UDim2.new(0.5, 0, 0, math.max(h * 0.5 + 34, 92 + 126))
		end
	end
	local shown = {}

	-- The numbers at the top. left = seconds to go.
	function ui.set(points: number, record: number, left: number)
		if shown.points ~= points or shown.record ~= record then
			if shown.points and points > shown.points then
				Ui.pop(score, 1.35)
			end
			shown.points, shown.record = points, record
			score.Text = tostring(points)
			best.Text = Ui.format("AfterBest", "your best: %d", math.max(points, record))
			goal.Text = Ui.translate("GOLD!")
			for i = #medals, 1, -1 do
				if points < medals[i] then
					goal.Text = Ui.format("AfterNext", "%s at %d", Ui.translate(MEDAL[i][1]), medals[i])
				end
			end
		end
		local secs = math.max(0, math.ceil(left))
		if shown.secs ~= secs then
			shown.secs = secs
			clock.Text = tostring(secs)
			clock.TextColor3 = if secs <= 5 then C.stamp else C.ink
			if secs <= 5 and secs > 0 then
				Ui.pop(clock, 1.3)
				Ui.sfx("ding", 0.25, 1.4)
			end
		end
	end

	-- 3, 2, 1, GO: explain = with the line that says what to do.
	function ui.say(words: string, explain: boolean?)
		howBox.Visible = explain == true
		if big.Text ~= words then
			big.Text = words
			if words ~= "" then
				Ui.pop(big, 1.5)
			end
		end
	end

	-- A few words that float up from where it happened. at = a point of the viewport.
	function ui.float(at: Vector2, words: string, color: Color3)
		local label = text(gui, { AutoLocalize = false, AnchorPoint = MID, Position = here(at), Size = px(240, 60), Text = words, FontFace = F.comic, TextSize = 38, TextColor3 = color, ZIndex = 4 })
		Ui.outline(3).Parent = label
		Ui.pop(label, 0.5)
		Ui.tw(label, 0.7, { Position = label.Position - px(0, 60) })
		task.delay(0.7, label.Destroy, label)
	end

	-- The ring at the pointer (a point of the viewport); nil = none.
	function ui.aim(at: Vector2?)
		ring.Visible = at ~= nil
		if at then
			ring.Position = here(at)
		end
	end

	-- The rounds the others are playing right now: {{name, score}}.
	function ui.others(list)
		local key = ""
		for _, o in list do
			key ..= o.name .. o.score .. ","
		end
		if key == (shown.others or "") then
			return
		end
		shown.others = key
		for _, o in others:GetChildren() do
			if o:IsA("GuiObject") then
				o:Destroy()
			end
		end
		for i, o in list do
			local _, row = Ui.card({ Name = "Row" .. i, Parent = others, Size = px(170, 26), corner = 8, shadow = 0, stroke = 2 })
			Ui.fitLabel(text(row, { AutoLocalize = false, Position = px(8, 0), Size = px(120, 26), Text = o.name, FontFace = F.key, TextSize = 18, TextXAlignment = LEFT }))
			text(row, { AutoLocalize = false, Position = px(128, 0), Size = px(38, 26), Text = tostring(o.score), FontFace = F.comic, TextSize = 20, TextColor3 = C.glove })
		end
	end

	-- A card in the middle: the intro and the result.
	local function sheet(name: string)
		ui.say("")
		local holder, face = Ui.card({ Name = name, Parent = root, AnchorPoint = MID, Position = UDim2.new(0.5, 0, 0.5, 34), Size = px(580, 252), corner = 18, shadow = 6, ZIndex = 6 })
		result = holder
		place()
		-- the name of the game on a ribbon, in the room the score bar leaves (narrow enough to pass between the others' scores)
		bar.Parent.Visible = false
		if raid then
			raidHud.hide()
		end
		local banner = Ui.frame({ Name = "Banner", Parent = holder, AnchorPoint = MID, Position = px(290, -10), Size = px(370, 52), ZIndex = 4 })
		for _, side in { 0, 1 } do
			Ui.frame({ Parent = banner, AnchorPoint = Vector2.new(side, 0), Position = UDim2.new(side, 0, 0, 12), Size = px(50, 38), BackgroundColor3 = C.gloveLo }, { Ui.corner(6), Ui.stroke(3) })
		end
		local plate = Ui.frame({ Parent = banner, Position = px(24, 0), Size = px(322, 50), BackgroundColor3 = C.glove, ZIndex = 2 }, { Ui.corner(12), Ui.stroke(3) })
		Ui.fitLabel(Ui.comic({ Parent = plate, Position = px(10, 3), Size = px(302, 46), Text = rules.name, TextSize = 38, ZIndex = 3 }))
		wait = Ui.fitLabel(text(face, { AutoLocalize = false, Position = px(282, 17), Size = px(282, 20), Text = "", FontFace = F.key, TextSize = 18, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 }))
		leave.button.Visible = false
		return holder, face
	end

	-- The key that starts a round with the play they have, sells one, or is not there (then the card's line says when the next free one comes).
	local function playKey(parent, name: string, words: string, offer: string, plain: string)
		local k = Ui.key({ Name = name, Parent = parent, Position = px(16, 178), Size = px(322, 64), textSize = 26, font = F.key, autoLocalize = false, ZIndex = 4, onClick = function()
			local s = H.state()
			if s.ready or s.again then
				H.play()
			else
				H.buy()
			end
		end })
		Ui.fitLabel(k.label)
		plays = { key = k, paint = function(s)
			k.button.Visible = s.ready or s.again or s.paying or s.buy ~= nil
			k.set(if s.ready or s.again then "glove" elseif s.paying then "off" else "stamp")
			k.label.Text = if s.again then Ui.translate(words) elseif s.ready then Ui.translate(words) .. (if s.count > 1 then "  x" .. s.count else "") elseif s.paying then Ui.translate("ONE MOMENT...") else Ui.format(offer, plain, s.buy or "")
		end }
		plays.paint(H.state())
		return k
	end
	local function focus(holder, play, other)
		PadFocus.menu(holder, H.leave, if play.button.Visible then play.button else other.button)
	end

	-- Before the round. Returns the ViewportFrame for the film of it (client/AfterHours) and hit(points), which pops up over that.
	function ui.intro()
		local holder, face = sheet("Intro")
		local scene = Ui.frame({ Name = "Scene", Parent = face, Position = px(16, 24), Size = px(250, 146), BackgroundColor3 = TINT[H.game], ZIndex = 3 }, { Ui.corner(14), Ui.stroke(3) })
		Ui.rays(scene, 142, px(125, 73), 1)
		local film = Ui.new("ViewportFrame", { Name = "Film", Parent = scene, Position = px(3, 3), Size = px(244, 140), BackgroundTransparency = 1, ZIndex = 3,
			Ambient = rgb(170, 170, 180), LightColor = rgb(255, 250, 240), LightDirection = Vector3.new(0.4, -1, 0.7) }, { Ui.corner(12) })
		local plus = Ui.comic({ Name = "Plus", Parent = scene, AutoLocalize = false, AnchorPoint = MID, Position = px(206, 32), Size = px(80, 50), Text = "", TextSize = 40, ZIndex = 5 }, 4)
		text(face, { Name = "Goal", Position = px(282, 42), Size = px(282, 62), Text = mission, FontFace = F.key, TextSize = 25, TextWrapped = true, ZIndex = 3 })
		-- what it is for, with the stamp itself
		local why = Ui.frame({ Name = "Why", Parent = face, Position = px(282, 112), Size = px(282, 56), BackgroundColor3 = C.star, ZIndex = 3 }, { Ui.corner(12), Ui.stroke(2.5) })
		local free = H.state().again -- (that one wins medals, and no stamp)
		if free then
			Ui.burst(why, 44, MEDAL[2][2], px(30, 28), MID, 5)
		else
			Art.put({ Parent = why, AnchorPoint = MID, Position = px(30, 28), Size = px(48, 48), Rotation = -8, ZIndex = 5 }, "stamp")
		end
		text(why, { Position = px(60, 3), Size = px(214, 50), AutoLocalize = false, Text = if free then Ui.format("AfterMedals", "Medals at %d, %d and %d!", medals[1], medals[2], medals[3]) else Ui.format("AfterWin", "Score %d to win a gift box stamp!", medals[1]), FontFace = F.key, TextSize = 21, TextWrapped = true, ZIndex = 5 })
		-- under everything, on no background: what the stamps are good for
		Ui.fitLabel(Ui.comic({ Name = "What", Visible = not free, Parent = holder, Position = px(0, 288), Size = px(580, 24), Text = "3 stamps open a free gift box. The decor inside makes customers more patient!", TextSize = 22, ZIndex = 6 }))
		Ui.fitLabel(Ui.comic({ Name = "Uses", Parent = holder, AutoLocalize = false, Position = px(0, 262), Size = px(580, 26), Text = if free then Ui.translate("FREE! Play it as often as you like.") else Ui.format("AfterUses", "Uses 1 play · new play every %d salon days", Config.AFTER.every), TextSize = 22, ZIndex = 6 }))
		local start = playKey(face, "Start", "START", "AfterBuy", "PLAY  ·  %s")
		local back = Ui.key({ Name = "Back", Parent = face, Position = px(350, 178), Size = px(214, 64), text = "BACK", textSize = 24, font = F.key, variant = "paper", ZIndex = 4, onClick = H.leave })
		Ui.pop(holder, 0.7)
		Ui.sfx("whoosh", 0.35, 1.2)
		focus(holder, start, back)
		return film, function(words: string)
			plus.Text = words
			Ui.pop(plus, 0.4)
		end
	end

	-- New medals go from the result to the stylist card at the top right (client/Reward). coins = {{icon = the medal, at = its middle on the result}}.
	local function collect(coins)
		stamps = Ui.frame({ Name = "Stamps", Parent = root, Size = UDim2.fromScale(1, 1), ZIndex = 8 })
		local target, card = Ui.card({ Name = "MyCard", Parent = stamps, AnchorPoint = MID, Position = UDim2.new(1, -71, 0, 46), Size = px(118, 72), color = C.star, corner = 12, shadow = 4 })
		Ui.burst(card, 48, MEDAL[3][2], px(34, 36), MID, 2) -- (a medal: the stamp picture is the gift box stamp, ui.result)
		local tally = Ui.comic({ Name = "Tally", Parent = card, AutoLocalize = false, Position = px(58, 10), Size = px(56, 52), Text = "+0", TextSize = 34, ZIndex = 4 }, 4)
		for _, c in coins do
			c.at = result.Position - px(290, 126) + c.at -- from the card's px to the screen's
		end
		Reward.fly(stamps, coins, target.Position, target, 1.6 + 0.4 * #coins, function(i) -- (all of them are on the card by then)
			tally.Text = "+" .. i
		end)
	end

	-- The round is over. r = {score, best, was, stamp, gold = cash for the golden fly, ended = how Nap Raid ended, in words}: was = the best before it, stamp = it won a gift box stamp (server/AfterHours).
	function ui.result(r)
		local holder, face = sheet("Result")
		local scene = Ui.frame({ Name = "Scene", Parent = face, Position = px(16, 24), Size = px(212, 140), BackgroundColor3 = TINT[H.game], ZIndex = 3 }, { Ui.corner(14), Ui.stroke(3) })
		Ui.rays(scene, 136, px(142, 68), 1)
		PICTURE[H.game](scene)
		local count = Ui.comic({ Name = "Count", Parent = scene, AutoLocalize = false, Position = px(94, 14), Size = px(114, 92), Text = tostring(r.score), TextSize = 76, ZIndex = 8 }, 5)
		if not GuiService.ReducedMotionEnabled then
			Ui.run(0.5, Ui.QUAD, Ui.OUT, function(a)
				count.Text = tostring(math.round(r.score * a))
			end)
		end
		local record = r.score > r.was
		local strip = Ui.frame({ Name = "Best", Parent = scene, Position = px(8, 108), Size = px(196, 26), BackgroundColor3 = if record then C.star else C.wax, ZIndex = 9 }, { Ui.corner(8), Ui.stroke(2) })
		Ui.fitLabel(text(strip, { AutoLocalize = false, Position = px(6, 0), Size = px(184, 26), FontFace = F.key, TextSize = 19,
			Text = if record then Ui.translate("NEW BEST!") else Ui.format("AfterBest", "your best: %d", r.best) }))

		local next, fresh = nil, {}
		for i, n in medals do
			local at = px(292 + (i - 1) * 112, 81)
			local slot = Ui.circle(face, 58, C.paper2, at, 0, 3) -- where it goes: stays empty until it is earned
			Ui.stroke(2, C.dim).Parent = slot
			text(slot, { AutoLocalize = false, Size = UDim2.fromScale(1, 1), Text = tostring(n), FontFace = F.comic, TextSize = 26, TextColor3 = C.muted, ZIndex = 4 })
			local name = Ui.fitLabel(text(face, { AnchorPoint = TOP, Position = at + px(0, 34), Size = px(100, 20), Text = MEDAL[i][1], FontFace = F.key, TextSize = 16, TextColor3 = C.muted, ZIndex = 3 }))
			if r.best < n then
				next = next or i
				continue
			end
			local coin = medal(face, i, n, at)
			if r.was < n then -- a new stamp
				table.insert(fresh, { icon = coin, at = at })
				coin.Visible = false
				task.delay(0.4 + 0.4 * #fresh, function() -- blown up like a bubble, and it pops into place
					if coin:IsDescendantOf(gui) then
						name.Visible = false
						Reward.pop(coin, i)
					end
				end)
			else
				name.Visible = false
			end
		end
		-- how far this round was from the next one
		local goalAt = if next then medals[next] else nil
		local meter = Ui.bar(face, px(320, 24), px(244, 140), 3)
		meter.set(0)
		meter.set(if goalAt then r.score / goalAt else 1, not GuiService.ReducedMotionEnabled)
		Ui.fitLabel(text(meter.frame, { Name = "Next", AutoLocalize = false, Position = px(10, 0), Size = px(300, 24), FontFace = F.key, TextSize = 17, ZIndex = 5,
			Text = if goalAt then Ui.format("AfterMore", "%d more for %s", goalAt - r.score, Ui.translate(MEDAL[next][1])) else Ui.translate("ALL THREE MEDALS!") }))

		if #fresh > 0 then
			collect(fresh)
		end
		if r.stamp or r.gold then -- under the card, on no background
			local lines = {}
			if r.gold then
				table.insert(lines, Ui.format("AfterGold", "Golden fly! +%s cash!", Ui.money(r.gold)))
			end
			if r.stamp then
				table.insert(lines, Ui.translate("+1 gift box stamp! 3 stamps open a free gift box."))
			end
			local won = Ui.frame({ Name = "GiftStamp", Parent = holder, Position = px(0, 262), Size = px(580, 38), ZIndex = 6 })
			Art.put({ Parent = won, AnchorPoint = MID, Position = px(24, 19), Size = px(44, 44), Rotation = -8, ZIndex = 6 }, if r.stamp then "stamp" else "coin")
			Ui.fitLabel(Ui.comic({ Parent = won, AutoLocalize = false, Position = px(52, 4), Size = px(528, 30), Text = table.concat(lines, "  "), TextSize = 22, ZIndex = 6 }))
			won.Visible = false
			task.delay(0.4, function()
				if won:IsDescendantOf(gui) then
					Reward.pop(won, 1)
				end
			end)
		end
		if r.ended then
			Ui.fitLabel(Ui.comic({ Name = "Ended", Parent = holder, Position = px(0, if r.stamp then 300 else 262), Size = px(580, 30), Text = r.ended, TextSize = 24, ZIndex = 6 }))
		end
		local again = playKey(face, "Again", if H.state().again then "AGAIN" else "PLAY MINIGAME", "AfterBuy", "PLAY  ·  %s")
		local done = Ui.key({ Name = "Done", Parent = face, Position = px(350, 178), Size = px(214, 64), text = "DONE", textSize = 24, font = F.key, variant = "paper", ZIndex = 4, onClick = H.leave })
		Ui.pop(holder, 0.7)
		focus(holder, again, done)
	end

	-- A round starts: the card makes room.
	function ui.clear()
		if result then
			result:Destroy()
			result, wait, plays = nil, nil, nil
			if stamps then
				stamps:Destroy()
				stamps = nil
			end
			GuiService.SelectedObject = nil
		end
		leave.button.Visible, bar.Parent.Visible = true, true
	end

	-- What the closing card says of the next day: on a card, or during a round in the place of the best score. A card also keeps up with the
	-- play they may have bought meanwhile, and with nothing else to say it tells when the next free one comes.
	function ui.wait(words: string)
		if plays then
			local s = H.state()
			local key = `{s.ready} {s.again} {s.count} {s.paying} {s.buy}`
			if plays.shown ~= key then
				plays.shown = key
				plays.paint(s)
			end
			if words == "" and not s.ready and not s.again then
				words = if s.wait > 1 then Ui.format("AfterWait", "FREE MINIGAME AGAIN IN %d SALON DAYS", s.wait) else Ui.translate("FREE MINIGAME AGAIN NEXT SALON DAY")
			end
		end
		local label = wait or best
		if words ~= "" and label.Text ~= words then
			label.Text = words
		end
	end

	function ui.close()
		gui:Destroy()
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	ui.set(0, H.best, Rules.secs(H.game))
	return ui
end

return HudAfter
