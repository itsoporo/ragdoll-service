-- HudBoombox: the boombox (game pass, server/Boombox). Its sheet (client/HudLobby's kind; opened by ADD SONG in the House Rules) and the
-- salon's song as the server tells it: HudBoombox.song.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Music = require(script.Parent:WaitForChild("Music"))
local Sheet = require(script.Parent:WaitForChild("HudLobby")).sheet
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local HudBoombox = {}

local now = nil -- {id, name, by, uid}: what plays in the salon we see
local sheet = nil
local busy = false

local function redraw()
	if sheet and Sheet.current() == sheet then
		Sheet.fill()
	end
end

-- text = what to play, nil = stop; because = what to say instead of the server's answer.
local function request(text: string?, because: string?)
	if busy then
		return
	end
	local stream = Lobby.stream(Players.LocalPlayer.UserId)
	busy = true
	if not because then
		Sheet.tell("One moment...")
	end
	task.spawn(function()
		local ok, done, why = pcall(function()
			return Net.get().Request:InvokeServer("song", text, stream)
		end)
		busy = false
		if Lobby.stream(Players.LocalPlayer.UserId) ~= stream then return end
		Sheet.tell(because or if ok then why or "That didn't work." else "Couldn't reach the salon. Try again!")
	end)
end

-- Only opened by whoever has the pass (client/HudTitle's ADD SONG sells it to the others).
local function page(face, s)
	s.side.Text = "YOUR OWN SONG"
	-- the compact sheet's heights, else the full one's (a phone)
	local function at(compact: number, full: number): number
		return if s.wide then compact else full
	end
	Sheet.words(face, "Type or paste the id of a sound.", 32, at(98, 116), 496, 34, 28)
	local typed = Ui.new("TextBox", { AutoLocalize = false, Name = "Typed", Parent = face, Selectable = true, Position = UDim2.fromOffset(32, at(134, 166)), Size = UDim2.fromOffset(496, at(92, 112)), BackgroundColor3 = C.white, BorderSizePixel = 0, Text = s.typed or "", PlaceholderText = "1837849285", PlaceholderColor3 = C.steel, ClearTextOnFocus = false, ClipsDescendants = true, FontFace = F.till, TextSize = 46, TextColor3 = C.ink, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(4, C.gloveLo) })
	Sheet.words(face, "Find sounds in Roblox's Creator Store. Some only work in their owner's games.", 32, at(228, 284), 496, 52, 22, { TextColor3 = C.muted })
	typed:GetPropertyChangedSignal("Text"):Connect(function()
		s.typed = typed.Text -- (the page is drawn again when the song changes)
	end)
	local function submit()
		if typed.Text ~= "" then
			request(typed.Text)
		end
	end
	Sheet.keyboard(typed, face, s)
	typed.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)
	typed.ReturnPressedFromOnScreenKeyboard:Connect(submit)
	Sheet.key(face, "Play", "PLAY", 32, at(282, 352), 336, at(72, 88), submit, nil, true)
	Sheet.key(face, "Stop", "STOP", 380, at(282, 352), 148, at(72, 88), function()
		request(nil)
	end, "paper")
	s.first = typed
	-- under the keys on the compact sheet, beside them on the full one
	local note = if s.wide then Sheet.box(face, 32, 366, 496, 76, C.note) else Sheet.box(face, 556, 120, 492, 320, C.note)
	local description = Sheet.words(note, if now then Ui.format("Playing", "Now playing: %s (put on by %s)", now.name, now.by) else "Everybody in the salon hears it. Mute it for yourself with \"Boombox songs\" in House Rules.", 16, 4, if s.wide then 464 else 468, if s.wide then 68 else 200, if s.wide then 21 else 28, { AutoLocalize = not now, TextTruncate = Enum.TextTruncate.AtEnd })
	if not s.wide then
		description.Size = UDim2.fromOffset(460, 300)
		Ui.fitLabel(description)
	end
end

function HudBoombox.open()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	sheet = Sheet.open("Boombox", "BOOMBOX", page, if touch then nil else { wide = 560, high = 480 }) -- compact with keys and a mouse
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		task.defer(sheet.first.CaptureFocus, sheet.first)
	end
end

-- The salon's song, or nil. Only a client can tell that Roblox won't let the game play it: its owner's then takes it off for everybody.
function HudBoombox.song(song)
	now = song
	Music.song(song and song.id, function()
		if song == now and song.uid == Players.LocalPlayer.UserId then
			request(nil, "Roblox won't play that sound in this game. Try another!")
		end
	end)
	redraw()
end

return HudBoombox
