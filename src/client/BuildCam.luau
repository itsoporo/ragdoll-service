-- The builder's camera, pointer and grid (client/HudBuild draws and decides).
-- Mouse: drag looks round, or takes an own piece along; the wheel zooms, a click without a drag is a click. WASD moves over the floor. Never arrow keys.
-- Touch: one finger looks round, or drags a piece by the piece itself; a tap sends it there; the stick (HudBuild) walks; two
-- fingers move, pinch and twist.
-- Pad: left stick moves, right stick looks, LT / RT zoom; the middle of the screen points.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local F = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Furnishings"))
local Input = require(script.Parent:WaitForChild("Input"))

local BuildCam = {}
local K = Enum.KeyCode
local FOV, NEAR, FAR = 60, 5, 36
local LOW, HIGH = math.rad(-86), math.rad(35)
local SLOP = 6 -- px a press may wander and still be a click
local BOX_LO, BOX_HI = Vector3.new(F.LO.X + 0.5, 1.5, -19), Vector3.new(F.HI.X - 0.5, 34, 9.4) -- where the camera may be
-- What it looks at for each kind of piece: height, tilt, distance
local STAND = { floor = { 1.5, -60, 26 }, wall = { 8, -8, 22 }, ceiling = { 11, 26, 13 } }

local handlers = nil -- while open: {click(), turn(dir), cancel(), store(), tray(), step(), grab() -> took it, hold() -> take(at) or nil, drop(at)}
local conns = {}
local carrying, kind = false, "floor"
local focus, yaw, tilt, dist = Vector3.zero, 0, 0, 0 -- eased towards the ones below
local toFocus, toYaw, toTilt, toDist = Vector3.zero, 0, 0, 0
-- take(at): the press is on a piece, and a drag tries to lift it (true = in hand now); tray: that piece is a key of the drawer
local press = nil -- the mouse button that is down: {io, at, moved, take, tray}
local fingers, paired = {}, false -- [InputObject] = {start, pos, moved, grabbed, take, tray}; paired: until the last of two fingers lifts
local touched = nil -- where a finger last pointed
local roofless, roof = false, {}
local kick = 0 -- degrees of a punch still in the lens
local grid = nil -- one sheet, viewed through the parts of the surface that it overlaps
local lit = nil -- Folder: everywhere the piece in hand can go
local held = false -- a press that began on the picked piece drags it (handlers.grab, handlers.drop)
BuildCam.walk = Vector2.zero -- the touch stick: right and ahead

----------------------------------------------------------------------------------------------------
local context = Instance.new("InputContext")
context.Name, context.Enabled, context.Priority, context.Sink = "BuildContext", false, 2050, true
-- The drawer folds and unfolds while the pad walks its keys too, when listen() has the rest off.
local trayContext = Instance.new("InputContext")
trayContext.Name, trayContext.Enabled, trayContext.Priority, trayContext.Sink = "BuildTrayContext", false, 2060, true
local function action(name: string, class, bindings, fn, where)
	local a = Instance.new("InputAction")
	a.Name, a.Type = name, class
	for _, props in bindings do
		local b = Instance.new("InputBinding")
		for k, v in props do
			b[k] = v
		end
		b.Parent = a
	end
	a.Parent = where or context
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
action("BuildTray", Bool, { { KeyCode = K.Tab }, { KeyCode = K.ButtonY } }, function()
	if not GuiService.MenuIsOpen then
		handlers.tray()
	end
end, trayContext)
action("BuildGrid", Bool, { { KeyCode = K.G }, { KeyCode = K.ButtonL3 } }, function() handlers.step() end)
context.Parent = ReplicatedStorage:WaitForChild("Inputs")
trayContext.Parent = context.Parent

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
	return Vector3.new(math.clamp(p.X, F.LO.X + 1.5, F.HI.X - 1.5), p.Y, math.clamp(p.Z, -18.5, 8.8))
end
local function slide(right: number, ahead: number)
	local c, s = math.cos(toYaw), math.sin(toYaw)
	toFocus = room(toFocus + Vector3.new(c * right - s * ahead, 0, -s * right - c * ahead))
end
local function zoom(factor: number)
	toDist = math.clamp(toDist * factor, NEAR, FAR)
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
		press = { io = t, at = UserInputService:GetMouseLocation(), moved = false, take = if t == Enum.UserInputType.MouseButton1 then handlers.hold() else nil }
	end
