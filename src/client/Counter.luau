-- One set of enamel plates for the bench in view. They stay with the stands when a glove takes a tool.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Tools = require(script.Parent:WaitForChild("Tools"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Counter = {}
local C = Ui.C
local brass = Color3.fromRGB(232, 180, 84)
local enamel = Color3.fromRGB(19, 67, 73)
local mint = Color3.fromRGB(142, 255, 214)
local trim = { CanQuery = false, CastShadow = false }
local tiers = {}
for _, ladder in Config.LADDERS do
	for tier, id in ladder do
		tiers[id] = tier
	end
end

-- Local +Z faces the stylist. Keep the panels depth-tested and out of all picking rays.
local function lettering(part, text, color)
	local label = Kit.text(part, text, {
		face = Enum.NormalId.Back, font = Enum.Font.BuilderSansExtraBold,
		color = color, ppS = 120, light = 0, pad = 0.06,
	})
	-- Kit.text enables TextScaled. Turning wrapping off also disables scaling in Studio.
	return label
end

local rack = Instance.new("Model")
rack.Name = "Counter"
local plates = {}
local function makePlate(raised)
	local size = if raised then Vector3.new(1.03, 0.48, 0.06) else Vector3.new(0.92, 0.42, 0.06)
	local part = Kit.box(rack, "Tier", size, CFrame.identity, C.ink, nil, trim)
	local label = lettering(part, "", C.white)
	-- A small brass lock beside the number replaces the big padlock standing in front of the tool.
	local lock = Ui.frame({ Parent = label.Parent, Position = UDim2.fromScale(0.06, 0.42),
		Size = UDim2.fromScale(0.24, 0.43), BackgroundColor3 = C.star }, { Ui.corner(3) })
	Ui.frame({ Parent = lock, Position = UDim2.fromScale(0.23, -0.48), Size = UDim2.fromScale(0.54, 0.53) },
		{ Ui.corner(6), Ui.stroke(4, C.star) })
	Ui.frame({ Parent = lock, Position = UDim2.fromScale(0.42, 0.32), Size = UDim2.fromScale(0.16, 0.42),
		BackgroundColor3 = C.ink }, { Ui.corner(2) })
	local stem = if raised then Kit.box(rack, "Post", Vector3.new(0.06, 0.85, 0.06), CFrame.identity, brass, Kit.M.Metal, trim) else nil
	return { part = part, label = label, lock = lock, stem = stem }
end

local function mark(top, entry, small)
	local slot = entry.tool.slot
	local plate = plates[slot] or makePlate(slot > 6)
	plates[slot] = plate
	local x = top:PointToObjectSpace(entry.spot.Position).X
	if plate.stem then
		-- Above the second row: the pump bottles in front hide the face of the riser.
		plate.stem.CFrame = top * CFrame.new(x, 1.1, -1.01)
		plate.stem.Parent = rack
		plate.part.CFrame = top * CFrame.new(x, 1.67, -1.03) * CFrame.Angles(-0.32, 0, 0)
	else
		-- The near lip projects wider than the row of tools. Tuck the end labels in to line them up.
		-- Clear the vacuum nozzle and the jaws of the extractor at the outer edge.
		plate.part.CFrame = top * CFrame.new(x * 0.89, 0.25, 1.31) * CFrame.Angles(-0.8, 0, 0)
	end
	plate.part.Name = "Tier_" .. entry.id
	plate.part.Color = if entry.locked then C.ink else enamel
	plate.lock.Visible = entry.locked
	plate.label.Position = UDim2.fromScale(if entry.locked then 0.64 else 0.5, 0.5)
	plate.label.Size = UDim2.fromScale(if entry.locked then 0.56 else 0.90, if small then 0.65 else 0.46)
	-- A tool without upgrades has one tier. A tool that replaces another gets its actual ladder number.
	plate.label.Text = (if small then "T" else "Tier ") .. (tiers[entry.id] or 1)
	plate.part.Parent = rack
end

-- A jewel set into a brass clock, on the back edge of the skincare counter.
local stone = Config.TIME_STONE
local display, sign, price
local inSave = false
local function refresh()
	if not rack.Parent or not display or not display.Parent then
		return
	end
	if inSave or PassKeys.has("timeStone") then
		price.Text = "OWNED"
	else
		local robux = PassKeys.price("timeStone", refresh)
		price.Text = Ui.money(stone.price) .. (if robux then "  or  " .. robux else "")
	end
end
PassKeys.changed("timeStone", refresh)

local function makeDisplay()
	display = Kit.model(rack, "TimeStone")
	sign = Kit.box(display, "Offer", Vector3.new(4.55, 1, 0.13), CFrame.identity, enamel, nil, trim)
	display.PrimaryPart = sign
	local title = lettering(sign, string.upper(stone.name), C.wax)
	title.Position, title.Size = UDim2.fromScale(0.58, 0.27), UDim2.fromScale(0.65, 0.41)
	price = Ui.text({ Name = "Price", Parent = title.Parent, Position = UDim2.fromScale(0.23, 0.49),
		Size = UDim2.fromScale(0.7, 0.46), Text = "", TextScaled = true,
		FontFace = Ui.F.key, TextColor3 = mint })
	Ui.glyph(title.Parent, "right", 40, C.star, UDim2.fromScale(0.95, 0.5))
	local clock = CFrame.new(-1.72, 0, 0.11)
	Kit.disc(display, "Bezel", 0.96, 0.15, clock, brass, Kit.M.Metal, trim)
	Kit.disc(display, "Dial", 0.81, 0.05, clock * CFrame.new(0, 0, 0.09), C.ink, nil, trim)
	Kit.box(display, "Jewel", Vector3.new(0.5, 0.5, 0.14), clock * CFrame.new(0, 0, 0.15) * CFrame.Angles(0, 0, math.pi / 4), mint, Kit.M.Neon, trim)
	for _, angle in { 0, math.pi / 2 } do
		Kit.box(display, "Hand", Vector3.new(0.055, 0.24, 0.03), clock * CFrame.Angles(0, 0, angle) * CFrame.new(0, 0.10, 0.225), C.ink, nil, trim)
	end
	for _, side in { -1, 1 } do
		Kit.box(display, "Rim", Vector3.new(4.55, 0.035, 0.15), CFrame.new(0, side * 0.49, 0), brass, Kit.M.Metal, trim)
		-- Down to the worktop behind the riser, clear of the top row's lettering.
		Kit.box(display, "Post", Vector3.new(0.08, 2.06, 0.08), CFrame.new(side * 1.1, -1.5, 0), brass, Kit.M.Metal, trim)
	end
end

-- Reuse up to twelve plates across all chairs. The room's kit changes identity after Tools.setUnlocked.
local lastChair, lastView, lastKit, lastSmall, lastShop
function Counter.show(chair, view, kit, profile, settled)
	local small = workspace.CurrentCamera.ViewportSize.Y < 650
	local shop = view == "right" and settled
	if lastChair == chair and lastView == view and lastKit == kit and lastSmall == small and lastShop == shop and inSave == profile.timeStone then
		return
	end
	lastChair, lastView, lastKit, lastSmall, lastShop, inSave = chair, view, kit, small, shop, profile.timeStone
	rack.Parent = nil
	if view == "front" then
		return
	end
	local top = Config.benchCFrame(chair, view)
	for _, plate in plates do
		plate.part.Parent = nil
		if plate.stem then
			plate.stem.Parent = nil
		end
	end
	for _, t in Config.TOOLS do
		local entry = t.view == view and Tools.entry(chair, t.id)
		if entry then
			mark(top, entry, small)
		end
	end
	if shop then
		if not display then
			makeDisplay()
		end
		-- Leave space for the row of menu keys on a short landscape phone.
		display:PivotTo(top * CFrame.new(if small then -0.72 else 0, 2.53, -1.19))
		display.Parent = rack
	elseif display then
		display.Parent = nil
	end
	rack.Parent = workspace
	if shop then
		refresh()
	end
end

-- Test the same aim ray as a tool, including the gamepad cursor. The sign only opens the catalogue.
function Counter.aim(origin: Vector3, dir: Vector3): boolean
	if not lastShop then
		return false
	end
	local o, d = sign.CFrame:PointToObjectSpace(origin), sign.CFrame:VectorToObjectSpace(dir)
	local half = sign.Size * 0.5
	if d.Z >= 0 or o.Z <= half.Z then
		return false
	end
	local at = o + d * ((half.Z - o.Z) / d.Z)
	local over = math.abs(at.X) <= half.X and math.abs(at.Y) <= half.Y
	sign.Color = if over then C.tealLo else enamel
	return over
end

return Counter
