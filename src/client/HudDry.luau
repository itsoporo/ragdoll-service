-- HudDry: the gauge beside the face while a clay mask or a nose strip dries: the squeeze meter's glass tube, standing still. It fills, then
-- turns green and says what to do. It only watches the view, so partners and spectators of that customer see it too.
--   HudDry.new(parent) -> update(ctx, scale, room, top, bottom)     viewport px kept free at the right edge, the top and the bottom
local GuiService = game:GetService("GuiService")

local Ui = require(script.Parent:WaitForChild("Ui"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local C, F = Ui.C, Ui.F
local HudDry = {}

-- 0..1 dry and the word for when it is; nil = nothing on this face is drying or waiting to be pulled off.
function HudDry.reading(view): (number?, string?)
	local st, strip = view.state, view.strip
	if strip then
		if strip.p == 0 and not strip.offAt then
			return strip:setness(), "PULL!"
		end
	elseif next(st.mask) and not st.peeled and not (view.sheet and view.sheet.p > 0) and not (view.skin and view.skin.peelManual) then
		local set = view:maskSetFraction()
		return if set > 0.06 then set else nil, "PEEL!" -- (every stroke of the brush starts it again)
	end
	return nil
end

function HudDry.new(parent: Instance)
	local box = Ui.frame({ Name = "Drying", Parent = parent, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(60, 220), Visible = false })
	local cap = Ui.frame({ Parent = box, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.paper, ZIndex = 2 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local inner = Ui.frame({ Parent = cap, Position = UDim2.fromOffset(7, 8), Size = UDim2.new(1, -14, 1, -16), ZIndex = 2 })
	local fill = Ui.frame({ Parent = inner, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 3, BackgroundColor3 = C.note }, { Ui.corner(UDim.new(0.5, 0)) })
	local needle = Ui.frame({ Parent = box, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 22, 0, 12), BackgroundColor3 = C.ink, ZIndex = 8 }, { Ui.corner(6) })
	local title = Ui.text({ Name = "Action", Parent = box, AutoLocalize = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(170, 44),
		FontFace = F.marker, TextSize = 38, TextColor3 = C.paper, ZIndex = 9 }, { Ui.outline(4) })
	local boxScale = Ui.scaleOf(box)
	local said, readyAt = nil, 0

	return function(ctx, scale: number, room: number, top: number, bottom: number)
		local p, word
		if ctx.view and CameraRig.view() == "front" then
			p, word = HudDry.reading(ctx.view)
		end
		box.Visible = p ~= nil
		if not p then
			said = nil
			return
		end
		local now, ready = os.clock(), p >= 1
		local say = if ready then word else "DRYING"
		if say ~= said then
			said, readyAt = say, now
			title.Text = Ui.translate(say)
			title.TextColor3 = if ready then C.star else C.paper
			fill.BackgroundColor3 = if ready then C.teal else C.note
			needle.BackgroundColor3 = if ready then C.tealLo else C.ink
		end
		fill.Size = UDim2.fromScale(1, p)
		needle.Position = UDim2.fromScale(0.5, 1 - (8 + p * 204) / 220)
		local calm = GuiService.ReducedMotionEnabled
		local cam = workspace.CurrentCamera
		local vp = cam.ViewportSize
		scale = math.min(scale, math.max(0, vp.Y - top - bottom) / 285) -- 165 above its middle (the word), 120 below
		boxScale.Scale = scale * (if calm then 1 else 1 + 0.25 * math.exp(-(now - readyAt) * 8)) -- a jump when it comes up and when it is done
		box.Rotation = if ready and not calm then 2 * math.sin(now * 20) * math.max(0, 1 - (now - readyAt) / 1.2) else 0
		-- beside the head, clear of the tools and the phone's notices at the right edge
		local at = cam:WorldToViewportPoint(ctx.view:headPosition())
		local stud = vp.Y / (2 * math.max(at.Z, 0.1) * math.tan(math.rad(cam.FieldOfView / 2)))
		local half = 85 * scale
		box.Position = UDim2.fromOffset(math.clamp(at.X + 1.55 * stud, half, math.max(half, vp.X - room - half)), math.clamp(at.Y, top + 165 * scale, math.max(top + 165 * scale, vp.Y - bottom - 120 * scale)))
	end
end

return HudDry
