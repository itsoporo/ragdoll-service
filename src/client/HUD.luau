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

local callbacks = {} -- tool(id, guard), buy(id), settings(s), finish(), chair(i), nextShift(), franchise(), skipTutorial(), play(go): Play pressed, go() = open the salon
function HUD.on(name, fn)
	callbacks[name] = fn
end

local function screen(name: string, order: number, insets: boolean)
	local g = Ui.new("ScreenGui", {
		Name = name, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = order,
		ScreenInsets = if insets then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None,
	})
	return g, Ui.new("UIScale", { Parent = g })
end
local gui, scale = screen("SalonHUD", 1, true)
local touchGui, touchScale = screen("SalonTouch", 2, true)
local overlay = screen("SalonOverlay", 3, false) -- world-projected bits (squeeze meter, tutorial ring), viewport pixels
local modalGui, modalScale = screen("SalonModal", 6, true)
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

local function isMakeupId(id)
	return id == "lipstick" or id == "blush" or id == "shadow"
end

----------------------------------------------------------------------------------------------------
-- Toasts, newest on top, each up as long as it takes to read. While you work they are bare words to the right of the customer's face
-- (Ui.aside); over the title and the day card, where there is no face to keep clear of, Dymo label tape in the middle. A new one pushes
-- the oldest out when there are more than TOASTS, or more than TOAST_LINES lines in all.
local TOASTS, TOAST_LINES, TOAST_ROOM = 3, 6, 640
local toastN = 0
local RAIL_FULL = 1660 -- ticket 470 + the full rail with its key + the money 340
local ERROR_WORDS = { "can't", "couldn't", "try again", "no customer", "closed", "need $", "first", "unknown", "slap" }
function HUD.toast(text: string, kind: string?, translated: boolean?)
	local list = L.toasts
	if not list then
		return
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
		local size = if pocket then 14 else 22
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
	pop = { "SQUEEZE", "POP!", "OUCH" },
	rinse = { "RINSE", "CLEAN!" },
	towel = { "HEAT", "WARM", "HOT" },
	pour = { "POUR", "SIP", "SPILL" },
	peel = { "PEEL", "SLOW", "TEAR" },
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
	meter.holder.Rotation = if meter.inside then 2 * math.sin(os.clock() * 2 * math.pi / 0.1) else 0
end

-- What is still in the skin: rides above the hand while a hand tool that takes it out is held.
local dotsLeft = Ui.text({ Name = "DotsLeft", Parent = overlay, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(220, 34), FontFace = F.marker, TextSize = 26, TextColor3 = C.paper, Visible = false, ZIndex = 9 }, { Ui.outline(2) })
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
local toastDrop, railShown = 0, false
local function asideAt(): (number, number) -- from the right edge, from the top
	return if pocket then 92 elseif L.panel then L.panel.reach() else 40, if pocket then 108 else PadLayout.headerY + (if railShown then 152 else 136)
end
local function placeToasts()
	local beside = L.toasts.Parent == L.root
	if pocket then
		-- The title clock reaches into the upper right. Stay left of it and
		-- below the Roblox buttons. In play, Phone.panel takes over.
		L.toasts.Visible = not beside
		if not beside then
			L.toasts.AnchorPoint = Vector2.zero
			L.toasts.Position = UDim2.fromOffset(10, 1)
			L.toasts.Size = UDim2.new(0.5, 92, 0, 0)
			L.toasts.ZIndex = 95
			return
		end
	end
	local right, top = asideAt()
	L.toasts.AnchorPoint = Vector2.new(if beside then 1 else 0.5, 0)
	local vp = workspace.CurrentCamera.ViewportSize / uiScale
	L.toasts.Size = if beside then UDim2.fromOffset(if pocket then math.clamp(vp.X / 2 - 0.27 * vp.Y - right, 130, 190) else 320, 0) else UDim2.new(1, -40, 0, 0) -- (a narrow phone: not over the cheek)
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
	{ key = "boop", title = "Boop their nose!", text = "Go on, click it. They tip for a good laugh.", touch = "Go on, tap it. They tip for a good laugh.", pad = "Left stick to their nose, then a tap of RT. They tip for a good laugh.", mouse = true, button = K.ButtonR2 },
	{ key = "grab:safetyscissors", title = "Grab the scissors!", text = "Press Q to look at the counter and click them. (Or click them on the right.)", touch = "Tap Tools to look at the counter, then tap the scissors.", pad = "LB looks at the counter. Point at them and pull RT.", keys = { "Q" }, button = K.ButtonL1 },
	{ key = "cut", title = "Snip snip!", text = "Hold the left mouse button on the glowing red hair and move over it.", touch = "Rub your finger over the glowing red hair!", pad = "Hold RT on the glowing red hair and move over it.", mouse = true, button = K.ButtonR2 },
	{ key = "walk", title = "Walk round them!", text = "A / D go round to the back. W / S look at the top of the head or under the chin.", touch = "The stick goes round to the back. Slide the little head up for the crown or down for the chin.", pad = "The right stick goes round to the back, and up to the top of the head or down to the chin.", keys = { "A", "D" }, button = K.Thumbstick2 },
	{ key = "check", title = "Match the goal!", text = "Match the face in the bubble. Hair that glows red is still too long.", touch = "Match the face in the bubble. Red hair is still too long." },
	{ key = "finish", title = "Ring the bell!", text = "Happy with it? Press F (or ring DONE!) to reveal.", touch = "Happy? Tap DONE! to reveal.", pad = "Happy with it? The View button rings DONE!", keys = { "F" }, glove = "DONE!", button = K.ButtonSelect },
}
-- First use of something you just bought (order.guide): same notes, no dimming. Hair styles need no lesson.
local function pickStep(id: string, name: string)
	return { key = "grab:" .. id, title = "New: " .. name .. "!", text = "Click the " .. name .. " on the right, or press " .. Config.TOOL_KEY[id] .. ".", touch = "Tap Tools to look at the counter, then tap the " .. name .. ".", pad = "LB looks at the counter. Point at the " .. name .. " and pull RT.", keys = { Config.TOOL_KEY[id] }, button = K.ButtonL1 }
