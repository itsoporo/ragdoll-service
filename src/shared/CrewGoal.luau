-- The crew goal's rules (server/CrewGoal runs it): while two or more share a salon, a few of the day's customers have to go home with
-- STARS or more, and two different people have to have really worked on them. Whoever worked on one is paid, nobody else; an idle friend
-- does not hold the others up. A goal g is keyed by UserId, so that it outlives a disconnect:
-- {need, done, by = {[uid] = {slot, cash}}: worked on a customer that counted, in that save, which the goal then owed that much;
-- paid = {[uid] = cash they got, 0 = none}, carry = true: see server}.
local CrewGoal = {}

CrewGoal.STARS = 4
CrewGoal.MOST = 3 -- customers
CrewGoal.CREW = 2 -- people: with fewer it was solo work beside somebody idle

function CrewGoal.new()
	return { need = 0, done = 0, by = {}, paid = {} }
end

-- How many customers it takes, when the goal comes up with `left` of them still to serve: half of those, so one bad haircut (or joining
-- late) does not lose the day. Coming up again it only ever gets easier, and nobody left to serve changes nothing.
function CrewGoal.need(g, left: number): number
	if left <= 0 then
		return g.need
	end
	local fair = g.done + math.min(CrewGoal.MOST, math.ceil(left / 2))
	return if g.need > 0 then math.min(g.need, fair) else fair
end

function CrewGoal.helpers(g): number
	local n = 0
	for _ in g.by do
		n += 1
	end
	return n
end

function CrewGoal.met(g): boolean
	return g.need > 0 and g.done >= g.need and CrewGoal.helpers(g) >= CrewGoal.CREW
end

-- What clients are told (Room.set "goal").
function CrewGoal.view(g)
	local by = {}
	for uid in g.by do
		table.insert(by, uid)
	end
	return { done = math.min(g.done, g.need), need = g.need, met = CrewGoal.met(g), by = by }
end

function CrewGoal.selfTest()
	local g = CrewGoal.new()
	for left, want in { 1, 1, 2, 2, 3, 3, 3 } do
		assert(CrewGoal.need(g, left) == want, "half of who is left, three at most")
	end
	assert(CrewGoal.need(g, 0) == 0 and not CrewGoal.met(g), "nobody left: no goal, and no goal is not a reached one")
	g.need = CrewGoal.need(g, 6)
	g.done, g.by[1] = 3, {}
	assert(not CrewGoal.met(g), "one person's work is no crew's")
	g.by[2] = {}
	assert(CrewGoal.met(g) and #CrewGoal.view(g).by == 2, "two are")
	g.done = 5
	assert(CrewGoal.view(g).done == 3, "never 5 of 3")
	g = { need = 3, done = 1, by = {}, paid = {} }
	assert(CrewGoal.need(g, 1) == 2 and CrewGoal.need(g, 6) == 3 and CrewGoal.need(g, 0) == 3, "easier for a shorter rest of the day, never harder, never given away")
end

return CrewGoal
