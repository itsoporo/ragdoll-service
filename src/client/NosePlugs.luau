-- Nose Plugs, this client's side (the rules: server/NosePlugs): an ad for them, or Robux, and how long the plugs hold.
-- Sold for Robux in the play HUD's bubble (client/HudPlugs) and in Cash by Post (client/HudCash), once Roblox has told the price. The ad has a key in the
-- pause menu (client/HudPause): only with Config.PLUGS.ads, when there is an ad to show, and never in Compete (the clock would run on).
local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Lobby = require(script.Parent:WaitForChild("Lobby"))
local PassKeys = require(script.Parent:WaitForChild("PassKeys"))
local Ui = require(script.Parent:WaitForChild("Ui"))

local NosePlugs = {}

NosePlugs.pause = nil :: any -- client/HudPause puts itself here (it requires this module)

NosePlugs.OFFER = "Watch an ad: Nose Plugs, no sneezing for 30 minutes"
local PASS = "nosePlugs" -- its name in client/PassKeys and server/Analytics
local player = Players.LocalPlayer
local paid = 0 -- os.clock() until which nobody pays again: Roblox took the Robux, and the receipt is on its way or they are in
local closed -- called once Roblox's window has shut

-- Seconds the plugs in this salon still hold.
function NosePlugs.left(): number
	return math.max(0, (Lobby.shared.plugs or 0) - workspace:GetServerTimeNow())
end

-- In a test slot, and in Studio before the product exists: the server puts them in for the asking.
local function trying(): boolean
	return player:GetAttribute("TestingSalon") == true or (Config.PLUGS.product <= 0 and RunService:IsStudio())
end

-- Paid for a moment ago, and the receipt is still on its way.
function NosePlugs.coming(): boolean
	return NosePlugs.left() <= 0 and os.clock() < paid - Config.PLUGS.plugs + 60
end

local function needless(): boolean
	return NosePlugs.left() > 0 or os.clock() < paid or Lobby.watch
end

-- Is an ad ready for this player now? Asks Roblox, and may wait for it: only when there is a key to show for it.
local function ready(): boolean
	if not Config.PLUGS.ads or needless() or Lobby.mode() == "compete" then
		return false
	elseif trying() then
		return true
	elseif Config.PLUGS.product <= 0 then
		return false
	end
	local ok, yes = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player).AreAdsAllowed == true
			and AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo).AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
	end)
	return ok and yes and not needless()
end

function NosePlugs.check(found: () -> ())
	task.spawn(function()
		if ready() then
			found()
		end
	end)
end

-- What they cost, as text; nil = not for sale now. found() is called when the price comes in later.
function NosePlugs.price(found: () -> ()): string?
	if needless() then
		return nil
	end
	return if trying() then "TEST" else PassKeys.price(PASS, found)
end

-- The words on the key that buys them, in Cash by Post.
function NosePlugs.words(price: string): string
	return Ui.format("PlugsBuyShort", "Nose Plugs, 30 min: %s", price)
end

-- The player pressed that key. done() once Roblox's window has shut; the receipt puts the plugs in.
function NosePlugs.buy(done: (() -> ())?)
	if trying() then
		NosePlugs.watch(done or function() end)
	elseif NosePlugs.price(function() end) then
		closed = done
		PassKeys.buy(PASS)
	elseif done then
		done()
	end
end

if Config.PLUGS.product > 0 then
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, product, bought)
		if product == Config.PLUGS.product then
			if bought then
				paid = os.clock() + Config.PLUGS.plugs
				NosePlugs.pause.refresh()
			end
			local done = closed
			closed = nil
			if done then
				done()
			end
		end
	end)
	PassKeys.price(PASS, function() end) -- known by the first sneeze
end

-- The player pressed the key. done(ran) once the ad is over; the server puts the plugs in.
function NosePlugs.watch(done: (boolean) -> ())
	task.spawn(function()
		local ok, ran = pcall(function()
			return Net.get().Plugs:InvokeServer()
		end)
		done(ok and ran == true)
	end)
end

return NosePlugs
