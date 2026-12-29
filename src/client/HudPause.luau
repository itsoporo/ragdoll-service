-- The pause key opens this sheet even in company. Only the server can stop a clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Sheet = HudLobby.sheet
local HudPause = {}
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
		local k = Sheet.key(parent, name, label, 40 + (col - 1) * 340, 131 + (row - 1) * 121, 325, 100, handler, variant)
		k.label.TextSize = 26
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
		s.first = button(1, 1, "Resume", if menu.paused then "RESUME" else "BACK TO WORK", Sheet.close)
		button(2, 1, "Hands", "STYLE HANDS", function()
			external(require(script.Parent:WaitForChild("MetaUI")).openHands)
		end, "paper")
		button(3, 1, "Rules", "HOUSE RULES", function()
			Sheet.close()
			menu.rules()
		end, "paper")
		if Lobby.shared.testSlot then
			button(1, 2, "TestSlots", "TEST SLOTS", function()
				Sheet.close()
				HudLobby.slots()
			end, "paper")
		else
			button(1, 2, "Spectate", "SPECTATE SALONS", function()
				HudLobby.salons()
				Sheet.current().onClose = back
			end)
		end
		button(2, 2, "Build", "DECORATE", function()
			external(function(done)
				if not require(script.Parent:WaitForChild("HudBuild")).open(done) then
					done()
					Sheet.tell("Decorating is unavailable right now.")
				end
			end)
		end, "paper")
		if data then
			button(3, 2, "Developer", if data.slot then "TEST CONTROLS" else "DEV MENU", function()
				draw(menu, if data.slot then "test" else "start")
			end, "stamp")
		end
		local note = if Lobby.shared.testSlot then "TEST SLOT " .. Lobby.shared.testSlot .. "   /   Nothing here saves."
			elseif menu.paused then "Take your time. Your customer can wait."
			elseif menu.pending then "Checking the salon clock…"
			else "Only a solo stylist can pause the clock."
		Sheet.words(parent, note, 40, 377, 1000, 66, 32, { FontFace = Ui.F.pen, TextXAlignment = Enum.TextXAlignment.Center })
		return
	end
	if menu.page == "start" or menu.page == "reset" then
		local reset = menu.page == "reset"
		local text = if reset then "Clear test slot " .. data.slot .. " and start the lesson again?"
			else "Your real salon will save and close. Test slots are private and disappear when you leave. Purchases are off."
		Sheet.words(parent, text, 52, 126, 984, 194, 34, { TextXAlignment = Enum.TextXAlignment.Center })
		s.first = button(1, 3, "Cancel", "CANCEL", back, "paper")
		button(3, 3, "Confirm", if reset then "RESET TEST SLOT" else "OPEN TEST SLOT", function()
			dev(if reset then "reset" else "start")
		end, "stamp")
		return
	end
	s.side.Text = "DAY " .. data.day .. "   /   " .. Ui.money(data.cash)
	if menu.page == "test" then
		s.first = button(1, 1, "Cash", "+$10,000", function() dev("cash") end)
		button(2, 1, "Kit", "UNLOCK ALL KIT", function() dev("unlock") end)
		button(3, 1, "Passes", "TEST PASSES", function() draw(menu, "passes") end)
		button(1, 2, "Day", "DAY & TIME", function() draw(menu, "time") end, "paper")
		button(2, 2, "Orders", "CUSTOMERS", function() draw(menu, "customers") end, "paper")
		button(3, 2, "Reset", "RESET TEST SLOT", function() draw(menu, "reset") end, "stamp")
		button(1, 3, "Back", "BACK", back, "paper")
		button(3, 3, "End", "RETURN TO SAVE", function() dev("exit") end)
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
			button((i - 1) % 3 + 1, math.ceil(i / 3), item[1], label, function() dev(item[1]) end, if pass and not on then "paper" else "glove")
		end
		s.first = button(1, 3, "Back", "BACK", function() draw(menu, "test") end, "paper")
		button(3, 3, "Resume", "RESUME", Sheet.close)
	end
end

draw = function(menu, name)
	menu.page = name
	local heading = if name == "main" then "SALON MENU" elseif name == "start" then "OWNER TESTING"
		else "TEST SLOT " .. menu.dev.slot .. "   /   UNSAVED"
	Sheet.open("Pause", heading, page, { menu = menu, onClose = function() resume(menu) end })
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
