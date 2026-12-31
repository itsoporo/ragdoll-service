-- HudPlugs: the Nose Plugs at the bottom of the play HUD (the look: design/ui/noseplugs_b). While they are for sale a sneezy nose has blown a bubble with the
-- plugs, 30 MIN and the price in it: a tap opens Roblox's window. Bought, the plugs shoot up the nose, the bubble pops, and what is left shrinks into a clock:
-- the plugged nose in a ring that drains, and fills once more in red for the last minute.
-- On a phone the nose stands left of the thumb, clear of the customer's head, and gives way to the level cards; the clock fits the free cell beside Tools.
local GuiService = game:GetService("GuiService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Art = require(script.Parent:WaitForChild("HudArt"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local NosePlugs = require(script.Parent:WaitForChild("NosePlugs"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local HudPlugs = {}
local C = Ui.C
local MID, END = Vector2.new(0.5, 0.5), Vector2.new(1, 1)
local WIDE = 1.7 -- the 1920 layout's size; everything below is in phone points
local W, H, RING = 60, 94, 43
local SNIFF, POP, DONE = 0.25, 0.4, 0.95 -- seconds after Roblox says yes: plugs in, bubble gone, clock in its place
local GONE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.499, 0), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) })
local PINK = Color3.fromRGB(255, 217, 214)

