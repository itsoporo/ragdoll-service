-- PassKeys: a game pass as this client shows it: do we have it (the attribute server/Passes sets), its price, Roblox's window to buy it.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PassKeys = {}

local player = Players.LocalPlayer
local prices = {} -- [pass] = its price as text, false = not for sale (that changes on Roblox's side: nothing to change here then)

function PassKeys.has(pass: string): boolean
	return player:GetAttribute(Config.passAttribute(pass)) == true
end

function PassKeys.changed(pass: string, fn: () -> ()): RBXScriptConnection
	return player:GetAttributeChangedSignal(Config.passAttribute(pass)):Connect(fn)
end

-- "99" with the Robux sign; nil while it is not known or not for sale. found() is called when it comes in later.
function PassKeys.price(pass: string, found: () -> ()): string?
	if prices[pass] == nil then
		prices[pass] = false
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, Config.PASSES[pass], Enum.InfoType.GamePass)
			if not ok then
				prices[pass] = nil -- asked again the next time somebody looks
			elseif info.IsForSale and info.PriceInRobux then
				prices[pass] = utf8.char(0xE002) .. " " .. info.PriceInRobux
				found()
			end
		end)
	end
	return prices[pass] or nil
end

function PassKeys.buy(pass: string)
	if player:GetAttribute("TestingSalon") then
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, Config.PASSES[pass])
end

return PassKeys
