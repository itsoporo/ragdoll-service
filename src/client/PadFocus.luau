-- PadFocus: menus on a gamepad. A menu that is on screen takes the pad: the d-pad and the left stick walk its keys, A presses, B
-- closes, and the hands and the camera do not hear any of it (Input.setEnabled). In play, R3 does the same for the keys of the HUD
-- (bell, chairs, shop, rules, book, card), for one press.
--   PadFocus.menu(root, close?, first?)   root = the menu's GuiObject. Call it when the menu is built: it counts while it is
--                                         visible and is forgotten once destroyed; of several, the one registered last has the pad.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Input = require(script.Parent:WaitForChild("Input"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local PadFocus = {}

local K = Enum.KeyCode
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local menus = {} -- {root, close, first}, newest last
local top: any = nil -- the one that has the pad
local hud: ScreenGui? = nil
local onHud = false -- R3: walking the keys of the HUD
local blocked = false

function PadFocus.menu(root: GuiObject, close: (() -> ())?, first: GuiObject?)
	root.SelectionGroup = true -- the d-pad does not step out of it to the HUD behind
	local stop = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorUp, root.SelectionBehaviorDown, root.SelectionBehaviorLeft, root.SelectionBehaviorRight = stop, stop, stop, stop
	table.insert(menus, { root = root, close = close, first = first })
end

local function onScreen(o: Instance): boolean
	local at: Instance? = o
	while at and at ~= playerGui do
		if (at:IsA("GuiObject") and not at.Visible) or (at:IsA("LayerCollector") and not at.Enabled) then
			return false
		end
		at = at.Parent
	end
	return at ~= nil
end

local function select(root: Instance, first: GuiObject?)
	if first and onScreen(first) then
		GuiService.SelectedObject = first
	else
		GuiService:Select(root)
	end
end

local function leaveHud()
	if onHud then
		onHud = false
		GuiService.SelectedObject = nil
	end
end

-- The press that closed a menu is still down: it is not a drop, nor a hold of the hair.
local function pressing(): boolean
	for _, key in { K.ButtonA, K.ButtonB, K.ButtonR3 } do
		if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key) then
			return true
		end
	end
	return false
end

local function step()
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local now = nil
	for i = #menus, 1, -1 do
		local m = menus[i]
		if not m.root:IsDescendantOf(playerGui) then
			table.remove(menus, i)
		elseif pad and not now and onScreen(m.root) then
			now = m
		end
	end
	if now or not pad then
		leaveHud()
	end
	local at = GuiService.SelectedObject
	if now ~= top then
		top = now
		if now then
			select(now.root, now.first)
		elseif not onHud then
			GuiService.SelectedObject = nil
		end
	elseif now and not (at and at:IsDescendantOf(now.root) and onScreen(at)) then
		select(now.root, now.first) -- the page was turned: its keys are other keys
	elseif onHud and hud and not (at and onScreen(at)) then
		if hud.Enabled then
			select(hud)
		else
			leaveHud()
		end
	end
	local block = now ~= nil or onHud
	if block ~= blocked and (block or not pressing()) then
		blocked = block
		Input.setEnabled(not block, "pad")
	end
end

-- hudGui: the ScreenGui with the keys of the play screen.
function PadFocus.init(hudGui: ScreenGui)
	hud = hudGui
	GuiService.AutoSelectGuiEnabled = false -- the View button rings the bell (Input "Finish")
	local frame = Ui.frame({ Name = "PadRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 14, 1, 14) }, { Ui.corner(16), Ui.stroke(6, Ui.C.cuff) })
	playerGui.SelectionImageObject = frame
	Input.on("Focus", function()
		if not top and hud and hud.Enabled then
			onHud = true
			select(hud)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == K.ButtonB and top then
			if top.close then
				top.close()
			end
		elseif blocked and (input.KeyCode == K.ButtonB or input.KeyCode == K.ButtonR3) then
			leaveHud()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == K.ButtonA then
			task.defer(leaveHud) -- one press, then back to work (deferred: the key itself hears it first)
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return PadFocus
