-- HudStay: the playtime gift, a card at the end of the row of keys at the top right: the golden box, the cash in it and the time until it opens
-- (server/Daily keeps both: player attributes "StayAt" and "StayCash"). Dark and still while it waits. Ready, the card is gold, says CLAIM and hops
-- now and then; a press lifts the lid, the cash flies to the wallet and it is gone until tomorrow.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Net = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local PadLayout = require(script.Parent:WaitForChild("PadLayout"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local HudStay = {}
local C, MID = Ui.C, Vector2.new(0.5, 0.5)

-- Returns update(show), for every frame: show = nothing else is up that wants the player.
function HudStay.new(root: Instance, pocket: boolean)
	local px = UDim2.fromOffset
	-- a phone has no room beside the box (the customer's head): there the words stand under it
	local b = Ui.new("TextButton", { Name = "StayGift", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -205, 0, 6) else UDim2.new(1, -366, 0, PadLayout.headerY - 3), Size = if pocket then px(56, 70) else px(184, 74), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, Visible = false, ZIndex = 4 })
	local card = Ui.frame({ Name = "Card", Parent = b, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, ZIndex = 4 }, { Ui.corner(if pocket then 12 else 20), Ui.stroke(if pocket then 2 else 4) })
	local size = if pocket then 38 else 68
	local box = Ui.frame({ Name = "Gift", Parent = card, AnchorPoint = MID, Position = if pocket then UDim2.new(0.5, 0, 0, 18) else px(40, 36), Size = px(size, size), ZIndex = 5 })
	Art.put({ Parent = box, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, "gift_gold", function(o)
		Ui.frame({ Parent = o, Position = UDim2.fromScale(0.12, 0.3), Size = UDim2.fromScale(0.76, 0.62), BackgroundColor3 = C.star, ZIndex = 6 }, { Ui.corner(4), Ui.stroke(2) })
	end)
	local lid = Art.put({ Name = "Lid", Parent = box, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 7 }, "gift_gold_lid")
	local function words(name: string, x: number, y: number, w: number, h: number, textSize: number): TextLabel
		return Ui.fitLabel(Ui.comic({ Name = name, Parent = card, AnchorPoint = MID, Position = px(x, y), Size = px(w, h), AutoLocalize = false, Text = "", TextSize = textSize, ZIndex = 12 }, if pocket then 2 else 3))
	end
	local amount = if pocket then words("Amount", 28, 41, 54, 21, 21) else words("Amount", 126, 27, 108, 40, 40)
	local time = if pocket then words("Time", 28, 59, 52, 16, 15) else words("Time", 126, 56, 104, 26, 26)
	local dot = Ui.circle(card, if pocket then 16 else 24, C.stamp, UDim2.new(1, -3, 0, 3), 2, 13)
	dot.Name = "Dot"
	Ui.tip(b, "Playtime gift", "Play 15 minutes a day and it is yours.")

	local ready, busy, was, had, seen, since = false, false, nil, nil, false, 0
	local lidAt, swell = lid.Position, Ui.scaleOf(card)
	b.Activated:Connect(function()
		if not ready or busy then
			return
		end
		busy = true
		Ui.sfx("grab", 0.25, 1.5)
		task.spawn(function()
			local ok, cash = pcall(function()
				return Net.get().Daily:InvokeServer("stay")
			end)
			if ok and type(cash) == "number" and b.Parent then
				Ui.sfx("suction_pop", 0.6, 1.1)
				Ui.sfx("register", 0.6)
				require(script.Parent:WaitForChild("Reward")).collect("coin", box, cash)
				amount.Text, time.Visible, dot.Visible, b.Selectable = "+" .. Ui.money(cash), false, false, false
				if not GuiService.ReducedMotionEnabled then
					Ui.tw(lid, 0.4, { Position = UDim2.fromScale(1.2, -0.7), Rotation = 130 })
					Ui.tw(Ui.scaleOf(box), 0.4, { Scale = 0 }, Ui.QUAD, Ui.IN)
					Ui.pop(amount, 1.5)
				end
				task.wait(1.2) -- (the coins leave the card, and what it was can be read)
				if not GuiService.ReducedMotionEnabled then
					Ui.tw(swell, 0.16, { Scale = 0 }, Ui.QUAD, Ui.IN)
					task.wait(0.18)
				end
				b.Visible, seen = false, false
				lid.Position, lid.Rotation, Ui.scaleOf(box).Scale, swell.Scale, was, ready = lidAt, 0, 1, 1, nil, false -- (tomorrow's)
			end
			busy = false
		end)
	end)

	return function(show: boolean)
		local player = Players.LocalPlayer
		local at = player:GetAttribute("StayAt")
		b.Visible = show and (busy or at ~= nil)
		if not b.Visible or busy then
			return
		end
		if not seen then
			seen = true
			Ui.pop(card, 0.4)
		end
		local left = math.max(0, math.ceil(at - workspace:GetServerTimeNow()))
		local cash = player:GetAttribute("StayCash") or 0 -- (more after an upgrade)
		if left ~= was or cash ~= had then
			if left == 0 and not ready then
				since = os.clock()
				if was then -- (they saw it count down)
					Ui.sfx("ding", 0.5, 1.3)
				end
			end
			was, had, ready = left, cash, left == 0
			b.Selectable, dot.Visible, time.Visible = ready, ready, true -- (a pad stops here only for something to press)
			card.BackgroundColor3, card.BackgroundTransparency = if ready then C.star else C.ink, if ready then 0 else 0.12
			amount.Text, amount.TextColor3 = Ui.money(cash), if ready then C.white else C.star
			time.Text = if ready then Ui.translate("CLAIM") else string.format("%d:%02d", left // 60, left % 60)
			if not ready then
				box.Rotation, lid.Position = 0, lidAt
			end
		end
		if ready and not GuiService.ReducedMotionEnabled then
			local t = os.clock() - since
			local hop = if t % 3 < 0.35 then math.sin(t % 3 * 9) else 0
			box.Rotation = 9 * hop * math.sin(t * 38)
			lid.Position = lidAt - UDim2.fromScale(0, 0.12 * hop)
			swell.Scale = 1 + 0.08 * hop
		end
	end
end

return HudStay
