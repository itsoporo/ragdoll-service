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
		Grip = { init = noop }, Input = {}, HUD = { toast = noop }, CameraRig = { shake = noop },
		ToolDefs = { DEFS = { clippers = {}, handtrimmer = {}, scissors = {} }, state = function() return { bites = 1 } end },
	}
	local services = {
		ReplicatedStorage = { WaitForChild = function() return shared end }, Players = { LocalPlayer = { UserId = 1 } },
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
		task = { defer = noop, delay = noop, wait = function(dt) s.t += dt end },
	}, { __index = getfenv() })
	function s.load(name)
		modules[name] = setfenv(assert(loadstring(src[name], "=client/" .. name)), env)()
		return modules[name]
	end
	s.modules, s.task = modules, env.task
	return s
end

check("D1: a sneeze under a running blade leaves at most one guard-sized spot through recoil", function()
	for _, id in { "clippers", "handtrimmer", "scissors" } do
		local s = salon()
		local tools = s.load("Tools")
		tools.popText = noop
		local reactions = s.load("Reactions")
		local hand = { held = { id = id, parts = {} }, wasTouching = true }
		local view = {
			order = {}, visit = 1, cf = CFrame.identity, state = { hair = table.create(48, 1), minLen = 0 },
			headPosition = function() return Vector3.zero end, boneIndex = {}, decoded = { points = { noseTip = Vector3.zero } },
			_world = identity, _impulse = noop, _burst = noop, express = noop, vocal = noop,
			setHairGuide = noop, setMakeupGuide = noop, setBrowGuide = noop, hairTargetAt = noop,
			hairSnip = function() error("scissors or trimmer swept the moving head") end,
			hairCells = function(_, at, radius)
				assert(radius <= 0.15)
				return { at.X }
			end,
			apply = function(self, op) return State.apply(self.state, op) end,
		}
		local sent = {}
		tools.init({ sendOnly = function(_, op) table.insert(sent, op) end })
		reactions.init({ view })
		reactions.onServer(1, { k = "sneeze", id = 1, lead = 1 })
		view.reaction.lastActive = hand
		for i = 1, 48 do
			if i == 31 then reactions.onServer(1, { k = "achoo" }) end
			local p = Vector3.new(i, 0, 0)
			tools.use({ hand = hand, view = view, chair = 1, tip = p, hit = { pos = p, tag = "scalp" }, using = true, guard = 2, dt = 1 / 30 })
			s.t += 1 / 30
		end
		tools.flush()
		local guarded = id ~= "scissors"
		assert(#sent == (if guarded then 1 else 0))
		if guarded then assert(#sent[1].cells == 1 and sent[1].cells[1] == 1 and sent[1].len == Config.GUARDS[2]) end
		for i, len in view.state.hair do
			assert(len == (if i == 1 and guarded then Config.GUARDS[2] else 1))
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
		state = state, express = noop, _layStrip = noop, gemBits = {}, brows = { _refresh = noop },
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
