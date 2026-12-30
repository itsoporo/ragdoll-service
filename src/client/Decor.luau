-- Buyable decorations (Config.DECOR, design/SHOP.md). Decor.build(id, parent, tier) -> Model named id, focus
-- position (for the sparkle and sound), or nil. Spots are reserved in ShopTiers so nothing overlaps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local C, M = Kit.C, Kit.M
local ROOM = Kit.ROOM
local box, cyl, ball, disc, rod, strip = Kit.box, Kit.cyl, Kit.ball, Kit.disc, Kit.rod, Kit.strip
local GOLD = C(212, 170, 80)
local WHITE = C(255, 255, 255)
local BLACK = C(25, 24, 26)

local function potFor(tier: number)
	return ({ { C(196, 110, 84), M.Plaster }, { WHITE, M.SmoothPlastic }, { C(196, 110, 84), M.Plaster }, { C(236, 231, 223), M.Marble } })[tier]
end

local function monstera(m, pos: Vector3, tier: number, rng)
	local pot = potFor(tier)
	cyl(m, "Pot", 1.9, 1.7, CFrame.new(pos + Vector3.new(0, 0.85, 0)), pot[1], pot[2])
	cyl(m, "PotRim", 2.1, 0.25, CFrame.new(pos + Vector3.new(0, 1.7, 0)), if tier == 4 then GOLD else pot[1]:Lerp(WHITE, 0.15), if tier == 4 then M.Metal else pot[2])
	cyl(m, "Soil", 1.8, 0.1, CFrame.new(pos + Vector3.new(0, 1.76, 0)), C(70, 50, 35), M.Ground)
	local top = pos + Vector3.new(0, 1.8, 0)
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local tip = top + dir * rng:NextNumber(1.2, 2) + Vector3.new(0, rng:NextNumber(1.6, 3.4), 0)
		rod(m, "Stem", 0.1, top, tip, C(80, 130, 60))
		-- big split leaf: two halves with a notch between them
		local leafCF = CFrame.lookAt(tip, tip + dir + Vector3.new(0, -0.4, 0))
		for _, s in { -1, 1 } do
			ball(m, "Leaf", Vector3.new(0.75, 0.08, 1.5), leafCF * CFrame.new(s * 0.42, 0, -0.55) * CFrame.Angles(0, s * 0.25, s * 0.15), C(40, 120, 60):Lerp(C(90, 170, 80), rng:NextNumber() * 0.5), M.Grass, { CastShadow = false })
		end
	end
end

local BUILD = {}

BUILD.plant = function(m, tier)
	local rng = Random.new(11)
	local spots = {}
	for _, px in Kit.PARTITIONS do
		table.insert(spots, Vector3.new(px, 0, -10.9))
	end
	table.insert(spots, Vector3.new(-31, 0, -17.4))
	table.insert(spots, Vector3.new(ROOM.xMax - 3, 0, -17.4))
	for _, p in spots do
		monstera(m, p, tier, rng)
	end
	return spots[1] + Vector3.new(0, 2.5, 0)
end

-- Station decor sits on the right end of the left bench, clear of the tools (slots 1-5).
local function leftBench(i)
	return Config.benchCFrame(i, "left")
end

