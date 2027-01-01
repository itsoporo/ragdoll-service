-- Surprises, server and client (run by selftest.luau, which hands over its fakes as `kit`). The rules' own test: Shared.Surprises.selfTest.
local kit = ...
local check, run, count, seated = kit.check, kit.run, kit.count, kit.seated
local Rules = kit.loaded["shared/Surprises"]
-- A surprise of our own, so that nothing here depends on the real ones.
local Stub = { id = "stub", ready = true, weight = 1, every = 0.1, secs = 30, bonus = { found = 0.15 }, cost = { found = 1 }, props = {}, lends = { "foam" }, says = { start = { "Oh?" }, found = { "Ah!" } },
	steps = { { title = "Look!", text = "Pull it out.", empty = true } } }
function Stub.new() return { over = false } end
function Stub.act(state, a)
	if a.k ~= "done" or state.over then
		return false
	end
	state.over = true
	return true
end
function Stub.done(state) return if state.over then "found" else nil end

-- Everybody eligible gets it, as soon as they are cut; the real list is put back afterwards.
local function with(f)
	return function()
		local chance, start, late, list = Rules.CHANCE, Rules.START, Rules.LATE, Rules.LIST
		Rules.CHANCE, Rules.START, Rules.LATE, Rules.LIST, Rules.BY_ID.stub = 1, { -9, -9 }, 9, { Stub }, Stub
		local ok, err = xpcall(f, debug.traceback)
		Rules.CHANCE, Rules.START, Rules.LATE, Rules.LIST, Rules.BY_ID.stub = chance, start, late, list, nil
		assert(ok, err)
	end
end
local function salon(day, restless, n)
	table.clear(kit.sleepers)
	local room = kit.newRoom(nil, restless)
	room.day = day
	room.start()
	local who = {}
	for i = 1, n or 1 do
		who[i] = room.join(i)
	end
	run(14)
	return room, who, room.Room.of(who[1]).chairs[1]
end
local function said(p, k) -- the last such message, and how many
	local last, n = nil, 0
	for _, m in p.got do
		if m[1] == "surprise" and m[3].k == k then
			last, n = m[3], n + 1
		end
	end
	return last, n
end
local at = 0
local function snip(room, p)
	at += 1
	room.op(p, 1, { t = "cut", cells = { at }, len = 0.9 })
end
local function free(room, p, on)
	room.op(p, 1, { t = "surprise", k = "free", on = on })
end
local function act(room, p, a)
	room.op(p, 1, { t = "surprise", k = "act", a = a })
end

-- Rules.SURE, with the real list and the real odds. ready = what changes before the day goes on. Returns how many had it.
local function sureDay(n, ready, calls)
	local got, day = 0, nil
	kit.loaded["shared/Config"].CALLS = calls == true
	local room, who = salon(Rules.SURE.day, true, n)
	local s = room.Room.of(who[1])
	day = s.shift
	if ready then
		ready(room, s, who)
	end
	kit.loaded["shared/Config"].CALLS = false
	local visits = {}
	for _ = 1, 400 do
		for i, c in s.chairs do
			local rang = c.call ~= nil
			if rang then -- (nobody answers: an ordinary customer)
				room.request(who[1], "seated", c.visit)
			elseif s.shift.n == Rules.SURE.day and not visits[c.visit] then
				visits[c.visit] = true
				got += if c.surprise then 1 else 0
				if c.surprise then
					local o = c.order
					assert((calls or c.surprise.def.id == "property") and not (o.guide or o.lent or o.tutorial), "the right one, and no lesson")
				end
			end
			if not c.done and not c.waiting and not rang then
				for cell = 1, 60 do
					c.work[who[1]] = (c.work[who[1]] or 0) + 1
				end
				c.workAt = c.workAt or room.Room.now(s) - 99
				room.request(who[1], "finish", i)
			end
			for _, p in who do
				room.request(p, "seated", c.visit)
				room.request(p, "nextCustomer", c.visit)
			end
		end
		run(1)
		local over = day.spawned >= day.size
		for _, c in s.chairs do
			over = over and c.done and visits[c.visit]
		end
		if over then
			break
		end
	end
	assert(day.spawned >= day.size, "the whole day went by")
	return got, day
end
check("server/Surprises: day 2 brings the lost property once, whatever they bought, alone or together", function()
	for try = 1, 12 do
		for n = 1, 3 do
			local got = sureDay(n)
			assert(got == 1, n .. " here: " .. got)
			got = sureDay(n, nil, true)
			assert(got == 1, n .. " here, with two phones nobody answers: " .. got)
			got = sureDay(n, function(room, s, who) -- in the middle of the day at the update: nobody had it, only the last one is still to come, and they just went shopping
				s.shift.had.surprise = nil
				s.shift.spawned = s.shift.size - 1
				for _, c in s.chairs do
					c.surprise = nil
				end
				for _, p in who do
					room.profiles[p].unlocked.pimples = true
					room.profiles[p].fresh = { "pimples" }
				end
			end)
			assert(got == 1, n .. " here, the last one: " .. got)
			got = sureDay(n, function(room, s, who) -- the first is the one with a tool on loan
				local c = s.chairs[1]
				c.surprise, s.shift.had.surprise, c.order.lent = nil, nil, "maskbrush"
			end)
			assert(got == 1, n .. " here, after a loan: " .. got)
		end
	end
end)

-- Two Phones (server/Callers, Shared.Callers) and the sandwich. Day `day`, its first customer served; returns whoever comes next, solo behind the cover.
local function rings(day, n, before)
	local Config = kit.loaded["shared/Config"]
	local was = Config.CALLS
	Config.CALLS = true
	local room, who, c = salon(day, true, n)
	assert(not c.call, "never the first of the day")
	if before then
		before(room, who, c)
	end
	c.order.fresh, c.workAt, c.work[who[1]] = nil, room.Room.now(c.salon) - 99, 99
	room.request(who[1], "finish", 1)
	room.request(who[1], "nextCustomer", c.visit)
	run(if n then 12 else 1)
	local nxt = room.Room.of(who[1]).chairs[1]
	return room, who, nxt, function() Config.CALLS = was end
end
local function told(p, kind)
	local last, times = nil, 0
	for _, m in p.got do
		if m[1] == kind then
			last, times = m[3], times + 1
		end
	end
	return last, times
end
local CallList = kit.loaded["shared/Callers"]

check("server/Callers: two ring before the day's second customer, once, and the one you answer comes", function()
	local room, who, c, back = rings(5)
	local p, s = who[1], c.salon
	assert(c.call and c.call[1] == "remote" and c.call[2] == "phone" and c.waiting == "cover" and not c.surprise, "the first call is always the same two")
	assert(seated(p, 1).call[1] == "remote" and not seated(p, 1).call.till, "told with the customer")
	for _, bad in { { t = "call" }, { t = "call", k = "pick" }, { t = "call", k = "pick", i = 3 }, { t = "call", k = "pick", i = "1" }, { t = "call", k = "pick", i = 1.5 } } do
		room.op(p, 1, bad)
	end
	assert(c.call and not told(p, "call"), "junk answers nobody")
	room.op(p, 1, { t = "call", k = "ring" })
	room.op(p, 1, { t = "call", k = "pick", i = 1 })
	local over = told(p, "call")
	assert(not c.call and c.order.call == "remote" and over.i == 1 and over.id == "remote" and over.visit == c.visit, "answered")
	assert(c.surprise.def.id == "property" and Rules.BY_ID.property.ITEMS[c.surprise.state.item] == "remote" and said(p, "start").id == "property", "and it is in their hair")
	assert(p.profile.call.pick == "remote" and p.profile.call.snub == "phone" and p.profile.propertyTurn % 3 == 1, "remembered")
	room.op(p, 1, { t = "call", k = "pick", i = 2 })
	assert(c.order.call == "remote" and select(2, told(p, "call")) == 1, "the first answer counts")
	room.request(p, "seated", c.visit)
	run(1)
	assert(told(p, "say") == CallList.BY_ID.remote.hello, "and says who it is")
	c.workAt, c.work[p] = room.Room.now(s) - 99, 99
	room.request(p, "finish", 1)
	room.request(p, "nextCustomer", c.visit)
	run(1)
	assert(s.chairs[1] ~= c and not s.chairs[1].call, "once a day")
	back()
end)

check("server/Callers: nobody answered: an ordinary customer, on the day of the sure surprise with that one", function()
	for _, how in { "over", "late", "seated", "stroke" } do
		local room, who, c, back = rings(2, nil, function(room, who, c) -- (nobody had the sure one yet: they came for something they bought)
			c.surprise, c.salon.shift.had.surprise = nil, nil
			who[1].profile.surprises = { property = true }
		end)
		local p = who[1]
		assert(c.call and CallList.BY_ID[c.call[1]].surprise and CallList.BY_ID[c.call[2]].surprise, "both bring one")
		if how ~= "seated" then
			room.op(p, 1, { t = "call", k = "ring" })
		end
		if how == "over" then
			room.op(p, 1, { t = "call", k = "over" })
		elseif how == "late" then
			run(CallList.SECS + CallList.GRACE - 1)
			assert(c.call, "not before both hang up")
			run(2)
		elseif how == "seated" then
			room.request(p, "seated", c.visit)
		else
			snip(room, p)
		end
		assert(not c.call and not c.order.call and told(p, "call").i == nil and not p.profile.call, how)
		assert(c.surprise and c.surprise.def.id == "phone", "the sure one is one they have not met: " .. how)
		back()
	end
end)

check("server/Callers: together the phones ring first and they come in by the door; the first answer counts", function()
	local room, who, c, back = rings(5, 2)
	assert(c.call and not c.walkAt and not c.waiting and c.arriveAt == math.huge, "nobody in the chair yet")
	room.op(who[2], 1, { t = "call", k = "over" })
	assert(c.call, "one alone cannot hang up for both")
	room.op(who[2], 1, { t = "call", k = "pick", i = 2 })
	room.op(who[1], 1, { t = "call", k = "pick", i = 1 })
	assert(c.order.call == "phone" and c.walkAt and told(who[1], "call").i == 2 and c.surprise.def.id == "phone", "the first one")
	back()
	room, who, c, back = rings(5, 2)
	run(CallList.SECS + CallList.GRACE + 1)
	assert(not c.call and c.walkAt and not c.order.call, "or nobody, and they come all the same")
	back()
end)

check("server/Callers: what each of them brings, never before a VIP, a purchase or in Compete", function()
	local room, who, c, back = rings(9)
	local p, s = who[1], c.salon
	local Callers = room.Callers
	local function answer(id)
		c.call, c.order.call, c.surprise, c.thirstAt, s.lastSurprise = { id, "gum", till = 0 }, nil, nil, nil, nil
		Callers.close(1, c, 1)
		return c
	end
	for _, caller in CallList.LIST do
		answer(caller.id)
		assert((c.surprise and c.surprise.def.id) == caller.surprise, caller.id)
	end
	answer("thirsty")
	assert(c.thirstAt and c.thirstAt < c.order.patience * 0.2, "thirsty soon")
	local Orders = kit.loaded["shared/Orders"]
	local function tip(id, waited)
		c.order.call = id
		return Orders.score(c.state, c.order, waited)
	end
	local plain = tip(nil, 0)
	assert(tip("rush", 0).tip >= plain.tip and tip("gum", 0).tip == plain.tip)
	s.testCall = "sneezy"
	c.order.call = nil
	local call = Callers.offer(s, c)
	assert(call[1] == "sneezy" and call[2] == "remote" and not s.testCall, "the test keys")
	s.shift.had.call = nil
	assert(Callers.due(s))
	s.mode = "compete"
	assert(not Callers.due(s), "not in Compete")
	s.mode = nil
	room.Config.CALLS = false
	assert(not Callers.due(s), "the flag")
	c.order.guide = "brush"
	assert(not Callers.offer(s, c), "nothing else to learn")
	back()
end)

