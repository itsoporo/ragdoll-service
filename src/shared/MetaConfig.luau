-- Long-term depth: regulars who remember you, collection book, daily/weekly goals + streak, hand/tool cosmetics.
-- Pure data and logic (no services, no instances); the server (Meta.luau) is the authority, MetaUI only displays.
-- Saved under profile.meta; every load goes through MetaConfig.sanitize.
local Config = require(script.Parent.Config)
local Orders = require(script.Parent.Orders)
local JewelryList = require(script.Parent.JewelryList)

local M = {}

M.REGULAR_CHANCE = 0.35 -- share of customers that are regulars (once any are eligible)
M.GROWTH = 0.3 -- hair grows back this much between visits
M.HEARTS_MAX = 10
M.HEARTS_START = 3
M.BEST_FRIEND = 8

local function pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end

----------------------------------------------------------------------------------------------------
-- Regulars. {style} = their last haircut, {other} = another regular you have met.
-- look colours are RGB triples (converted in M.look); scale stays inside Orders.generate's range. seed (optional) picks a
-- fitting face from Shared.Looks (glasses, beard, hair) instead of whatever the id hashes to.
-- finale (optional): the last beat is an event whose before/after cover is kept in the Book.
M.REGULARS = {
	{
		id = "gertrude", name = "Granny Gertrude", personality = "chill", minServed = 2, style = "buzz", seed = 1605,
		look = { skin = { 240, 195, 150 }, hair = { 150, 150, 155 }, eyes = { 60, 120, 200 }, shirt = { 255, 90, 90 }, scale = { 1.0, 0.95, 1.0 } },
		intro = "Name's Gertrude. Ninety-one, retired stuntwoman. Don't fuss, I've been fired out of a cannon.",
		beats = {
			"Took up skydiving. The parachute was optional, apparently.",
			"Wrestled a goose at the park. The goose wants a rematch.",
			"My grandson says I'm too old for monster trucks. I won the race, so.",
			"I'm entering the Iron Granny triathlon. You're my official stylist now.",
			"RACE DAY! The cameras are outside. Fast on top, fierce down front. Go!",
		},
		finale = {
			styles = { "mohawk", "burstfade", "highfade", "taper", "lowfade", "buzz", "trim" }, -- the boldest one the salon can do
			good = "FIRST PLACE, nineties division! This cover is going over my fireplace.",
			ok = "Third! Bronze suits me. The hair came second on its own.",
			bad = "Fourth. The seagulls laughed at my hair. We race again, sweetie.",
			head = "GERTRUDE\nWINS IRON\nGRANNY!",
			okHead = "GERTRUDE\nLIMPS IN\nTHIRD!",
		},
		back = { "Back again, sweetie. My hair grows faster than my patience.", "Make it quick, I've got a bungee jump at four." },
		fond = "My favourite barber! I told the whole bingo hall about you.",
		slapped = "You slapped me last time. I've been slapped by a bear, dear. You're second worst.",
		botched = "My last {style} looked like a lawnmower accident. I'd know. Fix it.",
		good = { "Ooh, I look dangerous.", "Fresh enough for the cannon!" },
		bad = { "I've had better cuts from a propeller.", "Hmph. Good thing I wear a helmet." },
	},
	{
		id = "dolores", name = "Dolores the Gossip", personality = "chatty", minServed = 5, style = "curtains", seed = 608,
		look = { skin = { 255, 220, 185 }, hair = { 180, 60, 30 }, eyes = { 60, 150, 80 }, shirt = { 150, 110, 255 }, scale = { 1.05, 1.0, 1.02 } },
		intro = "Oh, a new barber! I'm Dolores. I know everything about everyone. Now I'll know you.",
		beats = {
			"Did you hear about {other}? No? Well. I can't say. But I will. Next time.",
			"Okay. {other} told me a secret, and the secret is about YOU.",
			"Rumour is you slapped a duke. I defended you. I said it was a high five.",
			"{other} says your hands are 'suspiciously floppy'. I said they're artistic.",
			"I've decided you're my best friend. Don't tell {other}, they think THEY are.",
		},
		back = { "Spill the tea, I'll spill mine.", "You won't BELIEVE what {other} did. Anyway!" },
		fond = "My favourite person in the whole salon industry. I tell everyone. Literally everyone.",
		slapped = "Everyone knows you slapped me. Because I told them. Twice.",
		botched = "My {style} was the talk of the town. Not in a good way. Fix it before {other} sees.",
		good = { "Gorgeous! I'm calling everyone I know.", "Oh, {other} is going to be SO jealous." },
		bad = { "I'll be telling people about this.", "Hmm. I'll say it's a bold new trend." },
	},
	{
		id = "kevin", name = "Sleepy Kevin", personality = "sleepy", minServed = 8, style = "lowfade",
		look = { skin = { 210, 160, 115 }, hair = { 35, 25, 20 }, eyes = { 70, 45, 25 }, shirt = { 90, 200, 255 }, scale = { 0.95, 1.02, 0.95 } },
		intro = "*yawn* Kevin. I'm writing a novel. It's about... a barber. Mind if I take notes? Zzz.",
		beats = {
			"Chapter one: a barber with very floppy hands... *snore*",
			"My editor says the barber needs a villain. I suggested the clippers.",
			"Chapter nine: the barber slaps a customer. Purely fictional. Right?",
			"The book is done! It's called 'Fade Into You'. You're on the cover. In silhouette.",
			"It's a bestseller in my mum's book club. Both members loved it.",
		},
		back = { "Mmm... the usual. Wake me at the end.", "*yawn* I dreamt about this haircut." },
		fond = "You're the hero of my sequel. Don't worry, you survive. Probably.",
		slapped = "You slapped me awake last time. I lost a whole chapter. Gentle, please.",
		botched = "My {style} made my mum gasp in her sleep. Can you fix it?",
		good = { "Wow... I look like a main character.", "Perfect. I'm putting this in the book." },
		bad = { "Hmm. My character would cry here.", "*sigh* Back to the drafts." },
	},
	{
		id = "reginald", name = "Sir Reginald Fluffington III", personality = "vip", minServed = 12, style = "taper", tipMult = 2,
		look = { skin = { 255, 220, 185 }, hair = { 240, 220, 150 }, eyes = { 60, 120, 200 }, shirt = { 245, 245, 245 }, scale = { 1.0, 1.08, 1.0 } },
		intro = "Sir Reginald Fluffington the Third. I once tipped a barber with a pony. Impress me.",
		beats = {
			"I've a gala tonight. The Queen of Somewhere will be there. Or her cousin.",
			"I bought a yacht. Then another yacht to carry the first yacht.",
			"My butler says you're 'rather good'. He has never said that about anything.",
			"I've had my portrait painted. The artist painted you in the background.",
			"I'm naming my new racehorse after you. It's very fast and slightly floppy.",
		},
		back = { "The usual. Perfection, please.", "I have forty minutes and infinite standards." },
		fond = "My personal barber. I've told the Duke he can't have you.",
		slapped = "You struck a Fluffington. My lawyers are... deliberating. Tread carefully.",
		botched = "My last {style} was an outrage. The gala photographers wept. Correct it.",
		good = { "Magnificent! Have a pony. Figuratively.", "Splendid. You may bask in my approval." },
		bad = { "I shall wear a top hat. Indoors. Forever.", "Hmph. The pony stays with me." },
	},
	{
		id = "zoltara", name = "Madame Zoltara", personality = "chatty", minServed = 16, style = "curtains", seed = 155,
		look = { skin = { 170, 115, 75 }, hair = { 150, 60, 200 }, eyes = { 40, 40, 40 }, shirt = { 255, 210, 60 }, scale = { 1.02, 1.0, 1.05 } },
		intro = "Madame Zoltara sees all. I saw this haircut in a dream. You did it. Slightly better.",
		beats = {
			"I foresee... a customer with a moustache. Or a very fuzzy upper lip.",
			"The cards say you will find a lost sock. Check the towel bin.",
			"The crystal ball shows you... slapping someone. Don't. Prove it wrong.",
			"I see great fortune in your future. Mostly tips. Some coins under the chair.",
			"The spirits say we are friends now. The spirits are rarely wrong. Mostly about lottery numbers.",
		},
		back = { "I knew you'd be free. I always know.", "The stars sent me. Also the bus." },
		fond = "The spirits and I agree: you're the best barber in this dimension.",
		slapped = "I did not foresee the slap last time. That is extremely rare. And rude.",
		botched = "The spirits laughed at my {style}. Spirits should not laugh. Fix it.",
		good = { "The spirits approve!", "Just as I foresaw. Mostly." },
		bad = { "The spirits are... giggling.", "I foresee a hat in my near future." },
	},
	{
		id = "brick", name = "Brick McFlex", personality = "ticklish", minServed = 20, style = "mohawk",
		look = { skin = { 120, 80, 50 }, hair = { 35, 25, 20 }, eyes = { 70, 45, 25 }, shirt = { 255, 150, 60 }, scale = { 1.12, 1.0, 1.08 } },
		intro = "BRICK McFLEX. I bench press sofas. Also I'm extremely ticklish. Hee. Don't.",
		beats = {
			"I benched a sofa today. My aunt was still on it. She's fine. She loved it.",
			"My hair is a muscle too. Train it. Hee hee, not the ears!",
			"I'm in a flexing contest. Judges score the hair. And the ears. Hee!",
			"I WON THE FLEX-OFF. I thanked you in my speech. And my protein shake.",
			"I'm opening a gym called Brick House. Free membership for you. Lifetime.",
		},
		back = { "BRICK IS BACK. Gently, please. Hee.", "Make me look strong. And not tickle me." },
		fond = "My spotter! My barber! My bro! Hee hee, careful with the ears!",
		slapped = "You slapped Brick. Brick felt it. Brick is sensitive inside.",
		botched = "My {style} lost me a flexing contest. Brick needs a fix.",
		good = { "BEAST MODE HAIR!", "I look like a protein shake commercial!" },
		bad = { "Brick is... sad. Hee... no, just sad.", "My muscles are embarrassed." },
	},
	{
		id = "noodleman", name = "Professor Noodleman", personality = "chatty", minServed = 26, style = "highfade",
		look = { skin = { 180, 230, 140 }, hair = { 240, 240, 240 }, eyes = { 60, 150, 80 }, shirt = { 90, 220, 140 }, scale = { 0.92, 1.06, 0.95 } },
		intro = "Professor Noodleman, hair science. I drink my own growth tonic. Mostly safe.",
		beats = {
			"My tonic worked! Mostly on my eyebrows. They're very long now.",
			"New formula! It smells like soup. That's how you know it's science.",
			"I tested the tonic on my cat. Now he's a very fluffy cloud.",
			"My research says your haircuts cause 40% more smiling. I made a graph.",
			"I won the Golden Comb Prize! I cited you in my paper. Footnote seven.",
		},
		back = { "For science! Cut it all, it'll grow back by Tuesday.", "Experiment forty-two: another haircut." },
		fond = "My favourite lab partner. You may call me Noodle. Only you.",
		slapped = "Your slap last time registered 4.2 on my slap-o-meter. Data noted.",
		botched = "My tonic regrew your {style}. All of it. The bad parts too. Please fix.",
		good = { "Fascinating! Peer-reviewed perfection.", "This haircut is statistically excellent." },
		bad = { "Hmm. Back to the lab.", "The data is... disappointing." },
	},
	{
		id = "stranger", name = "The Tall Stranger", personality = "vip", minServed = 34, style = "burstfade", tipMult = 1.5,
		look = { skin = { 240, 195, 150 }, hair = { 90, 55, 30 }, eyes = { 40, 40, 40 }, shirt = { 70, 70, 80 }, scale = { 0.95, 1.08, 0.95 } },
		intro = "Greetings. I am one regular-sized adult man. Please do not look below my coat.",
		beats = {
			"I am doing adult things today. Taxes. Coffee. Taxes again.",
			"My coat is wobbling because I am cold. Not because of reasons.",
			"Hey! Stop wiggling! ...I said that to my knees. Normal adult knees.",
			"*whisper* He's onto us. *whisper* No he's not, act natural!",
			"Fine. We're three kids in a coat. We saved our allowance for this. Worth it.",
		},
		back = { "One haircut for this single tall gentleman.", "We... I would like the usual." },
		fond = "We voted. You're our favourite grown-up. It was unanimous. Three to nothing.",
		slapped = "You slapped us. Me. You slapped me. Singular. Ow, times three.",
		botched = "Our mum saw my {style}. We were grounded. Please fix it.",
		good = { "Whoa! We look so cool! I mean... I do.", "Excellent. Very adult. High five! ...Three high fives." },
		bad = { "Our mum is going to ask questions.", "We are... disappointed. I am. Singular." },
	},
}
M.REG_BY_ID = {}
for i, r in M.REGULARS do
	r.index = i
	M.REG_BY_ID[r.id] = r