BUILD.lavalamp = function(m)
	local colors = { { C(170, 80, 255), C(255, 140, 40) }, { C(40, 200, 220), C(255, 80, 160) }, { C(255, 90, 90), C(255, 220, 60) } }
	local focus
	for i in Config.CHAIRS do
		local base = leftBench(i) * CFrame.new(3.42, 0, -0.7)
		local col = colors[(i - 1) % #colors + 1]
		cyl(m, "LampFoot", 0.55, 0.35, base * CFrame.new(0, 0.18, 0), C(200, 205, 215), M.Metal)
		cyl(m, "LampFoot", 0.42, 0.2, base * CFrame.new(0, 0.45, 0), C(200, 205, 215), M.Metal)
		local glass = cyl(m, "LavaGlass", 0.44, 1.1, base * CFrame.new(0, 1.1, 0), col[1], M.Glass, { Transparency = 0.35 })
		for k, y in { 0.75, 1.05, 1.4 } do
			ball(m, "LavaBlob", Vector3.new(0.22, 0.28 + k * 0.03, 0.22), base * Vector3.new((k - 2) * 0.05, y, 0), col[2], M.Neon)
		end
		cyl(m, "LampCap", 0.3, 0.25, base * CFrame.new(0, 1.78, 0), C(200, 205, 215), M.Metal)
		Kit.light(glass, "PointLight", col[1], 6, 0.8)
		focus = focus or base.Position
	end
	return focus + Vector3.new(0, 1, 0)
end

BUILD.luckycat = function(m)
	local focus
	for i in Config.CHAIRS do
		local c = leftBench(i) * CFrame.new(2.45, 0, -0.62) * CFrame.Angles(0, 0.35, 0) -- +Z faces the stylist
		local white, pink = C(252, 250, 245), C(255, 170, 180)
		ball(m, "CatBody", Vector3.new(0.85, 0.9, 0.75), c * Vector3.new(0, 0.45, 0), white)
		ball(m, "CatHead", 0.78, c * Vector3.new(0, 1.15, 0.05), white)
		for _, s in { -1, 1 } do
			Kit.wedge(m, "CatEar", Vector3.new(0.08, 0.28, 0.24), c * CFrame.new(s * 0.24, 1.55, 0.02) * CFrame.Angles(0, math.pi / 2, s * 0.25), white)
			ball(m, "CatEye", Vector3.new(0.12, 0.05, 0.06), c * CFrame.new(s * 0.15, 1.2, 0.42), BLACK)
			ball(m, "CatBlush", Vector3.new(0.14, 0.08, 0.04), c * CFrame.new(s * 0.25, 1.05, 0.4), pink)
		end
		ball(m, "CatNose", 0.07, c * Vector3.new(0, 1.12, 0.44), pink)
		cyl(m, "CatCollar", 0.62, 0.08, c * CFrame.new(0, 0.82, 0.02), C(220, 40, 50))
		ball(m, "CatBell", 0.16, c * Vector3.new(0, 0.74, 0.32), GOLD, M.Metal)
		disc(m, "CatCoin", 0.45, 0.06, c * CFrame.new(0.2, 0.45, 0.38), GOLD, M.Metal)
		rod(m, "CatArm", 0.18, c * Vector3.new(-0.35, 0.8, 0.1), c * Vector3.new(-0.42, 1.35, 0.2), white)
		ball(m, "CatPaw", 0.24, c * Vector3.new(-0.42, 1.42, 0.22), white)
		focus = focus or c.Position
	end
	return focus + Vector3.new(0, 1, 0)
end

BUILD.art = function(m)
	local palettes = {
		{ C(250, 240, 222), C(230, 110, 90), C(60, 120, 150) },
		{ C(28, 40, 60), C(255, 200, 80), C(240, 120, 150) },
		{ C(235, 228, 210), C(110, 150, 110), C(225, 160, 60) },
		{ C(255, 225, 220), C(120, 90, 200), C(40, 180, 170) },
		{ C(245, 245, 240), C(30, 30, 30), C(230, 70, 70) },
		{ C(210, 230, 245), C(250, 140, 60), C(60, 80, 140) },
	}
	local focus
	local n = 0
	for i in Config.CHAIRS do
		for _, dir in { 1, -1 } do
			n += 1
			local s = Kit.side(i, dir)
			local cf = Kit.sideCF(i, dir, -5.2, if s.wall then 6.5 else 4.6, 0.3)
			local p = palettes[(n - 1) % #palettes + 1]
			Kit.frame(m, "PrintFrame", cf * CFrame.new(0, 0, 0.05), 2.4, 3, 0.15, 0.15, BLACK, M.Wood)
			box(m, "Mat", Vector3.new(2.4, 3, 0.04), cf * CFrame.new(0, 0, 0.08), WHITE)
			local canvas = box(m, "Print", Vector3.new(1.9, 2.5, 0.04), cf, p[1])
			if n % 2 == 0 then
				disc(m, "PrintSun", 1.1, 0.02, canvas.CFrame * CFrame.new(0.2, 0.5, -0.03), p[2])
				box(m, "PrintHill", Vector3.new(1.9, 0.8, 0.02), canvas.CFrame * CFrame.new(0, -0.85, -0.035), p[3])
			else
				box(m, "PrintBlock", Vector3.new(0.9, 1.4, 0.02), canvas.CFrame * CFrame.new(-0.35, -0.3, -0.03), p[2])
				disc(m, "PrintDot", 0.8, 0.02, canvas.CFrame * CFrame.new(0.4, 0.55, -0.035), p[3])
			end
			focus = focus or cf.Position
		end
	end
	return focus
end

local function ring(m, cf: CFrame, r: number, color)
	local segs = 10
	for k = 0, segs - 1 do
		local a0, a1 = k / segs * math.pi * 2, (k + 1) / segs * math.pi * 2
		strip(m, "NeonTube", 0.12, 0.12, (cf * CFrame.new(math.cos(a0) * r, math.sin(a0) * r, 0)).Position, (cf * CFrame.new(math.cos(a1) * r, math.sin(a1) * r, 0)).Position, color, M.Neon, cf.LookVector)
	end
end

BUILD.neon = function(m)
	local pink, cyan = C(255, 80, 170), C(80, 230, 255)
	local focus
	for i, cf0 in Config.CHAIRS do
		local cf = Kit.mirrorCF(cf0.X + 6.2, 10.6, 0.25)
		box(m, "Acrylic", Vector3.new(3, 2.3, 0.05), cf * CFrame.new(0, 0, 0.1), WHITE, M.Glass, { Transparency = 0.7 })
		ring(m, cf * CFrame.new(-0.9, -0.5, 0), 0.38, cyan)
		ring(m, cf * CFrame.new(-0.9, 0.5, 0), 0.38, cyan)
		for _, s in { -1, 1 } do -- blades cross at the pivot
			strip(m, "NeonTube", 0.14, 0.12, (cf * CFrame.new(-0.6, s * 0.35, 0)).Position, (cf * CFrame.new(1.3, -s * 0.45, 0)).Position, pink, M.Neon, cf.LookVector)
		end
		ball(m, "Pivot", 0.2, (cf * CFrame.new(0.05, -0.02, -0.05)).Position, WHITE, M.Neon)
		Kit.light(Kit.anchor(m, "NeonGlow", (cf * CFrame.new(0, 0, -0.8)).Position), "PointLight", pink, 8, 0.9)
		focus = focus or cf.Position
		local _ = i
	end
	return focus
end

BUILD.claw = function(m)
	local f = CFrame.new(-19, 0, ROOM.zMin + 1.4) -- +Z faces into the room
	local pink, purple = C(255, 120, 190), C(140, 90, 230)
	box(m, "ClawBase", Vector3.new(2.8, 3.2, 2.4), f * CFrame.new(0, 1.6, 0), pink)
	box(m, "ClawTrim", Vector3.new(2.9, 0.2, 2.5), f * CFrame.new(0, 3.25, 0), WHITE, M.Metal)
	box(m, "ClawGlass", Vector3.new(2.7, 2.8, 2.3), f * CFrame.new(0, 4.75, 0), C(220, 240, 255), M.Glass, { Transparency = 0.75, CastShadow = false })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			box(m, "ClawPost", Vector3.new(0.15, 2.8, 0.15), f * CFrame.new(sx * 1.35, 4.75, sz * 1.15), WHITE, M.Metal)
		end
	end
	local top = box(m, "ClawMarquee", Vector3.new(2.9, 0.9, 2.5), f * CFrame.new(0, 6.6, 0), purple)
	Kit.text(top, "CLAW!", { face = Enum.NormalId.Back, color = C(255, 240, 120), font = Enum.Font.LuckiestGuy, light = 0, glow = 2 })
	local rng = Random.new(5)
	for k = 1, 11 do
		ball(m, "Plush", rng:NextNumber(0.45, 0.65), f * Vector3.new(rng:NextNumber(-1, 1), 3.6 + rng:NextNumber(0, 0.4), rng:NextNumber(-0.8, 0.8)),
			({ C(255, 200, 80), C(120, 210, 255), C(255, 140, 170), C(150, 230, 140), C(200, 160, 255) })[(k - 1) % 5 + 1], M.Fabric)
	end
	local clawTop = f * Vector3.new(0.3, 6.1, 0.2)
	rod(m, "ClawCable", 0.05, clawTop, clawTop - Vector3.new(0, 1, 0), C(80, 80, 80))
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		rod(m, "ClawFinger", 0.08, clawTop - Vector3.new(0, 1, 0), clawTop + Vector3.new(math.cos(a) * 0.3, -1.5, math.sin(a) * 0.3), GOLD, M.Metal)
	end
	box(m, "ClawPanel", Vector3.new(2.6, 0.2, 0.7), f * CFrame.new(0, 3.1, 1.3), C(50, 50, 60))
	ball(m, "Joystick", 0.3, f * Vector3.new(-0.5, 3.6, 1.3), C(255, 60, 60))
	rod(m, "JoystickStem", 0.08, f * Vector3.new(-0.5, 3.2, 1.3), f * Vector3.new(-0.5, 3.5, 1.3), BLACK)
	ball(m, "Button", 0.25, f * Vector3.new(0.6, 3.25, 1.3), C(80, 220, 120))
	Kit.light(top, "PointLight", C(255, 150, 220), 9, 1)
	return f * Vector3.new(0, 4, 0)
end

BUILD.jukebox = function(m)
	local f = CFrame.new(25, 0, ROOM.zMin + 1.1)
	local wood = C(140, 50, 40)
	box(m, "JukeBody", Vector3.new(3, 4.4, 1.8), f * CFrame.new(0, 2.2, 0), wood, M.Wood)
	disc(m, "JukeTop", 3, 1.8, f * CFrame.new(0, 4.4, 0) * CFrame.Angles(0, math.pi / 2, 0), wood, M.Wood)
	local arcs = { C(255, 90, 90), C(255, 200, 70), C(90, 220, 255), C(200, 110, 255) }
	for k, c in arcs do
		disc(m, "JukeArc", 3 - k * 0.45, 0.06, f * CFrame.new(0, 4.4, 0.92 + k * 0.01), c, M.Neon)
	end
	disc(m, "JukeWindow", 1.1, 0.05, f * CFrame.new(0, 4.4, 0.98), C(30, 30, 40), M.Glass)
	disc(m, "Record", 0.8, 0.03, f * CFrame.new(0, 4.4, 1.0), BLACK)
	box(m, "JukeGrill", Vector3.new(2.2, 1.6, 0.05), f * CFrame.new(0, 1.4, 0.92), C(60, 45, 40), M.Fabric)
	for k = 0, 3 do
		box(m, "Chrome", Vector3.new(0.12, 1.8, 0.08), f * CFrame.new(-0.9 + k * 0.6, 1.4, 0.95), C(220, 225, 230), M.Metal)
	end
	box(m, "JukeSelector", Vector3.new(2.2, 0.8, 0.1), f * CFrame.new(0, 2.9, 0.92), C(255, 235, 180), M.Neon)
	for _, sx in { -1, 1 } do
		box(m, "JukeSide", Vector3.new(0.2, 4.4, 0.2), f * CFrame.new(sx * 1.45, 2.2, 0.92), C(255, 200, 70), M.Neon)
	end
	Kit.light(Kit.anchor(m, "JukeGlow", f * Vector3.new(0, 3.5, 1.8)), "PointLight", C(255, 170, 120), 10, 1)
	local notes = Kit.anchor(m, "Notes", f * Vector3.new(0, 5.8, 0.6), Vector3.new(2, 0.5, 0.5))
	Kit.emitter(notes, "note", {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(C(255, 220, 120), C(255, 120, 200)), Size = NumberSequence.new(0.45), Rate = 2,
		Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0.6, 1), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25),
		LightEmission = 1, LightInfluence = 0, Transparency = Kit.seq(0, 1, 0.2, 0, 1, 1),
	})
	return f * Vector3.new(0, 3, 0)
