-- Order generation, haircut targets and scoring. Pure; runs on server (authority) and client (tickets).
local Config = require(script.Parent.Config)

local Orders = {}

Orders.STYLES = {
	buzz = "Buzz Cut",
	lowfade = "Low Fade",
	taper = "Taper",
	highfade = "High Fade",
	mohawk = "Mohawk",
	burstfade = "Burst Fade",
	curtains = "Curtains",
}
-- Ticket order of steps.
Orders.KINDS = { "haircut", "wash", "pores", "pimples", "mask", "moisturize", "teeth", "makeup", "massage" }
Orders.KIND_LABEL = {
	wash = "Face Wash", pores = "Pore Suction", pimples = "Pimple Pop", mask = "Face Mask",
	moisturize = "Moisturizer", teeth = "Teeth Clean", massage = "Head Massage",
}
-- Makeup colours; op.color and service.color are indices into this list.
Orders.MAKEUP = {
	{ name = "Cherry", color = Color3.fromRGB(205, 30, 60) },
	{ name = "Bubblegum", color = Color3.fromRGB(255, 110, 180) },
	{ name = "Plum", color = Color3.fromRGB(125, 40, 110) },
	{ name = "Coral", color = Color3.fromRGB(255, 125, 90) },
	{ name = "Sky", color = Color3.fromRGB(90, 170, 255) },
	{ name = "Gold", color = Color3.fromRGB(230, 180, 40) },
	{ name = "Mint", color = Color3.fromRGB(110, 225, 170) },
}
local MAKEUP_COLORS = { lips = { 1, 2, 3, 4 }, blush = { 2, 4 }, shadow = { 3, 5, 6, 7 } }
local MAKEUP_LABEL = { lips = "Lipstick", blush = "Blush", shadow = "Eyeshadow" }

local PRICE = { haircut = 15, wash = 6, pores = 8, pimples = 8, mask = 9, moisturize = 6, teeth = 9, makeup = 6, massage = 7 }
local STYLE_EXTRA = { buzz = 0, lowfade = 3, taper = 4, highfade = 6, mohawk = 8, burstfade = 9, curtains = 10 }
local MOOD = { chill = 1.1, ticklish = 1.0, sleepy = 0.9, chatty = 1.0, vip = 1.35 }
local PERSONALITIES = { "chill", "ticklish", "sleepy", "chatty", "vip" }

local FIRST = { "Gertrude", "Bartholomew", "Ziggy", "Mabel", "Thaddeus", "Priya", "Ollie", "Dolores", "Kwame",
	"Esperanza", "Rufus", "Yuki", "Fitz", "Beatrix", "Lorenzo", "Wanda", "Desmond", "Marisol", "Clyde", "Penelope",
	"Ignatius", "Tilly", "Boris", "Ingrid", "Mortimer", "Sunny", "Agnes", "Hector", "Lulu", "Percival" }
local LAST = { "Wobblesworth", "Pinecone", "McFluff", "Spatula", "Butterbean", "Quibble", "Noodleman", "Picklesby",
	"Featherstone", "Crumpet", "Bobbleton", "Snoozington", "Fizzlewick", "Puddlefoot", "Wafflecone", "Tumbleweed",
	"Sprocket", "Jellybean", "Muffintop", "Gumdrop", "Kerfuffle", "Biscuitson", "Doodlebug", "Fernsby" }

