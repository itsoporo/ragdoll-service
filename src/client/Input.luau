-- Input: one InputContext for the salon. Exposes polled state (aim, use) and press callbacks.
-- Touch: a finger on the scene aims AND uses (hold to buzz, rub to scrub, tap a bench tool to grab it). Once it
-- moves, the aim eases to TOUCH_OFFSET above the fingertip so the finger never covers the work. House Rules can turn
-- on two-thumb mode (Input.twoThumb): then a scene finger only aims and the HUD USE button works.
-- Looking round the customer: A/D walk round, W/S from higher or lower, the mouse at the left or right edge of the screen
-- (Input.edge), the right stick, the stick drawn on a phone (Input.stick, client/ViewPad), two fingers on the scene (drag,
-- pinch), the mouse wheel for distance. Never arrow keys. At the counter a push left or right goes to the next bench (Input.step).
-- Gamepad: left stick aims, RT works, right stick looks. Input.names has the words for its buttons, Input.cap the picture.
-- Zoom (right button, ZOOM key): a press goes in, the next steps back; House Rules can make it hold-to-zoom.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Input = {}
Input.aim = Vector2.new(0, 0) -- viewport pixels
Input.pointer = Vector2.new(0, 0) -- the finger or cursor itself: aim floats above a moving finger and waits while over buttons
Input.using = false
Input.zooming = false
Input.zoomHold = false
Input.jumped = false -- true for the frame the aim teleported (touch-down): Hands should glide, not swing
Input.twoThumb = false
Input.pulling = false -- the hand has hold of something (init.client, every frame): a second finger or a palm on the scene does not take that press
Input.popping = false -- empty hands and a pimple to get (init.client): a finger works up and to the left of itself, to see the spot
Input.direct = false -- blush in hand (init.client): a broad brush paints right under a rubbing finger, not above it on the eye
Input.left, Input.away, Input.up = 0, 0, 0 -- this frame's walk: radians round the customer to the left, share of the camera's range back, radians higher
Input.stick = Vector2.zero -- the phone's look stick, held by its thumb: right and up are positive
Input.step = 0 -- -1 or 1 on the frame a key or stick is pushed left or right: at the counter, the next bench that way
Input.edge = 0 -- -1..1: how far the mouse is into the left or right edge of the screen (0 while the button is down or over the HUD)

local handlers = {} -- [actionName] = {fn}
local actions = {} -- [actionName] = InputAction

local folder = ReplicatedStorage:FindFirstChild("Inputs") or Instance.new("Folder")
folder.Name = "Inputs"
folder.Parent = ReplicatedStorage

local context = Instance.new("InputContext")
context.Name = "SalonContext"
context.Enabled = true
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

local function fire(name)
	for _, fn in handlers[name] or {} do
		task.spawn(fn)
	end
end
Input.fire = fire -- run an action's handlers from UI (e.g. the touch HEAD button)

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
			fire(name)
		end)
	end
	return a
end

local K = Enum.KeyCode
local Bool = Enum.InputActionType.Bool

