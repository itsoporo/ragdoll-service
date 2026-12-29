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
local STAND = { floor = { 1.5, -60, 26 }, wall = { 8, -8, 22 }, ceiling = { 11, 26, 13 } }

local handlers = nil -- while open: {click(), turn(dir), cancel(), store(), tray(), step(), grab() -> took it, drop()}
local conns = {}
local carrying, kind = false, "floor"
local focus, yaw, tilt, dist = Vector3.zero, 0, 0, 0 -- eased towards the ones below
local toFocus, toYaw, toTilt, toDist = Vector3.zero, 0, 0, 0
local press = nil -- the mouse button that is down: {io, at, moved}
local fingers, paired = {}, false -- [InputObject] = {start, pos, moved}; paired: until the last of two fingers lifts
local touched = nil -- where a finger last pointed
local roofless, roof = false, {}
local kick = 0 -- degrees of a punch still in the lens
local grid = nil -- {folder, sheet, foot, step}
local lit = nil -- Folder: everywhere the piece in hand can go
local held = false -- a press that began on the picked piece drags it (handlers.grab, handlers.drop)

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
action("BuildGrid", Bool, { { KeyCode = K.G }, { KeyCode = K.ButtonL3 } }, function() handlers.step() end)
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
	if not processed and not press and t == Enum.UserInputType.MouseButton1 and handlers.grab() then
		held = true
	elseif not processed and not press and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2) then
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
	if held and io.UserInputType == Enum.UserInputType.MouseButton1 then
		held = false
		handlers.drop()
	elseif press and io.UserInputType == press.io then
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
	local alone = next(fingers) == nil
	fingers[io] = { start = at, pos = at, moved = false }
	paired = not alone
	if alone and not carrying then
		touched = at + GuiService:GetGuiInset()
		if handlers.grab() then -- (carrying now: the same finger takes it along)
			touched, fingers[io].grabbed = at + GuiService:GetGuiInset(), true
		end
	end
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
	elseif f.grabbed then
		handlers.drop()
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

-- A piece is in hand (its mount), or none: fingers carry it, the camera turns to that surface.
function BuildCam.carry(mount: string?, boxes)
	local now = if mount == "wall" or mount == "ceiling" then mount else "floor"
	if not mount or not carrying or now ~= kind then
		touched = nil
	end
	carrying = mount ~= nil
	BuildCam.zones(boxes)
	if not mount then
		BuildCam.grid()
	end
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

-- The patch of grid round the piece in hand, fading out from it, and its footprint: teal where it may stand, red where not.
local REACH = 7 -- studs from the middle of the patch to its edge
local NORMAL = { f = Vector3.yAxis, c = Vector3.yAxis, u = -Vector3.yAxis, n = Vector3.zAxis, w = Vector3.xAxis, e = -Vector3.xAxis }
local GOOD, BAD = Color3.fromRGB(35, 181, 166), Color3.fromRGB(236, 76, 84)
local function flat(color: Color3, clear: number)
	local p = Instance.new("Part")
	p.Color, p.Transparency, p.Material = color, clear, Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end
local function patch(step: number)
	local folder = Instance.new("Folder")
	folder.Name = "SalonGrid"
	local sheet, foot = flat(GOOD, 1), flat(GOOD, 0.35)
	sheet.Name, sheet.Size, foot.Name = "Lines", Vector3.new(2 * REACH, 2 * REACH, 0.05), "Foot"
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Parent = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0, sheet
	for i = -REACH // step, REACH // step do
		local off = i * step
		local clear = 0.15 + 0.85 * math.abs(off) / REACH
		for _, down in { true, false } do
			local line = Instance.new("Frame")
			line.AnchorPoint, line.BorderSizePixel, line.BackgroundColor3 = Vector2.new(0.5, 0.5), 0, Color3.new(1, 1, 1)
			local at = 0.5 + off / (2 * REACH)
			line.Position = if down then UDim2.fromScale(at, 0.5) else UDim2.fromScale(0.5, at)
			line.Size = if down then UDim2.new(0, 3, 1, 0) else UDim2.new(1, 0, 0, 3)
			local fade = Instance.new("UIGradient")
			fade.Rotation = if down then 90 else 0
			fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, clear), NumberSequenceKeypoint.new(1, 1) })
			fade.Parent, line.Parent = line, gui
		end
	end
	sheet.Parent, foot.Parent, folder.Parent = folder, folder, workspace
	return { folder = folder, sheet = sheet, foot = foot, step = step }
end