end

BUILD.disco = function(m)
	local focus
	for i, cf0 in Config.CHAIRS do
		local p = Vector3.new(cf0.X, 12.6, -15.5)
		rod(m, "DiscoChain", 0.06, p + Vector3.new(0, 0.9, 0), Vector3.new(p.X, ROOM.h, p.Z), C(180, 180, 185), M.Metal)
		ball(m, "DiscoBall", 1.7, p, C(225, 230, 240), M.Foil, { Reflectance = 0.5 })
		local n = 30
		for k = 0, n - 1 do -- mirror tiles spread over the sphere (golden angle)
			local y = 1 - (k + 0.5) / n * 2
			local r = math.sqrt(1 - y * y)
			local a = k * 2.39996
			local dir = Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
			box(m, "DiscoTile", Vector3.new(0.26, 0.26, 0.04), CFrame.lookAt(p + dir * 0.86, p + dir * 2), WHITE, M.Glass, { Reflectance = 0.6 })
		end
		local glints = Kit.anchor(m, "Glints", p, Vector3.new(1.8, 1.8, 1.8))
		Kit.emitter(glints, "glint", {
			Texture = Kit.SPARKLE, Color = ColorSequence.new(WHITE, C(255, 180, 240)), Size = Kit.seq(0, 0, 0.5, 0.5, 1, 0), Rate = 6,
			Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0), LightEmission = 1, LightInfluence = 0,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		})
		Kit.light(glints, "PointLight", C(255, 170, 230), 12, 0.7)
		focus = focus or p
		local _ = i
	end
	return focus