end

-- Fixed look seed per regular (string hash of the id), so they look the same every visit.
function M.lookSeed(reg): number
	if reg.seed then
		return reg.seed
	end
	local h = 7
	for i = 1, #reg.id do
		h = (h * 31 + string.byte(reg.id, i)) % 1000003
	end
	return h + 1
end

function M.look(reg)
	local l = reg.look
	local function c(t)
		return Color3.fromRGB(t[1], t[2], t[3])
	end
	return { skin = c(l.skin), hair = c(l.hair), eyes = c(l.eyes), shirt = c(l.shirt), scale = Vector3.new(l.scale[1], l.scale[2], l.scale[3]) }
end

-- Any regular whose timer was in the red (rec.walked) opens the next visit with one of these.
M.WALKED = {
	"Last time I waited so long my coffee grew a beard. Quicker today?",
	"I brought a book this time. A long one.",
	"Round two. Last time my timer hit the red.",
}

-- What the regular remembers: "intro" | "slapped" | "walked" | "botched" | "beat" | "finale" | "fond" | "back".
function M.visitKind(reg, rec)
	if not rec or rec.visits == 0 then
		return "intro"
	elseif rec.slaps > 0 then
		return "slapped"
	elseif rec.walked then
		return "walked"
	elseif rec.stars > 0 and rec.stars <= 2 then
		return "botched"
	elseif reg.beats[rec.beat + 1] then
		return if reg.finale and rec.beat + 1 == #reg.beats then "finale" else "beat"
	elseif rec.hearts >= M.BEST_FRIEND - 1 then
		return "fond"
	end
	return "back"
end

local function fill(text: string, rec, other: string?): string
	local style = rec and rec.style and Orders.STYLES[rec.style]
	text = string.gsub(text, "{style}", style or "haircut")
	text = string.gsub(text, "{other}", other or "the mailman")
	return text
end

function M.arrivalLine(reg, rec, kind, rng, other)
	local text
	if kind == "intro" then
		text = reg.intro
	elseif kind == "beat" or kind == "finale" then
		text = reg.beats[rec.beat + 1]
	elseif kind == "back" then
		text = pick(rng, reg.back)
	elseif kind == "walked" then
		text = pick(rng, M.WALKED)
	else
		text = reg[kind]
	end
	return fill(text, rec, other)
end

function M.reactionLine(reg, stars: number, slaps: number, rng, other)
	local text = if stars >= 4 then pick(rng, reg.good) elseif stars <= 2 then pick(rng, reg.bad) else pick(rng, reg.back)
	if slaps > 0 and stars >= 3 then
		text ..= " But the slap? I'll remember that."
	end
	return fill(text, nil, other)
end

-- The big day: the boldest cut and one face job the salon can do (before the face wash: the cut alone). has = {[style or service kind] = true}.
function M.finaleOrder(reg, order, has)
	local style = "trim"
	for _, s in reg.finale.styles do
		if has[s] then
			style = s
			break
		end
	end
	order.services = { { kind = "haircut", style = style, label = Orders.STYLES[style] } }
	if has.makeup then
		table.insert(order.services, { kind = "makeup", style = "lips", color = 1, label = "War Paint: Cherry" })
	elseif has.wash then
		table.insert(order.services, { kind = "wash", label = Orders.KIND_LABEL.wash })
	end
	order.price = 120 -- prize money: about two good customers
	order.patience = math.max(order.patience or 0, 170)
	order.finale = true
end

-- What a regular says after the big day, and the cover headline (nil under 3 stars: no cover). First place takes 4 stars.
function M.finaleText(reg, stars: number): (string, string?)
	local f = reg.finale
	if stars >= 4 then
		return f.good, f.head
	elseif stars == 3 then
		return f.ok, f.okHead
	end
	return f.bad, nil
end

