-- HudTools: the mouse player's tools, loose down the right edge, each a drawing with its key; one click takes it.
-- Only what the ticket takes shows (and the bare hand, and what is in it); the ALL TOOLS key under them opens the lot until it is closed,
-- and there what the order has no use for says so.
-- The one the order needs next wears a pulsing orange ring. The tab folds the lot away and brings it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))

local Panel = {}
local everything = false -- ALL TOOLS is open (kept when the HUD is rebuilt)

-- room: height it may take. pick(id) takes a tool ("hands" puts it down). folded / onFold(folded): folded away before, and told when that changes.
function Panel.new(parent: Instance, topY: number, room: number, pick: (string) -> (), folded: boolean, onFold: (boolean) -> (), pad: boolean?)
	local holder = Ui.frame({ Name = "ToolPanel", Parent = parent, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, topY), Size = UDim2.new(), ZIndex = 3, Visible = false })
	-- Active: a click between two tools is not a stroke on the customer behind
	local box = Ui.frame({ Name = "Tools", Parent = holder, Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 3 })
	local name = Ui.plate({ Parent = holder, AnchorPoint = Vector2.new(1, 0.5), TextSize = math.max(18, Ui.playFloor), Visible = false, ZIndex = 9 })
	local panel = { tiles = {} }
	local owned, need, held = {}, {}, "hands"
	local lent -- the tool that is only on loan (Shared.Taste)
	local shown = ""
	local tab, allKey
	-- R3 opens the full grid for one choice. Never inherit the mouse player's folds or filter.
	room = if pad then 660 else room - 64 -- the ALL TOOLS key hangs under the tiles

	local function fold()
		box.Visible, name.Visible = not folded, false
		tab.button.Position = if folded then UDim2.new(1, 0, 0, 20) else UDim2.fromOffset(-10, 20)
		tab.set(folded)
	end
	function panel.fold()
		if pad then
			return
		end
		folded = not folded
		fold()
		Ui.sfx(if folded then "towel" else "pick", 0.4)
		onFold(folded)
	end
	if pad then
		folded = false
	else
		tab = Ui.foldTab(holder, UDim2.new(), Vector2.new(1, 0), "right", 5, panel.fold)
		fold()
	end

	local function layout()
		local ids = {}
		for _, id in owned do
			if pad or everything or need[id] or id == held or id == "hands" then
				table.insert(ids, id)
			end
		end
		allKey.label.Text = if everything then "FEWER" else "ALL TOOLS"
		allKey.button.Visible = not pad and (everything or #ids < #owned)
		local pitch = if #ids * 118 <= room then 118 else 90 -- a few big ones in one row down, or more, smaller, side by side
		local rows = math.max(1, room // pitch)
		local sig = table.concat(ids, " ") .. ":" .. pitch .. ":" .. rows
		if sig == shown then
			return
		end
		shown = sig
		for _, tile in panel.tiles do
			tile.button:Destroy()
		end
		table.clear(panel.tiles)
		name.Visible = false
		local cols = math.ceil(#ids / rows)
		holder.Size = UDim2.fromOffset(cols * pitch, math.ceil(#ids / cols) * pitch)
		for i, id in ids do
			local x, y = ((i - 1) % cols + 0.5) * pitch, ((i - 1) // cols + 0.5) * pitch
			local tile = ToolIcon.tile(box, id, pitch - 14, UDim2.fromOffset(x, y), 4, not pad, true)
			panel.tiles[id] = tile
			if id == "hands" and not pad then
				panel.release = Ui.fitLabel(Ui.text({ Parent = tile.button, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(pitch - 4, 30), Text = "DROP", TextSize = math.max(17, Ui.playFloor), TextColor3 = Ui.C.paper, ZIndex = 9, Visible = false }, { Ui.outline(2) }))
			end
			tile.button.Activated:Connect(function()
				pick(id)
			end)
			local function showName()
				local t = Config.TOOL_BY_ID[id]
				name.Text, name.Position, name.Visible = if not t then "Empty hands" elseif id == lent then t.name .. " · on loan" else t.name, UDim2.fromOffset(-52, y), true
			end
			local function hideName()
				if name.Position.Y.Offset == y then
					name.Visible = false
				end
			end
			tile.button[if pad then "SelectionGained" else "MouseEnter"]:Connect(showName)
			tile.button[if pad then "SelectionLost" else "MouseLeave"]:Connect(hideName)
		end
	end
	allKey = Ui.key({ Name = "AllTools", Parent = box, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -7, 1, 8), Size = UDim2.fromOffset(170, 50), text = "ALL TOOLS", textSize = math.max(22, Ui.playFloor), ZIndex = 4, onClick = function()
		everything = not everything
		layout()
	end })

	function panel.resize(available: number)
		if not pad then
			room = available - 64
			layout()
		end
	end

	function panel.setUnlocked(unlocked)
		owned, lent = {}, unlocked.lent
		for _, k in Config.TOOL_KEYS do
			local t = Config.TOOL_BY_ID[k[1]]
			if not t or Config.usable(t, unlocked) then
				table.insert(owned, k[1])
			end
		end
		layout()
	end

	-- How far in from the right edge the tools reach: what else stands there keeps left of it.
	function panel.reach(): number
		return if not holder.Visible or folded then 80 else holder.Size.X.Offset + 96
	end

	-- needs: {[tool id] = true} the ticket takes, false = the order has no use for it (a new table when it changes)
	function panel.set(visible: boolean, inHand: string, nextTool: string?, needs: { [string]: boolean }?, gripping: boolean?)
		holder.Visible = visible
		if inHand ~= held or (needs or need) ~= need then
			held, need = inHand, needs or need
			layout()
		end
		for id, tile in panel.tiles do
			tile.set(if id == held then "held" elseif id == nextTool then "next" elseif need[id] == false then "off" else nil)
		end
		if panel.release then
			panel.release.Visible = gripping == true or held ~= "hands"
			panel.release.Text = if gripping then "LET GO" else "DROP"
		end
	end

	-- the tools can be clicked
	function panel.shown(): boolean
		return holder.Visible and not folded
	end

	return panel
end

return Panel
