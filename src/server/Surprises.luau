-- Surprises, server side (the rules: Shared.Surprises; the contract: design/SURPRISES.md). Decides who gets one and when, keeps the one
-- true state, checks every move against the surprise's own rules, holds the customer's timer meanwhile and pays. Called from Shift.
-- Goes out as Shop("surprise", chair, {k, visit, ...}): "due" (get it ready, and say when your hands are free), "start", "act" (somebody
-- else's move), "state" (yours did not count: this is how it is), "end" (outcome = nil: called off).
-- One with `sits` (the lost property) is there from the start: it comes in with them, holds the timer only while somebody is at it, and stays until DONE.
-- c.surprise, from the roll until it is over = {def, seed, from, base, free, due?, cutAt?, cell?, forced?, at?, state?, holds?, and with
-- sits: pulledAt?, held = seconds it has held the timer, last?, spoke?}
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Orders = require(Shared.Orders)
local Rules = require(Shared.Surprises)
local Callers = require(Shared.Callers)
local Config = require(Shared.Config)
local Analytics = require(script.Parent.Analytics)
local Reactions = require(script.Parent.Reactions)
local Room = require(script.Parent.Room)

local Surprises = {}

local rng = Random.new()
local LINGER = 4 -- sits: seconds the timer still waits after a move
local SPEAK = 4 -- sits: seconds after they sat down, so their hello can be read first

local function cutScore(c): number
	for _, s in Orders.score(c.state, c.order, 0).steps do
		if s.kind == "haircut" then
			return s.score
		end
	end
	return 100
end

-- The salon takes one turn per arrival, shared by all chairs. Keep the guaranteed
-- customer's turn across a rejoin, and keep the owner's test salon separate.
local function propertyTurn(c, forced: boolean?): number
	local s = c.salon
	local profile = not forced and Room.profiles[s.host]
	if not profile then
		s.testPropertyTurn = (s.testPropertyTurn or 0) + 1
		return s.testPropertyTurn
	end
	local had = s.shift.had
	if c.continued and had.surprise == c.seed and type(had.propertyTurn) == "number" and had.propertyTurn % 1 == 0 and had.propertyTurn > 0 then
		return had.propertyTurn
	end
	profile.propertyTurn = (profile.propertyTurn or 0) + 1
	if had.surprise == c.seed then
		had.propertyTurn = profile.propertyTurn
	end
	return profile.propertyTurn
end

local function plan(c, def, from: number, forced: boolean?)
	c.surprise = { def = def, seed = rng:NextInteger(1, 2 ^ 30), from = from, base = cutScore(c), forced = forced, free = {} }
	if def.sits then
		local x = c.surprise
		local turn = if def.id == "property" then propertyTurn(c, forced) else nil
		x.state, x.at, x.due, x.cell, x.held = def.new(Random.new(x.seed), turn), Room.now(c.salon), true, 1, 0
	end
end

-- Which one that is: with Two Phones on they may have had it on day 1, so it is the first they have not met.
local function sureOne(s)
	local owner = Room.owner(s)
	local met = owner and Room.profiles[owner].surprises
	for _, def in if Config.CALLS and met then Rules.LIST else {} do
		if def.ready and not met[def.id] then
			return def
		end
	end
	return Rules.BY_ID[Rules.SURE.id]
end

-- The day of the sure one (Rules.SURE), and nobody had it yet. shift.had.surprise = the seed of whoever has it (a rejoin brings it back), true = done.
function Surprises.owed(s): boolean
	return s.shift.n == Rules.SURE.day and s.mode ~= "compete" and not s.shift.had.surprise and sureOne(s).ready
end

-- The last customer of that day, and still owed: this one comes for a haircut with nothing on loan, a purchase waits a day (as Vip.must).
function Surprises.must(s): boolean
	return Surprises.owed(s) and s.shift.spawned + 1 >= s.shift.size
end

-- Shift.spawnCustomer, once somebody has a chair; and Shift.enter, for whoever still sat there when they left (only the sure one).
function Surprises.roll(s, chair: number, c)
	local had = s.shift.had
	local again = c.continued and had.surprise == c.seed
	local sure = again or Surprises.owed(s)
	if s.mode == "compete" or c.fresh or not Rules.eligible(c.order, if sure then Rules.DAY else s.shift.n)
		or not sure and (c.continued or rng:NextNumber() >= Rules.CHANCE) then
		return
	end
	local def = if again and Callers.get(c.order, "surprise") then Rules.BY_ID[Callers.get(c.order, "surprise")]
		elseif sure then sureOne(s) else Rules.pick(rng:NextNumber(), s.lastSurprise)
	if def then
		had.surprise = if sure then c.seed else had.surprise
		s.lastSurprise = def.id
		plan(c, def, rng:NextNumber(Rules.START[1], Rules.START[2]))
		if def.sits and not c.continued then -- (a continued one is sent whole in a moment)
			Room.tell(s, "surprise", chair, Surprises.info(c))
		end
	end
end

-- Two Phones: they said on the phone that they have this one (server/Callers). turn = which of the lost property, the next time round it is due.
function Surprises.promise(s, chair: number, c, id: string, turn: number?)
	local had, profile = s.shift.had, Room.profiles[s.host]
	if turn and profile then
		local items = #Rules.BY_ID.property.ITEMS
		profile.propertyTurn = (profile.propertyTurn or 0) + (turn - 1 - (profile.propertyTurn or 0)) % items -- (plan takes one more)
	end
	had.surprise, s.lastSurprise = c.seed, id
	plan(c, Rules.BY_ID[id], Rules.START[1])
	if c.surprise.def.sits then
		Room.tell(s, "surprise", chair, Surprises.info(c))
	end
end

-- Tilly's sandwich: a few snips into the very first haircut half of one springs out of her hair. Only to laugh at: nothing to do, nothing paid.
function Surprises.snack(chair: number, c)
	if not (c.testSnack or Config.SANDWICH and c.order.tutorial) or c.order.snack then
		return
	end
	c.snips = (c.snips or 0) + 1
	if c.snips >= Rules.SNACK then
		c.order.snack = true -- (saved with the visit: once)
		Room.tell(c.salon, "sandwich", chair, { visit = c.visit })
		for p in Room.here(c.salon) do
			Analytics.snack(p)
		end
	end
end

-- The owner's test salon (OwnerTools): this one, at the next snip (sits: at once, the caller tells everybody), whatever the day and whether it is ready or not.
function Surprises.force(c, id: string)
	plan(c, Rules.BY_ID[id], 0, true)
end

-- What a client needs to know of it, also one that comes in the middle (Shift info).
function Surprises.info(c)
	local x = c.surprise
	if not x or c.done or not x.due then
		return nil
	elseif not x.at then
		return { k = "due", visit = c.visit, id = x.def.id }
	end
	local teach = {} -- user ids: who has not met this one yet
	for p in c.salon.present do
		local prof = Room.profiles[p]
		if prof and not (prof.surprises and prof.surprises[x.def.id]) then
			table.insert(teach, p.UserId)
		end
	end
	return { k = "start", visit = c.visit, id = x.def.id, seed = x.seed, cell = x.cell, t = Room.now(c.salon) - x.at, state = x.state, teach = teach }
end

-- Shift.onOp, after somebody cut some hair.
function Surprises.onCut(chair: number, c, cells: { number })
	local x = c.surprise
	if not x or x.at then
		return
	end
	x.cutAt, x.cell = Room.now(c.salon), cells[#cells // 2 + 1] or x.cell or 1
	if not x.due then
		x.due = true
		Room.tell(c.salon, "surprise", chair, Surprises.info(c))
	end
end

local function say(c, chair: number, key: string)
	local lines = c.surprise.def.says[key]
	if lines then
		Room.tell(c.salon, "say", chair, lines[rng:NextInteger(1, #lines)])
	end
end

-- Called off, nothing earned: time was turned back, or its own code broke.
function Surprises.cancel(chair: number, c)
	local x = c.surprise
	c.surprise = nil
	if x and x.at then
		Room.tell(c.salon, "surprise", chair, { k = "end", visit = c.visit })
	end
end

local function finish(chair: number, c, outcome: string, part: number?)
	local x = c.surprise
	local id, bonus = x.def.id, Rules.pay(x.def, outcome, part, c.order.price)
	if bonus > 0 then
		Reactions.tip(c, bonus)
	end
	c.state.penalty += Rules.cost(x.def, outcome) -- points, under "Slips" on the receipt; no slap, no mistake
	for p in if outcome == "late" then {} else Room.here(c.salon) do -- (nobody did anything: the lesson comes again next time)
		local prof = Room.profiles[p]
		prof.surprises = prof.surprises or {}
		prof.surprises[id] = true -- (no lesson next time, and its stamp: Shared.Stylist)
	end
	Room.tell(c.salon, "surprise", chair, { k = "end", visit = c.visit, outcome = outcome, bonus = bonus })
	say(c, chair, outcome)
	c.surprise = nil
	local had = c.salon.shift.had
	if had.surprise == c.seed then
		had.surprise = true -- paid: not again after a rejoin
	end
end

-- Time was turned back. What they came in with is still in there, and what came out of it stays out.
function Surprises.rewound(chair: number, c)
	if c.surprise and not c.surprise.def.sits then
		Surprises.cancel(chair, c)
	end
end

-- Shift.conclude, before the bonus is counted: with sits, whatever they did of it is paid at the bell.
function Surprises.leave(chair: number, c)
	local x = c.surprise
	if x and x.def.sits then
		local outcome, part = x.def.done(x.state, x.def.secs)
		if outcome then
			finish(chair, c, outcome, part)
		end
	end
end

-- Nobody who works here is in a lesson, a menu or a minigame: they said so themselves (client/Surprises), and silence is a no.
local function everybodyFree(s, x): boolean
	local any = false
	for p in Room.here(s) do
		if s.playing[p] then
			if not x.free[p] then
				return false
			end
			any = true
		end
	end
	return any
end

local function step(s, chair: number, c, t: number)
	local x = c.surprise
	if x.def.sits then
		x.holds = x.pulledAt ~= nil and t - x.pulledAt < LINGER and x.held < x.def.secs
		x.held += if x.holds then t - (x.last or t) else 0
		x.last = t
		if not (x.spoke or x.pulledAt or c.waiting) and t - c.arriveAt >= SPEAK then
			x.spoke = true
			say(c, chair, "start")
		end
		local outcome, part = x.def.done(x.state, 0)
		if outcome then
			finish(chair, c, outcome, part)
		end
		return
	elseif x.at then
		local outcome, part = x.def.done(x.state, t - x.at)
		if outcome or t - x.at >= x.def.secs then
			finish(chair, c, outcome or "late", part)
		end
		return
	elseif not x.cutAt or t - x.cutAt > Rules.CUTTING or (c.react and c.react.active) or not everybodyFree(s, x) then
		return
	end
	if not x.forced then
		if t < (x.lookAt or 0) then
			return
		end
		x.lookAt = t + 0.5
		local done = (cutScore(c) - x.base) / math.max(100 - x.base, 1)
		if done >= Rules.LATE then
			c.surprise = nil
			return
		elseif done < x.from then
			return
		end
	end
	x.state, x.at, x.holds = x.def.new(Random.new(x.seed)), t, true
	Room.tell(s, "surprise", chair, Surprises.info(c))
	say(c, chair, "start")
end

-- Shift.tick, for whoever sits in that chair. True while their timer stands still.
function Surprises.tick(s, chair: number, c, t: number): boolean
	if not c.surprise then
		return false
	end
	local ok, err = pcall(step, s, chair, c, t)
	if not ok then -- one broken surprise must not stop the salon
		warn("[Surprises]", err)
		Surprises.cancel(chair, c)
	end
	return c.surprise ~= nil and c.surprise.holds == true
end

-- {t = "surprise"} from Shift.onOp: the salon, the chair and the customer have been checked.
function Surprises.onOp(player: Player, chair: number, c, op)
	local s, x = c.salon, c.surprise
	if not x then
		return
	elseif op.k == "free" then
		x.free[player] = op.on == true or nil
	elseif op.k == "act" and x.at then
		local a, t = Rules.clean(op.a), Room.now(s)
		if not a then
			return
		end
		-- (how close together two moves arrive says nothing: a shaky connection bunches them up, and a refused one jumps back on their screen)
		local ok, line = x.def.act(x.state, a, t - x.at)
		if ok then
			x.pulledAt = t
		end
		for _, p in if ok then Room.viewers(s) else { player } do
			if not ok or p ~= player then
				Net.get().Shop:FireClient(p, "surprise", chair, { k = if ok then "act" else "state", visit = c.visit, a = if ok then a else nil, state = x.state })
			end
		end
		if ok and line then -- (the lost property: a word for each thing that comes out)
			say(c, chair, line)
		end
	end
end

return Surprises
