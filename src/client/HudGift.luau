-- HudGift: send a game pass or a cash pack to somebody else (server/GiftShop), from Cash by Post's SEND A GIFT key. Type a username:
-- players on this server and your friends are offered as you type; any other exact username is looked up by the server.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Sheet = require(script.Parent:WaitForChild("HudLobby")).sheet
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local ROBUX = utf8.char(0xE002)
local LEFT = Enum.TextXAlignment.Left
local HudGift = {}

local me = Players.LocalPlayer
local GIFTS = {} -- {product, label}: the passes, then the cash packs
for _, g in Config.PASS_GIFTS do
	table.insert(GIFTS, { product = g.product, label = string.upper(g.name) })
end
for _, p in Config.CASH_PACKS do
	table.insert(GIFTS, { product = p.gift, label = Ui.money(p.cash) })
end
local prices = {} -- [product] = Robux, false = not for sale
local busy = false

local function headshot(uid: number): string
	return "rbxthumb://type=AvatarHeadShot&id=" .. uid .. "&w=150&h=150"
end

local function ask(kind, a, b)
	local ok, x, y = pcall(function()
		return Net.get().Gift:InvokeServer(kind, a, b)
	end)
	return if ok then x else nil, if ok then y else "Couldn't reach the salon. Try again!"
end

-- Who can be offered: this server's players, then friends as they come in. [i] = {id, name, display}
local function people(s)
	local list, seen = {}, { [me.UserId] = true }
	local function add(id, name, display)
		if not seen[id] then
			seen[id] = true
			table.insert(list, { id = id, name = name, display = display or name })
		end
	end
	for _, p in Players:GetPlayers() do
		add(p.UserId, p.Name, p.DisplayName)
	end
	task.spawn(function()
		local ok, pages = pcall(Players.GetFriendsAsync, Players, me.UserId)
		while ok and pages do
			for _, f in pages:GetCurrentPage() do
				add(f.Id, f.Username, f.DisplayName)
			end
			if pages.IsFinished or #list > 400 then
				break
			end
			ok = pcall(pages.AdvanceToNextPageAsync, pages)
		end
		if s.chips then
			s.chips()
		end
	end)
	return list
end

local function price(product: number, s)
	if prices[product] ~= nil then
		return prices[product] or nil
	end
	prices[product] = false
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, product, Enum.InfoType.Product)
		prices[product] = ok and info and info.IsForSale ~= false and info.PriceInRobux or nil
		if prices[product] and Sheet.current() == s and s.gift == product then
			Sheet.fill()
		end
	end)
	return nil
end

