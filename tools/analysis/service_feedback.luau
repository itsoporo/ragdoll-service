-- Exercise the real client modules against a moving contact point and a virtual clock.
local src, check, loaded, fxWorld = ...
local Config, State = loaded["shared/Config"], loaded["shared/CustomerState"]
local function noop() end
local function identity() return CFrame.identity end

local function salon()
	local s = { t = 10, parts = {}, played = {}, wires = {} }
	local shared = { Net = { get = function() return { Op = { Parent = {} } } end } }
	function shared:WaitForChild(name)
		return self[name] or assert(loaded["shared/" .. name], name)
	end
	local modules = {
		WaitForChild = function(self, name) return self[name] or {} end,
		Sfx = { play = noop, loop = noop, loopLevel = noop }, Fx = { burst = noop },
		Grip = { init = noop }, Input = {}, HUD = { toast = noop, teaching = noop }, HudPlugs = { sneeze = noop }, CameraRig = { shake = noop, bob = noop },
		ToolDefs = { DEFS = { safetyscissors = {}, scissors = {}, barberscissors = {}, proscissors = {} }, state = function() return { bites = 1 } end },
	}
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end }, Players = { LocalPlayer = { UserId = 1 } }, SoundService = { FindFirstChild = noop },
		Workspace = { BulkMoveTo = function(_, parts, cfs)
			for i, p in parts do p.CFrame = cfs[i] end
		end },
	}
	local function new(class)
		local o = { ClassName = class, Transparency = 0 }
		if class == "Part" then
			table.insert(s.parts, o)
		elseif class == "Wire" then
			table.insert(s.wires, o)
		elseif class == "AudioPlayer" then
			o.IsReady, o.Ended = true, { Once = noop }
			o.Clone = table.clone
			function o:Play()
				for _, wire in s.wires do
					if wire.SourceInstance == self and wire.TargetInstance.ClassName == "AudioDeviceOutput" then
						assert(self.Parent and wire.Parent and wire.TargetInstance.Parent)
						assert(self.Asset == "rbxassetid://" .. Config.SFX[self.Name] and tonumber(Config.SFX[self.Name]))
						table.insert(s.played, self)
						return
					end
				end
				error("unwired player")
			end
		end
		return o
	end
	local env = setmetatable({
		game = { GetService = function(_, name) return services[name] or {} end },
		script = { Parent = modules }, require = function(m) return m end,
		workspace = { CurrentCamera = {} }, Instance = { new = new }, RaycastParams = { new = function() return {} end },
		warn = function(tag, message)
			if tag ~= "[Hands] using fallback hands:" then error(tostring(tag) .. tostring(message)) end
		end,
		Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }),
		os = { clock = function() return s.t end },
		math = setmetatable({ random = function(a) return a or 0 end }, { __index = math }),
		task = { defer = noop, delay = noop, wait = function(dt) s.t += dt end },
	}, { __index = getfenv() })
	function s.load(name)
		modules[name] = setfenv(assert(loadstring(src[name], "=client/" .. name)), env)()
		return modules[name]
	end
	s.modules, s.task = modules, env.task
	return s
end

check("D1: scissors held still through a sneeze cut nothing; moved, they keep cutting through the wind-up but not in the kick back", function()
	for _, id in Config.LADDERS.cut do
		for _, resting in { true, false } do
			local s = salon()
			s.modules.Hands = { hitstop = noop }
			local tools = s.load("Tools")
			tools.popText = noop
			local reactions = s.load("Reactions")
			local jaws = { bites = 0 }
			s.modules.ToolDefs.state = function() return jaws end
			local hand = { held = { id = id, parts = {} }, wasTouching = true }
			local view = {
				order = { services = {} }, visit = 1, cf = CFrame.identity, state = { hair = table.create(48, 1), minLen = 0 },
				headPosition = function() return Vector3.zero end, boneIndex = {}, decoded = { points = { noseTip = Vector3.zero } },
				_world = identity, _impulse = noop, _burst = noop, express = noop, vocal = noop, push = noop, _goals = noop,
				setHairGuide = noop, setHairPick = noop, hairTargetAt = noop, setMakeupGuide = noop, setBrowGuide = noop, setDotGuide = noop,
				hairSnip = function(_, at) return { [0.2] = { at.X } } end,
				apply = function(self, op) return State.apply(self.state, op) end,
			}
			tools.init({ sendOnly = noop, event = noop, toast = noop })
			reactions.init({ view })
			reactions.onServer(1, { k = "sneeze", id = 1, lead = 1 })
			for i = 1, 48 do
				if i == 31 then reactions.onServer(1, { k = "achoo" }) end
				local p = Vector3.new(i, 0, 0)
				jaws.bites = i -- a bite every frame
				tools.use({ hand = hand, view = view, chair = 1, tip = p, hit = { pos = p, normal = Vector3.yAxis, tag = "scalp" }, using = true, resting = resting, dt = 1 / 30 })
				s.t += 1 / 30
			end
			tools.flush()
			assert(view.state.hair[20] == (if resting then 1 else 0.2), if resting then "the wind-up swept the head under the blade" else "the wind-up stopped a moving blade")
			assert(view.state.hair[40] == 1, "the kick back was traced as a stroke")
		end
	end
end)

