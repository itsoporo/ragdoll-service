-- Fx: every burst of particles on this client. Fx.burst(kind, position, n?, dir?, color?) and nothing to clean up.
-- A kind is a list of layers (KINDS), a layer one texture (Shared.FxArt) and how it flies. An uploaded texture goes on a ParticleEmitter.
-- Until there is one, the packed copy (FxData) is drawn on a few pooled billboards instead: an emitter takes an EditableImage without a
-- word and then draws nothing (devforum 5031488, 2026-12). If neither can be had, the engine's own sparkle stands in.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local FxArt = require(Shared:WaitForChild("FxArt"))
local FxData = require(script.Parent:WaitForChild("FxData"))
local MeshBuilder = require(script.Parent:WaitForChild("MeshBuilder"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local C = Color3.fromRGB
local STAND_IN = "rbxasset://textures/particles/sparkles_main.dds"
local Fx = {}

-- n = how many when the caller does not say. A layer: art; share of n, or `fix` = always that many; life (s), speed (studs/s), spread
-- (degrees off `dir`, which is up unless given); size (studs) and fade (transparency) as {time 0-1, value, ...}; pull (studs/s2, down),
-- drag; tilt = degrees either way it may start at, spin (degrees/s); along = lies the way it flies; glow = additive share; front =
-- studs towards the camera, so a head does not cut it in half; color = its tint, `color` of the caller goes before it.
local GROW_OUT = { 0, 0, 0.15, 1, 0.7, 0.85, 1, 0 }
local function sized(s: number, curve: { number }): { number }
	local out = table.clone(curve)
	for i = 2, #out, 2 do
		out[i] *= s
	end
	return out
end
local FADE_LATE, STEADY = { 0, 0, 0.7, 0, 1, 1 }, { 0, 0, 1, 0 }

local KINDS = {
	-- a slap: the smack itself, stars off the cheek
	slap = { n = 8,
		{ art = "flash", fix = 1, life = { 0.3, 0.3 }, size = { 0, 0.9, 1, 1.6 }, fade = FADE_LATE, tilt = 40, front = 0.5 },
		{ art = "star", share = 1, life = { 0.6, 1 }, speed = { 5, 9 }, spread = 180, size = sized(0.5, GROW_OUT), pull = 6, drag = 3, spin = { -260, 260 }, front = 0.6 },
	},
	-- ...and the head goes round
	dazed = { n = 4,
		{ art = "swirl", fix = 3, life = { 1.1, 1.7 }, speed = { 0.7, 1.3 }, spread = 70, size = sized(0.55, GROW_OUT), drag = 1.5, spin = { 200, 300 }, front = 0.4 },
		{ art = "star", share = 1, life = { 0.9, 1.5 }, speed = { 0.8, 1.6 }, spread = 80, size = sized(0.28, GROW_OUT), drag = 1.5, tilt = 25, spin = { 60, 120 }, front = 0.4 },
	},
	-- something went very well
	stars = { n = 14,
		{ art = "star", share = 0.6, life = { 0.7, 1.1 }, speed = { 4, 7 }, spread = 180, size = sized(0.42, GROW_OUT), pull = 3, drag = 4, spin = { -200, 200 }, front = 0.3 },
		{ art = "glint", share = 0.4, life = { 0.5, 0.9 }, speed = { 3, 7 }, spread = 180, size = sized(0.36, GROW_OUT), drag = 4, tilt = 20, glow = 0.4, front = 0.3 },
	},
	sparkle = { n = 8,
		{ art = "glint", share = 1, life = { 0.4, 0.8 }, speed = { 1.5, 4 }, spread = 180, size = sized(0.3, GROW_OUT), drag = 3, tilt = 25, spin = { -60, 60 }, glow = 0.4 },
	},
	tooth = { n = 3,
		{ art = "glint", share = 1, life = { 0.4, 0.7 }, speed = { 0.4, 1 }, spread = 40, size = sized(0.22, GROW_OUT), drag = 3, tilt = 20, glow = 0.4 },
	},
	-- a highlight on fresh skin, one at a time (its gold rim is what shows on a pale face)
	gloss = { n = 1,
		{ art = "glint", fix = 1, life = { 0.5, 0.65 }, size = sized(0.52, GROW_OUT), tilt = 10, spin = { 20, 50 }, glow = 0.4, front = 0.5 },
	},
	-- the finished customer
	shine = { n = 14,
		{ art = "ring", fix = 1, life = { 0.55, 0.55 }, size = { 0, 0.8, 1, 3.6 }, fade = { 0, 0.25, 0.6, 0.5, 1, 1 }, color = C(255, 232, 150) },
		{ art = "glint", share = 0.7, life = { 0.7, 1.4 }, speed = { 1.5, 4.5 }, spread = 180, size = sized(0.75, GROW_OUT), drag = 2, tilt = 12, glow = 0.4, front = 0.5 },
		{ art = "star", share = 0.3, life = { 0.9, 1.4 }, speed = { 3, 5 }, spread = 180, size = sized(0.34, GROW_OUT), pull = 2, drag = 2.5, spin = { -160, 160 }, front = 0.4 },
	},
	-- new things for the salon: seen from a few studs away
	upgrade = { n = 24,
		{ art = "ring", fix = 1, life = { 0.6, 0.6 }, size = { 0, 1, 1, 7 }, fade = { 0, 0.1, 0.6, 0.4, 1, 1 }, color = C(255, 226, 120) },
		{ art = "puff", fix = 4, life = { 0.5, 0.8 }, speed = { 2, 4 }, spread = 180, size = { 0, 0.8, 1, 2 }, fade = { 0, 0.2, 0.5, 0.35, 1, 1 }, drag = 3 },
		{ art = "glint", share = 0.6, life = { 0.7, 1.5 }, speed = { 3, 9 }, spread = 180, size = sized(1, GROW_OUT), drag = 2.5, tilt = 12, glow = 0.4 },
		{ art = "star", share = 0.4, life = { 0.8, 1.3 }, speed = { 5, 10 }, spread = 180, size = sized(0.6, GROW_OUT), pull = 6, drag = 2.5, spin = { -200, 200 } },
	},
	money = { n = 14,
		{ art = "cash", share = 0.45, life = { 1.1, 1.7 }, speed = { 5, 8 }, spread = 32, size = { 0, 0.1, 0.12, 0.6, 0.85, 0.55, 1, 0 }, pull = 9, drag = 1.2, tilt = 30, spin = { -70, 70 }, front = 0.3 },
		{ art = "coin", share = 0.55, life = { 0.9, 1.3 }, speed = { 6, 10 }, spread = 28, size = { 0, 0.08, 0.1, 0.32, 0.85, 0.3, 1, 0 }, pull = 17, drag = 0.6, tilt = 15, front = 0.3 },
	},
	-- a jet; the drops lie along it
	water = { n = 12,
		{ art = "drop", share = 1, life = { 0.3, 0.6 }, speed = { 5, 8 }, spread = 12, size = { 0, 0.1, 0.4, 0.19, 1, 0.1 }, fade = FADE_LATE, pull = 12, along = true },
	},
	spray = { n = 24, -- (a sneeze)
		{ art = "drop", share = 1, life = { 0.45, 0.85 }, speed = { 3, 8 }, spread = 38, size = { 0, 0.09, 0.3, 0.16, 1, 0.04 }, pull = 20, drag = 1.5, along = true },
	},
	-- the Water Cup: what runs off its rim, what the mouth sends back, and what trickles down the chin and the clothes
	pour = { n = 3,
		{ art = "drop", share = 1, life = { 0.12, 0.22 }, speed = { 2.5, 4 }, spread = 7, size = { 0, 0.13, 0.5, 0.2, 1, 0.12 }, pull = 9, along = true, front = 0.15 },
	},
	gush = { n = 10,
		{ art = "drop", share = 1, life = { 0.35, 0.6 }, speed = { 1.5, 4 }, spread = 75, size = { 0, 0.07, 0.3, 0.17, 1, 0.05 }, fade = FADE_LATE, pull = 14, drag = 1, along = true, front = 0.2 },
	},
	trickle = { n = 4,
		{ art = "drop", share = 1, life = { 0.8, 1.3 }, speed = { 0.4, 1 }, spread = 40, size = { 0, 0.07, 0.2, 0.14, 1, 0.08 }, fade = { 0, 0.1, 0.6, 0.25, 1, 1 }, pull = 6, drag = 3, along = true, front = 0.4 },
	},
	foam = { n = 8,
		{ art = "foam", share = 0.6, life = { 0.4, 0.8 }, speed = { 0.4, 1.3 }, spread = 180, size = { 0, 0.05, 0.3, 0.2, 1, 0.24 }, fade = FADE_LATE, tilt = 180, spin = { -40, 40 } },
		{ art = "bubble", share = 0.5, life = { 0.7, 1.4 }, speed = { 0.5, 1.4 }, spread = 70, size = { 0, 0.05, 0.3, 0.17, 1, 0.22 }, pull = -0.8, drag = 1, tilt = 12 },
	},
	steam = { n = 8,
		{ art = "puff", share = 1, life = { 0.7, 1.3 }, speed = { 0.4, 1.1 }, spread = 25, size = { 0, 0.12, 1, 0.6 }, fade = { 0, 0.5, 0.5, 0.55, 1, 1 }, pull = -1.5, drag = 1.5, tilt = 180, spin = { -40, 40 } },
	},
	wind = { n = 12,
		{ art = "streak", share = 1, life = { 0.2, 0.35 }, speed = { 9, 14 }, spread = 9, size = { 0, 0.2, 0.4, 0.55, 1, 0.3 }, fade = { 0, 0.4, 0.6, 0.4, 1, 1 }, drag = 2, along = true },
	},
	-- what the scissors and clippers take off
	hair = { n = 3,
		{ art = "hair", share = 1, life = { 0.6, 1.1 }, speed = { 1, 3.2 }, spread = 60, size = { 0, 0.16, 0.8, 0.15, 1, 0 }, pull = 17, drag = 0.8, tilt = 180, spin = { -420, 420 } },
	},
	pop = { n = 12,
		{ art = "ring", fix = 1, life = { 0.28, 0.28 }, size = { 0, 0.15, 1, 0.95 }, fade = { 0, 0, 0.7, 0.2, 1, 1 }, color = C(255, 250, 225) },
		{ art = "goo", share = 1, life = { 0.45, 0.85 }, speed = { 3, 7 }, spread = 40, size = { 0, 0.18, 0.7, 0.14, 1, 0 }, pull = 24, drag = 2, tilt = 180, spin = { -240, 240 }, color = C(255, 246, 196) },
	},
	goo = { n = 4,
		{ art = "goo", share = 1, life = { 0.5, 0.9 }, speed = { 1.5, 4 }, spread = 50, size = { 0, 0.13, 0.7, 0.11, 1, 0 }, pull = 18, drag = 1, tilt = 180, spin = { -200, 200 } },
	},
}
Fx.KINDS = KINDS -- (selftest, tools/art/vfx_film.py)

----------------------------------------------------------------------------------------------------
-- Textures

local ready = {} -- sheet -> its uri, {Content} drawn here (one per picture), or false = neither could be had; nil = not known yet

local function drawn(name: string): { Content }
	local d, grid = FxData[name], FxArt.SHEETS[name].grid
	local raw = EncodingService:DecompressBuffer(EncodingService:Base64Decode(buffer.fromstring(d.data)), Enum.CompressionAlgorithm.Zstd)
	local px, first = d.size // grid, d.colours * 4
	local list = {}
	for k = 0, grid * grid - 1 do
		local out, corner = buffer.create(px * px * 4), first + k // grid * px * d.size + k % grid * px
		for y = 0, px - 1 do
			for x = 0, px - 1 do
				buffer.writeu32(out, (y * px + x) * 4, buffer.readu32(raw, buffer.readu8(raw, corner + y * d.size + x) * 4))
			end
		end
		local img = assert(AssetService:CreateEditableImage({ Size = Vector2.new(px, px) }), "no image memory")
		img:WritePixelsBuffer(Vector2.zero, img.Size, out)
		local content = Content.fromObject(img)
		local frozen = MeshBuilder.freeze(content) -- gives the editable budget back to the customers
		if frozen then
			img:Destroy()
		end
		list[k + 1] = frozen or content
		Quality.yieldSlice()
	end
	return list
end

local function load(name: string)
	local uri = FxArt.uri(name)
	if uri then
		ready[name] = uri -- in use while it comes
		local probe, came = Instance.new("ImageLabel"), false
		probe.Image = uri
		pcall(ContentProvider.PreloadAsync, ContentProvider, { probe }, function(_, status)
			came = status == Enum.AssetFetchStatus.Success
		end)
		probe:Destroy()
		if came then
			return
		end
		warn("[Fx] no image", uri, "for", name, "- drawing the packed one")
	end
	local ok, list = pcall(drawn, name)
	if not ok then
		warn("[Fx]", name, list)
	end
	ready[name] = if ok then list else false
end

-- The picture of a one-picture sheet for an ImageLabel, or nil. Yields the first time.
function Fx.picture(name: string): Content?
	if ready[name] == nil then
		load(name)
	end
	local r = ready[name]
	return if type(r) == "table" then r[1] elseif r then Content.fromUri(r) else nil
end

----------------------------------------------------------------------------------------------------
-- Uploaded textures: one emitter per layer, moved to where it is needed

local function sequence(list: { number }): NumberSequence
	local keys = {}
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1]))
	end
	return NumberSequence.new(keys)