local function page(face, s)
	local touch = s.touch
	-- Four finger-height rows in each column. The keyboard lifts only the input.
	local left = if touch then 424 else 460
	s.side.Text = if touch then "CHOOSE A FRIEND AND A GIFT" else "FOR A FRIEND"
	if not touch then
		Sheet.words(face, "Who is it for?", 32, 98, 460, 34, 26)
	end
	local typed = Ui.new("TextBox", { AutoLocalize = false, Name = "Typed", Parent = face, Selectable = true, Position = UDim2.fromOffset(32, if touch then 104 else 134), Size = UDim2.fromOffset(left, if touch then 100 else 72), BackgroundColor3 = C.white, BorderSizePixel = 0, Text = s.typed or "", PlaceholderText = Ui.translate("Roblox username"), PlaceholderColor3 = C.steel, ClearTextOnFocus = false, ClipsDescendants = true, FontFace = F.till, TextSize = if touch then 32 else 36, TextColor3 = C.ink, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(4, C.gloveLo) })
	-- who gets it: their face and name
	local who = Sheet.box(face, if touch then 32 else 508, if touch then 216 else 134, if touch then left else 220, 72, if s.who then C.note else C.white)
	if s.who then
		Ui.new("ImageLabel", { Parent = who, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = C.paper, Image = headshot(s.who.id), ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)) })
		local display = Ui.text({ Parent = who, Position = UDim2.fromOffset(74, 6), Size = UDim2.fromOffset(if touch then left - 80 else 140, 32), AutoLocalize = false, Text = s.who.display, FontFace = F.print, TextSize = 22, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
		local handle = Ui.text({ Parent = who, Position = UDim2.fromOffset(74, 38), Size = UDim2.fromOffset(if touch then left - 80 else 140, 26), AutoLocalize = false, Text = "@" .. s.who.name, TextSize = 18, TextColor3 = C.muted, TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
		if touch then
			Ui.fitLabel(display)
			Ui.fitLabel(handle)
		end
	else
		Sheet.words(who, "Nobody yet", 12, 0, if touch then left - 24 else 196, 72, 22, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
	end
	local function choose(p)
		s.who, s.typed = p, p.name
		Sheet.tell("")
		Sheet.fill()
	end
	-- suggestions as you type, drawn again in place (a new page would take the focus from the box)
	local row = Ui.frame({ Name = "Suggestions", Parent = face, Position = UDim2.fromOffset(32, if touch then 300 else 216), Size = if touch then UDim2.fromOffset(left, 208) else UDim2.fromOffset(696, 56), ZIndex = 4 })
	local find
	function s.chips()
		if not row.Parent then
			return
		end
		row:ClearAllChildren()
		local t, n = string.lower(typed.Text), 0
		for _, p in s.people do
			if n == 4 then
				break
			end
			if t == "" or string.sub(string.lower(p.name), 1, #t) == t or string.sub(string.lower(p.display), 1, #t) == t then
				local k = Sheet.key(row, "Person" .. n, "", if touch then n % 2 * 216 else n * 176, if touch then n // 2 * 108 else 0, if touch then 208 else 168, if touch then 100 else 56, function()
					choose(p)
				end, if s.who and s.who.id == p.id then "glove" else "paper")
				Ui.new("ImageLabel", { Parent = k.face, Position = UDim2.fromOffset(6, if touch then 28 else 6), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C.paper, Image = headshot(p.id), ZIndex = k.face.ZIndex + 1 }, { Ui.corner(UDim.new(0.5, 0)) })
				k.label.AutoLocalize = false
				k.label.Text, k.label.TextSize, k.label.TextXAlignment = p.display, 18, LEFT
				k.label.Position, k.label.Size = UDim2.fromOffset(56, 0), UDim2.new(1, -60, 1, 0)
				if touch then
					Ui.fitLabel(k.label)
				else
					k.label.TextTruncate = Enum.TextTruncate.AtEnd
				end
				n += 1
			end
		end
		if n == 0 and t ~= "" and UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then -- a phone's or console's keyboard has no Enter to speak of
			Sheet.key(row, "Find", "FIND", 0, 0, left, if touch then 100 else 56, function()
				find()
			end)
		elseif n == 0 then
			Sheet.words(row, if t == "" then "Type a username." else Ui.format("Lookup", "Press Enter to look up \"%s\".", typed.Text), 0, 0, if touch then left else 696, if touch then 100 else 56, 22, { AutoLocalize = t == "", TextColor3 = C.muted })
		end
	end
	s.chips()
	typed:GetPropertyChangedSignal("Text"):Connect(function()
		local t = string.sub(string.gsub(typed.Text, "[^%w_]", ""), 1, 20)
		if t ~= typed.Text then
			typed.Text = t
			return
		end
		s.typed = t
		if s.who and string.lower(t) ~= string.lower(s.who.name) then
			s.who = nil -- typing somebody else: never send it to the one picked before
		end
		s.chips()
	end)
	function find()
		local t = typed.Text
		if t == "" or busy then
			return
		end
		for _, p in s.people do
			if string.lower(p.name) == string.lower(t) then
				choose(p)
				return
			end
		end
		busy = true
		Sheet.tell(Ui.format("Looking", "Looking for %s...", t), true)
		task.spawn(function()
			local found, why = ask("who", t)
			busy = false
			if Sheet.current() ~= s then
				return
			end
			if type(found) == "table" and found.id ~= me.UserId then
				choose({ id = found.id, name = found.name, display = found.name })
			else
				Sheet.tell(if type(found) == "table" then "Gifts are for somebody else." else why or "Nobody by that name.")
			end
		end)
	end
	Sheet.keyboard(typed, face, s)
	typed.FocusLost:Connect(function(enter)
		if enter then
			find()
		end
	end)
	typed.ReturnPressedFromOnScreenKeyboard:Connect(find)
	s.first = typed

	-- what: the passes on one row, the cash packs under them
	if not touch then
		Sheet.words(face, "Pick a gift", 32, 282, 696, 30, 24)
	end
	for i, g in GIFTS do
		local top = i <= #Config.PASS_GIFTS
		local col = if top then i - 1 else i - 1 - #Config.PASS_GIFTS
		local w = if touch then 192 elseif top then 132 else 168
		local x = if touch then 472 + (i - 1) % 3 * 202 else 32 + col * (w + 9)
		local y = if touch then 104 + (i - 1) // 3 * 108 elseif top then 316 else 380
		local k = Sheet.key(face, "Gift" .. i, g.label, x, y, w, if touch then 100 else 56, function()
			s.gift = g.product
			Sheet.tell("")
			Sheet.fill()
		end, if s.gift == g.product then "glove" else "paper")
		k.label.TextSize, k.label.TextWrapped = if touch then 22 else 18, true
	end
	local cost = s.gift and price(s.gift, s)
	local label = if not s.who then "PICK SOMEBODY" elseif not s.gift then "PICK A GIFT"
		else Ui.format("Send", "SEND TO %s", s.who.display) .. (if cost then "  ·  " .. ROBUX .. " " .. cost else "")
	local send = Sheet.key(face, "Send", label, if touch then 472 else 32, if touch then 428 else 448, if touch then 596 else 696, if touch then 100 else 66, function()
		if busy or not s.who or not s.gift then
			Sheet.tell(if s.who then "Pick a gift." else "Pick who it is for.")
			return
		elseif not price(s.gift, s) then
			Sheet.tell("The price is not in yet. Try again in a moment.")
			return
		end
		busy = true
		Sheet.tell("One moment...")
		local product, to = s.gift, s.who
		task.spawn(function()
			local ok, why = ask("pick", to.id, product)
			busy = false
			if ok == true then
				Sheet.tell(Ui.format("Confirm", "Confirm with Roblox to send it to %s.", to.display), true)
				Lobby.hint("prompt", "gift") -- (the server opens the window: it has to hear how it closes)
			elseif Sheet.current() == s then
				Sheet.tell(why or "That didn't work. Try again.")
			end
		end)
	end, if s.who and s.gift then "stamp" else "paper", true)
	send.label.AutoLocalize = not (s.who and s.gift)
	if touch then
		send.label.TextSize = 24
		Ui.fitLabel(send.label)
	else
		send.label.TextTruncate = Enum.TextTruncate.AtEnd
	end
end

function HudGift.open()
	if me:GetAttribute("TestingSalon") then
		return
	end
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local s = Sheet.open("Gift", "SEND A GIFT", page, { touch = touch, wide = if touch then 1100 else 760, high = if touch then 564 else 560, people = {} })
	Lobby.hint("offer", "gift")
	s.people = people(s)
	s.chips()
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		task.defer(s.first.CaptureFocus, s.first)
	end
end

return HudGift
