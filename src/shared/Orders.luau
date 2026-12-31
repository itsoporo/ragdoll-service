-- Order generation, haircut targets and scoring. Pure; runs on server (authority) and client (tickets).
local Config = require(script.Parent.Config)
local BrowCut = require(script.Parent.BrowCut)
local State = require(script.Parent.CustomerState)
local Patience = require(script.Parent.Patience)

local Orders = {}

Orders.STYLES = {
	trim = "Simple Trim", -- what a new salon with only the safety scissors sells
	buzz = "Buzz Cut",
	lowfade = "Low Fade",
	taper = "Taper",
	highfade = "High Fade",
	mohawk = "Mohawk",
	burstfade = "Burst Fade",
	curtains = "Curtains",
}
-- Ticket order of steps.
Orders.KINDS = { "haircut", "brows", "wash", "pores", "pimples", "mask", "moisturize", "teeth", "makeup", "massage" }
Orders.KIND_LABEL = {
	wash = "Face Wash", pores = "Pore Cleaning", pimples = "Pimple Pop", mask = "Face Mask",
	moisturize = "Moisturizer", teeth = "Teeth Clean", massage = "Head Massage",
	brows = "Brow Slits",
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

-- Tuned so pay tracks time spent (design/reviews/repeatable-r0.md; harder styles no longer lower $/min).
local PRICE = { haircut = 18, wash = 8, pores = 10, pimples = 10, mask = 11, moisturize = 6, teeth = 11, makeup = 6, massage = 7, brows = 9 }
local SWEEP_PAY = 2 -- on top of a haircut, once the salon has a brush and sweeps up after itself
local STYLE_EXTRA = { trim = 0, buzz = 0, lowfade = 6, taper = 6, highfade = 12, mohawk = 18, burstfade = 24, curtains = 20 }
-- Seconds of patience per service: a haircut takes about 3x a skin step.
local PATIENCE_BASE = 60 -- a plain cut is green for 69 s: a newcomer with the first scissors ends in the yellow, not in the red
local PATIENCE = { haircut = 55, makeup = 12 } -- every other kind 22
Orders.STARS = { 88, 72, 55, 35 } -- total needed for 5, 4, 3, 2 stars
Orders.TIP_STARS = 4 -- a tip is for really good work only: below this there is none, whatever else would have added to it
-- The first days: about one customer in four has no haircut, only one quick service (to: the last such day). By the close of day `by`
-- the first face service bought has been asked for on its own.
Orders.QUICK = { from = 2, by = 3, to = 5, cut = 0.75 }
-- What Orders.generate takes as `cut`: the share of customers with a haircut on one of those days, else nil. sure = this one has one (the VIP).
function Orders.cutShare(day: number, sure: boolean?): number?
	return if day < Orders.QUICK.from or day > Orders.QUICK.to then nil elseif sure then 1 else Orders.QUICK.cut
end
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
	vip = { "Good evening.", "I have a gala in forty minutes.", "My agent booked me here, so impress me." },
}
local CUT_LINES = {
	trim = { "Just a trim. My hair is touching my opinions.", "A simple trim, please. Short, tidy, no surprises.", "Trim it all round. My hat stopped fitting." },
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
	pores = { "Get those nose dots out. They've been there since summer camp.", "My nose has polka dots. Make them go away." },
	pimples = { "Pop my pimples. Gently! They have names.", "I've got some bumps that need bopping." },
	mask = { "A face mask would be divine.", "Slap on a mask. Not literally slap, please." },
	moisturize = { "Moisturize me, I'm crunchy.", "Some cream after? My face is a desert." },
	teeth = { "My teeth could use a scrub. I had spinach. For a week.", "Brush my teeth? My dentist is on vacation." },
	brows = { "Slit my eyebrow, just like in the picture.", "Eyebrow slits! Exactly as drawn. I practised looking dangerous.", "Put some speed lines in my eyebrows, like the drawing." },
	massage = { "Ooh, and a little head massage?", "Finish with a head rub, I've earned it." },
}
local CLOSE = { "", "", " Thanks!", " You're a legend.", " Please and thank you!" }

Orders.LINES = {
	thirsty = { "Could I get a water? My throat is a desert.", "Is there... water? I'm parched like a raisin.", "Water, please! I talked too much on the way here." },
	quenched = { "Ahh! Liquid happiness.", "Glug glug glug. Perfect.", "Hydrated and ready!" },
	impatient = { "Uh... any day now?", "My hair is growing back while I wait.", "Is this a haircut or a hostage situation?" },
	sleepy = { "zzz... huh? Still here?", "*snore* ...", "Mmm... five more minutes..." },
	hurry = { "There goes your tip. I'll sit here till it's done, though.", "My parking meter just expired. So did your tip.", "I've grown a beard waiting. No tip, but do finish.", "I'll pay for the cut. Not for the wait." }, -- the timer is in the red
	late = { "Worth the wait. Not worth a tip, though.", "Lovely work. Next year, maybe a bit faster?", "I love it! I also missed my bus." }, -- good work, rung in the red
	slap = { "OW! Hey!", "Did you just SLAP me?!", "Rude!", "I felt that in my soul." },
	brow = { "Was that my EYEBROW?!", "I needed that eyebrow!", "Why is my forehead cold?", "How will I look surprised now?!" }, -- shaved, not ordered
	[5] = { "WOW! I look like a movie poster!", "Best day of my life. Take my money!", "I'm going to frame this haircut." },
	[4] = { "Looking sharp! Nice work.", "Ooh, I like it a lot.", "My friends are going to be so jealous." },
	[3] = { "Not bad. Not bad at all.", "It's... a haircut! Thanks.", "Solid. I'll be back. Probably." },
	[2] = { "Hmm. My mom will say it's nice.", "I'll wear a hat for a bit.", "Interesting choice. Interesting." },
	[1] = { "WHAT DID YOU DO TO MY HEAD?!", "I'm telling everyone. EVERYONE.", "My dog is going to bark at me." },
}

local function pick(rng: Random, list)
	return list[rng:NextInteger(1, #list)]
end

local ABOUT_HAIR = { "hair", "the cut", "my head", "a hat" }
-- noCut: nothing about a haircut, they did not have one.
function Orders.line(rng: Random, key, noCut: boolean?): string
	local list = {}
	for _, text in Orders.LINES[key] do
		local hair = false
		for _, word in if noCut then ABOUT_HAIR else {} do
			hair = hair or string.find(string.lower(text), word, 1, true) ~= nil
		end
		if not hair then
			table.insert(list, text)
		end
	end
	return pick(rng, list)
end
local function noCut(services): boolean -- (of an order, or the steps of a result)
	for _, s in services do
		if s.kind == "haircut" then
			return false
		end
	end
	return true
end

-- What they say when their timer enters a zone (nil: nothing), and about the finished work.
function Orders.zoneLine(rng: Random, order, zone: string): string?
	return if zone == "green" then nil else Orders.line(rng, if zone == "red" then "hurry" elseif order.personality == "sleepy" then "sleepy" else "impatient", noCut(order.services))
end
function Orders.verdict(rng: Random, result): string
	return Orders.line(rng, if result.stars >= Orders.TIP_STARS and result.tipShare == 0 then "late" else result.stars, noCut(result.steps))
end

local SKIN = { Color3.fromRGB(255, 220, 185), Color3.fromRGB(240, 195, 150), Color3.fromRGB(210, 160, 115),
	Color3.fromRGB(170, 115, 75), Color3.fromRGB(120, 80, 50), Color3.fromRGB(85, 55, 35),
	Color3.fromRGB(250, 228, 212), Color3.fromRGB(232, 178, 138), Color3.fromRGB(198, 134, 88), Color3.fromRGB(150, 96, 58),
	Color3.fromRGB(102, 64, 40), Color3.fromRGB(66, 42, 28), Color3.fromRGB(224, 170, 150) }
local HAIR = { Color3.fromRGB(35, 25, 20), Color3.fromRGB(90, 55, 30), Color3.fromRGB(200, 150, 70), Color3.fromRGB(240, 220, 150),
	Color3.fromRGB(180, 60, 30), Color3.fromRGB(150, 150, 155), Color3.fromRGB(90, 140, 255), Color3.fromRGB(255, 100, 190) }
Orders.SKIN, Orders.HAIR = SKIN, HAIR -- (client/Montage casts its crowd from them)
local EYES = { Color3.fromRGB(70, 45, 25), Color3.fromRGB(60, 120, 200), Color3.fromRGB(60, 150, 80), Color3.fromRGB(40, 40, 40) }
local SHIRT = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 210, 60), Color3.fromRGB(150, 110, 255),
	Color3.fromRGB(90, 220, 140), Color3.fromRGB(255, 150, 60), Color3.fromRGB(245, 245, 245) }

-- Rare visitors, known by their skin: green sneezes like a cannon (client/Reactions), blue wants the lot and tips to match.
Orders.RARE = {
	green = { chance = 0.04, skin = Color3.fromRGB(180, 230, 140), line = "Ah... ahh... careful, I sneeze HARD!", notice = "RARE green customer: monster sneezes! Time the nose tap." },
	blue = { chance = 0.04, skin = Color3.fromRGB(110, 170, 255), line = "I want the works today, and I tip HUGE!", notice = "RARE blue customer: a huge order and a triple tip!" },
}
local BLUE_EXTRAS, BLUE_TIP = 5, 3
function Orders.rare(order): string?
	if order.grudge then -- they keep their skin on an ordinary order
		return nil
	end
	local skin = order.look and order.look.skin
	for kind, r in Orders.RARE do
		if skin == r.skin then
			return kind
		end
	end
	return nil
end

-- First customer of a new profile (design/reviews/intuitive-r0.md): a scripted trim, no thirst.
local function tutorialOrder()
	return {
		name = "Tilly Tutorial",
		line = "Hi! Just a simple trim, please!",
		personality = "chatty",
		minLen = Orders.hairTarget("trim", Vector3.zero, Vector3.yAxis), -- State.apply never cuts below it
		tutorial = true, -- server freezes patience until the first cut; the first slap is free
		look = {
			skin = Color3.fromRGB(240, 195, 150), hair = Color3.fromRGB(90, 55, 30), eyes = Color3.fromRGB(60, 120, 200),
			shirt = Color3.fromRGB(255, 210, 60), scale = Vector3.new(1, 1, 1),
		},
		services = { { kind = "haircut", style = "trim", label = Orders.STYLES.trim } },
		price = PRICE.haircut + STYLE_EXTRA.trim,
		patience = 85,
		canThirst = false,
		noSweep = true,
	}
end

-- The clipper guard (index into Config.GUARDS) that leaves hair closest to this length.
function Orders.nearestGuard(want: number): number
	local best, bd = 1, math.huge
	for i, g in Config.GUARDS do
		if math.abs(g - want) < bd - 1e-6 then
			best, bd = i, math.abs(g - want)
		end
	end
	return best
end

-- What a salon at this franchise level owns from day one.
function Orders.newSalon(level: number?): { [string]: boolean }
	local hood = Config.hoodFor(level)
	return if hood then { starter = true, [hood.kit] = true } else { starter = true }
end

local function hoodPatience(level: number?): number
	local hood = Config.hoodFor(level)
	return hood and hood.patience or 1
end

