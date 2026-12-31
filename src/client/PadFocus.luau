-- PadFocus: menus on a gamepad. A menu that is on screen takes the pad: the d-pad and the left stick walk its keys, A presses, B
-- closes, and the hands and the camera do not hear any of it (Input.setEnabled). In play, R3 does the same for the keys of the HUD
-- (bell, chairs, shop, rules, book, card), for one press.
--   PadFocus.menu(root, close?, first?, beside?)   root = the menu's GuiObject. Call it when the menu is built: it counts while it is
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
local menus = {} -- {root, close, first, last = the key it was on, at = the middle of that key}, newest last
local top: any = nil -- the one that has the pad
local hud: ScreenGui? = nil
local onHud = false -- R3: walking the keys of the HUD
local blocked = false
local lost = false -- the key under the pad went a frame ago
local shortcuts = {} -- buttons in another ScreenGui (the card and the book)
local titleKey: GuiObject? = nil
local scroll = Instance.new("InputAction")
scroll.Name, scroll.Type = "ScrollPage", Enum.InputActionType.Direction2D
local scrollBinding = Instance.new("InputBinding")
scrollBinding.KeyCode, scrollBinding.Parent = K.Thumbstick2, scroll
local navigation = Instance.new("InputContext")
navigation.Name, navigation.Enabled, navigation.Priority, navigation.Sink = "PageContext", false, 2100, true
scroll.Parent = navigation
navigation.Parent = game:GetService("ReplicatedStorage"):WaitForChild("Inputs")

function PadFocus.onHud(): boolean
	return onHud
end

function PadFocus.shortcut(button: GuiObject, title: boolean?)
	if title then
		titleKey = button
	else
		table.insert(shortcuts, button)
		button.Destroying:Connect(function()
			table.remove(shortcuts, table.find(shortcuts, button))
		end)
	end
end

