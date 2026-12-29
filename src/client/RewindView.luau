-- RewindView: a customer on screen goes back to an earlier state (the Time Stone, server/Rewind) while FxRewind runs over it. In place:
-- building them anew takes longer than the effect, and a phone has no memory for two of them. Private to CustomerView in all but name:
-- it resets what the view's parts remember beside the state. Hats and glasses that flew off stay off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local State = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomerState"))
local FxRewind = require(script.Parent:WaitForChild("FxRewind"))

local RewindView = {}

local STEPS = 5 -- redraws while the hair grows back

-- Everything but the hair, at once.
local function redraw(view)
	local st, skin, pores = view.state, view.skin, view.pores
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

-- snap = State.snapshot of the earlier state. Yields for `seconds`, as long as FxRewind.play was given.
function RewindView.play(view, snap, seconds: number)
	view.undone = snap -- (the state to keep if the view goes away half-way: init.client shelve)
	task.wait(FxRewind.CATCH)
	if view.dead then
		return
	end
	local st, from = view.state, view.state.hair
	State.rewind(st, snap)
	local cells, to = {}, table.clone(st.hair)
	for cell, len in to do
		if from[cell] ~= len then
			table.insert(cells, cell)
			st.hair[cell] = from[cell]
		end
	end
	redraw(view)
	for i = 1, STEPS do
		task.wait((seconds - FxRewind.CATCH - FxRewind.LET_GO) / STEPS)
		if view.dead then
			return
		end
		for _, cell in cells do
			st.hair[cell] = if i == STEPS then to[cell] else from[cell] + (to[cell] - from[cell]) * i / STEPS
		end
		if view.hair and #cells > 0 then
			view.hair:refresh(cells)
		end
		view.shed:sync()
		view.lumps:sync()
	end
	view.undone = nil
	view:express("surprised", 1.2)
end

return RewindView
