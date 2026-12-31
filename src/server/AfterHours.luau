-- After Hours, server side (rules, plan and medals: Shared.AfterHours). Between two days every stylist may play rounds of their own, one for each
-- free or bought play waiting in their slot (Shared.AfterHours.plays). The play is spent and saved as the round is dealt, so neither leaving nor
-- another server gives it back.
-- The server deals the seed, starts the clock, and judges every slap and every wig itself by the same rules as the client draws them
-- (Shared.AfterHours.act), so only aimed play in its time and at a hand's pace adds up. A round counts when it is over: time up, LEAVE, or cut
-- by the next day. Whoever disconnects or changes saves in the middle loses that round and nothing else. Whoever plays counts as
-- still shopping (s.shopping), also after asking for the next day; the day's own deadline (Shift "nextShift") stands.
-- Remotes: After RemoteFunction ("start") -> {id, seed, game, golden = one fly is worth cash, once a real day (Shared.SalonEvents)} | nil, message;
--          ("finish", id) -> {score, best, was, stamp = a gift box stamp was won, gold = cash for the golden fly} | nil
--          AfterHit RemoteEvent (id, seconds after GO, x, y): see Shared.AfterHours.act
-- Everybody in the salon sees the scores of the rounds being played: Shop("room", "after", {{id = userId, score}} | nil).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Furnishings = require(Shared.Furnishings)
local Rules = require(Shared.AfterHours)
local Net = require(Shared.Net)
local SalonEvents = require(Shared.SalonEvents)
local Stylist = require(Shared.Stylist)
local Analytics = require(script.Parent.Analytics)
local Cards = require(script.Parent.Cards)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)

local AfterHours = {}

local STEP = 0.5 -- seconds between two looks at the rounds (and two score boards)
local rng = Random.new()
local rounds = {} -- [Player] = their last round: {id, s, prof, game, free = not a bought play, stamp, play = Shared.AfterHours.round, score = the final one, was, at = os.clock() of GO, done}
local nextId = 0
local buckets = setmetatable({}, { __mode = "k" }) -- [Player] = {ask, hit}

local function allow(player: Player, key: string, rate: number, burst: number): boolean
	local mine = buckets[player] or {}
	buckets[player] = mine
	local t = os.clock()
	local b = mine[key] or { tokens = burst, t = t }
	mine[key] = b
	b.tokens, b.t = math.min(burst, b.tokens + (t - b.t) * rate), t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

-- Their salon is closed for the night and they have its card in hand: not on the title of a new salon, not away watching.
local function closed(player: Player, s): boolean
	local tl = s and s.tally[player]
	return tl ~= nil and tl.summary ~= nil and not s.shift.open and not Room.away(s, player)
end

-- The round, while it still counts: same salon, same save, same evening, in time.
local function round(player: Player, id)
	local r = rounds[player]
	if r and r.id == id and not r.done and Room.of(player) == r.s and Room.profiles[player] == r.prof and closed(player, r.s)
		and os.clock() <= r.at + Rules.SECS + Rules.LATE then
		return r
	end
	return nil
end

local paidGold = setmetatable({}, { __mode = "k" }) -- [profile] = the day, at once: the account hears of it a moment later (or after an outage)

-- Cash for the day's golden fly, once per account and real day (Save.daily "goldDay"), however many plays they have. Returns it, nil = had it already.
local function payGold(player: Player, prof): number?
	local day = os.time() // 86400
	if (paidGold[prof] or 0) >= day or not prof.demo and Save.paidDay(player, "goldDay") >= day then
		return nil
	end
	paidGold[prof] = day
	local cash = Config.dailyBonus(Config.tierFor(prof.unlocked))
	task.spawn(function()
		local due = cash
		if prof.demo then
			prof.cash += due
		elseif not Save.daily(player, day, cash, "goldDay") or Room.profiles[player] ~= prof then
			return -- (gone meanwhile, or an outage: it waits in their slot)
		else
			due = Save.claim(player, prof)
		end
		Stylist.life(prof).earned += due
		Analytics.cash(player, due, prof.cash, "Gameplay", "goldenFly")
		Room.profile(player)
		if not prof.demo then
			Save.save(player, prof)
		end
	end)
	return cash
end

