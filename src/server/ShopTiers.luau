-- Shop tiers (design/SHOP.md): style tables World uses for the shell, chairs and benches, Lighting per tier,
-- and each tier's own dressing. Coordinates follow the station views: front = mirror wall (z = 10),
-- left/right = partitions or outer walls (features centred z = 2), back = front wall (z = -20, door at x = 0).
-- Reserved for Decor: z = -5 on side surfaces, (cx + 4.6..7.8, y 9.4..11.8) on the mirror wall, partition ends,
-- front corners, front wall x = -19 / 8.5 / 25, ceiling at z = -15.5.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)

local C, M = Kit.C, Kit.M
local ROOM = Kit.ROOM
local box, cyl, ball, disc, rod, strip, wedge = Kit.box, Kit.cyl, Kit.ball, Kit.disc, Kit.rod, Kit.strip, Kit.wedge
local F = Enum.Font
local WHITE = C(255, 255, 255)
local BLACK = C(30, 28, 28)

local BAYS = {}
for i, cf in Config.CHAIRS do
	BAYS[i] = cf.X
end

-- Every side surface a station looks at: {i, dir, wall}
local SIDES = {}
for i in BAYS do
	for _, dir in { 1, -1 } do
		table.insert(SIDES, { i = i, dir = dir, wall = Kit.side(i, dir).wall })
	end
end

----------------------------------------------------------------------------------------------------
-- Shared prop helpers

local function frontF(x: number, z: number): CFrame -- floor frame by the front wall, +Z = into the room
	return CFrame.new(x, 0, z)
end

-- Irregular flat patch: overlapping rotated slabs (front = -Z of cf).
local function blob(parent, name, cf: CFrame, w, h, color, mat, rng, transparency)
	for k = 1, 4 do
		local sx, sy = w * rng:NextNumber(0.45, 0.8), h * rng:NextNumber(0.45, 0.8)
		local off = Vector3.new(rng:NextNumber(-0.5, 0.5) * (w - sx), rng:NextNumber(-0.5, 0.5) * (h - sy), -0.008 * k)
		box(parent, name, Vector3.new(sx, sy, 0.03), cf * CFrame.new(off) * CFrame.Angles(0, 0, rng:NextNumber(-0.5, 0.5)), color, mat, transparency and { Transparency = transparency } or nil)
	end
end

-- Peeling paint: exposed plaster with two curled flaps sticking out of the wall.
local function peel(parent, cf: CFrame, w, h, wallColor, rng)
	blob(parent, "PeeledPlaster", cf * CFrame.new(0, 0, -0.03), w, h, C(172, 172, 155), M.Plaster, rng)
	for k = 1, 2 do
		local s = if k == 1 then 1 else -1
		local edge = cf * CFrame.new(rng:NextNumber(-w / 3, w / 3), s * h * 0.38, -0.08)
		local flap = Vector3.new(rng:NextNumber(0.6, 1.1), rng:NextNumber(0.4, 0.7), 0.03)
		box(parent, "PaintCurl", flap, edge * CFrame.Angles(-s * 0.75, 0, rng:NextNumber(-0.3, 0.3)) * CFrame.new(0, s * flap.Y / 2, 0), wallColor:Lerp(WHITE, 0.08), M.Plaster)
	end
end

-- Water stain: soft rings plus a drip streak.
local function stain(parent, cf: CFrame, d, color, rng)
	for k = 0, 2 do
		local sz = d * (1 - k * 0.22)
		box(parent, "Stain", Vector3.new(sz, sz * rng:NextNumber(0.5, 0.8), 0.02), cf * CFrame.new(rng:NextNumber(-0.25, 0.25) * d, rng:NextNumber(-0.2, 0.1) * d, -0.02 - k * 0.008) * CFrame.Angles(0, 0, rng:NextNumber(-0.8, 0.8)), color:Lerp(C(90, 70, 35), k * 0.2), nil, { Transparency = 0.72 - k * 0.05 })
	end
	box(parent, "Streak", Vector3.new(0.14, d * 1.1, 0.02), cf * CFrame.new(0.1 * d, -d * 0.75, -0.03), color, nil, { Transparency = 0.75 })
end

local function tape(parent, cf: CFrame, len)
	return box(parent, "Tape", Vector3.new(len, 0.28, 0.03), cf, C(178, 178, 172), M.Plastic)
end

local function cardboard(parent, cf: CFrame, w, h, text, rng)
	local p = box(parent, "Cardboard", Vector3.new(w, h, 0.06), cf * CFrame.Angles(0, 0, rng:NextNumber(-0.08, 0.08)), C(178, 138, 90), M.Cardboard)
	if text then
		Kit.text(p, text, { font = F.PermanentMarker, color = C(35, 30, 30), rot = rng:NextNumber(-5, 5), pad = 0.3 })
	end
	for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		tape(parent, p.CFrame * CFrame.new(s[1] * w / 2, s[2] * h / 2, -0.05) * CFrame.Angles(0, 0, s[1] * s[2] * 0.75), 1)
	end
	return p
end

local function note(parent, cf: CFrame, w, h, text, bg, fg, font, rng)
	local p = box(parent, "Note", Vector3.new(w, h, 0.03), cf * CFrame.Angles(0, 0, rng:NextNumber(-0.1, 0.1)), bg)
	Kit.text(p, text, { font = font or F.PermanentMarker, color = fg, pad = 0.18 })
	box(parent, "Tape", Vector3.new(0.6, 0.22, 0.02), p.CFrame * CFrame.new(0, h / 2, -0.025), C(240, 235, 205), nil, { Transparency = 0.25 })
	return p
end

-- Framed picture: frame + canvas + optional text; returns canvas.
local function picture(parent, cf: CFrame, w, h, frameColor, frameMat, canvas, text, textColor, font)
	Kit.frame(parent, "PictureFrame", cf * CFrame.new(0, 0, -0.05), w, h, 0.18, 0.18, frameColor, frameMat)
	local p = box(parent, "Canvas", Vector3.new(w, h, 0.06), cf, canvas, M.SmoothPlastic)
	if text then
		Kit.text(p, text, { color = textColor, font = font, pad = 0.16 })
	end
	return p
end

