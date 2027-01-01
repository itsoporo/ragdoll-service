-- The pause key opens this sheet even in company. Only the server can stop a clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local NosePlugs = require(script.Parent:WaitForChild("NosePlugs"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Sheet = HudLobby.sheet
local HudPause = {}
local WIDE, HIGH, MAIN = 600, 446, 430 --a small card: rows of 79 so that its keys stay 44 px on the smallest phone; MAIN = the first page
local IDLE = "Paused: nobody touched anything for a while."
local active

local function stream()
	return Lobby.stream(Players.LocalPlayer.UserId)
end

local function request(kind, arg, token)
	local ok, result, text = pcall(function()
		return Net.get().Request:InvokeServer(kind, arg, token)
	end)
	return if ok then result else nil, if ok then text else "Salon unavailable. Try again."
end

local function resume(menu)
	if active ~= menu then
		return
	end
	active = nil
	if menu.solo or Lobby.shared.idle then
		task.spawn(function()
			-- A quick close can beat the pause reply. Remote calls are sent in order.
			for _ = 1, 3 do
				if active or menu.token ~= stream() or request("pause", false, menu.token) then
					return
				end
				task.wait(0.5)
			end
			if Lobby.shared.paused then
				Sheet.tell("Still paused. Open the pause menu to resume.")
			end
		end)
	end
end

local triedNap = -100 -- when TEST's NAP RAID was last pressed
-- Is the closing card that is coming up the one it asked for? (client/HUD opens the game over it then)
function HudPause.tryingNap(): boolean
	local just = os.clock() - triedNap < 15
	triedNap = -100
	return just
end

-- The owner's test keys by page: {command of server/OwnerTools, label, where it shows (go, below); nil = stay on the page}.
local GROUPS = {
	time = {
		{ "yesterday", "BACK 1 DAY" }, { "tomorrow", "+1 DAY" }, { "week", "+7 DAYS" },
		{ "month", "+30 DAYS" }, { "time", "FULL TIMER" }, { "empty", "EMPTY TIMER" },
	},
	customers = {
		{ "customer", "RANDOM", "salon" }, { "lesson", "NEXT", "salon" }, { "teeth", "TEETH", "salon" },
		{ "vip", "DAILY VIP", "salon" }, { "vipPay", "VIP 2X RECEIPT", "salon" }, { "crewNear", "CREW GOAL 2/3", "salon" },
		{ "crewDone", "CREW GOAL DONE", "salon" }, { "surprises", "SURPRISES", "page" },
		{ "calls", "TWO PHONES", "page" },
	},
	surprises = { -- (Shared.Surprises)
		{ "surprise:property", "LOST PROPERTY", "salon" }, { "surprise:phone", "PHONE CALL", "salon" }, { "surprise:gum", "GUM", "salon" },
		{ "sandwich", "TILLY'S SANDWICH", "salon" },
	},
	calls = { -- (Shared.Callers: that one rings, and another)
		{ "call", "TWO RING", "salon" }, { "call:remote", "HAIR BEEPS", "salon" }, { "call:phone", "OTHER LINE", "salon" },
		{ "call:gum", "LOST GUM", "salon" }, { "call:sneezy", "SNEEZES", "salon" }, { "call:rush", "WEDDING", "salon" },
		{ "call:press", "TELLS MOTHER", "salon" }, { "call:thirsty", "THIRSTY", "salon" }, { "call:butter", "BUTTER", "salon" },
	},
	skin = {
		{ "kit:pores", "BLACKHEADS", "salon" }, { "kit:strips", "PORE STRIP", "salon" }, { "pimples", "PIMPLES", "salon" },
		{ "maskWet", "MASK DRYING", "salon" }, { "maskDry", "MASK READY", "salon" }, { "cream", "FACE CREAM", "salon" },
		{ "wash", "FOAM WASH", "salon" }, { "kit:spray", "SPRAY", "salon" }, { "kit:clippers", "PRO SCISSORS", "salon" },
		{ "kit:handtrim", "BARBER SCISSORS", "salon" },
	},
	daily = {
		{ "dailyNext", "PUNCH NEXT DAY", "today" }, { "dailyFull", "6 DAY STREAK", "today" }, { "dailyReset", "RESET CARD", "today" },
		{ "present", "DOORSTEP PRESENT", "today" }, { "staffIn", "STAFF MEMBER", "title" }, { "staffOut", "NOT A MEMBER", "title" },
	},
	closing = {
		{ "close", "CLOSE DAY NOW", "salon" }, { "closing", "CLOSING CARD", "salon" }, { "choices", "TWO SHOP CHOICES", "salon" },
		{ "pin", "PIN A STAMP", "card" }, { "fly", "FLY SWAT", "salon" }, { "wig", "WIG RESCUE", "salon" },
		{ "nap", "NAP RAID", "salon" }, -- (past the closing card, straight to the game's own: tryingNap)
		{ "truckFirst", "TRUCK FIRST VISIT", "salon" }, { "truckAgain", "TRUCK AGAIN", "salon" },
	},
	salon = {
		{ "top", "TOP SALON", "salon" }, { "drip", "BUCKET DRIP", "salon" }, { "pet", "NEXT PET", "salon" },
		{ "card", "FANCY CARD", "card" }, { "gloves", "NEXT GLOVE PAIR", "salon" }, { "post", "CASH BY POST", "post" },
	},
}

local draw
local function page(parent, s)
	local menu = s.menu
	local function button(col, row, name, label, handler, variant, third: number?) -- third = its place in a row of three narrow ones
		local k = Sheet.key(parent, name, label, if third then 183 * third - 151 elseif col == 2 then 306 else 32, 101 + (row - 1) * 79, if third then 170 else 262, 68, handler, variant or "paper")
		k.label.TextSize = math.max(20, Ui.floor)
		return k.button
	end
	local function back()
		if active == menu and stream() == menu.token then
			draw(menu, "main")
		end
	end
	local function external(open)
		s.onClose = nil
		Sheet.close()
		open(back)
	end
	-- Another sheet over this page: closing it comes back here.
	local function visit(open)
		local from = menu.page
		s.onClose = nil
		Sheet.close()
		open()
		local over = Sheet.current()
		local closed = over.onClose
		over.onClose = function()
			if closed then
				closed()
			end
			if active == menu and stream() == menu.token then
				draw(menu, from)
			end
		end
	end
	local function dev(action, after)
		if menu.busy then
			return
		end
		menu.busy = true
		triedNap = if action == "nap" then os.clock() else -100
		Sheet.tell("Checking access…")
		task.spawn(function()
			local data, message = request("dev", action, menu.token)
			menu.busy = false
			if active ~= menu or Sheet.current() ~= s then
				return
			end
			if type(data) == "table" then
				menu.dev = data
				Sheet.tell("")
				if after then
					after()
				else
					Sheet.fill()
				end
			else
				Sheet.tell(message or "Unavailable. Try again in a moment.")
			end
		end)
	end
	local data = menu.dev
	if menu.page == "main" then
		s.side.Text = if menu.paused then "TIMER PAUSED" elseif menu.pending then "PAUSING…" else "TIMER RUNNING"
		local saves = not Lobby.shared.testSlot -- (test slots have their own tile below)
		local play = Sheet.key(parent, "Resume", "", 32, 104, if saves then 380 else 536, 88, Sheet.close, "glove")
		Art.on(play, "play", 60, if menu.paused then "Resume" else "Back to work", if menu.paused then "Everything waits until you do." elseif menu.solo then nil else "The clock keeps running while you share a salon.")
		s.first = play.button
		Ui.beckon(play)
		if saves then -- the other salons, one press from the game (it was only at the bottom of House Rules)
			Sheet.key(parent, "Saves", "MY SALONS", 424, 104, 144, 88, function()
				HudLobby.slots()
				Sheet.current().onClose = back
			end, "paper")
		end
		-- one row of pictures; hovered, focused or held they say what they are
		local tiles = {}
		local function tile(name, art, title, body, handler)
			table.insert(tiles, { name, art, title, body, handler })
		end
		tile("Build", "trowel", "Decorate", "Move your furniture and open gift boxes.", function()
			external(function(done)
				if not require(script.Parent:WaitForChild("HudBuild")).open(done) then
					done()
					Sheet.tell("Decorating is unavailable right now.")
				end
			end)
		end)
		tile("Hands", "hands", "Style", "Gloves, jewellery and tool skins.", function()
			external(require(script.Parent:WaitForChild("MetaUI")).openHands)
		end)
		tile("Rules", "gear", "House rules", "Sound, controls and comfort settings.", function()
			Sheet.close()
			menu.rules(HudPause.hold()) -- the clock stays held until the rules are shut
		end)
		if Lobby.shared.testSlot then
			tile("TestSlots", "clock", "Test slots", nil, function()
				Sheet.close()
				HudLobby.slots()
			end)
		else
			tile("Spectate", "eye", "Spectate", "Look in on another salon on this server.", function()
				HudLobby.salons()
				Sheet.current().onClose = back
			end)
		end
		tile("Invite", "friends", "Invite", "Ask friends in, or join theirs.", function()
			Sheet.close() -- (its pages lead to other sheets: the pause does not wait underneath)
			HudLobby.together()
		end)
		tile("Codes", "gift_ribbon", "Codes", "Redeem a promo code.", function()
			external(require(script.Parent:WaitForChild("HudCodes")).open)
		end)
		if data then
			tile("Developer", nil, if data.slot then "Test controls" else "Dev menu", nil, function()
				draw(menu, if data.slot then "test" else "start")
			end)
		end
		-- Seven owner tiles must leave a gap even after Sheet.key enforces 44 pt.
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local width = if touch and #tiles == 7 then 568 else 536
		local gap = if width > 536 then 8 else 12
		local w = (width - gap * (#tiles - 1)) / #tiles
		for i, t in tiles do
			local k = Sheet.key(parent, t[1], if t[2] then "" else "DEV", (WIDE - width) / 2 + (i - 1) * (w + gap), 206, w, 100, t[5], if t[2] then "paper" else "stamp")
			if t[2] then
				Art.on(k, t[2], 62, t[3], t[4])
				if t[2] == "gift_ribbon" then -- the lid is its own picture
					Art.put({ Parent = k.face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(62, 62), ZIndex = k.face.ZIndex + 7 }, "gift_ribbon_lid")
				end
			else
				Ui.tip(k.button, t[3])
			end
		end
		local ad = menu.ad == true and NosePlugs.left() <= 0 -- (Config.PLUGS.ads)
		Ui.fitLabel(Sheet.key(parent, "MainMenu", "MAIN MENU", if ad then 32 else 164, 318, if ad then 196 else 272, 68, function()
			Sheet.close()
			menu.title() -- (holds the clock again)
		end, "paper").label)
		if ad then
			local watch = Sheet.key(parent, "NosePlugs", NosePlugs.OFFER, 244, 318, 324, 68, function()
				if not menu.ad then
					return
				end
				menu.ad = false
				Sheet.tell("Opening the ad…")
				NosePlugs.watch(function(ran)
					if active == menu and Sheet.current() and Sheet.current().menu == menu then
						Sheet.tell(if ran then "" else "The ad did not finish, so no Nose Plugs this time.")
						HudPause.refresh()
					end
				end)
			end, "paper")
			watch.label.TextSize = 22
			Ui.fitLabel(watch.label)
		end
		if Lobby.shared.testSlot then
			s.status.Text = "TEST SLOT " .. Lobby.shared.testSlot .. ": nothing here saves."
		end
		if Lobby.shared.idle then
			s.status.Text = IDLE
		end
		return
	end
	if menu.page == "start" or menu.page == "reset" then
		local reset = menu.page == "reset"
		local text = if reset then "Clear test slot " .. data.slot .. " and start the lesson again?"
			else "Your real salon will save and close. Test slots are private and disappear when you leave. Purchases are off."
		Sheet.words(parent, text, 32, 110, 536, 140, 27, { TextXAlignment = Enum.TextXAlignment.Center })
		s.first = button(1, 4, "Cancel", "CANCEL", back)
		local function anew(action)
			if not menu.busy then -- not dev(): the new salon arrives before the answer and shuts this sheet
				menu.busy = true
				task.spawn(function()
					local ok, message = request("dev", action, menu.token)
					menu.busy = false
					if type(ok) == "table" then
						Sheet.close()
						menu.title(true) -- PUNCH IN there plays it as new, montage and all
					else
						Sheet.tell(message or "Unavailable. Try again in a moment.")
					end
				end)
			end
		end
		if not reset then
			button(1, 3, "Film", "OPENING FILM", function() anew("film") end) -- (a blank test slot: the real save is not touched)
		end
		button(2, 4, "Confirm", if reset then "RESET TEST SLOT" else "OPEN TEST SLOT", function()
			if reset then
				anew("reset")
			else
				dev("start")
			end
		end, "stamp")
		return
	end
	s.side.Text = "DAY " .. data.day .. "  ·  " .. Ui.money(data.cash)
	if menu.page == "test" then
		s.first = button(1, 1, "Cash", "+$10,000", function() dev("cash") end, nil, 1)
		button(1, 1, "Kit", "UNLOCK ALL KIT", function() dev("unlock") end, nil, 2)
		for i, item in { { "Passes", "TEST PASSES", "passes" }, { "Day", "DAY & TIME", "time" }, { "Orders", "CUSTOMERS", "customers" }, { "Skin", "SKIN & TOOLS", "skin" },
			{ "Daily", "DAILY & STAFF", "daily" }, { "Closing", "CLOSING TIME", "closing" }, { "Salon", "SALON & PETS", "salon" } } do
			button(1, (i + 1) // 3 + 1, item[1], item[2], function() draw(menu, item[3]) end, nil, (i + 1) % 3 + 1)
		end
		button(1, 4, "Back", "BACK", back, nil, 1)
		button(1, 4, "Reset", "RESET TEST SLOT", function() draw(menu, "reset") end, "stamp", 2)
		button(1, 4, "End", "RETURN TO SAVE", function() dev("exit") end, "glove", 3)
	elseif GROUPS[menu.page] then
		local go = {
			salon = Sheet.close, -- it happens in the salon
			title = function()
				Sheet.close()
				menu.title()
			end,
			today = function()
				visit(require(script.Parent:WaitForChild("HudDaily")).open)
			end,
			card = function()
				Sheet.close()
				HudPause.card() -- client/StylistCard's
			end,
			post = function()
				Sheet.close()
				Art.cash()
			end,
		}
		for i, item in GROUPS[menu.page] do
			local id, after = item[1], go[item[3]]
			local label = if id == "lesson" then "NEXT: " .. (data.lesson or "LESSON") else item[2]
			-- (three rows of three; the tenth stands between BACK and RESUME)
			button(1, (i - 1) // 3 + 1, id, label, if id == "post" then after elseif item[3] == "page" then function() draw(menu, id) end else function() dev(id, after) end, nil, if i == 10 then 2 else (i - 1) % 3 + 1)
		end
		s.first = button(1, 4, "Back", "BACK", function() draw(menu, "test") end, nil, 1)
		button(1, 4, "Resume", "RESUME", Sheet.close, "glove", 3)
	elseif menu.page == "offers" then -- the new offers: off and on without Robux, and what a player sees of them
		for i, item in { { "starterPack", "Starter" }, { "fancyCard", "Fancy Card" }, { "matchingGloves", "Gloves" }, { "friendPair", "Friend's pair" } } do
			local on = data.passes[item[1]]
			button((i - 1) % 2 + 1, math.ceil(i / 2), item[1], item[2] .. (if on then "   ON" else "   OFF"), function() dev(item[1]) end, if on then "glove" else "paper")
		end
		button(1, 3, "Offer", "SHOW STARTER OFFER", function()
			visit(require(script.Parent:WaitForChild("HudStarter")).open)
		end)
		s.first = button(1, 4, "Back", "BACK", function() draw(menu, "passes") end)
		button(2, 4, "Resume", "RESUME", Sheet.close, "glove")
	else
		for i, item in { { "timeStone", "Time Stone" }, { "boombox", "Boombox" }, { "moreSlots", "8 slots" }, { "jewelryBox", "Jewelry Box" }, { "handSigns", "Hand Signs" } } do
			local on = data.passes[item[1]]
			button((i - 1) % 2 + 1, math.ceil(i / 2), item[1], item[2] .. (if on then "   ON" else "   OFF"), function() dev(item[1]) end, if on then "glove" else "paper")
		end
		button(2, 3, "Offers", "NEW OFFERS", function() draw(menu, "offers") end)
		s.first = button(1, 4, "Back", "BACK", function() draw(menu, "test") end)
		button(2, 4, "Resume", "RESUME", Sheet.close, "glove")
	end
end

draw = function(menu, name)
	menu.page = name
	local heading = if name == "main" then "SALON MENU" elseif name == "start" then "OWNER TESTING"
		else "TEST SLOT " .. menu.dev.slot .. ": UNSAVED"
	local s = Sheet.open("Pause", heading, page, { wide = WIDE, high = if name == "main" then MAIN else HIGH, menu = menu, onClose = function() resume(menu) end })
	Ui.cascade(s.page, 0.7) -- (only as it opens: a page filled again stands still)
end

function HudPause.open(rules, title)
	if active or Lobby.watch or HudLobby.up() then
		return
	end
	local solo = not Lobby.many() and Lobby.mode() ~= "compete"
	local menu = { token = stream(), rules = rules, title = title, solo = solo, pending = solo, paused = Lobby.shared.idle == true }
	active = menu
	draw(menu, "main")
	task.delay(0.1, function()
		if active == menu and Sheet.current() and Sheet.current().menu == menu then -- (not on the way to the builder)
			NosePlugs.check(function()
				menu.ad = true
				if active == menu then
					HudPause.refresh()
				end
			end)
		end
	end)
	if solo then
		task.spawn(function()
			local held = request("pause", true, menu.token)
			if active ~= menu then return end
			menu.paused, menu.pending = held == true, false
			HudPause.refresh()
			local info = request("dev", "check", menu.token)
			if active == menu and type(info) == "table" then
				menu.dev = info
				HudPause.refresh()
			end
		end)
	end
end

-- The title screen, gone back to: the same held clock as the pause sheet. Returns what lets it run again.
function HudPause.hold(): () -> ()
	local menu = { token = stream(), solo = not Lobby.many() and Lobby.mode() ~= "compete", page = "main" }
	active = menu -- (no pause sheet opens over the title)
	if menu.solo then
		task.spawn(request, "pause", true, menu.token)
	end
	return function()
		resume(menu)
	end
end

-- Something of the pause's is up, or holds the clock.
function HudPause.held(): boolean
	return active ~= nil
end

-- The HUD's DECORATE key: the same held clock, straight into the builder; closing it goes back to work.
function HudPause.decorate(rules)
	HudPause.open(rules)
	local menu, sheet = active, Sheet.current()
	if not menu or not sheet or sheet.menu ~= menu then
		return
	end
	sheet.onClose = nil
	Sheet.close()
	local function done()
		resume(menu)
	end
	if not require(script.Parent:WaitForChild("HudBuild")).open(done) then
		done()
		Sheet.tell("Decorating is unavailable right now.")
	end
end

-- The salon paused itself (server/Room.asleep). Once a second while it does: the sheet comes up as soon as there is room for it;
-- under another screen, whoever is back at the controls resumes just by that.
function HudPause.idle(free: boolean, back: boolean, open: () -> ())
	if active then
		return
	elseif free and not HudLobby.up() then
		open()
		if active then
			active.auto = true
		end
	elseif back then
		task.spawn(request, "pause", false, stream())
	end
end

function HudPause.refresh()
	if active then
		local idle = Lobby.shared.idle == true
		local up = Sheet.current() ~= nil and Sheet.current().menu == active
		if not idle and active.auto then -- somebody else is back
			active.auto = nil
			if up then
				HudPause.enter()
				return
			end
		elseif not idle and up and Sheet.current().status.Text == IDLE then
			Sheet.tell("")
		end
		if Lobby.many() then
			active.paused, active.pending, active.dev = idle, false, nil
			if active.page ~= "main" then
				draw(active, "main")
				return
			end
		end
		if Sheet.current() and Sheet.current().menu == active and active.page == "main" then
			Sheet.fill()
		end
	end
end

function HudPause.enter()
	if active then
		active = nil
		local sheet = Sheet.current()
		if sheet and (sheet.name == "Pause" or sheet.name == "Salons") then
			sheet.onClose = nil
			Sheet.close()
		end
	end
end

NosePlugs.pause = HudPause

return HudPause
