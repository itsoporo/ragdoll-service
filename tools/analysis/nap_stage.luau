-- check.ps1: whole rounds on the real client/NapStage, with a pretend sleeper, gloves and screen. What they are asked for has to be there in the
-- real modules (src = their sources), and what the stage shows has to be what the rules (Shared.NapRaid) say. How it looks: tools/blender/render_nap_raid.py.
local src, check, loaded, V3, CF, Random, makeEnv = ...
local Rules, V2 = loaded["shared/NapRaid"], makeEnv().Vector2
local head = setmetatable({ points = { noseTip = V3.new(0, 2.9, -1.2) } }, { __index = loaded["shared/MeshData"].decode(src.head) }) -- (client/Variety adds the points)

local function stage(opts)
	local w = { clock = 100, parts = {}, heard = {}, said = {}, shown = {}, floats = {}, sent = {}, later = {} }
	local function class(props)
		local o = { Parent = nil, Size = V3.one, CFrame = CF.identity, PivotOffset = CF.identity, Transparency = 0 }
		for k, v in props or {} do o[k] = v end
		function o.Clone(self) return class(self) end
		function o.Destroy(self) self.Parent, self.gone = nil, true end
		table.insert(w.parts, o)
		return o
	end
	local camera = { CFrame = CF.lookAt(V3.new(0, 4.6, -6.2), V3.new(0, 3.9, 0)), FieldOfView = 59, ViewportSize = { X = 667, Y = 375 } }
	function camera.WorldToViewportPoint(self, p)
		local q = self.CFrame:Inverse() * p
		local k = 375 / 2 / math.tan(math.rad(self.FieldOfView) / 2) / -q.Z
		return V3.new(667 / 2 + q.X * k, 375 / 2 - q.Y * k, -q.Z)
	end
	-- a module of the game: only what it really has, and every call is heard
	local function module(name, says)
		local own = { _name = name }
		return setmetatable(own, { __index = function(_, k)
			assert(string.find(src[name], "\nfunction " .. name .. "." .. k .. "(", 1, true) or string.find(src[name], "\n" .. name .. "." .. k .. " = ", 1, true), name .. "." .. k .. " does not exist")
			return function(...)
				w.heard[name .. "." .. k] = (w.heard[name .. "." .. k] or 0) + 1
				return if says[k] then says[k](...) else nil
			end
		end })
	end
	local view = { t = 0, cf = CF.identity, headC = V3.new(0, 3.05, 0), decoded = head, state = { scalp = {} }, bones = {}, boneIndex = {}, droop = 0, model = class(), vocals = {} }
	for v, tag in head.tags do
		if tag == "scalp" then table.insert(view.state.scalp, v) end
	end
	for i, b in head.bones do
		view.bones[i] = { name = b.name, pos = b.position, anim = b.name ~= "Root", tr = V3.zero, tp = V3.zero }
		view.boneIndex[b.name] = i
	end
	view.iHead, view.iNeck = view.boneIndex.Head, view.boneIndex.Neck
	function view._world() return CF.Angles(0.1, 0, 0) end
	function view.headPosition(self) return self:_world() * self.headC end
	function view.hairDepth() return 0.4 end
	function view.lookAt() end
	function view.push(_, at, v) assert(at.Magnitude < 20 and v.Magnitude > 1) end
	function view.vocal(_, kind) table.insert(view.vocals, kind) end
	function view.destroy(self) self.dead = true end
	view.hair = { hit = function(_, at, dir) return if opts.bald then nil else at + dir * 0.9 end, blow = function() end }
	local mods = {
		NapRaid = Rules, Looks = { get = function() return { hair = "curly" } end }, Net = { get = function() return { AfterHit = { FireServer = function(_, id, t, x, y) table.insert(w.sent, { id, t, x, y }) end } } end },
		Orders = { generate = function() return { look = {} } end }, Quality = { tier = opts.tier or "low" },
		CustomerView = { new = function() return view end }, DecorView = { pieces = function(id) return if opts.poor then nil else { { part = class({ Size = V3.new(1, 2, 1) }), center = CF.new(0, 1, 0) } } end },
		Surprises = { prop = function(name) return class({ Size = V3.new(0.5, 1, 0.5), PivotOffset = CF.new(0, -0.5, 0) }) end },
		CameraRig = module("CameraRig", { chair = function() return 1 end, distance = function() return 0.5 end, eyeCFrame = function() return camera.CFrame end }),
		Fx = module("Fx", {}), Input = module("Input", {}), Voice = module("Voice", {}),
		Sfx = module("Sfx", { play = function(name) w.heard[name] = (w.heard[name] or 0) + 1 return class() end }),
		Hands = module("Hands", { workOffset = function() return V3.new(0, 0, -0.8) end, attachment = function() return V3.new(1, 5, -1) end, palmPosition = function() return V3.new(-2, 2.6, -3) end, overhead = function() return V3.new(0, 9, -3) end }),
		Ui = { C = setmetatable({}, { __index = function(_, k) return k end }), translate = function(t) return t end },
	}
	local folder = {}
	function folder.WaitForChild(_, name) return if name == "Shared" then folder else name end
	local C3 = makeEnv().Color3
	local env = setmetatable({
		script = { Parent = folder }, require = function(name) return assert(mods[name], name) end, workspace = { CurrentCamera = camera },
		game = { GetService = function(_, name) return if name == "GuiService" then { ReducedMotionEnabled = opts.calm } else folder end },
		os = { clock = function() return w.clock end }, math = setmetatable({ noise = function() return 0.3 end }, { __index = math }),
		task = { delay = function(secs, f) table.insert(w.later, { w.clock + secs, f }) end, wait = function() end },
		Instance = { new = function() return class() end }, Color3 = C3, Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }),
	}, { __index = makeEnv() })
	local Stage = setfenv(assert(loadstring(src.NapStage, "=client/NapStage")), env)()
	Stage.palmAt = function() w.palms = (w.palms or 0) + 1 end
	return Stage, w, view