end
local function changed(io, processed)
	if io.UserInputType == Enum.UserInputType.MouseMovement and press then
		local at = UserInputService:GetMouseLocation()
		local step = at - (press.last or press.at)
		press.moved = press.moved or (at - press.at).Magnitude > SLOP
		press.last = at
		if press.take then
			if press.moved and press.take(at - GuiService:GetGuiInset()) then
				press, held = nil, true
			end
		elseif press.moved then
			spin(step.X, step.Y)
		end
	elseif io.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		zoom(0.86 ^ io.Position.Z)
	end
end
local function ended(io)
	if held and io.UserInputType == Enum.UserInputType.MouseButton1 then
		held = false
		handlers.drop(UserInputService:GetMouseLocation() - GuiService:GetGuiInset())
	elseif press and io.UserInputType == press.io then
		local was = press
		press = nil
		if not was.moved and not was.tray then -- (a key of the drawer answers its own click)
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
	if alone then
		local was = touched
		touched = at + GuiService:GetGuiInset()
		if handlers.grab(touched) then -- (carrying now: the same finger takes it along, once it moves)
			fingers[io].grabbed, touched = true, nil
		elseif carrying then
			touched = was -- not on the piece: this finger looks round, and the piece stays put
		else
			fingers[io].take = handlers.hold()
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
	if f.moved and f.take and f.take(at) then
		f.take, f.grabbed = nil, true
	end
	if carrying and f.grabbed then
		touched = at + GuiService:GetGuiInset()
	elseif f.moved and not f.take then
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
		handlers.drop(f.pos)
	elseif not f.moved and not f.tray then
		touched = f.pos + GuiService:GetGuiInset()
		handlers.click()
	end
end

-- A press on a piece in the drawer: from here on it is followed like one on a piece in the room.
function BuildCam.pull(io, take)
	if io.UserInputType == Enum.UserInputType.MouseButton1 then
		if not press and not held then
			press = { io = io.UserInputType, at = UserInputService:GetMouseLocation(), moved = false, take = take, tray = true }
		end
	elseif io.UserInputType == Enum.UserInputType.Touch and io.UserInputState == Enum.UserInputState.Begin and next(fingers) == nil then -- (not one that slid here)
		local at = Vector2.new(io.Position.X, io.Position.Y)
		fingers[io] = { start = at, pos = at, moved = false, take = take, tray = true }
	end
end

