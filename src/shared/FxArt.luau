-- FxArt: the effect textures, and the one place to change them. `id` = the uploaded image ("rbxassetid://..." or the bare number); empty =
-- the client draws the packed copy (client/FxData) and the room's emitters (client/Kit) keep their stand-in.
-- A sheet is grid x grid pictures (design/png/fx, or any other artist's: set its id, and its grid if that differs). play = what a
-- particle does with them: "random" keeps one of them, "once" runs through them in its life, a number loops them at that many a second.
-- px = one picture in the packed copy, colours = its palette (tools/art/vfx.py reads both). `tint` = drawn white, to be coloured.
local FxArt = {}

FxArt.SHEETS = {
	star = { id = "", grid = 2, play = "random" },
	swirl = { id = "", grid = 2, play = "random" },
	glint = { id = "", grid = 2, play = "random" },
	flash = { id = "", grid = 2, play = "once" },
	ring = { id = "", grid = 2, play = "once", tint = true },
	drop = { id = "", grid = 2, play = "random" },
	bubble = { id = "", grid = 2, play = "once" },
	foam = { id = "", grid = 2, play = "random" },
	puff = { id = "", grid = 2, play = "once", tint = true },
	hair = { id = "", grid = 2, play = "random", tint = true },
	goo = { id = "", grid = 2, play = "random", tint = true },
	cash = { id = "", grid = 2, play = 8 },
	coin = { id = "", grid = 2, play = 10 },
	streak = { id = "", grid = 2, play = "random", tint = true },
	note = { id = "", grid = 2, play = "random", tint = true },
	dot = { id = "", grid = 1, play = "random", tint = true, px = 64 },
	-- of client/FxRewind: light on the screen, not particles
	dialband = { id = "", grid = 1, play = "random", px = 256 },
	dialstar = { id = "", grid = 1, play = "random", px = 256 },
	dialhand = { id = "", grid = 1, play = "random", px = 256 },
	ripple = { id = "", grid = 1, play = "random", px = 256 },
	vignette = { id = "", grid = 1, play = "random", px = 128, colours = 255 },
}

-- "rbxassetid://..." of an uploaded sheet, or nil.
function FxArt.uri(name: string): string?
	local id = tostring(FxArt.SHEETS[name].id)
	return if id == "" then nil elseif tonumber(id) then "rbxassetid://" .. id else id
end

-- Puts an uploaded sheet on an emitter. False = there is none, the emitter keeps what it had.
function FxArt.dress(e: ParticleEmitter, name: string): boolean
	local s, uri = FxArt.SHEETS[name], FxArt.uri(name)
	if not uri then
		return false
	end
	e.Texture = uri
	if s.grid > 1 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Custom
		e.FlipbookSizeX, e.FlipbookSizeY = s.grid, s.grid
		e.FlipbookMode = if s.play == "once" then Enum.ParticleFlipbookMode.OneShot else Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NumberRange.new(if type(s.play) == "number" then s.play else 0)
		e.FlipbookStartRandom = s.play ~= "once"
	end
	return true
end

return FxArt
