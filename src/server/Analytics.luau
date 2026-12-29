-- Creator Dashboard events: the onboarding funnel and cash in/out. Every call is pcalled: analytics never breaks play.
local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

local STEPS = { "Joined", "Pressed play", "First cut", "First bell", "Day 1 closed", "Day 2 started" }
local seen = setmetatable({}, { __mode = "k" }) -- [Player] = {[step] = true}: once a session, so a hot path costs one lookup

-- Onboarding step n of STEPS. Only players still on day 1 or 2 count, so veterans do not walk the funnel again.
function Analytics.step(player: Player, prof, n: number)
	local mine = seen[player] or {}
	seen[player] = mine
	if mine[n] or not prof or prof.demo or (prof.day or 1) > 2 then
		return
	end
	mine[n] = true
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, n, STEPS[n])
	end)
end

-- Cash earned (amount > 0) or spent (< 0); balance = the till after it. kind = an Enum.AnalyticsEconomyTransactionType name.
function Analytics.cash(player: Player, amount: number, balance: number, kind: string, sku: string?)
	if amount == 0 or player:GetAttribute("TestingSalon") then
		return
	end
	pcall(function()
		local flow = if amount > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		AnalyticsService:LogEconomyEvent(player, flow, "Cash", math.abs(amount), balance, kind, sku)
	end)
end

return Analytics
