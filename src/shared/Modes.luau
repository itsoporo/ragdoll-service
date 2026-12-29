-- The three ways the people in one salon can work, chosen by the host. Pure: server/Shift.luau runs them, client/HudLobby.luau offers them.
local Config = require(script.Parent.Config)

local Modes = {}

Modes.LIST = {
	{ id = "shop", name = "Shared shop", max = 4, about = "A chair each, one shop. Help next door when it gets busy." },
	{ id = "coop", name = "Co-op", max = 4, about = "Everybody on the same customer. Four stylists, eight hands." },
	{ id = "compete", name = "Compete", max = #Config.CHAIRS, about = "The same customer for each of you, a station each. Best cut wins." },
}
Modes.BY_ID = {}
for _, m in Modes.LIST do
	Modes.BY_ID[m.id] = m
end

-- Customers at a time, as the day's count and goal see it (Compete: the same customer in every chair is one).
function Modes.lines(mode: string, people: number): number
	return if mode == "shop" then math.clamp(people, 1, #Config.CHAIRS) else 1
end

-- The chair somebody is kept to (nil = any). seat = their number in the salon, 1 = who came first.
function Modes.station(mode: string, seat: number): number?
	return if mode == "coop" then 1 elseif mode == "compete" then seat else nil
end

-- Compete: puts rows ({id, total 0..100, secs, out = why there is no cut: never started, or the stylist left}) best first and returns the winner's id, nil for a draw.
-- A better cut wins; as good, the quicker one; to the second as quick, nobody.
function Modes.rank(rows)
	local function key(r)
		return if r.out then -1 else math.floor(r.total + 0.5), if r.out then 0 else math.floor(r.secs)
	end
	local function better(a, b)
		local at, as = key(a)
		local bt, bs = key(b)
		if at ~= bt then
			return at > bt
		end
		return as < bs
	end
	table.sort(rows, better)
	local first, second = rows[1], rows[2]
	return if first and not first.out and (not second or better(first, second)) then first.id else nil
end

function Modes.selfTest()
	assert(Modes.lines("shop", 0) == 1 and Modes.lines("shop", 2) == 2 and Modes.lines("shop", 9) == #Config.CHAIRS, "a chair each, as far as they go")
	assert(Modes.lines("coop", 4) == 1 and Modes.lines("compete", 3) == 1, "one customer")
	assert(Modes.station("shop", 2) == nil and Modes.station("coop", 4) == 1 and Modes.station("compete", 2) == 2, "stations")
	for _, m in Modes.LIST do
		for seat = 1, m.max do
			local at = Modes.station(m.id, seat)
			assert(at == nil or Config.CHAIRS[at], m.id .. " has a chair for everybody it lets in")
		end
	end
	local function rows(...)
		local out = {}
		for i, r in { ... } do
			out[i] = { id = i, total = r[1], secs = r[2], out = r[3] }
		end
		return out
	end
	assert(Modes.rank(rows({ 80, 50 }, { 91, 90 })) == 2, "the better cut wins, however long it took")
	assert(Modes.rank(rows({ 80.2, 50 }, { 79.9, 40 })) == 2, "the same score on the card: the quicker one")
	assert(Modes.rank(rows({ 80, 50.1 }, { 80, 50.9 })) == nil, "to the second as good: a draw")
	assert(Modes.rank(rows({ 0, 0, true }, { 3, 90 })) == 2 and Modes.rank(rows({ 0, 90 }, { 0, 10, true })) == 1, "no cut at all loses to any cut")
	assert(Modes.rank(rows({ 0, 9, true }, { 0, 2, true })) == nil, "two of those: nobody")
	local three = rows({ 50, 9 }, { 90, 9 }, { 70, 9 })
	assert(Modes.rank(three) == 2 and three[2].id == 3 and three[3].id == 1, "and the rest in order")
	assert(Modes.rank({}) == nil, "nobody played")
end

return Modes
