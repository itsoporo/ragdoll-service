-- HudCash: salon cash for Robux, an order form from the same mail-order house as the catalogue. It opens only when asked for: nothing
-- in the game points at it. Every pack is a thing that holds more than the one before (HudArt). The Starter Pack has a key here for as long as it can be had (client/HudStarter). Both the price and comparisons use the player's current Roblox prices. SEND A GIFT opens client/HudGift. Nose Plugs (client/NosePlugs) have a key where the Starter Pack's would be.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local NosePlugs = require(script.Parent:WaitForChild("NosePlugs"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local ROBUX = utf8.char(0xE002) -- the Robux sign in Roblox's own fonts
local Cash = {}

local rgb = Color3.fromRGB
-- What each pack looks like: its picture (tools/hud/props.py), the colour behind it, where the light catches it.
local LOOKS = {
	{ art = "cashjar", tint = rgb(176, 224, 250), glints = { { 0.3, 0.44 }, { 0.82, 0.8 } } },
	{ art = "cashenvelope", tint = rgb(255, 196, 212), glints = { { 0.16, 0.42 }, { 0.62, 0.68 } } },
	{ art = "cashtill", tint = rgb(170, 232, 214), glints = { { 0.24, 0.12 }, { 0.8, 0.64 } } },
	{ art = "cashsafe", tint = rgb(255, 224, 150), glints = { { 0.9, 0.16 }, { 0.42, 0.34 }, { 0.62, 0.9 } } },
}
local AIRMAIL = { C.stamp, C.white, Color3.fromRGB(76, 125, 240), C.white }

-- The edge of an airmail envelope, w wide: blocks of 24 px, eight to a frame.
local function airmail(parent, y: number, w: number, h: number, z: number)
	local keys = {}
	for i = 0, 7 do
		local color = AIRMAIL[i % 4 + 1]
		table.insert(keys, ColorSequenceKeypoint.new(if i == 0 then 0 else i / 8 + 0.001, color))
		table.insert(keys, ColorSequenceKeypoint.new((i + 1) / 8, color))
	end
	local strip = Ui.frame({ Name = "Airmail", Parent = parent, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.ink, ZIndex = z })
	local n = math.ceil(w / 192)
	for i = 0, n - 1 do
		local f = Ui.frame({ Parent = strip, Position = UDim2.new(i / n, 0, 0, 3), Size = UDim2.new(1 / n, 0, 1, -6), BackgroundColor3 = C.white, ZIndex = z })
		Ui.new("UIGradient", { Parent = f, Color = ColorSequence.new(keys) })
	end
end

-- A glint: two thin white crossed lights.
local function glint(parent, at, size: number, z: number)
	local f = Ui.frame({ Name = "Glint", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromOffset(size, size), Rotation = 12, ZIndex = z })
	for _, s in { UDim2.fromScale(0.2, 1), UDim2.fromScale(1, 0.2) } do
		Ui.frame({ Parent = f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = s, BackgroundColor3 = C.white, ZIndex = z }, { Ui.corner(UDim.new(0.5, 0)) })
	end
	return Ui.new("UIScale", { Parent = f, Scale = 0 })
end

-- A stack of notes, one more for each bigger pack: stands in for a picture that cannot be made.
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
	local loops = {} -- what moves for as long as the sheet is open
	local function loop(obj, info, goal)
		if not GuiService.ReducedMotionEnabled then
			local t = TweenService:Create(obj, info, goal)
			table.insert(loops, t)
			t:Play()
		end
	end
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
					keys[j].rate.BackgroundTransparency = 0
				end
				if best then
					keys[best].crown()
				end
			end)
		end
	end

	function api.close()
		if api.open then
			api.open = false
			conn:Disconnect()
			for _, t in loops do
				t:Cancel()
			end
			table.clear(loops)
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
		if api.open then
			api.close()
			return
		end
		api.open = true
		Lobby.hint("offer", "cash")
		local W, Hh = if pocket then 760 else 1080, if pocket then 370 else 632
		shade = Ui.new("TextButton", { Name = "CashShade", Parent = H.gui, Size = UDim2.new(1, 200, 1, 200), Position = UDim2.fromOffset(-100, -100), Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = C.ink, BackgroundTransparency = 0.4, ZIndex = 37 })
		shade.Activated:Connect(api.close)
		local face
		root, face = Ui.card({ Name = "CashByPost", Parent = H.gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, Hh), corner = 8, shadow = 10, ZIndex = 40 })
		face.Active = true -- blank paper must not pass clicks through to the HUD behind it
		local x = if pocket then 20 else 40
		-- the front of the envelope: a teal band with an airmail edge
		local band = if pocket then 52 else 100
		Ui.frame({ Name = "Band", Parent = face, Size = UDim2.new(1, 0, 0, band), BackgroundColor3 = C.tealLo, ZIndex = 2 }, { Ui.corner(8) })
		airmail(face, band - 10, W, if pocket then 14 else 18, 3)
		Ui.text({ Parent = face, Position = UDim2.fromOffset(x, if pocket then 1 else 12), Size = UDim2.new(0.5, -x, 0, if pocket then 40 else 70), Text = "Cash by Post", FontFace = F.mast, TextSize = if pocket then 34 else 64, TextColor3 = C.white, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		balance = Ui.text({ AutoLocalize = false, Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -80, 0, if pocket then 6 else 32), Size = UDim2.fromOffset(if pocket then 360 else 460, 32), FontFace = F.till, TextSize = if pocket then 17 else 26, TextColor3 = C.wax, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })

		local keys = {}
		local w, h = if pocket then 172 else 236, if pocket then 198 else 392
		local bottom, gap = if pocket then 284 else 542, (W - 2 * x - #Config.CASH_PACKS * w) / (#Config.CASH_PACKS - 1)
		for i, pack in Config.CASH_PACKS do
			local look = LOOKS[i]
			-- (anchored at its foot: the best one grows upwards, and no key moves away under a finger)
			local holder, slot = Ui.card({ Name = "Pack" .. i, Parent = face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(x + (i - 1) * (w + gap) + w / 2, bottom), Size = UDim2.fromOffset(w, h), color = C.white, corner = 12, ZIndex = 3 })
			local name = Ui.text({ Name = "Pack", Parent = slot, Position = UDim2.fromOffset(4, if pocket then 4 else 5), Size = UDim2.new(1, -8, 0, if pocket then 26 else 40), Text = pack.name, FontFace = F.print, TextSize = if pocket then 21 else 32, ZIndex = 3 })
			local inset, head, foot = if pocket then 6 else 10, if pocket then 33 else 52, if pocket then 82 else 164
			local window = Ui.frame({ Name = "Window", Parent = slot, Position = UDim2.fromOffset(inset, head), Size = UDim2.new(1, -2 * inset, 1, -head - foot), BackgroundColor3 = look.tint, ZIndex = 3 }, { Ui.corner(9), Ui.stroke(2.5) })
			local d = if pocket then 73 else 172
			local middle = if pocket then UDim2.new(0, d / 2 + 3, 0.5, 0) else UDim2.new(0.5, 0, 0.5, -3)
			local shine = Ui.rays(window, d, if pocket then middle else UDim2.fromScale(0.5, 0.5), 3)
			local art = Art.put({ Parent = window, AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = if pocket then UDim2.new(0, d, 1, -8) else UDim2.new(1, -18, 1, -18), ZIndex = 4 }, look.art, function(label)
				notes(label, i, if pocket then 60 else 130, 4)
			end)
			for n, at in look.glints do
				loop(glint(art, at, if pocket then 18 else 34, 6), TweenInfo.new(0.32, Ui.SINE, Ui.OUT, -1, true, 1.6 + (i * 0.7 + n * 1.3) % 2.6), { Scale = 1 })
			end
			-- phone: beside the picture; else over its foot
			local amount = Ui.comic({ Name = "Amount", Parent = if pocket then window else slot, Text = Ui.money(pack.cash), TextSize = if pocket then 22 else 54, ZIndex = 7 }, if pocket then 2.5 else 4)
			local k = Ui.key({
				Name = "Buy" .. i, Parent = slot, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then -8 else -16), Size = UDim2.fromOffset(w - 2 * inset, 68),
				text = "...", variant = "off", textSize = if pocket then 20 else 30, font = F.key, ZIndex = 4,
				onClick = function()
					if Players.LocalPlayer:GetAttribute("TestingSalon") then -- to look at: nothing is for sale in there
						keys[i].label.Text = "TEST ONLY"
						return
					end
					Lobby.hint("prompt", "cash")
					MarketplaceService:PromptProductPurchase(Players.LocalPlayer, pack.product)
				end,
			})
			keys[i] = k
			k.rate = Ui.text({ Name = "Rate", Parent = amount.Parent, Text = if i == 1 then "BASE RATE" else "", FontFace = F.key, TextSize = if pocket then 13 else 22, TextColor3 = if i == 1 then C.quote else C.white, BackgroundColor3 = C.tealLo, ZIndex = 7 }, { Ui.corner(UDim.new(0.5, 0)), Ui.pad(if pocket then 3 else 8, 0) })
			if pocket then
				amount.Position, amount.Size = UDim2.new(0, d + 1, 0.5, -34), UDim2.new(1, -d - 1, 0, 34)
				k.rate.Position, k.rate.Size = UDim2.new(0, d + 3, 0.5, 6), UDim2.new(1, -d - 6, 0, 22)
			else
				amount.AnchorPoint, amount.Position, amount.Size = Vector2.new(0, 1), UDim2.new(0, 0, 1, -132), UDim2.new(1, 0, 0, 56)
				k.rate.AnchorPoint, k.rate.Position, k.rate.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -96), UDim2.fromOffset(176, 32)
			end
			Ui.fitTranslation(k.rate, { Size = k.rate.Size }) -- (it had no size when it was made)
			Ui.lift(k.button, art)
			Ui.pop(holder, 0.8, i * 0.05)
			-- The best rate of the prices this player sees (Config.cashValue): a gold card that stands above the others.
			function k.crown()
				if holder:FindFirstChild("Best") then
					return
				end
				slot.BackgroundColor3, window.BackgroundColor3 = C.star, C.note
				local up = if pocket then 8 else 18 -- the room its ribbon takes
				Ui.tw(holder, 0.35, { Size = UDim2.fromOffset(w, h + up) }, Ui.BACK)
				name.Position += UDim2.fromOffset(0, up - 2)
				window.Position += UDim2.fromOffset(0, up)
				window.Size -= UDim2.fromOffset(0, up)
				for _, bar in shine:GetChildren() do
					bar.BackgroundColor3 = C.star
				end
				loop(shine, TweenInfo.new(16, Ui.LIN, Ui.OUT, -1), { Rotation = 360 })
				local tab, plate = Ui.card({ Name = "Best", Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, if pocket then -28 else -16, 0, if pocket then 22 else 36), color = C.stamp, corner = 8, shadow = 3, ZIndex = 8 })
				Ui.text({ Parent = plate, Size = UDim2.fromScale(1, 1), Text = "BEST VALUE", FontFace = F.rubber, TextSize = if pocket then 15 else 22, TextColor3 = C.white, ZIndex = 9 })
				Ui.pop(tab, 0.4)
			end
		end
		local gw = if pocket then 190 else 250 -- SEND A GIFT (client/HudGift): passes and cash for somebody else
		local Starter = require(script.Parent:WaitForChild("HudStarter"))
		local footnote
		local function starter()
			if not footnote.Parent or root:FindFirstChild("Starter", true) then
				return
			end
			local plugs = root:FindFirstChild("BuyPlugs", true) -- (one place for the two)
			if plugs then
				plugs:Destroy()
			else
				footnote.Size -= UDim2.fromOffset(gw + 12, 0)
			end
			Ui.key({
				Name = "Starter", Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -x - gw - 12, 1, if pocket then -8 else -10), Size = UDim2.fromOffset(gw, if pocket then 68 else 56),
				text = "STARTER PACK", variant = "paper", textSize = if pocket then 17 else 22, font = F.key, ZIndex = 4,
				onClick = function()
					api.close()
					Starter.open()
				end,
			})
		end
		footnote = Ui.text({
			Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, x, 1, if pocket then -18 else -12), Size = UDim2.new(1, -2 * x - gw - 12, 0, if pocket then 40 else 52), TextWrapped = true,
			Text = "Extra cash per Robux compared with the Tip Jar. You can also earn cash by playing.",
			TextSize = if pocket then 16 else 22, TextColor3 = C.muted, ZIndex = 3,
		})
		Ui.key({
			Name = "Gift", Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -x, 1, if pocket then -8 else -10), Size = UDim2.fromOffset(gw, if pocket then 68 else 56),
			text = "SEND A GIFT", variant = "paper", textSize = if pocket then 17 else 22, font = F.key, ZIndex = 4,
			onClick = function()
				if Players.LocalPlayer:GetAttribute("TestingSalon") then
					footnote.Text = "Gifts are off in a test slot."
					return
				end
				api.close()
				require(script.Parent:WaitForChild("HudGift")).open()
			end,
		})
		local function plugs()
			local price = footnote.Parent and not root:FindFirstChild("Starter", true) and not root:FindFirstChild("BuyPlugs", true) and NosePlugs.price(function() end)
			if not price then
				return
			end
			footnote.Size -= UDim2.fromOffset(gw + 12, 0)
			local k = Ui.key({
				Name = "BuyPlugs", Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -x - gw - 12, 1, if pocket then -8 else -10), Size = UDim2.fromOffset(gw, if pocket then 68 else 56),
				text = NosePlugs.words(price), variant = "paper", textSize = if pocket then 17 else 22, font = F.key, ZIndex = 4,
				onClick = function()
					api.close()
					NosePlugs.buy()
				end,
			})
			k.label.AutoLocalize = false
			Ui.fitLabel(k.label)
			PassKeys.offered("nosePlugs")
		end
		if Starter.offered(starter) then
			starter()
		elseif NosePlugs.price(plugs) then
			plugs()
		end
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
