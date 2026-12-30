-- What placed decor does on its own, on this screen only: moving pictures, running water, bubbles, leaves, and a short answer
-- to a tap. client/DecorView owns the pieces and plays their one moving part; it calls add, remove, update and poke here.
-- Numbers below are in the piece's own space: front = -Z, the viewer's right = -X.
local GuiService = game:GetService("GuiService")
local Quality = require(script.Parent:WaitForChild("Quality"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local F = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Furnishings"))

local Life = {}
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "DecorLife", workspace -- not in the pieces' models: their Highlight would light the water up
local rows = {} -- [row of DecorView] = its life

-- Particles in the air and pictures redrawn at once, nearest pieces first.
local CAPS = { low = { air = 24, screens = 3 }, mid = { air = 60, screens = 5 }, high = { air = 120, screens = 12 } }
local SMOKE, BUBBLE, LEAF = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/forcefield_vortex_main.dds", "rbxasset://textures/particles/SquareParticle.png"

local function rgb(hex)
	return Color3.fromHex(hex)
end

----------------------------------------------------------------------------------------------------
-- Plants without a moving part of their own: what stands above the soil sways as one

-- [id] = height of the soil; side: what hangs past the pot on that side comes along
local SWAY = {
	prickle_pal = 0.43, soap_aloe = 0.45, tall_grass = 1.01, sunny_shelf = 0.02, desert_deputy = 0.51, bubble_cut = 1.12, waiting_palm = 1.18,
	honeymoon_isle = 1.36, swiss_cheese = 1.13, snake_charmer = 1.52, paradise_flight = 1.18, rubber_sole = 1.13,
	coconut_shy = 1.4, parlour_palm = 1.19, fan_club = 1.24, banana_split = 1.31, fiddle_figgy = 1.76, olive_branch = 1.27, money_twist = 1.05,
	little_wave = 0.58, leaning_in = 1.3, cloud_nine = 1, blossom_hour = 2.8, -- (above its lantern)
	split_ends = -math.huge, blush_bloom = -math.huge, -- they hang: all of it, from the hook
}
local SIDE = { leaning_in = -0.05 }
local NO_LEAVES = { prickle_pal = true, desert_deputy = true, soap_aloe = true, room_divider = true }
local PINK = { blossom_hour = true, blush_bloom = true }

-- A motion for DecorView, like the ones in the meshes. `cut` instead of `piece`: it moves the triangles that Life.sways picks.
function Life.sway(id: string)
	local cut = SWAY[id]
	return cut and {
		kind = "swing", piece = "sway", axis = { 0, 0, 1 }, pivot = { 0, if cut == -math.huge then 0 else cut, 0 },
		speed = 0.9 + #id % 5 * 0.1, amplitude = 0.022, cut = cut, side = SIDE[id] or -math.huge,
	}
end

function Life.sways(motion, positions, tri): boolean
	local over, past = true, true
	for _, v in tri do
		local p = positions[v]
		over, past = over and p.Y > motion.cut, past and p.X < motion.side
	end
	return over or past
end

----------------------------------------------------------------------------------------------------
-- Pictures. Each draws itself on `root` and returns what moves it. Sizes and places are in picture heights, x from the left,
-- wide = the picture's width in them.

local function shape(root, wide, w, h, color, round: number?)
	local f = Instance.new("Frame")
	f.AnchorPoint, f.BorderSizePixel = Vector2.new(0.5, 0.5), 0
	f.Size, f.BackgroundColor3 = UDim2.fromScale(w / wide, h), rgb(color)
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	f.Parent = root
	return f, function(x, y)
		f.Position = UDim2.fromScale(x / wide, y)
	end
end

local CHANNELS = {}

-- a comb hops over shampoo bottles
function CHANNELS.runner(root, wide)
	root.BackgroundColor3 = rgb("8ED8F2")
	local _, sun = shape(root, wide, 0.2, 0.2, "FFE07A", 1)
	sun(wide * 0.8, 0.2)
	local hills, blocks, stripes = {}, {}, {}
	for i = 1, 4 do
		hills[i] = select(2, shape(root, wide, 0.9, 0.9, if i % 2 == 0 then "79C98A" else "5FB67A", 1))
	end
	shape(root, wide, wide, 0.24, "E9B872").Position = UDim2.fromScale(0.5, 0.9)
	for i = 1, 5 do
		stripes[i] = select(2, shape(root, wide, 0.16, 0.05, "C98F4E", 0.4))
	end
	for i = 1, 2 do
		local bottle, place = shape(root, wide, 0.12, 0.18, "D9527A", 0.2)
		local cap = shape(bottle, 1, 0.5, 0.3, "FFF4DC", 0.2)
		cap.Position = UDim2.fromScale(0.5, -0.1)
		blocks[i] = place
	end
	local comb, hop = shape(root, wide, 0.24, 0.12, "5B3F8C", 0.3)
	for i = 1, 4 do
		local tooth = shape(comb, 1, 0.12, 0.8, "5B3F8C")
		tooth.Position = UDim2.fromScale(i / 4 - 0.12, 1.1)
	end
	return function(t)
		for i, place in hills do
			place((i / 4 * (wide + 1) - t * 0.12) % (wide + 1) - 0.5, 0.95)
		end
		for i, place in stripes do
			place((i / 5 * (wide + 0.2) - t * 0.7) % (wide + 0.2) - 0.1, 0.9)
		end
		local lane, up = wide + 0.4, 0
		for i, place in blocks do
			local x = (i / 2 * lane - t * 0.7) % lane - 0.2
			place(x, 0.7)
			up = math.max(up, 1 - ((x - 0.45) / 0.3) ^ 2)
		end
		hop(0.45, 0.68 - 0.34 * up)
	end
end

-- a pair of clippers against a row of fuzz
function CHANNELS.space(root, wide)
	root.BackgroundColor3 = rgb("1B1740")
	local stars, fuzz = {}, {}
	for i = 1, 10 do
		stars[i] = select(2, shape(root, wide, if i % 2 == 0 then 0.03 else 0.02, if i % 2 == 0 then 0.03 else 0.02, "F4EBFF", 1))
	end
	for i = 1, 4 do
		local body, place = shape(root, wide, 0.16, 0.13, if i % 2 == 0 then "FF8FB1" else "7FE0C3", 0.5)
		for s = -1, 1, 2 do
			local eye = shape(body, 1, 0.2, 0.25, "1B1740", 1)
			eye.Position = UDim2.fromScale(0.5 + s * 0.2, 0.45)
		end
		fuzz[i] = place
	end
	local _, bolt = shape(root, wide, 0.025, 0.1, "FFE07A", 1)
	local hull, ship = shape(root, wide, 0.12, 0.2, "F2B441", 0.3)
	shape(hull, 1, 1.3, 0.25, "E7E3F5", 0.2).Position = UDim2.fromScale(0.5, 0)
	return function(t)
		for i, place in stars do
			place((i * 0.618 % 1) * wide, (i * 0.37 + t * (if i % 2 == 0 then 0.3 else 0.15)) % 1)
		end
		for i, place in fuzz do
			place(wide * (0.5 + (i - 2.5) * 0.18 + 0.12 * math.sin(t * 0.8)), 0.24 + 0.03 * math.sin(t * 3 + i))
		end
		local function x(at)
			return wide * (0.5 + 0.34 * math.sin(at * 0.9))
		end
		local flown = t % 0.9
		ship(x(t), 0.82)
		bolt(x(t - flown), 0.7 - flown * 0.75)
	end
end

function CHANNELS.news(root, wide)
	root.BackgroundColor3 = rgb("2C6FA8")
	local bars = {}
	for i = 1, 3 do
		bars[i] = select(2, shape(root, wide, 0.22, 1, "3B84BF"))
	end
	shape(root, wide, 0.62, 0.4, "8C3B5E", 0.3).Position = UDim2.fromScale(0.5, 0.78)
	local head, nod = shape(root, wide, 0.32, 0.38, "F0C39A", 0.5)
	shape(head, 1, 1.25, 0.5, "5A3423", 0.5).Position = UDim2.fromScale(0.5, 0.08)
	for s = -1, 1, 2 do
		shape(head, 1, 0.1, 0.1, "33211A", 1).Position = UDim2.fromScale(0.5 + s * 0.2, 0.5)
	end
	local mouth = shape(head, 1, 0.3, 0.1, "8C2F3B", 0.5)
	mouth.Position = UDim2.fromScale(0.5, 0.75)
	local band = shape(root, wide, wide, 0.2, "F6EEDC")
	band.Position = UDim2.fromScale(0.5, 0.88)
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency, line.TextScaled, line.Font = 1, true, Enum.Font.FredokaOne
	line.Text, line.TextColor3 = "LOST WIG FOUND ASLEEP IN PARK", rgb("A3243B")
	line.Size, line.Parent = UDim2.fromScale(2.4 / wide, 0.8), band
	return function(t)
		for i, place in bars do
			place((i / 3 * (wide + 0.3) + t * 0.08) % (wide + 0.3) - 0.15, 0.5)
		end
		nod(wide / 2, 0.42 + 0.012 * math.sin(t * 4))
		mouth.Size = UDim2.fromScale(0.3, 0.06 + 0.1 * math.abs(math.sin(t * 7)))
		line.Position = UDim2.fromScale((wide - t * 0.45 % (wide + 2.4)) / wide, 0.1)
	end
end

function CHANNELS.beats(root, wide)
	root.BackgroundColor3 = rgb("321B4F")
	local colors, bars, notes = { "FF8FB1", "FFD166", "7FE0C3", "79B8FF" }, {}, {}
	for i = 1, 8 do
		bars[i] = shape(root, wide, wide / 8 * 0.75, 0.1, colors[(i - 1) % 4 + 1], 0.2)
		bars[i].AnchorPoint, bars[i].Position = Vector2.new(0.5, 1), UDim2.fromScale((i - 0.5) / 8, 1)
	end
	for i = 1, 6 do
		notes[i] = select(2, shape(root, wide, 0.13, 0.13, colors[i % 4 + 1], if i % 2 == 0 then 1 else 0.25))
	end
	return function(t)
		for i, bar in bars do
			bar.Size = UDim2.fromScale(0.75 / 8, 0.12 + 0.13 * (1 + math.sin(t * (2 + i % 3) + i * 1.7)))
		end
		for i, place in notes do
			place(wide * (0.2 + 0.6 * (i % 4) / 3), (i / 6 * 1.2 + t * 0.35) % 1.2 - 0.1)
		end
	end
end

function CHANNELS.suds(root, wide)
	root.BackgroundColor3 = rgb("7CCBE8")
	local bubbles = {}
	for i = 1, 9 do
		local size = 0.1 + i % 3 * 0.06
		local bubble, place = shape(root, wide, size, size, "E4F7FF", 1)
		bubble.BackgroundTransparency = 0.25
		shape(bubble, 1, 0.25, 0.25, "FFFFFF", 1).Position = UDim2.fromScale(0.32, 0.3)
		bubbles[i] = place
	end
	local duck, bob = shape(root, wide, 0.34, 0.2, "FFD23F", 0.5)
	local head = shape(duck, 1, 0.5, 0.85, "FFD23F", 0.5)
	head.Position = UDim2.fromScale(0.78, -0.15)
	shape(head, 1, 0.45, 0.25, "F0862E", 0.4).Position = UDim2.fromScale(1.05, 0.6)
	shape(head, 1, 0.16, 0.16, "33211A", 1).Position = UDim2.fromScale(0.62, 0.38)
	shape(root, wide, wide, 0.24, "3F9CCB").Position = UDim2.fromScale(0.5, 0.92)
	return function(t)
		for i, place in bubbles do
			place(wide * (i * 0.618 % 1) + 0.04 * math.sin(t + i), 1.1 - (i * 0.37 + t * (0.1 + i % 3 * 0.05)) % 1.25)
		end
		bob((t * 0.16) % (wide + 0.6) - 0.3, 0.74 + 0.02 * math.sin(t * 2.4))
	end
end

local ORDER = { "runner", "space", "news", "beats", "suds" }

local function flat(x, y, z, w, h) -- a screen that looks straight ahead
	return { at = CFrame.new(x, y, z), w = w, h = h }
end
local function tilted(x, y, z, w, h, normal, up)
	return { at = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + normal, up), w = w, h = h }
end

-- [id] = { its first channel, its glass }; more than one glass = one picture across them, from the viewer's left
local SCREENS = {
	rabbit_block = { "suds", flat(0.12, 0.64, -0.455, 0.94, 0.68) },
	picnic_portable = { "runner", flat(0.1, 0.53, -0.38, 0.78, 0.57) },
	sideboard_six = { "news", flat(0.216, 1.81, -0.78, 1.68, 1.24) },
	kitten_cable = { "space", flat(0.116, 0.61, -0.44, 0.9, 0.66) },
	twin_woofer = { "beats", flat(0.111, 0.585, -0.4, 0.86, 0.64) },
	daybreak_wide = { "suds", flat(0, 0, -0.83, 4.5, 2.2) },
	ribbon_replay = { "runner", flat(0, 0, -0.663, 3.74, 1.87) },
	comet_console = { "space", flat(0, 2.2475, -0.265, 3.96, 1.9) },
	matinee_giant = { "runner", flat(0, 0, -0.952, 4.7, 2.06) },
	royal_broadcast = { "news", flat(0, 3.06, -0.53, 5.2, 2.6) },
	-- design/art/decor_screens.json
	pocket_money = { "runner", tilted(0, 1.1189, -0.2046, 0.89, 0.59, Vector3.new(0, 0.225, -0.9744), Vector3.yAxis) },
	couch_co_op = { "runner", flat(0.707, 2.43, -0.4425, 2.4, 1.62) },
	button_masher = { "space", tilted(0, 4.2467, -0.5905, 2.043, 1.615, Vector3.new(0, 0.1736, -0.9848), Vector3.yAxis) },
	cocktail_hour = { "space", tilted(0, 2.102, 0, 1.961, 2.137, Vector3.yAxis, Vector3.zAxis) },
	silver_ball = { "suds", flat(0, 4.6853, 1.6828, 2.583, 2.201) },
	battle_station = {
		"space", tilted(1.515, 4.071, 0.5591, 1.125, 1.482, Vector3.new(-0.2079, 0, -0.9781), Vector3.yAxis),
		flat(0.388, 4.071, 0.677, 1.125, 1.482),
		tilted(-0.739, 4.071, 0.5591, 1.125, 1.482, Vector3.new(0.2079, 0, -0.9781), Vector3.yAxis),
	},
	dance_off = { "beats", flat(0, 3.959, 1.355, 2.434, 3.184) },
}

----------------------------------------------------------------------------------------------------
-- Water

-- falls: { x, from y, to y, from z, to z, width, how far it leaps out }; splash = where they land: { x, y, z, width, depth }
local FALLS = {
	trickle_down = {
		splash = { 0.12, 0.42, -0.7, 0.5, 0.1 },
		{ 0.18, 1.82, 1.15, 0.03, -0.17, 0.32, 0.25 }, { -0.08, 1.18, 0.7, -0.25, -0.45, 0.42, 0.25 }, { 0.12, 0.73, 0.39, -0.45, -0.65, 0.5, 0.25 },
	},
	slow_rinse = {
		splash = { 0, 1, -0.3, 2.9, 0.15 },
		{ 1.3, 5.68, 0.95, -0.2, -0.12, 0.66, 0.1 }, { 0.65, 5.68, 0.95, -0.2, -0.12, 0.66, 0.1 }, { 0, 5.68, 0.95, -0.2, -0.12, 0.66, 0.1 },
		{ -0.65, 5.68, 0.95, -0.2, -0.12, 0.66, 0.1 }, { -1.3, 5.68, 0.95, -0.2, -0.12, 0.66, 0.1 },
	},
}
-- { half its width, floor, surface, z, depth }: bubbles
local TANKS = {
	goldie = { 0.7, 0.2, 1.02, -0.05, 0.2 }, midnight_snack = { 0.7, 0.2, 1.2, -0.05, 0.2 }, hoop_school = { 0.75, 0.2, 1.22, -0.05, 0.2 },
	short_swim = { 1.25, -0.55, 0.56, -0.4, 0.1 }, herb_harbour = { 1.45, 1.55, 3.5, -0.05, 0.4 }, pearl_pool = { 1.2, -0.95, 0.8, -0.43, 0.1 },
	long_division = { 2.05, 1.75, 3.84, -0.06, 0.4 }, moon_gate = { 1.1, 1.95, 4, -0.05, 0.4 }, gilt_gallery = { 2.4, -1.3, 1.02, -0.56, 0.1 },
	tidal_palace = { 2.5, 2.1, 4.65, -0.06, 0.4 }, round_trip = { 1, 1.7, 5, 0, 2 },
}

-- An unseen block to hang things on.
local function block(life, at, size)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = "Life", size, life.row.at * at, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = life.folder
	return p
end

-- Particles from anywhere in a block. rate = 0: only when tapped.
local function particles(life, at, size, look)
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Rate = false, look.rate
	for name, value in look.set do
		e[name] = value
	end
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = block(life, at, size)
	table.insert(life.emitters, { e = e, rate = look.rate, life = look.life, poke = look.poke })
end

local function swell(size) -- grows in, shrinks out
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, size), NumberSequenceKeypoint.new(0.8, size), NumberSequenceKeypoint.new(1, 0) })
end

