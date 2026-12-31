-- ReactionRules: tuning and pure helpers for customers who fight back (squirm, giggle fit, boop, sneeze,
-- dizzy spin, chomp, swat, grudge). Shared by server/Reactions (timing, scoring) and client/Reactions
-- (telegraphs, counters). Every reaction has a readable wind-up, a counter, a timeout, and starts gentle.
local Gestures = require(script.Parent:WaitForChild("Gestures"))
local Book = require(script.Parent:WaitForChild("DecorList"))

local R = {}

-- Customers served (fewest among present players) before a reaction can happen at all.
R.GATE = { squirm = 1, chomp = 1, sneeze = 2, swat = 3 }
R.RAMP = 12 -- served count at full intensity

function R.level(served: number?): number
	return math.clamp((served or 0) / R.RAMP, 0, 1)
end
-- Motion amplitude: newcomers get small movements...
function R.amp(level: number): number
	return 0.4 + 0.6 * level
end
-- ...and long wind-ups.
function R.lead(base: number, level: number): number
	return base * (1.7 - 0.7 * level)
end

R.SQUIRM = { lead = 1.0, dur = 2.4, gap = { 16, 30 }, holdFrac = 0.4, steadyDamp = 0.15 }
-- hitAt / window: the ring on the nose closes at hitAt of the wind-up, and a tap within `window` seconds of that plugs it
R.SNEEZE = { lead = 1.6, grace = 0.3, tickle = 160, perSec = 0.35, hitAt = 0.75, window = 0.3, dropLevel = 0.5 }
-- A tap `t` seconds into a wind-up of `lead`: "early", "good" or "late".
function R.sneezeTap(t: number, lead: number): string
	local d = t - lead * R.SNEEZE.hitAt
	return if d < -R.SNEEZE.window then "early" elseif d > R.SNEEZE.window then "late" else "good"
end
-- Clean air: each placed purifier (layout.places of shared/Furnishings) cuts the sneeze chance by `per`, at most `cap`.
-- No humidifier or heater pieces exist; fans don't count (they stir the clippings up).
R.AIR = { per = 0.15, cap = 0.3 }
local AIRY = {}
for _, item in Book.items do
	AIRY[item.id] = item.category == "purifiers" or nil
end
function R.airy(id: string): boolean
	return AIRY[id] == true
end
-- Multiplier on R.SNEEZE.perSec for a salon's placed pieces (nil = none placed).
function R.sneezeScale(places): number
	local n = 0
	for _, row in places or {} do
		if AIRY[row.id] then
			n += 1
		end
	end
	return 1 - math.min(R.AIR.cap, n * R.AIR.per)
end
R.DIZZY = { on = 4 * math.pi, decay = 1.6, dur = 4, free = 1, penalty = 3 }
R.GIGGLE = { rate = { ticklish = 1.4, chatty = 0.6, chill = 0.5, vip = 0.35, sleepy = 0.3 }, decay = 0.7, warn = 0.5, dur = 2.2, radius = 0.4, rest = 3 }
R.BOOP = { radius = 0.24, maxSpeed = 7, free = 3, cooldown = 0.7 }
R.SWAT = { decay = 0.07, lead = 0.75, reach = 1.8, force = 45, cooldown = 6 }
R.CHOMP = { after = 0.9, lead = 0.6, release = 1.3, bite = { 1.2, 2.4 }, tug = 30, cooldown = 4 }
R.GRUDGE = { chance = 0.25, keep = 5, forgiveStars = 4, trustSecs = 25, dodgeRadius = 1.9, dodgeSpeed = 20, dodgeCooldown = 6 }
R.STEADY_RADIUS = 1.5 -- a co-op partner's bare hand this close to the head holds it still
R.BONUS = { bless = 3, held = 2, teamwork = 4, boop = 1, cap = 12 } -- tip dollars, capped per customer