local OPEN = {
	chill = { "Hey hey.", "Sup, barber.", "No rush, friend.", "Good vibes only today." },
	ticklish = { "Hee hee, be gentle!", "Okay, but please don't tickle my ears.", "I'm VERY ticklish. Just so you know." },
	sleepy = { "*yawn*", "Mmm... wake me when it's fresh.", "Sorry, I napped in the lobby." },
	chatty = { "Oh my gosh, hi! My cousin's dog's groomer says you're the best.", "Okay so, long story short:", "You will NOT believe my week. Anyway!" },
	vip = { "Darling.", "I have a gala in forty minutes.", "My agent booked me here, so impress me." },
}
local CUT_LINES = {
	buzz = { "Buzz it all. Make me aerodynamic.", "Number two all over. I want to feel the wind.", "Make me look like a fuzzy tennis ball." },
	lowfade = { "Low fade, please. Clean around the ears like a fresh lawn.", "Give me a low fade. Subtle, like a ninja.", "Low fade. My grandma should still approve." },
	taper = { "Just a taper. Neat on the neck, I have a job interview... as a mime.", "Taper the sides, keep it classy.", "A taper, like a pencil that went to finishing school." },
	highfade = { "High fade! Skin on the sides, party on top.", "Fade it high. I want daylight above my ears.", "High fade, sharp enough to slice bread." },
	mohawk = { "Mohawk. Tall. Majestic. Like a startled rooster.", "Strip down the middle, bald on the sides. My band needs this.", "Mohawk, please. My pet iguana has one and I'm jealous." },
	burstfade = { "Burst fade around the ears, like a sunrise over my head.", "Burst fade! Keep the back long, I'm emotionally attached to it.", "Burst fade. Make my ears look like they're on stage." },
	curtains = { "Curtains, like it's 1997 and I'm in a boy band.", "Long and floppy up top. I want to flip my hair dramatically.", "Curtains, please. I practise hair flips in the mirror." },
}
local EXTRA_LINES = {
	wash = { "Scrub my face, I fell asleep in a sandbox.", "Wash my face? It's been through a lot." },
	pores = { "Suck out those nose dots. They've been there since summer camp.", "My nose has polka dots. Vacuum them." },
	pimples = { "Pop my pimples. Gently! They have names.", "I've got some bumps that need bopping." },
	mask = { "A face mask would be divine.", "Slap on a mask. Not literally slap, please." },
	moisturize = { "Moisturize me, I'm crunchy.", "Some cream after? My face is a desert." },
	teeth = { "My teeth could use a scrub. I had spinach. For a week.", "Brush my teeth? My dentist is on vacation." },
	massage = { "Ooh, and a little head massage?", "Finish with a head rub, I've earned it." },
}
local CLOSE = { "", "", " Thanks!", " You're a legend.", " Please and thank you!" }

Orders.LINES = {
	thirsty = { "Could I get a water? My throat is a desert.", "Is there... water? I'm parched like a raisin.", "Water, please! I talked too much on the way here." },
	quenched = { "Ahh! Liquid happiness.", "Glug glug glug. Perfect.", "Hydrated and ready!" },
	impatient = { "Uh... any day now?", "My hair is growing back while I wait.", "Is this a haircut or a hostage situation?" },
	sleepy = { "zzz... huh? Still here?", "*snore* ...", "Mmm... five more minutes..." },
	slap = { "OW! Hey!", "Did you just SLAP me?!", "Rude!", "I felt that in my soul." },
	[5] = { "WOW! I look like a movie poster!", "Best day of my life. Take my money!", "I'm going to frame this haircut." },
	[4] = { "Looking sharp! Nice work.", "Ooh, I like it a lot.", "My friends are going to be so jealous." },
	[3] = { "Not bad. Not bad at all.", "It's... a haircut! Thanks.", "Solid. I'll be back. Probably." },
	[2] = { "Hmm. My mom will say it's nice.", "I'll wear a hat for a bit.", "Interesting choice. Interesting." },
	[1] = { "WHAT DID YOU DO TO MY HEAD?!", "I'm telling everyone. EVERYONE.", "My dog is going to bark at me." },
}

local function pick(rng: Random, list)
	return list[rng:NextInteger(1, #list)]
end

function Orders.line(rng: Random, key): string
	return pick(rng, Orders.LINES[key])
end

local SKIN = { Color3.fromRGB(255, 220, 185), Color3.fromRGB(240, 195, 150), Color3.fromRGB(210, 160, 115),
	Color3.fromRGB(170, 115, 75), Color3.fromRGB(120, 80, 50), Color3.fromRGB(85, 55, 35), Color3.fromRGB(180, 230, 140) }
local HAIR = { Color3.fromRGB(35, 25, 20), Color3.fromRGB(90, 55, 30), Color3.fromRGB(200, 150, 70), Color3.fromRGB(240, 220, 150),
	Color3.fromRGB(180, 60, 30), Color3.fromRGB(150, 150, 155), Color3.fromRGB(90, 140, 255), Color3.fromRGB(255, 100, 190) }
local EYES = { Color3.fromRGB(70, 45, 25), Color3.fromRGB(60, 120, 200), Color3.fromRGB(60, 150, 80), Color3.fromRGB(40, 40, 40) }
local SHIRT = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 210, 60), Color3.fromRGB(150, 110, 255),
	Color3.fromRGB(90, 220, 140), Color3.fromRGB(255, 150, 60), Color3.fromRGB(245, 245, 245) }

