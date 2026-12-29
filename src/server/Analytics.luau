-- Server-only. Keep the six original onboarding numbers stable for historical charts.
-- FirstSalon is the detailed path for new accounts. Purchases are optional: Roblox
-- fills in skipped funnel steps, so only SalonShop has a purchase step.
local service = game:GetService("AnalyticsService")
local http = game:GetService("HttpService")
local players = game:GetService("Players")
local studio = game:GetService("RunService"):IsStudio()
local Orders = require(game:GetService("ReplicatedStorage").Shared.Orders)
local Analytics = {}

local ORIGINAL = { "Joined", "Pressed play", "First cut", "First bell", "Day 1 closed", "Day 2 started" }
local FIRST = {
	"Joined", "Title", "Save opened", "Pressed play", "Customer seated", "Tool picked up",
	"Job ticked", "Customer served", "Day 1 closed", "Supply truck", "Day 2 started",
}
local DAYS = { "Day started", "Customer served", "Day finished", "Supply truck", "Next day started" }
local SHOP = { "Opened", "Bought" }
local sessions = {} -- cleared on PlayerRemoving, even during load or in a test salon

local function guid()
	local ok, id = pcall(function() return http:GenerateGUID(false) end)
	return if ok then id else nil
end

-- All three event types share Roblox's 120 + 20 * CCU per minute budget.
local recent = {}
local function trySend(player, log)
	if studio or player:GetAttribute("TestingSalon") then
		return
	end
	local now = os.clock()
	while recent[1] and now - recent[1] >= 60 do
		table.remove(recent, 1)
	end
	if #recent < 120 + 20 * #players:GetPlayers() then
		table.insert(recent, now)
		log()
	end
end

local function send(player, log)
	pcall(trySend, player, log)
end

local function step(p, name, run, labels, n, fields)
	if run and run.id and n > run.step then
		run.step = n
		send(p, function()
			service:LogFunnelStepEvent(p, name, run.id, n, labels[n], fields)
		end)
	end
end

function Analytics.join(p)
	if not studio and not sessions[p] then
		sessions[p] = { last = "Joined", seen = {}, served = 0 }
		return guid() -- only adopted by a new account
	end
	return nil
end

function Analytics.step(p, prof, n)
	local a = sessions[p]
	if not a or a.seen[n] or not prof or prof.demo or prof.testSlot or (prof.day or 1) > 2 then
		return
	end
	a.seen[n] = true
	if n == 3 or n == 4 then a.last = ORIGINAL[n] end
	send(p, function() service:LogOnboardingFunnelStepEvent(p, n, ORIGINAL[n]) end)
end

local function mark(p, a, label)
	a.last = label
	local n = table.find(FIRST, label)
	if n then
		step(p, "FirstSalon", a.first, FIRST, n)
	end
end

-- The sync request follows HUD.init and can arrive before Save.load returns.
function Analytics.title(p)
	local a = sessions[p]
	if a and not a.title then
		a.title = true
		mark(p, a, "Title")
	end
end

function Analytics.loaded(p, prof, first)
	local a = sessions[p]
	if not a or prof.demo or prof.testSlot then
		return
	end
	a.first = first
	Analytics.step(p, prof, 1)
	step(p, "FirstSalon", first, FIRST, 1)
	if a.title then
		step(p, "FirstSalon", first, FIRST, 2)
	end
end

function Analytics.enter(p, prof)
	local a = sessions[p]
	if a then
		a.prof = if prof.demo or prof.testSlot then nil else prof
		a.day, a.shop, a.served, a.active = nil, nil, 0, false
		a.number = if prof.truck then math.max(1, prof.day - 1) else prof.day or 1
		if a.title and a.prof then
			mark(p, a, "Save opened")
		end
	end
end

function Analytics.day(p, s, fresh: boolean?)
	local a = sessions[p]
	if not a or not a.prof or not s.playing[p] or not s.shift.open or (a.active and not fresh) then
		return
	end
	-- A partner can close the salon while we only watch. Never credit that day.
	if a.day and a.day.step >= 3 then
		step(p, "SalonDay", a.day, DAYS, 5)
	end
	a.active, a.day, a.shop = true, nil, nil
	a.served = if s.tally[p] then s.tally[p].served else 0
	local day = a.prof.day or 1
	a.number = day
	if day == 2 then
		Analytics.step(p, a.prof, 6)
		mark(p, a, "Day 2 started")
	end
	if day >= 2 then
		a.day = { id = guid(), step = 0 }
		step(p, "SalonDay", a.day, DAYS, 1)
		a.last = "Day started"
	end
