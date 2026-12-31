-- HudStarter: the Starter Pack (Config.STARTER), a sheet that opens by itself once in an account's life: at the supply truck, after the third
-- closing time or later, in the player's own salon with nobody else in it. After that it is only a key in Cash by Post. No timer, no
-- crossed-out price, no second asking; what is in it is written on it, and the cross is where it always is.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MC = require(ReplicatedStorage.Shared:WaitForChild("MetaConfig"))
local Net = require(ReplicatedStorage.Shared:WaitForChild("Net"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local Sheet = HudLobby.sheet
local PACK = Config.STARTER
local LOW = 446 -- the sheet on a phone; elsewhere its small print is larger and takes two lines
local HudStarter = {}

local function gloves()
	for _, it in MC.ITEMS do
		if it.pass == PACK.pass then
			return it
		end
	end
	return nil
end

local function rgb(t): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- The gloves as a flat picture: two hands in barber stripes.
local function hands(parent, it, w: number, h: number)
	for side = -1, 1, 2 do
		local hand = Ui.frame({ Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, side * w * 0.23, 0.5, 0), Size = UDim2.fromOffset(w * 0.34, h * 0.8), Rotation = side * 10, ZIndex = 6 })
		local function rubber(x, y, fw, fh, turn, r)
			local f = Ui.frame({ Parent = hand, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * x, y), Size = UDim2.fromScale(fw, fh), Rotation = side * turn, BackgroundColor3 = C.white, ZIndex = 6 }, { Ui.corner(r), Ui.stroke(2.5) })
			local keys, colors = {}, { rgb(it.rgb), rgb(it.accent), rgb(it.rgb), rgb(it.accent2) }
			for i = 0, 7 do
				table.insert(keys, ColorSequenceKeypoint.new(if i == 0 then 0 else i / 8 + 0.001, colors[i % 4 + 1]))
				table.insert(keys, ColorSequenceKeypoint.new((i + 1) / 8, colors[i % 4 + 1]))
			end
			Ui.new("UIGradient", { Parent = f, Rotation = 60, Color = ColorSequence.new(keys) })
		end
		for i = 0, 3 do
			rubber(-0.33 + i * 0.22, 0.24 + math.abs(i - 1.5) * 0.04, 0.19, 0.44, -6 + i * 4, UDim.new(0.5, 0))
		end
		rubber(-0.48, 0.56, 0.18, 0.34, -38, UDim.new(0.5, 0))
		rubber(0, 0.62, 0.9, 0.44, 0, UDim.new(0.3, 0))
		rubber(0, 0.9, 0.78, 0.14, 0, 5)
	end
end

local function page(parent, s)
	s.side.Text = "ONE PER PLAYER"
	local it = gloves()
	local owned = PassKeys.has(PACK.pass)
	local price = not owned and PassKeys.price(PACK.pass, function()
		if Sheet.current() == s then
			Sheet.fill()
		end
	end)
	local more, foot = if s.high > LOW then 44 else 0, s.high - 96 -- a line more under each tile
	for i = 1, 2 do
		local tile = Sheet.box(parent, 32 + (i - 1) * 274, 104, 262, 184 + more, C.white)
		if i == 1 then
			Ui.text({ Parent = tile, Position = UDim2.fromOffset(8, 22), Size = UDim2.new(1, -16, 0, 80), AutoLocalize = false, Text = Ui.money(PACK.cash), FontFace = F.key, TextSize = 60, TextColor3 = C.tealLo, ZIndex = 6 })
		else
			hands(Ui.frame({ Parent = tile, Position = UDim2.fromOffset(20, 8), Size = UDim2.fromOffset(222, 112), ZIndex = 5 }), it, 222, 112)
		end
		Sheet.words(tile, if i == 1 then "Salon cash" else it.name .. " gloves", 8, 122, 246, 28, 22, { FontFace = F.print, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
		Sheet.words(tile, if i == 1 then "for the salon you play now" else "only in this pack, in all your saves", 8, 150, 246, 24 + more, 16, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	end
	Sheet.words(parent, if owned then "It's yours. The gloves are in the book, under STYLE." else "Only if you like it. You can find it again in Cash by Post.", 32, 292 + more, 536, foot - 292 - more, 18, { TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center })
	local close = Sheet.key(parent, "Later", if owned then "DONE" else "NO THANKS", if price then 32 else 164, foot, if price then 262 else 272, 68, Sheet.close, "paper")
	s.first = close.button
	if price then
		local buy = Sheet.key(parent, "Buy", Ui.format("BuyPack", "GET IT  ·  %s", price), 306, foot, 262, 68, function()
			PassKeys.buy(PACK.pass)
		end, "stamp")
		buy.label.AutoLocalize = false
		Ui.fitLabel(buy.label)
	end
end

function HudStarter.open()
	PassKeys.offered(PACK.pass)
	local bought
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local s = Sheet.open("Starter", "STARTER PACK", page, { wide = 600, high = if touch then LOW else LOW + 60, onClose = function()
		bought:Disconnect()
	end })
	bought = PassKeys.changed(PACK.pass, function()
		if Sheet.current() == s then
			Sheet.fill()
		end
	end)
end

-- Is there a pack to show? found() = its price came in.
function HudStarter.offered(found: () -> ()): boolean
	return not PassKeys.has(PACK.pass) and PassKeys.price(PACK.pass, found) ~= nil
end

-- The truck's page is what they are looking at: not on to the next day, decorating or buying cash.
local function atTruck(): boolean
	for _, gui in Players.LocalPlayer.PlayerGui:GetChildren() do
		local card = gui:FindFirstChild("DayCard", true)
		if card and card:GetAttribute("Truck") then
			return gui.Enabled and not gui:FindFirstChild("CashByPost", true)
		end
	end
	return false
end

local waiting = false
-- The supply truck came up on the closing card (client/HudDay): the one time it opens by itself. profile() = the player's, now.
function HudStarter.afterDay(profile)
	local function fits(): boolean
		return not Lobby.watch and Lobby.hosting() and not Lobby.many() and Lobby.mode() ~= "compete" and (profile().day or 1) > PACK.after
			and not profile().starterSeen and not HudLobby.up() and not GuiService.MenuIsOpen
	end
	if waiting or not fits() or not HudStarter.offered(function() end) then
		return -- (not for sale, or Roblox has not said the price yet: the next closing time asks again)
	end
	waiting = true
	task.delay(0.8, function() -- the truck first
		waiting = false
		if fits() and atTruck() and HudStarter.offered(function() end) then
			profile().starterSeen = true -- (the server's copy is the one that is kept)
			task.spawn(pcall, function()
				Net.get().Request:InvokeServer("starterSeen", true)
			end)
			HudStarter.open()
		end
	end)
end

return HudStarter