end
local bell = { key = "finish", title = "Ring the bell!", text = "All ticked off? Press F.", touch = "All ticked off? Tap DONE!", pad = "All ticked off? The View button rings DONE!", keys = { "F" }, glove = "DONE!", button = K.ButtonSelect }
-- kind: the job (Orders.score step) this note waits on being ticked off; without, its first event does
local function useStep(key: string, title: string, text: string, kind: string?)
	local pad = text:gsub("1%-5 changes", "X changes"):gsub("Click to", "Tap RT to"):gsub("One click", "One tap of RT")
	return { key = key, title = title, text = text, touch = text:gsub("1%-5 changes", "Tap a guard to change"):gsub("Click", "Tap"), pad = pad, mouse = true, kind = kind, button = K.ButtonR2 }
end
local function mop(id: string, name: string, title: string, text: string) -- sweeping is for after the haircut: the notes wait for it
	return { pickStep(id, name), useStep("sweep", title, text, "sweep"), bell, afterCut = true }
end
local GUIDES = {
	brush = mop("hairbrush", "Brush", "Sweep!", "Hold and rub over the hair on their clothes. Walk round them for the rest."),
	kitchen = { pickStep("scissors", "Kitchen Scissors"), useStep("cut", "Snip!", "Hold and move over the hair. Bigger bites than the old ones!", "haircut"), bell },
	spray = { pickStep("spray", "Spray Bottle"), useStep("spray", "Psst!", "Click to spray their hair. Scissors take bigger bites out of damp hair!"), useStep("cut", "Now snip!", "Back to your scissors before it dries.", "haircut"), bell },
	hottowel = { pickStep("towel", "Hot Towel"), useStep("towel", "Warm them up!", "Wave it until it is in the green, then hold it still on the face. Dots come out faster after."), bell },
	handtrim = { pickStep("handtrimmer", "Hand Trimmer"), useStep("cut", "Squeeze!", "Hold and move: every squeeze cuts down to the guard. The ticket shows which: 1-5 changes it.", "haircut"), bell },
	clippers = { pickStep("clippers", "Electric Clippers"), useStep("cut", "Bzzzz!", "Hold and sweep over the hair. 1-5 changes the guard.", "haircut"), bell },
	fan = mop("fan", "Hand Fan", "Waft it off!", "Hold the fan over the hair on their clothes."),
	leafblower = mop("leafblower", "Leaf Blower", "Full blast!", "Hold it on their clothes. Mind the face. Or don't."),
	airblower = mop("airblower", "Pressure Blower", "Pssst... BANG!", "One click blows it all away."),
	clay = { pickStep("maskbrush", "Clay Mask"), useStep("mask", "Paint it on!", "Cover the dots, then let it dry pale."), useStep("peel", "Peel!", "Put it down. Pinch an edge and pull slowly: the dots come along.", "pores"), bell },
	strips = { pickStep("strip", "Nose Strips"), useStep("strip", "Stick it on!", "Press it across the nose, then wait until it is white and stiff."), useStep("tug", "Peel!", "Empty hands: grab an end and drag it slowly across the nose.", "pores"), bell },
	tweezers = { pickStep("extractor", "Tweezers"), useStep("vac", "Pluck!", "Hold them on the dots, all over the nose and beside it.", "pores"), bell },
	skinvac = { pickStep("suction", "Skin Vacuum"), useStep("vac", "Sweep!", "Rub the nozzle over the nose and cheeks. Clear a layer and the next one comes up!", "pores"), bell },
	wash = { pickStep("foam", "Foam"), useStep("wash", "Lather up!", "Hold and rub the whole face. Skip the eyes!"), pickStep("rinse", "Rinse Bottle"), useStep("rinse", "Rinse it off!", "Sweep the water over the foam.", "wash"), bell },
	pores = { pickStep("cream", "Face Cream"), useStep("vac", "Rub it in!", "Cream the nose, and keep rubbing until the dots are gone.", "pores"), bell },
	pimples = { useStep("pop", "Pop it!", "Empty hands: hold on a pimple and ease off to stay in the green.", "pimples"), bell },
	mask = { pickStep("maskbrush", "Clay Mask"), useStep("mask", "Paint the mask!", "Cover the whole face, then let it dry pale."), useStep("peel", "Peel!", "Drop the brush. Pinch an edge and pull slowly.", "mask"), bell },
	teeth = { pickStep("toothbrush", "Toothbrush"), useStep("brush", "Scrub!", "Rub back and forth across the teeth.", "teeth"), bell },
	massage = { useStep("massage", "Head rub!", "Empty hands: slow circles on the hair.", "massage"), bell },
	makeup = { pickStep("lipstick", "Lipstick"), useStep("makeup", "Colour it in!", "Fill the striped area.", "makeup"), bell },
	brows = { pickStep("trimmer", "Brow Trimmer"), useStep("brow", "Slit it!", "Pull straight across the brow where it is red.", "brows"), bell },
	thirst = { pickStep("cup", "Water Cup"), useStep("water", "Glug glug!", "Hold at the mouth to tip it. Slowly!", "thirst"), bell },
}
local TUTORIAL: any = FIRST
local T: any = {} -- the touch layer (built further down)
local tutorial = { active = false, step = 1, shownAt = 0, pending = false, target = nil }

