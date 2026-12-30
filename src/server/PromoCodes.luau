-- Promo codes, typed in the pause menu (client/HudCodes). This module is server-only: clients never see the list.
-- To add a code: add a line to CODES, the code in capitals (letters and digits) = the salon cash it pays. Remove a line to end a code.
-- Each account can use each code once, whatever save slot it plays: the code is written into the account record together with the cash
-- (Shared.Slots.redeem), and only then is the cash put in the till, so a crash or a second server can neither lose nor double it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Slots = require(ReplicatedStorage.Shared.Slots)
local Save = require(script.Parent.Save)

local PromoCodes = {}

PromoCodes.CODES = {
	WELCOME = 150, -- a few early tools' worth; the smallest cash pack is $250
}

local GAP = 2 -- seconds between tries, per player: nobody guesses codes quickly
local tried = setmetatable({}, { __mode = "k" })

-- -> (ok, what to tell them)
function PromoCodes.redeem(player: Player, typed, profiles, credit)
	if type(typed) ~= "string" or #typed > 40 then
		return false, "Type a code."
	end
	local t = os.clock()
	if t - (tried[player] or -math.huge) < GAP then
		return false, "Wait a moment before trying again."
	end
	tried[player] = t
	local code = string.upper((string.gsub(typed, "[%s%-]", "")))
	local cash = PromoCodes.CODES[code]
	local prof = profiles[player]
	if not cash then
		return false, "That code doesn't work."
	elseif not prof or prof.demo or player:GetAttribute("TestingSalon") then
		return false, "Codes work in your own saved salon."
	end
	local used = false
	local acc = Save.account(player.UserId, player, function(acc)
		used = not Slots.redeem(acc, code, Save.slotOf(player), cash)
		if used then
			return false
		end
	end)
	if not acc then
		return false, "Couldn't reach your save. Try again."
	elseif used then
		return false, "You've already used that code."
	end
	local _, away = credit(player, "Code", code, nil)
	return true, "Redeemed! $" .. cash .. (if away then " is in your own salon's till." else " is in your till.")
end

function PromoCodes.start(remotes, profiles, credit)
	remotes.Redeem.OnServerInvoke = function(player, typed)
		return PromoCodes.redeem(player, typed, profiles, credit)
	end
end

return PromoCodes
