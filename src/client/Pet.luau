-- The host's pet, out in the salon on this screen: it strolls behind the customer the player works on (Shared.Pets has the walk, on the
-- server's clock). Parts of DecorView, moved here; nothing to touch, nothing sent. It fades wherever it would be in the way.
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local F = require(Shared:WaitForChild("Furnishings"))
local Pets = require(Shared:WaitForChild("Pets"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local DecorView = require(script.Parent:WaitForChild("DecorView"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local Pet = {}
local HEAD = Vector3.new(0, 2.9, 0) -- the customer's, from the seat
local ROOM = 1.7 -- studs the line from the eye to the customer keeps clear
local FADE = 4 -- a second

local id, layout, pieces, route, bay = nil, nil, nil, nil, nil
local model = Instance.new("Model")
model.Name = "SalonPet"
local long = 0.5 -- hip to floor
local alpha, shown, elapsed = 0, 0, 0
local parts, frames = {}, {}

local function throwAway(old)
	for _, piece in old or {} do
		piece.part:Destroy()
	end
end

-- Another pet, or none. Yields while it is built; a later call wins.
local turn = 0 -- (by id alone, A, B and A again let both builds of A move in, and the first stayed for good)
function Pet.show(want: string?)
	if want == id then
		return
	end
	id, alpha, shown = want, 0, 0
	turn += 1
	local mine = turn
	throwAway(pieces)
	pieces, model.Parent = nil, nil
	for try = 1, 5 do
		local made = mine == turn and want and Pets.byId[want] and DecorView.pieces(want)
		if mine ~= turn then
			throwAway(made)
			return
		elseif made then
			table.clear(parts)
			table.clear(frames)
			long = 0.5
			for i, piece in made do
				parts[i], piece.part.Parent = piece.part, model
				if string.find(piece.part.Name, "^leg") then
					long = piece.pivot.Y
				end
				piece.tail = CFrame.new(-piece.pivot) * piece.center
			end
			pieces = made
			return
		elseif not want then
			return
		end
		task.wait(3 * try) -- no memory for it while customers are being built
	end
end

-- The furniture moved: the way round it may be another one.
function Pet.layout(new)
	layout, bay = new, nil
end

local function fade(to: number)
	if to ~= shown then
		shown = to
		for _, part in parts do
			part.Transparency = 1 - to
		end
		model.Parent = if to > 0 then workspace else nil
	end
end

-- away = the builder or a film has the screen.
function Pet.update(dt: number, away: boolean)
	if not pieces then
		return
	end
	elapsed += dt
	local camera = workspace.CurrentCamera
	local eye = camera.CFrame.Position
	local chair = CameraRig.chair()
	local near = route and (Vector3.new(route.x0, 0, route.z0) - eye).Magnitude < 30
	if elapsed < (if not near then 1 / 8 elseif Quality.tier == "low" then 1 / 12 else 1 / 24) then
		return
	end
	local step = elapsed
	elapsed = 0
	if chair ~= bay then
		bay, route = chair, Pets.route(F, layout, chair)
		alpha = 0 -- it does not cross the salon: it turns up over there
	end
	if away or not route then
		alpha = 0
		fade(0)
		return
	end
	local now = workspace:GetServerTimeNow()
	local still = GuiService.ReducedMotionEnabled
	local at, facing, gone, push, rest = Pets.at(route, if still then 0 else now)
	local pet = Pets.byId[id :: string]
	local middle = at + Vector3.new(0, pet.size.Y / 2, 0)
	local spot, on = camera:WorldToViewportPoint(middle)
	local view = camera.ViewportSize
	if not on and (spot.Z < 0 or math.abs(spot.X / view.X - 0.5) > 0.7 or math.abs(spot.Y / view.Y - 0.5) > 0.8) then
		fade(0) -- out of sight: nothing to move or draw
		return
	end
	-- how near it is to the line from the eye to the customer's head
	local head = Config.CHAIRS[chair] * HEAD
	local line = head - eye
	local along = math.clamp((middle - eye):Dot(line) / math.max(line:Dot(line), 0.01), 0, 1)
	local clear = (middle - eye - line * along).Magnitude > ROOM
	alpha = math.clamp(alpha + (if clear then FADE else -FADE) * step, 0, 1)
	fade(math.round(alpha * 8) / 8)
	if shown == 0 then
		return
	end
	local pose, sink = Pets.pose(pet.bird, long, route, gone, push, rest, if still then 0 else now % 3600)
	local root = CFrame.lookAt(at, at + facing) - Vector3.new(0, sink, 0)
	for i, piece in pieces do
		local turn = pose[piece.part.Name]
		frames[i] = root * (if turn then CFrame.new(piece.pivot) * turn * piece.tail else piece.center)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Pet
