-- The leaderboards, opened from the title screen. server/Meta keeps them; this asks for one and lists it.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MetaConfig = require(Shared:WaitForChild("MetaConfig"))
local Net = require(Shared:WaitForChild("Net"))
local Stylist = require(Shared:WaitForChild("Stylist"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local PLUS = utf8.char(0xE003) -- the Roblox Plus sign in Roblox's own fonts
local Boards = {}

local TABS = {
	{ id = "daily", name = "TODAY", about = "Money made today. It starts over at midnight UTC.", show = Ui.money },
	{ id = "time", name = "PLAYED", about = "Longest time with the shop open.", show = Stylist.duration },
	{ id = "earned", name = "MONEY", about = "Most money ever made.", show = Ui.money },
	{ id = "served", name = "CUSTOMERS", about = "Most customers ever served.", show = tostring },
	{ id = "rating", name = "RATING", about = "Best average stars, from 50 customers up.", show = function(v: number): string
		local rating, served = MetaConfig.boardRating(v)
		return string.format("%.2f ★  (%d)", rating, served)
	end },
}

-- Gold, silver, bronze: the row's two colours (they run along it) and its rosette.
local rgb = Color3.fromRGB
local PODIUM = {
	{ low = rgb(255, 190, 40), high = rgb(255, 244, 170), medal = rgb(255, 200, 61) },
	{ low = rgb(172, 186, 210), high = rgb(246, 249, 255), medal = rgb(214, 223, 236) },
	{ low = rgb(222, 140, 84), high = rgb(255, 216, 180), medal = rgb(232, 154, 98) },
}

local shade = nil
function Boards.up(): boolean
	return shade ~= nil and shade.Parent ~= nil
end

local function ask(kind: string, friends: boolean)
	local ok, list, why = pcall(function()
		return Net.get().Op.Parent:WaitForChild("MetaRequest", 10):InvokeServer("board", kind, friends)
	end)
	if not ok then
		return nil, "Couldn't reach the salon"
	end
	return list, why
end

-- One player: rank, picture, display name over @username, score. `tap`: the least size of a key on this paper. Returns the tween that runs the podium's colours.
local function place(list: Instance, i: number, e, score: string, tap: number): Tween?
	local me, metal = e.id == Players.LocalPlayer.UserId, PODIUM[i]
	local high = math.max(if metal then 58 else 52, if e.plus then tap else 0)
	local row = Ui.frame({ Name = "Row" .. i, Parent = list, LayoutOrder = i, Size = UDim2.new(1, -14, 0, high), BackgroundColor3 = if metal then C.white elseif me then C.note else C.wax, ZIndex = 73 }, {
		Ui.corner(12), if me then Ui.stroke(4, C.glove) elseif metal then Ui.stroke(3) else Ui.stroke(2, C.paper2),
	})
	local run = nil
	if metal then
		local colours = ColorSequence.new({ ColorSequenceKeypoint.new(0, metal.low), ColorSequenceKeypoint.new(0.5, metal.high), ColorSequenceKeypoint.new(1, metal.low) })
		local shine = Ui.new("UIGradient", { Parent = row, Color = colours, TileMode = Enum.GradientTileMode.Repeat })
		if not GuiService.ReducedMotionEnabled then -- one whole width a round: it ends where it began
			run = TweenService:Create(shine, TweenInfo.new(3, Ui.LIN, Ui.OUT, -1), { Offset = Vector2.new(1, 0) });
			(run :: Tween):Play()
		end
		for _, side in { -1, 1 } do -- the rosette's two ribbons
			Ui.frame({ Parent = row, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0, 31 + side * 8, 0.5, 4), Size = UDim2.fromOffset(11, 20), Rotation = side * -16, BackgroundColor3 = C.stamp, ZIndex = 74 }, { Ui.corner(2), Ui.stroke(2) })
		end
		Ui.burst(row, 44, metal.medal, UDim2.new(0, 31, 0.5, -4), Vector2.new(0.5, 0.5), 75)
	end
	Ui.text({ Name = "Rank", AutoLocalize = false, Parent = row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 31, 0.5, if metal then -4 else 0), Size = UDim2.fromOffset(48, 30), Text = tostring(i), FontFace = if metal then F.comic else F.key, TextSize = if metal then 24 else 20, TextColor3 = if metal then C.ink else C.muted, ZIndex = 78 })
	local px = if metal then 46 else 40
	Ui.new("ImageLabel", { Name = "Face", Parent = row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 88, 0.5, 0), Size = UDim2.fromOffset(px, px), BackgroundColor3 = C.paper2, Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.max(1, e.id)), ZIndex = 74 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(if metal then 3 else 2) })
	local handle = (if e.username then "@" .. e.username else "") .. (if me then "  " .. Ui.translate("(you)") else "")
	local two = handle ~= "" -- (a username that could not be looked up leaves no gap)
	local take = if e.plus then 306 + tap else 310 -- (a long name is cut short sooner, to leave the Plus sign room before the score)
	local who = Ui.text({ Name = "Who", AutoLocalize = false, Parent = row, Position = UDim2.new(0, 124, if two then 0.5 else 0, if two then -26 else 0), Size = UDim2.new(1, -take, if two then 0 else 1, if two then 28 else 0), Text = e.name, FontFace = F.key, TextSize = 21, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, ZIndex = 74 })
	local at = Ui.text({ Name = "Handle", AutoLocalize = false, Parent = row, Position = UDim2.new(0, 124, 0.5, 0), Size = UDim2.new(1, -310, 0, 24), Text = handle, TextSize = 16, TextColor3 = if metal then C.quote else C.muted, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = LEFT, ZIndex = 74 })
	if e.plus then -- right after the display name, however long it is; tapped, it offers Plus to whoever is looking
		local sign = Ui.new("TextButton", { Name = "Plus", AutoLocalize = false, Parent = row, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(tap, high), BackgroundTransparency = 1, Text = "", ZIndex = 75 })
		Ui.text({ AutoLocalize = false, Parent = sign, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, if two then -12 else 0), Size = UDim2.fromOffset(26, 26), Text = PLUS, FontFace = F.key, TextSize = 21, TextXAlignment = LEFT, ZIndex = 75 })
		local function beside()
			local scale = row.AbsoluteSize.Y / high -- TextBounds is in screen pixels, a phone's paper is scaled
			if scale > 0 then
				sign.Position = UDim2.new(0, 124 + math.ceil(who.TextBounds.X / scale), 0.5, 0)
			end
		end
		who:GetPropertyChangedSignal("TextBounds"):Connect(beside)
		row:GetPropertyChangedSignal("AbsoluteSize"):Connect(beside)
		beside()
		sign.Activated:Connect(function()
			if not Players.LocalPlayer.HasRobloxSubscription then
				MarketplaceService:PromptRobloxSubscriptionPurchase(Players.LocalPlayer)
			end
		end)
	end
	Ui.text({ Name = "Score", AutoLocalize = false, Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 166, 1, 0), Text = score, FontFace = F.till, TextSize = if metal then 23 else 20, TextXAlignment = RIGHT, ZIndex = 74 })
	return run
