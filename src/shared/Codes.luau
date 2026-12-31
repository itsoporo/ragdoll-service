-- Salon codes: what a host reads out and a friend types in. Pure; who has which code is server/Lobby.luau's business.
local Codes = {}

Codes.LENGTH = 6
-- No vowels (a random code never spells anything) and nothing that looks like something else: no 0 O 1 I 2 Z 5 S 8 B.
local LETTERS = "CDFGHJKLMNPQRTVWX34679"

function Codes.make(rng: Random): string
	local out = {}
	for i = 1, Codes.LENGTH do
		local at = rng:NextInteger(1, #LETTERS)
		out[i] = string.sub(LETTERS, at, at)
	end
	return table.concat(out)
end

-- What somebody typed (or a link carried) as a code, or nil: any case, with spaces or dashes as people write them.
function Codes.clean(text: any): string?
	if type(text) ~= "string" or #text > 40 then
		return nil
	end
	local code = string.gsub(string.upper(text), "[%s%-]", "")
	if #code ~= Codes.LENGTH or string.find(code, "[^" .. LETTERS .. "]") then
		return nil
	end
	return code
end

function Codes.show(code: string): string
	return string.sub(code, 1, 3) .. " " .. string.sub(code, 4)
end

-- The entry box as it is typed: capitals only, the gap put in by itself. `before` is what it held, so a rubbed-out gap stays out.
function Codes.typed(text: string, before: string): string
	local raw = string.sub((string.gsub(string.upper(text), "[^%u%d]", "")), 1, Codes.LENGTH)
	return if #raw > 3 or (#raw == 3 and #text > #before) then Codes.show(raw) else raw
end

function Codes.selfTest()
	local rng, seen = Random.new(5), {}
	for _ = 1, 200 do
		local code = Codes.make(rng)
		assert(#code == Codes.LENGTH and Codes.clean(code) == code, "a new code is a good code: " .. code)
		assert(Codes.clean(" " .. string.lower(Codes.show(code)) .. "\n") == code and Codes.clean(string.gsub(Codes.show(code), " ", "-") .. "") == code, "however it is typed")
		assert(not seen[code], "codes do not repeat this soon")
		seen[code] = true
	end
	for _, bad in { "", "CDF", "CDFGHJK", "CDFGH0", "CDFGHO", "CDFGH%", string.rep(" ", 50) .. "CDFGHJ", 123456, { "CDFGHJ" }, false } do
		assert(Codes.clean(bad) == nil, "not a code: " .. tostring(bad))
	end
	assert(Codes.clean(nil) == nil, "nothing typed")
	assert(Codes.typed("cdf", "CD") == "CDF " and Codes.typed("CDF", "CDF ") == "CDF" and Codes.typed("cdf-34 6x", "") == "CDF 346", "capitals and the gap, by themselves")
end

return Codes
