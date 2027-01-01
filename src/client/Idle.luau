-- Tells the server that somebody is at the controls, so that a salon where nobody is can pause itself (server/Room.asleep), and
-- brings up the pause sheet when it did. Any key, click, finger, mouse move or stick counts, on the scene, in a menu or while typing.
-- Also says when a shop is open here, for whoever watches (server/Room.inShop).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local HudPause = require(script.Parent:WaitForChild("HudPause"))
local Input = require(script.Parent:WaitForChild("Input"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))

local Idle = {}
local EVERY = 5 -- seconds between two reports at the most
local DEAD = 0.25 -- a worn stick or trigger never rests at zero
local K, T = Enum.KeyCode, Enum.UserInputType
local ANALOG = { [K.Thumbstick1] = true, [K.Thumbstick2] = true, [K.ButtonL2] = true, [K.ButtonR2] = true }
local SENSOR = { [T.Accelerometer] = true, [T.Gyro] = true }

local touched, unsaid, saidAt = false, true, -EVERY
local inShop = false -- as the server knows it

local function heard(io)
	touched = touched or not SENSOR[io.UserInputType] and (not ANALOG[io.KeyCode] or io.Position.Magnitude > DEAD)
end

-- hooks: busy() = a film or reveal has the screen, and asks for nothing; free() = room for the pause sheet; open() = the pause key;
-- inShop() = the catalogue or the supply truck is in front of them
function Idle.start(hooks)
	UserInputService.InputBegan:Connect(heard)
	UserInputService.InputChanged:Connect(heard)
	task.spawn(function()
		while true do
			task.wait(1)
			-- (a tool or a walking key held still sends no events)
			local here = touched or Input.using or Input.left ~= 0 or Input.up ~= 0
			touched = false
			unsaid = unsaid or here or hooks.busy()
			if unsaid and os.clock() - saidAt >= EVERY then
				unsaid, saidAt = false, os.clock()
				Net.get().Shop:FireServer("awake")
			end
			if hooks.inShop() ~= inShop then
				inShop = not inShop
				Net.get().Shop:FireServer("inShop", inShop)
			end
			if Lobby.shared.idle and not Lobby.watch then
				HudPause.idle(hooks.free(), here, hooks.open)
			end
		end
	end)
end

return Idle
