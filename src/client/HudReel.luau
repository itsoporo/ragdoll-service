-- Opening a gift box (client/HudGifts): the box shakes, bursts, and a reel of silhouettes runs out of it, slows down and stops on
-- the decoration the server has already drawn and saved. Then the lights: it turns out of the dark, with its rarity.
-- Only a show: skipping it, closing the builder or leaving the game changes nothing about what is owned.
-- The other cards are drawn with the box's real odds (Furnishings.strip); near misses happen as often as chance makes them.
-- Everything is a function of the time since gift.at, so a screen drawn again (another profile, a turned phone) goes on where it was.
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local F = require(Shared:WaitForChild("Furnishings"))
local Pets = require(Shared:WaitForChild("Pets"))
local Cam = require(script.Parent:WaitForChild("BuildCam"))
local Input = require(script.Parent:WaitForChild("Input"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local View = require(script.Parent:WaitForChild("DecorView"))

local Reel = {}
local C, font = Ui.C, Ui.F
local px, MID = UDim2.fromOffset, Vector2.new(0.5, 0.5)
local SHAKE, BURST, RUN, HOLD = 0.9, 0.4, 4.6, 0.45 -- seconds
local STOP, AFTER = 30, 5 -- cards that pass before the one it stops on, and cards behind that one
local CARD, STEP = 128, 142
local DARK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local rng = Random.new()

local function ease(t: number, power: number): number
	return 1 - (1 - math.clamp(t, 0, 1)) ^ power
end
local function pop(t: number): number -- 0 to 1 with a little too much on the way
	t = math.clamp(t, 0, 1) - 1
	return 1 + 2.7 * t ^ 3 + 1.7 * t ^ 2
end

local function viewport(parent, size: number, z: number)
	return Ui.new("ViewportFrame", {
		Parent = parent, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(size, size), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(180, 178, 190), LightColor = WHITE, LightDirection = Vector3.new(-0.4, -1, 0.7), ImageColor3 = DARK, ZIndex = z,
	})
end

-- Eight beams of light through the middle of `at`.
local function rays(parent, size: number, color: Color3, z: number)
	local wheel = Ui.frame({ Name = "Rays", Parent = parent, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(size, size), ZIndex = z })
	for i = 1, 8 do
		local beam = Ui.frame({ Parent = wheel, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, if i % 2 == 0 then 26 else 48), Rotation = i * 22.5, BackgroundColor3 = color, ZIndex = z })
		Ui.new("UIGradient", { Parent = beam, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 0.35), NumberSequenceKeypoint.new(0.58, 0.35), NumberSequenceKeypoint.new(1, 1),
		}) })
	end
	return wheel
end

----------------------------------------------------------------------------------------------------
-- The show, up to the moment it stops. H as in HudGifts.draw; box(...) = HudGifts.box.
function Reel.start(root, W: number, H: number, gift, box, tint)
	local stage = Ui.frame({ Name = "Stage", Parent = root, Size = px(W, H), ZIndex = 22 })
	gift.art = { stage = stage, box = box(stage, gift.box, W / 2, H * 0.46, 190, 30), W = W, H = H, tint = tint, at = 0 }
end