local function fall(life, holder, f)
	local x, y0, y1, z0, z1, width, leap = table.unpack(f)
	local function post(pos, along) -- a beam leaves along an attachment's X, and is as wide as its Y
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.fromMatrix(pos, along, Vector3.xAxis, along:Cross(Vector3.xAxis))
		a.Parent = holder
		return a
	end
	local a0, a1 = post(Vector3.new(x, y0, z0), -Vector3.zAxis), post(Vector3.new(x, y1, z1), -Vector3.yAxis)
	local nth = #life.beams / 3 -- neighbours do not run in step
	for i = 0, 2 do -- the sheet, and two strands of foam drawn out to streaks that run down it
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.CurveSize0, b.CurveSize1 = a0, a1, leap, (y0 - y1) * 0.5
		b.Width0, b.Width1, b.FaceCamera, b.Segments, b.ZOffset = width * 0.86, width, false, 8, i * 0.02
		if i == 0 then
			b.Color, b.Transparency = ColorSequence.new(rgb("5CC4E6")), NumberSequence.new(0.2, 0.35)
		else
			b.Color, b.Transparency, b.LightInfluence = ColorSequence.new(rgb("FFFFFF")), NumberSequence.new(0.35, 0.1), 0.6
			b.Texture, b.TextureMode, b.TextureLength = SMOKE, Enum.TextureMode.Wrap, width * (if i == 1 then 3 else 2.1 + nth % 3 * 0.4)
			b.Width0, b.Width1 = b.Width0 * (if i == 1 then 1 else 0.5), b.Width1 * (if i == 1 then 1 else 0.5)
			table.insert(life.foam, { b = b, speed = 0.7 + i * 0.4 + nth % 4 * 0.15 })
		end
		b.Parent = holder
		table.insert(life.beams, b)
	end