function PadFocus.menu(root: GuiObject, close: (() -> ())?, first: GuiObject?, beside: GuiObject?)
	root.SelectionGroup = true -- the d-pad does not step out of it to the HUD behind
	local stop = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorUp, root.SelectionBehaviorDown, root.SelectionBehaviorLeft, root.SelectionBehaviorRight = stop, stop, stop, stop
	-- The title (with the separate card key) can be rebuilt under the save picker on a device change.
	table.insert(menus, if beside then 1 else #menus + 1, { root = root, close = close, first = first, beside = beside })
end

local function onScreen(o: Instance): boolean
	local at: Instance? = o
	while at and at ~= playerGui do
		if (at:IsA("GuiObject") and (not at.Visible or not at.Interactable)) or (at:IsA("LayerCollector") and not at.Enabled) then
			return false
		end
		at = at.Parent
	end
	return at ~= nil
end

-- Is this menu on screen with no other one, on any device?
function PadFocus.alone(root: GuiObject): boolean
	for _, m in menus do
		if m.root ~= root and onScreen(m.root) then
			return false
		end
	end
	return onScreen(root)
end

local function available(o: GuiObject?): boolean
	return o ~= nil and o.Selectable and o.Interactable and onScreen(o)
end

local function belongs(m, o: GuiObject?): boolean
	if not o or not available(o) then
		return false
	elseif m then
		return o:IsDescendantOf(m.root) or (m.beside ~= nil and o == titleKey)
	end
	return hud ~= nil and (o:IsDescendantOf(hud) or table.find(shortcuts, o) ~= nil)
end

local function centre(o: GuiObject): Vector2
	return o.AbsolutePosition + o.AbsoluteSize / 2
end

-- A page that was drawn again under the pad: the key where the lost one was, not the tab or the cross.
local function nearest(m): GuiObject?
	local best, gap = nil, math.huge
	for _, o in if m.at then m.root:GetDescendants() else {} do
		if (o:IsA("GuiButton") or o:IsA("TextBox")) and available(o) then
			local d = (centre(o) - m.at).Magnitude
			if d < gap then
				best, gap = o, d
			end
		end
	end
	return best
end

local function select(m)
	local near = m and not belongs(m, m.last) and nearest(m)
	-- Remember the opener under another sheet, but never a hidden or replaced key.
	if m and belongs(m, m.last) then
		GuiService.SelectedObject = m.last
	elseif near then
		GuiService.SelectedObject = near
	elseif m and belongs(m, m.first) then
		GuiService.SelectedObject = m.first
	else
		GuiService:Select(if m then m.root else hud :: ScreenGui)
	end
end

-- A linear route in addition to spatial navigation. This also reaches isolated keys,
-- e.g. the book on its own screen or the last item below the fold of a long list.
local function cycle(dir: number)
	local root = if top then top.root else hud
	if not root then
		return
	end
	local keys = {}
	for _, o in root:GetDescendants() do
		if (o:IsA("GuiButton") or o:IsA("TextBox")) and available(o) then
			table.insert(keys, o)
		end
	end
	if not top then
		for _, o in shortcuts do
			if available(o) then
				table.insert(keys, o)
			end
		end
	elseif top.beside and available(titleKey) then
		table.insert(keys, titleKey)
	end
	if #keys > 0 then
		local i = table.find(keys, GuiService.SelectedObject) or 0
		GuiService.SelectedObject = keys[(i - 1 + dir) % #keys + 1]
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
	for _, key in { K.ButtonA, K.ButtonB, K.ButtonR3, K.ButtonR2, K.ButtonL2, K.ButtonL1, K.ButtonR1 } do
		if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key) then
			return true
		end
	end
	return false
end

local function busy(): boolean
	return GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil
end

local function step(dt)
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
	if now or not pad or (hud and not hud.Enabled) then
		leaveHud()
	end
	if pad and busy() then
		navigation.Enabled = false
		if not blocked then
			blocked = true
			Input.setEnabled(false, "pad")
		end
		return
	end
	local at = GuiService.SelectedObject
	if now and now.beside and titleKey and titleKey.Parent and now.beside.NextSelectionLeft ~= titleKey then
		now.beside.NextSelectionLeft, titleKey.NextSelectionRight = titleKey, now.beside
	end
	if now ~= top then
		top = now
		if now then
			now.list = now.root:FindFirstChildWhichIsA("ScrollingFrame", true)
			select(now)
		elseif not onHud then
			GuiService.SelectedObject = nil
		end
	elseif (now or onHud) and not belongs(now, at) then
		lost = now ~= nil and now.at ~= nil and not lost -- new keys have their places a frame later
		if not lost then
			select(now)
		end
	elseif now then
		now.last, now.at, lost = at, centre(at), false
	end
	-- Read-only pages (goals, regulars, boards) can be longer than a screen without
	-- a single button to pull them into view. Keep the d-pad free for actual keys.
	-- Among the keys of the HUD it scrolls a long ticket (HudSlip).
	local list = if now then now.list elseif onHud and hud then hud:FindFirstChild("Slip", true) else nil
	navigation.Enabled = list ~= nil and onScreen(list)
	if navigation.Enabled then
		local y = scroll:GetState().Y
		if math.abs(y) > 0.18 then
			local pos = list.CanvasPosition
			local height = list.AbsoluteWindowSize.Y
			local limit = math.max(0, list.AbsoluteCanvasSize.Y - height)
			list.CanvasPosition = Vector2.new(pos.X, math.clamp(pos.Y - y * height * 1.6 * dt, 0, limit))
		end
	end
	local block = now ~= nil or onHud
	if block ~= blocked and (block or not pad or not pressing()) then
		blocked = block
		Input.setEnabled(not block, "pad")
	end
end

-- hudGui: the ScreenGui with the keys of the play screen.
function PadFocus.init(hudGui: ScreenGui)
	hud = hudGui
	GuiService.AutoSelectGuiEnabled = false -- the View button rings the bell (Input "Finish")
	-- SelectionImageObject uses the selected button's top left and ignores AnchorPoint.
	local frame = Ui.frame({ Name = "PadRing", Position = UDim2.fromOffset(-7, -7), Size = UDim2.new(1, 14, 1, 14) }, { Ui.corner(16), Ui.stroke(6, Ui.C.cuff) })
	playerGui.SelectionImageObject = frame
	Input.on("Focus", function()
		if not top and hud and hud.Enabled and not busy() then
			onHud = true
			select(nil)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if busy() then
			return
		elseif input.KeyCode == K.ButtonB and top then
			if top.close then
				top.close()
			end
		elseif blocked and (input.KeyCode == K.ButtonB or input.KeyCode == K.ButtonR3) then
			leaveHud()
		elseif (top or onHud) and (input.KeyCode == K.ButtonL2 or input.KeyCode == K.ButtonR2) then
			cycle(if input.KeyCode == K.ButtonL2 then -1 else 1)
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