local function cards(gift)
	local art = gift.art
	local W, H = art.W, art.H
	art.passed = 0
	local band = Ui.frame({ Name = "Reel", Parent = art.stage, AnchorPoint = MID, Position = px(W / 2, H * 0.46), Size = px(W, 176), BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, ClipsDescendants = true, ZIndex = 23 })
	for _, y in { 0, 1 } do
		Ui.frame({ Parent = band, AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = C.star, ZIndex = 29 })
	end
	local pointer = Ui.frame({ Name = "Pointer", Parent = art.stage, AnchorPoint = MID, Position = px(W / 2, H * 0.46), Size = px(STEP, 176), ZIndex = 30 }, { Ui.corner(18), Ui.stroke(5, C.star) })
	Ui.frame({ Name = "Backing", Parent = band, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = px(STEP, 176), BackgroundColor3 = C.star, ZIndex = 23 })
	-- the clapper of a prize wheel: it hangs from a pin on top, the cards push it aside and it springs back (Reel.update)
	-- it turns round its holder's middle, so the picture hangs with its pin there (a fifth of the way down)
	local flapper = Ui.frame({ Name = "Flapper", Parent = pointer, AnchorPoint = MID, Position = UDim2.new(0.5, 0, 0, -12), Size = px(120, 120), ZIndex = 31 })
	Art.put({ Parent = flapper, AnchorPoint = Vector2.new(0.5, 0.2), Position = UDim2.fromScale(0.5, 0.5), Size = px(30, 72), ZIndex = 31 }, "clapper", function(plain)
		plain.BackgroundTransparency, plain.BackgroundColor3 = 0, C.stamp
	end)
	art.flapper, art.angle, art.vel, art.last = flapper, 0, 0, nil
	art.band, art.pointer, art.row = band, pointer, {}
	local n = STOP + 1 + AFTER
	for i, id in if gift.box == Pets.BOX.id then Pets.strip(gift.pets, gift.id, rng, n, STOP + 1) else F.strip(F.boxById[gift.box], gift.id, rng, n, STOP + 1) do
		local color = art.tint[F.find(id).tier]
		local card = Ui.frame({ Parent = band, AnchorPoint = MID, Position = px(0, 88), Size = px(CARD, 148), BackgroundColor3 = color:Lerp(C.ink, 0.35), Visible = false, ZIndex = 24 }, { Ui.corner(14), Ui.stroke(3) })
		Ui.frame({ Parent = card, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = px(CARD - 28, 10), BackgroundColor3 = color, ZIndex = 26 }, { Ui.corner(5) })
		local what = Ui.text({ Parent = card, Size = UDim2.new(1, 0, 1, -16), Text = "?", FontFace = font.comic, TextColor3 = C.ink, ZIndex = 25 })
		what.TextSize = 72 -- until its model is built
		art.row[i] = { card = card, frame = viewport(card, CARD - 14, 25), what = what, id = id }
		art.row[i].frame.Position = UDim2.new(0.5, 0, 0.5, -8)
	end
	-- One model is built at a time: the one it stops on first, then back from there, where the reel is slow enough to see them.
	View.picture(art.row[STOP + 1].frame, gift.id)
	for i = #art.row, if Quality.tier == "low" then STOP - 6 else 1, -1 do
		if i ~= STOP + 1 then
			View.picture(art.row[i].frame, art.row[i].id)
		end
	end
end

-- Any key ends the show; the prize is shown as soon as the server has said what it is.
function Reel.skip(gift)
	gift.skip = true
end

