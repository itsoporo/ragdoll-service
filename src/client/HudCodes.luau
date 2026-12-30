-- HudCodes: promo codes, from the pause menu's CODES tile (client/HudPause). Only the server knows the codes (server/PromoCodes).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Sheet = require(script.Parent:WaitForChild("HudLobby")).sheet
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local HudCodes = {}
local busy = false

local function page(face, s)
	s.side.Text = "PROMO CODES"
	Sheet.words(face, "Type a code to redeem it.", 32, 98, 496, 34, 28)
	local typed = Ui.new("TextBox", { AutoLocalize = false, Name = "Typed", Parent = face, Selectable = true, Position = UDim2.fromOffset(32, 136), Size = UDim2.fromOffset(496, 80), BackgroundColor3 = C.white, BorderSizePixel = 0, Text = s.typed or "", PlaceholderText = Ui.translate("CODE"), PlaceholderColor3 = C.steel, ClearTextOnFocus = false, ClipsDescendants = true, FontFace = F.till, TextSize = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 32 else 44, TextColor3 = C.ink, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(4, C.gloveLo) })
	typed:GetPropertyChangedSignal("Text"):Connect(function()
		local t = string.sub(string.upper(typed.Text), 1, 20)
		if t ~= typed.Text then
			typed.Text = t
		end
		s.typed = t
	end)
	local function submit()
		if busy or typed.Text == "" then
			return
		end
		busy = true
		Sheet.tell("One moment...")
		task.spawn(function()
			local ok, done, why = pcall(function()
				return Net.get().Redeem:InvokeServer(typed.Text)
			end)
			busy = false
			if Sheet.current() ~= s then
				return
			end
			Sheet.tell(if ok then why or "That didn't work." else "Couldn't reach the salon. Try again!")
			if ok and done then
				typed.Text = ""
				Ui.sfx("whoosh", 0.5, 1.2)
			end
		end)
	end
	Sheet.keyboard(typed, face, s)
	typed.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)
	typed.ReturnPressedFromOnScreenKeyboard:Connect(submit)
	Sheet.key(face, "Redeem", "REDEEM", 32, 232, 496, 72, submit, nil, true)
	s.first = typed
end

-- done = back to whatever opened it.
function HudCodes.open(done: (() -> ())?)
	local s = Sheet.open("Codes", "CODES", page, { wide = 560, high = 360, onClose = done })
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		task.defer(s.first.CaptureFocus, s.first)
	end
end

return HudCodes
