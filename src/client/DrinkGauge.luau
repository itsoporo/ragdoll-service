-- DrinkGauge: the bar in the world above a customer's head while you hold the Water Cup. It fills while they swallow, stands still and turns
-- coral when the water misses their mouth, and pops when they have had enough. It only watches what Tools writes on the view:
--   view.drink = { drunk = 0..1, said, sipAt, missAt }     (said = that was enough; os.clock() of the last swallow and the last splash)
--   DrinkGauge.frame(view, held)                 every frame; view = the customer in front of you, held = the cup is in your hand
local GuiService = game:GetService("GuiService")

local Ui = require(script.Parent:WaitForChild("Ui"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local C = Ui.C
local WATER, STILL = Color3.fromRGB(70, 165, 255), Color3.fromRGB(150, 185, 215)
local W, H, UP = 250, 96, 1.3 -- px at full size; studs above the middle of the head (their speech bubble starts higher)
local POP = 1.1 -- seconds "HYDRATED!" stays
local LOOKS = { -- word, its colour, the water's
	idle = { "HYDRATION", C.paper, STILL },
	drink = { "GLUG GLUG!", C.glass, WATER },
	miss = { "MISSED!", C.sore, STILL },
	full = { "HYDRATED!", C.star, C.teal },
}

local DrinkGauge = {}
local att, gui, box, scale, title, fill, rim
local look, lookAt, of, fullAt = nil, 0, nil, nil

local function build()
	att = Instance.new("Attachment")
	att.Name = "DrinkGauge"
	gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop, gui.LightInfluence, gui.Enabled = true, 0, false
	gui.Adornee, gui.Parent = att, att
	box = Ui.frame({ Name = "Box", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H) })
	scale = Ui.scaleOf(box)
	title = Ui.text({ Name = "Word", Parent = box, AutoLocalize = false, Size = UDim2.new(1, 0, 0, 46), FontFace = Ui.F.marker, TextSize = 34, Text = "", ZIndex = 3 }, { Ui.outline(4) })
	rim = Ui.stroke(4)
	local tube = Ui.frame({ Name = "Tube", Parent = box, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 0, 34), BackgroundColor3 = C.paper }, { Ui.corner(17), rim })
	local inner = Ui.frame({ Name = "Inner", Parent = tube, Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), ZIndex = 2 })
	fill = Ui.frame({ Name = "Fill", Parent = inner, Size = UDim2.fromScale(0, 1), BackgroundColor3 = STILL, ZIndex = 2 }, { Ui.corner(12) })
	att.Parent = workspace.Terrain
end

function DrinkGauge.frame(view, held: boolean)
	local now, drink = os.clock(), view and view.drink
	if view ~= of then
		of, fullAt = view, nil
	end
	if drink and drink.said then
		fullAt = fullAt or now
	elseif held then
		fullAt = nil -- another cup
	end
	local since = if fullAt then now - fullAt else 0
	if not drink or CameraRig.view() ~= "front" or since > POP or not (held or fullAt) then
		look = nil
		if gui then
			gui.Enabled = false
		end
		return
	end
	if not gui then
		build()
	end
	local is = if fullAt then "full" elseif now - (drink.sipAt or -1) < 0.25 then "drink" elseif now - (drink.missAt or -1) < 0.6 then "miss" else "idle"
	if is ~= look then
		look, lookAt = is, now
		local l = LOOKS[is]
		title.Text, title.TextColor3, fill.BackgroundColor3 = Ui.translate(l[1]), l[2], l[3]
		rim.Color = if is == "miss" then C.sore else C.ink
		if is == "full" then
			Sfx.play("ding", view:headPosition(), 0.6, 1.6)
		end
	end
	fill.Size = UDim2.fromScale(if fullAt then 1 else math.clamp(drink.drunk, 0, 1), 1)

	-- above the head, but never off the top of a close-up or a small screen
	local cam = workspace.CurrentCamera
	local head = view:headPosition()
	local vp, at = cam.ViewportSize, cam:WorldToViewportPoint(head)
	local k = math.clamp(vp.Y / 760, 0.6, 1.25)
	local stud = vp.Y / (2 * math.max(at.Z, 0.1) * math.tan(math.rad(cam.FieldOfView / 2)))
	local y = math.max(at.Y - UP * stud, 58 + H * k / 2)
	att.WorldPosition = head
	gui.StudsOffset = Vector3.new(0, (at.Y - y) / stud, 0)
	gui.Size = UDim2.fromOffset(W * k * 1.5, H * k * 1.5) -- room for the pop: a billboard clips
	local jump, age = 1, now - lookAt
	if not GuiService.ReducedMotionEnabled then
		jump = if is == "full" then (1 + 0.4 * math.exp(-age * 7)) * math.clamp((POP - since) / 0.15, 0, 1) else 1
		box.Rotation = if is == "miss" then 5 * math.sin(now * 40) * math.max(0, 1 - age / 0.35) else 0
	end
	scale.Scale = k * jump
	gui.Enabled = true
end

return DrinkGauge
