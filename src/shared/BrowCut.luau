-- Eyebrow slits, pure: the grid both brows are cut on, the slits a customer can ask for, and how a cut is judged.
-- Shared by the server (state, orders, score) and the client (Brows, Tools, ticket). See design/ARCHITECTURE.md.
--
-- One list of cells for both brows: side 1 = LEFT AS THE STYLIST SEES IT (+X, bone BrowR), side 2 = right (-X, BrowL).
-- Columns run from the nose end (1) to the temple end, rows from the bottom edge (1) to the top. The grid is the same for
-- every brow shape, so scores never depend on the face. Cell values: 1 hair, 0 shaved, 2 drawn back in with the pencil.
local BrowCut = {}

local COLS, ROWS = 32, 5
local SIDE = COLS * ROWS
BrowCut.COLS, BrowCut.ROWS, BrowCut.SIDE, BrowCut.N = COLS, ROWS, SIDE, SIDE * 2
BrowCut.WIDTH = 4 -- columns an ordered slit is wide
BrowCut.LEAN = 5 -- columns between the bottom and the top of a slanted one
BrowCut.SIDE_NAME = { "Left", "Right" }
-- How far from the tip each tool takes hair, studs (a column is about 0.02): the trimmer cuts a slit, scissors a much wider gap.
BrowCut.BLADE = { trimmer = 0.032, scissors = 0.042, safetyscissors = 0.048, barberscissors = 0.045, proscissors = 0.048, browpencil = 0.035 }

local SPOTS = { { 0.26, "inner" }, { 0.5, "middle" }, { 0.74, "outer" } }

function BrowCut.cell(side: number, col: number, row: number): number
	return (side - 1) * SIDE + (col - 1) * ROWS + row
end

-- side, column, row
function BrowCut.at(cell: number): (number, number, number)
	local i = cell - 1
	return i // SIDE + 1, i % SIDE // ROWS + 1, i % ROWS + 1
end

function BrowCut.full(): { number }
	return table.create(BrowCut.N, 1)
end

function BrowCut.encode(brow: { number }): string
	return table.concat(brow)
end

-- Anything but a whole list (an older snapshot) is a pair of untouched brows.
function BrowCut.decode(s: any): { number }
	if type(s) ~= "string" or #s ~= BrowCut.N or string.find(s, "[^012]") then
		return BrowCut.full()
	end
	local brow = table.create(BrowCut.N)
	for i = 1, #s do
		brow[i] = string.byte(s, i) - 48
	end
	return brow
end

-- Would setting this cell change it? The razor (0) takes hair and pencil, the pencil (2) only fills what was shaved.
function BrowCut.takes(value: number?, to: number): boolean
	return value ~= nil and (if to == 0 then value ~= 0 else value == 0)
end

-- One brow service: { kind, style = "left" | "right" | "both", slits = {{ side, at = 0..1, slant = -1 | 0 | 1 }}, label }.
-- slant 1 = the top leans to the temple. simple = the first one after the purchase: a single straight slit.
function BrowCut.order(rng: Random, simple: boolean?)
	local side, roll = rng:NextInteger(1, 2), rng:NextNumber()
	local slant = if simple or rng:NextNumber() < 0.4 then 0 elseif rng:NextNumber() < 0.65 then 1 else -1
	local slits, style, label = {}, string.lower(BrowCut.SIDE_NAME[side]), "Brow Slit: " .. BrowCut.SIDE_NAME[side]
	if simple or roll < 0.5 then
		local spot = SPOTS[if simple then 3 else rng:NextInteger(1, 3)][1]
		slits = { { side = side, at = spot, slant = slant } }
	elseif roll < 0.75 then
		slits = { { side = side, at = SPOTS[2][1], slant = slant }, { side = side, at = SPOTS[3][1] + 0.04, slant = slant } }
		label = "2 Brow Slits: " .. BrowCut.SIDE_NAME[side]
	else
		local spot = SPOTS[rng:NextInteger(2, 3)][1]
		slits = { { side = 1, at = spot, slant = slant }, { side = 2, at = spot, slant = slant } }
		style, label = "both", "Brow Slits: Both"
	end
	return { kind = "brows", style = style, slits = slits, label = label }
