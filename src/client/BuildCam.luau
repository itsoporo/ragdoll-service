-- The builder's camera, pointer and grid (client/HudBuild draws and decides).
-- Mouse: drag looks round, the wheel zooms, a click without a drag is a click. WASD moves over the floor. Never arrow keys.
-- Touch: one finger looks round, or carries the piece in hand; two fingers move, pinch and twist.
-- Pad: left stick moves, right stick looks, LT / RT zoom; the middle of the screen points.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local F = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Furnishings"))
local Input = require(script.Parent:WaitForChild("Input"))

local BuildCam = {}
local K = Enum.KeyCode
local FOV, NEAR, FAR = 60, 5, 36
local LOW, HIGH = math.rad(-86), math.rad(35)
local SLOP = 6 -- px a press may wander and still be a click
local BOX_LO, BOX_HI = Vector3.new(-33, 1.5, -19), Vector3.new(33, 34, 9.4) -- where the camera may be
-- What it looks at for each kind of piece: height, tilt, distance
local STAND = { floor = { 1.5, -52, 26 }, wall = { 8, -8, 22 }, ceiling = { 11, 26, 13 } }

local handlers = nil -- while open: {click(), turn(dir), cancel(), store(), tray()}
local conns = {}
local carrying, kind = false, "floor"
local focus, yaw, tilt, dist = Vector3.zero, 0, 0, 0 -- eased towards the ones below
local toFocus, toYaw, toTilt, toDist = Vector3.zero, 0, 0, 0
local press = nil -- the mouse button that is down: {io, at, moved}
local fingers, paired = {}, false -- [InputObject] = {start, pos, moved}; paired: until the last of two fingers lifts
local touched = nil -- where a finger last pointed
local roofless, roof = false, {}
local grid: Folder? = nil

----------------------------------------------------------------------------------------------------
local context = Instance.new("InputContext")
context.Name, context.Enabled, context.Priority, context.Sink = "BuildContext", false, 2050, true
local function action(name: string, class, bindings, fn)
	local a = Instance.new("InputAction")
	a.Name, a.Type = name, class
	for _, props in bindings do
		local b = Instance.new("InputBinding")
		for k, v in props do
			b[k] = v
		end
		b.Parent = a
	end
	a.Parent = context
	if fn then
		a.Pressed:Connect(function()
			if handlers then
				fn()
			end
		end)
	end
	return a
end
local Bool, Stick = Enum.InputActionType.Bool, Enum.InputActionType.Direction2D
local moveAction = action("BuildMove", Stick, { { Up = K.W, Down = K.S, Left = K.A, Right = K.D }, { KeyCode = K.Thumbstick1 } })
local lookAction = action("BuildLook", Stick, { { KeyCode = K.Thumbstick2 } })
local inAction = action("BuildCloser", Bool, { { KeyCode = K.ButtonR2 } })
local outAction = action("BuildFarther", Bool, { { KeyCode = K.ButtonL2 } })
action("BuildTurn", Bool, { { KeyCode = K.R }, { KeyCode = K.E }, { KeyCode = K.ButtonR1 } }, function() handlers.turn(1) end)
action("BuildTurnBack", Bool, { { KeyCode = K.Q }, { KeyCode = K.ButtonL1 } }, function() handlers.turn(-1) end)
action("BuildPick", Bool, { { KeyCode = K.ButtonA } }, function() handlers.click() end)
action("BuildCancel", Bool, { { KeyCode = K.ButtonB } }, function() handlers.cancel() end)
action("BuildStore", Bool, { { KeyCode = K.X }, { KeyCode = K.ButtonX } }, function() handlers.store() end)
action("BuildTray", Bool, { { KeyCode = K.Tab }, { KeyCode = K.ButtonY } }, function() handlers.tray() end)
context.Parent = ReplicatedStorage:WaitForChild("Inputs")

-- The pad is walking the keys of a menu, or a box is being opened: the camera waits.
function BuildCam.listen(on: boolean)
	context.Enabled = on and handlers ~= nil
end

