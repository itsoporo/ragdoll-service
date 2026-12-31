-- Filth: the dirt inside the shop (mold, hair, leak stains, cracked mirrors...), pictures hung on the walls and the floor where
-- shared/Repairs says, for whatever is not repaired yet. Drawn offline by tools/street/art.py into FilthData; 3.2 MB of frozen
-- images while there is any dirt, nothing once the shop is in order. Without them the room is only cleaner than it should be.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Repairs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Repairs"))
local StreetArt = require(script.Parent:WaitForChild("StreetArt"))

local Filth = {}

local art = nil -- the pictures, while something is dirty
local folder: Folder? = nil

local function show(tier: number, fixed: { [string]: boolean })
	local list = if tier > 0 then Repairs.art(tier, fixed) else {}
	if folder then
		folder:Destroy()
		folder = nil
	end
	if #list == 0 then
		if art and not Workspace.Salon:GetAttribute("Pretend") then -- (client/Montage wants them back in a second)
			art.drop()
			art = nil
		end
		return
	end
	if not art then
		art = StreetArt.new(require(script.Parent:WaitForChild("FilthData")))
		task.spawn(art.load)
	end
	local f = Instance.new("Folder")
	f.Name = "SalonFilth"
	for _, a in list do
		local p = art.hang(f, a)
		p.Name, p.CFrame = a.fix, a.cf
	end
	f.Parent = Workspace
	folder = f
end

function Filth.init()
	for _, c in Workspace:GetChildren() do -- a copy saved into the place (a preview's leftover) would never be cleaned
		if c.Name == "SalonFilth" then
			c:Destroy()
		end
	end
	task.spawn(function()
		local salon = Workspace:WaitForChild("Salon")
		local due = false
		local function update() -- a renovation changes both attributes
			if due then
				return
			end
			due = true
			task.defer(function()
				due = false
				show(salon:GetAttribute("Tier") or 0, Repairs.decode(salon:GetAttribute("Fixed")))
			end)
		end
		salon:GetAttributeChangedSignal("Tier"):Connect(update)
		salon:GetAttributeChangedSignal("Fixed"):Connect(update)
		update()
	end)
end

return Filth
