-- PageTurn: the pages of the catalogue and the leaves turning between them.
-- A leaf folds over like paper on a table: its free edge travels from the outer edge of the right page across the spine to
-- the outer edge of the left one, the fold follows halfway. Right of the fold you see the next right page, on the folded part
-- the next left page. Nothing is ever stretched: both faces of the leaf are finished pages, moved and cut off at the fold.
-- Spreads are numbers (book order). A single-page book (phone) has no left page: the leaf curls away behind the binding.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Ui = require(script.Parent:WaitForChild("Ui"))
local C = Ui.C

local PageTurn = {}

local TIME = 0.35
local M = 4 -- room round a sheet for its outline
local Z = 50 -- ZIndex of the leaves (Z - 5 .. Z + 6)
local MAX = 3 -- leaves in the air at once

export type Slot = { x: number, y: number, w: number }

-- p: root (the open book), left (Slot, nil = one page), right (Slot), h, at (first spread), draw(spread, "L" | "R", parent),
-- onInput(input)?, onSettled()?
function PageTurn.new(p)
	local root: Frame, left: Slot?, right: Slot, h: number = p.root, p.left, p.right, p.h
	local at: number = p.at
	local shown = {} -- L, R: the sheets lying flat
	local leaves = {} -- oldest first: {lo, hi, goal, t, front, back, ...}; t = 0 lies right, 1 lies left
	local conn: RBXScriptConnection?
	local dirty = false
	local book = {}

	local function sheet(spread: number?, side: string, parent: Instance): Frame
		local s = if side == "L" then left or right else right
		local f = Ui.frame({ Name = "Sheet", Parent = parent, Size = UDim2.fromOffset(s.w, h), BackgroundColor3 = if spread then C.paper else C.paper2, ZIndex = 41 }, { Ui.corner(if left then 6 else 10), Ui.stroke(3) })
		local content = Ui.frame({ Name = "Content", Parent = f, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		if p.onInput then
			f.InputBegan:Connect(p.onInput)
		end
		if spread then
			p.draw(spread, side, content)
		end
		return f
	end

	local function lay(side: string, f: Frame)
		local s = if side == "L" then left :: Slot else right
		if shown[side] then
			shown[side]:Destroy()
		end
		f.Position = UDim2.fromOffset(s.x, s.y)
		f.Parent = root
		shown[side] = f
	end

	-- One face of a leaf: a window that ends at the fold, and in it the page as one flat picture (a plain window would not cut
	-- off the rotated squares of the price bursts).
	local function face(f: Frame)
		local window = Ui.frame({ Name = "Leaf", Parent = root, ClipsDescendants = true })
		window.Active = true -- the keys of the page underneath wait until the leaf has passed
		if p.onInput then
			window.InputBegan:Connect(p.onInput)
		end
		local flat = Ui.new("CanvasGroup", { Parent = window, BackgroundTransparency = 1, BorderSizePixel = 0, Size = f.Size + UDim2.fromOffset(2 * M, 2 * M) })
		f.Position = UDim2.fromOffset(M, M)
		f.Parent = flat
		return window, flat
	end

	-- A strip of ink that fades out along the keys {position, how dark}
	local function shade(parent: Instance, w: number, keys)
		local seq = {}
		for i, k in keys do
			seq[i] = NumberSequenceKeypoint.new(k[1], 1 - k[2])
		end
		return Ui.frame({ Name = "Shade", Parent = parent, Size = UDim2.new(0, w, 1, 0), BackgroundColor3 = C.ink, ZIndex = 5 }, { Ui.new("UIGradient", { Transparency = NumberSequence.new(seq) }) })
	end

	local function pose(leaf, rank: number)
		local a = (1 - math.cos(math.pi * leaf.t)) / 2 -- sine in and out
		local up = math.sin(math.pi * a) -- how far the paper stands off the table: every shadow is gone when it lies flat
		local outer = right.x + right.w
		local rim = if left then left.x else right.x
		local edge = outer + ((if left then left.x else right.x - right.w) - outer) * a -- the free edge
		local fold = (outer + edge) / 2
		local y = right.y + ((if left then left.y else right.y) - right.y) * a

		leaf.front.Position = UDim2.fromOffset(right.x - M, right.y - M)
		leaf.front.Size = UDim2.fromOffset(math.max(0, fold - right.x + M), h + 2 * M)
		local from = if left then edge - M else math.max(edge, right.x) - M
		leaf.back.Position = UDim2.fromOffset(from, y - M)
		leaf.back.Size = UDim2.fromOffset(math.max(0, fold - from), h + 2 * M)
		leaf.backFlat.Position = UDim2.fromOffset(edge - M - from, 0)
		leaf.crease.Position = UDim2.new(1, -3, 0, M)

		leaf.bend.Position = UDim2.new(1, -110, 0, M)
		leaf.curl.Position = UDim2.new(1, -190, 0, M)
		leaf.under.Position = UDim2.fromOffset(fold, right.y)
		leaf.under.Size = UDim2.fromOffset(math.clamp(outer - fold, 0, 120), h)
		local reach = math.clamp(edge - rim, 0, 60)
		leaf.ahead.Position = UDim2.fromOffset(edge - reach, y)
		leaf.ahead.Size = UDim2.fromOffset(reach, h)
		for _, s in { leaf.bend, leaf.curl, leaf.under, leaf.ahead } do
			s.BackgroundTransparency = 1 - up
		end
		-- on the right the lower spread lies on top, on the left the higher one
		leaf.front.ZIndex, leaf.under.ZIndex = Z - 2 * rank, Z - 1 - 2 * rank
		leaf.back.ZIndex, leaf.ahead.ZIndex = Z + 2 + 2 * rank, Z + 1 + 2 * rank
	end

	local function land(i: number)
		local leaf = table.remove(leaves, i)
		if leaf.goal == 0 then
			lay("R", leaf.frontSheet)
		elseif left then
			lay("L", leaf.backSheet)
		end
		for _, o in { leaf.front, leaf.back, leaf.under, leaf.ahead } do
			o:Destroy()
		end
	end

	local function settled()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		if dirty then
			book.refresh()
		end
		if p.onSettled then
			p.onSettled()
		end
	end

	local function place()
		for _, leaf in leaves do
			local rank = 0
			for _, other in leaves do
				rank += if other.lo < leaf.lo then 1 else 0
			end
			pose(leaf, rank)
		end
	end

	-- Moves everything in the air on by dt seconds.
	function book.step(dt: number)
		for i = #leaves, 1, -1 do
			local leaf = leaves[i]
			leaf.t = math.clamp(leaf.t + (if leaf.goal == 1 then dt else -dt) / TIME, 0, 1)
			if leaf.t == leaf.goal then
				land(i)
			end
		end
		place()
		if #leaves == 0 then
			settled()
		end
	end

	local function fade(to: number)
		for _, side in if left then { "L", "R" } else { "R" } do
			local old = shown[side]
			local flat = Ui.new("CanvasGroup", { Name = "Fade", Parent = root, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = Z, Size = old.Size + UDim2.fromOffset(2 * M, 2 * M), Position = old.Position - UDim2.fromOffset(M, M) })
			shown[side] = nil
			old.Position = UDim2.fromOffset(M, M)
			old.Parent = flat
			lay(side, sheet(to, side, root))
			Ui.tw(flat, 0.15, { GroupTransparency = 1 }, Ui.LIN)
			task.delay(0.15, flat.Destroy, flat)
		end
		at = to
		settled()
	end

	function book.turn(to: number)
		if to == at then
			return
		end
		local last = leaves[#leaves]
		if last and to == (if last.goal == 1 then last.lo else last.hi) then
			last.goal = 1 - last.goal -- changed their mind: the same leaf goes back
			at = to
			return
		end
		local goal = if to > at then 1 else 0
		for _, leaf in leaves do
			if leaf.goal ~= goal then
				while #leaves > 0 do
					land(1)
				end
				break
			end
		end
		-- windows do not cut inside a rotated frame, and the book swings while it opens
		if GuiService.ReducedMotionEnabled or root.Rotation ~= 0 then
			while #leaves > 0 do
				land(1)
			end
			fade(to)
			return
		end
		if #leaves == MAX then
			land(1)
		end

		local leaf: any = { lo = math.min(at, to), hi = math.max(at, to), goal = goal, t = 1 - goal }
		local frontSheet, backSheet
		if goal == 1 then
			frontSheet, shown.R = shown.R, nil
			backSheet = sheet(if left then to else nil, "L", root)
			lay("R", sheet(to, "R", root))
		else
			frontSheet = sheet(to, "R", root)
			if left then
				backSheet, shown.L = shown.L, nil
				lay("L", sheet(to, "L", root))
			else
				backSheet = sheet(nil, "L", root)
			end
		end
		leaf.frontSheet, leaf.backSheet = frontSheet, backSheet
		leaf.front = face(frontSheet)
		leaf.back, leaf.backFlat = face(backSheet)
		leaf.bend = shade(leaf.front, 110, { { 0, 0 }, { 0.6, 0.06 }, { 1, 0.34 } })
		leaf.curl = shade(leaf.back, 190, { { 0, 0 }, { 0.55, 0.14 }, { 0.82, 0.02 }, { 1, 0.36 } }) -- shadow, gleam, then the fold turning away
		leaf.under = shade(root, 120, { { 0, 0.5 }, { 0.35, 0.18 }, { 1, 0 } })
		leaf.ahead = shade(root, 60, { { 0, 0 }, { 1, 0.3 } })
		leaf.bend.Size -= UDim2.fromOffset(0, 2 * M)
		leaf.curl.Size -= UDim2.fromOffset(0, 2 * M)
		leaf.crease = Ui.frame({ Name = "Crease", Parent = leaf.back, Size = UDim2.new(0, 3, 1, -2 * M), BackgroundColor3 = C.ink, ZIndex = 6 })
		table.insert(leaves, leaf)
		at = to
		place()
		conn = conn or RunService.PreRender:Connect(book.step)
	end

	-- Draws the open pages again (money, stamps); waits for a turning leaf to land.
	function book.refresh()
		dirty = #leaves > 0
		if dirty then
			return
		end
		for side, f in shown do
			f.Content:ClearAllChildren()
			p.draw(at, side, f.Content)
		end
	end

	root.Destroying:Connect(function()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)

	lay("R", sheet(at, "R", root))
	if left then
		lay("L", sheet(at, "L", root))
	end
	return book
end

return PageTurn