-- a camera straight in front of the face; the ray goes through this point of the glass Tools has there
local function rayAt(x, y)
	return { Origin = Vector3.new(x, y, -6), Direction = Vector3.new(0, 0, 1) }
end

check("mask peel: the sheet is told the spot on the skin that was taken hold of, for as long as it is held", function()
	local s = salon()
	s.modules.Hands = { hitstop = noop }
	local tools = s.load("Tools")
	tools.init({ send = noop, sendOnly = noop, event = noop, toast = noop })
	local told = {}
	local view = {
		order = { services = {} }, state = { mask = 1, peeled = false }, iHead = 1, _world = identity, maskSetFraction = function() return 1 end,
		raycast = function(_, from) return { tag = "face", pos = Vector3.new(from.X, from.Y - 0.2, -0.4), normal = -Vector3.zAxis } end,
		foodAt = noop, faceCells = function() return { 1 } end, holdStill = noop, setHairGuide = noop, setHairPick = noop, hairTargetAt = noop,
		setMakeupGuide = noop, setBrowGuide = noop, setDotGuide = noop, headPosition = function() return Vector3.zero end, mouthPosition = function() return Vector3.new(0, 9, 0) end, foodPosition = noop, peelTo = function(_, frac, hand, grab) table.insert(told, { frac, hand, grab }) end,
	}
	tools.use({ hand = {}, view = view, chair = 1, tip = Vector3.zero, using = false, dt = 1 / 60 })
	table.clear(told)
	for i = 0, 5 do
		tools.tugMask(view, 1, rayAt(-0.8 + i * 0.05, 2.9), 1 / 60)
	end
	assert(#told == 6, "told " .. #told .. " times")
	for _, t in told do
		assert(t[3] and (t[3] - Vector3.new(-0.8, 2.7, -0.4)).Magnitude < 1e-6, "not where it was taken hold of")
	end
end)

check("nose strip: held at an end that end comes off, held in the middle the drag says which", function()
	for _, c in { { -0.5, 1, -1 }, { 0.5, -1, 1 }, { 0.05, 1, -1 }, { -0.05, -1, 1 }, { 0.05, -1, 1 } } do -- where, which way, the end
		local s = salon()
		s.modules.Hands = { hitstop = noop }
		local tools = s.load("Tools")
		tools.init({ send = noop, sendOnly = noop, event = noop, toast = noop })
		local ends = {}
		local view = { state = { strip = { side = 0, p = 0 } }, iHead = 1, _world = identity, brace = noop, apply = function(_, op) table.insert(ends, op.side) end }
		for i = 0, 12 do
			tools.tugStrip(view, 1, rayAt(c[1] + c[2] * i * 0.03, 2.8), i == 0, 1 / 60)
		end
		assert(#ends > 3, "it does not follow the hand")
		for _, side in ends do
			assert(side == c[3], `held at {c[1]}, dragged {c[2]}: the end at {side} comes off`)
		end
	end
end)

check("D2: returning customers remember a slap without wearing a helmet", function()
	local s = salon()
	local reactions = s.load("Reactions")
	local view = { state = {}, order = { grudge = { owner = 1 } }, headPosition = function() return Vector3.zero end }
	reactions.init({ view })
	reactions.frame(1 / 60, { chair = 1 })
	assert(view.reaction.trust == 0 and #s.parts == 0)
end)

check("D2: the squirm hint waits for a lesson to end, then comes once", function()
	local s = salon()
	local said, teaching = 0, true
	s.modules.HUD = { toast = function() said += 1 end, teaching = function() return teaching end }
	s.modules.Input = { names = function() return { hold = "HEAD" } end }
	s.modules.Tools = { popText = noop }
	local reactions = s.load("Reactions")
	local view = { state = {}, order = { grudge = { owner = 1 } }, headPosition = function() return Vector3.zero end, vocal = noop }
	reactions.init({ view })
	reactions.frame(1 / 60, { chair = 1 })
	reactions.onServer(1, { k = "squirm", id = 1 })
	assert(said == 0, "it stands in the lesson's place")
	teaching = false
	for id = 2, 3 do reactions.onServer(1, { k = "squirm", id = id }) end
	assert(said == 1, "said " .. said .. " times")
end)

check("D3: popping keeps the fingers visible even at maximum close-up", function()
	local s = salon()
	local view = setmetatable({ state = { pimples = { {} } }, t = 12, squeeze = {}, squeezeT = {} }, s.load("CustomerView"))
	local hands = s.load("Hands")
	local part = { IsA = function() return true end }
	local hand = { model = { GetDescendants = function() return { part } end } }
	hands.fadeGhost(hand, 0.85, 1)
	view:setSqueeze(1, 0.8)
	for _ = 1, 24 do hands.fadeGhost(hand, 0.85, 1 / 60, view.t < view.poppingUntil) end
	assert(part.LocalTransparencyModifier <= 0.4)
	view.t += 1
	hands.fadeGhost(hand, 0.85, 1, view.t < view.poppingUntil)
	assert(part.LocalTransparencyModifier == 0.85, "the normal close-up fade returns")
end)

check("D5: the blue glow fades with the rubbing and is gone once the job is ticked", function()
	local s = salon()
	s.modules.Quality = { tier = "high" } -- the only one with the glow
	local shown = {}
	local st = { mask = 0, pimples = {}, blackheads = {}, pores = {}, poreAt = {}, cellAt = {}, cream = 0, face = {} }
	for i = 1, 40 do
		st.pores[i], st.poreAt[i], st.cellAt[i], st.face[i] = 4, i, i, i
	end
	st.blackheads[1], st.cellAt[41] = { v = 41, out = false }, 41
	local view = setmetatable({ state = st, t = 1, dotsOn = true, suckP = {}, squeeze = {}, lumps = { wantCells = { 50 } },
		skin = { setDots = function(_, cells, level) shown = {} for _, c in cells do shown[c] = level[c] end end } }, s.load("CustomerView"))
	view:_dots(1)
	assert(shown[1] == 1 and shown[41] == 1, "all of it to do")
	view.suckP[1] = 0.8
	st.pores[1] = 0
	view:_dots(1)
	assert(shown[1] > 0.5 and shown[1] < 1 and shown[41] < 1, "going, not gone")
	for _ = 1, 4 do view:_dots(1) end
	assert(shown[1] == nil and shown[2] == 1 and math.abs(shown[41] - 0.2) < 0.01, "gone, and the spot being worked on nearly")
	for i = 1, 34 do st.pores[i] = 0 end
	for _ = 1, 4 do view:_dots(1) end
	assert(next(shown) == nil and view.dotLevel == nil, "ticked: no blue left")
	view:wantCream(0.5)
	view:_dots(1)
	assert(math.abs(shown[50] - 0.6) < 0.01, "half rubbed in")
	st.cream = 0.8
	for _ = 1, 4 do view:_dots(1) end
	assert(next(shown) == nil, "moisturized: no blue left")
end)

check("D6: the cream on the fingers fades as it is rubbed in, and is gone just when the face has had enough", function()
	local s = salon()
	s.modules.ToolDefs.CREAM_CLEAR, s.modules.ToolDefs.DEFS.cream = 0.4, {}
	s.modules.Hands = { hitstop = noop }
	local tools = s.load("Tools")
	tools.popText = noop
	tools.init({ sendOnly = noop, send = noop, event = noop, toast = noop })
	local ball, state = { Name = "body", Transparency = 0.4 }, { cream = 0, mask = 0, pores = {}, face = table.create(40, 1) }
	local view = setmetatable({
		state = state, visit = 1, reaction = {}, pores = { top = 0 }, order = { services = {} }, headPosition = function() return Vector3.zero end,

		apply = function(self, op) return State.apply(self.state, op) end,
	}, { __index = function() return noop end })
	local hand = { held = { id = "cream", parts = {} }, heldModel = { GetChildren = function() return { { Name = "Pivot", Transparency = 1 }, ball } end } }
	local function frame(x, using)
		local p = Vector3.new(x, 0, 0)
		tools.use({ hand = hand, view = view, chair = 1, tip = p, hit = { pos = p, normal = Vector3.yAxis, tag = "face" }, using = using, dt = 1 / 60 })
		s.t += 1 / 60
	end
	frame(0, false)
	assert(ball.Transparency == 0.4, "see-through, and there to be found, before the first touch")
	local was, steps = 0.4, 0
	for i = 1, 400 do
		frame(i * 0.05, true)
		assert((ball.Transparency == 1) == (state.cream == 1), "gone exactly when all of it is rubbed in")
		assert(ball.Transparency >= was, "only ever fainter")
		steps += if ball.Transparency > was then 1 else 0
		was = ball.Transparency
	end
	assert(was == 1 and steps > 5, "faded away, not switched off")
	for _ = 1, 30 do frame(3, false) end
	assert(math.abs(ball.Transparency - 0.4) < 1e-6, "off the skin it is whole again")
end)

check("rubbing: one corner does as much as the whole face, no op says where, and makeup beside its shape costs a little but leaves no mark", function()
	local function rub(id, step, tag, frames, start) -- back and forth for a second and a half
		local s = salon()
		s.modules.ToolDefs.DEFS[id] = {}
		s.modules.Hands = { hitstop = noop, toolCFrame = identity }
		local tools, sent, toasts, faces, slips = s.load("Tools"), {}, {}, {}, {}
		tools.popText = noop
		tools.init({ sendOnly = function(_, op) table.insert(sent, op) end, send = function(_, op) table.insert(slips, op) end, event = noop, toast = function(text) table.insert(toasts, text) end })
		local state = { wash = 0, mask = 0, cream = 0, pores = {}, pimples = {}, blackheads = {}, face = table.create(40, 1),
			zones = { lips = { 1 }, blush = { 2, 3 }, blushL = { 2 }, blushR = { 3 }, shadow = { 4 } }, makeup = { lips = {}, blushL = {}, blushR = {}, shadow = {} } }
		for key, value in start or {} do
			state[key] = value
		end
		local view = setmetatable({
			state = state, visit = 1, reaction = {}, pores = { top = 0 }, order = { services = {} }, headPosition = function() return Vector3.zero end, mouthPosition = function() return Vector3.zero end,
			cf = CFrame.identity,
			faceCells = function(_, at) return if at.X < 0 then { 2 } elseif at.X > 20 then { 11, 12, 13, 14 } else { 1 } end,
			express = function(_, face) table.insert(faces, face) end,
			apply = function(self, op) return State.apply(self.state, op) end,
		}, { __index = function() return noop end })
		local hand = { held = { id = id, parts = {}, model = {} }, heldModel = { GetChildren = function() return {} end } }
		for i = 1, frames or 90 do
			local p = Vector3.new(step(i), 0, 0)
			tools.use({ hand = hand, view = view, chair = 1, tip = p, hit = { pos = p, normal = Vector3.yAxis, tag = tag or "face" }, using = true, pressed = i == 1, color = 1, dt = 1 / 60 })
			tools.flush()
			s.t += 1 / 60
		end
		for _, op in sent do
			for key in op do
				assert(key == "t" or key == "layer" or key == "kind" or key == "color" or key == "amt", `{id} tells the server {key}`)
			end
			assert(op.amt >= State.MIN_RUB, "too little for the server")
		end
		return state, sent, toasts, faces, slips
	end
	local function corner(i) return 1 + 0.05 * (i % 2) end
	local function across(i) return 1 + 0.05 * i end
	local a, b = rub("maskbrush", corner), rub("maskbrush", across)
	assert(a.mask > 0.02 and a.mask < 1 and b.mask > a.mask, `{a.mask}, {b.mask}`)
	local lips, sent = rub("lipstick", across)
	assert(#sent > 0 and lips.makeup.lips[1] == 1 and next(lips.makeup.blushL) == nil, "the lips, and only them")
	local slow, drops = rub("maskbrush", function(i) return 1 + 0.01 * math.min(i, 60) end) -- 0.6 studs a second: less than MIN_RUB in a batch
	local total = 0
	for _, op in drops do
		total += op.amt
	end
	assert(slow.mask > 0 and math.abs(total - slow.mask) <= State.MIN_RUB, `the server gets all of a slow stroke: {total} of {slow.mask}`)
	local function still() return 1 end
	local _, _, _, _, rinsed = rub("rinse", still, nil, 600, { wash = 1, rinsed = false })
	assert(#rinsed == 1 and rinsed[1].t == "rinse", "a stream held still rinses too")
	local state, _, toasts, faces, slips = rub("lipstick", function(i) return 30 + 0.05 * i end)
	assert(#slips == 1 and slips[1].t == "mistake" and State.MISTAKES[slips[1].kind] == State.MISTAKES.nick, "a stroke beside the lips costs as much as a nick")
	assert(#select(5, rub("lipstick", function() return 30 end)) == 0, "a dab beside them does not")
	assert(#select(5, rub("lipstick", function(i) return 30 + 0.05 * i end, nil, 60 * 40)) == 3, "and it cannot drain the score")
	for shape, coat in state.makeup do
		assert(next(coat) == nil, "a mark on " .. shape)
	end
	assert(#toasts == 1 and toasts[1] == "Outside the lines!" and faces[1] == "annoyed", "told once, and they mind")
end)

check("brow tools: a pull opens the whole ordered slit, off it nothing happens, and no op names a cell", function()
	local BrowCut = loaded["shared/BrowCut"]
	local slits = { { side = 1, at = 0.5, slant = 0 } }
	local function play(id, steps, brow, ordered) -- steps = { { col, row } }, one a frame
		local s = salon()
		local jaws = { bites = 0 }
		s.modules.ToolDefs.DEFS[id], s.modules.ToolDefs.state = {}, function() return jaws end
		s.modules.Hands = { hitstop = noop, toolCFrame = identity }
		local tools, sent, toasts = s.load("Tools"), {}, {}
		tools.popText = noop
		tools.init({ sendOnly = function(_, op) table.insert(sent, op) end, send = noop, event = noop, toast = function(text) table.insert(toasts, text) end })
		local state = { brow = brow or BrowCut.full(), hair = {}, minLen = 0 }
		local view = setmetatable({
			state = state, visit = 1, reaction = {}, pores = { top = 0 }, cf = CFrame.identity, soft = false, hairWetUntil = 0, headPosition = function() return Vector3.zero end,
			order = { services = if ordered == false then {} else { { kind = "brows", slits = slits } } },
			brows = { cellsAt = function(_, _, at) return { BrowCut.cell(1, at.X, at.Y) } end },
			apply = function(self, op) return State.apply(self.state, op) end,
		}, { __index = function() return noop end })
		local hand = { held = { id = id, parts = {}, model = {} }, heldModel = { GetChildren = function() return {} end } }
		for i, at in steps do
			local p = Vector3.new(at[1], at[2], 0)
			jaws.bites = i
			tools.use({ hand = hand, view = view, chair = 1, tip = p, hit = { pos = p, normal = Vector3.yAxis, tag = "brow" }, using = true, pressed = i == 1, dt = 1 / 60 })
			s.t += 1 / 60
		end
		tools.flush()
		for _, op in sent do
			for key in op do
				assert(key == "t" or key == "to" or key == "side" or key == "slit", `{id} tells the server {key}`)
			end
		end
		return state.brow, sent, toasts
	end
	local function pull(col, rows) -- upwards
		local out = {}
		for row = 1, rows do
			out[row] = { col, row }
		end
		return out
	end
	local cut, sent = play("trimmer", pull(18, 5))
	assert(#sent == 1 and sent[1].slit == 1 and BrowCut.score(cut, slits) > 0.97, "a pull a little off the middle cuts the slit as ordered")
	assert(#select(2, play("trimmer", pull(16, 2))) == 0, "touching it is not a pull")
	local whole, none, told = play("trimmer", pull(5, 5))
	assert(#none == 0 and BrowCut.encode(whole) == BrowCut.encode(BrowCut.full()) and #told == 1, "beside it nothing is cut, and they are told")
	local gap, snips = play("scissors", { { 3, 1 }, { 3, 2 }, { 30, 4 } }, nil, false)
	assert(#snips == 1 and #BrowCut.patches(gap) == 1 and gap[BrowCut.cell(1, 3, 1)] == 1, "scissors leave one gap, always the same")
	assert(#select(2, play("browpencil", { { 3, 1 } }, table.clone(gap))) == 0, "nothing to fill there")
	local filled, rubs = play("browpencil", { { 16, 2 }, { 17, 2 } }, table.clone(gap))
	assert(#rubs == 1 and not table.find(filled, 0), "the pencil fills all of it")
end)

check("D7: the cup finds the mouth from anywhere on the face, follows the head, and a miss only pauses the drink", function()
	local s = salon()
	s.modules.ToolDefs.DEFS.cup = { grip = CFrame.identity }
	s.modules.Hands = { hitstop = noop, toolCFrame = identity }
	local tools = s.load("Tools")
	local sent, events, toasts = {}, {}, 0
	tools.init({ sendOnly = noop, send = function(_, op) table.insert(sent, op.t) end, event = function(e) table.insert(events, e) end, toast = function() toasts += 1 end })
	local mouth, head = Vector3.new(0, 2.5, -1), CFrame.identity -- (they look along -Z)
	local view = setmetatable({
		visit = 1, iHead = 1, state = {}, reaction = {}, pores = { top = 0 }, order = { services = {} },
		mouthPosition = function() return head * mouth end, headPosition = function() return Vector3.new(0, 3, 0) end,
		_world = function() return head end, raycast = function() return { pos = Vector3.zero, vertex = 1, tag = "nose" } end,
	}, { __index = function() return noop end })
	local eye = Vector3.new(0, 3, -6)
	local function aim(x, y, sipping) return tools.sipHit(view, eye, Vector3.new(x, y, -1) - eye, sipping) end
	for _, at in { { 0, 2.5 }, { 0.8, 3 }, { -0.8, 3 }, { 0, 3.4 }, { 0, 1.6 } } do -- lips, cheeks, brow, under the chin
		local hit = assert(aim(at[1], at[2]), "missed the mouth from the face")
		assert(hit.pos == mouth and hit.tag == "mouth")
	end
	assert(not aim(0, 1) and aim(0, 1, true) and not aim(0, 0, true), "holds on longer than it catches, not for ever")
	assert(not tools.sipHit(view, Vector3.new(0, 3, 6), Vector3.new(0, 0, -1)), "not through the back of the head")
	head = CFrame.new(0.3, 0.2, 0)
	assert(aim(0, 2.5).pos == head * mouth, "the cup stays on a moving mouth")

	local hand = { held = { id = "cup", parts = {}, model = { GetPivot = identity } } }
	local function hold(secs, sipping, using)
		for _ = 1, secs * 60 do
			tools.use({ hand = hand, view = view, chair = 1, tip = mouth, hit = if sipping then aim(0, 2.5) else nil, sipping = sipping, using = using, dt = 1 / 60 })
			s.t += 1 / 60
		end
	end
	hold(1, true, true)
	assert(#sent == 0, "not in one gulp")
	hold(6, false, true)
	hold(0.5, false, false)
	assert(#sent == 0 and toasts > 0 and toasts <= 2, "spilling is no mistake and no drink")
	hold(1.5, true, true)
	assert(#sent == 1 and sent[1] == "water", "the same cup is enough")
	assert(events[1] == "water" and events[2] == "cupdone" and #events == 2, "and it goes back by itself, once")
end)

check("D10: spinach in the teeth is shown and big enough for a phone, unlike any hair, and a bare hand pulls it from where it is drawn", function()
	local s = salon()
	s.modules.MeshBuilder = { build = noop } -- (no memory for the mesh: the block)
	s.task.spawn = function(f, ...) f(...) end
	local CustomerView = s.load("CustomerView")
	local tags, points = {}, {}
	for n = 1, 12 do -- six upper, six lower (build_head.py)
		tags[n], points[n] = string.format("tooth%02d", n), Vector3.new(((n - 1) % 6 - 2.5) * 0.128, if n <= 6 then 2.572 else 2.386, -0.89)
	end
	for food = 1, 12 do
		local view = setmetatable({
			state = { food = food, pimples = {}, blackheads = {}, face = {}, teeth = { [food] = 1 } }, order = { look = {}, services = {} }, model = {}, t = 1, visit = 1,
			decoded = { positions = points, normals = {}, tags = tags }, boneIndex = {}, iHead = 1, iJaw = 1, _world = identity, express = noop, mouthPosition = function() return Vector3.new(0, 2.48, -0.98) end,
			moveParts = {}, moveCFs = {}, squeeze = {}, squeezeT = {}, popAnim = {}, gemBits = {}, pores = { top = 0 }, reaction = {},
			setHairGuide = noop, setHairPick = noop, setMakeupGuide = noop, setBrowGuide = noop, setDotGuide = noop,
		}, CustomerView)
		view:_initGeometry()
		view:_initBits()
		view:_bits(0.016)
		local leaf, at = view.spinach, view:foodPosition()
		assert(leaf.Transparency == 0 and leaf.Size.X > 0.35 and leaf.Size.Y > 0.35, "a leaf of a few points")
		assert((leaf.CFrame.Position - at).Magnitude < 0.12 and at.Z < -1, "the ring is not on the leaf, or that is behind the lips")
		for _, hair in loaded["shared/Orders"].HAIR do
			assert(math.abs(leaf.Color.R - hair.R) + math.abs(leaf.Color.G - hair.G) + math.abs(leaf.Color.B - hair.B) > 0.6, "a leaf the colour of a beard")
		end
		assert(view:foodAt(at) and not view:foodAt(Vector3.new(0, 4, 0)), "a hand on the leaf takes hold of the head")

		s.modules.Hands = { hitstop = noop }
		local tools, sent = s.load("Tools"), {}
		tools.popText = noop
		tools.init({ sendOnly = noop, event = noop, toast = noop, send = function(_, op) table.insert(sent, op.t) end })
		for i = 0, 8 do
			tools.use({ hand = {}, view = view, chair = 1, tip = at - Vector3.zAxis * 0.08 * i, using = true, dt = 1 / 30 })
			s.t += 1 / 30
		end
		assert(sent[1] == "pick" and #sent == 1, "pulled where it is drawn, it does not come out")
		view.state.food = nil
		view:_bits(0.016)
		assert(leaf.Transparency == 1 and not view:foodPosition() and not view:foodAt(at), "a leaf that is out")
	end
end)

check("D4: the popped spot gets two perpendicular white strips after the burst", function()
	local s = salon()
	local view = setmetatable({
		state = { pimples = { { v = 1, popped = 1 } }, blackheads = {} },
		order = { look = { skin = Color3.new(1, 1, 1) } }, model = {}, t = 0.4,
		decoded = { positions = { Vector3.zero }, normals = { Vector3.zAxis } }, dom = { 1 }, _world = identity,
		moveParts = {}, moveCFs = {}, squeeze = {}, squeezeT = {}, popAnim = { 0 },
	}, s.load("CustomerView"))
	view:_initBits()
	view:_bits(0.016)
	assert(#view.gauze == 2 and view.gauze[1][1].Transparency == 1)
	view.t = 0.7
	view:_bits(0.016)
	local a, b = view.gauze[1][1], view.gauze[2][1]
	for _, strip in { a, b } do
		assert(strip.Color == Color3.new(1, 1, 1) and strip.Transparency == 0 and strip.Size.X > 3 * strip.Size.Z)
	end
	assert(math.abs(a.CFrame.RightVector:Dot(b.CFrame.RightVector)) < 0.001)
	local gap = (a.CFrame.Position - b.CFrame.Position).Magnitude
	assert(gap > a.Size.Y and gap < 0.025, "the strips cross without z-fighting")
end)

check("E1: real Sfx players feed the output on rewind and on one final flash within 0.4s", function()
	local duration = Config.TIME_STONE.show
	assert(duration <= 0.4)
	for _, calm in { false, true } do
		local s = salon()
		local sfx = s.load("Sfx")
		local w = fxWorld({ calm = calm, sfx = sfx })
		sfx.voices = false
		w.FxRewind.play(duration)
		assert(#s.played == 2 and s.played[1].Asset ~= s.played[2].Asset)
		local flash, first
		for _, o in w.all do if o.Name == "Flash" then flash = o end end
		for i = 1, 40 do
			w.step(0.01)
			if flash.BackgroundTransparency < 1 and not flash.Parent.gone then
				first = first or i
				assert(#s.played == 3, "the chime and flash coincide")
			end
		end
		assert(first and first >= 28 and first <= 32 and flash.Parent.gone and not w.steps.FxRewind)
		assert(s.played[1].PlaybackSpeed < 1 and s.played[3].PlaybackSpeed > 1)
		for _, p in s.played do assert(p.AutoLoad and p.Volume > 0 and not p.Looping) end
	end
end)

check("E1: a late hair redraw cannot undo fresh work after the flash", function()
	local s = salon()
	s.modules.FxRewind = fxWorld({}).FxRewind
	local rewind = s.load("RewindView")
	local orders = loaded["shared/Orders"]
	local state = State.new(orders.stubHead(), orders.generate(Random.new(1), { starter = true }, true), 1)
	local cell = assert(table.find(state.hair, 1))
	local snap = State.snapshot(state)
	state.hair[cell] = 0.2
	local drawn = {}
	local view = {
		state = state, express = noop, _layStrip = noop, _dropSheet = noop, gemBits = {}, brows = { _refresh = noop },
		lumps = { sync = noop }, shed = { sync = noop },
		hair = { state = state, refresh = function(self) table.insert(drawn, self.state.hair[cell]) end },
	}
	local waits = 0
	function s.task.wait(dt)
		waits += 1
		s.t += dt
		assert(state.hair[cell] == 1, "the real state was left halfway through the effect")
		if waits == 2 then
			s.t += 0.5 -- miss the end entirely
			state.hair[cell] = 0.4
		end
	end
	rewind.play(view, snap, Config.TIME_STONE.show)
	assert(drawn[1] > 0.2 and drawn[1] < 1 and drawn[#drawn] == 0.4 and state.hair[cell] == 0.4)
end)

check("D9: the Water Cup pours and slops at the mouth, makes them splutter on the cheek, and stops with the water", function()
	for _, missed in { false, true } do
		local s = salon()
		local seen, sounds, sent = {}, {}, {}
		s.modules.Fx.burst = function(kind) seen[kind] = (seen[kind] or 0) + 1 end
		s.modules.Sfx.play = function(name) sounds[name] = (sounds[name] or 0) + 1 end
		s.modules.ToolDefs.DEFS.cup = { grip = CFrame.identity }
		s.modules.Hands = { hitstop = noop, toolCFrame = identity }
		local tools = s.load("Tools")
		tools.popText = noop
		tools.init({ sendOnly = noop, send = function(_, op) sent[op.t] = true end, event = noop, toast = noop })
		local mouth, sloshed = Vector3.zero, 0
		local view = setmetatable({
			state = {}, visit = 1, cf = CFrame.identity, reaction = {}, order = { services = {} },
			mouthPosition = function() return mouth end, headPosition = function() return mouth end, slosh = function() sloshed += 1 end,
		}, { __index = function() return noop end })
		local entry = { id = "cup", parts = {}, model = { GetPivot = identity } }
		tools.onGrab(entry)
		local tip = Vector3.new(if missed then 3 else 0.2, 0, 0)
		local function frame()
			tools.use({ hand = { held = entry }, view = view, chair = 1, tip = tip, hit = { pos = tip, normal = Vector3.yAxis, tag = if missed then "face" else "lip" }, sipping = not missed, using = true, dt = 1 / 60 })
			s.t += 1 / 60
		end
		for _ = 1, 1200 do frame() end
		assert(sloshed > 0 and (seen.spray ~= nil) == missed and (sounds.spill_splash ~= nil) == missed, "a splutter only when it misses")
		assert((seen.pour ~= nil and sounds.gulp ~= nil) == not missed and (sent.water == true) == not missed, "it goes in at the mouth only")
		local was = sloshed
		table.clear(seen)
		for _ = 1, 120 do frame() end
		assert(missed or next(seen) == nil and sloshed == was, "an empty cup has nothing left to pour")
	end
end)

check("D8: what the drink gauge shows goes up with every swallow, stands still on a miss and is full when they are", function()
	local s = salon()
	s.modules.ToolDefs.DEFS.cup = { grip = CFrame.identity }
	s.modules.Hands = { hitstop = noop, toolCFrame = identity }
	local tools = s.load("Tools")
	tools.init({ sendOnly = noop, send = noop, event = noop, toast = noop })
	local view = setmetatable({ visit = 1, state = {}, reaction = {}, order = { services = {} }, cf = CFrame.identity,
		mouthPosition = function() return Vector3.zero end, headPosition = function() return Vector3.zero end }, { __index = function(_, k) return if k == "drink" then nil else noop end })
	local entry = { id = "cup", parts = {}, model = { GetPivot = identity } }
	tools.onGrab(entry)
	local function hold(secs, sipping)
		for _ = 1, secs * 60 do
			s.t += 1 / 60
			local was = view.drink and view.drink.drunk or 0
			tools.use({ hand = { held = entry }, view = view, chair = 1, tip = Vector3.zero, sipping = sipping, using = true, dt = 1 / 60 })
			assert(if sipping then view.drink.drunk >= was else view.drink.drunk == was)
		end
		return view.drink
	end
	local d = hold(1, true)
	local half = d.drunk
	assert(half > 0.2 and half < 0.9 and d.sipAt == s.t and not d.missAt, "drinking")
	d = hold(1, false)
	assert(d.drunk == half and d.missAt == s.t and not d.sipAt and not d.said, "missing")
	d = hold(4, true)
	assert(d.said and d.drunk >= 0.98, "full")
	tools.onGrab(entry)
	assert(d.drunk == 0 and not d.said and not d.sipAt, "a new cup starts empty")
end)
