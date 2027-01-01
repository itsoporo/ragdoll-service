-- Update 1: the player-facing changes since the last published build (410), all on one card.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local C, F = Ui.C, Ui.F
local News = {}

local COLUMNS = {
	{ "NEW", C.teal, { "Fringe's supply van: buy tools after closing", "Lost things in hair, even round the back", "A spray bottle beside the scissors",
		"HOLD HEAD button on PC", "The shift pauses when everyone is away", "Hosts can remove a guest" } },
	{ "BETTER", C.star, { "Mud masks dry 50% faster", "Peel masks and strips from where you grab", "The camera lifts to show what's in the hair",
		"Decorating grid stops at doors and windows", "Short on cash? The shop offers the right pack", "OPEN ALL for several gift boxes" } },
}

-- An "i" key beside the gift key (client/HudStaff places that one the same way).
function News.mount(canvas, root, pocket)
	local px, mid = UDim2.fromOffset, Vector2.new(0.5, 0.5)
	local side = if pocket then 68 else 72
	local key = Ui.key({ Name = "WhatsNew", Parent = if pocket then canvas else root, AnchorPoint = Vector2.new(0, 1),
		Position = if pocket then px(203, 348) else UDim2.new(0, 324, 1, -36), Size = px(side, side), ZIndex = 88 })
	-- Drawn, not typed: the comic face has capitals only, so an "i" came out as a bare bar.
	local disc = if pocket then 44 else 48
	local badge = Ui.circle(key.face, disc, C.paper, UDim2.fromScale(0.5, 0.5), 3, 92)
	Ui.circle(badge, 10, C.ink, UDim2.fromScale(0.5, 0.25), 0, 93)
	Ui.frame({ Parent = badge, AnchorPoint = mid, Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.new(0, 10, 0.44, 0),
		BackgroundColor3 = C.ink, ZIndex = 93 }, { Ui.corner(UDim.new(0.5, 0)) })

	local shade, holder, cardGui, wasEnabled
	local function close()
		if not shade then return end
		if not GuiService.ReducedMotionEnabled then -- the paper shrinks away by itself; the menu is gone at once
			local paper = holder
			paper.Interactable, paper.Parent = false, root
			Ui.tw(Ui.scaleOf(paper), 0.16, { Scale = 0 }, Ui.QUAD, Ui.IN)
			task.delay(0.2, paper.Destroy, paper)
		end
		shade:Destroy()
		shade = nil
		if cardGui and cardGui.Parent then cardGui.Enabled = wasEnabled end
	end
	local function open()
		if shade then return end
		cardGui = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("StylistCard")
		if cardGui then
			wasEnabled = cardGui.Enabled
			cardGui.Enabled = false
		end
		shade = Ui.frame({ Name = "NewsShade", Parent = root, AnchorPoint = mid, Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 400, 1, 400), BackgroundColor3 = C.ink, BackgroundTransparency = 0.32, Active = true, ZIndex = 100 })
		local width, height = if pocket then 654 else 880, if pocket then 366 else 540
		local pad, shutSide = if pocket then 14 else 30, if pocket then 68 else 60 -- (44 points on the smallest phone)
		local face
		holder, face = Ui.card({ Name = "News", Parent = shade, AnchorPoint = mid, Position = UDim2.fromScale(0.5, 0.5),
			Size = px(width, height), corner = 18, shadow = 7, ZIndex = 101 })
		local function label(pos, size, font, pt, color, text)
			local l = Ui.text({ Parent = face, Position = pos, Size = size, FontFace = font, Text = text, TextSize = pt,
				TextColor3 = color, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 103 })
			Ui.fitLabel(l)
			return l
		end
		label(px(pad, pad), px(width - shutSide - 3 * pad, shutSide), F.comic, if pocket then 34 else 52, C.ink, "UPDATE 1").Name = "Heading"
		local shut = Ui.key({ Name = "CloseNews", Parent = face, Position = px(width - shutSide - pad, pad), Size = px(shutSide, shutSide),
			variant = "paper", ZIndex = 104, onClick = close })
		Ui.glyph(shut.face, "cross", if pocket then 27 else 24, C.ink, nil, 108)
		local top, head = pad * 2 + shutSide, if pocket then 24 else 36
		local wide, line = (width - 3 * pad) / 2, (height - top - head - pad) / 6
		for i, column in COLUMNS do
			local x = pad + (i - 1) * (wide + pad)
			label(px(x, top), px(wide, head), F.key, if pocket then 19 else 28, C.tealLo, column[1])
			for n, note in column[3] do
				local y = top + head + (n - 1) * line
				Ui.circle(face, if pocket then 8 else 11, column[2], px(x + 6, y + line / 2), 2, 103)
				label(px(x + 20, y), px(wide - 20, line), F.body, if pocket then 17 else 24, C.ink, note)
			end
		end
		PadFocus.menu(shade, close, shut.button)
		Ui.pop(holder)
	end
	key.button.Activated:Connect(open)
	local function keyboard(kc)
		if kc == Enum.KeyCode.X then close() end
	end
	return { button = key.button, up = function() return shade ~= nil end, close = close, key = keyboard }
end

return News
