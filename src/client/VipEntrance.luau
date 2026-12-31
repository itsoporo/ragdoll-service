-- VipEntrance: the Daily VIP (Shared.Vip) makes an entrance. The warning card first (client/HudVip), then the camera waits inside the door, follows
-- them down the aisle and is back at the chair as they sit down; the hat goes to its stand by itself (init.client). The walk is
-- everybody's own (client/Gait). Only this player's camera moves, only at their own chair, and any press ends it.
-- Between two customers a solo player finds the next one in the chair already (info.waiting "cover"): the VIP walks in instead, and as long
-- as we have not told the server that they sit, no clock runs. Otherwise they walk on the server's clock, and only the camera is ours.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Motion = require(Shared:WaitForChild("Motion"))
local Street = require(Shared:WaitForChild("Street"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Gait = require(script.Parent:WaitForChild("Gait"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local VipEntrance = {}

local WARN = 2.3 -- seconds of the warning card (HudVip TELL)
local BACK = 2.7 -- seconds before they have sat down: the camera is back at the chair
local LEAST = 1.2 -- a shorter look than this is none
local SHORT = 2.4 -- Reduced Motion: just the last steps and sitting down
local SPOT = Vector3.new(0, 8, -10) -- the camera, from the chair's X: over the lobby floor that decorations leave free
local PRESS = { MouseButton1 = true, MouseButton2 = true, Touch = true, Keyboard = true, Gamepad1 = true }

local function skip(chair: number, info, view)
	CameraRig.endReveal()
	if info.waiting == "cover" and not view.dead then
		info.setOff = os.clock() - Motion.walkSecs(chair)
		info.seatedAt = os.clock()
		Gait.finish(view)
	end
end

local function film(chair: number, info, view, secs: number, free: () -> boolean, hands: (boolean) -> ())
	local pressed, began, ended = false, nil, nil
	hands(false)
	CameraRig.follow(Vector3.new(Config.CHAIRS[chair].X, SPOT.Y, SPOT.Z), secs, function()
		return if view.dead or not free() then nil else view.cf.Position + Vector3.new(0, 2, 0)
	end, function()
		began:Disconnect()
		ended:Disconnect()
		hands(true)
	end)
	-- on the release: the press itself must not work on somebody who sits there all of a sudden
	began = UserInputService.InputBegan:Connect(function(input)
		pressed = pressed or PRESS[input.UserInputType.Name] == true
	end)
	ended = UserInputService.InputEnded:Connect(function(input)
		if pressed and PRESS[input.UserInputType.Name] then
			skip(chair, info, view)
		end
	end)
end

-- Every frame while info.entrance (Shared.Vip.entrance). own = the chair this player is at; free() = nothing else has the screen;
-- hands(on) = show the gloves.
function VipEntrance.frame(chair: number, info, view, own: boolean, free: () -> boolean, hands: (boolean) -> ())
	local now, secs, calm = os.clock(), Motion.walkSecs(chair), GuiService.ReducedMotionEnabled
	if free() then
		info.warned = info.warned or now
	end
	local go = view ~= nil and free() and now - info.warned >= WARN
	if info.waiting == "cover" then -- behind the door until everything is ready
		local into = if view and not view.motion then secs elseif calm then secs - SHORT else 0 -- (a bust cannot walk)
		info.setOff, info.seatedAt = now - into, now - into + secs
		if view and view.motion then
			view.motion.start = info.setOff
		end
		if not go then
			return
		end
		Sfx.play("bell", Street.INSIDE + Vector3.new(0, 8, 0), 0.8)
	end
	local left = info.seatedAt - now - BACK
	if calm or not own or left < LEAST then
		info.entrance = nil
	elseif go and view.motion and not CameraRig.revealing() then
		info.entrance = nil
		film(chair, info, view, left, free, hands)
	end
end

return VipEntrance