-- Under a piece: to = its key (nil: no grid), ok = it may stand there, step = the grid it clicks to.
function BuildCam.grid(id: string?, turn: number?, to: string?, ok: boolean?, step: number?)
	if grid and (not to or grid.step ~= step) then
		grid.folder:Destroy()
		grid = nil
	end
	local site = to and F.site(to)
	if not site then
		return
	end
	grid = grid or patch(step :: number)
	local normal = NORMAL[if site.mount == "floor" then "f" elseif site.mount == "counter" then "c" elseif site.mount == "ceiling" then "u" else string.sub(to :: string, 1, 1)] or Vector3.zAxis
	local lo, hi = F.box(F.byId[id :: any], site, turn :: any)
	local at = site.at.Position
	local low = if site.mount == "floor" or site.mount == "counter" then 0 else nil
	local mid, size = (lo + hi) / 2, hi - lo
	local function on(p: Vector3, off: number): Vector3 -- on the surface, a little in front of it
		local base = Vector3.new(at.X, low or at.Y, at.Z)
		return p - normal * (p - base):Dot(normal) + normal * off
	end
	local function round(n: number): number
		return math.round(n / grid.step) * grid.step
	end
	local up = if math.abs(normal.Y) > 0.5 then Vector3.zAxis else Vector3.yAxis
	local across = Vector3.new(math.abs(normal.X), math.abs(normal.Y), math.abs(normal.Z))
	local middle = on(Vector3.new(round(at.X), round(at.Y), round(at.Z)), 0.1)
	grid.sheet.CFrame = CFrame.lookAt(middle, middle + normal, up)
	grid.foot.Size = size * (Vector3.one - across) + across * 0.04
	grid.foot.Position, grid.foot.Color = on(mid, 0.07), if ok then GOOD else BAD
end

-- Lights up where the piece in hand can stand (F.zones); nothing = lights out.
function BuildCam.zones(boxes)
	if lit then
		lit:Destroy()
		lit = nil
	end
	if not boxes then
		return
	end
	lit = Instance.new("Folder")
	lit.Name = "SalonZones"
	for _, box in boxes do
		local p = flat(GOOD, 0.6)
		p.Material = Enum.Material.Neon
		p.Size = (box.hi - box.lo):Max(Vector3.one * 0.04)
		p.Position = (box.lo + box.hi) / 2 + (NORMAL[box.surface] or Vector3.yAxis) * 0.04
		p.Parent = lit
	end
	lit.Parent = workspace
end

-- Where a point of the room is on the screen, as AbsolutePosition counts; nil behind the camera.
function BuildCam.point(at: Vector3): Vector2?
	local p = workspace.CurrentCamera:WorldToViewportPoint(at)
	return if p.Z > 0 then Vector2.new(p.X, p.Y) - GuiService:GetGuiInset() else nil
end

----------------------------------------------------------------------------------------------------
function BuildCam.open(on, at: Vector3?)
	handlers, kind = on, "floor"
	local s = STAND.floor
	-- from the door over the chairs, the way the salon is known
	toFocus, toYaw, toTilt, toDist = room(Vector3.new(if at then at.X else 0, s[1], -2)), math.pi, math.rad(s[2]), s[3]
	focus, yaw, tilt, dist = toFocus, toYaw, toTilt, toDist * 0.6 -- (a short pull back)
	carrying, touched, press, paired, held, kick = false, nil, nil, false, false, 0
	table.clear(fingers)
	conns = {
		UserInputService.InputBegan:Connect(began), UserInputService.InputChanged:Connect(changed), UserInputService.InputEnded:Connect(ended),
		UserInputService.TouchStarted:Connect(touchBegan), UserInputService.TouchMoved:Connect(touchMoved), UserInputService.TouchEnded:Connect(touchEnded),
	}
	BuildCam.listen(true)
end

function BuildCam.close()
	handlers = nil
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	context.Enabled = false
	BuildCam.grid()
	BuildCam.zones()
	openRoof(false)
end

local function stick(a, dead: number): Vector2
	local v = if context.Enabled then a:GetState() else nil
	return if typeof(v) == "Vector2" and v.Magnitude > dead then v else Vector2.zero
end

-- A knock of the lens that dies away: a gift box bursting.
function BuildCam.punch(degrees: number)
	kick = degrees
end

function BuildCam.update(dt: number)
	kick *= math.exp(-dt * 7)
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
	camera.CFrame, camera.FieldOfView = CFrame.new(at) * turn, FOV - kick
	openRoof(at.Y > (if roofless then ROOF - 0.5 else ROOF + 0.5))
end

return BuildCam