end

----------------------------------------------------------------------------------------------------

local function tune(life, name)
	life.channel, life.moves = name, {}
	local own = name == "show" -- the picture that is part of the mesh
	if life.row.moving and life.row.piece.motion.piece == "show" then
		life.row.moving.Transparency = if own then 0 else 1
	end
	for i, screen in life.screens do
		screen.gui.Enabled = not own
		screen.root:ClearAllChildren()
		if not own then
			local wide = #life.screens * screen.w / screen.h
			table.insert(life.moves, CHANNELS[name](screen.root, wide))
			life.moves[i](life.clock)
			-- a soft bar rolls down the glass, and covers the change of channel
			local bar = shape(screen.root, wide, wide, 0.3, "FFFFFF")
			bar.BackgroundTransparency, bar.ZIndex = 0.88, 5
			screen.bar = bar
			bar.Position = UDim2.fromScale(0.5, -0.2)
		end
	end
end

function Life.remove(row)
	local life = rows[row]
	if life then
		rows[row] = nil
		life.folder:Destroy()
	end
end

-- A piece now stands in the room, model and all.
function Life.add(row)
	Life.remove(row)
	local id, item = row.id, F.byId[row.id]
	local screens, falls, tank, motion = SCREENS[id], FALLS[id], TANKS[id], row.piece and row.piece.motion
	if not (screens or falls or motion) or (motion and motion.kind == "screen" and not screens) then
		return -- (a lit pane without a picture)
	end
	local life = { row = row, folder = Instance.new("Model"), emitters = {}, beams = {}, foam = {}, screens = {}, clock = 0, extra = 0,
		center = row.at * F.offset(item), radius = item.size.Magnitude / 2 }
	rows[row] = life
	life.folder.Name = id
	local size = item.size

	if screens then
		for i = 2, #screens do
			local glass = screens[i]
			local gui, root = Instance.new("SurfaceGui"), Instance.new("Frame")
			gui.Face, gui.SizingMode, gui.CanvasSize = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(math.round(240 * glass.w / glass.h), 240)
			gui.LightInfluence, gui.ClipsDescendants, gui.Active, gui.MaxDistance = 0, true, false, 90
			root.BorderSizePixel, root.ClipsDescendants = 0, true
			root.Size, root.Position = UDim2.fromScale(#screens - 1, 1), UDim2.fromScale(2 - i, 0)
			root.Parent = gui
			gui.Parent = block(life, glass.at, Vector3.new(glass.w, glass.h, 0.02))
			table.insert(life.screens, { gui = gui, root = root, w = glass.w, h = glass.h })
		end
		tune(life, screens[1])
	end
	if falls then
		local holder = block(life, CFrame.identity, Vector3.one * 0.05)
		for _, f in falls do
			if f ~= falls.splash then
				fall(life, holder, f)
			end
		end
		local s = falls.splash
		local at = CFrame.new(s[1], s[2], s[3])
		particles(life, at, Vector3.new(s[4], 0.05, s[5]), { rate = 9 * s[4], life = 0.8, poke = 6, set = { -- mist
			Texture = SMOKE, Color = ColorSequence.new(rgb("EAF8FF")), Size = NumberSequence.new(0.2, 0.5), Lifetime = NumberRange.new(0.5, 0.8), ZOffset = 0.2,
			Transparency = NumberSequence.new(0.4, 1), Speed = NumberRange.new(0.2, 0.5), Rotation = NumberRange.new(0, 360), LightInfluence = 0.8 } })
		particles(life, at, Vector3.new(s[4], 0.05, s[5]), { rate = 14 * s[4], life = 0.45, poke = 14, set = { -- drops
			Texture = SMOKE, Color = ColorSequence.new(rgb("C9EEFB")), Size = swell(0.12), Lifetime = NumberRange.new(0.25, 0.45), ZOffset = 0.2,
			Speed = NumberRange.new(1.2, 2.2), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, -6, 0) } })
	end
	if tank then
		local half, floor, top, z, deep = table.unpack(tank)
		particles(life, CFrame.new(0, floor, z), Vector3.new(half * 2, 0.05, deep), { rate = 1.2 + half, life = (top - floor) / 0.6, poke = 8, set = {
			Texture = BUBBLE, Color = ColorSequence.new(rgb("EAFBFF")), Size = swell(0.17), Lifetime = NumberRange.new((top - floor) / 0.75, (top - floor) / 0.6),
			Transparency = NumberSequence.new(0.2), Speed = NumberRange.new(0.6), Drag = 0, LightInfluence = 0.5 } })
	end
	if id == "round_trip" then
		local water = block(life, CFrame.new(0, 3.3, 0) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(3.56, 3.08, 3.08))
		water.Shape, water.Material = Enum.PartType.Cylinder, Enum.Material.SmoothPlastic
		water.Color, water.Transparency = rgb("7FD0E8"), 0.72
	end
	if (item.category == "plants" or item.category == "trees") and motion and not NO_LEAVES[id] then
		local crown = CFrame.new(F.offset(item)) * CFrame.new(0, size.Y * 0.2, 0)
		local petals = id == "blossom_hour"
		particles(life, crown, Vector3.new(size.X * 0.6, size.Y * 0.3, size.Z * 0.5), { rate = if petals then 1.5 else 0, life = 3, poke = 7, set = {
			Texture = LEAF, Color = ColorSequence.new(rgb(if PINK[id] then "F58CB0" else "5FA84E")), Size = swell(if size.Y > 3 then 0.16 else 0.08),
			Squash = NumberSequence.new(-0.8), Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(0.2, 0.6), SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -1.6, 0), Drag = 1.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120) } })
	end
	life.folder.Parent = folder