end

-- The slits a customer ordered, nil if none.
function BrowCut.slitsOf(order)
	for _, s in order.services do
		if s.kind == "brows" then
			return s.slits
		end
	end
	return nil
end

-- "LEFT: outer, slanted" - the words over the ticket's picture.
function BrowCut.describe(s): string
	local spots, slant = {}, 0
	for _, slit in s.slits do
		local best = SPOTS[1]
		for _, spot in SPOTS do
			best = if math.abs(spot[1] - slit.at) < math.abs(best[1] - slit.at) then spot else best
		end
		if not table.find(spots, best[2]) then
			table.insert(spots, best[2])
		end
		slant = slit.slant
	end
	return string.upper(s.style) .. ": " .. table.concat(spots, " + ") .. (if slant ~= 0 then ", slanted" else ", straight")
end

local function middle(slit, row: number): number
	return 1 + slit.at * (COLS - 1) + slit.slant * BrowCut.LEAN * ((row - 1) / (ROWS - 1) - 0.5)
end

-- {[cell] = true} of the slits asked for.
function BrowCut.target(slits): { [number]: boolean }
	local out = {}
	for _, slit in slits do
		for row = 1, ROWS do
			local first = math.floor(middle(slit, row) - BrowCut.WIDTH / 2 + 1)
			for col = math.max(1, first), math.min(COLS, first + BrowCut.WIDTH - 1) do
				out[BrowCut.cell(slit.side, col, row)] = true
			end
		end
	end
	return out
end

-- The same with two columns of slack either way: hair gone outside of it is a slip (red on the ticket).
function BrowCut.near(slits): { [number]: boolean }
	local out = {}
	for cell in BrowCut.target(slits) do
		local side, col, row = BrowCut.at(cell)
		for c = math.max(1, col - 2), math.min(COLS, col + 2) do
			out[BrowCut.cell(side, c, row)] = true
		end
	end
	return out
end

-- The only shapes a brow can be given, as a list of cells, or nil: slit `k` of the order (the trimmer), one fixed gap in a brow (scissors: wider than
-- a slit) or all of it (to = 2, the pencil). Players never say which cells, so nobody can draw in a brow (design/ARCHITECTURE.md).
function BrowCut.preset(slits, to: number, side: number, k: number?): { number }?
	local out = {}
	if to == 2 then
		for cell = (side - 1) * SIDE + 1, side * SIDE do
			table.insert(out, cell)
		end
		return out
	end
	local asked = if k then { slits and slits[k] } else { { side = side, at = 0.44, slant = 0 }, { side = side, at = 0.56, slant = 0 } }
	for cell in BrowCut.target(asked) do
		table.insert(out, cell)
	end
	return if #out > 0 then out else nil
end

-- Has so much gone, or so far off, that the pencil has to draw some back in before the slits can be right?
function BrowCut.slipped(brow: { number }, slits): boolean
	local near, bare, stray = BrowCut.near(slits), 0, 0
	for cell, v in brow do
		if v == 0 then
			bare += 1
			stray += if near[cell] then 0 else 1
		end
	end
	return stray > 2 * ROWS * #slits or bare > 1.6 * BrowCut.WIDTH * ROWS * #slits
end

-- Connected bare patches: { side, n, col = mean column, lean = columns from bottom to top, width, through = 0..1 }.
function BrowCut.patches(brow: { number })
	local seen, out = {}, {}
	for start = 1, BrowCut.N do
		if brow[start] ~= 0 or seen[start] then
			continue
		end
		seen[start] = true
		local side = BrowCut.at(start)
		local stack, n, sumC, sumR, sumRR, sumCR, lo, hi = { start }, 0, 0, 0, 0, 0, ROWS, 1
		while #stack > 0 do
			local _, col, row = BrowCut.at(table.remove(stack) :: number)
			n += 1
			sumC += col
			sumR += row
			sumRR += row * row
			sumCR += col * row
			lo, hi = math.min(lo, row), math.max(hi, row)
			for c = math.max(1, col - 1), math.min(COLS, col + 1) do
				for r = math.max(1, row - 1), math.min(ROWS, row + 1) do
					local cell = BrowCut.cell(side, c, r)
					if brow[cell] == 0 and not seen[cell] then
						seen[cell] = true
						table.insert(stack, cell)
					end
				end
			end
		end
		local spread = sumRR - sumR * sumR / n
		table.insert(out, {
			side = side, n = n, col = sumC / n, width = n / (hi - lo + 1), through = (hi - lo + 1) / ROWS,
			lean = if spread > 0 then (sumCR - sumC * sumR / n) / spread * (ROWS - 1) else 0,
		})
	end
	return out
