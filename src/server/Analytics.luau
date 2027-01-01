-- Server-only. Keep the six original onboarding numbers stable for historical charts.
-- FirstSalon is the detailed path for new accounts. Purchases are optional: Roblox
-- fills in skipped funnel steps, so only SalonShop has a purchase step.
-- Roblox takes 10 funnels at most: the onboarding one and the nine named here. All ten are used; anything new is a custom event,
-- or more steps at the end of one of these. Fields count on a funnel's first step only.
local service = game:GetService("AnalyticsService")
local http = game:GetService("HttpService")
local players = game:GetService("Players")
local studio = game:GetService("RunService"):IsStudio()
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Orders = require(game:GetService("ReplicatedStorage").Shared.Orders)
local Analytics = {}

local ORIGINAL = { "Joined", "Pressed play", "First cut", "First bell", "Day 1 closed", "Day 2 started" }
local FIRST = {
	"Joined", "Title", "Save opened", "Pressed play", "Customer seated", "Tool picked up",
	"Job ticked", "Customer served", "Day 1 closed", "Supply truck", "Day 2 started",
}
local DAYS = { "Day started", "Customer served", "Day finished", "Supply truck", "Next day started" }
local SHOP = { "Opened", "Bought" }
-- New accounts, up to their second customer: every screen, and every note of the first lesson (client/HUD FIRST).
local VISIT = {
	"Title", "Save picker shown", "Save picked", "Montage started", "Montage over", "Salon opened", "Customer seated", "Nose booped",
	"Scissors taken", "First cut", "Head held", "Walked around", "Haircut done", "First customer served", "Second customer served",
}
local SERVICE = { "Bought", "Customer asked", "Work started", "Customer served", "Job ticked" } -- one unlock of one save
local CAMPAIGN = { "Day 1 opened" } -- new accounts, their furthest day on any save
for day = 1, 14 do
	CAMPAIGN[day + 1] = "Day " .. day .. " closed"
end
local DECORATE = { "Opened", "Piece picked", "Piece placed", "Three placed" }
local FRIENDS = { "Invite page opened", "Roblox invite opened", "Friend knocked", "Friend let in", "Served together", "Second customer together", "Day finished together" } -- the host's side
local OFFER = { "Shown", "Roblox window opened", "Purchased" }
local OFFERS = { cash = "Cash", gift = "Gift" }
for _, g in Config.PASS_GIFTS do
	OFFERS[g.pass] = g.name
end
OFFERS.starterPack, OFFERS.fancyCard, OFFERS.matchingGloves, OFFERS.afterPlay, OFFERS.nosePlugs = "Starter Pack", "Fancy Card", "Matching Gloves", "Minigame Play", "Nose Plugs" -- (these cannot be gifted)
local LESSON = { boop = "Nose booped", hold = "Head held", walk = "Walked around" }
local SHELVES = { cuts = "Cuts", spa = "Spa", skin = "Skin", glam = "Glam", repairs = "Fix-it", decor = "Decor", comfy = "Comfy", hq = "HQ" }
local SWEEPERS = { brush = true, fan = true, leafblower = true, airblower = true }
-- Hints that start a new run each time: server/Shift gives each of these its own slow allowance.
Analytics.REPEATS = { catalogue = true, decorate = true, together = true, montage = true, offer = true }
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

local function visited(p, a, label) -- (Analytics.ui has a `visit` of its own)
	step(p, "FirstVisit", a.visit, VISIT, table.find(VISIT, label))
end

local function custom(p, name, value, first, second)
	send(p, function()
		service:LogCustomEvent(p, name, value, { CustomField01 = first, CustomField02 = second })
	end)
end

local function dayText(day)
	return "Day - " .. (if day == 0 then "Loading" elseif day > 7 then "8+" else tostring(day))
end

local function once(a, key): boolean -- the first time this session
	local new = not a.seen[key]
	a.seen[key] = true
	return new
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
	if n == 3 then visited(p, a, "First cut") end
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
		visited(p, a, "Title")
	end