-- The spoken request: "Today: a proper Mohawk and Face Wash."
function M.requestText(order, fix: boolean?): string
	local bits = {}
	for _, s in order.services do
		table.insert(bits, if s.kind == "haircut" and fix then "a proper " .. s.label else s.label)
	end
	if #bits == 0 then
		return ""
	end
	local list = bits[1]
	if #bits > 1 then
		list = table.concat(bits, ", ", 1, #bits - 1) .. " and " .. bits[#bits]
	end
	return "Today: " .. list .. "."
end

-- Picks an eligible regular (served enough customers, not already in a chair). Grudges come back first.
function M.pickRegular(rng, meta, served: number, busy)
	local pool, total = {}, 0
	for _, r in M.REGULARS do
		if served >= r.minServed and not busy[r.id] and (r.id ~= meta.lastReg or #M.REGULARS == 1) then
			local rec = meta.regs[r.id]
			local w = 1
			if rec and rec.visits > 0 then
				w = if rec.slaps > 0 or rec.walked or (rec.stars > 0 and rec.stars <= 2) then 3 else 2
			end
			total += w
			table.insert(pool, { r, w })
		end
	end
	if total == 0 then
		return nil
	end
	local x = rng:NextNumber() * total
	for _, e in pool do
		x -= e[2]
		if x <= 0 then
			return e[1]
		end
	end
	return pool[#pool][1]
end

-- Who is sure to walk in next: Granny Gertrude as the third customer ever, then anyone whose booked day has come.
function M.expected(meta, served: number, day: number)
	if served >= 2 and not meta.regs.gertrude then
		return M.REG_BY_ID.gertrude, false
	end
	for _, r in M.REGULARS do
		local rec = meta.regs[r.id]
		if rec and rec.appt and rec.appt <= day then
			return r, true
		end
	end
	return nil, false
end

-- Next booking for the title screen: regular, days from today (0 = today). nil if nobody booked.
function M.nextBooking(meta, day: number)
	local best, bd
	for _, r in M.REGULARS do
		local rec = type(meta) == "table" and type(meta.regs) == "table" and meta.regs[r.id]
		if rec and rec.appt and (not bd or rec.appt < bd) then
			best, bd = r, rec.appt
		end
	end
	return best, if bd then math.max(0, bd - day) else nil
end

function M.bookedText(days: number): string
	return if days == 0 then "is booked today" elseif days == 1 then "comes tomorrow" else "comes back soon"
end

-- Updates the regular's record after a visit; returns the heart change.
-- info = {stars, slaps, style = haircut style or nil, hair = encoded hair or nil, kind = visitKind, cover = finale photo data}
-- waited = rung in the red: costs a heart and is remembered.
function M.recordVisit(meta, reg, info)
	local rec = meta.regs[reg.id]
	local first = not rec
	if first then
		rec = { hearts = M.HEARTS_START, visits = 0, beat = 0, slaps = 0, stars = 0, best = 0 }
		meta.regs[reg.id] = rec
	end
	local before = rec.hearts
	rec.visits += 1
	rec.slaps = math.min(info.slaps, 99)
	meta.lastReg = reg.id
	rec.walked = info.waited or nil
	local delta = ({ -2, -1, 0, 1, 2 })[math.clamp(info.stars, 1, 5)] - math.min(info.slaps, 3) - (if info.waited then 1 else 0)
	if (info.kind == "slapped" or info.kind == "botched" or info.kind == "walked") and info.stars >= 4 and info.slaps == 0 and not info.waited then
		delta += 1 -- forgiven
	end
	if info.kind == "beat" or (info.kind == "finale" and info.stars >= 3) then -- a lost race is run again
		rec.beat += 1
	end
	rec.cover = info.cover or rec.cover
	rec.hearts = math.clamp(rec.hearts + delta, 0, M.HEARTS_MAX)
	rec.stars = info.stars
	rec.best = math.max(rec.best, info.stars)
	rec.style = info.style or rec.style
	rec.appt = if info.day and info.stars >= 3 and info.slaps == 0 then info.day + 1 else nil -- booked for tomorrow
	rec.hair = info.hair -- nil = no cut this time, so it has all grown back
	return rec.hearts - before, first
end

-- A cover is kept as numbers (hair lengths before and after, style, lipstick, stars) and photographed again when looked at.
function M.cleanCover(c)
	local function digits(s)
		return type(s) == "string" and #s > 0 and #s <= 8000 and not string.find(s, "%D")
	end
	if type(c) ~= "table" or not digits(c.before) or not digits(c.after) or type(c.style) ~= "string" or not Orders.STYLES[c.style] then
		return nil
	end
	return { before = c.before, after = c.after, style = c.style, lips = c.lips == true, stars = if type(c.stars) == "number" and c.stars >= 3 and c.stars <= 5 then math.floor(c.stars) else 3 }
end

function M.friendBonus(price: number, hearts: number, reg): number
	return math.floor(price * 0.04 * math.max(hearts, 0) * (reg.tipMult or 1))
end

-- Hair lengths <-> digit string (one char per scalp cell, 0..9).
function M.encodeHair(hair): string
	local t = table.create(#hair)
	for i, h in hair do
		t[i] = string.char(48 + math.clamp(math.floor(h * 9 + 0.5), 0, 9))
	end
	return table.concat(t)
end

function M.decodeHair(s, n: number)
	if type(s) ~= "string" or #s ~= n or n == 0 or string.find(s, "%D") then
		return nil
	end
	local t = table.create(n)
	for i = 1, n do
		t[i] = (string.byte(s, i) - 48) / 9
	end
	return t
end

-- Last cut grown back, but never shorter than today's target (so the order stays doable).
function M.regrow(old, targets, growth: number)
	local out = table.create(#old)
	for i, h in old do
		out[i] = math.min(1, math.max(h + growth, targets[i] or 1))
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- Collection book. Entry level: 1 = collected, 2 = gold.
M.PERSONALITY_LABEL = { chill = "Chill", ticklish = "Ticklish", sleepy = "Sleepy", chatty = "Chatty", vip = "VIP" }
M.BOOK = {}
do
	local regs, styles, kinds, moods = {}, {}, {}, {}
	for _, r in M.REGULARS do
		table.insert(regs, { id = "reg_" .. r.id, name = r.name })
	end
	for _, u in Config.UNLOCKS do
		for _, s in u.services do
			if Orders.STYLES[s] then
				table.insert(styles, { id = "style_" .. s, name = Orders.STYLES[s] })
			end
		end
	end
	for _, k in Orders.KINDS do
		if k ~= "haircut" then
			table.insert(kinds, { id = "kind_" .. k, name = Orders.KIND_LABEL[k] or "Makeup" })
		end
	end
	for _, p in { "chill", "ticklish", "sleepy", "chatty", "vip" } do
		table.insert(moods, { id = "mood_" .. p, name = M.PERSONALITY_LABEL[p] .. " customer" })
	end
	M.BOOK = {
		{ id = "regulars", name = "Regulars", gold = "Best friends with", entries = regs, reward = { cash = 200, item = "glove_gold" }, goldReward = { cash = 600, item = "ring_crown_solitaire" } },
		{ id = "styles", name = "Haircuts", gold = "90+ score", entries = styles, reward = { cash = 120, item = "pattern_rainbow" }, goldReward = { cash = 500, item = "tool_golden" } },
		{ id = "treatments", name = "Treatments", gold = "90+ score", entries = kinds, reward = { cash = 150, item = "glove_rose" }, goldReward = { cash = 600, item = "tool_galaxy" } },
		{ id = "customers", name = "Customer Types", gold = "5 stars", entries = moods, reward = { cash = 60, item = "glove_holo" }, goldReward = { cash = 200, item = "pattern_hearts" } },
	}
end
M.ENTRY = {}
for _, page in M.BOOK do
	for _, e in page.entries do
		M.ENTRY[e.id] = e
	end
end

function M.bookMark(meta, id: string, level: number): boolean
	if not M.ENTRY[id] or level < 1 then
		return false
	end
	local have = meta.book[id] or 0
	if level > have then
		meta.book[id] = math.min(level, 2)
		return true
	end
	return false
end

function M.bookCount(meta, page, level: number): number
	local n = 0
	for _, e in page.entries do
		if (meta.book[e.id] or 0) >= level then
			n += 1
		end
	end
	return n
end

-- Newly finished pages: marks them paid and returns {{page, gold, cash, item}}. Caller pays out.
function M.bookRewards(meta)
	local out = {}
	for _, page in M.BOOK do
		for level = 1, 2 do
			local key = page.id .. level
			if not meta.paid[key] and M.bookCount(meta, page, level) == #page.entries then
				meta.paid[key] = true
				local r = if level == 2 then page.goldReward else page.reward
				table.insert(out, { page = page, gold = level == 2, cash = r.cash, item = r.item })
			end
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- Goals. stat = key in the visit stats table; style/kind goals add ":param".
M.GOAL_TEXT = {
	serve = "Serve %d customers", stars = "Earn %d stars", five = "Get %d five-star reviews", regular = "Serve %d regulars",
	gentle = "Finish %d customers without a slap", cash = "Earn $%d", style = "Nail %d %s cuts", kind = "Do %d great %s",
	water = "Hydrate %d thirsty customers", hearts = "Win %d hearts from regulars", book = "Add %d book stamps",
}
-- {kind, target, reward, needs = unlock id or nil}
M.DAILY = {
	{ "serve", 5, 40 }, { "stars", 15, 50 }, { "five", 2, 60 }, { "regular", 2, 50 }, { "gentle", 4, 40 },
	{ "cash", 200, 50 }, { "style", 2, 60 }, { "kind", 3, 60, "wash" }, { "water", 2, 40, "cooler" }, { "hearts", 3, 50 },
}
M.WEEKLY = {
	{ "serve", 40, 300 }, { "stars", 120, 350 }, { "five", 15, 400 }, { "regular", 10, 350 }, { "hearts", 15, 350 },
	{ "book", 10, 300 }, { "cash", 2000, 400 }, { "gentle", 30, 300 },
}
M.DAILY_COUNT, M.WEEKLY_COUNT = 3, 3
M.GOAL_PAY = { 0.25, 0.5, 0.75, 1 } -- by shop tier: a $300 weekly in the garage bought the next three unlocks at once
M.STREAK_BONUS = 25 -- per streak day, capped at 7 days

function M.dayOf(t: number): number
	return t // 86400
end
function M.weekOf(day: number): number
	return (day + 3) // 7 -- weeks start on Monday (day 0 was a Thursday)
end

-- The title screen's all-time boards, from shared/Stylist.stats: each is one whole number, bigger is better.
M.RATING_MIN = 50 -- customers before a rating counts, or one lucky 5 stars would lead for ever
function M.boardScores(stats)
	local served = math.floor(stats.served)
	return {
		time = math.floor(stats.time),
		earned = math.floor(stats.earned),
		served = served,
		-- the average to two places; equal averages go to whoever served more
		rating = if served >= M.RATING_MIN then math.floor(stats.stars / served * 100 + 0.5) * 1000000 + math.min(served, 999999) else nil,
	}
end
function M.boardRating(score: number): (number, number) -- average stars, customers
	return score // 1000000 / 100, score % 1000000
end

local function goalStat(g): string
	return if g.k == "style" or g.k == "kind" then g.k .. ":" .. g.p else g.k
end

function M.goalText(g): string
	if g.k == "style" then
		return string.format(M.GOAL_TEXT.style, g.n, Orders.STYLES[g.p] or g.p)
	elseif g.k == "kind" then
		return string.format(M.GOAL_TEXT.kind, g.n, Orders.KIND_LABEL[g.p] or g.p)
	end
	return string.format(M.GOAL_TEXT[g.k] or "%d", g.n)
end

-- Deterministic per period (same goals for everyone with the same unlocks).
-- off: switched-off services (Config.SWITCHES); no goal is about those.
function M.makeGoals(pool, count: number, seed: number, unlocked, off)
	local rng = Random.new(seed)
	local pay = M.GOAL_PAY[Config.tierFor(unlocked)]
	local styles, kinds = {}, {}
	for _, u in Config.UNLOCKS do
		if unlocked[u.id] or u.price == 0 then
			for _, s in u.services do
				if Orders.STYLES[s] then
					table.insert(styles, s)
				elseif Orders.KIND_LABEL[s] and not (off and off[s]) then
					table.insert(kinds, s)
				end
			end
		end
	end
	local options = {}
	for _, d in pool do
		if (not d[4] or unlocked[d[4]]) and (d[1] ~= "kind" or #kinds > 0) and (d[1] ~= "style" or #styles > 0) then
			table.insert(options, d)
		end
	end
	local out = {}
	for _ = 1, math.min(count, #options) do
		local d = table.remove(options, rng:NextInteger(1, #options))
		local p = if d[1] == "style" then pick(rng, styles) elseif d[1] == "kind" then pick(rng, kinds) else ""
		table.insert(out, { k = d[1], p = p, n = d[2], c = 0, r = math.max(5, math.floor(d[3] * pay / 5 + 0.5) * 5), done = false })
	end
	return out
end

-- New goals when the day/week changed. One that is under way for a service switched off meanwhile becomes a face wash (every salon
-- with "kind" goals has that).
function M.refresh(meta, day: number, unlocked, off)
	if meta.daily.day ~= day then
		meta.daily = { day = day, goals = M.makeGoals(M.DAILY, M.DAILY_COUNT, day, unlocked, off) }
	end
	local week = M.weekOf(day)
	if meta.weekly.week ~= week then
		meta.weekly = { week = week, goals = M.makeGoals(M.WEEKLY, M.WEEKLY_COUNT, week * 7919, unlocked, off) }
	end
	for _, g in if off then meta.daily.goals else {} do
		if g.k == "kind" and off[g.p] and not g.done then
			g.p = "wash"
		end
	end
end

-- What one finished customer adds to goals and the book; an unpaid visit adds nothing.
-- Returns stats {goal key = amount}, stamps {{entry id, level}} and the style that was cut.
function M.visitStats(order, state, result, regular: boolean)
	local stats, stamps, cutStyle = {}, {}, nil
	for _, s in order.services do
		if s.kind == "haircut" then
			cutStyle = s.style
		end
	end
	if result.unpaid then
		return stats, stamps, cutStyle
	end
	local slaps = state.slaps or 0
	stats = {
		serve = 1, stars = result.stars, five = if result.stars == 5 then 1 else 0, gentle = if slaps == 0 then 1 else 0,
		cash = result.cash, regular = if regular then 1 else 0, water = if order.thirsty and state.watered then 1 else 0,
	}
	for i, s in order.services do
		local step = result.steps[i]
		local level = if step and step.score >= 90 then 2 elseif step and step.score >= 60 then 1 else 0
		if level > 0 then
			local key = if s.kind == "haircut" then "style:" .. s.style else "kind:" .. s.kind
			stats[key] = (stats[key] or 0) + 1
			table.insert(stamps, { if s.kind == "haircut" then "style_" .. s.style else "kind_" .. s.kind, level })
		end
	end
	if result.stars >= 3 then
		table.insert(stamps, { "mood_" .. order.personality, if result.stars == 5 then 2 else 1 })
	end
	return stats, stamps, cutStyle
end

-- Adds visit stats to goals; returns newly completed goals {{goal, weekly}}. Caller pays g.r.
function M.progress(meta, stats)
	local done = {}
	for _, set in { { meta.daily.goals, false }, { meta.weekly.goals, true } } do
		for _, g in set[1] do
			if not g.done then
				local add = stats[goalStat(g)]
				if type(add) == "number" and add > 0 then
					g.c = math.min(g.n, g.c + math.floor(add))
					if g.c >= g.n then
						g.done = true
						table.insert(done, { goal = g, weekly = set[2] })
					end
				end
			end
		end
	end
	return done
end

-- Streak = consecutive days with every daily goal done. Returns the bonus cash when today completes it, else 0.
function M.updateStreak(meta, day: number): number
	local s = meta.streak
	if s.last == day or #meta.daily.goals == 0 then
		return 0
	end
	for _, g in meta.daily.goals do
		if not g.done then
			return 0
		end
	end
	s.n = if s.last == day - 1 then s.n + 1 else 1
	s.last = day
	s.best = math.max(s.best, s.n)
	return M.STREAK_BONUS * math.min(s.n, 7)
end

function M.streakNow(meta, day: number): number
	return if meta.streak.last >= day - 1 then meta.streak.n else 0
end

----------------------------------------------------------------------------------------------------
-- Cosmetics, bought with salon cash, each at its own price (nothing random: cash can be bought for Robux). price 0 = owned by default; book = only from that book page.
-- pass = comes with that pass or pack (Config.PASSES, Config.STARTER), whatever slot is open, and is not for sale here: who owns it is asked of
-- server/Passes, never kept in the save. Such a glove has a pattern of its own (kind, accent) instead of the one worn.
-- glove: base colour, or a bare hand (skin = true: no pattern on it). pattern: accent drawn over the glove (base overrides the glove
-- colour). tool: tool skin (a, b = dark/light ramp). Jewellery (JewelryList) takes places on a hand instead of a slot: equip.wristR,
-- fingerR, wristL and fingerL hold ids or nothing, a piece that takes two places stands in both. One piece a place, on either hand;
-- the Jewelry Box pass fills both hands.
M.PLACES = { "wrist", "finger" }
M.SLOTS = { "glove", "pattern", "tool", "wristR", "fingerR", "wristL", "fingerL" }
M.ITEMS = {
	{ id = "glove_lilac", slot = "glove", name = "Classic Lilac", price = 0, rgb = { 154, 123, 255 } },
	{ id = "glove_bubblegum", slot = "glove", name = "Bubblegum", price = 80, rgb = { 255, 130, 190 } },
	{ id = "glove_mint", slot = "glove", name = "Mint", price = 80, rgb = { 120, 230, 180 } },
	{ id = "glove_sunny", slot = "glove", name = "Sunny", price = 120, rgb = { 255, 215, 70 } },
	{ id = "glove_tomato", slot = "glove", name = "Tomato", price = 120, rgb = { 240, 80, 60 } },
	{ id = "glove_snow", slot = "glove", name = "Snow", price = 180, rgb = { 245, 245, 250 } },
	{ id = "glove_midnight", slot = "glove", name = "Midnight", price = 220, rgb = { 45, 45, 80 } },
	{ id = "glove_lagoon", slot = "glove", name = "Lagoon", price = 100, rgb = { 14, 145, 143 } },
	{ id = "glove_apricot", slot = "glove", name = "Apricot", price = 120, rgb = { 255, 162, 107 } },
	{ id = "glove_blue_soda", slot = "glove", name = "Blue Soda", price = 160, rgb = { 72, 124, 222 } },
	{ id = "glove_mulberry", slot = "glove", name = "Mulberry", price = 180, rgb = { 143, 57, 119 } },
	{ id = "glove_cactus", slot = "glove", name = "Cactus", price = 150, rgb = { 88, 149, 60 } },
	{ id = "glove_lemon_ice", slot = "glove", name = "Lemon Ice", price = 140, rgb = { 240, 249, 153 } },
	{ id = "glove_currant", slot = "glove", name = "Currant", price = 180, rgb = { 189, 44, 85 } },
	{ id = "glove_gold", slot = "glove", name = "Regulars' Gold", book = "regulars", rgb = { 235, 185, 45 } },
	{ id = "glove_holo", slot = "glove", name = "Holo Pearl", book = "customers", rgb = { 210, 235, 255 } },
	{ id = "glove_rose", slot = "glove", name = "Spa Rose", book = "treatments", rgb = { 255, 170, 190 } },
	{ id = "glove_staff", slot = "glove", name = "Staff Stripes", staff = true, rgb = { 16, 92, 104 }, kind = "barber", accent = { 255, 198, 65 }, accent2 = { 125, 239, 213 } },

	{ id = "glove_barber", slot = "glove", name = "Barber Pole", pass = "starterPack", rgb = { 250, 248, 244 }, kind = "barber", accent = { 214, 48, 58 }, accent2 = { 44, 84, 176 } },
	{ id = "pair_polka", slot = "glove", name = "Polka Pals", pass = "matchingGloves", rgb = { 255, 112, 98 }, kind = "polka", accent = { 255, 244, 214 } },
	{ id = "pair_twinkle", slot = "glove", name = "Twinkle Twins", pass = "matchingGloves", rgb = { 38, 52, 112 }, kind = "sparkle", accent = { 255, 214, 92 } },
	{ id = "pair_checker", slot = "glove", name = "Two of a Kind", pass = "matchingGloves", rgb = { 126, 226, 192 }, kind = "checker", accent = { 32, 92, 104 } },

	{ id = "pattern_none", slot = "pattern", name = "Plain", price = 0 },
	{ id = "pattern_stripes", slot = "pattern", name = "Candy Stripes", price = 150, kind = "stripes", accent = { 255, 255, 255 } },
	{ id = "pattern_polka", slot = "pattern", name = "Polka Dots", price = 180, kind = "polka", accent = { 255, 255, 255 } },
	{ id = "pattern_checker", slot = "pattern", name = "Checkerboard", price = 240, kind = "checker", accent = { 30, 30, 40 } },
	{ id = "pattern_flames", slot = "pattern", name = "Hot Rod Flames", price = 380, kind = "flames", accent = { 255, 140, 30 } },
	{ id = "pattern_galaxy", slot = "pattern", name = "Galaxy", price = 520, kind = "sparkle", base = { 40, 25, 90 }, accent = { 255, 255, 255 } },
	{ id = "pattern_rainbow", slot = "pattern", name = "Rainbow Fingers", book = "styles", kind = "rainbow" },
	{ id = "pattern_hearts", slot = "pattern", name = "Lovestruck", book = "customers", kind = "polka", base = { 255, 120, 170 }, accent = { 220, 20, 70 } },

	{ id = "tool_classic", slot = "tool", name = "Classic", price = 0 },
	{ id = "tool_chrome", slot = "tool", name = "Chrome", price = 250, a = { 90, 95, 110 }, b = { 235, 240, 250 }, material = "Metal" },
	{ id = "tool_bubblegum", slot = "tool", name = "Bubblegum", price = 300, a = { 200, 60, 140 }, b = { 255, 190, 225 } },
	{ id = "tool_wood", slot = "tool", name = "Hand-Carved Wood", price = 450, a = { 95, 55, 30 }, b = { 210, 160, 105 }, material = "Wood" },
	{ id = "tool_golden", slot = "tool", name = "Solid Gold", book = "styles", a = { 150, 100, 20 }, b = { 255, 225, 110 }, material = "Foil" },
	{ id = "tool_galaxy", slot = "tool", name = "Galaxy", book = "treatments", a = { 25, 15, 70 }, b = { 150, 110, 255 }, material = "Glass" },
}
for i, hex in {
	"FFE7DA", "FADCC2", "F7CBB9", "EBBE96", "E7A987", "C99779", "B78164", "A66D52",
	"925B42", "805041", "6C4436", "59372F", "492F2A", "382423", "2F1D1B", "23181A",
} do -- everybody's hands: free
	local rgb = {}
	for k = 1, 5, 2 do
		table.insert(rgb, tonumber(string.sub(hex, k, k + 1), 16))
	end
	table.insert(M.ITEMS, { id = string.format("skin_%02d", i), slot = "glove", name = string.format("Tone %02d", i), price = 0, rgb = rgb, skin = true })
end
local BOOK_JEWELRY = { ring_crown_solitaire = "regulars" } -- a book page's reward is not for sale
for _, it in JewelryList do
	it = table.clone(it)
	it.book = BOOK_JEWELRY[it.id]
	table.insert(M.ITEMS, it)
end
M.ITEM_BY_ID = {}
M.PAIRS = {} -- the designs of the matching gloves
M.DEFAULT_EQUIP = {} -- the first free thing of each slot; no jewellery
for _, it in M.ITEMS do
	M.ITEM_BY_ID[it.id] = it
	if it.pass == "matchingGloves" then
		table.insert(M.PAIRS, it.id)
	end
	if it.price == 0 and not it.occupies then
		M.DEFAULT_EQUIP[it.slot] = M.DEFAULT_EQUIP[it.slot] or it.id
	end
end

function M.owns(meta, id: string): boolean
	local it = M.ITEM_BY_ID[id]
	return it ~= nil and not it.staff and (it.price == 0 or meta.owned[id] == true)
end

-- served = customers so far: jewellery comes in as the salon gets known. -> ok, message, price (refused: the cash that is missing, 0 if it is something else)
function M.canBuy(meta, cash: number, id, served: number?): (boolean, string, number)
	local it = type(id) == "string" and M.ITEM_BY_ID[id]
	if not it then
		return false, "Unknown item", 0
	end
	if M.owns(meta, id) then
		return false, "Already yours", 0
	end
	if it.pass or it.staff then
		return false, "Not for salon cash", 0
	end
	if it.book then
		return false, "Finish the book page to earn this", 0
	end
	if (it.served or 0) > (served or 0) then
		return false, "In stock once you have served " .. it.served .. " customers", 0
	end
	if cash < it.price then
		return false, "Need $" .. (it.price - cash) .. " more", it.price - cash
	end
	return true, "Bought " .. it.name .. "!", it.price
end

-- Takes the piece at `key` ("wristL") off, from every place it takes on that hand.
function M.takeOff(equip, key: string)
	local it = M.ITEM_BY_ID[equip[key]]
	for _, place in if it then it.occupies else {} do
		equip[place .. string.sub(key, -1)] = nil
	end
end

-- Puts a piece on one hand; what was in its places comes off. box = owns the Jewelry Box: without it the other hand gives the place up too.
function M.wear(equip, id: string, left: boolean, box: boolean)
	local it = M.ITEM_BY_ID[id]
	local hand, other = if left then "L" else "R", if left then "R" else "L"
	for _, place in it.occupies do
		M.takeOff(equip, place .. hand)
		if not box then
			M.takeOff(equip, place .. other)
		end
	end
	for _, place in it.occupies do
		equip[place .. hand] = id
	end
end

-- For somebody without the Jewelry Box: a place filled on both hands keeps the right one. -> whether anything came off
function M.oneHand(equip): boolean
	local cut = false
	for _, place in M.PLACES do
		if equip[place .. "R"] and equip[place .. "L"] then
			M.takeOff(equip, place .. "L")
			cut = true
		end
	end
	return cut
end

-- What somebody wears as one string (the MetaEquip attribute), and back. Whatever the text says, the result can be worn.
function M.equipString(meta): string
	local t = {}
	for i, s in M.SLOTS do
		t[i] = meta.equip[s] or M.DEFAULT_EQUIP[s] or ""
	end
	if meta.pickedLilac and meta.equip.glove == M.DEFAULT_EQUIP.glove then
		table.insert(t, "picked")
	end
	return table.concat(t, ",")
end

-- What they wear with a borrowed glove on (server/PairGloves); nil = nothing borrowed. The outfit itself stays as it is.
function M.lent(meta, id: string?)
	local it = id and M.ITEM_BY_ID[id]
	if not it or it.slot ~= "glove" then
		return meta
	end
	local equip = table.clone(meta.equip)
	equip.glove = id
	return { equip = equip }
end

-- Saved preferences don't confer membership. A borrowed pair still covers the stylist's own choice.
function M.dressed(meta, borrowed, staff)
	if not borrowed and meta.equip.glove == "glove_staff" and staff ~= true then
		return M.lent(meta, M.DEFAULT_EQUIP.glove)
	end
	return M.lent(meta, borrowed)
end

-- ids[slot] -> a clean equip table. may(id) = is this one allowed (nil: all are).
local function cleanEquip(ids, may: ((string) -> boolean)?)
	local equip = table.clone(M.DEFAULT_EQUIP)
	for _, s in M.SLOTS do
		local id = ids[s]
		local it = type(id) == "string" and M.ITEM_BY_ID[id]
		if not it or (may and not may(id)) then
			continue
		elseif it.occupies then
			if table.find(it.occupies, (string.sub(s, 1, -2))) then
				M.wear(equip, id, string.sub(s, -1) == "L", true)
			end
		elseif it.slot == s then
			equip[s] = id
		end
	end
	return equip
end
function M.parseEquip(text: string)
	local ids, list = {}, string.split(text, ",")
	for i, s in M.SLOTS do
		ids[s] = list[i]
	end
	return cleanEquip(ids)
end

-- The four seats come from Room. These are display colours only, never shop items or unlocks.
local PARTNER_RGB = { { 39, 204, 185 }, { 255, 143, 76 }, { 77, 175, 255 }, { 247, 103, 149 } }
function M.partnerEquip(text: string, seat: number)
	local equip = M.parseEquip(text)
	local automatic = equip.glove == M.DEFAULT_EQUIP.glove and not string.match(text, ",picked$")
	return equip, if automatic then PARTNER_RGB[seat] else nil
end

----------------------------------------------------------------------------------------------------
-- Persistence: build a clean meta from anything (old saves, garbage, nil).
function M.new()
	return {
		regs = {}, book = {}, paid = {}, owned = {}, equip = table.clone(M.DEFAULT_EQUIP),
		daily = { day = -1, goals = {} }, weekly = { week = -1, goals = {} },
		streak = { n = 0, last = -10, best = 0 }, lastReg = nil,
		grudges = {}, -- slapped walk-ins who come back in a helmet (ReactionRules.addGrudge; Reactions.luau reads it)
	}
end

local function int(x, lo: number, hi: number, default: number): number
	if type(x) ~= "number" or x ~= x then
		return default
	end
	return math.clamp(math.floor(x), lo, hi)
end

local GOAL_KINDS = M.GOAL_TEXT
local function cleanGoals(list)
	local out = {}
	if type(list) ~= "table" then
		return out
	end
	for i = 1, math.min(#list, 6) do
		local g = list[i]
		if type(g) == "table" and type(g.k) == "string" and GOAL_KINDS[g.k] then
			local p = if type(g.p) == "string" and #g.p <= 24 then g.p else ""
			local n = int(g.n, 1, 100000, 1)
			table.insert(out, { k = g.k, p = p, n = n, c = int(g.c, 0, n, 0), r = int(g.r, 0, 10000, 0), done = g.done == true })
		end
	end
	return out
end

-- The six rings from before the jewellery: whoever bought one owns the nearest real piece.
local OLD_RINGS = {
	ring_band = "ring_forge_band", ring_ruby = "ring_amour", ring_duck = "ring_wishbone", ring_mood = "ring_continuum",
	ring_diamond = "ring_crown_solitaire", ring_crown = "ring_crown_solitaire",
}

function M.sanitize(m)
	local out = M.new()
	if type(m) ~= "table" then
		return out
	end
	if type(m.regs) == "table" then
		for id, r in m.regs do
			if type(id) == "string" and M.REG_BY_ID[id] and type(r) == "table" then
				local reg = M.REG_BY_ID[id]
				out.regs[id] = {
					hearts = int(r.hearts, 0, M.HEARTS_MAX, M.HEARTS_START),
					visits = int(r.visits, 0, 1e7, 0),
					beat = int(r.beat, 0, #reg.beats, 0),
					slaps = int(r.slaps, 0, 99, 0),
					stars = int(r.stars, 0, 5, 0),
					best = int(r.best, 0, 5, 0),
					style = if type(r.style) == "string" and Orders.STYLES[r.style] then r.style else nil,
					hair = if type(r.hair) == "string" and #r.hair <= 8000 and not string.find(r.hair, "%D") then r.hair else nil,
					walked = if r.walked == true then true else nil,
					cover = M.cleanCover(r.cover),
					appt = if type(r.appt) == "number" then int(r.appt, 0, 1e7, 0) else nil,
				}
			end
		end
	end
	for _, key in { "book", "paid", "owned" } do
		local src = m[key]
		if type(src) == "table" then
			for id, v in src do
				if type(id) == "string" then
					if key == "book" and M.ENTRY[id] then
						local lv = int(v, 0, 2, 0)
						out.book[id] = if lv > 0 then lv else nil
					elseif key == "owned" and M.ITEM_BY_ID[OLD_RINGS[id] or id] and v == true then
						out.owned[OLD_RINGS[id] or id] = true
					elseif key == "paid" and v == true and #id <= 24 then
						out.paid[id] = true
					end
				end
			end
		end
	end
	if type(m.equip) == "table" then
		local ids = table.clone(m.equip)
		ids.fingerR = ids.fingerR or OLD_RINGS[ids.ring]
		out.equip = cleanEquip(ids, function(id)
			return M.owns(out, id) or M.ITEM_BY_ID[id].pass ~= nil or M.ITEM_BY_ID[id].staff == true
		end)
		out.pickedLilac = if m.pickedLilac == true and ids.glove == M.DEFAULT_EQUIP.glove then true else nil
	end
	if type(m.daily) == "table" then
		out.daily = { day = int(m.daily.day, -1, 1e7, -1), goals = cleanGoals(m.daily.goals) }
	end
	if type(m.weekly) == "table" then
		out.weekly = { week = int(m.weekly.week, -1, 1e7, -1), goals = cleanGoals(m.weekly.goals) }
	end
	if type(m.streak) == "table" then
		out.streak = { n = int(m.streak.n, 0, 1e6, 0), last = int(m.streak.last, -10, 1e7, -10), best = int(m.streak.best, 0, 1e6, 0) }
	end
	out.lastReg = if type(m.lastReg) == "string" and M.REG_BY_ID[m.lastReg] then m.lastReg else nil
	if type(m.grudges) == "table" then
		local function hex(s)
			return if type(s) == "string" and #s <= 8 then s else "ffffff"
		end
		for _, g in m.grudges do
			if type(g) == "table" and type(g.name) == "string" and #g.name <= 40 and #out.grudges < 5 then
				table.insert(out.grudges, { name = g.name, skin = hex(g.skin), hair = hex(g.hair), eyes = hex(g.eyes) })
			end
		end
	end
	return out
end

----------------------------------------------------------------------------------------------------
function M.selfTest()
	do -- the boards: a rating waits for enough customers, then averages first and customers second
		local few = M.boardScores({ served = 49, stars = 245, time = 61.9, earned = 10.5 })
		assert(few.rating == nil and few.time == 61 and few.earned == 10 and few.served == 49, "board scores")
		local five = M.boardScores({ served = 50, stars = 250, time = 0, earned = 0 }).rating
		local more = M.boardScores({ served = 1000, stars = 4990, time = 0, earned = 0 }).rating
		local rating, served = M.boardRating(more)
		assert(five > more and rating == 4.99 and served == 1000, "board rating")
	end
	-- each regular keeps one look seed, and no two share one
	local seeds = {}
	for _, r in M.REGULARS do
		local s = M.lookSeed(r)
		assert(s == M.lookSeed(r) and not seeds[s], "regular look seeds stable and distinct")
		seeds[s] = true
	end
	-- sanitize survives garbage and keeps good data
	local m = M.sanitize({ regs = { gertrude = { hearts = 99, visits = 2, hair = "123x" }, nobody = {} }, book = { style_buzz = 2, junk = 1 },
		owned = { ring_ruby = true, fake = true }, equip = { ring = "ring_ruby", glove = "glove_gold", tool = 5, wristL = "watch_meridian", wristR = "ring_court_band" }, streak = "x" })
	assert(m.regs.gertrude.hearts == M.HEARTS_MAX and m.regs.gertrude.hair == nil and not m.regs.nobody, "sanitize regs")
	assert(m.book.style_buzz == 2 and not m.book.junk and m.owned.ring_amour and not m.owned.ring_ruby and not m.owned.fake, "sanitize sets, old rings become real ones")
	assert(m.equip.fingerR == "ring_amour" and not m.equip.ring and m.equip.glove == "glove_lilac" and m.equip.tool == "tool_classic", "equip needs ownership")
	assert(not m.equip.wristL and not m.equip.wristR, "a piece needs an owner and its own place")
	assert(M.sanitize(nil).streak.n == 0 and M.sanitize(42).equip.glove == "glove_lilac", "sanitize nil")

	-- regulars: intro, grudge, forgiveness, beats, never repeat back to back, busy ones skipped
	local meta = M.new()
	local rng = Random.new(3)
	local gert = M.REG_BY_ID.gertrude
	assert(M.visitKind(gert, meta.regs.gertrude) == "intro", "first visit is intro")
	local d, first = M.recordVisit(meta, gert, { stars = 4, slaps = 2, kind = "intro", style = "mohawk", hair = "5555" })
	assert(first and d == -1 and meta.regs.gertrude.hearts == M.HEARTS_START - 1, "slaps cost hearts")
	assert(M.visitKind(gert, meta.regs.gertrude) == "slapped", "slap grudge remembered")
	assert(string.find(M.arrivalLine(gert, meta.regs.gertrude, "botched", rng), "Mohawk"), "botched line names the style")
	d = M.recordVisit(meta, gert, { stars = 5, slaps = 0, kind = "slapped" })
	assert(d == 3 and meta.regs.gertrude.hair == nil, "forgiveness bonus, hair regrown")
	assert(M.visitKind(gert, meta.regs.gertrude) == "beat", "story beat next")
	M.recordVisit(meta, gert, { stars = 3, slaps = 0, kind = "beat" })
	assert(meta.regs.gertrude.beat == 1, "beat advances")
	local h0 = meta.regs.gertrude.hearts
	assert(M.recordVisit(meta, gert, { waited = true, stars = 3, slaps = 0 }) == -1 and meta.regs.gertrude.hearts == h0 - 1, "a long wait costs a heart")
	assert(M.visitKind(gert, meta.regs.gertrude) == "walked" and M.sanitize(meta).regs.gertrude.walked, "remembered and saved")
	assert(table.find(M.WALKED, M.arrivalLine(gert, meta.regs.gertrude, "walked", rng)), "and mentioned")
	M.recordVisit(meta, gert, { stars = 4, slaps = 0, kind = "walked" })
	assert(not meta.regs.gertrude.walked and meta.regs.gertrude.hearts == h0 + 1, "a good visit after a long wait forgives")
	local gm0 = M.sanitize({ grudges = { { name = "Bob", skin = "ff0000" }, { name = 5 }, "x" } })
	assert(#gm0.grudges == 1 and gm0.grudges[1].hair == "ffffff" and #M.new().grudges == 0, "helmet grudges live in meta")
	for _ = 1, 50 do
		local r = M.pickRegular(rng, meta, 1000, { dolores = true })
		assert(r and r.id ~= "gertrude" and r.id ~= "dolores", "no repeat, no busy")
	end
	assert(M.pickRegular(rng, M.new(), 0, {}) == nil, "nobody eligible before serving")
	assert(M.friendBonus(100, 10, M.REG_BY_ID.reginald) == 80 and M.friendBonus(100, 0, gert) == 0, "friend bonus")

	-- bookings
	local bk = M.new()
	assert(M.expected(bk, 1, 10) == nil and M.expected(bk, 2, 10) == gert, "Gertrude is the third customer")
	M.recordVisit(bk, gert, { stars = 4, slaps = 0, day = 10 })
	assert(M.expected(bk, 3, 10) == nil and M.expected(bk, 3, 11) == gert, "booked for tomorrow, not today")
	local br, bdays = M.nextBooking(M.sanitize(bk), 10)
	assert(br == gert and bdays == 1, "booking shown on the title")
	M.recordVisit(bk, gert, { stars = 1, slaps = 0, day = 11 })
	assert(M.nextBooking(bk, 11) == nil, "a bad visit books nothing")

	-- the finale: only jobs the salon owns, one try is enough if it goes well, a flop is run again, the cover is saved
	local fin = M.new()
	M.recordVisit(fin, gert, { stars = 4, slaps = 0, kind = "intro" })
	for _ = 1, #gert.beats - 1 do
		assert(M.visitKind(gert, fin.regs.gertrude) == "beat", "story before the race")
		M.recordVisit(fin, gert, { stars = 4, slaps = 0, kind = "beat" })
	end
	assert(M.visitKind(gert, fin.regs.gertrude) == "finale", "race day")
	for _, has in { { trim = true }, { buzz = true, wash = true, taper = true }, { wash = true, makeup = true, mohawk = true, taper = true } } do
		local o = { patience = 50, services = {} }
		M.finaleOrder(gert, o, has)
		assert(#o.services == (if has.wash then 2 else 1) and o.finale and o.patience >= 170, "a cut and a face job if there is one")
		for _, s in o.services do
			assert(s.label and has[if s.kind == "haircut" then s.style else s.kind], "the finale orders something the salon cannot do")
		end
		assert(not has.mohawk or (o.services[1].style == "mohawk" and o.services[2].kind == "makeup"), "boldest first")
	end
	local shot = { before = "9999", after = "0909", style = "mohawk", lips = true, stars = 5 }
	assert(select(2, M.finaleText(gert, 4)) ~= select(2, M.finaleText(gert, 3)) and not select(2, M.finaleText(gert, 2)), "only a good cut wins the race")
	M.recordVisit(fin, gert, { stars = 2, slaps = 0, kind = "finale" })
	assert(fin.regs.gertrude.beat == #gert.beats - 1 and not fin.regs.gertrude.cover, "a lost race does not count")
	M.recordVisit(fin, gert, { stars = 5, slaps = 0, kind = "finale", cover = shot })
	M.recordVisit(fin, gert, { stars = 4, slaps = 0, kind = "fond" })
	local kept = M.sanitize(fin).regs.gertrude
	assert(kept.beat == #gert.beats and kept.cover.after == "0909" and kept.cover.lips and M.visitKind(gert, kept) ~= "finale", "cover kept in the book")
	assert(M.cleanCover({ before = "9", after = "9x", style = "mohawk" }) == nil and M.cleanCover("x") == nil, "junk covers dropped")

	-- hair evidence
	local hair = { 0, 0.5, 1, 0.21 }
	local back = M.decodeHair(M.encodeHair(hair), 4)
	assert(back and math.abs(back[2] - 5 / 9) < 1e-6 and M.decodeHair("12", 3) == nil and M.decodeHair("1a", 2) == nil, "hair codec")
	local grown = M.regrow(back, { 0.6, 0, 0, 0 }, 0.3)
	assert(grown[1] == 0.6 and math.abs(grown[2] - (5 / 9 + 0.3)) < 1e-6 and grown[3] == 1, "regrow keeps target reachable")
	local order = { services = { { kind = "haircut", label = "Mohawk" }, { kind = "wash", label = "Face Wash" }, { kind = "teeth", label = "Teeth Clean" } } }
	assert(M.requestText(order, true) == "Today: a proper Mohawk, Face Wash and Teeth Clean.", M.requestText(order, true))

	-- book
	local bm = M.new()
	assert(M.bookMark(bm, "style_buzz", 1) and not M.bookMark(bm, "style_buzz", 1) and M.bookMark(bm, "style_buzz", 2), "book levels")
	assert(not M.bookMark(bm, "nope", 2), "unknown entry")
	for _, e in M.BOOK[4].entries do
		M.bookMark(bm, e.id, 1)
	end
	local rw = M.bookRewards(bm)
	assert(#rw == 1 and rw[1].item == "glove_holo" and #M.bookRewards(bm) == 0, "page reward paid once")

	-- goals and streak
	local gm = M.new()
	local all = {}
	for _, u in Config.UNLOCKS do
		all[u.id] = true
	end
	M.refresh(gm, 100, all)
	assert(#gm.daily.goals == M.DAILY_COUNT and #gm.weekly.goals == M.WEEKLY_COUNT, "goals made")
	local again = M.new()
	M.refresh(again, 100, all)
	assert(M.goalText(again.daily.goals[1]) == M.goalText(gm.daily.goals[1]), "same day, same goals")
	for seed = 1, 40 do
		for _, g in M.makeGoals(M.DAILY, 99, seed, all, { pores = true, pimples = true }) do
			assert(g.p ~= "pores" and g.p ~= "pimples", "a goal for a switched-off service")
		end
	end
	again.daily.goals = { { k = "kind", p = "pores", n = 3, c = 1, r = 5, done = false }, { k = "kind", p = "pores", n = 3, c = 3, r = 5, done = true } }
	M.refresh(again, 100, all, { pores = true })
	assert(again.daily.goals[1].p == "wash" and again.daily.goals[1].c == 1 and again.daily.goals[2].p == "pores", "switched off half way: a wash instead")
	local starter = M.makeGoals(M.DAILY, 10, 5, {})
	for _, g in starter do
		assert(g.k ~= "water" and g.k ~= "kind", "goals respect unlocks")
	end
	-- every goal kind has a stat that feeds it (goals once read "serve" while visits wrote "served")
	local vs = M.visitStats({ thirsty = true, personality = "chill", services = { { kind = "haircut", style = "buzz" }, { kind = "wash" } } },
		{ slaps = 0, watered = true }, { stars = 5, cash = 30, steps = { { score = 95 }, { score = 70 } } }, true)
	vs.hearts, vs.book = 1, 1 -- Meta.onFinish adds these two per player
	for _, pool in { M.DAILY, M.WEEKLY } do
		for _, g in M.makeGoals(pool, 99, 1, { starter = true, wash = true, cooler = true }) do
			if g.k ~= "style" and g.k ~= "kind" then
				assert((vs[g.k] or 0) > 0, "no visit stat feeds the goal " .. g.k)
			end
		end
	end
	assert(vs["style:buzz"] == 1 and vs["kind:wash"] == 1, "service goals fed")
	assert(next((M.visitStats({ personality = "chill", services = {} }, {}, { unpaid = "x", stars = 1, steps = {} }, true))) == nil, "unpaid visits feed no goals")
	gm.daily.goals = { { k = "serve", p = "", n = 2, c = 0, r = 40, done = false }, { k = "style", p = "buzz", n = 1, c = 0, r = 60, done = false } }
	assert(#M.progress(gm, { serve = 1 }) == 0 and M.updateStreak(gm, 100) == 0, "not done yet")
	local done = M.progress(gm, { serve = 1, ["style:buzz"] = 1 })
	assert(#done >= 2 and gm.daily.goals[1].done, "goals complete")
	assert(M.updateStreak(gm, 100) == M.STREAK_BONUS and M.updateStreak(gm, 100) == 0, "streak once a day")
	gm.daily.day = 101
	assert(M.updateStreak(gm, 101) == 2 * M.STREAK_BONUS and gm.streak.n == 2, "streak continues")
	assert(M.streakNow(gm, 102) == 2 and M.streakNow(gm, 104) == 0, "streak breaks after a missed day")
	assert(M.weekOf(4) == 1 and M.weekOf(3) == 0, "weeks start Monday")

	-- cosmetics
	local cm = M.new()
	assert(not M.canBuy(cm, 1000, "glove_gold"), "book items are not for sale")
	assert(not M.canBuy(cm, 10, "ring_amour", 9), "need the cash")
	assert(not M.canBuy(cm, 1000, "ring_amour", 8) and not M.canBuy(cm, 1000, "ring_amour"), "need the customers")
	assert(not M.canBuy(cm, 1000, "glove_lilac") and not M.canBuy(cm, 1000, {}), "defaults owned, junk rejected")
	local ok, _, price = M.canBuy(cm, 1000, "ring_amour", 9)
	assert(ok and price == 330, "buy ok")
	assert(M.equipString(cm) == "glove_lilac,pattern_none,tool_classic,,,,", M.equipString(cm))
	assert(not M.canBuy(cm, 1e6, "glove_barber") and not M.owns(cm, "pair_polka") and #M.PAIRS == 3, "a pass item is not for salon cash")
	local passed = M.sanitize({ equip = { glove = "glove_barber" }, owned = {} })
	assert(passed.equip.glove == "glove_barber" and M.parseEquip(M.equipString(passed)).glove == "glove_barber", "worn after a save, seen by partners")
	assert(M.equipString(M.lent(passed, "pair_polka")) == "pair_polka,pattern_none,tool_classic,,,," and passed.equip.glove == "glove_barber" and M.lent(passed, nil) == passed, "a loan leaves the outfit alone")
	local pieces, free = 0, {}
	for _, it in M.ITEMS do
		if it.occupies then
			pieces += 1
			assert(table.find(M.PLACES, it.slot) and table.find(it.occupies, it.slot) and (it.price > 0 or it.served == 0), it.id)
			if M.owns(cm, it.id) then
				table.insert(free, it.id)
			end
		end
	end
	assert(pieces == 50 and #free == 2, "50 pieces, two to start with")
	local e = cm.equip
	M.wear(e, "ring_court_band", false, false)
	M.wear(e, "bracelet_reed", true, false)
	assert(e.fingerR == "ring_court_band" and e.wristL == "bracelet_reed", "one of each, on either hand")
	M.wear(e, "ring_amour", true, false)
	assert(e.fingerL == "ring_amour" and not e.fingerR, "without the box the ring moves to the other hand")
	M.wear(e, "handchain_single_drop", false, false)
	assert(e.wristR == "handchain_single_drop" and e.fingerR == e.wristR and not e.wristL and not e.fingerL, "a hand chain takes both places")
	M.takeOff(e, "fingerR")
	assert(M.equipString(cm) == "glove_lilac,pattern_none,tool_classic,,,,", "and comes off both")
	M.wear(e, "handchain_single_drop", false, true)
	M.wear(e, "ring_amour", true, true)
	M.wear(e, "watch_meridian", true, true)
	local text = M.equipString(cm)
	assert(e.fingerR and e.fingerL and M.equipString({ equip = M.parseEquip(text) }) == text, "the box fills both hands; partners read the same")
	assert(M.oneHand(e) and e.fingerR == "handchain_single_drop" and not e.fingerL and not e.wristL and not M.oneHand(e), "without it one of each stays")
	M.wear(e, "ring_amour", false, true)
	assert(not e.wristR, "a ring takes the hand chain off")
	local odd = M.parseEquip("glove_gold,ring_amour,,ring_amour,watch_meridian,handchain_single_drop,ring_amour,x")
	assert(odd.glove == "glove_gold" and odd.pattern == "pattern_none" and not odd.wristR and not odd.fingerR and not odd.wristL and odd.fingerL == "ring_amour", "text nobody could wear")
	assert(M.ITEM_BY_ID[M.parseEquip("skin_07").glove].skin and M.DEFAULT_EQUIP.glove == "glove_lilac", "skin")
	local seen = { [table.concat(M.ITEM_BY_ID.glove_lilac.rgb, ",")] = true }
	for seat = 1, 4 do
		local plain, rgb = M.partnerEquip(M.equipString(M.new()), seat)
		local key = table.concat(rgb, ",")
		assert(not seen[key] and plain.glove == "glove_lilac", "distinct partner colours, solo unchanged")
		seen[key] = true
	end
	for _, id in { "skin_07", "glove_gold", "glove_lilac" } do
		local picked = M.sanitize({ equip = { glove = id }, owned = { glove_gold = true }, pickedLilac = true })
		local worn, rgb = M.partnerEquip(M.equipString(picked), 2)
		assert(worn.glove == id and not rgb, "a chosen glove survives a save and wins over the seat")
	end
	for _, page in M.BOOK do
		for _, r in { page.reward, page.goldReward } do
			assert(M.ITEM_BY_ID[r.item] and M.ITEM_BY_ID[r.item].book == page.id, "book reward item " .. r.item)
		end
	end
	for _, r in M.REGULARS do
		assert(#r.beats >= 1 and #r.good >= 1 and #r.bad >= 1 and #r.back >= 1 and r.slapped and r.botched and r.fond, "lines for " .. r.id)
	end
	return true
end

return M
