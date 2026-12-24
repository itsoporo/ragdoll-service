-- Pure customer state shared by server (authority + scoring) and client (visuals). See design/ARCHITECTURE.md.
local Looks = require(script.Parent.Looks)
local Faces = require(script.Parent.Faces)
local BrowCut = require(script.Parent.BrowCut)
local Clippings = require(script.Parent.Clippings)
local State = {}

State.MAX_CELLS = 200
-- Score points lost per reported mistake kind (unknown kinds cost DEFAULT_MISTAKE).
State.MISTAKES = { nick = 3, drop = 3, wrongtool = 5, splash = 4, pinch = 5, eye = 4, ouch = 15, hot = 5 }
State.MASK_SET = 8 -- seconds after the last brush stroke until a mask is set (peeling earlier tears it)
State.MAX_GEMS = 12
State.MIN_RUB = 0.01 -- a brush or massage op below this does nothing (Tools never sends one), so it cannot pass for help
State.DEFAULT_MISTAKE = 5
State.MAKEUP_KINDS = { lips = true, blush = true, shadow = true }
State.LAYERS = { wash = true, mask = true, cream = true }
-- Per-player ops/second the server accepts for ops that always change state (no progress cap), so one client
-- can't spam mistakes/slaps to zero the team's score or flood every client with bumps. Burst = 2x.
-- Honest client: bump every 0.15 s, slap at most every 0.6 s, spin per key press, mistakes rare.
State.OP_RATE = { bump = 10, spin = 10, slap = 2, mistake = 2, pop = 4, suck = 6, massage = 5, sweep = 12 }
-- Cells per second one player may change (burst = 1 s worth): a hand sweeps, it cannot do a whole head in one packet.
State.CELL_RATE = { cut = 200, paint = 1500, makeup = 700, brow = 400, vac = 370 }
-- The pore field: small plugs on the nose and the cheeks beside it, pulled by dragging the vacuum over them. Every pore holds
-- `layers` plugs; a layer has to be clear before the next one comes up. `rate` = plugs a second on each layer (x `steamed` after a
-- hot towel) from under a nozzle of `radius` studs, `reach` wider with every layer; the last `finale` of a layer all come at once, from wherever they are.
State.VAC = { radius = 0.12, reach = 0.2, layers = 4, rate = { 80, 105, 130, 160 }, steamed = 1.5, finale = 14 }
-- The skin ladder (Config.LADDERS.skin) below and above the vacuum. The hand tools empty a whole pore at once: `rate` pores a second
-- (x VAC.steamed) within `radius` studs; the vacuum follows VAC. out, pop = seconds held on a blackhead, a pimple. The clay mask is
-- not here: it pulls what lies under it when it is peeled (State.apply).
State.SKIN = {
	cream = { radius = 0.2, rate = 12, out = 0.9, pop = 1.8 },
	extractor = { radius = 0.13, rate = 16, out = 0.3, pop = 0.7 },
	suction = { radius = State.VAC.radius, out = 0.2, pop = 0.35 },
}
-- The cutting ladder (clippers mow instead: Tools). One bite takes the hair within `radius` studs of the tip. Scissors: long hair
-- ends where the blades close, short hair loses `trim`, and both stop at the length that was ordered (but see OVERCUT), so no guard to learn yet.
-- The trimmer: straight down to the guard. beat = bites a second while the button is held.
State.CUT = {
	safetyscissors = { radius = 0.29, trim = 0.3, beat = 3.4 },
	scissors = { radius = 0.31, trim = 0.45, beat = 4 },
	handtrimmer = { radius = 0.26, beat = 4.6 },
}
-- After the first days the scissors no longer stop for good at the ordered length (Shift sets order.overcut from day `from` on). They still
-- never pass it while anything under the blades is too long. Once nothing is, bite number `warn` in a row warns, and from the one after
-- `grace` on (most of a second later) each takes `step` more, down to `depth` too short. `forget` = seconds without such a bite after which the count starts over.
State.OVERCUT = { from = 3, warn = 2, grace = 4, step = 0.05, depth = 0.1, forget = 1.5 }
-- One bite on hair. run = {n, at}, kept by the caller; useful = it took off hair that was too long.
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
	return if run.n == O.warn then "warn" elseif run.n > O.grace then "cut" else nil
