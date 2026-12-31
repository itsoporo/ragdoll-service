-- Game passes (Config.PASSES): who owns what. Roblox is asked, and a pass another player gifted (Passes.gifted) counts too; nothing a client says does.
-- The answer also stands in a player attribute (jewelryBox -> JewelryBox), for the screens only (client/PassKeys): the rules ask here.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Analytics = require(script.Parent.Analytics)

local Passes = {}

local AGAIN = 10 -- seconds between questions while Roblox does not answer
local RECHECK = 120 -- seconds between questions about the passes they do not have
local known = setmetatable({}, { __mode = "k" }) -- [player] = {[pass name] = owns it}
local simulated = {}
local given = setmetatable({}, { __mode = "k" }) -- [player] = {[pass name] = true}: gifted by another player (their account, server/Save)

-- A pass without an id (Config.PASSES): nobody's, and Roblox is not asked. For a playtest in Studio with several players, set the attribute
-- Test_<pass> on one of them from the server (Test_matchingGloves = true).
local function studio(player, pass): boolean
	return RunService ~= nil and RunService:IsStudio() and player:GetAttribute("Test_" .. pass) == true
end

-- What is known without asking: true, false, or nil (Roblox has not said yet). Never yields.
function Passes.known(player: Player, pass: string): boolean?
	if simulated[player] then
		return simulated[player][pass] == true
	elseif given[player] and given[player][pass] then
		return true
	elseif (Config.PASSES[pass] or 0) <= 0 then
		return studio(player, pass)
	end
	return (known[player] or {})[pass]
end

-- The owner's test salon: nothing there is real, and nobody else is in it.
function Passes.testing(player: Player): boolean
	return simulated[player] ~= nil
end

local function display(player, pass)
	player:SetAttribute(Config.passAttribute(pass), Passes.known(player, pass) == true)
end

-- Server/Save, whenever it reads the account record: the passes somebody gave them. A gift is never taken back.
function Passes.gifted(player: Player, passes)
	given[player] = passes
	for pass in passes or {} do
		display(player, pass)
	end
	display(player, Config.STARTER.pass) -- (false is an answer too: until there is one it is not offered)
end

-- OwnerTools sets this only between releasing the real lease and reopening a real save.
function Passes.simulate(player: Player, passes)
	simulated[player] = passes
	player:SetAttribute("TestingSalon", passes ~= nil)
	for pass in Config.PASSES do
		display(player, pass)
	end
	display(player, Config.STARTER.pass)
end

-- true, false, or nil when Roblox does not answer. Yields until it is known once; fresh = ask again.
function Passes.owns(player: Player, pass: string, fresh: boolean?): boolean?
	if simulated[player] and not fresh then
		return simulated[player][pass] == true
	end
	if given[player] and given[player][pass] then
		return true
	end
	if (Config.PASSES[pass] or 0) <= 0 then
		return studio(player, pass)
	end
	local mine = known[player] or {}
	known[player] = mine
	if mine[pass] == nil or fresh then
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.PASSES[pass])
		if ok then
			mine[pass] = mine[pass] or has == true -- (an answer from before the purchase may come after it)
			display(player, pass)
		elseif fresh and mine[pass] == false then
			mine[pass] = nil -- a pre-purchase "no" must not prevent a retry after an outage
		end
	end
	return mine[pass]
end

local function askAll(player: Player)
	if RunService and RunService:IsStudio() then
		player.AttributeChanged:Connect(function(name)
			local pass = string.match(name, "^Test_(%w+)$")
			if pass then
				display(player, pass)
			end
		end)
	end
	for pass in Config.PASSES do
		while Passes.owns(player, pass) == nil and player.Parent do
			task.wait(AGAIN)
		end
	end
	while player.Parent do -- one may be bought on the website meanwhile: no event says so
		task.wait(RECHECK)
		for pass in Config.PASSES do
			if player.Parent and not simulated[player] and (known[player] or {})[pass] ~= true then
				Passes.owns(player, pass, true)
			end
		end
	end
end

function Passes.start()
	-- bought while playing. The event only says when to ask: the answer is Roblox's.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		for pass, passId in Config.PASSES do
			if bought and passId == id then
				local had = (known[player] or {})[pass] == true or (given[player] or {})[pass] == true
				if Passes.owns(player, pass, true) and not had then
					Analytics.sold(player, pass)
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(askAll)
	for _, player in Players:GetPlayers() do
		task.spawn(askAll, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
end

return Passes