-- Every frame until it is time for Reel.reveal: then true, once.
function Reel.update(gift): boolean
	local art, now = gift.art, os.clock()
	-- (OPEN ALL: the box shakes, then everything at once: no reel)
	if gift.id and (gift.skip or GuiService.ReducedMotionEnabled or (gift.all and now - gift.since >= SHAKE)) then
		return true
	end
	local t = now - gift.since
	if not gift.at then
		local hard = math.min(1, t / SHAKE)
		if not GuiService.ReducedMotionEnabled then
			art.box.frame.Rotation = math.sin(t * 38) * 8 * hard
			art.box.lid.Position = UDim2.fromScale(0.5, 0.5 - 0.05 * hard * math.abs(math.sin(t * 19)))
			Ui.scaleOf(art.box.frame).Scale = 1 + 0.14 * hard
		end
		if gift.id and t >= SHAKE then
			gift.at = now
			cards(gift)
			Ui.sfx("suction_pop", 0.7, 0.8)
			Ui.sfx("whoosh", 0.6, 0.7)
			Input.haptic("pop")
			Cam.punch(4)
		end
		return false
	end
	t = now - gift.at
	-- the lid flies, the box drops away, the reel opens like a shutter
	local out = math.clamp(t / BURST, 0, 1)
	art.box.lid.Position, art.box.lid.Rotation = UDim2.fromScale(0.5 + 0.9 * out, 0.5 - 1.6 * out), 160 * out
	art.box.frame.Position, art.box.frame.Rotation = px(art.W / 2, art.H * 0.46 + art.H * out ^ 3), 0
	art.band.Size = px(art.W, 176 * pop(out))
	Ui.scaleOf(art.pointer).Scale = pop(out)

	local at = STOP * ease(t / RUN, 2.6)
	local last = STOP + 1 - at
	for i, row in art.row do
		local x = art.W / 2 + (i - 1 - at) * STEP
		local seen = math.abs(x - art.W / 2) < (art.W + STEP) / 2
		row.card.Visible = seen
		if seen then
			row.card.Position = px(x, 88)
			local near = math.max(0, 1 - math.abs(x - art.W / 2) / STEP)
			Ui.scaleOf(row.card).Scale = 0.88 + 0.16 * near
			row.what.Visible = row.frame:FindFirstChildWhichIsA("BasePart") == nil
		end
	end
	-- the edge of the next card drags the clapper along, lets go as it passes, and the clapper swings back
	local dt = math.min(now - (art.last or now), 1 / 30)
	art.last = now
	art.vel += (-500 * art.angle - 16 * art.vel) * dt
	art.angle += art.vel * dt
	local push = math.clamp(((at + 0.5) % 1 - 0.7) / 0.3, 0, 1) * 34
	if push > art.angle then
		art.angle, art.vel = push, 0
	end
	art.flapper.Rotation = art.angle -- cards run left, so its tip goes left: clockwise
	local passed = math.floor(at + 0.5)
	if passed ~= art.passed then
		art.passed = passed
		local slow = math.clamp(1 - last / STOP, 0, 1)
		Ui.sfx("pick", 0.22 + 0.25 * slow, 1.7 - 0.7 * slow) -- each card clicks past the pointer, lower and louder
		Input.haptic("tick")
	end
	local held = t - RUN
	if held >= 0 then
		if not art.stopped then
			art.stopped = true
			Ui.sfx("ding", 0.4, 0.8)
			Input.haptic("grab")
		end
		-- everything else goes dark before the light comes
		for i, row in art.row do
			if i ~= STOP + 1 then
				Ui.scaleOf(row.card).Scale = math.max(0.01, 0.88 * (1 - ease(held / HOLD, 2)))
			end
		end
		Ui.scaleOf(art.row[STOP + 1].card).Scale = 1.04 + 0.12 * ease(held / HOLD, 2)
	end
	return held >= HOLD
end