end
-- The sweeping ladder: hair on the clothes within `radius` studs is gone after `time` seconds in the stroke or the wind. The
-- pressure blower goes off all at once. hands = before there is a brush.
State.SWEEP = {
	hands = { radius = 0.3, time = 0.8 },
	hairbrush = { radius = 0.36, time = 0.5 },
	fan = { radius = 0.55, time = 0.65 },
	leafblower = { radius = 0.9, time = 0.45 },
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
	local zones = { lips = {}, blush = {}, shadow = {} }
	local eL, eR, noseC = avg(eyesL), avg(eyesR), avg(nose)
	for c, v in state.face do
		local p = head.positions[v]
		if head.tags[v] == "lip" then
			table.insert(zones.lips, c)
		elseif eL and eR then
			local spread = (eR - eL).Magnitude
			local eye = if p.X < 0 then eL else eR
			local d2 = Vector2.new(p.X - eye.X, p.Y - eye.Y).Magnitude
			-- the arch above the eyelid, short of the brow (cells inside 0.3 sit behind the lid shell: no brush could reach them)
			-- and clear of the nose bridge, or both eyes join up like one brow
			if math.abs(p.X) > spread * 0.23 and p.Y > eye.Y + spread * 0.08 and d2 > spread * 0.3 and d2 < spread * 0.53 then
				table.insert(zones.shadow, c)
			elseif noseC then
				local cheek = Vector2.new(eye.X * 1.15, noseC.Y - (eye.Y - noseC.Y) * 0.1)
				if (Vector2.new(p.X, p.Y) - cheek).Magnitude < spread * 0.3 then
					table.insert(zones.blush, c)
				end
			end
		end
	end
	state.zones = zones
end

-- Where the pore field sits: every nose and near-cheek vertex the stylist can see, thinned to 0.03 studs apart. The same for
-- everybody (Pores.luau scatters them a little), so only open/plugged travels over the network.
local spotsOf = setmetatable({}, { __mode = "k" }) -- [head] = {vertexIndex}
local function poreSpots(head): { number }
	local spots = spotsOf[head]
	if spots then
		return spots
	end
	spots = {}
	for v, tag in head.tags do
		local p, n = head.positions[v], head.normals[v]
		local on = (tag == "nose" and n.Y > -0.6 and n.Z < -0.15 and p.Y < 3) -- not the underside, the nostril folds, nor up between the eyes
			or (tag == "face" and n.Z < -0.5 and math.abs(p.X) < 0.62 and p.Y > 2.64 and p.Y < 2.84) -- over the moustache, under the eyes
		for _, s in if on then spots else {} do
			if (head.positions[s] - p).Magnitude < 0.03 then
				on = false
				break
			end
		end
		if on and #spots < State.MAX_PORES then
			table.insert(spots, v)
		end
	end
	spotsOf[head] = spots
	return spots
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

-- Spots, plugs and pores left, and how many of them lie under a mask that is still on.
function State.plugsLeft(state): (number, number)
	local n, under = 0, 0
	eachPlug(state, function(v)
		n += 1
		under += if not state.peeled and state.mask[state.cellAt[v]] then 1 else 0
	end)
	return n, under
end

-- A peeled mask may go on again if it tore or something is left to pull.
function State.mayRecoat(state): boolean
	return state.peeled ~= false and (state.peeled < 0.95 or State.plugsLeft(state) > 0)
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

-- A pimple sits where the stylist can see and pinch it: not edge-on, behind the nose, in an eye socket or under a moustache.
local function pimpleSpot(p: Vector3, n: Vector3): boolean
	local x, y = math.abs(p.X), p.Y
	return n.Z < -0.6
		and not (x < 0.38 and y > 2.55 and y < 3.05)
		and not (x < 0.66 and y > 2.78 and y < 3.36)
		and not (x < 0.46 and y > 2.36 and y < 2.62)
end

function State.new(head, order, seed: number)
	local rng = Random.new(seed)
	local state = {}
	derive(state, head)

	-- bald patches start at 0 (Shared.Looks); same name fallback as Variety.morph, so the hair drawn is the hair grown
	state.hair = Looks.startHair(head, state.scalp, Faces.hair(Looks.get(seed), order.look, order.name or tostring(seed)))
	state.hair0 = table.clone(state.hair)
	State.clean(state)
	-- the tutorial buzz never goes below the length it asks for: hair cannot grow back, so one swipe with guard 1 would
	-- leave a first customer who can never be finished
	state.minLen = order.minLen or 0
	state.brow = BrowCut.full() -- cells of Shared.BrowCut
	state.wash, state.mask, state.cream = {}, {}, {}
	state.rinsed, state.peeled = false, false

	-- Pimples on plain face skin, blackheads on and around the nose.
	local plain, nosey = {}, {}
	for _, v in state.face do
		local tag = head.tags[v]
		if tag == "face" and pimpleSpot(head.positions[v], head.normals[v]) then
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
	if hasService(order, "pimples") then
		for _, p in pickCells(rng, head, plain, rng:NextInteger(3, 5), 0.25) do
			table.insert(state.pimples, { v = p.v, popped = false })
		end
	end
	state.blackheads = {}
	if hasService(order, "pores") then
		for _, p in pickCells(rng, head, nosey, rng:NextInteger(5, 8), 0.06) do
			table.insert(state.blackheads, { v = p.v, out = false })
		end
	end
	state.poreAt = if hasService(order, "pores") then poreSpots(head) else {} -- [pore] = vertexIndex
	state.pores = table.create(#state.poreAt, State.VAC.layers) -- [pore] = plugs left in it, 0 clear

	state.teeth, state.teeth0 = {}, {}
	local dirty = hasService(order, "teeth")
	for _, n in state.toothIds do
		local s = if dirty then rng:NextNumber(0.6, 1) else rng:NextNumber(0, 0.15)
		state.teeth[n], state.teeth0[n] = s, s
	end
	state.food = nil
	if dirty and #state.toothIds > 0 and rng:NextNumber() < 0.6 then
		state.food = state.toothIds[rng:NextInteger(1, #state.toothIds)]
	end

	state.makeup = { lips = {}, blush = {}, shadow = {} }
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

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- How much a validated op would really change: cells for strokes, 1 for anything else.
function State.workIn(state, op): number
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
		elseif op.t == "vac" then
			n += math.max((state.pores[c] or 0) - op.left, 0)
		elseif state.face[c] then
			local layer = if op.t == "makeup" then state.makeup[op.kind] else state[op.layer]
			n += if (op.again and state.peeled) or layer[c] ~= (if op.t == "makeup" then op.color else true) then 1 else 0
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
		local changed = false
		for _, c in op.cells do
			if (state.pores[c] or 0) > op.left then
				state.pores[c] = op.left
				changed = true
			end
		end
		return changed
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
		local changed = false
		if op.again and op.layer == "mask" and state.peeled then -- a new coat
			state.mask, state.peeled, changed = {}, false, true
		end
		local set = state[op.layer]
		for _, c in op.cells do
			if state.face[c] and not set[c] then
				set[c] = true
				changed = true
			end
		end
		if changed and op.layer == "wash" then
			state.rinsed = false
		elseif changed and op.layer == "mask" then
			state.peeled = false
		end
		return changed
	elseif t == "rinse" then
		if next(state.wash) == nil or state.rinsed then
			return false
		end
		state.rinsed = true
		return true
	elseif t == "peel" then
		if next(state.mask) == nil or state.peeled then
			return false
		end
		local q = math.clamp(tonumber(op.q) or 1, 0, 1) -- peel quality: 1 = set and in one piece
		eachPlug(state, function(v, list, i) -- what was under it comes off with it; a torn mask leaves some, the same for everybody
			if state.mask[state.cellAt[v]] and (q >= 0.95 or i * 0.618034 % 1 < q) then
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
		local layer = state.makeup[op.kind]
		local changed = false
		for _, c in op.cells do
			if state.face[c] and layer[c] ~= op.color then
				layer[c] = op.color
				changed = true
			end
		end
		return changed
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

function State.snapshot(state)
	local teeth, teeth0 = {}, {}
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
		wash = setToList(state.wash),
		mask = setToList(state.mask),
		cream = setToList(state.cream),
		rinsed = state.rinsed,
		peeled = state.peeled,
		pimples = pimples,
		blackheads = blackheads,
		pores = table.concat(state.pores), -- "4434...", "" when not ordered
		teeth = teeth, -- ordered like the sorted tooth numbers
		teeth0 = teeth0,
		food = state.food or false,
		lips = mapToPairs(state.makeup.lips),
		blush = mapToPairs(state.makeup.blush),
		shadow = mapToPairs(state.makeup.shadow),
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
	state.wash, state.mask, state.cream = {}, {}, {}
	for _, layer in { "wash", "mask", "cream" } do
		for _, c in snap[layer] do
			state[layer][c] = true
		end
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
	state.poreAt = if #state.pores > 0 then poreSpots(head) else {}
	state.teeth, state.teeth0 = {}, {}
	for i, n in state.toothIds do
		state.teeth[n], state.teeth0[n] = snap.teeth[i] or 0, snap.teeth0[i] or 0
	end
	state.food = snap.food or nil
	state.makeup = { lips = {}, blush = {}, shadow = {} }
	for kind, layer in state.makeup do
		for _, pair in snap[kind] do
			layer[pair[1]] = pair[2]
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

return State
