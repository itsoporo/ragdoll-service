-- One optional title gift. The prompt and any pending request outlive title rebuilds, never the other way round.
local Groups = game:GetService("GroupService")
local TeleportService = game:GetService("TeleportService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local HudStaff = {}
local refresh, busy, notice, joined, pending
local card -- the one on the title: what is in the gift flies out of it
local PERKS = "Perks: Staff gloves, +10% punch card"
local CHECK = "Check membership"
local ASKED = "GroupAsked" -- a teleport setting: lasts the visit, a trip to a friend's server included

local function copy()
	local gift, staff = player:GetAttribute("StaffGift"), player:GetAttribute("Staff")
	if busy then return nil, busy.text, "You can still play", "" end
	if gift == "wrapped" then
		return "open", "Open your group reward", notice or "$150, one time only", if staff then PERKS else "From Factorial Studios"
	end
	if player:GetAttribute("StaffError") then
		return "check", CHECK, notice or "Couldn't verify. Tap to retry.", "Factorial Studios"
	end
	if staff then
		if gift == "opened" then return nil, "Group reward claimed", "$150 one time, already yours", PERKS end
		return nil, "Wrapping your group reward...", PERKS, "Factorial Studios"
	end
	if staff == nil then return nil, "Checking membership...", "Factorial Studios", PERKS end
	if pending or joined then
		return "check", CHECK, notice or (if pending then "Waiting for group approval" else "Still syncing. Retry or rejoin the game."), "Factorial Studios"
	end
	return "join", if gift == "opened" then "Join our group for perks" else "Group reward: free $150",
		notice or (if gift == "opened" then "Group reward already claimed" else "Join Factorial Studios, one time"), PERKS
end

local function draw()
	if refresh then refresh() end
end

local function begin(text, seconds)
	local token = { text = text }
	busy, notice = token, nil
	draw()
	task.delay(seconds, function()
		if busy == token then
			busy, notice = nil, "Timed out. Tap to retry."
			draw()
		end
	end)
	return token
end

local function press(quiet: boolean?) -- quiet: nobody pressed, so a no or a failure leaves no words behind
	local action = copy()
	if not action or busy then return end
	if player:GetAttribute("TestingSalon") and action ~= "open" then -- (OwnerTools' made-up present opens; nobody joins or is looked up)
		notice = "Test salon: Roblox isn't asked."
		draw()
		return
	end
	if action == "join" then
		TeleportService:SetTeleportSetting(ASKED, true)
		local token = begin("Join Factorial Studios", 90)
		local ok, status = pcall(function() return Groups:PromptJoinAsync(game.CreatorId) end)
		if busy ~= token then return end
		local result = Enum.GroupMembershipStatus
		if not ok then
			notice = "Roblox is busy. Try again later."
		elseif status == result.Joined or status == result.AlreadyMember then
			joined, action = true, "check"
		elseif status == result.JoinRequestPending then
			pending, action = true, "check"
		else
			notice = "Join closed or unavailable"
		end
		if quiet and action == "join" then notice = nil end
	end
	if action ~= "join" then
		local token = begin(if action == "open" then "Opening..." else "Checking membership...", 16)
		local ok, status = pcall(function() return Net.get().Staff:InvokeServer(action) end)
		if busy ~= token then return end
		if not ok or status == "error" then
			notice = "Couldn't confirm. Tap to retry."
		elseif status == "wait" then
			notice = "Wait a few seconds, then retry."
		elseif status == "opened" then
			if card and card.Parent then
				require(script.Parent:WaitForChild("Reward")).collect("coin", card, 150)
			end
		end
	end
	busy = nil
	draw()
end

-- free(): nothing but the title is on screen. Two seconds of that and Roblox's join prompt comes up by itself, once a visit.
-- A gift button beside MY CARD (badge: something to get). It opens the card with the words; the card is what asks and opens.
function HudStaff.mount(canvas, root, pocket, boards, conns, free: () -> boolean, news)
	local px = UDim2.fromOffset
	local side = if pocket then 68 else 72 -- MY CARD's height (client/StylistCard)
	local icon = Ui.key({ Name = "StaffIcon", Parent = if pocket then canvas else root, AnchorPoint = Vector2.new(0, 1),
		Position = if pocket then px(127, 348) else UDim2.new(0, 240, 1, -36), Size = px(side, side), text = "", ZIndex = 88 })
	local w, h = if pocket then 278 else 644, if pocket then 68 else 166
	local shown, show = false, nil :: any
	local key = Ui.key({ Name = "StaffGift", Parent = canvas, Position = if pocket then px(16, 207) else px(68, 598),
		Size = px(w, h), variant = "paper", textSize = if pocket then 16 else 37, ZIndex = 88, onClick = function()
			if copy() or busy then
				press()
			else -- nothing left to do on it: a click puts it away
				shown = false
				show()
			end
		end })
	card = key.button
	-- The same two sprites as HudGifts, without loading the furniture and pet catalogues on the title.
	local function present(parent, at, size)
		local gift = Art.put({ Parent = parent, Position = at, Size = px(size, size), ZIndex = 90 },
			"gift_grand", function(o)
				Ui.frame({ Parent = o, Position = UDim2.fromScale(0.1, 0.38), Size = UDim2.fromScale(0.8, 0.56), BackgroundColor3 = Ui.C.glove, ZIndex = 90 }, { Ui.corner(4), Ui.stroke(2) })
				Ui.frame({ Parent = o, Position = UDim2.fromScale(0.42, 0.38), Size = UDim2.fromScale(0.16, 0.56), BackgroundColor3 = Ui.C.star, ZIndex = 91 })
			end)
		return Art.put({ Parent = gift, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 92 },
			"gift_grand_lid", function(o)
				Ui.frame({ Parent = o, Position = UDim2.fromScale(0.04, 0.25), Size = UDim2.fromScale(0.92, 0.23), BackgroundColor3 = Ui.C.star, ZIndex = 92 }, { Ui.corner(3), Ui.stroke(2) })
			end)
	end
	local lids = { present(key.face, px(h * 0.08, h * 0.1), h * 0.72), present(icon.face, px(side * 0.12, side * 0.08), side * 0.76) }
	local dot = Ui.circle(icon.button, if pocket then 16 else 22, Ui.C.stamp, UDim2.new(1, -4, 0, 4), 2, 93)
	local function line(label, y, height)
		label.Position, label.Size = UDim2.new(0, h * 0.85, y, 0), UDim2.new(1, -h * 0.95, height, 0)
		label.TextWrapped = false
		Ui.fitLabel(label)
		return label
	end
	line(key.label, 0.03, 0.36)
	local function small(y, color)
		return line(Ui.text({ Parent = key.face, FontFace = Ui.F.key, TextSize = if pocket then 13 else 27, TextColor3 = color, ZIndex = 91 }), y, 0.27)
	end
	local detail, perks = small(0.4, Ui.C.tealLo), small(0.69, Ui.C.ink)
	function show()
		local _, title, about, bonus = copy()
		local gift = player:GetAttribute("StaffGift")
		icon.button.Visible = gift ~= "disabled" -- (a test salon starts with that)
		key.button.Visible = icon.button.Visible and shown
		key.label.Text, detail.Text, perks.Text = title, about, bonus
		local opened = gift == "opened"
		dot.Visible = not opened
		for i, lid in lids do
			local up = if i == 1 then opened else shown -- (the button's own box is open while its card is out)
			lid.Position = UDim2.fromScale(0.5, if up then 0.3 else 0.5)
			lid.Rotation = if up then -12 else 0
		end
		boards.NextSelectionLeft = news -- the row: gift, "i" (client/HudNews), then the boards
		news.NextSelectionLeft = if icon.button.Visible then icon.button else nil
		news.NextSelectionRight, key.button.NextSelectionRight = boards, boards
		icon.button.NextSelectionRight = news
		local above = if key.button.Visible then key.button else nil
		icon.button.NextSelectionUp, news.NextSelectionUp, boards.NextSelectionUp = above, above, above
		key.button.NextSelectionDown = icon.button
	end
	table.insert(conns, icon.button.Activated:Connect(function()
		shown = not shown
		show()
	end))
	refresh = show
	for _, name in { "Staff", "StaffGift", "StaffError", "TestingSalon" } do
		table.insert(conns, player:GetAttributeChangedSignal(name):Connect(function()
			if player:GetAttribute("Staff") then joined, pending = nil, nil end
			notice = nil
			show()
		end))
	end
	table.insert(conns, { Disconnect = function() if refresh == show then refresh = nil end end })
	show()
	task.spawn(function()
		local calm = 0
		while true do
			task.wait(0.5)
			if refresh ~= show or TeleportService:GetTeleportSetting(ASKED) then return end -- (the title went, or they were asked)
			calm = if copy() == "join" and not player:GetAttribute("TestingSalon") and free() then calm + 1 else 0
			if calm >= 4 then
				press(true)
				if refresh == show and (joined or pending or player:GetAttribute("Staff")) then
					shown = true -- the reward they joined for
					show()
				end
				return
			end
		end
	end)
end

return HudStaff
