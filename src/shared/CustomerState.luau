-- Pure customer state shared by server (authority + scoring) and client (visuals). See design/ARCHITECTURE.md.
local Looks = require(script.Parent.Looks)
local Faces = require(script.Parent.Faces)
local BrowCut = require(script.Parent.BrowCut)
local Clippings = require(script.Parent.Clippings)
local State = {}

State.MAX_CELLS = 200
-- Score points lost per reported mistake kind (unknown kinds cost DEFAULT_MISTAKE).
State.MISTAKES = { nick = 3, smear = 3, drop = 3, wrongtool = 5, splash = 4, pinch = 5, eye = 4, ouch = 15, hot = 5 }
State.MASK_SET = 4 / 1.5 -- 50% faster drying after the last brush stroke (peeling earlier tears it)
State.MAX_GEMS = 12
State.MIN_RUB = 0.01 -- a brush or massage op below this does nothing (Tools never sends one), so it cannot pass for help
State.DEFAULT_MISTAKE = 5
-- Foam, mask, cream and makeup are whole shapes made in advance: rubbing only makes one more solid, 0 = nothing .. 1 = done. Nobody says
-- where on it they rubbed, so no player can draw (the age rating's "free-form user creation": design/ARCHITECTURE.md).
State.LAYERS = { wash = true, mask = true, cream = true }
State.SHAPES = { lips = { "lips" }, blush = { "blushL", "blushR" }, shadow = { "shadow" } } -- of each kind of makeup on the ticket
State.MAKEUP = { lips = true, blushL = true, blushR = true, shadow = true }
State.MASK_ENOUGH = 0.8 -- a mask this solid holds on to everything under it (and is ticked off: Orders.DONE)
-- Per-player ops/second the server accepts for ops that always change state (no progress cap), so one client
-- can't spam mistakes/slaps to zero the team's score or flood every client with bumps. Burst = 2x.
-- Honest client: bump every 0.15 s, slap at most every 0.6 s, spin per key press, mistakes rare.
State.OP_RATE = { bump = 10, spin = 10, slap = 2, mistake = 2, pop = 6, suck = 14, massage = 5, sweep = 30, strip = 2, tug = 12 }
-- Cells per second one player may change (burst = 1 s worth): a hand sweeps, it cannot do a whole head in one packet.
State.CELL_RATE = { cut = 550, paint = 1500, makeup = 1500, brow = 400, vac = 700 }
-- The pore field: small plugs on the nose, the cheeks beside it, between the brows and on the chin, pulled by dragging the vacuum over them. Every pore holds
-- `layers` plugs; a layer has to be clear before the next one comes up. `rate` = plugs a second on each layer (x `steamed` after a
-- hot towel) from under a nozzle of `radius` studs, `reach` wider with every layer; the last `finale` of a layer all come at once, from wherever they are.
State.VAC = { radius = 0.24, reach = 0.2, layers = 4, rate = { 155, 195, 240, 300 }, steamed = 1.5, finale = 120 }
-- The skin ladder (Config.LADDERS.skin) below and above the vacuum. The hand tools empty a whole pore at once: `rate` pores a second
-- (x VAC.steamed) within `radius` studs, and once only `finish` of the field is left, the rest from anywhere at three times that; the vacuum follows VAC. out, pop = seconds held on a blackhead, a pimple. The clay mask is
-- not here: it pulls what lies under it when it is peeled (State.apply).
State.SKIN = {
	cream = { radius = 0.2, rate = 17, finish = 0.46, out = 0.25, pop = 0.9 },
	extractor = { radius = 0.22, rate = 25, finish = 0.46, out = 0.16, pop = 0.6 },
	suction = { radius = State.VAC.radius, out = 0.12, pop = 0.35 },
}
-- The nose strip (unlock "strips"): goes over the nose and the cheeks beside it, sets for `set` seconds, then comes off from either end and
-- takes every pore and blackhead under it along, whole. halfWidth in studs. Not a rung of the ladder: it only reaches what it covers.
State.STRIP = { set = 2, halfWidth = 0.6 }
-- Its outline on the base head at x: from y to y, or nil beside it. A bow tie: taller on the nose, rounded ends short of the eyes and the lip.
function State.stripSpan(x: number): (number?, number?)
	local ax, W, round = math.abs(x), State.STRIP.halfWidth, 0.1
	if ax >= W then
		return nil, nil
	end
	local nose = math.clamp(1 - (ax - 0.08) / 0.2, 0, 1)
	nose = nose * nose * (3 - 2 * nose)
	local top, bottom = 2.8 + 0.13 * nose, 2.625 - 0.02 * nose
	local k = if ax > W - round then math.sqrt(1 - ((ax - W + round) / round) ^ 2) else 1
	local mid, half = (top + bottom) / 2, (top - bottom) / 2
	return mid - half * (0.35 + 0.65 * k), mid + half * (0.35 + 0.65 * k)
end
-- How far along the strip a point of the base head lies, 0 = its -X end, 1 = its +X end; nil = not under it.
local function alongStrip(p: Vector3): number?
	local y0, y1 = State.stripSpan(p.X)
	return if y0 and p.Z < -0.7 and p.Y >= y0 and p.Y <= y1 then 0.5 + p.X / (2 * State.STRIP.halfWidth) else nil
end
State.alongStrip = alongStrip
-- The cutting ladder, all scissors. One bite takes the hair within `radius` studs of the tip: long hair ends where the blades close, short
-- hair loses `trim`, and both stop at the length that was ordered there (but see OVERCUT). beat = bites a second while the button is held.
State.CUT = {
	safetyscissors = { radius = 0.42, trim = 0.42, beat = 4.2 },
	scissors = { radius = 0.46, trim = 0.54, beat = 4.9 },
	barberscissors = { radius = 0.52, trim = 0.72, beat = 5.9 },
	proscissors = { radius = 0.6, trim = 0.95, beat = 7.2 },
}
-- After the first days the scissors no longer stop for good at the ordered length (Shift sets order.overcut from day `from` on). They still
-- never pass it while anything under the blades is too long. Once nothing is, bite number `warn` in a row warns, and `grace` seconds
-- later, however fast the blades are, each takes `step` more, down to `depth` too short:
-- one every `gap` seconds at most and `radius` wide, so a better pair is not a harsher one. `forget` = seconds without such a bite after which the count starts over.
State.OVERCUT = { from = 4, warn = 2, grace = 0.85, gap = 0.29, radius = 0.35, step = 0.1, depth = 0.2, forget = 1.5 }
-- One bite on hair. run = {n, at, warned = when, cut = when}, kept by the caller; useful = it took off hair that was too long.
-- Returns "warn", "cut" (take a step too much) or nil (nothing happens).
function State.overBite(run, now: number, useful: boolean): string?
	local O = State.OVERCUT
	if useful or now - run.at > O.forget then
		run.n = 0
	end
	if useful then
		return nil
	end
	run.n, run.at = run.n + 1, now
	if run.n == O.warn then
		run.warned = now
		return "warn"
	end
	if run.n > O.warn and now - run.warned >= O.grace and now - (run.cut or 0) >= O.gap then
		run.cut = now
		return "cut"
	end
	return nil
end
-- The sweeping ladder: hair on the clothes within `radius` studs is gone after `time` seconds in the stroke or the wind. The
-- pressure blower goes off all at once. hands = before there is a brush.
State.SWEEP = {
	hands = { radius = 0.4, time = 0.6 },
	hairbrush = { radius = 0.65, time = 0.25 },
	fan = { radius = 1.2, time = 0.3 },
	leafblower = { radius = 1.8, time = 0.12 },
	airblower = { radius = 1.5 },
}
State.MAX_PORES = 288 -- Pores.luau has room for so many in the skin image

local function hasService(order, kind)
	for _, s in order.services do
		if s.kind == kind then
			return true
		end
	end
	return false
end

local function avg(list: { Vector3 }): Vector3?
	if #list == 0 then
		return nil
	end
	local sum = Vector3.zero
	for _, p in list do
		sum += p
	end
	return sum / #list
end

-- How far inside the eyeshadow and the blush a point of the head lies, in studs (below 0: outside). `at` = state.makeupAt. The zones and
-- what Skin paints both come from here.
function State.makeupDepth(at, p: Vector3): (number, number)
	local eye, s = if p.X < 0 then at.eL else at.eR, at.spread
	-- the arch above the eyelid, short of the brow and clear of the nose bridge, or both eyes join up like one brow
	local shadow = math.min(math.abs(p.X) - s * 0.23, p.Y - eye.Y - s * 0.08, s * 0.49 - Vector2.new(p.X - eye.X, p.Y - eye.Y).Magnitude)
	local cheekY = at.noseY - (eye.Y - at.noseY) * 0.1
	return shadow, s * 0.3 - Vector2.new(p.X - eye.X * 1.15, p.Y - cheekY).Magnitude
end

-- Cell lists and makeup zones derived from the head data only (never sent over the network).
local function derive(state, head)
	state.head = head
	state.scalp, state.face, state.cellAt = {}, {}, {} -- cellAt[vertexIndex] = face cell
	local faceTags = { face = true, nose = true, lip = true }
	local eyesL, eyesR, nose, toothIds = {}, {}, {}, {}
	for v, tag in head.tags do
		if tag == "scalp" then
			table.insert(state.scalp, v)
		elseif faceTags[tag] then
			table.insert(state.face, v)
			state.cellAt[v] = #state.face
		end
		local p = head.positions[v]
		if tag == "eye" or tag == "eyewhite" or tag == "pupil" then
			table.insert(if p.X < 0 then eyesL else eyesR, p)
		elseif tag == "nose" then
			table.insert(nose, p)
		end
		local n = string.match(tag, "^tooth(%d+)$")
		if n then
			toothIds[tonumber(n)] = true
		end
	end
	state.toothIds = {}
	for n in toothIds do
		table.insert(state.toothIds, n)
	end
	table.sort(state.toothIds)

	state.spotOf = Clippings.map(head, state.scalp) -- [scalp cell] = where on the clothes its hair lands

	-- Makeup zones (face-cell indices): lips by tag, shadow just above each eye, blush on the cheeks.
	local zones = { lips = {}, blush = {}, shadow = {}, blushL = {}, blushR = {} }
	local eL, eR, noseC = avg(eyesL), avg(eyesR), avg(nose)
	local at = if eL and eR and noseC then { eL = eL, eR = eR, noseY = noseC.Y, spread = (eR - eL).Magnitude } else nil
	for c, v in state.face do
		local p = head.positions[v]
		if head.tags[v] == "lip" then
			table.insert(zones.lips, c)
		elseif at then
			local eye = if p.X < 0 then at.eL else at.eR
			local shadow, blush = State.makeupDepth(at, p)
			if shadow > 0 and Vector2.new(p.X - eye.X, p.Y - eye.Y).Magnitude > at.spread * 0.3 then -- (closer sits behind the lid shell: no brush could reach it)
				table.insert(zones.shadow, c)
			elseif blush > 0 then
				table.insert(zones.blush, c)
				table.insert(if p.X < 0 then zones.blushL else zones.blushR, c)
			end
		end
	end
	state.zones, state.makeupAt = zones, at
end

-- Where the pore field sits: vertices the stylist can see on the nose and the cheeks beside it, between the brows and on the chin, thinned
-- out. The same for everybody (Pores.luau scatters them a little), so only open/plugged travels over the network. The chin comes last:
-- under a beard nobody would find those, so they are left off the end. Returns the spots and how many come before the chin.
local spotsOf = setmetatable({}, { __mode = "k" }) -- [head] = {vertexIndex}, .bearded
local CHIN_BEARD = { goatee = true, full = true, chinstrap = true }
local function poreSpots(head): ({ number }, number)
	local spots = spotsOf[head]
	if spots then
		return spots, spots.bearded
	end
	spots = {}
	for _, chin in { false, true } do
		for v, tag in head.tags do
			local p, n = head.positions[v], head.normals[v]
			local x, apart, on = math.abs(p.X), 0.045, false
			if chin then
				on, apart = tag == "face" and n.Z < -0.6 and x < 0.3 and p.Y > 2.08 and p.Y < 2.36, 0.045
			elseif tag == "nose" then
				on, apart = n.Y > -0.6 and n.Z < -0.15 and p.Y < 3, 0.038 -- not the underside, the nostril folds, nor up between the eyes
			elseif tag == "face" then
				on = n.Z < -0.5 and (x < 0.62 and p.Y > 2.64 and p.Y < 2.84 or x < 0.34 and p.Y > 3.34 and p.Y < 3.64) -- over the moustache, under the eyes; between the brows
			end
			for _, s in if on then spots else {} do
				if (head.positions[s] - p).Magnitude < apart then
					on = false
					break
				end
			end
			if on and #spots < State.MAX_PORES then
				table.insert(spots, v)
			end
		end
		spots.bearded = spots.bearded or #spots
	end
	spotsOf[head] = spots
	return spots, spots.bearded
end

function State.poresLeft(state): number -- plugs, of every layer
	local n = 0
	for _, plugs in state.pores do
		n += plugs
	end
	return n
end

-- Hair that has fallen on each spot of the clothes so far, in cells cut from full length to nothing. What is still there is
-- this minus state.swept.
function State.fallen(state): { number }
	local out = table.create(#Clippings.SPOTS, 0)
	for c, h in state.hair do
		out[state.spotOf[c]] += math.max(0, state.hair0[c] - h)
	end
	return out
end

-- Nothing lies on the clothes. Also for a regular who comes in with their last cut half grown out (Meta).
function State.clean(state)
	state.swept, state.fell0 = State.fallen(state), 0 -- swept = per spot: how much of the fallen hair is gone from the clothes
	for _, amount in state.swept do
		state.fell0 += amount
	end
end

-- What was cut this visit, and how much of it still lies on the clothes.
function State.litter(state): (number, number)
	local fell, loose = -state.fell0, 0
	for s, amount in State.fallen(state) do
		fell += amount
		loose += math.max(0, amount - state.swept[s])
	end
	return fell, loose
end

-- Everything that is still in the skin, as f(vertexIndex, list, index).
local function eachPlug(state, f)
	for i, b in state.blackheads do
		if not b.out then
			f(b.v, "blackheads", i)
		end
	end
	for i, p in state.pimples do
		if not p.popped then
			f(p.v, "pimples", i)
		end
	end
	for i, plugged in state.pores do
		if plugged > 0 then
			f(state.poreAt[i], "pores", i)
		end
	end
end

-- Blackheads and plugged pores still in, and whether so few are left that the job is done: nobody hunts for the last dots.
-- (Under a quarter too: an untouched face with only a handful of blackheads is not clean.)
function State.dotsLeft(state): (number, boolean)
	local n = 0
	for _, b in state.blackheads do
		n += if b.out then 0 else 1
	end
	for _, plugs in state.pores do
		n += if plugs > 0 then 1 else 0
	end
	return n, n < 15 and n * 4 < #state.blackheads + #state.pores
end

-- Does the mask hold plug i? A thin one leaves some, the same for everybody, spread over the whole face.
local function held(state, i: number): boolean
	return i * 0.618034 % 1 < state.mask / State.MASK_ENOUGH
end

-- Spots, plugs and pores left, and how many of them a mask that is still on holds.
function State.plugsLeft(state): (number, number)
	local n, under = 0, 0
	eachPlug(state, function(_, _, i)
		n += 1
		under += if not state.peeled and held(state, i) then 1 else 0
	end)
	return n, under
end

-- The face cells of everything plugsLeft counts: where the cream or the tweezers still have to go. bare = not those under a mask that is on.
function State.plugCells(state, bare: boolean?): { number }
	local out = {}
	eachPlug(state, function(v, _, i)
		if not (bare and not state.peeled and held(state, i)) then
			table.insert(out, state.cellAt[v])
		end
	end)
	return out
end

-- What a strip put on now would hold: the pores and blackheads under it that still have something in them.
function State.underStrip(state): ({ number }, { number })
	local P, pores, heads = state.head.positions, {}, {}
	eachPlug(state, function(v, list, i)
		if list ~= "pimples" and alongStrip(P[v]) then
			table.insert(if list == "pores" then pores else heads, i)
		end
	end)
	return pores, heads
end

-- May a strip go on? Not over another one, nor on foam or a mask, and only where there is something for it to pull.
function State.mayStrip(state): boolean
	if state.strip or (state.wash > 0 and not state.rinsed) or (state.mask > 0 and not state.peeled) then
		return false
	end
	local pores, heads = State.underStrip(state)
	return #pores + #heads > 0
end

-- A peeled mask may go on again if it tore, something is left to pull, or it was too thin to be ticked off.
function State.mayRecoat(state): boolean
	return state.peeled ~= false and (state.peeled < 0.95 or state.mask < State.MASK_ENOUGH or State.plugsLeft(state) > 0)
end

-- Plugs still in the fullest pore: VAC.layers on the first layer, 1 on the last, 0 = done. Only the fullest pores are pulled.
function State.poreTop(state): number
	local top = 0
	for _, plugs in state.pores do
		top = math.max(top, plugs)
	end
	return top
end

local function pickCells(rng: Random, head, pool: { number }, count: number, minDist: number)
	local out = {}
	for _ = 1, count * 20 do
		if #out >= count or #pool == 0 then
			break
		end
		local v = pool[rng:NextInteger(1, #pool)]
		local ok = true
		for _, e in out do
			if (head.positions[e.v] - head.positions[v]).Magnitude < minDist then
				ok = false
				break
			end
		end
		if ok then
			table.insert(out, { v = v })
		end
	end
	return out
end

-- A pimple sits where the stylist can see and pinch it: not edge-on, behind the nose, in an eye socket, on a brow,
-- or under facial hair (only when the customer actually has a moustache or beard).
local function pimpleBeardBlocked(beard: string?, p: Vector3, n: Vector3): boolean
	if not beard then
		return false
	end
	local y, z, ax = p.Y, p.Z, math.abs(p.X)
	if CHIN_BEARD[beard] and y <= 2.62 then
		return true
	end
	local stache = ax < 0.52 and y > 2.45 and y < 2.76 and z < -0.65
	if beard == "moustache" or beard == "handlebar" then
		return stache
	elseif beard == "goatee" then
		return stache or (ax < 0.34 and y < 2.44 and z < -0.5)
	elseif beard == "chinstrap" then
		local under = n.Y < -0.45 and y > 1.85
		local strap = math.abs(n.X) > 0.78 and z > -0.35 and z < 0.2
		return y < 2.95 and z < 0.3 and (under or strap)
	end
	-- full / stubble: lower face, cheeks below cheekbones, sideburns, upper lip
	if stache then
		return true
	end
	local u = math.clamp((0.5 - ax) / 0.5, 0, 1)
	local cheek = y < 2.76 - 0.25 * u * u * (3 - 2 * u) and z < 0.3
	local burns = ax > 0.8 and y < 3.05 and z > -0.4 and z < 0.25
	return cheek or burns
end

local function pimpleSpot(p: Vector3, n: Vector3, beard: string?, browPts: { Vector3 }?): boolean
	local x, y = math.abs(p.X), p.Y
	if not (n.Z < -0.6
		and not pimpleBeardBlocked(beard, p, n)
		and y < 3.30 -- clear of hairline and eyebrow arch
		and not (x < 0.38 and y > 2.55 and y < 3.05)
		and not (x < 0.66 and y > 2.78 and y < 3.36)
		and not (x < 0.46 and y > 2.36 and y < 2.62)) then
		return false
	end
	for _, bp in browPts or {} do
		if (p - bp).Magnitude < 0.16 then
			return false
		end
	end
	return true
end

function State.new(head, order, seed: number)
	local rng = Random.new(seed)
	local state = {}
	derive(state, head)

	-- bald patches start at 0 (Shared.Looks); same name fallback as Variety.morph, so the hair drawn is the hair grown
	local looks, name = Looks.get(seed), order.name or tostring(seed)
	state.hair = Looks.startHair(head, state.scalp, Faces.hair(looks, order.look, name))
	state.hair0 = table.clone(state.hair)
	State.clean(state)
	-- the tutorial buzz never goes below the length it asks for: hair cannot grow back, so one swipe with guard 1 would
	-- leave a first customer who can never be finished
	state.minLen = order.minLen or 0
	state.brow = BrowCut.full() -- cells of Shared.BrowCut
	state.wash, state.mask, state.cream = 0, 0, 0 -- how solid, 0..1
	state.rinsed, state.peeled = false, false
	-- a nose strip that is on: {side = the end it is peeled from (-1, 1; 0 = nobody has yet), p = how far 0..1, pores, heads = what it holds}
	state.strip = false

	-- Pimples on plain face skin (never on brows, hairline, or facial hair the customer actually has), blackheads on and around the nose.
	local pimples, pores = hasService(order, "pimples"), hasService(order, "pores")
	local beard = if pimples or pores then Faces.traits(looks, order.look, name).beard else nil
	local coveredChin = CHIN_BEARD[beard] == true
	local browPts = {}
	if pimples then
		for v, tag in head.tags do
			if tag == "brow" then
				table.insert(browPts, head.positions[v])
			end
		end
	end
	local plain, nosey = {}, {}
	for _, v in state.face do
		local tag = head.tags[v]
		if tag == "face" and pimpleSpot(head.positions[v], head.normals[v], beard, browPts) then
			table.insert(plain, v)
		end
		if tag == "nose" and head.normals[v].Y > -0.2 then -- not the underside: the stylist looks down and a moustache hides it
			table.insert(nosey, v)
		end
	end
	if #nosey < 5 then
		nosey = plain
	end
	state.pimples = {}
	if pimples then
		for _, p in pickCells(rng, head, plain, rng:NextInteger(3, 5), 0.25) do
			table.insert(state.pimples, { v = p.v, popped = false })
		end
	end
	state.blackheads = {}
	if pores then
		for _, p in pickCells(rng, head, nosey, rng:NextInteger(5, 8), 0.06) do
			table.insert(state.blackheads, { v = p.v, out = false })
		end
	end
	state.poreAt = {} -- [pore] = vertexIndex
	if pores then
		local spots, bearded = poreSpots(head)
		state.poreAt = table.move(spots, 1, if coveredChin then bearded else #spots, 1, {})
	end
	state.pores = table.create(#state.poreAt, State.VAC.layers) -- [pore] = plugs left in it, 0 clear

	state.teeth, state.teeth0 = {}, {}
	local ordered = hasService(order, "teeth")
	local dirty = ordered or order.lent == "toothbrush" -- (Shared.Taste: something to brush)
	for _, n in state.toothIds do
		local s = if dirty then rng:NextNumber(0.6, 1) else rng:NextNumber(0, 0.15)
		state.teeth[n], state.teeth0[n] = s, s
	end
	state.food = nil
	if ordered and #state.toothIds > 0 and rng:NextNumber() < 0.6 then
		state.food = state.toothIds[rng:NextInteger(1, #state.toothIds)]
	end

	state.makeup = { lips = {}, blushL = {}, blushR = {}, shadow = {} } -- [shape] = {[colour] = its share 0..1}, all colours together 1 at most
	state.massage = 0
	state.steamed = false -- hot towel pressed on
	state.gems = {} -- [tooth] = true
	state.watered = false
	state.slaps = 0
	state.redness = 0
	state.mistakes = 0 -- count
	state.penalty = 0 -- score points lost to mistakes
	state.spin = 0
	return state
end

-- Services came off the order half way (Shift.dropImpossible): what was on the skin for them alone goes too.
function State.drop(state, order)
	if not hasService(order, "pimples") then
		state.pimples = {}
	end
	if not hasService(order, "pores") then
		state.blackheads, state.poreAt, state.pores, state.strip = {}, {}, {}, false
		if not hasService(order, "mask") then
			state.mask, state.peeled = 0, false
		end
		if not hasService(order, "moisturize") then
			state.cream = 0
		end
	end
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- A coat of `was` after `amt` more rubbing.
local function thicker(was: number, amt: number): number
	local now = was + amt
	return if now > 0.98 then 1 else now -- (a client adds it up in other steps than the server: both have to get to done)
end

-- The pores and blackheads that still hold something and that a tug to op.p takes out of the skin.
local function tugged(state, op): ({ number }, { number })
	local pores, heads, P = {}, {}, state.head.positions
	local function free(v: number): boolean
		local u = alongStrip(P[v])
		return op.p >= 1 or (if op.side > 0 then 1 - u else u) < op.p
	end
	for _, i in state.strip.pores do
		if state.pores[i] > 0 and free(state.poreAt[i]) then
			table.insert(pores, i)
		end
	end
	for _, i in state.strip.heads do
		if not state.blackheads[i].out and free(state.blackheads[i].v) then
			table.insert(heads, i)
		end
	end
	return pores, heads
end

-- The pores a vac op empties: the next `amt` of one fixed shuffled order that hold more than `left`, wherever the tool is, so nobody can draw with
-- them either. Not those under a nose strip.
-- shortcut: two partners on different layers at once can end up a plug apart, a tenth of the field never counts (Orders.score).
local poreOrder = {} -- [size of the field] = that order
function State.pulled(state, op): { number }
	local n, out = #state.pores, {}
	local order = poreOrder[n]
	if not order then
		order = {}
		for i = 1, n do
			order[i] = i
		end
		table.sort(order, function(a, b)
			return a * 0.618034 % 1 < b * 0.618034 % 1
		end)
		poreOrder[n] = order
	end
	for _, i in order do
		if #out >= op.amt then
			break
		elseif state.pores[i] > op.left and not (state.strip and alongStrip(state.head.positions[state.poreAt[i]])) then
			table.insert(out, i)
		end
	end
	return out
end

-- How much a validated op would really change: cells for strokes, 1 for anything else. Rubbing counts as the part of its shape it adds
-- (three quarters of the face is a whole layer's worth), so a partner's share of the tip and CELL_RATE weigh it like a haircut.
function State.workIn(state, op): number
	if op.t == "paint" then
		local was = if op.again and op.layer == "mask" and state.peeled then 0 else state[op.layer]
		return (thicker(was, op.amt) - was) * 0.75 * #state.face
	elseif op.t == "makeup" then
		local was = state.makeup[op.kind][op.color] or 0
		return (thicker(was, op.amt) - was) * #state.zones[op.kind]
	end
	if op.t == "vac" then
		local n = 0
		for _, i in State.pulled(state, op) do
			n += state.pores[i] - op.left
		end
		return n
	end
	if op.t == "tug" and state.strip then
		local pores, heads = tugged(state, op)
		local n = #heads
		for _, i in pores do
			n += state.pores[i]
		end
		return n
	end
	if op.t == "sweep" then
		local n = 0
		for k, s in op.spots do
			n += if op.upto[k] > state.swept[s] then 1 else 0
		end
		return n
	end
	if not op.cells then
		return 1
	end
	local n = 0
	for _, c in op.cells do
		if op.t == "cut" then
			n += if (state.hair[c] or 0) > math.max(op.len, state.minLen) then 1 else 0
		elseif op.t == "brow" then
			n += if BrowCut.takes(state.brow[c], op.to) then 1 else 0
		end
	end
	return n
end

-- Assumes a validated op (the server sanitizes before applying). Returns whether anything changed.
function State.apply(state, op): boolean
	local t = op.t
	if t == "cut" then
		local changed, len = false, math.max(op.len, state.minLen)
		for _, c in op.cells do
			local h = state.hair[c]
			if h and h > len then
				state.hair[c] = len
				changed = true
			end
		end
		return changed
	elseif t == "brow" then
		local changed = false
		for _, c in op.cells do
			if BrowCut.takes(state.brow[c], op.to) then
				state.brow[c] = op.to
				changed = true
			end
		end
		return changed
	elseif t == "vac" then
		local pores = State.pulled(state, op)
		for _, i in pores do
			state.pores[i] = op.left
		end
		return #pores > 0
	elseif t == "sweep" then
		-- an amount, not "all of it": clients and server end up the same whichever way a sweep and a partner's cut cross
		local changed = false
		for k, s in op.spots do
			if op.upto[k] > state.swept[s] then
				state.swept[s] = op.upto[k]
				changed = true
			end
		end
		return changed
	elseif t == "paint" then
		if not op.again and ((op.layer == "mask" and state.peeled) or (op.layer == "wash" and state.rinsed)) then
			return false -- a stroke that was under way when a partner took it off: only a deliberate new one (again) brings it back
		end
		if op.again and op.layer == "mask" and state.peeled then -- a new coat
			state.mask, state.peeled = 0, false
		end
		local was = state[op.layer]
		local now = thicker(was, op.amt)
		if now == was then
			return false
		end
		state[op.layer] = now
		if op.layer == "wash" then
			state.rinsed = false
		end
		return true
	elseif t == "rinse" then
		if state.wash == 0 or state.rinsed then
			return false
		end
		state.rinsed = true
		return true
	elseif t == "peel" then
		if state.mask == 0 or state.peeled then
			return false
		end
		local q = math.clamp(tonumber(op.q) or 1, 0, 1) -- peel quality: 1 = set and in one piece
		eachPlug(state, function(_, list, i) -- what was under it comes off with it; a torn mask leaves some, the same for everybody
			if held(state, i) and (q >= 0.95 or i * 0.618034 % 1 < q) then
				if list == "pores" then
					state.pores[i] = 0
				elseif list == "pimples" then
					state.pimples[i].popped = 0.6 + 0.4 * q
				else
					state.blackheads[i].out = true
				end
			end
		end)
		state.peeled = q
		return true
	elseif t == "strip" then
		if not State.mayStrip(state) then
			return false
		end
		local pores, heads = State.underStrip(state)
		state.strip = { side = 0, p = 0, pores = pores, heads = heads }
		return true
	elseif t == "tug" then
		-- two partners pulling at different ends: the first one's end counts, but whoever says it is off is right, so everybody ends up the same
		local s = state.strip
		if not s or op.p <= s.p or (s.side ~= 0 and s.side ~= op.side and op.p < 1) then
			return false
		end
		local pores, heads = tugged(state, op)
		for _, i in pores do
			state.pores[i] = 0
		end
		for _, i in heads do
			state.blackheads[i].out = true
		end
		s.side, s.p = op.side, op.p
		if op.p >= 1 then
			state.strip = false
		end
		return true
	elseif t == "towel" then
		if state.steamed then
			return false
		end
		state.steamed = true
		return true
	elseif t == "gem" then
		local s = state.teeth[op.tooth]
		local n = 0
		for _ in state.gems do
			n += 1
		end
		if not s or s > 0.05 or state.gems[op.tooth] or n >= State.MAX_GEMS then
			return false
		end
		state.gems[op.tooth] = true
		return true
	elseif t == "suck" then
		local b = state.blackheads[op.i]
		if not b or b.out then
			return false
		end
		b.out = true
		return true
	elseif t == "pop" then
		local p = state.pimples[op.i]
		if not p or p.popped then
			return false
		end
		p.popped = math.clamp(op.q, 0, 1)
		state.redness = math.min(1, state.redness + (1 - p.popped) * 0.1)
		return true
	elseif t == "brush" then
		local s = state.teeth[op.tooth]
		if not s or s <= 0 or op.amt < State.MIN_RUB then
			return false
		end
		state.teeth[op.tooth] = math.max(0, s - op.amt)
		return true
	elseif t == "pick" then
		if not state.food then
			return false
		end
		state.food = nil
		return true
	elseif t == "makeup" then
		local coat = state.makeup[op.kind]
		if op.now then -- the server's word on a shape with two colours on it: {{colour, share}}
			local changed, old = false, table.clone(coat)
			table.clear(coat)
			for _, pair in op.now do
				coat[pair[1]] = pair[2]
				changed = changed or math.abs((old[pair[1]] or 0) - pair[2]) > 1e-6
				old[pair[1]] = nil
			end
			return changed or next(old) ~= nil
		end
		local was, others = coat[op.color] or 0, 0
		local now = thicker(was, op.amt)
		if now == was then
			return false
		end
		coat[op.color] = nil
		for _, share in coat do
			others += share
		end
		for color, share in if others > 1 - now then table.clone(coat) else {} do -- the new colour takes their place bit by bit
			coat[color] = if now < 1 then share * (1 - now) / others else nil
		end
		coat[op.color] = now
		return true
	elseif t == "massage" then
		if state.massage >= 1 or op.amt < State.MIN_RUB then
			return false
		end
		state.massage = math.min(1, state.massage + op.amt)
		return true
	elseif t == "water" then
		if state.watered then
			return false
		end
		state.watered = true
		return true
	elseif t == "slap" then
		state.slaps += 1
		state.redness = math.min(1, state.redness + 0.25)
		return true
	elseif t == "bump" then
		return true -- visual only; echoed so every client wobbles the head
	elseif t == "mistake" then
		state.mistakes += 1
		state.penalty += State.MISTAKES[op.kind] or State.DEFAULT_MISTAKE
		return true
	elseif t == "spin" then
		state.spin = wrap(op.angle)
		return true
	end
	return false
end

-- Sets become arrays so the snapshot survives remote serialization (no sparse tables).
local function setToList(set)
	local out = {}
	for k in set do
		table.insert(out, k)
	end
	return out
end

local function mapToPairs(map)
	local out = {}
	for k, v in map do
		table.insert(out, { k, v })
	end
	return out
end

State.mapToPairs = mapToPairs

function State.snapshot(state)
	local teeth, teeth0 = {}, {}
	local makeup = {}
	for shape, coat in state.makeup do
		makeup[shape] = mapToPairs(coat)
	end
	for i, n in state.toothIds do
		teeth[i], teeth0[i] = state.teeth[n], state.teeth0[n]
	end
	local pimples, blackheads = {}, {}
	for i, p in state.pimples do
		pimples[i] = { v = p.v, popped = p.popped }
	end
	for i, b in state.blackheads do
		blackheads[i] = { v = b.v, out = b.out }
	end
	return {
		hair = table.clone(state.hair),
		hair0 = table.clone(state.hair0),
		minLen = state.minLen,
		swept = table.clone(state.swept),
		fell0 = state.fell0,
		brow = BrowCut.encode(state.brow),
		wash = state.wash,
		mask = state.mask,
		cream = state.cream,
		rinsed = state.rinsed,
		peeled = state.peeled,
		strip = if state.strip then { side = state.strip.side, p = state.strip.p, pores = table.clone(state.strip.pores), heads = table.clone(state.strip.heads) } else false,
		pimples = pimples,
		blackheads = blackheads,
		pores = table.concat(state.pores), -- "4434...", "" when not ordered
		teeth = teeth, -- ordered like the sorted tooth numbers
		teeth0 = teeth0,
		food = state.food or false,
		makeup = makeup,
		massage = state.massage,
		steamed = state.steamed,
		gems = setToList(state.gems),
		watered = state.watered,
		slaps = state.slaps,
		redness = state.redness,
		mistakes = state.mistakes,
		penalty = state.penalty,
		spin = state.spin,
	}
end

function State.restore(head, snap)
	local state = {}
	derive(state, head)
	state.hair = table.clone(snap.hair)
	state.hair0 = if snap.hair0 then table.clone(snap.hair0) else table.create(#state.scalp, 1)
	state.minLen = snap.minLen or 0
	state.swept, state.fell0 = table.clone(snap.swept), snap.fell0
	state.brow = BrowCut.decode(snap.brow)
	for layer in State.LAYERS do
		local was = snap[layer] -- a list of cells in an older save: how much of the face, never which part
		state[layer] = if type(was) == "table" then math.min(1, #was / (0.75 * #state.face)) else was
	end
	state.rinsed, state.peeled = snap.rinsed, snap.peeled
	state.pimples, state.blackheads = {}, {}
	for i, p in snap.pimples do
		state.pimples[i] = { v = p.v, popped = p.popped }
	end
	for i, b in snap.blackheads do
		state.blackheads[i] = { v = b.v, out = b.out }
	end
	state.pores = {}
	for i = 1, #snap.pores do
		state.pores[i] = tonumber(string.sub(snap.pores, i, i)) or 0
	end
	state.poreAt = if #state.pores > 0 then table.move(poreSpots(head), 1, #state.pores, 1, {}) else {}
	state.strip = if snap.strip then { side = snap.strip.side, p = snap.strip.p, pores = table.clone(snap.strip.pores), heads = table.clone(snap.strip.heads) } else false
	state.teeth, state.teeth0 = {}, {}
	for i, n in state.toothIds do
		state.teeth[n], state.teeth0[n] = snap.teeth[i] or 0, snap.teeth0[i] or 0
	end
	state.food = snap.food or nil
	state.makeup = { lips = {}, blushL = {}, blushR = {}, shadow = {} }
	for shape, coat in state.makeup do
		for _, pair in snap.makeup and snap.makeup[shape] or {} do
			coat[pair[1]] = pair[2]
		end
	end
	if not snap.makeup then -- saved as {{cell, colour}}: the same, every shape takes the share of its cells
		for kind, shapes in State.SHAPES do
			for _, pair in snap[kind] or {} do
				for _, shape in shapes do
					if table.find(state.zones[shape], pair[1]) then
						State.apply(state, { t = "makeup", kind = shape, color = pair[2], amt = 1 / (0.6 * #state.zones[shape]) })
					end
				end
			end
		end
	end
	for _, k in { "massage", "watered", "slaps", "redness", "mistakes", "penalty", "spin" } do
		state[k] = snap[k]
	end
	state.steamed = snap.steamed == true
	state.gems = {}
	for _, n in snap.gems or {} do
		state.gems[n] = true
	end
	return state
end

-- The same table goes back to a snapshot: whoever holds on to it (a client's view) sees the change.
function State.rewind(state, snap)
	local old = State.restore(state.head, snap)
	table.clear(state)
	for k, v in old do
		state[k] = v
	end
end

return State