function Orders.generate(rng: Random, unlocked: { [string]: boolean })
	local styles, kinds, thirst = {}, {}, false
	for _, u in Config.UNLOCKS do
		if unlocked[u.id] or u.price == 0 then
			for _, s in u.services do
				if Orders.STYLES[s] then
					table.insert(styles, s)
				elseif s == "thirst" then
					thirst = true
				else
					kinds[s] = true
				end
			end
		end
	end
	local extras = {}
	for _, k in Orders.KINDS do
		if kinds[k] then
			table.insert(extras, k)
		end
	end

	local personality = pick(rng, PERSONALITIES)
	local chosen = {}
	local wantCut = #extras == 0 or rng:NextNumber() < 0.85
	local style = if wantCut then pick(rng, styles) else nil
	-- Newest unlocks show up more often so fresh services get used.
	if wantCut and #styles > 1 and rng:NextNumber() < 0.35 then
		style = styles[#styles]
	end
	local nExtra = if #extras == 0 then 0 else rng:NextInteger(if wantCut then 0 else 1, math.min(3, #extras))
	local pool = table.clone(extras)
	for _ = 1, nExtra do
		local k = table.remove(pool, rng:NextInteger(1, #pool))
		chosen[k] = true
	end

	local services, parts, price = {}, {}, 0
	table.insert(parts, pick(rng, OPEN[personality]))
	if style then
		table.insert(services, { kind = "haircut", style = style, label = Orders.STYLES[style] })
		price += PRICE.haircut + STYLE_EXTRA[style]
		table.insert(parts, pick(rng, CUT_LINES[style]))
	end
	for _, k in Orders.KINDS do
		if chosen[k] then
			if k == "makeup" then
				local mk = {}
				for _, sub in { "lips", "blush", "shadow" } do
					if rng:NextNumber() < 0.55 then
						table.insert(mk, sub)
					end
				end
				if #mk == 0 then
					mk = { "lips" }
				end
				for _, sub in mk do
					local ci = pick(rng, MAKEUP_COLORS[sub])
					local name = Orders.MAKEUP[ci].name
					table.insert(services, { kind = "makeup", style = sub, color = ci, label = MAKEUP_LABEL[sub] .. ": " .. name })
					price += PRICE.makeup
					table.insert(parts, ({
						lips = name .. " lipstick, please!",
						blush = "A little " .. name .. " blush.",
						shadow = name .. " eyeshadow. Make it pop!",
					})[sub])
				end
			else
				table.insert(services, { kind = k, label = Orders.KIND_LABEL[k] })
				price += PRICE[k]
				table.insert(parts, pick(rng, EXTRA_LINES[k]))
			end
		end
	end
	if personality == "vip" then
		price = math.floor(price * 1.3)
	end

	return {
		name = pick(rng, FIRST) .. " " .. pick(rng, LAST),
		line = table.concat(parts, " ") .. pick(rng, CLOSE),
		personality = personality,
		look = {
			skin = pick(rng, SKIN),
			hair = pick(rng, HAIR),
			eyes = pick(rng, EYES),
			shirt = pick(rng, SHIRT),
			scale = Vector3.new(rng:NextNumber(0.9, 1.12), rng:NextNumber(0.94, 1.08), rng:NextNumber(0.92, 1.08)),
		},
		services = services,
		price = price,
		patience = 60 + 25 * #services, -- seconds of full-mark waiting is half of this
		canThirst = thirst, -- server may set order.thirsty during the visit
	}
end

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function fade(lat: number, lo: number, hi: number, short: number, long: number): number
	return short + (long - short) * smooth(lo, hi, lat)
end

-- Target hair length (0 bald .. 1 long) at a scalp point. Uses the normal only, so it is scale-free:
-- normal.Y ~ height on the head, |normal.X| ~ side, -normal.Z ~ front. headLocalPos is kept for future styles.
function Orders.hairTarget(style: string, _headLocalPos: Vector3, normal: Vector3): number
	local lat, side = normal.Y, math.abs(normal.X)
	if style == "buzz" then
		return 0.2
	elseif style == "lowfade" then
		return fade(lat, -0.35, 0.0, 0.05, 0.6)
	elseif style == "taper" then
		return fade(lat, -0.4, -0.1, 0.2, 0.6)
	elseif style == "highfade" then
		return fade(lat, 0.05, 0.45, 0.05, 0.6)
	elseif style == "mohawk" then
		return 0.05 + 0.55 * (1 - smooth(0.22, 0.34, side)) * smooth(-0.3, -0.1, lat)
	elseif style == "burstfade" then
		local ear = math.max(normal:Dot(Vector3.new(1, -0.15, 0).Unit), normal:Dot(Vector3.new(-1, -0.15, 0).Unit))
		return 0.6 - 0.55 * smooth(0.55, 0.85, ear)
	elseif style == "curtains" then
		return fade(lat, -0.4, 0.1, 0.25, 0.65)
	end
	return 1
end

local function coverage(set, total: number): number
	if total == 0 then
		return 0
	end
	local n = 0
	for _ in set do
		n += 1
	end
	return math.clamp(n / total / 0.75, 0, 1) -- 75% coverage counts as full (some skin is out of reach)
end

local function stepScore(state, order, s): number
	local head = state.head
	if s.kind == "haircut" then
		if #state.scalp == 0 then
			return 0
		end
		local sum = 0
		for c, v in state.scalp do
			local target = Orders.hairTarget(s.style, head.positions[v], head.normals[v])
			sum += math.max(0, 1 - math.abs(state.hair[c] - target) / 0.25)
		end
		return sum / #state.scalp
	elseif s.kind == "wash" then
		return coverage(state.wash, #state.face) * (if state.rinsed then 1 else 0.5)
	elseif s.kind == "mask" then
		return coverage(state.mask, #state.face) * (if state.peeled then 1 else 0.6)
	elseif s.kind == "moisturize" then
		return coverage(state.cream, #state.face)
	elseif s.kind == "pores" then
		if #state.blackheads == 0 then
			return 1
		end
		local n = 0
		for _, b in state.blackheads do
			n += if b.out then 1 else 0
		end
		return n / #state.blackheads
	elseif s.kind == "pimples" then
		if #state.pimples == 0 then
			return 1
		end
		local sum = 0
		for _, p in state.pimples do
			sum += p.popped or 0
		end
		return sum / #state.pimples
	elseif s.kind == "teeth" then
		local sum, n = 0, 0
		for tooth, s0 in state.teeth0 do
			n += 1
			sum += if s0 > 0 then 1 - state.teeth[tooth] / s0 else 1
		end
		local base = if n > 0 then sum / n else 1
		return base * (if state.food then 0.6 else 1)
	elseif s.kind == "massage" then
		return state.massage
	elseif s.kind == "makeup" then
		local zone = state.zones[s.style]
		local layer = state.makeup[s.style]
		if #zone == 0 then
			return if next(layer) then 1 else 0
		end
		local inZone = {}
		local good = 0
		for _, c in zone do
			inZone[c] = true
			if layer[c] == s.color then
				good += 1
			end
		end
		local spill = 0
		for c in layer do
			if not inZone[c] then
				spill += 1
			end
		end
		return math.clamp(good / #zone / 0.8 - 0.5 * spill / #zone, 0, 1)
	end
	return 0
end

-- waitSeconds = effective waiting (the server drains it faster while the customer is thirsty).
function Orders.score(state, order, waitSeconds: number)
	local steps, sum, hasCut = {}, 0, false
	for _, s in order.services do
		local sc = math.floor(stepScore(state, order, s) * 100 + 0.5)
		table.insert(steps, { label = s.label, score = sc })
		sum += sc
		hasCut = hasCut or s.kind == "haircut"
	end
	if order.thirsty then
		local sc = if state.watered then 100 else 0
		table.insert(steps, { label = "Water", score = sc })
		sum += sc
	end
	local accuracy = if #steps > 0 then sum / #steps else 0
	local P = order.patience or 100
	local waitScore = 100 * math.clamp(1.5 - waitSeconds / P, 0, 1)

	-- Cutting hair nobody asked to have cut.
	local damage = 0
	if not hasCut and #state.scalp > 0 then
		local lost = 0
		for _, h in state.hair do
			lost += 1 - h
		end
		damage = 40 * lost / #state.scalp
	end

	local total = 0.8 * accuracy + 0.2 * waitScore - 10 * state.slaps - state.penalty - damage
	total = math.clamp(math.floor(total + 0.5), 0, 100)
	local stars = if total >= 90 then 5 elseif total >= 75 then 4 elseif total >= 60 then 3 elseif total >= 40 then 2 else 1
	local mood = math.clamp((MOOD[order.personality] or 1) - 0.15 * state.slaps - 0.2 * state.redness + 0.2 * state.massage, 0.5, 1.5)
	local tip = math.floor(order.price * (total / 100) ^ 2 * mood) + (if stars >= 2 then 2 else 0)
	return {
		steps = steps,
		accuracy = math.floor(accuracy + 0.5),
		wait = math.floor(waitScore + 0.5),
		total = total,
		stars = stars,
		tip = tip,
		-- Base pay follows accuracy so finishing untouched customers is not a cash farm.
		cash = math.floor(order.price * accuracy / 100 + 0.5) + tip,
	}
end

-- Stub head: a sphere bust with scalp on top, face in front, two eyes, a nose, lips and 8 teeth.
function Orders.stubHead()
	local head = { positions = {}, normals = {}, tags = {} }
	local function add(p, n, tag)
		table.insert(head.positions, p)
		table.insert(head.normals, n)
		table.insert(head.tags, tag)
	end
	local centre = Vector3.new(0, 2.9, 0)
	for i = 0, 23 do
		for j = 0, 23 do
			local lat = math.rad(-80 + 160 * i / 23)
			local lon = 2 * math.pi * j / 24
			local n = Vector3.new(math.cos(lat) * math.sin(lon), math.sin(lat), -math.cos(lat) * math.cos(lon))
			local p = centre + n * 1.1
			local front = -n.Z
			local tag
			if n.Y > -0.25 and front < 0.55 then
				tag = "scalp"
			elseif front > 0.55 and math.abs(n.X) < 0.12 and n.Y > -0.25 and n.Y < 0.05 then
				tag = "nose"
			elseif front > 0.55 and math.abs(n.X) < 0.3 and n.Y < -0.38 and n.Y > -0.55 then
				tag = "lip"
			elseif front > 0.55 and math.abs(math.abs(n.X) - 0.33) < 0.1 and math.abs(n.Y - 0.15) < 0.08 then
				tag = "eye"
			elseif front > 0.4 and n.Y < 0.5 then
				tag = "face"
			else
				tag = "neck"
			end
			add(p, n, tag)
		end
	end
	for t = 1, 8 do
		add(centre + Vector3.new((t - 4.5) * 0.08, -0.45, -0.95), Vector3.new(0, 0, -1), string.format("tooth%02d", t))
	end
	return head
end

function Orders.selfTest()
	local State = require(script.Parent.CustomerState)
	local head = Orders.stubHead()
	local function run(services, setup, wait)
		local order = { services = services, price = 30, personality = "chill", patience = 100 }
		local state = State.new(head, order, 42)
		if setup then
			setup(state, order)
		end
		return Orders.score(state, order, wait or 20), state
	end
	local function perfectCut(style)
		return function(state)
			for c, v in state.scalp do
				state.hair[c] = Orders.hairTarget(style, head.positions[v], head.normals[v])
			end
		end
	end
	local cut = { { kind = "haircut", style = "lowfade", label = "Low Fade" } }

	local perfect = run(cut, perfectCut("lowfade"))
	assert(perfect.total >= 95 and perfect.stars == 5, "perfect cut should score high, got " .. perfect.total)
	local untouched = run(cut)
	assert(untouched.total <= 25 and untouched.stars == 1, "untouched should score low, got " .. untouched.total)
	assert(untouched.cash <= 1 and perfect.cash >= 50, "pay should follow quality")
	local slapped = run(cut, function(state, o)
		perfectCut("lowfade")(state, o)
		State.apply(state, { t = "slap", at = Vector3.zero, v = Vector3.zero })
		State.apply(state, { t = "slap", at = Vector3.zero, v = Vector3.zero })
	end)
	assert(slapped.total <= perfect.total - 18 and slapped.tip < perfect.tip, "slaps should lower score and tip")
	local wrongStyle = run(cut, perfectCut("mohawk"))
	assert(wrongStyle.total < 60, "wrong style should not pass, got " .. wrongStyle.total)
	local slow = run(cut, perfectCut("lowfade"), 200)
	assert(slow.total <= 82, "slow service should lose the wait score, got " .. slow.total)

	-- Unordered haircut damage on a skin-only order.
	local skin = { { kind = "pores", label = "Pore Suction" } }
	local clean = run(skin, function(state)
		for i in state.blackheads do
			State.apply(state, { t = "suck", i = i })
		end
	end)
	local buzzed = run(skin, function(state)
		for i in state.blackheads do
			State.apply(state, { t = "suck", i = i })
		end
		local all = {}
		for c in state.scalp do
			table.insert(all, c)
		end
		State.apply(state, { t = "cut", cells = all, len = 0.05 })
	end)
	assert(clean.total >= 95, "all blackheads out should score high, got " .. clean.total)
	assert(buzzed.total <= clean.total - 30, "unordered cut should cost score")

	-- Generation covers unlocks and stays priced.
	local rng = Random.new(7)
	local all = {}
	for _, u in Config.UNLOCKS do
		all[u.id] = true
	end
	for _ = 1, 200 do
		local o = Orders.generate(rng, all)
		assert(#o.services >= 1 and o.price > 0 and #o.line > 0, "bad order")
	end
	local o = Orders.generate(rng, {})
	assert(o.services[1].kind == "haircut" and (o.services[1].style == "buzz" or o.services[1].style == "lowfade"), "starter only")
	return true
end

return Orders
