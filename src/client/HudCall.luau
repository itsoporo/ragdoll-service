-- What is drawn over the two phones (client/Callers): each caller's line in a bubble over their phone, which half of the screen is which
-- answer, and how long they wait. The gloves, the phones and the clock are not in here.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local px = UDim2.fromOffset
local MID = Vector2.new(0.5, 0.5)
local K = Enum.KeyCode
local AT = { 0.24, 0.76 } -- across the screen: over the phones (Shared.CallMotion)

local HudCall = {}

-- H: {lines = {left, right}, snub = whose line this was hung up on last time (1, 2 or nil), secs, pick(i), look(i or nil)}. One at a time.
function HudCall.open(H)
	local gui = Ui.new("ScreenGui", {
		Name = "SalonCall", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, ClipToDeviceSafeArea = false,
		DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local root = Ui.frame({ Name = "Call", Parent = gui, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local function fit()
		local area = gui.AbsoluteSize
		local scale = math.clamp(math.min(area.X / 1000, area.Y / 560), 0.72, 1.4)
		root.Size = px(area.X / scale, area.Y / scale)
		Ui.scaleOf(root).Scale = scale
	end
	local pref = UserInputService.PreferredInput
	local touch, pad = pref == Enum.PreferredInput.Touch, pref == Enum.PreferredInput.Gamepad
	local none = Ui.frame({ Name = "Selected", Parent = gui, Visible = false }) -- (the bubble shows what a pad is on; a ring round half the screen does not)

	-- half the screen each, wider than it: a tap beside the notch counts too
	local halves = {}
	for i = 1, 2 do
		local b = Ui.new("TextButton", { Name = if i == 1 then "PhoneLeft" else "PhoneRight", Parent = gui, AnchorPoint = Vector2.new(2 - i, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.5, 200, 1, 400), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, SelectionImageObject = none, ZIndex = 1 })
		b.Activated:Connect(function()
			H.pick(i)
		end)
		for event, on in { MouseEnter = true, SelectionGained = true, MouseLeave = false, SelectionLost = false } do
			b[event]:Connect(function()
				H.look(if on then i else nil)
			end)
		end
		halves[i] = b
	end
	halves[1].NextSelectionRight, halves[2].NextSelectionLeft = halves[2], halves[1]

	local ring = Ui.fitLabel(Ui.comic({ Name = "Ring", Parent = root, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.22), Size = px(480, 90), Text = "RING RING!", TextSize = 74, TextColor3 = C.star, ZIndex = 4 }, 5))
	Ui.pop(ring, 0.4)
	local ask = Ui.frame({ Name = "Ask", Parent = root, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.72), Size = px(236, 84), Visible = false, ZIndex = 4 })
	Ui.fitLabel(Ui.comic({ Parent = ask, Size = px(236, 46), Text = if touch then "TAP A PHONE!" else "PICK A PHONE!", TextSize = 34, ZIndex = 4 }, 4))
	local track = Ui.frame({ Name = "Time", Parent = ask, Position = px(18, 54), Size = px(200, 18), BackgroundColor3 = C.ink, ZIndex = 4 }, { Ui.corner(9), Ui.stroke(3) })
	local fill = Ui.frame({ Name = "Fill", Parent = track, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.ZONE.green, ZIndex = 5 }, { Ui.corner(9) })

	local bubbles = {}
	local function bubble(i: number)
		-- it grows up from the top of the phone
		local holder, face = Ui.card({ Name = "Bubble" .. i, Parent = root, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(AT[i], 0.3), Size = UDim2.new(0.43, 0, 0, 88), color = C.white, corner = 18, shadow = 4, ZIndex = 5 })
		Ui.new("UISizeConstraint", { Parent = holder, MaxSize = Vector2.new(420, 88) })
		local tail = Ui.frame({ Name = "Tail", Parent = holder, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 1), Size = px(22, 22), Rotation = 45, BackgroundColor3 = C.white, ZIndex = 1 }, { Ui.stroke(3) })
		Ui.frame({ Name = "Join", Parent = face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 2), Size = px(28, 7), BackgroundColor3 = C.white, ZIndex = 2 })
		local words = Ui.fitLabel(Ui.text({ Name = "Words", Parent = face, AutoLocalize = false, Position = px(14, 8), Size = UDim2.new(1, -28, 1, -16), Text = Ui.dialogue(H.lines[i]), TextWrapped = true, TextSize = 28, ZIndex = 3 }))
		if H.snub == i then
			local tag = Ui.frame({ Name = "Snub", Parent = holder, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 14), Size = px(216, 30), BackgroundColor3 = C.stamp, ZIndex = 7 }, { Ui.corner(8), Ui.stroke(2) })
			Ui.fitLabel(Ui.text({ Parent = tag, Position = px(8, 2), Size = px(200, 26), Text = "You hung up on me!", FontFace = F.key, TextSize = 19, TextColor3 = C.white, ZIndex = 8 }))
		end
		if not touch then
			Ui.keycap(holder, if pad then (if i == 1 then K.ButtonL1 else K.ButtonR1) else tostring(i), UDim2.new(if i == 1 then 0 else 1, 0, 0, 0), nil, MID, 8)
		end
		return { holder = holder, face = face, words = words, tail = tail, at = holder.Position }
	end
	for i = 1, 2 do
		bubbles[i] = bubble(i)
		bubbles[i].holder.Visible = false
	end

	local ui = { gui = gui }
	-- Caller i has their phone open: what they say.
	function ui.says(i: number)
		bubbles[i].holder.Visible = true
		Ui.pop(bubbles[i].holder, 0.5)
		if i == 2 then
			ring.Visible, ask.Visible = false, true
			Ui.pop(ask, 0.6)
			if pad then
				GuiService.SelectedObject = halves[1]
			end
		end
	end
	-- Seconds left, and the one the pointer is on.
	function ui.time(left: number, on: number?)
		fill.Size = UDim2.fromScale(math.clamp(left / H.secs, 0.05, 1), 1)
		fill.BackgroundColor3 = if left < 2 then Ui.ZONE.red elseif left < 4 then Ui.ZONE.yellow else Ui.ZONE.green
		for i, b in bubbles do
			local color = if on == i then C.star else C.white
			b.face.BackgroundColor3, b.tail.BackgroundColor3 = color, color
			b.face.Join.BackgroundColor3 = color
		end
	end
	-- Other words in that bubble, nil = it goes.
	function ui.word(i: number, text: string?)
		local b = bubbles[i]
		b.holder.Visible = text ~= nil
		local tag = b.holder:FindFirstChild("Snub")
		if tag then
			tag:Destroy()
		end
		if text then
			b.words.Text = Ui.translate(text)
			Ui.pop(b.holder, 0.6)
		end
	end
	-- It is settled, one way or the other: nothing left to tap.
	function ui.closed()
		ring.Visible, ask.Visible = false, false
		ui.time(H.secs, nil)
		for i, b in halves do
			b.Visible = false
			local cap = bubbles[i].holder:FindFirstChild("Keycap")
			if cap then
				cap:Destroy()
			end
		end
	end
	-- A noise from behind, on that side.
	function ui.crash(i: number, text: string)
		local word = Ui.fitLabel(Ui.comic({ Name = "Crash", Parent = root, AnchorPoint = MID, Position = UDim2.fromScale(if i == 1 then 0.17 else 0.83, 0.4), Size = px(260, 84), Text = text, TextSize = 64, TextColor3 = C.star, ZIndex = 9 }, 5))
		Ui.pop(word, 0.3)
		task.delay(0.75, function()
			Ui.tw(word, 0.25, { TextTransparency = 1 })
			local line = word:FindFirstChildOfClass("UIStroke")
			if line then
				Ui.tw(line, 0.25, { Transparency = 1 })
			end
		end)
	end
	function ui.close()
		gui:Destroy()
	end

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	fit()
	return ui
end

return HudCall
