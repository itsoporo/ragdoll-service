-- FxRewind: the screen while time runs backwards. FxRewind.play(seconds) and it cleans up after itself; stop() ends it early.
-- It changes nothing in the game: who calls it does the rewinding, between CATCH seconds after the start and LET_GO before the end.
-- Three beats: the CATCH (flash, the world lurches in and loses its colours), the RUN (green light from the edges, a dial turning back
-- in ticks, ripples and streaks falling INTO the middle, the picture stretching like jelly), the LET GO (one ripple out, colours back).
-- The middle stays clear: the customer coming undone is the thing to look at. Where it comes from: design/research/rewind-fx.md
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Fx = require(script.Parent:WaitForChild("Fx"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local FxRewind = {}
FxRewind.CATCH, FxRewind.LET_GO = 0.3, 0.45

local TICK = 2.5 -- ticks a second: every tick brightens the screen a little, and faster than 3 a second is not safe for everybody
local MINT, GREEN = Color3.fromRGB(214, 255, 230), Color3.fromRGB(150, 255, 190)
local RIPPLES, STREAKS = 3, 12
local MID = Vector2.new(0.5, 0.5)
local running = nil

local pictures = {} -- made as soon as somebody requires this module, so the first rewind is not bare
task.spawn(function()
	for _, name in { "vignette", "dialband", "dialstar", "dialhand", "ripple", "streak" } do
		pictures[name] = Fx.picture(name)
	end
end)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "Rewind", false, 6
	gui.ScreenInsets, gui.ZIndexBehavior = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling
	local square = Instance.new("Frame") -- as high as the screen; the dial and what falls into it
	square.AnchorPoint, square.Position, square.Size = MID, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	square.SizeConstraint, square.BackgroundTransparency, square.ZIndex = Enum.SizeConstraint.RelativeYY, 1, 2
	square.Parent = gui
	local function picture(name: string, parent: Instance, size: number): ImageLabel
		local l = Instance.new("ImageLabel")
		l.Name, l.BackgroundTransparency, l.ImageTransparency = name, 1, 1
		l.AnchorPoint, l.Position, l.Size = MID, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(size, size)
		l.Active = false
		l.Parent = parent
		return l
	end
	local show = { picture("vignette", gui, 1), picture("vignette", gui, 1.15), picture("dialband", square, 1.02), picture("dialstar", square, 0.84), picture("dialhand", square, 0.98) }
	show[2].Rotation = 180
	local ripples, streaks = {}, {}
	for i = 1, RIPPLES do
		ripples[i] = picture("ripple", square, 1)
	end
	for i = 1, if Quality.tier == "low" then 0 else STREAKS do
		streaks[i] = picture("streak", square, 0.2)
		streaks[i].ImageColor3 = GREEN
	end
	local flash = Instance.new("Frame")
	flash.Name, flash.Size, flash.BackgroundColor3, flash.BorderSizePixel = "Flash", UDim2.fromScale(1, 1), MINT, 0
	flash.BackgroundTransparency, flash.ZIndex = 1, 3
	flash.Parent = gui
	return gui, show, ripples, streaks, flash
end

function FxRewind.stop()
	if running then
		RunService:UnbindFromRenderStep("FxRewind")
		running.restore()
		running.gui:Destroy()
		running.tint:Destroy()
		running.blur:Destroy()
		running = nil
	end
end

function FxRewind.play(seconds: number)
	FxRewind.stop()
	local camera = workspace.CurrentCamera
	local calm = GuiService.ReducedMotionEnabled
	local long = math.max(seconds, FxRewind.CATCH + FxRewind.LET_GO)
	local gui, show, ripples, streaks, flash = build()
	local vignette, vignette2, band, star, hand = table.unpack(show)
	local tint, blur = Instance.new("ColorCorrectionEffect"), Instance.new("BlurEffect")
	blur.Size = 0
	tint.Parent, blur.Parent = camera, camera -- on the camera: nobody else sees it, and the room's own effects are left alone
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- The camera is bent after CameraRig has placed it. If nobody placed it this frame, bend the pose from before, not the bent one.
	local cf, fov = camera.CFrame, camera.FieldOfView
	local bentCF, bentFov = nil, nil
	local function straight()
		if camera.CFrame ~= bentCF then
			cf = camera.CFrame
		end
		if camera.FieldOfView ~= bentFov then
			fov = camera.FieldOfView
		end
	end
	running = { gui = gui, tint = tint, blur = blur, restore = function()
		straight()
		camera.CFrame, camera.FieldOfView = cf, fov
	end }

	local t = 0
	local function frame(dt: number)
		t += dt
		if t >= long then
			FxRewind.stop()
			return
		end
		local left = long - t
		local power = smooth(t / FxRewind.CATCH) * smooth(left / FxRewind.LET_GO)
		local kick = math.exp(-t * 9) -- the lurch in
		local out = math.clamp(1 - left / FxRewind.LET_GO, 0, 1) -- the way back
		local beat = t * TICK
		local since = beat % 1
		local pulse = math.exp(-since * 5) * power
		local turned = math.floor(beat) + 1 - (1 - math.min(1, since * 3.2)) ^ 3 -- a tick: jumps, then waits

		for _, l in { vignette, vignette2, band, star, hand } do
			l.ImageContent = pictures[l.Name] or l.ImageContent
		end
		vignette.ImageTransparency = 1 - power * (0.86 + 0.14 * pulse)
		vignette2.ImageTransparency = 1 - power * (0.35 + 0.3 * math.sin(t * 2.1) ^ 2)
		band.ImageTransparency = 1 - power * (0.5 + 0.25 * pulse)
		star.ImageTransparency = 1 - power * (0.2 + 0.2 * pulse)
		hand.ImageTransparency = 1 - power * 0.7
		flash.BackgroundTransparency = 1 - (if calm then 0.12 else 0.4) * math.max(kick * smooth(t / 0.05), math.sin(out * math.pi) * 0.7)

		tint.Saturation = -0.55 * power + 0.25 * math.sin(out * math.pi)
		tint.Contrast = 0.12 * power
		tint.TintColor = Color3.new(1, 1, 1):Lerp(GREEN, power * 0.75)
		if calm then
			return -- colour and light only
		end

		if Quality.tier ~= "low" then
			blur.Size = 16 * kick + 2.5 * pulse + 10 * math.sin(out * math.pi)
		end
		band.Rotation = -turned * 30 -- against the clock
		star.Rotation = turned * 15 - t * 12
		hand.Rotation = -turned * 90 - t * 60
		local s = 1.02 + 0.05 * pulse + 0.5 * out * out - 0.25 * kick
		band.Size = UDim2.fromScale(s, s)

		for i, l in ripples do -- backwards: a ripple that closes
			l.ImageContent = pictures.ripple or l.ImageContent
			local a = (t * 0.75 + i / RIPPLES) % 1
			local size, seen = 2.1 - 1.75 * a ^ 0.7, math.sin(a * math.pi) * 0.6 * power
			if out > 0 and i == 1 then
				size, seen = 0.4 + 2.2 * out, 1 - out -- and the last one runs out
			end
			l.Size, l.ImageTransparency = UDim2.fromScale(size, size), 1 - seen
		end
		for i, l in streaks do
			l.ImageContent = pictures.streak or l.ImageContent
			local a = (t * 1.3 + i * 0.618) % 1
			local way = i * 2.39996 -- the golden angle: never two in a row side by side
			local far = 1.15 - 0.75 * a * a
			l.Position = UDim2.fromScale(0.5 + math.cos(way) * far, 0.5 + math.sin(way) * far)
			l.Rotation = math.deg(way)
			l.Size = UDim2.fromScale(0.16 + 0.2 * a, 0.12)
			l.ImageTransparency = 1 - math.sin(a * math.pi) * 0.55 * power
		end

		-- The jelly: the camera's axes stretch and lean by a few percent, which bends the picture itself. (Roblox has no screen shaders;
		-- a CFrame is taken as it is while no entry passes 1.2.)
		straight()
		local wave, lean = math.sin(t * 5.2), math.sin(t * 3.7)
		local sx, sy = 1 + (0.045 * wave + 0.03 * pulse) * power, 1 - (0.045 * wave - 0.03 * pulse) * power
		local shear = 0.05 * lean * power
		camera.CFrame = cf * CFrame.new(0, 0, 0, sx, shear, 0, -shear * 0.4, sy, 0, 0, 0, 1)
		camera.FieldOfView = math.clamp(fov - 14 * kick * smooth(t / 0.06) + 7 * math.sin(t * 2.6) * power + 16 * math.sin(out * math.pi), 20, 110)
		bentCF, bentFov = camera.CFrame, camera.FieldOfView -- read back: they come out rounded
	end
	RunService:BindToRenderStep("FxRewind", Enum.RenderPriority.Camera.Value + 3, frame) -- after SalonClient (+1) and MetaCosmetics (+2)

	Sfx.play("whoosh", nil, 0.9, 0.45)
	local this = running
	task.delay(long - FxRewind.LET_GO, function()
		if running == this then
			Sfx.play("whoosh", nil, 0.7, 1.5)
		end
	end)
end

return FxRewind
