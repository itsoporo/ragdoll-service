-- Server side of the long game: regulars who remember you, collection book, goals + streak, cosmetics,
-- leaderboards. Rules and data live in Shared.MetaConfig; Shift calls onSpawn/onFinish. Saved in profile.meta.
-- Remotes (in ReplicatedStorage.Remotes, created here):
--   MetaRequest RemoteFunction (kind, arg): "get" -> {meta, day}; "buy"/"equip" (itemId) -> ok, message;
--     "wear" ({id, left, off}) -> ok, message: a piece of jewellery on (off) one hand;
--     "board" ("global"|"week"|"friends") -> {{name, value, me}} | nil, "offline"
--   MetaEvent RemoteEvent server->client: ("visit", summary) after each finish you helped with.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Orders = require(Shared.Orders)
local MC = require(Shared.MetaConfig)
local Furnishings = require(Shared.Furnishings)
local State = require(Shared.CustomerState)
local Patience = require(Shared.Patience)
local Net = require(Shared.Net)
local Save = require(script.Parent.Save)
local Passes = require(script.Parent.Passes)
local Analytics = require(script.Parent.Analytics)

local Meta = {}

local ctx -- {profiles = {[Player]=profile}} (Shift's); who is there for a customer c is c.salon.present (server/Room.luau)
local remotes, metaEvent
local rng = Random.new()
local ready = setmetatable({}, { __mode = "k" }) -- [profile] = "clean" once sanitized, "equipped" after the initial outfit check starts
local visiting = setmetatable({}, { __mode = "k" }) -- [customer record] = true while a regular sits there
local buckets = {}

local function today(): number
	return MC.dayOf(os.time())
end

local function ensure(prof)
	if not ready[prof] then
		local m = if type(prof.meta) == "table" then prof.meta else {}
		if type(prof.grudges) == "table" and m.grudges == nil then
			m.grudges = prof.grudges -- old saves kept grudges beside meta; one memory now
		end
		prof.meta, prof.grudges = MC.sanitize(m), nil
		ready[prof] = "clean"
	end
	MC.refresh(prof.meta, today(), prof.unlocked or {}, prof.off)
	return prof.meta
end

-- One memory per player: regulars (meta.regs) and grudges (meta.grudges, Reactions.luau) both live here.
function Meta.memory(prof)
	return ensure(prof)
end

local function allow(player: Player): boolean
	local t = os.clock()
	local b = buckets[player] or { tokens = 8, t = t }
	buckets[player] = b
	b.tokens = math.min(8, b.tokens + (t - b.t) * 3)
	b.t = t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function setEquipAttribute(player: Player, meta)
	-- For co-op display of other players' cosmetics (MetaUI).
	player:SetAttribute("MetaEquip", MC.equipString(meta))
end

local function showProfile(player: Player, prof)
	if ctx.show then
		ctx.show(player) -- (a guest is shown the owner's money beside their own things: Room.profile)
	else
		remotes.Shop:FireClient(player, "profile", prof)
	end
end

-- A save from before the Jewelry Box (both hands full) was refunded. While Roblox does not say, what was saved stays on.
local function checkBox(player: Player, prof)
	if Passes.owns(player, "jewelryBox") == false and ctx.profiles[player] == prof and MC.oneHand(ensure(prof).equip) then
		setEquipAttribute(player, prof.meta)
		showProfile(player, prof)
	end
end

local function unionServices(s) -- haircut styles and service kinds anyone in this salon has unlocked
	local u = { starter = true }
	for p in if s.mode ~= "compete" and s.host then { [s.host] = true } else s.present do -- (Room.owner's supplies)
		local prof = ctx.profiles[p]
		for id in (prof and prof.unlocked or {}) do
			u[id] = true
		end
	end
	local styles = {}
	for _, unlock in Config.UNLOCKS do
		if u[unlock.id] then
			for _, s in unlock.services do
				styles[s] = true
			end
		end
	end
	return styles
end

----------------------------------------------------------------------------------------------------
-- Leaderboards: OrderedDataStores keyed by UserId (also registrable as the platform Friends/Global board).
local LB_FLUSH = 60
local LB_CACHE = 60
local allTime, weekName
local function openStars() -- tried again before each use: data stores may be down when the server starts
	if not allTime and game.PlaceId ~= 0 then
		local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "FloppySalon_Stars")
		allTime = if ok then store else nil
	end
	return allTime
end
local pending = {} -- [userId] = {total = lifetime stars, weeks = {[week] = stars earned in it, not on the board yet}}
local boardCache = {} -- [key] = {t, list}
local names = {} -- [userId] = display name

local function weekStore(week: number)
	if not allTime then
		return nil
	end
	local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "FloppySalon_WeekStars", "w" .. week)
	return if ok then store else nil
end

local function flush(uid: number?)
	if game.PlaceId == 0 then
		table.clear(pending)
		return
	elseif not openStars() then
		return -- kept for the next round
	end
	for id, e in table.clone(pending) do -- a copy: the writes yield, and new stars keep arriving
		if (not uid or id == uid) and pending[id] == e then
			pending[id] = nil
			local total, left = math.floor(e.total), {}
			local okTotal = pcall(allTime.UpdateAsync, allTime, tostring(id), function(old)
				return if total > (old or 0) then total else nil -- a late retry: another server may have written a newer total
			end)
			for week, n in e.weeks do
				local store = weekStore(week)
				if not (store and pcall(store.IncrementAsync, store, tostring(id), n)) then
					left[week] = n
				end
			end
			if not okTotal or next(left) then -- back in line, on top of anything earned meanwhile; stars already counted stay out
				local now = pending[id] or { total = 0, weeks = {} }
				now.total = math.max(now.total, e.total)
				for week, n in left do
					now.weeks[week] = (now.weeks[week] or 0) + n
				end
				pending[id] = now
			end
		end
	end
end

local function nameOf(ids)
	local missing = {}
	for _, id in ids do
		if not names[id] then
			local p = Players:GetPlayerByUserId(id)
			if p then
				names[id] = p.DisplayName
			else
				table.insert(missing, id)
			end
		end
	end
	if #missing > 0 then
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, missing)
		if ok and type(infos) == "table" then
			for _, info in infos do
				names[info.Id] = info.DisplayName
			end
		end
	end