end

-- One round, `dt` a frame; hold(t) = is the button down? Returns the round, the one the "server" made of the messages, and what was seen.
local function round(opts, dt, hold, aim)
	local Stage, w, view = stage(opts)
	local s = assert(Stage.build())
	local plan = Rules.plan(opts.seed or 7, opts.easy)
	local r = { id = 5, game = "nap", phase = "play", round = Rules.round(plan), t0 = w.clock + 3, aim = V2.new(334, 100) }
	local seen = { states = {}, pulls = 0, most = 0 }
	r.ui = {
		say = function(words) table.insert(w.said, words) end,
		float = function(_, words) table.insert(w.floats, words) end,
		raid = function(now)
			seen.states[now.state] = (seen.states[now.state] or 0) + 1
			seen.pulls += if now.pull then 1 else 0
			assert(now.cheek.X == now.cheek.X and now.u >= 0 and now.u <= 1 and now.breath >= 0 and now.breath <= 1 and now.stirs <= Rules.STIRS)
			local t = w.clock - r.t0
			if t > 0 and w.clock - (seen.turned or 0) > 0 and now.state == "sleep" then
				assert(Rules.asleep(plan, t) == "sleep", "an eye is open and the screen says Z")
			end
		end,
	}
	Stage.reset(s, r)
	local env = { left = opts.left, cf = CF.identity }
	local parked, down = {}, false
	local over, words, secs = nil, nil, nil
	while w.clock < (over or r.t0 + Rules.SECS) + (if over then secs else 0) do
		w.clock += dt
		view.t += dt
		local t = w.clock - r.t0
		for i = #w.later, 1, -1 do
			if w.later[i][1] <= w.clock then table.remove(w.later, i)[2]() end
		end
		if not over then
			r.aim = if aim then aim(t) else r.aim
			local want = t > 0 and hold(t, r.round, plan)
			if want == "out" then
				Stage.out(s, r)
			elseif want and not down then
				Stage.press(s, r)
			elseif down and not want then
				Stage.release(s, r)
			end
			down = want == true
		end
		view.onTargets(dt)
		Stage.frame(s, r, dt, env, parked)
		if not over and (t >= Rules.SECS or r.round.over) then
			r.phase, over = "over", w.clock
			words, secs = Stage.ending(s, r)
		end
		for _, part in w.parts do
			if part.Parent and part.CFrame then
				local p = part.CFrame.Position
				assert(p.X == p.X and p.Y == p.Y and p.Magnitude < 80 and part.Size.Y > 0 and part.Size.Y < 12, "something flew off: " .. tostring(p))
			end
		end
		seen.most = math.max(seen.most, #s.pile)
	end
	local twin = Rules.round(plan)
	for _, m in w.sent do
		assert(m[1] == 5)
		Rules.act(twin, m[2], m[3], m[4])
	end
	assert(Rules.total(twin, Rules.SECS) == Rules.total(r.round, Rules.SECS), "the server hears the same round")
	local pops, line = 0, Stage.ended(s)
	for _, e in r.round.log do pops += if e.what == "pop" then 1 else 0 end
	assert(pops == #w.floats, "every one of them pops on the screen")
	assert(seen.most <= 9 and w.palms > 100)
	Stage.rest(s)
	Stage.free(s)
	local left = 0
	for i = 1, #w.parts do
		local home = w.parts[i].Parent
		left += if home and not home.gone then 1 else 0
	end
	assert(left == 0 and view.dead, left .. " parts left behind")
	return r.round, w, seen, words, line
end

local function careful(t, r, plan)
	if Rules.asleep(plan, t) ~= "sleep" then
		return false
	end
	local hold = r.hold
	return not hold or select(2, Rules.look(r, hold.slot, t)) < Rules.LOUD - 0.1
end

check("client/NapStage: a careful round, on every kind of device and with either hand", function()
	for _, opts in { { easy = true }, { seed = 3, left = true }, { seed = 11, tier = "high", calm = true }, { seed = 21, bald = true }, { seed = 5, poor = true } } do
		for _, dt in { 1 / 60, 1 / 20 } do
			local n = 0
			local r, w, seen, words, line = round(opts, dt, careful, function(t) return V2.new(334 + 160 * math.sin(t * 0.9), 110) end)
			for _, slot in r.slots do n += slot.n end
			assert(n >= 5 and seen.states.sleep and seen.states.tell and seen.states.look and seen.pulls > 20, "what there is to see")
			assert(r.over == nil and words == "TIME! OUT WE GO!" and line == "Nobody woke up. All of it is out!", words)
			assert(w.heard.snore >= 5 and not w.heard["Voice.yell"], "they snore, and nobody screams")
			if opts.easy then assert(table.find(w.said, "STOP!"), "the first round says when") else assert(not table.find(w.said, "STOP!")) end
		end
	end
end)
check("client/NapStage: who never lets go is caught, and the third time they wake up", function()
	for _, calm in { false, true } do
		local r, w, seen, words, line = round({ seed = 7, calm = calm }, 1 / 60, function(t) return t % 2.5 > 0.1 end)
		assert(r.over == "woke" and words == "THEY WOKE UP!" and line ~= "Nobody woke up. All of it is out!")
		assert(w.heard["Voice.yell"] == 1 and (table.find(w.said, "CAUGHT!") or table.find(w.said, "TOO LOUD!")), "one scream, and words for it")
		assert((w.heard["CameraRig.shake"] == nil) == calm and (w.heard["Hands.hitstop"] == nil or not calm), "Reduced Motion: nothing shakes")
	end
end)
check("client/NapStage: out on tiptoe with what there is", function()
	local r, w, _, words = round({ seed = 7 }, 1 / 30, function(t, r, plan)
		return if t > 12 then "out" else careful(t, r, plan)
	end)
	assert(r.over == "out" and words == "SNUCK OUT!" and w.heard.pick >= 3 and Rules.total(r, 12) == r.score)
end)