local function lightShaft(parent, from: Vector3, to: Vector3, color: Color3, transparency: number, motes: boolean)
	strip(parent, "LightShaft", 5.6, 4.2, from, to, color, M.Neon, nil, { Transparency = transparency, CastShadow = false, CanQuery = false })
	if motes then
		local a = Kit.anchor(parent, "Motes", (from + to) / 2, Vector3.new(3, 3.5, 5))
		Kit.emitter(a, {
			Texture = Kit.SPARKLE, Color = ColorSequence.new(C(255, 245, 220)), Size = NumberSequence.new(0.07), Rate = 10,
			Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.05, 0.25), SpreadAngle = Vector2.new(180, 180),
			LightEmission = 1, LightInfluence = 0, Transparency = Kit.seq(0, 1, 0.3, 0.2, 0.7, 0.2, 1, 1),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
end

local function flies(parent, pos: Vector3, rate: number)
	local a = Kit.anchor(parent, "Flies", pos, Vector3.new(2.4, 1.4, 2.4))
	Kit.emitter(a, {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(C(15, 15, 15)), Size = NumberSequence.new(0.16), Rate = rate,
		Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(1.5, 3), SpreadAngle = Vector2.new(180, 180), Drag = 1.2,
		RotSpeed = NumberRange.new(-400, 400), LightEmission = 0, LightInfluence = 0, Transparency = Kit.seq(0, 1, 0.1, 0, 0.9, 0, 1, 1),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
end

-- Ceiling fill light (mostly out of view; its light is what matters).
local function ceilingPanel(parent, pos: Vector3, size: Vector3, color: Color3, lightColor: Color3, range, brightness)
	local p = box(parent, "CeilingLight", size, CFrame.new(pos), color, M.Neon, { CastShadow = false })
	return p, Kit.light(p, "SurfaceLight", lightColor, range, brightness, { Face = Enum.NormalId.Bottom, Angle = 120 })
end

local function bottles(parent, cf: CFrame, width, n, palette, rng, capColor)
	for k = 1, n do
		local d, h = rng:NextNumber(0.3, 0.48), rng:NextNumber(0.55, 1.0)
		local x = -width / 2 + (k - 0.5) * width / n
		local c = palette[rng:NextInteger(1, #palette)]
		local glass = c == "amber"
		local color = if glass then C(190, 115, 45) else c
		cyl(parent, "Bottle", d, h, cf * CFrame.new(x, h / 2, 0), color, if glass then M.Glass else M.SmoothPlastic, if glass then { Transparency = 0.2 } else nil)
		cyl(parent, "Cap", d * 0.55, 0.18, cf * CFrame.new(x, h + 0.09, 0), capColor or BLACK, M.Metal)
	end
end

----------------------------------------------------------------------------------------------------
-- Tier 1: The Dump

local function dressDump(d, ctx)
	local S = ctx.style
	local wall = S.upper[1]
	-- rusty pipe along the mirror wall with couplings and rust streaks
	rod(d, "Pipe", 0.38, Vector3.new(-ROOM.x, 13.7, ROOM.zMax - 0.4), Vector3.new(ROOM.x, 13.7, ROOM.zMax - 0.4), C(125, 100, 80), M.CorrodedMetal)
	for x = -30, 30, 8.5 do
		rod(d, "Coupling", 0.55, Vector3.new(x - 0.25, 13.7, ROOM.zMax - 0.4), Vector3.new(x + 0.25, 13.7, ROOM.zMax - 0.4), C(110, 85, 65), M.CorrodedMetal)
		box(d, "PipeBracket", Vector3.new(0.15, 0.9, 0.5), CFrame.new(x + 1, 13.5, ROOM.zMax - 0.25), C(90, 80, 70), M.Metal)
		box(d, "Rust", Vector3.new(0.3, 2.2, 0.02), CFrame.new(x, 12.4, ROOM.zMax - 0.02), C(140, 85, 45), nil, { Transparency = 0.5 })
	end

	for i, cx in BAYS do
		local rng = Random.new(100 + i)
		-- front view: tube light over the mirror, peeling paint, stains, a stopped calendar
		local cf = Kit.mirrorCF(cx, 10.9, 0.3)
		box(d, "TubeHousing", Vector3.new(5, 0.35, 0.45), cf * CFrame.new(0, 0.1, 0.05), C(205, 198, 170), M.Plastic)
		local dead = i == 3
		local tube = box(d, "Tube", Vector3.new(4.6, 0.2, 0.2), cf * CFrame.new(0, -0.14, -0.15), if dead then C(120, 120, 108) else C(225, 255, 210), if dead then M.SmoothPlastic else M.Neon)
		if not dead then
			local l = Kit.light(tube, "SurfaceLight", C(255, 240, 205), 14, 0.9, { Face = Enum.NormalId.Front, Angle = 130 })
			if i == 1 then
				ctx.flicker(tube, l, C(110, 118, 100))
			end
		end
		-- somebody tried: party bulbs on a wire and a note to self
		local prev
		for k = 0, 10 do
			local u = k / 10
			local p = Kit.mirrorCF(cx - 7 + 14 * u, 8.3 - 1.1 * (1 - (2 * u - 1) ^ 2), 0.9)
			ball(d, "PartyBulb", Vector3.one * 0.4, p * CFrame.new(0, -0.24, 0), ({ C(255, 110, 100), C(255, 214, 90), C(110, 210, 190), C(255, 150, 210) })[k % 4 + 1], M.Neon)
			if prev then
				rod(d, "PartyWire", 0.05, prev, p.Position, C(70, 55, 50), M.Plastic)
			end
			prev = p.Position
		end
		note(d, Kit.mirrorCF(cx + 5.4, 6, 0.05), 2.2, 1.5, "YOU GOT\nTHIS!!", C(255, 176, 200), C(120, 30, 70), F.PermanentMarker, rng)
		peel(d, Kit.mirrorCF(cx - 5.8, 9.6, 0), 2.6, 2.2, wall, rng)
		peel(d, Kit.mirrorCF(cx + 6.4, 6.6, 0), 1.6, 1.5, wall, rng)
		stain(d, Kit.mirrorCF(cx + 3.6, 12.8, 0), 2.2, C(150, 120, 70), rng)
		local cal = note(d, Kit.mirrorCF(cx - 6.2, 5.6, 0.03), 1.8, 2.3, "\n\nJAN\n1998", C(245, 240, 225), C(40, 40, 40), F.SpecialElite, rng)
		box(d, "CalendarTop", Vector3.new(1.8, 0.6, 0.04), cal.CFrame * CFrame.new(0, 0.85, -0.02), C(200, 50, 50))
		-- the chair: duct-taped arm and stuffing poking out (on the swivel so it spins along)
		local ch = ctx.chairs[i]
		for _, z in { -0.1, 0.6 } do
			box(ch.swivel, "Tape", Vector3.new(0.56, 0.41, 0.32), ch.floor * CFrame.new(-1.65, 2.9, z), C(178, 178, 172), M.Plastic)
		end
		ball(ch.swivel, "Stuffing", Vector3.new(0.45, 0.3, 0.35), ch.floor * CFrame.new(1.65, 3.1, -0.55), C(245, 240, 225), M.Fabric)
		ball(ch.swivel, "Stuffing", Vector3.new(0.5, 0.25, 0.3), ch.floor * CFrame.new(0.6, 2.2, -1.05), C(245, 240, 225), M.Fabric)
		-- ceiling fill tubes over the back views (bay 3's hangs crooked off one chain)
		local tilt = if i == 3 then 0.12 else 0
		local fix = CFrame.new(cx, if i == 3 then 14.2 else 14.75, -12) * CFrame.Angles(0, 0, tilt)
		box(d, "TubeHousing", Vector3.new(5, 0.3, 1.3), fix, C(205, 198, 170), M.Plastic)
		for _, z in { -0.3, 0.3 } do
			local deadTube = i == 2 and z > 0
			box(d, "Tube", Vector3.new(4.6, 0.22, 0.22), fix * CFrame.new(0, -0.22, z), if deadTube then C(110, 110, 100) else C(225, 255, 210), if deadTube then M.SmoothPlastic else M.Neon)
		end
		Kit.light(box(d, "TubeLight", Vector3.new(4, 0.05, 1), fix * CFrame.new(0, -0.35, 0), C(0, 0, 0), nil, { Transparency = 1 }), "SurfaceLight", C(255, 240, 210), 22, if i == 2 then 0.7 else 1.1, { Face = Enum.NormalId.Bottom, Angle = 120 })
		if i == 3 then
			rod(d, "Chain", 0.06, (fix * CFrame.new(-2.3, 0.15, 0)).Position, Vector3.new(cx - 2.3, ROOM.h, -12), C(90, 90, 90), M.Metal)
		end
	end

	-- the leak (bay 1, front view): ceiling stain, sagging tile, drip into a bucket, wet floor sign, puddle
	local lx, lz = 3.6, 6.6
	for k = 0, 2 do
		cyl(d, "CeilingStain", 3.2 - k * 0.9, 0.02, CFrame.new(lx + k * 0.15, ROOM.h - 0.01 - k * 0.005, lz), C(150, 125, 80):Lerp(C(90, 70, 40), k * 0.3), nil, { Transparency = 0.35 })
	end
	box(d, "SaggingTile", Vector3.new(3, 0.12, 3), CFrame.new(lx + 3, ROOM.h - 0.35, lz + 1) * CFrame.Angles(0.05, 0, 0.2), C(190, 180, 150), M.Plaster)
	local drip = Kit.anchor(d, "Leak", Vector3.new(lx, ROOM.h - 0.1, lz))
	Kit.emitter(drip, {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(C(160, 210, 255)), Size = NumberSequence.new(0.2), Rate = 1.3,
		Lifetime = NumberRange.new(0.82), Speed = NumberRange.new(0), Acceleration = Vector3.new(0, -40, 0),
		EmissionDirection = Enum.NormalId.Bottom, LightEmission = 0.4, LightInfluence = 0.5, Squash = NumberSequence.new(-1.5),
	})
	local bucket = CFrame.new(lx, 0, lz)
	cyl(d, "Bucket", 1.3, 1.2, bucket * CFrame.new(0, 0.6, 0), C(160, 165, 168), M.Metal)
	cyl(d, "BucketRim", 1.42, 0.1, bucket * CFrame.new(0, 1.2, 0), C(185, 190, 192), M.Metal)
	cyl(d, "BucketWater", 1.2, 0.05, bucket * CFrame.new(0, 1.05, 0), C(120, 170, 200), M.Glass, { Transparency = 0.2 })
	local h1, h2, h3 = bucket * Vector3.new(-0.7, 1.15, 0), bucket * Vector3.new(0, 1.9, 0.1), bucket * Vector3.new(0.7, 1.15, 0)
	rod(d, "Handle", 0.06, h1, h2, C(120, 120, 120), M.Metal)
	rod(d, "Handle", 0.06, h2, h3, C(120, 120, 120), M.Metal)
	cyl(d, "Puddle", 2.4, 0.03, CFrame.new(lx - 1.1, 0.015, lz + 0.8), C(140, 175, 200), M.Glass, { Transparency = 0.35, Reflectance = 0.3 })
	local signCF = CFrame.new(6.2, 0, 5.8) * CFrame.Angles(0, 0.35, 0)
	for _, s in { -1, 1 } do
		local panel = box(d, "WetFloorSign", Vector3.new(1.1, 2, 0.06), signCF * CFrame.new(0, 1, s * 0.25) * CFrame.Angles(s * 0.24, 0, 0) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0), C(250, 205, 40))
		Kit.text(panel, "CAUTION\nWET FLOOR\n(always)", { color = BLACK, font = F.GothamBlack, pad = 0.2 })
	end

	-- side surfaces: cardboard over holes and notes on the partitions; boarded or grimy windows outside
	local notes = { "HAIRCUTS $5\nslaps extra", "NO REFUNDS\nNO REGRETS", "DO NOT\nFEED THE\nFLIES", "WIFI: none\nPASSWORD:\nalso none" }
	local k = 0
	for _, s in SIDES do
		local rng = Random.new(200 + s.i * 3 + s.dir)
		if not s.wall then
			k += 1
			cardboard(d, Kit.sideCF(s.i, s.dir, 3, 3.4, 0.05), 3, 2.2, if k % 2 == 0 then "HOLE\n(dont ask)" else nil, rng)
			note(d, Kit.sideCF(s.i, s.dir, 0, 5.5, 0.04), 2.2, 1.5, notes[k], C(250, 246, 228), C(195, 40, 40), F.PermanentMarker, rng)
			stain(d, Kit.sideCF(s.i, s.dir, 4.6, 6.2, 0.01), 1.4, C(140, 110, 70), rng)
		else
			local w = Kit.sideCF(s.i, s.dir, 2, 7.5, 0.15)
			if s.dir < 0 then -- boarded up
				cardboard(d, w * CFrame.new(-1.4, 0.3, 0), 3, 3.6, "BROKEN", rng)
				for _, a in { 0.55, -0.55 } do
					box(d, "Plank", Vector3.new(7.4, 0.6, 0.15), w * CFrame.new(0, 0, -0.12) * CFrame.Angles(0, 0, a), C(165, 135, 95), M.WoodPlanks)
				end
			else -- grimy with a crooked blind
				blob(d, "Grime", w * CFrame.new(0, -0.6, -0.02), 5.6, 3, C(120, 115, 85), nil, rng, 0.5)
				for n = 0, 5 do
					box(d, "BlindSlat", Vector3.new(6.2, 0.1, 0.35), w * CFrame.new(0, 2.1 - n * 0.22, -0.2) * CFrame.Angles(0.4, 0, if n == 3 then 0.25 elseif n == 4 then -0.18 else 0), C(220, 210, 175))
				end
				note(d, w * CFrame.new(1.6, -0.9, -0.06), 1.6, 1.1, "SALE?", C(255, 240, 120), C(200, 40, 40), F.PermanentMarker, rng)
				Kit.plant(d, (w * CFrame.new(-1.8, -2.4, -0.3)).Position, 0.45, C(170, 100, 70), M.Plastic, "dead")
			end
			peel(d, Kit.sideCF(s.i, s.dir, -2.6, 2.4, 0), 2, 1.6, S.lower[1], rng)
			-- dusty sunbeam through the window
			lightShaft(d, (w * CFrame.new(0, 0, -0.3)).Position, Vector3.new(Kit.side(s.i, s.dir).x - s.dir * 8, 0.3, 3), C(255, 240, 200), 0.95, true)
		end
	end

	-- back view: hand-painted sign, OPEN-ish, saggy sofa, CRT, vending machine, overflowing trash
	local rng = Random.new(300)
	local sign = box(d, "HandSign", Vector3.new(10, 2.3, 0.2), Kit.frontCF(0, 12.5, 0.25) * CFrame.Angles(0, 0, 0.05), C(222, 205, 160), M.WoodPlanks)
	Kit.text(sign, "FLOPPY SALON", { font = F.PermanentMarker, color = C(185, 40, 40), ppS = 30, pad = 0.12, rot = -1 })
	for _, x in { -4.2, 4.2 } do
		local nail = Kit.frontCF(x * 0.6, 14.2, 0.2).Position
		rod(d, "String", 0.05, nail, (sign.CFrame * CFrame.new(x, 1.1, 0)).Position, C(90, 80, 60))
		ball(d, "Nail", 0.15, nail, C(90, 90, 90), M.Metal)
	end
	local sub = box(d, "HandSign", Vector3.new(4.4, 0.8, 0.12), Kit.frontCF(2.6, 11.15, 0.6) * CFrame.Angles(0, 0, -0.09), C(205, 190, 150), M.WoodPlanks)
	Kit.text(sub, "cheap cuts. maybe good.", { font = F.PermanentMarker, color = C(40, 40, 40), pad = 0.15 })
	local open = box(d, "OpenSign", Vector3.new(1.8, 1, 0.05), Kit.frontCF(1.5, 6.6, 0.26) * CFrame.Angles(0, 0, 0.12), C(178, 138, 90), M.Cardboard)
	Kit.text(open, "OPEN\n(ish)", { font = F.PermanentMarker, color = C(30, 30, 30), pad = 0.15 })
	peel(d, Kit.frontCF(-5, 7.4, 0), 2.2, 2.6, wall, rng)
	peel(d, Kit.frontCF(10.5, 9.5, 0), 3, 2, wall, rng)
	peel(d, Kit.frontCF(-22, 4.6, 0), 2.4, 1.8, wall, rng)
	stain(d, Kit.frontCF(-6.5, 13.4, 0), 2.6, C(150, 120, 70), rng)
	stain(d, Kit.frontCF(21, 13, 0), 2, C(150, 120, 70), rng)

	-- saggy sofa (+Z = seat front)
	local sf = frontF(-10, -18)
	local fab = C(165, 105, 70)
	box(d, "Sofa", Vector3.new(7, 1, 2.6), sf * CFrame.new(0, 0.9, 0), fab, M.Fabric)
	box(d, "Cushion", Vector3.new(3.3, 0.5, 2.3), sf * CFrame.new(-1.7, 1.62, 0.1), fab:Lerp(WHITE, 0.08), M.Fabric)
	box(d, "Cushion", Vector3.new(3.3, 0.5, 2.3), sf * CFrame.new(1.7, 1.42, 0.1) * CFrame.Angles(0.14, 0, 0.07), fab:Lerp(C(0, 0, 0), 0.08), M.Fabric)
	box(d, "SofaBack", Vector3.new(7, 2.3, 0.8), sf * CFrame.new(0, 2.3, -1.05) * CFrame.Angles(-0.08, 0, 0), fab:Lerp(C(0, 0, 0), 0.05), M.Fabric)
	for _, sx in { -1, 1 } do
		box(d, "SofaArm", Vector3.new(0.8, 1.9, 2.6), sf * CFrame.new(sx * 3.9, 1.35, 0), fab, M.Fabric)
		for _, sz in { -1, 1 } do
			cyl(d, "SofaLeg", 0.25, 0.4, sf * CFrame.new(sx * 3.9, 0.2, sz * 1.1), C(60, 45, 35), M.Wood)
		end
	end
	for _, a in { 0.7, -0.7 } do
		tape(d, sf * CFrame.new(-3.9, 1.6, 1.32) * CFrame.Angles(0, 0, a), 1.2)
	end
	for n = 0, 2 do
		disc(d, "Spring", 0.4, 0.06, sf * CFrame.new(2.5, 1.75 + n * 0.14, 0.6) * CFrame.Angles(math.pi / 2, 0, 0.2), C(150, 150, 150), M.Metal)
	end
	for n = 0, 2 do
		ball(d, "Stuffing", 0.35 + n * 0.08, sf * Vector3.new(-0.2 + n * 0.25, 1.85, 0.9), C(245, 240, 225), M.Fabric)
	end
	-- folding table with a pizza box and magazines
	local tf = sf * CFrame.new(0, 0, 3)
	box(d, "Table", Vector3.new(2.6, 0.12, 1.5), tf * CFrame.new(0, 1.6, 0), C(215, 205, 175))
	for _, sx in { -1, 1 } do
		strip(d, "TableLeg", 0.12, 0.12, tf * Vector3.new(sx * 1.1, 1.55, -0.6), tf * Vector3.new(sx * 1.1, 0, 0.6), C(120, 120, 120), M.Metal, Vector3.xAxis)
		strip(d, "TableLeg", 0.12, 0.12, tf * Vector3.new(sx * 1.1, 1.55, 0.6), tf * Vector3.new(sx * 1.1, 0, -0.6), C(120, 120, 120), M.Metal, Vector3.xAxis)
	end
	box(d, "PizzaBox", Vector3.new(1.4, 0.16, 1.4), tf * CFrame.new(-0.4, 1.74, 0) * CFrame.Angles(0, 0.2, 0), C(200, 160, 110), M.Cardboard)
	box(d, "PizzaLid", Vector3.new(1.4, 0.05, 1.4), tf * CFrame.new(-0.4, 1.82, -0.68) * CFrame.Angles(0, 0.2, 0) * CFrame.Angles(1.2, 0, 0) * CFrame.new(0, 0, -0.7), C(205, 165, 115), M.Cardboard)
	wedge(d, "PizzaSlice", Vector3.new(0.05, 0.1, 0.55), tf * CFrame.new(-0.35, 1.85, 0.1) * CFrame.Angles(0, 0.9, math.pi / 2), C(240, 190, 80))
	for n = 0, 2 do
		box(d, "Magazine", Vector3.new(0.9, 0.06, 1.2), tf * CFrame.new(0.75, 1.69 + n * 0.06, 0.05) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0), ({ C(220, 80, 90), C(80, 150, 220), C(240, 210, 80) })[n + 1])
	end
	flies(d, tf * Vector3.new(-0.4, 2.8, 0), 4)
	-- plastic lawn chair
	local lc = frontF(-16.4, -18.2) * CFrame.Angles(0, 0.4, 0)
	box(d, "LawnChair", Vector3.new(1.6, 0.12, 1.5), lc * CFrame.new(0, 1.5, 0), C(236, 236, 226))
	box(d, "LawnChair", Vector3.new(1.6, 1.5, 0.12), lc * CFrame.new(0, 2.3, -0.75) * CFrame.Angles(-0.15, 0, 0), C(236, 236, 226))
	for _, p in { { -0.7, -0.6 }, { 0.7, -0.6 }, { -0.7, 0.6 }, { 0.7, 0.6 } } do
		rod(d, "LawnChairLeg", 0.12, lc * Vector3.new(p[1], 1.45, p[2]), lc * Vector3.new(p[1] * 1.1, 0, p[2] * 1.1), C(236, 236, 226))
	end
	-- CRT on a wall bracket above the sofa
	local tv = Kit.frontCF(-10, 8.6, 1.4) * CFrame.Angles(-0.12, 0, 0)
	box(d, "TVBracket", Vector3.new(0.3, 0.3, 1.2), Kit.frontCF(-10, 7.5, 0.6), C(70, 70, 70), M.Metal)
	box(d, "TV", Vector3.new(2.8, 2.2, 2), tv, C(178, 172, 155))
	local screen = box(d, "TVScreen", Vector3.new(2.1, 1.6, 0.05), tv * CFrame.new(-0.2, 0, -1.01), C(140, 160, 170), M.Neon)
	Kit.text(screen, "NO SIGNAL", { color = C(235, 240, 255), font = F.Arcade, light = 0, pad = 0.3 })
	for _, a in { -0.5, 0.5 } do
		rod(d, "Antenna", 0.05, tv * Vector3.new(0, 1.1, 0.2), tv * Vector3.new(a * 2.2, 2.9, 0.4), C(150, 150, 150), M.Metal)
	end
	-- vending machine (out of order)
	local vm = Kit.frontCF(16, 3.5, 1.05)
	box(d, "VendingMachine", Vector3.new(3.2, 7, 2), vm, C(170, 55, 50))
	box(d, "VendingGlass", Vector3.new(2.1, 4.6, 0.05), vm * CFrame.new(-0.45, 0.7, -1.02), C(40, 45, 50), M.Glass, { Transparency = 0.35 })
	for row = 0, 3 do
		box(d, "Shelf", Vector3.new(2, 0.06, 0.6), vm * CFrame.new(-0.45, -1.1 + row * 1.15, -0.75), C(150, 150, 150), M.Metal)
		for col = 0, 3 do
			if rng:NextNumber() > 0.25 then
				box(d, "Snack", Vector3.new(0.38, 0.55, 0.25), vm * CFrame.new(-1.15 + col * 0.47, -0.8 + row * 1.15, -0.75), ({ C(240, 200, 60), C(220, 60, 60), C(80, 160, 230), C(90, 190, 90) })[rng:NextInteger(1, 4)])
			end
		end
	end
	box(d, "CoinPanel", Vector3.new(0.7, 2.2, 0.05), vm * CFrame.new(1.1, 0.8, -1.02), C(50, 50, 55), M.Metal)
	ball(d, "Button", 0.18, vm * Vector3.new(1.1, 1.2, -1.05), C(240, 220, 80))
	ball(d, "Button", 0.18, vm * Vector3.new(1.1, 0.8, -1.05), C(240, 80, 80))
	local hdr = box(d, "VendingHeader", Vector3.new(3.2, 0.9, 0.08), vm * CFrame.new(0, 3.1, -1.03), C(235, 215, 185))
	Kit.text(hdr, "S  ACKS", { font = F.LuckiestGuy, color = C(170, 55, 50), pad = 0.2 })
	note(d, vm * CFrame.new(-0.45, 1.6, -1.07), 1.7, 1.2, "OUT OF\nORDER\n(since 2009)", C(250, 248, 235), C(30, 30, 30), F.PermanentMarker, rng)
	-- overflowing trash with flies, banana peel on the floor
	local tc = frontF(4.8, -18.6)
	cyl(d, "Trash", 1.6, 2.1, tc * CFrame.new(0, 1.05, 0), C(70, 82, 72), M.Metal)
	cyl(d, "TrashRim", 1.7, 0.12, tc * CFrame.new(0, 2.1, 0), C(85, 95, 85), M.Metal)
	for n = 1, 9 do
		local p = if n <= 6 then tc * Vector3.new(rng:NextNumber(-0.5, 0.5), 2.25 + rng:NextNumber(0, 0.4), rng:NextNumber(-0.5, 0.5))
			else tc * Vector3.new(rng:NextNumber(-1.5, 1.5), 0.22, rng:NextNumber(0.6, 1.6))
		ball(d, "PaperBall", rng:NextNumber(0.35, 0.55), p, C(240, 236, 222):Lerp(C(200, 190, 160), rng:NextNumber()), M.Fabric)
	end
	for n = 0, 2 do
		box(d, "BananaPeel", Vector3.new(0.18, 0.05, 0.6), tc * CFrame.new(1.2, 0.04, 1.2) * CFrame.Angles(0, n * 2.1, 0) * CFrame.new(0, 0, 0.25), C(240, 205, 60))
	end
	flies(d, tc * Vector3.new(0, 3, 0), 7)
	Kit.plant(d, Vector3.new(-31.5, 0, 6.5), 1.1, C(160, 95, 65), M.Plastic, "dead")

	-- fill: waiting area tube
	ceilingPanel(d, Vector3.new(-10, ROOM.h - 0.15, -16), Vector3.new(4.6, 0.2, 0.5), C(225, 255, 210), C(220, 250, 200), 18, 0.8)
end

----------------------------------------------------------------------------------------------------
-- Tier 2: Corner Shop

local function dressClean(d, ctx)
	local MINT, RED, OAK = C(110, 190, 175), C(205, 45, 55), C(214, 175, 130)
	local CHROME = C(210, 215, 220)
	-- barber pinstripe round the room
	for _, wl in { { Vector3.new(ROOM.x * 2, 0.25, 0.1), Vector3.new(0, 11.2, ROOM.zMax - 0.05) }, { Vector3.new(ROOM.x * 2, 0.25, 0.1), Vector3.new(0, 11.2, ROOM.zMin + 0.05) },
		{ Vector3.new(0.1, 0.25, ROOM.zMax - ROOM.zMin), Vector3.new(-ROOM.x + 0.05, 11.2, -5) }, { Vector3.new(0.1, 0.25, ROOM.zMax - ROOM.zMin), Vector3.new(ROOM.x - 0.05, 11.2, -5) } } do
		box(d, "Pinstripe", wl[1], CFrame.new(wl[2]), RED)
	end
	local extras = { "clock", "licence", "prices" }
	for i, cx in BAYS do
		local rng = Random.new(400 + i)
		-- front view: shelves with products left of the mirror, one wall piece right of it
		for n, y in { 8.4, 6.5 } do
			local sh = Kit.mirrorCF(cx - 5.8, y, 0.4)
			box(d, "Shelf", Vector3.new(2.8, 0.15, 0.8), sh, WHITE)
			if n == 1 then
				bottles(d, sh * CFrame.new(0, 0.075, 0), 2.4, 4, { MINT, RED, WHITE, C(250, 210, 90) }, rng, CHROME)
			else
				for k, p in { { -0.6, 0.3 }, { 0, 0.3 }, { -0.3, 0.78 } } do
					rod(d, "Towel", 0.48, (sh * CFrame.new(p[1] - 0.45, p[2], 0)).Position, (sh * CFrame.new(p[1] + 0.45, p[2], 0)).Position, if k == 2 then MINT else WHITE, M.SmoothPlastic)
				end
				Kit.plant(d, (sh * CFrame.new(0.85, 0.07, 0)).Position, 0.32, WHITE, nil, nil, C(80, 170, 90))
			end
		end
		local kind = extras[i]
		local wcf = Kit.mirrorCF(cx + 6.3, 6.8, 0.1)
		if kind == "clock" then
			disc(d, "Clock", 1.9, 0.15, wcf, WHITE)
			disc(d, "ClockRim", 2.1, 0.1, wcf * CFrame.new(0, 0, 0.05), RED)
			box(d, "ClockHand", Vector3.new(0.08, 0.7, 0.03), wcf * CFrame.new(0, 0, -0.1) * CFrame.Angles(0, 0, 0.5) * CFrame.new(0, 0.3, 0), BLACK)
			box(d, "ClockHand", Vector3.new(0.06, 0.9, 0.03), wcf * CFrame.new(0, 0, -0.11) * CFrame.Angles(0, 0, -2.2) * CFrame.new(0, 0.4, 0), BLACK)
		elseif kind == "licence" then
			picture(d, wcf, 1.8, 1.4, C(200, 165, 80), M.Wood, C(250, 246, 232), "LICENSED\nHAIR PERSON\n(recently)", C(60, 50, 40), F.Garamond)
		else
			picture(d, wcf, 2.2, 2.6, OAK, M.Wood, C(40, 45, 50), "PRICE LIST\nBuzz $5\nFade $8\nMohawk $12\nSlap: priceless", WHITE, F.PatrickHand)
		end
		-- fill panels
		ceilingPanel(d, Vector3.new(cx, ROOM.h - 0.08, -12), Vector3.new(3.5, 0.1, 3.5), C(255, 252, 245), C(255, 248, 238), 22, 1.1)
		ceilingPanel(d, Vector3.new(cx, ROOM.h - 0.08, 5), Vector3.new(3.5, 0.1, 3.5), C(255, 252, 245), C(255, 248, 238), 18, 0.8)
	end

	-- two-tone partitions: mint lower band with a red rail
	for _, px in Kit.PARTITIONS do
		for _, s in { -1, 1 } do
			local x = px + s * (Kit.PARTITION_T / 2 + 0.03)
			box(d, "PartitionBand", Vector3.new(0.05, 3.4, 19), CFrame.new(x, 1.7, 0.5), MINT)
			box(d, "PartitionRail", Vector3.new(0.12, 0.2, 19), CFrame.new(x + s * 0.04, 3.45, 0.5), RED)
		end
	end
	-- side surfaces: style guide poster / towel hooks; blinds and sill plants on windows
	local k = 0
	for _, s in SIDES do
		if not s.wall then
			k += 1
			if k % 2 == 1 then
				local pcf = Kit.sideCF(s.i, s.dir, 2, 4.6, 0.12)
				local canvas = picture(d, pcf, 3.4, 2.5, WHITE, nil, C(250, 250, 246), nil)
				local band = box(d, "PosterBand", Vector3.new(3.4, 0.6, 0.03), pcf * CFrame.new(0, 0.95, -0.04), MINT)
				Kit.text(band, "STYLE GUIDE", { color = WHITE, pad = 0.15 })
				local body = box(d, "PosterText", Vector3.new(3.2, 1.7, 0.02), pcf * CFrame.new(0, -0.3, -0.04), C(250, 250, 246))
				Kit.text(body, "Buzz  ·  Taper  ·  Low Fade\nHigh Fade  ·  Mohawk", { color = C(60, 60, 70), font = F.GothamBold, pad = 0.15 })
				local _ = canvas
			else
				local rcf = Kit.sideCF(s.i, s.dir, 2, 5.4, 0.15)
				box(d, "HookRail", Vector3.new(3.6, 0.3, 0.2), rcf, OAK, M.Wood)
				for n = 0, 3 do
					ball(d, "Hook", 0.2, (rcf * CFrame.new(-1.35 + n * 0.9, 0, -0.2)).Position, CHROME, M.Metal)
				end
				for n, c in { WHITE, MINT, RED } do
					box(d, "Towel", Vector3.new(0.8, 1.7, 0.08), rcf * CFrame.new(-1.35 + n * 0.9, -0.9, -0.2) * CFrame.Angles(0, 0, (n - 2) * 0.05), c, M.SmoothPlastic)
				end
			end
		end
	end
	for _, side in { -1, 1 } do
		for _, z in { -12, 2 } do
			local w = Kit.facing(Vector3.new(side * ROOM.x, 7.5, z), Vector3.new(-side, 0, 0))
			box(d, "BlindRail", Vector3.new(6.4, 0.25, 0.3), w * CFrame.new(0, 2.35, -0.25), WHITE)
			for n = 0, 6 do
				box(d, "BlindSlat", Vector3.new(6.2, 0.08, 0.32), w * CFrame.new(0, 2.05 - n * 0.2, -0.25) * CFrame.Angles(0.45, 0, 0), C(248, 248, 244))
			end
			Kit.plant(d, (w * CFrame.new(1.8, -2.35, -0.35)).Position, 0.4, WHITE, nil, nil, C(80, 170, 90))
		end
	end

	-- back view: sign with goosenecks, barber pole, waiting bench and posters, reception, doormat
	local sign = box(d, "Sign", Vector3.new(10, 2.3, 0.25), Kit.frontCF(0, 12.5, 0.2), MINT)
	Kit.frame(d, "SignFrame", Kit.frontCF(0, 12.5, 0.25), 10, 2.3, 0.15, 0.1, WHITE)
	Kit.text(sign, "Floppy Salon", { color = WHITE, ppS = 30, pad = 0.15, stroke = C(60, 120, 110) })
	local sub = box(d, "SignSub", Vector3.new(4.4, 0.55, 0.1), Kit.frontCF(0, 11.05, 0.25), WHITE)
	Kit.text(sub, "BARBER  ·  BEAUTY", { color = C(60, 120, 110), font = F.GothamBold, pad = 0.15 })
	for _, x in { -3.5, 3.5 } do
		local base = Kit.frontCF(x, 14.2, 0).Position
		local tip = Kit.frontCF(x, 14.3, 1.3).Position
		rod(d, "Gooseneck", 0.1, base, tip, BLACK, M.Metal)
		local head = cyl(d, "LampHead", 0.5, 0.4, CFrame.new(tip - Vector3.new(0, 0.15, 0)), BLACK, M.Metal)
		Kit.light(head, "SpotLight", C(255, 245, 225), 8, 2, { Face = Enum.NormalId.Left, Angle = 70 })
	end
	-- barber pole (stacked tilted bands in a glass tube read as the spiral)
	local pole = Kit.frontCF(4.4, 6.4, 0.7)
	box(d, "PoleBracket", Vector3.new(0.5, 4.2, 0.4), Kit.frontCF(4.4, 6.4, 0.2), CHROME, M.Metal)
	local bandColors = { RED, WHITE, C(40, 90, 200), WHITE }
	for n = 0, 11 do
		disc(d, "PoleBand", 0.75, 0.28, pole * CFrame.new(0, -1.55 + n * 0.28, 0) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, 0.35, 0), bandColors[n % 4 + 1])
	end
	cyl(d, "PoleGlass", 0.9, 3.5, pole, C(230, 245, 255), M.Glass, { Transparency = 0.75, CastShadow = false })
	for _, s in { -1, 1 } do
		cyl(d, "PoleCap", 1, 0.3, pole * CFrame.new(0, s * 1.9, 0), CHROME, M.Metal)
		ball(d, "PoleKnob", 0.55, pole * Vector3.new(0, s * 2.2, 0), CHROME, M.Metal)
	end
	-- waiting bench
	local wb = frontF(-10, -18.4)
	box(d, "BenchSeat", Vector3.new(7, 0.4, 2.2), wb * CFrame.new(0, 1.6, 0), OAK, M.Wood)
	for _, sx in { -1, 1 } do
		box(d, "BenchEnd", Vector3.new(0.4, 1.6, 2.2), wb * CFrame.new(sx * 3.3, 0.8, 0), WHITE)
	end
	for n = -1, 1 do
		box(d, "Cushion", Vector3.new(2.2, 0.35, 2), wb * CFrame.new(n * 2.3, 1.97, 0.05), MINT, M.SmoothPlastic)
		box(d, "Cushion", Vector3.new(2.2, 1.4, 0.4), wb * CFrame.new(n * 2.3, 2.9, -0.9) * CFrame.Angles(-0.1, 0, 0), MINT:Lerp(WHITE, 0.15), M.SmoothPlastic)
	end
	local st = wb * CFrame.new(5, 0, 0.2)
	cyl(d, "SideTable", 1.6, 0.12, st * CFrame.new(0, 2, 0), OAK, M.Wood)
	cyl(d, "SideTableLeg", 0.25, 2, st * CFrame.new(0, 1, 0), WHITE)
	box(d, "Magazine", Vector3.new(0.9, 0.08, 1.2), st * CFrame.new(-0.2, 2.1, 0) * CFrame.Angles(0, 0.3, 0), RED)
	Kit.plant(d, st * Vector3.new(0.35, 2.06, 0.2), 0.3, MINT, nil, nil, C(80, 170, 90))
	for n, spec in { { MINT, "THE FADE" }, { RED, "THE MOHAWK" }, { C(250, 205, 70), "THE CURTAINS" } } do
		picture(d, Kit.frontCF(-12.6 + (n - 1) * 2.6, 7.6, 0.1), 2, 2.6, WHITE, nil, spec[1], spec[2], WHITE, F.FredokaOne)
	end
	-- reception desk
	local rd = frontF(15, -17.4)
	box(d, "Desk", Vector3.new(6, 3.4, 1.8), rd * CFrame.new(0, 1.7, 0), WHITE)
	box(d, "DeskTop", Vector3.new(6.4, 0.2, 2.2), rd * CFrame.new(0, 3.5, 0), OAK, M.Wood)
	local band = box(d, "DeskBand", Vector3.new(6.02, 0.6, 0.05), rd * CFrame.new(0, 2.5, 0.9), MINT)
	Kit.text(band, "RECEPTION", { face = Enum.NormalId.Back, color = WHITE, font = F.GothamBold, pad = 0.2 })
	ball(d, "Bell", Vector3.new(0.5, 0.35, 0.5), rd * Vector3.new(1.8, 3.65, 0.3), C(220, 180, 70), M.Metal)
	for _, s in { -1, 1 } do
		box(d, "BookPage", Vector3.new(0.6, 0.04, 0.8), rd * CFrame.new(-0.8 + s * 0.3, 3.63, 0.2) * CFrame.Angles(0, 0, -s * 0.1), C(252, 250, 240))
	end
	Kit.plant(d, rd * Vector3.new(-2.4, 3.6, -0.2), 0.3, RED, nil, "snake", C(90, 160, 90))
	local cork = box(d, "Corkboard", Vector3.new(3, 2, 0.1), Kit.frontCF(15, 7.4, 0.05), C(190, 150, 100), M.Fabric)
	Kit.frame(d, "CorkFrame", Kit.frontCF(15, 7.4, 0.08), 3, 2, 0.12, 0.12, OAK, M.Wood)
	local rng = Random.new(450)
	for n = 0, 3 do
		box(d, "PinNote", Vector3.new(0.6, 0.6, 0.02), cork.CFrame * CFrame.new(-1 + n * 0.65, rng:NextNumber(-0.4, 0.4), -0.06) * CFrame.Angles(0, 0, rng:NextNumber(-0.2, 0.2)), ({ C(255, 240, 120), C(255, 180, 200), C(170, 230, 255), C(190, 240, 170) })[n + 1])
	end
	local mat = box(d, "Doormat", Vector3.new(5, 0.06, 2.4), CFrame.new(0, 0.03, -18.6), C(70, 70, 75), M.Carpet)
	Kit.text(mat, "HELLO", { face = Enum.NormalId.Top, color = C(220, 220, 220), font = F.GothamBlack, pad = 0.3, rot = 180 })
	ceilingPanel(d, Vector3.new(-10, ROOM.h - 0.08, -17), Vector3.new(3.5, 0.1, 3.5), C(255, 252, 245), C(255, 248, 238), 18, 0.9)
end

----------------------------------------------------------------------------------------------------
-- Tier 3: Studio Salon

local function dressStylish(d, ctx)
	local S = ctx.style
	local BRASS, WALNUT, SLAT = C(196, 152, 86), C(70, 46, 32), C(120, 80, 52)
	local ROSE, SAGE, CREAM, TERRA = C(214, 150, 150), C(126, 148, 120), C(240, 230, 210), C(196, 110, 84)
	-- walnut slats on the mirror wall's lower band and on both faces of each partition
	for x = -ROOM.x + 0.4, ROOM.x - 0.4, 0.8 do
		box(d, "Slat", Vector3.new(0.35, S.dado - 0.75, 0.18), CFrame.new(x, 0.6 + (S.dado - 0.75) / 2, ROOM.zMax - 0.09), SLAT, M.Wood)
	end
	for _, px in Kit.PARTITIONS do
		for _, s in { -1, 1 } do
			for z = -8.7, 9.7, 0.8 do
				box(d, "Slat", Vector3.new(0.18, Kit.PARTITION_H - 0.3, 0.35), CFrame.new(px + s * (Kit.PARTITION_T / 2 + 0.09), Kit.PARTITION_H / 2, z), SLAT, M.Wood)
			end
		end
	end
	for i, cx in BAYS do
		local rng = Random.new(500 + i)
		-- front view: globe sconces either side of the arch mirror, art and a snake plant on the left
		for _, s in { -1, 1 } do
			local b = Kit.mirrorCF(cx + s * 3.8, 8.2, 0)
			disc(d, "SconcePlate", 0.55, 0.08, b * CFrame.new(0, 0, -0.04), BRASS, M.Metal)
			rod(d, "SconceArm", 0.1, b.Position, (b * CFrame.new(0, 0.2, -0.6)).Position, BRASS, M.Metal)
			local globe = ball(d, "Globe", 0.8, (b * CFrame.new(0, 0.55, -0.65)).Position, C(255, 222, 185), M.Neon)
			Kit.light(globe, "PointLight", C(255, 205, 160), 10, 0.7)
		end
		local art = picture(d, Kit.mirrorCF(cx - 6.4, 9.2, 0.1), 1.9, 2.6, BRASS, M.Metal, CREAM, nil)
		box(d, "ArtShape", Vector3.new(1.3, 1, 0.02), art.CFrame * CFrame.new(0, -0.6, -0.04), ({ TERRA, SAGE, ROSE })[i])
		disc(d, "ArtShape", 1.3, 0.02, art.CFrame * CFrame.new(0, -0.1, -0.045), ({ TERRA, SAGE, ROSE })[i])
		disc(d, "ArtDot", 0.45, 0.02, art.CFrame * CFrame.new(0.45, 0.85, -0.05), C(220, 170, 70))
		Kit.plant(d, Vector3.new(cx - 6.5, 0, 8.4), 1, TERRA, M.Plaster, "snake", C(70, 120, 70))
		-- back view: opal pendant (fill) and a macrame hanging plant
		local pp = Vector3.new(cx, 11.4, -12)
		rod(d, "PendantCord", 0.06, pp + Vector3.new(0, 0.7, 0), Vector3.new(cx, ROOM.h, -12), BLACK)
		cyl(d, "PendantCap", 0.5, 0.3, CFrame.new(pp + Vector3.new(0, 0.7, 0)), BRASS, M.Metal)
		local globe = ball(d, "PendantGlobe", 1.4, pp, C(255, 225, 190), M.Neon)
		Kit.light(globe, "PointLight", C(255, 210, 165), 22, 1.2)
		local hp = Vector3.new(cx - 6, 9.8, -13)
		for n = 0, 2 do
			local a = n / 3 * math.pi * 2
			rod(d, "Macrame", 0.05, hp + Vector3.new(math.cos(a) * 0.55, 0.45, math.sin(a) * 0.55), Vector3.new(hp.X, ROOM.h, hp.Z), C(225, 210, 180), M.Fabric)
		end
		cyl(d, "HangingPot", 1.2, 0.9, CFrame.new(hp), CREAM, M.Plaster)
		for n = 0, 2 do
			local a = n / 3 * math.pi * 2 + 0.5
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			for m = 0, 5 do
				ball(d, "Leaf", Vector3.new(0.45, 0.3, 0.45), hp + dir * (0.6 + m * 0.05) + Vector3.new(0, 0.4 - m * 0.55 - n * 0.2, 0), C(80, 150, 80):Lerp(C(150, 200, 100), (m % 2) * 0.3), M.Grass)
			end
		end
		-- downlight fill for the front view
		ceilingPanel(d, Vector3.new(cx, ROOM.h - 0.03, 5), Vector3.new(0.9, 0.06, 0.9), C(255, 235, 210), C(255, 220, 180), 18, 0.7)
		local _ = rng
	end

	-- side surfaces: round brass mirror with shelf / arch print; sheer curtains and trailing plants on windows
	local k = 0
	for _, s in SIDES do
		if not s.wall then
			k += 1
			if k % 2 == 1 then
				local m = Kit.sideCF(s.i, s.dir, 2, 5.2, 0.3)
				disc(d, "RoundMirrorFrame", 2.7, 0.12, m * CFrame.new(0, 0, 0.04), BRASS, M.Metal)
				disc(d, "RoundMirror", 2.4, 0.08, m * CFrame.new(0, 0, -0.03), C(118, 142, 158), M.SmoothPlastic, { Reflectance = 0.25 })
				local sh = Kit.sideCF(s.i, s.dir, 2, 3.4, 0.6)
				box(d, "Shelf", Vector3.new(2.8, 0.15, 0.7), sh, WALNUT, M.Wood)
				cyl(d, "Candle", 0.4, 0.5, sh * CFrame.new(-0.8, 0.32, 0), CREAM)
				ball(d, "Flame", Vector3.new(0.12, 0.22, 0.12), sh * Vector3.new(-0.8, 0.7, 0), C(255, 200, 120), M.Neon)
				Kit.plant(d, sh * Vector3.new(0.7, 0.07, 0), 0.32, TERRA, M.Plaster, nil, C(80, 150, 80))
			else
				local art = picture(d, Kit.sideCF(s.i, s.dir, 2, 4.6, 0.3), 2.2, 2.8, BLACK, M.Metal, CREAM, nil)
				box(d, "ArtShape", Vector3.new(1.4, 1.1, 0.02), art.CFrame * CFrame.new(-0.1, -0.55, -0.04), SAGE)
				disc(d, "ArtShape", 1.4, 0.02, art.CFrame * CFrame.new(-0.1, 0, -0.045), SAGE)
				disc(d, "ArtShape", 0.9, 0.02, art.CFrame * CFrame.new(0.45, 0.7, -0.05), TERRA)
			end
		end
	end
	for _, side in { -1, 1 } do
		for _, z in { -12, 2 } do
			local w = Kit.facing(Vector3.new(side * ROOM.x, 7.5, z), Vector3.new(-side, 0, 0))
			rod(d, "CurtainRod", 0.12, (w * CFrame.new(-4.2, 2.9, -0.5)).Position, (w * CFrame.new(4.2, 2.9, -0.5)).Position, BRASS, M.Metal)
			for _, sx in { -1, 1 } do
				for n = 0, 1 do
					box(d, "Sheer", Vector3.new(1.2, 10, 0.05), w * CFrame.new(sx * (3.3 + n * 0.45), -2.1, -0.45 - n * 0.08) * CFrame.Angles(0, sx * (n - 0.5) * 0.3, 0), C(250, 246, 238), M.Fabric, { Transparency = 0.35 })
				end
			end
			local pot = (w * CFrame.new(-1.6, -2.15, -0.35)).Position
			cyl(d, "Pot", 0.8, 0.6, CFrame.new(pot), TERRA, M.Plaster)
			for n = 0, 5 do
				ball(d, "Leaf", Vector3.new(0.4, 0.28, 0.4), pot + (w * CFrame.new(0.2 + n * 0.12, 0.3 - n * 0.42, -0.35 - n * 0.05)).Position - w.Position, C(80, 150, 80):Lerp(C(150, 200, 100), (n % 2) * 0.3), M.Grass)
			end
		end
	end

	-- back view: neon script sign, boucle sofa set with rug, arc lamp and art; product wall and fluted counter
	local neon = box(d, "NeonSign", Vector3.new(8, 2.4, 0.05), Kit.frontCF(0, 12.7, 0.3), WHITE, nil, { Transparency = 1 })
	Kit.text(neon, "floppy", { font = F.Kalam, color = C(255, 120, 175), light = 0, glow = 3, ppS = 30, pad = 0.05, stroke = C(255, 70, 140) })
	Kit.light(Kit.anchor(d, "NeonGlow", Kit.frontCF(0, 12.7, 1).Position), "PointLight", C(255, 110, 170), 10, 1.2)
	local sub = box(d, "SignSub", Vector3.new(5, 0.55, 0.05), Kit.frontCF(0, 11.25, 0.3), WHITE, nil, { Transparency = 1 })
	Kit.text(sub, "S T U D I O   S A L O N", { font = F.JosefinSans, color = C(150, 85, 60), light = 0.6, pad = 0.1 })
	for _, x in { -4.6, 4.6 } do
		Kit.plant(d, Vector3.new(x, 0, -18.8), 1, TERRA, M.Plaster, "snake", C(70, 120, 70))
	end
	local sf = frontF(-10, -18.2)
	local boucle = C(236, 228, 214)
	cyl(d, "Rug", 7.4, 0.04, sf * CFrame.new(0, 0.02, 2), TERRA, M.Carpet)
	cyl(d, "Rug", 5.6, 0.05, sf * CFrame.new(0, 0.025, 2), CREAM, M.Carpet)
	box(d, "Sofa", Vector3.new(6, 1.1, 2.4), sf * CFrame.new(0, 0.75, 0), boucle, M.Fabric)
	box(d, "SofaCushion", Vector3.new(6, 0.5, 2.2), sf * CFrame.new(0, 1.55, 0.1), boucle:Lerp(WHITE, 0.2), M.Fabric)
	box(d, "SofaBack", Vector3.new(6, 1.5, 0.8), sf * CFrame.new(0, 2.25, -0.85), boucle, M.Fabric)
	for _, sx in { -1, 1 } do
		cyl(d, "SofaEnd", 2.4, 1.1, sf * CFrame.new(sx * 3, 0.75, 0), boucle, M.Fabric)
		cyl(d, "SofaEnd", 2.2, 0.5, sf * CFrame.new(sx * 3, 1.55, 0.1), boucle:Lerp(WHITE, 0.2), M.Fabric)
		cyl(d, "SofaBackEnd", 0.8, 1.5, sf * CFrame.new(sx * 3, 2.25, -0.85), boucle, M.Fabric)
	end
	box(d, "Pillow", Vector3.new(1, 1, 0.3), sf * CFrame.new(-1.8, 2.1, -0.3) * CFrame.Angles(-0.2, 0.2, 0.1), ROSE, M.Fabric)
	box(d, "Pillow", Vector3.new(1, 1, 0.3), sf * CFrame.new(2, 2.1, -0.3) * CFrame.Angles(-0.2, -0.25, -0.12), SAGE, M.Fabric)
	local tbl = sf * CFrame.new(0, 0, 3)
	cyl(d, "CoffeeTable", 2.6, 0.45, tbl * CFrame.new(0, 1.15, 0), C(226, 206, 176), M.Limestone)
	cyl(d, "CoffeeTableBase", 1.2, 0.95, tbl * CFrame.new(0, 0.47, 0), C(210, 190, 160), M.Limestone)
	cyl(d, "Vase", 0.5, 0.9, tbl * CFrame.new(0.5, 1.82, 0), TERRA, M.Plaster)
	for n = 0, 4 do
		local tip = tbl * Vector3.new(0.5 + (n - 2) * 0.35, 3.6 + (n % 2) * 0.4, (n % 3 - 1) * 0.2)
		rod(d, "PampasStem", 0.05, tbl * Vector3.new(0.5, 2.2, 0), tip, C(200, 180, 140))
		ball(d, "Pampas", Vector3.new(0.4, 0.9, 0.4), CFrame.lookAt(tip, tip + (tip - tbl * Vector3.new(0.5, 2.2, 0))) * CFrame.Angles(-math.pi / 2, 0, 0), C(232, 218, 190), M.Fabric)
	end
	-- arc lamp: marble base, brass arc over the table
	local lb = sf * Vector3.new(5, 0, 0.6)
	cyl(d, "LampBase", 1.1, 0.3, CFrame.new(lb + Vector3.new(0, 0.15, 0)), C(240, 238, 232), M.Marble)
	local prev = lb + Vector3.new(0, 0.3, 0)
	for n = 1, 7 do
		local t = n / 7
		local p = lb + Vector3.new(-3.6 * (1 - math.cos(t * math.pi / 2)), 0.3 + 6.6 * math.sin(t * math.pi / 2 + 0.25) / math.sin(math.pi / 2 + 0.25), 2.4 * t)
		rod(d, "LampArc", 0.12, prev, p, BRASS, M.Metal)
		prev = p
	end
	ball(d, "LampShade", Vector3.new(1.5, 0.9, 1.5), prev - Vector3.new(0, 0.3, 0), C(245, 240, 230))
	local bulb = ball(d, "LampBulb", 0.6, prev - Vector3.new(0, 0.6, 0), C(255, 225, 190), M.Neon)
	Kit.light(bulb, "PointLight", C(255, 205, 160), 11, 0.8)
	local big = picture(d, Kit.frontCF(-10, 7.8, 0.1), 5, 3.2, BRASS, M.Metal, CREAM, nil)
	disc(d, "ArtShape", 2.6, 0.02, big.CFrame * CFrame.new(-1.1, -0.6, -0.04), TERRA)
	box(d, "ArtShape", Vector3.new(1.4, 1.6, 0.02), big.CFrame * CFrame.new(1.1, -0.6, -0.045), SAGE)
	disc(d, "ArtShape", 1.4, 0.02, big.CFrame * CFrame.new(1.1, 0.2, -0.045), SAGE)
	box(d, "ArtLine", Vector3.new(3.8, 0.06, 0.02), big.CFrame * CFrame.new(0, 0.95, -0.05) * CFrame.Angles(0, 0, -0.08), BLACK)
	disc(d, "ArtDot", 0.5, 0.02, big.CFrame * CFrame.new(0.3, 0.9, -0.05), C(220, 170, 70))
	-- lit product wall behind a fluted walnut counter
	local pw = Kit.frontCF(15, 6.6, 0.15)
	box(d, "ProductWall", Vector3.new(7, 5.6, 0.3), pw, WALNUT, M.Wood)
	local rng = Random.new(550)
	for n, y in { -1.6, 0.2, 2 } do
		local sh = pw * CFrame.new(0, y, -0.55)
		box(d, "Shelf", Vector3.new(6.6, 0.15, 0.9), sh, BLACK, M.Metal)
		box(d, "ShelfGlow", Vector3.new(6.2, 0.05, 0.08), sh * CFrame.new(0, -0.1, -0.35), C(255, 215, 170), M.Neon)
		bottles(d, sh * CFrame.new(0, 0.075, 0), 6, 7, { ROSE, SAGE, CREAM, "amber", BLACK }, rng, if n == 2 then BRASS else BLACK)
	end
	Kit.light(Kit.anchor(d, "ShelfLight", (pw * CFrame.new(0, 0.5, -1.5)).Position), "PointLight", C(255, 210, 170), 9, 0.9)
	local ct = frontF(15, -16.4)
	box(d, "Counter", Vector3.new(6.4, 3.2, 1.6), ct * CFrame.new(0, 1.6, 0), WALNUT, M.Wood)
	for n = 0, 8 do
		cyl(d, "Flute", 0.7, 3.1, ct * CFrame.new(-2.8 + n * 0.7, 1.55, 0.8), SLAT, M.Wood)
	end
	box(d, "CounterTop", Vector3.new(6.8, 0.2, 2), ct * CFrame.new(0, 3.3, 0), C(232, 225, 212), M.Marble)
	ball(d, "MushroomLamp", Vector3.new(1, 0.6, 1), ct * Vector3.new(2.3, 4.2, -0.2), C(255, 225, 190), M.Neon)
	cyl(d, "LampStem", 0.25, 0.75, ct * CFrame.new(2.3, 3.75, -0.2), BRASS, M.Metal)

	-- terrazzo chips
	local chips = Random.new(560)
	local palette = { TERRA, SAGE, C(60, 56, 52), WHITE, ROSE }
	for _ = 1, 150 do
		local sz = chips:NextNumber(0.15, 0.35)
		box(d, "Chip", Vector3.new(sz, 0.02, sz * chips:NextNumber(0.6, 1)), CFrame.new(chips:NextNumber(-33, 33), 0.01, chips:NextNumber(-19.5, 9.5)) * CFrame.Angles(0, chips:NextNumber(0, 3), 0), palette[chips:NextInteger(1, #palette)])
	end
end

----------------------------------------------------------------------------------------------------
-- Tier 4: Floppy Grand Spa

local GOLD, MARBLE, EMERALD = C(212, 170, 80), C(236, 231, 223), C(22, 66, 50)

local function chandelier(d, pos: Vector3, scale: number)
	local s = scale
	rod(d, "Chain", 0.1 * s, pos + Vector3.new(0, 1.2 * s, 0), Vector3.new(pos.X, ROOM.h, pos.Z), GOLD, M.Metal)
	disc(d, "Medallion", 3.4 * s, 0.1, CFrame.new(pos.X, ROOM.h - 0.05, pos.Z) * CFrame.Angles(math.pi / 2, 0, 0), GOLD, M.Metal)
	cyl(d, "Stem", 0.35 * s, 2.2 * s, CFrame.new(pos + Vector3.new(0, 0.2 * s, 0)), GOLD, M.Metal)
	ball(d, "StemBall", 0.7 * s, pos + Vector3.new(0, 0.6 * s, 0), GOLD, M.Metal)
	ball(d, "StemBall", 0.55 * s, pos - Vector3.new(0, 0.9 * s, 0), GOLD, M.Metal)
	for tier, r in { 1.6, 1.0 } do
		local y = (if tier == 1 then -0.5 else 0.5) * s
		local n = if tier == 1 then 8 else 6
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2 + tier * 0.3
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local cup = pos + dir * r * s + Vector3.new(0, y + 0.35 * s, 0)
			rod(d, "Arm", 0.09 * s, pos + Vector3.new(0, y - 0.2 * s, 0), pos + dir * r * 0.6 * s + Vector3.new(0, y - 0.25 * s, 0), GOLD, M.Metal)
			rod(d, "Arm", 0.09 * s, pos + dir * r * 0.6 * s + Vector3.new(0, y - 0.25 * s, 0), cup, GOLD, M.Metal)
			cyl(d, "Cup", 0.3 * s, 0.12 * s, CFrame.new(cup), GOLD, M.Metal)
			cyl(d, "Candle", 0.16 * s, 0.45 * s, CFrame.new(cup + Vector3.new(0, 0.28 * s, 0)), C(252, 248, 238))
			ball(d, "Flame", Vector3.new(0.13, 0.24, 0.13) * s, cup + Vector3.new(0, 0.62 * s, 0), C(255, 215, 150), M.Neon)
			if tier == 1 then
				ball(d, "Crystal", Vector3.new(0.18, 0.4, 0.18) * s, pos + dir * r * 0.75 * s + Vector3.new(0, y - 0.65 * s, 0), C(235, 245, 255), M.Glass, { Transparency = 0.2, Reflectance = 0.4 })
			end
		end
	end
	ball(d, "Crystal", Vector3.new(0.4, 0.8, 0.4) * s, pos - Vector3.new(0, 1.5 * s, 0), C(235, 245, 255), M.Glass, { Transparency = 0.2, Reflectance = 0.4 })
	local core = Kit.anchor(d, "ChandelierLight", pos)
	Kit.light(core, "PointLight", C(255, 215, 160), 26, 1.5)
end

local function aquarium(m, x, z0, z1, _S)
	local h, T = Kit.PARTITION_H, Kit.PARTITION_T
	local tz0, tz1, ty0, ty1 = -1.5, 5.5, 2.0, 6.3
	local function seg(name, za, zb, ya, yb, color, mat)
		box(m, name, Vector3.new(T, yb - ya, zb - za), CFrame.new(x, (ya + yb) / 2, (za + zb) / 2), color, mat)
	end
	seg("Partition", z0, tz0, 0, h, MARBLE, M.Marble)
	seg("Partition", tz1, z1, 0, h, MARBLE, M.Marble)
	seg("Partition", tz0, tz1, 0, ty0, EMERALD, M.SmoothPlastic)
	seg("Partition", tz0, tz1, ty1, h, MARBLE, M.Marble)
	box(m, "PartitionCap", Vector3.new(T + 0.3, 0.3, z1 - z0 + 0.3), CFrame.new(x, h + 0.15, (z0 + z1) / 2), GOLD, M.Metal)
	local cz, cy, L, H = (tz0 + tz1) / 2, (ty0 + ty1) / 2, tz1 - tz0, ty1 - ty0
	for _, s in { -1, 1 } do
		box(m, "TankGlass", Vector3.new(0.06, H, L), CFrame.new(x + s * (T / 2 - 0.03), cy, cz), C(220, 240, 250), M.Glass, { Transparency = 0.75, CastShadow = false })
		Kit.frame(m, "TankFrame", Kit.facing(Vector3.new(x + s * (T / 2 + 0.05), cy, cz), Vector3.new(s, 0, 0)), L, H, 0.2, 0.12, GOLD, M.Metal)
		box(m, "CabinetBand", Vector3.new(0.05, 0.15, L), CFrame.new(x + s * (T / 2 + 0.02), 1.0, cz), GOLD, M.Metal)
	end
	box(m, "Water", Vector3.new(T - 0.14, H - 0.4, L - 0.06), CFrame.new(x, cy - 0.17, cz), C(50, 140, 185), M.SmoothPlastic, { Transparency = 0.5, CastShadow = false })
	box(m, "Sand", Vector3.new(T - 0.1, 0.3, L - 0.04), CFrame.new(x, ty0 + 0.15, cz), C(232, 212, 165), M.Sand)
	local rng = Random.new(math.floor(x * 10) + 900)
	for _ = 1, 4 do
		ball(m, "Rock", Vector3.new(0.5, rng:NextNumber(0.3, 0.6), rng:NextNumber(0.5, 0.9)), Vector3.new(x, ty0 + 0.35, rng:NextNumber(tz0 + 0.5, tz1 - 0.5)), C(120, 120, 125):Lerp(C(170, 160, 140), rng:NextNumber()), M.Slate)
	end
	for _ = 1, 8 do
		local z = rng:NextNumber(tz0 + 0.4, tz1 - 0.4)
		local base = Vector3.new(x, ty0 + 0.3, z)
		strip(m, "Seaweed", 0.25, 0.05, base, base + Vector3.new(0, rng:NextNumber(1.3, 3), rng:NextNumber(-0.4, 0.4)), C(60, 150, 80):Lerp(C(120, 190, 70), rng:NextNumber()), M.Grass, Vector3.xAxis, { CastShadow = false })
	end
	for _ = 1, 3 do
		local z = rng:NextNumber(tz0 + 0.6, tz1 - 0.6)
		for n = 0, 2 do
			ball(m, "Coral", 0.35 - n * 0.06, Vector3.new(x, ty0 + 0.45 + n * 0.25, z + (n - 1) * 0.15), ({ C(255, 120, 140), C(255, 160, 80), C(240, 90, 170) })[rng:NextInteger(1, 3)])
		end
	end
	box(m, "Chest", Vector3.new(0.4, 0.3, 0.55), CFrame.new(x, ty0 + 0.45, tz1 - 0.8) * CFrame.Angles(0.2, 0, 0), C(120, 80, 45), M.Wood)
	box(m, "ChestLid", Vector3.new(0.42, 0.08, 0.57), CFrame.new(x, ty0 + 0.66, tz1 - 0.8) * CFrame.Angles(0.2, 0, 0), GOLD, M.Metal)
	local fishColors = { C(255, 140, 40), C(255, 215, 60), C(60, 140, 255), C(255, 255, 255), C(255, 90, 90) }
	for _ = 1, 7 do
		local dir = if rng:NextNumber() > 0.5 then 1 else -1
		local p = Vector3.new(x, rng:NextNumber(ty0 + 0.9, ty1 - 0.8), rng:NextNumber(tz0 + 0.6, tz1 - 0.6))
		local c = fishColors[rng:NextInteger(1, #fishColors)]
		ball(m, "Fish", Vector3.new(0.16, 0.42, 0.7), p, c)
		Kit.wedge(m, "FishTail", Vector3.new(0.06, 0.4, 0.3), CFrame.new(p - Vector3.new(0, 0, dir * 0.4)) * CFrame.Angles(0, if dir > 0 then math.pi else 0, 0), c:Lerp(C(0, 0, 0), 0.15))
	end
	local bub = Kit.anchor(m, "Bubbles", Vector3.new(x, ty0 + 0.4, cz), Vector3.new(0.3, 0.1, L - 1))
	Kit.emitter(bub, {
		Texture = Kit.SPARKLE, Color = ColorSequence.new(C(220, 245, 255)), Size = Kit.seq(0, 0.08, 1, 0.14), Rate = 6,
		Lifetime = NumberRange.new(2, 2.4), Speed = NumberRange.new(1.3, 1.7), SpreadAngle = Vector2.new(6, 6),
		EmissionDirection = Enum.NormalId.Top, LightEmission = 0.4, Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
	Kit.light(Kit.anchor(m, "TankLight", Vector3.new(x, cy + 1, cz)), "PointLight", C(110, 210, 255), 9, 1.2)
	-- marble column with gold capital at the open end
	cyl(m, "Column", 1.4, h, CFrame.new(x, h / 2, z0 - 0.3), MARBLE, M.Marble)
	cyl(m, "ColumnBase", 1.7, 0.4, CFrame.new(x, 0.2, z0 - 0.3), GOLD, M.Metal)
	cyl(m, "ColumnCap", 1.8, 0.4, CFrame.new(x, h - 0.1, z0 - 0.3), GOLD, M.Metal)
	ball(m, "Finial", 0.7, Vector3.new(x, h + 0.5, z0 - 0.3), GOLD, M.Metal)
end

local function dressLuxury(d, ctx)
	local S = ctx.style
	-- gold-framed velvet panels on every wall's lower band (skip the doorway)
	local function panels(cfAt, from, to)
		for u = from, to, 4.5 do
			local cf = cfAt(u)
			if cf then
				Kit.frame(d, "PanelMould", cf, 3.4, 2.4, 0.12, 0.06, GOLD, M.Metal)
			end
		end
	end
	panels(function(u)
		return Kit.mirrorCF(u, 2.3, 0.03)
	end, -31.5, 31.5)
	panels(function(u)
		return if math.abs(u) > 4.6 then Kit.frontCF(u, 2.3, 0.03) else nil
	end, -31.5, 31.5)
	for _, side in { -1, 1 } do
		panels(function(u)
			return Kit.facing(Vector3.new(side * (ROOM.x - 0.03), 2.3, u), Vector3.new(-side, 0, 0))
		end, -17.5, 7.5)
	end

	for i, cx in BAYS do
		-- front view: velvet panel behind the mirror, marble pilasters with crystal sconces
		box(d, "VelvetPanel", Vector3.new(6.6, 9.8, 0.08), Kit.mirrorCF(cx, 9.1, 0.04), EMERALD, M.SmoothPlastic)
		Kit.frame(d, "PanelMould", Kit.mirrorCF(cx, 9.1, 0.08), 6.6, 9.8, 0.15, 0.1, GOLD, M.Metal)
		for _, s in { -1, 1 } do
			local px = cx + s * 4.1
			box(d, "Pilaster", Vector3.new(1.1, 10, 0.45), Kit.mirrorCF(px, 9.3, 0.22), MARBLE, M.Marble)
			box(d, "PilasterCap", Vector3.new(1.5, 0.5, 0.6), Kit.mirrorCF(px, 14.1, 0.3), GOLD, M.Metal)
			box(d, "PilasterBase", Vector3.new(1.4, 0.35, 0.55), Kit.mirrorCF(px, 4.5, 0.28), GOLD, M.Metal)
			local sc = Kit.mirrorCF(px, 8.2, 0.45)
			rod(d, "SconceArm", 0.1, sc.Position, (sc * CFrame.new(0, 0.3, -0.7)).Position, GOLD, M.Metal)
			cyl(d, "SconceCup", 0.4, 0.15, sc * CFrame.new(0, 0.35, -0.75), GOLD, M.Metal)
			cyl(d, "Candle", 0.22, 0.55, sc * CFrame.new(0, 0.7, -0.75), C(252, 248, 238))
			local flame = ball(d, "Flame", Vector3.new(0.15, 0.28, 0.15), (sc * CFrame.new(0, 1.1, -0.75)).Position, C(255, 215, 150), M.Neon)
			Kit.light(flame, "PointLight", C(255, 205, 150), 9, 0.8)
			for n = 0, 3 do
				local a = n / 4 * math.pi * 2
				ball(d, "Crystal", Vector3.new(0.12, 0.28, 0.12), (sc * CFrame.new(math.cos(a) * 0.25, 0.1, -0.75 + math.sin(a) * 0.25)).Position, C(235, 245, 255), M.Glass, { Transparency = 0.2, Reflectance = 0.4 })
			end
		end
		-- back view: chandelier; front view fill
		chandelier(d, Vector3.new(cx, 12.3, -11.5), if i == 1 then 1.25 else 1)
		ceilingPanel(d, Vector3.new(cx, ROOM.h - 0.03, 5), Vector3.new(0.9, 0.06, 0.9), C(255, 235, 210), C(255, 220, 180), 18, 0.7)
	end

	-- drapes on every window, warm sunbeams on the two the stations look at
	for _, side in { -1, 1 } do
		for _, z in { -12, 2 } do
			local w = Kit.facing(Vector3.new(side * ROOM.x, 7.5, z), Vector3.new(-side, 0, 0))
			box(d, "Valance", Vector3.new(8.4, 1.1, 0.5), w * CFrame.new(0, 3.4, -0.45), EMERALD, M.Fabric)
			box(d, "ValanceTrim", Vector3.new(8.5, 0.14, 0.55), w * CFrame.new(0, 2.85, -0.45), GOLD, M.Metal)
			for _, sx in { -1, 1 } do
				ball(d, "Finial", 0.45, (w * CFrame.new(sx * 4.4, 3.4, -0.45)).Position, GOLD, M.Metal)
				for n = 0, 1 do
					box(d, "Drape", Vector3.new(1.3, 10.4, 0.3), w * CFrame.new(sx * (3.4 + n * 0.55), -2.2, -0.4 - n * 0.1) * CFrame.Angles(0, sx * (n - 0.5) * 0.35, 0), EMERALD:Lerp(C(0, 0, 0), n * 0.12), M.Fabric)
				end
				box(d, "Tieback", Vector3.new(1.6, 0.25, 0.5), w * CFrame.new(sx * 3.6, -3.4, -0.55), GOLD, M.Metal)
			end
			if z == 2 then
				lightShaft(d, (w * CFrame.new(0, 0, -0.3)).Position, Vector3.new(side * (ROOM.x - 8), 0.3, 3), C(255, 225, 170), 0.94, false)
			end
		end
	end

	-- back view: gold plaque, red carpet with stanchions, chesterfield lounge, reception with sunburst mirror
	local plaque = box(d, "Plaque", Vector3.new(11, 2.4, 0.3), Kit.frontCF(0, 12.6, 0.2), C(25, 25, 28), M.Marble)
	Kit.frame(d, "PlaqueFrame", Kit.frontCF(0, 12.6, 0.3), 11, 2.4, 0.2, 0.12, GOLD, M.Metal)
	Kit.text(plaque, "FLOPPY GRAND SPA", { font = F.Bodoni, color = C(235, 196, 108), light = 0.2, glow = 1.3, ppS = 30, pad = 0.14 })
	for n = -1, 1 do
		ball(d, "Crown", if n == 0 then 0.6 else 0.4, Kit.frontCF(n * 0.7, 14.15 + (if n == 0 then 0.2 else 0), 0.3).Position, GOLD, M.Metal)
	end
	Kit.light(Kit.anchor(d, "PlaqueLight", Kit.frontCF(0, 10.9, 1.2).Position), "PointLight", C(255, 215, 160), 7, 1)
	box(d, "Carpet", Vector3.new(6, 0.05, 5), CFrame.new(0, 0.025, -17.5), C(150, 25, 35), M.Carpet)
	for _, sx in { -1, 1 } do
		box(d, "CarpetEdge", Vector3.new(0.14, 0.06, 5), CFrame.new(sx * 2.95, 0.03, -17.5), GOLD, M.Metal)
		local posts = {}
		for _, z in { -19.3, -17.3 } do
			local p = Vector3.new(sx * 3.6, 0, z)
			cyl(d, "PostBase", 0.9, 0.12, CFrame.new(p + Vector3.new(0, 0.06, 0)), GOLD, M.Metal)
			cyl(d, "Post", 0.18, 3, CFrame.new(p + Vector3.new(0, 1.5, 0)), GOLD, M.Metal)
			ball(d, "PostTop", 0.34, p + Vector3.new(0, 3.1, 0), GOLD, M.Metal)
			table.insert(posts, p + Vector3.new(0, 2.85, 0))
		end
		local mid = (posts[1] + posts[2]) / 2 - Vector3.new(0, 0.6, 0)
		rod(d, "Rope", 0.16, posts[1], mid, C(170, 20, 35), M.Fabric)
		rod(d, "Rope", 0.16, mid, posts[2], C(170, 20, 35), M.Fabric)
	end
	-- chesterfield
	local sf = frontF(-10, -18.3)
	box(d, "Sofa", Vector3.new(6.6, 1.2, 2.6), sf * CFrame.new(0, 1, 0), EMERALD, M.Leather)
	box(d, "SofaCushion", Vector3.new(6.4, 0.45, 2.3), sf * CFrame.new(0, 1.82, 0.1), EMERALD:Lerp(WHITE, 0.05), M.Leather)
	box(d, "SofaBack", Vector3.new(6.6, 1.6, 0.7), sf * CFrame.new(0, 2.6, -0.95), EMERALD, M.Leather)
	for row = 0, 1 do
		for n = 0, 6 do
			ball(d, "Tuft", 0.14, sf * Vector3.new(-2.7 + n * 0.9 + row * 0.45, 2.3 + row * 0.6, -0.59), EMERALD:Lerp(C(0, 0, 0), 0.35))
		end
	end
	for _, sx in { -1, 1 } do
		box(d, "SofaArm", Vector3.new(0.9, 1.3, 2.6), sf * CFrame.new(sx * 3.65, 1.25, 0), EMERALD, M.Leather)
		rod(d, "RolledArm", 1.2, sf * Vector3.new(sx * 3.7, 2.1, -1.3), sf * Vector3.new(sx * 3.7, 2.1, 1.3), EMERALD, M.Leather)
		for _, sz in { -1, 1 } do
			cyl(d, "SofaLeg", 0.25, 0.4, sf * CFrame.new(sx * 3.6, 0.2, sz * 1.1), GOLD, M.Metal)
		end
	end
	box(d, "Pillow", Vector3.new(1, 1, 0.3), sf * CFrame.new(2.2, 2.35, -0.4) * CFrame.Angles(-0.2, -0.2, -0.1), GOLD, M.Fabric)
	local tbl = sf * CFrame.new(0, 0, 3)
	box(d, "CoffeeTable", Vector3.new(3, 0.25, 1.6), tbl * CFrame.new(0, 1.5, 0), MARBLE, M.Marble)
	for _, p in { { -1.3, -0.6 }, { 1.3, -0.6 }, { -1.3, 0.6 }, { 1.3, 0.6 } } do
		rod(d, "TableLeg", 0.12, tbl * Vector3.new(p[1], 1.4, p[2]), tbl * Vector3.new(p[1] * 1.05, 0, p[2] * 1.05), GOLD, M.Metal)
	end
	cyl(d, "IceBucket", 0.65, 0.7, tbl * CFrame.new(-0.6, 1.98, 0), C(215, 220, 225), M.Metal)
	local bottleTop = tbl * Vector3.new(-0.45, 3.1, 0.1)
	rod(d, "Champagne", 0.28, tbl * Vector3.new(-0.62, 1.9, 0), bottleTop, C(30, 70, 40), M.Glass)
	ball(d, "Foil", 0.2, bottleTop, GOLD, M.Metal)
	for _, x in { 0.5, 0.9 } do
		cyl(d, "Flute", 0.16, 0.5, tbl * CFrame.new(x, 1.88, 0.2), C(240, 230, 190), M.Glass, { Transparency = 0.35 })
		cyl(d, "FluteBase", 0.3, 0.04, tbl * CFrame.new(x, 1.64, 0.2), C(240, 240, 240), M.Glass, { Transparency = 0.35 })
	end
	for _, x in { -4.8, 5 } do
		Kit.plant(d, Vector3.new(x, 0, -18.5), 1.4, MARBLE, M.Marble, "palm", C(60, 140, 70))
	end
	-- portrait of a very satisfied customer
	local port = picture(d, Kit.frontCF(-10, 8, 0.15), 4, 3.4, GOLD, M.Metal, C(55, 50, 40), nil)
	Kit.frame(d, "PictureFrame", Kit.frontCF(-10, 8, 0.1), 4.4, 3.8, 0.12, 0.2, GOLD:Lerp(C(0, 0, 0), 0.2), M.Metal)
	box(d, "PortraitCape", Vector3.new(2.4, 0.9, 0.02), port.CFrame * CFrame.new(0, -1.25, -0.04), C(35, 181, 166))
	disc(d, "PortraitHead", 1.7, 0.02, port.CFrame * CFrame.new(0, 0, -0.045), C(245, 190, 150))
	disc(d, "PortraitHair", 1.5, 0.02, port.CFrame * CFrame.new(0, 0.55, -0.05), C(138, 75, 45))
	for _, x in { -0.35, 0.35 } do
		disc(d, "PortraitEye", 0.22, 0.02, port.CFrame * CFrame.new(x, 0.05, -0.055), C(31, 26, 51))
	end
	box(d, "PortraitSmile", Vector3.new(0.6, 0.1, 0.02), port.CFrame * CFrame.new(0, -0.4, -0.055), C(107, 30, 46))
	-- reception
	local rd = frontF(15, -17.2)
	box(d, "Desk", Vector3.new(6.4, 3.2, 1.8), rd * CFrame.new(0, 1.6, 0), MARBLE, M.Marble)
	for _, y in { 0.6, 2.8 } do
		box(d, "DeskBand", Vector3.new(6.45, 0.15, 1.85), rd * CFrame.new(0, y, 0), GOLD, M.Metal)
	end
	box(d, "DeskTop", Vector3.new(6.8, 0.25, 2.2), rd * CFrame.new(0, 3.32, 0), C(25, 25, 28), M.Marble)
	ball(d, "Bell", Vector3.new(0.5, 0.35, 0.5), rd * Vector3.new(1.9, 3.5, 0.4), GOLD, M.Metal)
	box(d, "Tablet", Vector3.new(0.9, 0.05, 0.65), rd * CFrame.new(0.6, 3.47, 0.2) * CFrame.Angles(0, 0.15, 0), BLACK)
	cyl(d, "OrchidPot", 0.65, 0.6, rd * CFrame.new(-2.2, 3.75, -0.2), WHITE, M.Marble)
	for n = 0, 1 do
		local tip = rd * Vector3.new(-2.2 + (n - 0.5) * 0.9, 5.2 + n * 0.3, -0.2)
		rod(d, "OrchidStem", 0.05, rd * Vector3.new(-2.2, 4, -0.2), tip, C(80, 120, 60))
		for f = 0, 2 do
			ball(d, "Orchid", Vector3.new(0.32, 0.3, 0.12), tip + Vector3.new((n - 0.5) * 0.25 * f, -0.3 * f, 0.1), C(252, 245, 250))
		end
	end
	local sb = Kit.frontCF(15, 8.4, 0.12)
	for n = 0, 15 do
		local a = n / 16 * math.pi * 2
		local dir = Vector3.new(math.cos(a), math.sin(a), 0)
		strip(d, "Ray", 0.12, 0.06, (sb * CFrame.new(dir * 1.2)).Position, (sb * CFrame.new(dir * (if n % 2 == 0 then 2.4 else 1.9))).Position, GOLD, M.Metal, sb.LookVector)
	end
	disc(d, "SunburstFrame", 2.5, 0.12, sb * CFrame.new(0, 0, 0.02), GOLD, M.Metal)
	disc(d, "SunburstMirror", 2.1, 0.08, sb * CFrame.new(0, 0, -0.05), C(118, 142, 158), M.SmoothPlastic, { Reflectance = 0.25 })
	local _ = S
end

----------------------------------------------------------------------------------------------------
-- Styles and lighting

local B = function(t)
	return t
end

local ShopTiers = {
	{ -- 1 The Dump
		style = {
			dado = 4,
			upper = { C(201, 185, 138), M.Plaster }, lower = { C(120, 128, 104), M.Plaster },
			base = { C(90, 80, 65), M.Wood }, rail = { C(150, 135, 100), M.Wood }, crown = { C(170, 160, 125), M.Plaster },
			ceiling = { C(185, 178, 150), M.Plaster },
			floor = { tile = 6, a = C(140, 125, 92), b = C(108, 104, 78), mat = M.Plastic, worn = true },
			trim = { C(160, 150, 120), M.Wood }, glass = C(170, 180, 150), handle = C(120, 110, 90), sky = C(140, 150, 115),
			partition = { C(184, 154, 106), M.WoodPlanks }, partitionCap = { C(140, 115, 80), M.Wood },
			chair = { seat = C(170, 80, 70), seatMat = M.Leather, trim = C(120, 110, 100), trimMat = M.Plastic, metal = C(120, 95, 80), metalMat = M.CorrodedMetal },
			mirror = "cracked", mirrorFrame = { C(130, 120, 95), M.Plastic },
			work = { kind = "bulb", color = C(255, 232, 186), brightness = 1.7, flicker = 1 },
			bench = B({
				body = { left = C(170, 160, 125), right = C(158, 148, 116), back = C(176, 165, 130) }, bodyMat = M.Plastic,
				top = C(205, 195, 160), topMat = M.Plastic, kick = C(80, 70, 60), knob = C(150, 140, 120), knobMat = M.Metal,
				riser = C(190, 180, 150), stand = C(135, 125, 100), mat = C(110, 100, 80), worn = true,
				cooler = C(200, 195, 175), register = C(110, 110, 105), registerMat = M.CorrodedMetal, screen = C(90, 160, 90),
				signBg = C(240, 235, 210), signText = "u look ok", signFg = C(60, 60, 160), signFont = F.PermanentMarker,
			}),
		},
		lighting = {
			ambient = C(172, 162, 148), outdoor = C(176, 166, 148), exposure = 0, diffuse = 0.6, specular = 0.2, -- grubby but warm
			tint = C(255, 246, 224), saturation = -0.04, contrast = 0.06,
			bloom = { 0.2, 20, 2 }, haze = { 0.18, 1, C(190, 185, 150) },
		},
		dress = dressDump,
	},
	{ -- 2 Corner Shop
		style = {
			dado = 4,
			upper = { C(190, 228, 212), M.Plaster }, lower = { C(248, 248, 245), M.CeramicTiles },
			base = { C(250, 250, 250), M.SmoothPlastic }, rail = { C(255, 255, 255), M.SmoothPlastic }, crown = { C(255, 255, 255), M.SmoothPlastic },
			ceiling = { C(250, 250, 248), M.SmoothPlastic },
			floor = { a = C(214, 178, 135), mat = M.WoodPlanks },
			trim = { C(255, 255, 255), M.SmoothPlastic }, glass = C(200, 235, 255), handle = C(200, 205, 210), sky = C(170, 220, 255),
			partition = { C(250, 250, 248), M.SmoothPlastic }, partitionCap = { C(205, 160, 110), M.Wood },
			chair = { seat = C(205, 45, 55), seatMat = M.Leather, trim = C(240, 240, 240), trimMat = M.SmoothPlastic, metal = C(210, 215, 220), metalMat = M.Metal },
			mirror = "rect", mirrorFrame = { C(255, 255, 255), M.SmoothPlastic },
			work = { kind = "dome", shade = { C(255, 255, 255), M.SmoothPlastic }, color = C(255, 245, 230), brightness = 1.4 },
			bench = B({
				body = { left = C(110, 190, 175), right = C(245, 245, 240), back = C(220, 85, 85) }, bodyMat = M.SmoothPlastic,
				top = C(215, 175, 130), topMat = M.Wood, kick = C(200, 200, 200), knob = C(210, 215, 220), knobMat = M.Metal,
				riser = C(235, 235, 230), stand = C(200, 200, 195), mat = C(230, 230, 225),
				cooler = C(240, 240, 240), register = C(230, 230, 235), registerMat = M.SmoothPlastic, screen = C(120, 220, 170),
				signBg = C(255, 255, 255), signText = "LOOKING GOOD!", signFg = C(220, 70, 80), signFont = F.FredokaOne,
			}),
		},
		lighting = {
			ambient = C(135, 135, 130), outdoor = C(150, 150, 145), exposure = 0.15, diffuse = 0.7, specular = 0.4,
			tint = C(255, 252, 246), saturation = 0.06, contrast = 0.04,
			bloom = { 0.25, 24, 1.8 }, haze = { 0.05, 0, C(230, 235, 240) },
		},
		dress = dressClean,
	},
	{ -- 3 Studio Salon
		style = {
			dado = 4,
			upper = { C(242, 232, 218), M.Plaster }, accent = { C(192, 112, 90), M.Plaster }, lower = { C(70, 46, 32), M.Wood },
			base = { C(40, 36, 34), M.SmoothPlastic }, rail = { C(196, 152, 86), M.Metal }, crown = { C(242, 232, 218), M.Plaster },
			ceiling = { C(238, 228, 214), M.Plaster },
			floor = { a = C(232, 222, 205), mat = M.Concrete },
			trim = { C(40, 36, 34), M.Metal }, glass = C(210, 235, 240), handle = C(200, 160, 90), sky = C(255, 225, 190),
			partition = { C(70, 46, 32), M.Wood }, partitionCap = { C(40, 36, 34), M.Metal },
			chair = { seat = C(214, 150, 150), seatMat = M.Leather, trim = C(40, 36, 34), trimMat = M.Leather, metal = C(196, 152, 86), metalMat = M.Metal },
			mirror = "arch", mirrorFrame = { C(196, 152, 86), M.Metal },
			work = { kind = "cone", shade = { C(35, 33, 32), M.Metal }, rim = C(200, 160, 90), color = C(255, 214, 170), brightness = 1.5 },
			bench = B({
				body = { left = C(126, 148, 120), right = C(214, 150, 150), back = C(96, 62, 42) }, bodyMat = M.SmoothPlastic,
				top = C(232, 225, 212), topMat = M.Marble, kick = C(40, 36, 34), knob = C(196, 152, 86), knobMat = M.Metal,
				riser = C(230, 222, 210), stand = C(200, 190, 175), mat = C(190, 175, 160),
				cooler = C(235, 228, 215), register = C(45, 42, 40), registerMat = M.Metal, screen = C(255, 170, 130),
				signBg = C(40, 36, 34), signText = "gorgeous.", signFg = C(255, 200, 170), signFont = F.Kalam,
			}),
		},
		lighting = {
			ambient = C(122, 102, 92), outdoor = C(140, 120, 105), exposure = 0.1, diffuse = 0.6, specular = 0.5,
			tint = C(255, 240, 226), saturation = 0.12, contrast = 0.08,
			bloom = { 0.35, 26, 1.7 }, haze = { 0.12, 0.6, C(235, 200, 170) },
		},
		dress = dressStylish,
	},
	{ -- 4 Floppy Grand Spa
		style = {
			dado = 4,
			upper = { MARBLE, M.Marble }, lower = { EMERALD, M.SmoothPlastic },
			base = { C(30, 30, 34), M.Marble }, rail = { GOLD, M.Metal }, crown = { GOLD, M.Metal },
			ceiling = { C(240, 236, 228), M.Plaster },
			floor = { tile = 6, a = C(35, 35, 40), b = C(232, 226, 215), mat = M.Marble, inlay = GOLD },
			trim = { GOLD, M.Metal }, glass = C(220, 240, 235), handle = GOLD, sky = C(255, 230, 200),
			partition = { MARBLE, M.Marble }, partitionCap = { GOLD, M.Metal },
			chair = { seat = C(240, 232, 215), seatMat = M.Leather, trim = GOLD, trimMat = M.Metal, metal = GOLD, metalMat = M.Metal },
			mirror = "ornate", mirrorFrame = { GOLD, M.Metal },
			work = { kind = "crystal", rim = GOLD, color = C(255, 220, 170), brightness = 1.6 },
			bench = B({
				body = { left = EMERALD, right = EMERALD, back = EMERALD }, bodyMat = M.SmoothPlastic,
				top = C(238, 234, 226), topMat = M.Marble, kick = GOLD, knob = GOLD, knobMat = M.Metal,
				riser = C(238, 234, 226), stand = C(200, 165, 90), mat = EMERALD,
				cooler = C(240, 236, 228), register = GOLD, registerMat = M.Metal, screen = C(255, 230, 170),
				signBg = EMERALD, signText = "Exquisite.", signFg = C(230, 195, 110), signFont = F.Bodoni,
			}),
		},
		lighting = {
			ambient = C(100, 85, 72), outdoor = C(130, 110, 90), exposure = 0.15, diffuse = 0.6, specular = 1,
			tint = C(255, 238, 214), saturation = 0.16, contrast = 0.12,
			bloom = { 0.3, 24, 1.7 }, haze = { 0.14, 0.8, C(240, 205, 160) },
		},
		partition = aquarium,
		dress = dressLuxury,
	},
}

-- Dress functions get the style through ctx.
for _, t in ShopTiers do
	local dress = t.dress
	t.dress = function(d, ctx)
		ctx.style = t.style
		dress(d, ctx)
	end
end

return ShopTiers