end

function Analytics.event(p, label)
	local a = sessions[p]
	if not a or not a.prof then
		return
	end
	if label == "Customer served" then
		a.served += 1
		step(p, "SalonDay", a.day, DAYS, 2)
	elseif label == "Day finished" then
		a.active = false
		step(p, "SalonDay", a.day, DAYS, 3)
		if a.prof.day == 2 then
			label = "Day 1 closed"
			Analytics.step(p, a.prof, 5)
		end
	elseif label == "Bought" then
		step(p, "SalonShop", a.shop, SHOP, 2)
	elseif label == "Next day requested" then
		a.shop = nil
	end
	mark(p, a, label)
end

-- Confirm a reported ticket tick against authoritative work, using HudSlip's
-- per-guard haircut lines. Only score on a report, never on every stroke.
local function ticked(c)
	local result = Orders.score(c.state, c.order, c.drained)
	for i, job in Orders.jobs(c.order) do
		if job.kind == "haircut" then
			for _, g in Orders.guardSteps(c.state, job.style) do
				if g.done then return true end
			end
		elseif result.steps[i].score >= Orders.DONE then
			return true
		end
	end
	return false
end

-- Shop's client -> server direction carries only these UI hints. No client
-- names, step numbers, purchases or custom fields go to AnalyticsService.
function Analytics.ui(p, s, key, stream, chair, visit)
	local a = sessions[p]
	if not a or not a.prof or not s or not stream or stream ~= s.stream[p] or not s.playing[p] then
		return
	end
	if key == "summary" and s.shopping[p] then
		mark(p, a, "Day summary")
	elseif key == "close" and a.shop and a.shop.kind == "catalogue" then
		a.last, a.shop = a.shop.before, nil
	elseif (key == "truck" and s.shopping[p]) or (key == "catalogue" and s.shift.open) then
		if a.shop and a.shop.kind == key then return end
		if key == "truck" and not a.active then
			mark(p, a, "Supply truck")
			step(p, "SalonDay", a.day, DAYS, 4)
		end
		local kind = if key == "truck" then "Truck" else "Catalogue"
		a.shop = { id = guid(), step = 0, kind = key, before = a.last }
		a.last = if key == "truck" then "Supply truck" else "Catalogue"
		step(p, "SalonShop", a.shop, SHOP, 1, {
			CustomField01 = "Shop - " .. kind,
			CustomField02 = if a.number == 1 and a.first and a.first.step < #FIRST then "New player day 1" else "Other visits",
		})
	elseif (key == "seat" or key == "tool" or key == "tick") and s.shift.open and type(chair) == "number" then
		local c = s.chairs[chair]
		if not c or c.done or c.visit ~= visit or (c.only and c.only ~= p) or not c.walkAt then return end
		if key == "seat" then
			mark(p, a, "Customer seated")
		elseif key == "tool" then
			mark(p, a, "Tool picked up")
		elseif c.work[p] and ticked(c) then
			mark(p, a, "Job ticked")
		end
	end
end

function Analytics.leave(p, s, away)
	local a = sessions[p]
	sessions[p] = nil
	if not a or (not a.prof and s) then return end
	local day = a.number or 0
	local last = if away then "Watching" elseif s and s.shared.paused then "Paused"
		elseif s and not s.playing[p] then "Title" else a.last
	send(p, function()
		service:LogCustomEvent(p, "SalonExit", 1, {
			CustomField01 = "Last - " .. last,
			CustomField02 = "Day - " .. (if day == 0 then "Loading" elseif day > 7 then "8+" else tostring(day)),
			CustomField03 = "Served - " .. (if a.served >= 4 then "4+" else tostring(a.served)),
		})
	end)
end

-- Cash earned (amount > 0) or spent (< 0); balance = the till after it. kind = an Enum.AnalyticsEconomyTransactionType name.
function Analytics.cash(player: Player, amount: number, balance: number, kind: string, sku: string?)
	if amount == 0 then
		return
	end
	send(player, function()
		local flow = if amount > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		service:LogEconomyEvent(player, flow, "Cash", math.abs(amount), balance, kind, sku)
	end)
end

return Analytics