----------------------------------------------------------------------------------------------------
local function spin(dx: number, dy: number)
	toYaw -= dx * 0.006
	toTilt = math.clamp(toTilt - dy * 0.005, LOW, HIGH)
end
local function room(p: Vector3): Vector3
	return Vector3.new(math.clamp(p.X, -32, 32), p.Y, math.clamp(p.Z, -18.5, 8.8))
end
local function slide(right: number, ahead: number)
	local c, s = math.cos(toYaw), math.sin(toYaw)
	toFocus = room(toFocus + Vector3.new(c * right - s * ahead, 0, -s * right - c * ahead))
end
-- From the focus back to the camera, as far as the room goes.
local function reach(from: Vector3, back: Vector3, want: number): number
	for _, axis in { "X", "Y", "Z" } do
		local d, p = (back :: any)[axis], (from :: any)[axis]
		if math.abs(d) > 1e-4 then
			want = math.min(want, math.max(0, ((if d > 0 then (BOX_HI :: any)[axis] else (BOX_LO :: any)[axis]) - p) / d))
		end
	end
	return want
end
local function zoom(factor: number)
	local back = (CFrame.Angles(0, toYaw, 0) * CFrame.Angles(toTilt, 0, 0)) * Vector3.zAxis
	toDist = math.clamp(math.min(toDist, reach(toFocus, back, toDist)) * factor, NEAR, FAR)
end

local function two()
	local _, a = next(fingers)
	local b = a
	for _, f in fingers do
		b = if f ~= a then f else b
	end
	return (a.pos + b.pos) / 2, b.pos - a.pos
end

local function began(io, processed)
	local t = io.UserInputType
	if not processed and not press and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2) then
		press = { io = t, at = UserInputService:GetMouseLocation(), moved = false }
	end
end
local function changed(io, processed)
	if io.UserInputType == Enum.UserInputType.MouseMovement and press then
		local at = UserInputService:GetMouseLocation()
		local step = at - (press.last or press.at)
		press.moved = press.moved or (at - press.at).Magnitude > SLOP
		press.last = at
		if press.moved then
			spin(step.X, step.Y)
		end
	elseif io.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		zoom(0.86 ^ io.Position.Z)
	end
end
local function ended(io)
	if press and io.UserInputType == press.io then
		local was = press
		press = nil
		if not was.moved then
			if was.io == Enum.UserInputType.MouseButton1 then
				handlers.click()
			else
				handlers.cancel()
			end
		end
	end
end

local function touchBegan(io, processed)
	if processed or paired then
		return
	end
	local at = Vector2.new(io.Position.X, io.Position.Y)
	fingers[io] = { start = at, pos = at, moved = false }
	local first = next(fingers)
	paired = next(fingers, first) ~= nil
end
local function touchMoved(io)
	local f = fingers[io]
	if not f then
		return
	end
	local at = Vector2.new(io.Position.X, io.Position.Y)
	local step = at - f.pos
	if paired then
		if next(fingers, (next(fingers))) == nil then
			return -- one of the two is already up
		end
		local mid, gap = two()
		f.pos = at
		local mid2, gap2 = two()
		local scale = dist * 1.3 / workspace.CurrentCamera.ViewportSize.Y
		slide((mid.X - mid2.X) * scale, (mid2.Y - mid.Y) * scale)
		if gap.Magnitude > 20 and gap2.Magnitude > 20 then
			zoom(gap.Magnitude / gap2.Magnitude)
			toYaw += math.atan2(gap.X * gap2.Y - gap.Y * gap2.X, gap:Dot(gap2))
		end
		return
	end
	f.pos = at
	f.moved = f.moved or (at - f.start).Magnitude > SLOP + 4
	if carrying then
		touched = at + GuiService:GetGuiInset()
	elseif f.moved then
		spin(step.X, step.Y)
	end
end
local function touchEnded(io)
	local f = fingers[io]
	if not f then
		return
	end
	fingers[io] = nil
	if paired then
		paired = next(fingers) ~= nil
	elseif not f.moved then
		touched = f.pos + GuiService:GetGuiInset()
		handlers.click()
	end
