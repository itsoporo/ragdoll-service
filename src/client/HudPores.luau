-- HudPores: the big count over the vacuum's close-up: plugs to go, which layer, the size of each burst, and the end of it.
-- It only watches view.pores and the state, so partners on the same customer see the same count.
--   HudPores.new(parent) -> { update = (ctx, dt, scale, pocket) -> height }     height it takes under its top edge, 0 = hidden (viewport px)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomerState"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local PoreStream = require(script.Parent:WaitForChild("PoreStream"))

local C, F = Ui.C, Ui.F
local TOP = Vector2.new(0.5, 0)
local NAMES = { "BLACKHEADS", "GUMMIES", "JUMBOS", "GOLD RUSH" }
local SHOW_END = 2.2 -- seconds the last words stay
local HudPores = {}

function HudPores.new(parent: Instance)
	local box = Ui.frame({ Name = "PoresLeft", Parent = parent, AnchorPoint = TOP, Size = UDim2.fromOffset(460, 156), Visible = false })
	local boxScale = Ui.scaleOf(box)
	local function line(y: number, h: number, props, outline: number)
		props.Parent, props.AnchorPoint, props.Position, props.Size, props.ZIndex = box, TOP, UDim2.new(0.5, 0, 0, y), UDim2.fromOffset(460, h), 9
		return Ui.text(props, { Ui.outline(outline) })
	end
	local title = line(0, 28, { Text = "PORES TO GO", FontFace = F.print, TextSize = 24, TextColor3 = C.paper }, 3)
	local count = line(26, 84, { FontFace = F.rubber, TextSize = 76 }, 6)
	local layerLine = line(114, 26, { FontFace = F.print, TextSize = 22, TextColor3 = C.paper }, 3)
	local done = line(30, 80, { Text = "SQUEAKY CLEAN!", FontFace = F.marker, TextSize = 60, TextColor3 = C.teal, Visible = false }, 6)
	local burst = line(34, 44, { FontFace = F.marker, TextSize = 40, TextColor3 = C.paper, Rotation = 8, TextXAlignment = Enum.TextXAlignment.Left }, 4)
	burst.Position = UDim2.new(0.5, 380, 0, 34)
	local row = line(80, 24, { FontFace = F.print, TextSize = 18, TextColor3 = C.star, TextXAlignment = Enum.TextXAlignment.Left }, 2)
	row.Position = UDim2.new(0.5, 380, 0, 78)
	local countScale, layerScale, doneScale, burstScale = Ui.scaleOf(count), Ui.scaleOf(layerLine), Ui.scaleOf(done), Ui.scaleOf(burst)

	local seen: any, shown, top, beat = nil, 0, 0, 0
	local kick, flash = 0, 0 -- the number and the layer line jump and settle

	local function update(ctx, dt: number, scale: number, pocket: boolean): number
		local pores = ctx.view and ctx.view.pores
		local t = ctx.view and ctx.view.t or 0
		local on = pores ~= nil and ctx.held ~= nil and ctx.held.id == "suction" and CameraRig.view() == "front"
			and (pores.top > 0 or t - (pores.doneAt or -10) < SHOW_END)
		box.Visible = on
		if not on then
			seen = nil
			return 0
		end
		local left = State.poresLeft(ctx.view.state)
		if seen ~= pores then
			seen, shown, top, beat, kick, flash = pores, left, pores.top, pores.burstAt, 0, 0
		end
		local calm = GuiService.ReducedMotionEnabled
		if pores.burstAt ~= beat then
			beat = pores.burstAt
			kick = if calm then 0 else math.max(kick, math.min(pores.burst / 20, 1))
		end
		if pores.top ~= top then
			top = pores.top
			flash = if calm then 0 else 1
			doneScale.Scale = if calm then 1 else 0.4
			if top == 0 then
				Ui.tw(doneScale, 0.35, { Scale = 1 }, Ui.BACK)
			end
		end
		shown = if shown - left < 0.6 then left else shown + (left - shown) * (1 - math.exp(-dt * 12)) -- it runs down, it does not jump
		kick *= math.exp(-dt * 9)
		flash *= math.exp(-dt * 4)

		local finished = top == 0
		local layer = State.VAC.layers + 1 - math.max(top, 1)
		title.Visible, count.Visible, layerLine.Visible, done.Visible = not finished, not finished, not finished, finished
		count.Text = string.sub(Ui.money(math.ceil(shown)), 2)
		count.TextColor3 = PoreStream.PALETTE[layer][1]:Lerp(C.white, math.max(kick * 0.5, flash))
		layerLine.Text = string.format("LAYER %d OF %d: %s", layer, State.VAC.layers, NAMES[layer])
		layerLine.TextColor3 = C.paper:Lerp(C.star, flash)
		countScale.Scale, layerScale.Scale = 1 + 0.22 * kick, 1 + 0.7 * flash
		local fresh = t - beat
		burst.Visible = not finished and pores.burst >= 8 and fresh < 0.5
		burst.Text = "+" .. pores.burst
		burstScale.Scale = 0.8 + math.min(pores.burst, 24) / 40 + 0.25 * kick
		row.Visible = not finished and pores.chain >= 40 and fresh < 0.8
		row.Text = pores.chain .. " IN A ROW"

		local size = scale * (if pocket then 0.62 else 1)
		boxScale.Scale = size
		box.Position = UDim2.new(0.5, 0, 0, (if pocket then 50 else 192) * scale)
		return 150 * size
	end
	return { update = update }
end

return HudPores
