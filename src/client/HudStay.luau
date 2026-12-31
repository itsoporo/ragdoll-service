-- HudStay: the playtime gift, a golden box at the end of the row of keys at the top right with the time until it opens (server/Daily keeps that time:
-- player attribute "StayAt"). Ready, it glows and hops; a press lifts the lid, its cash flies to the wallet and it is gone until tomorrow.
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
	local size = if pocket then 44 else 72
	local b = Ui.new("TextButton", { Name = "StayGift", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -206, 0, 6) else UDim2.new(1, -366, 0, PadLayout.headerY - 3), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, Visible = false, ZIndex = 4 })
	local glow = Ui.circle(b, size * 0.94, C.star, UDim2.fromScale(0.5, 0.5), 0, 4)
	local box = Ui.frame({ Name = "Gift", Parent = b, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.92, 0.92), ZIndex = 5 })
	Art.put({ Parent = box, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, "gift_gold", function(o)
		Ui.frame({ Parent = o, Position = UDim2.fromScale(0.12, 0.3), Size = UDim2.fromScale(0.76, 0.62), BackgroundColor3 = C.star, ZIndex = 6 }, { Ui.corner(4), Ui.stroke(2) })
	end)
	local lid = Art.put({ Name = "Lid", Parent = box, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 7 }, "gift_gold_lid")
	local time = Ui.comic({ Name = "Time", Parent = b, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromOffset(size + 4, size * 0.34), AutoLocalize = false, Text = "", TextSize = if pocket then 14 else 22, TextColor3 = C.white, ZIndex = 12 }, if pocket then 2 else 3)
	Ui.tip(b, "Playtime gift", "Play 15 minutes a day and it is yours.")

	local ready, busy, was = false, false, nil
	local lidAt = lid.Position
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
				require(script.Parent:WaitForChild("Reward")).collect("coin", b, cash)
				if not GuiService.ReducedMotionEnabled then
					Ui.tw(lid, 0.4, { Position = UDim2.fromScale(1.2, -0.7), Rotation = 130 })
					Ui.tw(Ui.scaleOf(box), 0.4, { Scale = 0 }, Ui.QUAD, Ui.IN)
					task.wait(0.42)
				end
				b.Visible = false
				lid.Position, lid.Rotation, Ui.scaleOf(box).Scale = lidAt, 0, 1 -- (tomorrow's)
			end
			busy = false
		end)
	end)

	return function(show: boolean)
		local at = Players.LocalPlayer:GetAttribute("StayAt")
		b.Visible = show and (busy or at ~= nil)
		if not b.Visible or busy then
			return
		end
		local left = math.max(0, math.ceil(at - workspace:GetServerTimeNow()))
		if left ~= was then
			was, ready = left, left == 0
			b.Selectable, glow.Visible, time.Visible = ready, ready, not ready -- (a pad stops here only for something to press)
			time.Text = string.format("%d:%02d", left // 60, left % 60)
			if not ready then
				box.Rotation, lid.Position = 0, lidAt
			end
		end
		if ready and not GuiService.ReducedMotionEnabled then
			local t = os.clock()
			local hop = math.max(0, math.sin(t * 9)) * (if t % 2.4 < 0.7 then 1 else 0)
			box.Rotation = 7 * hop * math.sin(t * 38)
			lid.Position = lidAt - UDim2.fromScale(0, 0.12 * hop)
			glow.BackgroundTransparency = 0.45 + 0.25 * math.sin(t * 4)
		end
	end
end

return HudStay
