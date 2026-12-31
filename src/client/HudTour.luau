-- HudTour: the first look at a page, one thing at a time: all of it dimmed but one part, a ring round that, a short note with SKIP and NEXT.
-- The closing card (HudDay) and the builder (HudBuild) walk their own steps through it.
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local Ui = require(script.Parent:WaitForChild("Ui"))

local C, F = Ui.C, Ui.F
local px = UDim2.fromOffset
local FAR = 2000
local HudTour = {}

-- p: {parent, w, h = its size in its own px, pocket, bw, bh = the most the note may take (it is as big as its words), tall = the keys go under the words and the note beside what it explains, onNext(), onSkip()}
-- -> {root, skip, next = keys, show(words, parts of the page)}
function HudTour.new(p)
	local pocket, W, H, bw, bh = p.pocket, p.w, p.h, p.bw, p.bh
	local root = Ui.frame({ Name = "Tour", Parent = p.parent, Size = UDim2.fromScale(1, 1), ZIndex = 50 })
	Ui.new("TextButton", { Name = "Backdrop", Parent = root, Position = px(-FAR, -FAR), Size = px(W + 2 * FAR, H + 2 * FAR), Text = "", AutoButtonColor = false, Selectable = false, BackgroundTransparency = 1, ZIndex = 1 })
	local dim = {}
	for i = 1, 4 do
		dim[i] = Ui.frame({ Parent = root, BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 1 })
	end
	local ring = Ui.frame({ Name = "TourRing", Parent = root, ZIndex = 2 }, { Ui.corner(if pocket then 10 else 16), Ui.stroke(if pocket then 4 else 7, C.star) })
	local arrow = Ui.glyph(root, "right", if pocket then 22 else 40, C.star, nil, 5) -- on the edge of the note, at what it explains
	arrow.Name = "TourArrow"
	local edge = if pocket then 10 else 20
	local kh, skipW, nextW = if pocket then 68 else 72, if pocket then 96 else 150, if pocket then 124 else 190 -- (kh: no smaller than a thumb)
	local note, inside = Ui.card({ Name = "TourNote", Parent = root, Size = px(bw, bh), color = C.note, corner = 10, shadow = if pocket then 4 else 7, ZIndex = 3 })
	local want = if not pocket then 36 elseif p.tall then 24 else 20
	local words = Ui.text({ Name = "TourText", Parent = inside, AutoLocalize = false, Text = "", TextSize = want, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local keyY, keyUp = if p.tall then 1 else 0.5, if p.tall then -edge else 0
	local keyAt = Vector2.new(1, keyY)
	local api = { root = root }
	api.skip = Ui.key({ Name = "TourSkip", Parent = inside, AnchorPoint = keyAt, Position = UDim2.new(1, -2 * edge - nextW, keyY, keyUp), Size = px(skipW, kh), text = "SKIP", textSize = if pocket then 18 else 28, font = F.key, variant = "paper", ZIndex = 4, onClick = p.onSkip })
	api.next = Ui.key({ Name = "TourNext", Parent = inside, AnchorPoint = keyAt, Position = UDim2.new(1, -edge, keyY, keyUp), Size = px(nextW, kh), text = "NEXT", textSize = if pocket then 20 else 32, font = F.key, ZIndex = 4, onClick = p.onNext })

	-- Where something stands on the page, worked out from how it was laid out: the page may still be dropping in.
	local function spot(o): (number, number, number, number)
		if o == p.parent then
			return 0, 0, W, H
		end
		local x, y, w, h = spot(o.Parent)
		local pos, size, anchor = o.Position, o.Size, o.AnchorPoint
		local ow, oh = w * size.X.Scale + size.X.Offset, h * size.Y.Scale + size.Y.Offset
		return x + w * pos.X.Scale + pos.X.Offset - anchor.X * ow, y + h * pos.Y.Scale + pos.Y.Offset - anchor.Y * oh, ow, oh
	end

	-- Sets the words as large as the note's limits allow -> the size of the note round them.
	local function fit(text: string): (number, number)
		local keys = nextW + edge + if api.skip.button.Visible then skipW + edge else 0
		local side, air = 2 * edge + 12 + (if p.tall then 0 else keys), if p.tall or not pocket then edge else 4
		local under = if p.tall then kh + edge else 0
		local size, m = want + 1, nil
		repeat
			size -= 1
			m = TextService:GetTextSize(text, size, Enum.Font.BuilderSansBold, Vector2.new((bw - side) / 1.04, 1e4)) -- a touch wider than F.body, and 4% to spare: at another UIScale the letters are not exactly as wide
		until m.Y <= bh - under - 2 * air or size <= Ui.floor
		local w, h = math.ceil(m.X * 1.04), math.max(math.ceil(m.Y), if p.tall then 0 else kh)
		words.Text, words.TextSize, words.Position, words.Size = text, size, px(edge + 6, air), px(w, h)
		return math.max(w + side, keys + edge), h + under + 2 * air
	end

	local placed = false
	function api.show(text: string, parts: { GuiObject })
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, part in parts do
			local x, y, w, h = spot(part)
			x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x + w), math.max(y1, y + h)
		end
		local air = if pocket then 9 else 14
		x0, y0, x1, y1 = x0 - air, y0 - air, x1 + air, y1 + air
		local glide = placed and not GuiService.ReducedMotionEnabled -- the first box is simply there; after it they slide
		placed = true
		local function move(o, pos: UDim2, size: UDim2?)
			local goal = { Position = pos, Size = size }
			if glide then
				Ui.tw(o, 0.3, goal, Ui.QUAD, Ui.OUT)
			else
				for key, v in goal do
					o[key] = v
				end
			end
		end
		move(dim[1], px(-FAR, -FAR), px(W + 2 * FAR, y0 + FAR))
		move(dim[2], px(-FAR, y1), px(W + 2 * FAR, H - y1 + FAR))
		move(dim[3], px(-FAR, y0), px(x0 + FAR, y1 - y0))
		move(dim[4], px(x1, y0), px(W - x1 + FAR, y1 - y0))
		move(ring, px(x0, y0), px(x1 - x0, y1 - y0))
		local gap = if pocket then 8 else 18
		local nw, nh = fit(Ui.translate(text))
		local size = px(nw, nh)
		if p.tall and x0 - gap - nw >= 0 then -- (the builder's drawer is as high as the screen: only beside it is there room)
			move(note, px(x0 - gap - nw, math.clamp((y0 + y1 - nh) / 2, gap, H - nh - gap)), size)
			arrow.Rotation = 0
			move(arrow, px(x0 - gap / 2, math.clamp((y0 + y1) / 2, gap, H - gap)))
		else
			local under = y0 + y1 < H
			move(note, px(math.clamp((x0 + x1 - nw) / 2, 0, W - nw), if under then y1 + gap else y0 - gap - nh), size)
			arrow.Rotation = if under then -90 else 90
			move(arrow, px((x0 + x1) / 2, if under then y1 + gap / 2 else y0 - gap / 2))
		end
	end
	return api
end

return HudTour