-- level: the room's franchise level (Config.hoodFor); kept as order.hood, so a customer keeps the rule they came in with.
-- off: services nobody may ask for ({[kind] = true}, Config.SWITCHES). cut: Orders.cutShare; whoever has none then wants one quick thing.
-- want: a service everybody asks for today (SalonEvents.wanted), but for those quick ones.
function Orders.generate(rng: Random, unlocked: { [string]: boolean }, first: boolean?, level: number?, off: { [string]: boolean }?, cut: number?, want: string?)
	if first then
		return tutorialOrder()
	end
	local styles, kinds, thirst = {}, {}, false
	for _, u in Config.UNLOCKS do
		if unlocked[u.id] or u.price == 0 then
			for _, s in u.services do
				if Orders.STYLES[s] then
					table.insert(styles, s)
				elseif s == "thirst" then
					thirst = true
				elseif not (off and off[s]) then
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

	local hood = Config.hoodFor(level)
	local personality = if hood and rng:NextNumber() < 0.5 then hood.who else pick(rng, PERSONALITIES)
	local roll, green, blue = rng:NextNumber(), Orders.RARE.green.chance, Orders.RARE.blue.chance
	local rare = if roll < green then "green" elseif roll < green + blue and #extras >= 2 then "blue" else nil
	local chosen = {}
	local wantCut = rare == "blue" or #extras == 0 or rng:NextNumber() < (cut or 0.85)
	local quick = cut ~= nil and not wantCut
	local style = if wantCut then pick(rng, styles) else nil
	-- Newest unlocks show up more often so fresh services get used.
	if wantCut and #styles > 1 and rng:NextNumber() < 0.35 then
		style = styles[#styles]
	end
	local nExtra = if #extras == 0 then 0 elseif rare == "blue" then math.min(BLUE_EXTRAS, #extras) else rng:NextInteger(if wantCut then 0 else 1, math.min(if quick then 1 else 3, #extras))
	local pool = table.clone(extras)
	-- unlocked, not just the kit: in co-op the franchise owner may have left with it
	if hood and unlocked[hood.kit] and rng:NextNumber() < 0.5 then
		if Orders.STYLES[hood.kit] then
			style = hood.kit
		else
			chosen[hood.kit] = true
			table.remove(pool, table.find(pool, hood.kit))
			nExtra = math.max(0, nExtra - 1)
		end
	end
	local wanted = if want and not quick then table.find(pool, want) else nil
	if wanted then
		chosen[table.remove(pool, wanted) :: string] = true
		nExtra = math.max(0, nExtra - 1)
	end
	for _ = 1, nExtra do
		local k = table.remove(pool, rng:NextInteger(1, #pool))
		chosen[k] = true
	end

	local services, parts, price = {}, {}, 0
	if rare or not quick then -- (a quick one says at once what it is: the speech bubble has no room for more)
		table.insert(parts, if rare then Orders.RARE[rare].line else pick(rng, OPEN[personality]))
	end
	if style then
		table.insert(services, { kind = "haircut", style = style, label = Orders.STYLES[style] })
		price += PRICE.haircut + STYLE_EXTRA[style]
		table.insert(parts, pick(rng, CUT_LINES[style]))
		price += if unlocked.brush then SWEEP_PAY else 0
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
				table.insert(services, if k == "brows" then BrowCut.order(rng) else { kind = k, label = Orders.KIND_LABEL[k] })
				price += PRICE[k]
				table.insert(parts, pick(rng, EXTRA_LINES[k]))
			end
		end
	end
	if personality == "vip" then
		price = math.floor(price * 1.3)
	end
	price = math.floor(price * Config.SHOP_TIERS[Config.tierFor(unlocked)].pay + 0.5) -- nicer shop, richer customers
	local patience = PATIENCE_BASE
	for _, s in services do
		patience += PATIENCE[s.kind] or 22
	end

	return {
		name = pick(rng, FIRST) .. " " .. pick(rng, LAST),
		line = if rare == "blue" then parts[1] else table.concat(parts, " ") .. pick(rng, CLOSE), -- the ticket lists a blue order
		personality = personality,
		look = {
			skin = if rare then Orders.RARE[rare].skin else pick(rng, SKIN),
			hair = pick(rng, HAIR),
			eyes = pick(rng, EYES),
			shirt = pick(rng, SHIRT),
			scale = Vector3.new(rng:NextNumber(0.9, 1.12), rng:NextNumber(0.94, 1.08), rng:NextNumber(0.92, 1.08)),
		},
		services = services,
		price = price,
		hood = if hood then level else nil,
		patience = patience * hoodPatience(level), -- seconds; the timer is Patience.CLOCK times this
		canThirst = thirst, -- server may set order.thirsty during the visit
		noSweep = not unlocked.brush or nil, -- hair on the clothes is nobody's job before there is a brush
	}
end

-- Who may ring the bell. `work` = [stylist] = amount done, `here` = [stylist] = true while in the salon.
-- Alone: always. In co-op: only with half of an equal share of the work that the stylists still here put into this customer (two: a
-- quarter of it; four on one customer: an eighth).
-- overdue = their timer is empty (Tilly: she has sat there too long). They never walk out, so then anybody may.
function Orders.mayFinish(work, who, here, overdue: boolean?): boolean
	local total, people, others = 0, 0, false
	for p in here do
		total += work[p] or 0
		people += 1
		others = others or p ~= who
	end
	local mine = work[who] or 0
	return overdue == true or not others or (mine > 0 and mine >= total * 0.5 / people)
end

-- Tilly Tutorial comes until a player has served someone or skipped her (profile.noTutorial, saved).
function Orders.wantsTutorial(profile): boolean
	return (profile.served or 0) == 0 and not profile.noTutorial
end

-- Purchases whose first visit has not been served yet (profile.fresh), cleaned on load: known, owned, once each, in order.
function Orders.cleanFresh(list, unlocked)
	local out = {}
	for _, id in if type(list) == "table" then list else {} do
		if type(id) == "string" and Config.UNLOCK_BY_ID[id] and unlocked[id] and not table.find(out, id) then
			table.insert(out, id)
		end
	end
	return out
end

-- The purchase the next customer asks for: the first in line that is not about a switched-off service (those wait).
-- alone: the first that can be a visit of its own, a service without a haircut.
function Orders.nextFresh(list, off, alone: boolean?): string?
	for _, id in list or {} do
		local u = Config.UNLOCK_BY_ID[id]
		if not Config.hides(u, off) and (not alone or PRICE[u.services[1]] ~= nil) then
			return id
		end
	end
	return nil
end

-- The visit after a purchase: a short order built around what was just bought (order.guide starts the HUD's how-to).
-- day: up to Orders.QUICK.by a new service comes without a haircut.
function Orders.withFresh(order, rng: Random, unlocked, unlockId: string, day: number?)
	local u = Config.UNLOCK_BY_ID[unlockId]
	local kind = u and (u.services[1] or u.job) -- job: a new tool for a service they already sell
	if not kind then
		return
	end
	local style = if Orders.STYLES[kind] then kind else nil
	local alone = day ~= nil and day <= Orders.QUICK.by and PRICE[u.services[1]] ~= nil
	for _, s in if alone then {} else order.services do
		style = style or (if s.kind == "haircut" then s.style else nil)
	end
	if not PRICE[kind] or kind == "haircut" then -- the cooler sells no service: without a cut there would be nothing to do or pay for but the water
		style = style or "trim"
	end
	local services, parts, price, patience = {}, if alone then {} else { pick(rng, OPEN[order.personality]) }, 0, PATIENCE_BASE
	if style then
		table.insert(services, { kind = "haircut", style = style, label = Orders.STYLES[style] })
		table.insert(parts, pick(rng, CUT_LINES[style]))
		price += PRICE.haircut + STYLE_EXTRA[style] + (if unlocked.brush then SWEEP_PAY else 0)
		patience += PATIENCE.haircut
	end
	if kind == "makeup" then
		local ci = pick(rng, MAKEUP_COLORS.lips)
		table.insert(services, { kind = "makeup", style = "lips", color = ci, label = MAKEUP_LABEL.lips .. ": " .. Orders.MAKEUP[ci].name })
		table.insert(parts, Orders.MAKEUP[ci].name .. " lipstick, please!")
	elseif PRICE[kind] and kind ~= "haircut" then
		table.insert(services, if kind == "brows" then BrowCut.order(rng, true) else { kind = kind, label = Orders.KIND_LABEL[kind] })
		table.insert(parts, pick(rng, EXTRA_LINES[kind]))
	end
	if PRICE[kind] and kind ~= "haircut" then
		price += PRICE[kind]
		patience += (PATIENCE[kind] or 22) * 2 -- learning time
	end
	order.services, order.line = services, table.concat(parts, " ")
	order.price = math.floor(price * Config.SHOP_TIERS[Config.tierFor(unlocked)].pay + 0.5)
	order.patience, order.guide = patience * hoodPatience(order.hood), if u.job then unlockId else kind
end

-- Takes services off the order of somebody who is already here (gone = {[kind] = true}). The price keeps the share of what is left; if
-- that is nothing, they have a trim instead.
function Orders.drop(order, gone: { [string]: boolean })
	local function priceOf(s): number
		return if s.kind == "haircut" then PRICE.haircut + STYLE_EXTRA[s.style] + (if order.noSweep then 0 else SWEEP_PAY) else PRICE[s.kind]
	end
	local kept, names, before, after = {}, {}, 0, 0
	for _, s in order.services do
		before += priceOf(s)
		if not gone[s.kind] then
			table.insert(kept, s)
		end
	end
	if #kept == 0 then
		kept = { { kind = "haircut", style = "trim", label = Orders.STYLES.trim } }
		order.patience += PATIENCE.haircut
	end
	for _, s in kept do
		after += priceOf(s)
		table.insert(names, s.label)
	end
	order.services, order.price = kept, math.floor(order.price * after / before + 0.5)
	order.line = "Change of plan! Just this, please: " .. table.concat(names, ", ") .. "."
	if order.guide and Config.hides(Config.UNLOCK_BY_ID[order.guide], gone) then
		order.guide = nil
	end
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
	if style == "trim" then
		return 0.4
	elseif style == "buzz" then
		return 0.2
	elseif style == "lowfade" then
		return fade(lat, -0.35, 0.0, 0.05, 0.6)
	elseif style == "taper" then -- the top stays as it came: only the neck and round the ears are cut
		return if lat < -0.1 then fade(lat, -0.4, -0.1, 0.2, 0.4) else 1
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

-- Hair against its goal: 1 = still too long, 0 = right, -1 = too short. The ticket's red dots and the glow on the head agree,
-- and the score with them: right hair earns everything, hair SPOILT or more off earns nothing. high = the goal is a range (hairPlan).
local RIGHT, SPOILT = 0.12, 0.25
function Orders.lengthOff(len: number, goal: number, high: number?): number
	return if len - (high or goal) > RIGHT then 1 elseif len - goal < -RIGHT then -1 else 0
end

-- The length at a point, and the shortest and longest asked for right beside it (BLEND radians of turn, about a scalp cell). Anything between
-- those is right there: a mohawk goes from its shortest level to its longest in half the width of the scissors, and nobody hits 0.31 in that.
local BLEND = 0.08
function Orders.hairRange(style: string, normal: Vector3): (number, number, number)
	local at = Orders.hairTarget(style, Vector3.zero, normal)
	local low, high = at, at
	local a = normal:Cross(if math.abs(normal.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
	local b = normal:Cross(a)
	for k = 0, 7 do
		local t = k * math.pi / 4
		local near = Orders.hairTarget(style, Vector3.zero, (normal + (a * math.cos(t) + b * math.sin(t)) * BLEND).Unit)
		low = math.min(low, near)
		high = if near < 1 then math.max(high, near) else high -- (1: left as it came, which is no level to cut to)
	end
	return at, low, high
end

local plans = setmetatable({}, { __mode = "k" })
-- hairRange of every scalp cell: { at, low, high }, each [cell] = length. The ticket, the glow, the scissors and the grade all go by it.
function Orders.hairPlan(head, scalp: { number }, style: string)
	local of = plans[head] or {}
	plans[head] = of
	if not of[style] then
		local plan = { at = {}, low = {}, high = {} }
		for c, v in scalp do
			plan.at[c], plan.low[c], plan.high[c] = Orders.hairRange(style, head.normals[v])
		end
		of[style] = plan
	end
	return of[style]
end

-- Each haircut in clipper steps, counting up from the shortest guard: the guards and where they go. A short one run over hair that still
-- waits for its own guard spares it (Orders.asksGuard, client/Tools levelBite).
Orders.GUARD_STEPS = {
	trim = { { guards = { 3 }, place = "all over" } },
	buzz = { { guards = { 2 }, place = "all over" } },
	lowfade = { { guards = { 1 }, place = "at the neck" }, { guards = { 2, 3 }, place = "the middle" }, { guards = { 4 }, place = "on top" } },
	taper = { { guards = { 2, 3 }, place = "at the neck" } },
	highfade = { { guards = { 1 }, place = "the sides" }, { guards = { 2, 3 }, place = "the middle" }, { guards = { 4 }, place = "on top" } },
	mohawk = { { guards = { 1 }, place = "the sides" }, { guards = { 2, 3 }, place = "the middle" }, { guards = { 4 }, place = "the strip" } },
	burstfade = { { guards = { 1 }, place = "by the ears" }, { guards = { 2, 3 }, place = "the middle" }, { guards = { 4 }, place = "most of it" } },
	curtains = { { guards = { 2 }, place = "at the neck" }, { guards = { 3 }, place = "the middle" }, { guards = { 4 }, place = "on top" } },
}
-- Does the haircut on this order have a patch for this guard?
function Orders.asksGuard(order, guard: number): boolean
	for _, s in order.services do
		for _, step in if s.kind == "haircut" then Orders.GUARD_STEPS[s.style] or {} else {} do
			if table.find(step.guards, guard) then
				return true
			end
		end
	end
	return false
end
local STRAY = 0.2 -- this share of a patch may still be too long (as Orders.DONE): nobody hunts for the last hairs
local STRAY_OF = { mohawk = 0.35 } -- its narrow strip and steep edge are the hardest to get clean

-- The haircut per clipper guard, in cells: cells = its patch (0: this cut has no use for it), good = what the score gives for them,
-- short = what it takes off for hair cut too short, long = those still too long. done = the ticket's tick, spoilt = too much is too short.
-- The score is the sum of good over the sum of cells, so the bars under the guards and the grade are one number.
function Orders.guardProgress(state, style: string)
	local out = {}
	for g in Config.GUARDS do
		out[g] = { cells = 0, good = 0, short = 0, long = 0, done = false, spoilt = false }
	end
	local hair0, plan = state.hair0, Orders.hairPlan(state.head, state.scalp, style)
	for c, target in plan.at do
		local h0, low, high = if hair0 then hair0[c] else 1, plan.low[c], plan.high[c]
		-- bald-patch cells (Shared.Looks) can't be cut; hair the cut leaves alone (target 1) counts only once somebody cut it
		-- (0.6: what a taper asked of the top before; a visit saved half way through that one is not spoilt)
		if h0 > 0 and (target < 1 or state.hair[c] < math.min(h0, 0.6, low) - RIGHT) then
			local p, len = out[Orders.nearestGuard(target)], state.hair[c]
			local off = len - math.clamp(len, low, high)
			local good = 1 - math.clamp((math.abs(off) - RIGHT) / (SPOILT - RIGHT), 0, 1)
			p.cells += 1
			p.good += good
			p.short += if off < 0 then 1 - good else 0
			p.long += if Orders.lengthOff(len, low, high) == 1 then 1 else 0
		end
	end
	local stray = STRAY_OF[style] or STRAY
	for _, p in out do
		p.done = p.cells > 0 and p.long <= stray * p.cells
		p.spoilt = p.short > stray * p.cells
		if p.done then -- what a style forgives beyond the usual share costs no grade either, so a finished cut scores Orders.DONE in all of them
			p.good = math.min(p.cells - p.short, p.good + math.min(p.long, (stray - STRAY) * p.cells))
		end
	end
	return out
end

-- How far a haircut is: its GUARD_STEPS, each {guards, place, guard = the one to use now, score = 0..100, done}.
function Orders.guardSteps(state, style: string, progress: any?)
	progress = progress or Orders.guardProgress(state, style)
	local out, stray = {}, STRAY_OF[style] or STRAY
	for i, step in Orders.GUARD_STEPS[style] or {} do
		local n, left, use = 0, 0, nil
		for _, g in step.guards do
			local p = progress[g]
			n += p.cells
			left += p.long
			if not use and p.long > stray * p.cells then
				use = g
			end
		end
		local share = if n > 0 then left / n else 0
		out[i] = { guards = step.guards, place = step.place, guard = use or step.guards[1], score = 100 * (1 - share), done = share <= stray }
	end
	return out
end

-- The level the ticket asks for now: its first step that is not done (nobody in the chair yet: its first).
function Orders.guardFor(state, style: string): number
	for _, step in if state then Orders.guardSteps(state, style) else {} do
		if not step.done then
			return step.guard
		end
	end
	return Orders.GUARD_STEPS[style][1].guards[1]
end

-- Nothing left to do. A haircut goes by its guards, not its score: the top of a fade alone scores over 80, and hair cut too short
-- is a low score no tool brings back.
local function finished(state, s, score: number): boolean
	if s.kind == "makeup" then
		return next(Orders.makeupLeft(state, s.style, s.color)) == nil
	elseif s.kind ~= "haircut" then
		return score >= Orders.DONE and not (s.kind == "pores" and state.strip)
	end
	for _, step in Orders.guardSteps(state, s.style) do
		if not step.done then
			return false
		end
	end
	return true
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

local SWEEP, WATER = { kind = "sweep", label = "Sweep Up" }, { kind = "thirst", label = "Water" }
local SWEEP_WEIGHT = 0.25 -- of a service: loose hair costs a star on a plain haircut, not the visit
-- Everything on the ticket, in order: the services, the hair to sweep off their clothes after a cut (once the salon has a brush), and water once they ask.
function Orders.jobs(order)
	local jobs = table.clone(order.services)
	for _, s in if order.noSweep then {} else order.services do
		if s.kind == "haircut" then
			table.insert(jobs, SWEEP)
			break
		end
	end
	if order.thirsty then
		table.insert(jobs, WATER)
	end
	return jobs
end

-- Bad at the same job twice in a row: its lesson comes again, once (client/HUD relesson). profile.poor = {[job] = bad scores in a row},
-- saved with the slot. Bad = what would be under 3 stars as a whole visit; anything better starts the count again.
Orders.RELEARN = { under = Orders.STARS[3], times = 2 }
function Orders.jobKey(s): string
	return if s.kind == "makeup" then s.style else s.kind
end
function Orders.learn(profile, steps)
	local poor = profile.poor or {}
	for _, s in steps do
		local key = Orders.jobKey(s)
		poor[key] = if s.score < Orders.RELEARN.under then math.min((poor[key] or 0) + 1, Orders.RELEARN.times) else nil
	end
	profile.poor = if next(poor) then poor else nil
end
function Orders.relearns(profile, key: string): boolean
	return profile.poor ~= nil and (profile.poor[key] or 0) >= Orders.RELEARN.times
end
function Orders.cleanPoor(saved)
	local out = {}
	for key, n in if type(saved) == "table" then saved else {} do
		if (table.find(Orders.KINDS, key) or key == "sweep" or key == "thirst" or MAKEUP_LABEL[key]) and type(n) == "number" and n >= 1 then
			out[key] = math.min(math.floor(n), Orders.RELEARN.times)
		end
	end
	return if next(out) then out else nil
end

-- What the salon could do but this customer did not ask for, by name, in ticket order: the ticket says so, or a player who just
-- bought the face wash washes everybody.
function Orders.notAsked(order, unlocked): { string }
	local asked, sold, list = {}, { haircut = true }, {}
	for _, s in order.services do
		asked[s.kind] = true
	end
	for _, u in Config.UNLOCKS do
		for _, s in if unlocked[u.id] then u.services else {} do
			sold[s] = true
		end
	end
	for _, k in Orders.KINDS do
		if sold[k] and not asked[k] then
			table.insert(list, if k == "haircut" then "Haircut" elseif k == "makeup" then "Makeup" else Orders.KIND_LABEL[k])
		end
	end
	return list
end

-- Is this tool any use on this order? Any rung of a ladder does its job, and damp hair cuts faster.
function Orders.uses(state, order, id: string): boolean
	for _, s in Orders.jobs(order) do
		if table.find((Orders.toolsFor(state, s)), id) or Orders.alsoDoes(id, s.kind) or (id == "spray" and s.kind == "haircut") then
			return true
		end
	end
	return false
end

-- How much of a zone is enough. Each cheek counts by itself: a few dabs do it, and a sixth of those cells lie where no brush gets.
local ENOUGH, CHEEK = 0.8, 0.6
local MESS = 0.2 -- the most that paint outside the zone costs: it cannot be wiped off, so it must never keep the job from being done
-- 0..1 of the zone, and the cells still to paint.
local function makeupCover(state, kind: string, color: number): (number, { [number]: boolean })
	local layer, need = state.makeup[kind], if kind == "blush" then CHEEK else ENOUGH
	local sides, left = { { n = 0, good = 0, left = {} }, { n = 0, good = 0, left = {} } }, {}
	for _, c in state.zones[kind] do
		local side = sides[if kind == "blush" and state.head.positions[state.face[c]].X >= 0 then 2 else 1]
		side.n += 1
		if layer[c] == color then
			side.good += 1
		else
			side.left[c] = true
		end
	end
	local sum, n = 0, 0
	for _, side in sides do
		if side.n > 0 then
			sum, n = sum + math.min(1, side.good / (side.n * need)), n + 1
			for c in if side.good < side.n * need then side.left else {} do
				left[c] = true
			end
		end
	end
	return if n > 0 then sum / n else 0, left
end
local function makeupScore(state, kind: string, color: number): number
	local zone, layer = state.zones[kind], state.makeup[kind]
	if #zone == 0 then
		return if next(layer) then 1 else 0
	end
	local inZone, spill = {}, 0
	for _, c in zone do
		inZone[c] = true
	end
	for c in layer do
		if not inZone[c] then
			spill += 1
		end
	end
	return makeupCover(state, kind, color) * (1 - math.min(MESS, 0.5 * spill / #zone))
end
-- The face cells still to paint, {[cell] = true}: empty once enough of the zone is covered, whatever landed beside it. The stripes on the
-- face are exactly these, and the ticket ticks the job off when there are none. Blush: a cheek with enough on it has none left.
function Orders.makeupLeft(state, kind: string, color: number): { [number]: boolean }
	local _, left = makeupCover(state, kind, color)
	return left
end

local function stepScore(state, order, s): number
	local head = state.head
	if s.kind == "haircut" then
		if #state.scalp == 0 then
			return 0
		end
		local sum, n = 0, 0
		for _, p in Orders.guardProgress(state, s.style) do
			sum += p.good
			n += p.cells
		end
		return if n > 0 then sum / n else 1
	elseif s.kind == "sweep" then
		-- 90% off counts as all of it, once half of the cut is done: nothing to brush off yet is no work done
		-- (a finished cut drops no more hair, however little it took: then only what lies there counts)
		local fell, loose = State.litter(state)
		local cut
		for _, o in order.services do
			cut = cut or (if o.kind == "haircut" then o else nil)
		end
		local due = -state.fell0
		for c, v in if finished(state, cut, 0) then {} else state.scalp do
			due += math.max(0, state.hair0[c] - Orders.hairTarget(cut.style, head.positions[v], head.normals[v]))
		end
		if fell <= 0.01 then
			return if due > 0.5 then 0 else 1
		end
		return math.min(1, (1 - loose / fell) / 0.9) * math.clamp(fell / math.max(0.5 * due, 0.01), 0, 1)
	elseif s.kind == "thirst" then
		return if state.watered then 1 else 0
	elseif s.kind == "wash" then
		return coverage(state.wash, #state.face) * (if state.rinsed then 1 else 0.5)
	elseif s.kind == "mask" then
		-- peel quality: set and in one piece = 1, torn or peeled wet = less
		local q = if state.peeled then (tonumber(state.peeled) or 1) else 0
		return coverage(state.mask, #state.face) * (0.6 + 0.4 * q)
	elseif s.kind == "moisturize" then
		return coverage(state.cream, #state.face)
	elseif s.kind == "pores" then
		-- half for the big blackheads, half for the field of small pores (90% of it counts as all: no hunting for the last one)
		if select(2, State.dotsLeft(state)) then
			return 1
		end
		local n = 0
		for _, b in state.blackheads do
			n += if b.out then 1 else 0
		end
		local big = if #state.blackheads > 0 then n / #state.blackheads else 1
		local field = if #state.pores > 0 then math.min(1, (1 - State.poresLeft(state) / (#state.pores * State.VAC.layers)) / 0.9) else 1
		return 0.5 * big + 0.5 * field
	elseif s.kind == "pimples" then
		if #state.pimples == 0 then
			return 1
		end
		local sum = 0
		for _, p in state.pimples do
			sum += if p.popped then 1 else 0 -- gone is done: it cannot be popped again, however hard it was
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
	elseif s.kind == "brows" then
		return BrowCut.score(state.brow, s.slits)
	elseif s.kind == "makeup" then
		return makeupScore(state, s.style, s.color)
	end
	return 0
end

-- The tools a job (Orders.jobs) takes, in order ("hands" = none), and which of them is up now. For the ticket.
-- haircut, sweep, pores and pimples take the best tool of their ladder that is owned here (Orders.kit).
local SERVICE_TOOLS = {
	wash = { "foam", "rinse" }, mask = { "maskbrush", "hands" },
	moisturize = { "cream" }, teeth = { "toothbrush" }, massage = { "hands" }, thirst = { "cup" },
	brows = { "trimmer" },
}
local BROW_FIX = { "browpencil", "trimmer" } -- a slip has to be drawn back in first
local TEETH_FOOD = { "hands", "toothbrush" } -- something is stuck in there: it has to be picked out first
Orders.kit = { starter = true } -- unlocks owned in this room (init.client keeps it up to date)
local LADDER_OF = { haircut = "cut", sweep = "sweep", pores = "skin", pimples = "skin" }
local MASK = { "maskbrush", "hands" }
local STRIP = { "strip", "hands" }
local MAKEUP_TOOL = { lips = { "lipstick" }, blush = { "blush" }, shadow = { "shadow" } }
function Orders.toolsFor(state, s): ({ string }, number)
	if s.kind == "makeup" then
		return MAKEUP_TOOL[s.style], 1
	elseif s.kind == "teeth" and state.food then
		return TEETH_FOOD, 1
	elseif s.kind == "brows" and BrowCut.slipped(state.brow, s.slits) then
		return BROW_FIX, 1
	elseif LADDER_OF[s.kind] then
		local tool = Config.bestOf(LADDER_OF[s.kind], Orders.kit)
		if s.kind == "pores" and (state.strip or tool == "cream" and Orders.kit.strips and State.mayStrip(state)) then
			return STRIP, if state.strip then 2 else 1 -- quicker than cream; the clay mask and what comes after it are quicker still
		end
		if tool == "maskbrush" then
			local n, under = State.plugsLeft(state)
			return MASK, if under > 0.9 * n then 2 else 1
		end
		return { tool }, 1
	end
	local at = 1
	if s.kind == "wash" and coverage(state.wash, #state.face) > 0.9 or s.kind == "mask" and not state.peeled and coverage(state.mask, #state.face) > 0.9 then
		at = 2
	end
	return SERVICE_TOOLS[s.kind], at
end

Orders.DONE = 80 -- a step this good is ticked off
function Orders.creamed(state): boolean
	return coverage(state.cream, #state.face) * 100 >= Orders.DONE
end
-- Every pair of scissors lets the player pick how short it cuts (the level, 1-5: Config.GUARDS).
Orders.LEVELLED = { safetyscissors = true, scissors = true, barberscissors = true, proscissors = true }
function Orders.guarded(tool: string?): boolean
	return tool ~= nil and Orders.LEVELLED[tool] == true
end
-- Will this tool do for that job too? Any rung of its ladder does, and so do bare hands on a pimple.
local function alsoDoes(tool: string?, kind: string): boolean
	local ladder = Config.LADDERS[LADDER_OF[kind]]
	return ladder ~= nil and table.find(ladder, tool) ~= nil or (kind == "pimples" and tool == "hands") or (kind == "pores" and tool == "strip")
end
Orders.alsoDoes = alsoDoes
-- The step of score().steps to do next, as (index, its tool): a thirsty customer (their clock runs faster), what the tool in
-- hand is for, a job half done, then ticket order. nil = all ticked off.
function Orders.nextStep(state, order, steps, held: string?): (number?, string?)
	local best, bestTool, bestRank = nil, nil, 0
	for i, s in Orders.jobs(order) do
		if not finished(state, s, steps[i].score) then
			local tools, at = Orders.toolsFor(state, s)
			local same = alsoDoes(held, s.kind)
			local rank = if s.kind == "thirst" then 5 elseif held and held ~= "hands" and (same or table.find(tools, held)) then 4 elseif at > 1 then 3 else 1
			if rank > bestRank then
				best, bestTool, bestRank = i, if same and at == 1 then held else tools[at], rank
			end
		end
	end
	return best, bestTool
end

-- For the bell's "are you sure?": a job still open, one never started first. Its name (nil = none) and whether it was started.
function Orders.unfinished(state, order): (string?, boolean)
	local steps, name = Orders.score(state, order, 0).steps, nil
	for i, s in Orders.jobs(order) do
		if not finished(state, s, steps[i].score) then
			local touched = steps[i].score > 0
			if s.kind == "haircut" then -- (hair that already suits the style scores without a single snip)
				touched = false
				for c, v in state.hair do
					touched = touched or v < (if state.hair0 then state.hair0[c] else 1) - 0.005
				end
			end
			if not touched then
				return s.label, false
			end
			name = name or s.label
		end
	end
	return name, true
end

-- What a customer says walking in: their first sentence, or two short ones. The ticket shows the rest in pictures.
function Orders.hello(line: string): string
	local out = ""
	for part in string.gmatch(line, "[^%.!%?]+[%.!%?]*") do
		if out ~= "" and #out + #part > 50 then
			break
		end
		out ..= part
	end
	return if out == "" then line else out
end

-- Tip factor of the neighbourhood's house rule.
local function hoodTip(hood, state, stars: number, gems: number, inTime: boolean): number
	return 1 + (hood.gem or 0) * gems + (hood.massage or 0) * state.massage + (if hood.rush and inTime then 1 else 0)
		+ (if hood.press then (if stars == 5 then 1 else -0.5) else 0)
end

-- What n slaps take off the score: the first (often accidental) one less, except on Tilly, whose free one the client keeps to itself.
-- Never more than SLAP_MAX: good work under a lot of slaps is still good work.
Orders.SLAP_MAX = 35
local function slapsCost(n: number, tutorial: boolean?): number
	return if n <= 0 then 0 else math.min((if tutorial then 10 else 6) + 10 * (n - 1), Orders.SLAP_MAX)
end
-- What the n-th of them adds to that (0 = the most is reached).
function Orders.slapCost(n: number, tutorial: boolean?): number
	return slapsCost(n, tutorial) - slapsCost(n - 1, tutorial)
end

-- waitSeconds = effective waiting (the server drains it faster while the customer is thirsty).
function Orders.score(state, order, waitSeconds: number)
	local steps, sum, weights, hasCut, hasBrows = {}, 0, 0, false, false
	for _, s in Orders.jobs(order) do
		local sc = math.floor(stepScore(state, order, s) * 100 + 0.5)
		local weight = if s.kind == "sweep" then SWEEP_WEIGHT else 1
		table.insert(steps, { label = s.label, score = sc, kind = s.kind, style = s.style })
		sum += sc * weight
		weights += weight
		hasCut = hasCut or s.kind == "haircut"
		hasBrows = hasBrows or s.kind == "brows"
	end
	local accuracy = if #steps > 0 then sum / weights else 0
	local P = order.patience or 100
	local left = if order.tutorial then 1 else Patience.left(waitSeconds, P) -- the tutorial is for learning: no clock...
	local waitScore, zone = Patience.score(left), Patience.zone(left)
	-- ...and slips (nicks, drops) are shown but not charged
	local hood = Config.hoodFor(order.hood)
	local penalty = if order.tutorial then 0 else math.min(state.penalty, 25) * (hood and hood.slips or 1) -- slips sting, they never erase good work

	-- Cutting hair nobody asked to have cut.
	local damage = 0
	if not hasCut and #state.scalp > 0 then
		local lost, had = 0, 0
		for c, h in state.hair do
			local h0 = if state.hair0 then state.hair0[c] else 1
			lost += math.max(0, h0 - h)
			had += h0
		end
		damage = if had > 0 then 40 * lost / had else 0
	end
	if not hasBrows and not order.tutorial then
		damage += BrowCut.harm(state.brow)
	end

	local slaps = state.slaps -- the client sends a session's first slap as a free bump (init.client send)
	local slapCost, earned = slapsCost(slaps, order.tutorial), 0.8 * accuracy + 0.2 * waitScore
	local total = earned - slapCost - penalty - damage
	local lost, room = {}, math.floor(earned + 0.5) -- the lines under the scores: what came off the total, and for what; together never more than there was
	for _, l in { { if slaps == 1 then "1 slap" else slaps .. " slaps", slapCost }, { "Slips", penalty }, { "Not ordered", damage } } do
		local points = math.min(math.floor(l[2] + 0.5), room)
		room -= points
		if points > 0 then
			table.insert(lost, { label = l[1], points = points })
		end
	end
	total = math.clamp(math.floor(total + 0.5), 0, 100)
	local S = Orders.STARS
	local stars = if total >= S[1] then 5 elseif total >= S[2] then 4 elseif total >= S[3] then 3 elseif total >= S[4] then 2 else 1
	-- Extras that only move the tip: a hot towel, and tooth gems (VIPs love bling; most people stop at two).
	local gems = 0
	for _ in state.gems or {} do
		gems += 1
	end
	local bling = if order.personality == "vip" or (hood and hood.gem) then 0.06 * gems else 0.04 * math.min(gems, 2) - 0.06 * math.max(0, gems - 2)
	local mood = math.clamp((MOOD[order.personality] or 1) - 0.15 * slaps - 0.2 * state.redness + 0.2 * state.massage
		+ (if state.steamed then 0.1 else 0) + bling, 0.5, 1.5)
	local rule = if hood then hoodTip(hood, state, stars, gems, zone == "green") else 1
	local tipShare = if stars >= Orders.TIP_STARS then Patience.TIP[zone] else 0
	local tip = math.floor((math.floor(order.price * (total / 100) ^ 2 * mood * rule) + 2) * tipShare)
	if Orders.rare(order) == "blue" then
		tip *= BLUE_TIP
	end
	return {
		steps = steps,
		accuracy = math.floor(accuracy + 0.5),
		wait = math.floor(waitScore + 0.5),
		total = total,
		lost = lost,
		stars = stars,
		tip = tip,
		tipShare = tipShare, -- 0 = no tip at all: poor work, or the timer was in the red
		patience = left,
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
	local head = Orders.stubHead()
	local function run(services, setup, wait)
		local order = { services = services, price = 30, personality = "chill", patience = 100 }
		local state = State.new(head, order, 42)
		if setup then
			setup(state, order)
		end
		return Orders.score(state, order, wait or 20), state
	end
	local function sweepAll(state)
		local spots = {}
		for s in state.swept do
			spots[s] = s
		end
		return State.apply(state, { t = "sweep", spots = spots, upto = State.fallen(state) })
	end
	local function perfectCut(style, messy: boolean?)
		return function(state)
			for c, v in state.scalp do
				state.hair[c] = math.min(state.hair0[c], Orders.hairTarget(style, head.positions[v], head.normals[v]))
			end
			if not messy then
				sweepAll(state)
			end
		end
	end
	local cut = { { kind = "haircut", style = "lowfade", label = "Low Fade" } }
	do -- rare customers: seldom, told apart by skin, and the blue one asks for more and tips more
		local all = { starter = true }
		for _, u in Config.UNLOCKS do
			all[u.id] = true
		end
		local green, blue, mostBlue, mostPlain = 0, 0, 0, 0
		for seed = 1, 600 do
			local o = Orders.generate(Random.new(seed), all, false)
			local kind = Orders.rare(o)
			if kind == "green" then
				green += 1
			elseif kind == "blue" then
				blue += 1
				mostBlue = math.max(mostBlue, #o.services)
			else
				mostPlain = math.max(mostPlain, #o.services)
			end
		end
		assert(green > 0 and blue > 0 and green + blue < 100, "rare means rare")
		assert(mostBlue > mostPlain, "a blue customer asks for more")
		local function tipOf(skin)
			local order = { services = cut, price = 30, personality = "chill", patience = 100, look = { skin = skin } }
			local state = State.new(head, order, 42)
			for c, v in state.scalp do
				state.hair[c] = math.min(state.hair0[c], Orders.hairTarget("lowfade", head.positions[v], head.normals[v]))
			end
			return Orders.score(state, order, 20).tip
		end
		local plain = tipOf(SKIN[1])
		assert(plain > 0 and tipOf(Orders.RARE.blue.skin) == plain * BLUE_TIP and tipOf(Orders.RARE.green.skin) == plain, "blue tips triple")
	end

	local perfect = run(cut, perfectCut("lowfade"))
	assert(perfect.total >= 95 and perfect.stars == 5, "perfect cut should score high, got " .. perfect.total)
	local untouched = run(cut)
	assert(untouched.total <= 25 and untouched.stars == 1, "untouched should score low, got " .. untouched.total)
	assert(untouched.cash <= 1 and perfect.cash >= 50, "pay should follow quality")
	-- Hair on the clothes: part of the job once something is cut, the same for everybody however ops cross.
	local messy, messyState = run(cut, perfectCut("lowfade", true))
	assert(messy.steps[2].kind == "sweep" and messy.steps[2].score == 0 and messy.stars == 4 and messy.total < perfect.total - 8, "hair left on the clothes costs a star, got " .. messy.total)
	assert(perfect.steps[2].score == 100 and untouched.steps[2].score == 0, "sweeping counts after cutting")
	assert(#run({ { kind = "wash", label = "Face Wash" } }).steps == 1, "no cut, nothing to sweep")
	do -- a wash that is for sale is not a wash that was asked for
		local own, order = { starter = true, wash = true, pimples = true }, { services = cut }
		assert(table.concat(Orders.notAsked(order, own), ", ") == "Face Wash, Pimple Pop", "the rest of the menu")
		assert(#Orders.notAsked(order, { starter = true }) == 0, "nothing else for sale")
		assert(table.concat(Orders.notAsked({ services = { { kind = "wash" } } }, own), ", ") == "Haircut, Pimple Pop", "a wash without a cut")
		local _, state = run(cut)
		assert(not Orders.uses(state, order, "foam") and Orders.uses(state, order, "scissors") and Orders.uses(state, order, "spray"), "foam is no use on a haircut")
	end
	for seed = 1, 20 do -- sweeping up is on the ticket from the brush on, and paid
		local without = Orders.generate(Random.new(seed), { starter = true }, false)
		local with = Orders.generate(Random.new(seed), { starter = true, brush = true }, false)
		assert(#Orders.jobs(without) == #without.services and #Orders.jobs(with) == #with.services + 1 and with.price > without.price, "nobody sweeps before there is a brush")
	end
	do
		local spot, amounts = 1, State.fallen(messyState)
		for s, amount in amounts do
			spot = if amount > amounts[spot] then s else spot
		end
		local a, b = State.new(head, { services = cut }, 42), State.new(head, { services = cut }, 42)
		local cells = {}
		for c, s in a.spotOf do
			if s == spot then
				table.insert(cells, c)
			end
		end
		local first, second = { t = "cut", cells = { cells[1] }, len = 0 }, { t = "cut", cells = cells, len = 0 }
		State.apply(a, first)
		State.apply(b, first)
		local sweep = { t = "sweep", spots = { spot }, upto = { State.fallen(a)[spot] } }
		assert(State.workIn(a, sweep) == 1 and State.apply(a, sweep) and not State.apply(a, sweep), "swept once")
		State.apply(a, second)
		State.apply(b, second) -- a partner's cut got here before the sweep
		State.apply(b, sweep)
		assert(select(2, State.litter(a)) > 0 and select(2, State.litter(a)) == select(2, State.litter(b)), "a sweep only takes what its sender saw")
		local joined = State.restore(head, State.snapshot(a))
		assert(select(2, State.litter(joined)) == select(2, State.litter(a)), "late joiners see the same hair on the clothes")
		State.clean(joined)
		assert(State.litter(joined) == 0, "a regular walks in clean")
	end
	local slapped = run(cut, function(state, o)
		perfectCut("lowfade")(state, o)
		State.apply(state, { t = "slap", at = Vector3.zero, v = Vector3.zero })
		State.apply(state, { t = "slap", at = Vector3.zero, v = Vector3.zero })
	end)
	assert(slapped.total <= perfect.total - 15 and slapped.tip < perfect.tip, "slaps should lower score and tip")
	local slappedOnce = run(cut, function(state, o)
		perfectCut("lowfade")(state, o)
		State.apply(state, { t = "slap", at = Vector3.zero, v = Vector3.zero })
	end)
	assert(math.abs(perfect.total - slappedOnce.total - 6) <= 1, "first slap should cost 6")
	do -- slaps stop costing at SLAP_MAX, the till says how many there were, and no line takes off more than was there
		for n, cost in { 6, 10, 10, 9, 0, 0 } do
			assert(Orders.slapCost(n) == cost, "slap " .. n)
		end
		assert(Orders.slapCost(1, true) == 10 and Orders.slapCost(4, true) == 5 and Orders.slapCost(5, true) == 0, "Tilly's")
		local function beaten(n, good, slips)
			return run(cut, function(state, o)
				if good then
					perfectCut("lowfade")(state, o)
				end
				state.slaps, state.penalty = n, slips
			end)
		end
		local many = beaten(25, true, 0)
		assert(many.total == beaten(4, true, 0).total and math.abs(perfect.total - many.total - 35) <= 1, "25 slaps cost 35")
		assert(#many.lost == 1 and many.lost[1].label == "25 slaps" and many.lost[1].points == 35, "the capped number, the real count")
		assert(many.tip >= 0 and many.cash >= 0, "and they still pay")
		local worst = beaten(999, false, 999)
		local off = 0
		for _, l in worst.lost do
			off += l.points
		end
		assert(worst.total == 0 and off <= math.floor(0.8 * worst.accuracy + 0.2 * worst.wait + 1) and worst.tip == 0 and worst.cash >= 0, "never below nothing")
	end
	-- Bald-patch cells (hair0 = 0) are left out of the haircut score and of unordered-cut damage.
	local balding = run(cut, function(state, o)
		perfectCut("lowfade")(state, o)
		for c = 1, #state.scalp, 2 do
			state.hair0[c], state.hair[c] = 0, 0
		end
		State.clean(state)
		state.fell0 = 0
	end)
	assert(balding.total >= perfect.total - 1, "bald cells should not cost score, got " .. balding.total)
	do -- a cut that is finished as they walk in (a regular's, hardly grown): nothing falls, so nothing is left to sweep
		local _, state = run(cut, perfectCut("lowfade"))
		for c in state.hair do
			state.hair[c] = math.min(state.hair0[c], state.hair[c] + 0.1)
		end
		state.hair0 = table.clone(state.hair)
		State.clean(state)
		assert(Orders.nextStep(state, { services = cut }, Orders.score(state, { services = cut, price = 30 }, 0).steps) == nil, "nothing to cut, nothing to sweep: the bell")
	end
	local wrongStyle = run(cut, perfectCut("mohawk"))
	assert(wrongStyle.total < 65 and wrongStyle.tip == 0, "wrong style should not pass, got " .. wrongStyle.total)
	-- What the ticket points at next.
	do
		local jobs = { cut[1], { kind = "wash", label = "Face Wash" }, { kind = "makeup", style = "blush", color = 2, label = "Blush: Bubblegum" } }
		local function nextFor(setup, held)
			local result, state = run(jobs, setup)
			local i, tool = Orders.nextStep(state, { services = jobs }, result.steps, held)
			return (i or 0) .. (tool or "")
		end
		local function lathered(state)
			for c in state.face do
				state.wash[c] = 1
			end
		end
		assert(nextFor(nil) == "1safetyscissors" and nextFor(nil, "scissors") == "1scissors", "ticket order first")
		assert(nextFor(perfectCut("lowfade", true), "hairbrush") == "4hairbrush" and Orders.toolsFor(select(2, run(jobs)), SWEEP)[1] == "hands", "no brush yet: by hand")
		Orders.kit = { starter = true, kitchen = true, handtrim = true, fan = true }
		assert(nextFor(nil) == "1barberscissors", "the best tool of the ladder")
		assert(nextFor(perfectCut("lowfade", true), "fan") == "4fan" and nextFor(perfectCut("lowfade", true)) == "2foam", "sweeping comes last, or when the tool is in hand")
		Orders.kit = { starter = true }
		assert(nextFor(nil, "foam") == "2foam" and nextFor(nil, "blush") == "3blush", "the tool in hand picks its job")
		assert(nextFor(lathered) == "2rinse" and nextFor(lathered, "foam") == "2rinse", "a face full of foam gets rinsed")
		assert(nextFor(perfectCut("lowfade")) == "2foam", "ticked off jobs are skipped")
		for _, kind in Orders.KINDS do
			local s = if kind == "makeup" then jobs[3] elseif kind == "brows" then BrowCut.order(Random.new(1)) else { kind = kind }
			assert(#Orders.toolsFor(select(2, run(cut)), s) > 0, "no tools on the ticket for " .. kind)
		end
		local browJob = { services = { BrowCut.order(Random.new(1), true) }, price = 9, personality = "chill" }
		local browState = State.new(head, browJob, 42)
		local function browTool(held)
			return select(2, Orders.nextStep(browState, browJob, Orders.score(browState, browJob, 0).steps, held))
		end
		assert(browTool() == "trimmer" and browTool("proscissors") == "trimmer", "slits take the trimmer")
		local spotty = { services = { { kind = "pores" }, { kind = "pimples" } }, price = 10, personality = "chill" }
		local spots = State.new(head, spotty, 42)
		local function skinTool(held)
			local i, tool = Orders.nextStep(spots, spotty, Orders.score(spots, spotty, 0).steps, held)
			return (i or 0) .. (tool or "")
		end
		Orders.kit = { pores = true }
		assert(skinTool() == "1cream" and skinTool("hands") == "1cream", "cream first")
		Orders.kit = { pores = true, clay = true }
		assert(skinTool() == "1maskbrush" and skinTool("cream") == "1cream", "then the mask")
		local everywhere = {}
		for c in spots.face do
			everywhere[c] = c
		end
		State.apply(spots, { t = "paint", layer = "mask", cells = everywhere })
		assert(skinTool() == "1hands", "peel it")
		State.apply(spots, { t = "peel", q = 0.5 })
		spots.mask[everywhere[next(everywhere)]] = nil -- (a cell the mask had not reached)
		local left = State.plugsLeft(spots)
		assert(left > 0 and left < 0.7 * (#spots.pores + #spots.pimples + #spots.blackheads) and State.mayRecoat(spots) and skinTool() == "1maskbrush", "a torn mask leaves some: once more")
		assert(not State.apply(spots, { t = "paint", layer = "mask", cells = everywhere }), "a stroke that was under way when it came off is no new coat")
		assert(spots.peeled == 0.5, "nor does it bring the old one back")
		local soapy = State.new(head, spotty, 42)
		local half = {}
		for c in soapy.face do
			table.insert(half, c)
		end
		local late = { t = "paint", layer = "wash", cells = { table.remove(half) } }
		assert(State.apply(soapy, { t = "paint", layer = "wash", cells = half }) and State.apply(soapy, { t = "rinse" }), "washed")
		assert(not State.apply(soapy, late) and soapy.rinsed, "late foam does not undo the rinse")
		late.again = true
		assert(State.apply(soapy, late) and not soapy.rinsed, "more soap on purpose does")
		assert(State.apply(spots, { t = "paint", layer = "mask", cells = everywhere, again = true }) and State.apply(spots, { t = "peel", q = 1 }), "second coat")
		assert(State.plugsLeft(spots) == 0 and #State.plugCells(spots) == 0 and skinTool() == "0" and not State.mayRecoat(spots), "a set mask pulls everything under it")
		spots.mask = { [1] = true }
		assert(State.mayRecoat(spots), "a mask that hardly covered anything may go on again")
		Orders.kit = { skinvac = true }
		assert(Orders.toolsFor(spots, spotty.services[2])[1] == "suction", "the vacuum does everything")
		Orders.kit = { starter = true }
		for c = 1, 15 do
			State.apply(browState, { t = "brow", cells = { c }, to = 0 })
		end
		assert(browTool("trimmer") == "browpencil", "a slip takes the pencil first")
		-- the guard on the ticket: every hair of every style is somebody's step, and clipping them in order finishes the cut
		for style in Orders.STYLES do
			local job = { services = { { kind = "haircut", style = style } }, price = 30, personality = "chill" }
			local st = State.new(head, job, 42)
			local named = {}
			for i, step in Orders.guardSteps(st, style) do
				assert(step.score == 0 or step.score == 100, style .. ": nothing cut yet, step " .. i) -- 100: this head has no hair there
				for _, g in step.guards do
					named[g] = true
				end
			end
			for c, v in st.scalp do
				local target = Orders.hairTarget(style, head.positions[v], head.normals[v])
				local g = Orders.nearestGuard(target)
				assert(named[g] or target == 1, style .. " needs a guard the ticket leaves out: " .. g)
				if st.hair0[c] == 0 then
					st.hair[c] = 0
				end
			end
			local last = 0
			for i in Orders.GUARD_STEPS[style] do
				for _ = 1, #Config.GUARDS do
					local step = Orders.guardSteps(st, style)[i]
					if step.done then
						break
					end
					assert(step.guard > last and Orders.asksGuard(job, step.guard) and not Orders.asksGuard(job, 5), style .. ": shortest guard first")
					last = step.guard
					for c, v in st.scalp do
						if Orders.nearestGuard(Orders.hairTarget(style, head.positions[v], head.normals[v])) == step.guard then
							st.hair[c] = math.min(st.hair[c], Config.GUARDS[step.guard])
						end
					end
				end
				assert(Orders.guardSteps(st, style)[i].done, style .. ": step " .. i .. " done")
			end
			assert(Orders.nextStep(st, job, Orders.score(st, job, 0).steps) == 2, style .. ": then the sweeping")
			sweepAll(st)
			assert(Orders.nextStep(st, job, Orders.score(st, job, 0).steps) == nil, style .. ": then the bell")
			for c in st.scalp do
				st.hair[c] = 0
			end
			sweepAll(st)
			local shaved = Orders.score(st, job, 0).steps
			assert(shaved[1].score < Orders.DONE and Orders.nextStep(st, job, shaved) == nil, style .. ": cut too short, nothing left to clip")
		end
		local thirsty = { services = cut, price = 30, personality = "chill", thirsty = true }
		local state = State.new(head, thirsty, 42)
		local i, tool = Orders.nextStep(state, thirsty, Orders.score(state, thirsty, 0).steps)
		assert(i == 3 and tool == "cup", "water before anything new")
		assert(select(2, Orders.nextStep(state, thirsty, Orders.score(state, thirsty, 0).steps, "proscissors")) == "cup", "water comes before the job in hand")
		local open, started = Orders.unfinished(state, thirsty)
		assert(open and not started, "nobody has touched them: not started")
		perfectCut("lowfade")(state)
		state.watered = true
		assert(Orders.nextStep(state, thirsty, Orders.score(state, thirsty, 0).steps) == nil, "nothing left: ring the bell")
		assert(Orders.unfinished(state, thirsty) == nil, "nothing to ask about")
		assert(Orders.hello("Good evening. High fade! Skin on the sides, party on top.") == "Good evening. High fade!", "a short hello")
	end

	local slow = run(cut, perfectCut("lowfade"), 200)
	assert(slow.total <= 82, "slow service should lose the wait score, got " .. slow.total)
	-- the timer: nothing lost in the green, half the tip in the yellow, none in the red, and the work is always paid
	local green, yellow, red = run(cut, perfectCut("lowfade"), 59), run(cut, perfectCut("lowfade"), 61), run(cut, perfectCut("lowfade"), 121)
	assert(green.tip == perfect.tip and green.total == perfect.total, "the whole green zone is the same")
	assert(yellow.stars == 5 and yellow.tip > 0 and yellow.tip <= green.tip / 2, "yellow: half a tip")
	for _, late in { red, slow, (run(cut, perfectCut("lowfade"), 1e6)) } do
		assert(late.stars >= 4 and late.tip == 0 and late.cash == green.cash - green.tip and late.cash > 0, "red or empty: no tip, but they pay for the work")
	end
	assert(slow.stars == 4, "an empty timer is never five stars")
	local said = Random.new(1)
	assert(table.find(Orders.LINES.late, Orders.verdict(said, red)) and table.find(Orders.LINES[5], Orders.verdict(said, green)), "and they say why")
	assert(Orders.zoneLine(said, { personality = "vip" }, "green") == nil and Orders.zoneLine(said, { personality = "vip", services = cut }, "red"), "a word when a zone starts")
	for _ = 1, 60 do -- nobody thanks for a haircut they did not have
		for _, text in { Orders.verdict(said, { stars = said:NextInteger(1, 5), tipShare = 1, steps = { { kind = "pimples" } } }), Orders.zoneLine(said, { personality = "chill", services = { { kind = "pimples" } } }, if said:NextNumber() < 0.5 then "red" else "yellow") :: string } do
			assert(not string.find(string.lower(text), "hair") and not string.find(text, "the cut"), "no haircut: " .. text)
		end
	end

	-- Unordered haircut damage on a skin-only order.
	local skin = { { kind = "pores", label = "Pore Cleaning" } }
	local function suckAll(state)
		for i in state.blackheads do
			State.apply(state, { t = "suck", i = i })
		end
	end
	local function vacuum(state, share: number) -- that share of the field
		local cells = {}
		for i = 1, math.floor(#state.pores * share) do
			cells[i] = i
		end
		return { t = "vac", cells = cells, left = 0 }
	end
	local clean = run(skin, function(state)
		suckAll(state)
		local op, n = vacuum(state, 1), #state.pores * State.VAC.layers
		assert(n >= 16 and State.poresLeft(state) == n and State.workIn(state, op) == n, "a field to clear")
		assert(State.apply(state, op) and State.poresLeft(state) == 0, "cleared")
		assert(State.workIn(state, op) == 0 and not State.apply(state, op), "once")
	end)
	local bigOnly, half, none = run(skin, suckAll), run(skin, function(state)
		suckAll(state)
		State.apply(state, vacuum(state, 0.5))
	end), run(skin)
	local nearly = run(skin, function(state)
		suckAll(state)
		local op = vacuum(state, 1)
		table.remove(op.cells) -- (the test head has only a few pores)
		State.apply(state, op)
	end)
	assert(nearly.accuracy == 100, "a dot left over counts as clean")
	local rough = run({ { kind = "pimples", label = "Pimples" } }, function(state)
		assert(#state.pimples > 0, "there is something to pop")
		for i in state.pimples do
			State.apply(state, { t = "pop", i = i, q = 0.15 })
		end
	end)
	assert(rough.accuracy == 100, "a pimple popped too hard is still popped")
	assert(none.accuracy == 0 and bigOnly.accuracy == 50 and half.accuracy > 60 and half.accuracy < 95, "blackheads are half the job, the field the other")
	local ps = select(2, run(skin, function(state)
		State.apply(state, { t = "vac", cells = { 1, 3 }, left = 3 })
		State.apply(state, { t = "vac", cells = { 3 }, left = 1 })
		assert(State.poreTop(state) == 4 and not State.apply(state, { t = "vac", cells = { 1, 3 }, left = 3 }), "a partner's late op puts nothing back")
	end))
	local late = State.restore(head, State.snapshot(ps))
	assert(late.pores[1] == 3 and late.pores[2] == 4 and late.pores[3] == 1 and #late.pores == #ps.pores and late.poreAt[2] == ps.poreAt[2], "late joiners see the same field")
	assert(#select(2, run(cut)).pores == 0 and #State.restore(head, State.snapshot(select(2, run(cut)))).pores == 0, "no field unless ordered")
	-- The nose strip: what is under it comes out whole as far as it is peeled, and nothing else does.
	local tug = function(side, p)
		return { t = "tug", side = side, p = p }
	end
	local under = 0
	local peeled, at = run(skin, function(state)
		assert(not State.apply(state, tug(1, 0.5)), "nothing to tug at yet")
		assert(State.mayStrip(state) and State.apply(state, { t = "strip" }) and not State.apply(state, { t = "strip" }), "one at a time")
		under = #state.strip.pores
		assert(under > 0 and under < #state.pores and State.poresLeft(state) == #state.pores * State.VAC.layers, "it only sticks at first")
		local all, last = State.workIn(state, tug(1, 1)), 0
		assert(all == under * State.VAC.layers + #state.strip.heads, "the work in it is what it holds")
		for _, p in { 0.3, 0.6 } do
			local worth, left = State.workIn(state, tug(1, p)), State.poresLeft(state)
			assert(State.apply(state, tug(1, p)), "peeled on")
			last += worth
			assert(left - State.poresLeft(state) <= worth, "no more than was offered")
		end
		assert(last > 0 and last < all and not State.apply(state, tug(1, 0.4)) and not State.apply(state, tug(-1, 0.9)), "never back, nor from the other end")
	end)
	local join = State.restore(head, State.snapshot(at))
	assert(join.strip.side == 1 and join.strip.p == 0.6 and #join.strip.pores == under and State.poresLeft(join) == State.poresLeft(at), "whoever joins half way sees it half way")
	for _, state in { join, at } do
		assert(State.apply(state, tug(-1, 1)) and state.strip == false, "whoever says it is off is right")
		for i, v in state.poreAt do
			assert(state.pores[i] == (if State.alongStrip(head.positions[v]) then 0 else State.VAC.layers), "all under it, nothing beside it")
		end
	end
	assert(not State.mayStrip(at) and State.restore(head, State.snapshot(at)).strip == false, "nothing left for another one")
	assert(peeled.accuracy > 0 and Orders.score(at, { services = skin, price = 30, personality = "chill", patience = 100 }, 20).accuracy > peeled.accuracy, "the score counts what the strip pulled")
	run({ { kind = "pores", label = "Pore Cleaning" }, { kind = "wash", label = "Face Wash" } }, function(state)
		state.wash[next(state.face)] = true
		assert(not State.mayStrip(state), "it does not stick to foam")
	end)
	local V, before = State.VAC, nil
	assert(State.CELL_RATE.vac > math.max(table.unpack(V.rate)) * V.steamed * 1.5, "the server cap leaves room for an honest vacuum")
	for _, id in { "cream", "extractor", "suction" } do
		local T = State.SKIN[id]
		assert(not T.rate or State.CELL_RATE.vac > T.rate * V.layers * V.steamed * 1.5, "and for an honest " .. id)
		assert(State.OP_RATE.suck >= 1 / T.out and State.OP_RATE.pop >= 1 / T.pop, "and for its blackheads and pimples")
		assert(not before or (T.out < before.out and T.pop < before.pop and (T.rate or 1 / 0) > before.rate), id .. " should beat the one before")
		before = T
	end
	local buzzed = run(skin, function(state)
		suckAll(state)
		State.apply(state, vacuum(state, 1))
		local all = {}
		for c in state.scalp do
			table.insert(all, c)
		end
		State.apply(state, { t = "cut", cells = all, len = 0.05 })
	end)
	assert(clean.total >= 95, "all pores clear should score high, got " .. clean.total)
	assert(buzzed.total <= clean.total - 30, "unordered cut should cost score")

	-- Brow slits: worth what they are worth when ordered, damage when not; the pencil makes up for most of a slip.
	local slits = { { side = 1, at = 0.5, slant = 1 } }
	local shave = {}
	for c in BrowCut.target(slits) do
		table.insert(shave, c)
	end
	local brows = { { kind = "brows", style = "left", slits = slits, label = "Brow Slit: Left" } }
	assert(run(brows).total <= 20, "untouched brows should score low")
	assert(run(brows, function(state)
		assert(State.workIn(state, { t = "brow", cells = shave, to = 0 }) == #shave and State.apply(state, { t = "brow", cells = shave, to = 0 }), "a shave changes the brow")
		assert(State.workIn(state, { t = "brow", cells = shave, to = 0 }) == 0 and not State.apply(state, { t = "brow", cells = shave, to = 0 }), "once")
	end).stars == 5, "slits as drawn should be 5 stars")
	local function slipped(draw: boolean)
		return run(cut, function(state, o)
			perfectCut("lowfade")(state, o)
			State.apply(state, { t = "brow", cells = shave, to = 0 })
			if draw then
				State.apply(state, { t = "brow", cells = shave, to = 2 })
			end
		end).total
	end
	assert(slipped(false) <= perfect.total - 4 and slipped(true) >= perfect.total - 2, "a slip into the brow costs until it is drawn back in")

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
	assert(o.services[1].kind == "haircut" and o.services[1].style == "trim", "a new salon trims")

	-- Economy: patience weighted by service, pay scales with the shop tier, tiers open on skincare.
	for _ = 1, 50 do
		local p = Orders.generate(rng, all)
		local want = PATIENCE_BASE
		for _, s in p.services do
			want += PATIENCE[s.kind] or 22
		end
		assert(p.patience == want, "patience should be weighted per service")
	end
	local pay1 = Config.SHOP_TIERS[1].pay
	local base = Orders.generate(Random.new(5), {}).price
	Config.SHOP_TIERS[1].pay = 2
	local doubled = Orders.generate(Random.new(5), {}).price
	Config.SHOP_TIERS[1].pay = pay1
	assert(math.abs(doubled - 2 * base) <= 1, "shop tier should scale pay")
	for i = 2, #Config.UNLOCKS do
		assert(Config.UNLOCKS[i].price > Config.UNLOCKS[i - 1].price, "unlock prices should rise")
		local gap = Config.UNLOCKS[i].day - Config.UNLOCKS[i - 1].day
		local id = Config.UNLOCKS[i].id
		assert(gap == (if id == "pimples" or id == "mohawk" then 0 else 1), "something new on the truck every day") -- (the first two evenings bring two)
	end
	-- Ladders: the rungs of a ladder are sold in order, and there is a tool for every job from its first day.
	for name, list in Config.LADDERS do
		for i = 2, #list do
			local a, b = Config.TOOL_BY_ID[list[i - 1]], Config.TOOL_BY_ID[list[i]]
			assert(Config.UNLOCK_BY_ID[b.unlock].index > Config.UNLOCK_BY_ID[a.unlock].index, name .. ": " .. b.id .. " comes too early")
		end
	end
	assert(Config.owns(Config.TOOL_BY_ID.cream, { pores = true }), "the first rung comes with the job")
	for _, t in Config.TOOLS do
		assert(Config.owns(t, { starter = true }) == (t.id == "safetyscissors" or t.id == "spray"), "a new salon has two hands, the safety scissors and the spray bottle, not " .. t.id)
		assert(table.find(Config.UNLOCK_BY_ID[t.unlock].tools, t.id), t.id .. " is sold by " .. t.unlock)
	end
	assert(Config.rung("proscissors", { starter = true }) == "safetyscissors" and Config.rung("scissors", { starter = true, kitchen = true }) == "scissors"
		and Config.usable(Config.TOOL_BY_ID.hairbrush, { brush = true }) and not Config.usable(Config.TOOL_BY_ID.hairbrush, { brush = true, airblower = true }), "one tool of a slot on the bench")
	for i, t in Config.SHOP_TIERS do
		local u = Config.UNLOCK_BY_ID[t.from]
		assert(i == 1 or not Orders.STYLES[u.services[1]], "tier " .. i .. " should open on a skincare unlock")
		assert(i == 1 or (t.pay > Config.SHOP_TIERS[i - 1].pay and t.target > Config.SHOP_TIERS[i - 1].target), "tiers should pay more")
	end

	-- Days: they grow, so does the goal; a goal pays; an old save starts on a day that hides nothing it could buy before.
	for day = 1, 12 do
		assert(Config.daySize(day + 1) >= Config.daySize(day) and Config.dayTarget(1, day + 1, 1) >= Config.dayTarget(1, day, 1), "days grow")
		assert(Config.dayTarget(1, day, 2) > Config.dayTarget(1, day, 1) and Config.dayTarget(2, day, 1) > Config.dayTarget(1, day, 1), "co-op and a nicer shop aim higher")
	end
	assert(Config.startDay({ starter = true }, 0) == 1 and Config.startDay({ starter = true, junk = true }, 20) == 3, "a new save starts on day 1")
	local saved = { unlocked = { starter = true }, decor = {} }
	for i = 2, #Config.UNLOCKS do
		local u = Config.UNLOCKS[i]
		saved.day = u.day
		assert(not Config.supplies(saved)[1].stock, u.id .. " is not on the truck before the close of day " .. u.day)
		saved.day += 1
		local truck = Config.supplies(saved)
		local next, other = Config.UNLOCKS[i + 1], truck[2].item
		assert(truck[1].item == u and truck[1].stock and (not next or Config.waitsFor(next, saved.unlocked) or other == next and truck[2].stock), "tonight's kit, or the one behind it")
		assert(not other.services or Config.waitsFor(other, saved.unlocked) == nil, "nothing on offer that waits")
		Config.take(saved, u.id)
		assert(saved.early == nil, "in order nothing is early")
		assert(not next or next.day - Config.startDay(saved.unlocked, 0) <= 1, "an old save waits a day at most for " .. (next or u).id)
	end
	assert(#Config.supplies(saved) == 3 and Config.supplies(saved)[1].item.kind == "chair", "all unlocked: chair, cape and decor are left")

	-- Two to choose from: whichever is picked, no evening ever has more than strict order had by then, and nothing comes before what it needs.
	for _, off in { {}, { pimples = true }, { pores = true } } do
		for try = 1, 40 do
			local prof = { unlocked = if try % 4 == 0 then Orders.newSalon(try // 4) else { starter = true }, decor = {}, day = 1, off = off }
			local strict = table.clone(prof.unlocked)
			local function count(set)
				local n = 0
				for _ in set do
					n += 1
				end
				return n
			end
			for day = 2, 32 do
				prof.day = day
				for _, u in Config.UNLOCKS do -- everything the old rule would have sold by tonight
					strict[u.id] = if strict[u.id] or not Config.hides(u, off) and Config.inStock(u, day, off) then true else nil
				end
				while true do
					local offers = Config.offers(prof)
					if #offers == 0 then
						break
					end
					local sale = Config.supplies(prof)[1].stock
					assert(sale == (count(prof.unlocked) < count(strict)), "as many as in order, never more, never fewer")
					assert(not sale or Config.sellDay(offers[1], prof) == day, "tonight")
					if not sale then
						break
					end
					local u = offers[if try % 3 == 0 then #offers else math.random(#offers)]
					for _, id in u.tools do
						local t = Config.TOOL_BY_ID[id]
						assert(not t.after or Config.owns(Config.TOOL_BY_ID[t.after], prof.unlocked), "an upgrade before what it replaces: " .. id)
					end
					assert(not u.job or u.job == "haircut" or prof.unlocked[u.job], "a tool before its service: " .. u.id)
					Config.take(prof, u.id)
					for id in prof.early or {} do
						assert(Config.missingBefore(Config.UNLOCK_BY_ID[id], prof.unlocked, off), "no longer early: " .. id)
					end
				end
			end
			assert(#Config.offers(prof) == 0 and prof.early == nil and Config.saleDay(prof) == 0, "all of them in the end, and no debt left")
		end
	end
	do
		local prof = { unlocked = { starter = true, brush = true, pimples = true, cooler = true, mohawk = true }, decor = {}, day = 5 }
		assert(Config.offers(prof)[1].id == "kitchen" and Config.offers(prof)[2].id == "pores", "two to choose from")
		Config.take(prof, "pores")
		assert(prof.early.pores and Config.offers(prof)[1].id == "kitchen" and Config.offers(prof)[2].id == "strips", "the other one stays, the next slides in")
		assert(Config.supplies(prof)[1].stock and Config.saleDay(prof) == 4, "one was still due from the evening before")
		Config.take(prof, "strips")
		assert(Config.saleDay(prof) == 5 and not Config.supplies(prof)[1].stock and not Config.supplies(prof)[2].stock and Config.supplies(prof)[1].day == 5, "that was it for tonight, the one passed over too")
		assert(Config.sellDay(Config.UNLOCK_BY_ID.kitchen, prof) == 5 and Config.sellDay(Config.UNLOCK_BY_ID.makeup, prof) == 21, "the label on a locked tool")
		Config.take(prof, "kitchen")
		assert(prof.early == nil and Config.saleDay(prof) == 6, "back in step")
		assert(Config.waitsFor(Config.UNLOCK_BY_ID.mask, prof.unlocked).id == "clay" and Config.waitsFor(Config.UNLOCK_BY_ID.mask, prof.unlocked, { pores = true }) == nil, "a switched-off service holds nothing up")
	end

	-- Switched-off services: never asked for, never sold, and the campaign goes on without them (and picks them up when they are back on).
	for _, off in { { pimples = true }, { pores = true }, { pimples = true, pores = true } } do
		local skipper, gaps = { unlocked = { starter = true }, decor = {}, day = 2, off = off }, 0
		for _ = 2, 40 do
			local truck = Config.supplies(skipper)
			for _, s in truck do
				assert(not (s.item.services and Config.hides(s.item, off)), "sold although switched off")
			end
			local u = truck[1].item
			if not u.services then
				break
			elseif truck[1].stock then
				assert(Config.waitsFor(u, skipper.unlocked, off) == nil, u.id .. " waits for something that is not sold")
				skipper.unlocked[u.id], gaps = true, 0
			else
				gaps += 1
				assert(skipper.day > 2 and gaps == 0, "an evening without anything new")
			end
			skipper.day += 1
		end
		for _, u in Config.UNLOCKS do
			assert(skipper.unlocked[u.id] == true or Config.hides(u, off), u.id .. " can never be bought")
		end
		assert(Config.tierFor(skipper.unlocked) == #Config.SHOP_TIERS and Config.tierFor({ starter = true, kitchen = true }) == 2, "every building still comes")
		local all, seen = { starter = true }, {}
		for _, u in Config.UNLOCKS do
			all[u.id] = true
		end
		for _ = 1, 400 do
			for _, s in Orders.generate(Random.new(math.random(1, 1e6)), all, false, math.random(0, 5), off).services do
				seen[s.kind] = true
			end
		end
		assert(seen.wash and not (off.pimples and seen.pimples) and not (off.pores and seen.pores), "asked for although switched off")
		assert((off.pimples or seen.pimples) and (off.pores or seen.pores), "only what is switched off is gone")
		skipper.off = {}
		assert(Config.hides(Config.supplies(skipper)[1].item, off) and Config.supplies(skipper)[1].stock, "back on: back on the truck")
	end
	assert(Orders.nextFresh({ "pores", "clay", "wash" }, { pores = true }) == "wash" and Orders.nextFresh({ "pores" }, {}) == "pores" and Orders.nextFresh({ "strips" }, { pores = true }) == nil and Orders.nextFresh(nil, nil) == nil, "a switched-off purchase waits its turn")
	assert(Config.hidesTool(Config.TOOL_BY_ID.strip, { pores = true }) and not Config.hidesTool(Config.TOOL_BY_ID.cream, { pores = true }) and not Config.hidesTool(Config.TOOL_BY_ID.strip, nil), "the pore tools leave the bench, the cream stays")

	-- A service that comes off a running order: its share of the price and what was on the skin go, the rest stays as it was.
	do
		local cut, pop, pore = { kind = "haircut", style = "trim", label = "Trim" }, { kind = "pimples", label = "Pop" }, { kind = "pores", label = "Pores" }
		local order = { services = { cut, pop, pore }, price = 80, patience = 100, personality = "chill", guide = "clay" }
		local state = State.new(head, order, 42)
		state.hair[1] = 0.01
		state.strip, state.cream[1] = { side = 0, p = 0, pores = {}, heads = {} }, true
		Orders.drop(order, { pores = true })
		State.drop(state, order)
		assert(#order.services == 2 and order.price == 60 and order.guide == nil and not string.find(order.line, "Pore"), "pores are off the order")
		assert(#state.pimples > 0 and #state.pores == 0 and #state.poreAt == 0 and #state.blackheads == 0 and not state.strip and next(state.cream) == nil, "and off the face")
		assert(state.hair[1] == 0.01 and #State.restore(head, State.snapshot(state)).pimples == #state.pimples, "the work on the rest stays")
		Orders.drop(order, { pimples = true, pores = true })
		State.drop(state, order)
		assert(#order.services == 1 and order.price == 40 and order.patience == 100 and #state.pimples == 0, "just the cut")
		order = { services = { pop }, price = 13, patience = 67, personality = "chill", noSweep = true }
		Orders.drop(order, { pimples = true })
		assert(order.services[1].style == "trim" and order.price == 23 and order.patience > 100, "nothing left: a trim instead, at its own price")
	end

	-- Music: round and round through what is switched on and uploaded.
	local ids = {}
	for _, m in Config.MUSIC do
		ids[m.id], Config.SFX[m.id] = Config.SFX[m.id] or "", "1"
	end
	assert(Config.nextTrack(nil, {}) == "music_dump" and Config.nextTrack("music_dump", { music_clean = true }) == "music_stylish" and Config.nextTrack(Config.MUSIC[#Config.MUSIC].id, {}) == "music_dump", "the list goes round")
	Config.SFX.music_dump = ""
	assert(Config.nextTrack(Config.MUSIC[#Config.MUSIC].id, {}) == "music_clean", "no asset: skipped")
	local none = {}
	for _, m in Config.MUSIC do
		none[m.id] = m.id ~= "music_towel" or nil
	end
	assert(Config.nextTrack("music_towel", none) == "music_towel", "the only one goes on")
	none.music_towel = true
	assert(Config.nextTrack("music_towel", none) == nil, "all off: silence")
	for id, asset in ids do
		Config.SFX[id] = asset
	end

	-- An "ow" is not the same recording every time (OOF removed, so 3+ unique clips per voice across _ouch.._ouch_5).
	for _, voice in { "squeaky", "bubbly", "gruff", "nasal" } do
		local heard, n = {}, 0
		for i = 1, 5 do
			local id = Config.SFX[voice .. "_ouch" .. (if i > 1 then "_" .. i else "")]
			if id and id ~= "" then
				assert(not heard[id], voice .. " repeats an ouch clip")
				heard[id] = true
				n += 1
			end
		end
		assert(n >= 3, voice .. " needs at least three different ouches")
	end

	-- Tips are for really good work: none under TIP_STARS, always one from there on, and the pay does not depend on it.
	local tipped, dry = 0, 0
	for wait = 0, 200, 5 do
		for keep = 0, 1, 0.1 do
			local r = run(cut, function(state, o)
				perfectCut("lowfade")(state, o)
				for c = 1, math.floor(#state.scalp * keep) do
					state.hair[c] = 1
				end
			end, wait)
			assert((r.tip > 0) == (r.stars >= Orders.TIP_STARS and wait < 120), "a tip at " .. r.total .. "%?")
			assert(r.cash - r.tip == math.floor(30 * r.accuracy / 100 + 0.5) or math.abs(r.cash - r.tip - 30 * r.accuracy / 100) <= 1, "pay follows the work")
			tipped += if r.tip > 0 then 1 else 0
			dry += if r.tip == 0 then 1 else 0
		end
	end
	assert(tipped > 10 and dry > 10, "both kinds of visit were tried")

	-- Chairs and capes: every rung costs and gives more; the "buy" request tells items apart by id alone; one short line each.
	for kind, list in Config.GEAR do
		assert(#list == 5 and list[1].price == 0 and Config.gearOf(kind, nil) == list[1] and Config.gearOf(kind, 7) == list[1], kind .. " starts free")
		for i, g in list do
			assert(Config.GEAR_BY_ID[g.id] == g and not Config.UNLOCK_BY_ID[g.id] and not Config.DECOR_BY_ID[g.id], "id taken: " .. g.id)
			local prev = list[i - 1]
			assert(not prev or (g.price > prev.price and (g.patience or g.tip) > (prev.patience or prev.tip)), g.id .. " should beat the one before")
			assert(#Config.gearLine(g) <= 33, "one catalogue line: " .. Config.gearLine(g))
		end
	end

	-- Tutorial: a trim to the ordered length scores 5 stars, the first slap is free.
	local tut = Orders.generate(rng, all, true)
	assert(tut.tutorial and tut.services[1].style == "trim" and not tut.canThirst, "tutorial order")
	for id in Orders.LEVELLED do
		assert(State.CUT[id] and table.find(Config.LADDERS.cut, id), id .. " is no pair of scissors")
	end
	assert(Orders.guarded("safetyscissors") and Orders.guarded("scissors") and not Orders.guarded(nil), "every pair of scissors uses length levels")
	for style, list in Orders.GUARD_STEPS do -- what comes up in the hand is what the ticket says, step after step
		local fs = State.new(head, { services = { { kind = "haircut", style = style } } }, 5)
		assert(Orders.guardFor(nil, style) == list[1].guards[1], style .. ": first level")
		for _, step in Orders.guardSteps(fs, style) do
			if not step.done then -- (this head has no hair for some)
				assert(Orders.guardFor(fs, style) == step.guard, style .. ": first level with hair")
				break
			end
		end
		for _ = 1, 9 do
			local use = Orders.guardFor(fs, style)
			for c, v in fs.scalp do
				local target = Orders.hairTarget(style, head.positions[v], head.normals[v])
				if target < 1 and Orders.nearestGuard(target) == use then -- (1: left as it came)
					fs.hair[c] = math.min(fs.hair[c], Config.GUARDS[use])
				end
			end
		end
		local r = Orders.score(fs, { services = { { kind = "haircut", style = style, label = "" } }, price = 30, personality = "chill" }, 0)
		assert(r.steps[1].score == 100, style .. ": every patch at its length is a perfect cut, got " .. r.steps[1].score)
	end
	local tState = State.new(head, tut, 1)
	local allCells = {}
	for c in tState.scalp do
		table.insert(allCells, c)
	end
	State.apply(tState, { t = "cut", cells = allCells, len = Config.GUARDS[3] })
	assert(Orders.score(tState, tut, 10).accuracy >= 75, "Tilly may leave before anybody has swept")
	sweepAll(tState)
	assert(Orders.score(tState, tut, 10).stars == 5, "Tilly's trim should be 5 stars")
	tState.penalty = 40
	assert(Orders.score(tState, tut, 9999).stars == 5, "the tutorial charges neither time nor nicks")
	tState.penalty = 0

	-- Tilly can always be finished, whatever guard was tried first.
	local tilly = tutorialOrder()
	local ts = State.new(Orders.stubHead(), tilly, 328)
	local cells = {}
	for c in ts.scalp do
		cells[c] = c
	end
	State.apply(ts, { t = "cut", len = Config.GUARDS[1], cells = cells })
	sweepAll(ts)
	assert(Orders.score(ts, tilly, 0).accuracy == 100, "a partner with guard 1 must leave Tilly finishable")
	assert(State.workIn(ts, { t = "cut", len = 0, cells = cells }) == 0, "nothing left to cut")
	assert(Orders.mayFinish({}, "a", { a = true }), "alone you may always ring")
	assert(not Orders.mayFinish({}, "a", { a = true, b = true }) and Orders.mayFinish({}, "a", { a = true, b = true }, true), "an untouched tutorial customer can be sent off once overdue")
	assert(table.concat(Orders.cleanFresh({ "wash", "junk", 5, "wash", "mask", "taper" }, { starter = true, wash = true, taper = true }), ",") == "wash,taper", "unserved purchases survive a rejoin")
	assert(#Orders.cleanFresh(nil, {}) == 0 and #Orders.cleanFresh("x", {}) == 0, "old saves have no unserved purchases")
	do -- bad twice in a row at one job: its lesson again
		local p, blush, wash = {}, { kind = "makeup", style = "blush", score = 54 }, { kind = "wash", score = 55 }
		Orders.learn(p, { blush, wash })
		assert(p.poor.blush == 1 and not p.poor.wash and not Orders.relearns(p, "blush"), "once is no pattern, and 55 is not bad")
		Orders.learn(p, { wash })
		Orders.learn(p, { blush })
		assert(Orders.relearns(p, "blush") and not Orders.relearns(p, "lips"), "a visit without it changes nothing; each kind of makeup is its own")
		Orders.learn(p, { { kind = "makeup", style = "blush", score = 55 } })
		assert(p.poor == nil, "a good one starts over")
		assert(Orders.cleanPoor(nil) == nil and Orders.cleanPoor("x") == nil and Orders.cleanPoor({ junk = 2, wash = "2", mask = 0 }) == nil, "old and odd saves")
		local kept = Orders.cleanPoor({ blush = 1, sweep = 9 })
		assert(kept.blush == 1 and kept.sweep == 2, "saved with the slot")
	end
	assert(Orders.wantsTutorial({ served = 0 }) and not Orders.wantsTutorial({ served = 1 }) and not Orders.wantsTutorial({ served = 0, noTutorial = true }), "tutorial until served or skipped")
	assert(not Orders.mayFinish({ a = 100 }, "b", { a = true, b = true }) and not Orders.mayFinish({ a = 100, b = 5 }, "b", { a = true, b = true }), "a drive-by never cashes in a partner's customer")
	assert(Orders.mayFinish({ a = 100, b = 40 }, "b", { a = true, b = true }) and Orders.mayFinish({ a = 100, b = 5 }, "b", { b = true, c = true }), "real help may ring, and so may whoever stayed")
	-- A fresh purchase is on the next order, whatever was rolled.
	for _, u in Config.UNLOCKS do
		if u.price > 0 then
			for _ = 1, 40 do -- often enough to roll orders without a haircut
				local f = Orders.generate(rng, all)
				Orders.withFresh(f, rng, all, u.id)
				local want = u.services[1] or u.job
				local has = want == "thirst"
				for _, s in f.services do
					has = has or s.kind == want or s.style == want
				end
				assert(has and f.guide == (if u.job then u.id else want) and f.patience > 0, "fresh order for " .. u.id)
				assert(#f.services > 0 and f.price > 0, "nothing to do on the first visit for " .. u.id)
			end
		end
	end

	-- The first days: about one in four wants one quick thing and no haircut, only what is on sale; the days after are as ever.
	do
		local early = { starter = true, brush = true, pimples = true }
		for day = Orders.QUICK.from, Orders.QUICK.to do
			early.pores = day == 5 or nil
			local quick = 0
			for seed = 1, 400 do
				local q = Orders.generate(Random.new(seed), early, false, 0, {}, Orders.cutShare(day))
				if noCut(q.services) then
					quick += 1
					local kind = q.services[1].kind
					assert(#q.services == 1 and early[kind] and #Orders.jobs(q) == 1, "one quick thing, and nothing to sweep")
					assert(Orders.rare(q) or q.personality == "vip" or q.price == math.floor(PRICE[kind] * Config.SHOP_TIERS[Config.tierFor(early)].pay + 0.5), "at its own price")
					assert(q.patience == PATIENCE_BASE + 22, "and its own patience")
					local asked = false
					for _, text in EXTRA_LINES[kind] do
						asked = asked or string.sub(text, 1, #string.match(text, "^[^%.!%?]+") :: number) == string.sub(Orders.hello(q.line), 1, #string.match(text, "^[^%.!%?]+") :: number)
					end
					assert(asked or Orders.rare(q), "they say what they came for: " .. Orders.hello(q.line))
				end
			end
			assert(quick >= 70 and quick <= 135, "about one in four on day " .. day .. ", got " .. quick .. " of 400")
			for seed = 1, 50 do
				assert(not noCut(Orders.generate(Random.new(seed), early, false, 0, {}, Orders.cutShare(day, true)).services), "a VIP has a haircut")
				assert(not noCut(Orders.generate(Random.new(seed), { starter = true, brush = true }, false, 0, {}, Orders.cutShare(day)).services), "nothing to ask for but a cut")
				assert(not noCut(Orders.generate(Random.new(seed), { starter = true, pimples = true }, false, 0, { pimples = true }, Orders.cutShare(day)).services), "switched off")
			end
		end
		for seed = 1, 50 do
			local a, b = Orders.generate(Random.new(seed), all), Orders.generate(Random.new(seed), all, false, 0, nil, Orders.cutShare(Orders.QUICK.to + 1))
			assert(a.line == b.line and a.price == b.price, "later days as ever")
			local lesson = Orders.generate(Random.new(seed), early, false, 0, {}, Orders.cutShare(2))
			Orders.withFresh(lesson, rng, early, "pimples", 2)
			assert(#lesson.services == 1 and lesson.services[1].kind == "pimples" and lesson.guide == "pimples" and lesson.price == PRICE.pimples * Config.SHOP_TIERS[Config.tierFor(early)].pay // 1, "the first pimple visit is only that")
			Orders.withFresh(lesson, rng, early, "brush", 2)
			assert(lesson.services[1].kind == "haircut", "a brush needs a haircut")
		end
		assert(Orders.nextFresh({ "brush", "mohawk", "cooler", "pimples" }, {}, true) == "pimples" and Orders.nextFresh({ "brush", "cooler" }, {}, true) == nil and Orders.nextFresh({ "pimples" }, { pimples = true }, true) == nil, "a visit of its own")
	end

	-- Neighbourhoods: every franchise level, at every step of its unlock row and with its kit gone (the owner left a co-op
	-- room), only rolls orders the room can do; its kit and temperament show; the first salon rolls as if there were none.
	local function rolls(level, owned)
		local can, kits, who = {}, 0, 0
		for id in owned do
			for _, s in Config.UNLOCK_BY_ID[id].services do
				can[s] = true
			end
		end
		local hood = Config.hoodFor(level)
		for _ = 1, 60 do
			local h = Orders.generate(rng, owned, false, level)
			local has = false
			for _, s in h.services do
				local need = if s.kind == "haircut" then s.style else s.kind
				assert(can[need], hood.name .. " ordered " .. tostring(need) .. " without the unlock")
				has = has or need == hood.kit
			end
			local st = State.new(head, h, 7)
			Orders.kit = owned
			for _, s in Orders.jobs(h) do
				for _, id in Orders.toolsFor(st, s) do
					assert(id == "hands" or Config.owns(Config.TOOL_BY_ID[id], owned), hood.name .. " points at a tool nobody owns: " .. id)
				end
			end
			assert(#h.services >= 1 and #h.services <= (if Orders.rare(h) == "blue" then 8 else 6) and h.hood == level and (can.thirst or not h.canThirst), "bad order in " .. hood.name)
			kits += if has then 1 else 0
			who += if h.personality == hood.who then 1 else 0
		end
		return kits, who
	end
	for level = 1, Config.FRANCHISE.max do
		local hood, owned = Config.hoodFor(level), Orders.newSalon(level)
		assert(#Config.hoodLine(level) <= 80 and hood ~= Config.hoodFor(level + 1), "one short line, and never the same place twice in a row")
		assert(Config.UNLOCK_BY_ID[hood.kit].services[1] == hood.kit and MOOD[hood.who] and Config.tierFor(owned) == 1, "kit of " .. hood.name)
		rolls(level, { starter = true })
		local kits, who = rolls(level, owned)
		assert(kits >= 20 and who >= 20, "you should notice you are in " .. hood.name)
		for _, u in Config.UNLOCKS do
			assert(owned[u.id] or Config.missingBefore(u, owned) == nil, "the next unlock is always for sale")
			owned[u.id] = true
			rolls(level, owned)
			Orders.withFresh(Orders.generate(rng, owned, false, level), rng, owned, u.id)
		end
	end
	Orders.kit = { starter = true }
	assert(Config.missingBefore(Config.UNLOCK_BY_ID.makeup, Orders.newSalon(3)).id == "skinvac", "a kit does not open the row behind it")
	for seed = 1, 50 do
		local a, b = Orders.generate(Random.new(seed), all), Orders.generate(Random.new(seed), all, false, 0)
		assert(a.line == b.line and a.name == b.name and a.price == b.price and a.patience == b.patience and not b.hood, "the first salon has no neighbourhood")
	end
	assert(Orders.generate(rng, all, true, 3).hood == nil and next(Orders.newSalon(nil), "starter") == nil, "no rule for Tilly, no kit for the first salon")
	-- Each house rule, against the same perfect cut without it.
	local function tipIn(level, wait, setup)
		return run(cut, function(state, h)
			perfectCut("lowfade")(state, h)
			h.hood = level
			if setup then
				setup(state)
			end
		end, wait)
	end
	local function sixGems(state)
		for i = 1, 6 do
			state.gems[i] = true
		end
	end
	local function rubbed(state)
		state.massage = 1
	end
	local function nicked(state)
		state.penalty = 10
	end
	assert(tipIn(1, 20, sixGems).tip > 1.5 * tipIn(0, 20, sixGems).tip and tipIn(1).tip == perfect.tip, "Glitter Mile: gems tip")
	assert(tipIn(2, 59).tip > 1.9 * tipIn(0, 59).tip and tipIn(2, 61).tip == tipIn(0, 61).tip, "Rush Street: the green zone")
	assert(tipIn(3, 20, rubbed).tip > 1.4 * tipIn(0, 20, rubbed).tip and tipIn(3).tip == perfect.tip, "Nap Quarter: massage tips")
	assert(tipIn(4, 20, nicked).total == tipIn(0, 20, nicked).total - 10 and tipIn(4).tip == perfect.tip, "Razor Alley: slips cost double")
	assert(tipIn(5).stars == 5 and tipIn(5).tip > 1.9 * perfect.tip, "Critics' Row: five stars double it")
	assert(tipIn(5, 90, nicked).stars == 4 and tipIn(5, 90, nicked).tip < 0.6 * tipIn(0, 90, nicked).tip, "Critics' Row: less halves it")

	-- Mask: a set one-piece peel beats a torn one; gems need clean teeth and are capped.
	local maskOrder = { { kind = "mask", label = "Face Mask" } }
	local function masked(q)
		return run(maskOrder, function(state)
			local cells = {}
			for c in state.face do
				table.insert(cells, c)
			end
			for i = 1, #cells, 200 do
				State.apply(state, { t = "paint", layer = "mask", cells = table.move(cells, i, math.min(#cells, i + 199), 1, {}) })
			end
			State.apply(state, { t = "peel", q = q })
		end)
	end
	assert(masked(1).total > masked(0.2).total + 10, "peel quality should matter")
	local gState = State.new(head, { services = {}, personality = "vip" }, 3)
	local tooth = gState.toothIds[1]
	gState.teeth[tooth] = 0.5
	assert(not State.apply(gState, { t = "gem", tooth = tooth }), "gem needs a clean tooth")
	gState.teeth[tooth] = 0
	assert(State.apply(gState, { t = "gem", tooth = tooth }) and not State.apply(gState, { t = "gem", tooth = tooth }), "one gem per tooth")
	local snap = State.restore(head, State.snapshot(gState))
	assert(snap.gems[tooth] and snap.steamed == false, "gems survive snapshots")

	-- Server caps on always-changing ops: honest clients fit (bump every 0.15 s, slap every 0.6 s), spammers can't
	-- zero a score with mistakes in a second.
	assert(State.OP_RATE.bump >= 1 / 0.15 and State.OP_RATE.slap >= 1 / 0.6 and State.OP_RATE.spin >= 4, "op caps fit the client")
	assert(State.OP_RATE.mistake * State.MISTAKES.ouch < 50, "mistake spam is capped")
	return true
end

return Orders
