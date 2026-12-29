-- Runs client/Fx and client/FxRewind without Studio, for the self-test and for tools/art/vfx_film.py. Given the datatypes and the sources,
-- returns their world: instances are plain tables that remember what they were told. uploaded = pretend the images are on Roblox;
-- poor = no image memory; calm = ReducedMotion.
return function(T, sources, opts)
	local world = { all = {}, steps = {}, emitted = {}, sounds = 0, delayed = {} }
	local INST = {}
	INST.__index = function(o, k)
		return INST[k] or rawget(o, "p")[k]
	end
	INST.__newindex = function(o, k, v)
		o.p[k] = v
	end
	function INST.Destroy(o)
		o.p.Parent, o.p.gone = nil, true
	end
	function INST.WaitForChild(o)
		return o
	end
	function INST.Emit(o, n)
		table.insert(world.emitted, { e = o, n = n })
	end
	local function new(class)
		local o = setmetatable({ p = { ClassName = class } }, INST)
		table.insert(world.all, o)
		return o
	end
	local function pair(name)
		return { new = function(...) return { type = name, ... } end }
	end
	local Enum = setmetatable({}, { __index = function(_, kind)
		return setmetatable({}, { __index = function(_, item)
			return if kind == "RenderPriority" then { Value = 200 } else kind .. "." .. item
		end })
	end })

	local function run(source, name, extra)
		return setfenv(assert(loadstring(source, name)), setmetatable(extra, { __index = world.env or getfenv(1) }))()
	end
	local FxArt = run(sources.FxArt, "=shared/FxArt", { Enum = Enum, NumberRange = pair("NumberRange") })
	if opts.uploaded then
		for _, s in FxArt.SHEETS do
			s.id = 1234
		end
	end
	local FxData = assert(loadstring(sources.FxData))()
	local bySize, making, made = {}, nil, 0
	for name, d in FxData do
		bySize[d.data] = name
	end
	local camera = new("Camera")
	camera.CFrame, camera.FieldOfView = T.CFrame.new(0, 0, 5), 70
	local modules = {
		FxArt = FxArt, FxData = FxData, Sfx = opts.sfx or {
			play = function() world.sounds += 1 end,
			cue = function() return function() world.sounds += 1; return true end end,
		},
		MeshBuilder = { freeze = function(c) return c end },
		Quality = { tier = opts.tier or "high", yieldSlice = function() end, get = function() return opts.fx or { count = 1, sprites = 48 } end },
	}
	local services = {
		AssetService = { CreateEditableImage = function(_, p)
			made += 1
			return if opts.poor then nil else { Size = p.Size, art = making, k = made, Destroy = function() end, WritePixelsBuffer = function(_, _, size, px)
				assert(buffer.len(px) == size.X * size.Y * 4)
			end }
		end },
		ContentProvider = { PreloadAsync = function(_, _, done) done("", if opts.lost then "AssetFetchStatus.Failure" else "AssetFetchStatus.Success") end },
		EncodingService = { Base64Decode = function(_, b) return b end, DecompressBuffer = function(_, b)
			making, made = bySize[buffer.tostring(b)], 0
			local d = FxData[making]
			return buffer.create(d.colours * 4 + d.size * d.size)
		end },
		RunService = {
			RenderStepped = { Connect = function(_, f)
				world.steps.sprites = f
				return { Disconnect = function() world.steps.sprites = nil end }
			end },
			BindToRenderStep = function(_, name, _, f) world.steps[name] = f end,
			UnbindFromRenderStep = function(_, name) world.steps[name] = nil end,
		},
		GuiService = { ReducedMotionEnabled = opts.calm == true }, Players = { LocalPlayer = new("Player") },
		ReplicatedStorage = { WaitForChild = function() return { WaitForChild = function(_, name) return modules[name] end } end },
	}
	world.env = setmetatable({
		game = { GetService = function(_, name) return assert(services[name], name) end },
		script = { Parent = { WaitForChild = function(_, name) return assert(modules[name], name) end } },
		require = function(m) return m end, Instance = { new = new }, Enum = Enum, workspace = { CurrentCamera = camera, Terrain = new("Terrain") },
		Vector3 = T.Vector3, Vector2 = T.Vector2, CFrame = T.CFrame, Color3 = T.Color3, UDim2 = { fromScale = function(x, y) return { x, y } end },
		NumberRange = pair("NumberRange"), NumberSequence = pair("NumberSequence"), NumberSequenceKeypoint = pair("Keypoint"), ColorSequence = pair("ColorSequence"),
		Content = { fromObject = function(o) return o end, fromUri = function(u) return { uri = u } end },
		task = { spawn = function(f, ...) f(...) end, delay = function(_, f, ...) table.insert(world.delayed, { f, ... }) end }, warn = function() end,
	}, { __index = getfenv() })
	modules.Fx = run(sources.Fx, "=client/Fx", {})
	world.Fx, world.FxArt, world.FxData, world.camera = modules.Fx, FxArt, FxData, camera
	world.FxRewind = run(sources.FxRewind, "=client/FxRewind", {})
	function world.step(dt)
		for _, f in table.clone(world.steps) do
			f(dt)
		end
	end
	-- the billboards in the air
	function world.sprites()
		local out = {}
		for _, o in world.all do
			if o.ClassName == "BillboardGui" and o.Enabled then
				table.insert(out, o)
			end
		end
		return out
	end
	return world
end
