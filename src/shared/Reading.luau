-- Reading, pure: how long timed text (speech bubbles, toasts, visit notes) stays up. Everything that puts a sentence on a timer asks here.
local Reading = {}

local NOTICE = 2 -- seconds to look up from the haircut and find it
local RATE = 8 -- characters a second: unhurried, the hands are busy (subtitles run at 15 to 17)
local LEAST = 5

function Reading.seconds(text: string): number
	return math.max(LEAST, NOTICE + (utf8.len(text) or #text) / RATE)
end

function Reading.selfTest()
	assert(Reading.seconds("") == LEAST and Reading.seconds("Rude!") == LEAST, "a word is not a flash")
	local line = "Just a trim. My hair is touching my opinions."
	assert(Reading.seconds(line) >= 5 and Reading.seconds(line .. line) > Reading.seconds(line) + 3, "longer text stays longer")
	for _, n in { 20, 50, 100, 200 } do
		local s = Reading.seconds(string.rep("x", n))
		assert(n / s <= RATE and n / s > RATE / 3, n .. " characters: neither rushed nor stuck on screen: " .. s)
	end
	assert(Reading.seconds(string.rep("♥", 30)) == Reading.seconds(string.rep("x", 30)), "characters, not bytes")
end

return Reading
