-- HudBoombox: the boombox (game pass, server/Boombox). Its sheet (client/HudLobby's kind; opened from MUSIC in the House Rules) and the
-- salon's song as the server tells it: HudBoombox.song.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Music = require(script.Parent:WaitForChild("Music"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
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

local function page(face, s)
	s.side.Text = "GAME PASS"
	if PassKeys.has("boombox") then
		Sheet.words(face, "Type or paste the id of a sound.", 40, 116, 452, 40, 28)
		local typed = Ui.new("TextBox", { Name = "Typed", Parent = face, Selectable = true, Position = UDim2.fromOffset(42, 166), Size = UDim2.fromOffset(448, 112), BackgroundColor3 = C.white, BorderSizePixel = 0, Text = s.typed or "", PlaceholderText = "1837849285", PlaceholderColor3 = C.steel, ClearTextOnFocus = false, ClipsDescendants = true, FontFace = F.till, TextSize = 46, TextColor3 = C.ink, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(4, C.gloveLo) })
		Sheet.words(face, "Find sounds in Roblox's Creator Store. Some only work in their owner's games.", 40, 284, 452, 56, 24, { TextColor3 = C.muted })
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
		Sheet.key(face, "Play", "PLAY", 40, 352, 290, 88, submit, nil, true)
		Sheet.key(face, "Stop", "STOP", 346, 352, 146, 88, function()
			request(nil)
		end, "paper")
		s.first = typed
	else
		Sheet.words(face, "Your own music in the salon: play any sound Roblox lets this game use, by its id.", 40, 130, 452, 150, 30)
		local price = PassKeys.price("boombox", redraw)
		if price then
			Sheet.key(face, "Buy", "GET IT  " .. price, 40, 352, 452, 88, function()
				PassKeys.buy("boombox")
			end, nil, true)
		else
			Sheet.words(face, "It isn't on sale right now.", 40, 372, 452, 40, 26, { TextColor3 = C.muted })
		end
	end
	local note = Sheet.box(face, 540, 120, 508, 320, C.note)
	Sheet.words(note, if now then "Now playing" else "Everybody hears it", 26, 14, 456, 50, 36, { FontFace = F.pen })
	Sheet.words(note, if now then now.name .. "\nput on by " .. now.by else "The song plays for everyone in the salon, and for anyone who looks in.", 26, 70, 456, 106, 26, { TextTruncate = Enum.TextTruncate.AtEnd })
	Sheet.words(note, "Don't like it? Switch off \"Boombox songs\" in House Rules: only you stop hearing it.", 26, 190, 456, 110, 26)
end

function HudBoombox.open()
	sheet = Sheet.open("Boombox", "BOOMBOX", page)
	table.insert(sheet.conns, PassKeys.changed("boombox", redraw)) -- bought just now
	if PassKeys.has("boombox") and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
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