-- Touch is handled per finger below (TouchPosition cannot tell two thumbs apart).
local aimAction = action("Aim", Enum.InputActionType.ViewportPosition, { { KeyCode = K.MousePosition } })
local stickAction = action("AimStick", Enum.InputActionType.Direction2D, { { KeyCode = K.Thumbstick1 } })
local swingAction = action("Swing", Bool, { { KeyCode = K.ButtonL3 } })
local useAction = action("Use", Bool, { { KeyCode = K.MouseLeftButton }, { KeyCode = K.ButtonR2 } })
local zoomAction = action("Zoom", Bool, { { KeyCode = K.MouseRightButton }, { KeyCode = K.ButtonL2 } })
action("Swap", Bool, { { KeyCode = K.R }, { KeyCode = K.ButtonY } }) -- the other hand
action("Station", Bool, { { KeyCode = K.Q }, { KeyCode = K.ButtonL1 } }) -- to the counter with the tools, and back
action("BenchLeft", Bool, { { KeyCode = K.DPadLeft } }) -- (keyboard and sticks: Input.step)
action("BenchRight", Bool, { { KeyCode = K.DPadRight } })
action("Drop", Bool, { { KeyCode = K.G }, { KeyCode = K.ButtonB } })
action("Finish", Bool, { { KeyCode = K.F }, { KeyCode = K.ButtonSelect } })
action("GuardCycle", Bool, { { KeyCode = K.ButtonX } })
action("Steady", Bool, { { KeyCode = K.H }, { KeyCode = K.ButtonR1 } }) -- hold the head / let go
action("Gesture", Bool, { { KeyCode = K.Period }, { KeyCode = K.DPadDown } }) -- the row of hand signs (every letter is a tool's; Space was hit by accident)
action("Fringe", Bool, { { KeyCode = K.LeftShift }, { KeyCode = K.ButtonA } }) -- hold the hair back / let it fall
action("Rewind", Bool, { { KeyCode = K.E } }) -- pad: R3, then the REWIND key. L3 is Swing.
action("Focus", Bool, { { KeyCode = K.ButtonR3 } }) -- the keys of the HUD, with the d-pad (client/PadFocus)
action("FoldTicket", Bool, { { KeyCode = K.DPadUp } })
for i, key in { K.One, K.Two, K.Three, K.Four, K.Five, K.Six, K.Seven } do -- 6-7: makeup swatches only
	action("Key" .. i, Bool, { { KeyCode = key } })
end
for _, k in Config.TOOL_KEYS do -- one key per slot (G is Drop above): init.client takes the best tool of it
	if k[1] ~= "hands" and not Config.TOOL_BY_ID[k[1]].after then
		action("Tool_" .. k[1], Bool, { { KeyCode = K[k[3] or k[2]] } })
	end
end
local moveAction = action("Move", Enum.InputActionType.Direction2D, { { Up = K.W, Down = K.S, Left = K.A, Right = K.D }, { KeyCode = K.Thumbstick2 } })

local blockers = {} -- [who] = true: Input.setEnabled

-- Watching somebody else's salon: the HUD switches everything above off, but you can still walk round them.
local watchContext = Instance.new("InputContext")
watchContext.Name, watchContext.Enabled, watchContext.Priority, watchContext.Sink = "WatchContext", false, 2000, true
local watchMove = Instance.new("InputAction")
watchMove.Name, watchMove.Type = "Walk", Enum.InputActionType.Direction2D
binding(watchMove, { Up = K.W, Down = K.S, Left = K.A, Right = K.D })
binding(watchMove, { KeyCode = K.Thumbstick2 })
watchMove.Parent, watchContext.Parent = watchContext, folder
function Input.watch(on: boolean)
	watchContext.Enabled = on
end

-- Watching, with no menu over the salon but the watching itself.
local function walking(): boolean
	local only = next(blockers)
	return watchContext.Enabled and only == "modal" and next(blockers, only) == nil
end

function Input.on(name: string, fn: () -> ())
	handlers[name] = handlers[name] or {}
	table.insert(handlers[name], fn)
end

-- Touch buttons come from the HUD (or other modules): {Use=, Swap=, Station=, ...} GuiButtons.
local useButtonDown = false
function Input.bindButtons(buttons)
	for name, button in buttons do
		local a = actions[name]
		if a then
			binding(a, { UIButton = button })
		end
		if name == "Use" then
			button.InputBegan:Connect(function(io)
				if io.UserInputType == Enum.UserInputType.Touch then
					useButtonDown = true
				end
			end)
			button.InputEnded:Connect(function(io)
				if io.UserInputType == Enum.UserInputType.Touch then
					useButtonDown = false
				end
			end)
		end
	end
end

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local function overButton(pos: Vector2)
	for _, gui in playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y) do
		if gui.Visible and (gui.Active or gui:IsA("GuiButton")) then -- Active: blank paper between the buttons of a panel
			return true
		end
	end
	return false
