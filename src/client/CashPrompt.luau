-- CashPrompt: a key with a price in salon cash was pressed and only the money is missing: Roblox's window for the smallest cash pack that
-- covers it (Config.cashPack). What is missing comes from the server's refusal, so nothing locked, sold out or somebody else's gets here.
-- Nothing is granted or ordered here: server/Purchases puts the cash in the till, and the same key pressed again buys the thing.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local CashPrompt = {}

CashPrompt.lesson = nil :: (() -> boolean)? -- is a lesson on? (init.client)

local player = Players.LocalPlayer
local OPEN, RECEIPT = 30, 15 -- seconds: one window at a time even if Roblox never says that it closed; paid, and the cash is on its way
local busy = 0 -- os.clock() until which no other window opens
local sold = {} -- [product] = Roblox said it is for sale

MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, _, bought)
	busy = if bought then os.clock() + RECEIPT else 0
end)

local function quiet(): boolean
	return Lobby.watch or Lobby.mode() == "compete" or player:GetAttribute("TestingSalon") == true or (CashPrompt.lesson ~= nil and CashPrompt.lesson())
end

local function forSale(product: number): boolean
	if not sold[product] then
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, product, Enum.InfoType.Product)
		sold[product] = ok and info and info.IsForSale ~= false and (info.PriceInRobux or 0) > 0 or nil
	end
	return sold[product] == true
end

-- short = the cash that is missing, nil if something else was in the way. Returns the line that says why the window is up, or nil: no
-- window, and the refusal's own words will do. May yield.
function CashPrompt.offer(short: number?): string?
	if not short or short <= 0 or os.clock() < busy or quiet() then
		return nil
	end
	local pack = Config.cashPack(short)
	busy = os.clock() + OPEN
	if not forSale(pack.product) or quiet() or not pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, pack.product) then
		busy = 0
		return nil
	end
	Lobby.hint("prompt", "cash")
	return Ui.format("NeedPack", "Need %s more. %s adds %s.", Ui.money(short), Ui.translate(pack.name), Ui.money(pack.cash))
end

return CashPrompt
