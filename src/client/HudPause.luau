-- The pause key opens this sheet even in company. Only the server can stop a clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Sheet = HudLobby.sheet
local HudPause = {}
local WIDE, HIGH, MAIN = 600, 446, 350 -- a small card: rows of 79 so that its keys stay 44 px on the smallest phone; MAIN = the first page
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
	if menu.solo then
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

local draw
local function page(parent, s)
	local menu = s.menu
	local function button(col, row, name, label, handler, variant)
		local k = Sheet.key(parent, name, label, if col == 2 then 306 else 32, 101 + (row - 1) * 79, 262, 68, handler, variant or "paper")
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
	local function dev(action)
		if menu.busy then
			return
		end
		menu.busy = true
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
				Sheet.fill()
			else
				Sheet.tell(message or "Unavailable. Try again in a moment.")
			end
		end)
	end
	local data = menu.dev
	if menu.page == "main" then
		s.side.Text = if menu.paused then "TIMER PAUSED" elseif menu.pending then "PAUSING…" else "TIMER RUNNING"
		local play = Sheet.key(parent, "Resume", "", 32, 104, 536, 88, Sheet.close, "glove")
		Art.on(play, "play", 60, if menu.paused then "Resume" else "Back to work", if menu.paused then "Everything waits until you do." elseif menu.solo then nil else "The clock keeps running while you share a salon.")
		s.first = play.button
		-- one row of pictures; hovered, focused or held they say what they are
		local tiles = {}
		local function tile(name, art, title, body, handler)
			table.insert(tiles, { name, art, title, body, handler })
		end
		tile("Build", "lamp", "Decorate", "Move your furniture and open gift boxes.", function()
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
			menu.rules()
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
			else
				Ui.tip(k.button, t[3])
			end
		end
		if Lobby.shared.testSlot then
			s.status.Text = "TEST SLOT " .. Lobby.shared.testSlot .. ": nothing here saves."
		end
		return
	end
	if menu.page == "start" or menu.page == "reset" then
		local reset = menu.page == "reset"
		local text = if reset then "Clear test slot " .. data.slot .. " and start the lesson again?"
			else "Your real salon will save and close. Test slots are private and disappear when you leave. Purchases are off."
		Sheet.words(parent, text, 32, 110, 536, 200, 27, { TextXAlignment = Enum.TextXAlignment.Center })
		s.first = button(1, 4, "Cancel", "CANCEL", back)
		button(2, 4, "Confirm", if reset then "RESET TEST SLOT" else "OPEN TEST SLOT", function()
			dev(if reset then "reset" else "start")
		end, "stamp")
		return
	end
	s.side.Text = "DAY " .. data.day .. "  ·  " .. Ui.money(data.cash)
	if menu.page == "test" then
		s.first = button(1, 1, "Cash", "+$10,000", function() dev("cash") end)
		button(2, 1, "Kit", "UNLOCK ALL KIT", function() dev("unlock") end)
		button(1, 2, "Passes", "TEST PASSES", function() draw(menu, "passes") end)
		button(2, 2, "Day", "DAY & TIME", function() draw(menu, "time") end)
		button(1, 3, "Orders", "CUSTOMERS", function() draw(menu, "customers") end)
		button(2, 3, "Reset", "RESET TEST SLOT", function() draw(menu, "reset") end, "stamp")
		button(1, 4, "Back", "BACK", back)
		button(2, 4, "End", "RETURN TO SAVE", function() dev("exit") end, "glove")
	else
		local rows = if menu.page == "passes" then {
			{ "timeStone", "Time Stone" }, { "boombox", "Boombox" }, { "moreSlots", "8 slots" }, { "jewelryBox", "Jewelry Box" }, { "handSigns", "Hand Signs" },
		} elseif menu.page == "time" then {
			{ "yesterday", "−1 DAY" }, { "tomorrow", "+1 DAY" }, { "week", "+7 DAYS" }, { "time", "FULL TIMER" }, { "empty", "EMPTY TIMER" },
		} else {
			{ "customer", "RANDOM" }, { "wash", "FACE WASH" }, { "teeth", "TEETH" }, { "pimples", "PIMPLES" }, { "pores", "PORES" },
		}
		for i, item in rows do
			local pass = menu.page == "passes"
			local on = data.passes[item[1]]
			local label = item[2] .. (if pass then (if on then "   ON" else "   OFF") else "")
			button((i - 1) % 2 + 1, math.ceil(i / 2), item[1], label, function() dev(item[1]) end, if on then "glove" else "paper")
		end
		s.first = button(1, 4, "Back", "BACK", function() draw(menu, "test") end)
		button(2, 4, "Resume", "RESUME", Sheet.close, "glove")
	end
end

draw = function(menu, name)
	menu.page = name
	local heading = if name == "main" then "SALON MENU" elseif name == "start" then "OWNER TESTING"
		else "TEST SLOT " .. menu.dev.slot .. ": UNSAVED"
	Sheet.open("Pause", heading, page, { wide = WIDE, high = if name == "main" then MAIN else HIGH, menu = menu, onClose = function() resume(menu) end })
end

function HudPause.open(rules)
	if active or Lobby.watch or HudLobby.up() then
		return
	end
	local solo = not Lobby.many() and Lobby.mode() ~= "compete"
	local menu = { token = stream(), rules = rules, solo = solo, pending = solo }
	active = menu
	draw(menu, "main")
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

function HudPause.refresh()
	if active then
		if Lobby.many() then
			active.paused, active.pending, active.dev = false, false, nil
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

return HudPause
