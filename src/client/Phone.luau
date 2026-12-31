-- Pocket uses CoreUISafeInsets. All offsets here are in the same points on every HUD layer.
local TextService = game:GetService("TextService")
local Reading = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Reading"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local Phone = {}
local C = Ui.C
local WIDTH = 184
local LINE = 17 -- a row of the 14 px words
local UNDER = 44 -- below the gauge, or two lines of a count
Phone.width = WIDTH
Phone.signs = false
Phone.door = false

function Phone.scale(size: Vector2): number
	return math.clamp(math.min(size.X / 680, size.Y / 310), 1, 1.3)
end

function Phone.paper(size: Vector2): number
	-- Includes the catalogue tabs above the page and the cover's tilted backing sheet.
	return math.min(1.5, size.X / 820, size.Y / 396)
end

-- All nine actions have a permanent cell. The hand keys live on a separate ScreenGui.
function Phone.key(button, col: number, row: number)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -6 - 62 * col, 1, -6 - 50 * row)
	button.Size = UDim2.fromOffset(56, 44)
	button.Rotation = 0
end

-- Between the eye/stick and the right keys. Scroll short screens instead of shrinking the hit boxes.
function Phone.tray(parent, height: number)
	return Ui.new("ScrollingFrame", {
		Name = "Choices", Parent = parent, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 162, 1, -2),
		Size = UDim2.new(1, -354, 0, height), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.paper, ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(),
		Active = true, Visible = false, ZIndex = 4,
	})
end

-- The wallet, one hint, one notice and the current tool reading share the space under the four menu keys. A notice beats a tool's
-- count; under a gauge or a count the hint goes on. The hint (what the lesson asks for now) always stays: a notice stands under it, or waits
-- until there is room.
-- Long notices turn a page at a word boundary. Never shrink the type or stack more lines over a button.
local function pages(text: string, width: number)
	local lines, line = {}, ""
	local function fits(s)
		return TextService:GetTextSize(s, 14, Enum.Font.BuilderSansExtraBold, Vector2.new(1e4, 100)).X <= width
	end
	for word in string.gmatch(text, "%S+") do
		local nextLine = if line == "" then word else line .. " " .. word
		if fits(nextLine) then
			line = nextLine
			continue
		end
		if line ~= "" then
			table.insert(lines, line)
		end
		line = word
		if not fits(word) then -- a long player name
			line = ""
			for first, last in (utf8.graphemes or utf8.codes)(word) do
				local char = if utf8.graphemes then string.sub(word, first, last) else utf8.char(last)
				if not fits(line .. char) then
					table.insert(lines, line)
					line = ""
				end
				line ..= char
			end
		end
	end
	table.insert(lines, line)
	return lines
end

local notice, hint, card
local function message(text, color)
	return { text = text, color = color, lines = pages(text, WIDTH - 6), elapsed = 0 }
end

function Phone.tell(text: string, color: Color3?)
	notice = message(text, color)
end

function Phone.teach(text: string?)
	hint = if text then message(text, C.note) else nil
end

-- label = what the key says instead of LOOK and the name.
function Phone.showCard(name, look, label: string?)
	card = { name = label or Ui.format("Look", "LOOK  %s", name), look = look, time = 6 }
end

-- A conservative projected head radius, in the camera's device-safe pixels. At a close-up keep a notice
-- pending until it can be read. A tool reading belongs to the current stroke and shows even then.
function Phone.clear(camera, head: Vector3?, edge: number): boolean
	if not head then
		return true
	end
	local p = camera:WorldToViewportPoint(head)
	if p.Z <= 0 then
		return true
	end
	local vp = camera.ViewportSize
	local radius = 1.35 * vp.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)) * math.max(0.1, p.Z))
	return p.X + radius < vp.X - edge
end

local crew = { text = nil, color = C.star }
function Phone.crew(text: string?, color: Color3) -- the crew goal: takes turns with the day under the cash
	crew = { text = text, color = color }
end

