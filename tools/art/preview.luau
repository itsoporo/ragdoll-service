-- Runs the real catalogue and supply truck (HudShop, HudDay, PageTurn, CatalogueArt) without Studio and prints what is on the
-- screen, for preview.py, which puts SOURCES, PICTURES and SHOTS in front of this and draws the result.
-- shortcut: only the parts of Roblox's GUI these screens use; add members when a script stops on one.

local clock, timers, tweens, preRender = 0, {}, {}, {}

-- data types -------------------------------------------------------------------------------------------------------------
local function class(name, methods, ops)
	local mt = ops or {}
	mt.__type = name
	mt.__index = methods or {}
	return mt
end
local UD, UD2, V2, C3
local udMt, ud2Mt, v2Mt, c3Mt
udMt = class("UDim")
UD = { new = function(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, udMt) end }
ud2Mt = class("UDim2", { Lerp = function(a, b, t) return UD2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t, a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t) end }, {
	__add = function(a, b) return UD2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end,
	__sub = function(a, b) return UD2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end,
})
UD2 = {
	new = function(a, b, c, d) return setmetatable({ X = UD.new(a, b), Y = UD.new(c, d) }, ud2Mt) end,
	fromOffset = function(x, y) return UD2.new(0, x, 0, y) end,
	fromScale = function(x, y) return UD2.new(x, 0, y, 0) end,
}
v2Mt = class("Vector2", nil, { __sub = function(a, b) return V2.new(a.X - b.X, a.Y - b.Y) end, __add = function(a, b) return V2.new(a.X + b.X, a.Y + b.Y) end })
V2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0, Magnitude = math.sqrt((x or 0) ^ 2 + (y or 0) ^ 2) }, v2Mt) end }
V2.zero = V2.new(0, 0)
c3Mt = class("Color3", { Lerp = function(a, b, t) return C3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end })
C3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, c3Mt) end }
C3.fromRGB = function(r, g, b) return C3.new(r / 255, g / 255, b / 255) end
local function plain(name)
	return setmetatable({}, { __index = function() return function(...) return setmetatable({ args = { ... } }, class(name)) end end })
end
local function enum(path)
	return setmetatable({}, { __tostring = function() return path end, __type = "EnumItem", __index = function(t, k)
		local v = enum(path .. "." .. k)
		rawset(t, k, v)
		return v
	end })
end
local Enum = enum("Enum")
local v3 = { new = function(...) return setmetatable({}, class("Vector3")) end }
local cfMt = class("CFrame", { Position = { X = 0 } })
local cf = setmetatable({}, { __index = function() return function() return setmetatable({}, cfMt) end end })
local function typeofShim(v)
	local mt = getmetatable(v)
	return if type(mt) == "table" and mt.__type then mt.__type else typeof(v)
end

local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(debug.traceback(co, err), 0)
	end
end

-- instances --------------------------------------------------------------------------------------------------------------
local function signal()
	local s = { list = {} }
	function s.Connect(_, f)
		local c = { Connected = true }
		s.list[c] = f
		function c.Disconnect()
			c.Connected = false
			s.list[c] = nil
		end
		return c
	end
	function s.Wait()
		local co = coroutine.running()
		local c
		c = s.Connect(s, function()
			c.Disconnect()
			resume(co)
		end)
		coroutine.yield()
	end
	function s.fire(...)
		for _, f in table.clone(s.list) do
			f(...)
		end
	end
	return s
