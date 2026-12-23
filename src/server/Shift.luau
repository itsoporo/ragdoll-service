-- The shift loop: customers, patience, thirst, ops relay, finishing, shop, co-op cash. Server authority.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Orders = require(Shared.Orders)
local State = require(Shared.CustomerState)
local Net = require(Shared.Net)
local Save = require(script.Parent.Save)

local Shift = {}

local WALK_TIME = 4 -- walk-in before patience starts
local REVEAL_TIME = 6 -- mirror reveal before the customer leaves
local NEXT_DELAY = 3 -- empty chair before the next customer
local TICK = 0.25
local AUTOSAVE = 90

local remotes
local head -- decoded HeadData (needed to build and score states)
local rng = Random.new()
local profiles = {} -- [Player] = profile
local present = {} -- [Player] = true once loaded and connected
local dirty = {}
local chairs = {} -- [chairIndex] = customer record
local nextAt = {}
local buckets = {}

local function now()
	return os.clock()
end

local function allow(player: Player, key: string, rate: number, burst: number): boolean
	local b = buckets[player]
	if not b then
		b = {}
		buckets[player] = b
	end
	local t = now()
	local e = b[key]
	if not e then
		e = { tokens = burst, t = t }
		b[key] = e
	end
	e.tokens = math.min(burst, e.tokens + (t - e.t) * rate)
	e.t = t
	if e.tokens < 1 then
		return false
	end
	e.tokens -= 1
	return true
end

-- Validation helpers (remote input is untrusted).
local function finite(x): boolean
	return type(x) == "number" and x == x and math.abs(x) ~= math.huge
end
local function int(x, lo: number, hi: number): boolean
	return finite(x) and x % 1 == 0 and x >= lo and x <= hi
end
local function vec(v, max: number): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z) and v.Magnitude <= max
end
local function cellList(cells, n: number)
	if type(cells) ~= "table" then
		return nil
	end
	local len = #cells
	if len < 1 or len > State.MAX_CELLS then
		return nil
	end
	local out = table.create(len)
	for k = 1, len do
		if not int(cells[k], 1, n) then
			return nil
		end
		out[k] = cells[k]
	end
	return out
end