end

local function seen(life): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return true
	end
	local at, view = camera.CFrame:PointToObjectSpace(life.center), camera.ViewportSize
	local slope = math.tan(math.rad(camera.FieldOfView) / 2) * math.sqrt(1 + (view.X / view.Y) ^ 2) -- to the corner of the screen
	life.far = at.Magnitude
	return life.far < life.radius or math.sqrt(at.X ^ 2 + at.Y ^ 2) < -at.Z * slope + life.radius * math.sqrt(1 + slope ^ 2)
end

-- Before DecorView moves its parts. What is out of sight stops.
function Life.update(dt: number)
	local caps, still, near = CAPS[Quality.tier], GuiService.ReducedMotionEnabled, {}
	for _, life in rows do
		life.far = 0
		life.seen = seen(life)
		life.clock += dt
		if life.poked then
			life.poked += dt
			if life.poked > 1.5 then
				life.poked = nil
			end
		end
		table.insert(near, life)
	end
	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	local air, screens = caps.air, caps.screens
	for _, life in near do
		for _, one in life.emitters do
			local rate = one.rate * Quality.get("particleScale")
			local on = life.seen and not still and rate > 0 and air >= rate * one.life
			if on then
				air -= rate * one.life
			end
			if one.on ~= on or one.now ~= rate then
				one.on, one.now, one.e.Enabled, one.e.Rate = on, rate, on, rate
			end
			if not life.seen and life.was ~= false then
				one.e:Clear()
			end
		end
		if life.was ~= life.seen or life.still ~= still then
			for _, beam in life.beams do
				beam.Enabled = life.seen
			end
			for _, one in life.foam do
				one.b.TextureSpeed = if still then 0 else one.speed
			end
		end
		life.was, life.still = life.seen, still
		if life.seen and not still and life.channel and life.channel ~= "show" and screens > 0 then
			screens -= #life.screens
			for i, move in life.moves do
				move(life.clock)
				local bar, t = life.screens[i].bar, life.poked
				if t and t < 0.4 then -- the new channel wipes in
					bar.Position, bar.BackgroundTransparency = UDim2.fromScale(0.5, t / 0.4 * 1.3 - 0.15), 0.4
				else
					bar.Position, bar.BackgroundTransparency = UDim2.fromScale(0.5, life.clock * 0.22 % 1.6 - 0.3), 0.88
				end
			end
		end
	end
