-- Station: the tool counter. One key (Q, LB, "Tools") looks from the customer to the bench that has the tool you need next, and
-- back again. Tools only ever come off a bench the stylist is looking at (Station.open): aiming past the customer never picks one
-- up. Asking by name (key, tool panel, order) brings the tool straight to the glove.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Input = require(script.Parent:WaitForChild("Input"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Station = {}

local hooks: any = nil -- {next() -> the tool needed next | nil, grab(id)}
local bench = "left" -- the one looked at last (the first scissors lie there)

function Station.init(h)
	hooks = h
end

-- Turned to the counter, or on the way there.
function Station.away(): boolean
	return CameraRig.view() ~= "front"
end

-- Looking at the counter: what lies on it can be taken.
function Station.open(): boolean
	return Station.away() and CameraRig.arrived()
end

local function face(view: string)
	if CameraRig.view() == view then
		return
	end
	Input.unzoom()
	CameraRig.faceView(view)
	if view ~= "front" then
		bench = view
	end
	Sfx.play("whoosh", nil, 0.4)
end

function Station.close()
	face("front")
end

function Station.toggle()
	if Station.away() then
		Station.close()
		return
	end
	local tool = Config.TOOL_BY_ID[hooks.next() or ""]
	face(if tool then tool.view else bench)
end

-- The next bench that way (-1 left, 1 right), past the customer without stopping there.
function Station.step(dir: number)
	if dir == 0 or not Station.away() then
		return
	end
	local at = table.find(Config.VIEWS, CameraRig.view()) :: number
	repeat
		at = (at - 1 - dir) % #Config.VIEWS + 1
	until Config.VIEWS[at] ~= "front"
	face(Config.VIEWS[at])
end

-- Already at a bench? A selection finishes the visit immediately, even mid-turn.
function Station.fetch(id: string)
	Station.close()
	hooks.grab(id)
end

return Station
