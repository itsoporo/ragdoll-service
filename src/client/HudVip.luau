-- HudVip: WARNING VIP. When the Daily VIP (Shared.Vip) comes in, a warning card for two seconds: a band of moving stripes along the top and
-- one along the bottom, a big triangle between them. Then the top band runs off to the right and the bottom one to the left, the triangle
-- swells on the horns and shrinks to nothing. Everybody in the salon sees it: it follows from the customer. It lies behind every other
-- screen and takes no input: keys, ticket and timer stay on top. init.client calls update every frame; nothing is left when it is over.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Body = require(script.Parent:WaitForChild("Body"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local HudVip = {}

local OFF, TELL = 1.55, 2.25 -- seconds until it goes, and until it is gone; the horns of Config.SFX.vip_arrival land in between
local TAPE, SIGN = Vector2.new(256, 64), Vector2.new(256, 232) -- px of the two pictures
local BAND = 0.075 -- of the screen's height

local gui, sign, triangle
local bands, faded = {}, {} -- {frame, way it runs, its lengths of tape}; {object, property} that fade under Reduced Motion
local ready = false -- the pictures are there, or there is no memory for them
local seen, told, waited = 0, math.huge, 0 -- the last visit announced, how long ago, how long the card has waited for its pictures

local function out(t: number, from: number, secs: number): number -- 0..1, slowing down
	return 1 - (1 - math.clamp((t - from) / secs, 0, 1)) ^ 3
end
local function away(t: number, from: number, secs: number): number -- 0..1, speeding up
	return math.clamp((t - from) / secs, 0, 1) ^ 2.4
end

-- at(x, y) -> colour, alpha 0..1
local function paint(size: Vector2, at): Content?
	local px = buffer.create(size.X * size.Y * 4)
	for y = 0, size.Y - 1 do
		if y % 32 == 31 then
			task.wait() -- (no hitch on a phone)
		end
		for x = 0, size.X - 1 do
			local c, a = at(x + 0.5, y + 0.5)
			local i = (y * size.X + x) * 4
			buffer.writeu8(px, i, math.round(c.R * 255))
			buffer.writeu8(px, i + 1, math.round(c.G * 255))
			buffer.writeu8(px, i + 2, math.round(c.B * 255))
			buffer.writeu8(px, i + 3, math.round(a * 255))
		end
	end
	return Body.image(size.X, size.Y, px)
end

local function stripes(x: number, y: number): (Color3, number)
	local d = (x + y * 0.8) % 128 -- two of each in a length, leaning to the right
	local k = math.clamp(math.min(d, 128 - d) - 32 + 0.5, 0, 1)
	return C.star:Lerp(C.ink, math.max(k, if y < 4 or y > 60 then 1 else 0)), 1
end

local EDGES = { { 128, 28, 100, 176 }, { 228, 204, -200, 0 }, { 28, 204, 100, -176 } } -- the triangle's: from x, y and on by
local function warning(x: number, y: number): (Color3, number)
	local d, inside = math.huge, true
	for _, e in EDGES do
		local ex, ey, vx, vy = e[3], e[4], x - e[1], y - e[2]
		local k = math.clamp((vx * ex + vy * ey) / (ex * ex + ey * ey), 0, 1)
		d = math.min(d, math.sqrt((vx - ex * k) ^ 2 + (vy - ey * k) ^ 2))
		inside = inside and ex * vy - ey * vx >= 0
	end
	d = if inside then -d else d -- from the outline, round its corners: ink, amber, ink, amber
	local ink = math.max(math.clamp(d - 17.5, 0, 1), math.min(math.clamp(5.5 - d, 0, 1), math.clamp(d + 6.5, 0, 1)))
	local k = math.clamp((y - 92) / 52, 0, 1) -- the "!": a bar that narrows downwards, and its dot
	ink = math.max(ink, math.clamp(14.5 - 6 * k - math.sqrt((x - 128) ^ 2 + (y - 92 - 52 * k) ^ 2), 0, 1), math.clamp(12.5 - math.sqrt((x - 128) ^ 2 + (y - 174) ^ 2), 0, 1))
	return C.star:Lerp(C.white, 0.4 * (1 - y / SIGN.Y) ^ 2):Lerp(C.ink, ink), math.clamp(24.5 - d, 0, 1)
end

local function build()
	gui = Ui.new("ScreenGui", { Name = "SalonVip", ResetOnSpawn = false, DisplayOrder = 0, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = Players.LocalPlayer.PlayerGui })
	for i, name in { "Top", "Bottom" } do
		local band = Ui.frame({ Name = name, Parent = gui, BackgroundColor3 = C.star, ClipsDescendants = true }) -- (plain amber if there is no memory for the picture)
		bands[i] = { frame = band, way = if i == 1 then 1 else -1, tape = {} }
		table.insert(faded, { band, "BackgroundTransparency" })
	end
	sign = Ui.frame({ Name = "Sign", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 2 })
	triangle = Ui.new("ImageLabel", { Name = "Triangle", Parent = sign, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(1, 0.76), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 2 })
	local title = Ui.text({ Name = "Title", Parent = sign, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1.5, 0.22), Text = "WARNING VIP", FontFace = F.comic, TextColor3 = C.star, TextSize = 100, ZIndex = 3 }, { Ui.outline(4) })
	table.insert(faded, { triangle, "ImageTransparency" })
	Ui.fitLabel(title)
	table.insert(faded, { title, "TextTransparency" })
	table.insert(faded, { title:FindFirstChildOfClass("UIStroke"), "Transparency" })
	task.spawn(function()
		local tape = paint(TAPE, stripes)
		triangle.ImageContent = paint(SIGN, warning) or triangle.ImageContent
		for _, band in bands do
			for i = 1, if tape then 15 else 0 do -- (one length is 4 bands high: enough for a screen four times as wide as it is high)
				band.tape[i] = Ui.new("ImageLabel", { Name = "Tape", Parent = band.frame, BackgroundTransparency = 1, ImageContent = tape })
				table.insert(faded, { band.tape[i], "ImageTransparency" })
			end
		end
		ready = true
	end)
end

-- The card, t seconds after it began.
local function show(t: number)
	local size, calm = workspace.CurrentCamera.ViewportSize, GuiService.ReducedMotionEnabled
	local high = math.round(size.Y * BAND)
	local long, run = high * 4, if calm then 0 else t * high * 1.6
	local came, gone = if calm then 1 else out(t, 0, 0.25), if calm then 0 else away(t, OFF, 0.55)
	for _, band in bands do
		local bottom = band.way < 0
		band.frame.AnchorPoint = Vector2.new(0, if bottom then 1 else 0)
		band.frame.Size = UDim2.new(1, 0, 0, high)
		band.frame.Position = UDim2.new(band.way * gone, 0, if bottom then 1 else 0, math.round((1 - came) * high) * -band.way)
		for i, o in band.tape do
			o.Size = UDim2.fromOffset(long, high)
			o.Position = UDim2.fromOffset((i - 2) * long + band.way * run % long, 0)
		end
	end
	local pocket = UserInputService.PreferredInput == Enum.PreferredInput.Touch or size.Y < 500 -- (as HUD.applyLayout)
	local tall = size.Y * (if pocket then 0.42 else 0.5)
	sign.Position = UDim2.fromScale(0.5, if pocket then 0.345 else 0.5) -- on a phone its words end above the keys
	sign.Size = UDim2.fromOffset(tall * 0.84, tall)
	local grow = 1
	if not calm then
		local pop = math.clamp(t / 0.34, 0, 1) - 1
		grow = 1 + 2.7 * pop ^ 3 + 1.7 * pop ^ 2 -- springs up
		grow *= 1 + 0.03 * math.sin(t * 11)
		grow *= 1 + 0.4 * out(t, OFF, 0.25) -- big, then away
		grow *= 1 - away(t, OFF + 0.25, 0.4)
		triangle.Rotation = 4 * math.sin(t * 9) * (1 - out(t, 0.2, 1))
	else
		triangle.Rotation = 0
	end
	Ui.scaleOf(sign).Scale = math.max(grow, 0.001)
	local clear = if calm then 1 - math.min(math.clamp(t / 0.3, 0, 1), math.clamp((TELL - t) / 0.4, 0, 1)) else 0
	for _, f in faded do
		f[1][f[2]] = clear
	end
end

-- The server says who comes to a chair, before they show; was = whoever it said before. news = they came while we were here: only then is there a sound, not
-- for a late joiner, a day carried on or the same customer sent again.
function HudVip.heard(info, was)
	info.news = if was and was.visit == info.visit then was.news else not info.continued
	if info.order.vip and not info.order.disguise and not gui then
		build() -- (the pictures take a moment)
	end
end

-- infos = the customers by chair, nil while something else fills the screen.
function HudVip.update(dt: number, infos)
	local vip -- the last of them to come in
	for _, info in infos or {} do
		if info.order.vip and not info.order.disguise and info.setOff and not info.served and (not vip or info.visit > vip.visit) then
			vip = info
		end
	end
	if vip and vip.visit > seen then
		if vip.continued or told < TELL then -- (Compete: the same VIP in up to four chairs)
			seen = vip.visit
		else
			if not gui then
				build()
			end
			waited += dt
			if ready or waited > 1 then
				seen, told, waited = vip.visit, 0, 0
				if vip.news then
					Sfx.play("vip_arrival", nil, 0.7, 1, 1.2)
				end
			end
		end
	end
	if told < TELL then
		told += dt
		gui.Enabled = told < TELL
		show(told)
	end
end

return HudVip