-- One mouth per customer: what may cut in on what. rank 4 = pain, 3 = a spoken line, 2 = reaction, 1 = idle noise.
-- tts = what Roblox text-to-speech says while there is no uploaded clip; shut = made with the mouth closed.
R.VOICE = {
	scream = { rank = 4, tts = "Waaah!" },
	ouch = { rank = 4, tts = "Ow!" },
	sneeze = { rank = 4, tts = "Ah, choo!" },
	line = { rank = 3 },
	gasp = { rank = 2, tts = "Huh!" },
	giggle = { rank = 2, tts = "Hee hee hee!" },
	happy = { rank = 2, tts = "Woo hoo!" },
	ooh = { rank = 2, tts = "Oooh!" },
	grumble = { rank = 2, tts = "Ugh!" },
	yuck = { rank = 2, tts = "Eew! Bleh!" },
	drink = { rank = 2 },
	aah = { rank = 2, tts = "Aaah..." },
	hum = { rank = 1, shut = true },
	snore = { rank = 1, shut = true },
	babble = { rank = 1, tts = "Blah, blah, bibbity blah!" },
}
-- May `kind` start while `current` (nil = silence) has been sounding for `age` seconds?
function R.voiceWins(kind: string, current: string?, age: number): boolean
	if not current then
		return true
	end
	local new, old = R.VOICE[kind].rank, R.VOICE[current].rank
	return new > old or (new == old and new >= 3 and age > 0.4) -- a fresh slap restarts the "ow"
end

R.PAIN_PITCH = { 0.86, 0.98 } -- each "ow" is this much below the customer's own pitch, never above the recording: a high one is disturbing
-- Which of `n` clips next: any but the `last` one (nil = none yet).
function R.nextClip(n: number, last: number?): number
	return if last and n > 1 then (last - 1 + math.random(1, n - 1)) % n + 1 else math.random(1, n)
end

-- Head data space (design/rig.json): customer faces -Z.
R.POINTS = {
	noseTip = Vector3.new(0, 2.76, -1.25),
	underNose = Vector3.new(0, 2.6, -1.14),
	earL = Vector3.new(-1.05, 3.0, 0.1),
	earR = Vector3.new(1.05, 3.0, 0.1),
	neckFront = Vector3.new(0, 1.85, -0.5),
	neckL = Vector3.new(-0.5, 1.85, 0),
	neckR = Vector3.new(0.5, 1.85, 0),
}

R.LINES = {
	dizzyChill = { "Wheeee!", "Again! AGAIN!", "I'm a helicopter!" },
	dizzyVip = { "Put me DOWN.", "I can see two of my lawyers.", "This is NOT the spa package." },
	dizzy = { "The room is doing cartwheels...", "Whoa. There are three of you.", "My eyes went on holiday." },
	blessed = { "Thank you!", "Phew. Saved by the finger!", "Bless ME? Bless YOU." },
	teamwork = { "Four hands! Fancy.", "Ooh, a team effort.", "Now THAT is service." },
	grudge = { "You again. Easy on the cheeks.", "Remember me? My cheek does.", "No sudden moves, okay?" },
	yank = { "Easy! That's attached to me!", "My head is not a doorknob.", "Ow! I need that neck later.", "It doesn't come off. I've checked." },
	forgive = { "Okay... you're alright.", "Fine. Truce.", "I knew I could trust you." },
}

