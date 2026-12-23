-- Input: one InputContext for the salon. Exposes polled state (aim, use) and press callbacks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local Input = {}
Input.aim = Vector2.new(0, 0) -- viewport pixels
Input.using = false
Input.zooming = false

local handlers = {} -- [actionName] = {fn}
local actions = {} -- [actionName] = InputAction

local folder = ReplicatedStorage:FindFirstChild("Inputs") or Instance.new("Folder")
folder.Name = "Inputs"
folder.Parent = ReplicatedStorage

local context = Instance.new("InputContext")
context.Name = "SalonContext"
context.Priority = 2000 -- above the default PlayerScripts contexts
context.Sink = true
context.Parent = folder

local function binding(action, props)
	local b = Instance.new("InputBinding")
	for k, v in props do
		b[k] = v
	end
	b.Parent = action
	return b
end

local function action(name, kind, bindings)
	local a = Instance.new("InputAction")
	a.Name = name
	a.Type = kind or Enum.InputActionType.Bool
	for _, props in bindings do
		binding(a, props)
	end
	a.Parent = context
	actions[name] = a
	if a.Type == Enum.InputActionType.Bool then
		a.Pressed:Connect(function()
			for _, fn in handlers[name] or {} do
				task.spawn(fn)
			end
		end)
	end
	return a
end

local K = Enum.KeyCode
local Bool = Enum.InputActionType.Bool

local aimAction = action("Aim", Enum.InputActionType.ViewportPosition, {
	{ KeyCode = K.MousePosition },
	{ KeyCode = K.TouchPosition },
})
local stickAction = action("AimStick", Enum.InputActionType.Direction2D, { { KeyCode = K.Thumbstick1 } })
local useAction = action("Use", Bool, { { KeyCode = K.MouseLeftButton }, { KeyCode = K.ButtonR2 } })
local zoomAction = action("Zoom", Bool, { { KeyCode = K.MouseRightButton }, { KeyCode = K.ButtonL2 } })
action("Swap", Bool, { { KeyCode = K.Tab }, { KeyCode = K.ButtonY } })
action("TurnLeft", Bool, { { KeyCode = K.A }, { KeyCode = K.Left }, { KeyCode = K.DPadLeft } })
action("TurnRight", Bool, { { KeyCode = K.D }, { KeyCode = K.Right }, { KeyCode = K.DPadRight } })
action("SpinLeft", Bool, { { KeyCode = K.Q }, { KeyCode = K.ButtonL1 } })
action("SpinRight", Bool, { { KeyCode = K.E }, { KeyCode = K.ButtonR1 } })
action("Drop", Bool, { { KeyCode = K.G }, { KeyCode = K.ButtonB } })
action("Finish", Bool, { { KeyCode = K.F }, { KeyCode = K.ButtonSelect } })
action("Chair", Bool, { { KeyCode = K.C } })
action("GuardCycle", Bool, { { KeyCode = K.ButtonX } })
for i, key in { K.One, K.Two, K.Three, K.Four, K.Five } do
	action("Guard" .. i, Bool, { { KeyCode = key } })
end
local wheelAction = action("Wheel", Enum.InputActionType.Direction1D, { { KeyCode = K.MouseWheel } })

function Input.on(name: string, fn: () -> ())
	handlers[name] = handlers[name] or {}
	table.insert(handlers[name], fn)
end

-- Touch buttons come from the HUD: {Use=, Swap=, TurnLeft=, ...} GuiButtons.
local touchButtons = {}
function Input.bindButtons(buttons)
	for name, button in buttons do
		local a = actions[name]
		if a then
			binding(a, { UIButton = button })
			table.insert(touchButtons, button)
		end
	end
end

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local function overButton(pos: Vector2)
	for _, gui in playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y) do
		if gui:IsA("GuiButton") and gui.Visible then
			return true
		end
	end
	return false
end

local wheelAccum = 0
local lastAimState = Vector2.zero
local virtualAim = nil
local rawUse, blockUse = false, false

function Input.update(dt: number)
	local camera = workspace.CurrentCamera
	local vp = camera.ViewportSize
	local state = aimAction:GetState()
	if typeof(state) == "Vector2" and state.X >= 0 and state ~= lastAimState then
		lastAimState = state
		-- a press on a touch button also moves the touch position; ignore those
		local inset = GuiService:GetGuiInset()
		if not overButton(state - inset) then
			Input.aim = state
			virtualAim = nil
		end
	end
	local stick = stickAction:GetState()
	if typeof(stick) == "Vector2" and stick.Magnitude > 0.15 then
		virtualAim = (virtualAim or Input.aim) + Vector2.new(stick.X, -stick.Y) * dt * vp.Y * 0.9
		virtualAim = Vector2.new(math.clamp(virtualAim.X, 0, vp.X), math.clamp(virtualAim.Y, 0, vp.Y))
		Input.aim = virtualAim
	end
	if Input.aim.X <= 0 and Input.aim.Y <= 0 then
		Input.aim = vp / 2
	end
	local down = useAction:GetState() == true
	if down and not rawUse then
		-- a click that lands on HUD buttons is not a hand action
		blockUse = UserInputService.PreferredInput ~= Enum.PreferredInput.Touch
			and overButton(Input.aim - GuiService:GetGuiInset())
	end
	rawUse = down
	Input.using = down and not blockUse
	Input.zooming = zoomAction:GetState() == true

	-- MouseWheel reports notches per second; integrate into notches
	local w = wheelAction:GetState()
	if typeof(w) == "number" and w ~= 0 then
		wheelAccum += w * dt
		if math.abs(wheelAccum) >= 1 then
			local step = if wheelAccum > 0 then "WheelUp" else "WheelDown"
			wheelAccum = 0
			for _, fn in handlers[step] or {} do
				task.spawn(fn)
			end
		end
	else
		wheelAccum = 0
	end
end

function Input.preferred()
	return UserInputService.PreferredInput
end

function Input.setEnabled(on: boolean)
	context.Enabled = on
end

return Input