end
local EVENTS = { InputBegan = 1, InputEnded = 1, InputChanged = 1, MouseEnter = 1, MouseLeave = 1, SelectionGained = 1, SelectionLost = 1, Activated = 1, Destroying = 1, Changed = 1, Ended = 1, Pressed = 1 }
local DEFAULT = {
	Size = UD2.new(), Position = UD2.new(), AnchorPoint = V2.zero, Rotation = 0, ZIndex = 1, BackgroundTransparency = 0, Visible = true, Scale = 1, LayoutOrder = 0,
	BackgroundColor3 = C3.new(1, 1, 1), GroupTransparency = 0, ImageTransparency = 0, Name = "",
}
local Inst = {}
function Inst:GetAttribute(key) return self.props[key] end
function Inst:SetAttribute(key, value) self.props[key] = value end
local instMt
local function scaleOf(o)
	local s = 1
	while o do
		for _, c in rawget(o, "kids") do
			if c.ClassName == "UIScale" then
				s *= c.Scale
			end
		end
		o = o.Parent
	end
	return s
end
local function sizeOf(o)
	local size, up = o.Size, o.Parent
	if not up then
		return V2.new(size.X.Offset, size.Y.Offset)
	end
	local s, p = scaleOf(o), sizeOf(up)
	return V2.new(size.X.Scale * p.X * s / scaleOf(up) + size.X.Offset * s, size.Y.Scale * p.Y * s / scaleOf(up) + size.Y.Offset * s)
end
instMt = {
	__type = "Instance",
	__index = function(o, k)
		if Inst[k] then
			return Inst[k]
		elseif EVENTS[k] then
			local s = signal()
			rawset(o, k, s)
			return s
		elseif k == "AbsoluteSize" then
			return sizeOf(o)
		end
		local v = rawget(o, "props")[k]
		if v ~= nil then
			return v
		end
		if k == "Parent" then
			return nil
		end
		return Inst.FindFirstChild(o, k) or DEFAULT[k]
	end,
	__newindex = function(o, k, v)
		if k == "Parent" then
			assert(not (rawget(o, "dead") and v), "Parent of a destroyed " .. o.ClassName .. " is locked")
			local old = rawget(o, "props").Parent
			if old then
				table.remove(old.kids, table.find(old.kids, o))
			end
			if v then
				table.insert(v.kids, o)
			end
		end
		rawget(o, "props")[k] = v
	end,
}
local function new(className)
	return setmetatable({ props = { ClassName = className, Name = className }, kids = {} }, instMt)
end
function Inst.GetChildren(o)
	return table.clone(rawget(o, "kids"))
end
function Inst.FindFirstChild(o, name)
	for _, c in rawget(o, "kids") do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function Inst.FindFirstChildOfClass(o, name)
	for _, c in rawget(o, "kids") do
		if c.ClassName == name then
			return c
		end
	end
	return nil
end
function Inst.IsA(o, name)
	return o.ClassName == name
end
function Inst.Destroy(o)
	if rawget(o, "Destroying") then
		o.Destroying.fire()
	end
	for _, c in Inst.GetChildren(o) do
		c:Destroy()
	end
	o.Parent = nil
	rawset(o, "dead", true)
end
function Inst.Clone(o)
	local c = new(o.ClassName)
	for k, v in rawget(o, "props") do
		if k ~= "Parent" then
			c[k] = v
		end
	end
	for _, kid in rawget(o, "kids") do
		kid:Clone().Parent = c
	end
	return c
end
function Inst.GetPropertyChangedSignal()
	return signal()
end
function Inst:IsDescendantOf(root)
	local o = self.Parent
	while o and o ~= root do o = o.Parent end
	return o ~= nil
end
function Inst.ClearAllChildren(o)
	for _, c in Inst.GetChildren(o) do
		c:Destroy()
	end
end

-- time -------------------------------------------------------------------------------------------------------------------
local function delay(t, f, ...)
	table.insert(timers, { at = clock + t, f = f, args = table.pack(...) })