end

-- 1 up to `good` away, `least` from `bad` on.
local function fall(err: number, good: number, bad: number, least: number): number
	return 1 - (1 - least) * math.clamp((err - good) / (bad - good), 0, 1)
end

-- How well one patch is the slit that was asked for, 0..1. Forgiving: the hands are floppy (4 columns = 0.07 studs).
local function fit(slit, p): number
	if p.side ~= slit.side then
		return 0
	end
	local wide = math.max(2.5 - p.width, 0) * 3 + math.max(p.width - 6, 0) -- a hairline is as wrong as a gap
	return p.through * fall(math.abs(p.col - middle(slit, (ROWS + 1) / 2)), 4, 11, 0) * fall(wide, 0, 8, 0)
		* fall(math.abs(p.lean - slit.slant * BrowCut.LEAN), 2, 5, 0.5)
end

local function count(brow: { number }, value: number): number
	local n = 0
	for _, v in brow do
		n += if v == value then 1 else 0
	end
	return n
end

-- 0..1: every slit asked for, matched to its best patch; hair gone anywhere else costs (a stray slit about 0.2), pencil a
-- little (never more than 0.1, so drawing a slip back in always pays).
function BrowCut.score(brow: { number }, slits): number
	local patches, sum = BrowCut.patches(brow), 0
	for _, slit in slits do
		local best, bestQ
		for i, p in patches do
			local q = fit(slit, p)
			if q > (bestQ or 0) then
				best, bestQ = i, q
			end
		end
		if best then
			sum += bestQ
			table.remove(patches, best)
		end
	end
	if sum == 0 then
		return 0
	end
	local stray = 0
	for _, p in patches do
		stray += p.n
	end
	return math.clamp(sum / #slits - 0.0125 * stray - math.min(0.1, 0.002 * count(brow, 2)), 0, 1)
end

-- Points off the total for brows nobody asked to touch.
function BrowCut.harm(brow: { number }): number
	return math.min(20, 0.3 * count(brow, 0) + 0.05 * count(brow, 2))
end

function BrowCut.selfTest()
	local N = BrowCut.N
	for cell = 1, N do
		assert(BrowCut.cell(BrowCut.at(cell)) == cell, "cell numbering")
	end
	local function shave(cells, brow: any?)
		local b = brow or BrowCut.full()
		for c in cells do
			b[c] = 0
		end
		return b
	end
	local function band(side, from, to, r0: number?, r1: number?)
		local out = {}
		for col = from, to do
			for row = r0 or 1, r1 or ROWS do
				out[BrowCut.cell(side, col, row)] = true
			end
		end
		return out
	end
	local score = BrowCut.score
	-- every order that can be rolled is doable, described, and scores full when cut as drawn
	local rng, styles = Random.new(3), {}
	for i = 1, 200 do
		local s = BrowCut.order(rng, i % 5 == 0)
		styles[s.style] = true
		assert(#s.slits >= 1 and #s.slits <= 2 and #BrowCut.describe(s) <= 34, "bad order " .. BrowCut.describe(s))
		assert(score(BrowCut.full(), s.slits) == 0, "untouched brows are worth nothing")
		local perfect = score(shave(BrowCut.target(s.slits)), s.slits)
		assert(perfect > 0.97, "the picture itself should score full, got " .. perfect .. " for " .. BrowCut.describe(s))
		assert(i % 5 ~= 0 or (#s.slits == 1 and s.slits[1].slant == 0), "the first one is simple")
	end
	assert(styles.left and styles.right and styles.both, "every side gets asked for")

	local one = { { side = 1, at = 0.5, slant = 0 } } -- middle column 16.5
	assert(score(shave(band(1, 19, 22)), one) > 0.95, "four columns off is still fine")
	local off = score(shave(band(1, 21, 24)), one)
	assert(off > 0.3 and off < 0.8, "six columns off is noticeably worse, got " .. off)
	assert(score(shave(band(2, 15, 18)), one) == 0, "the wrong brow")
	assert(score(shave(band(1, 3, 6)), one) == 0, "the wrong end")
	assert(score(shave(band(1, 13, 20)), one) > 0.6 and score(shave(band(1, 9, 24)), one) == 0, "too wide")
	assert(score(shave(band(1, 1, COLS)), one) == 0, "no brow left")
	local half = score(shave(band(1, 15, 18, 1, 3)), one)
	assert(half > 0.4 and half < 0.7, "a slit has to go right through, got " .. half)
	local lean = { { side = 1, at = 0.5, slant = 1 } }
	local straight = score(shave(band(1, 15, 18)), lean)
	assert(straight >= 0.45 and straight < 0.75, "straight instead of slanted, got " .. straight)
	assert(score(shave(BrowCut.target({ { side = 1, at = 0.5, slant = -1 } })), lean) < 0.6, "slanted the wrong way")

	-- count: a missing slit, a stray one on either brow, and drawing it back in
	local two = { { side = 1, at = 0.5, slant = 0 }, { side = 1, at = 0.78, slant = 0 } }
	local missing = score(shave(band(1, 15, 18)), two)
	assert(math.abs(missing - 0.5) < 0.03, "one of two slits is half, got " .. missing)
	local slip = shave(band(2, 10, 13), shave(band(1, 15, 18)))
	local extra = score(slip, one)
	assert(extra < 0.8 and extra > 0.6, "a stray slit costs, got " .. extra)
	assert(BrowCut.slipped(slip, one) and not BrowCut.slipped(shave(band(1, 19, 22)), one) and BrowCut.slipped(shave(band(1, 9, 24)), one), "what needs the pencil")
	for c in band(2, 10, 13) do
		assert(BrowCut.takes(slip[c], 2), "the pencil fills what was shaved")
		slip[c] = 2
	end
	assert(score(slip, one) > 0.93 and score(slip, one) < 1 and not BrowCut.slipped(slip, one), "drawn back in, nearly forgiven")
	assert(not BrowCut.takes(1, 2) and not BrowCut.takes(2, 2) and BrowCut.takes(2, 0) and not BrowCut.takes(0, 0) and not BrowCut.takes(nil, 0), "what changes a cell")

	-- what the tools may do: the slit as ordered, one gap per brow that goes right through, a whole brow filled
	local function preset(...)
		local out = {}
		for _, c in BrowCut.preset(...) :: { number } do
			out[c] = true
		end
		return out
	end
	assert(score(shave(preset(two, 0, 1, 2), shave(preset(two, 0, 1, 1))), two) > 0.97 and not BrowCut.preset(one, 0, 1, 2) and not BrowCut.preset(nil, 0, 1, 1), "slits nobody ordered cannot be cut")
	for side = 1, 2 do
		local gap = BrowCut.patches(shave(preset(nil, 0, side)))
		assert(#gap == 1 and gap[1].side == side and gap[1].through == 1 and gap[1].width > BrowCut.WIDTH, "the gap of the scissors")
		assert(#BrowCut.preset(one, 2, side) == SIDE and BrowCut.at(BrowCut.preset(one, 2, side)[1]) == side, "the pencil fills one brow")
	end

	assert(BrowCut.harm(BrowCut.full()) == 0 and BrowCut.harm(shave(band(1, 1, COLS))) == 20 and BrowCut.harm(slip) < 8, "harm")
	local again = BrowCut.decode(BrowCut.encode(slip))
	assert(#again == N and score(again, one) == score(slip, one), "snapshot")
	assert(BrowCut.decode(nil)[N] == 1 and BrowCut.decode("012")[1] == 1 and BrowCut.decode(string.rep("7", N))[1] == 1, "an older snapshot means whole brows")
end

return BrowCut