function Phone.panel(root, wallet, cash, buy)
	Phone.teach(nil)
	local panel = Ui.frame({ Name = "Status", Parent = root, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 56),
		Size = UDim2.new(0, WIDTH, 1, -212), ZIndex = 6 })
	wallet.Parent = panel
	wallet:FindFirstChildOfClass("UIListLayout"):Destroy()
	local pad = wallet:FindFirstChildOfClass("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(), UDim.new()
	wallet.AutomaticSize, wallet.Size, wallet.Position = Enum.AutomaticSize.None, UDim2.fromOffset(WIDTH, 44), UDim2.fromScale(1, 0)
	cash.AutomaticSize, cash.Position, cash.Size = Enum.AutomaticSize.None, UDim2.fromOffset(5, 0), UDim2.fromOffset(WIDTH - 56, 23)
	cash.TextScaled = true
	buy.Size, buy.Position = UDim2.fromOffset(44, 44), UDim2.fromOffset(WIDTH - 44, 0)
	local goal = Ui.text({ Parent = wallet, Size = UDim2.fromOffset(WIDTH - 56, 18), Position = UDim2.fromOffset(5, 23), Text = "",
		AutoLocalize = false, TextScaled = true, TextColor3 = C.star, ZIndex = 5 })
	local label = Ui.aside({ Name = "Notice", AutoLocalize = false, Parent = panel, Text = "", TextSize = 14, ZIndex = 7 })
	label.AutomaticSize, label.Size = Enum.AutomaticSize.None, UDim2.fromScale(1, 1)
	local under = Ui.aside({ Name = "Under", AutoLocalize = false, Parent = panel, Text = "", TextSize = 14, ZIndex = 7 }) -- the words below a gauge or a count
	under.AutomaticSize, under.Position, under.Size = Enum.AutomaticSize.None, UDim2.fromOffset(0, UNDER), UDim2.new(1, 0, 1, -UNDER)
	under.TextYAlignment = Enum.TextYAlignment.Top
	local look = Ui.key({ Parent = panel, Name = "Look", autoLocalize = false, Size = UDim2.fromOffset(WIDTH, 44), textSize = 14, ZIndex = 8,
		onClick = function()
			local show = card and card.look
			card = nil
			if show then
				show()
			end
		end })
	Ui.fitLabel(look.label)
	local gauge = Ui.frame({ Name = "Squeeze", Parent = panel, Position = UDim2.fromOffset(4, 22), Size = UDim2.fromOffset(WIDTH - 8, 18),
		BackgroundColor3 = C.ink, ZIndex = 8, Visible = false }, { Ui.corner(5), Ui.stroke(2, C.paper) })
	local good = Ui.frame({ Parent = gauge, BackgroundColor3 = C.teal, ZIndex = 9 })
	local needle = Ui.frame({ Parent = gauge, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 24), BackgroundColor3 = C.white, ZIndex = 10 }, { Ui.corner(3) })
	local gaugeLabel, lastTitle
	local function squeeze(p, lo, hi, title)
		gauge.Visible = p ~= nil
		if p then
			if lastTitle ~= title then
				lastTitle, gaugeLabel = title, Ui.translate(title)
			end
			lo, hi = lo or 0.6, hi or 0.8
			good.Position, good.Size = UDim2.fromScale(lo, 0), UDim2.fromScale(hi - lo, 1)
			needle.Position = UDim2.fromScale(math.clamp(p, 0, 1), 0.5)
			needle.BackgroundColor3 = if p > hi then C.sore else C.white
		end
	end
	local lastDay, lastCash, lastN, lastCrew
	return function(dt, day, clear, reading, watching, hideLesson, atBench)
		if day and day.open then
			local turn = if crew.text and os.clock() % 8 >= 5 then crew else nil
			if day ~= lastDay or day.cash ~= lastCash or day.done ~= lastN or turn ~= lastCrew then
				goal.TextColor3 = if turn then turn.color else C.star
				goal.Text = if turn then turn.text else Ui.format("DayProgress", "Day %d   %d/%d   $%d/%d", day.n, day.done, day.size, day.cash, day.target)
				lastDay, lastCash, lastN, lastCrew = day, day.cash, day.done, turn
			end
		elseif lastDay then
			goal.Text, lastDay = "", nil
		end
		local height = panel.AbsoluteSize.Y * WIDTH / math.max(panel.AbsoluteSize.X, 1)
		local lesson = if hideLesson or watching then nil else hint
		local told = notice
		local left = height // LINE - (if lesson then #lesson.lines else 0) -- the rows a notice can have under the lesson
		if lesson and (gauge.Visible or left < 1) then
			told = nil
		end
		-- The wallet covers the far right stand. Keep messages (including locked tool hints) and the lesson.
		local m = lesson or told
		panel.Visible = (not watching or notice ~= nil) and (not atBench or m ~= nil)
			and (clear or reading ~= nil or gauge.Visible)
		if not panel.Visible then
			return
		end
		local showCard = card ~= nil and not reading and not m and not gauge.Visible
		look.button.Visible = showCard
		wallet.Visible = not (reading or m or showCard or gauge.Visible)
		label.Visible = not wallet.Visible and not showCard
		local title = if gauge.Visible then gaugeLabel elseif told then nil else reading
		local both = lesson ~= nil and told ~= nil
		under.Visible = title ~= nil and m ~= nil or both
		label.TextYAlignment = if gauge.Visible or under.Visible then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
		if title then
			label.Text, label.TextColor3 = title, if gauge.Visible then C.white else C.star
		end
		if showCard then
			look.label.Text = card.name
			card.time -= dt
			if card.time <= 0 then
				card = nil
			end
		end
		local top = if both then LINE * #lesson.lines else UNDER
		under.Position, under.Size = UDim2.fromOffset(0, top), UDim2.new(1, 0, 1, -top)
		local function write(m, body, rows: number)
			local duration = Reading.seconds(m.text)
			local count = math.ceil(#m.lines / rows)
			local page = math.floor(m.elapsed / math.max(2.5, duration / count)) + 1
			if page > count then
				m.elapsed, page = 0, 1
				if m == notice then
					notice = nil
				end
			end
			body.TextColor3 = m.color or C.white
			body.Text = table.concat(m.lines, "\n", (page - 1) * rows + 1, math.min(page * rows, #m.lines))
			m.elapsed += dt
		end
		if both then
			write(lesson, label, #lesson.lines)
			write(told, under, math.min(left, 4))
		elseif m then
			write(m, if title then under else label, math.clamp((height - (if title then UNDER else 0)) // LINE, 2, 4))
		end
	end, squeeze, panel
end

return Phone