end

BUILD.fountain = function(m, tier)
	local stone = ({ C(170, 165, 150), C(240, 240, 236), C(226, 206, 176), C(236, 231, 223) })[tier]
	local smat = ({ M.Concrete, M.SmoothPlastic, M.Limestone, M.Marble })[tier]
	local f = Kit.frontCF(8.6, 0, 0) -- front faces into the room (-Z of f is +Z world)
	box(m, "FountainBack", Vector3.new(2.8, 4.6, 0.3), f * CFrame.new(0, 4.6, -0.15), stone, smat)
	disc(m, "FountainArch", 2.8, 0.3, f * CFrame.new(0, 6.9, -0.15), stone, smat)
	disc(m, "Spout", 0.6, 0.3, f * CFrame.new(0, 6.2, -0.45), GOLD, M.Metal)
	rod(m, "SpoutPipe", 0.18, (f * CFrame.new(0, 6.1, -0.5)).Position, (f * CFrame.new(0, 6.0, -0.85)).Position, GOLD, M.Metal)
	box(m, "Stream", Vector3.new(0.18, 2.9, 0.12), f * CFrame.new(0, 4.5, -0.92), C(170, 220, 255), M.Neon, { Transparency = 0.45, CastShadow = false })
	box(m, "Basin", Vector3.new(2.6, 0.9, 1.3), f * CFrame.new(0, 2.6, -0.8), stone, smat)
	cyl(m, "BasinRound", 2.6, 0.9, f * CFrame.new(0, 2.6, -1.45) * CFrame.Angles(0, 0, 0), stone, smat)
	box(m, "Water", Vector3.new(2.3, 0.06, 1.2), f * CFrame.new(0, 3.02, -0.9), C(110, 190, 230), M.Glass, { Transparency = 0.25 })
	cyl(m, "WaterRound", 2.3, 0.06, f * CFrame.new(0, 3.02, -1.45), C(110, 190, 230), M.Glass, { Transparency = 0.25 })
	box(m, "Pedestal", Vector3.new(1, 2.2, 0.8), f * CFrame.new(0, 1.1, -0.6), stone, smat)
	local splash = Kit.anchor(m, "Splash", (f * CFrame.new(0, 3.05, -0.92)).Position, Vector3.new(0.4, 0.1, 0.4))
	Kit.emitter(splash, "drop", {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(C(200, 235, 255)), Size = NumberSequence.new(0.12), Rate = 14,
		Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(1.5, 2.5), SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, -20, 0), EmissionDirection = Enum.NormalId.Top, LightEmission = 0.5,
	})
	Kit.light(splash, "PointLight", C(130, 210, 255), 7, 0.8)
	return (f * CFrame.new(0, 4, -1)).Position
