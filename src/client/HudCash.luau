-- HudCash: salon cash for Robux, an order form from the same mail-order house as the catalogue. It opens only when asked for: nothing
-- in the game points at it. Both the price and comparisons use the player's current Roblox prices. SEND A GIFT opens client/HudGift.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local ROBUX = utf8.char(0xE002) -- the Robux sign in Roblox's own fonts
local Cash = {}

-- A stack of notes, one more for each bigger pack.
local function notes(parent, n: number, w: number, z: number)
	local h = w * 0.5
	for i = 1, n do
		local note = Ui.frame({
			Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - (n + 1) / 2) * w * 0.09, 0.5, ((n + 1) / 2 - i) * h * 0.24),
			Size = UDim2.fromOffset(w, h), Rotation = (i % 2) * 8 - 4, BackgroundColor3 = C.teal, ZIndex = z + i,
		}, { Ui.corner(5), Ui.stroke(3) })
		if i == n then
			Ui.frame({ Parent = note, Position = UDim2.fromScale(0.07, 0.13), Size = UDim2.fromScale(0.86, 0.74), BackgroundColor3 = C.tealLo }, { Ui.corner(5) })
			Ui.circle(note, h * 0.62, C.paper, UDim2.fromScale(0.5, 0.5), 2, z + i)
			Ui.text({ Parent = note, Size = UDim2.fromScale(1, 1), Text = "$", FontFace = F.key, TextSize = math.floor(h * 0.5), ZIndex = z + i + 1 })
		end
	end
end

