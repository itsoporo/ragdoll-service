-- HUD: "Paper & Rubber" (design/ui/UI_SPEC.md). While you work: drawn things (HudArt) loose over the scene, the order in a thought
-- bubble; toasts and visit notes beside the face, without paper. Paperwork (catalogue, GLOSSIP cover) is for reading between customers.
-- Two layouts: Counter (mouse/gamepad, 1920x1080 design px) and Pocket (phone, 844x390 pt), rebuilt on change.
-- Pieces: HudSlip (the order), HudTools (the tools), HudShop (catalogue), HudCover (results), HudDay (day pill, closing card), HudTitle (title + house rules),
-- HudLobby (save slots, invites, watching), Ui (kit).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local State = require(Shared:WaitForChild("CustomerState"))
local Patience = require(Shared:WaitForChild("Patience"))
local Reading = require(Shared:WaitForChild("Reading"))
local Taste = require(Shared:WaitForChild("Taste"))

local Art = require(script.Parent:WaitForChild("HudArt"))
local Icons = require(script.Parent:WaitForChild("HudIcons"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Slip = require(script.Parent:WaitForChild("HudSlip"))
local ToolPanel = require(script.Parent:WaitForChild("HudTools"))
local TouchKeys = require(script.Parent:WaitForChild("TouchKeys"))
local ViewPad = require(script.Parent:WaitForChild("ViewPad"))
local Shop = require(script.Parent:WaitForChild("HudShop"))
local CashShop = require(script.Parent:WaitForChild("HudCash"))
local Cover = require(script.Parent:WaitForChild("HudCover"))
local Title = require(script.Parent:WaitForChild("HudTitle"))
local Day = require(script.Parent:WaitForChild("HudDay"))
local HudLobby = require(script.Parent:WaitForChild("HudLobby"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Input = require(script.Parent:WaitForChild("Input"))
local PadFocus = require(script.Parent:WaitForChild("PadFocus"))
local PadLayout = require(script.Parent:WaitForChild("PadLayout"))
local PadHints = require(script.Parent:WaitForChild("PadHints"))
local HudPlugs = require(script.Parent:WaitForChild("HudPlugs"))
local HudStay = require(script.Parent:WaitForChild("HudStay"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Tools = require(script.Parent:WaitForChild("Tools"))

local C, F = Ui.C, Ui.F
local HUD = {}
HUD.settings = { steady = true, voices = true, zoomHold = false, volume = 0.8, voiceVolume = 0.8, musicVolume = 0.8, ambient = true, twoThumb = false, distance = 0.5, cheatClosed = false } -- distance: init.client keeps it at the camera's; all but steady and twoThumb are saved
for kind in Config.SWITCHES do -- (these and the music tracks: Prefs reads and saves them)
	HUD.settings[kind] = true
end
for _, m in Config.MUSIC do
	HUD.settings[m.id] = true
end
-- shortcut: folded away until opened again, for this visit; save it with the profile if players ask
local folded = { ticket = false, tools = false }

local callbacks = {} -- tool(id, guard), buy(id, touring), settings(s), finish(), chair(i), nextShift(), franchise(), short(cash missing), skipTutorial(), play(go): Play pressed, go() = open the salon
function HUD.on(name, fn)
	callbacks[name] = fn
end

-- DeviceSafeInsets: a camera point is counted from the corner of the device-safe area, so on a None canvas it is off by the cutout of a notched phone.
local function screen(name: string, order: number)
	local g = Ui.new("ScreenGui", {
		Name = name, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = order,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	})
	return g, Ui.new("UIScale", { Parent = g })
end
local gui, scale = screen("SalonHUD", 1)
local touchGui, touchScale = screen("SalonTouch", 2)
local overlay = screen("SalonOverlay", 3) -- world-projected bits (squeeze meter, tutorial ring), viewport pixels: applyLayout leaves its insets alone
overlay.ClipToDeviceSafeArea = false -- a ring round a key at the edge is not cut off there
local modalGui, modalScale = screen("SalonModal", 6)
local paper, modal = PadLayout.canvas(gui), PadLayout.canvas(modalGui)

local profile = { cash = 0, unlocked = {}, stars = 0, served = 0, decor = {} }
local cur = { info = nil, view = nil, before = nil, slipInfo = nil, chair = 1 }
local chairInfos, chairMoods = {}, {}
local known = false -- the real profile has arrived
local L: any = {} -- widgets of the current layout
local spectating = 0 -- HUD.spectators
local unlocked = { starter = true } -- what the room may use (co-op: the partners' unlocks too)
local pocket, isTouch, uiScale = false, false, 1
local day, dayOpensAt = nil, nil -- the running day (server "shift" / "today"); when the next one opens without us
local readyFor = nil -- {n, of}: how many of the salon have asked for the next day

local function isMakeupId(id)
	return id == "lipstick" or id == "blush" or id == "shadow"
end

----------------------------------------------------------------------------------------------------
-- Toasts, newest on top, each up as long as it takes to read. While you work they are bare words to the right of the customer's face
-- (Ui.aside); over the title and the day card, where there is no face to keep clear of, Dymo label tape in the middle. A new one pushes
-- the oldest out when there are more than TOASTS, or more than TOAST_LINES lines in all.
local TOASTS, TOAST_LINES, TOAST_ROOM = 3, 6, 640
local toastN = 0
-- The lesson on screen (its steps: "Tutorial" below). held = the tool in hand; quiet = a note is up, so nothing else may point; heat = the towel's.
local TUTORIAL: any = {}
local tutorial: any = { active = false, step = 1, shownAt = 0, pending = false, target = nil }
local WAITED = { mask = true, dry = true, peel = true, strip = true, tug = true, cool = true, towel = true, ["grab:towel"] = true } -- the steps whose notes say how long it takes to set
local ERROR_WORDS = { "can't", "couldn't", "try again", "no customer", "closed", "need $", "first", "unknown", "slap" }
function HUD.toast(text: string, kind: string?, translated: boolean?)
	local list = L.toasts
	if not list then
		return
	end
	if kind == "wait" then -- how long to let it set
		local s = tutorial.active and tutorial.quiet and TUTORIAL[tutorial.step]
		if s and WAITED[s.key] then
			return -- the lesson's note says it already
		end
		kind = nil
	end
	text = tostring(text)
	local lower = string.lower(text)
	if not kind then
		for _, w in ERROR_WORDS do
			if string.find(lower, w, 1, true) then
				kind = "error"
				break
			end
		end
		if string.find(lower, "joined", 1, true) or string.find(lower, "took chair", 1, true) then
			kind = "join"
		end
	end
	if not translated then text = Ui.translate(text) end
	if pocket and (list.Parent == L.root or Lobby.watch) then
		Phone.tell(text, if kind == "error" then Color3.fromRGB(255, 160, 160) else nil)
		if kind == "error" or kind == "join" then
			Ui.sfx(if kind == "error" then "boing" else "ding", 0.35)
		end
		return
	end
	for _, c in list:GetChildren() do
		if (pocket and c:IsA("Frame")) or c:GetAttribute("text") == text then
			c:Destroy() -- the same line twice (three slaps in a row) is one label, not a stack
		end
	end
	toastN -= 1
	local h = if pocket then 26 else 40
	local beside = list.Parent == L.root
	local slot = Ui.frame({ Parent = list, LayoutOrder = toastN, Size = if beside then UDim2.fromScale(1, 0) else UDim2.fromOffset(0, h), AutomaticSize = if beside then Enum.AutomaticSize.Y else Enum.AutomaticSize.XY })
	slot:SetAttribute("text", text)
	local strip, label, lines
	if pocket then
		-- Paper screens have one clear strip above the card. Long notices fit
		-- that strip instead of growing down over purchases and the day total.
		slot.AutomaticSize, slot.Size = Enum.AutomaticSize.None, UDim2.new(1, 0, 0, 24)
		strip = Ui.frame({ Parent = slot, Size = UDim2.fromScale(1, 1), BackgroundColor3 = if kind == "error" then C.stamp else C.ink }, { Ui.corner(4) })
		label = Ui.fitLabel(Ui.text({ Parent = strip, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0),
			AutoLocalize = false, Text = text, FontFace = F.key, TextSize = 17, TextColor3 = C.paper }))
		lines = 1
	elseif beside then
		local size = if pocket then 14 else math.round(math.max(26, 21 / uiScale)) -- a laptop's shrunken HUD must not shrink the words
		label = Ui.aside({ Parent = slot, AutoLocalize = false, Text = text, TextSize = size, TextColor3 = if kind == "error" then Color3.fromRGB(255, 160, 160) else nil })
		strip, lines = label, math.ceil((utf8.len(text) or #text) * size * 0.55 / list.Size.X.Offset)
	else
		strip, label, lines = Ui.dymo(slot, text, h, if pocket then 13 else 20, if kind == "error" then C.stamp else C.ink, math.clamp(list.AbsoluteSize.X / modalScale.Scale, 160, TOAST_ROOM), true)
	end
	slot:SetAttribute("lines", lines)
	local outline = label:FindFirstChildOfClass("UIStroke")
	local function fade(t: number, from: number, to: number, dir)
		label.TextTransparency = from
		Ui.tw(label, t, { TextTransparency = to }, Ui.QUAD, dir)
		if outline then
			outline.Transparency = from
			Ui.tw(outline, t, { Transparency = to }, Ui.QUAD, dir)
		else
			strip.BackgroundTransparency = from
			Ui.tw(strip, t, { BackgroundTransparency = to }, Ui.QUAD, dir)
		end
	end
	strip.Position = UDim2.fromOffset(if pocket then 0 elseif beside then 20 else -20, 0)
	Ui.tw(strip, 0.18, { Position = UDim2.fromOffset(0, 0) })
	fade(0.18, 1, 0, Ui.OUT)
	if kind == "error" then
		Ui.sfx("boing", 0.3)
	elseif kind == "join" then
		Ui.sfx("ding", 0.4, 0.9)
	end
	local frames = {}
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			table.insert(frames, c)
		end
	end
	table.sort(frames, function(a, b)
		return a.LayoutOrder < b.LayoutOrder -- newest first
	end)
	local sum = 0
	for i, f in frames do
		sum += f:GetAttribute("lines")
		if i > 1 and (i > TOASTS or sum > TOAST_LINES) then
			f:Destroy()
		end
	end
	task.delay(Reading.seconds(text), function()
		if slot.Parent then
			Ui.tw(strip, 0.3, { Position = UDim2.fromOffset(0, -10) }, Ui.QUAD, Ui.IN)
			fade(0.3, 0, 1, Ui.IN)
			task.wait(0.3)
			slot:Destroy()
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- A tool reading follows the hand, or shares the phone's status area.
local READINGS = {
	pop = { "HOLD!", "POP!" },
	rinse = { "RINSE", "CLEAN!" },
	towel = { "HEAT", "WARM", "HOT" },
	peel = { "PEEL", "SLOW", "TEAR" },
	damp = { "DAMP HAIR", "+40% SNIP" },
}
local meter: any = {}
do
	local holder = Ui.frame({ Name = "Squeeze", Parent = overlay, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(56, 260), Visible = false })
	local cap = Ui.frame({ Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.paper, ZIndex = 2 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local inner = Ui.frame({ Parent = cap, Position = UDim2.fromOffset(7, 8), Size = UDim2.new(1, -14, 1, -16), ZIndex = 2 })
	meter.fill = Ui.frame({ Parent = inner, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = C.note, ZIndex = 3 }, { Ui.corner(UDim.new(0.5, 0)) })
	meter.red = Ui.frame({ Parent = inner, Size = UDim2.fromScale(1, 0.08), BackgroundColor3 = C.sore, ZIndex = 4 }, { Ui.corner(8) })
	meter.zone = Ui.frame({ Parent = inner, Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = C.teal, BackgroundTransparency = 0.45, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(3, C.tealLo) })
	meter.needle = Ui.frame({ Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 22, 0, 12), BackgroundColor3 = C.ink, ZIndex = 8 }, { Ui.corner(6) })
	meter.title = Ui.text({ Name = "Action", Parent = holder, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(120, 26), Text = "", FontFace = F.print, TextSize = 20, TextColor3 = C.paper, ZIndex = 9 }, { Ui.outline(2) })
	meter.warning = Ui.text({ Name = "Warning", Parent = holder, Position = UDim2.new(1, 8, 0, 4), Size = UDim2.fromOffset(80, 24), Text = "", FontFace = F.marker, TextSize = 18, TextColor3 = C.sore, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, { Ui.outline(2) })
	meter.goal = Ui.text({ Name = "Goal", Parent = holder, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(88, 28), Text = "", FontFace = F.marker, TextSize = 22, TextColor3 = C.paper, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, { Ui.outline(2) })
	meter.holder = holder
	meter.scale = Ui.scaleOf(holder)
	meter.inside = false
	meter.shown = false
end

function HUD.meter(p: number?, lo: number?, hi: number?, action: string?)
	tutorial.heat = if action == "towel" then p else nil
	local reading = action and READINGS[action]
	if not reading then
		p = nil
	end
	if pocket then
		meter.holder.Visible, meter.shown = false, false
		if L.squeeze then
			L.squeeze(p, lo, hi, reading and reading[1])
		end
		return
	end
	if p == nil then
		if meter.shown then
			meter.shown = false
			if meter.inside and meter.action == "rinse" then
				Ui.tw(meter.scale, 0.15, { Scale = uiScale * 1.15 })
				task.delay(0.15, function()
					if not meter.shown then
						meter.holder.Visible = false
					end
				end)
			else
				meter.holder.Visible = false
			end
		end
		return
	end
	local zlo, zhi = lo or 0.6, hi or 0.8
	if meter.action ~= action then
		meter.action = action
		meter.title.Text, meter.goal.Text = reading[1], reading[2]
		meter.warning.Text, meter.red.Visible = reading[3] or "", reading[3] ~= nil
	end
	if not meter.shown then
		meter.shown = true
		meter.holder.Visible = true
		meter.scale.Scale = uiScale * 0.6
		Ui.tw(meter.scale, 0.2, { Scale = uiScale }, Ui.BACK)
	end
	local vp = workspace.CurrentCamera.ViewportSize
	local edge = vp.X * PadLayout.margin()
	local x = math.clamp(Input.aim.X + 150 * uiScale, edge + 60 * uiScale, vp.X - edge - 145 * uiScale)
	meter.holder.Position = UDim2.fromOffset(x, vp.Y * 0.5)
	local pc = math.clamp(p, 0, 1)
	meter.fill.Size = UDim2.fromScale(1, pc)
	meter.zone.Position = UDim2.fromScale(0, 1 - zhi)
	meter.zone.Size = UDim2.fromScale(1, zhi - zlo)
	meter.goal.Position = UDim2.new(1, 8, 1 - (zlo + zhi) / 2, 0)
	meter.needle.Position = UDim2.fromScale(0.5, 1 - (8 + pc * 244) / 260)
	meter.inside = pc >= zlo and pc <= zhi
	meter.needle.BackgroundColor3 = if meter.inside then C.tealLo else C.ink
	meter.holder.Rotation = if meter.inside and action ~= "damp" then 2 * math.sin(os.clock() * 2 * math.pi / 0.1) else 0
end

-- What is still in the skin: rides above the hand while a hand tool that takes it out is held.
local dotsLeft = Ui.text({ Name = "DotsLeft", Parent = overlay, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(440, 34), FontFace = F.marker, TextSize = 26, TextColor3 = C.paper, Visible = false, ZIndex = 9 }, { Ui.outline(2) })
local dotsScale = Ui.scaleOf(dotsLeft)
local dotCount
local function showDots(ctx)
	local on = ctx.view and ctx.held and (ctx.held.id == "cream" or ctx.held.id == "extractor") and CameraRig.view() == "front"
	local n = if on then State.plugsLeft(ctx.view.state) else 0
	dotsLeft.Visible = n > 0 and not pocket
	if n > 0 then
		if n ~= dotCount then
			dotCount = n
			dotsLeft.AutoLocalize = false
			dotsLeft.Text = if n == 1 then Ui.translate("1 dot left") else Ui.format("Dots", "%d dots left", n)
		end
		if pocket then
			return dotsLeft.Text
		end
		dotsLeft.Position = UDim2.fromOffset(Input.aim.X, Input.aim.Y - 90 * uiScale)
		dotsScale.Scale = uiScale
	end
end

-- Everything that is only told stands to the right of the face: left of the tools, under the wallet. First the vacuum's count, then the
-- toasts (then MetaUI's visit notes).
local porePanel = require(script.Parent:WaitForChild("HudPores")).new(overlay)
local dryGauge = require(script.Parent:WaitForChild("HudDry")).new(overlay)
local toastDrop, railShown = 0, false
local function asideAt(): (number, number) -- from the right edge, from the top
	return if pocket then 92 elseif L.panel then L.panel.reach() else 40, if pocket then 108 else PadLayout.headerY + (if railShown then 152 else 136)
end
local function placeToasts()
	local beside = L.toasts.Parent == L.root
	L.toasts.ZIndex = if beside then 30 else 95 -- (over the catalogue)
	if pocket then
		-- The title clock reaches into the upper right. Stay left of it and
		-- below the Roblox buttons. In play, Phone.panel takes over.
		L.toasts.Visible = not beside
		if not beside then
			L.toasts.AnchorPoint = Vector2.zero
			L.toasts.Position = UDim2.fromOffset(10, 1)
			L.toasts.Size = UDim2.new(0.5, 92, 0, 0)
			return
		end
	end
	local right, top = asideAt()
	L.toasts.AnchorPoint = Vector2.new(if beside then 1 else 0.5, 0)
	local vp = workspace.CurrentCamera.ViewportSize / uiScale
	L.toasts.Size = if beside then UDim2.fromOffset(if pocket then math.clamp(vp.X / 2 - 0.27 * vp.Y - right, 130, 190) else math.round(math.max(320, 270 / uiScale)), 0) else UDim2.new(1, -40, 0, 0) -- (a narrow phone: not over the cheek)
	L.toasts.Position = if beside then UDim2.new(1, -right, 0, top + toastDrop / uiScale) else UDim2.new(0.5, 0, 0, if pocket then 60 else 106)
	L.toasts.UIListLayout.HorizontalAlignment = if beside then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center
end
local function showPores(ctx, dt: number)
	local right, top = asideAt()
	local inset = workspace.CurrentCamera.ViewportSize * (PadLayout.margin() / uiScale)
	local h, reading = porePanel.update(ctx, dt, uiScale, pocket, right + inset.X, top + inset.Y)
	if pocket then
		return reading
	end
	if L.toasts and h ~= toastDrop then
		toastDrop = h
		placeToasts()
	end
end

----------------------------------------------------------------------------------------------------
-- Tutorial (first customer): sticky note, marker ring + arrow, dimmed paper. text / touch / pad: the words for each device; keys, mouse,
-- glove and button (a gamepad's): the picture beside them.
local K = Enum.KeyCode
local FIRST = {
	{ key = "boop", title = "Boop the nose!", empty = true, text = "Click their nose!", touch = "Tap their nose!", pad = "Left stick to the nose, then RT!", mouse = true, button = K.ButtonR2 },
	{ key = "grab:safetyscissors", title = "Get the scissors!", text = "Click the scissors!", touch = "Tap the scissors!", pad = "Press LB, point at them, then RT!", mouse = true, button = K.ButtonL1 },
	{ key = "cut", title = "Cut the hair!", text = "Hold and drag over the red hair!", touch = "Drag over the red hair!", pad = "Hold RT and move over the red hair!", mouse = true, button = K.ButtonR2, till = "quarter" },
	-- aside: a detour once a quarter is cut (sprayProgress), how day 1 introduces the bottle; it waits until the hair is wet, or the cut is done.
	{ key = "grab:spray", title = "Spray to cut faster!", text = "Click the Spray Bottle!", touch = "Tap TOOLS, then the Spray Bottle!", pad = "Press LB, point at it, then RT!", mouse = true, button = K.ButtonL1, aside = true },
	{ key = "spray", title = "Spray!", text = "Click the hair until it is wet!", touch = "Tap the hair until it is wet!", pad = "Press RT until the hair is wet!", mouse = true, button = K.ButtonR2, aside = true },
	{ key = "grab:safetyscissors", title = "Now cut!", text = "Grab your scissors!", pad = "Press LB for your scissors!", mouse = true, button = K.ButtonL1, aside = true },
	{ key = "hold", title = "Hold them still!", text = "Click HOLD HEAD, or press H!", touch = "Tap HEAD!", pad = "Press RB to hold their head!", keys = { "H" }, button = K.ButtonR1 },
	{ key = "walk", title = "Look around!", text = "Press A or D!", touch = "Push the stick!", pad = "Move the right stick!", keys = { "A", "D" }, button = K.Thumbstick2 },
	{ key = "check", title = "Copy the picture!", text = "Cut all the red hair!" },
	{ key = "finish", title = "All done?", text = "Click DONE!", touch = "Tap DONE!", pad = "Press the View button!", keys = { "F" }, glove = "DONE!", button = K.ButtonSelect },
}
-- First use of something you just bought (order.guide): same notes, no dimming. Hair styles need no lesson.
-- title: for a tool they know already. done: the job that, once ticked off, needs this tool no more.
local function pickStep(id: string, name: string, title: string?, done: string?)
	return { key = "grab:" .. id, done = done, title = title or "New: " .. name .. "!", text = "Click the " .. name .. "!", touch = "Tap TOOLS, then the " .. name .. "!", pad = "Press LB, point at it, then RT!", mouse = true, button = K.ButtonL1 }
end
local bell = table.clone(FIRST[#FIRST])
-- kind: the job (Orders.score step) this note waits on being ticked off; without, its first event does
-- word: under the ring, where the job is done another way with this tool (JOBS)
local function useStep(key: string, title: string, text: string, kind: string?, done: string?, word: string?)
	return { key = key, done = done, word = word, title = title, text = text, touch = (text:gsub("Click", "Tap")), pad = (text:gsub("Click", "Press RT on"):gsub("^Hold ", "With RT, hold "):gsub("drag", "move")), mouse = true, kind = kind, button = K.ButtonR2 }
end
local function dots() -- what the towel or the strip leaves in the skin
	return pickStep("cream", "Face Cream", "Get the cream!", "pores"), useStep("vac", "Cream!", "Rub cream on the dots!", "pores"), bell
end
-- Something has to set, cool or dry first: only the note, no picture of a button and no ring until it can be done.
local function waitStep(till: string, text: string)
	return { key = "dry", title = "Wait!", text = text, till = till }
end
local function mop(id: string, name: string, title: string, text: string, word: string?) -- sweeping is for after the haircut: the notes wait for it
	return { pickStep(id, name), useStep("sweep", title, text, "sweep", nil, word), bell, afterCut = true }
end
local function peelStep(title: string, job: string?)
	local s = useStep("peel", title, "Drop the brush, then peel slowly!", job)
	s.pad = "Press B to drop it, then hold RT and peel!"
	return s
end
-- Mud on, mud dry, mud off. job = the ticket's job that says when enough is on.
local function mud(job: string, paint: string)
	local on = useStep("mask", "Paint!", paint)
	on.till, on.done = job, job
	return pickStep("maskbrush", "Clay Mask"), on, waitStep("dry", "Wait until the mud turns pale!"), peelStep("Peel!", job), bell
end
local soap = useStep("wash", "Soap!", "Rub soap on the face, not the eyes!")
soap.till, soap.done = "wash", "wash"
-- From day 2 on every haircut lesson opens with these two. wet: nobody is moved on past them until the hair is wet (sprayProgress).
local SPRAY, WET = table.clone(FIRST[4]), table.clone(FIRST[5])
SPRAY.title, SPRAY.aside, SPRAY.wet, WET.aside, WET.wet = "Spray first!", nil, true, nil, true
-- New scissors or first multi-level cut: wet the hair first. With levels (Orders.LEVELLED): pick one, cut what glows, and what the bars under the cards say.
local function cutLesson(id: string, name: string, title: string?)
	if not Orders.guarded(id) then
		return { SPRAY, WET, pickStep(id, name, title), useStep("cut", "Cut!", "Hold and drag over the hair!", "haircut"), bell }
	end
	local level = useStep("level", "Pick the length!", "Click the number that blinks!")
	level.pad = "Press X for the number that blinks!"
	local glow = useStep("glow", "Cut what glows!", "Hold and drag over the hair that glows!")
	glow.till = "level"
	return {
		SPRAY, WET, pickStep(id, name, title), level, glow,
		{ key = "bars", secs = 6, title = "Watch the bars!", text = "A full green bar is done!" },
		useStep("rest", "Fill every bar!", "Now the next number that blinks!", "haircut"),
		bell,
	}
end
local MAKEUP_OF = { lipstick = "lips", blush = "blush", shadow = "shadow" } -- [tool] = a makeup job's style
local MAKEUP_TITLE = { lipstick = "Paint the lips!", blush = "Paint the cheeks!", shadow = "Paint above the eyes!" }
local function makeupSteps(id: string)
	local use = useStep("makeup", MAKEUP_TITLE[id], "Rub until the stripes are gone!", "makeup")
	use.style = MAKEUP_OF[id]
	return pickStep(id, Config.TOOL_BY_ID[id].name), use
end
local GUIDES = {
	brush = mop("hairbrush", "Brush", "Sweep!", "Rub the hair off their clothes!", "RUB"),
	mohawk = cutLesson("safetyscissors", "Scissors", "Get the scissors!"),
	kitchen = cutLesson("scissors", "Kitchen Scissors"),
	hottowel = { pickStep("towel", "Hot Towel"), { key = "cool", title = "Too hot!", text = "Wave it until the gauge is green!", till = "cool" }, useStep("towel", "Hot towel!", "Hold it still on their face!", nil, "pores"), dots() },
	handtrim = cutLesson("barberscissors", "Barber Scissors"),
	clippers = cutLesson("proscissors", "Pro Scissors"),
	fan = mop("fan", "Hand Fan", "Whoosh!", "Hold the fan on their clothes!", "HOLD"),
	leafblower = mop("leafblower", "Leaf Blower", "Whoosh!", "Blow their clothes, not the face!", "HOLD"),
	airblower = mop("airblower", "Pressure Blower", "Bang!", "Click their clothes!"),
	clay = { mud("pores", "Paint mud on all the dots!") },
	strips = { pickStep("strip", "Nose Strips"), useStep("strip", "Stick it!", "Put it on the nose!", nil, "pores"), waitStep("stiff", "Wait until it is white and stiff!"), useStep("tug", "Peel!", "Pull it off slowly with an empty hand!"), dots() },
	tweezers = { pickStep("extractor", "Tweezers"), useStep("vac", "Pluck!", "Hold them on the dots!", "pores", nil, "HOLD"), bell },
	skinvac = { pickStep("suction", "Skin Vacuum"), useStep("vac", "Vacuum!", "Hold and drag it over the dots!", "pores", nil, "DRAG"), bell },
	wash = { pickStep("foam", "Foam"), soap, pickStep("rinse", "Rinse Bottle", nil, "wash"), useStep("rinse", "Rinse!", "Pour water on the soap!", "wash"), bell },
	pores = { pickStep("cream", "Face Cream"), useStep("vac", "Cream!", "Rub cream on the dots!", "pores"), bell },
	pimples = { useStep("pop", "Pop it!", "Hold a pimple with an empty hand!", "pimples"), bell },
	mask = { mud("mask", "Paint mud on the whole face!") },
	teeth = { pickStep("toothbrush", "Toothbrush"), useStep("brush", "Brush!", "Rub the teeth. Pull spinach out by hand!", "teeth"), bell },
	massage = { useStep("massage", "Head rub!", "Draw slow circles with an empty hand!", "massage"), bell },
	makeup = { makeupSteps("lipstick") },
	brows = { pickStep("trimmer", "Brow Trimmer"), useStep("brow", "Cut a line!", "Pull across the red part!", "brows"), bell },
	thirst = { pickStep("cup", "Water Cup", nil, "thirst"), useStep("water", "Water!", "Hold the cup to their mouth!", "thirst"), bell },
}
-- A late tool on loan (Shared.Taste): take it, try it, and when it can be theirs. Each note says that it is for fun.
local LOANS = {
	toothbrush = useStep("brush", "Try it!", "Rub the teeth. It's just for fun!"),
	lipstick = useStep("makeup", "Try it!", "Rub the stripy lips. It's just for fun!"),
	cream = useStep("cream", "Try it!", "Rub the face. It's just for fun!"),
	maskbrush = useStep("mask", "Try it!", "Paint the face. It's just for fun!"),
}
LOANS.lipstick.style = "lips"
table.insert(GUIDES.makeup, bell)
-- Over to the haircut.
local function realJob(title: string, lead: string): any
	local id = Config.bestOf("cut", unlocked)
	return { key = "grab:" .. (if Config.TOOL_BY_ID[id] and id ~= "hands" then id else "safetyscissors"), done = "haircut", title = title,
		text = lead .. "Grab your scissors!", pad = lead .. "Press LB for your scissors!", mouse = true, button = K.ButtonL1, real = true }
end
GUIDES.spray = { FIRST[4], FIRST[5], FIRST[6], bell, quarter = true } -- still day 1, past the first customer, and never used the bottle
local function loanSteps(id: string, order: any?)
	local name, u = Config.TOOL_BY_ID[id].name, Taste.unlock(id)
	local over = { key = "over", secs = 10, title = "Like it?", text = u.name .. ": on the truck after day " .. Config.sellDay(u, profile) .. "." }
	local steps = { pickStep(id, name, "On loan: " .. name .. "!"), LOANS[id] }
	if id == "maskbrush" then
		steps[2].till = "coat"
		table.insert(steps, waitStep("dry", "Wait until the mud turns pale!"))
		table.insert(steps, peelStep("Peel it!"))
	end
	table.insert(steps, over)
	local job = order and order.services and order.services[1]
	if job and job.kind == "haircut" and not order.guide then
		table.insert(steps, realJob("Now the real job!", ""))
	end
	return steps
end
TUTORIAL = FIRST
local T: any = {} -- the touch layer (built further down)

local ring = Ui.frame({ Name = "Ring", Parent = overlay, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(120, 120), Visible = false }, { Ui.corner(UDim.new(0.5, 0)) })
-- under the ring: what to do there, in one word
local ringWord = Ui.text({ Name = "RingWord", Parent = overlay, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(100, 30), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.cuff, BackgroundTransparency = 0, TextColor3 = C.paper, FontFace = F.print, TextSize = 20, Visible = false, ZIndex = 9 }, { Ui.corner(8) })
local ringStroke = Ui.stroke(9, C.cuff)
ringStroke.Parent = ring
local ringScale = Ui.scaleOf(ring)
local breathe: Tween? = nil
local arrowBars = {}
for i = 1, 3 do
	arrowBars[i] = Ui.frame({ Parent = overlay, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 8), BackgroundColor3 = C.cuff, Visible = false }, { Ui.corner(4) })
end
local function hideArrow()
	for _, b in arrowBars do
		b.Visible = false
	end
end

-- Subtle blue reminder ring for the Spray Bottle when holding scissors over dry, unfinished hair.
local SPRAY_BLUE = Color3.fromRGB(70, 175, 255)
local sprayRing = Ui.frame({ Name = "SprayRing", Parent = overlay, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(96, 96), Active = false, Visible = false, ZIndex = 9 }, { Ui.corner(UDim.new(0.5, 0)) })
local sprayStroke = Ui.stroke(5, SPRAY_BLUE)
sprayStroke.Parent = sprayRing

-- R: which hand you have now, by the cursor, for a moment.
local swapTag: GuiObject? = nil
function HUD.swapped(left: boolean, at: Vector2)
	if pocket then
		Phone.tell(Ui.translate(if left then "Left hand" else "Right hand"))
		return
	end
	if swapTag then
		swapTag:Destroy()
	end
	local tag = Ui.dymo(overlay, if left then "< left hand" else "right hand >", 40, 24, C.cuff)
	tag.AnchorPoint, tag.Position, tag.ZIndex = Vector2.new(0.5, 1), UDim2.fromOffset(at.X, at.Y - 56 * uiScale), 30
	local scale = Ui.scaleOf(tag)
	scale.Scale = 0.6 * uiScale
	Ui.tw(scale, 0.18, { Scale = uiScale }, Ui.BACK)
	swapTag = tag
	task.delay(0.8, tag.Destroy, tag)
end

local function ask(what: string, value: any)
	task.spawn(pcall, function()
		require(Shared:WaitForChild("Net")).get().Request:InvokeServer(what, value)
	end)
end
local function told(what: string) -- a lesson that is given once per save
	profile[what] = true -- (the server's copy is the one that is kept)
	ask(what, true)
end
-- Bad at this job twice in a row (Orders.learn): its lesson again, once.
local function relearn(key: string): boolean
	if Lobby.watch or Lobby.mode() == "compete" or not Orders.relearns(profile, key) then
		return false
	end
	profile.poor[key] = nil
	ask("relearnt", key)
	return true
end
local LADDER = { haircut = "cut", sweep = "sweep", pores = "skin" } -- jobs with a lesson for each tool: the best one owned
local function relesson(order): any
	for _, job in if order.tutorial or order.guide or order.lent then {} else Orders.jobs(order) do -- one lesson a visit
		local key, steps = Orders.jobKey(job), nil
		if LADDER[key] then
			local tool = Config.TOOL_BY_ID[Config.bestOf(LADDER[key], unlocked)]
			steps = tool and GUIDES[if tool.unlock == "starter" then "mohawk" else tool.unlock]
		elseif job.kind == "makeup" then
			for id, style in MAKEUP_OF do
				steps = if style == key then { makeupSteps(id) } else steps
			end
		else
			steps = GUIDES[key]
		end
		if steps and relearn(key) then
			steps = table.clone(steps)
			local at = 1
			while steps[at].wet do
				at += 1
			end
			steps[at] = table.clone(steps[at])
			steps[at].title = "Let's try that again!"
			return steps
		end
	end
	return nil
end
-- The colour this customer ordered for their "lips" / "blush" / "shadow".
local function wantedColor(ctx, style: string): number?
	for _, s in ctx.order and ctx.order.services or {} do
		if s.kind == "makeup" and s.style == style then
			return s.color
		end
	end
	return nil
end

-- The spray bottle has been used on some hair, or its note was skipped: once is enough.
local function sprayTold()
	if not profile.spraySeen then
		told("spraySeen")
	end
end

-- Every tutorial note can be skipped: Tilly notifies the server, guide lessons simply dismiss.
local function skipNote()
	local s = TUTORIAL[tutorial.step]
	if s and s.key ~= "surprise" and (s.aside or s.wet) then
		sprayTold()
	end
	for _, step in TUTORIAL do
		if step.key == "makeup" and step.kind then
			told(step.style .. "Seen")
		end
	end
	if TUTORIAL == FIRST and callbacks.skipTutorial then
		callbacks.skipTutorial()
	else
		HUD.endTutorial()
	end
end

local function noteFor(step)
	local n = L.note
	if not n then
		return
	end
	local s = TUTORIAL[step]
	if isTouch then
		tutorial.target = nil
		n.skip.Visible = s ~= nil
		Phone.teach(if s then Ui.translate(s.title) .. " " .. Ui.translate(s.touch or s.text) else nil)
		return
	end
	local old = n.holder
	if old then
		-- old note flies off
		Ui.tw(old, 0.25, { Position = old.Position + UDim2.fromOffset(-60, 0), Rotation = -25 }, Ui.QUAD, Ui.IN)
		task.delay(0.25, function()
			old:Destroy()
		end)
	end
	n.holder = nil
	tutorial.target = nil
	if not s then
		return
	end
	local pad = Input.preferred() == Enum.PreferredInput.Gamepad
	local w = if pocket then 206 else 440
	local holder, face = Ui.note({
		Parent = n.parent, Size = UDim2.fromOffset(w, 0), Position = n.pos, AnchorPoint = n.anchor or Vector2.new(0.5, 0), auto = true, Rotation = -2, ZIndex = 20, tape = if pocket then 60 else 90,
	})
	local body = Ui.frame({ Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 21 }, { Ui.list(if pocket then 2 else 6), Ui.pad(if pocket then 12 else 22) })
	Ui.text({ Parent = body, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, if pocket then 26 else 46), Text = s.title, FontFace = F.marker, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
	Ui.text({
		Parent = body, LayoutOrder = 2, Size = UDim2.new(1, if pocket then -70 else -80, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = if isTouch then s.touch elseif pad then s.pad or s.text else s.text,
		TextSize = if pocket then 15 else math.max(24, Ui.playFloor), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22,
	})
	local d = if pocket then 10 else 16
	local at, all = 0, 0 -- (a detour is not counted)
	for i = 1, #TUTORIAL do
		local other = TUTORIAL[i]
		if not other.aside then
			at, all = if i <= step then at + 1 else at, all + 1
		end
	end
	at = math.min(math.max(at, tutorial.most or 1), math.max(all, 1)) -- never back to a lower number
	tutorial.most = at
	local foot = Ui.frame({ Parent = body, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, if pocket then 20 else 30), Visible = all > 1, ZIndex = 22 }) -- (one note: nothing to count)
	for i = 1, all do
		Ui.frame({
			Parent = foot, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, (i - 1) * (d + 6), 0.5, 0), Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = if i < at then C.ink elseif i == at then C.cuff else C.note, ZIndex = 23,
		}, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
	end
	Ui.text({ Parent = foot, Position = UDim2.fromOffset(all * (d + 6) + 10, 0), Size = UDim2.fromOffset(if pocket then 120 else 158, if pocket then 20 else 30), AutoLocalize = false, Text = Ui.format("Step", "step %d of %d", at, all), TextSize = if pocket then 13 else math.max(18, Ui.playFloor), TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23 })
	-- input picture: mouse with the LMB in glove, keycaps, or the glove part to press
	if isTouch then
		if s.glove then
			local k = Ui.key({ Parent = face, Size = UDim2.fromOffset(62, 46), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), text = s.glove, textSize = 13, font = F.key, ZIndex = 24, silent = true })
			k.button.Active = false
		end
	elseif pad then
		if s.button then
			Ui.keycap(face, s.button, UDim2.new(1, -24, 1, -20), nil, Vector2.new(1, 1), 24)
		end
	elseif s.mouse then
		local mouse = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), Size = UDim2.fromOffset(52, 72), BackgroundColor3 = C.paper, ZIndex = 24 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
		Ui.frame({ Parent = mouse, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(20, 28), BackgroundColor3 = C.glove, ZIndex = 25 }, { Ui.corner(10), Ui.stroke(2) })
	elseif s.keys then
		for i, k in s.keys do
			Ui.keycap(face, k, UDim2.new(1, -20 - (#s.keys - i) * 42, 1, -20), 34, Vector2.new(1, 1), 24)
		end
	end
	Ui.key({ Name = "Skip", Parent = holder, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, 6), Size = if pocket then UDim2.fromOffset(64, 40) else UDim2.fromOffset(96, 40), text = "SKIP", textSize = if pocket then 14 else math.max(18, Ui.playFloor), font = F.key, ZIndex = 24, onClick = skipNote })
	n.holder = holder
	local sc = Ui.scaleOf(holder)
	sc.Scale = 0.8
	holder.Rotation = -10
	Ui.tw(sc, 0.3, { Scale = 1 }, Ui.BACK)
	Ui.tw(holder, 0.3, { Rotation = 0 }, Ui.BACK)
	if step > 1 then
		Ui.sfx("towel", 0.4, 1.5)
		Ui.sfx("ding", 0.4, 1.3)
	end
end

local SETTLED = 2 -- (day 1) customers before the shop, the cash form, the book, the card and the spare touch keys show up
function HUD.settled(): boolean
	return (profile.served or 0) >= SETTLED
end

local function openShop(id: string?)
	L.toasts.Parent = modal -- the answer to an order has to be readable over the book
	placeToasts()
	L.shop.show(id)
end

function HUD.showStone()
	if HUD.settled() and L.shop and not L.shop.open and not Lobby.watch then
		openShop(Config.TIME_STONE.id)
	end
end

local function applyDim()
	if L.pauseKey then
		L.pauseKey.set(if profile.testSlot then "stamp" else "glove")
		L.pauseKey.label.Text = if profile.testSlot then "TEST" else ""
		for _, bar in L.pauseBars do
			bar.Visible = not profile.testSlot
		end
	end
	local on = tutorial.active and TUTORIAL == FIRST and cur.info ~= nil and cur.info.order.tutorial == true
	if L.legend then -- there until it is crossed out; the "i" in its place brings it back
		local show = not on and not isTouch
		L.legend.Visible = show and not HUD.settings.cheatClosed
		L.help.Visible = show and HUD.settings.cheatClosed
	end
	if L.paused then
		L.paused.Visible = on
	end
	local settled = HUD.settled()
	for _, key in L.later or {} do
		key.Visible = settled
	end
	if isTouch and L.note and L.note.skip then
		L.note.skip.Position = if settled then UDim2.new(1, -(Phone.width + 12), 0, 56) else UDim2.new(1, -56, 0, 6)
	end
	if L.walletPad and not pocket then
		L.walletPad.PaddingRight = if settled then UDim.new(0, if pocket then 4 else 5) else L.walletPad.PaddingLeft
	end
	for _, key in T.later do
		key.Visible = settled
	end
	if not tutorial.active then
		Phone.teach(nil)
		if L.note and L.note.skip then
			L.note.skip.Visible = false
		end
		ring.Visible, ringWord.Visible = false, false
		hideArrow()
	end
end

-- Taking the better scissors a partner bought is taking the scissors.
local function slotOf(key: string): string
	return if string.sub(key, 1, 5) == "grab:" then "grab " .. (Config.TOOL_KEY[string.sub(key, 6)] or "") else key
end

local function goTo(step: number)
	tutorial.step, tutorial.from = step, nil
	tutorial.shownAt = os.clock()
	if not TUTORIAL[step] then
		tutorial.active = false
	end
	noteFor(step)
	applyDim()
end

function HUD.event(name: string)
	local grabbed = Config.TOOL_BY_ID[string.sub(name, 6)]
	if grabbed and L.needs and L.needs[grabbed.id] == false and not tutorial.active then
		HUD.toast(grabbed.name .. ": not needed on this order.")
	end
	if name == "spray" then -- (the hair is wet)
		sprayTold()
	end
	name = slotOf(name)
	if not tutorial.active then
		return
	end
	-- Doing a later step's work skips the notes before it, never work that is not done: taking or using another tool leaves the lesson where
	-- it is (tutorialProgress moves it on), and taking a tool skips nothing but what is only there to read. Walking about or holding their head proves nothing about the steps it jumps over.
	local at = tutorial.step
	if name ~= "walk" and name ~= "hold" then
		for i = tutorial.step, #TUTORIAL do
			if slotOf(TUTORIAL[i].key) == name and (i == tutorial.step or not TUTORIAL[i].aside and (name == "finish" or not TUTORIAL[tutorial.step].aside)) then -- (the spraying waits for them)
				at = i
				break
			end
		end
		local took = string.sub(name, 1, 5) == "grab "
		for i = tutorial.step, if name == "finish" then 0 else at - 1 do
			local s = TUTORIAL[i]
			if not (s.wet or s.secs or not took and string.sub(s.key, 1, 5) == "grab:"
				or name == "peel" and (s.key == "mask" or s.key == "dry") or name == "cut" and s.key == "boop") then -- (it only peels once it was on and dry)
				return
			elseif s.wet then -- scissors taken, or already cutting: the spraying still comes first
				if i > tutorial.step then
					goTo(i)
				end
				return
			end
		end
	end
	local step = TUTORIAL[at]
	local waits = step and (step.kind or step.till)
	if step and slotOf(step.key) == name and not (waits and at == tutorial.step) then
		if TUTORIAL == FIRST and (name == "boop" or name == "hold" or name == "walk") and callbacks.marker and cur.info then
			callbacks.marker(name, cur.chair, cur.info.visit) -- the server sees the other steps itself
		end
		goTo(if waits then at else at + 1) -- such a note waits for the work itself (tutorialProgress)
	end
end

local function startTutorial(steps: any?)
	TUTORIAL = steps or FIRST
	tutorial.active, tutorial.step, tutorial.shownAt, tutorial.pending, tutorial.from = true, 1, os.clock(), false, nil
	tutorial.base, tutorial.most = nil, nil
	noteFor(1)
	applyDim()
end

-- Tilly is done (or skipped): the lessons do not follow the player onto real customers
function HUD.endTutorial()
	tutorial.parched = nil
	if tutorial.active then
		tutorial.active, tutorial.step = false, #TUTORIAL + 1
		noteFor(tutorial.step)
		applyDim()
	end
end

-- A surprise's own lesson (client/Surprises) goes before whatever else is on. point() -> where (world), radius, word, step.
-- Nil: it is over, and the lesson it pushed aside comes back if that customer is still here.
HUD.reaching = false -- a surprise is on the customer here, to be reached for (client/Surprises, every frame)
function HUD.surprise(steps: any?, point: any?)
	local was = tutorial.surprise
	if was then
		tutorial.surprise = nil
		if TUTORIAL == was.steps then
			if was.active and cur.info and cur.info.visit == was.visit then
				TUTORIAL, tutorial.active = was.list, true
				tutorial.base, tutorial.most = was.base, was.most
				goTo(was.step)
			else
				HUD.endTutorial()
			end
		end
	end
	if steps then
		tutorial.surprise = {
			steps = steps, point = point, visit = cur.info and cur.info.visit,
			list = TUTORIAL, active = tutorial.active, step = tutorial.step, base = tutorial.base, most = tutorial.most,
		}
		startTutorial(steps)
	end
end

-- The two spraying steps, until the hair is wet or there is nothing left to cut. Day 1's come once a quarter is cut. True = the note changed.
local function sprayProgress(ctx, s): boolean
	local cut = Orders.score(ctx.view.state, ctx.order, 0).steps[1].score
	tutorial.base = math.min(tutorial.base or cut, cut)
	local quarter = s.till == "quarter" and cut - tutorial.base >= 0.25 * math.max(100 - tutorial.base, 1)
	local wet, held = (ctx.view.hairWetUntil or 0) > os.clock(), tutorial.held
	local to = tutorial.step
	if wet then
		sprayTold()
	end
	if (s.aside or s.wet) and cut >= Orders.DONE or wet and (quarter or s.wet or s.key == "grab:spray" and held ~= "spray") then
		repeat
			to += 1
		until not (TUTORIAL[to] and (TUTORIAL[to].aside or TUTORIAL[to].wet))
	elseif quarter or s.key == "grab:spray" and held == "spray" or s.key == "spray" and wet then
		to += 1
	elseif s.key == "spray" and held ~= "spray" and os.clock() - tutorial.shownAt > 1 then -- put down again
		to -= 1
	end
	if to == tutorial.step then
		return false
	end
	goTo(to)
	return true
end

-- Not told about the bottle on day 1 (they skipped it): no waiting for a quarter of the cut any more, it comes before the first snip.
local function pastDayOne(): boolean
	return (day and day.n or profile.day or 1) > 1
end
local function sprayFirst(): boolean
	return not profile.spraySeen and pastDayOne()
end
-- Over to the haircut from another job: the bottle before the scissors, but for day 1 before it was introduced.
local function sprayNext(): boolean
	return profile.spraySeen == true or pastDayOne()
end

-- The mask is off and the hair still waits: say so and point at the scissors, before whatever the lesson had left. True = the note changed.
local function trimNext(ctx): boolean
	local state = ctx.view and ctx.view.state
	if not (state and ctx.order) or Lobby.watch or tutorial.active and TUTORIAL == FIRST then
		return false
	end
	if state.mask > 0 and not state.peeled then
		tutorial.masked = ctx.view
	end
	if tutorial.masked ~= ctx.view or not state.peeled then
		return false
	end
	local cut = nil
	for _, st in Orders.score(state, ctx.order, 0).steps do
		if st.kind == "haircut" then
			cut = st
		elseif (st.kind == "mask" or st.kind == "pores") and st.score < Orders.DONE then
			return false -- it tore or left some behind: another coat first
		end
	end
	tutorial.masked = nil
	if not cut or cut.score >= Orders.DONE or ctx.held and State.CUT[ctx.held.id] then
		return false
	end
	local trim = false
	for _, job in ctx.order.services do
		trim = trim or job.kind == "haircut" and job.style == "trim"
	end
	local wants = if trim then "They still want a trim! " else "They still want a haircut! "
	local step = realJob("Nice peel!", wants)
	local lead = { step }
	if sprayNext() and (ctx.view.hairWetUntil or 0) <= os.clock() then
		local spray = table.clone(SPRAY)
		spray.title, spray.text, spray.touch, spray.pad = "Nice peel!", wants .. "Click the Spray Bottle!", wants .. "Tap TOOLS, then the Spray Bottle!", wants .. "Press LB for the Spray Bottle!"
		lead = { spray, WET, realJob("Now cut!", "") }
	end
	if not tutorial.active then
		startTutorial(lead)
		return true
	end
	local from = tutorial.step
	for i = from, #TUTORIAL do
		if TUTORIAL[i].key == "peel" then
			from = i + 1
			break
		end
	end
	local list = table.move(TUTORIAL, 1, from - 1, 1, {})
	table.move(lead, 1, #lead, from, list)
	for i = from, #TUTORIAL do
		local s = TUTORIAL[i]
		if not s.real and not s.wet and not (i == from and slotOf(s.key) == slotOf(step.key)) then -- (it asks for the scissors already)
			table.insert(list, s)
		end
	end
	TUTORIAL = list
	goTo(from)
	return true
end

-- They got thirsty while a lesson points at something else: water first, as on the ticket (Orders.nextStep), then the lesson goes on where
-- it was. It breaks in between two jobs or into a haircut, not into a half-painted face. True = the note changed.
local THIRST = { pickStep("cup", "Water Cup", "They are thirsty!", "thirst"), GUIDES.thirst[2] }
local CUTTING = { cut = true, level = true, glow = true, bars = true, rest = true, spray = true }
local function waterFirst(ctx): boolean
	local was = tutorial.parched
	if was then
		if TUTORIAL == THIRST and tutorial.active then
			return false
		end
		tutorial.parched = nil
		if TUTORIAL ~= THIRST then -- (a new customer's lesson)
			return false
		end
		TUTORIAL, tutorial.active, tutorial.base, tutorial.most = was.list, true, was.base, was.most
		goTo(was.step)
		return true
	end
	local s = tutorial.active and TUTORIAL ~= FIRST and TUTORIAL[tutorial.step]
	if not (s and ctx.view and ctx.view.state and ctx.order and ctx.order.thirsty) or ctx.view.state.watered
		or not (CUTTING[s.key] or string.sub(s.key, 1, 5) == "grab:") or (s.kind or s.done) == "thirst"
		or not Config.owns(Config.TOOL_BY_ID.cup, unlocked) then
		return false
	end
	tutorial.parched = { list = TUTORIAL, step = tutorial.step, base = tutorial.base, most = tutorial.most }
	startTutorial(THIRST)
	return true
end

-- The lesson follows the ticket. Config.LESSON lets somebody finish early without prompting them to.
local function tutorialProgress(ctx)
	if tutorial.surprise then -- (client/Surprises counts its steps; the others wait)
		local step = select(4, tutorial.surprise.point())
		if tutorial.active and TUTORIAL == tutorial.surprise.steps and TUTORIAL[step] and step ~= tutorial.step then
			goTo(step)
		end
		return
	end
	local later = tutorial.later
	local on = tutorial.active and TUTORIAL[tutorial.step]
	if later and not tutorial.parched and (not on or on == bell or on.secs or on.real or CUTTING[on.key]) and ctx.view and ctx.order and (ctx.view == later.view or later.steps.quarter) then
		local cut, now = Orders.score(ctx.view.state, ctx.order, 0).steps[1].score, os.clock()
		if not later.from then
			later.from, later.best, later.at = cut, cut, now
		elseif cut > later.best then
			later.best, later.at = cut, now
		end
		if later.steps.quarter then
			if cut > later.from and cut - later.from >= 0.25 * (100 - later.from) then
				tutorial.later = nil
				if (ctx.view.hairWetUntil or 0) > now then
					sprayTold()
				elseif tutorial.active then -- a detour from the lesson that is on
					local list, at = table.clone(TUTORIAL), tutorial.step
					for i = 1, 3 do
						table.insert(list, at + i - 1, later.steps[i])
					end
					TUTORIAL = list
					goTo(at)
				else
					startTutorial(later.steps)
				end
			end
		-- a cut that never reaches 75 still gets it: once it has clearly gone somewhere and then stopped for a while
		elseif later.best > later.from and (cut >= 75 or later.best - later.from >= 20 and now - later.at > 12) then
			tutorial.later = nil
			startTutorial(later.steps)
		end
	end
	if waterFirst(ctx) or not tutorial.parched and trimNext(ctx) then
		return
	end
	if not tutorial.active and ctx.order and ctx.order.thirsty and ctx.view and not ctx.view.state.watered and relearn("thirst") then
		startTutorial(THIRST)
	end
	local style = ctx.held and MAKEUP_OF[ctx.held.id]
	if not tutorial.active and style and not Lobby.watch and not profile[style .. "Seen"] and wantedColor(ctx, style) then
		startTutorial({ makeupSteps(ctx.held.id) }) -- the first time with each of the three
	end
	local s = tutorial.active and TUTORIAL[tutorial.step]
	if s and s.secs and os.clock() - tutorial.shownAt > s.secs then -- only something to read
		goTo(tutorial.step + 1)
		return
	end
	local kind = s and (s.kind or s.done)
	if kind and ctx.view and ctx.order then
		local best = -1 -- (no such job on this ticket: the note stays until the bell)
		for _, st in Orders.score(ctx.view.state, ctx.order, 0).steps do
			if st.kind == kind then
				best = math.max(best, st.score)
			end
		end
		local color = s.style and wantedColor(ctx, s.style)
		if color then -- the note stays until the last stripe
			best = if next(Orders.makeupLeft(ctx.view.state, s.style, color)) then 0 else 100
		end
		if best >= Orders.DONE or kind == "thirst" and ctx.view.state.watered then -- (they drank before they asked: no such job)
			if s.key == "makeup" and not profile[s.style .. "Seen"] then
				told(s.style .. "Seen")
			end
			goTo(tutorial.step + 1)
			return
		elseif s.key == "peel" and State.mayRecoat(ctx.view.state) then -- it tore: a new coat
			goTo(tutorial.step - 2)
		end
	end
	if s and s.key == "level" and L.due and ctx.guard == L.due then
		goTo(tutorial.step + 1)
		return
	end
	if s and (s.aside or s.wet or s.till == "quarter") and ctx.view and ctx.order and sprayProgress(ctx, s) then
		return
	end
	if s and ctx.held and slotOf("grab:" .. ctx.held.id) == slotOf(s.key) then -- in their hand already
		goTo(tutorial.step + 1)
		return
	end
	-- not ready after all (painted again, a towel heated again): back to the note that says to wait
	local before = tutorial.active and TUTORIAL[tutorial.step - 1]
	if s and before and ctx.view and TUTORIAL[tutorial.step] == s and (s.key == "peel" and before.till == "dry" and ctx.view.state.mask > 0 and not ctx.view.state.peeled and ctx.view:maskSetFraction() < 1
		or s.key == "towel" and (tutorial.heat or 0) > 0.7) then
		goTo(tutorial.step - 1)
		return
	end
	if s and s.key == "tug" and ctx.view and not ctx.view.state.strip then -- somebody else pulled it off
		goTo(tutorial.step + 1)
		return
	end
	if s and s.till and ctx.view and ctx.order then
		local done = false
		if s.till == "dry" then
			done = ctx.view:maskSetFraction() >= 1
		elseif s.till == "stiff" then
			local strip = ctx.view.strip
			done = not ctx.view.state.strip or strip ~= nil and strip:setness() >= 1
		elseif s.till == "cool" then
			done = tutorial.heat ~= nil and tutorial.heat <= 0.7
		elseif s.till == "coat" then -- (on loan, no job to measure it by) the whole face: a dab that dried is not a mask
			local state = ctx.view.state
			done = select(2, Orders.toolsFor(state, { kind = "mask" })) == 2
		elseif s.till == "level" then -- the first bar is full
			for _, p in L.slip and L.slip.progress or {} do
				done = done or p.done
			end
		elseif s.till == "pores" then -- (toolsFor may name the tweezers or the vacuum instead of the mud)
			local n, under = State.plugsLeft(ctx.view.state)
			done = n == 0 or under > 0.9 * n
		elseif s.till ~= "quarter" then
			for _, job in Orders.jobs(ctx.order) do
				done = done or job.kind == s.till and select(2, Orders.toolsFor(ctx.view.state, job)) == 2 -- enough on: hands next
			end
		end
		if done then
			goTo(tutorial.step + 1)
		end
	end
	if not (tutorial.active and TUTORIAL == FIRST and ctx.view and ctx.order and ctx.order.tutorial) or tutorial.step >= #FIRST then
		return
	end
	local cut = Orders.score(ctx.view.state, ctx.order, 0).steps[1].score
	if L.allDone or s.key == "check" and cut >= Config.LESSON.cut then -- as much as the bell takes: nobody has to hunt for the last red patch
		goTo(#FIRST)
	elseif s.key == "hold" and ctx.headHeld then -- they took hold of it before the note asked
		HUD.event("hold")
	elseif s.key == "hold" or s.key == "walk" then -- they would rather keep cutting: move on
		tutorial.from = tutorial.from or cut
		if cut >= tutorial.from + 15 then
			goTo(tutorial.step + 1)
		end
	end
end

-- The lesson about levels waits for them to pick one: nobody does it for them (even while grabbing the scissors for it).
function HUD.picking(): boolean
	local curStep, nextStep = tutorial.active and TUTORIAL[tutorial.step], tutorial.active and TUTORIAL[tutorial.step + 1]
	return curStep and (curStep.key == "level" or (string.sub(curStep.key, 1, 5) == "grab:" and nextStep and nextStep.key == "level")) or false
end

-- Steps done with an empty hand, and steps that need none of the tools.
local EMPTY = { peel = true, tug = true, massage = true, pop = true }
local NO_TOOL = { boop = true, hold = true, walk = true, finish = true, dry = true, over = true, surprise = true }
-- The tool a lesson asks to grab: this step's own, or the one its work is done with if that was put down (or swapped for one that is no use here).
-- Is what they hold as good for this step's own job (tweezers where the lesson says cream)? The ticket's next tool may be for another one.
local function doesStep(held: string, s): boolean
	local state, order = cur.view and cur.view.state, cur.info and cur.info.order
	for _, job in if state and order and held == L.nextTool then Orders.jobs(order) else {} do
		if job.kind == (s.kind or s.till) and (not s.style or job.style == s.style) and (Orders.alsoDoes(held, job.kind) or table.find((Orders.toolsFor(state, job)), held)) then
			return true
		end
	end
	return false
end
local function lessonTool(): string?
	local s = tutorial.active and TUTORIAL[tutorial.step]
	if not s then
		return nil
	end
	local grab = s.key
	if string.sub(grab, 1, 5) ~= "grab:" then
		local held = tutorial.held
		if NO_TOOL[grab] or EMPTY[grab] or grab == "brush" and not held and cur.view and cur.view.state.food then -- (a leaf is pulled out by hand)
			return nil
		end
		local at = tutorial.step
		repeat
			at -= 1
			grab = if TUTORIAL[at] then TUTORIAL[at].key else nil
		until not grab or string.sub(grab, 1, 5) == "grab:"
		if not grab or held and (slotOf("grab:" .. held) == slotOf(grab) or doesStep(held, s)) then
			return nil
		end
	end
	return Config.rung(string.sub(grab, 6), Orders.kit)
end

-- The tool to take next: client/Station looks over to its bench.
function HUD.nextTool(): string?
	return lessonTool() or (if tutorial.quiet then nil else cur.info and L.nextTool)
end

-- A lesson has a note up: whatever else would ask for a click waits (Reactions' sneeze).
function HUD.teaching(): boolean
	return tutorial.quiet == true and tutorial.active
end

-- A lesson of any kind is on for the customer here: nothing is offered for Robux meanwhile (client/CashPrompt).
function HUD.lesson(): boolean
	return cur.info ~= nil and (tutorial.active or cur.info.order.tutorial == true)
end

-- What the tool panel shows (HudTools): true = the tools of every job on the ticket, and the one a lesson asks to grab; false = what is
-- no use on it; nil = would do as well.
local function ticketTools(ctx): { [string]: boolean }
	local need = {}
	if ctx.order and ctx.view and ctx.view.state then
		pcall(function() -- (as the ticket's own scoring: the head may still be on its way)
			for _, s in Orders.jobs(ctx.order) do
				for _, id in (Orders.toolsFor(ctx.view.state, s)) do
					need[id] = true
				end
				if s.kind == "haircut" and profile.spraySeen then
					need.spray = true -- keep the spray bottle on the bar for haircuts once its tutorial is done
				end
			end
			for _, t in Config.TOOLS do
				if not need[t.id] and not Orders.uses(ctx.view.state, ctx.order, t.id) then
					need[t.id] = false
				end
			end
		end)
	end
	local lesson = lessonTool()
	if lesson then
		need[lesson] = true
	end
	if unlocked.lent then
		need[unlocked.lent] = true
	end
	return need
end

-- Viewport-pixel centre of a HUD object.
-- GUI space -> viewport pixels: the HUD's own AbsolutePosition is (0, -inset), so subtract it (adding put rings 2x inset too high)
local function screenCentre(obj: GuiObject): Vector2
	return obj.AbsolutePosition - overlay.AbsolutePosition + obj.AbsoluteSize / 2
end

-- How a step's job is done, and where on the customer: the ring goes round exactly that. No word: one press does it.
local JOBS = {
	boop = { "nose", 0.3 }, cut = { "hair", 1, "DRAG" }, sweep = { "clothes", 1.7 }, spray = { "hair", 1 }, massage = { "hair", 1, "RUB" },
	wash = { "face", 0.9, "RUB" }, rinse = { "face", 0.9, "POUR" }, mask = { "face", 0.9, "PAINT" }, towel = { "face", 0.9, "HOLD" }, peel = { "face", 0.9, "PEEL" },
	cream = { "face", 0.9, "RUB" }, vac = { "nose", 0.45, "RUB" }, strip = { "nose", 0.45 }, tug = { "nose", 0.45, "PULL" }, brush = { "mouth", 0.35, "RUB" }, water = { "mouth", 0.35, "HOLD" },
	makeup = { "makeup", 0.4, "RUB" }, brow = { "brow", 0.45, "PULL" }, pop = { "pimple", 0.2, "HOLD" },
}
JOBS.level, JOBS.glow, JOBS.rest, JOBS.check = JOBS.cut, JOBS.cut, JOBS.cut, JOBS.cut -- (the lesson about levels)
-- The only steps without a ring, and why.
local NO_POINTER = { dry = "it sets by itself", cool = "waved about in the air", over = "only to read" }
local CARDS = { level = true, glow = true, rest = true }

-- On screen now: neither it nor anything it stands in is hidden.
local function seen(o: any): boolean
	while o and o:IsA("GuiObject") do
		if not o.Visible then
			return false
		end
		o = o.Parent
	end
	return o ~= nil and o.Enabled ~= false
end

-- Where the marker ring goes for this step, in viewport pixels: centre, radius and the word under it. Nil only for NO_POINTER, for a tool
-- that cannot be taken and while nobody is in the chair.
local function tutorialTarget(ctx): (Vector2?, number?, string?)
	local s = TUTORIAL[tutorial.step]
	if not s or NO_POINTER[s.key] then
		return nil
	end
	local pad = Input.preferred() == Enum.PreferredInput.Gamepad -- RT works on the scene only: the HUD's keys have buttons of their own
	local press = if isTouch then "TAP" elseif pad then Input.label(K.ButtonR2) else "CLICK"
	local cam = workspace.CurrentCamera
	-- keep: a spot past the edge of the screen is pointed at on the edge
	local function world(p: Vector3, r: number, word: string, keep: boolean?): (Vector2?, number?, string?)
		local v, on = cam:WorldToViewportPoint(p)
		if v.Z <= 0 or v.Z > 12 or not (on or keep) then -- another bay, seen through its wall, is not the thing to touch
			return nil
		end
		local px = r / (2 * math.max(v.Z, 0.1) * math.tan(math.rad((cam.FieldOfView or 70) / 2))) * cam.ViewportSize.Y
		local edge = 40 * uiScale
		return Vector2.new(math.clamp(v.X, edge, cam.ViewportSize.X - edge), math.clamp(v.Y, edge, cam.ViewportSize.Y - edge)), math.clamp(px, 24 * uiScale, cam.ViewportSize.Y * 0.4), word
	end
	local function button(o: GuiObject, code: Enum.KeyCode?, word: string?): (Vector2?, number?, string?)
		return screenCentre(o), math.max(o.AbsoluteSize.X, o.AbsoluteSize.Y) * 0.75, word or if pad and code then string.upper(Input.label(code)) else press
	end
	local back = if isTouch then TouchKeys.button else L.station.button -- to the counter and back
	local front = CameraRig.view() == "front"
	local lesson = lessonTool()
	if lesson then
		local tool = Config.TOOL_BY_ID[lesson]
		if not Config.owns(tool, unlocked) then
			return nil -- never a circle round a tool that cannot be taken
		elseif not front and tool.view ~= CameraRig.view() then -- it lies on another bench: the key that turns there
			local left = table.find(Config.VIEWS, tool.view) > table.find(Config.VIEWS, CameraRig.view())
			return button(L.benches[if left then 1 else 2].button, nil, if pad then "D-PAD" else nil)
		elseif not front then
			return world(Config.toolCFrame(ctx.chair or 1, lesson).Position, 0.5, press, true)
		end
		local tile = L.panel and L.panel.tiles[lesson]
		if tile and seen(tile.button) then
			return button(tile.button, K.ButtonL1)
		end
		local own = isTouch and L.slip and L.slip.tile(lesson)
		return button(if own and seen(own) then own else back, K.ButtonL1)
	end
	if s.key == "finish" and L.bell and L.bell.Visible then
		return button(L.bell, K.ButtonSelect)
	end
	if (EMPTY[s.key] or s.empty) and ctx.held then
		for _, o in { L.panel and L.panel.tiles.hands and L.panel.tiles.hands.button or false, isTouch and T.dropKey.button, L.release and L.release.button or false } do
			if o and seen(o) then
				return button(o, nil, "DROP")
			end
		end
		return Input.aim, 60 * uiScale, (if pad then string.upper(Input.label(K.ButtonB)) else "G") .. ": DROP" -- (no such key on screen: at the glove)
	end
	if not front then -- the work is on the customer
		return button(back, K.ButtonL1)
	end
	local view = ctx.view
	local head = view and view:headPosition()
	local function round(): (Vector2?, number?, string?) -- walk about
		local stick = isTouch and L.root:FindFirstChild("ViewPad")
		stick = stick and stick:FindFirstChild("Stick")
		if stick and seen(stick) then
			return screenCentre(stick), stick.AbsoluteSize.X * 0.6, "HOLD"
		elseif not head then
			return nil
		end
		return world(head, 1.3, if pad then "RIGHT STICK" else "A OR D", true)
	end
	if s.key == "surprise" then
		local at, r, word, _, behind = tutorial.surprise.point()
		if behind then
			return round()
		elseif not at then
			return nil
		end
		return world(at, r, word or press, true)
	elseif s.key == "walk" then
		return round()
	elseif s.key == "hold" then
		local key = if isTouch then TouchKeys.hold else L.steady and L.steady.button
		if key and seen(key) then -- (an if-expression would pass on the first value only)
			return button(key)
		elseif not head then
			return nil
		end
		return world(head, 1.3, if pad then string.upper(Input.label(K.ButtonR1)) else "PRESS H", true)
	end
	local cards = if isTouch then T.cards else L.cards
	local n = if s.key == "bars" then ctx.guard elseif CARDS[s.key] and L.due ~= ctx.guard then L.due else nil
	local card = n and cards and cards[n]
	local want = s.key == "makeup" and wantedColor(ctx, s.style)
	local pan = want and want ~= ctx.color and (if isTouch then T.compact else L.compact) -- the wrong colour is picked: first the right one
	local key = if pan then pan.buttons[want].frame else card and card.holder
	if key and seen(key) then
		if isTouch then -- a small phone's row scrolls: bring the card into it
			local off = key.AbsolutePosition.X + key.AbsoluteSize.X / 2 - T.tray.AbsolutePosition.X - T.tray.AbsoluteSize.X / 2
			if math.abs(off) > (T.tray.AbsoluteSize.X - key.AbsoluteSize.X) / 2 then
				T.tray.CanvasPosition = Vector2.new(math.max(0, T.tray.CanvasPosition.X + off), 0)
			end
		end
		if s.key == "bars" then
			return screenCentre(card.bar), card.bar.AbsoluteSize.X * 0.65, "LOOK"
		end
		return button(key, K.ButtonX)
	end
	local job = JOBS[s.key] or JOBS.cut
	if not head then
		return nil
	end
	local where = job[1]
	if where ~= "hair" and where ~= "clothes" and CameraRig.orbit and math.abs(CameraRig.orbit()) > 1.6 then
		return round() -- behind them: the face is on the other side
	end
	local at = if where == "hair" then head + Vector3.new(0, 1, 0)
		elseif where == "clothes" then head + view.cf.LookVector * 0.6 - Vector3.new(0, 2.3, 0) -- chest, lap and knees
		elseif where == "mouth" then view:mouthPosition()
		elseif where == "makeup" then view:makeupPosition(s.style, want or ctx.color or 1) or view:mouthPosition()
		else where == "pimple" and view:pimplePosition() or head + view.cf.LookVector + Vector3.new(0, if where == "brow" then 0.4 elseif where == "nose" then -0.15 else -0.2, 0)
	local leaf = s.key == "brush" and not ctx.held and view:foodPosition() -- the spinach in their teeth
	local spot, radius, word = world(leaf or at, job[2], if leaf then "PULL" else s.word or job[3] or press, true)
	if pad and word == "DRAG" then
		word = "MOVE" -- (a stick drags nothing)
	end
	if spot and s.key == "pop" and isTouch and Input.popping then
		spot = Input.under(spot) -- the ring is for the finger, the hand works beside it
	end
	return spot, radius, word
end

-- from: the note. None on screen, or right beside the ring: a short arrow from above, or from the side where there is no room above.
local function placeArrow(from: Vector2?, to: Vector2, reach: number)
	local short = reach + 60 * uiScale
	if not from or (to - from).Magnitude < short then
		from = if from and from.Y < to.Y and to.X > short then to - Vector2.new(short, 0) -- (the note is right above: not across its words)
			elseif to.Y > short then to - Vector2.new(0, short) elseif to.X > short then to - Vector2.new(short, 0) else to + Vector2.new(short, 0)
	end
	local dir = (to - from).Unit
	local tip = to - dir * (reach + 16 * uiScale) -- the point stops at the ring
	local len = (tip - from).Magnitude
	local ang = math.deg(math.atan2(dir.Y, dir.X))
	local mid = (from + tip) / 2
	arrowBars[1].Position = UDim2.fromOffset(mid.X, mid.Y)
	arrowBars[1].Size = UDim2.fromOffset(len, 8 * uiScale)
	arrowBars[1].Rotation = ang
	for i, sgn in { 1, -1 } do
		local a = math.rad(ang + sgn * 150)
		local p = tip + Vector2.new(math.cos(a), math.sin(a)) * 14 * uiScale
		local b = arrowBars[i + 1]
		b.Position = UDim2.fromOffset(p.X, p.Y)
		b.Size = UDim2.fromOffset(30 * uiScale, 8 * uiScale)
		b.Rotation = ang + sgn * 150
	end
	for _, b in arrowBars do
		b.Visible = true
	end
end

local function updateRing(ctx, hidden)
	if not tutorial.active then
		return
	end
	if hidden then
		ring.Visible, ringWord.Visible = false, false
		hideArrow()
		return
	end
	local target, radius, word = tutorialTarget(ctx)
	local valid = target ~= nil and radius ~= nil and word ~= nil
	ring.Visible, ringWord.Visible = valid, valid
	if not valid then
		hideArrow()
		tutorial.target = nil
		return
	end
	ring.Position = UDim2.fromOffset(target.X, target.Y)
	ring.Size = UDim2.fromOffset(radius * 2, radius * 2)
	ringWord.Text = word .. "!"
	local screenSize, wordX, wordY = workspace.CurrentCamera.ViewportSize, target.X, target.Y + radius + 8
	if wordY > screenSize.Y - 40 then
		wordY = screenSize.Y - 40 -- a big ring runs off the screen
		if radius < 120 * uiScale then -- no room under a small one: beside it, not over what it is round
			local side = radius + 8 + ringWord.AbsoluteSize.X / 2
			wordX, wordY = target.X + (if target.X + 2 * side < screenSize.X then side else -side), math.min(target.Y - 15, wordY)
		end
	end
	ringWord.Position = UDim2.fromOffset(wordX, wordY)
	ringStroke.Thickness = if pocket then 4 else 9 * uiScale
	local targetKey = tutorial.step .. word -- (the word changes when the thing to press does)
	if tutorial.target ~= targetKey then
		tutorial.target = targetKey
		if breathe then
			breathe:Cancel()
		end
		ringScale.Scale = 1.3
		ringStroke.Transparency = 1
		Ui.tw(ringScale, 0.25, { Scale = 1 })
		Ui.tw(ringStroke, 0.25, { Transparency = 0 })
		task.delay(0.25, function()
			local tw = TweenService:Create(ringScale, TweenInfo.new(1.2, Ui.SINE, Enum.EasingDirection.InOut, -1, true), { Scale = 1.04 })
			tw:Play()
			breathe = tw
		end)
	end
	local n, from = L.note and L.note.holder, nil
	if n and n.Visible then
		local top = n.AbsolutePosition - overlay.AbsolutePosition + Vector2.new(n.AbsoluteSize.X / 2, 0)
		from = if target.Y < top.Y then top else top + Vector2.new(0, n.AbsoluteSize.Y) -- leave from the side facing the target
	elseif L.statusRoot and L.statusRoot.Visible then -- a phone's words, at the right edge
		from = L.statusRoot.AbsolutePosition - overlay.AbsolutePosition + Vector2.new(0, L.statusRoot.AbsoluteSize.Y / 2)
	end
	placeArrow(from, target, radius)
end

local function hasHaircut(order): boolean
	if not order or not order.services then
		return false
	end
	for _, s in order.services do
		if s.kind == "haircut" then
			return true
		end
	end
	return false
end

local function updateSprayRing(ctx, away: boolean)
	local dry = (ctx.view and (ctx.view.hairWetUntil or 0) or 0) <= os.clock()
	local step = tutorial.active and TUTORIAL[tutorial.step]
	local show = not away
		and (not step or step == bell) -- (that one is hidden until all is done; a lesson has its own ring)
		and profile.spraySeen == true
		and ctx.held ~= nil
		and State.CUT[ctx.held.id] ~= nil
		and hasHaircut(ctx.order)
		and not L.allDone
		and not L.haircutDone
		and dry
	if not show then
		sprayRing.Visible = false
		return
	end
	local tile = L.panel and L.panel.shown() and L.panel.tiles and L.panel.tiles.spray
	local slipTile = if isTouch and L.slip and L.slip.tile then L.slip.tile("spray") else nil
	local at = if tile and tile.button and tile.button.Visible then tile.button
		elseif slipTile and slipTile.Visible then slipTile
		else nil
	if not at or at.AbsoluteSize.X <= 0 or at.AbsoluteSize.Y <= 0 then
		sprayRing.Visible = false
		return
	end
	local centre = screenCentre(at)
	local d = math.max(at.AbsoluteSize.X, at.AbsoluteSize.Y) * 1.15
	sprayRing.Position = UDim2.fromOffset(centre.X, centre.Y)
	sprayRing.Size = UDim2.fromOffset(d, d)
	sprayStroke.Thickness = if pocket then 3 else 5 * uiScale
	sprayRing.Visible = true
end

----------------------------------------------------------------------------------------------------
-- Building blocks of the play screen

-- Level card: the number, big. set(selected, need): the one on the scissors stands up and says IN USE; the one the hair needs, if that
-- is another, pulses in a yellow ring and says TAKE. One that is both has a teal ring; the rest are dimmed.
-- progress(p): the bar under it, from Orders.guardProgress. From the left what is right, white what is left to do; once anything is
-- cut too short, all that is not right shows red; a tick = done, ! = too much is too short, a dash = this customer does not need the level.
local function guardCard(parent: Instance, i: number, w: number, h: number, pos: UDim2)
	local big = h > 70
	local barH = if big then 11 else 7
	local holder = Ui.new("TextButton", {
		Name = "Guard" .. i, Parent = parent, Size = UDim2.fromOffset(w, h + barH + 15), Position = pos, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5,
	})
	local face = Ui.frame({ Parent = holder, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(w, h), ZIndex = 6 })
	Ui.guard(face, i, w, h, nil, 7)
	local scale = Ui.scaleOf(face)
	local gap = if big then 7 else 5
	local halo = Ui.frame({ Name = "Need", Parent = face, Position = UDim2.fromOffset(-gap, -gap), Size = UDim2.new(1, 2 * gap, 1, 2 * gap), BackgroundColor3 = C.ink, Visible = false, ZIndex = 6 }, { Ui.corner(math.floor(w * 0.18) + gap) })
	local edge = Ui.stroke(gap)
	edge.Parent = halo
	local ring = TweenService:Create(edge, TweenInfo.new(0.4, Ui.SINE, Enum.EasingDirection.InOut, -1, true), { Thickness = gap * 1.8 })
	local shade = Ui.frame({ Name = "Shade", Parent = face, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 10 }, { Ui.corner(math.floor(w * 0.18)) })
	local tag = Ui.text({
		Name = "Tag", Parent = face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, if big then 24 else 17), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0, FontFace = F.key, TextSize = if big then 16 else 11, Text = "", Visible = false, ZIndex = 12,
	}, { Ui.corner(6), Ui.pad(if big then 8 else 4, 0) })
	Ui.stroke(if big then 3 else 2).Parent = tag
	local bar = Ui.bar(holder, UDim2.fromOffset(w, barH), UDim2.fromOffset(0, h + 13), 11)
	local short = Ui.frame({ Name = "Short", Parent = bar.frame, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.ZONE.red, Visible = false, ZIndex = 11 }, { Ui.corner(UDim.new(0.5, 0)) }) -- (under the fill)
	local dash = Ui.frame({ Name = "NoNeed", Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(w / 2, h + 13 + barH / 2), Size = UDim2.fromOffset(w * 0.3, barH * 0.4), BackgroundColor3 = C.dim, ZIndex = 11 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
	local markPx = barH * 2
	local mark = Ui.circle(holder, markPx, C.teal, UDim2.fromOffset(markPx * 0.35, h + 13 + barH / 2), 2, 13)
	mark.Name = "Mark"
	local tick = Ui.glyph(mark, "tick", markPx * 0.7, C.white, nil, 14)
	local bang = Ui.text({ AutoLocalize = false, Parent = mark, Size = UDim2.fromScale(1, 1), Text = "!", FontFace = F.key, TextSize = markPx, TextColor3 = C.white, ZIndex = 14 })
	bar.frame.Visible, dash.Visible, mark.Visible = false, false, false
	local card = { holder = holder, bar = bar.frame, selected = false, state = nil }
	local drawn = ""
	function card.progress(p) -- nil: nobody in the chair; false: no haircut on the ticket
		local need = p and p.cells > 0
		local good, lost = if need then p.good / p.cells else 0, if need then p.short / p.cells else 0
		local sig = if need then string.format("%.2f %.2f %s %s", good, lost, tostring(p.done), tostring(p.spoilt)) else tostring(p ~= nil)
		if sig == drawn then
			return
		end
		drawn = sig
		bar.frame.Visible, dash.Visible, mark.Visible = need == true, p ~= nil and not need, need and (p.done or p.spoilt) or false
		if need then
			bar.set(good, true, p.done)
			short.Visible = lost >= 0.005
			mark.BackgroundColor3 = if p.spoilt then Ui.ZONE.red else C.teal
			tick.Visible, bang.Visible = not p.spoilt, p.spoilt
		end
	end
	local over = false
	local function lift()
		Ui.tw(face, 0.12, { Position = UDim2.fromOffset(0, if card.selected then -h * 0.16 elseif over then 4 else 10) }, Ui.BACK)
		Ui.tw(scale, 0.12, { Scale = if card.selected then 1.12 else 1 })
	end
	for signal, on in { MouseEnter = true, MouseLeave = false } do
		holder[signal]:Connect(function()
			over = on
			lift()
		end)
	end
	function card.set(selected: boolean, need: boolean)
		local state = if selected then (if need then "right" else "use") elseif need then "take" else "off"
		if state ~= card.state then
			card.state = state
			shade.Visible, tag.Visible = state == "off", state ~= "off"
			tag.Text = if selected then "IN USE" else "TAKE"
			tag.BackgroundColor3, tag.TextColor3 = if selected then C.ink else C.star, if selected then C.paper else C.ink
			halo.Visible = need
			edge.Color = if selected then C.teal else C.star
			ring:Cancel()
			edge.Thickness = gap
			if state == "take" then
				ring:Play()
			end
		end
		if selected ~= card.selected then
			card.selected = selected
			lift()
		end
	end
	return card
end

-- Makeup compact: an ink pan of swatches; the selected one gets a paper ring and lifts.
local function compact(parent: Instance, size: number, pos: UDim2, anchor: Vector2, touch: boolean)
	local n = #Orders.MAKEUP
	local gap = math.floor(size * 0.22)
	local w = n * size + (n + 1) * gap
	local pan = Ui.frame({ Name = "Compact", Parent = parent, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(w, size + 28), BackgroundColor3 = C.ink, ZIndex = 5, Visible = false }, { Ui.corner(UDim.new(0.5, 0)) })
	local sw = {}
	for i, m in Orders.MAKEUP do
		local s = Ui.new("TextButton", {
			Name = "Swatch" .. i, Parent = pan, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, gap + (i - 1) * (size + gap) + size / 2, 0.5, 0),
			Size = UDim2.fromOffset(size, size), BackgroundColor3 = m.color, BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 6,
		}, { Ui.corner(UDim.new(0.5, 0)) })
		local st = Ui.stroke(2)
		st.Parent = s
		sw[i] = { frame = s, stroke = st, x = s.Position }
	end
	local name = Ui.plate({ Parent = pan, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, if touch then -4 else -14), Size = UDim2.fromOffset(0, if touch then 24 else 32), Text = "", TextSize = if touch then 15 else 20, ZIndex = 6 })
	local api = { frame = pan, buttons = sw, sel = 0 }
	function api.set(sel: number, need: number?) -- need = the ordered colour: ringed until it is picked
		if sel == api.sel and need == api.need then
			return
		end
		api.sel, api.need = sel, need
		for i, s in sw do
			local on = i == sel
			s.stroke.Color = if on then C.paper elseif i == need then C.cuff else C.ink
			s.stroke.Thickness = if on or i == need then 4 else 2
			Ui.tw(s.frame, 0.12, { Position = s.x - UDim2.fromOffset(0, if on then 8 else 0) }, Ui.BACK)
		end
		name.Text = Orders.MAKEUP[sel] and Orders.MAKEUP[sel].name or ""
	end
	return api
end

-- Compete only: one chair of the row at the top, a drawn chair with the stylist who works there in it (the customer is the same in all of
-- them). Its back and seat are that customer's timer, YOU stands over the chair in view.
local function railChip(parent: Instance, i: number, small: boolean)
	local w, h, seatH, armW, px = 84, 84, 16, 12, 60
	if small then
		w, h, seatH, armW, px = 46, 44, 9, 6, 32
	end
	local line = if small then 2 else 3
	local btn = Ui.new("TextButton", { Name = "Chair" .. i, Parent = parent, Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Visible = false, ZIndex = if small then 1 else 3 }) -- (phone: the slip, tapped open, lies over them)
	local back = Ui.frame({ Name = "Back", Parent = btn, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, -armW, 1, -seatH / 2), ZIndex = 3 }, { Ui.corner(if small then 10 else 20), Ui.stroke(line) })
	local seat = Ui.frame({ Name = "Seat", Parent = btn, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, -armW, 0, seatH), BackgroundColor3 = C.white, ZIndex = 6 }, { Ui.corner(seatH // 3), Ui.stroke(line) })
	local bar = Ui.frame({ Name = "Left", Parent = seat, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.ZONE.green, ZIndex = 7 }, { Ui.corner(seatH // 3) })
	local arms = {}
	for x = 0, 1 do
		arms[x + 1] = Ui.frame({ Name = "Arm", Parent = btn, AnchorPoint = Vector2.new(x, 1), Position = UDim2.fromScale(x, 1), Size = UDim2.new(0, armW, 0.44, 0), BackgroundColor3 = C.dim, ZIndex = 8 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(line) })
	end
	local you = Ui.text({ Name = "You", Parent = btn, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, if small then -3 else -6), Size = UDim2.fromOffset(0, if small then 14 else 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0, BackgroundColor3 = C.gloveLo, TextColor3 = C.white, Text = "YOU", FontFace = F.key, TextSize = if small then 12 else 18, Visible = false, ZIndex = 10 }, { Ui.corner(6), Ui.pad(if small then 4 else 8, 0) })
	Ui.stroke(2).Parent = you
	local face, shown
	local chip = { button = btn }
	function chip.set(info, mood, current: boolean, worker: number)
		local who = if info then worker else nil
		if who ~= shown then
			shown = who
			if face then
				face:Destroy()
				face = nil
			end
			if who then
				face = Ui.new("ImageLabel", { Name = "Who", Parent = btn, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -seatH), Size = UDim2.fromOffset(px, px), BackgroundTransparency = 1, Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.max(1, who)), ZIndex = 4 })
			end
		end
		local left = math.clamp(mood and mood.patience or 1, 0, 1)
		local zone = Ui.ZONE[Patience.zone(left)]
		back.BackgroundColor3 = if info then zone:Lerp(C.white, 0.35) else C.steel
		back.BackgroundTransparency = if info then 0 else 0.45
		bar.Visible, bar.BackgroundColor3, bar.Size = info ~= nil, zone, UDim2.fromScale(math.max(left, 0.25), 1) -- (empty: a red stub)
		for _, arm in arms do
			arm.BackgroundColor3 = if current then C.glove else C.dim
		end
		you.Visible = current
	end
	btn.Activated:Connect(function()
		if callbacks.chair then
			callbacks.chair(i)
		end
	end)
	return chip
end

-- Key legend (desktop / gamepad), until it is crossed out: a sticky note. The mouse one has only what no button on the screen shows.
-- Third field "held": shown only while holding a tool.
local LEGEND = {
	mouse = { { { "A", "D" }, "turn" }, { { "W", "S" }, "up / down" }, { { "RMB" }, "zoom" } },
	pad = {
		{ { K.Thumbstick1 }, "move hand" }, { { K.ButtonR2 }, "use" }, { { K.Thumbstick2 }, "walk, high / low" }, { { K.ButtonL1 }, "tools" }, { { K.ButtonL2 }, "zoom spot" }, { { K.ButtonY }, "swap hand" }, { { K.ButtonR1 }, "hold head" },
		{ { K.DPadDown }, "signs" }, { { K.DPadUp }, "fold order" }, { { K.ButtonA }, "hold hair" }, { { K.ButtonL3 }, "hold + flick" },
		{ { K.ButtonSelect }, "finish" }, { { K.ButtonB }, "drop", "held" },
	},
}
local function legend(parent: Instance, pad: boolean)
	local box, face = Ui.note({ Name = "Legend", Parent = parent, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 100, 1, -24), Size = UDim2.fromOffset(384, 0), auto = true, Rotation = -2, ZIndex = 3, tape = 90 })
	local body = Ui.frame({ Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4 }, { Ui.list(6), Ui.pad(16, 14, 8, 12) })
	local grid = Ui.frame({ Parent = body, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4 }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(178, 36), CellPadding = UDim2.fromOffset(4, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local extra = {}
	for i, entry in LEGEND[if pad then "pad" else "mouse"] do
		local group = Ui.frame({ Parent = grid, LayoutOrder = i, ZIndex = 4 }, { Ui.list(6, true) })
		for n, k in entry[1] do
			Ui.keycap(group, k, nil, nil, nil, 5).LayoutOrder = n
		end
		Ui.text({ Parent = group, LayoutOrder = 9, Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, Text = entry[2], FontFace = F.pen, TextSize = 24, ZIndex = 5 })
		if entry[3] then
			table.insert(extra, group)
		end
	end
	local function show(held: boolean)
		for _, group in extra do
			group.Visible = held
		end
	end
	show(false)
	return box, show
end

----------------------------------------------------------------------------------------------------
-- Touch layer (built once; Input.bindButtons binds its buttons to the InputActions by name)
local function handKey(k)
	k.face.BackgroundColor3 = C.ink
	k.face.Gloss.Visible = false
	return Icons.hands(k.face)
end
local touchButtons = {}
do
	local root = Ui.frame({ Name = "Touch", Parent = touchGui, Size = UDim2.fromScale(1, 1) })
	T.root = root
	local function key(name, text, size, pos, rot, props)
		props = props or {}
		local k = Ui.key({
			Name = name, Parent = root, Size = size, Position = pos, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = rot or 0, text = text,
			textSize = props.textSize or 13, font = props.font or F.key, round = props.round, silent = true, ZIndex = props.z or 3, labelStroke = props.labelStroke,
		})
		touchButtons[name] = k.button
		return k
	end
	-- Two rows of hand actions, with USE for the two-thumb scheme. TouchKeys fills the other cells.
	T.use = key("Use", "USE", UDim2.fromOffset(56, 44), UDim2.new(), 0, { textSize = 17 })
	T.dropKey = key("Drop", "DROP", UDim2.fromOffset(56, 44), UDim2.new())
	T.zoomKey = key("Zoom", "ZOOM", UDim2.fromOffset(56, 44), UDim2.new())
	T.swapKey = key("Swap", "", UDim2.fromOffset(56, 44), UDim2.new())
	T.hands = handKey(T.swapKey)
	Phone.key(T.use.button, 0, 0)
	Phone.key(T.zoomKey.button, 0, 1)
	Phone.key(T.dropKey.button, 1, 1)
	Phone.key(T.swapKey.button, 2, 1)
	T.later = { T.swapKey.button }
	T.tray = Phone.tray(root, 98)
	T.combs = Ui.frame({ Name = "Guards", Parent = T.tray, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(284, 72), Visible = false, ZIndex = 3 })
	T.cards = {}
	for i = 1, 5 do
		T.cards[i] = guardCard(T.combs, i, 52, 50, UDim2.fromOffset((i - 1) * 58, 0))
	end
	T.compact = compact(T.tray, 44, UDim2.new(0.5, 0, 1, -4), Vector2.new(0.5, 1), true)
	touchGui.Enabled = false
end

local function touchCluster()
	T.use.button.Visible = HUD.settings.twoThumb
end

function HUD.touchButtons()
	-- Activated only fires on a tap: horizontal drags scroll the palette without picking a colour.
	for _, set in { T.cards, T.compact.buttons } do
		for i, item in set do
			local button = item.holder or item.frame
			button.Activated:Connect(function()
				Input.fire("Guard" .. i)
			end)
		end
	end
	return touchButtons
end

----------------------------------------------------------------------------------------------------
-- House rules (settings)
local mainMenu: (boolean?) -> ()
local function openRules(closed: (() -> ())?)
	if L.rules and L.rules.open then
		L.rules.close()
		return
	end
	L.rules = Title.rules({
		closed = closed,
		menu = function()
			mainMenu()
		end,
		gui = modal, scale = modalScale, pocket = pocket, settings = HUD.settings, touch = isTouch,
		changed = function()
			touchCluster()
			if callbacks.settings then
				callbacks.settings(HUD.settings)
			end
		end,
	})
end

----------------------------------------------------------------------------------------------------
-- Layout build
local setModal: (boolean) -> ()
local applyLayout: () -> ()
local function topY()
	-- keep the slip below the Roblox top bar
	return if pocket then 6 else math.max(96, (GuiService.TopbarInset.Max.Y + 8) / uiScale + 24)
end

-- A desktop level card or makeup swatch: one click picks it (touch ones: HUD.touchButtons).
local function pickWith(button: TextButton, i: number)
	button.Activated:Connect(function()
		Input.fire("Guard" .. i)
	end)
end

local function build()
	paper:ClearAllChildren()
	if L.shop then
		L.shop.destroy()
		L.cashShop.destroy()
		L.toasts:Destroy() -- (over the book they are not on this paper)
	end
	if L.cover then
		L.cover.destroy()
	end
	if L.rules then
		L.rules.close()
	end
	L = { title = L.title, held = L.held, fresh = L.fresh, pendingSummary = L.pendingSummary } -- a restored closing card may be waiting behind the title
	local root = Ui.frame({ Name = "Paper", Parent = paper, Size = UDim2.fromScale(1, 1) })
	L.root = root

	local mouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local function pickTool(id: string, guard: number?)
		if id == "bell" then -- the card's "Ring the bell!" is the bell too
			if callbacks.finish then
				callbacks.finish()
			end
		elseif callbacks.tool then
			callbacks.tool(id, guard)
		end
	end
	L.ticket = if pocket then Ui.frame({ Name = "Ticket", Parent = root, Size = UDim2.fromScale(1, 1), ZIndex = 2 }) else root
	L.slip = Slip.new(L.ticket, pocket, topY(), if pocket then 110 else 250, mouse and not pocket, pickTool, folded.ticket, function(on)
		folded.ticket = on
	end)
	local pad = Input.preferred() == Enum.PreferredInput.Gamepad
	if pad then
		L.padHints = PadHints.new(root, overlay)
	end
	if (mouse or pad) and not pocket then
		-- under the money, down to the bell
		L.panel = ToolPanel.new(root, PadLayout.headerY + 130, gui.AbsoluteSize.Y / uiScale - PadLayout.headerY - 380, pickTool, folded.tools, function(on)
			folded.tools = on
		end, pad)
		L.panel.setUnlocked(unlocked)
	end

	ViewPad.new(root, isTouch, pocket) -- under the ticket
	-- the counter's own keys: to it and back (a phone has "Tools", TouchKeys), and while there the bench to either side
	local function stationKey(name: string, x: number, w: number, text: string, cap: (string | Enum.KeyCode)?)
		local anchor = if cap then 1 else 0.5
		local k = Ui.key({ Name = name, Parent = root, AnchorPoint = Vector2.new(anchor, 1), Position = UDim2.new(anchor, x, 1, if pocket then -8 else -24), Size = UDim2.fromOffset(w, if pocket then 50 else 68), text = text, textSize = if pocket then 14 else math.max(22, Ui.playFloor), ZIndex = 3, onClick = function()
			Input.fire(name)
		end })
		if cap and not pocket then
			Ui.keycap(k.button, cap, UDim2.fromOffset(4, -4), 34, Vector2.new(0.5, 0.5), 10)
		end
		return k
	end
	local benchX = if pocket then 40 elseif pad then 300 else 206
	L.benches = { stationKey("BenchLeft", -benchX, 68, ""), stationKey("BenchRight", benchX, 68, "") }
	for i, side in { "left", "right" } do
		Ui.glyph(L.benches[i].face, side, 30, C.ink, nil, 9)
	end
	if not isTouch then
		if mouse then
			L.release = stationKey("Drop", 0, 134, "DROP")
			L.release.button.Visible = false
			if pocket then
				Phone.key(L.release.button, 0, 1)
			else
				Ui.keycap(L.release.button, "G", UDim2.new(0, 4, 0, -4), 34, Vector2.new(0.5, 0.5), 10)
			end
		end
		-- Even pulsing under the pointer the bell stays within the last 265 design pixels.
		L.station = stationKey("Station", if pocket then -6 else -282, if pocket then 84 else 150, "TOOLS", Input.cap("Station", "Q"))
		if pocket then
			L.station.button.Size = UDim2.fromOffset(84, 42) -- clear the release key on short mouse windows
		end
		L.back = Icons.back(L.station.face, if pocket then 32 else 44)
		L.stone = stationKey("Rewind", if pocket then -102 else -282, if pocket then 86 else 150, "REWIND", if pad then Enum.KeyCode.ButtonR3 else Input.cap("Rewind", "E"))
		L.stone.button.Position -= UDim2.fromOffset(0, if pocket then 62 else 104)
		if mouse then -- the phone's HEAD key (placed in HUD.update: the Time Stone's key may stand under it)
			L.steady = stationKey("Steady", -282, 150, "HOLD HEAD", "H")
			if pocket then
				L.steady.button.Size = UDim2.fromOffset(56, 44)
				L.steady.label.TextSize = 13
				Ui.keycap(L.steady.button, "H", UDim2.fromOffset(2, 0), 24, Vector2.new(0.5, 0.5), 10)
			end
		end
		local swap = stationKey("Swap", if pocket then -102 else -472, if pocket then 76 else 108, "", Input.cap("Swap", "R"))
		L.hands = handKey(swap)
		if not pocket then -- (a short window has no room over the hands key: the . key and the d-pad still open the row)
			local signs = stationKey("Gesture", -472, 108, "", Input.cap("Gesture", "."))
			signs.button.Position -= UDim2.fromOffset(0, 104)
			Art.on(signs, "thumb", 58, "SIGNS", "Strike a hand sign at your customer.")
		end
	else
		L.hands = T.hands
	end

	L.day = if pocket then { set = function() end, banner = function() Day.event(root, true) end, crew = function() end } else Day.strip(root, pocket)
	L.day.set(day)
	HUD.crew(L.crew)

	-- the chairs (refreshRail lays them out), and a pad's button into them; keys and mouse just click one
	local n = #Config.CHAIRS
	L.chips = {}
	for i = 1, n do
		L.chips[i] = railChip(L.ticket, i, pocket)
	end
	local focusKey = Input.cap("Focus", "")
	L.railKey = if not pocket and focusKey ~= "" then Ui.keycap(root, focusKey, UDim2.new(0.5, 0, 0, 135), 34, nil, 3) else nil
	-- spectators: an eye and how many, only while there is somebody (HUD.spectators). A phone: after the other chairs' chips
	-- (refreshRail lays them out). Else past the end of the row.
	local eyeH = if pocket then 24 else 32
	L.eye = Ui.frame({
		Name = "Spectators", Parent = root,
		Position = if pocket then UDim2.fromOffset(36 + 54 * n, 10) else UDim2.new(0.5, 49 * n + (if L.railKey then 46 else 4), 0, 136),
		Size = UDim2.fromOffset(0, eyeH), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, ZIndex = 3,
	}, { Ui.corner(8), Ui.pad(if pocket then 7 else 10, 0), Ui.list(if pocket then 4 else 6, true) })
	Ui.glyph(L.eye, "eye", eyeH - 8, C.ink, nil, 4).LayoutOrder = 1
	L.eyeCount = Ui.text({ Name = "Count", Parent = L.eye, LayoutOrder = 2, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = F.key, TextSize = if pocket then 15 else 19, TextColor3 = C.paper, ZIndex = 4 })
	L.eye.Visible, L.eyeCount.Text = spectating >= 1 and not Lobby.watch, tostring(spectating)

	-- toasts (placeToasts)
	L.toasts = Ui.frame({ Name = "Toasts", Parent = root, AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 30 }, {
		Ui.list(if pocket then 4 else 8, false, Enum.HorizontalAlignment.Center),
	})

	-- what you own, with the key to the cash order form: under the shop that takes it
	local wallet = Ui.frame({
		Name = "Wallet", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -98, 0, 60) else UDim2.new(1, -36, 0, PadLayout.headerY + 74), Size = UDim2.fromOffset(0, if pocket then 40 else 46),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, ZIndex = 3,
	}, { Ui.corner(UDim.new(0.5, 0)), Ui.list(if pocket then 6 else 10, true), Ui.pad(if pocket then 12 else 18, 0, if pocket then 4 else 5, 0) })
	L.walletScale, L.walletPad = Ui.scaleOf(wallet), wallet:FindFirstChildOfClass("UIPadding")
	L.cash = Ui.text({ Name = "Cash", Parent = wallet, LayoutOrder = 1, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, Text = "$0", FontFace = F.key, TextSize = if pocket then 17 else 26, TextColor3 = C.paper, ZIndex = 4 })
	local till = Ui.new("TextButton", { Name = "Till", Parent = L.cash, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 })
	till.Activated:Connect(HUD.cash)
	local cashKey = Ui.key({
		Name = "CashKey", Parent = wallet, Size = if pocket then UDim2.fromOffset(40, 38) else UDim2.fromOffset(84, 40),
		text = if pocket then "+" else "+ CASH", textSize = if pocket then 20 else 15, variant = "paper", ZIndex = 5, onClick = function()
			L.cashShop.show()
		end,
	}).button
	cashKey.LayoutOrder = 2

	-- shop and settings; the book (MetaUI) and the stylist card (StylistCard.KEYS) stand left of them
	local icon = if pocket then UDim2.fromOffset(44, 44) else UDim2.fromOffset(66, 66)
	local shopKey = Art.button({ Name = "ShopKey", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -56, 0, 6) else UDim2.new(1, -112, 0, PadLayout.headerY), Size = icon, art = "shop", text = "SHOP", ZIndex = 4, onClick = function()
		if L.shop and not L.shop.open then
			openShop()
		end
	end }).button
	L.later = { cashKey, shopKey } -- (applyDim)
	if not pocket then -- the phone wallet uses both lines for cash and the goal. Decorate stays in Pause.
		local decorKey = Ui.key({ Name = "DecorateKey", Parent = wallet, Size = UDim2.fromOffset(144, 40), text = "DECORATE", textSize = 15, variant = "paper", ZIndex = 5, onClick = function()
			require(script.Parent:WaitForChild("HudPause")).decorate(openRules)
		end })
		decorKey.label.Position, decorKey.label.Size = UDim2.fromOffset(40, 0), UDim2.new(1, -44, 1, 0)
		Art.put({ Parent = decorKey.face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 22, 0.5, -2), Size = UDim2.fromOffset(44, 44), ZIndex = 9 }, "trowel")
		decorKey.button.LayoutOrder = 0
		table.insert(L.later, decorKey.button)
	end
	L.pauseKey = Ui.key({ Name = "SettingsKey", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -6, 0, 6) else UDim2.new(1, -36, 0, PadLayout.headerY), Size = icon, round = true, textSize = if pocket then 13 else 18, ZIndex = 4, onClick = function()
		require(script.Parent:WaitForChild("HudPause")).open(openRules, mainMenu)
	end })
	L.pauseBars = {}
	for _, x in { 0.39, 0.61 } do
		table.insert(L.pauseBars, Ui.frame({ Parent = L.pauseKey.face, Position = UDim2.fromScale(x, 0.51), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.135, 0.51), BackgroundColor3 = C.ink, ZIndex = 7 }, { Ui.corner(3) }))
	end
	root.SettingsKey.SelectionOrder = -1

	-- service bell (Finish)
	local bw, bh = if pocket then 56 else 190, if pocket then 44 else 167
	local bell = Art.button({
		Name = "Bell", Parent = root, AnchorPoint = Vector2.new(1, if pocket then 0 else 1), Position = if pocket then UDim2.new(1, -8, 0, 66) else UDim2.new(1, -36, 1, -34), Size = UDim2.fromOffset(bw, bh), art = "bell", text = "", ZIndex = 4,
		onClick = function()
			Ui.sfx("ding", 0.8)
			if callbacks.finish then
				callbacks.finish()
			end
		end,
	}).button
	bell.Visible = false
	Ui.comic({ Parent = bell, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if pocket then 0 else 12), Size = UDim2.new(1, 0, 0, bh * 0.36), Text = "DONE!", TextSize = if pocket then 15 else 42, ZIndex = 7 }, if pocket then 2 else 4)
	if not pocket then
		Ui.keycap(bell, Input.cap("Finish", "F"), UDim2.new(1, 6, 1, 6), 34, Vector2.new(1, 1), 8)
	end
	L.bell = bell
	if pocket then
		Phone.key(bell, 0, 2)
		L.status, L.squeeze, L.statusRoot = Phone.panel(root, wallet, L.cash, cashKey)
	else
		L.bellScale = Ui.scaleOf(bell)
	end

	-- desktop: legend, level cards and make-up
	if not pocket then
		L.legend, L.showKeys = legend(root, UserInputService.PreferredInput == Enum.PreferredInput.Gamepad)
		local function cheat(closed: boolean)
			HUD.settings.cheatClosed = closed
			applyDim()
			if callbacks.settings then
				callbacks.settings(HUD.settings)
			end
		end
		local shut = Ui.key({ Name = "CheatClose", Parent = L.legend, Size = UDim2.fromOffset(44, 44), round = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), ZIndex = 8, onClick = function()
			cheat(true)
		end })
		Ui.glyph(shut.face, "cross", 18, C.ink, nil, 12)
		L.help = Art.button({ Name = "CheatKey", Parent = root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 100, 1, -24), Size = UDim2.fromOffset(56, 56), art = "info", text = "", ZIndex = 4, onClick = function()
			cheat(false)
		end }).button
		L.paused = Ui.plate({ Parent = root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 100, 1, -40), Text = "no timer while you learn", TextSize = math.max(18, Ui.playFloor), Visible = false, ZIndex = 3 })
	end
	if mouse or not pocket then -- (a finger's: T.tray)
		local tray = if pocket then Phone.tray(root, 98) else Ui.frame({ Name = "Tray", Parent = root, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(5 * 78 + 4 * 24, 128), ZIndex = 3, Visible = false })
		tray.Active = true -- a click between two swatches is not a stroke on the customer behind
		L.tray = tray
		L.cards = {}
		for i = 1, 5 do
			L.cards[i] = if pocket then guardCard(tray, i, 52, 50, UDim2.new(0.5, (i - 1) * 58 - 142, 1, -76)) else guardCard(tray, i, 78, 100, UDim2.fromOffset((i - 1) * 102, 0))
			pickWith(L.cards[i].holder, i)
		end
		L.compact = if pocket then compact(tray, 44, UDim2.new(0.5, 0, 1, -4), Vector2.new(0.5, 1), true) else compact(tray, 40, UDim2.new(0.5, 0, 0, 67), Vector2.new(0.5, 0.5), false)
		for i, s in L.compact.buttons do
			pickWith(s.frame, i)
		end
	end

	L.plugs = HudPlugs.new(root, pocket)
	L.stay = HudStay.new(root, pocket)

	-- tutorial note anchor
	-- desktop: bottom centre, over the customer's chest (top centre hid the scalp you are told to cut)
	-- pocket: a little left of the Tools column (top centre covered the whole face on a phone)
	L.note = { parent = root, pos = if pocket then UDim2.new(0.5, 10, 1, -6) else UDim2.new(0.5, 0, 1, -150), anchor = Vector2.new(0.5, 1), holder = nil }

	if isTouch then
		L.note.skip = Ui.key({ Name = "Skip", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -56, 0, 6),
			Size = UDim2.fromOffset(64, 44), text = "SKIP", textSize = 14, ZIndex = 24, onClick = skipNote }).button
		L.note.skip.Visible = false
	end

	-- modals (catalogue, cover)
	L.shop = Shop.new({
		marker = callbacks.marker,
		gui = modal, pocket = pocket,
		profile = function()
			return profile
		end,
		buy = function(id)
			if callbacks.buy then
				callbacks.buy(id)
			end
		end,
		franchise = function()
			if callbacks.franchise then
				callbacks.franchise()
			end
		end,
		short = function(cash)
			if callbacks.short then
				callbacks.short(cash)
			end
		end,
		onClose = function()
			if not L.title and not Lobby.watch then
				L.toasts.Parent = L.root
				placeToasts()
			end
		end,
	})
	L.cashShop = CashShop.new({ gui = modal, pocket = pocket, profile = function()
		return profile
	end, closed = function()
		HUD.cashClosed()
	end })
	L.cover = Cover.new({
		gui = modal, pocket = pocket,
		profile = function()
			return profile
		end,
		onNext = function()
			if callbacks.nextCustomer and not Lobby.many() then
				callbacks.nextCustomer()
			end
		end,
		last = function() -- the day is over: its card comes next
			return L.pendingSummary ~= nil or day ~= nil and day.done >= day.size
		end,
		onClose = function()
			local s = L.pendingSummary
			L.pendingSummary = nil
			setModal(false)
			applyLayout() -- a rebuild that was waiting for the cover
			if s then
				HUD.showSummary(s)
			end
		end,
	})
end

----------------------------------------------------------------------------------------------------
-- Refreshers
local shownCash = nil
local function refreshWallet(animate: boolean)
	require(script.Parent:WaitForChild("Reward")).till = profile.own or profile.cash -- (a guest's own rewards go to their own till)
	if not L.cash then
		return
	end
	local cash = profile.cash or 0
	if animate and shownCash and cash > shownCash then
		local from = shownCash -- counts up, and the pill swells a little (the client plays `register`)
		Ui.run(0.5, Ui.QUAD, Ui.OUT, function(a)
			if L.cash then
				L.cash.Text = Ui.money(from + (cash - from) * a)
			end
		end)
		L.walletScale.Scale = if pocket then 1 else 1.12
		Ui.tw(L.walletScale, 0.3, { Scale = 1 }, Ui.BACK)
	else
		L.cash.Text = Ui.money(cash)
	end
	shownCash = cash
end

local function refreshRail()
	if not L.chips then
		return
	end
	-- only in Compete, against somebody: alone and in co-op there is one customer and no other chair to know about.
	-- A chair without a stylist or a customer stays away, but for your own.
	local workers, row, rivals = {}, {}, 0
	for _, p in if Lobby.mode() == "compete" and Lobby.many() then Lobby.crew() else {} do
		workers[p.seat] = p.id
		rivals += if p.seat ~= cur.chair and chairInfos[p.seat] then 1 else 0
	end
	local many = rivals > 0
	for i, chip in L.chips do
		chip.button.Visible = many and workers[i] ~= nil and (i == cur.chair or chairInfos[i]) and true or false
		if chip.button.Visible then
			chip.set(chairInfos[i] or nil, chairMoods[i], i == cur.chair, workers[i])
			table.insert(row, i)
		end
	end
	table.sort(row, function(a, b) -- as they stand in the room
		return Config.CHAIRS[a].Position.X < Config.CHAIRS[b].Position.X
	end)
	for k, i in row do
		L.chips[i].button.Position = if pocket then UDim2.fromOffset(10 + 54 * (k - 1), 10) else UDim2.new(0.5, 98 * (k - 1 - #row / 2) + 7, 0, 110)
	end
	if L.railKey then
		L.railKey.Visible, L.railKey.Position = many, UDim2.new(0.5, 49 * #row + 4, 0, 135)
	end
	if pocket then
		L.slip.rail(many)
	end
	railShown = many
	placeToasts()
end

local function slipInfoFor(info, chair)
	if not info then
		return nil
	end
	return { order = info.order, seed = info.seed, chair = chair }
end

-- Results, time card and title own the screen: the paperwork, keys and gloves underneath are put away.
local modalOn, revealing, decorating = false, false, false
local function showPaperwork()
	local on = modalOn or decorating
	gui.Enabled = not on
	modalGui.Enabled = not decorating -- the day's card must not stand between the decorator and the room
	touchGui.Enabled = isTouch and not on
	overlay.Enabled = not on
	Input.setEnabled(not on)
	Input.watch(Lobby.watch)
	if callbacks.modal then
		callbacks.modal(on)
	end
end

setModal = function(on: boolean)
	modalOn = on
	showPaperwork()
end

-- A press on a till's coins, wherever it shows: the cash order form, over the builder and the book too.
function HUD.cash()
	if not L.cashShop.open then
		L.cashShop.show()
	end
	if L.cashShop.open then
		modalGui.DisplayOrder, modalGui.Enabled = 25, true
	end
end
function HUD.cashClosed()
	modalGui.DisplayOrder, modalGui.Enabled = 6, not decorating
end
Art.cash = HUD.cash

-- A result can arrive while a decorator is looking around. Closing the editor
-- must then restore the result, not the live order and tutorial over it.
function HUD.setDecorating(on: boolean)
	if decorating ~= on then
		decorating = on
		showPaperwork()
	end
end

local layoutKey = nil
local function chooseSave()
	if L.title and L.title.open and not HudLobby.up() and not Players.LocalPlayer:GetAttribute("Loading") then -- (ENTER and A reach it through the loading screen)
		if Players.LocalPlayer:GetAttribute("Knocking") then -- off to a friend's: no save to choose
			L.title.punch()
			return
		end
		HudLobby.slots(function()
			L.title.punch() -- use the current title even if the window resized during selection
		end)
	end
end

local function makeTitle()
	-- "still loading your salon" has to be readable over the title: the HUD's own layer is off until PUNCH IN
	local old = modal:FindFirstChild("Toasts")
	if old then
		old:Destroy() -- from before a layout change
	end
	L.toasts.Parent = modal
	placeToasts()
	L.title = Title.new({
		gui = modal, scale = modalScale, pocket = pocket,
		choose = chooseSave,
		profile = function()
			return profile
		end,
		order = function()
			if cur.info then
				return cur.info.order, cur.info.seed, L.held ~= nil or cur.info.continued
			elseif Orders.wantsTutorial(profile) then -- she comes in when the shift starts, with this seed (Shift)
				return Orders.generate(Random.new(1), { starter = true }, true), 328
			end
			return nil
		end,
		day = function()
			return day
		end,
		onPunch = function()
			local release, fresh = L.held, L.fresh -- back from a visit to the title, mid-game; fresh: a reset slot, played as new
			local function go()
				if L.pendingSummary then
					local summary = L.pendingSummary
					L.pendingSummary = nil
					HUD.showSummary(summary)
					return
				end
				setModal(false)
				if day and day.open then
					L.day.banner(day)
				end
				if tutorial.pending and (cur.info == nil or cur.info.order.tutorial) then -- a partner's customer is no lesson
					startTutorial()
				end
			end
			local function enter()
				L.title = nil
				if callbacks.back then
					callbacks.back()
				end
				L.toasts.Parent = L.root
				placeToasts()
				local held = if release and fresh then release else nil -- a reset slot's clock waits for the first in line to get up
				if release then
					L.held, L.fresh = nil, nil
					if not held then
						release()
					end
				end
				if release and not held then
					go()
				elseif callbacks.play then
					callbacks.play(go, held)
				else
					go()
				end
			end
			while not known do
				task.wait(0.1)
			end
			if release or profile.off then
				enter()
				return
			end
			if callbacks.ask then
				callbacks.ask()
			end
			Title.ask({ gui = modal, pocket = pocket, settings = HUD.settings, onDone = function() -- the first visit
				if callbacks.settings then
					callbacks.settings(HUD.settings) -- before Play: the server hears it first
				end
				enter()
			end })
		end,
	})
end

-- House Rules' MAIN MENU: the title again, over the salon as it stands. PUNCH IN goes back to it, or picks another save.
mainMenu = function(fresh: boolean?)
	if L.title or Lobby.watch then
		return
	end
	if L.summary then
		L.summary.home()
	end
	L.held = require(script.Parent:WaitForChild("HudPause")).hold()
	L.fresh = fresh
	setModal(true)
	makeTitle()
	if callbacks.title then
		callbacks.title(fresh)
	end
end

-- The save on screen is a new one (START, DELETE, a reset): its PUNCH IN plays the film. The title of a fresh join does that by itself.
function HUD.newSalon()
	if not L.title then
		mainMenu(true)
	elseif L.held then -- gone back to from another save: that one's clock hold and quiet street are no good here
		local visit = not L.fresh
		L.held, L.fresh = require(script.Parent:WaitForChild("HudPause")).hold(), true
		if visit and callbacks.back and callbacks.title then
			callbacks.back()
			callbacks.title(true)
		end
	end
end

applyLayout = function()
	local vp = workspace.CurrentCamera.ViewportSize
	isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local newPocket = isTouch or (vp.Y < 500 and Input.preferred() ~= Enum.PreferredInput.Gamepad)
	local inset = if newPocket then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.DeviceSafeInsets
	gui.ScreenInsets, modalGui.ScreenInsets, touchGui.ScreenInsets = inset, inset, inset
	local safe = gui.AbsoluteSize
	if safe.X <= 0 or safe.Y <= 0 then
		return
	end
	uiScale = if newPocket then Phone.scale(safe) else PadLayout.fit(gui, PadLayout.desktop(safe))
	scale.Scale = uiScale
	local paperScale = math.clamp(vp.Y / 1080, 0.75, 1.3)
	modalScale.Scale = if newPocket then Phone.paper(safe) else math.min(PadLayout.fit(modalGui, paperScale), vp.X / 1720, vp.Y / 990) -- (the cover's keys end 490 below the middle)
	touchScale.Scale = uiScale
	touchGui.Enabled = isTouch and not (modalOn or decorating)
	touchCluster()
	Ui.floor = if newPocket then 12 else math.ceil(14 / modalScale.Scale)
	Ui.playFloor = if newPocket then 12 else math.min(25, math.ceil(15 / uiScale)) -- cap at the 0.6 desktop layout for narrower windows
	local key = tostring(Ui.floor) .. ":" .. tostring(Ui.playFloor) .. tostring(newPocket) .. tostring(UserInputService.PreferredInput)
	-- never under an open cover: rebuilding throws it away without its close callback, and the HUD stayed off for good
	if key ~= layoutKey and not revealing and not Lobby.watch and not (L.cover and L.cover.open) and not (L.summary and L.summary.open) then
		layoutKey = key
		pocket = newPocket
		build()
		if L.title and L.title.open then
			L.title.destroy()
			makeTitle()
		end
		cur.slipInfo = slipInfoFor(cur.info, cur.chair)
		if cur.slipInfo then
			L.slip.set(cur.slipInfo, cur.view)
		end
		refreshWallet(false)
		refreshRail()
		if tutorial.active then
			noteFor(tutorial.step)
		end
		applyDim()
	elseif L.panel and not newPocket then
		L.panel.resize(safe.Y / uiScale - PadLayout.headerY - 380)
	end
	if L.legend and not pocket then -- small as it can be (a long ticket comes down to meet it), but readable on a laptop
		Ui.scaleOf(L.legend).Scale = math.max(0.86, 0.75 / uiScale)
	end
end

----------------------------------------------------------------------------------------------------
-- Public API

function HUD.init()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, g in { gui, touchGui, overlay, modalGui } do
		g.Parent = pg
	end
	-- This experience has no walking avatar. ViewPad owns movement and there is no jump action.
	GuiService.TouchControlsEnabled = false
	pg.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	applyLayout()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyLayout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
	if callbacks.settings then
		callbacks.settings(HUD.settings)
	end
	HudLobby.init({
		toast = HUD.toast,
		punchIn = chooseSave,
		hold = function(on: boolean)
			Input.setEnabled(not on, "lobby")
		end,
		free = function(): boolean -- (a day card may wait underneath)
			return not revealing and L.title == nil and not (L.cover and L.cover.open)
		end,
		turn = function(dir: number)
			callbacks.flip(dir)
		end,
	})
	-- title / join screen until PUNCH IN (the salon ignores input meanwhile)
	setModal(true)
	makeTitle()
end

-- Another salon on screen, or another save slot: what was being read or learnt belonged to the last one. Its people, day and profile follow.
-- Somebody else's (Lobby.watch) is shown bare: no papers, no gloves, only HudLobby's bar and the toasts.
-- How many watch this salon (server/Room "spectators"). Nothing at 0, nor for whoever is the one watching.
function HUD.spectators(n: number)
	spectating = n
	if L.eye then
		L.eye.Visible = n >= 1 and not Lobby.watch
		L.eyeCount.Text = tostring(n)
	end
end

function HUD.enter()
	HUD.endTutorial()
	tutorial.step, tutorial.pending, tutorial.later = 1, false, nil
	L.pendingSummary, dayOpensAt, readyFor, revealing = nil, nil, nil, false
	for _, name in { "cover", "summary", "shop", "cashShop", "rules" } do
		local paper = L[name]
		if paper and paper.open then
			paper.close()
		end
	end
	if not L.title then
		applyLayout()
		L.toasts.Parent = if Lobby.watch then modal else L.root
		if L.statusRoot then
			L.statusRoot.Parent = if Lobby.watch then modal else L.root
		end
		placeToasts()
		setModal(Lobby.watch)
	end
end

-- Every chair's info / mood table (mutated in place by the client script) for the ticket rail.
function HUD.bindChairs(infos, moods)
	chairInfos, chairMoods = infos or {}, moods or {}
	refreshRail()
end

function HUD.setProfile(p)
	local first = not known
	profile = p or profile
	known = true
	profile.unlocked = profile.unlocked or {}
	refreshWallet(true)
	applyDim()
	if L.shop then
		L.shop.refresh()
		L.cashShop.refresh()
	end
	if L.summary then
		L.summary.refresh()
	end
	if L.cover and L.cover.open and L.cover.setCash then
		L.cover.setCash(profile.cash or 0)
	end
	if L.title and L.title.refresh then
		L.title.refresh()
	end
	if Orders.wantsTutorial(profile) and not tutorial.active and tutorial.step == 1 then
		if L.title or (cur.info and not cur.info.order.tutorial) then -- (a friend's customer is no lesson)
			tutorial.pending = true
		else
			startTutorial()
		end
	end
	if first and profile.off == nil and Orders.wantsTutorial(profile) and L.title and L.title.open then
		L.title.punch() -- a newcomer has nothing to choose between: straight in (the picker lost one in eight)
	end
end

function HUD.setUnlocked(u)
	unlocked = u
	if L.panel then
		L.panel.setUnlocked(u)
	end
end

-- Current chair's customer (info = {order, seed, state} or nil); view gives the live state.
function HUD.setCustomer(info, view, chair: number?)
	if not chair then
		chair = cur.chair
		for i, inf in chairInfos do
			if info ~= nil and inf == info then
				chair = i
			end
		end
	end
	local newVisit = info ~= nil and (cur.info == nil or cur.info.seed ~= info.seed)
	if newVisit then
		L.haircutDone = false
		tutorial.later, tutorial.parched = nil, nil
		if tutorial.active and not info.order.tutorial then -- whoever the lesson was about has left
			tutorial.active = false
			noteFor(0)
			applyDim()
		end
	end
	local guide = newVisit and (GUIDES[info.order.guide] or relesson(info.order))
	local loan = newVisit and info.order.lent and loanSteps(info.order.lent, info.order)
	local first = newVisit and info.order.services and info.order.services[1]
	if guide and guide.quarter and pastDayOne() then
		guide = { SPRAY, WET, realJob("Now cut!", ""), bell }
	elseif guide and (guide.afterCut or guide.quarter) then
		tutorial.later = { steps = guide, view = view }
		guide = nil
	end
	local steps = {} -- what they bought first, then the loan, then the bell
	for _, list in { guide or {}, loan or {} } do
		for _, s in list do
			if s ~= bell then
				table.insert(steps, s)
			end
		end
	end
	-- everybody has the bottle: explained until it was used once (the lessons about scissors have it in them)
	if steps[#steps] and steps[#steps].real and not table.find(steps, SPRAY) and sprayNext() then
		table.insert(steps, #steps, SPRAY)
		table.insert(steps, #steps, WET)
	elseif first and first.kind == "haircut" and not Lobby.watch and not info.order.tutorial and not table.find(steps, SPRAY)
		and not profile.spraySeen and ((profile.served or 0) > 0 or profile.noTutorial) then
		if not sprayFirst() then
			tutorial.later = { steps = GUIDES.spray, view = view }
		else
			for i, s in { SPRAY, WET, realJob("Now cut!", "") } do
				table.insert(steps, i, s)
			end
		end
	end
	if #steps > 0 then
		if not loan or guide then
			table.insert(steps, bell)
		end
		startTutorial(steps)
	elseif newVisit and not info.order.tutorial and profile.served == 1 then -- the first one after Tilly
		startTutorial({ { key = "over", secs = 10, title = "Now try on your own!", text = "Do it quickly and earn a big tip!" } })
	end
	HUD.order = info and info.order
	cur.info, cur.view, cur.chair = info, view, chair
	if newVisit then
		if cur.before and cur.before.model and not cur.before.model.Parent then
			cur.before.model:Destroy() -- (one already shown on a cover goes with that cover)
		end
		cur.before = nil
	end
	if info and view and view.model and not cur.before and not Lobby.watch then -- the view may come later than the visit
		-- the "before" polaroid: a clone of the customer as they arrived
		local before = {}
		cur.before = before
		-- a beat later: straight after creation the hair strands are not grown yet (the polaroid showed them bald)
		task.delay(1, function()
			if cur.before == before and view.model and view.model.Parent then
				view:posing(true) -- the next customer often arrives with the clippers already in hand
				before.model = Cover.snapshot(view.model)
				view:posing(false)
				if cur.before ~= before and before.model and not before.model.Parent then
					before.model:Destroy() -- the next visit started while we copied: free the mesh copies
				end
			end
		end)
	end
	cur.slipInfo = slipInfoFor(info, chair)
	if L.slip then
		L.slip.set(cur.slipInfo, view)
	end
	applyDim()
	refreshRail()
	if L.title and L.title.refresh then
		L.title.refresh() -- who is waiting
	end
end

-- D-pad up works without giving the HUD focus.
function HUD.foldTicket()
	if L.slip then
		L.slip.fold()
	end
end

-- The pause key, pressed by the salon itself (client/Idle).
function HUD.pause()
	require(script.Parent:WaitForChild("HudPause")).open(openRules, mainMenu)
end

-- The finished customer turns before the camera: nothing over them. showResult follows.
-- Is the title up (or gone back to)?
function HUD.titled(): boolean
	return L.title ~= nil
end

-- The catalogue is open, or they are at the supply truck (or its paper page): client/Idle tells the server.
function HUD.inShop(): boolean
	local card = modal:FindFirstChild("DayCard", true)
	return L.shop ~= nil and L.shop.open or card ~= nil and card:GetAttribute("Truck") == true
end

function HUD.reveal()
	revealing = true
	if L.shop.open then
		L.shop.close()
	end
	L.cashShop.close()
	if L.rules then
		L.rules.close()
	end
	setModal(true)
end

function HUD.showResult(result, order)
	local view = cur.view
	HUD.endTutorial()
	local data: any = {
		result = result, order = order or (cur.info and cur.info.order), served = profile.served or 0, cash = profile.cash or 0,
		slaps = view and view.state and view.state.slaps or 0, before = if view then cur.before else nil, -- (not a picture of somebody they switched off)
	}
	if view and view.model then
		local ok, err = pcall(function() -- the HUD is put away: no photo is better than no cover
			view:tidy()
			data.model = Cover.snapshot(view.model)
		end)
		if not ok then
			warn("[HUD] cover photo failed:", err)
		end
	end
	HUD.reveal()
	revealing = false
	L.cover.show(data)
end

local acc = 0
-- ctx = {view, order, waited, patience, held, guard, guardHint, color, chair, left (active hand is the left)}
local coopSaid = false
local dueView, dueGuard = nil, nil -- the level the ticket asked for last
function HUD.update(dt, ctx)
	acc += dt
	local t = os.clock()
	Ui.sway(t)
	local away = CameraRig.view() ~= "front"
	tutorial.held = ctx.held and ctx.held.id
	local step = tutorial.active and TUTORIAL[tutorial.step]
	-- The empty-hand lesson can stay open while the stylist works on another service.
	local hideLesson = (step and step.key == "pop" and ctx.held ~= nil and L.nextTool ~= "hands")
		or (step == bell and not L.allDone) -- the lesson's job is done, the rest of the ticket is not
	-- One thing at a time: while a note is up the ticket, the tools, the level cards and the bell point at nothing else.
	tutorial.quiet = step and not hideLesson and step.key ~= "over"
	local lesson = lessonTool()
	if L.slip then
		L.slip.quiet(tutorial.quiet == true, if isTouch then lesson else nil) -- (a phone's ring goes round the ticket's own tile)
		if pocket then
			L.ticket.Visible = not Phone.signs and not Phone.door and not away
			L.root.ViewPad.Visible = not Phone.signs
		end
		L.slip.point(ctx.guardHint)
		L.slip.tuck(away) -- out of the way of the bench tools
	end
	if L.panel then
		local visible = if Input.preferred() == Enum.PreferredInput.Gamepad then PadFocus.onHud() else CameraRig.view() == "front"
		L.panel.set(visible, if ctx.held then ctx.held.id else "hands", if tutorial.quiet then lesson or ((EMPTY[step.key] or step.empty) and ctx.held and "hands" or nil) elseif ctx.order then L.nextTool else nil, L.needs, ctx.gripping)
	end
	if L.bellScale then -- everything ticked off: the bell is what is left to do
		L.bellScale.Scale = if L.allDone and ctx.order and (not tutorial.quiet or step.key == "finish") then 1.06 + 0.06 * math.sin(t * 7) else 1
	end
	-- tutorial note: bottom centre over the customer, top centre over a bench (the tools sit low)
	local nh = L.note and L.note.holder
	if L.release then
		L.release.button.Visible = (away or pocket) and (ctx.held ~= nil or ctx.gripping == true)
		L.release.label.Text = if ctx.gripping then "LET GO" else "DROP"
	end
	for _, k in L.benches do
		k.button.Visible = away
	end
	L.hands(ctx.left == true)
	if L.station then
		L.station.label.Visible, L.back.Visible = not away, away
		L.stone.button.Visible = ctx.stone ~= nil and not away
		local stoneText = if ctx.stone and ctx.stone > 0 then tostring(ctx.stone) else "REWIND"
		if L.stone.label.Text ~= stoneText then
			L.stone.label.Text = stoneText
			L.stone.set(if stoneText == "REWIND" then "glove" else "off")
		end
		L.stone.button.SelectionOrder = if stoneText == "REWIND" then -2 else 0 -- before the pause key: R3 is the picture on it
	end
	if L.steady then
		local key, stone = L.steady, ctx.stone ~= nil
		key.button.Visible = not away
		key.face.BackgroundColor3 = if ctx.headHeld then C.star else C.glove
		if pocket then
			Phone.key(key.button, if stone then 3 else 1, 2)
		else
			key.button.Position = UDim2.new(1, -282, 1, if stone then -232 else -128)
		end
	end
	if nh and not pocket and nh:GetAttribute("away") ~= away then
		nh:SetAttribute("away", away)
		nh.AnchorPoint = if away then Vector2.new(0.5, 0) else L.note.anchor
		nh.Position = if away then UDim2.new(0.5, 0, 0, 190) else L.note.pos
	end
	if L.bell then
		L.bell.Visible = ctx.order ~= nil
		-- the co-op bell rule (Orders.mayFinish), said before anybody is refused
		local coop = Lobby.many() and Lobby.mode() ~= "compete"
		if ctx.order and not modalOn and coop ~= coopSaid then
			coopSaid = coop
			if coop then
				HUD.toast("Help out first!")
			end
		end
	end

	if isTouch and L.note then
		L.note.skip.Visible = step and not hideLesson or false -- with its note
	end
	if nh then
		nh.Visible = not hideLesson and not (not pocket and away and CameraRig.view() == "right" and HUD.settled())
	end
	local dots, pores = showDots(ctx), showPores(ctx, dt)
	local above, below = 0, 0 -- a phone's gauge stands under the row of keys (and SKIP), over the level cards
	if pocket then
		local skip = L.note and L.note.skip
		local tray = if isTouch then T.tray else L.tray
		above = GuiService:GetGuiInset().Y + ((if skip and skip.Visible then skip.Position.Y.Offset else 6) + 48) * uiScale
		below = if tray and tray.Visible then 82 * uiScale else 0
	end
	dryGauge(ctx, if pocket then 0.6 * uiScale else uiScale, (if pocket then Phone.width + 14 else 170) * uiScale, above, below)
	if L.status and (not modalOn or Lobby.watch) then
		local head = not away and ctx.view and ctx.view:headPosition() or nil
		L.status(dt, day, Phone.clear(workspace.CurrentCamera, head, (Phone.width + 8) * uiScale), dots or pores, Lobby.watch, hideLesson, away)
	end
	local held = ctx.held
	local showGuard = held ~= nil and Orders.guarded(held.id)
	local showColor = held ~= nil and isMakeupId(held.id)
	if L.padHints then
		L.padHints(away, showGuard, showColor, held ~= nil or ctx.gripping == true, uiScale)
	end

	-- the level for the hair under the scissors, else the one the ticket is at (a lesson points at that one only)
	L.due = if showGuard and ctx.order and L.slip then L.slip.due else nil
	local need = if tutorial.quiet and not CARDS[step.key] then nil elseif tutorial.active then L.due elseif ctx.order then ctx.guardHint or (L.slip and L.slip.guard) else nil
	if L.tray then
		L.tray.Visible = (showGuard or showColor) and not away and not (pocket and tutorial.active and TUTORIAL == FIRST)
		for i, card in L.cards do
			card.holder.Visible = showGuard
			card.set(i == ctx.guard, i == need)
		end
		L.compact.frame.Visible = showColor
		if showColor then
			L.compact.set(ctx.color or 1, wantedColor(ctx, MAKEUP_OF[held.id]))
		end
		if pocket then
			L.tray.CanvasSize = UDim2.fromOffset(if showColor then L.compact.frame.Size.X.Offset + 6 else 310, 0)
		else
			L.showKeys(held ~= nil)
		end
	end
	if isTouch then
		if T.atBench ~= away then
			-- Zoom works on the customer only. Keep swap and drop clear of the last two tier plates.
			T.atBench = away
			T.zoomKey.button.Visible = not away
			Phone.key(T.swapKey.button, if away then 0 else 2, 1)
			Phone.key(T.dropKey.button, if away then 2 else 1, if away then 0 else 1)
		end
		T.dropKey.button.Visible = held ~= nil or ctx.gripping == true
		T.swapKey.button.Visible = HUD.settled() or ctx.holding == true
		T.combs.Visible = showGuard and not (tutorial.active and TUTORIAL == FIRST)
		for i, card in T.cards do
			card.set(i == ctx.guard, i == need)
		end
		T.compact.frame.Visible = showColor
		if showColor then
			T.compact.set(ctx.color or 1, wantedColor(ctx, MAKEUP_OF[held.id]))
		end
		T.tray.Visible = not away and not Phone.signs and (T.combs.Visible or showColor)
		local width = if showColor then T.compact.frame.Size.X.Offset + 6 else T.combs.Size.X.Offset + 26
		if T.tray.CanvasSize.X.Offset ~= width then
			T.tray.CanvasSize = UDim2.fromOffset(width, 0)
			T.tray.CanvasPosition = Vector2.zero
		end
	end

	if L.plugs then
		local tray = if isTouch then T.tray.Visible else L.tray.Visible
		local lift = if L.padHints then 74 else 0
		if L.legend and L.legend.Visible and L.legend.AbsoluteSize.X > (gui.AbsoluteSize.X / uiScale / 2 - 500) * uiScale then -- a square screen: on top of the open key list
			lift = math.max(lift, L.legend.AbsoluteSize.Y / uiScale + 30)
		end
		local free = not (away or modalOn or tutorial.active or Lobby.watch or Phone.signs or Phone.door)
		L.stay(free and not (isTouch and HUD.reaching)) -- (from the second customer on. On a phone it lies over what is stuck in the right side of the hair)
		L.plugs(free and HUD.settled(),
			ctx.order ~= nil and not (ctx.order.guide or ctx.order.lent), tray, isTouch and not HUD.settings.twoThumb, lift) -- (server/Reactions: when they sneeze)
	end

	updateRing(ctx, hideLesson) -- every frame: the ring stays on its thing while the view turns
	updateSprayRing(ctx, away)
	if acc < 0.4 then
		return
	end
	acc = 0
	if L.slip then
		L.nextTool, L.allDone = L.slip.tick(ctx)
		local due = if showGuard then L.slip.due else nil
		if due and dueGuard and due ~= dueGuard and due ~= ctx.guard and ctx.view == dueView and not tutorial.active then
			HUD.toast(if isTouch then "Tap the number that blinks!" elseif Input.preferred() == Enum.PreferredInput.Gamepad then "Press X for the number that blinks!" else "Click the number that blinks!")
		end
		dueView, dueGuard = ctx.view, due
		local all = L.slip.progress
		for _, cards in { L.cards or {}, T.cards } do
			for i, card in cards do
				card.progress(all and (all[i] or false))
			end
		end
	end
	L.haircutDone = false
	if ctx.order and ctx.view and ctx.view.state and hasHaircut(ctx.order) then
		local ok, scored = pcall(Orders.score, ctx.view.state, ctx.order, 0)
		if ok and scored and scored.steps then
			for _, st in scored.steps do
				if st.kind == "haircut" and st.score >= Orders.DONE then
					L.haircutDone = true
					break
				end
			end
		end
	end
	refreshRail()
	if tutorial.pending and not modalOn and cur.info and cur.info.order.tutorial then -- the lesson that waited for its customer
		startTutorial()
	end
	tutorialProgress(ctx)
	L.needs = ticketTools(ctx)
end

-- The running day: info from the server's "shift" (a day opens) or "today" (somebody left).
function HUD.setDay(info, opens: boolean?)
	day = info
	if not L.day then
		return -- still starting up: build() draws it
	end
	if L.title and L.title.refresh then
		L.title.refresh() -- its card says which day it is
	end
	if opens then -- whoever is still shopping is called back to the chairs
		L.pendingSummary, dayOpensAt, readyFor = nil, nil, nil
		if L.summary then
			L.summary.close()
		end
		if not L.title then
			L.day.banner(info)
		end
	end
	L.day.set(info)
end

-- The crew goal of a shared day: {done, need, met, by} (server/CrewGoal), nil = none.
function HUD.crew(goal)
	L.crew = goal
	local text, color = nil, C.star
	if goal then
		local turn = goal.done > 0 and not table.find(goal.by, Players.LocalPlayer.UserId) -- the others are getting there without us, and it pays only who helped
		text = if turn then Ui.format("CrewTurn", "CREW %d/%d: HELP OUT!", goal.done, goal.need) else Ui.format("CrewGoal", "CREW %d/%d", goal.done, goal.need)
		color = if goal.met and not turn then Color3.fromRGB(124, 245, 201) else C.star
	end
	Phone.crew(text, color)
	if L.day then
		L.day.crew(text, color)
	end
end

-- A partner is ready for the next day: it opens in this many seconds.
function HUD.dayOpening(seconds: number)
	dayOpensAt = os.clock() + seconds
end

function HUD.ready(n: number, of: number)
	readyFor = { n, of }
end

-- Closing time: the day's card, then the supply truck (summary from the server). It stays until the next day opens.
function HUD.showSummary(summary)
	if type(summary) ~= "table" then
		return
	end
	if L.title and not profile.truck then -- never worked this shift: nobody has to wait for us
		if callbacks.nextShift then
			callbacks.nextShift()
		end
		return
	end
	if L.title or revealing or (L.cover and L.cover.open) then
		L.pendingSummary = summary -- one paper at a time: the card waits for the cover to be read
		return
	end
	if L.shop and L.shop.open then
		L.shop.close()
	end
	L.cashShop.close()
	setModal(true)
	L.toasts.Parent = modal -- "Need $5 more" has to be readable over the card
	placeToasts()
	local function seen(name: string)
		profile[name] = true -- (the server's copy is the one that is kept)
		task.spawn(pcall, function()
			require(Shared:WaitForChild("Net")).get().Request:InvokeServer(name, true)
		end)
	end
	local function minigame()
		if callbacks.after then
			callbacks.after({
				opensAt = function() return dayOpensAt end, ready = function() return readyFor end,
			})
		end
	end
	L.summary = Day.card({
		Truck = require(script.Parent:WaitForChild("Truck")), TruckShop = require(script.Parent:WaitForChild("TruckShop")),
		marker = callbacks.marker,
		gui = modal, pocket = pocket, data = summary,
		profile = function()
			return profile
		end,
		opensAt = function()
			return dayOpensAt
		end,
		ready = function()
			return readyFor
		end,
		buy = function(id, touring)
			if callbacks.buy then
				callbacks.buy(id, touring)
			end
		end,
		onDecorate = function()
			require(script.Parent:WaitForChild("HudPause")).decorate(openRules)
		end,
		onAfter = minigame,
		onToured = function()
			seen("closingSeen")
		end,
		onTruckSeen = function()
			seen("truckSeen")
		end,
		busy = function()
			return decorating
		end,
		onNext = function()
			if callbacks.nextShift then
				callbacks.nextShift()
			end
		end,
		onClose = function()
			L.toasts.Parent = L.root
			placeToasts()
			setModal(false)
			applyLayout() -- a rebuild that was waiting for the card
		end,
	})
	if require(script.Parent:WaitForChild("HudPause")).tryingNap() then
		minigame()
	end
end

function HUD.gui()
	return gui
end

return HUD