-- Returns a fresh op holding only validated fields, or nil.
local function sanitize(op, st)
	if type(op) ~= "table" or type(op.t) ~= "string" then
		return nil
	end
	local t = op.t
	if t == "cut" then
		local cells = cellList(op.cells, #st.scalp)
		if cells and finite(op.len) and op.len >= 0 and op.len <= 1 then
			return { t = t, cells = cells, len = op.len }
		end
	elseif t == "paint" then
		local cells = cellList(op.cells, #st.face)
		if cells and type(op.layer) == "string" and State.LAYERS[op.layer] then
			return { t = t, layer = op.layer, cells = cells }
		end
	elseif t == "makeup" then
		local cells = cellList(op.cells, #st.face)
		if cells and type(op.kind) == "string" and State.MAKEUP_KINDS[op.kind] and int(op.color, 1, #Orders.MAKEUP) then
			return { t = t, kind = op.kind, color = op.color, cells = cells }
		end
	elseif t == "rinse" or t == "peel" or t == "pick" or t == "water" then
		return { t = t }
	elseif t == "suck" then
		if int(op.i, 1, #st.blackheads) then
			return { t = t, i = op.i }
		end
	elseif t == "pop" then
		if int(op.i, 1, #st.pimples) and finite(op.q) then
			return { t = t, i = op.i, q = math.clamp(op.q, 0, 1) }
		end
	elseif t == "brush" then
		if int(op.tooth, 1, 99) and st.teeth[op.tooth] and finite(op.amt) then
			return { t = t, tooth = op.tooth, amt = math.clamp(op.amt, 0, 0.5) }
		end
	elseif t == "massage" then
		if finite(op.amt) then
			return { t = t, amt = math.clamp(op.amt, 0, 0.05) }
		end
	elseif t == "slap" or t == "bump" then
		if vec(op.at, 10) and vec(op.v, 200) then
			return { t = t, at = op.at, v = op.v }
		end
	elseif t == "mistake" then
		if type(op.kind) == "string" and State.MISTAKES[op.kind] then
			return { t = t, kind = op.kind }
		end
	elseif t == "spin" then
		if finite(op.angle) and math.abs(op.angle) < 1000 then
			return { t = t, angle = op.angle }
		end
	end
	return nil
end

local OP_UNLOCK = { cut = "starter", rinse = "wash", peel = "mask", suck = "pores", pop = "pimples",
	brush = "teeth", pick = "teeth", makeup = "makeup", massage = "massage", water = "cooler" }
local PAINT_UNLOCK = { wash = "wash", mask = "mask", cream = "mask" }

local function union()
	local u = { starter = true }
	for p in present do
		for id in profiles[p].unlocked do
			u[id] = true
		end
	end
	return u
end

local function patienceFrac(c): number
	return math.clamp(1 - c.drained / (1.5 * c.order.patience), 0, 1)
end

local function info(c)
	return { order = c.order, seed = c.seed, state = State.snapshot(c.state), patience = patienceFrac(c), thirsty = c.thirsty }
end

local function say(chair: number, text: string)
	remotes.Shop:FireAllClients("say", chair, text)
end

local function spawnCustomer(i: number)
	local order = Orders.generate(rng, union())
	local seed = rng:NextInteger(1, 2 ^ 30)
	local c = {
		order = order, seed = seed, state = State.new(head, order, seed),
		drained = 0, arriveAt = now() + WALK_TIME, thirsty = false, said = {},
	}
	if order.canThirst and rng:NextNumber() < 0.3 then
		c.thirstAt = order.patience * rng:NextNumber(0.25, 0.55)
	end
	chairs[i] = c
	remotes.Shop:FireAllClients("customer", i, info(c))
	task.delay(WALK_TIME, function()
		if chairs[i] == c then
			say(i, order.line)
		end
	end)
end

local function tick(dt: number)
	local count = 0
	for _ in present do
		count += 1
	end
	if count == 0 or not head then
		return
	end
	local active = math.clamp(count, 1, #Config.CHAIRS) -- one chair per player, up to 3
	local t = now()
	for i = 1, #Config.CHAIRS do
		local c = chairs[i]
		if not c then
			if i <= active and t >= (nextAt[i] or 0) then
				spawnCustomer(i)
			end
		elseif not c.done and t >= c.arriveAt then
			c.drained += dt * (if c.thirsty then 2.5 else 1)
			if c.thirstAt and c.drained >= c.thirstAt then
				c.thirstAt = nil
				if not c.state.watered then -- already had a drink: skip
					c.thirsty = true
					c.order.thirsty = true
					say(i, Orders.line(rng, "thirsty"))
				end
			end
			if not c.said.impatient and patienceFrac(c) < 0.35 then
				c.said.impatient = true
				say(i, Orders.line(rng, if c.order.personality == "sleepy" then "sleepy" else "impatient"))
			end
		end
	end
end

local function broadcastMood()
	for i, c in chairs do
		if not c.done then
			remotes.Shop:FireAllClients("mood", i, { patience = patienceFrac(c), thirsty = c.thirsty })
		end
	end
end

local function onOp(player: Player, chair, op)
	if not present[player] or not allow(player, "op", 40, 60) then
		return
	end
	if not int(chair, 1, #Config.CHAIRS) then
		return
	end
	local c = chairs[chair]
	if not c or c.done then
		return
	end
	local clean = sanitize(op, c.state)
	if not clean then
		return
	end
	local need = if clean.t == "paint" then PAINT_UNLOCK[clean.layer] else OP_UNLOCK[clean.t]
	if need and not union()[need] then
		return
	end
	if (clean.t == "massage" or clean.t == "brush") and not allow(player, "rub", 12, 12) then
		return
	end
	if not State.apply(c.state, clean) then
		return
	end
	remotes.Op:FireAllClients(chair, clean, player.UserId)
	if clean.t == "water" and c.thirsty then
		c.thirsty = false
		say(chair, Orders.line(rng, "quenched"))
	elseif clean.t == "slap" and now() - (c.slapSaid or -10) > 3 then
		c.slapSaid = now()
		say(chair, Orders.line(rng, "slap"))
	end
end

local function onHands(player: Player, buf)
	if not present[player] or typeof(buf) ~= "buffer" or buffer.len(buf) > 1000 then
		return
	end
	if not allow(player, "hands", 25, 30) then
		return
	end
	for p in present do
		if p ~= player then
			remotes.Hands:FireClient(p, player.UserId, buf)
		end
	end
end

local function finish(player: Player, chair)
	if not present[player] then
		return nil, "Still loading"
	end
	if not int(chair, 1, #Config.CHAIRS) then
		return nil, "Bad chair"
	end
	local c = chairs[chair]
	if not c or c.done then
		return nil, "No customer here"
	end
	if now() < c.arriveAt then
		return nil, "They just walked in!"
	end
	c.done = true
	local result = Orders.score(c.state, c.order, c.drained)
	result.name = c.order.name
	result.line = Orders.line(rng, result.stars)
	for p in present do
		local prof = profiles[p]
		prof.cash += result.cash
		prof.stars += result.stars
		prof.served += 1
		dirty[p] = true
		remotes.Shop:FireClient(p, "profile", prof)
	end
	remotes.Shop:FireAllClients("result", chair, result)
	say(chair, result.line)
	task.delay(REVEAL_TIME, function()
		if chairs[chair] == c then
			chairs[chair] = nil
			nextAt[chair] = now() + NEXT_DELAY
			remotes.Shop:FireAllClients("customer", chair, nil)
		end
	end)
	return result
end

local function buy(player: Player, id)
	local prof = profiles[player]
	if not prof then
		return false, "Still loading"
	end
	local u = type(id) == "string" and Config.UNLOCK_BY_ID[id]
	if not u then
		return false, "Unknown item"
	end
	if prof.unlocked[id] then
		return false, "Already owned"
	end
	local prev = Config.UNLOCKS[u.index - 1]
	if prev and not prof.unlocked[prev.id] then
		return false, "Unlock " .. prev.name .. " first"
	end
	if prof.cash < u.price then
		return false, "Need $" .. (u.price - prof.cash) .. " more"
	end
	prof.cash -= u.price
	prof.unlocked[id] = true
	dirty[player] = nil
	remotes.Shop:FireClient(player, "profile", prof)
	task.spawn(Save.save, player, prof)
	return true, "Unlocked " .. u.name .. "!"
end

local function onRequest(player: Player, kind, arg)
	if not allow(player, "req", 6, 10) then
		return nil, "Slow down"
	end
	if kind == "sync" then
		local deadline = now() + 15
		while not profiles[player] and player.Parent and now() < deadline do
			task.wait(0.2)
		end
		local list = {}
		for i = 1, #Config.CHAIRS do
			local c = chairs[i]
			list[i] = if c and not c.done then info(c) else false
		end
		return { profile = profiles[player], chairs = list }
	elseif kind == "finish" then
		return finish(player, arg)
	elseif kind == "buy" then
		return buy(player, arg)
	end
	return nil, "Unknown request"
end

local function onPlayer(player: Player)
	local profile, persistent = Save.load(player)
	if not player.Parent then
		Save.forget(player)
		return
	end
	profiles[player] = profile
	-- Start only once the device has loaded (mobile pre-roll ads); pcall in case Presence is unavailable.
	local t0 = now()
	while player.Parent and now() - t0 < 120 do
		local ok, presence = pcall(function()
			return player.Presence
		end)
		if not ok or presence == Enum.PlayerPresence.Connected then
			break
		end
		task.wait(0.25)
	end
	if not player.Parent then
		return
	end
	present[player] = true
	for i = 1, #Config.CHAIRS do
		if not chairs[i] then
			nextAt[i] = math.max(nextAt[i] or 0, now() + 3) -- give the client a moment to sync first
		end
	end
	remotes.Shop:FireClient(player, "profile", profile)
	if not persistent and game.PlaceId ~= 0 then
		remotes.Shop:FireClient(player, "toast", "Saving is unavailable right now. Progress this session may not be kept.")
	end
end

local function onLeave(player: Player)
	present[player] = nil
	local prof = profiles[player]
	if prof then
		Save.save(player, prof)
	end
	profiles[player], dirty[player], buckets[player] = nil, nil, nil
	Save.forget(player)
end

local function loadHead()
	local meshes = Shared:WaitForChild("meshes", 30)
	local md = Shared:WaitForChild("MeshData", 30)
	local data = meshes and meshes:WaitForChild("HeadData", 30)
	if not (md and data) then
		return nil
	end
	local ok, res = pcall(function()
		return require(md).decode(require(data))
	end)
	if not ok then
		warn("[Shift] head data failed to load:", res)
		return nil
	end
	return res
end

function Shift.start()
	remotes = Net.get()
	remotes.Request.OnServerInvoke = onRequest
	remotes.Op.OnServerEvent:Connect(onOp)
	remotes.Hands.OnServerEvent:Connect(onHands)
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(onLeave)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end

	game:BindToClose(function()
		local pending = 0
		for p, prof in profiles do
			pending += 1
			task.spawn(function()
				Save.save(p, prof)
				pending -= 1
			end)
		end
		local t0 = now()
		while pending > 0 and now() - t0 < 25 do
			task.wait(0.1)
		end
	end)

	task.spawn(function()
		while not head do
			head = loadHead()
			if not head then
				warn("[Shift] waiting for Shared.meshes.HeadData + Shared.MeshData")
				task.wait(5)
			end
		end
	end)

	task.spawn(function()
		local last, moodAt, saveAt = now(), 0, now() + AUTOSAVE
		while true do
			task.wait(TICK)
			local t = now()
			tick(t - last)
			last = t
			if t >= moodAt then
				moodAt = t + 1
				broadcastMood()
			end
			if t >= saveAt then
				saveAt = t + AUTOSAVE
				for p in dirty do
					dirty[p] = nil
					task.spawn(Save.save, p, profiles[p])
				end
			end
		end
	end)
end

return Shift