-- Is this point of the screen on the box lo..hi? A small piece still takes a finger's width.
function BuildCam.over(lo: Vector3, hi: Vector3, at: Vector2): boolean
	local camera = workspace.CurrentCamera
	local low, high = Vector2.one * math.huge, -Vector2.one * math.huge
	for i = 0, 7 do
		local p = camera:WorldToViewportPoint(Vector3.new(if i % 2 == 0 then lo.X else hi.X, if i // 2 % 2 == 0 then lo.Y else hi.Y, if i // 4 == 0 then lo.Z else hi.Z))
		if p.Z <= 0 then
			return false
		end
		low, high = low:Min(Vector2.new(p.X, p.Y)), high:Max(Vector2.new(p.X, p.Y))
	end
	local mid, half = (low + high) / 2, ((high - low) / 2):Max(Vector2.one * 40)
	return math.abs(at.X - mid.X) <= half.X and math.abs(at.Y - mid.Y) <= half.Y
end

-- The ray under the pointer; nil while a mouse is over the builder's own keys, or while no finger is moving the piece in hand.
-- middle = under the middle of the screen.
function BuildCam.ray(middle: boolean?): Ray?
	local camera = workspace.CurrentCamera
	local at = camera.ViewportSize / 2
	local pref = UserInputService.PreferredInput
	if not middle then
		if pref == Enum.PreferredInput.Touch then
			if carrying then -- the piece goes where a finger sends it, not where the view turns
				if not touched then
					return nil
				end
				at = touched
				local holding = false
				for _, f in fingers do
					holding = holding or f.grabbed
				end
				if not holding then
					touched = nil -- a tap: once
				end
			else
				at = touched or at
			end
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
function BuildCam.carry(mount: string?, boxes, tag)
	local now = if mount == "wall" or mount == "ceiling" then mount else "floor"
	if not mount or not carrying or now ~= kind then
		touched = nil
	end
	carrying = mount ~= nil
	BuildCam.zones(boxes, tag)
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

-- The patch of grid round the piece in hand: a square of the cells it clicks to (its middle goes in the middle of one), light
-- lines on a dark see-through mat, so they read on any floor or wall, both fading out softly to the edge. The cells under it are filled:
-- purple where it may stand, red where not.
local REACH = 10 -- studs from the middle of the patch to its edge: a multiple of BOLD
local SOLID = 4 -- studs from the middle where the fade begins
local BOLD = 2 -- studs between the thick lines
local PX = 40 -- pixels a stud
local MAT = Color3.fromRGB(38, 20, 58)
local NORMAL = { f = Vector3.yAxis, c = Vector3.yAxis, u = -Vector3.yAxis, n = Vector3.zAxis, w = Vector3.xAxis, e = -Vector3.xAxis }
local GOOD, BAD = Color3.fromRGB(150, 80, 255), Color3.fromRGB(236, 76, 84) -- (not teal: the salon is)
local function flat(color: Color3, clear: number)
	local p = Instance.new("Part")
	p.Color, p.Transparency, p.Material = color, clear, Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end
-- How much of the patch is left `off` studs from its middle: all of it as far as SOLID, nothing at REACH.
local function left(off: number): number
	local t = math.clamp((REACH - math.abs(off)) / (REACH - SOLID), 0, 1)
	return t * t * (3 - 2 * t)
end
local SPAN = 2 * REACH * PX
-- Ease the last stud into the plaster as well as the normal fade at the
-- perimeter. All the vertical strips in one window share the same sequence.
local function opacity(pixel: number, top: number, bottom: number)
	local k = math.clamp(math.min(pixel - top, bottom - pixel) / PX, 0, 1)
	return left(pixel / PX - REACH) * k * k * (3 - 2 * k)
end
local function gradient(top: number, bottom: number)
	local keys = { NumberSequenceKeypoint.new(0, 1) }
	if top > 0 then table.insert(keys, NumberSequenceKeypoint.new(top / SPAN, 1)) end
	for i = 1, 15 do
		local y = top + (bottom - top) * i / 16
		table.insert(keys, NumberSequenceKeypoint.new(y / SPAN, 1 - opacity(y, top, bottom)))
	end
	if bottom < SPAN then table.insert(keys, NumberSequenceKeypoint.new(bottom / SPAN, 1)) end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(keys)
end

-- Project the room onto the Front face of the sheet (right = -X, down = -Y).
-- Cut the permanent fixtures out of the wall, leaving the area above the door.
-- A blocked move still has the red Highlight on the piece itself.
local function windows(cf: CFrame, wall: boolean)
	local function project(lo: Vector3, hi: Vector3)
		local a, b = cf:PointToObjectSpace(lo), cf:PointToObjectSpace(hi)
		local function pixel(n: number)
			return math.clamp(math.round((REACH - n) * PX), 0, SPAN)
		end
		return pixel(math.max(a.X, b.X)), pixel(math.max(a.Y, b.Y)), pixel(math.min(a.X, b.X)), pixel(math.min(a.Y, b.Y))
	end
	local rects = {}
	local function add(l, t, r, b)
		if l < r and t < b then
			table.insert(rects, { l = l, t = t, r = r, b = b })
		end
	end
	add(project(F.LO, F.HI))
	if wall then
		for _, box in F.blocked.wall do
			local a, b = cf:PointToObjectSpace(box.lo), cf:PointToObjectSpace(box.hi)
			if a.Z * b.Z > 0 then continue end -- this box is on another wall
			local x0, y0, x1, y1 = project(box.lo, box.hi)
			for i = #rects, 1, -1 do
				local q = rects[i]
				local l, r = math.max(x0, q.l), math.min(x1, q.r)
				local t, bottom = math.max(y0, q.t), math.min(y1, q.b)
				if l < r and t < bottom then
					table.remove(rects, i)
					add(q.l, q.t, l, q.b)
					add(r, q.t, q.r, q.b)
					add(l, q.t, r, t)
					add(l, bottom, r, q.b)
				end
			end
		end
	end
	return rects
end

local function patch(step: number)
	local sheet = flat(GOOD, 1)
	sheet.Name, sheet.Size = "SalonGrid", Vector3.new(2 * REACH, 2 * REACH, 0.05)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Parent = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, PX, 0, sheet
	local panes, lines, strips = {}, {}, {}
	local across = gradient(0, SPAN)
	local function plate(name: string, color: Color3, clear: number, z: number)
		local f = Instance.new("Frame")
		f.Name, f.AnchorPoint, f.Position, f.BorderSizePixel, f.ZIndex = name, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 0, z
		f.BackgroundColor3, f.BackgroundTransparency = color, clear
		return f
	end
	-- a strip right across at `off` studs from the middle, fading to both its ends and by how far out it lies
	local function strip(off: number, down: boolean, width: number?)
		local bold = off % BOLD == 0
		local strength = if width then 0.55 elseif bold then 0.8 else 0.35
		table.insert(strips, { at = (REACH + off) * PX, down = down, bold = bold, width = width, strength = strength })
	end
	local THIN = 0.25 -- studs: strips so narrow that no steps show in the fade
	strip(0, true, 2 * SOLID * PX)
	for off = SOLID + THIN / 2, REACH, THIN do
		for _, side in { -off, off } do
			strip(side, true, THIN * PX)
		end
	end
	for off = step - REACH, REACH - step, step do
		strip(off, true)
		strip(off, false)
	end
	-- Reuse these windows as the patch moves. Offset the full-size canvas inside
	-- each one so the lines and the soft fade stay continuous across the joins.
	local function clip(cf: CFrame, wall: boolean)
		local rects = windows(cf, wall)
		for i, q in rects do
			if not panes[i] then
				local mask, canvas = Instance.new("Frame"), Instance.new("Frame")
				mask.Name, mask.BackgroundTransparency, mask.ClipsDescendants, mask.Parent = "GridClip", 1, true, gui
				canvas.Name, canvas.BackgroundTransparency, canvas.Size, canvas.Parent = "Canvas", 1, UDim2.fromOffset(SPAN, SPAN), mask
				local cells = plate("Cells", GOOD, 0.1, 2)
				cells.Parent = canvas
				local edge = Instance.new("UIStroke")
				edge.Color, edge.Parent = Color3.new(1, 1, 1), cells
				panes[i] = { mask = mask, canvas = canvas, cells = cells, edge = edge, made = {} }
			end
			local pane = panes[i]
			pane.mask.Visible = true
			pane.mask.Position, pane.mask.Size = UDim2.fromOffset(q.l, q.t), UDim2.fromOffset(q.r - q.l, q.b - q.t)
			pane.canvas.Position = UDim2.fromOffset(-q.l, -q.t)
			local t, b = if wall then q.t else 0, if wall then q.b else SPAN
			if pane.top ~= t or pane.bottom ~= b then
				pane.top, pane.bottom = t, b
				pane.vertical = if wall then gradient(t, b) else across
			end
			-- Only build the strips that can show in this window, even at the widest zoom.
			for j, s in strips do
				local half = (s.width or 10) / 2
				if s.at + half <= (if s.down then q.l else q.t) or s.at - half >= (if s.down then q.r else q.b) then continue end
				local fade = pane.made[j]
				if not fade then
					local f = if s.width then plate("Mat", MAT, 0, 1) else plate("Line", Color3.new(1, 1, 1), 0, 3)
					f.Position = if s.down then UDim2.fromScale(s.at / SPAN, 0.5) else UDim2.fromScale(0.5, s.at / SPAN)
					fade = Instance.new("UIGradient")
					fade.Rotation, fade.Parent = if s.down then 90 else 0, f
					if s.width then
						f.Size = UDim2.new(0, s.width, 1, 0)
					else
						table.insert(lines, { frame = f, bold = s.bold, down = s.down })
					end
					f.Parent, pane.made[j] = pane.canvas, fade
				end
				fade.Transparency = if s.down then pane.vertical else across
				fade.Parent.BackgroundTransparency = 1 - s.strength * (if s.down then left(s.at / PX - REACH) else opacity(s.at, t, b))
			end
		end
		for i = #rects + 1, #panes do
			panes[i].mask.Visible = false
		end
	end
	sheet.Parent = workspace
	return { sheet = sheet, panes = panes, clip = clip, lines = lines, step = step, wide = 0 }
end

-- The lines are as thin on the screen from far as from near (a screen's own pixels: about 1 and 2 on a phone).
local function thin()
	local view = workspace.CurrentCamera.ViewportSize.Y / (2 * dist * math.tan(math.rad(FOV / 2))) -- its pixels a stud
	local wide = math.clamp(math.round(PX / view), 1, 5)
	if grid.wide == wide then
		return
	end
	grid.wide = wide
	for _, pane in grid.panes do
		pane.edge.Thickness = 2 * wide
	end
	for _, l in grid.lines do
		local w = if l.bold then 2 * wide else wide
		l.frame.Size = if l.down then UDim2.new(0, w, 1, 0) else UDim2.new(1, 0, 0, w)
	end
end

-- Under a piece: to = its key (nil: no grid), ok = it may stand there, step = the grid it clicks to.
function BuildCam.grid(id: string?, turn: number?, to: string?, ok: boolean?, step: number?)
	if grid and (not to or grid.step ~= step) then
		grid.sheet:Destroy()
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
	local half = grid.step / 2
	local function round(n: number): number -- (by the thick lines: they stay where they are while the piece moves; lines run between the cells)
		return math.round(n / BOLD) * BOLD + half
	end
	local up = if math.abs(normal.Y) > 0.5 then Vector3.zAxis else Vector3.yAxis
	local middle = on(Vector3.new(round(at.X), round(at.Y), round(at.Z)), 0.1)
	if grid.middle ~= middle or grid.normal ~= normal then
		grid.middle, grid.normal, grid.wide = middle, normal, 0
		grid.sheet.CFrame = CFrame.lookAt(middle, middle + normal, up)
		grid.clip(grid.sheet.CFrame, site.mount == "wall")
	end
	-- the face is seen from its front: right is -X there, down is -Y
	local spot, wide = grid.sheet.CFrame:PointToObjectSpace(mid), grid.sheet.CFrame:VectorToObjectSpace(size)
	-- whole small cells, with about a quarter of a stud or more to see round the piece: first edge and length, from the sheet's corner
	local function reach(at: number, long: number): (number, number)
		local first = math.floor((at - long / 2 - 0.24) / F.CELL) * F.CELL
		return first, math.ceil((at + long / 2 + 0.24) / F.CELL) * F.CELL - first
	end
	local x, w = reach(REACH - spot.X, math.abs(wide.X))
	local y, h = reach(REACH - spot.Y, math.abs(wide.Y))
	for _, pane in grid.panes do
		pane.cells.Position, pane.cells.Size = UDim2.fromOffset((x + w / 2) * PX, (y + h / 2) * PX), UDim2.fromOffset(w * PX, h * PX)
		pane.cells.BackgroundColor3 = if ok then GOOD else BAD
	end
	thin()
end

-- Lights up where the piece in hand can stand (F.zones), glowing on and off; nothing = lights out. tag(gui) fills the label
-- that floats over the biggest patch of each surface.
function BuildCam.zones(boxes, tag)
	if lit then
		lit:Destroy()
		lit = nil
	end
	if not boxes then
		return
	end
	lit = Instance.new("Folder")
	lit.Name = "SalonZones"
	local breathe = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local biggest = {} -- [surface] = {part, area}
	for _, box in boxes do
		local wall = box.surface == "n" or box.surface == "w" or box.surface == "e"
		local p = flat(GOOD, if wall then 0.72 else 0.3)
		if not wall then p.Material = Enum.Material.Neon end
		p.Size = (box.hi - box.lo):Max(Vector3.one * 0.04)
		p.Position = (box.lo + box.hi) / 2 + (NORMAL[box.surface] or Vector3.yAxis) * 0.04
		p.Parent = lit
		if not GuiService.ReducedMotionEnabled then
			TweenService:Create(p, breathe, { Transparency = if wall then 0.9 else 0.75 }):Play()
		end
		local s = p.Size
		local area = s.X * s.Y * s.Z / math.min(s.X, s.Y, s.Z)
		local surface = box.surface or "f"
		if not biggest[surface] or area > biggest[surface][2] then
			biggest[surface] = { p, area }
		end
	end
	for surface, best in if tag then biggest else {} do
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.AlwaysOnTop, gui.LightInfluence = UDim2.fromOffset(172, 48), true, 0
		gui.ZIndexBehavior, gui.StudsOffsetWorldSpace = Enum.ZIndexBehavior.Sibling, (NORMAL[surface] or Vector3.yAxis) * 1.2
		gui.Adornee, gui.Parent = best[1], best[1]
		tag(gui)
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
	trayContext.Enabled = true
end

function BuildCam.close()
	handlers, BuildCam.walk = nil, Vector2.zero
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	context.Enabled, trayContext.Enabled = false, false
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
	if move == Vector2.zero and context.Enabled then
		move = BuildCam.walk
	end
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
	-- at a wall the camera slides along it: pulling in toward the focus instead ate the zoom (and put the lens on the floor)
	local at = (focus + turn * Vector3.zAxis * dist):Max(BOX_LO):Min(BOX_HI)
	local camera = workspace.CurrentCamera
	camera.CFrame, camera.FieldOfView = CFrame.new(at) * turn, FOV - kick
	if grid then
		thin()
	end
	openRoof(at.Y > (if roofless then ROOF - 0.5 else ROOF + 0.5))
end

return BuildCam
