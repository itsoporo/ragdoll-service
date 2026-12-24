-- HUD: "Paper & Rubber" (design/ui/UI_SPEC.md). Everything you read is the salon's paperwork (slip, till tape,
-- Dymo toasts, catalogue, GLOSSIP cover); everything you press is the lilac glove (rubber keys, the touch glove).
-- Two layouts: Counter (mouse/gamepad, 1920x1080 design px) and Pocket (phone, 844x390 pt), rebuilt on change.
-- Pieces: HudSlip (order slip), HudTools (tool panel), HudShop (catalogue), HudCover (results), HudDay (day strip, closing card), HudTitle (title + house rules), Ui (kit).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Orders = require(Shared:WaitForChild("Orders"))
local State = require(Shared:WaitForChild("CustomerState"))

local Ui = require(script.Parent:WaitForChild("Ui"))
local Slip = require(script.Parent:WaitForChild("HudSlip"))
local ToolPanel = require(script.Parent:WaitForChild("HudTools"))
local ToolWheel = require(script.Parent:WaitForChild("ToolWheel"))
local Shop = require(script.Parent:WaitForChild("HudShop"))
local CashShop = require(script.Parent:WaitForChild("HudCash"))
local Cover = require(script.Parent:WaitForChild("HudCover"))
local Title = require(script.Parent:WaitForChild("HudTitle"))
local Day = require(script.Parent:WaitForChild("HudDay"))
local Input = require(script.Parent:WaitForChild("Input"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Tools = require(script.Parent:WaitForChild("Tools"))

local C, F = Ui.C, Ui.F
local HUD = {}
HUD.settings = { steady = false, volume = 0.8, twoThumb = false, distance = 0.5 } -- distance: init.client keeps it at the camera's

local callbacks = {} -- tool(id), buy(id), settings(s), finish(), chair(i), nextShift(), franchise(), skipTutorial(), play(go): Play pressed, go() = open the salon
function HUD.on(name, fn)
	callbacks[name] = fn
end

local function screen(name: string, order: number, insets: boolean)
	local g = Ui.new("ScreenGui", {
		Name = name, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = order,
		ScreenInsets = if insets then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None, IgnoreGuiInset = not insets,
	})
	return g, Ui.new("UIScale", { Parent = g })
end
local gui, scale = screen("SalonHUD", 1, true)
local touchGui, touchScale = screen("SalonTouch", 2, true)
local overlay = screen("SalonOverlay", 3, false) -- world-projected bits (squeeze meter, tutorial ring), viewport pixels
local modal, modalScale = screen("SalonModal", 6, true)

local profile = { cash = 0, unlocked = {}, stars = 0, served = 0, decor = {} }
local cur = { info = nil, view = nil, before = nil, slipInfo = nil, chair = 1 }
local chairInfos, chairMoods = {}, {}
local L: any = {} -- widgets of the current layout
local unlocked = { starter = true } -- what the room may use (co-op: the partners' unlocks too)
local pocket, isTouch, uiScale = false, false, 1
local day, dayOpensAt = nil, nil -- the running day (server "shift" / "today"); when the next one opens without us

local function isMakeupId(id)
	return id == "lipstick" or id == "blush" or id == "shadow"
end

----------------------------------------------------------------------------------------------------
-- Toasts: Dymo label tape, newest on top, max 3, 3.2 s each.
local toastN = 0
local TAGS_CLEAR = 1400 -- UI units of width under which the right hand tag would sit on the bell
local RAIL_FULL = 1660 -- slip 470 + the full rail with its key + till 340
local ERROR_WORDS = { "can't", "couldn't", "try again", "no customer", "closed", "need $", "first", "unknown", "slap" }
function HUD.toast(text: string, kind: string?)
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
	for _, c in list:GetChildren() do
		if c:GetAttribute("text") == text then
			c:Destroy() -- the same line twice (three slaps in a row) is one label, not a stack
		end
	end
	toastN -= 1
	local h = if pocket then 26 else 40
	local shown = text
	if pocket and #text > 34 then -- two short lines: one long one covered the ticket and the till
		local cut = string.find(text, " ", #text // 2, true)
		if cut then
			shown, h = string.sub(text, 1, cut - 1) .. "\n" .. string.sub(text, cut + 1), 42
		end
	end
	local slot = Ui.frame({ Parent = list, LayoutOrder = toastN, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X })
	slot:SetAttribute("text", text)
	local strip, label = Ui.dymo(slot, shown, h, if pocket then 13 else 20, if kind == "error" then C.stamp else C.ink)
	strip.Position = UDim2.fromOffset(-20, 0)
	strip.BackgroundTransparency = 1
	label.TextTransparency = 1
	Ui.tw(strip, 0.18, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0 })
	Ui.tw(label, 0.18, { TextTransparency = 0 })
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
	if #frames > 3 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		frames[1]:Destroy() -- the oldest (highest LayoutOrder) goes
	end
	task.delay(3.2, function()
		if slot.Parent then
			Ui.tw(strip, 0.3, { Position = UDim2.fromOffset(0, -10), BackgroundTransparency = 1 }, Ui.QUAD, Ui.IN)
			Ui.tw(label, 0.3, { TextTransparency = 1 }, Ui.QUAD, Ui.IN)
			task.wait(0.3)
			slot:Destroy()
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Squeeze meter (pimple): follows the hand, lives in the viewport-pixel overlay.
local meter: any = {}
do
	local holder = Ui.frame({ Name = "Squeeze", Parent = overlay, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(56, 260), Visible = false })
	local cap = Ui.frame({ Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.paper, ZIndex = 2 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local inner = Ui.frame({ Parent = cap, Position = UDim2.fromOffset(7, 8), Size = UDim2.new(1, -14, 1, -16), ZIndex = 2 })
	meter.fill = Ui.frame({ Parent = inner, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = C.note, ZIndex = 3 }, { Ui.corner(UDim.new(0.5, 0)) })
	Ui.frame({ Parent = inner, Size = UDim2.fromScale(1, 0.08), BackgroundColor3 = C.sore, ZIndex = 4 }, { Ui.corner(8) })
	meter.zone = Ui.frame({ Parent = inner, Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = C.teal, BackgroundTransparency = 0.45, ZIndex = 5 }, { Ui.corner(8), Ui.stroke(3, C.tealLo) })
	meter.needle = Ui.frame({ Parent = holder, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 22, 0, 12), BackgroundColor3 = C.ink, ZIndex = 8 }, { Ui.corner(6) })
	Ui.text({ Parent = holder, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(120, 26), Text = "SQUEEZE", FontFace = F.print, TextSize = 20, TextColor3 = C.paper, ZIndex = 9 }, { Ui.outline(2) })
	Ui.text({ Parent = holder, Position = UDim2.new(1, 8, 0, 4), Size = UDim2.fromOffset(80, 24), Text = "OUCH", FontFace = F.marker, TextSize = 18, TextColor3 = C.sore, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, { Ui.outline(2) })
	meter.pop = Ui.text({ Parent = holder, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 8, 0.5, 0), Size = UDim2.fromOffset(80, 28), Text = "POP!", FontFace = F.marker, TextSize = 22, TextColor3 = C.paper, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9 }, { Ui.outline(2) })
	meter.holder = holder
	meter.scale = Ui.scaleOf(holder)
	meter.inside = false
	meter.shown = false
end

function HUD.meter(p: number?, lo: number?, hi: number?)
	if p == nil then
		if meter.shown then
			meter.shown = false
			if meter.inside then -- popped: a little bump, then hide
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
	if not meter.shown then
		meter.shown = true
		meter.holder.Visible = true
		meter.scale.Scale = uiScale * 0.6
		Ui.tw(meter.scale, 0.2, { Scale = uiScale }, Ui.BACK)
	end
	local vp = workspace.CurrentCamera.ViewportSize
	local x = math.clamp(Input.aim.X + 150 * uiScale, 60 * uiScale, vp.X - 90 * uiScale)
	meter.holder.Position = UDim2.fromOffset(x, vp.Y * 0.5)
	local pc = math.clamp(p, 0, 1)
	meter.fill.Size = UDim2.fromScale(1, pc)
	meter.zone.Position = UDim2.fromScale(0, 1 - zhi)
	meter.zone.Size = UDim2.fromScale(1, zhi - zlo)
	meter.pop.Position = UDim2.new(1, 8, 1 - (zlo + zhi) / 2, 0)
	meter.needle.Position = UDim2.fromScale(0.5, 1 - (8 + pc * 244) / 260)
	meter.inside = pc >= zlo and pc <= zhi
	meter.needle.BackgroundColor3 = if meter.inside then C.tealLo else C.ink
	meter.holder.Rotation = if meter.inside then 2 * math.sin(os.clock() * 2 * math.pi / 0.1) else 0
end

-- What is still in the skin: rides above the hand while a hand tool that takes it out is held.
local dotsLeft = Ui.text({ Name = "DotsLeft", Parent = overlay, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(220, 34), FontFace = F.marker, TextSize = 26, TextColor3 = C.paper, Visible = false, ZIndex = 9 }, { Ui.outline(2) })
local dotsScale = Ui.scaleOf(dotsLeft)
local function showDots(ctx)
	local on = ctx.view and ctx.held and (ctx.held.id == "cream" or ctx.held.id == "extractor") and CameraRig.view() == "front"
	local n = if on then State.plugsLeft(ctx.view.state) else 0
	dotsLeft.Visible = n > 0
	if n > 0 then
		dotsLeft.Text = n .. (if n == 1 then " dot left" else " dots left")
		dotsLeft.Position = UDim2.fromOffset(Input.aim.X, Input.aim.Y - 90 * uiScale)
		dotsScale.Scale = uiScale
	end
end

-- The vacuum's count sits where the toasts start: they move down under it.
local porePanel = require(script.Parent:WaitForChild("HudPores")).new(overlay)
local toastDrop = 0
local function showPores(ctx, dt: number)
	local h = porePanel.update(ctx, dt, uiScale, pocket)
	if L.toasts and h ~= toastDrop then
		toastDrop = h
		L.toasts.Position = UDim2.new(0.5, 0, 0, (if pocket then 60 else 200) + h / uiScale)
	end
end

----------------------------------------------------------------------------------------------------
-- Tutorial (first customer): sticky note, marker ring + arrow, dimmed paper.
local FIRST = {
	{ key = "grab:safetyscissors", title = "Grab the scissors!", text = "Click them on the right, or press " .. Config.TOOL_KEY.safetyscissors .. ".", touch = "Tap Tools, then the Safety Scissors.", mouse = true },
	{ key = "cut", title = "Snip snip!", text = "Hold the left mouse button on the glowing red hair and move over it.", touch = "Rub your finger over the glowing red hair!", mouse = true },
	{ key = "spin", title = "Spin the chair!", text = "Q / E spins the chair to reach the back.", touch = "Spin the chair to reach the back.", keys = { "Q", "E" }, glove = "SPIN" },
	{ key = "check", title = "Match the goal!", text = "Match the GOAL picture on the slip. Hair that glows red is still too long.", touch = "Match the GOAL picture. Red hair is still too long." },
	{ key = "grab:hairbrush", title = "Hair everywhere!", text = "Grab the brush: click it on the right, or press " .. Config.TOOL_KEY.hairbrush .. ".", touch = "Tap Tools, then the Brush.", mouse = true },
	{ key = "sweep", title = "Brush them off!", text = "Hold and rub over the hair on their clothes. Q / E spins them for the rest.", touch = "Rub the hair off their clothes. SPIN for the rest.", mouse = true },
	{ key = "finish", title = "Ring the bell!", text = "Happy with it? Press F (or ring DONE!) to reveal.", touch = "Happy? Tap DONE! to reveal.", keys = { "F" }, glove = "DONE!" },
}
-- First use of something you just bought (order.guide): same notes, no dimming. Hair styles need no lesson.
local function pickStep(id: string, name: string)
	return { key = "grab:" .. id, title = "New: " .. name .. "!", text = "Click the " .. name .. " on the right, or press " .. Config.TOOL_KEY[id] .. ".", touch = "Tap Tools and pick the " .. name .. ".", keys = { Config.TOOL_KEY[id] } }
end
local bell = { key = "finish", title = "Ring the bell!", text = "All ticked off? Press F.", touch = "All ticked off? Tap DONE!", keys = { "F" }, glove = "DONE!" }
local function useStep(key: string, title: string, text: string)
	return { key = key, title = title, text = text, touch = text, mouse = true }
end
local function mop(id: string, name: string, title: string, text: string) -- something has to be cut off before it can be swept off
	return { useStep("cut", "Cut first!", "Some hair has to land on their clothes."), pickStep(id, name), useStep("sweep", title, text), bell }
end
local GUIDES = {
	kitchen = { pickStep("scissors", "Kitchen Scissors"), useStep("cut", "Snip!", "Hold and move over the hair. Bigger bites than the old ones!"), bell },
	handtrim = { pickStep("handtrimmer", "Hand Trimmer"), useStep("cut", "Squeeze!", "Hold and move: every squeeze cuts down to the guard (1-5)."), bell },
	clippers = { pickStep("clippers", "Electric Clippers"), useStep("cut", "Bzzzz!", "Hold and sweep over the hair. 1-5 changes the guard."), bell },
	fan = mop("fan", "Hand Fan", "Waft it off!", "Hold the fan over the hair on their clothes."),
	leafblower = mop("leafblower", "Leaf Blower", "Full blast!", "Hold it on their clothes. Mind the face. Or don't."),
	airblower = mop("airblower", "Pressure Blower", "Pssst... BANG!", "Hold to charge it, let go to fire."),
	clay = { pickStep("maskbrush", "Clay Mask"), useStep("mask", "Paint it on!", "Cover the dots, then let it dry pale."), useStep("peel", "Peel!", "Put it down. Pinch an edge and pull slowly: the dots come along."), bell },
	tweezers = { pickStep("extractor", "Tweezers"), useStep("vac", "Pluck!", "Hold them on the dots, all over the nose and beside it."), bell },
	skinvac = { pickStep("suction", "Skin Vacuum"), useStep("vac", "Sweep!", "Rub the nozzle over the nose and cheeks. Clear a layer and the next one comes up!"), bell },
	wash = { pickStep("foam", "Foam"), useStep("wash", "Lather up!", "Hold and rub the whole face. Skip the eyes!"), pickStep("rinse", "Rinse Bottle"), useStep("rinse", "Rinse it off!", "Sweep the water over the foam."), bell },
	pores = { pickStep("cream", "Face Cream"), useStep("vac", "Rub it in!", "Cream the nose, and keep rubbing until the dots are gone."), bell },
	pimples = { useStep("pop", "Pop it!", "Empty hands: hold on a pimple and ease off to stay in the green."), bell },
	mask = { pickStep("maskbrush", "Clay Mask"), useStep("mask", "Paint the mask!", "Cover the whole face, then let it dry pale."), useStep("peel", "Peel!", "Drop the brush. Pinch an edge and pull slowly."), bell },
	teeth = { pickStep("toothbrush", "Toothbrush"), useStep("brush", "Scrub!", "Rub back and forth across the teeth."), bell },
	massage = { useStep("massage", "Head rub!", "Empty hands: slow circles on the hair."), bell },
	makeup = { pickStep("lipstick", "Lipstick"), useStep("makeup", "Colour it in!", "Fill the striped area."), bell },
	brows = { pickStep("trimmer", "Brow Trimmer"), useStep("brow", "Slit it!", "Pull straight across the brow where it is red."), bell },
	thirst = { pickStep("cup", "Water Cup"), useStep("water", "Glug glug!", "Hold at the mouth to tip it. Slowly!"), bell },
}
local SWEEP = 5 -- step of FIRST: from here on tutorialProgress turns the pages
local TUTORIAL: any = FIRST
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

local function noteFor(step)
	local n = L.note
	if not n then
		return
	end
	local s = TUTORIAL[step]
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
	local w = if pocket then 206 else 440
	local holder, face = Ui.note({
		Parent = n.parent, Size = UDim2.fromOffset(w, 0), Position = n.pos, AnchorPoint = n.anchor or Vector2.new(0.5, 0), auto = true, Rotation = -2, ZIndex = 20, tape = if pocket then 60 else 90,
	})
	local body = Ui.frame({ Parent = face, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 21 }, { Ui.list(if pocket then 2 else 6), Ui.pad(if pocket then 12 else 22) })
	Ui.text({ Parent = body, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, if pocket then 26 else 46), Text = s.title, FontFace = F.marker, TextSize = if pocket then 22 else 40, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
	Ui.text({
		Parent = body, LayoutOrder = 2, Size = UDim2.new(1, if pocket then -70 else -80, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = if isTouch then s.touch else s.text,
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
	Ui.text({ Parent = foot, Position = UDim2.fromOffset(#TUTORIAL * (d + 6) + 10, 0), Size = UDim2.fromOffset(120, if pocket then 20 else 30), Text = string.format("step %d of %d", step, #TUTORIAL), TextSize = if pocket then 13 else 18, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23 })
	-- input picture: mouse with the LMB in glove, keycaps, or the glove part to press
	if isTouch then
		if s.glove then
			local k = Ui.key({ Parent = face, Size = UDim2.fromOffset(62, 46), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), text = s.glove, textSize = 13, font = F.key, ZIndex = 24, silent = true })
			k.button.Active = false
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

local function applyDim()
	local on = tutorial.active and TUTORIAL == FIRST and cur.info ~= nil and cur.info.order.tutorial == true
	if L.tillDim then
		L.tillDim.BackgroundTransparency = if on then 0.45 else 1
	end
	if L.legend then
		L.legend.Visible = not on
	end
	if L.paused then
		L.paused.Visible = on
	end
	if not tutorial.active then
		ring.Visible = false
		hideArrow()
	end
end

-- Taking the better scissors a partner bought is taking the scissors.
local function slotOf(key: string): string
	return if string.sub(key, 1, 5) == "grab:" then "grab " .. (Config.TOOL_KEY[string.sub(key, 6)] or "") else key
end

function HUD.event(name: string)
	name = slotOf(name)
	if not tutorial.active or (TUTORIAL == FIRST and (name == "sweep" or name == slotOf(FIRST[SWEEP].key))) then
		return
	end
	-- Doing a later step's work skips the notes before it. Spinning proves nothing about the steps it jumps over.
	local at = tutorial.step
	if name ~= "spin" then
		for i = tutorial.step, #TUTORIAL do
			if slotOf(TUTORIAL[i].key) == name then
				at = i
				break
			end
		end
	end
	local step = TUTORIAL[at]
	if step and slotOf(step.key) == name then
		tutorial.step = at + 1
		tutorial.shownAt = os.clock()
		if not TUTORIAL[tutorial.step] then
			tutorial.active = false
		end
		noteFor(tutorial.step)
		applyDim()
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

-- The cut is good enough to ring (Shift TUTORIAL_DONE): skip whatever lessons are left, on to the brush and then the bell.
local function tutorialProgress(ctx)
	if not (tutorial.active and TUTORIAL == FIRST and ctx.view and ctx.order and ctx.order.tutorial) or tutorial.step < 2 or tutorial.step >= #FIRST then
		return
	end
	local steps = Orders.score(ctx.view.state, ctx.order, 0).steps
	if steps[1].score < 75 then
		return
	end
	local to = if steps[2].score >= Orders.DONE then #FIRST elseif ctx.held and State.SWEEP[ctx.held.id] then SWEEP + 1 else SWEEP
	if to ~= tutorial.step then
		tutorial.step = to
		noteFor(to)
		applyDim()
	end
end

-- Viewport-pixel centre of a HUD object.
-- GUI space -> viewport pixels: the HUD's own AbsolutePosition is (0, -inset), so subtract it (adding put rings 2x inset too high)
local function screenCentre(obj: GuiObject): Vector2
	return obj.AbsolutePosition - gui.AbsolutePosition + obj.AbsoluteSize / 2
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
	if string.sub(s.key, 1, 5) == "grab:" then
		local id = Config.rung(string.sub(s.key, 6), Orders.kit)
		local tile = L.panel and L.panel.tiles[id]
		local button = if isTouch then ToolWheel.button elseif tile then tile.button else nil
		if button and (isTouch or L.panel.shown()) then
			return screenCentre(button), UDim2.fromOffset(button.AbsoluteSize.X * 1.7, button.AbsoluteSize.Y * 1.7)
		end
		return world(Config.toolCFrame(ctx.chair or 1, id).Position)
	elseif (s.key == "cut" or s.key == "spin" or s.key == "check") and ctx.view then
		return world(ctx.view:headPosition() + Vector3.new(0, if s.key == "cut" then 1 else 0.4, 0)) -- cut: ring the hair, not the brow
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

local function updateRing(ctx)
	if not tutorial.active then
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
	ring.Size = size or UDim2.fromOffset(240 * uiScale, 160 * uiScale)
	ringStroke.Thickness = 9 * uiScale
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
		local top = n.AbsolutePosition - gui.AbsolutePosition + Vector2.new(n.AbsoluteSize.X / 2, 0)
		local from = if target.Y < top.Y then top else top + Vector2.new(0, n.AbsoluteSize.Y) -- leave from the side facing the target
		placeArrow(from, target)
	end
end

----------------------------------------------------------------------------------------------------
-- Building blocks of the play screen

-- Hand tag: whose hand, and what it holds. The working hand is a lilac chip on paper, the parked one a dark plate.
-- Grows outwards from the tool tray.
local function handTag(parent: Instance, letter: string, pos: UDim2)
	local left = letter == "L"
	local chip = Ui.frame({ Name = "Hand" .. letter, Parent = parent, AnchorPoint = Vector2.new(if left then 1 else 0, 1), Position = pos, Size = UDim2.fromOffset(0, 46), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.ink, ZIndex = 4 }, {
		Ui.corner(UDim.new(0.5, 0)), Ui.list(8, true), Ui.pad(6, 0, 16, 0),
	})
	local stroke = Ui.stroke(3)
	stroke.Parent = chip
	local ball = Ui.frame({ Parent = chip, LayoutOrder = 1, Size = UDim2.fromOffset(34, 34), BackgroundColor3 = C.dim, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(2) })
	Ui.text({ Parent = ball, Size = UDim2.fromScale(1, 1), Text = letter, FontFace = F.key, TextSize = 20, ZIndex = 6 })
	local label = Ui.text({ Parent = chip, LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "free", FontFace = F.key, TextSize = 17, ZIndex = 5 })
	local pop = Ui.scaleOf(chip)
	local tag: any = { active = nil }
	function tag.set(active: boolean, tool: string?, animate: boolean)
		label.Text = tool or "free"
		if active == tag.active then
			return
		end
		tag.active = active
		chip.BackgroundColor3 = if active then C.paper else C.ink
		chip.BackgroundTransparency = if active then 0 else 0.15
		ball.BackgroundColor3 = if active then C.glove else C.dim
		label.TextColor3 = if active then C.ink else C.paper
		stroke.Transparency = if active then 0 else 1
		if animate and active then
			pop.Scale = 0.85
			Ui.tw(pop, 0.2, { Scale = 1 }, Ui.BACK)
		end
	end
	return tag
end

-- Guard card: a comb whose tooth length is the guard length.
local function guardCard(parent: Instance, i: number, w: number, h: number, pos: UDim2)
	local holder = Ui.new("TextButton", {
		Name = "Guard" .. i, Parent = parent, Size = UDim2.fromOffset(w, h + 10), Position = pos, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5,
	})
	local base = Ui.frame({ Parent = holder, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.gloveLo, ZIndex = 5, Visible = false }, { Ui.corner(10), Ui.stroke(3) })
	local edge = Ui.stroke(3)
	local face = Ui.frame({ Parent = holder, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.paper, ZIndex = 6 }, { Ui.corner(10), edge })
	local spine = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, h * 0.14), Size = UDim2.fromOffset(w * 0.6, 5), BackgroundColor3 = C.ink, ZIndex = 8 }, { Ui.corner(2) })
	local tooth = (6 + Config.GUARDS[i] * 40) * 0.62 * (h / 76)
	for t = 1, 6 do
		Ui.frame({ Parent = spine, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.04 + (t - 1) * 0.184, 0, 0, 3), Size = UDim2.fromOffset(3, tooth), BackgroundColor3 = C.ink, ZIndex = 8 })
	end
	local label = Ui.text({ Parent = face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 20), Text = "#" .. i, FontFace = F.key, TextSize = if h < 70 then 15 else 18, ZIndex = 8 })
	local card = { holder = holder, selected = false }
	local over = false
	local function lift()
		Ui.tw(face, 0.12, { Position = UDim2.fromOffset(0, if card.selected then 0 elseif over then 5 else 10) }, Ui.BACK)
	end
	for signal, on in { MouseEnter = true, MouseLeave = false } do
		holder[signal]:Connect(function()
			over = on
			lift()
		end)
	end
	function card.set(selected: boolean, hint: boolean)
		edge.Color, edge.Thickness = if hint then C.cuff else C.ink, if hint then 5 else 3 -- the guard that fits the hair under the cursor
		if selected == card.selected then
			return
		end
		card.selected = selected
		base.Visible = selected
		face.BackgroundColor3 = if selected then C.glove else C.paper
		lift()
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
	local name = Ui.text({ Parent = pan, AnchorPoint = Vector2.new(0.5, 0), Position = if touch then UDim2.new(0.5, 0, 0, -26) else UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(200, 26), Text = "", TextSize = 18, TextColor3 = if touch then C.paper else C.ink, ZIndex = 6 }, { if touch then Ui.outline(2) else nil :: any })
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
	local name = Ui.text({ Parent = face, Position = UDim2.fromOffset(if small then 5 else 14, if small then 16 else 30), Size = UDim2.new(1, if small then -8 else -70, 0, if small then 18 else 34), Text = "", TextSize = if small then 15 else 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	local candle, bar
	if small then
		bar = Ui.frame({ Parent = face, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 3, 1, -3), Size = UDim2.new(1, -6, 0, 5), BackgroundColor3 = C.star, ZIndex = 5 }, { Ui.corner(2) })
	else
		candle = Ui.candle(face, 14, 52, UDim2.new(1, -40, 0, 12), Vector2.new(0.5, 0), 5)
	end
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
		name.Text = if open then (if small then "open" else "chair " .. i .. ": open") else Ui.short(info.order and info.order.name)
		name.TextColor3 = if open then C.muted else C.ink
		local frac = math.clamp(mood and mood.patience or 1, 0, 1)
		if candle then
			candle.frame.Visible = not open
			candle.set(frac)
		end
		if bar then
			bar.Visible = not open
			bar.Size = UDim2.new(frac, -6, 0, 5)
			bar.BackgroundColor3 = if frac > 0.6 then C.teal elseif frac >= 0.3 then C.star else C.sore
		end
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

-- Key legend (desktop / gamepad): one dark plate, a line on what the hand can do now and only the keys that do something now.
-- Third field: shown only while holding a tool ("held") or a tool with guards ("guard").
local LEGEND = {
	mouse = { { { { "W", "A", "S", "D" }, "walk" }, { { "Q", "E" }, "spin chair" } }, { { { "R" }, "tools" }, { { "TAB" }, "swap hand" }, { { "H" }, "hold head" }, { { "<", ">" }, "benches" } }, { { { "RMB" }, "zoom" }, { { "G" }, "drop", "held" }, { { "1-5" }, "guard", "guard" } } },
	pad = { { { { "RT" }, "use" }, { { "RS" }, "walk" }, { { "LB RB" }, "spin" } }, { { { "R3" }, "tools" }, { { "Y" }, "swap" }, { { "L3" }, "hold head" } }, { { { "VIEW" }, "finish" }, { { "B" }, "drop", "held" }, { { "X" }, "guard", "guard" } } },
}
local function legend(parent: Instance, pad: boolean)
	local box = Ui.frame({ Name = "Legend", Parent = parent, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 36, 1, -20), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, ZIndex = 3 }, {
		Ui.corner(12), Ui.list(10), Ui.pad(16, 12, 16, 16),
	})
	local context = Ui.text({ Parent = box, Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, Text = "", TextSize = 20, TextColor3 = C.paper, RichText = true, ZIndex = 3 })
	local extra = {}
	for r, entries in LEGEND[if pad then "pad" else "mouse"] do
		local line = Ui.frame({ Parent = box, LayoutOrder = r, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), ZIndex = 3 }, { Ui.list(20, true) })
		for i, entry in entries do
			local group = Ui.frame({ Parent = line, LayoutOrder = i, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), ZIndex = 3 }, { Ui.list(6, true) })
			for n, k in entry[1] do
				Ui.keycap(group, k, nil, nil, nil, 3).LayoutOrder = n
			end
			Ui.text({ Parent = group, LayoutOrder = 9, Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, Text = entry[2], TextColor3 = C.paper, ZIndex = 3 })
			if entry[3] then
				table.insert(extra, { group = group, when = entry[3] })
			end
		end
	end
	local function show(held: boolean, guard: boolean)
		for _, e in extra do
			e.group.Visible = if e.when == "guard" then guard else held
		end
	end
	show(false, false)
	return box, context, show
end

local VERB = {
	clippers = "on hair to buzz", handtrimmer = "on hair to squeeze it off", scissors = "on hair to snip", safetyscissors = "on hair to snip", spray = "to spritz", towel = "to pat dry", foam = "to lather",
	rinse = "to rinse", suction = "and sweep over the skin", extractor = "on dots and pimples to pluck", maskbrush = "to paint the mask",
	hairbrush = "and rub hair off the clothes", fan = "to waft hair off the clothes", leafblower = "to blow hair off the clothes", airblower = "to charge, let go to blast",
	cream = "to rub it in", toothbrush = "on teeth to scrub", lipstick = "on lips", blush = "on cheeks", shadow = "on eyelids",
	cup = "at the mouth to give water", trimmer = "across a brow to slit it", browpencil = "on a brow to fill gaps",
}
local function contextLine(held)
	if not held then
		return if L.panel then "pick a tool on the right" else "hold <b>LMB</b> on a tool to grab it"
	end
	return "hold <b>LMB</b> " .. (VERB[held.id] or "to use the " .. string.lower(held.tool and held.tool.name or held.id))
end

----------------------------------------------------------------------------------------------------
-- Touch layer (built once; Input.bindButtons binds its buttons to the InputActions by name)
local touchButtons = {}
local T: any = {}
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
	-- glove cluster, bottom-right: palm USE, thumb SWAP, fingers GUARD / DROP / ZOOM, cuff running off the edge
	T.cuff = Ui.frame({ Parent = root, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -98, 1, -26), Size = UDim2.fromOffset(150, 60), BackgroundColor3 = C.cuff, ZIndex = 2 }, { Ui.corner(18), Ui.stroke(3) })
	T.use = key("Use", "USE", UDim2.fromOffset(140, 112), UDim2.new(1, -98, 1, -72), 0, { font = F.rubber, textSize = 38, labelStroke = 3, z = 4 })
	T.use.label.Size = UDim2.new(1, 0, 0.72, 0)
	T.useSub = Ui.text({ Parent = T.use.face, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -10, 0, 16), Text = "R · free", FontFace = F.key, TextSize = 13, ZIndex = 9, TextTruncate = Enum.TextTruncate.AtEnd })
	T.guardKey = key("GuardCycle", "GUARD", UDim2.fromOffset(52, 80), UDim2.new(1, -156, 1, -164), -16)
	T.dropKey = key("Drop", "DROP", UDim2.fromOffset(52, 80), UDim2.new(1, -98, 1, -176), 0)
	T.zoomKey = key("Zoom", "ZOOM", UDim2.fromOffset(52, 80), UDim2.new(1, -40, 1, -164), 16)
	T.swapKey = key("Swap", "SWAP", UDim2.fromOffset(52, 82), UDim2.new(1, -196, 1, -60), -62)
	-- left thumb: TURN and SPIN CHAIR pairs
	local tl = key("TurnLeft", "", UDim2.fromOffset(62, 62), UDim2.new(0, 45, 1, -47))
	Ui.glyph(tl.face, "left", 26, C.ink, nil, 9)
	local tr = key("TurnRight", "", UDim2.fromOffset(62, 62), UDim2.new(0, 115, 1, -47))
	Ui.glyph(tr.face, "right", 26, C.ink, nil, 9)
	local sl = key("SpinLeft", "", UDim2.fromOffset(56, 56), UDim2.new(0, 190, 1, -44), 0, { round = true })
	Ui.spinArrow(sl.face, 28, false, 9)
	local sr = key("SpinRight", "", UDim2.fromOffset(56, 56), UDim2.new(0, 254, 1, -44), 0, { round = true })
	Ui.spinArrow(sr.face, 28, true, 9)
	-- guard combs / compact, bottom-centre-right (left of the thumb); tapping one picks it (Guard1..5)
	T.combs = Ui.frame({ Parent = root, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -250, 1, -10), Size = UDim2.fromOffset(5 * 52 + 4 * 6, 70), Visible = false, ZIndex = 3 })
	T.cards = {}
	for i = 1, 5 do
		T.cards[i] = guardCard(T.combs, i, 52, 60, UDim2.fromOffset((i - 1) * 58, 0))
	end
	T.compact = compact(root, 44, UDim2.new(1, -250, 1, -20), Vector2.new(1, 1), true)
	touchGui.Enabled = false
end

-- One finger (default): the finger on the scene does the work, so the big USE glove is put away and a slim row of
-- keys stays along the bottom edge. Two thumbs (House Rules): the full glove.
local function touchCluster()
	local two = HUD.settings.twoThumb
	for _, o in { T.cuff, T.use.button, T.guardKey.button } do
		o.Visible = two
	end
	local function place(k, size, pos, rot)
		k.button.Size, k.button.Position, k.button.Rotation, k.label.Rotation = size, pos, rot, -rot
	end
	if two then
		place(T.dropKey, UDim2.fromOffset(52, 80), UDim2.new(1, -98, 1, -176), 0)
		place(T.zoomKey, UDim2.fromOffset(52, 80), UDim2.new(1, -40, 1, -164), 16)
		place(T.swapKey, UDim2.fromOffset(52, 82), UDim2.new(1, -196, 1, -60), -62)
	else
		for i, k in { T.dropKey, T.swapKey, T.zoomKey } do
			place(k, UDim2.fromOffset(54, 50), UDim2.new(1, -56 - i * 60, 1, -34), 0)
		end
	end
	-- combs / swatches: beside the glove, or above the slim row (full size: every target 44 pt or more)
	local room = workspace.CurrentCamera.ViewportSize.X / touchScale.Scale - (if two then 290 + 250 else 100)
	for _, f in { T.combs, T.compact.frame } do
		f.Position = if two then UDim2.new(1, -250, 1, -10) else UDim2.new(1, -90, 1, -72)
		Ui.scaleOf(f).Scale = math.clamp(room / f.Size.X.Offset, 0.6, 1)
	end
end

function HUD.touchButtons()
	-- the combs and swatches bind to Guard1..5 as well (an action can have several buttons)
	task.defer(function()
		for _, set in { T.cards, T.compact.buttons } do
			local extra = {}
			for i = 1, #set do -- swatches 6-7 too (Guard6/7 only pick a colour)
				extra["Guard" .. i] = set[i].holder or set[i].frame
			end
			Input.bindButtons(extra)
		end
	end)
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
		gui = modal, pocket = pocket, settings = HUD.settings, touch = isTouch,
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
	return math.max(if pocket then 14 else 96, (GuiService.TopbarInset.Max.Y + 8) / uiScale + (if pocket then 0 else 24))
end

-- A desktop guard card or makeup swatch: one click does what its number key does (touch ones: HUD.touchButtons).
local function pickWith(button: TextButton, i: number)
	button.Activated:Connect(function()
		Input.fire("Guard" .. i)
	end)
end

local function build()
	for _, c in gui:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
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
	local title = L.title
	L = { title = title }
	local root = Ui.frame({ Name = "Paper", Parent = gui, Size = UDim2.fromScale(1, 1) })
	L.root = root

	local mouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local function pickTool(id: string)
		if callbacks.tool then
			callbacks.tool(id)
		end
	end
	local lifted = workspace.CurrentCamera.ViewportSize.X / uiScale < 1650 -- narrower than 16:9: the key legend sits clear of the L hand tag
	L.slip = Slip.new(root, pocket, topY(), if pocket then 118 elseif lifted then 290 else 226, mouse and not pocket, pickTool)
	if mouse and not pocket then
		-- under the till and its keys, down to the bell and its hint
		L.panel = ToolPanel.new(root, 356, workspace.CurrentCamera.ViewportSize.Y / uiScale - 356 - 200, pickTool)
		L.panel.setUnlocked(unlocked)
	end

	L.day = Day.strip(root, pocket)
	L.day.set(day)

	-- ticket rail
	local railY = if pocket then 4 else 74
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
		L.chips[i] = railChip(root, i, small, UDim2.new(0.5, x, 0, railY + 8), chipW)
		if pocket then
			L.chips[i].button.ZIndex = 1 -- the slip, tapped open, lies over them
		end
	end
	if not pocket then
		L.rail[2] = Ui.keycap(root, "C", UDim2.new(0.5, railW / 2 + 10, 0, railY + 8), 34, nil, 3)
	end
	if not small then
		L.rail[3] = Ui.plate({ Parent = root, Position = UDim2.new(0.5, railW / 2 + 52, 0, railY + 9), Text = "next chair", ZIndex = 3 })
	end

	-- toasts under the rail
	L.toasts = Ui.frame({ Name = "Toasts", Parent = root, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if pocket then 60 else 200), Size = UDim2.fromOffset(10, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 30 }, {
		Ui.list(if pocket then 4 else 8, false, Enum.HorizontalAlignment.Center),
	})

	-- till receipt
	local tw, th = if pocket then 140 else 284, if pocket then 74 else 188
	local till, tface = Ui.card({ Name = "Till", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -8, 0, 8) else UDim2.new(1, -36, 0, 72), Size = UDim2.fromOffset(tw, th), shadow = if pocket then 4 else 6, ZIndex = 3 })
	Ui.scallops(till, tw, if pocket then 14 else 22)
	L.till = till
	L.tillScale = Ui.scaleOf(till)
	if not pocket then
		Ui.text({ Parent = tface, Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(200, 20), Text = "TILL · TODAY", FontFace = F.print, TextSize = 17, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	end
	L.cash = Ui.text({ Parent = tface, Position = if pocket then UDim2.fromOffset(10, 2) else UDim2.fromOffset(16, 40), Size = UDim2.new(1, -20, 0, if pocket then 30 else 50), Text = "$0", FontFace = F.till, TextSize = if pocket then 25 else 46, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	L.stars = Ui.text({ Parent = tface, Position = if pocket then UDim2.fromOffset(10, 32) else UDim2.fromOffset(18, 96), Size = UDim2.new(1, -20, 0, if pocket then 16 else 24), Text = "", FontFace = F.till, TextSize = if pocket then 13 else 19, TextXAlignment = Enum.TextXAlignment.Left, RichText = true, ZIndex = 4 })
	-- what the money is for: the next thing in the catalogue, one click away
	L.goal = Ui.text({ Parent = tface, Position = if pocket then UDim2.fromOffset(10, 48) else UDim2.fromOffset(18, 126), Size = UDim2.new(1, -20, 0, if pocket then 14 else 26), Text = "", TextSize = if pocket then 13 else 18, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	local goalTrack = Ui.frame({ Parent = tface, Position = if pocket then UDim2.fromOffset(10, 63) else UDim2.fromOffset(18, 156), Size = UDim2.new(1, if pocket then -20 else -36, 0, if pocket then 6 else 12), BackgroundColor3 = C.paper2, ZIndex = 4 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(if pocket then 1 else 2) })
	L.goalFill = Ui.frame({ Parent = goalTrack, Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.teal, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)) })
	L.goalTrack = goalTrack
	local tillButton = Ui.new("TextButton", { Name = "NextPurchase", Parent = tface, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 21 })
	tillButton.Activated:Connect(function()
		if L.shop and not L.shop.open then
			L.shop.show() -- opens on the next item's page
		end
	end)
	Ui.key({
		Name = "CashKey", Parent = tface, AnchorPoint = Vector2.new(1, 0), Position = if pocket then UDim2.new(1, -5, 0, 4) else UDim2.new(1, -14, 0, 14), Size = if pocket then UDim2.fromOffset(40, 38) else UDim2.fromOffset(84, 40),
		text = if pocket then "+" else "+ CASH", textSize = if pocket then 20 else 15, variant = "paper", ZIndex = 22, onClick = function()
			L.cashShop.show()
		end,
	})
	L.tillDim = Ui.frame({ Parent = tface, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dim, BackgroundTransparency = 1, ZIndex = 20 }, { Ui.corner(4) })

	-- SHOP + settings keys; on desktop one row under the till with BOOK (MetaUI) between them
	local shopKey = Ui.key({
		Name = "ShopKey", Parent = root, AnchorPoint = Vector2.new(1, 0), Size = if pocket then UDim2.fromOffset(50, 50) else UDim2.fromOffset(108, 56),
		Position = if pocket then UDim2.new(1, -156, 0, 8) else UDim2.new(1, -212, 0, 284), text = if pocket then "" else "SHOP", textSize = 18, ZIndex = 4,
		onClick = function()
			if L.shop then
				L.shop.show()
			end
		end,
	})
	shopKey.button.Visible = not pocket -- on a phone the till opens the catalogue
	local setKey = Ui.key({
		Name = "SettingsKey", Parent = root, AnchorPoint = Vector2.new(1, 0), Size = if pocket then UDim2.fromOffset(50, 50) else UDim2.fromOffset(52, 56),
		Position = if pocket then UDim2.new(1, -156, 0, 8) else UDim2.new(1, -36, 0, 284), text = "", ZIndex = 4, onClick = openRules,
	})
	Ui.glyph(setKey.face, "sliders", if pocket then 26 else 30, C.ink, nil, 9)

	-- service bell (Finish)
	local bw, bh = if pocket then 78 else 140, if pocket then 62 else 110
	local bell = Ui.new("TextButton", {
		Name = "Bell", Parent = root, AnchorPoint = Vector2.new(1, if pocket then 0 else 1), Position = if pocket then UDim2.new(1, -8, 0, 96) else UDim2.new(1, -50, 1, -40),
		Size = UDim2.fromOffset(bw, bh), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 4, Visible = false,
	})
	local dome = Ui.frame({ Parent = bell, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, bh * 0.14), Size = UDim2.fromOffset(bw * 0.74, bw * 0.74), BackgroundColor3 = C.steel, ZIndex = 4 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	Ui.frame({ Parent = dome, Position = UDim2.fromScale(0.2, 0.18), Size = UDim2.fromScale(0.24, 0.12), Rotation = -30, BackgroundColor3 = C.white, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)) })
	Ui.frame({ Parent = dome, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(bw * 0.18, bh * 0.14), BackgroundColor3 = C.ink, ZIndex = 5 }, { Ui.corner(4) })
	local bellBase = Ui.frame({ Parent = bell, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(bw, bh * 0.47), BackgroundColor3 = C.cuff, ZIndex = 6 }, { Ui.corner(14), Ui.stroke(3) })
	Ui.text({ Parent = bellBase, Size = UDim2.fromScale(1, 1), Text = "DONE!", FontFace = F.rubber, TextSize = if pocket then 14 else 20, ZIndex = 7 })
	local domeRest = dome.Position
	if not pocket then
		Ui.keycap(bell, "F", UDim2.new(1, 10, 1, 4), 34, Vector2.new(1, 1), 8)
		L.bellHint = Ui.plate({ Parent = bell, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Text = "ring when it's done", ZIndex = 4 })
	end
	bell.Activated:Connect(function()
		dome.Position = domeRest + UDim2.fromOffset(0, 6)
		task.delay(0.05, function()
			Ui.tw(dome, 0.2, { Position = domeRest }, Ui.BACK)
		end)
		Ui.sfx("ding", 0.8)
		if callbacks.finish then
			callbacks.finish()
		end
	end)
	L.bell = bell
	L.bellScale = Ui.scaleOf(bell)

	-- desktop: legend, tool tray, hand tags
	if not pocket then
		local box, context, showKeys = legend(root, UserInputService.PreferredInput == Enum.PreferredInput.Gamepad)
		L.legend, L.context, L.showKeys = box, context, showKeys
		L.legend.Visible = not isTouch
		if lifted then
			box.Position = UDim2.new(0, 36, 1, -84)
		end
		L.paused = Ui.plate({ Parent = root, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 36, 1, -40), Text = "patience is paused while you learn", Visible = false, ZIndex = 3 })

		local tray, trayFace = Ui.card({ Name = "Tray", Parent = root, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(600, 118), color = C.steel, corner = 22, shadow = 6, ZIndex = 3, Visible = false })
		L.tray = tray
		L.guardWord = Ui.text({ Parent = trayFace, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 46, 0.5, 0), Size = UDim2.fromOffset(70, 26), Text = "GUARD", FontFace = F.print, TextSize = 20, ZIndex = 4 })
		L.cards = {}
		for i = 1, 5 do
			L.cards[i] = guardCard(trayFace, i, 64, 76, UDim2.fromOffset(96 + (i - 1) * 96, 14))
			pickWith(L.cards[i].holder, i)
		end
		L.compact = compact(trayFace, 36, UDim2.fromScale(0.5, 0.42), Vector2.new(0.5, 0.5), false)
		for i, s in L.compact.buttons do
			pickWith(s.frame, i)
		end
		trayFace.Active = true -- a click between two cards is not a stroke on the customer behind
		local narrow = workspace.CurrentCamera.ViewportSize.X / uiScale < TAGS_CLEAR -- then keep off the bell, not off the middle
		L.tags = {
			L = handTag(root, "L", if narrow then UDim2.new(0, 290, 1, -20) else UDim2.new(0.5, -314, 1, -20)),
			R = handTag(root, "R", if narrow then UDim2.new(1, -290, 1, -20) else UDim2.new(0.5, 314, 1, -20)),
		}
		L.tags.L.set(false, nil, false)
		L.tags.R.set(true, nil, false)
	end

	-- tutorial note anchor
	-- desktop: bottom centre, over the customer's chest (top centre hid the scalp you are told to cut)
	-- pocket: above the combs, a little left of the Tools column (top centre covered the whole face on a phone)
	L.note = { parent = root, pos = if pocket then UDim2.new(0.5, 10, 1, -6) else UDim2.new(0.5, 0, 1, -150), anchor = Vector2.new(0.5, 1), holder = nil }

	-- modals (catalogue, cover)
	L.shop = Shop.new({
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
	end })
	L.cover = Cover.new({
		gui = modal, pocket = pocket,
		profile = function()
			return profile
		end,
		onNext = function() end,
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
local function refreshTill(animate: boolean)
	if not L.cash then
		return
	end
	local cash = profile.cash or 0
	local starHex = C.starInk:ToHex()
	local served = profile.served or 0
	-- profile.stars is a running total: shown raw it read as a "★ 15.0" rating after 15 one-star jobs (playtest r1)
	local avg = if served > 0 then (profile.stars or 0) / served else 0
	L.stars.Text = if pocket
		then string.format('<font color="#%s">★ %.1f</font> · %d', starHex, avg, served)
		else string.format('<font color="#%s">★ %.1f</font>  %d served', starHex, avg, served)
	local nextUp
	for _, u in Config.UNLOCKS do
		if not profile.unlocked[u.id] and u.price > 0 then
			nextUp = u
			break
		end
	end
	L.goalTrack.Visible = nextUp ~= nil
	if nextUp then
		local ready = cash >= nextUp.price
		-- new kit comes with the supply truck when the day closes (HudDay)
		L.goal.Text = if not Config.inStock(nextUp, profile.day) then string.format("Day %d: %s", nextUp.day, nextUp.name)
			elseif ready then "Tonight: " .. nextUp.name else string.format("%s %s / %s", nextUp.name, Ui.money(cash), Ui.money(nextUp.price))
		L.goal.TextColor3 = if ready then C.tealLo else C.muted
		L.goalFill.Size = UDim2.fromScale(math.clamp(cash / nextUp.price, 0, 1), 1)
	else
		L.goal.Text = "catalogue complete"
	end
	if animate and shownCash and cash > shownCash then
		-- count up; the strip grows a little and settles (the client plays `register`)
		local from = shownCash
		Ui.run(0.5, Ui.QUAD, Ui.OUT, function(a)
			if L.cash then
				L.cash.Text = Ui.money(from + (cash - from) * a)
			end
		end)
		L.tillScale.Scale = 1.03
		Ui.tw(L.tillScale, 0.2, { Scale = 1 }, Ui.BACK)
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
	local many = #Players:GetPlayers() > 1
	for i, chip in L.chips do
		chip.set(chairInfos[i] or nil, chairMoods[i], cur.chair == i)
		many = many or (chairInfos[i] and true or false) and i ~= cur.chair
	end
	local besideSlip = 246
	for i, chip in L.chips do
		chip.button.Visible = many and not (pocket and i == cur.chair)
		if pocket and chip.button.Visible then -- only the other chairs (the slip is yours), next to the slip and off the customer's hair
			chip.button.Position = UDim2.fromOffset(besideSlip, 10)
			besideSlip += 76
		end
	end
	for _, o in L.rail do
		o.Visible = many
	end
	if not pocket then
		L.toasts.Position = UDim2.new(0.5, 0, 0, if many then 200 else 84) -- no rail: up beside the top bar, off the customer's face
	end
end

local function slipInfoFor(info, chair)
	if not info then
		return nil
	end
	return { order = info.order, seed = info.seed, chair = chair }
end

-- Results, time card and title own the screen: the paperwork, keys and gloves underneath are put away.
local modalOn = false
setModal = function(on: boolean)
	modalOn = on
	gui.Enabled = not on
	touchGui.Enabled = isTouch and not on
	overlay.Enabled = not on
	Input.setEnabled(not on)
	if callbacks.modal then
		callbacks.modal(on)
	end
end

local layoutKey = nil
local function makeTitle()
	-- "still loading your salon" has to be readable over the title: the HUD's own layer is off until PUNCH IN
	local old, home = modal:FindFirstChild("Toasts"), L.toasts.Parent
	if old then
		old:Destroy() -- from before a layout change
	end
	L.toasts.Parent = modal
	L.title = Title.new({
		gui = modal, pocket = pocket,
		profile = function()
			return profile
		end,
		onPunch = function()
			L.title = nil
			L.toasts.Parent = home
			local function go()
				setModal(false)
				if day and day.open then
					L.day.banner(day)
				end
				if tutorial.pending and (cur.info == nil or cur.info.order.tutorial) then -- a partner's customer is no lesson
					startTutorial()
				end
			end
			if callbacks.play then
				callbacks.play(go)
			else
				go()
			end
		end,
	})
end

applyLayout = function()
	local vp = workspace.CurrentCamera.ViewportSize
	isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local newPocket = isTouch or vp.Y < 500
	uiScale = if newPocket then math.clamp(vp.Y / 390, 1, 1.5) else math.clamp(vp.Y / 1080, 0.75, 1.3)
	scale.Scale = uiScale
	-- the catalogue spread is 1568 wide (780 pocket): on a squarer window it ran off both edges (playtest r1)
	modalScale.Scale = math.min(uiScale, vp.X / (if newPocket then 820 else 1720))
	touchScale.Scale = math.clamp(vp.Y / 390, 1, 1.3)
	touchGui.Enabled = isTouch and not modalOn
	touchCluster()
	Ui.floor = if newPocket then 12 else math.ceil(14 / math.min(uiScale, modalScale.Scale))
	local key = tostring(Ui.floor) .. tostring(newPocket) .. tostring(UserInputService.PreferredInput) .. tostring(not newPocket and vp.X / uiScale < RAIL_FULL) .. tostring(vp.X / uiScale < TAGS_CLEAR)
	-- never under an open cover: rebuilding throws it away without its close callback, and the HUD stayed off for good
	if key ~= layoutKey and not (L.cover and L.cover.open) and not (L.summary and L.summary.open) then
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
		refreshTill(false)
		refreshRail()
		if tutorial.active then
			noteFor(tutorial.step)
		end
		applyDim()
	end
	if L.bellHint then
		L.bellHint.Visible = uiScale >= 0.85
	end
end

----------------------------------------------------------------------------------------------------
-- Public API

function HUD.init()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, g in { gui, touchGui, overlay, modal } do
		g.Parent = pg
	end
	applyLayout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyLayout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
	HUD.settings.steady = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if callbacks.settings then
		callbacks.settings(HUD.settings)
	end
	-- title / join screen until PUNCH IN (the salon ignores input meanwhile)
	setModal(true)
	makeTitle()
end

-- Every chair's info / mood table (mutated in place by the client script) for the ticket rail.
function HUD.bindChairs(infos, moods)
	chairInfos, chairMoods = infos or {}, moods or {}
	refreshRail()
end

function HUD.setProfile(p)
	profile = p or profile
	profile.unlocked = profile.unlocked or {}
	refreshTill(true)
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
	if newVisit and info.order.guide and GUIDES[info.order.guide] then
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
	if info and view and view.model and not cur.before then -- the view may come later than the visit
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
end

function HUD.showResult(result, order)
	local view = cur.view
	HUD.endTutorial()
	local data: any = {
		result = result, order = order or (cur.info and cur.info.order), served = profile.served or 0, cash = profile.cash or 0,
		slaps = view and view.state and view.state.slaps or 0, before = cur.before,
	}
	if view and view.model then
		view:tidy()
		data.model = Cover.snapshot(view.model)
	end
	if L.shop and L.shop.open then
		L.shop.close()
	end
	L.cashShop.close()
	setModal(true)
	L.cover.show(data)
end

local acc, lastActiveLeft = 0, nil
-- ctx = {view, order, waited, patience, held, guard, guardHint, color, chair, left (active hand is the left), other (parked hand's held)}
local coopSaid = false
function HUD.update(dt, ctx)
	acc += dt
	local t = os.clock()
	Ui.sway(t)
	if L.slip then
		L.slip.frame(t)
		L.slip.tuck(CameraRig.view() ~= "front") -- out of the way of the bench tools
	end
	if L.panel then
		L.panel.set(CameraRig.view() == "front", if ctx.held then ctx.held.id else "hands", if ctx.order then L.nextTool else nil)
	end
	if L.bellScale then -- everything ticked off: the bell is what is left to do
		L.bellScale.Scale = if L.allDone and ctx.order then 1.06 + 0.06 * math.sin(t * 7) else 1
	end
	-- tutorial note: bottom centre over the customer, top centre over a bench (the tools sit low)
	local nh = L.note and L.note.holder
	local away = CameraRig.view() ~= "front"
	if nh and not pocket and nh:GetAttribute("away") ~= away then
		nh:SetAttribute("away", away)
		nh.AnchorPoint = if away then Vector2.new(0.5, 0) else L.note.anchor
		nh.Position = if away then UDim2.new(0.5, 0, 0, 190) else L.note.pos
	end
	if L.bell then
		L.bell.Visible = ctx.order ~= nil
		-- the co-op bell rule (Orders.mayFinish), said before anybody is refused
		local coop = #Players:GetPlayers() > 1
		if L.bellHint then
			L.bellHint.Text = if coop then "help first, then ring" else "ring when it's done"
		end
		if ctx.order and not modalOn and coop ~= coopSaid then
			coopSaid = coop
			if coop then
				HUD.toast("Do at least a quarter of the work on a customer to ring for them.")
			end
		end
	end

	showDots(ctx)
	showPores(ctx, dt)
	local held = ctx.held
	local showGuard = held ~= nil and Tools.guarded(held.id)
	local showColor = held ~= nil and isMakeupId(held.id)
	local toolName = if held then string.upper(held.tool and held.tool.name or held.id) else nil

	if L.tray then
		L.tray.Visible = showGuard or showColor
		L.guardWord.Visible = showGuard
		for i, card in L.cards do
			card.holder.Visible = showGuard
			card.set(i == ctx.guard, i == ctx.guardHint)
		end
		L.compact.frame.Visible = showColor
		if showColor then
			L.compact.set(ctx.color or 1)
		end
		-- hand tags
		local activeLeft = ctx.left == true
		local other = ctx.other and string.upper(ctx.other.tool and ctx.other.tool.name or ctx.other.id) or nil
		local swapped = lastActiveLeft ~= nil and lastActiveLeft ~= activeLeft
		L.tags.L.set(activeLeft, if activeLeft then toolName else other, swapped)
		L.tags.R.set(not activeLeft, if activeLeft then other else toolName, swapped)
		lastActiveLeft = activeLeft
		if L.context then
			L.context.Text = contextLine(held)
			L.showKeys(held ~= nil, showGuard)
		end
	end
	if isTouch then
		T.combs.Visible = showGuard and not (tutorial.active and TUTORIAL == FIRST) -- Tilly's guard is picked for you
		T.dropKey.button.Visible = held ~= nil
		for i, card in T.cards do
			card.set(i == ctx.guard, i == ctx.guardHint)
		end
		T.compact.frame.Visible = showColor
		if showColor then
			T.compact.set(ctx.color or 1)
		end
		T.useSub.Text = (if ctx.left then "L" else "R") .. " · " .. (toolName or "free")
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
	updateRing(ctx)
end

-- The running day: info from the server's "shift" (a day opens) or "today" (somebody left).
function HUD.setDay(info, opens: boolean?)
	day = info
	if not L.day then
		return -- still starting up: build() draws it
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
	if L.title then -- never punched in: nothing to read, and nobody has to wait for us
		if callbacks.nextShift then
			callbacks.nextShift()
		end
		return
	end
	if L.cover and L.cover.open then
		L.pendingSummary = summary -- one paper at a time: the card waits for the cover to be read
		return
	end
	if L.shop and L.shop.open then
		L.shop.close()
	end
	L.cashShop.close()
	setModal(true)
	L.toasts.Parent = modal -- "Need $5 more" has to be readable over the card
	L.summary = Day.card({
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
		onNext = function()
			if callbacks.nextShift then
				callbacks.nextShift()
			end
		end,
		onClose = function()
			L.toasts.Parent = L.root
			setModal(false)
			applyLayout() -- a rebuild that was waiting for the card
		end,
	})
end

function HUD.gui()
	return gui
end

return HUD
