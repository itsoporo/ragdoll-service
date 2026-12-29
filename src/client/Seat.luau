-- Seat: builds a customer chair from shared/Chairs into a "Chair<i>" model: "Stand" stays put, "Swivel" turns with the customer
-- (init.client spins it by its PrimaryPart). Calling it again swaps the chair.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chairs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Chairs"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local Seat = {}

function Seat.build(m: Model, id: string, i: number)
	for _, name in { "Stand", "Swivel" } do
		local old = m:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local stand, swivel = Kit.model(m, "Stand"), Kit.model(m, "Swivel")
	for _, p in Chairs.get(id).parts do
		local parent = if p.spin then swivel else stand
		local cf, material = Config.CHAIRS[i] * p.cf, (Enum.Material :: any)[p.material]
		local props = if p.shine then { Reflectance = p.shine } else nil
		local part
		if p.shape == "cyl" then
			part = Kit.cyl(parent, "Chair", p.size.X, p.size.Y, cf, p.color, material, props)
		elseif p.shape == "ball" then
			part = Kit.ball(parent, "Chair", p.size, cf, p.color, material, props)
		else
			part = Kit.box(parent, "Chair", p.size, cf, p.color, material, props)
		end
		if p.spin and not swivel.PrimaryPart then
			swivel.PrimaryPart = part
		end
	end
end

return Seat