local ring = Ui.frame({ Name = "Ring", Parent = overlay, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(240, 160), Rotation = -8, Visible = false }, { Ui.corner(UDim.new(0.5, 0)) })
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

-- TAB: which hand you have now, by the cursor, for a moment.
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

local function noteFor(step)
	local n = L.note
	if not n then
		return
	end
	local s = TUTORIAL[step]
	if isTouch then
		tutorial.target = nil
		n.skip.Visible = s ~= nil and TUTORIAL == FIRST
		Phone.teach(if s then Ui.translate(s.title) .. " " .. Ui.translate(s.touch) else nil)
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
		TextSize = if pocket then 15 else 24, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22,
	})
	local d = if pocket then 10 else 16
	local foot = Ui.frame({ Parent = body, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, if pocket then 20 else 30), ZIndex = 22 })
	for i = 1, #TUTORIAL do
		Ui.frame({
			Parent = foot, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, (i - 1) * (d + 6), 0.5, 0), Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = if i < step then C.ink elseif i == step then C.cuff else C.note, ZIndex = 23,
		}, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
	end
	Ui.text({ Parent = foot, Position = UDim2.fromOffset(#TUTORIAL * (d + 6) + 10, 0), Size = UDim2.fromOffset(120, if pocket then 20 else 30), AutoLocalize = false, Text = Ui.format("Step", "step %d of %d", step, #TUTORIAL), TextSize = if pocket then 13 else 18, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23 })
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
	if TUTORIAL == FIRST then
		-- sits on the note's top right corner, clear of the title and the tape
		Ui.key({ Name = "Skip", Parent = holder, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, 6), Size = if pocket then UDim2.fromOffset(64, 40) else UDim2.fromOffset(84, 40), text = "SKIP", textSize = if pocket then 14 else 18, font = F.key, ZIndex = 24, onClick = function()
			if callbacks.skipTutorial then
				callbacks.skipTutorial()
			end
		end })
	end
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

function HUD.showStone()
	if HUD.settled() and L.shop and not L.shop.open and not Lobby.watch then
		L.shop.show(Config.TIME_STONE.id)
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
		ring.Visible = false
		hideArrow()
	end
end

-- Taking the better scissors a partner bought is taking the scissors.
local function slotOf(key: string): string
	return if string.sub(key, 1, 5) == "grab:" then "grab " .. (Config.TOOL_KEY[string.sub(key, 6)] or "") else key
end

local function goTo(step: number)
	tutorial.step = step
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
	name = slotOf(name)
	if not tutorial.active then
		return
	end
	-- Doing a later step's work skips the notes before it. Walking about proves nothing about the steps it jumps over.
	local at = tutorial.step
	if name ~= "walk" then
		for i = tutorial.step, #TUTORIAL do
			if slotOf(TUTORIAL[i].key) == name then
				at = i
				break
			end
		end
	end
	local step = TUTORIAL[at]
	if step and slotOf(step.key) == name and not (step.kind and at == tutorial.step) then
		goTo(if step.kind then at else at + 1) -- a job's note waits for the job itself (tutorialProgress)
	end
end

local function startTutorial(steps: any?)
	TUTORIAL = steps or FIRST
	tutorial.active, tutorial.step, tutorial.shownAt, tutorial.pending = true, 1, os.clock(), false
	noteFor(1)
	applyDim()
end

-- Tilly is done (or skipped): the lessons do not follow the player onto real customers
function HUD.endTutorial()
	if tutorial.active then
		tutorial.active, tutorial.step = false, #TUTORIAL + 1
		noteFor(tutorial.step)
		applyDim()
	end
end

-- The lesson follows the ticket. Config.LESSON lets somebody finish early without prompting them to.
local function tutorialProgress(ctx)
	local later = tutorial.later
	if later and ctx.view and ctx.order and ctx.view == later.view then
		local cut, now = Orders.score(ctx.view.state, ctx.order, 0).steps[1].score, os.clock()
		if not later.from then
			later.from, later.best, later.at = cut, cut, now
		elseif cut > later.best then
			later.best, later.at = cut, now
		end
		-- a cut that never reaches 75 still gets it: once it has clearly gone somewhere and then stopped for a while
		if later.best > later.from and (cut >= 75 or later.best - later.from >= 20 and now - later.at > 12) then
			tutorial.later = nil
			startTutorial(later.steps)
		end
	end
	local s = tutorial.active and TUTORIAL[tutorial.step]
	if s and s.kind and ctx.view and ctx.order then
		local best = -1 -- (no such job on this ticket: the note stays until the bell)
		for _, st in Orders.score(ctx.view.state, ctx.order, 0).steps do
			if st.kind == s.kind then
				best = math.max(best, st.score)
			end
		end
		if best >= Orders.DONE then
			goTo(tutorial.step + 1)
		end
	end
	if not (tutorial.active and TUTORIAL == FIRST and ctx.view and ctx.order and ctx.order.tutorial) or tutorial.step >= #FIRST then
		return
	end
	if L.allDone then
		goTo(#FIRST)
	end
end

-- The tool a lesson asks to grab.
local function lessonTool(): string?
	local s = tutorial.active and TUTORIAL[tutorial.step]
	return if s and string.sub(s.key, 1, 5) == "grab:" then Config.rung(string.sub(s.key, 6), Orders.kit) else nil
end

-- The tool to take next: client/Station looks over to its bench.
function HUD.nextTool(): string?
	return lessonTool() or (cur.info and L.nextTool)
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
	return need
end

-- Viewport-pixel centre of a HUD object.
-- GUI space -> viewport pixels: the HUD's own AbsolutePosition is (0, -inset), so subtract it (adding put rings 2x inset too high)
local function screenCentre(obj: GuiObject): Vector2
	return obj.AbsolutePosition - overlay.AbsolutePosition + obj.AbsoluteSize / 2
end

-- Where the marker ring goes for this step, in viewport pixels, and its size when not the usual one.
local function tutorialTarget(ctx): (Vector2?, UDim2?)
	local s = TUTORIAL[tutorial.step]
	if not s then
		return nil
	end
	local cam = workspace.CurrentCamera
	local function world(p: Vector3): Vector2?
		local v, on = cam:WorldToViewportPoint(p)
		return if on then Vector2.new(v.X, v.Y) else nil
	end
	local lesson = lessonTool()
	if lesson then
		if CameraRig.view() ~= "front" then
			return world(Config.toolCFrame(ctx.chair or 1, lesson).Position)
		end
		local tile = L.panel and L.panel.shown() and L.panel.tiles[lesson]
		local button = if isTouch then TouchKeys.button elseif tile then tile.button else L.station and L.station.button
		return if button then screenCentre(button) else nil, button and UDim2.fromOffset(button.AbsoluteSize.X * 1.7, button.AbsoluteSize.Y * 1.7)
	elseif (s.key == "cut" or s.key == "walk" or s.key == "check") and ctx.view then
		return world(ctx.view:headPosition() + Vector3.new(0, if s.key == "cut" then 1 else 0.4, 0)) -- cut: ring the hair, not the brow
	elseif s.key == "boop" and ctx.view then
		return world(ctx.view:headPosition() - Vector3.new(0, 0.15, 0) + ctx.view.cf.LookVector), UDim2.fromOffset(110 * uiScale, 110 * uiScale)
	elseif s.key == "sweep" and ctx.view then
		return world(ctx.view:headPosition() - Vector3.new(0, 1.7, 0))
	elseif s.key == "finish" and L.bell and L.bell.Visible then
		return screenCentre(L.bell)
	end
	return nil
end

local function placeArrow(from: Vector2, to: Vector2)
	local d = to - from
	if d.Magnitude < 140 * uiScale then
		hideArrow()
		return
	end
	local dir = d.Unit
	local tip = to - dir * 90 * uiScale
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
		ring.Visible = false
		hideArrow()
		return
	end
	local target, size = tutorialTarget(ctx)
	ring.Visible = target ~= nil
	if not target then
		hideArrow()
		tutorial.target = nil
		return
	end
	ring.Position = UDim2.fromOffset(target.X, target.Y)
	ring.Size = size or if pocket then UDim2.fromOffset(80, 68) else UDim2.fromOffset(240 * uiScale, 160 * uiScale)
	ringStroke.Thickness = if pocket then 4 else 9 * uiScale
	if tutorial.target ~= tutorial.step then
		tutorial.target = tutorial.step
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
	local n = L.note and L.note.holder
	if n then
		local top = n.AbsolutePosition - overlay.AbsolutePosition + Vector2.new(n.AbsoluteSize.X / 2, 0)
		local from = if target.Y < top.Y then top else top + Vector2.new(0, n.AbsoluteSize.Y) -- leave from the side facing the target
		placeArrow(from, target)
	end
end

----------------------------------------------------------------------------------------------------
-- Building blocks of the play screen

-- Guard card: the guard, big. set(selected, need): the one on the clippers stands up and says IN USE; the one the hair needs, if that
-- is another, pulses in a yellow ring and says TAKE. One that is both has a teal ring; the rest are dimmed.
local function guardCard(parent: Instance, i: number, w: number, h: number, pos: UDim2)
	local holder = Ui.new("TextButton", {
		Name = "Guard" .. i, Parent = parent, Size = UDim2.fromOffset(w, h + 10), Position = pos, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5,
	})
	local face = Ui.frame({ Parent = holder, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(w, h), ZIndex = 6 })
	Ui.guard(face, i, w, h, nil, 7)
	local scale = Ui.scaleOf(face)
	local gap = if h > 70 then 7 else 5
	local halo = Ui.frame({ Name = "Need", Parent = face, Position = UDim2.fromOffset(-gap, -gap), Size = UDim2.new(1, 2 * gap, 1, 2 * gap), BackgroundColor3 = C.ink, Visible = false, ZIndex = 6 }, { Ui.corner(math.floor(w * 0.18) + gap) })
	local edge = Ui.stroke(gap)
	edge.Parent = halo
	local ring = TweenService:Create(edge, TweenInfo.new(0.4, Ui.SINE, Enum.EasingDirection.InOut, -1, true), { Thickness = gap * 1.8 })
	local shade = Ui.frame({ Name = "Shade", Parent = face, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 10 }, { Ui.corner(math.floor(w * 0.18)) })
	local big = h > 70
	local tag = Ui.text({
		Name = "Tag", Parent = face, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, if big then 24 else 17), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0, FontFace = F.key, TextSize = if big then 16 else 11, Text = "", Visible = false, ZIndex = 12,
	}, { Ui.corner(6), Ui.pad(if big then 8 else 4, 0) })
	Ui.stroke(if big then 3 else 2).Parent = tag
	local card = { holder = holder, selected = false, state = nil }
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
	function api.set(sel: number)
		if sel == api.sel then
			return
		end
		api.sel = sel
		for i, s in sw do
			local on = i == sel
			s.stroke.Color = if on then C.paper else C.ink
			s.stroke.Thickness = if on then 4 else 2
			Ui.tw(s.frame, 0.12, { Position = s.x - UDim2.fromOffset(0, if on then 8 else 0) }, Ui.BACK)
		end
		name.Text = Orders.MAKEUP[sel] and Orders.MAKEUP[sel].name or ""
	end
	return api
end

-- Ticket rail chip (one per chair). Clicking goes straight to that chair.
local function railChip(parent: Instance, i: number, small: boolean, pos: UDim2, w: number)
	local h = if small then 44 else 78
	local btn = Ui.new("TextButton", { Name = "Chair" .. i, Parent = parent, Size = UDim2.fromOffset(w, h), Position = pos, AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 3 })
	local _, face = Ui.card({ Parent = btn, Size = UDim2.fromScale(1, 1), corner = 4, stroke = 3, shadow = if small then 3 else 5, ZIndex = 3 })
	local stroke = face:FindFirstChildOfClass("UIStroke")
	Ui.frame({ Parent = btn, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(if small then 0.3 else 0.5, 0, 0, if small then -3 else 0), Size = UDim2.fromOffset(if small then 14 else 22, if small then 12 else 20), BackgroundColor3 = C.cuff, ZIndex = 9 }, { Ui.corner(5), Ui.stroke(2) })
	local chairLbl = Ui.text({ Parent = face, Position = UDim2.fromOffset(if small then 5 else 14, if small then 4 else 10), Size = UDim2.fromOffset(100, if small then 12 else 18), Text = "CHAIR " .. i, FontFace = F.till, TextSize = if small then 12 else 16, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	local name = Ui.text({ Parent = face, Position = UDim2.fromOffset(if small then 5 else 14, if small then 16 else 30), Size = UDim2.new(1, if small then -8 else -24, 0, if small then 18 else 34), Text = "", TextSize = if small then 15 else 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	-- their timer, in the colour of its zone (on a big chip it stops short of the YOU badge)
	local barW, barH = if small then -6 else -46, if small then 6 else 9
	local bar = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, if small then 3 else 14, 1, if small then -3 else -6), Size = UDim2.new(1, barW, 0, barH), BackgroundColor3 = Ui.ZONE.green, ZIndex = 5 }, { Ui.corner(3) })
	local bs = if small then 18 else 40
	local badge = Ui.frame({ Parent = btn, AnchorPoint = Vector2.new(0.5, 0.5), Position = if small then UDim2.new(1, -4, 0, 2) else UDim2.new(1, -6, 1, -6), Size = UDim2.fromOffset(bs, bs), BackgroundColor3 = C.glove, ZIndex = 10, Visible = false }, {
		Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2),
	})
	if not small then -- on a small chip the lilac dot says it
		Ui.text({ Parent = badge, Size = UDim2.fromScale(1, 1), Text = "YOU", FontFace = F.key, TextSize = 14, ZIndex = 11 })
	end
	local chip = { button = btn, current = nil }
	function chip.set(info, mood, current: boolean)
		local open = info == nil
		face.BackgroundTransparency = if open then 0.55 else 0
		chairLbl.Visible = not open
		name.AutoLocalize = open
		name.Text = if open then (if small then "open" else "chair " .. i .. ": open") else Ui.short(info.order and info.order.name)
		name.TextColor3 = if open then C.muted else C.ink
		local frac = math.clamp(mood and mood.patience or 1, 0, 1)
		bar.Visible = not open
		bar.Size = UDim2.new(math.max(frac, 0.08), barW * frac, 0, barH) -- (empty: a red stub)
		bar.BackgroundColor3 = Ui.ZONE[Patience.zone(frac)]
		if current == chip.current then
			return
		end
		chip.current = current
		if stroke then
			Ui.tw(stroke, 0.2, { Thickness = if current then 4 else 3, Color = if current then C.gloveLo else C.ink })
		end
		badge.Visible = current
		if current then
			local s = Ui.scaleOf(badge)
			s.Scale = 0
			Ui.tw(s, 0.25, { Scale = 1 }, Ui.BACK)
		end
	end
	btn.Activated:Connect(function()
		if callbacks.chair then
			callbacks.chair(i)
		end
	end)
	return chip
end

-- Key legend (desktop / gamepad), until it is crossed out: a sticky note with only the keys that do something now.
-- Third field: shown only while holding a tool ("held") or a tool with guards ("guard").
local LEGEND = {
	mouse = { { { "A", "D" }, "walk round" }, { { "W", "S" }, "high / low" }, { { "Q" }, "tools" }, { { "RMB" }, "zoom spot" }, { { "TAB" }, "swap hand" }, { { "H" }, "hold head" }, { { "ALT" }, "signs" }, { { "1-5" }, "guard", "guard" } },
	pad = {
		{ { K.ButtonR2 }, "use" }, { { K.Thumbstick2 }, "walk, high / low" }, { { K.ButtonL1 }, "tools" }, { { K.ButtonL2 }, "zoom spot" }, { { K.ButtonY }, "swap hand" }, { { K.ButtonR1 }, "hold head" },
		{ { K.DPadDown }, "signs" }, { { K.DPadUp }, "fold order" }, { { K.ButtonA }, "hold hair" }, { { K.ButtonL3 }, "hold + flick" },
		{ { K.ButtonSelect }, "finish" }, { { K.ButtonB }, "drop", "held" },
	},
}
local function legend(parent: Instance, pad: boolean)
	local box, face = Ui.note({ Name = "Legend", Parent = parent, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 100, 1, -24), Size = UDim2.fromOffset(384, 0), auto = true, Rotation = -2, ZIndex = 3, tape = 90 })
	Ui.scaleOf(box).Scale = 0.86 -- a long ticket comes down to meet it
	local body = Ui.frame({ Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4 }, { Ui.list(6), Ui.pad(16, 14, 8, 12) })
	Ui.text({ Parent = body, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 26), Text = "cheat sheet", FontFace = F.marker, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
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
			table.insert(extra, { group = group, when = entry[3] })
		end
	end
	if not pad then
		Ui.text({ Parent = body, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 26), Text = "under the chin? aim there, right click", FontFace = F.pen, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	end
	local function show(held: boolean, guard: boolean)
		for _, e in extra do
			e.group.Visible = if e.when == "guard" then guard else held
		end
	end
	show(false, false)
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
	T.combs = Ui.frame({ Name = "Guards", Parent = T.tray, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(284, 60), Visible = false, ZIndex = 3 })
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
local function openRules()
	if L.rules and L.rules.open then
		L.rules.close()
		return
	end
	L.rules = Title.rules({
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
local function tightRail(): boolean
	return not pocket and workspace.CurrentCamera.ViewportSize.X / uiScale < RAIL_FULL
end
local function topY()
	-- keep the slip below the Roblox top bar
	return if pocket then 6 else math.max(96, (GuiService.TopbarInset.Max.Y + 8) / uiScale + 24)
end

-- A desktop guard card or makeup swatch: one click does what its number key does (touch ones: HUD.touchButtons).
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
	end
	if L.cover then
		L.cover.destroy()
	end
	if L.rules then
		L.rules.close()
	end
	L = { title = L.title, pendingSummary = L.pendingSummary } -- a restored closing card may be waiting behind the title
	local root = Ui.frame({ Name = "Paper", Parent = paper, Size = UDim2.fromScale(1, 1) })
	L.root = root

	local mouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local function pickTool(id: string, guard: number?)
		if callbacks.tool then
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
		local k = Ui.key({ Name = name, Parent = root, AnchorPoint = Vector2.new(anchor, 1), Position = UDim2.new(anchor, x, 1, if pocket then -8 else -24), Size = UDim2.fromOffset(w, if pocket then 50 else 68), text = text, textSize = if pocket then 14 else 22, ZIndex = 3, onClick = function()
			Input.fire(name)
		end })
		if cap and not pocket then
			local wide = type(cap) == "string" and #cap > 1 -- TAB, ALT
			Ui.keycap(k.button, cap, if name == "Swap" then UDim2.fromOffset(-9, -9) else UDim2.fromOffset(4, -4), if wide then 52 else 34, Vector2.new(0.5, 0.5), 10)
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
		local swap = stationKey("Swap", if pocket then -102 else -472, if pocket then 76 else 108, "", Input.cap("Swap", "TAB"))
		L.hands = handKey(swap)
		if not pocket then -- (a short window has no room over TAB: ALT and the d-pad still open the row)
			local signs = stationKey("Gesture", -472, 108, "", Input.cap("Gesture", "ALT"))
			signs.button.Position -= UDim2.fromOffset(0, 104)
			Art.on(signs, "thumb", 58, "SIGNS", "Strike a hand sign at your customer.")
		end
	else
		L.hands = T.hands
	end

	L.day = if pocket then { set = function() end, banner = function() end } else Day.strip(root, pocket)
	L.day.set(day)

	-- ticket rail
	local railY = if pocket then 4 else 96
	local tight = tightRail() -- squarer than 16:9: full chips ran under the slip and the SHOP key
	local small = pocket or tight
	local chipW = if pocket then 70 elseif tight then 104 else 186
	local gap = if pocket then 6 elseif tight then 10 else 21
	local n = #Config.CHAIRS
	local railW = n * chipW + (n - 1) * gap + (if small then 16 else 34)
	L.rail = {}
	if not pocket then
		L.rail[1] = Ui.frame({ Parent = root, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, railY), Size = UDim2.fromOffset(railW, 12), BackgroundColor3 = C.steel, ZIndex = 2 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	end
	L.chips = {}
	for i = 1, n do
		local x = (i - (n + 1) / 2) * (chipW + gap)
		L.chips[i] = railChip(L.ticket, i, small, UDim2.new(0.5, x, 0, railY + 8), chipW)
		if pocket then
			L.chips[i].button.ZIndex = 1 -- the slip, tapped open, lies over them
		end
	end
	if not pocket then
		L.rail[2] = Ui.keycap(root, Input.cap("Focus", "C"), UDim2.new(0.5, railW / 2 + 10, 0, railY + 8), 34, nil, 3)
	end
	if not small then
		L.rail[3] = Ui.plate({ Parent = root, Position = UDim2.new(0.5, railW / 2 + 52, 0, railY + 9), Text = if mouse then "next chair" else "pick a chair", ZIndex = 3 })
	end
	-- spectators: an eye and how many, only while there is somebody (HUD.spectators). A phone: after the other chairs' chips
	-- (refreshRail lays them beside the slip). Else past the end of the rail, under its "next chair" hint.
	local eyeH = if pocket then 24 else 32
	L.eye = Ui.frame({
		Name = "Spectators", Parent = root,
		Position = if pocket then UDim2.fromOffset(46 + 82 * (n - 1), 10) else UDim2.new(0.5, railW / 2 + 52, 0, railY + 9 + (if L.rail[3] then 40 else 0)),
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
			L.shop.show()
		end
	end }).button
	L.later = { cashKey, shopKey } -- (applyDim)
	if not pocket then -- the phone wallet uses both lines for cash and the goal. Decorate stays in Pause.
		local decorKey = Ui.key({ Name = "DecorateKey", Parent = wallet, Size = UDim2.fromOffset(124, 40), text = "DECORATE", textSize = 15, variant = "paper", ZIndex = 5, onClick = function()
			require(script.Parent:WaitForChild("HudPause")).decorate(openRules)
		end }).button
		decorKey.LayoutOrder = 0
		table.insert(L.later, decorKey)
	end
	L.pauseKey = Ui.key({ Name = "SettingsKey", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -6, 0, 6) else UDim2.new(1, -36, 0, PadLayout.headerY), Size = icon, round = true, textSize = if pocket then 13 else 18, ZIndex = 4, onClick = function()
		require(script.Parent:WaitForChild("HudPause")).open(openRules)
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

	-- desktop: legend, guard cards and make-up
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
		L.paused = Ui.plate({ Parent = root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 100, 1, -40), Text = "no timer while you learn", Visible = false, ZIndex = 3 })

		local tray = Ui.frame({ Name = "Tray", Parent = root, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(5 * 78 + 4 * 24, 112), ZIndex = 3, Visible = false })
		tray.Active = true -- a click between two cards is not a stroke on the customer behind
		L.tray = tray
		L.cards = {}
		for i = 1, 5 do
			L.cards[i] = guardCard(tray, i, 78, 100, UDim2.fromOffset((i - 1) * 102, 0))
			pickWith(L.cards[i].holder, i)
		end
		L.compact = compact(tray, 40, UDim2.fromScale(0.5, 0.6), Vector2.new(0.5, 0.5), false)
		for i, s in L.compact.buttons do
			pickWith(s.frame, i)
		end
	end

	-- tutorial note anchor
	-- desktop: bottom centre, over the customer's chest (top centre hid the scalp you are told to cut)
	-- pocket: above the combs, a little left of the Tools column (top centre covered the whole face on a phone)
	L.note = { parent = root, pos = if pocket then UDim2.new(0.5, 10, 1, -6) else UDim2.new(0.5, 0, 1, -150), anchor = Vector2.new(0.5, 1), holder = nil }

	if isTouch then
		L.note.skip = Ui.key({ Name = "Skip", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -56, 0, 6),
			Size = UDim2.fromOffset(64, 44), text = "SKIP", textSize = 14, ZIndex = 24, onClick = function()
				if callbacks.skipTutorial then
					callbacks.skipTutorial()
				end
			end }).button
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
		onClose = function() end,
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
	-- alone in the shop there is one chair to think about: "chair 2: open" only covered the customer's hair
	local many = Lobby.many()
	for i, chip in L.chips do
		chip.set(chairInfos[i] or nil, chairMoods[i], cur.chair == i)
		many = many or (chairInfos[i] and true or false) and i ~= cur.chair
	end
	local besideSlip = 46
	for i, chip in L.chips do
		chip.button.Visible = many and not (pocket and i == cur.chair)
		if pocket and chip.button.Visible then -- only the other chairs above the ticket
			chip.button.Position = UDim2.fromOffset(besideSlip, 10)
			besideSlip += 82
		end
	end
	for _, o in L.rail do
		o.Visible = many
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
	if L.title and L.title.open and not HudLobby.up() then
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
				return cur.info.order, cur.info.seed, cur.info.continued
			elseif Orders.wantsTutorial(profile) then -- she comes in when the shift starts, with this seed (Shift)
				return Orders.generate(Random.new(1), { starter = true }, true), 328
			end
			return nil
		end,
		day = function()
			return day
		end,
		onPunch = function()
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
				L.toasts.Parent = L.root
				placeToasts()
				if callbacks.play then
					callbacks.play(go)
				else
					go()
				end
			end
			while not known do
				task.wait(0.1)
			end
			if profile.off then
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
	modalScale.Scale = if newPocket then Phone.paper(safe) else math.min(PadLayout.fit(modalGui, paperScale), vp.X / 1720)
	touchScale.Scale = uiScale
	touchGui.Enabled = isTouch and not (modalOn or decorating)
	touchCluster()
	Ui.floor = if newPocket then 12 else math.ceil(14 / modalScale.Scale)
	local key = tostring(Ui.floor) .. tostring(newPocket) .. tostring(UserInputService.PreferredInput) .. tostring(not newPocket and vp.X / uiScale < RAIL_FULL)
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
	L.pendingSummary, dayOpensAt, revealing = nil, nil, false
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
		if L.title then
			tutorial.pending = true
		else
			startTutorial()
		end
	end
	if first and profile.off == nil and Orders.wantsTutorial(profile) then
		chooseSave() -- on the first visit, go straight to the picker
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
		tutorial.later = nil
	end
	if newVisit and info.order.guide and GUIDES[info.order.guide] and GUIDES[info.order.guide].afterCut then
		tutorial.later = { steps = GUIDES[info.order.guide], view = view }
	elseif newVisit and info.order.guide and GUIDES[info.order.guide] then
		startTutorial(GUIDES[info.order.guide])
	elseif newVisit and tutorial.active and not info.order.tutorial then
		tutorial.active = false -- whoever the lesson was about has left
		noteFor(0)
		applyDim()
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

-- The finished customer turns before the camera: nothing over them. showResult follows.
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
function HUD.update(dt, ctx)
	acc += dt
	local t = os.clock()
	Ui.sway(t)
	local away = CameraRig.view() ~= "front"
	if L.slip then
		if pocket then
			L.ticket.Visible = not Phone.signs and not Phone.door and not away
			L.root.ViewPad.Visible = not Phone.signs
		end
		L.slip.point(ctx.guardHint)
		L.slip.tuck(away) -- out of the way of the bench tools
	end
	if L.panel then
		local visible = if Input.preferred() == Enum.PreferredInput.Gamepad then PadFocus.onHud() else CameraRig.view() == "front"
		L.panel.set(visible, if ctx.held then ctx.held.id else "hands", if ctx.order then L.nextTool else nil, L.needs, ctx.gripping)
	end
	if L.bellScale then -- everything ticked off: the bell is what is left to do
		L.bellScale.Scale = if L.allDone and ctx.order then 1.06 + 0.06 * math.sin(t * 7) else 1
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
				HUD.toast("Do a fair share of the work on a customer to ring for them.")
			end
		end
	end

	-- The empty-hand lesson can stay open while the stylist works on another service.
	local step = tutorial.active and TUTORIAL[tutorial.step]
	local hideLesson = (step and step.key == "pop" and ctx.held ~= nil)
		or (step == bell and not L.allDone) -- the lesson's job is done, the rest of the ticket is not
		or (not pocket and away and CameraRig.view() == "right" and HUD.settled())
	if nh then
		nh.Visible = not hideLesson
	end
	local dots, pores = showDots(ctx), showPores(ctx, dt)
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

	-- the guard for the hair under the clippers, else the one the ticket is at
	local need = if ctx.order then ctx.guardHint or (L.slip and L.slip.guard) else nil
	if L.tray then
		L.tray.Visible = (showGuard or showColor) and not away
		for i, card in L.cards do
			card.holder.Visible = showGuard
			card.set(i == ctx.guard, i == need)
		end
		L.compact.frame.Visible = showColor
		if showColor then
			L.compact.set(ctx.color or 1)
		end
		L.showKeys(held ~= nil, showGuard)
	end
	if isTouch then
		if T.atBench ~= away then
			-- Zoom works on the customer only. Keep swap and drop clear of the last two tier plates.
			T.atBench = away
			T.zoomKey.button.Visible = not away
			Phone.key(T.swapKey.button, if away then 0 else 2, 1)
			Phone.key(T.dropKey.button, if away then 2 else 1, if away then 0 else 1)
		end
		T.combs.Visible = showGuard and not (tutorial.active and TUTORIAL == FIRST) -- Tilly's guard is picked for you
		T.dropKey.button.Visible = held ~= nil or ctx.gripping == true
		T.swapKey.button.Visible = HUD.settled() or ctx.holding == true
		for i, card in T.cards do
			card.set(i == ctx.guard, i == need)
		end
		T.compact.frame.Visible = showColor
		if showColor then
			T.compact.set(ctx.color or 1)
		end
		T.tray.Visible = not away and not Phone.signs and (T.combs.Visible or showColor)
		local width = if showColor then T.compact.frame.Size.X.Offset + 6 else T.combs.Size.X.Offset + 26
		if T.tray.CanvasSize.X.Offset ~= width then
			T.tray.CanvasSize = UDim2.fromOffset(width, 0)
			T.tray.CanvasPosition = Vector2.zero
		end
	end

	if acc < 0.4 then
		return
	end
	acc = 0
	if L.slip then
		L.nextTool, L.allDone = L.slip.tick(ctx)
	end
	refreshRail()
	tutorialProgress(ctx)
	L.needs = ticketTools(ctx)
	updateRing(ctx, hideLesson)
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
		L.pendingSummary, dayOpensAt = nil, nil
		if L.summary then
			L.summary.close()
		end
		if not L.title then
			L.day.banner(info)
		end
	end
	L.day.set(info)
end

-- A partner is ready for the next day: it opens in this many seconds.
function HUD.dayOpening(seconds: number)
	dayOpensAt = os.clock() + seconds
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
	L.summary = Day.card({
		marker = callbacks.marker,
		gui = modal, pocket = pocket, data = summary,
		profile = function()
			return profile
		end,
		opensAt = function()
			return dayOpensAt
		end,
		buy = function(id)
			if callbacks.buy then
				callbacks.buy(id)
			end
		end,
		onDecorate = function()
			require(script.Parent:WaitForChild("HudPause")).decorate(openRules)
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
end

function HUD.gui()
	return gui
end

return HUD