-- client/Callers or client/Sandwich on a fake screen: w.frame(secs, parked, free) moves it on at 30 frames a second.
local function stage(source, name)
	local w = { sounds = {}, sent = {}, words = {}, gone = 0, infos = {}, views = {}, lobby = { shared = { paused = false } }, calm = false, free = true }
	local camera = { ViewportSize = Vector2.new(1280, 720), FieldOfView = 60, CFrame = CFrame.new(0, 5, 0) }
	local function thing(class)
		return { ClassName = class, Pressed = { Connect = function(_, f) w.press = w.press or {} table.insert(w.press, f) end }, Destroy = function() w.gone += 1 end }
	end
	local function part()
		return { Size = Vector3.one, PivotOffset = CFrame.identity, PivotTo = function(self, cf) self.at = cf end, Destroy = function() w.gone += 1 end }
	end
	local function glove(left)
		return { left = left, pose = "rest_open", rig = { attach = { Grip = { bone = 1 } }, fk = { grip_post = { CFrame.identity } } } }
	end
	w.hands = { glove(true), glove(false) }
	local any = setmetatable({}, { __index = function() return function() end end })
	local mods = {
		CameraRig = setmetatable({ eyeCFrame = function() return camera.CFrame end, shake = function() w.shook = true end }, { __index = any }),
		Hands = setmetatable({ workOffset = function() return Vector3.zero end, gripCFrame = function(h) return h.goal or CFrame.identity end, slip = function(b) w.floppy = b end,
			setTarget = function(h, cf) h.goal = cf end, shoulderFor = function() end }, { __index = any }),
		Sfx = { play = function(s) w.sounds[s] = (w.sounds[s] or 0) + 1 end }, Fx = any, Lobby = w.lobby, Tools = { popText = function() end }, HudLobby = { up = function() return false end },
		Input = { haptic = function() end }, Surprises = { prop = function() return if w.room == false then nil else { Clone = part } end },
		HudCall = { open = function(H)
			w.H = H
			return { says = function(i) w.words[i] = H.lines[i] end, word = function(i, text) w.words[i] = text end, time = function() end, closed = function() w.shut = true end, crash = function(_, text) w.crash = text end, close = function() w.closed = true end }
		end },
	}
	local shared = { Config = kit.loaded["shared/Config"], CallMotion = kit.loaded["shared/CallMotion"], Callers = kit.loaded["shared/Callers"] }
	local function wait(t)
		t.WaitForChild = function(_, n) return t[n] or error("no " .. n) end
		return t
	end
	wait(mods) wait(shared)
	local env = setmetatable({
		script = { Parent = mods }, require = function(m) return m end, workspace = { CurrentCamera = camera }, task = { spawn = function(f, ...) f(...) end },
		Instance = { new = thing }, Enum = { KeyCode = {}, InputActionType = {}, Material = {} },
		game = { GetService = function(_, service)
			return if service == "GuiService" then setmetatable({}, { __index = function(_, k) return k == "ReducedMotionEnabled" and w.calm end }) else wait({ Shared = shared, Inputs = {} })
		end },
	}, { __index = getfenv() })
	local M = setfenv(assert(loadstring(source, "=" .. name)), env)()
	w.M = M
	function w.view()
		return { model = {}, state = {}, cf = CFrame.new(0, 3, -6), headPosition = function() return Vector3.new(0, 5, -6) end, express = function() end, push = function() end, lookAt = function() w.longing = true end }
	end
	function w.frame(secs, parked, free)
		for _ = 1, math.round(secs * 30) do
			M.frame(1 / 30, parked, free)
			M.draw()
		end
	end
	M.init({
		infos = w.infos, hands = w.hands, view = function(chair) return w.views[chair] end, chair = function() return 1 end, free = function() return w.free end, show = function(on) w.shown = on end, empty = function() w.emptied = true end,
		send = function(_, op, visit) table.insert(w.sent, { op.k, op.i, visit }) end, changed = function() w.changed = true end, say = function(_, text) w.said = text end,
	})
	return w
end