end

-- Top entries of a store: {{userId, value}} or nil.
local function top(store, size: number)
	local ok, page = pcall(function()
		return store:GetSortedAsync(false, size):GetCurrentPage()
	end)
	if not ok then
		return nil
	end
	local out = {}
	for _, e in page do
		local id = tonumber(e.key)
		if id then
			table.insert(out, { id, e.value })
		end
	end
	return out
end

local function friendSet(player: Player)
	local set = { [player.UserId] = true }
	local ok, pages = pcall(Players.GetFriendsAsync, Players, player.UserId)
	if not ok then
		return set
	end
	for _ = 1, 5 do -- shortcut: first 5 pages (~250 friends) only; fine for a salon board
		for _, f in pages:GetCurrentPage() do
			set[f.Id] = true
		end
		if pages.IsFinished or not pcall(pages.AdvanceToNextPageAsync, pages) then
			break
		end
	end
	return set
end

local function board(player: Player, kind: string)
	if not openStars() then
		return nil, "offline"
	end
	local key = if kind == "friends" then "f" .. player.UserId else kind
	local cached = boardCache[key]
	if cached and os.clock() - cached.t < LB_CACHE then
		return cached.list
	end
	local rows
	if kind == "week" then
		local store = weekStore(MC.weekOf(today()))
		rows = store and top(store, 25)
	elseif kind == "global" then
		rows = top(allTime, 25)
	else
		-- shortcut: friends from the global top 100 plus you; the platform Friends view (Creator Hub) covers everyone.
		local all = top(allTime, 100)
		if all then
			local friends = friendSet(player)
			rows = {}
			local mine = false
			for _, r in all do
				if friends[r[1]] then
					table.insert(rows, r)
					mine = mine or r[1] == player.UserId
				end
			end
			local prof = ctx.profiles[player]
			if not mine and prof then
				table.insert(rows, { player.UserId, math.floor(prof.stars or 0) })
				table.sort(rows, function(a, b)
					return a[2] > b[2]
				end)
			end
		end
	end
	if not rows then
		return nil, "offline"
	end
	local ids = {}
	for _, r in rows do
		table.insert(ids, r[1])
	end
	nameOf(ids)
	local list = {}
	for _, r in rows do
		table.insert(list, { name = names[r[1]] or ("Player " .. r[1]), value = r[2], id = r[1] })
	end
	boardCache[key] = { t = os.clock(), list = list }
	return list