end

local emitters = {} -- layer -> {att, e}
local function emitter(layer)
	local em = emitters[layer]
	if em then
		return em
	end
	local att, e = Instance.new("Attachment"), Instance.new("ParticleEmitter")
	e.Enabled = false
	e.EmissionDirection = Enum.NormalId.Front
	e.Lifetime = NumberRange.new(layer.life[1], layer.life[2])
	e.Speed = if layer.speed then NumberRange.new(layer.speed[1], layer.speed[2]) else NumberRange.new(0)
	e.SpreadAngle = Vector2.one * (layer.spread or 0)
	e.Size, e.Transparency = sequence(layer.size), sequence(layer.fade or STEADY)
	e.Acceleration, e.Drag = Vector3.new(0, -(layer.pull or 0), 0), layer.drag or 0
	if layer.along then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
	else
		e.Rotation = NumberRange.new(-(layer.tilt or 180), layer.tilt or 180)
	end
	e.RotSpeed = if layer.spin then NumberRange.new(layer.spin[1], layer.spin[2]) else NumberRange.new(0)
	e.LightEmission, e.LightInfluence, e.ZOffset = layer.glow or 0, 0, layer.front or 0
	if not (ready[layer.art] and FxArt.dress(e, layer.art)) then
		e.Texture, e.LightEmission = STAND_IN, 0.6
	end
	e.Parent = att
	att.Parent = workspace.Terrain
	em = { att = att, e = e }
	emitters[layer] = em
	return em