end

function Analytics.loaded(p, prof, first)
	local a = sessions[p]
	if not a or prof.demo or prof.testSlot then
		return
	end
	a.first = first
	if first and not a.campaign then
		a.campaign = { id = first.id, step = 0 }
		if first.step < table.find(FIRST, "Day 1 closed") then -- whoever is past it would fill the whole funnel at once
			a.visit = { id = first.id, step = 0 }
		end
	end
	Analytics.step(p, prof, 1)
	step(p, "FirstSalon", first, FIRST, 1)
	if a.title then
		step(p, "FirstSalon", first, FIRST, 2)
		visited(p, a, "Title")
	end
end

function Analytics.enter(p, prof, slot, guest: boolean?)
	Analytics.visitOver(p) -- before the counts start again
	local a = sessions[p]
	if a then
		a.slot = slot
		a.prof = if prof.demo or prof.testSlot then nil else prof
		a.day, a.shop, a.served, a.active = nil, nil, 0, false
		a.visiting = if guest and a.prof then os.clock() else nil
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
	if day == 1 then
		step(p, "Campaign", a.campaign, CAMPAIGN, 1)
	elseif day == 2 then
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
		visited(p, a, if (a.prof.served or 0) >= 2 then "Second customer served" else "First customer served")
	elseif label == "Pressed play" then
		visited(p, a, "Salon opened")
	elseif label == "Day finished" then
		a.active = false
		if CAMPAIGN[a.prof.day] then -- (their day has moved on already)
			step(p, "Campaign", a.campaign, CAMPAIGN, a.prof.day)
		end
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