end

----------------------------------------------------------------------------------------------------
-- Customers

function Meta.resume(c)
	visiting[c] = true
end

-- Called by Shift after the customer record is built, before it is announced. May turn it into a regular.
function Meta.onSpawn(c, head)
	if not ctx or not head or c.order.tutorial or c.order.grudge or c.order.guide then
		return
	end
	local hosts = {}
	for p in c.salon.present do
		if ctx.profiles[p] then
			table.insert(hosts, p)
		end
	end
	if #hosts == 0 then
		return
	end
	local host = hosts[rng:NextInteger(1, #hosts)]
	local prof = ctx.profiles[host]
	local meta = ensure(prof)
	local busy = {}
	for other in visiting do
		if not other.done and other.meta and other.salon == c.salon then
			busy[other.meta.reg] = true
		end
	end
	local reg, booked = MC.expected(meta, prof.served or 0, today())
	if reg and busy[reg.id] then
		reg, booked = nil, false
	end
	reg = reg or (if rng:NextNumber() <= MC.REGULAR_CHANCE then MC.pickRegular(rng, meta, prof.served or 0, busy) else nil)
	if not reg then
		return
	end
	local rec = meta.regs[reg.id]
	local kind = MC.visitKind(reg, rec)
	local order = c.order
	order.name = reg.name
	order.look = MC.look(reg)
	if reg.personality == "vip" and order.personality ~= "vip" then
		order.price = math.floor(order.price * 1.3)
	elseif reg.personality ~= "vip" and order.personality == "vip" then
		order.price = math.floor(order.price / 1.3)
	end
	order.personality = reg.personality
	order.regular = reg.id
	if kind == "finale" then
		MC.finaleOrder(reg, order, unionServices(c.salon))
	end
	-- same face every visit: the look (Shared.Looks) and starting hair come from the seed
	c.seed = MC.lookSeed(reg)
	c.state = State.new(head, order, c.seed)
	if booked and meta.regs[reg.id] then
		order.booked = true -- the booking itself is settled by recordVisit: leaving mid-visit must not lose it
		order.price = math.floor(order.price * 1.25) -- keeping an appointment pays
	end
	if kind == "slapped" then
		order.grudge = { owner = host.UserId } -- wary like slapped walk-ins (Reactions)
	end

	-- Fix-it visit: they want the botched style again. Evidence: last cut grown back (only if they get a cut).
	local styles = unionServices(c.salon)
	local cut
	for _, s in order.services do
		if s.kind == "haircut" then
			cut = s
		end
	end
	local hair = rec and MC.decodeHair(rec.hair, #c.state.scalp)
	local want = if kind == "botched" and rec.style and styles[rec.style] then rec.style else nil
	if (want or hair) and not cut then
		cut = { kind = "haircut" }
		table.insert(order.services, 1, cut) -- haircuts do not change State.new, so the state stays valid
		order.price += 15
		order.patience += 25
		want = want or (if styles[reg.style] then reg.style else "trim")
	end
	if cut and want then
		cut.style, cut.label = want, Orders.STYLES[want]
	end
	if hair and cut then
		local targets = table.create(#c.state.scalp)
		for i, v in c.state.scalp do
			targets[i] = Orders.hairTarget(cut.style, head.positions[v], head.normals[v])
		end
		local grown = MC.regrow(hair, targets, MC.GROWTH)
		for i, h in grown do
			c.state.hair[i] = h
		end
		State.clean(c.state) -- that hair fell last time
	end

	local other
	for id in meta.regs do
		if id ~= reg.id then
			other = MC.REG_BY_ID[id].name
			break
		end
	end
	order.line = MC.arrivalLine(reg, rec, kind, rng, other) .. " " .. MC.requestText(order, kind == "botched")
	c.meta = { reg = reg.id, host = host, kind = kind, other = other, before = if kind == "finale" then MC.encodeHair(c.state.hair) else nil }
	visiting[c] = true
end

-- Called by Shift in finish() after scoring, before cash is paid. Adds the friend bonus to result.cash,
-- updates every helper's regulars, book, goals, streak and leaderboard numbers.
function Meta.onFinish(c, result)
	if not ctx then
		return
	end
	local order, state = c.order, c.state
	local reg = c.meta and MC.REG_BY_ID[c.meta.reg]
	local slaps = state.slaps or 0
	if reg then
		local hostProf = ctx.profiles[c.meta.host]
		local rec = hostProf and hostProf.meta and hostProf.meta.regs[reg.id]
		local bonus = if result.unpaid then 0 else MC.friendBonus(order.price, rec and rec.hearts or 0, reg)
		result.cash += bonus
		result.tip += bonus
		result.friendBonus = bonus
		result.line = MC.reactionLine(reg, result.stars, slaps, rng, c.meta.other)
		if c.meta.kind == "finale" then
			result.line, result.headline = MC.finaleText(reg, result.stars)
		end
		result.regular = reg.id
	end

	local stats, stamps, cutStyle = MC.visitStats(order, state, result, reg ~= nil)
	local hair = if cutStyle then MC.encodeHair(state.hair) else nil
	local cover
	if c.meta and c.meta.before and hair and result.stars >= 3 then
		local n = 0
		for _ in state.makeup.lips do
			n += 1
		end
		cover = { before = c.meta.before, after = hair, style = cutStyle, lips = n > #state.zones.lips / 2, stars = result.stars }
	end

	local day = today()
	for p in c.salon.present do
		local prof = ctx.profiles[p]
		if prof and (not c.helpers or c.helpers[p]) then -- only people who worked on this customer
			local meta = ensure(prof)
			local summary = { name = order.name, goals = {}, stamps = {}, rewards = {} }
			local pstats, pstamps = table.clone(stats), table.clone(stamps)
			if reg then
				local delta, first = MC.recordVisit(meta, reg, { stars = result.stars, slaps = slaps, style = cutStyle, hair = hair, kind = c.meta.kind, day = day, cover = cover, waited = Patience.zone(result.patience or 1) == "red" })
				local rec = meta.regs[reg.id]
				pstats.hearts = math.max(delta, 0)
				summary.regular = { id = reg.id, name = reg.name, hearts = rec.hearts, delta = delta, first = first, bonus = result.friendBonus, booked = rec.appt ~= nil,
					cover = cover ~= nil, finaleNext = MC.visitKind(reg, rec) == "finale" }
				if not result.unpaid then -- a full regulars page pays cash
					table.insert(pstamps, { "reg_" .. reg.id, if rec.hearts >= MC.BEST_FRIEND then 2 else 1 })
				end
			end
			local newStamps = 0
			for _, st in pstamps do
				if MC.bookMark(meta, st[1], st[2]) then
					newStamps += 1
					table.insert(summary.stamps, { name = MC.ENTRY[st[1]].name, gold = st[2] == 2 })
				end
			end
			pstats.book = newStamps
			for _, d in MC.progress(meta, pstats) do
				prof.cash += d.goal.r
				if not result.unpaid then
					Furnishings.earn(prof, Furnishings.GOAL)
				end
				table.insert(summary.goals, { text = MC.goalText(d.goal), reward = d.goal.r, weekly = d.weekly })
			end
			local streakBonus = MC.updateStreak(meta, day)
			if streakBonus > 0 then
				prof.cash += streakBonus
				summary.streak = { n = meta.streak.n, bonus = streakBonus }
			end
			for _, r in MC.bookRewards(meta) do
				prof.cash += r.cash
				meta.owned[r.item] = true
				table.insert(summary.rewards, { page = r.page.name, gold = r.gold, cash = r.cash, item = MC.ITEM_BY_ID[r.item].name })
			end
			metaEvent:FireClient(p, "visit", summary)
			if prof.demo then
				continue -- don't publish test stars or erase the real slot's pending stars
			end
			local e = pending[p.UserId] or { total = 0, weeks = {} }
			local stars = if result.unpaid then 0 else result.stars
			e.total = math.max(e.total, (prof.stars or 0) + stars) -- keep the best slot until flush; Shift adds these stars next
			if stars > 0 then
				local week = MC.weekOf(day)
				e.weeks[week] = (e.weeks[week] or 0) + stars
			end
			pending[p.UserId] = e
		end
	end
	visiting[c] = nil
end

----------------------------------------------------------------------------------------------------
-- Requests
local function onRequest(player: Player, kind, arg)
	if not ctx or not allow(player) then
		return nil, "Slow down"
	end
	local prof = ctx.profiles[player]
	local box = prof and (kind == "buy" or kind == "wear") and Passes.owns(player, "jewelryBox") == true
	if not prof or ctx.profiles[player] ~= prof then -- the pass check can yield across a slot change
		return nil, "Still loading"
	end
	local meta = ensure(prof)
	if kind == "get" then
		return { meta = meta, day = today() }
	elseif kind == "buy" then
		local ok, message, price = MC.canBuy(meta, prof.cash or 0, if type(arg) == "string" and #arg <= 40 then arg else nil, prof.served)
		if ok then
			local it = MC.ITEM_BY_ID[arg]
			prof.cash -= price
			Analytics.cash(player, -price, prof.cash, "Shop", arg)
			meta.owned[arg] = true
			if it.occupies then
				MC.wear(meta.equip, arg, false, box)
			else
				meta.equip[it.slot] = arg
			end
			setEquipAttribute(player, meta)
			showProfile(player, prof)
			task.spawn(Save.save, player, prof)
		end
		return ok, message
	elseif kind == "equip" then
		local it = type(arg) == "string" and MC.ITEM_BY_ID[arg]
		if not it or it.occupies or not MC.owns(meta, arg) then
			return false, "You don't own that yet"
		end
		if it.slot == "glove" then
			meta.pickedLilac = if arg == MC.DEFAULT_EQUIP.glove then true else nil
		end
		meta.equip[it.slot] = arg
		setEquipAttribute(player, meta)
		showProfile(player, prof)
		return true, "Equipped " .. it.name
	elseif kind == "wear" then
		local id = type(arg) == "table" and arg.id
		local it = type(id) == "string" and MC.ITEM_BY_ID[id]
		if not it or not it.occupies or not MC.owns(meta, id) then
			return false, "You don't own that yet"
		end
		local left = arg.left == true
		if arg.off == true then
			local key = it.slot .. (if left then "L" else "R")
			if meta.equip[key] == id then
				MC.takeOff(meta.equip, key)
			end
		else
			MC.wear(meta.equip, id, left, box)
		end
		setEquipAttribute(player, meta)
		showProfile(player, prof)
		return true, if arg.off == true then it.name .. " is off" else "Wearing " .. it.name
	elseif kind == "board" then
		if arg ~= "global" and arg ~= "week" and arg ~= "friends" then
			return nil, "Unknown board"
		end
		return board(player, arg)
	end
	return nil, "Unknown request"
end

local function remote(class: string, name: string)
	local folder = remotes.Op.Parent
	local r = folder:FindFirstChild(name) or Instance.new(class)
	r.Name = name
	r.Parent = folder
	return r
end

-- context: Shift's profiles table (shared by reference).
function Meta.start(context)
	ctx = context
	remotes = Net.get()
	remote("RemoteFunction", "MetaRequest").OnServerInvoke = onRequest
	metaEvent = remote("RemoteEvent", "MetaEvent")

	local ok, err = pcall(MC.selfTest)
	if not ok then
		warn("[Meta] MetaConfig.selfTest failed:", err)
	end

	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
		task.spawn(flush, p.UserId)
	end)
	Passes.start()
	-- Equip attribute once the profile has loaded (Shift loads it).
	task.spawn(function()
		while true do
			for p, prof in ctx.profiles do
				if ready[prof] ~= "equipped" then
					setEquipAttribute(p, ensure(prof))
					ready[prof] = "equipped"
					task.spawn(checkBox, p, prof)
				end
			end
			task.wait(2)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(LB_FLUSH)
			flush()
		end
	end)
	game:BindToClose(function()
		flush()
	end)
end

return Meta
