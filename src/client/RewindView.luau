-- RewindView: a customer on screen goes back to an earlier state (the Time Stone, server/Rewind) while FxRewind runs over it. In place:
-- building them anew takes longer than the effect, and a phone has no memory for two of them. Private to CustomerView in all but name:
-- it resets what the view's parts remember beside the state. Glasses that flew off stay off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomerState"))
local FxRewind = require(script.Parent:WaitForChild("FxRewind"))

local RewindView = {}

local STEPS = 3 -- at most two in-between draws and the restored hair

-- Everything but the hair, at once.
local function redraw(view)
	local st, skin, pores = view.state, view.skin, view.pores
	view:_dropSheet()
	view.gloss = nil
	if skin then
		skin.peelY, skin.peelManual = nil, nil
		for _, layer in { "wash", "mask", "cream", "makeup" } do
			skin:_rebuild(layer)
		end
		skin:sync()
		for i, p in st.pimples do
			if not p.popped and not skin.halos[i] then
				view:_halo(i)
			end
		end
	end
	view.brows.brow = st.brow
	view.brows:_refresh(1)
	view.brows:_refresh(2)
	if pores then
		pores:reset()
	end
	view:_layStrip()
	view.popAnim, view.suckAnim, view.pickAnim, view.squeeze, view.suckP = {}, {}, nil, {}, {}
	view.poppingUntil = nil
	view.maskT = -100 -- it had time enough to set
	if view.gauze and not st.pimples[1].popped then
		view.patched = false
		for _, g in view.gauze do
			g[1].Transparency = 1
		end
	end
	for n, gem in view.gemBits do
		if not st.gems[n] then
			gem:Destroy()
			view.gemBits[n] = nil
		end
	end
	view.lumps.wiped = {}
end

-- Restore the authoritative state before yielding, even on a stalled phone. Only the drawing
-- interpolates: a new cut after the server hold expires must never be overwritten by a late frame.
function RewindView.play(view, snap, seconds: number)
	local start = os.clock()
	local st, from = view.state, view.state.hair
	State.rewind(st, snap)
	redraw(view)
	view.shed:sync()
	view.lumps:sync()
	view:express("surprised", 1.2)
	if not view.hair then
		return
	end
	local cells = {}
	for cell, len in st.hair do
		if from[cell] ~= len then
			table.insert(cells, cell)
		end
	end
	if #cells == 0 then
		return
	end

	-- Share the mesh and its draw buffers, but give the in-between frames their own lengths.
	local drawing = table.clone(view.hair)
	drawing.state = { hair = table.clone(from) }
	local step = (seconds - FxRewind.LET_GO - FxRewind.CATCH) / STEPS
	for i = 1, STEPS do
		local due = start + step * i
		local left = due - os.clock()
		if left > 0 then
			task.wait(left)
		end
		if view.dead then
			return
		elseif i == STEPS then
			view.hair:refresh(cells)
		elseif os.clock() < due + step then
			for _, cell in cells do
				drawing.state.hair[cell] = from[cell] + (st.hair[cell] - from[cell]) * i / STEPS
			end
			drawing:refresh(cells)
		end
	end
end

return RewindView
