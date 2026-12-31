-- PassKeys: a game pass as this client shows it: do we have it (the attribute server/Passes sets), its price, Roblox's window to buy it.
-- The Starter Pack and a play of the minigame and Nose Plugs (Config.STARTER, Config.AFTER, Config.PLUGS: developer products) go by the same functions. Without an id there is no price, and what has no price
-- is not shown anywhere; in the owner's test salon the new offers cost "TEST" and are put on for free (server/OwnerTools).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))

local PassKeys = {}

local player = Players.LocalPlayer
local prices = {} -- [pass] = its price as text, false = not for sale (that changes on Roblox's side: nothing to change here then)

local STARTER = Config.STARTER
local TRIAL = { [STARTER.pass] = true, fancyCard = true, matchingGloves = true } -- free in the test salon
local PRODUCTS = { [STARTER.pass] = STARTER.product, afterPlay = Config.AFTER.product, nosePlugs = Config.PLUGS.product }
local paid = false -- Roblox took the Robux for the Starter Pack: the receipt is on its way, and nobody pays twice meanwhile
if STARTER.product > 0 then
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, product, bought)
		paid = paid or (bought and product == STARTER.product)
	end)
end

function PassKeys.has(pass: string): boolean
	return player:GetAttribute(Config.passAttribute(pass)) == true
end

function PassKeys.changed(pass: string, fn: () -> ()): RBXScriptConnection
	return player:GetAttributeChangedSignal(Config.passAttribute(pass)):Connect(fn)
end

-- "99" with the Robux sign; nil while it is not known or not for sale. found() is called when it comes in later.
-- The counter and catalogue can both be open while the same lookup is in flight.
local waiting = {}
function PassKeys.price(pass: string, found: () -> ()): string?
	local starter = pass == STARTER.pass
	local id = PRODUCTS[pass] or Config.PASSES[pass]
	if starter and STARTER.off then
		return nil -- shelved: no price, so it is shown nowhere
	elseif TRIAL[pass] and player:GetAttribute("TestingSalon") then
		return "TEST"
	elseif starter and (paid or player:GetAttribute(Config.passAttribute(pass)) ~= false) then
		return nil -- once per account: theirs already, or their account has not been read yet
	elseif type(id) ~= "number" or id <= 0 then
		return nil
	elseif prices[pass] ~= nil then
		return prices[pass] or nil
	elseif waiting[pass] then
		waiting[pass][found] = true
		return nil
	end
	local listeners = { [found] = true }
	waiting[pass] = listeners
	task.defer(function()
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, if PRODUCTS[pass] then Enum.InfoType.Product else Enum.InfoType.GamePass)
		waiting[pass] = nil
		if not ok or not info then
			return -- try again the next time somebody looks
		elseif not info.IsForSale then
			prices[pass] = false
		elseif type(info.PriceInRobux) == "number" then
			prices[pass] = utf8.char(0xE002) .. " " .. info.PriceInRobux
			for refresh in listeners do
				task.spawn(refresh)
			end
		end
	end)
	return nil
end

-- Its price is on screen (for the funnels), or will be as soon as Roblox answers.
function PassKeys.offered(pass: string)
	if not PassKeys.has(pass) and PassKeys.price(pass, function() PassKeys.offered(pass) end) then
		Lobby.hint("offer", pass)
	end
end

function PassKeys.buy(pass: string)
	if player:GetAttribute("TestingSalon") then -- never Robux here: the pass is put on for free (the dev menu takes it off)
		if (TRIAL[pass] or Config.PASSES[pass]) and not PassKeys.has(pass) then
			task.spawn(pcall, function()
				Net.get().Request:InvokeServer("dev", pass, Lobby.stream(player.UserId))
			end)
		end
		return
	elseif PassKeys.has(pass) or (PRODUCTS[pass] and not PassKeys.price(pass, function() end)) then
		return
	end
	Lobby.hint("prompt", pass)
	if PRODUCTS[pass] then
		MarketplaceService:PromptProductPurchase(player, PRODUCTS[pass])
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, Config.PASSES[pass])
end

return PassKeys