-- One bought unlock, over as many sessions as it takes. n = the SERVICE step.
function Analytics.service(p, id, n)
	local a, u = sessions[p], Config.UNLOCK_BY_ID[id]
	if not a or not a.prof or not u then
		return
	end
	local key = string.format("%d-%d-%d-%s", p.UserId, a.slot or 0, a.prof.franchise or 0, id)
	a.services = a.services or {}
	a.services[key] = a.services[key] or { id = key, step = 0 }
	step(p, "NewService", a.services[key], SERVICE, n, if n == 1 then {
		CustomField01 = "Item - " .. u.name,
		CustomField02 = "Kind - " .. (if u.extra then "New service" elseif #u.tools == 0 then "Haircut style" else "Better tool"),
	} else nil)
end

-- The customer who came for a purchase (c.fresh), for whoever bought it. result = their scorecard, at the bell.
function Analytics.fresh(s, c, n, result)
	for p in if c.fresh then s.present else {} do
		if p.UserId == c.fresh.uid then
			Analytics.service(p, c.fresh.id, n)
			local u = Config.UNLOCK_BY_ID[c.fresh.id]
			local kind = u and (u.services[1] or u.job)
			kind = if SWEEPERS[c.fresh.id] then "sweep" elseif kind and Orders.STYLES[kind] then "haircut" else kind
			for _, job in if result then result.steps else {} do
				if job.kind == kind and job.score >= Orders.DONE then
					Analytics.service(p, c.fresh.id, 5)
				end
			end
		end
	end
end

-- The host's side of getting somebody in. A new look at the invite page is a new try, unless a friend is on the way or in.
function Analytics.friends(p, n)
	local a = sessions[p]
	local run = a and a.friends
	if n == 5 and run and run.step >= 5 then
		n = 6 -- served beside them again
	end
	if not a or not a.prof or (n >= 5 and not (run and run.step >= (if n == 7 then 6 else 4))) then
		return
	elseif not run or (run.step >= 5 and n < 5) or (n == 1 and run.step <= 2) then
		run = { id = guid(), step = 0 }
		a.friends = run
	end
	step(p, "Friends", run, FRIENDS, n)
end

local function servedText(a)
	return "Served - " .. (if a.served >= 4 then "4+" else tostring(a.served))
end

-- The guest's side (no funnel left for it): one event when they stop being a guest. Value = seconds they stayed.
function Analytics.visitOver(p)
	local a = sessions[p]
	local since = a and a.visiting
	if since then
		a.visiting = nil
		custom(p, "FriendVisit", math.min(math.round(os.clock() - since), 3600), servedText(a), dayText(a.number or 0))
	end
end

-- Two Phones (server/Callers): CallOffered, CallPicked (and who) or CallIgnored; and the sandwich out of the first customer's hair.
function Analytics.call(p, what: string, who: string?)
	local a = sessions[p]
	if a and a.prof then
		custom(p, "Call" .. what, 1, dayText(a.number or 0), if who then "Caller - " .. who else nil)
	end
end
function Analytics.snack(p)
	local a = sessions[p]
	if a and a.prof then
		custom(p, "TillysSandwich", 1, dayText(a.number or 0))
	end
end

-- How a knock at somebody's salon ended, for the guest.
function Analytics.knock(p, result: string)
	local a = sessions[p]
	if a and a.prof then
		custom(p, "Knock", 1, "Result - " .. result, dayText(a.number or 0))
	end
end

-- Their device cannot build customers any more: they were told to rejoin (server/Shift stuck).
function Analytics.noMemory(p)
	local a = sessions[p]
	if a and a.prof then
		custom(p, "OutOfMemory", 1, dayText(a.number or 0))
	end
end

-- The save picker: each outcome once a session.
function Analytics.slots(p, what: string)
	local a = sessions[p]
	if a and a.prof and once(a, "slots " .. what) then
		if what == "Opened the picker" then
			visited(p, a, "Save picker shown")
		end
		custom(p, "SavePicker", 1, "Result - " .. what)
	end
end

-- A round of Nap Raid (server/AfterHours): value = the score, which round of that evening it was, and how it ended.
function Analytics.nap(p, score: number, nth: number, ending: string)
	custom(p, "NapRaid", score, "End - " .. ending, "Round - " .. (if nth > 9 then "10+" else tostring(nth)))
end

-- Which optional notes of the first lesson were really done, and where it was skipped: FirstVisit fills in whatever was jumped over.
local function lesson(p, a, what)
	if once(a, "lesson " .. what) then
		custom(p, "FirstLesson", 1, "Note - " .. what, "After - " .. (a.visit and VISIT[a.visit.step] or "Unknown"))
	end
end
function Analytics.skipped(p)
	local a = sessions[p]
	if a and a.prof then
		lesson(p, a, "Skipped")
	end
end

-- A piece of furniture was put down (server/Shift "furnish").
function Analytics.placed(p)
	local run = sessions[p] and sessions[p].decorate
	if run then
		run.placed += 1
		step(p, "Decorate", run, DECORATE, if run.placed >= 3 then 4 else 3)
	end
end

-- Robux. Shown and asked for are the client's word, bought is Roblox's (server/Passes, server/Purchases, server/GiftShop).
local function offer(p, a, id, n)
	local name = type(id) == "string" and OFFERS[id]
	if not name or (n < 3 and Config.PASSES[id] and p:GetAttribute(Config.passAttribute(id)) == true) then
		return
	end
	a.offers = a.offers or {}
	local run, now = a.offers[id], os.clock()
	if n == 1 and run and now - run.at < 60 then
		return -- the same page drawn again
	elseif n == 1 or (n == 2 and not run) then
		run = { id = guid(), step = 0, at = now }
		a.offers[id] = run
	end
	step(p, "RobuxOffer", run, OFFER, n, if n < 3 then { CustomField01 = "Offer - " .. name, CustomField02 = dayText(a.number or 0) } else nil)
end
function Analytics.sold(p, id)
	local a = sessions[p]
	if a and a.prof then
		offer(p, a, id, 3)
	end
end

local function reel(p, a, result: string)
	custom(p, "OpeningMontage", math.min(math.round(os.clock() - a.montage), 300), "Result - " .. result) -- value = seconds seen
	a.montage = nil
end

-- Hints that need no customer and no open day. True if `key` was one of them.
local function screen(p, a, s, key, arg): boolean
	if key == "picked" then
		visited(p, a, "Save picked")
	elseif key == "montage" then
		a.montage = os.clock()
		visited(p, a, "Montage started")
	elseif key == "reel" then
		if a.montage then
			reel(p, a, if arg == "skipped" then "Skipped" else "Watched")
			visited(p, a, "Montage over")
		end
	elseif key == "offer" or key == "prompt" then
		offer(p, a, arg, if key == "offer" then 1 else 2)
	elseif key == "together" or key == "invite" then
		if s.host == p then
			Analytics.friends(p, if key == "together" then 1 else 2)
		end
	elseif key == "decorate" then
		a.decorate = { id = guid(), step = 0, placed = 0 }
		step(p, "Decorate", a.decorate, DECORATE, 1, {
			CustomField01 = "Pieces - " .. (if next(a.prof.furniture or {}) then "Some" else "None"),
			CustomField02 = if a.prof.builderSeen then "Been here before" else "First time",
		})
	elseif key == "piece" then
		step(p, "Decorate", a.decorate, DECORATE, 2)
	else
		return false
	end
	return true
end

-- What their money buys as they open the shop.
local function means(p, s, prof): string
	if s.mode ~= "compete" and s.host ~= p then
		return "Money - Guest"
	end
	for _, o in Config.supplies(prof) do
		if o.stock and o.item.price <= (prof.cash or 0) then
			return "Money - Enough for something"
		end
	end
	return "Money - Too little"
end

-- Shop's client -> server direction carries only these UI hints. No client
-- names, step numbers, purchases or custom fields go to AnalyticsService.
function Analytics.ui(p, s, key, stream, chair, visit)
	local a = sessions[p]
	if not a or not a.prof or not s or screen(p, a, s, key, chair) then
		return
	elseif not stream or stream ~= s.stream[p] or not s.playing[p] then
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
			CustomField03 = means(p, s, a.prof),
		})
	elseif key == "shelf" then
		local shelf = type(chair) == "string" and SHELVES[chair]
		if shelf and a.shop and a.shop.kind == "catalogue" and once(a, "shelf " .. shelf) then
			custom(p, "CatalogueShelf", 1, "Shelf - " .. shelf, dayText(a.number or 0))
		end
	elseif (key == "seat" or key == "tool" or key == "tick" or LESSON[key]) and s.shift.open and type(chair) == "number" then
		local c = s.chairs[chair]
		if not c or c.done or c.visit ~= visit or (c.only and c.only ~= p) or not c.walkAt then return end
		if key == "seat" then
			mark(p, a, "Customer seated")
			visited(p, a, "Customer seated")
			Analytics.fresh(s, c, 2)
		elseif LESSON[key] then
			if c.order.tutorial then
				lesson(p, a, LESSON[key])
				visited(p, a, LESSON[key])
			end
		elseif key == "tool" then
			mark(p, a, "Tool picked up")
			visited(p, a, "Scissors taken")
		elseif c.work[p] and ticked(c) then
			mark(p, a, "Job ticked")
			visited(p, a, "Haircut done")
		end
	end
end

function Analytics.leave(p, s, away)
	Analytics.visitOver(p)
	local a = sessions[p]
	sessions[p] = nil
	if not a or (not a.prof and s) then return end
	local day = a.number or 0
	local last = if away then "Watching" elseif s and s.shared.paused then "Paused"
		elseif s and not s.playing[p] then "Title" else a.last
	if a.montage then
		reel(p, a, "Left the game")
	end
	send(p, function()
		service:LogCustomEvent(p, "SalonExit", 1, {
			CustomField01 = "Last - " .. last,
			CustomField02 = dayText(day),
			CustomField03 = servedText(a),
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
