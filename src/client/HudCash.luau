-- HudCash: salon cash for Robux, an order form from the same mail-order house as the catalogue. It opens only when asked for: nothing
-- in the game points at it, there is no countdown, no "best value" and nothing random. Prices come live from Roblox.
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

local prices = {} -- [product id] = Robux, false = not for sale; asked for once a session

-- A stack of notes, one more for each bigger pack.
local function notes(parent, n: number, w: number, z: number)
	local h = w * 0.5
	for i = 1, n do
		local note = Ui.frame({
			Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - (n + 1) / 2) * w * 0.09, 0.5, ((n + 1) / 2 - i) * h * 0.24),
			Size = UDim2.fromOffset(w, h), Rotation = (i % 2) * 8 - 4, BackgroundColor3 = C.teal, ZIndex = z + i,
		}, { Ui.corner(5), Ui.stroke(3) })
		if i == n then
			Ui.circle(note, h * 0.62, C.paper, UDim2.fromScale(0.5, 0.5), 2, z + i)
			Ui.text({ Parent = note, Size = UDim2.fromScale(1, 1), Text = "$", FontFace = F.till, TextSize = math.floor(h * 0.5), ZIndex = z + i + 1 })
		end
	end
end

-- H: {gui, pocket, profile()}
function Cash.new(H)
	local pocket = H.pocket
	local api = { open = false }
	local root, shade, balance, conn
	local keys = {}

	local function setKey(k, price)
		k.label.Text = if price then ROBUX .. " " .. price elseif price == false then "CLOSED" else "..."
		k.set(if price then "stamp" else "off")
	end

	local function fetch()
		for i, pack in Config.CASH_PACKS do
			setKey(keys[i], prices[pack.product])
			if not prices[pack.product] then
				local k = keys[i]
				task.spawn(function()
					local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, pack.product, Enum.InfoType.Product)
					if ok and info then
						prices[pack.product] = if info.IsForSale ~= false and info.PriceInRobux then info.PriceInRobux else false
					end
					if k.button.Parent then
						setKey(k, prices[pack.product])
					end
				end)
			end
		end
	end

	function api.close()
		if api.open then
			api.open = false
			conn:Disconnect()
			root:Destroy()
			shade:Destroy()
		end
	end
	api.destroy = api.close

	function api.refresh()
		if api.open then
			balance.Text = "in your till: " .. Ui.money(H.profile().cash or 0)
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
		local W, Hh = if pocket then 760 else 1080, if pocket then 320 else 600
		shade = Ui.new("TextButton", { Name = "CashShade", Parent = H.gui, Size = UDim2.new(1, 200, 1, 200), Position = UDim2.fromOffset(-100, -100), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink, BackgroundTransparency = 0.4, ZIndex = 37 })
		shade.Activated:Connect(api.close)
		local face
		root, face = Ui.card({ Name = "CashByPost", Parent = H.gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, Hh), corner = 8, shadow = 10, ZIndex = 40 })
		face.Active = true -- blank paper must not pass clicks through to the HUD behind it
		local x = if pocket then 20 else 40
		Ui.text({ Parent = face, Position = UDim2.fromOffset(x, if pocket then 6 else 28), Size = UDim2.new(1, -2 * x, 0, if pocket then 40 else 70), Text = "Cash by Post", FontFace = F.mast, TextSize = if pocket then 34 else 64, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		balance = Ui.text({ Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -80, 0, if pocket then 16 else 52), Size = UDim2.fromOffset(300, 30), FontFace = F.till, TextSize = if pocket then 17 else 26, TextColor3 = C.tealLo, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
		Ui.frame({ Parent = face, Position = UDim2.fromOffset(x, if pocket then 50 else 108), Size = UDim2.new(1, -2 * x, 0, 3), BackgroundColor3 = C.ink, ZIndex = 3 })

		local w, h = if pocket then 158 else 230, if pocket then 206 else 350 -- 24 k + 14: whole dashes (Ui.dashed)
		local top, gap = if pocket then 60 else 130, (W - 2 * x - #Config.CASH_PACKS * w) / (#Config.CASH_PACKS - 1)
		for i, pack in Config.CASH_PACKS do
			local slot = Ui.frame({ Parent = face, Position = UDim2.fromOffset(x + (i - 1) * (w + gap), top), Size = UDim2.fromOffset(w, h), ZIndex = 3 })
			Ui.dashed(slot, w, h, C.muted)
			notes(Ui.frame({ Parent = slot, Position = UDim2.fromOffset(0, if pocket then 8 else 24), Size = UDim2.new(1, 0, 0, if pocket then 62 else 120) }), i, if pocket then 74 else 124, 3)
			Ui.text({ Parent = slot, Position = UDim2.fromOffset(0, if pocket then 70 else 152), Size = UDim2.new(1, 0, 0, if pocket then 20 else 30), Text = pack.name, FontFace = F.print, TextSize = if pocket then 17 else 24, ZIndex = 3 })
			Ui.text({ Parent = slot, Position = UDim2.fromOffset(0, if pocket then 93 else 188), Size = UDim2.new(1, 0, 0, if pocket then 34 else 60), Text = Ui.money(pack.cash), FontFace = F.till, TextSize = if pocket then 30 else 50, ZIndex = 3 })
			keys[i] = Ui.key({
				Name = "Buy" .. i, Parent = slot, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then -10 else -20), Size = UDim2.fromOffset(w - 36, if pocket then 68 else 62),
				textSize = if pocket then 20 else 24, font = F.key, ZIndex = 4,
				onClick = function()
					MarketplaceService:PromptProductPurchase(Players.LocalPlayer, pack.product)
				end,
			})
		end
		Ui.text({
			Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, x, 1, if pocket then -8 else -24), Size = UDim2.new(1, -2 * x, 0, if pocket then 46 else 66), TextWrapped = true,
			Text = "You never need this: the whole salon can be earned by playing. Cash skips no days: new kit still waits for its truck.",
			TextSize = if pocket then 14 else 21, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
		})
		local cs = if pocket then 68 else 64
		local closeKey = Ui.key({ Name = "Close", Parent = root, Size = UDim2.fromOffset(cs, cs), round = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, if pocket then -32 else -8, 0, if pocket then 22 else 8), ZIndex = 60, onClick = api.close })
		Ui.glyph(closeKey.face, "cross", math.floor(cs * 0.4), C.ink, nil, 66)
		conn = UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.X then
				api.close()
			end
		end)
		PadFocus.menu(root, api.close, closeKey.button)
		api.refresh()
		fetch()
		Ui.sfx("whoosh", 0.5, 0.8)
	end

	return api
end

return Cash
