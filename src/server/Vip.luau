-- The Daily VIP, server side (who they are: Shared.Vip). server/Shift asks whether the next customer is the VIP, and says when one was served.
-- They come once a day to a salon where somebody has not been paid by today's VIP yet: never before salon day Rules.FIRST, in a lesson, or
-- instead of the customer for something just bought. On day FIRST they come whoever has been paid, as the last customer at the latest (must). Counted as served at the bell only, so one who had to go (Shift sendOff) comes back.
-- Pay: whoever worked on them gets their own pay a second time, once per account and real day (Save.daily "vipDay"), into their own till.
-- It never touches the score, so Compete stays fair, nor the day's takings, so a shared till counts nothing twice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MC = require(Shared.MetaConfig)
local Net = require(Shared.Net)
local Rules = require(Shared.Vip)
local SalonEvents = require(Shared.SalonEvents)
local Stylist = require(Shared.Stylist)
local Analytics = require(script.Parent.Analytics)
local Room = require(script.Parent.Room)
local Save = require(script.Parent.Save)

local Vip = {}

local paid = setmetatable({}, { __mode = "k" }) -- [profile] = the day, at once: the account hears of it a moment later (or after an outage)

local function today(): number
	return os.time() // 86400
end

local function owed(p: Player, day: number): boolean
	local prof = Room.profiles[p]
	return prof ~= nil and (paid[prof] or 0) < day and (prof.demo or Save.paidDay(p, "vipDay") < day)
end

-- Work of their own, half of an equal share of all that was ever done, leavers' included: the bell asks only about those still here, so
-- whoever rings for a partner who left has served the VIP, but not earned double. (Holding the head through a squirm is no work here: only the client says so.)
local function worked(c, p: Player, cards): boolean
	local total, people, mine = 0, if (c.work.gone or 0) > 0 then 1 else 0, c.work[p] or 0
	for _, n in c.work do
		total += n
	end
	for _ in cards do
		people += 1
	end
	return mine > 0 and mine >= total * 0.5 / people
end

-- The last customer of day FIRST, and no VIP yet: this one is it, a purchase waits a day.
function Vip.must(s): boolean
	return s.shift.n == Rules.FIRST and not s.shift.vip and s.shift.spawned + 1 >= s.shift.size
end

-- Is the next customer the VIP? busy = this one has to be somebody else.
function Vip.due(s, busy: boolean): boolean
	if s.vipCall then
		return true
	elseif busy or s.shift.n < Rules.FIRST then
		return false
	end
	for _, c in s.chairs do
		if c.order.vip and not c.done then
			return false
		end
	end
	if Vip.must(s) then
		return true
	end
	local day, due = today(), false
	for p in if (s.vipSeen or 0) >= day then {} else Room.here(s) do
		due = due or owed(p, day)
	end
	return due
end

-- Dresses their order and returns the seed.
function Vip.arrive(s, order): number
	local day, event = s.vipCall or today(), SalonEvents.byId(s.shared.event or "")
	local hidden = event ~= nil and event.vipDisguise == true and not s.vipCall
	s.vipCall = nil
	Rules.dress(order, day, MC.requestText(order, false), hidden)
	return Rules.seed(day, hidden)
end

-- The owner's test salon asks for one (server/OwnerTools): after = how many days from now, so the next looks can be seen too.
function Vip.call(s, prof, after: number)
	s.vipCall, paid[prof] = today() + after, nil
end

-- cards = what everybody just earned (Shift conclude): card.vip = the same again, card.vipAway = it went to their own salon's till.
function Vip.served(s, c, cards)
	local day = c.order.vip
	if not day then
		return
	end
	s.vipSeen, s.shift.vip = math.max(s.vipSeen or 0, day), true
	for p in c.helpers do
		local card, prof = cards[p], Room.profiles[p]
		if not card or card.cash <= 0 or not worked(c, p, cards) or not owed(p, day) then
			continue
		end
		local bonus = card.cash * (Rules.PAY - 1)
		paid[prof] = day
		card.vip, card.vipAway = bonus, if Room.face(p) == prof then nil else true
		task.spawn(function()
			local due = bonus
			if prof.demo then
				prof.cash += due
			elseif not Save.daily(p, day, bonus, "vipDay") or Room.profiles[p] ~= prof then
				return -- (gone meanwhile, or an outage: it waits in their slot)
			else
				due = Save.claim(p, prof)
			end
			Stylist.life(prof).earned += due
			Analytics.cash(p, due, prof.cash, "Gameplay", "vip")
			Room.profile(p)
			if card.vipAway then -- (else their receipt says it)
				Net.get().Shop:FireClient(p, "toast", "The VIP paid you double: +$" .. bonus .. " into your own salon's till!")
			end
			if not prof.demo then
				Save.save(p, prof)
			end
		end)
	end
end

return Vip