function R.pick(rng: Random, list: { string }): string
	return list[rng:NextInteger(1, #list)]
end

-- Ops a client may send ({t="react", k, id?}); RELAY ones are cosmetic and only echoed to other clients.
R.KINDS = { bless = true, held = true, boop = true, giggle = true, chomp = true, unchomp = true, swat = true, dodge = true, trust = true, wriggle = true, yank = true }
R.RELAY = { boop = true, giggle = true, chomp = true, unchomp = true, swat = true, dodge = true, trust = true, wriggle = true, yank = true }
-- The signs (shared/Gestures) and a poke (id = Gestures.ZONES) are for show only; seconds one player has to wait between two.
R.SIGN_REST, R.POKE_REST = 1, 0.25
R.POKES = { sweet = 2, cross = 6, forget = 5, annoy = 0.35 } -- pokes in a row they like, pokes until they have had it, s until forgotten
R.KINDS.poke, R.RELAY.poke = true, true
for id in Gestures.BY_ID do
	R.KINDS[id], R.RELAY[id] = true, true
end

function R.sanitize(op)
	if type(op) ~= "table" or op.t ~= "react" or type(op.k) ~= "string" or not R.KINDS[op.k] then
		return nil
	end
	local id = op.id
	if id ~= nil and not (type(id) == "number" and id % 1 == 0 and id >= 0 and id < 2 ^ 31) then
		return nil
	end
	if op.k == "poke" and not Gestures.ZONES[id or 0] then
		return nil
	end
	return { t = "react", k = op.k, id = id }
end

-- Adds a capped tip bonus to a customer's reaction record; returns dollars actually added.
function R.award(rec, kind: string): number
	local add = math.min(R.BONUS[kind] or 0, R.BONUS.cap - (rec.bonus or 0))
	if add <= 0 then
		return 0
	end
	rec.bonus = (rec.bonus or 0) + add
	return add
end

-- Grudge list in a profile: newest last, unique by name, at most GRUDGE.keep.
function R.addGrudge(list, g)
	list = R.removeGrudge(list, g.name)
	table.insert(list, g)
	while #list > R.GRUDGE.keep do
		table.remove(list, 1)
	end
	return list
end

function R.removeGrudge(list, name: string)
	local out = {}
	for _, e in list or {} do
		if e.name ~= name then
			table.insert(out, e)
		end
	end
	return out
end

function R.selfTest()
	assert(R.level(0) == 0 and R.level(R.RAMP * 2) == 1, "level clamps")
	assert(R.lead(1, 0) > R.lead(1, 1) and R.amp(0) < R.amp(1), "newcomers get longer, softer reactions")
	assert(R.sanitize({ t = "react", k = "bless", id = 4 }).id == 4, "valid op passes")
	assert(R.sneezeTap(0.2, 1.6) == "early" and R.sneezeTap(1.2, 1.6) == "good" and R.sneezeTap(1.9, 1.6) == "late", "the nose tap has a window")
	for k in R.RELAY do
		assert(R.KINDS[k], k .. " is relayed but never let in")
	end
	assert(R.sanitize({ t = "react", k = "nuke" }) == nil, "unknown kind rejected")
	assert(R.sanitize({ t = "react", k = "held", id = 0.5 }) == nil, "fractional id rejected")
	assert(R.sanitize({ t = "cut" }) == nil, "other ops rejected")
	assert(R.sanitize({ t = "react", k = "fingerheart" }) and R.sanitize({ t = "react", k = "poke", id = 4 }), "signs and pokes pass")
	assert(not R.sanitize({ t = "react", k = "poke" }) and not R.sanitize({ t = "react", k = "poke", id = 99 }), "a poke lands somewhere")
	assert(R.voiceWins("ouch", "line", 0) and not R.voiceWins("giggle", "line", 9), "only pain interrupts a sentence")
	assert(not R.voiceWins("ouch", "scream", 0.1) and R.voiceWins("ouch", "scream", 1), "pain restarts, but not at once")
	assert(R.voiceWins("hum", nil, 0) and not R.voiceWins("hum", "babble", 9), "idle noise never cuts in")
	local heard, last = {}, nil
	for _ = 1, 200 do
		local k = R.nextClip(4, last)
		assert(k ~= last and k >= 1 and k <= 4, "never the same scream twice in a row")
		heard[k], last = true, k
	end
	assert(#heard == 4 and R.nextClip(1, 1) == 1, "every scream gets its turn")
	assert(R.PAIN_PITCH[1] < R.PAIN_PITCH[2] and R.PAIN_PITCH[2] <= 1, "no squeaky ow")
	assert(R.airy("scrap_filter") and not R.airy("tin_whisk"), "purifiers clean the air, fans don't")
	assert(R.sneezeScale(nil) == 1 and R.sneezeScale({ a = { id = "tin_whisk" } }) == 1, "no purifier, no change")
	assert(math.abs(R.sneezeScale({ a = { id = "scrap_filter" } }) - 0.85) < 1e-9, "one purifier")
	local many = {}
	for i = 1, 12 do
		many["k" .. i] = { id = "pipe_cleaner" }
	end
	assert(math.abs(R.sneezeScale(many) - (1 - R.AIR.cap)) < 1e-9 and R.sneezeScale(many) > 0, "purifiers stack up to a cap, never to zero")
	local rec = {}
	local total = 0
	for _ = 1, 10 do
		total += R.award(rec, "bless")
	end
	assert(total == R.BONUS.cap and rec.bonus == R.BONUS.cap, "bonus is capped")
	local list = {}
	for i = 1, R.GRUDGE.keep + 2 do
		list = R.addGrudge(list, { name = "n" .. i })
	end
	list = R.addGrudge(list, { name = "n" .. (R.GRUDGE.keep + 2) })
	assert(#list == R.GRUDGE.keep and list[#list].name == "n" .. (R.GRUDGE.keep + 2), "grudges dedupe and cap")
	assert(#R.removeGrudge(list, "n3") == R.GRUDGE.keep - 1, "forgiving removes the grudge")
	return true
end

return R