end
local task = {
	spawn = function(f, ...) resume(coroutine.create(f), ...) end,
	delay = function(t, f, ...)
		local job, args = {}, table.pack(...)
		delay(t, function() if not job.off then f(table.unpack(args, 1, args.n)) end end)
		return job
	end,
	cancel = function(job) job.off = true end,
	wait = function(t)
		local co = coroutine.running()
		t = math.max(t or 0, 1 / 60)
		delay(t, function() resume(co) end)
		coroutine.yield()
		return t
	end,
}
task.defer = task.spawn
local function lerp(a, b, t)
	local kind = typeofShim(a)
	if kind == "number" then
		return a + (b - a) * t
	elseif kind == "UDim2" then
		return UD2.new(lerp(a.X.Scale, b.X.Scale, t), lerp(a.X.Offset, b.X.Offset, t), lerp(a.Y.Scale, b.Y.Scale, t), lerp(a.Y.Offset, b.Y.Offset, t))
	end
	return b
end
local function advance(dt)
	clock += dt
	for i = #tweens, 1, -1 do
		local w = tweens[i]
		local a = math.min(1, (clock - w.t0) / w.time)
		if w.again then -- for ever: a wait, there, and back if it reverses
			local turn = (clock - w.t0) % (w.wait + w.time * (if w.back then 2 else 1)) - w.wait
			a = math.max(0, if turn > w.time then 2 - turn / w.time else turn / w.time)
		end
		for k, v in w.goal do
			w.o[k] = lerp(w.from[k], v, a)
		end
		if a >= 1 and not w.again then
			table.remove(tweens, i)
		end
	end
	local due = {}
	for i = #timers, 1, -1 do
		if timers[i].at <= clock then
			table.insert(due, 1, table.remove(timers, i))
		end
	end
	for _, d in due do
		task.spawn(d.f, table.unpack(d.args, 1, d.args.n))
	end
	preRender.fire(dt)
end
preRender = signal()