end

function Boards.open(parent: Instance, pocket: boolean)
	if Boards.up() then
		return
	end
	local wide, high = if pocket then 660 else 740, if pocket then 366 else 640 -- a phone's paper is 396 high (Phone.paper): this leaves an edge above and below
	local key = if pocket then math.ceil(44 / Phone.paper((parent :: GuiObject).AbsoluteSize)) else 48 -- 44 pt on any phone, no bigger
	local head = if pocket then 8 else 14
	local tabsAt = head + key + (if pocket then 6 else 12)
	local listAt = tabsAt + key + 10
	local aside = key + 216 -- the cross and FRIENDS ONLY, top right
	shade = Ui.frame({ Name = "Boards", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400), BackgroundColor3 = C.ink, BackgroundTransparency = 0.35, Active = true, ZIndex = 100 })
	local mine = shade
	local cardGui = Players.LocalPlayer.PlayerGui:FindFirstChild("StylistCard") -- its MY CARD key is on a layer above this one
	if cardGui then
		cardGui.Enabled = false
	end
	local _, face = Ui.card({ Name = "BoardsCard", Parent = shade, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(wide, high), corner = 12, shadow = 6, ZIndex = 101 })
	Ui.text({ Parent = face, Position = UDim2.fromOffset(24, head - 2), Size = UDim2.fromOffset(300, 32), Text = "LEADERBOARDS", FontFace = F.print, TextSize = if pocket then 28 else 32, TextXAlignment = LEFT, ZIndex = 72 })
	local about = Ui.fitLabel(Ui.text({ Name = "About", Parent = face, Position = UDim2.fromOffset(24, head + 30), Size = UDim2.new(1, -24 - aside, 0, tabsAt - head - 32), Text = "", TextSize = 17, TextColor3 = C.muted, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 72 }))
	local rank = Ui.plate({ Name = "MyRank", AutoLocalize = false, Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -aside, 0, head), Size = UDim2.fromOffset(0, 26), Text = "", FontFace = F.key, TextSize = 16, Visible = false, ZIndex = 72 })
	local list = Ui.new("ScrollingFrame", { Name = "Rows", Parent = face, Position = UDim2.fromOffset(20, listAt), Size = UDim2.new(1, -34, 1, -listAt - 10), BackgroundTransparency = 1, BorderSizePixel = 0, Active = true, ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 8, ScrollBarImageColor3 = C.ink, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 72 }, { Ui.list(8), Ui.pad(4, 4, 0, 4) }) -- (padded: a scrolling list cuts its rows' outlines off)

	local function words(text: string)
		Ui.text({ Name = "Words", Parent = list, LayoutOrder = 2, Size = UDim2.new(1, -12, 0, 44), Text = text, TextSize = 20, TextColor3 = C.muted, TextWrapped = true, ZIndex = 73 })
	end

	local tabs, asked, runs = {}, 0, {}
	local shown, friends = TABS[1], false -- the board on the paper; only you and your friends on it
	local function still() -- an endless tween outlives its row
		for _, run in runs do
			run:Cancel()
		end
		table.clear(runs)
	end
	local function pick(tab)
		asked += 1
		shown = tab
		local token = asked
		about.Text, rank.Visible = tab.about, false
		for _, t in tabs do
			t.key.face.BackgroundColor3 = if t.tab == tab then C.glove else C.white
		end
		still()
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		list.CanvasPosition = Vector2.zero
		words("Fetching the board...")
		task.spawn(function()
			local rows, why = ask(tab.id, friends)
			if token ~= asked or not mine.Parent then
				return
			end
			list:FindFirstChild("Words"):Destroy()
			if type(rows) ~= "table" then
				words(if why == "offline" then "Leaderboards appear in the published game." else why or "Unavailable right now.")
				return
			elseif friends and (#rows == 0 or #rows == 1 and rows[1].id == Players.LocalPlayer.UserId) then
				words("None of your friends are on this board yet. Invite them!")
				Ui.key({ Name = "InviteFriends", Parent = list, Size = UDim2.fromOffset(240, key), text = "INVITE FRIENDS", font = F.key, textSize = 18, ZIndex = 74, onClick = HudLobby.friends }).button.LayoutOrder = 3
			elseif #rows == 0 then
				words("No one yet. Be the first!")
			end
			for i, e in rows do
				table.insert(runs, place(list, i, e, tab.show(e.value), key))
				if e.id == Players.LocalPlayer.UserId then
					rank.Text, rank.Visible = Ui.format("MyRank", "YOU: #%d", i), true
				end
			end
			Ui.cascade(list)
		end)
	end

	local only, tick
	only = Ui.key({ Name = "FriendsOnly", Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -key - 34, 0, head), Size = UDim2.fromOffset(172, key), text = "FRIENDS ONLY", font = F.key, textSize = 16, variant = "paper", ZIndex = 76, onClick = function()
		friends = not friends
		tick.Visible, only.face.BackgroundColor3 = friends, if friends then C.glove else C.white
		pick(shown)
	end })
	only.face.BackgroundColor3 = C.white
	only.label.Position, only.label.Size = UDim2.fromOffset(41, 0), UDim2.new(1, -46, 1, 0)
	Ui.fitLabel(only.label)
	tick = Ui.glyph(Ui.frame({ Parent = only.face, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C.white, ZIndex = 79 }, { Ui.corner(6), Ui.stroke(3) }), "tick", 18, C.ink, nil, 80)
	tick.Visible = false

	local pitch = (wide - 40) / #TABS
	for i, tab in TABS do
		local made = Ui.key({ Name = tab.id, Parent = face, Position = UDim2.fromOffset(24 + (i - 1) * pitch, tabsAt), Size = UDim2.fromOffset(pitch - 8, key), text = tab.name, font = F.key, textSize = 16, variant = "paper", ZIndex = 74, onClick = function()
			pick(tab)
		end })
		made.label.Position, made.label.Size = UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0)
		Ui.fitLabel(made.label) -- (one word: never broken in two where the small print is kept readable)
		table.insert(tabs, { tab = tab, key = made })
	end

	local function close()
		mine:Destroy()
	end
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.X then
			close()
		end
	end)
	shade.Destroying:Connect(function() -- closed, or the title was rebuilt under it
		asked += 1
		conn:Disconnect()
		still()
		if cardGui then
			cardGui.Enabled = true
		end
	end)
	local shut = Ui.key({ Name = "Close", Parent = face, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, head), Size = UDim2.fromOffset(key, key), variant = "paper", ZIndex = 76, onClick = close })
	Ui.glyph(shut.face, "cross", 20, C.ink, nil, 80)
	PadFocus.menu(shade, close, tabs[1].key.button)
	pick(TABS[1])
end

return Boards