-- H: {gui, pocket, profile(), closed()?}
function Cash.new(H)
	local pocket = H.pocket
	local api = { open = false }
	local root, shade, balance, conn
	local function fetch(keys)
		local prices = {}
		for i, pack in Config.CASH_PACKS do
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, pack.product, Enum.InfoType.Product)
				local k = keys[i]
				if not k.button.Parent then return end
				local price = ok and info and info.IsForSale ~= false and info.PriceInRobux
				if not price or price <= 0 then
					k.label.Text = if ok then "CLOSED" else "UNAVAILABLE"
					return
				end
				prices[i] = price
				k.label.Text = ROBUX .. " " .. price
				k.set("stamp")
				local bonus, best = Config.cashValue(prices)
				for j, extra in bonus do
					keys[j].rate.Text = "+" .. extra .. "% CASH"
				end
				if best then
					keys[best].badge.Visible = true
					keys[best].button.Parent.BackgroundColor3 = C.note
				end
			end)
		end
	end

	function api.close()
		if api.open then
			api.open = false
			conn:Disconnect()
			root:Destroy()
			shade:Destroy()
			if H.closed then
				H.closed()
			end
		end
	end
	api.destroy = api.close

	function api.refresh()
		if api.open then
			local own = H.profile().own -- (a guest sees the owner's till everywhere else)
			local amount = Ui.money(own or H.profile().cash or 0)
			balance.Text = if own then Ui.format("Own", "goes to your own salon: %s", amount) else Ui.format("Till", "in your till: %s", amount)
		end
	end

	function api.show()
		if Players.LocalPlayer:GetAttribute("TestingSalon") then
			return
		end
		if api.open then
			api.close()
			return
		end
		api.open = true
		local W, Hh = if pocket then 760 else 1080, if pocket then 370 else 600
		shade = Ui.new("TextButton", { Name = "CashShade", Parent = H.gui, Size = UDim2.new(1, 200, 1, 200), Position = UDim2.fromOffset(-100, -100), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink, BackgroundTransparency = 0.4, ZIndex = 37 })
		shade.Activated:Connect(api.close)
		local face
		root, face = Ui.card({ Name = "CashByPost", Parent = H.gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, Hh), corner = 8, shadow = 10, ZIndex = 40 })
		face.Active = true -- blank paper must not pass clicks through to the HUD behind it
		local x = if pocket then 20 else 40
		Ui.text({ Parent = face, Position = UDim2.fromOffset(x, if pocket then 6 else 28), Size = UDim2.new(1, -2 * x, 0, if pocket then 40 else 70), Text = "Cash by Post", FontFace = F.mast, TextSize = if pocket then 34 else 64, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		balance = Ui.text({ AutoLocalize = false, Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -80, 0, if pocket then 16 else 52), Size = UDim2.fromOffset(if pocket then 390 else 300, 30), FontFace = F.till, TextSize = if pocket then 17 else 26, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
		Ui.frame({ Parent = face, Position = UDim2.fromOffset(x, if pocket then 50 else 108), Size = UDim2.new(1, -2 * x, 0, 3), BackgroundColor3 = C.ink, ZIndex = 3 })

		local keys = {}
		local w, h = if pocket then 168 else 232, if pocket then 204 else 368
		local top, gap = if pocket then 82 else 152, (W - 2 * x - #Config.CASH_PACKS * w) / (#Config.CASH_PACKS - 1)
		for i, pack in Config.CASH_PACKS do
			local _, slot = Ui.card({ Parent = face, Position = UDim2.fromOffset(x + (i - 1) * (w + gap), top), Size = UDim2.fromOffset(w, h), color = C.white, corner = 12, ZIndex = 3 })
			local function line(y, height, text, font, size)
				return Ui.text({ Parent = slot, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, height), Text = text, FontFace = font, TextSize = size, ZIndex = 3 })
			end
			line(if pocket then 13 else 18, if pocket then 30 else 44, pack.name, F.print, if pocket then 22 else 32)
			notes(Ui.frame({ Parent = slot, Position = UDim2.fromOffset(0, if pocket then 44 else 66), Size = UDim2.new(1, 0, 0, if pocket then 34 else 108) }), i, if pocket then 38 else 110, 3)
			line(if pocket then 76 else 170, if pocket then 27 else 60, Ui.money(pack.cash), F.key, if pocket then 24 else 46)
			local k = Ui.key({
				Name = "Buy" .. i, Parent = slot, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then -10 else -18), Size = UDim2.fromOffset(w - 24, 68),
				text = "...", variant = "off", textSize = if pocket then 17 else 24, font = F.key, ZIndex = 4,
				onClick = function()
					MarketplaceService:PromptProductPurchase(Players.LocalPlayer, pack.product)
				end,
			})
			keys[i] = k
			k.rate = line(if pocket then 103 else 232, if pocket then 20 else 36, if i == 1 then "BASE RATE" else "", F.key, if pocket then 16 else 24)
			k.rate.TextColor3 = if i == 1 then C.muted else C.tealLo
			k.badge = line(if pocket then -17 else -26, if pocket then 28 else 42, "BEST VALUE", F.rubber, if pocket then 16 else 22)
			k.badge.BackgroundColor3, k.badge.BackgroundTransparency, k.badge.Visible = C.star, 0, false
			Ui.corner(7).Parent, Ui.stroke(3).Parent = k.badge, k.badge
		end
		local gw = if pocket then 190 else 250 -- SEND A GIFT (client/HudGift): passes and cash for somebody else
		Ui.text({
			Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, x, 1, if pocket then -18 else -12), Size = UDim2.new(1, -2 * x - gw - 12, 0, if pocket then 40 else 52), TextWrapped = true,
			Text = "Extra cash per Robux compared with the Tip Jar. You can also earn cash by playing.",
			TextSize = if pocket then 16 else 22, TextColor3 = C.muted, ZIndex = 3,
		})
		Ui.key({
			Name = "Gift", Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -x, 1, if pocket then -8 else -10), Size = UDim2.fromOffset(gw, if pocket then 68 else 56),
			text = "SEND A GIFT", variant = "paper", textSize = if pocket then 17 else 22, font = F.key, ZIndex = 4,
			onClick = function()
				api.close()
				require(script.Parent:WaitForChild("HudGift")).open()
			end,
		})
		local cs = if pocket then 68 else 64
		local closeKey = Ui.key({ Name = "Close", Parent = root, Size = UDim2.fromOffset(cs, cs), round = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, if pocket then -32 else -8, 0, if pocket then 27 else 8), ZIndex = 60, onClick = api.close })
		Ui.glyph(closeKey.face, "cross", math.floor(cs * 0.4), C.ink, nil, 66)
		conn = UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.X then
				api.close()
			end
		end)
		PadFocus.menu(root, api.close, closeKey.button)
		api.refresh()
		fetch(keys)
		Ui.sfx("whoosh", 0.5, 0.8)
	end

	return api
end

return Cash