end

-- The ray under the pointer; nil while a mouse is over the builder's own keys. middle = under the middle of the screen.
function BuildCam.ray(middle: boolean?): Ray?
	local camera = workspace.CurrentCamera
	local at = camera.ViewportSize / 2
	local pref = UserInputService.PreferredInput
	if not middle then
		if pref == Enum.PreferredInput.Touch then
			at = touched or at
		elseif pref ~= Enum.PreferredInput.Gamepad then
			at = UserInputService:GetMouseLocation()
			if Input.overButton(at - GuiService:GetGuiInset()) then
				return nil
			end
		end
	end
	return camera:ViewportPointToRay(at.X, at.Y)
end

-- A piece is in hand (its mount), or none: fingers carry it, the grid shows where it goes, the camera turns to that surface.
function BuildCam.carry(mount: string?)
	carrying, touched = mount ~= nil, nil
	local now = if mount == "wall" or mount == "ceiling" then mount else "floor"
	BuildCam.grid(mount or "floor")
	if now == kind then
		return
	end
	kind = now
	local s = STAND[now]
	toFocus, toTilt, toDist = Vector3.new(toFocus.X, s[1], toFocus.Z), math.rad(s[2]), s[3]
	if now == "wall" and math.cos(toYaw) < 0.2 then -- it was facing the mirrors, where nothing can hang
		toYaw += math.pi
	end
end

----------------------------------------------------------------------------------------------------
-- From above the ceiling would be in the way: everything that hangs higher than ROOF goes while the camera is up there.
local ROOF = 10
local function openRoof(on: boolean)
	if on == roofless then
		return
	end
	roofless = on
	for part, was in roof do
		part.LocalTransparencyModifier = was
	end
	table.clear(roof)
	if not on then
		return
	end
	for _, name in { "Salon", "SalonScenery" } do
		local model = workspace:FindFirstChild(name)
		for _, part in if model then model:GetDescendants() else {} do
			if part:IsA("BasePart") and part.LocalTransparencyModifier < 1 then
				local cf, s = part.CFrame, part.Size
				local half = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
				if part.Position.Y - half > ROOF then
					roof[part] = part.LocalTransparencyModifier
					part.LocalTransparencyModifier = 1
				end
			end
		end
	end
end

local shown = nil
local function flat(size: Vector3, at: Vector3, color: Color3, clear: number)
	local p = Instance.new("Part")
	p.Size, p.Position, p.Color, p.Transparency = size, at, color, clear
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = grid
end
local LINE, NO = Color3.fromRGB(35, 181, 166), Color3.fromRGB(236, 76, 84)
-- One surface: lines a stud apart (pieces click to them and halfway between) and red where the salon needs the room.
-- axes: a and b run along it, n is its normal and `at` where it lies on that one.
local function surface(mount: string, a: string, b: string, n: string, at: number)
	local lo, hi = F.LO :: any, F.HI :: any
	local function put(a0, a1, b0, b1, off, color, clear)
		local size, pos = { X = 0.02, Y = 0.02, Z = 0.02 }, {}
		size[a], pos[a] = a1 - a0, (a0 + a1) / 2
		size[b], pos[b] = b1 - b0, (b0 + b1) / 2
		pos[n] = at + off
		flat(Vector3.new(size.X, size.Y, size.Z), Vector3.new(pos.X, pos.Y, pos.Z), color, clear)
	end
	for _, way in { { a, b }, { b, a } } do
		for i = math.ceil(lo[way[1]]), math.floor(hi[way[1]]) do
			local w = if i % 5 == 0 then 0.05 else 0.02
			local x0, x1, y0, y1 = i - w, i + w, lo[way[2]], hi[way[2]]
			if way[1] == a then
				put(x0, x1, y0, y1, 0, LINE, 0.35)
			else
				put(y0, y1, x0, x1, 0, LINE, 0.35)
			end
		end
	end
	local side = { X = { 1, 2 }, Y = { 3, 4 }, Z = { 5, 6 } }
	for i, box in F.blocked[mount] do
		if box[side[n][1]] <= at and box[side[n][2]] >= at then
			local a0, a1 = math.max(lo[a], box[side[a][1]]), math.min(hi[a], box[side[a][2]])
			local b0, b1 = math.max(lo[b], box[side[b][1]]), math.min(hi[b], box[side[b][2]])
			if a1 > a0 and b1 > b0 then
				put(a0, a1, b0, b1, -i * 0.001 * (if at > 0 then -1 else 1), NO, 0.72)
			end
		end
	end
