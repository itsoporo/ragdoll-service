-- Bought decoration for the stylist card (Config.PASSES.fancyCard): a border round the rim and a seal in the corner, as data. Drawn by
-- client/CardTrim. One pass, all of them, nothing random. What is earned looks different on purpose: no stars, crowns, laurels, medals or
-- numbers here, and nothing lies on the title ribbon, the rank or the stamps.
-- A style is kept as text, "border,seal" (Slots.SETTINGS.card): it follows the player into every save slot.
local CardStyle = {}

-- kind = how CardTrim draws it: a band of `colors` (stripes: hard edges), pearls or stitches along the rim
CardStyle.BORDERS = {
	{ id = "candy", name = "Candy Stripe", kind = "stripes", colors = { { 255, 255, 255 }, { 255, 120, 170 } } },
	{ id = "sunset", name = "Sunset", kind = "band", colors = { { 255, 196, 92 }, { 255, 110, 130 }, { 130, 92, 220 } } },
	{ id = "bubbles", name = "Bubble Bath", kind = "pearls", colors = { { 235, 250, 255 }, { 150, 220, 235 } } },
	{ id = "picnic", name = "Picnic Stitch", kind = "stitches", colors = { { 214, 62, 70 }, { 255, 250, 240 } } },
}
CardStyle.SEALS = {
	{ id = "heart", name = "Heart", wax = { 214, 62, 90 } },
	{ id = "flower", name = "Flower", wax = { 246, 150, 60 } },
	{ id = "paw", name = "Paw", wax = { 74, 150, 214 } },
	{ id = "bow", name = "Bow", wax = { 236, 112, 176 } },
	{ id = "moon", name = "Moon", wax = { 98, 84, 178 } },
}

local function find(list, id: string)
	for _, it in list do
		if it.id == id then
			return it
		end
	end
	return nil
end

-- "candy,heart" -> the border and the seal, each nil if there is none (or none by that name any more).
function CardStyle.parse(text: any)
	local ids = if type(text) == "string" and #text <= 40 then string.split(text, ",") else {}
	return find(CardStyle.BORDERS, ids[1] or ""), find(CardStyle.SEALS, ids[2] or "")
end

-- Anything -> the text of a style there is, nil for a plain card.
function CardStyle.clean(text: any): string?
	local border, seal = CardStyle.parse(text)
	return if border or seal then (if border then border.id else "") .. "," .. (if seal then seal.id else "") else nil
end

function CardStyle.selfTest()
	assert(CardStyle.clean("candy,heart") == "candy,heart" and CardStyle.clean("candy") == "candy," and CardStyle.clean(",moon") == ",moon", "either, or both")
	for _, junk in { "", ",", "crown,star", 5, {}, string.rep("x", 100), "heart,candy" } do
		assert(CardStyle.clean(junk) == nil, "junk is a plain card")
	end
	assert(CardStyle.clean("candy,crown,extra") == "candy,", "only what there is")
end

return CardStyle
