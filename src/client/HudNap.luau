-- What a round of Nap Raid has on the screen besides score and clock (client/HudAfter makes it, client/NapStage fills it in every frame): the
-- sleeper's eye beside their face (what you can hear is also to be seen, on the smallest phone too), how often they have stirred, how far the
-- thing in the hand is out and how tight the hair is, and the way out. Everything sits on HudAfter's scaled root.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Rules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("NapRaid"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local px = UDim2.fromOffset
local MID = Vector2.new(0.5, 0.5)
local CALM, NEAR, HOT = Color3.fromRGB(96, 214, 178), C.star, C.stamp -- the hair: slack, getting tight, loud
local EYE = 104 -- px of the bubble, and of the eye in it
local PIP = 26
local BAR = Vector2.new(150, 30)

local HudNap = {}

-- spot(at) = a point of the viewport in the root's own px; out() = the key to get out was pressed.
function HudNap.new(root, spot, out: () -> ())
	local calm = GuiService.ReducedMotionEnabled
	local all = Ui.frame({ Name = "Nap", Parent = root, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3 })

	local eye = Ui.circle(all, EYE, C.white, px(0, 0), 4, 3)
	eye.Name = "Eye"
	local rim = eye:FindFirstChildOfClass("UIStroke")
	local size = Ui.scaleOf(eye)
	local z = Ui.comic({ Name = "Z", Parent = eye, AutoLocalize = false, Size = UDim2.fromScale(1, 1), Text = "Z", TextSize = 62, TextColor3 = C.glass, ZIndex = 5 }, 4)
	local iris = Ui.circle(eye, 58, C.glove, UDim2.fromScale(0.5, 0.5), 3, 4)
	Ui.circle(iris, 32, C.ink, UDim2.fromScale(0.5, 0.5), 0, 5)
	Ui.circle(iris, 12, C.white, UDim2.fromScale(0.34, 0.32), 0, 6)

	local pips = {}
	local row = Ui.frame({ Name = "Stirs", Parent = all, AnchorPoint = MID, Size = px(Rules.STIRS * (PIP + 8), PIP) })
	for i = 1, Rules.STIRS do
		pips[i] = Ui.circle(row, PIP, C.paper2, px((i - 0.5) * (PIP + 8), PIP / 2), 3, 3)
	end

	local bar = Ui.frame({ Name = "Pull", Parent = all, AnchorPoint = MID, Size = px(BAR.X, BAR.Y), BackgroundColor3 = C.white, Visible = false, ZIndex = 4 }, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(3) })
	local fill = Ui.frame({ Parent = bar, Size = UDim2.fromScale(0, 1), BackgroundColor3 = CALM, ZIndex = 5 }, { Ui.corner(UDim.new(0.5, 0)) })
	local word = Ui.fitLabel(Ui.text({ Parent = bar, AutoLocalize = false, Position = px(8, 2), Size = UDim2.new(1, -16, 1, -4), Text = "", FontFace = F.key, TextSize = 20, ZIndex = 6 }))

	local key = Ui.key({ Name = "Out", Parent = all, AnchorPoint = Vector2.new(0.5, 1), Size = px(290, 62), textSize = 22, font = F.key, autoLocalize = false, variant = "glove", ZIndex = 6, onClick = out })
	key.button.Selectable = false -- (a pad has B for it)
	Ui.fitLabel(key.label)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		Ui.keycap(key.button, Enum.KeyCode.ButtonB, px(-6, -6), nil, nil, 9)
	end

	local was = {} -- what is on the screen already
	local nap = {}

	-- s = {on = from GO on, side = of the screen the eye is at (1 = right; the pile is at the other one), cheek = the edge of the face there (viewport), state = "sleep" | "tell" | "look", u = how far into it, 0 to 1, breath = 0 to 1, pupil = Vector2 up to 1
	-- long, stirs, score, pull = nil or {at = viewport, p, tight}}
	function nap.frame(s)
		all.Visible = true
		local at = spot(s.cheek)
		local most = root.Size
		at = Vector2.new(math.clamp(at.X + s.side * EYE * 0.6, EYE * 0.6, most.X.Offset - EYE * 0.6), math.clamp(at.Y, EYE, most.Y.Offset - EYE * 1.3))
		eye.Position = px(at.X, at.Y)
		row.Position = px(at.X, at.Y + EYE * 0.62 + PIP / 2 + 6)
		key.button.Visible = s.on
		if was.state ~= s.state then
			was.state = s.state
			local open = s.state == "look"
			iris.Visible, z.Visible = open, not open
			z.Text = if s.state == "tell" then "?" else "Z"
			z.TextColor3 = if s.state == "tell" then C.white else C.glass
			eye.BackgroundColor3 = if s.state == "tell" then C.star else C.white
			rim.Color = if open then C.stamp else C.ink
			rim.Thickness = if open then 8 else 4
		end
		-- asleep it breathes, on the warning it shrinks away to nothing much, and then the eye is there at once
		size.Scale = if s.state == "look" then 1.1 elseif s.state == "tell" then 1 - 0.45 * s.u elseif calm then 0.9 else 0.8 + 0.2 * s.breath
		iris.Position = UDim2.fromScale(0.5 + 0.2 * s.pupil.X, 0.5 + 0.2 * s.pupil.Y)
		if was.stirs ~= s.stirs then
			for i, pip in pips do
				pip.BackgroundColor3 = if i <= s.stirs then C.stamp else C.paper2
				if i <= s.stirs and i > (was.stirs or 0) then
					Ui.pop(pip, 2)
				end
			end
			was.stirs = s.stirs
		end
		if was.score ~= s.score then
			was.score = s.score
			key.label.Text = Ui.format("NapOut", "TIPTOE OUT, KEEP %d", s.score)
		end
		local pull = s.pull
		bar.Visible = pull ~= nil
		if pull then
			local to = spot(pull.at)
			bar.Position = px(math.clamp(to.X, BAR.X / 2 + 8, most.X.Offset - BAR.X / 2 - 8), math.clamp(to.Y, 92, most.Y.Offset - 90))
			fill.Size = UDim2.fromScale(math.max(pull.p, 0.01), 1)
			local loud = pull.tight >= Rules.LOUD
			fill.BackgroundColor3 = if loud then HOT elseif pull.tight > 0.4 then CALM:Lerp(NEAR, (pull.tight - 0.4) / (Rules.LOUD - 0.4)) else CALM
			local says = if loud then "TOO TIGHT!" else "PULL"
			if was.says ~= says then
				was.says = says
				word.Text = Ui.translate(says)
				if loud then
					Ui.pop(bar, 1.3)
				end
			end
		end
	end

	-- The way out has its place beside the score (HudAfter): x = its middle, w = how wide.
	function nap.place(x: number, w: number)
		key.button.Position, key.button.Size = UDim2.new(0, x, 1, -8), px(w, 62)
	end

	function nap.hide()
		all.Visible = false
	end
	return nap
end

return HudNap
