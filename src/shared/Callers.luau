-- Callers: once a salon day, between two customers, both phones ring. Each caller says in one line what they bring; the one you answer is the
-- next customer, with that twist, and the other phone goes over your shoulder (design/HILLCLIMB.md, prototype A).
-- Rules only, for both sides. server/Callers offers, checks and applies; client/Callers shows it; who moves how: Shared.CallMotion.
local Callers = {}

Callers.SECS = 8 -- to choose, once both have spoken; then both hang up and somebody ordinary comes
Callers.GRACE = 6 -- seconds the server waits on top: the ringing before, and a slow connection

-- line: what they shout down the phone. hello: what they say as they sit, so it is clear who came.
-- surprise: the one of Shared.Surprises they bring for certain (turn: which one of the lost property). slip: the house rule on their ticket, brief = on a phone.
Callers.LIST = {
	{ id = "remote", surprise = "property", turn = 1, line = "Something in my hair just beeped.", hello = "It beeped again. You heard that, right?" },
	{ id = "phone", surprise = "phone", line = "I'm always on the other line.", hello = "My phone is on loud. Sorry in advance." },
	{ id = "gum", surprise = "gum", line = "I lost my gum. Near my head.", hello = "It was mint. I want it back." },
	{ id = "sneezy", sneezeBoost = 2, line = "I sneeze at scissors. And Tuesdays.", hello = "Are those scissors? Oh no." },
	{ id = "rush", rush = true, line = "My wedding is in four minutes!", hello = "Hurry! They are playing the song!",
		slip = "Tip x2 while the timer is green", brief = "Tip x2 in green" },
	{ id = "press", press = true, line = "Five stars, I tip double. Four, I tell Mother.", hello = "Mother is waiting by the phone.",
		slip = "5 stars: tip x2. Less: half the tip", brief = "5 stars: tip x2" },
	{ id = "thirsty", line = "I am so thirsty. Do you also cut hair?", hello = "Not one drop since breakfast." },
	{ id = "butter", floppyBoost = 1.5, line = "I buttered the scissors. You're welcome.", hello = "I used the good butter." },
}
Callers.BY_ID = {}
for i, caller in Callers.LIST do
	caller.index = i
	Callers.BY_ID[caller.id] = caller
end

-- Who rings: two ids. can = {[id] = true}: who would work on this customer. o.first = nobody has answered here yet: always the first two.
-- o.sure = one of them has to bring a surprise today: only those ring, whoever has not been met first (o.met).
-- o.snub = who was hung up on last time: they ring again. o.pick = who came last time: not twice running.
-- Nil: fewer than two.
function Callers.pair(rng: Random, can, o): (string?, string?)
	local pool = {}
	for i, caller in Callers.LIST do
		local id = caller.id
		if can[id] and not (o.first and i > 2) and not (o.sure and not caller.surprise) then
			local rank = rng:NextNumber()
			if o.first then
				rank = i
			elseif o.sure and o.met and o.met[caller.surprise] then
				rank += 2
			elseif id == o.pick then
				rank += 1
			elseif id == o.snub and not o.sure then
				rank = -1
			end
			table.insert(pool, { id = id, rank = rank })
		end
	end
	if #pool < 2 then
		return nil, nil
	end
	table.sort(pool, function(a, b)
		return a.rank < b.rank
	end)
	local a, b = pool[1].id, pool[2].id
	if not o.first and rng:NextNumber() < 0.5 then -- (the one who was hung up on is not always the left phone)
		a, b = b, a
	end
	return a, b
end

-- What the one who was answered brings: get(order, "hello"), get(order, "floppyBoost")... Nil for everybody else.
function Callers.get(order, key: string)
	local caller = Callers.BY_ID[order.call or ""]
	return if caller then caller[key] else nil
end

-- What their word does to the tip (Orders.score). inTime = the timer is green.
function Callers.tip(id: string?, stars: number, inTime: boolean): number
	local caller = Callers.BY_ID[id or ""]
	if not caller then
		return 1
	end
	return (if caller.rush and inTime then 2 else 1) * (if caller.press then (if stars == 5 then 2 else 0.5) else 1)
end

-- Saved with the slot: {pick, snub} = who was answered and who was hung up on last. Nil = nobody rang yet.
function Callers.clean(saved)
	if type(saved) ~= "table" or not (Callers.BY_ID[saved.pick] and Callers.BY_ID[saved.snub]) then
		return nil
	end
	return { pick = saved.pick, snub = saved.snub }
end

function Callers.selfTest()
	local all = {}
	for i, caller in Callers.LIST do
		all[caller.id] = true
		assert(#caller.id <= 12 and #caller.line <= 50 and #caller.hello <= 50, caller.id .. ": one short line")
		assert((caller.rush or caller.press) == (caller.slip and true), caller.id .. ": a rule for the tip is on the ticket")
		assert(caller.index == i)
	end
	local rng = Random.new(7)
	local a, b = Callers.pair(rng, all, { first = true })
	assert(a == "remote" and b == "phone", "the first call is always the same two")
	assert(Callers.pair(rng, { remote = true }, {}) == nil, "one phone is no choice")
	local seen = {}
	for _ = 1, 300 do
		local x, y = Callers.pair(rng, all, { snub = "gum", pick = "rush" })
		assert(x ~= y and (x == "gum" or y == "gum"), "whoever was hung up on rings again")
		assert(x ~= "rush" and y ~= "rush", "not the same one twice running")
		seen[x :: string], seen[y :: string] = true, true
		x, y = Callers.pair(rng, all, { sure = true, snub = "butter", met = { property = true } })
		assert(Callers.BY_ID[x].surprise and Callers.BY_ID[y].surprise and x ~= "remote" and y ~= "remote", "the sure ones, new ones first")
		x, y = Callers.pair(rng, { rush = true, press = true, butter = true }, { snub = "gum" })
		assert(x and y and x ~= "gum" and y ~= "gum", "nobody who would not work")
	end
	for _, caller in Callers.LIST do
		assert(seen[caller.id] or caller.id == "rush", "everybody gets a turn: " .. caller.id)
	end
	assert(Callers.tip(nil, 5, true) == 1 and Callers.tip("gum", 5, true) == 1 and Callers.tip("junk", 5, true) == 1)
	assert(Callers.tip("rush", 1, true) == 2 and Callers.tip("rush", 5, false) == 1 and Callers.tip("press", 5, false) == 2 and Callers.tip("press", 4, true) == 0.5, "the tips")
	assert(Callers.clean(nil) == nil and Callers.clean({ pick = "gum" }) == nil and Callers.clean({ pick = "gum", snub = "junk" }) == nil)
	assert(Callers.clean({ pick = "gum", snub = "rush", cash = 9 }).cash == nil)
end

return Callers