end

----------------------------------------------------------------------------------------------------
-- Drawn textures: billboards that fly the same way

local live, spare = {}, {}
local stepping: RBXScriptConnection? = nil

local function at(list: { number }, t: number): number
	for i = 3, #list, 2 do
		if t <= list[i] then
			local t0, v0 = list[i - 2], list[i - 1]
			return v0 + (list[i + 1] - v0) * (t - t0) / (list[i] - t0)
		end
	end
	return list[#list]
end

local function pose(p, cam: CFrame)
	local layer, list = p.layer, p.pictures
	local size = at(layer.size, p.t) * p.big
	p.att.WorldPosition = p.pos
	p.gui.Size = UDim2.fromScale(size, size)
	p.label.ImageTransparency = at(layer.fade or STEADY, p.t)
	if layer.along then
		local v = cam:VectorToObjectSpace(p.vel)
		p.label.Rotation = -math.deg(math.atan2(v.Y, v.X))
	else
		p.label.Rotation = p.turn
	end
	local k = p.first
	if p.play == "once" then
		k = math.min(#list, 1 + math.floor(p.t * #list))
	elseif type(p.play) == "number" then
		k = (p.first + math.floor(p.t * p.life * p.play)) % #list + 1
	end
	if k ~= p.shown then
		p.shown = k
		p.label.ImageContent = list[k]
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera.CFrame
	for i = #live, 1, -1 do
		local p = live[i]
		p.t += dt / p.life
		if p.t >= 1 then
			p.gui.Enabled = false
			table.insert(spare, p)
			live[i] = live[#live]
			live[#live] = nil
		else
			p.vel = (p.vel - Vector3.yAxis * ((p.layer.pull or 0) * dt)) * math.exp(-(p.layer.drag or 0) * dt)
			p.pos += p.vel * dt
			p.turn += p.spin * dt
			pose(p, cam)
		end
	end
	if #live == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function between(range: { number }?): number
	return if range then range[1] + (range[2] - range[1]) * math.random() else 0
end

local function sprite(layer, pictures, frame: CFrame, tint: Color3)
	if #live >= Quality.get("fx").sprites then
		return
	end
	local p = table.remove(spare)
	if not p then
		local att, gui, label = Instance.new("Attachment"), Instance.new("BillboardGui"), Instance.new("ImageLabel")
		gui.LightInfluence = 0
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.Parent = gui
		gui.Adornee, gui.Parent = att, att
		att.Parent = workspace.Terrain
		p = { att = att, gui = gui, label = label }
	end
	local s = math.rad(layer.spread or 0)
	local aim = frame * CFrame.Angles((math.random() * 2 - 1) * s, (math.random() * 2 - 1) * s, 0)
	p.layer, p.pictures, p.play, p.shown = layer, pictures, FxArt.SHEETS[layer.art].play, nil
	p.t, p.life, p.big = 0, between(layer.life), if layer.fix == 1 then 1 else 0.8 + 0.4 * math.random()
	p.pos, p.vel = frame.Position, aim.LookVector * between(layer.speed)
	p.turn, p.spin = (math.random() * 2 - 1) * (layer.tilt or 180), between(layer.spin)
	p.first = math.random(#pictures)
	p.label.ImageColor3 = tint
	p.gui.StudsOffset = Vector3.new(0, 0, layer.front or 0)
	pose(p, workspace.CurrentCamera.CFrame)
	p.gui.Enabled = true
	table.insert(live, p)
	stepping = stepping or RunService.RenderStepped:Connect(step)
end

----------------------------------------------------------------------------------------------------

local WHITE = Color3.new(1, 1, 1)

-- n = about how many (scaled by Quality), dir = where to (up), color = the tint of what is drawn white: hair, goo, rings, puffs.
function Fx.burst(kind: string, position: Vector3, n: number?, dir: Vector3?, color: Color3?)
	local layers = KINDS[kind]
	local way = if dir and dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
	local frame = CFrame.lookAt(position, position + way, if math.abs(way.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
	for _, layer in ipairs(layers) do -- (ipairs: past `n`)
		-- a share of a particle is a chance of one, so a trickle of one a frame thins out too
		local count = layer.fix or math.floor((n or layers.n) * layer.share * Quality.get("fx").count + math.random())
		local tint = if FxArt.SHEETS[layer.art].tint then color or layer.color or WHITE else WHITE
		local look = ready[layer.art]
		if type(look) == "table" then
			for _ = 1, count do
				sprite(layer, look, frame, tint)
			end
		elseif look ~= nil and count > 0 then -- (nil: joined a moment ago, still loading)
			local em = emitter(layer)
			em.att.WorldCFrame = frame
			em.e.Color = ColorSequence.new(tint)
			em.e:Emit(count)
		end
	end
end

task.spawn(function()
	for _, layers in KINDS do
		for _, layer in ipairs(layers) do
			if ready[layer.art] == nil then
				load(layer.art)
			end
		end
	end
end)

return Fx
