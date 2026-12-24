-- HudTools: the mouse player's tool panel, down the right edge under the till. Every tool you own with its picture and key;
-- one click takes it. The one the order needs next wears a pulsing orange ring.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local ToolIcon = require(script.Parent:WaitForChild("ToolIcon"))

local Panel = {}
local TILE, PITCH, EDGE = 72, 84, 12

-- room: height it may take. pick(id) takes a tool ("hands" puts it down).
function Panel.new(parent: Instance, topY: number, room: number, pick: (string) -> ())
	local holder, face = Ui.card({
		Name = "ToolPanel", Parent = parent, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, topY), Size = UDim2.new(),
		color = Ui.C.steel, corner = 22, shadow = 6, ZIndex = 3, Visible = false,
	})
	face.Active = true -- a click between two tiles is not a stroke on the customer behind
	local name = Ui.plate({ Parent = holder, AnchorPoint = Vector2.new(1, 0.5), Visible = false, ZIndex = 9 })
	local panel = { tiles = {} }
	local shown = ""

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
		local rows = math.max(1, (room - EDGE) // PITCH)
		local cols = math.max(3, math.ceil(#ids / rows))
		holder.Size = UDim2.fromOffset(cols * PITCH + EDGE, math.ceil(#ids / cols) * PITCH + EDGE)
		for i, id in ids do
			local x, y = EDGE / 2 + ((i - 1) % cols + 0.5) * PITCH, EDGE / 2 + ((i - 1) // cols + 0.5) * PITCH
			local tile = ToolIcon.tile(face, id, TILE, UDim2.fromOffset(x, y), 4, true)
			panel.tiles[id] = tile
			tile.button.Activated:Connect(function()
				pick(id)
			end)
			tile.button.MouseEnter:Connect(function()
				local t = Config.TOOL_BY_ID[id]
				name.Text, name.Position, name.Visible = if t then t.name else "Empty hands", UDim2.fromOffset(-10, y), true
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

	function panel.shown(): boolean
		return holder.Visible
	end

	return panel
end

return Panel