check("client/Callers: both ring over an empty chair, a tap, the smack, the throw, and the one you told comes round; or nobody; or a partner first", function()
	local Motion = kit.loaded["shared/CallMotion"]
	local function ringing(calm)
		local w = stage(kit.callers, "client/Callers")
		w.calm = calm
		w.infos[1], w.views[1] = { visit = 4, call = { "remote", "gum" }, waiting = "cover", order = {} }, w.view()
		w.free = false
		w.frame(0.2)
		assert(w.views[1].resting and w.views[1].model.Parent == nil and not w.M.isOpen(), "out of the picture already, and the last ticket is read first")
		w.free = true
		w.frame(0.3)
		assert(w.M.isOpen() and w.shown and w.emptied and w.sent[1][1] == "ring" and w.sent[1][3] == 4)
		w.H.pick(1)
		assert(#w.sent == 1, "a tap from the screen before does not count")
		w.frame(1.6)
		assert(w.words[1] and w.words[2] and w.sounds.phone_ring == 2 and w.sounds.phone_open == 2, "both shouted")
		return w
	end
	for _, calm in { false, true } do
		local w = ringing(calm)
		w.H.pick(2)
		w.H.pick(1)
		assert(#w.sent == 2 and w.sent[2][1] == "pick" and w.sent[2][2] == 2 and w.shut, "the first tap only")
		w.M.onServer(1, { visit = 4, i = 2, id = "gum" })
		assert(w.changed and w.infos[1].order.call == "gum" and not w.infos[1].call)
		w.frame(Motion.CRASH + 0.1)
		assert(w.sounds.phone_smack == 1 and w.sounds.phone_clatter == 1 and w.crash and w.words[2] and not w.words[1], "smacked, thrown, hung up on")
		assert(w.views[1].resting, "not before the phone is down")
		w.frame(Motion.LENGTH.pick - Motion.CRASH)
		assert(not w.M.isOpen() and w.closed and not w.shown and not w.views[1].resting and w.views[1].model.Parent and w.gone == 1, "here they are")
		assert(#w.sent == 2)
	end
	local w = ringing()
	w.lobby.shared.paused = true
	w.frame(20)
	w.H.pick(1)
	assert(#w.sent == 1 and w.M.isOpen(), "a pause stops the clock and the phones")
	w.lobby.shared.paused = false
	w.frame(kit.loaded["shared/Callers"].SECS)
	assert(w.sent[2][1] == "over" and #w.sent == 2, "nobody: said once")
	w.M.onServer(1, { visit = 4 })
	w.frame(Motion.LENGTH.off)
	assert(not w.M.isOpen() and not w.infos[1].order.call and not w.views[1].resting)

	w = ringing()
	w.M.onServer(1, { visit = 4, i = 1, id = "remote" })
	w.H.pick(2)
	w.frame(Motion.LENGTH.pick + 0.1)
	assert(#w.sent == 1 and not w.M.isOpen() and w.infos[1].order.call == "remote", "a partner was quicker")

	w = ringing()
	w.infos[1] = nil
	w.frame(0.1)
	assert(not w.M.isOpen() and w.closed and w.gone == 1, "the salon closed on it")

	w = stage(kit.callers, "client/Callers")
	w.room = false
	w.infos[1], w.views[1] = { visit = 4, call = { "remote", "gum" }, waiting = "cover", order = {} }, w.view()
	w.frame(0.2)
	assert(#w.sent == 1 and w.sent[1][1] == "over" and not w.views[1].resting, "no room for the phones: an ordinary customer")
end)

check("client/Sandwich: out of her hair into the free glove and away; onto the cape with both hands full; gone with her", function()
	local w
	local function snack(parked, free)
		w = stage(kit.sandwich, "client/Sandwich")
		w.infos[1], w.views[1] = { visit = 1, order = { tutorial = true } }, w.view()
		w.M.onServer(1, { visit = 1 })
		w.frame(1.2, w.hands[parked], free)
	end
	for _, free in { true, false } do
		snack(1, free)
		assert(w.said and w.longing and w.sounds.suction_pop == 1, "it is out, and she wants it")
		assert((w.hands[1].goal ~= nil) == free and (w.sounds.slap ~= nil) == free and (w.sounds.drop ~= nil) ~= free, "the glove, or the cape")
		assert(not w.hands[2].goal, "never the hand with the scissors")
		w.frame(3, w.hands[1], free)
		assert(w.gone == 1, "and it is over")
	end
	snack(1, true)
	w.hands[1].held = {}
	w.frame(0.5, w.hands[1], true)
	assert(w.gone == 0, "it falls out of a hand that takes something else")
	w.infos[1] = nil
	w.frame(0.1, w.hands[1], true)
	assert(w.gone == 1)
end)

check("server/Callers: a call that was answered survives a rejoin", function()
	local room, who, c, back = rings(5)
	room.op(who[1], 1, { t = "call", k = "pick", i = 2 })
	local s = c.salon
	assert(s.shift.had.surprise == c.seed and c.surprise.def.id == "phone")
	c.surprise, c.continued = nil, true -- (as server/Continue brings them back)
	room.Surprises.roll(s, 1, c)
	assert(c.surprise and c.surprise.def.id == "phone", "the same one again")
	back()
end)

check("server/Surprises: Tilly's sandwich, after a few snips, once, and nothing is paid", function()
	local Config = kit.loaded["shared/Config"]
	local was = Config.SANDWICH
	Config.SANDWICH = true
	table.clear(kit.sleepers)
	local room = kit.newRoom(nil, true)
	room.start()
	local p = room.alone(1, nil, nil, nil, nil, 0)
	p.profile.served = 0
	run(14)
	local c = room.Room.of(p).chairs[1]
	c.order.tutorial = true
	for i = 1, Rules.SNACK * 3 do
		assert((told(p, "sandwich") ~= nil) == (i > Rules.SNACK), "after " .. Rules.SNACK)
		snip(room, p)
		run(0.3)
	end
	assert(select(2, told(p, "sandwich")) == 1 and c.order.snack and not c.surprise and not c.thirsty, "once")
	Config.SANDWICH = was
end)

check("server/Surprises: only from day 4, only with free hands, only while cutting", with(function()
	local _, _, early = salon(1)
	assert(not early.surprise, "day 1")
	local room, who, c = salon(4, false, 2)
	assert(c.surprise and seated(who[1], 1).surprise == nil, "planned, and nobody is told yet")
	run(5)
	assert(not said(who[1], "due"), "not before the first snip")
	snip(room, who[1])
	snip(room, who[1])
	run(1)
	assert(select(2, said(who[1], "due")) == 1 and said(who[2], "due").id == "stub" and not c.surprise.at, "told once, waits for their hands")
	free(room, who[1], true)
	snip(room, who[1])
	run(1)
	assert(not c.surprise.at, "the partner is in a lesson")
	run(2)
	free(room, who[2], true)
	run(3)
	assert(not c.surprise.at, "nobody is cutting")
	free(room, who[1], "yes")
	snip(room, who[1])
	run(1)
	assert(not c.surprise.at, "true, or it is a no")
	free(room, who[1], true)
	act(room, who[1], { k = "done" })
	snip(room, who[1])
	run(1)
	assert(c.surprise.at and said(who[1], "start").seed == said(who[2], "start").seed and not c.surprise.state.over, "the same for both, and no move counted before it began")
	assert(c.surprise.cell == at, "where the scissors were")
end))

check("server/Surprises: how far the haircut must be, and too late", with(function()
	for _, case in { { 2, 9, true, false }, { -9, -9, false, false }, { -9, 9, true, true } } do
		Rules.START, Rules.LATE = { case[1], case[1] }, case[2]
		local room, who, c = salon(4)
		snip(room, who[1])
		free(room, who[1], true)
		for _ = 1, 4 do
			snip(room, who[1])
			run(0.6)
		end
		assert((c.surprise ~= nil) == case[3] and (c.surprise ~= nil and c.surprise.at ~= nil) == case[4], "from " .. case[1] .. ", late " .. case[2])
	end
end))

check("server/Surprises: the server checks, pays and remembers; the timer waits; a latecomer sees it", with(function()
	local room, who, c = salon(6, true, 2)
	local host, mate = who[1], who[2]
	snip(room, host)
	free(room, host, true)
	free(room, mate, true)
	snip(room, host)
	run(1)
	local start = said(host, "start")
	assert(start and #start.teach == 2 and start.visit == c.visit, "both have yet to learn it")
	local drained = c.drained
	run(6)
	assert(c.drained == drained and not (c.react and c.react.active), "no timer, no squirm, no sneeze")
	for _, bad in { "done", {}, { k = "win", bonus = 500 }, { k = "done", p = 7 } } do
		act(room, mate, bad)
	end
	run(0.5)
	assert(c.surprise and select(2, said(mate, "state")) == 1 and not said(host, "state") and not said(host, "act"), "a wrong move is put right, a broken one is nothing")
	local late = room.join(3)
	assert(seated(late, 1).surprise.k == "start" and seated(late, 1).surprise.t > 6, "in the middle of it")
	act(room, mate, { k = "done", bonus = 500 })
	assert(said(host, "act").a.k == "done" and said(host, "act").a.bonus == nil and not said(mate, "act"), "the others see it")
	run(1)
	assert(c.state.penalty == 1 and c.state.slaps == 0 and c.state.mistakes == 0, "a point off, and no slap")
	local bonus = math.ceil(c.order.price * Stub.bonus.found - 1e-6)
	local over = said(host, "end")
	assert(over.outcome == "found" and over.bonus == bonus and bonus > 0 and not c.surprise, "paid by the server's own count")
	assert(host.profile.surprises.stub and mate.profile.surprises.stub, "met")
	act(room, mate, { k = "done" })
	run(5)
	assert(c.state.penalty == 1 and c.react.surprise == bonus and select(2, said(host, "end")) == 1, "once")
	assert(c.drained > drained, "the timer runs on")
	c.react.bonus = 0
	local result = { tip = 0, cash = 10, stars = 5 }
	c.order.look = nil
	room.reactions.onFinish(1, c, result)
	assert(result.tip == bonus and result.cash == 10 + bonus and result.reactionBonus == bonus, "in the tip")
end))

check("shared/Stylist: every real surprise that was dealt with counts for its stamp", function()
	local Stylist = kit.loaded["shared/Stylist"]
	assert(#Stylist.SURPRISES == #Rules.LIST, "one stat each")
	for _, def in Rules.LIST do
		assert(Stylist.stats({})[def.id] == 0 and Stylist.stats({ surprises = { [def.id] = true } })[def.id] == 1, def.id)
	end
end)

check("server/Surprises: out of time, turned back, broken: over, nothing paid, the customer stays", with(function()
	for _, how in { "late", "rewind", "broken" } do
		local room, who, c = salon(4)
		local p = who[1]
		snip(room, p)
		free(room, p, true)
		snip(room, p)
		run(1)
		assert(c.surprise.at, how)
		if how == "late" then
			run(Stub.secs + 1)
			assert(said(p, "end").outcome == "late" and said(p, "end").bonus == 0)
		elseif how == "rewind" then
			p.profile.timeStone = true
			assert(room.request(p, "rewind", 1))
			assert(said(p, "end").outcome == nil)
		else
			local real = Stub.done
			Stub.done = function() error("bug") end
			run(1)
			Stub.done = real
			assert(said(p, "end").outcome == nil)
		end
		assert(c.state.penalty == 0, "and costs nothing: " .. how)
		assert(not c.surprise and not c.done and not p.profile.surprises, "the lesson comes again: " .. how)
		local drained = c.drained
		run(12)
		snip(room, p)
		run(1)
		assert(c.drained > drained and not c.surprise, "one a customer: " .. how)
	end
end))

check("server/OwnerTools: every surprise on demand, on a plain haircut, ready or not", function()
	table.clear(kit.sleepers)
	local room = kit.newRoom(nil, nil, kit.store())
	room.start()
	local p = room.alone(7)
	local function dev(kind)
		run(0.6)
		return room.request(p, "dev", kind, room.Room.of(p).stream[p])
	end
	assert(dev("start"))
	run(3)
	for _, def in Rules.LIST do
		local prof = room.profiles[p]
		prof.surprises = { [def.id] = true }
		assert(dev("surprise:" .. def.id), def.id)
		run(3)
		local c = room.Room.of(p).chairs[1]
		assert(not c.order.guide and not c.order.lent and not prof.fresh and c.order.services[1].kind == "haircut" and c.surprise.forced)
		snip(room, p)
		free(room, p, true)
		snip(room, p)
		run(1)
		local start = if def.sits then seated(p, 1).surprise else said(p, "start")
		assert(start.id == def.id and start.visit == c.visit and start.teach[1] == p.UserId, "with its lesson: " .. def.id)
	end
end)

check("client/Surprises: free hands, lesson, a move, the end, a rebuilt head, a customer who leaves, a smack", with(function()
	local sent, lessons, pops, folders, clock = {}, {}, {}, {}, 0
	local input = { pointer = Vector2.zero, inPlay = function() return true end }
	local camera = { ViewportSize = Vector2.new(1000, 1000), FieldOfView = 60, CFrame = CFrame.new(0, 0, 0), WorldToViewportPoint = function(_, p)
		return Vector3.new(500 + p.X * 100, 500 - p.Y * 100, p.Z), true
	end }
	local infos, views, shared, built = {}, {}, { paused = false }, {}
	local function wait(t)
		return function(_, name)
			return t[name] or error("no " .. name)
		end
	end
	local function instance()
		local f = { gone = false }
		function f.Destroy() f.gone = true end
		table.insert(folders, f)
		return f
	end
	local mods = {
		HUD = { surprise = function(steps, point) table.insert(lessons, { steps = steps, point = point }) end },
		ToolModels = { ready = function(id) return built[id] end, build = function(id) built[id] = true return { Destroy = function() end } end },
		Lobby = { shared = shared }, Input = input, MeshBuilder = {}, Quality = {}, Sfx = { play = function() end }, Fx = { burst = function() end },
		Tools = { popText = function(_, text) table.insert(pops, text) end },
	}
	local moves = {}
	local module = {}
	module.__index = module
	function module.start(ctx)
		return setmetatable({ ctx = ctx }, module)
	end
	function module:hand(ray, pressed)
		if ray and pressed then
			self.ctx:act({ k = "done" })
			return Vector3.zero, "point"
		end
		return nil
	end
	function module:onAct(a, mine) table.insert(moves, { a, mine }) end
	function module:point() return "there", 1, "PULL", 1 end
	function module:cancel() self.ctx.view.cancelled = true end
	mods.surprises = { WaitForChild = wait({ Stub = module }) }
	mods.WaitForChild = wait(mods)
	local rules = { Surprises = Rules, MeshData = {}, Swing = kit.loaded["shared/Swing"] }
	local env = setmetatable({
		script = { Parent = mods }, require = function(m) return m end, workspace = { CurrentCamera = camera }, Enum = { KeyCode = {} }, os = { clock = function() return clock end },
		task = { spawn = function(f, ...) f(...) end }, warn = error, Instance = { new = instance },
		game = { GetService = function(_, name)
			return if name == "Players" then { LocalPlayer = { UserId = 1 } } else { WaitForChild = function() return { WaitForChild = wait(rules) } end }
		end },
	}, { __index = getfenv() })
	local S = setfenv(assert(loadstring(kit.client, "=client/Surprises")), env)()
	local walking = {}
	S.init({ infos = infos, view = function(chair) return views[chair] end, coming = function(chair) return walking[chair] or views[chair] end, send = error, sendOnly = function(chair, op, visit)
		table.insert(sent, { op = op, visit = visit })
	end })
	local function frames(free)
		for _ = 1, 5 do
			clock += 0.2
			S.frame(0.2, 1, free)
		end
	end
	local function newView()
		return { headPosition = function() return Vector3.zero end }
	end
	infos[1], views[1] = { visit = 5 }, newView()
	S.onServer(1, { k = "due", visit = 5, id = "stub" })
	assert(built.foam, "what it lends is there before it says its hands are free")
	frames(false)
	assert(#sent == 0, "nothing to say yet")
	frames(true)
	assert(#sent == 1 and sent[1].op.on == true and sent[1].visit == 5, "free, said once")
	frames(false)
	assert(#sent == 2 and sent[2].op.on == false, "and busy again")
	S.onServer(1, { k = "start", visit = 5, id = "stub", seed = 1, cell = 1, t = 0, state = { over = false }, teach = { 1 } })
	frames(true)
	assert(#sent == 2 and #lessons == 1 and lessons[1].steps[1].key == "surprise" and lessons[1].point() == "there", "the lesson")
	assert(not Stub.steps[1].key, "the list is not touched")
	local old = views[1]
	views[1] = newView()
	frames(true)
	assert(old.cancelled and folders[1].gone and not folders[2].gone and #lessons == 1, "on the new head, still the same one")
	local palm = {}
	assert(S.hand(1, nil, false, 0.1, palm) == nil and not S.holding(1))
	assert(S.hand(1, {}, true, 0.1, palm) and palm.wish == "point" and S.holding(1) and sent[3].op.a.k == "done" and moves[1][2] == true, "predicted and sent")
	assert(S.hand(1, {}, false, 0.1, palm) == Vector3.zero and palm.wish == "point", "the rest of that press is not for the face")
	frames(true)
	assert(not S.holding(1) and palm.wish == nil, "let go when nobody asks the hand")
	S.onServer(1, { k = "end", visit = 5, outcome = "found", bonus = 4 })
	assert(pops[1] == "+$4" and #lessons == 2 and lessons[2].steps == nil, "paid, and the lesson is over")
	frames(true)
	assert(folders[2].gone and views[1].cancelled and not S.hand(1, {}, true, 0.1, palm), "cleared away")
	-- one that comes with the customer (a latecomer), whose customer then goes
	infos[1], views[1] = { visit = 6, surprise = { k = "start", visit = 6, id = "stub", seed = 1, cell = 1, t = 9, state = { over = false }, teach = {} } }, newView()
	frames(true)
	assert(infos[1].surprise == nil and not folders[3].gone and #lessons == 2, "no lesson for whoever knows it")
	S.onServer(1, { k = "act", visit = 6, a = { k = "done" }, state = { over = true } })
	assert(moves[#moves][2] == false and S.hand(1, {}, true, 0.1, palm), "a partner's move")
	infos[1] = nil
	frames(true)
	assert(folders[3].gone and views[1].cancelled, "gone with them")

	-- one that comes in with them: on their head on the way in, hands off and no lesson until they sit and nothing else is open
	Stub.sits = true
	local n, made = #lessons, #folders
	infos[1], views[1], walking[1] = { visit = 8, order = {}, surprise = { k = "start", visit = 8, id = "stub", seed = 1, cell = 1, t = 0, state = { over = false }, teach = { 1 } } }, nil, newView()
	frames(true)
	assert(#folders == made + 1 and not folders[#folders].gone and #lessons == n and not S.hand(1, {}, true, 0.1, palm), "seen on the way in, and no more")
	views[1] = walking[1]
	frames(true)
	infos[1].told = true
	frames(false)
	assert(#folders == made + 1 and #lessons == n, "a menu first")
	frames(true)
	assert(#lessons == n + 1 and lessons[#lessons].steps and S.hand(1, {}, true, 0.1, palm), "then the lesson, on the same head")
	infos[1], walking[1] = { visit = 9, order = { vip = 1 }, surprise = { k = "start", visit = 9, id = "stub", seed = 1, cell = 1, t = 0, state = { over = false }, teach = {} } }, newView()
	views[1] = nil
	frames(true)
	assert(#folders == made + 1, "a VIP takes the hat off first")
	infos[1], walking[1], Stub.sits = nil, nil, nil
	frames(true)

	-- a swing at a thing 5 studs away in the middle of the screen, 0.5 studs round
	infos[1], views[1] = { visit = 7, surprise = { k = "start", visit = 7, id = "stub", seed = 1, cell = 1, t = 9, state = { over = false }, teach = {} } }, newView()
	frames(true)
	local thing, any, smacks, glove = nil, nil, 0, {}
	function module:smackable() return thing, 0.5, any end
	function module:smack(v, g)
		smacks += 1
		assert(v.X > 0 and g == glove, "which way, and with which glove")
	end
	local function swing(y, strikeAt, busy) -- across the screen from the left; the head is met at frame strikeAt
		clock += 1
		input.pointer = Vector2.new(100, y)
		S.smack(1, nil, glove, true, 1 / 60)
		local slaps = 0
		for i = 1, 8 do
			clock += 1 / 60
			input.pointer = Vector2.new(100 + i * 110, y)
			local strike = if i == strikeAt then { v = Vector3.new(9, 0, 0) } else nil
			local eaten = S.smack(1, strike, glove, busy == true, 1 / 60)
			slaps += if strike and not eaten then 1 else 0
		end
		return slaps
	end
	assert(swing(500, 4) == 1 and smacks == 0 and not S.holding(1), "nothing there: a slap is a slap")
	thing = Vector3.new(0, 0, 5)
	assert(swing(500) == 0 and smacks == 1 and S.holding(1), "a swing right through it")
	assert(swing(500, 3) == 0 and smacks == 2, "one that meets the face on the way is for the thing, and no slap")
	assert(swing(500, 7) == 0 and smacks == 3, "or behind it")
	assert(swing(100, 4) == 1 and smacks == 3, "far past it: that one was for the face")
	any = true
	assert(swing(100, 4) == 0 and smacks == 4 and swing(100) == 0 and smacks == 4, "unless it takes every slap; a swing that meets neither is nothing")
	any, smacks = nil, 3
	assert(swing(500, nil, true) == 0 and smacks == 3, "a busy hand swings at nothing")
	glove.held = {}
	assert(swing(500) == 0 and smacks == 3, "nor does a tool")
	glove.held, input.using = nil, true
	clock += 1
	for _, x in { 300, 310, 330, 480, 530 } do
		clock += 1 / 60
		input.pointer = Vector2.new(x, 500)
		S.smack(1, nil, glove, false, 1 / 60)
	end
	assert(smacks == 4, "a held sweep into it")
	S.onServer(1, { k = "end", visit = 7, outcome = "found", bonus = 0 })
	glove.wish = "point"
	assert(S.hand(1, nil, false, 0.1, glove) == nil and glove.wish == nil, "over: the glove is its own again")
	assert(S.smack(1, {}, glove, false, 1 / 60) and not S.holding(1), "the rest of that swing slaps nobody, also once it is over")
end))

check("Phone call, server: a smack costs one point once, is no slap, and pays nothing; sitting it out pays a little", function()
	local Phone = Rules.BY_ID.phone
	assert(Phone.ready and not Rules.BY_ID.lice, "it comes by itself")
	for _, smack in { true, false } do
		table.clear(kit.sleepers)
		local room = kit.newRoom(nil, nil, kit.store())
		room.start()
		local p = room.alone(7)
		run(0.6)
		assert(room.request(p, "dev", "start", room.Room.of(p).stream[p]))
		run(3)
		assert(room.request(p, "dev", "surprise:phone", room.Room.of(p).stream[p]), "from the owner's test keys")
		run(3)
		local c = room.Room.of(p).chairs[1]
		snip(room, p)
		free(room, p, true)
		snip(room, p)
		run(1)
		assert(said(p, "start").id == "phone" and said(p, "start").teach[1] == p.UserId)
		local before = c.state.penalty
		if smack then
			act(room, p, { k = "smack" })
			act(room, p, { k = "smack" })
			run(0.5)
			act(room, p, { k = "smack" })
		else
			run(24)
		end
		run(0.5)
		local over = said(p, "end")
		assert(over.outcome == (if smack then "smacked" else "done") and (over.bonus > 0) == not smack, tostring(over.outcome))
		assert(c.state.penalty - before == (if smack then 1 else 0) and c.state.slaps == 0 and c.state.mistakes == 0 and c.state.redness == 0, "a point, never a slap")
		assert(not c.surprise and not c.done and room.profiles[p].surprises.phone, "the haircut goes on")
	end
end)

check("Phone call, client: rings, swings, takes a click or a slap once, flies, comes back if refused, leaves nothing behind", function()
	local Phone = Rules.BY_ID.phone
	local shared, clock, heard, pops, shaken = kit.loaded, 100, {}, {}, 0
	local user, gui = { PreferredInput = "mouse" }, { ReducedMotionEnabled = false }
	local function wait(t)
		return function(_, name)
			return t[name] or error("no " .. name)
		end
	end
	local rules = { BodyPose = shared["shared/BodyPose"], Config = shared["shared/Config"], PhoneMotion = shared["shared/PhoneMotion"] }
	local client = {
		CameraRig = { shake = function() shaken += 1 end }, Fx = { burst = function() end }, Input = { haptic = function() end },
		Sfx = { play = function(name, at)
			assert(typeof(at) == "Vector3" and (rules.Config.SFX[name] or "") ~= "", name)
			heard[name] = (heard[name] or 0) + 1
			return { Destroy = function() heard.cut = name end }
		end },
		Tools = { popText = function(at, text) pops[text] = (pops[text] or 0) + 1 end }, Voice = { say = function() heard.voice = (heard.voice or 0) + 1 end },
	}
	client.WaitForChild = wait(client)
	local camera = { CFrame = rules.Config.CHAIRS[2] * CFrame.new(0, 2, -5) }
	local env = setmetatable({
		script = { Parent = { Parent = client } }, require = function(m) return m end, os = { clock = function() return clock end }, workspace = { CurrentCamera = camera },
		Enum = { Material = { Neon = "neon" }, PreferredInput = { KeyboardAndMouse = "mouse" } },
		game = { GetService = function(_, name)
			return if name == "GuiService" then gui elseif name == "UserInputService" then user else { WaitForChild = function() return { WaitForChild = wait(rules) } end }
		end },
	}, { __index = getfenv() })
	local module = setfenv(assert(loadstring(kit.phone, "=client/surprises/Phone")), env)()

	local function customer(x)
		local view = {
			iChest = 1, iNeck = 2, iHead = 3, bones = {}, boneIndex = { BrowL = 4, BrowR = 5 }, cf = rules.Config.CHAIRS[2], expr = "idle", reaction = {},
			state = { scalp = { 1 } }, decoded = { positions = { Vector3.new(x, 3, 0) } }, body = { rig = { arms = {} } }, under = 0,
		}
		for i = 1, 5 do
			view.bones[i] = { dl = CFrame.identity, tr = Vector3.zero, tp = Vector3.zero }
		end
		for _, s in { "L", "R" } do
			view.body.rig.arms[s] = { p = Vector3.zero, v = Vector3.zero }
		end
		function view:express(name) self.expr = name end
		function view:lookAt(at) assert(at.Magnitude < 1e3) end
		function view:headPosition() return self.cf * Vector3.new(0, 3, 0) end
		view.first = function() view.under += 1 end
		view.onTargets = view.first
		return view
	end
	local function call(x, teach, t)
		local view = customer(x)
		local ctx = { view = view, cell = 1, t = t or 0, chair = 2, state = Phone.new(), teach = teach, def = Phone, acts = 0, props = {} }
		function ctx:prop(name)
			local part = { Size = Vector3.one, PivotOffset = CFrame.new(0, 0.1, 0) }
			function part:PivotTo(cf) self.cf = cf end
			self.props[string.match(name, ":(.+)$")] = part
			return part
		end
		local it
		function ctx:act(a)
			if not Phone.act(self.state, a, self.t) then
				return false
			end
			self.acts += 1
			it:onAct(a, true)
			return true
		end
		it = module.start(ctx)
		local function go(secs)
			for _ = 1, math.floor(secs * 60 + 0.5) do
				ctx.t += 1 / 60
				clock += 1 / 60
				for _, e in view.bones do
					e.tr, e.tp = if e == view.bones[3] then Vector3.new(0, 0, math.rad(7)) else Vector3.zero, Vector3.zero -- (the talking face tips the head)
				end
				view.onTargets(1 / 60)
				it:update(1 / 60)
			end
		end
		return it, ctx, view, go
	end
	local function at(p) -- a ray through a spot, from the front
		return { ClosestPoint = function(_, q) return Vector3.new(p.X, p.Y, q.Z) end }
	end

	for _, x in { 1, -1 } do -- either ear, sat out
		heard, pops = {}, {}
		local it, ctx, view, go = call(x)
		go(0.3)
		assert(it:point() == nil and it:smackable() == nil and it:hand(at(it:middle()), true, 0.1) == nil, "not before it is up")
		go(2)
		assert(heard.phone_ring == 3 and heard.phone_open == 1 and it:point(), "three rings, and they pick up")
		go(1.2)
		local own = if x > 0 then "R" else "L"
		local rig = view.body.rig
		assert(rig.free.arms[own] and not rig.free.arms[if x > 0 then "L" else "R"] and rig.arms[own].p.X * x > 0, "the arm on that side")
		assert((it:middle() - view.cf.Position).X * x > 0 and view.bones[3].tr.Y * x > math.rad(30), "the ear with the phone swings to the front")
		assert(view.bones[3].tr.Z * x < -math.rad(20), "and is tipped to the phone, whatever the face does")
		assert(view.under > 0 and view.reaction.settleUntil and pops["HELLO?!"] == 1 and view.expr == "talk")
		it.quiet, view.steady = 0.15, true
		go(1 / 60)
		assert(math.abs(view.bones[3].tr.Y) < math.rad(8), "held, they hardly swing")
		view.steady = nil
		camera.CFrame = view.cf * CFrame.new(5 * x, 2, -1)
		go(2.6)
		assert(it.facing == "swing_side", "the stylist walked round to the phone")
		camera.CFrame = view.cf * CFrame.new(-5 * x, 2, 1)
		go(2.6)
		assert(it.facing == "swing_back", "and behind them")
		camera.CFrame = view.cf * CFrame.new(0, 2, -5)
		go(15.3)
		assert(heard.whoosh == 8 and heard.voice == 8 and heard.phone_talk == 8 and heard.phone_shut == 1 and rig.free, "eight swings, and shut")
		go(0.9)
		assert(rig.free == nil and ctx.props.body.Transparency == 1 and it:finish("done") < 0.2 and ctx.acts == 0, "and away")
		it:cancel()
		assert(view.onTargets == view.first)
	end

	for _, how in { "click", "slap", "touch" } do
		heard, pops, shaken = {}, {}, 0
		local it, ctx, view, go = call(1, true)
		go(4)
		user.PreferredInput = if how == "touch" then "touch" else "mouse"
		local where = it:middle()
		if how == "slap" then
			local thing, r, any = it:smackable()
			assert(thing == where and r > 0 and any == true, "every slap is for the phone")
			it:smack(Vector3.new(20, 0, 0), {})
		else
			local off = where + Vector3.new(0, 0.7, 0) -- just beside it: a thumb is no mouse
			assert((it:hand(at(off), false, 0.1) ~= nil) == (how == "touch"), "how close")
			if how == "click" then
				local spot, pose = it:hand(at(where), true, 0.1)
				assert(spot == where and rules.BodyPose and pose == "slap_follow_through")
			end
		end
		assert(ctx.acts == 1 and pops["SMACK!"] == 1 and shaken == 1 and heard.phone_smack == 1 and heard.cut == "phone_talk" and not heard.slap, "a smack: " .. how)
		assert(view.reaction.settleUntil >= clock + 0.6 - 1e-6 and it:smackable() == nil and it:point() == nil and not it:hand(at(where), true, 0.1), "once, and no slap behind it")
		it:smack(Vector3.new(20, 0, 0), {})
		assert(it:finish("smacked") == 2.7 and ctx.acts == 1)
		go(1)
		assert(pops["CLACK!"] == 1 and heard.phone_clatter == 1 and ctx.props.body.cf.Y < 1.2, "on the floor")
		go(1.3)
		assert(heard.phone_clatter == 2 and view.body.rig.free == nil and view.bones[4].tr.Magnitude < 1e-6, "the arm is down, the brows too")
		go(0.4)
		assert(ctx.props.light.Transparency == 1 and pops["SMACK!"] == 1)
		it:cancel()
		view.onTargets(0.1)
		assert(view.onTargets == view.first)
	end

	-- the server says no: it is at the ear again. Somebody who comes late rings nothing. Reactions that start later stay underneath
	heard = {}
	local it, ctx, view, go = call(1, false, 6)
	go(0.5)
	assert(not heard.phone_ring and not heard.phone_open, "missed the ringing")
	it:smack(Vector3.zero, {})
	go(0.1)
	ctx.state = Phone.new()
	it:onAct(nil, true)
	go(0.1)
	assert(it:point() and view.body.rig.free, "back at the ear")
	local later = 0
	view.onTargets = function() later += 1 end
	go(0.1)
	assert(later > 1 and view.onTargets == it.pose, "on top again")
	view.motion = {}
	view.body.rig.free = "theirs"
	it:cancel()
	assert(view.body.rig.free == "theirs", "whoever walks off has their own arms")
	view.body = nil -- (a bust without a body)
	it, ctx, view, go = call(1)
	view.body = nil
	go(3)
	it:smack(Vector3.zero, {})
	go(3)
	it:cancel()
end)


check("Gum, server: soap, pull, rinse, each in its turn and in its own time; scissors never have it out", function()
	local Gum = Rules.BY_ID.gum
	assert(Gum.ready, "it comes by itself")
	table.clear(kit.sleepers)
	local room = kit.newRoom(nil, nil, kit.store())
	room.start()
	local p = room.alone(7)
	run(0.6)
	assert(room.request(p, "dev", "start", room.Room.of(p).stream[p]))
	run(3)
	assert(room.request(p, "dev", "surprise:gum", room.Room.of(p).stream[p]), "from the owner's test keys, ready or not")
	run(3)
	local c = room.Room.of(p).chairs[1]
	snip(room, p)
	free(room, p, true)
	snip(room, p)
	run(1)
	assert(said(p, "start").id == "gum" and said(p, "start").teach[1] == p.UserId)
	local before = c.state.penalty
	run(8)
	for step, k in Gum.WORK do
		run(3)
		for _, a in { { k = k, p = 1 }, { k = "snip" }, { k = "warn" }, { k = Gum.WORK[step % 3 + 1], p = 0.05 } } do
			act(room, p, a)
			run(0.2)
		end
		assert(c.surprise and c.surprise.state.step == step and c.surprise.state.p == 0, "one click, a snip or the wrong step never does it: " .. k)
		local n = 0
		while c.surprise and c.surprise.state.step == step and n < 100 do -- somebody who asks for more than there is, ten times a second
			run(0.1)
			n += 1
			local done = c.surprise and c.surprise.state.p or 1
			act(room, p, { k = k, p = math.min(1, done + 0.2) })
			act(room, p, { k = k, p = math.min(1, done + 0.02) })
		end
		assert(n > Gum.SECS[step] * 10 * 0.8 and n < 100, k .. ": the server's own seconds: " .. n / 10)
	end
	run(0.5)
	local over = said(p, "end")
	assert(over.outcome == "clean" and over.bonus > 0, tostring(over.outcome))
	assert(c.state.penalty == before and c.state.slaps == 0 and not c.surprise and not c.done and Gum.cost == nil, "no points off")
end)

check("Gum, server: comes by itself to salons without foam or rinse, alone and in co-op, and nobody gets one in Compete", with(function()
	local Gum = Rules.BY_ID.gum
	Rules.LIST = { Gum }
	for _, n in { 1, 2 } do
		local room, who, c = salon(4, false, n)
		assert(room.Room.of(who[1]).mode == (if n == 1 then "shop" else "coop"), "test setup")
		assert(c.surprise and not c.surprise.forced and c.surprise.def == Gum, "rolled")
		snip(room, who[1])
		run(1)
		for _, p in who do
			assert(not p.profile.unlocked.wash, "nobody owns the bottles")
			free(room, p, true)
		end
		snip(room, who[1])
		run(1)
		for _, p in who do
			assert(said(p, "start").id == "gum")
		end
		local turn = 0
		while c.surprise and turn < 200 do -- by turns
			run(0.1)
			turn += 1
			local state = c.surprise and c.surprise.state
			if state then
				act(room, who[turn % n + 1], { k = Gum.WORK[state.step], p = math.min(1, state.p + 0.02) })
			end
		end
		for _, p in who do
			assert(said(p, "end").outcome == "clean" and said(p, "end").bonus > 0, "soaped, pulled and rinsed with what is lent")
		end
		assert(room.request(who[1], "finish", 1))
		run(30)
		local nextOne = room.Room.of(who[1]).chairs[1]
		assert(nextOne and nextOne ~= c and nextOne.surprise and nextOne.surprise.def == Gum and nextOne.surprise.state == nil, "and the next customer has a new one")
	end
	table.clear(kit.sleepers)
	local room = kit.newRoom(nil, false)
	room.day = 4
	room.start()
	local host = room.join(1)
	room.join(2)
	assert(room.lobby(host, "mode", "compete"))
	run(60)
	local s = room.Room.of(host)
	assert(s.mode == "compete" and next(s.chairs), "test setup")
	for _, c in s.chairs do
		assert(not c.surprise, "a duel is about the score")
	end
end))

check("Gum, client: soap, a long pull and water with lent bottles or their own, scissors that stick, a partner, 48 points for a finger, nothing left behind", function()
	local Gum = Rules.BY_ID.gum
	local rng = { NextInteger = function() return 1 end }
	local shared, clock, heard, pops, looped, felt = kit.loaded, 100, {}, {}, false, {}
	local late -- {what to call once a bottle has loaded}
	local input = { pointer = Vector2.zero, aim = Vector2.zero, haptic = function(name) felt[name] = (felt[name] or 0) + 1 end }
	local function wait(t)
		return function(_, name)
			return t[name] or error("no " .. name)
		end
	end
	local client = {
		CameraRig = { shake = function() end, bob = function() end }, Fx = { burst = function(_, at) assert(typeof(at) == "Vector3") end }, Input = input,
		Hands = {
			attachTool = function(h, model) h.tool = model end, hitstop = function() end, toolCFrame = function(h) assert(h.tool) return CFrame.new(0.5, 4.5, -1.5) end,
		},
		ToolDefs = {
			def = function(id) return { tip = Vector3.zero, pose = "grip_" .. id } end,
			build = function(id, held, ready)
				local bubble = { Name = "bubble", Clone = function() return {} end }
				local m = { id = id, cf = CFrame.identity, FindFirstChild = function(self, name) return if self.full and id == "foam" and name == "bubble" then bubble else nil end }
				function m:GetChildren() return if self.full then { bubble, {} } else { {} } end
				function m:PivotTo(cf) self.cf = cf end
				function m:GetPivot() return self.cf end
				function m:Destroy() self.dead = true end
				m.full = not late
				if late then
					table.insert(late, function() m.full = true ready(m) end)
				end
				return m, {}
			end,
		},
		Sfx = {
			play = function(name, at) assert(typeof(at) == "Vector3" and shared["shared/Config"].SFX[name], name) heard[name] = (heard[name] or 0) + 1 end,
			loop = function(name, on) assert(shared["shared/Config"].SFX[name], name) looped = if on then name else false end, loopLevel = function() end,
		},
		Tools = { popText = function(_, text) pops[text] = (pops[text] or 0) + 1 end, drop = function(h) h.held, h.tool = nil, nil end },
	}
	client.WaitForChild = wait(client)
	local rules = { CustomerState = shared["shared/CustomerState"] }
	local eye, size = Vector3.new(0, 4, -6), Vector2.new(1280, 720)
	local camera = { CFrame = CFrame.lookAt(eye, Vector3.new(0, 4, 0)), ViewportSize = size, FieldOfView = 50 }
	local function perStud(deep) return camera.ViewportSize.Y / (2 * deep * math.tan(math.rad(camera.FieldOfView / 2))) end
	function camera:WorldToViewportPoint(p)
		local q = self.CFrame:PointToObjectSpace(p)
		local k = perStud(-q.Z)
		return Vector3.new(self.ViewportSize.X / 2 + q.X * k, self.ViewportSize.Y / 2 - q.Y * k, -q.Z)
	end
	function camera:ViewportPointToRay(x, y)
		local k = perStud(1)
		return { Origin = self.CFrame.Position, Direction = self.CFrame:VectorToWorldSpace(Vector3.new((x - self.ViewportSize.X / 2) / k, (self.ViewportSize.Y / 2 - y) / k, -1).Unit) }
	end
	local env = setmetatable({
		script = { Parent = { Parent = client } }, require = function(m) return m end, os = { clock = function() return clock end }, workspace = { CurrentCamera = camera },
		game = { GetService = function(_, name)
			return if name == "GuiService" then { ReducedMotionEnabled = false } else { WaitForChild = function() return { WaitForChild = wait(rules) } end }
		end },
	}, { __index = getfenv() })
	local module = setfenv(assert(loadstring(kit.gum, "=client/surprises/Gum")), env)()

	local function salon(kept) -- kept = the glove of the last one
		heard, pops, felt = {}, {}, {}
		local view = {
			iNeck = 1, iHead = 2, bones = { { pos = Vector3.new(0, 1.5, 0), tr = Vector3.zero }, { pos = Vector3.new(0, 2, 0), tr = Vector3.zero } }, headC = Vector3.new(0, 3, 0),
			state = { scalp = {}, hair = {} }, decoded = { positions = {}, normals = {} }, reaction = {}, faces = {}, depth = 0.4,
			order = { look = { hair = Color3.fromRGB(1, 2, 3) }, services = { { kind = "haircut" } } },
		}
		for a = 0, 330, 15 do
			for b = 10, 80, 7 do
				local x, y = math.rad(a), math.rad(b)
				local n = Vector3.new(math.cos(x) * math.cos(y), math.sin(y), math.sin(x) * math.cos(y))
				table.insert(view.decoded.normals, n)
				table.insert(view.decoded.positions, view.headC + n * 1.3)
				view.state.scalp[#view.decoded.normals], view.state.hair[#view.decoded.normals] = #view.decoded.normals, 1
			end
		end
		function view:_world() return CFrame.identity end
		function view:hairDepth() return self.depth end
		function view:headPosition() return self.headC end
		function view:express(name) self.faces[name] = true end
		function view:lookAt() end
		function view:holdStill() self.still = true end
		function view:vocal(name) assert(shared["shared/Config"].SFX["gruff_" .. name] or name == "happy", name) end
		function view:push(at, v) assert(typeof(at) == "Vector3" and v == v) self.pushed = true end
		view.first = function() end
		view.onTargets = view.first
		local ctx = { view = view, t = 1, chair = 1, state = Gum.new(rng), def = Gum, parts = {}, folder = {}, acts = {}, actedAt = -10 }
		function ctx:prop(name)
			local part = { Size = Vector3.new(0.5, 1, 0.4), PivotOffset = CFrame.new(0, -0.1, 0) }
			table.insert(self.parts, part)
			return part
		end
		local it
		function ctx:act(a)
			if clock - self.actedAt < Gum.every - 1e-6 or not Gum.act(self.state, a, self.t) then
				return false
			end
			self.actedAt = clock
			self.acts[a.k] = (self.acts[a.k] or 0) + 1
			it:onAct(a, true)
			return true
		end
		it = module.start(ctx)
		local glove, was = kept or {}, false
		local function step(down, dt)
			dt = dt or 1 / 60
			clock += dt
			ctx.t += dt
			glove.lent = nil
			input.using = down
			local at, pose = it:hand(if down and not glove.held then {} else nil, down and not was, dt, glove)
			was = down
			assert(at == nil or type(pose) == "string")
			assert((glove.lent ~= nil) == (glove.tool ~= nil and glove.held == nil), "a bottle in the glove is a lent one")
			for _, e in view.bones do
				e.tr = Vector3.zero
			end
			view.onTargets(dt)
			it:update(dt)
			for _, part in ctx.parts do
				local p = part.CFrame.Position -- (the lather has no Size of its own: see put)
				assert(p.Magnitude < 60 and part.Size.Magnitude < 10, "a part got lost") -- (also for nan)
			end
			return at
		end
		local function aim(p)
			input.pointer = Vector2.new(p.X, p.Y)
			input.aim = input.pointer
		end
		local function onGum() aim(camera:WorldToViewportPoint(it.at)) end
		-- presses on it and moves so many studs a second (to and fro: rub), until this step is over or secs have gone; how long it took
		local function drag(speed, secs, dt, rub)
			onGum()
			local step0, from, k, t = ctx.state.step, input.pointer, perStud((it.at - eye):Dot(camera.CFrame.LookVector)), 0
			while t < secs and ctx.state.over == "" and ctx.state.step == step0 do
				t += dt or 1 / 60
				local x = if rub then 0.15 * math.sin(t * speed / 0.15) else speed * t
				aim(from + Vector2.new(x * k, if rub then 0 else -x * k * 0.2))
				step(true, dt)
			end
			return t
		end
		return it, ctx, view, step, drag, onGum, glove
	end
	local function rest(step, secs, dt)
		for _ = 1, math.ceil(secs * 60) do
			step(false, dt)
		end
	end

	for _, dt in { 1 / 60, 1 / 20 } do -- all of it, as it is meant
		local it, ctx, view, step, drag, onGum, glove = salon()
		rest(step, 0.5)
		local where, _, word, n = it:point()
		assert(where == it.at and word == "SOAP" and n == 1)
		assert(it.tools[1].model.Parent == ctx.folder and it.tools[3].model.Parent == nil and (it.tools[1].at - it.at).Magnitude < 1.3, "the soap hangs there")
		onGum()
		step(true)
		step(true)
		assert(glove.lent == "foam" and glove.tool == it.tools[1].model and looped == "foam_loop" and view.still and it:point() == nil and select(4, it:point()) == 1)
		step(false)
		assert(glove.tool == nil and not looped, "let go: it goes back")
		local won = ctx.state.p
		local t = drag(2, 9, dt, true)
		assert(ctx.state.step == 2 and won < 0.1 and t > Gum.SECS[1] * 0.85 and t < Gum.SECS[1] * 1.6, "soap: " .. t)
		assert(pops["SLIPPERY! PULL IT!"] == 1 and glove.tool == nil and not looped and it.lather[1].part.Size.X > 0.05, "it foams, and the soap goes home")
		for _ = 1, 60 do
			step(true) -- still the same press
		end
		assert(ctx.state.p == 0 and not it.hold, "one press, one step")
		step(false)
		assert(select(3, it:point()) == "PULL" and select(4, it:point()) == 2 and glove.lent == nil)

		onGum()
		step(true)
		assert(select(4, it:point()) == 4 and it:point() ~= it.at, "the arrow says which way")
		step(false)
		t = drag(1.2, 1.2, dt)
		assert(looped == "mask_spread" and it.tense > 0.2 and it.off.Magnitude > 0.4, "it stretches")
		step(false)
		step(false, 0.1)
		local p = ctx.state.p
		assert(not looped and p > 0.1 and p < 0.4, "let go: nothing lost")
		rest(step, 1)
		assert(ctx.state.p == p and it.off.Magnitude > 0.05, "it hangs where it was left")
		t = drag(1.2, 12, dt)
		assert(ctx.state.step == 3 and t > (1 - p) * Gum.SECS[2] - 0.35 and t < Gum.SECS[2] + 0.8, "about four seconds, however fast: " .. t)
		assert(pops["CLEAN PULL!"] == 1 and heard.mask_peel == 2 and heard.pop == 1 and not looped and felt.popPerfect == 1 and view.pushed, "two strands snap, then the big one")
		assert(ctx.parts[3].Transparency == 0, "a pink smear")
		rest(step, 1.5)
		assert(ctx.parts[1].CFrame.Position.Y < 0.5 and ctx.parts[2].Transparency == 1 and ctx.parts[4].Transparency == 1, "on the floor, without a hair")

		assert(select(3, it:point()) == "RINSE" and select(4, it:point()) == 3 and it.tools[3].model.Parent == ctx.folder and it.tools[1].model.Parent == nil)
		local v = camera:WorldToViewportPoint(it.tools[3].at) -- a press on the bottle does as well, but wets nothing yet
		input.pointer = Vector2.new(v.X, v.Y)
		input.aim = input.pointer
		step(true)
		assert(glove.lent == "rinse")
		step(false)
		t = drag(0, 9, dt)
		assert(ctx.state.over == "clean" and t > Gum.SECS[3] * 0.8 and t < Gum.SECS[3] + 0.5 and it:point() == nil, "water: " .. t)
		step(true)
		assert(it:finish("clean") < 2 and pops["SQUEAKY CLEAN!"] == 1 and glove.tool == nil and not looped)
		rest(step, 0.2)
		assert(ctx.parts[3].Transparency == 1 and it.tools[3].model.Parent == nil, "nothing left to see")
		it:cancel()
		assert(view.onTargets == view.first and it.tools[1].model.dead and it.tools[3].model.dead)
	end

	for step0, k in Gum.WORK do -- clicks, taps, a flick and an early release: every step stays where it is, and nothing that was won is lost
		local it, ctx, _, step, drag, onGum = salon()
		ctx.state.step, ctx.t = step0, 30
		it:onAct(nil, true)
		for _ = 1, 8 do
			onGum()
			step(true)
			step(true)
			step(false)
			step(false, 0.3)
		end
		assert(ctx.state.step == step0 and ctx.state.p < 0.35 and ctx.state.over == "", "clicks do next to nothing: " .. k .. ctx.state.p)
		local p = ctx.state.p
		drag(12, 0.15)
		step(false)
		rest(step, 0.5)
		assert(ctx.state.step == step0 and ctx.state.p < p + 0.13, "nor does a flick: " .. k)
		p = ctx.state.p
		drag(1, 0.8, nil, step0 ~= 2)
		step(false)
		rest(step, 0.5)
		assert(ctx.state.step == step0 and ctx.state.p > p and it.p == ctx.state.p and it:point() ~= nil, "let go early: " .. k)
		it:cancel()
	end

	do -- held still, soap works too, only slower (whoever cannot rub); two at once are no quicker than the rules
		local it, _, _, _, drag = salon()
		local t = drag(0, 20)
		assert(t > 4 and t < 6, "held still: " .. t)
		it:cancel()
		local state, now = Gum.new(rng), 20
		while state.over == "" do
			now += 0.05
			Gum.act(state, { k = Gum.WORK[state.step], p = math.min(1, state.p + 0.02) }, now)
		end
		assert(now - 20 > 7.8 * 0.85, "four hands: " .. now - 20)
	end

	do -- scissors: they stick in it, and that is all they ever do
		local it, ctx, view, step, _, onGum, glove = salon()
		glove.held, glove.tool = { id = "scissors" }, {}
		input.pointer = Vector2.new(5, 5)
		step(true)
		onGum()
		step(true)
		step(false)
		assert(not pops["GUMMED UP!"], "a stroke that began elsewhere runs past it")
		for _ = 1, 6 do
			step(true)
			assert(view.reaction.settleUntil > clock and ctx.parts[7].Transparency == 0, "a string of gum")
			rest(step, 1)
		end
		assert(pops["GUMMED UP!"] == 3 and pops["SOAP IT FIRST!"] == 3 and next(ctx.acts) == nil and ctx.state.step == 1 and ctx.state.p == 0 and glove.tool, "never cut")
		assert(ctx.parts[7].Transparency == 1)
		it:cancel()
		assert(glove.tool, "their own scissors stay in the hand")
	end

	for i, id in { "foam", "", "rinse", "spray" } do -- bottles of their own
		if id ~= "" then
			local it, ctx, _, step, drag, _, glove = salon()
			ctx.state.step = if i == 1 then 1 else 3
			it:onAct(nil, true)
			glove.held, glove.tool = { id = id }, { own = true }
			step(false)
			assert(select(4, it:point()) == (if i == 1 then 5 else 6) and not it.tools[ctx.state.step].model.Parent, "none hangs there")
			drag(2, 9, nil, true)
			assert((ctx.state.step == 2 or ctx.state.over == "clean") and glove.tool.own, id)
			it:cancel()
		end
	end

	do -- one gum after another in the same salon: soap and water are there each time, however the last one ended and whatever is in the hand
		local glove, old = {}, nil
		local function take(tool, step)
			local at = camera:WorldToViewportPoint(tool.at)
			input.pointer = Vector2.new(at.X, at.Y)
			input.aim = input.pointer
			step(true) -- (with a tool in hand: puts that away)
			step(true)
			return glove.lent == tool.id and glove.tool == tool.model and not glove.held
		end
		for _, ends in { "clean", "late", "rewound with the soap in hand", "rewound with the water in hand", "clean" } do
			for _, held in { "", "scissors", "foam", "rinse", "comb" } do
				if held ~= "" then
					glove.held, glove.tool = { id = held }, { own = true }
				end
				local it, ctx, _, step, drag = salon(glove)
				local how = ends .. ", " .. held
				rest(step, 0.5)
				local soap, water = it.tools[1], it.tools[3]
				assert(soap.model ~= old and not soap.model.dead and not water.model.dead, "a pair of its own")
				if held == "foam" then
					assert(not soap.model.Parent, "they have some in hand")
					glove.held, glove.tool = nil, nil -- and put it down
					rest(step, 0.5)
				end
				assert(soap.model.Parent == ctx.folder and soap.at, "the soap hangs there: " .. how)
				assert(take(soap, step), "one press takes it: " .. how)
				if ends ~= "rewound with the soap in hand" then
					step(false)
					drag(2, 9, nil, true)
					step(false)
					drag(1.2, 9)
					step(false)
					if held ~= "" then
						glove.held, glove.tool = { id = "scissors" }, { own = true }
					end
					rest(step, 1)
					assert(ctx.state.step == 3 and water.model.Parent == ctx.folder and water.at, "the water hangs there: " .. how)
					assert(take(water, step), "and one press takes that: " .. how)
				end
				if ends == "clean" then
					step(false)
					drag(0, 9)
					assert(ctx.state.over == "clean")
				end
				if ends == "clean" or ends == "late" then
					it:finish(ends)
				end
				it:cancel()
				assert(glove.tool == nil and glove.lent == nil and soap.model.dead and water.model.dead and not looped, "nothing left in the glove")
				old = soap.model
			end
		end
	end

	do -- the bottles load late, or never: a bare hand does. And the other hand takes over: neither glove keeps one
		late = {}
		local it, ctx, _, step, drag, onGum, glove = salon()
		onGum()
		step(true)
		assert(it.hold and glove.lent == nil and it.tools[1].model.Parent == nil)
		late[1]()
		step(true)
		assert(glove.lent == "foam" and #it.lather > 0)
		local other = {}
		it:hand({}, false, 1 / 60, other)
		assert(other.tool == it.tools[1].model and glove.tool == nil)
		it:hand(nil, false, 1 / 60, other)
		assert(other.tool == nil and not looped)
		it:cancel()
		late[2]() -- (after it is all over)
		late = nil
	end

	do -- a partner: the wad follows their hand and ours waits; both at once with the soap; and the head is built again half way
		local it, ctx, view, step, drag, onGum = salon()
		local function theirs(a)
			assert(Gum.act(ctx.state, a, ctx.t))
			it:onAct(a, false)
		end
		theirs({ k = "soap", p = 0.07 })
		onGum()
		step(true)
		assert(it.hold and it.p >= 0.07, "two bars of soap")
		step(false)
		ctx.state.p, ctx.state.at, ctx.state.room = 0.95, ctx.t, 0.08
		theirs({ k = "soap", p = 1 })
		assert(it.step == 2 and it.lather and pops["SLIPPERY! PULL IT!"] == 1)
		theirs({ k = "pull", p = 0.07, at = it:seat() + Vector3.new(1, 0.5, 0) })
		for _ = 1, 20 do
			step(false)
		end
		assert(it.p == 0.07 and it.off.X > 0.8, "their pull")
		onGum()
		assert(step(true) and not it.hold, "it is theirs")
		step(false)
		rest(step, 0.6)
		onGum()
		step(true)
		assert(it.hold, "and now ours")
		ctx.state.p, ctx.state.at, ctx.state.room = 0.95, ctx.t, 0.08
		theirs({ k = "pull", p = 1, at = it:seat() })
		assert(it.step == 3 and not it.hold and not looped and it.falls)
		it:cancel()
		local again = module.start(ctx)
		again:update(1 / 60)
		assert(again.step == 3 and ctx.parts[8].Transparency == 1 and ctx.parts[10].Transparency == 0, "no gum on the new head, but the smear")
		again:cancel()
	end

	do -- the server says no: as it has it
		local it, ctx, _, step, drag = salon()
		drag(2, 9, nil, true)
		step(false)
		drag(1, 1)
		ctx.state = Gum.new(rng)
		it:onAct(nil, true)
		step(false)
		step(false)
		assert(it.step == 1 and it.p == 0 and not it.falls and it:point() ~= nil, "back to the soap")
		it:cancel()
	end

	do -- far away on a phone: a finger 24 points beside it still has it; it rides down with the hair; late, it stays
		local it, ctx, view, step, _, onGum = salon()
		camera.ViewportSize, camera.CFrame = Vector2.new(844, 390), CFrame.lookAt(eye * 3, Vector3.new(0, 4, 0))
		onGum()
		input.pointer += Vector2.new(23.5, 0)
		assert(step(true) and it.hold, "48 points across")
		step(false)
		onGum()
		input.pointer += Vector2.new(60, 0)
		assert(not step(true), "no more than that")
		step(false)
		local high = it.high
		view.depth = 0.1
		for cell in view.state.hair do
			view.state.hair[cell] = 0.2
		end
		for _ = 1, 60 do
			step(false)
		end
		assert(it.high < high - 0.25, "cut under it")
		assert(it:finish("late") < 1.5 and pops["TOO LATE!"] == 1)
		for _ = 1, 80 do
			step(false)
		end
		assert(ctx.parts[1].Transparency == 1)
		it:cancel()
	end
end)


check("Lost property, server: clicks and scissors get nothing out, a full pull pays by item, a partial pull at the bell pays nothing", function()
	local Lost = Rules.BY_ID.property
	assert(Lost.ready, "it comes by itself")
	local chance, list = Rules.CHANCE, Rules.LIST
	Rules.CHANCE, Rules.LIST = 1, { Lost }
	local rolled, why = xpcall(function()
		local _, who, c = salon(4, false, 2)
		for _, p in who do
			assert(said(p, "start").id == "property" and said(p, "start").visit == c.visit and not said(p, "due"), "everybody is told as the customer comes")
		end
		assert(c.surprise.at and not c.surprise.holds)
	end, debug.traceback)
	Rules.CHANCE, Rules.LIST = chance, list
	assert(rolled, why)
	for _, full in { true, false } do
		table.clear(kit.sleepers)
		local room = kit.newRoom(nil, nil, kit.store())
		room.start()
		local p = room.alone(7)
		run(0.6)
		assert(room.request(p, "dev", "start", room.Room.of(p).stream[p]))
		run(3)
		assert(room.request(p, "dev", "surprise:property", room.Room.of(p).stream[p]), "from the owner's test keys, ready or not")
		run(3)
		local c = room.Room.of(p).chairs[1]
		local there = seated(p, 1).surprise
		local testProfile = room.Room.profiles[p] -- the owner's temporary slot, separate from the save they opened
		assert(there and there.k == "start" and there.id == "property" and there.teach[1] == p.UserId, "in their hair before any snip, and before anybody's hands are free")
		assert(room.request(p, "seated", c.visit))
		local before, drained = c.state.penalty, c.drained
		run(90)
		assert(c.surprise and c.drained > drained and not c.surprise.holds, "the timer runs, and nothing sinks back")
		local late = room.join(3)
		assert(seated(late, 1).surprise.k == "start", "whoever comes to look sees it too")
		local itemId = Lost.ITEMS[c.surprise.state.item]
		act(room, p, { k = "pull", p = 1, at = Vector3.zero })
		run(0.2)
		act(room, p, { k = "pull", p = 0.2, at = Vector3.zero })
		run(0.2)
		act(room, p, { k = "snip", p = 0.1 })
		run(0.2)
		room.op(p, 1, { t = "cut", cells = { 1, 2, 3, 4, 5, 6, 7, 8 }, len = 0 })
		run(0.2)
		assert(c.surprise and c.surprise.state.p == 0, "a click, a snip and a shave: still in there")
		local n = 0
		while c.surprise and c.surprise.state.p < 1 and n < (if full then 100 else 10) do -- more than there is, ten times a second
			run(0.1)
			n += 1
			local was = c.surprise.state.p
			act(room, p, { k = "pull", p = math.min(1, was + 0.2), at = Vector3.zero })
			act(room, p, { k = "pull", p = math.min(1, was + 0.045), at = Vector3.zero })
			if n == 5 then
				run(0.2)
				assert(c.surprise.holds, "the timer waits while somebody pulls")
			end
		end
		if full then
			assert(n > Lost.SECS * 10 * 0.8 and n < 60, "the server's own seconds: " .. n / 10)
			run(0.5)
			local over = said(p, "end")
			local pay = Rules.pay(Lost, itemId, nil, c.order.price)
			assert(over.outcome == itemId and over.bonus == pay and pay > 0, tostring(over.outcome))
			local line
			for _, m in p.got do
				line = if m[1] == "say" then m else line
			end
			assert(line and table.find(Lost.says[itemId], line[3]), "a word for the " .. itemId)
			assert(testProfile.surprises and testProfile.surprises.property, "met")
		else
			assert(c.surprise and c.surprise.state.p > 0.1 and c.surprise.state.p < 1, "partially pulled")
			drained = c.drained
			run(70)
			assert(c.surprise and c.drained > drained, "left in there, on the customer's own time")
			c.surprise.held, c.surprise.pulledAt = Lost.secs, room.Room.now(c.salon)
			run(0.5)
			assert(not c.surprise.holds, "nobody stops the clock for ever")
			room.Surprises.rewound(1, c)
			assert(c.surprise, "the Time Stone leaves it in")
			room.Surprises.leave(1, c)
			local over = said(p, "end")
			assert(over.outcome == "late" and over.bonus == 0, tostring(over.outcome))
			assert(not (testProfile.surprises and testProfile.surprises.property), "late leaves the lesson for next time")
		end
		assert(c.state.penalty == before and c.state.slaps == 0 and not c.surprise and not c.done, "no points off")
	end
end)

check("Gum and lost property, server: moves that a shaky connection bunches up all count", function()
	for _, id in { "gum", "property" } do
		table.clear(kit.sleepers)
		local room = kit.newRoom(nil, nil, kit.store())
		room.start()
		local p = room.alone(7)
		run(0.6)
		assert(room.request(p, "dev", "start", room.Room.of(p).stream[p]))
		run(3)
		assert(room.request(p, "dev", "surprise:" .. id, room.Room.of(p).stream[p]))
		run(3)
		local c, def = room.Room.of(p).chairs[1], Rules.BY_ID[id]
		if id == "gum" then
			snip(room, p)
			free(room, p, true)
			snip(room, p)
			run(1)
		else
			assert(room.request(p, "seated", c.visit))
		end
		assert(c.surprise.at, id)
		run(5)
		local outcome = if id == "gum" then "clean" else def.ITEMS[c.surprise.state.item]
		for i = 1, if id == "gum" then 3 else 1 do -- made 0.1 s apart, but every second one comes along with the one after it
			local secs, moves = if id == "gum" then def.SECS[i] else def.SECS, 0
			while moves * 0.1 < secs do
				run(0.2)
				for _ = 1, 2 do
					moves += 1
					act(room, p, if id == "gum"
						then { k = def.WORK[i], p = math.min(1, moves * 0.1 / secs) }
						else { k = "pull", p = math.min(1, moves * 0.1 / secs), at = Vector3.zero })
				end
			end
		end
		run(0.5)
		assert(not said(p, "state"), id .. ": none refused")
		assert(said(p, "end").outcome == outcome, id)
	end
end)

check("Lost property, client: hold and drag, no click, no blade, backside blocked, partner handoff, authoritative correction, nothing left behind", function()
	local Lost = Rules.BY_ID.property
	local rng = { NextInteger = function(_, _, to) return to end }
	local shared, clock, heard, pops, looped, felt, bits = kit.loaded, 100, {}, {}, false, {}, 0
	local input = { pointer = Vector2.zero, aim = Vector2.zero, using = false, haptic = function(name) felt[name] = (felt[name] or 0) + 1 end }
	local gui = { ReducedMotionEnabled = false }
	local function wait(t)
		return function(_, name)
			return t[name] or error("no " .. name)
		end
	end
	local client = {
		CameraRig = { shake = function() felt.shake = (felt.shake or 0) + 1 end, bob = function() end }, Input = input, Hands = { hitstop = function() end },
		Fx = { burst = function(kind, at, n) assert(typeof(at) == "Vector3") bits += if kind == "hair" then n else 0 end },
		Sfx = {
			play = function(name, at) assert(typeof(at) == "Vector3" and (shared["shared/Config"].SFX[name] or "") ~= "", name) heard[name] = (heard[name] or 0) + 1 end,
			loop = function(_, on) looped = on end, loopLevel = function() end,
		},
		Tools = { popText = function(_, text) pops[text] = (pops[text] or 0) + 1 end },
	}
	client.WaitForChild = wait(client)
	local meshes = { LostProperty = assert(shared["shared/meshes/LostProperty"]) }
	meshes.WaitForChild = wait(meshes)
	local rules = { CustomerState = shared["shared/CustomerState"], meshes = meshes }
	local eye = Vector3.new(0, 4, -6)
	local camera = { CFrame = CFrame.lookAt(eye, Vector3.new(0, 4, 0)), ViewportSize = Vector2.new(1280, 720), FieldOfView = 50 }
	local function perStud(deep) return camera.ViewportSize.Y / (2 * deep * math.tan(math.rad(camera.FieldOfView / 2))) end
	function camera:WorldToViewportPoint(p)
		local q = self.CFrame:PointToObjectSpace(p)
		local k = perStud(-q.Z)
		return Vector3.new(self.ViewportSize.X / 2 + q.X * k, self.ViewportSize.Y / 2 - q.Y * k, -q.Z)
	end
	function camera:ViewportPointToRay(x, y)
		local k = perStud(1)
		return { Origin = self.CFrame.Position, Direction = self.CFrame:VectorToWorldSpace(Vector3.new((x - self.ViewportSize.X / 2) / k, (self.ViewportSize.Y / 2 - y) / k, -1).Unit) }
	end
	local env = setmetatable({
		script = { Parent = { Parent = client } }, require = function(m) return m end, os = { clock = function() return clock end }, workspace = { CurrentCamera = camera },
		game = { GetService = function(_, name)
			return if name == "GuiService" then gui else { WaitForChild = function() return { WaitForChild = wait(rules) } end }
		end },
	}, { __index = getfenv() })
	local module = setfenv(assert(loadstring(kit.property, "=client/surprises/Property")), env)()

	local function salon(turn, given)
		heard, pops, felt, bits = {}, {}, {}, 0
		camera.ViewportSize, camera.CFrame = Vector2.new(1280, 720), CFrame.lookAt(eye, Vector3.new(0, 4, 0))
		local view = {
			iNeck = 1, iHead = 2, bones = { { pos = Vector3.new(0, 1.5, 0), tr = Vector3.zero }, { pos = Vector3.new(0, 2, 0), tr = Vector3.zero } }, headC = Vector3.new(0, 3, 0),
			state = { scalp = {}, hair = {} }, decoded = { positions = {}, normals = {} }, reaction = {}, faces = {}, depth = 0.4, pushed = 0, tugged = 0,
			order = { look = { hair = Color3.fromRGB(1, 2, 3) } },
		}
		for a = 0, 330, 15 do
			for b = 10, 80, 7 do
				local x, y = math.rad(a), math.rad(b)
				local n = Vector3.new(math.cos(x) * math.cos(y), math.sin(y), math.sin(x) * math.cos(y))
				table.insert(view.decoded.normals, n)
				table.insert(view.decoded.positions, view.headC + n * 1.3)
				view.state.scalp[#view.decoded.normals], view.state.hair[#view.decoded.normals] = #view.decoded.normals, 1
			end
		end
		view.hair = { hit = function() return nil end, blow = function() view.tugged += 1 end }
		function view:_world() return CFrame.identity end
		function view:hairDepth() return self.depth end
		function view:headPosition() return self.headC end
		function view:express(name) self.faces[name] = true end
		function view:lookAt() end
		function view:vocal() end
		function view:holdStill() end
		function view:push() self.pushed += 1 end
		view.first = function() end
		view.onTargets = view.first
		local ctx = { view = view, t = 1, chair = 1, state = given or Lost.new(rng, turn), def = Lost, parts = {}, acts = 0, actedAt = -10 }
		function ctx:prop(name)
			local part = { Size = Vector3.new(0.5, 1, 0.4), PivotOffset = CFrame.new(0, 0.3, 0), name = name }
			table.insert(self.parts, part)
			return part
		end
		local it
		function ctx:act(a)
			if clock - self.actedAt < Lost.every - 1e-6 or not Lost.act(self.state, a, self.t) then
				return false
			end
			self.actedAt = clock
			self.acts += 1
			it:onAct(a, true)
			return true
		end
		it = module.start(ctx)
		local glove, was = {}, false
		local function step(down, dt)
			dt = dt or 1 / 60
			clock += dt
			ctx.t += dt
			input.using = down
			local at, pose = it:hand(if down and not glove.held then {} else nil, down and not was, dt, glove)
			was = down
			assert(at == nil or pose == "pinch")
			for _, e in view.bones do
				e.tr = Vector3.zero
			end
			view.onTargets(dt)
			view.leans = view.bones[2].tr.Magnitude
			assert(view.leans < 0.6, "not off its neck")
			it:update(dt)
			for _, part in ctx.parts do
				assert(part.CFrame.Position.Magnitude < 30 and part.Size.Magnitude < 10, "a part got lost") -- (also for nan)
			end
			return at
		end
		local function aim(p)
			input.pointer = Vector2.new(p.X, p.Y)
			input.aim = input.pointer
		end
		-- takes hold of the thing and drags that way (studs on the screen), until it is out or secs have gone; how long it took
		local function drag(way, secs, dt)
			aim(camera:WorldToViewportPoint(it.thing.at))
			local from, k, t = input.pointer, perStud((it.thing.at - eye):Dot(camera.CFrame.LookVector)), 0
			step(false, 0.1)
			while t < secs and ctx.state.p < 1 do
				t += dt or 1 / 60
				local far = math.min(t * 3, 1)
				aim(from + Vector2.new(way.X, -way.Y) * (far * k))
				step(true, dt)
			end
			return t
		end
		return it, ctx, view, step, drag, aim, glove
	end

	local noise = { remote = "pick", sandwich = "chomp", shoe = "boing" }
	for _, calm in { false, true } do
		gui.ReducedMotionEnabled = calm
		for _, dt in { 1 / 60, 1 / 20 } do -- remote (front), sandwich (back), shoe (side)
			for turn, way in { Vector2.new(0, 0.7), Vector2.new(-0.7, 0.1), Vector2.new(0.2, -0.7) } do
				local it, ctx, view, step, drag = salon(turn)
				local id = Lost.ITEMS[ctx.state.item]
				assert(#ctx.parts == 4 and it.thing.id == id, "one item and three hair locks")
				if turn == 2 then
					local where, _, word, lesson, away = it:point()
					assert(where == it.thing.at and word == "PULL" and lesson == 3 and away, "backside: walk round first")
					camera.CFrame = CFrame.lookAt(Vector3.new(0, 4.5, 6), Vector3.new(0, 3.5, 0))
					step(false)
				end
				local where, _, word, lesson, away = it:point()
				assert(where == it.thing.at and word == "PULL" and lesson == 1 and not away, "a ring round it")
				drag(way, 0.8, dt)
				assert(looped and view.leans > 0.02 and select(4, it:point()) == 2 and it.thing.off:Dot(it.thing.out) > 0, "it creaks, the head comes along, out of the hair it goes")
				step(false)
				step(false, 0.1)
				step(false, 0.1)
				local won = ctx.state.p
				assert(not looped and won > 0.1 and won < 0.5, "let go: still in there, nothing lost")
				local took = drag(way, 6, dt)
				assert(ctx.state.p == 1 and took > (1 - won) * Lost.SECS - 0.1 and took < Lost.SECS + 1, "its own pace: " .. took)
				assert(Lost.done(ctx.state, 1) == id and pops["SHLOOP!"] == 1 and view.pushed == 1 and it.thing.fly and not looped, "out it pops")
				assert(bits >= 16 and heard.pop == 1 and heard[noise[id]] == 1 and felt.shake == 1 and view.faces.wince and view.faces.openwide, id)
				assert((view.tugged > 0) == not calm, "the hair is tugged along")
				assert(it:point() == nil and it:finish(id) == 2.6 and pops["SHLOOP!"] == 1)
				for _ = 1, 170 do
					step(false)
				end
				for _, part in ctx.parts do
					assert(part.Transparency == 1, "all gone: " .. part.name)
				end
				it:cancel()
				it:cancel()
				assert(view.onTargets == view.first)
			end
		end
	end
	gui.ReducedMotionEnabled = false

	do -- backside item cannot be touched, pulled or clinked through the head
		local it, ctx, view, step, _, aim, glove = salon(2)
		assert(it:behind(it.thing) and not it:touched(0.45), "hidden behind the head")
		aim(camera:WorldToViewportPoint(it.thing.at))
		assert(not step(true) and not it.hold and ctx.acts == 0 and ctx.state.p == 0, "no grab through the head")
		step(false)
		glove.held = { id = "scissors" }
		for _ = 1, 20 do
			step(true)
		end
		assert(not pops["CLINK!"] and not view.reaction.settleUntil, "no clink through the head")
		it:cancel()
	end

	do -- clicks, a press that does not move, a flick
		local it, ctx, _, step, drag, aim = salon(1)
		ctx.t = 30
		for _ = 1, 6 do
			aim(camera:WorldToViewportPoint(it.thing.at))
			step(true)
			step(false)
			step(false, 0.15)
		end
		for _ = 1, 60 do
			step(true)
		end
		assert(select(3, it:point()) == "PULL" and select(4, it:point()) == 2, "held still: the ring shows where to drag it")
		step(false)
		drag(Vector2.new(9, 0), 0.1)
		step(false)
		step(false, 0.2)
		assert(ctx.state.p < 0.1, "clicks and flicks do nothing")
		it:cancel()
	end

	do -- scissors: a clink at most, however long they rub
		local it, ctx, view, step, _, aim, glove = salon(1)
		for id in rules.CustomerState.CUT do
			glove.held = { id = id }
			aim(camera:WorldToViewportPoint(it.thing.at))
			for _ = 1, 90 do
				step(true)
				assert(view.reaction.settleUntil > clock, "the blades stay shut on it")
			end
			step(false)
		end
		assert(ctx.acts == 0 and ctx.state.p == 0 and pops["CLINK!"] >= 4 and pops["CLINK!"] <= 8 and pops["PULL IT OUT!"], "still in there")
		aim(Vector2.new(5, 5))
		step(false, 0.5)
		step(true)
		assert(view.reaction.settleUntil < clock, "elsewhere they cut as always")
		it:cancel()
	end

	do -- partner handoff, authoritative refusal, far phone, cut under it, end of time
		local it, ctx, view, step, drag, aim = salon(1)
		local a = { k = "pull", p = 0.1, at = Vector3.new(0.1, 0.2, 0) }
		assert(Lost.act(ctx.state, a, ctx.t))
		it:onAct(a, false)
		step(false)
		assert(it.thing.p == 0.1 and it.thing.tense > 0, "their pull")
		aim(camera:WorldToViewportPoint(it.thing.at))
		assert(step(true) and not it.hold, "it is theirs")
		step(false)
		for _ = 1, 40 do -- past THEIRS
			step(false)
		end
		aim(camera:WorldToViewportPoint(it.thing.at))
		assert(step(true) and it.hold, "now ours")
		-- partner pulls further than us: they take it over and clear our hold
		local further = { k = "pull", p = math.min(1, it.thing.p + 0.1), at = Vector3.new(0, 0.6, 0) }
		assert(Lost.act(ctx.state, further, ctx.t + 0.5))
		it:onAct(further, false)
		assert(not it.hold and not looped and it.thing.p == further.p, "further partner keeps it")
		step(false)
		for _ = 1, 40 do
			step(false)
		end
		drag(Vector2.new(-0.7, 0), 6)
		assert(ctx.state.p == 1, "ours finishes it")
		step(false)
		ctx.state = Lost.new(rng, 1)
		it:onAct(nil, true)
		step(false)
		assert(it.thing.p == 0 and not it.thing.fly and ctx.parts[1].Transparency == 0, "it did not count: back in there")

		camera.ViewportSize, camera.CFrame = Vector2.new(844, 390), CFrame.lookAt(eye * 3, Vector3.new(0, 4, 0))
		local spot = camera:WorldToViewportPoint(it.thing.at)
		aim(spot - Vector3.new(23.5, 0, 0))
		assert(it:touched(0.45) == it.thing, "48 points across")
		aim(spot - Vector3.new(60, 0, 0))
		assert(not it:touched(0.45))
		local high = it.thing.high
		view.depth = 0
		for cell in view.state.hair do
			view.state.hair[cell] = 0
		end
		for _ = 1, 60 do
			step(false)
		end
		assert(it.thing.high < high - 0.3 and ctx.parts[1].Transparency == 0, "bald under it: it stands on the skin")
		it:finish("late")
		for _ = 1, 60 do
			step(false)
		end
		for _, part in ctx.parts do
			assert(part.Transparency == 1)
		end
		it:cancel()
		-- somebody who comes in the middle sees it partially out, or already gone
		it, ctx = salon(1, { item = 2, place = 1, p = 0.4, room = 0, at = 0 })
		assert(ctx.parts[1].Transparency == 0 and it.thing.id == "sandwich" and it.thing.off.Magnitude > 0 and it:point() == it.thing.at)
		it:cancel()
		it, ctx = salon(1, { item = 2, place = 1, p = 1, room = 0, at = 0 })
		assert(ctx.parts[1].Transparency == 1 and it:point() == nil)
		it:cancel()
		-- a late refusal of an older move puts it back in there although the last one counted: the server's next word takes it out
		it, ctx, view, step = salon(1)
		ctx.state.p = 0.9
		it:onAct(nil, true)
		step(false)
		ctx.state.p = 1
		it:onAct(nil, true)
		for _ = 1, 170 do
			step(false)
		end
		assert(it.thing.gone and ctx.parts[1].Transparency == 1 and it:point() == nil, "out on the server, out here")
		it:cancel()
	end
end)

check("Phone call: a click, a tap, RT, a held sweep, a flick and a partner's smack each sound once, through client/Surprises", function()
	local shared, def, clock = kit.loaded, Rules.BY_ID.phone, 100
	local Config = shared["shared/Config"]
	for _, how in { "click", "tap", "pad", "sweep", "flick", "partner", "only the end" } do
		local heard, sent, user = {}, 0, { PreferredInput = if how == "tap" then "touch" elseif how == "pad" then "gamepad" else "mouse" }
		local function wait(t)
			return function(_, name)
				return t[name] or error("no " .. name)
			end
		end
		local function thing()
			local part = { Size = Vector3.one, PivotOffset = CFrame.identity }
			function part.PivotTo() end
			function part.Clone() return thing() end
			function part.Destroy() end
			return part
		end
		local mods = {
			HUD = { surprise = function() end }, Lobby = { shared = {} }, Quality = {}, ToolModels = {}, CameraRig = { shake = function() end }, Fx = { burst = function() end },
			Input = { pointer = Vector2.zero, inPlay = function() return true end, haptic = function() end }, Voice = { say = function() end }, Tools = { popText = function() end },
			MeshBuilder = { build = function() return { part = thing() } end },
			Sfx = { play = function(name, at, volume)
				assert((Config.SFX[name] or "") ~= "" and typeof(at) == "Vector3" and volume > 0, name)
				heard[name] = (heard[name] or 0) + 1
				return { Destroy = function() assert(name == "phone_talk", "cut off: " .. name) end }
			end },
		}
		mods.WaitForChild = wait(mods)
		local rules = { Surprises = Rules, MeshData = { decode = function() return { tris = {}, tags = {} } end }, Swing = shared["shared/Swing"], BodyPose = shared["shared/BodyPose"],
			Config = Config, PhoneMotion = shared["shared/PhoneMotion"], meshes = { WaitForChild = function() return {} end } }
		local env = setmetatable({
			script = { Parent = mods }, require = function(m) return m end, warn = function(...) error(table.concat({ ... }, " ")) end, os = { clock = function() return clock end },
			workspace = { CurrentCamera = { ViewportSize = Vector2.new(1000, 1000), FieldOfView = 60, CFrame = Config.CHAIRS[1] * CFrame.new(0, 2, -5),
				WorldToViewportPoint = function() return Vector3.new(500, 500, 5), true end } },
			Enum = { KeyCode = {}, Material = {}, PreferredInput = { KeyboardAndMouse = "mouse" } }, Instance = { new = thing }, task = { spawn = function(f, ...) f(...) end },
			game = { GetService = function(_, name)
				return if name == "Players" then { LocalPlayer = { UserId = 1 } } elseif name == "GuiService" then {} elseif name == "UserInputService" then user
					else { WaitForChild = function() return { WaitForChild = wait(rules) } end }
			end },
		}, { __index = getfenv() })
		local inner = setmetatable({ script = { Parent = { Parent = mods } } }, { __index = env })
		mods.surprises = { WaitForChild = wait({ Phone = setfenv(assert(loadstring(kit.phone, "=client/surprises/Phone")), inner)() }) }
		local S = setfenv(assert(loadstring(kit.client, "=client/Surprises")), env)()
		local view = { iHead = 1, bones = { { dl = CFrame.identity, tr = Vector3.zero } }, boneIndex = {}, cf = Config.CHAIRS[1], expr = "idle", state = { scalp = { 1 } },
			decoded = { positions = { Vector3.new(1, 3, 0) } }, headPosition = function() return Config.CHAIRS[1] * Vector3.new(0, 3, 0) end, express = function() end, lookAt = function() end }
		S.init({ infos = { { visit = 5 } }, view = function() return view end, send = error, sendOnly = function(_, op) sent += if op.k == "act" then 1 else 0 end })
		local function frames(secs)
			for _ = 1, math.floor(secs * 60 + 0.5) do
				clock += 1 / 60
				S.frame(1 / 60, 1, true)
			end
		end
		S.onServer(1, { k = "start", visit = 5, id = "phone", seed = 1, cell = 1, t = 0, state = def.new(), teach = {} })
		frames(4.2)
		assert(heard.phone_ring == 3 and heard.phone_open == 1 and heard.phone_talk == 1 and not heard.phone_smack, "rings, opens, the other end talks")
		local glove, ray = {}, { ClosestPoint = function(_, q) return q + Vector3.new(0, if how == "tap" or how == "pad" then 0.7 else 0, 0) end }
		if how == "flick" then
			assert(S.smack(1, { v = Vector3.new(9, 0, 0) }, glove, false, 1 / 60))
		elseif how == "partner" then
			S.onServer(1, { k = "act", visit = 5, a = { k = "smack" }, state = { smacked = true } })
		elseif how ~= "only the end" then
			assert(S.hand(1, ray, how ~= "sweep", 1 / 60, glove))
		end
		if how ~= "only the end" then
			assert(heard.phone_smack == 1, "at once, not when the server answers: " .. how)
			frames(0.2)
		end
		S.onServer(1, { k = "end", visit = 5, outcome = "smacked", bonus = 0 })
		frames(3)
		assert(heard.phone_smack == 1 and heard.phone_clatter == 2 and not heard.phone_shut and heard.phone_talk == 1, "one smack, then the floor: " .. how)
		assert(sent == (if how == "partner" or how == "only the end" then 0 else 1), how)
	end
end)