end

BUILD.piano = function(m)
	local f = CFrame.new(-27, 0, -13) * CFrame.Angles(0, -math.pi / 2, 0) -- keyboard (+Z) faces +X, into the room
	local gloss = { Reflectance = 0.12 }
	box(m, "PianoCase", Vector3.new(3.6, 1.1, 3.4), f * CFrame.new(0, 2.6, -0.5), BLACK, M.SmoothPlastic, gloss)
	cyl(m, "PianoTail", 3.6, 1.1, f * CFrame.new(0.4, 2.6, -2.2), BLACK, M.SmoothPlastic, gloss)
	box(m, "PianoLid", Vector3.new(3.6, 0.08, 4.4), f * CFrame.new(0, 3.2, 1.0) * CFrame.Angles(0.55, 0, 0) * CFrame.new(0, 0, -2.2), BLACK, M.SmoothPlastic, gloss)
	rod(m, "LidProp", 0.06, f * Vector3.new(1.4, 3.15, -1.2), f * Vector3.new(1.4, 4.9, -1.6), GOLD, M.Metal)
	box(m, "Keybed", Vector3.new(3.6, 0.35, 0.9), f * CFrame.new(0, 2.35, 1.6), BLACK, M.SmoothPlastic, gloss)
	box(m, "Keys", Vector3.new(3.3, 0.1, 0.6), f * CFrame.new(0, 2.56, 1.65), C(250, 248, 240))
	for k = 0, 10 do
		if k % 7 ~= 2 and k % 7 ~= 6 then
			box(m, "BlackKey", Vector3.new(0.12, 0.1, 0.35), f * CFrame.new(-1.45 + k * 0.29, 2.63, 1.52), BLACK)
		end
	end
	box(m, "GoldTrim", Vector3.new(3.62, 0.08, 3.42), f * CFrame.new(0, 2.08, -0.5), GOLD, M.Metal)
	for _, p in { { -1.5, 1.3 }, { 1.5, 1.3 }, { 0.4, -3.4 } } do
		cyl(m, "PianoLeg", 0.35, 2.05, f * CFrame.new(p[1], 1.02, p[2]), BLACK, M.SmoothPlastic, gloss)
		cyl(m, "Caster", 0.4, 0.15, f * CFrame.new(p[1], 0.08, p[2]), GOLD, M.Metal)
	end
	box(m, "PianoBench", Vector3.new(2.2, 0.35, 0.9), f * CFrame.new(0, 1.6, 3), BLACK, M.Leather)
	for _, sx in { -1, 1 } do
		box(m, "BenchLeg", Vector3.new(0.15, 1.45, 0.7), f * CFrame.new(sx * 0.95, 0.72, 3), BLACK)
	end
	local music = Kit.anchor(m, "Notes", f * Vector3.new(0, 4, 0), Vector3.new(2, 0.5, 2))
	Kit.emitter(music, "note", {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(GOLD), Size = NumberSequence.new(0.42), Rate = 1.5,
		Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0.4, 0.8), EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(30, 30), LightEmission = 1, LightInfluence = 0, Transparency = Kit.seq(0, 1, 0.2, 0, 1, 1),
	})
	return f * Vector3.new(0, 3, 0)