-- services ---------------------------------------------------------------------------------------------------------------
local reduced, touch, playerGui = false, false, nil
local images, made = {}, {}
local services = {
	TweenService = { GetValue = function(_, a) return a end, Create = function(_, o, info, goal)
		return { Cancel = function(self)
			for i = #tweens, 1, -1 do
				if tweens[i].of == self then table.remove(tweens, i) end
			end
		end, Play = function(self)
			local from = {}
			for k in goal do
				from[k] = o[k]
			end
			table.insert(tweens, { o = o, goal = goal, from = from, t0 = clock, time = math.max(info.args[1], 1e-3), of = self, again = info.args[4] == -1, back = info.args[5], wait = info.args[6] or 0 })
		end }
	end },
	Players = { LocalPlayer = { UserId = 1, GetAttribute = function() return nil end, WaitForChild = function() return playerGui end } },
	TextService = { GetTextSize = function(_, t, px, _, room) -- (about as wide as Builder Sans, wrapped)
		local w = #t * px * 0.47
		return V2.new(math.min(w, room.X), px * 1.2 * math.ceil(w / room.X))
	end },
	MarketplaceService = { PromptProductPurchaseFinished = signal() },
	RunService = { PreRender = preRender, Heartbeat = preRender },
	UserInputService = setmetatable({ GetPropertyChangedSignal = signal, InputBegan = signal(), InputEnded = signal(), InputChanged = signal() }, { __index = function(_, k) return if k == "TouchEnabled" then touch else nil end }),
	GuiService = setmetatable({ GetPropertyChangedSignal = signal, GetGuiInset = function() return V2.new(0, 0) end }, { __index = function(_, k) return if k == "ReducedMotionEnabled" then reduced else nil end }),
	EncodingService = {
		Base64Decode = function(_, text) return buffer.tostring(text) end,
		DecompressBuffer = function(_, text) -- preview.py did it: PICTURES[data] = bytes in hex
			local hex = assert(PICTURES[string.sub(text, 1, 200)], "no such picture")
			local out = buffer.create(#hex // 2)
			for i = 0, #hex // 2 - 1 do
				buffer.writeu8(out, i, tonumber(string.sub(hex, i * 2 + 1, i * 2 + 2), 16))
			end
			return out
		end,
	},
	AssetService = { CreateEditableImage = function(_, p)
		local img = { Size = p.Size }
		function img.WritePixelsBuffer(_, _, _, px)
			assert(buffer.len(px) == p.Size.X * p.Size.Y * 4)
			img.px = px
		end
		function img.Destroy() end
		return img
	end },
}

-- modules ----------------------------------------------------------------------------------------------------------------
local loaded = {
	MeshBuilder = { freeze = function(c) return c end }, Sfx = { play = function() end },
}
local function node(path)
	return setmetatable({ path = path, WaitForChild = function(_, name) return node(if name == "Shared" then "" else name) end }, { __index = function(_, k) return if k == "Parent" or k == "Shared" then node("") elseif k == "kids" then {} elseif SOURCES[k] then node(k) else nil end })
end
local env
local function requireShim(n)
	if loaded[n.path] == nil then
		local fn = assert(loadstring(assert(SOURCES[n.path], "no module " .. n.path), "=" .. n.path))
		loaded[n.path] = setfenv(fn, setmetatable({ script = node(n.path) }, { __index = env }))()
	end
	return loaded[n.path]
end
env = setmetatable({
	game = { GetService = function(_, name) return services[name] or node("") end },
	Instance = { new = new }, UDim = UD, UDim2 = UD2, Vector2 = V2, Vector3 = v3, CFrame = cf, Color3 = C3, Enum = Enum, Font = {
		new = function(f, w, s) return { file = f, weight = tostring(w) } end, fromEnum = function(e) return { file = tostring(e), weight = "" } end,
	},
	ColorSequence = { new = function(k) return k end }, ColorSequenceKeypoint = { new = function(t, c) return { t, c } end },
	NumberSequence = { new = function(k) return k end }, NumberSequenceKeypoint = { new = function(t, v) return { t, v } end }, TweenInfo = plain("TweenInfo"),
	Content = { fromObject = function(img)
		local id = #images + 1
		images[id] = img
		return id
	end },
	require = requireShim, typeof = typeofShim, task = task, warn = function(...) print("warn", ...) end,
	Random = { new = function(seed) -- Looks: any numbers will do
		local s = seed % 2147483646 + 1
		local function n(_, a, b)
			s = s * 48271 % 2147483647
			return (a or 0) + ((b or 1) - (a or 0)) * (s - 1) / 2147483646
		end
		return { NextNumber = n, NextInteger = function(_, a, b) return math.floor(n(nil, a, b + 1)) end }
	end },
	os = setmetatable({ clock = function() return clock end }, { __index = os }),
}, { __index = getfenv() })

-- output: one object a line, depth first ------------------------------------------------------------------------------------
local function str(v)
	local kind = typeofShim(v)
	if kind == "UDim2" then
		return string.format("[%g,%g,%g,%g]", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
	elseif kind == "UDim" then
		return string.format("[%g,%g]", v.Scale, v.Offset)
	elseif kind == "Vector2" then
		return string.format("[%g,%g]", v.X, v.Y)
	elseif kind == "Color3" then
		return string.format("[%g,%g,%g]", v.R * 255, v.G * 255, v.B * 255)
	elseif kind == "string" or kind == "EnumItem" then
		local clean = tostring(v):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
		return '"' .. clean .. '"'
	elseif kind == "table" then
		if v.file then
			return string.format('["%s","%s"]', v.file, v.weight)
		end
		local out = {}
		for _, k in v do
			table.insert(out, string.format("[%g,%s]", k[1], str(k[2])))
		end
		return "[" .. table.concat(out, ",") .. "]"
	end
	return if kind == "number" or kind == "boolean" then tostring(v) else "null" -- (a photo's camera and light)
end
local function dump(o, depth)
	local out = {}
	for k, v in rawget(o, "props") do
		if k ~= "Parent" and type(v) ~= "function" then
			table.insert(out, '"' .. k .. '":' .. str(v))
			if k == "ImageContent" and not made[v] then
				made[v] = true
				local px = images[v].px
				print("image", v, images[v].Size.X, images[v].Size.Y, (string.gsub(buffer.tostring(px), ".", function(c) return string.format("%02x", string.byte(c)) end)))
			end
		end
	end
	print("obj", depth, "{" .. table.concat(out, ",") .. "}")
	for _, c in rawget(o, "kids") do
		dump(c, depth + 1)
	end
end

----------------------------------------------------------------------------------------------------------------------------
local function run(seconds)
	for _ = 1, math.round(seconds * 60) do
		advance(1 / 60)
	end
end
-- HudArt's portraits as the ticket shows them: {name, skin, hair, eyes, cut = the haircut they want, own hair / beard / glasses, paint}
local function portraits(gui, shot)
	local Art, Looks = requireShim(node("HudArt")), requireShim(node("Looks"))
	local function rgb(c) return c and C3.fromRGB(table.unpack(c)) end
	for i, who in shot.portraits do
		local t = Looks.get(i) -- keeps this table for the seed as long as somebody holds it
		who.t, t.hair, t.beard, t.glasses, t.tips = t, who.own or "classic", who.beard, who.glasses and { kind = who.glasses, color = rgb(who.frame) }, nil
		local bubble = new("Frame")
		bubble.Position, bubble.Size, bubble.BackgroundTransparency, bubble.Parent = UD2.fromOffset((i - 1) % shot.cols * 452 + 8, (i - 1) // shot.cols * 340 + 8), UD2.fromOffset(440, 326), 1, gui
		Art.put({ Parent = bubble, Size = UD2.fromOffset(500, 400), ZIndex = 3 }, "cloud")
		local paint = {}
		for k, c in who.paint or {} do
			paint[k] = rgb(c)
		end
		local function box(x, y, px)
			local b = new("Frame")
			b.Position, b.Size, b.BackgroundTransparency, b.ZIndex, b.Parent = UD2.fromOffset(x, y), UD2.fromOffset(px, px), 1, 4, bubble
			return b
		end
		local order = { name = who.name, look = { skin = rgb(who.skin), hair = rgb(who.hair), eyes = rgb(who.eyes) } }
		Art.face(box(table.unpack(shot.face)), order, i, who.cut, paint, 4, function() error("no picture") end)
		local label = new("TextLabel")
		label.Parent, label.Position, label.Size, label.BackgroundTransparency, label.TextSize, label.ZIndex = bubble, UD2.fromOffset(60, 250), UD2.fromOffset(340, 34), 1, 26, 6
		label.Text = who.name .. ": " .. (who.cut or "own " .. t.hair)
	end
	run(2)
end
local function count(o)
	local n = 1
	for _, c in rawget(o, "kids") do
		n += count(c)
	end
	return n
end

for _, shot in SHOTS do
	env.workspace = { GetServerTimeNow = function() return os.time() end, CurrentCamera = { ViewportSize = V2.new(shot.w, shot.h) } }
	loaded = { MeshBuilder = loaded.MeshBuilder, Sfx = loaded.Sfx }
	reduced, touch = shot.reduced == true, shot.phone == true
	services.UserInputService.PreferredInput = if touch then Enum.PreferredInput.Touch else Enum.PreferredInput.KeyboardAndMouse
	local gui = new("Frame")
	gui.Size, gui.BackgroundTransparency = UD2.fromOffset(shot.w, shot.h), 1
	local canvas = gui
	local lobby = shot.menu == "slots" or shot.menu == "invite"
	if (shot.safe or shot.scale) and not lobby then
		local scale = shot.scale or requireShim(node("Phone")).paper(gui.AbsoluteSize)
		gui = new("Frame")
		gui.Size, gui.BackgroundTransparency, gui.Parent = UD2.fromOffset(shot.w / scale, shot.h / scale), 1, canvas
		local s = new("UIScale")
		s.Scale, s.Parent = scale, gui
		requireShim(node("Ui")).floor = if touch then 12 else math.ceil(14 / scale)
	end
	local bought = {}
	local H = { gui = gui, pocket = shot.phone, profile = function() return shot.profile end, buy = function(id) table.insert(bought, id) end, onClose = function() end, franchise = function() end, opensAt = function() return nil end, onNext = function() end }
	local open
	if shot.after then
		playerGui = gui
		local plainNew = env.Instance
		env.Instance = { new = function(kind)
			local o = new(kind)
			if kind == "ScreenGui" then
				o.Size, o.BackgroundTransparency, o.AbsolutePosition = UD2.fromScale(1, 1), 1, V2.new(0, 0)
			end
			return o
		end }
		local over = requireShim(node("HudAfter")).open({ game = shot.after, best = shot.result.was, leave = function() end, play = function() end, buy = function() end, press = function() end,
			state = function() return { ready = not shot.intro or shot.intro ~= "buy", count = 2, buy = "R$ 15", wait = 2, again = shot.after == "nap" } end, out = function() end })
		over.set(shot.result.score, shot.result.best, 0)
		over.others({ { name = "Casey", score = 12 }, { name = "Alexandria", score = 21 }, { name = "Pip", score = 3 } })
		if shot.raid then
			local r, w, h = shot.raid, shot.w, shot.h
			over.clear()
			over.set(r.score, shot.result.best, 27)
			r.cheek, r.pupil = V2.new(w / 2 + r.side * h * 0.3, h * 0.59), V2.new(-0.6, -0.6) -- (as client/NapStage has it: render_nap_raid.py says where)
			r.pull = { at = V2.new(w / 2 + (r.pick - 2) * h * 0.44, h * 0.3), p = 0.6, tight = r.tight }
			over.raid(r)
			over.say(shot.say)
			run(0.6)
		elseif shot.intro then
			over.intro()
			over.wait("")
			run(1)
		else
			over.result(shot.result)
			over.wait("waiting for 1/4")
			run(shot.at or 2)
		end
		env.Instance = plainNew
	elseif shot.portraits then
		portraits(gui, shot)
	elseif shot.menu == "cash" then
		local prices = {25, 60, 150, 350}
		services.MarketplaceService.GetProductInfoAsync = function(_, product)
			for i, pack in requireShim(node("Config")).CASH_PACKS do
				if pack.product == product then return { PriceInRobux = prices[i] } end
			end
		end
		requireShim(node("HudCash")).new(H).show()
		run(2.75) -- settled, and some of the light on
	elseif shot.duel or lobby then
		H.hold, H.free = function() end, function() return true end
		playerGui = gui
		if lobby then
			local room = requireShim(node("Lobby"))
			room.hosting = function() return true end
			room.crew = function() return {{id = 1, name = "Casey"}} end
			room.mode = function() return "coop" end
			room.ask = function(kind)
				if kind == "slots" then
					return {at = 1, list = {{tier = 2, day = 6, cash = 157}, {tier = 4, day = 25, cash = 4150}, false, false, false, false, false, false}}
				end
				return {text = "X4WH7P"}
			end
		end
		local HudLobby = requireShim(node("HudLobbyReal"))
		HudLobby.init(H)
		gui.SalonLobby.Size, gui.SalonLobby.BackgroundTransparency = UD2.fromScale(1, 1), 1
		if shot.menu == "slots" then
			HudLobby.slots(function() end)
			local card = HudLobby.sheet.current().page.Slot3
			card.MouseEnter.fire()
			run(0.25)
			assert(card.Face.BackgroundColor3 == requireShim(node("Ui")).C.steel, "save card did not grey on hover")
			card.MouseLeave.fire()
		elseif shot.menu == "invite" then
			HudLobby.together()
			run(0.5) -- measure the board after the opening spring
			local board = HudLobby.sheet.current().board
			assert(touch or board.AbsoluteSize.X < shot.w * 0.7, "invite too wide on laptop")
			assert(not touch or board.AbsoluteSize.Y >= shot.h * 0.9, "invite shrank on phone")
		else
			HudLobby.duel({ winner = 2, rows = { { id = 2, name = "Casey", total = 91.2, secs = 95, steps = {} }, { id = 1, name = "Me", total = 84, secs = 120, steps = {} } } })
		end
		if lobby then run(0.5) end
	elseif shot.card then
		local Title, Config = requireShim(node("HudTitle")), requireShim(node("Config"))
		H.settings, H.touch, H.changed = { steady = true, volume = 0.8, voiceVolume = 0.6, musicVolume = 0.7, distance = 0.5, pimples = true, pores = false }, shot.phone, function() end
		for i, m in Config.MUSIC do
			H.settings[m.id] = i % 3 ~= 0
		end
		Title[shot.card](H)
		run(1)
		local body = shot.card == "rules" and gui.HouseRules.Face.Rules
		for _, c in if body then body.kids else {} do
			c.Position -= UD2.fromOffset(0, shot.scroll)
		end
	elseif shot.truck then
		H.data = shot.data or { n = 1, cash = 35, bonus = 0, target = 60, hit = false, visits = {} }
		open = requireShim(node("HudDay")).card(H)
		run(if shot.closing then 4 else 1)
		for _ = 1, shot.tour or 0 do -- NEXT, so many times
			local function find(o)
				if o.Name == "TourNext" then return o end
				for _, c in rawget(o, "kids") do
					local hit = find(c)
					if hit then return hit end
				end
			end
			find(gui).Activated.fire()
			run(1)
		end
		if not shot.closing then
			for _, f in services.UserInputService.InputBegan.list do
				f({ KeyCode = Enum.KeyCode.Return })
			end
			run(2)
		end
	else
		open = requireShim(node("HudShop")).new(H)
		open.show()
		run(1.2)
		if shot.menu == "catalogue" then
			local tab = gui.Catalogue.Section_cuts
			-- Tabs sit between the cover (39) and page (41) and extend beyond the paper.
			assert(tab.ZIndex > 39 and tab.ZIndex < gui.Catalogue.Sheet.ZIndex, "index outside the binding")
			assert(if touch then tab.Position.Y.Offset < -44 else tab.Position.X.Offset + tab.Size.X.Offset >= 40, "index hidden by the page")
			tab.Activated.fire()
			run(1)
			if touch then
				for _ = 1, 3 do
					gui.Catalogue.NextPage.Activated.fire()
					run(1)
				end
			end
		end
	end
	local book = gui:FindFirstChild("Catalogue")
	local before = book and count(book)
	for _, act in shot.acts or {} do
		if type(act) == "number" then
			run(act)
		elseif act == "frame" then
			print("frame", shot.name)
			dump(gui, 0)
		elseif act == "refresh" then
			open.refresh()
		elseif act == "settled" then
			-- a page may hold more or fewer rows than the first one, but no leaf, window or shadow may be left behind
			for _, c in book.kids do
				assert(c.Name ~= "Leaf" and c.Name ~= "Shade" and c.Name ~= "Fade", shot.name .. ": left behind: " .. c.Name)
			end
			local sheets = 0
			for _, c in book.kids do
				sheets += if c.Name == "Sheet" then 1 else 0
			end
			assert(sheets == (if shot.phone then 1 else 2), shot.name .. ": " .. sheets .. " sheets")
		elseif act == "home" then
			assert(count(book) == before, shot.name .. ": not the same page again")
		else
			for _, f in services.UserInputService.InputBegan.list do
				f({ KeyCode = Enum.KeyCode[act] })
			end
		end
	end
	local function has(o)
		if o.Text == shot.says then
			return true
		end
		for _, c in rawget(o, "kids") do
			if has(c) then
				return true
			end
		end
		return false
	end
	assert(not shot.says or has(gui), shot.name .. ": does not say " .. tostring(shot.says))
	if not shot.acts then
		print("frame", shot.name)
		dump(canvas, 0)
	end
	print("ok", shot.name)
	services.UserInputService.InputBegan.list = {}
	timers, tweens, preRender.list = {}, {}, {}
end