end
function BuildCam.grid(mount: string?)
	mount = if mount == "counter" then "floor" else mount
	if mount == shown then
		return
	end
	shown = mount
	if grid then
		grid:Destroy()
		grid = nil
	end
	if not mount then
		return
	end
	grid = Instance.new("Folder")
	grid.Name = "SalonGrid"
	if mount == "wall" then
		surface(mount, "X", "Y", "Z", F.LO.Z)
		surface(mount, "Z", "Y", "X", F.LO.X)
		surface(mount, "Z", "Y", "X", F.HI.X)
	elseif mount == "ceiling" then
		surface(mount, "X", "Z", "Y", F.HI.Y - 0.1)
	else
		surface(mount, "X", "Z", "Y", 0.06)
	end
	grid.Parent = workspace
end

----------------------------------------------------------------------------------------------------
function BuildCam.open(on, at: Vector3?)
	handlers, kind = on, "floor"
	local s = STAND.floor
	-- from the door over the chairs, the way the salon is known
	toFocus, toYaw, toTilt, toDist = room(Vector3.new(if at then at.X else 0, s[1], -2)), math.pi, math.rad(s[2]), s[3]
	focus, yaw, tilt, dist = toFocus, toYaw, toTilt, toDist * 0.6 -- (a short pull back)
	carrying, touched, press, paired = false, nil, nil, false
	table.clear(fingers)
	conns = {
		UserInputService.InputBegan:Connect(began), UserInputService.InputChanged:Connect(changed), UserInputService.InputEnded:Connect(ended),
		UserInputService.TouchStarted:Connect(touchBegan), UserInputService.TouchMoved:Connect(touchMoved), UserInputService.TouchEnded:Connect(touchEnded),
	}
	BuildCam.listen(true)
	BuildCam.grid("floor")
end

function BuildCam.close()
	handlers = nil
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	context.Enabled = false
	BuildCam.grid(nil)
	openRoof(false)
end

local function stick(a, dead: number): Vector2
	local v = if context.Enabled then a:GetState() else nil
	return if typeof(v) == "Vector2" and v.Magnitude > dead then v else Vector2.zero
end

function BuildCam.update(dt: number)
	local move, look = stick(moveAction, 0.15), stick(lookAction, 0.15)
	if move ~= Vector2.zero then
		local speed = (8 + dist * 0.9) * dt
		slide(move.X * speed, move.Y * speed)
	end
	toYaw -= look.X * 2.6 * dt
	toTilt = math.clamp(toTilt + look.Y * 1.8 * dt, LOW, HIGH)
	if context.Enabled then
		local way = (if outAction:GetState() == true then 1 else 0) - (if inAction:GetState() == true then 1 else 0)
		if way ~= 0 then
			zoom(math.exp(way * 1.6 * dt))
		end
	end
	local ease = 1 - math.exp(-dt * 12)
	focus = focus:Lerp(toFocus, ease)
	yaw, tilt, dist = yaw + (toYaw - yaw) * ease, tilt + (toTilt - tilt) * ease, dist + (toDist - dist) * ease
	local turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
	local at = focus + turn * Vector3.zAxis * reach(focus, turn * Vector3.zAxis, dist)
	local camera = workspace.CurrentCamera
	camera.CFrame, camera.FieldOfView = CFrame.new(at) * turn, FOV
	openRoof(at.Y > (if roofless then ROOF - 0.5 else ROOF + 0.5))
end

return BuildCam