local function over(player: Player, r)
	r.done, r.score = true, Rules.total(r.play, os.clock() - r.at)
	if r.waiting and not r.s.shift.open then
		r.s.shopping[player] = nil
	end
	if Room.profiles[player] ~= r.prof then
		return
	end
	-- shortcut: a bought play never wins a gift box stamp (gift boxes are random, so it would be a paid way to random items); before Config.AFTER.product
	-- is priced, the rules card and the closing card must say so (client/HudAfter, client/HudDay)
	r.stamp = r.free and r.score >= Rules.medals(r.game)[1]
	if r.stamp then
		Furnishings.earn(r.prof, 1)
	end
	for i, e in r.play.plan do
		if e.golden and (r.play.got[i] or 0) > 0 then
			r.gold = payGold(player, r.prof)
		end
	end
	if r.score > r.was then
		Stylist.life(r.prof)[r.game] = r.score
		local tl = r.s.tally[player]
		if tl and not r.s.shift.open then
			Cards.summary(r.prof, tl.summary) -- a pinned stamp won here belongs to tonight's card (client/HudDay reads the new best itself)
		end
	end
	if r.stamp or r.score > r.was then
		Room.profile(player) -- (saved with the slot: autosave, leaving and closing)
	end
end

local function onRequest(player: Player, kind, id)
	if not allow(player, "ask", 1, 6) then
		return nil, "Slow down"
	end
	if kind == "start" then
		local s, prof = Room.of(player), Room.profiles[player]
		if not (prof and closed(player, s)) then
			return nil, "The minigame starts when the day is done."
		elseif not Rules.ready(prof) then
			return nil, "No minigame play left for tonight."
		elseif s.shift.nextAt - Room.now(s) < Rules.LEAD + Rules.SECS then -- (the doors would cut the round, and the play is gone)
			return nil, "The next day is about to start. Play after it!"
		end
		local last = rounds[player]
		nextId += 1
		local event = SalonEvents.byId(s.shared.event or "")
		local game = Rules.gameFor(prof)
		local golden = if game == "fly" and event and event.goldenFly then true else nil
		local seed = rng:NextInteger(1, 1e9)
		rounds[player] = {
			id = nextId, s = s, prof = prof, game = game, free = (prof.afterFree or 0) > 0, play = Rules.round(game, Rules.plan(game, seed, golden)), score = 0,
			was = Stylist.life(prof)[game], at = os.clock() + Rules.LEAD,
		}
		rounds[player].waiting = not s.shopping[player] or (last ~= nil and last.s == s and not last.done and last.waiting) -- asked for the next day already (or before a round they left without "finish"):
		s.shopping[player] = true -- a partner's asking must not cut the round, and the play with it
		Rules.spend(prof)
		Room.profile(player)
		task.spawn(Save.save, player, prof)
		return { id = nextId, seed = seed, game = game, golden = golden }
	elseif kind == "finish" then
		local r = rounds[player]
		if not r or r.id ~= id then
			return nil
		end
		if not r.done then
			over(player, r)
		end
		return { score = r.score, best = Stylist.life(r.prof)[r.game], was = r.was, stamp = r.stamp, gold = r.gold }
	end
	return nil, "Unknown request"
end

local function onHit(player: Player, id, t, x, y)
	local r = if allow(player, "hit", 6, 10) then round(player, id) else nil
	local late = if r and type(t) == "number" then os.clock() - r.at - t else nil
	if late and late >= -Rules.EARLY and late <= Rules.LATE then
		Rules.act(r.play, t, x, y)
	end
end

-- The scores of a salon, to everybody in it, when they changed.
local function board(s)
	local list, key = {}, ""
	for _, p in s.crew do
		local r = rounds[p]
		if r and r.s == s and not r.done then
			local score = math.max(0, r.play.score)
			table.insert(list, { id = p.UserId, score = score })
			key ..= p.UserId .. ":" .. score .. ","
		end
	end
	if key ~= (s.afterKey or "") then
		s.afterKey = key
		Room.set(s, "after", if #list > 0 then list else nil)
	end
end

function AfterHours.start()
	local net = Net.get()
	net.After.OnServerInvoke = onRequest
	net.AfterHit.OnServerEvent:Connect(onHit)
	task.spawn(function()
		while true do
			task.wait(STEP)
			for p, r in table.clone(rounds) do
				if Room.profiles[p] ~= r.prof then -- gone, or on another save
					rounds[p] = nil
				elseif not r.done and not round(p, r.id) then
					over(p, r)
				end
			end
			for _, s in Room.all do
				board(s)
			end
		end
	end)
end

return AfterHours
