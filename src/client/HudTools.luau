-- HudTools: the mouse player's tools, loose down the right edge. Every tool you own as a drawing with its key; one click takes it.
-- The one the order needs next wears a pulsing orange ring. The tab folds the lot away and brings it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))

local Panel = {}

-- room: height it may take. pick(id) takes a tool ("hands" puts it down). folded / onFold(folded): folded away before, and told when that changes.
function Panel.new(parent: Instance, topY: number, room: number, pick: (string) -> (), folded: boolean, onFold: (boolean) -> ())
	local holder = Ui.frame({ Name = "ToolPanel", Parent = parent, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, topY), Size = UDim2.new(), ZIndex = 3, Visible = false })
	-- Active: a click between two tools is not a stroke on the customer behind
	local box = Ui.frame({ Name = "Tools", Parent = holder, Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 3 })
	local name = Ui.plate({ Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Visible = false, ZIndex = 9 })
	local panel = { tiles = {} }
	local shown = ""
	local tab

	local function fold()
		box.Visible, name.Visible = not folded, false
		tab.button.Position = if folded then UDim2.new(1, 0, 0, 20) else UDim2.fromOffset(-10, 20)
		tab.set(folded)
	end
	function panel.fold()
		folded = not folded
		fold()
		Ui.sfx(if folded then "towel" else "pick", 0.4)
		onFold(folded)
	end
	tab = Ui.foldTab(holder, UDim2.new(), Vector2.new(1, 0), "]", "right", 5, panel.fold)
	fold()

	function panel.setUnlocked(unlocked)
		local ids = {}
		for _, k in Config.TOOL_KEYS do
			local t = Config.TOOL_BY_ID[k[1]]
			if not t or Config.usable(t, unlocked) then
				table.insert(ids, k[1])
			end
		end
		local sig = table.concat(ids, " ")
		if sig == shown then
			return
		end
		shown = sig
		for _, tile in panel.tiles do
			tile.button:Destroy()
		end
		table.clear(panel.tiles)
		name.Visible = false
		local pitch = if #ids * 118 <= room then 118 else 90 -- a few big ones in one row down, or more, smaller, side by side
		local rows = math.max(1, room // pitch)
		local cols = math.ceil(#ids / rows)
		holder.Size = UDim2.fromOffset(cols * pitch, math.ceil(#ids / cols) * pitch)
		for i, id in ids do
			local x, y = ((i - 1) % cols + 0.5) * pitch, ((i - 1) // cols + 0.5) * pitch
			local tile = ToolIcon.tile(box, id, pitch - 14, UDim2.fromOffset(x, y), 4, true, true)
			panel.tiles[id] = tile
			tile.button.Activated:Connect(function()
				pick(id)
			end)
			tile.button.MouseEnter:Connect(function()
				local t = Config.TOOL_BY_ID[id]
				name.Text, name.Position, name.Visible = if t then t.name else "Empty hands", UDim2.fromOffset(-52, y), true
			end)
			tile.button.MouseLeave:Connect(function()
				if name.Position.Y.Offset == y then
					name.Visible = false
				end
			end)
		end
	end

	function panel.set(visible: boolean, held: string, nextTool: string?)
		holder.Visible = visible
		for id, tile in panel.tiles do
			tile.set(if id == held then "held" elseif id == nextTool then "next" else nil)
		end
	end

	-- the tools can be clicked
	function panel.shown(): boolean
		return holder.Visible and not folded
	end

	return panel
end

return Panel