----------------------------------------------------------------------------------------------------
-- The prize. Bigger rarities get more of everything: beams, paper, kick and noise.
function Reel.reveal(root, W: number, H: number, gift, tint, under: number?) -- under: room kept below the keys
	local item = F.find(gift.id)
	local tier, color = item.tier, tint[item.tier]
	local calm = GuiService.ReducedMotionEnabled
	if not gift.shownAt then
		gift.shownAt = os.clock()
		View.unpictured(gift.id) -- the reel's models are done with; this one is not
		Ui.sfx(if tier >= 4 then "jingle_unlock" else "ding", 0.5 + 0.08 * tier, if tier >= 4 then 1 else 0.9 + 0.12 * tier)
		Ui.sfx(if tier >= 3 then "happy" else "boing", 0.25 + 0.07 * tier)
		if not calm then
			Input.haptic(if tier >= 3 then "slap" else "pop")
			Cam.punch(3 + 3 * tier)
		end
	end
	local size = math.min(H - 170 - (under or 0), 360)
	local top = (H - size - 164 - (under or 0)) / 2
	local stage = Ui.frame({ Name = "Prize", Parent = root, Size = px(W, H), ZIndex = 22 })
	local spot = Ui.frame({ Parent = stage, AnchorPoint = MID, Position = px(W / 2, top + size / 2), Size = px(size, size), ZIndex = 23 })
	local art = { stage = stage, spot = spot, W = W, H = H, tier = tier, bits = {}, y = top + size / 2 }
	art.wheels = { rays(spot, size * (1.5 + 0.2 * tier), color, 23) }
	if tier >= 4 then
		table.insert(art.wheels, rays(spot, size * 1.7, C.white, 23))
	end
	art.frame = viewport(spot, size, 26)
	art.turn = View.picture(art.frame, gift.id)
	art.name = Ui.text({ Name = "RarityName", Parent = stage, AnchorPoint = MID, Position = px(W / 2, top + size + 16), Size = px(600, 48), Text = string.upper(F.rarities[tier].name), FontFace = font.comic, TextColor3 = color, ZIndex = 30 }, { Ui.outline(4) })
	art.name.TextSize = 40 + 2 * tier
	if not calm then
		for i = 1, (({ 12, 18, 28, 44, 70 })[tier]) // (if Quality.tier == "low" then 2 else 1) do
			local bit = Ui.frame({ Parent = stage, AnchorPoint = MID, Size = px(rng:NextInteger(6, 12), rng:NextInteger(9, 18)), BackgroundColor3 = if i % 3 == 0 then C.white elseif i % 3 == 1 then color else tint[rng:NextInteger(2, 5)], ZIndex = 25 }, { Ui.corner(2) })
			local way = rng:NextNumber(0, 2 * math.pi)
			local speed = rng:NextNumber(220, 480 + 70 * tier)
			art.bits[i] = { frame = bit, x = math.cos(way) * speed, y = math.sin(way) * speed - 240, spin = rng:NextNumber(-500, 500) }
		end
		art.flash = Ui.frame({ Name = "Flash", Parent = stage, AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundColor3 = color:Lerp(C.white, 0.7), ZIndex = 40 })
	end
	gift.art = art
	Reel.shine(gift)
	return top + size
end

-- Every frame while the prize is up.
function Reel.shine(gift)
	local art = gift.art
	if not art or not art.spot or not art.stage.Parent then
		return
	end
	local calm = GuiService.ReducedMotionEnabled
	local t = if calm then 10 else os.clock() - gift.shownAt
	local come = pop(t / 0.45)
	Ui.scaleOf(art.spot).Scale = 0.3 + 0.7 * come
	-- out of the dark while it turns once and a half round, then it sways
	art.frame.ImageColor3 = DARK:Lerp(WHITE, math.clamp((t - 0.25) / 0.45, 0, 1))
	art.turn(if calm then 0 else 3 * math.pi * (1 - ease(t / 1.8, 3)) + 0.45 * math.sin(math.max(0, t - 1.4)))
	for i, wheel in art.wheels do
		wheel.Rotation = if calm then 0 else t * (if i == 1 then 22 else -34)
	end
	local stamped = math.clamp((t - 0.55) / 0.22, 0, 1)
	art.name.Visible = stamped > 0
	Ui.scaleOf(art.name).Scale = 1 + 1.6 * (1 - stamped) ^ 2
	if calm then
		return
	end
	art.flash.BackgroundTransparency = math.clamp(0.15 + t / 0.4, 0, 1)
	-- a short shake that dies away; none for the plain ones
	local hard = math.max(0, art.tier - 2) * 5 * math.max(0, 1 - t / 0.5)
	art.stage.Position = px(math.sin(t * 71) * hard, math.cos(t * 83) * hard)
	for _, bit in art.bits do
		local gone = t > 2.6
		bit.frame.Visible = not gone
		if not gone then
			local far = (1 - math.exp(-2.2 * t)) / 2.2 -- slowed by the air
			bit.frame.Position = px(art.W / 2 + bit.x * far, art.y + bit.y * far + 170 * t * t)
			bit.frame.Rotation = bit.spin * t
			bit.frame.BackgroundTransparency = math.clamp((t - 1.9) / 0.7, 0, 1)
		end
	end
end

return Reel