end

-- For the moving part: may it rest, seconds it is ahead of the clock, and how far a shake turns it.
function Life.stir(row, dt: number): (boolean, number, number)
	local life = rows[row]
	if not life then
		return false, 0, 0
	end
	local motion, t = row.piece.motion, life.poked
	if t and not GuiService.ReducedMotionEnabled then
		if motion.kind == "swing" and not motion.slide then
			return not life.seen, life.extra, 0.07 * math.exp(-3 * t) * math.sin(14 * t)
		end
		-- a fan spins up, a fish darts, a clock whirls round
		life.extra += dt * (1 - t / 1.5) * (if motion.slide then 3 else 12) / motion.speed
	end
	return not life.seen, life.extra, 0
end

-- A tap on a piece. True if it does something.
function Life.poke(row): boolean
	local life = rows[row]
	if not life or (life.poked and life.poked < 0.25) then
		return life ~= nil
	end
	life.poked = 0
	local at, falls, still = life.center, FALLS[row.id], GuiService.ReducedMotionEnabled
	if life.channel then
		local list = table.clone(ORDER)
		if row.piece and row.piece.motion.piece == "show" then
			table.insert(list, "show")
		end
		tune(life, list[table.find(list, life.channel) % #list + 1])
		Sfx.play("pick", at, 0.5)
		return true
	end
	if not still then
		for _, one in life.emitters do
			one.e:Emit(math.ceil(one.poke * Quality.get("fx").count))
		end
	end
	if falls then
		local s = falls.splash
		if not still then
			Fx.burst("spray", row.at * Vector3.new(s[1], s[2], s[3]), 12)
		end
		Sfx.play("spray", at, 0.4, 0.8)
	elseif TANKS[row.id] then
		Sfx.play("pop", at, 0.4, 1.3)
	elseif row.piece.motion.kind == "flicker" then
		if not still then
			Fx.burst("sparkle", at, 6)
		end
		Sfx.play("pop", at, 0.3, 0.8)
	elseif F.byId[row.id].category == "clocks" then
		Sfx.play("ding", at, 0.5)
	else
		Sfx.play("whoosh", at, 0.4, 1.2)
	end
	return true
end

return Life
