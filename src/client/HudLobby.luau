-- HudLobby: every screen about save slots and other people. Sheets, one at a time over whatever else is up: the save slots, INVITE (Roblox's
-- own invite, the salon's code, the mode, who is here), a friend's code, who else is open on this server, the scores of a Compete round.
-- Beside them, over the running game: who is at our door, where we are knocking, and the bar while watching somebody else's salon.
-- What it shows and the requests are client/Lobby's. Drawn after design/art/UI.md, in units of its 1440x810 desktop study: the same sheet
-- on a phone, smaller (a key of 76 is 44 pt there). Pads: client/PadFocus; D-pad up goes to whoever is at the door.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Codes = require(Shared:WaitForChild("Codes"))
local Config = require(Shared:WaitForChild("Config"))
local Modes = require(Shared:WaitForChild("Modes"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Cover = require(script.Parent:WaitForChild("HudCover")) -- its photos
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local PadLayout = require(script.Parent:WaitForChild("PadLayout"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local LEFT, MID = Enum.TextXAlignment.Left, Vector2.new(0.5, 0.5)
local W, HIGH = 1088, 534
local ARM = 0.7 -- seconds before ACCEPT, DELETE SAVE and the like work: the second tap of a double, or a finger busy with the customer, must not press them
local SHORT = { haircut = "CUT", makeup = "MAKEUP", pimples = "SPOTS", moisturize = "CREAM" } -- column heads of the scores (else the service's own kind)

local HudLobby = {}

local H -- {toast(text), hold(on): the game hears no keys, free(): nothing is being read or shown off, turn(dir): next chair}
local gui, corner, bar, barWords, barNote
local sheet = nil -- the open one: {name, root, board, face, page, side, status, build(page, s), first, onClose, ...its own state}
local busy = false -- a request is under way
local knock = nil -- where we asked to come in: the line about it
local again = nil -- {code, text}: nobody opened, for a while the same line offers another knock
local knockKey, dismissKey -- its keys
local guests = Lobby.guests
local due = nil -- scores waiting for the cover to be read
local photos = {} -- [user id] = the head they made of this round's customer (Cover.snapshot; the reveal shows copies)
local developing = 0 -- photos on their way
local answering = false -- the pad's focus is on the door
local shutAt = 0 -- when the last sheet was closed: that press of B does not go home from a salon we watch as well
local door -- draws the corner

local function pad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local function fit(id: string?, high: number?, wide: number?): number
	local size = gui.AbsoluteSize
	if size.Y >= 500 and (wide or id == "Slots" or id == "Today" or id == "Together" or id == "Code" or id == "Duel") and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
		return math.min((size.X - 16) / (wide or W), math.clamp(size.Y / 1120, 0.7, 1))
	end
	return math.max(0.3, math.min((size.X - 16) / (wide or W), (size.Y - 12) / (high or HIGH), math.max(0.6, size.Y / 810)))
end

local function cornerScale()
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.39 * Phone.scale(gui.AbsoluteSize) else fit()
end

local function words(parent, text: string, x: number, y: number, w: number, h: number, size: number, props)
	local p = props or {}
	p.Parent, p.Text, p.Position, p.Size, p.TextSize = parent, text, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), size
	p.TextXAlignment, p.TextWrapped, p.ZIndex = p.TextXAlignment or LEFT, true, p.ZIndex or 4
	return Ui.text(p)
end
local function name(parent, text: string, x: number, y: number, w: number, size: number) -- a player's name: one line, whatever they are called
	local label = Ui.text({ Parent = parent, AutoLocalize = false, Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, size + 10), TextSize = size, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then Ui.fitLabel(label) else label
end
local function key(parent, id: string, text: string, x: number, y: number, w: number, h: number, onClick, variant: string?, big: boolean?)
	-- Keep the actual hit rectangle at least 44 pt even in a short safe area.
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		local scale = if parent == bar then math.max(0.57, fit()) elseif parent:IsDescendantOf(corner) then cornerScale() else fit(nil, sheet and sheet.high, sheet and sheet.wide)
		local target = math.ceil(44 / scale)
		local dw, dh = math.max(0, target - w), math.max(0, target - h)
		x, y, w, h = x - dw / 2, y - dh / 2, w + dw, h + dh
	end
	return Ui.key({
		Name = id, Parent = parent, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), text = text, variant = variant, onClick = onClick, ZIndex = 5,
		textSize = if big then 36 else 23, font = if big then F.comic else nil, labelStroke = if big then 3 else nil,
	})
end
local function armed(k, variant: string) -- a key made "off", which works after ARM
	task.delay(ARM, k.set, variant)
end
local function box(parent, x: number, y: number, w: number, h: number, color: Color3)
	return Ui.frame({ Parent = parent, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, ZIndex = 4 }, { Ui.corner(8), Ui.stroke(3) })
end

----------------------------------------------------------------------------------------------------
-- Sheets

local function tell(text: any, translated: boolean?)
	if type(text) ~= "string" then
		return
	elseif sheet then
		sheet.status.AutoLocalize = false
		sheet.status.TextColor3 = C.stamp
		sheet.status.Text = if translated then text else Ui.translate(text)
	else
		H.toast(text, nil, translated)
	end
end

-- The sheet greys out under a turning ring while the server is asked; nil takes it away. The close key stays on top.
local function loading(text: string?)
	local s = sheet
	if not s then
		return
	elseif not text then
		if s.veil then
			s.veil:Destroy()
			s.veil, s.why = nil, nil
		end
		return
	end
	if not s.veil then
		s.veil = Ui.new("TextButton", { Name = "Loading", Parent = s.face, Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 20 }, { Ui.corner(8) })
		local ring = Ui.stroke(16, C.glove)
		local tail = Ui.new("UIGradient", { Parent = ring, Transparency = NumberSequence.new(0, 1) })
		Ui.frame({ Parent = s.veil, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -40), Size = UDim2.fromOffset(120, 120), BackgroundTransparency = 1 }, { Ui.corner(UDim.new(0.5, 0)), ring })
		s.why = Ui.text({ Name = "Why", Parent = s.veil, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 50), Size = UDim2.new(1, -80, 0, 50), TextSize = 34, FontFace = F.print, TextColor3 = C.paper }, { Ui.outline(3) })
		TweenService:Create(tail, TweenInfo.new(0.9, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
	end
	s.why.Text, s.status.Text = text, ""
end

local function focus(object: GuiObject?)
	GuiService.SelectedObject = if object and object:IsDescendantOf(game) then object else nil
end

local function drop()
	local s = sheet
	sheet = nil
	for _, c in s.conns do
		c:Disconnect()
	end
	s.root:Destroy()
	return s
end

local function release()
	task.delay(0.15, function() -- the button that closed it is still down: B must not put a tool down as well
		if not sheet and not answering then
			H.hold(false)
		end
	end)
end

local function close()
	if sheet then
		local s = drop()
		shutAt = os.clock()
		release()
		door()
		if s.onClose then
			s.onClose()
		end
	end
end

-- Draws the sheet's page again, keeping the pad's place.
local function fill()
	local s, selected = sheet, GuiService.SelectedObject
	local on = selected and selected:IsDescendantOf(s.board) and selected.Name
	if s.page then
		s.page:Destroy()
	end
	s.first = nil
	s.page = Ui.frame({ Name = "Page", Parent = s.face, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	s.build(s.page, s)
	if (on or pad()) and not answering and not UserInputService:GetFocusedTextBox() then
		local keep = on and s.board:FindFirstChild(on, true)
		focus(if keep and keep.Selectable then keep else s.first or s.close)
	end
end

-- props.wide makes a compact sheet: a smaller head, with the side line under the title.
local function open(id: string, title: string, build, props)
	local turned = sheet ~= nil -- from one page to the next: a smaller spring
	if sheet then
		drop()
	end
	H.hold(true)
	local s: any = props or {}
	s.name, s.build, s.conns = id, build, {}
	local small, w = s.wide ~= nil, s.wide or W
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local slots = touch and id == "Slots"
	sheet = s
	s.root = Ui.new("TextButton", { Name = "Sheet", Parent = gui, Size = UDim2.new(1, 200, 1, 200), Position = UDim2.fromOffset(-100, -100), Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 10 })
	s.root.Activated:Connect(close)
	s.board = Ui.frame({ Name = id, Parent = s.root, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, s.high or HIGH), Active = true, ZIndex = 11 })
	Ui.scaleOf(s.board).Scale = fit(id, s.high, s.wide)
	-- A button under the paper: without it a click on blank paper reaches the shade and shuts the sheet.
	Ui.new("TextButton", { Name = "Paper", Parent = s.board, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 0 })
	local _, face = Ui.card({ Parent = s.board, Size = UDim2.fromScale(1, 1), Rotation = if touch then 0 else -1, corner = 8, shadow = 10, ZIndex = 1 })
	s.face = face
	-- The clipboard's clip: its plate is behind the paper, the part that holds the paper is in front.
	local cx, cy = if small then 0.72 else 0.5, if touch then 18 elseif gui.AbsoluteSize.Y < 500 then 6 else 0
	Ui.frame({ Name = "ClipPlate", Parent = s.board, AnchorPoint = MID, Position = UDim2.new(cx, 0, 0, cy), Size = UDim2.fromOffset(136, 48), Rotation = -4, BackgroundColor3 = C.cuff, ZIndex = 0 }, { Ui.corner(10), Ui.stroke(3) })
	Ui.frame({ Name = "Clip", Parent = s.board, AnchorPoint = MID, Position = UDim2.new(cx, 0, 0, cy - 2), Size = UDim2.fromOffset(76, 30), Rotation = -4, BackgroundColor3 = C.glove, ZIndex = 6 }, { Ui.corner(8), Ui.stroke(3) })
	if small then
		s.heading = words(face, title, 32, 12, w - 130, 46, 38, { FontFace = F.print })
		s.side = words(face, "", 32, 56, w - 130, 28, 19, { FontFace = F.rubber, TextColor3 = C.tealLo })
	else
		s.heading = words(face, title, 40, 22, 640, 70, 50, { FontFace = F.print })
		s.side = words(face, "", 560, 42, 390, 40, 24, { FontFace = F.rubber, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Right })
	end
	local edge = if small then 32 else 40
	Ui.frame({ Parent = face, Position = UDim2.fromOffset(edge, if small then 90 else 100), Size = UDim2.fromOffset(w - 2 * edge - (if slots then 436 elseif touch and small then 86 else 0), if small then 3 else 4), BackgroundColor3 = C.ink, ZIndex = 4 })
	local x = if small then key(face, "Close", "", w - 88, if touch then 20 else 16, 60, 62, close, "paper") else key(face, "Close", "", 972, if slots then 20 else 14, 76, 78, close)
	Ui.glyph(x.face, "cross", if small then 22 else 30, C.ink, nil, 12)
	s.close = x.button
	s.close.ZIndex = 21 -- over the loading veil: a slow server never traps anyone
	s.status = words(face, "", edge, (s.high or HIGH) - (if small then 33 else 40), if slots then 690 else w - 2 * edge, if small then 28 else 32, if small then 21 else 24, { TextColor3 = C.stamp, TextXAlignment = Enum.TextXAlignment.Center })
	if touch then
		Ui.fitLabel(s.status)
		Ui.fitLabel(s.side)
	end
	fill()
	PadFocus.menu(s.board, close, s.first or s.close)
	door()
	Ui.pop(s.board, if turned then 0.94 else 0.8)
	Ui.sfx("whoosh", 0.4, 0.9)
	return s
end

-- Every typing sheet keeps its shape over the phone keyboard: the whole card slides up, only as far as the field needs.
local function keyboard(typed, _, s)
	local shift, up = 0, false
	local function slide(to: number)
		shift = to
		s.board.Position = UDim2.new(0.5, 0, 0.5, -shift)
	end
	local function lift()
		if up and sheet == s then
			-- (a phone that will not say how high its keys are: the lower half)
			local keys = if UserInputService.OnScreenKeyboardVisible then UserInputService.OnScreenKeyboardPosition.Y else gui.AbsoluteSize.Y / 2
			slide(math.max(0, shift + typed.AbsolutePosition.Y + typed.AbsoluteSize.Y + GuiService:GetGuiInset().Y + 8 - keys))
		end
	end
	typed.Focused:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			up = true
			task.delay(0.35, lift) -- the keys are still sliding up
		end
	end)
	typed.FocusLost:Connect(function()
		up = false
		task.delay(0.15, function() -- the tap that ended it is still down: the card must not move from under it
			if not up and sheet == s then
				slide(0)
			end
		end)
	end)
end

-- For a sheet of somebody else's (client/HudBoombox).
HudLobby.sheet = { keyboard = keyboard, open = open, close = close, fill = fill, tell = tell, words = words, key = key, box = box, current = function()
	return sheet
end }

-- Slots 9 to 12 are the co-op tab's: the player reads 01 to 04 there.
local function shown(n: number): number
	return if n > 8 then n - 8 else n
end

-- One request at a time; the open sheet says so.
local function ask(kind: string, arg: any?, done: (any, any, any) -> ())
	if busy then
		return
	end
	busy = true
	local verb = if kind == "delete" then "Deleting" elseif kind ~= "slot" then nil elseif sheet and sheet.list and sheet.list[arg] then "Opening" else "Starting"
	if kind ~= "mode" and kind ~= "modeNow" then -- (co-op / compete / shared answers at once: a veil only flashed)
		loading(if verb then verb .. " save 0" .. shown(arg) .. "..." else "One moment...")
	end
	task.spawn(function()
		local a, b, c = Lobby.ask(kind, arg)
		busy = false
		loading(nil)
		done(a, b, c)
	end)
end

----------------------------------------------------------------------------------------------------
-- Save slots

local function highlight(button, draw)
	button.MouseEnter:Connect(function() draw(true) end)
	button.MouseLeave:Connect(function() draw(false) end)
	button.SelectionGained:Connect(function() draw(true) end)
	button.SelectionLost:Connect(function() draw(false) end)
end

local function pick(s, n)
	if busy or sheet ~= s then
		return
	end
	local function finish(ok, why)
		if sheet ~= s then
			return
		elseif not ok then
			tell(why)
			return
		end
		close()
		if s.onPick then
			Lobby.hint("picked")
			s.onPick()
		end
	end
	if n == s.at then
		finish(true)
	else
		ask("slot", n, finish)
	end
end

local TAGS = { C.note, C.glass, C.pink, C.gloveHi }

-- Asked before a save is thrown away: the safe key is the one a pad starts on.
local function confirmPage(page, s)
	local n = s.confirm
	local line = s.list[n]
	words(page, Ui.format(if n > 8 then "DeleteCoop" else "Delete", if n > 8 then "DELETE CO-OP SAVE 0%d?" else "DELETE SAVE 0%d?", shown(n)), 40, 170, W - 80, 80, 56, { AutoLocalize = false, FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
	words(page, Ui.format("SaveSummary", "%s, day %d, %s", Ui.translate(Config.SHOP_TIERS[math.clamp(line.tier, 1, #Config.SHOP_TIERS)].name), math.max(line.day, 1), Ui.money(line.cash)), 40, 264, W - 80, 44, 32, { AutoLocalize = false, TextXAlignment = Enum.TextXAlignment.Center })
	words(page, if n == s.at and Lobby.many() then "Everything in it goes, and you leave the salon you share. This can't be undone."
		else "Its cash, tools, regulars and decorations go with it. This can't be undone.", 194, 320, 700, 90, 28, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
	s.first = key(page, "Keep", "KEEP IT", 214, 450, 310, 96, function()
		s.confirm = nil
		fill()
	end, "paper").button
	armed(key(page, "Destroy", "DELETE SAVE", 564, 450, 310, 96, function()
		ask("delete", n, function(ok, why)
			if sheet ~= s then
				return
			elseif not ok then
				tell(why)
				return
			end
			s.confirm = nil
			s.list[n] = false
			fill()
			tell(Ui.format("SaveEmpty", "Save 0%d is empty now.", shown(n)), true)
			s.status.TextColor3 = C.ink -- good news, not one of the red errors
			if n == s.at and s.onlyCurrent then
				s.again() -- without the pass they are in slot 1 now
			end
		end)
	end, "off"), "stamp")
end

-- Asked before an empty slot becomes a salon, so a slip of the finger makes nothing.
local function freshPage(page, s)
	local n = s.fresh
	words(page, Ui.format(if n > 8 then "CreateCoop" else "Create", if n > 8 then "NEW SALON IN CO-OP SAVE 0%d?" else "NEW SALON IN SAVE 0%d?", shown(n)), 40, 190, W - 80, 80, 56, { AutoLocalize = false, FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
	words(page, if Lobby.many() then "It starts from day 1, and takes you out of the salon you share." else "It starts from day 1. Your other saves stay as they are.", 194, 300, 700, 90, 28, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
	s.first = key(page, "Back", "GO BACK", 214, 450, 310, 96, function()
		s.fresh = nil
		fill()
	end, "paper").button
	armed(key(page, "Fresh", "START IT", 564, 450, 310, 96, function()
		pick(s, n)
	end, "off"), "glove")
end

local function slotsPage(page, s)
	if not s.list then
		return -- still being fetched, under the loading ring
	elseif s.confirm then
		return confirmPage(page, s)
	elseif s.fresh then
		return freshPage(page, s)
	end
	local coop = s.from > 8
	for i, name in { "SOLO", "CO-OP" } do
		local on = coop == (i == 2)
		local k = key(page, "Tab" .. i, name, 464 + i * 160, 20, 152, 78, function()
			if not on then
				s.from = if i == 2 then 9 else 1
				tell("")
				fill()
			end
		end, if on then "glove" else "paper")
		k.label.TextSize = 28
		if on then
			k.label.Position, k.label.Size = UDim2.fromOffset(34, 0), UDim2.new(1, -40, 1, 0)
			Ui.glyph(k.face, "tick", 24, C.ink, UDim2.new(0, 22, 0.5, 0), 10)
		end
	end
	local price = not PassKeys.has("moreSlots") and PassKeys.price("moreSlots", function()
		if sheet == s then
			fill()
		end
	end) or nil
	-- Take the extra touch height from the picture so DELETE stays below OPEN and inside the card.
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local lift = if touch then math.max(0, math.ceil(44 / fit(nil, s.high, s.wide)) - 52) else 0
	if price and s.from == 5 then
		PassKeys.offered("moreSlots")
	end
	for i = 1, 4 do
		local n = s.from + i - 1
		local line = s.list[n]
		local playing = n == s.at
		local x = 40 + (i - 1) * 256
		if line == nil or (s.onlyCurrent and n > 4 and not coop and not playing) then -- the pass's slots, greyed until it is theirs
			local k = key(page, "Slot" .. n, "", x, 126, 240, 430, function()
				if price then
					PassKeys.buy("moreSlots")
				else
					tell("Extra saves aren't on sale yet.")
				end
			end, "paper")
			k.face.BackgroundColor3 = C.paper2 -- greyed, but still a key: it offers the pass
			local tag = box(k.face, 12, 12, 216, 200, C.steel)
			words(tag, "0" .. n, 0, 6, 216, 70, 52, { FontFace = F.print, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
			words(tag, "LOCKED", 0, 92, 216, 60, 38, { FontFace = F.rubber, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
			words(k.face, "More Save Slots", 6, 222, 228, 50, 29, { FontFace = F.print, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
			words(k.face, if price then "4 more for " .. price else "Not on sale yet", 6, 266, 228, 40, 24, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
			continue
		end
		-- A tap beside DELETE must not activate OPEN underneath it.
		local separate = touch and line and not (Lobby.shared and Lobby.shared.testSlot)
		local k = key(page, "Slot" .. n, "", x, 126, 240, if separate then 358 - lift else 430, function()
			if line or playing then
				pick(s, n)
			elseif not busy and sheet == s then
				s.fresh = n
				fill()
			end
		end, "paper")
		local tag = box(k.face, 12, 12, 216, 200 - lift, TAGS[i])
		words(tag, "0" .. shown(n), 0, 4, 216, 64, 50, { FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
		if line then
			Art.put({ Parent = tag, Position = UDim2.fromOffset(46 + lift / 2, 70), Size = UDim2.fromOffset(124 - lift, 124 - lift), ZIndex = 5 }, "clock")
		else
			Ui.glyph(tag, "cross", math.min(80, 124 - lift), C.ink, UDim2.fromOffset(108, 132 - lift / 2)).Rotation = 45
		end
		local title = if line then Config.SHOP_TIERS[math.clamp(line.tier, 1, #Config.SHOP_TIERS)].name else "New salon"
		words(k.face, title, 6, 220 - lift, 228, 46, 31, { AutoLocalize = title ~= "Floppy Grand Spa", FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
		local summary = words(k.face, if line then Ui.format("Slot", "Day %d · %s", math.max(line.day, 1), Ui.money(line.cash)) else "", 6, 262 - lift, 228, 34, 24, { AutoLocalize = not line, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
		if lift > 0 then
			Ui.fitLabel(summary)
		end
		local action = box(k.face, 12, (if separate then 296 else 304) - lift, 216, 50, if playing and line then C.glove elseif line then C.teal else C.white)
		words(action, if playing and line then (if s.onPick then "RESUME" else "CURRENT") elseif line then "OPEN" else "START", 0, 0, 190, 50, 23, { FontFace = F.rubber, TextXAlignment = Enum.TextXAlignment.Center })
		Ui.glyph(action, "right", 25, C.ink, UDim2.fromOffset(187, 25))
		highlight(k.button, function(over)
			Ui.tw(k.face, 0.12, { BackgroundColor3 = if over then C.steel else C.paper })
			Ui.tw(tag, 0.12, { BackgroundColor3 = if over then C.steel else TAGS[i] })
		end)
		if line and not (Lobby.shared and Lobby.shared.testSlot) then
			local bin = key(page, "Delete" .. n, "", x + 80, 492 - lift, 80, 52 + lift, function()
				if not busy and sheet == s then
					s.confirm = n
					fill()
				end
			end, "stamp")
			bin.button.ZIndex = 6 -- over the card, which is a key too
			for _, part in { { -16, 10, 4 }, { -12, 26, 4 }, { 3, 20, 22 } } do -- a bin: handle, lid, can
				Ui.frame({ Parent = bin.face, AnchorPoint = MID, Position = UDim2.new(0.5, 0, 0.5, part[1]), Size = UDim2.fromOffset(part[2], part[3]), BackgroundColor3 = C.paper, ZIndex = 12 }, { Ui.corner(2), Ui.stroke(2) })
			end
		end
		if playing and s.onPick then s.first = k.button end
	end
	words(page, if Lobby.many() then "Opening another save takes you out of the salon you share." elseif Lobby.shared and Lobby.shared.testSlot then "TEST ONLY • UNSAVED" else "", 40, 580, 650, 70, 25, { TextColor3 = C.muted })
	if coop then
		return
	end
	for _, turn in { { "Prev", "<", 815, 1 }, { "Next", ">", 950, 5 } } do
		local name, label, x, from = turn[1], turn[2], turn[3], turn[4]
		key(page, name, label, x, 582, 86, 76, function()
			s.from = from
			fill()
		end, if s.from == from then "off" else nil, true)
	end
end

function HudLobby.slots(onPick: (() -> ())?)
	local s
	local function fetch()
		if sheet ~= s or s.loading then return end
		s.loading = true
		tell("")
		if sheet == s and not s.list then
			loading("Finding your saves...")
		end
		local found, why = Lobby.ask("slots")
		s.loading = false
		if sheet == s then
			loading(nil)
			if found then
				local initial = not s.list
				s.at, s.list, s.onlyCurrent = found.at, found.list, found.onlyCurrent
				for i, line in found.coop or {} do
					s.list[8 + i] = line
				end
				if initial then
					s.from = if found.at > 8 then 9 elseif found.at > 4 then 5 else 1
				end
				fill()
				if initial and s.first and pad() and not answering then focus(s.first) end
			elseif not s.list then
				s.page:ClearAllChildren()
				key(s.page, "Retry", "TRY AGAIN", 318, 180, 452, 94, fetch, "paper")
				if onPick then
					key(s.page, "Continue", "PLAY CURRENT SAVE", 318, 300, 452, 94, function()
						pick(s, s.at)
					end)
				end
			end
			tell(why)
		end
	end
	s = open("Slots", "CHOOSE A SAVE", slotsPage, { from = 1, onPick = onPick, high = 696 })
	s.again = fetch
	s.heading.Size = UDim2.fromOffset(570, 70) -- clear of the tabs in any language
	Ui.fitLabel(s.heading)
	table.insert(s.conns, PassKeys.changed("moreSlots", fetch)) -- bought just now
	task.spawn(fetch)
end

----------------------------------------------------------------------------------------------------
-- Together: Roblox's invite, the salon's code, the mode, who is here

local inviting = false
function HudLobby.friends()
	if inviting then
		return
	end
	inviting = true
	task.spawn(function()
		tell(Lobby.friends())
		inviting = false
	end)
end

local function getCode(s, fresh: boolean)
	task.spawn(function()
		local code, why = Lobby.ask("code", fresh)
		if sheet == s then
			if code then
				s.code = code
				fill()
			end
			tell(why)
		end
	end)
end

local function leave()
	ask("leave", nil, function(ok, why)
		if ok then
			close()
		else
			tell(why)
		end
	end)
end

local function cancelKnock()
	if again and not knock then
		ask("join", again.code, function(_, text, how)
			if how ~= "asked" then
				tell(text)
			end
		end)
		return
	end
	knock = nil
	task.spawn(Lobby.ask, "cancel")
	HudLobby.refresh()
end

local codePage, salonsPage
local function enterCode()
	open("Code", "JOIN A SALON", codePage)
end

-- Mode keys use the same drawings as the HUD, plus a little two-handled cup.
local function modeIcon(k, m)
	if m.id == "compete" then
		local cup = Ui.frame({ Parent = k.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(72, 56), ZIndex = 9 })
		Ui.frame({ Parent = cup, Position = UDim2.fromOffset(2, 6), Size = UDim2.fromOffset(68, 22), ZIndex = 3 }, { Ui.corner(10), Ui.stroke(5) })
		box(cup, 31, 28, 10, 22, C.star)
		box(cup, 15, 0, 42, 37, C.star)
		box(cup, 16, 48, 40, 8, C.star)
		words(cup, "1", 15, 0, 42, 34, 28, { FontFace = F.key, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
	else
		Art.put({ Parent = k.face, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(78, 68), ZIndex = 9 }, "friends", function()
			k.label.Text, k.label.TextSize = string.upper(m.name), 20
		end)
	end
end

local function togetherPage(page, s)
	local crew, now = Lobby.crew(), Modes.BY_ID[Lobby.mode()]
	local host, hosting = crew[1], Lobby.hosting()
	s.side.Text = (if hosting then "HOST  " else "GUEST  ") .. #crew .. "/" .. now.max
	-- a glove for each place in the salon, greyed while it is free
	local small = s.wide ~= nil
	if not small then -- the words keep to their end of the line, clear of the gloves
		s.side.Position, s.side.Size = UDim2.fromOffset(715, 42), UDim2.fromOffset(235, 40)
	end
	for i = 1, now.max do
		local taken, size = i <= #crew, if small then 28 else 40
		Art.put({ Name = "Place" .. i, Parent = page, Position = UDim2.fromOffset((if small then 140 else 700 - now.max * 40) + (i - 1) * size, if small then 56 else 42), Size = UDim2.fromOffset(size, size),
			ImageColor3 = if taken then Color3.new(1, 1, 1) else Color3.fromRGB(110, 110, 110), ImageTransparency = if taken then 0 else 0.65, ZIndex = 5 }, "hands")
	end
	-- asked in the middle of a customer: start over now, or with the next one (which is already arranged)
	local want = s.switch
	if want and hosting and want.id ~= now.id then
		words(page, "YOU'RE WORKING ON A CUSTOMER", 40, 160, W - 80, 80, 48, { FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
		words(page, "Restart now to switch to " .. want.name .. " (you're paid for the work so far), or switch on the next customer?", 194, 270, 700, 110, 28, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
		s.first = key(page, "Next", "NEXT CUSTOMER", 214, 420, 310, 96, function()
			s.switch = nil
			fill()
		end, "paper").button
		key(page, "Now", "RESTART NOW", 564, 420, 310, 96, function()
			ask("modeNow", want.id, function(ok, text)
				if sheet == s then
					s.switch = nil
					fill()
					if not ok then
						tell(text)
					end
				end
			end)
		end, "stamp")
		return
	end
	-- the host asked to go: whoever is here stays behind (server/Lobby: the next in line takes over)
	if s.leaving and hosting and #crew > 1 then
		words(page, "END CO-OP?", 40, 160, W - 80, 80, 48, { FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
		words(page, "You go back to your own salon. The others stay here, and one of them becomes the host.", 194, 270, 700, 110, 28, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
		s.first = key(page, "Stay", "GO BACK", 214, 420, 310, 96, function()
			s.leaving = nil
			fill()
		end, "paper").button
		armed(key(page, "Stop", "LEAVE", 564, 420, 310, 96, leave, "off"), "stamp")
		return
	end
	local out = s.kick and Lobby.member(s.kick)
	if out and hosting then
		words(page, Ui.format("Kick", "KICK %s?", out.name), 40, 160, W - 80, 80, 48, { AutoLocalize = false, FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center })
		words(page, "They go to their own salon and keep what they earned. You get a new code: without it they can't come back.", 194, 270, 700, 110, 28, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
		s.first = key(page, "Stay", "GO BACK", 214, 420, 310, 96, function()
			s.kick = nil
			fill()
		end, "paper").button
		armed(key(page, "Kick", "KICK", 564, 420, 310, 96, function()
			ask("kick", out.id, function(ok, text)
				if sheet == s then
					s.kick = nil
					if ok then
						s.code = nil
						getCode(s, false)
					end
					fill()
				end
				tell(text)
			end)
		end, "off"), "stamp")
		return
	end
	s.kick = nil -- (they left by themselves)
	-- left: getting people in
	if hosting then
		local friends = key(page, "Friends", "ROBLOX FRIENDS", 40, 116, 452, 88, HudLobby.friends)
		s.first = friends.button
		friends.label.Position, friends.label.Size = UDim2.fromOffset(86, 0), UDim2.new(1, -96, 1, 0)
		local envelope = box(friends.face, 26, 19, 66, 44, C.wax)
		envelope.Rotation = -8
		for _, sign in { -1, 1 } do
			Ui.frame({ Parent = envelope, AnchorPoint = MID, Position = UDim2.fromOffset(33 + sign * 16, 13), Size = UDim2.fromOffset(39, 4), Rotation = -sign * 33, BackgroundColor3 = C.ink })
		end
		words(page, "YOUR CODE", 40, 209, 452, 34, 25, { FontFace = F.print, TextColor3 = C.tealLo })
		local note = box(page, 40, 245, 452, 96, C.note)
		-- a box, so that it can be copied
		Ui.new("TextBox", { AutoLocalize = false, Name = "SalonCode", Parent = note, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = if s.code then Codes.show(s.code.text) else "...", TextEditable = false, ClearTextOnFocus = false, Selectable = false, FontFace = F.till, TextSize = 58, TextColor3 = C.ink, ZIndex = 5 })
		key(page, "Fresh", "NEW CODE", 40, 352, 218, 78, function()
			getCode(s, true)
		end, "paper")
	elseif host then
		local note = box(page, 40, 116, 452, 220, C.note)
		name(note, Ui.format("Salon", "%s's salon", host.name), 24, 18, 404, 36)
		words(note, if now.id == "compete" then "Only they can let people in and change how you work together. What you earn here goes into your own save." else "The money, supplies and day here are theirs, shared with you. Only they spend, let people in or change how you work together.", 24, 76, 404, 130, if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 21 else 25)
	end
	key(page, "Code", if knock then "CANCEL REQUEST" else "ENTER CODE", if hosting then 274 else 40, 352, if hosting then 218 else 452, 78, if knock then cancelKnock else enterCode, if knock then "stamp" else "paper")
	Ui.frame({ Parent = page, Position = UDim2.fromOffset(507, 120), Size = UDim2.fromOffset(3, 310), BackgroundColor3 = C.paper2, ZIndex = 4 })
	-- right: how you work, and with whom
	local hint = words(page, "", 526, 202, 522, if hosting and #crew > 1 then 36 else 64, 24) -- (the KICK keys are taller on a small phone)
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then Ui.fitLabel(hint) end
	local function describe(m)
		hint.AutoLocalize = false
		hint.Text = Ui.translate(m.about)
	end
	describe(now)
	for i, m in Modes.LIST do
		local k
		k = key(page, "Mode_" .. m.id, "", 526 + (i - 1) * 178, 116, 166, 78, function()
			if hosting and m ~= now then
				ask("mode", m.id, function(ok, text, hurry)
					if not ok then
						k.shake()
					elseif hurry and sheet == s then
						s.switch = m
						fill()
						return
					end
					tell(text)
				end)
			end
		end, if m == now then "glove" elseif hosting then "paper" else "off")
		modeIcon(k, m)
		if m == now then
			Ui.glyph(k.face, "tick", 24, C.ink, UDim2.fromOffset(142, 36), 10)
		end
		highlight(k.button, function(over) describe(if over then m else now) end)
	end
	if hosting and #crew > 1 then -- each guest is a key: who they are, and KICK
		local wide = (522 - (#crew - 2) * 10) / (#crew - 1)
		for i = 2, #crew do
			local p = crew[i]
			local k = key(page, "Kick" .. p.id, "KICK", 526 + (i - 2) * (wide + 10), 256, wide, 70, function()
				s.kick = p.id
				fill()
			end, "paper")
			k.label.Position, k.label.Size, k.label.TextSize, k.label.TextColor3 = UDim2.fromScale(0, 0.52), UDim2.fromScale(1, 0.42), 21, C.stamp
			local who = name(k.face, p.name, 0, 0, wide, 23)
			who.Position, who.Size, who.TextXAlignment, who.ZIndex = UDim2.new(0, 8, 0.06, 0), UDim2.new(1, -16, 0.46, 0), Enum.TextXAlignment.Center, 9
		end
	else
		local here = box(page, 526, 272, 522, 66, C.white)
		local roster = Ui.text({ Parent = here, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 1, 0), AutoLocalize = false, Text = HudLobby.names(true), TextSize = 25, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			Ui.fitLabel(roster)
		end
	end
	key(page, "Visit", "SPECTATE", 526, 352, if #crew > 1 then 254 else 522, 78, function()
		HudLobby.salons()
	end, "paper")
	if #crew > 1 then
		key(page, "Leave", if hosting then "END CO-OP" else "MY OWN SALON", 794, 352, 254, 78, if hosting then function()
			s.leaving = true
			fill()
		end else leave, "paper")
	end
end

-- Who works here: "You, Pip and 2 more". all = every name.
function HudLobby.names(all: boolean?): string
	local list = {}
	for _, p in Lobby.crew() do
		table.insert(list, if p.id == Players.LocalPlayer.UserId then Ui.translate("You") else p.name)
	end
	return if all or #list < 3 then table.concat(list, ", ") else Ui.format("MoreNames", "%s, %s and %d more", list[1], list[2], #list - 2)
end

function HudLobby.together()
	local s = open("Together", if Lobby.hosting() then "INVITE FRIENDS" else "WORK TOGETHER", togetherPage)
	if Lobby.hosting() then
		Lobby.hint("together")
		getCode(s, false)
	end
end

function codePage(page, s)
	s.side.Text = "GUEST"
	words(page, "Friend's code", 40, 116, 452, 40, 28)
	local typed = Ui.new("TextBox", { AutoLocalize = false, Name = "Typed", Parent = page, Position = UDim2.fromOffset(42, 166), Size = UDim2.fromOffset(448, 112), BackgroundColor3 = C.white, BorderSizePixel = 0, Text = "", PlaceholderText = "CDF 346", PlaceholderColor3 = C.steel, ClearTextOnFocus = false, FontFace = F.till, TextSize = 58, TextColor3 = C.ink, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(4, C.gloveLo) })
	typed.Selectable = true
	local function submit()
		ask("join", typed.Text, function(ok, text, how)
			if ok and sheet == s then
				close()
			end
			if how == "later" then -- still on the title: straight in, and the knock follows
				H.punchIn()
			elseif how ~= "asked" then -- the wait and its answer both come over Shop
				tell(text)
			end
		end)
	end
	local before = ""
	typed:GetPropertyChangedSignal("Text"):Connect(function()
		if typed.Text ~= before then -- (else it is our own rewrite)
			before = Codes.typed(typed.Text, before)
			if before ~= typed.Text then
				typed.Text = before
				typed.CursorPosition = #before + 1
			end
		end
	end)
	keyboard(typed, page, s)
	typed.FocusLost:Connect(function(enter)
		if enter and typed.Text ~= "" then
			submit()
		end
	end)
	typed.ReturnPressedFromOnScreenKeyboard:Connect(submit) -- (`ask` takes one at a time: both events are one request)
	key(page, "Request", "JOIN", 40, 346, 452, 88, submit, nil, true)
	local note = box(page, 540, 120, 508, 314, C.note)
	words(note, "Money goes to your friend. Your salons are safe.", 26, 26, 456, 262, 34)
	s.first = typed
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		task.defer(typed.CaptureFocus, typed)
	end
end

----------------------------------------------------------------------------------------------------
-- Looking in on somebody else

local ROW, SHOWN = 106, 4 -- a salon's row with its gap; more rows than this scroll

function salonsPage(page, s)
	s.side.Text = "ON THIS SERVER"
	if not s.list then
		return
	end
	-- with keys and a mouse it is as high as its salons; on a phone it is the full sheet
	local wide, rows = s.wide or W, math.clamp(#s.list, 1, SHOWN)
	if s.wide then
		s.high = 142 + rows * ROW
		s.board.Size = UDim2.fromOffset(wide, s.high)
		Ui.scaleOf(s.board).Scale = fit(s.name, s.high, wide)
		s.status.Position = UDim2.fromOffset(32, s.high - 33)
	end
	if #s.list == 0 then
		words(page, "Nobody else is at work on this server right now.", 32, 110, wide - 64, 90, 26, { TextXAlignment = Enum.TextXAlignment.Center })
		return
	end
	local list = Ui.new("ScrollingFrame", { Name = "List", Parent = page, Position = UDim2.fromOffset(34, if s.wide then 100 else 112), Size = UDim2.fromOffset(wide - 62, if s.wide then rows * ROW + 2 else 380), BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 10, ScrollBarImageColor3 = C.ink, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false, ZIndex = 4 }, { Ui.list(10), Ui.pad(6, 6, 16, 6) })
	for i, salon in s.list do
		local row = box(list, 0, 0, wide - 96, 96, C.white)
		row.LayoutOrder = i
		-- the host's face (Studio's test players have ids below 0: Roblox's own stands in)
		Ui.new("ImageLabel", { Name = "Host", Parent = row, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(72, 72), BackgroundColor3 = C.paper2, Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.max(1, salon.uid)), ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
		-- a salon with company is yellow, with every face in it
		local mates = math.min(#(salon.mates or {}), 3)
		for n = 1, mates do
			Ui.new("ImageLabel", { Name = "Mate", Parent = row, Position = UDim2.fromOffset(52 + 30 * n, 46), Size = UDim2.fromOffset(42, 42), BackgroundColor3 = C.paper2, Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.max(1, salon.mates[n])), ZIndex = 5 + n }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
		end
		local x = 96 + 30 * mates
		local day, tier = salon.day, Ui.translate(Config.SHOP_TIERS[salon.tier].name)
		if salon.people > 1 then
			row.BackgroundColor3 = C.note
		end
		name(row, Ui.format("Salon", "%s's salon", salon.host), x, 8, wide - 252 - x, 30)
		words(row, if salon.people > 1
			then Ui.format("SalonCrew", "Day %d · %s · %s · %d playing together", day, tier, Ui.translate(Modes.BY_ID[salon.mode].name), salon.people)
			else Ui.format("SalonSolo", "Day %d · %s · Solo", day, tier), x, 48, wide - 252 - x, 44, 22, { AutoLocalize = false, TextColor3 = if salon.people > 1 then C.ink else C.muted })
		local k = key(row, "Watch" .. salon.id, "WATCH", wide - 244, 10, 136, 76, function()
			ask("watch", salon.id, function(ok, text)
				if ok and sheet == s then
					close()
				else
					tell(text)
				end
			end)
		end)
		s.first = s.first or k.button
	end
end

function HudLobby.salons()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local s = open("Salons", "SPECTATE SALONS", salonsPage, if touch then nil else { wide = 800, high = 142 + ROW })
	task.spawn(function()
		local list, why = Lobby.ask("salons")
		if sheet == s then
			s.list = list
			fill()
			tell(why)
		end
	end)
end

local function goHome()
	ask("watch", nil, function(_, text)
		tell(text)
	end)
end

local function buildBar()
	bar = Ui.frame({ Name = "Watching", Parent = gui, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(880, 96), BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, Active = true, Visible = false, ZIndex = 2 }, { Ui.corner(18) })
	for _, side in { { "left", 12, -1 }, { "right", 588, 1 } } do
		local k = key(bar, side[1], "", side[2], 8, 78, 80, function()
			H.turn(side[3])
		end, "paper")
		Ui.glyph(k.face, side[1], 30, C.ink, nil, 12)
	end
	barWords = Ui.text({ AutoLocalize = false, Parent = bar, Position = UDim2.fromOffset(100, 0), Size = UDim2.fromOffset(478, 96), Text = "", TextColor3 = C.paper, TextSize = 27, TextWrapped = true, ZIndex = 4 })
	Ui.fitLabel(barWords)
	barNote = Ui.frame({ Name = "InShop", Parent = bar, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(0, -10), Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, Visible = false, ZIndex = 2 }, { Ui.corner(14) })
	Ui.fitLabel(Ui.text({ Name = "Words", AutoLocalize = false, Parent = barNote, Position = UDim2.fromOffset(16, 4), Size = UDim2.new(1, -32, 1, -8), Text = "", TextColor3 = C.paper, TextSize = 27, ZIndex = 4 }))
	key(bar, "Home", "BACK TO MINE", 680, 8, 188, 80, goHome).label.TextSize = 21
end

----------------------------------------------------------------------------------------------------
-- Compete: the heads side by side, then the scores

local function dropPhotos()
	for id, model in photos do
		model:Destroy()
		photos[id] = nil
	end
end

-- Somebody's customer in Compete is done: a photo of the head, for the reveal, before it walks out (Shift: 6 s). Late enough for the
-- own one to have had its big moment.
-- shortcut: a device that only draws the chair it looks at has no photo of the others (paper head, their score); build them from the saved state if phones turn out to do that a lot.
function HudLobby.keep(chair: number, view)
	local salon, id = Lobby.id, nil
	for _, p in Lobby.crew() do
		id = if p.seat == chair then p.id else id
	end
	if Lobby.mode() ~= "compete" or not id then
		return
	elseif photos[id] then
		photos[id]:Destroy() -- from the round before
		photos[id] = nil
	end
	if not view then
		return
	end
	developing += 1
	task.delay(3.5, function()
		local ok, model = pcall(function()
			if view.dead or Lobby.id ~= salon then
				return nil
			end
			view:tidy()
			return Cover.snapshot(view.model)
		end)
		developing -= 1
		if ok and model and Lobby.id == salon then
			photos[id] = model
		elseif model then
			if ok then
				model:Destroy()
			else
				warn("[HudLobby] photo failed:", model)
			end
		end
	end)
end

local function verdict(d): string
	for _, r in d.rows do
		if r.id == d.winner then
			return if r.id == Players.LocalPlayer.UserId then Ui.translate("YOU WIN!") else Ui.format("Winner", "%s WINS!", r.name)
		end
	end
	return Ui.translate("IT'S A DRAW!")
end

local function revealPage(page, s)
	local d, me = s.duel, Players.LocalPlayer.UserId
	local rows, cards, marks = table.clone(d.rows), {}, {}
	table.sort(rows, function(a, b) -- (they come best first: that would give it away)
		return a.id < b.id
	end)
	s.side.Text = "COMPETE"
	local four = #rows > 3
	local wide, gap = if #rows < 3 then 420 elseif four then 236 else 320, 22
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if touch then Ui.fitLabel(s.heading) end
	for i, r in rows do
		local card = box(page, (W - #rows * (wide + gap) + gap) / 2 + (i - 1) * (wide + gap), if touch then 109 else 116, wide, 296, C.white)
		card.Name = "Head" .. i
		local frame = Ui.frame({ Parent = card, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(wide - 16, 232), BackgroundColor3 = C.teal, ZIndex = 4 })
		Cover.photo(frame, photos[r.id] and photos[r.id]:Clone(), 5)
		name(card, if r.id == me then Ui.translate("You") else r.name, 16, 248, wide - (if four then 124 else 160), 30)
		cards[i], marks[i] = card, words(card, "", wide - (if four then 106 else 146), 240, if four then 96 else 132, 54, if r.out then 22 elseif four then 34 else 42, { FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Right })
	end
	local function announce()
		s.told = true
		s.heading.AutoLocalize = false
		s.heading.Text = verdict(d)
		s.heading.TextSize = if #s.heading.Text > 18 then 32 else 50
		for i, r in rows do
			marks[i].Text = r.out or math.round(r.total) .. "%"
			if r.id == d.winner then
				cards[i].BackgroundColor3 = C.note
				local tag = Ui.dymo(cards[i], "winner", 46, 28, C.cuff)
				tag.Name, tag.AnchorPoint, tag.Position, tag.Rotation, tag.ZIndex = "Winner", MID, UDim2.new(0.5, 0, 0, 214), -4, 8
				local scale = Ui.scaleOf(tag)
				scale.Scale = 2.2
				Ui.tw(scale, 0.18, { Scale = 1 }, Ui.QUAD, Ui.IN)
			end
		end
	end
	if s.told or GuiService.ReducedMotionEnabled then
		announce()
	else -- all of them climb together, and whoever stops first has lost
		Ui.run(2, Enum.EasingStyle.Linear, Ui.OUT, function(a)
			for i, r in rows do
				marks[i].Text = if r.out then "" else math.round(math.min(r.total, a * 100)) .. "%"
			end
		end)
		task.delay(2.2, function()
			if page.Parent and not s.told then
				announce()
				Ui.sfx("drop", 0.6)
				Ui.sfx(if d.winner == me then "jingle_five_star" else "ding", 0.7)
			end
		end)
	end
	key(page, "Scores", "SCORES", if Lobby.watch then 40 else 284, 424, 220, 68, function()
		s.scores = true
		s.heading.Text, s.heading.TextSize = "THE SCORES", 50
		fill()
	end, "paper")
	if Lobby.watch then
		s.first = key(page, "Next", "OK", 284, 424, 764, 68, close, nil, true).button
	else
		key(page, "Leave", "LEAVE", 40, 424, 220, 68, leave, "paper")
		s.first = key(page, "Next", "NEXT CUSTOMER", 528, 424, 520, 68, close, nil, true).button
	end
end

local function duelPage(page, s)
	if not s.scores then
		return revealPage(page, s)
	end
	local d, me = s.duel, Players.LocalPlayer.UserId
	local winner = verdict(d)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local banner = Ui.comic({ Parent = page, Position = UDim2.fromOffset(40, 110), Size = UDim2.fromOffset(W - 80, 72), AutoLocalize = false, Text = winner, TextSize = 58, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, 5)
	if touch then Ui.fitLabel(banner) end
	local steps = {}
	for _, r in d.rows do
		steps = if #r.steps > #steps then r.steps else steps
	end
	local from = 360
	local wide = (W - 40 - 260 - from) / math.max(#steps, 1)
	local function cell(parent, text: string, x: number, w: number, h: number, size: number, props)
		props = props or {}
		props.TextXAlignment, props.TextTruncate = Enum.TextXAlignment.Center, Enum.TextTruncate.AtEnd
		local l = words(parent, text, x, 0, w, h, size, props)
		l.TextWrapped = false
		if touch then Ui.fitLabel(l) end
	end
	local head = Ui.frame({ Parent = page, Position = UDim2.fromOffset(40, 184), Size = UDim2.fromOffset(W - 80, 34), ZIndex = 4 })
	local quiet = function()
		return { FontFace = F.print, TextColor3 = C.muted }
	end
	for i, step in steps do
		cell(head, SHORT[step.kind] or string.upper(step.kind), from - 40 + (i - 1) * wide, wide, 34, 24, quiet())
	end
	cell(head, "TIME", W - 340, 120, 34, 24, quiet())
	cell(head, "TOTAL", W - 210, 120, 34, 24, quiet())
	local high, pitch = 60, if touch then 61 else 66
	if #d.rows > 3 then -- all four end above the keys, which are taller on a phone
		high, pitch = 45, 47
	end
	for i, r in d.rows do
		local row = Ui.frame({ Name = "Score" .. i, Parent = page, Position = UDim2.fromOffset(40, 222 + (i - 1) * pitch), Size = UDim2.fromOffset(W - 80, high), BackgroundColor3 = if r.id == d.winner then C.note else C.white, ZIndex = 4 }, { Ui.corner(6) })
		name(row, i .. "  " .. (if r.id == me then Ui.translate("You") else r.name), 16, (high - 40) / 2, from - 70, 30)
		if r.out then
			cell(row, r.out, from - 40, W - 260 - from, high, 26, { TextColor3 = C.muted })
		else
			for k, step in r.steps do
				cell(row, tostring(math.round(step.score)), from - 40 + (k - 1) * wide, wide, high, 30)
			end
			cell(row, string.format("%d:%02d", r.secs // 60, r.secs % 60), W - 340, 120, high, 27)
		end
		cell(row, if r.out then "-" else tostring(math.round(r.total)), W - 210, 120, high, 36, { FontFace = F.print })
	end
	if Lobby.watch then
		s.first = key(page, "Next", "OK", 300, 424, 488, 68, close, nil, true).button
	else
		key(page, "Leave", "LEAVE", 40, 424, 320, 68, leave, "paper")
		s.first = key(page, "Next", "NEXT CUSTOMER", 384, 424, 664, 68, close, nil, true).button
	end
end

-- The scores of a round, once the finished cut is off the screen.
function HudLobby.duel(d)
	due = d
	task.spawn(function()
		while due == d and (developing > 0 or not H.free()) do
			task.wait(0.25)
		end
		if due == d then
			due = nil
			open("Duel", "WHO DID IT BETTER?", duelPage, { duel = d, onClose = function()
				dropPhotos()
				if not Lobby.watch then
					task.spawn(Lobby.ask, "ready", d.ticket) -- the next one comes once everybody has read this
				end
			end })
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- The corner: who is at our door, where we knock

local answer = Instance.new("InputContext") -- above the salon's own (client/Input), and only while somebody waits
answer.Name, answer.Priority, answer.Sink, answer.Enabled = "DoorContext", 2100, true, false

local shownGuest = nil
local function fromDoor()
	if answering then
		answering, shownGuest = false, nil -- drawn anew: PadFocus forgets the old card, the pad goes back to what it had
		shutAt = os.clock() -- (that B is not also the way home from watching)
		release()
		door()
	end
end
local function toDoor()
	local no = corner:FindFirstChild("Decline", true)
	if no and not answering then
		answering = true
		H.hold(true)
		PadFocus.menu(corner.Door, fromDoor, no) -- never ACCEPT: whoever mashes A lets nobody in
	end
end

local function reply(g, yes: boolean)
	if Lobby.atDoor() ~= g then
		return -- the next guest must be answered on their own card
	end
	table.remove(guests, 1)
	task.spawn(function()
		local _, text = Lobby.ask("answer", { id = g.id, ticket = g.ticket, yes = yes })
		tell(text)
	end)
	fromDoor()
	door()
end

function door()
	local g = Lobby.atDoor()
	-- A request must not take the up direction away from an open menu.
	local navigating = sheet or GuiService.SelectedObject
	answer.Enabled = g ~= nil and pad() and not navigating and not answering
	local hint = if not pad() or answering then "" elseif navigating then "X: answer" else "D-PAD UP: answer"
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	-- The corner can replace a ticket, but should stay behind a book, card or catalogue. Not somebody at the door: they wait 60 s.
	-- A sheet opened from the decorator (Send a Gift, the Starter Pack) lies over it, and over the cash form (HUD.cash: 25).
	gui.DisplayOrder = if sheet and gui.Parent:FindFirstChild("SalonBuilder") then 26 elseif touch and not sheet and not Lobby.watch and not g then 3 else 9
	corner.Visible = not touch or sheet == nil or g ~= nil
	corner.Knock.Visible = (knock ~= nil or again ~= nil) and sheet == nil and not g
	corner.Knock.Words.Text = knock or (again and again.text) or ""
	knockKey.label.Text = if again and not knock then "KNOCK AGAIN" else "CANCEL"
	dismissKey.Visible = again ~= nil and not knock
	Phone.door = touch and corner.Visible and (g ~= nil or corner.Knock.Visible)
	local card = corner:FindFirstChild("Door")
	if card and card:FindFirstChild("Hint", true) then
		card:FindFirstChild("Hint", true).Text = hint
	end
	if g == shownGuest and (g ~= nil or not card) then
		return
	end
	shownGuest = g
	if card then
		card:Destroy()
	end
	if not g then
		return
	end
	local holder = Ui.frame({ Name = "Door", Parent = corner, LayoutOrder = 2, Size = UDim2.fromOffset(500, if touch then 296 else 250), Active = true, ZIndex = 20 })
	Ui.scaleOf(holder).Scale = if touch then 1 else 0.62 -- (a note in the corner; a phone's is already scaled down, its keys held to a finger's size)
	local _, face = Ui.card({ Parent = holder, Position = UDim2.fromOffset(0, 18), Size = UDim2.fromOffset(484, if touch then 268 else 220), corner = 10, color = C.white, ZIndex = 20 })
	local tab = Ui.frame({ Parent = face, Position = UDim2.fromOffset(20, -20), Size = UDim2.fromOffset(220, 42), BackgroundColor3 = C.ink, ZIndex = 6 }, { Ui.corner(6) })
	Ui.text({ Parent = tab, Size = UDim2.fromScale(1, 1), Text = "JOIN REQUEST", TextColor3 = C.paper, FontFace = F.print, TextSize = 25, ZIndex = 7 })
	words(face, hint, 250, 4, 218, 34, 24, { Name = "Hint", TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Right })
	Ui.new("ImageLabel", { Name = "Guest", Parent = face, Position = UDim2.fromOffset(20, 28), Size = UDim2.fromOffset(80, 80), BackgroundColor3 = C.paper2, Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.max(1, g.id)), ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	name(face, g.name, 114, 30, 350, 34)
	local tag = name(face, "@" .. g.tag .. " · " .. Ui.translate(Modes.BY_ID[Lobby.mode()].name) .. (if #guests > 1 then Ui.format("Waiting", " · %d more waiting", #guests - 1) else ""), 114, 72, 350, 24)
	tag.TextColor3 = C.muted
	if touch then
		tag.Size = UDim2.fromOffset(350, 54)
	end
	local answerY = if touch then 156 else 122
	local no = key(face, "Decline", "DECLINE", 18, answerY, 216, 80, function()
		reply(g, false)
	end, "off")
	local yes = key(face, "Accept", "ACCEPT", 250, answerY, 216, 80, function()
		reply(g, true)
	end, "off")
	task.delay(ARM, function()
		no.set("paper")
		yes.set("glove")
	end)
end

----------------------------------------------------------------------------------------------------

-- A sheet is up (or the pad is at the door): keys and buttons are not for the title or a card behind it.
function HudLobby.up(): boolean
	return sheet ~= nil or answering
end

-- The salon, its people or its mode changed (client/Lobby knows).
function HudLobby.refresh()
	local host = Lobby.crew()[1]
	bar.Visible = Lobby.watch
	if Lobby.watch and host then
		barWords.Text = Ui.format("Watching", "You are watching %s's salon", host.name) .. (if pad() then "\n" .. Ui.translate("LB / RB: chairs, B: back") else "")
	end
	local buyer = nil -- the first of them with a shop open
	for _, p in Lobby.crew() do
		buyer = buyer or (table.find(Lobby.shared.inShop or {}, p.id) and p.name)
	end
	barNote.Visible = buyer ~= nil
	if buyer then
		barNote.Words.Text = Ui.format("InShop", "%s is currently in the supply shop...", buyer)
	end
	if not Lobby.hosting() then
		if not Lobby.watch then
			table.clear(guests)
		end
		fromDoor()
	end
	if sheet and sheet.name == "Together" then
		tell("")
		fill()
	end
	door()
end

-- Another salon on screen, or the next round has begun: the scores of the last one are old news.
function HudLobby.dropDuel()
	due = nil
	dropPhotos()
	if sheet and sheet.name == "Duel" then
		sheet.onClose = nil
		close()
	end
end
function HudLobby.enter()
	HudLobby.dropDuel()
	HudLobby.refresh()
end

-- Shop "lobby" messages (server/Lobby).
function HudLobby.push(what: string, a: any, b: any, code: string?)
	if what == "ask" and type(a) == "table" then
		table.insert(guests, a)
		Ui.sfx("bell", 0.5)
	elseif what == "asked" then -- they gave up, or it took too long
		for i, g in table.clone(guests) do
			if g.id == a then
				table.remove(guests, i)
			end
		end
		if not table.find(guests, shownGuest) then
			fromDoor()
		end
	elseif what == "knock" then
		knock, again = Ui.translate(a), nil
	elseif what == "answer" then
		knock = nil
		local offer = if code then { code = code, text = Ui.translate(b) } else nil
		again = offer
		task.delay(40, function()
			if offer and again == offer then
				again = nil
				door()
			end
		end)
		if a and sheet then
			close()
		end
		tell(b)
	end
	HudLobby.refresh()
end

function HudLobby.init(hooks)
	H = hooks
	gui = Ui.new("ScreenGui", { Name = "SalonLobby", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 9, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	corner = Ui.frame({ Name = "Corner", Parent = gui, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.55, 0), Size = UDim2.fromOffset(500, 340), ZIndex = 20 }, { Ui.list(10) })
	local strip = Ui.frame({ Name = "Knock", Parent = corner, LayoutOrder = 1, Size = UDim2.fromOffset(484, 96), BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, Active = true, Visible = false, ZIndex = 20 }, { Ui.corner(14) })
	words(strip, "", 20, 8, 300, 80, 25, { Name = "Words", AutoLocalize = false, TextColor3 = C.paper, ZIndex = 21 })
	local cancel = key(strip, "Cancel", "CANCEL", 328, 8, 144, 78, cancelKnock, "paper")
	cancel.label.TextSize = 20
	knockKey = cancel
	PadFocus.shortcut(cancel.button)
	local dismiss = key(strip, "Dismiss", "", 502, 8, 78, 78, function() -- refused, and that is that
		again = nil
		door()
	end, "paper")
	Ui.glyph(dismiss.face, "cross", 28, C.ink, nil, 12)
	dismissKey = dismiss.button
	PadFocus.shortcut(dismissKey)
	buildBar()

	local act = Instance.new("InputAction")
	act.Name, act.Type = "Answer", Enum.InputActionType.Bool
	local bind = Instance.new("InputBinding")
	bind.KeyCode, bind.Parent = Enum.KeyCode.DPadUp, act
	act.Parent, answer.Parent = answer, ReplicatedStorage:WaitForChild("Inputs")
	act.Pressed:Connect(toDoor)

	local function resize()
		local scale = fit()
		local margin = PadLayout.margin()
		bar.Position = UDim2.new(0.5, 0, 1 - margin, -14)
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		corner.AnchorPoint = if touch then Vector2.zero else Vector2.new(0, 0.5)
		corner.Position = if touch then UDim2.fromOffset(6, 12) else UDim2.new(margin, 16, 0.55, 0)
		Ui.scaleOf(corner).Scale, Ui.scaleOf(bar).Scale = cornerScale(), math.max(0.57, scale)
		if sheet then
			Ui.scaleOf(sheet.board).Scale = fit(sheet.name, sheet.high, sheet.wide)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(resize)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if Lobby.atDoor() then
			door()
		end
	end)
	resize()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(HudLobby.refresh)
	UserInputService.InputBegan:Connect(function(input)
		local kc = input.KeyCode
		if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
			return -- (X is a letter of a code)
		elseif kc == Enum.KeyCode.ButtonX and Lobby.atDoor() and (sheet or GuiService.SelectedObject) then
			toDoor()
		elseif sheet then
			if kc == Enum.KeyCode.X then
				close()
			end
		elseif Lobby.watch and not answering and os.clock() - shutAt > 0.2 then
			if kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.X then
				goHome()
			elseif kc == Enum.KeyCode.C or kc == Enum.KeyCode.ButtonR1 then
				H.turn(1)
			elseif kc == Enum.KeyCode.ButtonL1 then
				H.turn(-1)
			end
		end
	end)
end

return HudLobby