-- The bubble swells with a sneeze: "ah", "ahh", and the big one (client/Reactions passes on the server's events).
local beats: { { number } } = {} -- { os.clock() it starts, how much bigger }

function HudPlugs.sneeze(k: string, lead: number)
	local now = os.clock()
	if k == "sneeze" then
		beats = { { now, 0.15 }, { now + lead / 2, 0.24 } }
	elseif k == "achoo" then
		beats = { { now, 0.4 } }
	else -- plugged in time: no beat that has not started yet
		for i = #beats, 1, -1 do
			if beats[i][1] > now then
				table.remove(beats, i)
			end
		end
	end
end

local function swell(now: number): number
	local most = 0
	for _, beat in beats do
		local t = now - beat[1]
		if t > 0 and t < 0.5 then -- out fast, back slower
			most = math.max(most, beat[2] * if t < 0.1 then t / 0.1 else (1 - (t - 0.1) / 0.4) ^ 2)
		end
	end
	return 1 + most
end

-- Returns update(show, sale, tray, cell, lift), for every frame: show = there is a time for it; sale = they may be offered now; tray = the level cards are up;
-- cell = the phone's cell beside Tools is free; lift = how much higher it stands on the wide layout.
function HudPlugs.new(root: Instance, pocket: boolean)
	local k = if pocket then 1 else WIDE
	local function put(parent: Instance, name: string, x: number, y: number, w: number, h: number, z: number, visible: boolean?)
		return Art.put({ Name = "plugs_" .. name, Parent = parent, AnchorPoint = MID, Position = UDim2.fromOffset(x * k, y * k), Size = UDim2.fromOffset(w * k, h * k), Visible = visible ~= false, ZIndex = z }, "plugs_" .. name)
	end

	local b = Ui.new("TextButton", { Name = "Plugs", Parent = root, AnchorPoint = END, Size = UDim2.fromOffset(W * k, H * k), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Visible = false, ZIndex = 4 })
	local beat = Ui.frame({ Parent = b, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local pulse = Ui.scaleOf(beat)
	local body = Ui.frame({ Parent = beat, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local squash = Ui.scaleOf(body)
	local blown = put(body, "blown", 30, 52, 60, 60, 4)
	local plugs = { put(body, "plug", 20.7, 43, 17, 23.6, 6), put(body, "plug", 39.3, 43, 17, 23.6, 6) }
	local nose = put(body, "nose", 30, 14.5, 44, 30.8, 7)
	local itch = put(body, "twitch", 30, 12, 60, 30, 7, false)
	local minutes = Ui.format("PlugsMinutes", "%d MIN", Config.PLUGS.plugs // 60)
	local label = Ui.comic({ Name = "Minutes", Parent = body, AnchorPoint = MID, Position = UDim2.fromOffset(30 * k, 63 * k), Size = UDim2.fromOffset(52 * k, 16 * k), AutoLocalize = false, Text = minutes, TextSize = 14 * k, TextColor3 = C.star, ZIndex = 8 }, 1.8 * k)
	Ui.fitLabel(label)
	local pill = Ui.frame({ Name = "Price", Parent = body, AnchorPoint = MID, Position = UDim2.fromOffset(30 * k, 82.5 * k), Size = UDim2.fromOffset(44 * k, 18 * k), BackgroundColor3 = Color3.fromRGB(158, 52, 70), ZIndex = 9 }, { Ui.corner(8 * k), Ui.stroke(2 * k) })
	local face = Ui.frame({ Parent = pill, Position = UDim2.fromOffset(0, -2.5 * k), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.stamp, ZIndex = 9 }, { Ui.corner(8 * k), Ui.stroke(2 * k) })
	local price = Ui.fitLabel(Ui.text({ Parent = face, Size = UDim2.fromScale(1, 1), AutoLocalize = false, Text = "", FontFace = Ui.F.key, TextSize = 14 * k, TextColor3 = C.wax, ZIndex = 10 }))
	Ui.tip(b, "Nose Plugs", "No sneezing for 30 minutes.")

	local clock = Ui.frame({ Name = "PlugsLeft", Parent = root, AnchorPoint = END, Size = UDim2.fromOffset(W * k, 50 * k), Visible = false, ZIndex = 4 })
	local size = Ui.scaleOf(clock)
	local calm, hot = put(clock, "clock", 30, RING / 2, RING, RING, 4), put(clock, "last", 30, RING / 2, RING, RING, 4, false)
	local halves = {} -- the right one, the left one: each shows the part of the ring its gradient leaves
	for i = 1, 2 do
		local half = Ui.frame({ Parent = clock, Position = UDim2.fromOffset((30 - RING / 2 * (i - 1)) * k, 0), Size = UDim2.fromOffset(RING / 2 * k, RING * k), ClipsDescendants = true, ZIndex = 5 })
		local arc = put(half, "ring", RING / 2 * (i - 1), RING / 2, RING, RING, 5)
		halves[i] = { arc = arc, cut = Ui.new("UIGradient", { Parent = arc, Transparency = GONE }) }
	end
	local time = Ui.comic({ Name = "Time", Parent = clock, AnchorPoint = MID, Position = UDim2.fromOffset(30 * k, 41 * k), Size = UDim2.fromOffset(58 * k, 18 * k), AutoLocalize = false, Text = "", TextSize = 14 * k, TextColor3 = C.white, ZIndex = 8 }, 2 * k)

	local selling, coming, asking, offered = false, false, false, false
	local bought: number? -- os.clock() when the plugs started up the nose
	for signal, to in { MouseEnter = 1.05, MouseLeave = 1, MouseButton1Down = 0.92, MouseButton1Up = 1 } do
		b[signal]:Connect(function()
			Ui.tw(squash, 0.12, { Scale = to }, Ui.BACK)
		end)
	end
	b.Activated:Connect(function()
		if not selling or NosePlugs.pause.held() then
			return
		end
		Ui.sfx("grab", 0.25, 1.5)
		asking = true -- it holds its breath
		local go = NosePlugs.pause.hold() -- nobody loses patience meanwhile
		local function done()
			asking = false
			go()
		end
		task.delay(120, done) -- (should Roblox never say that its window shut)
		NosePlugs.buy(done)
	end)

	local function draw(left: number, fill: number)
		local last = left <= 60
		calm.Visible, hot.Visible = not last, last
		local s = math.ceil(left)
		time.Text = string.format("%d:%02d", s // 60, s % 60)
		time.TextColor3 = if last then PINK else C.white
		local from = 360 * (1 - math.clamp(left / (if last then 60 else Config.PLUGS.plugs), 0, 1) * fill)
		for i, half in halves do
			half.arc.ImageColor3 = if last then C.sore else C.star
			half.cut.Rotation = (if i == 1 then math.min(from, 180) else math.max(from, 180)) - 180
		end
	end

	return function(show: boolean, sale: boolean, tray: boolean?, cell: boolean?, lift: number?)
		local now, left, still = os.clock(), NosePlugs.left(), GuiService.ReducedMotionEnabled
		local stall = if pocket then UDim2.new(1, -196, 1, -5) else UDim2.new(0.5, -262, 1, -22 - (lift or 0))
		local shelf = if cell then UDim2.new(1, -66, 1, -1) else stall
		local room = not (pocket and tray)
		local cost = if show and sale and room and left <= 0 and Lobby.mode() ~= "compete" then NosePlugs.price(function() end) else nil -- (in Compete the clock would run on)
		if left > 0 and (selling or coming) and not bought then
			bought = now
			Ui.sfx("whoosh", 0.4, 1.6)
		end
		selling, coming = cost ~= nil, show and room and NosePlugs.coming()
		local t = if bought then now - bought else DONE
		if t >= DONE or still or not (show and room) or left <= 0 then
			bought, t = nil, DONE
		end
		b.Visible = selling or coming or t < POP
		b.Selectable = selling -- a pad stops here only for something to press
		clock.Visible = show and left > 0 and t >= POP and (room or cell == true)

		if b.Visible then
			b.Position = stall
			pulse.Scale = if still then 1 else swell(now)
			local up = if bought then math.min(t / SNIFF, 1) else 0 -- how far up the nose the plugs are
			local popped, held = up == 1, not bought and (asking or coming)
			if popped and blown.Visible then
				Ui.sfx("pop", 0.5, 1.2)
			end
			blown.Visible = not popped
			label.Visible, pill.Visible = not bought, selling and not held
			label.Text = if held then "..." else minutes
			for _, plug in plugs do
				plug.Position = UDim2.fromOffset(plug.Position.X.Offset, (43 - 12 * up * up) * k)
			end
			local wave = now % 3.2
			local twitching = selling and not still and not held and wave < 0.5
			itch.Visible = twitching
			nose.Rotation = if twitching then 7 * math.sin(wave * 38) else 0
			local wide = if popped then 1.15 elseif held then 1.08 else 1
			nose.Size = UDim2.fromOffset(44 * wide * k, 30.8 * k)
			local breath = if still or not selling then 1 else 1 + 0.02 * math.sin(now * 2.2)
			blown.Size = UDim2.fromOffset(60 * breath * k, 60 * breath * k)
			if selling then
				price.Text = string.gsub(cost, " ", "")
				if not offered then
					offered = true
					PassKeys.offered("nosePlugs")
				end
			end
		end
		if clock.Visible then
			local q = math.clamp((t - POP) / (DONE - POP), 0, 1)
			local ease = 1 - (1 - q) ^ 3
			clock.Position = stall:Lerp(shelf, ease)
			size.Scale = 1.3 - 0.3 * ease
			draw(left, ease)
		end
	end
end

return HudPlugs