end

BUILD.statue = function(m)
	local base = CFrame.new(47, 0, -13) -- the piano's mirror across the room; at x = 27 it stood in the way to the fourth bay
	local marble = C(236, 231, 223)
	box(m, "Plinth", Vector3.new(2.6, 3, 2.6), base * CFrame.new(0, 1.5, 0), marble, M.Marble)
	box(m, "PlinthTop", Vector3.new(3, 0.3, 3), base * CFrame.new(0, 3.15, 0), GOLD, M.Metal)
	box(m, "PlinthFoot", Vector3.new(3, 0.3, 3), base * CFrame.new(0, 0.15, 0), GOLD, M.Metal)
	local plaque = box(m, "Plaque", Vector3.new(1.8, 0.7, 0.05), base * CFrame.new(-1.33, 1.8, 0) * CFrame.Angles(0, math.pi / 2, 0), GOLD, M.Metal)
	Kit.text(plaque, "THE HAND\nTHAT TIPS", { color = BLACK, font = Enum.Font.Bodoni, pad = 0.15 })
	-- giant golden glove waving (palm faces -X, into the room)
	local h = base * CFrame.new(0, 3.3, 0)
	cyl(m, "Cuff", 1.5, 0.9, h * CFrame.new(0, 0.45, 0), GOLD, M.Metal)
	cyl(m, "Wrist", 1.15, 0.9, h * CFrame.new(0, 1.2, 0), GOLD, M.Metal)
	local palm = h * CFrame.new(0, 2.3, 0)
	ball(m, "Palm", Vector3.new(1, 1.9, 1.7), palm, GOLD, M.Metal)
	for k, len in { 1.5, 1.7, 1.5 } do
		local a = (k - 2) * 0.22
		local root = palm * CFrame.new(0, 0.8, (k - 2) * 0.5)
		local tip = root * CFrame.new(0, math.cos(a) * len, math.sin(a) * len)
		rod(m, "Finger", 0.5, root.Position, tip.Position, GOLD, M.Metal)
		ball(m, "Fingertip", 0.5, tip.Position, GOLD, M.Metal)
	end
	local tRoot = palm * CFrame.new(0, 0.1, -0.8)
	local tTip = tRoot * CFrame.new(-0.1, 0.7, -0.7)
	rod(m, "Thumb", 0.5, tRoot.Position, tTip.Position, GOLD, M.Metal)
	ball(m, "Thumbtip", 0.5, tTip.Position, GOLD, M.Metal)
	local up = Kit.anchor(m, "Uplight", base * Vector3.new(-1.6, 3.4, 0))
	Kit.light(up, "SpotLight", C(255, 225, 170), 10, 2.5, { Face = Enum.NormalId.Top, Angle = 50 })
	local sparkles = Kit.anchor(m, "Glints", palm.Position, Vector3.new(1.5, 2.5, 2))
	Kit.emitter(sparkles, "glint", {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(C(255, 240, 190)), Size = Kit.seq(0, 0, 0.5, 0.35, 1, 0), Rate = 4,
		Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0), LightEmission = 1, LightInfluence = 0,
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	})
	return palm.Position
end

local Decor = {}

function Decor.build(id: string, parent: Instance, tier: number)
	local fn = BUILD[id]
	if not fn then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = id
	local focus = fn(m, tier)
	m.Parent = parent
	return m, focus
end

return Decor