end
Input.overButton = overButton

-- The wheel reports discrete deltas, including several between renders. Polling a direction
-- and multiplying by frame time loses notches, especially on fast displays.
local wheel = 0
UserInputService.InputChanged:Connect(function(io, processed)
	if io.UserInputType == Enum.UserInputType.MouseWheel and context.Enabled and not processed
		and not overButton(UserInputService:GetMouseLocation() - GuiService:GetGuiInset()) then
		wheel += io.Position.Z
	end
end)

-- Preserve a press even when the matching release comes before the next render.
local tapped, paired = nil, false
useAction.Pressed:Connect(function()
	if context.Enabled and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local at = UserInputService:GetMouseLocation()
		if not overButton(at - GuiService:GetGuiInset()) then
			tapped = at
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- Touch: the first finger that lands on the scene (not on a button) owns the aim.
local TOUCH_OFFSET = 56 -- px (logical points on phones, ~9 mm): aim this far above a moving finger
-- Where to hold a finger so that the popping hand works at p: the inverse of the offset in Input.update.
function Input.under(p: Vector2): Vector2
	return p + Vector2.new(TOUCH_OFFSET, math.min(TOUCH_OFFSET, math.max(0, workspace.CurrentCamera.ViewportSize.Y - p.Y) * 0.375)) -- 0.6 / 1.6
end
local TOUCH_SLOP = 10 -- px of movement before the offset eases in (taps and holds act right under the finger)
local finger = nil -- {io, start: Vector2, pos: Vector2, moved: boolean, offset: 0..1, sampled: boolean}
local pair = nil -- {[InputObject] = Vector2}: neither aims nor uses
local dragged, lifted, pinched = 0, 0, 0 -- px since the last frame: both fingers right, both down, and closer together
local function pairShape(): (number, number, number) -- centre X and Y, distance between them
	local _, a = next(pair)
	local b = a
	for _, p in pair do
		b = if p ~= a then p else b
	end
	return (a.X + b.X) / 2, (a.Y + b.Y) / 2, (a - b).Magnitude
end
local pendingJump = false

local function touchPos(io: InputObject): Vector2
	-- InputObject.Position is in GUI space (below the top bar inset); aim is in viewport pixels
	return Vector2.new(io.Position.X, io.Position.Y) + GuiService:GetGuiInset()
end

UserInputService.TouchStarted:Connect(function(io, processed)
	if processed or pair or not (context.Enabled or walking()) then
		return
	end
	local pos = touchPos(io)
	if overButton(pos - GuiService:GetGuiInset()) then
		return
	end
	if finger and Input.pulling then
		return
	elseif finger then
		pair, finger = { [finger.io] = finger.pos, [io] = pos }, nil
		tapped, paired, pendingJump = nil, true, true
		return
	end
	finger = { io = io, start = pos, pos = pos, moved = false, offset = 0 }
	pendingJump = true -- never join the last stroke to the new finger
end)
UserInputService.TouchMoved:Connect(function(io)
	if pair and pair[io] then
		local x, y, gap = pairShape()
		pair[io] = touchPos(io)
		local x2, y2, gap2 = pairShape()
		dragged, lifted, pinched = dragged + x2 - x, lifted + y2 - y, pinched + gap - gap2
	elseif finger and finger.io == io then
		local pos = touchPos(io)
		if not context.Enabled then -- watching: there are no hands to aim, so one finger looks round as well
			dragged, lifted = dragged + pos.X - finger.pos.X, lifted + pos.Y - finger.pos.Y
		end
		finger.pos = pos
		if (finger.pos - finger.start).Magnitude > TOUCH_SLOP then
			finger.moved = true
		end
	end
end)
UserInputService.TouchEnded:Connect(function(io)
	if finger and finger.io == io then
		if not finger.sampled and not finger.moved and not Input.twoThumb then
			tapped = finger.start
		end
		finger = nil
	elseif pair and pair[io] then
		pair = nil -- the one still down does nothing until it lifts
	end
end)

----------------------------------------------------------------------------------------------------
local WALK, TILT = 2.8, 1.7 -- radians a second at full stick or key: round the customer, up and down
local EDGE = 0.05 -- share of the screen's width at each side where the mouse looks round
local cursor = Vector2.zero -- where the player points; Input.aim follows it, except over the HUD's buttons
local parked = false
local lastAimState = Vector2.zero
local padAim = false
local rawUse, blockUse = false, false
local consumed = false
function Input.consumeUse()
	consumed, Input.using = true, false
end
local pushed = 0 -- the way the look keys or stick were pushed last frame

local zoomed = false
function Input.unzoom()
	zoomed, Input.zooming = false, false
end
Input.on("Zoom", function()
	local desk = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	if not (desk and overButton(cursor - GuiService:GetGuiInset())) then
		zoomed = not zoomed
	end
end)

function Input.update(dt: number, canSwing: boolean?)
	local camera = workspace.CurrentCamera
	local vp = camera.ViewportSize
	Input.jumped, pendingJump = pendingJump, false
	Input.pulling = false
	Input.pairing, paired = pair ~= nil or paired, false
	local tap = tapped
	tapped = nil
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	if not context.Enabled then
		Input.using, Input.zooming, rawUse, blockUse = false, false, false, false
		Input.left, Input.up, Input.away, Input.step, Input.edge, pushed = 0, 0, 0, 0, 0, 0
		if walking() then -- (a menu over the watched salon: lobby, pad, upgrade)
			local walk = watchMove:GetState()
			walk = if typeof(walk) == "Vector2" and walk.Magnitude > 0.15 then walk else Vector2.zero
			Input.left, Input.up = dragged / vp.Y * 2.4 - walk.X * WALK * dt, lifted / vp.Y * 1.6 + walk.Y * TILT * dt
			Input.away = pinched / vp.Y * 1.8 -- (a phone has no keys: drag round them, pinch nearer or further)
			dragged, lifted, pinched = 0, 0, 0
		end
		return
	end

	local state = aimAction:GetState()
	if not pad and typeof(state) == "Vector2" and state.X >= 0 and (padAim or state ~= lastAimState) then
		lastAimState = state
		cursor = state
	end
	if finger then
		finger.sampled = true
		if finger.moved then
			finger.offset = math.min(1, finger.offset + dt / 0.15)
		end
		local e = finger.offset * finger.offset * (3 - 2 * finger.offset)
		-- A fixed lift left the bottom strip unreachable. Fade it out near the bottom edge.
		local lift = math.min(TOUCH_OFFSET, math.max(0, vp.Y - finger.pos.Y) * 0.6)
		-- popping is all about the one spot: from the touch on, the hands are clear of the finger, not only once it moves
		local p = finger.pos - (if Input.popping then Vector2.new(TOUCH_OFFSET, lift) elseif Input.direct then Vector2.zero else Vector2.new(0, lift * e))
		cursor = Vector2.new(math.clamp(p.X, 0, vp.X), math.clamp(p.Y, 0, vp.Y))
	end
	if tap and not pad then
		cursor = tap
		lastAimState = tap
	elseif pad then
		if not padAim then
			cursor = vp / 2
		end
		local stick = stickAction:GetState()
		if typeof(stick) == "Vector2" and stick.Magnitude > 0.15 then
			-- Remap the whole travel beyond the dead zone. Tiny brow strokes start at zero speed.
			local travel = (math.min(stick.Magnitude, 1) - 0.15) / 0.85
			-- A normal sweep cannot reach Swing.FAST. Only a deliberate stick click
			-- with an empty hand allows one, still subject to the same distance and contact rules.
			local fast = canSwing and swingAction:GetState() == true and useAction:GetState() ~= true
			cursor += Vector2.new(stick.X, -stick.Y).Unit * travel ^ 2 * dt * vp.Y * (if fast then 8 else 1.1)
		end
	elseif cursor.X <= 0 then -- before the first mouse move the action reports (0, inset): use the cursor or the centre
		local m = UserInputService:GetMouseLocation()
		cursor = if m.X > 0 and m.Y > 0 and m.X < vp.X and m.Y < vp.Y then m else vp / 2
	end
	Input.jumped = Input.jumped or pad ~= padAim
	padAim = pad
	-- a cursor parked outside the window sent the hand (and a screen-wide arm) off to nowhere
	cursor = Vector2.new(math.clamp(cursor.X, 0, vp.X), math.clamp(cursor.Y, 0, vp.Y))
	Input.pointer = if finger then finger.pos else cursor

	local down = (useAction:GetState() == true or tap ~= nil) and not Input.pairing
	-- RT never clicks a GUI. A HUD key over the hair or a bench must not eat that stroke.
	local onButton = not pad and not useButtonDown and overButton(cursor - GuiService:GetGuiInset())
	if down and not rawUse then
		blockUse = onButton -- a click that lands on HUD buttons is not a hand action
	end
	rawUse = down
	-- the hand waits where it was while the mouse is among the HUD's buttons (unless it got there working), then glides back
	local wait = onButton and finger == nil and not (down and not blockUse) and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	Input.overUI = wait or (blockUse and down)
	if not wait then
		Input.jumped = Input.jumped or parked
		Input.aim = cursor
	end
	parked = wait
	local using = (down and not blockUse) or (finger ~= nil and not Input.twoThumb)
	consumed = consumed and using
	Input.using = using and not consumed
	Input.overUI = Input.overUI or consumed
	Input.zooming = if Input.zoomHold then zoomAction:GetState() == true else zoomed
	local x = cursor.X / math.max(vp.X, 1)
	local rim = x < 0.012 or x > 0.988 -- the very edge counts even where the ticket or the tools lie along it
	local free = not down and (rim or not onButton) and finger == nil and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	Input.edge = if not free then 0 elseif x < EDGE then x / EDGE - 1 elseif x > 1 - EDGE then 1 - (1 - x) / EDGE else 0

	local move = if Input.stick ~= Vector2.zero then Input.stick else moveAction:GetState()
	move = if typeof(move) == "Vector2" and move.Magnitude > 0.15 then move else Vector2.zero
	local push = if math.abs(move.X) > (if pad and pushed ~= 0 then 0.32 else 0.5) then math.sign(move.X) else 0
	Input.step = if push ~= pushed then push else 0
	pushed = push
	-- dragging the scene to the right is walking to the left, dragging it down is looking from higher
	Input.left, Input.up = dragged / vp.Y * 2.4 - move.X * WALK * dt, lifted / vp.Y * 1.6 + move.Y * TILT * dt
	Input.away = pinched / vp.Y * 1.8 - wheel * 0.1
	wheel = 0
	dragged, lifted, pinched = 0, 0, 0
	if Input.away ~= 0 then
		Input.unzoom()
	end
end

function Input.preferred()
	return UserInputService.PreferredInput
end

function Input.inPlay(): boolean
	return context.Enabled
end

-- What is printed on a button of the pad in use.
local XBOX = {
	[K.ButtonA] = "A", [K.ButtonB] = "B", [K.ButtonX] = "X", [K.ButtonY] = "Y", [K.ButtonL1] = "LB", [K.ButtonR1] = "RB", [K.ButtonL2] = "LT", [K.ButtonR2] = "RT", [K.ButtonSelect] = "View",
}
local PLAYSTATION = {
	[K.ButtonA] = "Cross", [K.ButtonB] = "Circle", [K.ButtonX] = "Square", [K.ButtonY] = "Triangle", [K.ButtonL1] = "L1", [K.ButtonR1] = "R1", [K.ButtonL2] = "L2", [K.ButtonR2] = "R2", [K.ButtonSelect] = "Touchpad",
}
function Input.label(code: Enum.KeyCode): string
	local sony = UserInputService:GetStringForKeyCode(K.ButtonA) == "ButtonCross"
	if sony and UserInputService:GetStringForKeyCode(code) == "ButtonShare" then
		return "Share"
	end
	return (if sony then PLAYSTATION else XBOX)[code]
end

-- What the controls are called on this device, for hints.
function Input.names(): { hold: string, fringe: string, swap: string, drag: string, click: string, station: string, look: string }
	local pref = UserInputService.PreferredInput
	if pref == Enum.PreferredInput.Touch then
		return { hold = "HEAD", fringe = "HAIR", swap = "the two hands", drag = "Drag", click = "a tap", station = "TOOLS", look = "the stick" }
	elseif pref == Enum.PreferredInput.Gamepad then
		return {
			hold = Input.label(K.ButtonR1), fringe = Input.label(K.ButtonA), swap = Input.label(K.ButtonY), drag = "Hold " .. Input.label(K.ButtonR2) .. " and move",
			click = "a tap of " .. Input.label(K.ButtonR2), station = Input.label(K.ButtonL1), look = "the right stick",
		}
	end
	return { hold = "HOLD HEAD (H)", fringe = "SHIFT", swap = "R", drag = "Drag", click = "a click", station = "Q", look = "A / D and W / S" }
end

-- What to draw on a keycap for an action: the pad's own button (Ui.keycap shows its picture), or `key` for everybody else.
function Input.cap(name: string, key: string): string | Enum.KeyCode
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		for _, b in actions[name]:GetChildren() do
			local code = b:IsA("InputBinding") and b.KeyCode.Name or ""
			if string.find(code, "^Button") or string.find(code, "^DPad") or string.find(code, "^Thumbstick") then
				return b.KeyCode
			end
		end
	end
	return key
end

-- The hands and the camera stop listening while anybody (`who`) has the screen: a card of the HUD, a menu under the pad's focus.
function Input.setEnabled(on: boolean, who: string?)
	blockers[who or "modal"] = if on then nil else true
	context.Enabled = next(blockers) == nil
	if not context.Enabled then
		finger, pair = nil, nil
		tapped, paired, pendingJump = nil, false, true
		consumed = false
		dragged, lifted, pinched, wheel = 0, 0, 0, 0
		zoomed = false
	end
end

----------------------------------------------------------------------------------------------------
-- Haptics (phones with a motor, gamepads). Waveforms from design/research/gamefeel.md 3.0.8: {ms, value}.
local HAPTICS = {
	tick = { { 0, 0.35 }, { 12, 0.35 }, { 13, 0 } },
	soft = { { 0, 0.3 }, { 30, 0.15 }, { 45, 0 } },
	grab = { { 0, 0.5 }, { 20, 0.25 }, { 35, 0 } },
	pop = { { 0, 0.6 }, { 40, 0 } },
	popPerfect = { { 0, 1 }, { 25, 0.6 }, { 90, 0 } },
	slap = { { 0, 1 }, { 40, 0.8 }, { 160, 0 } },
	thud = { { 0, 0.7 }, { 300, 0 } },
}
local effects = {}
local lastHaptic = 0
Input.hapticsOn = true

function Input.haptic(name: string)
	local pref = UserInputService.PreferredInput
	if not Input.hapticsOn or pref == Enum.PreferredInput.KeyboardAndMouse or not HAPTICS[name] then
		return
	end
	local now = os.clock()
	if now - lastHaptic < 0.06 then
		return -- stacked ticks add up on Android
	end
	lastHaptic = now
	local e = effects[name]
	if not e then
		local ok, made = pcall(function()
			local h = Instance.new("HapticEffect")
			h.Type = Enum.HapticEffectType.Custom
			local keys = {}
			for _, k in HAPTICS[name] do
				table.insert(keys, FloatCurveKey.new(k[1], k[2], Enum.KeyInterpolationMode.Linear))
			end
			h:SetWaveformKeys(keys)
			h.Parent = workspace
			return h
		end)
		e = if ok then made else false
		effects[name] = e
	end
	if e then
		e:Play()
	end
end

return Input
