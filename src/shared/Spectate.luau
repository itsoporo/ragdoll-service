-- Spectators, seen by the stylists they watch: a floating head where their camera is (client/Hands), a small name over it,
-- and an eye with how many there are (client/HUD). The packet: u8 chair | f32 camera xyz | i8 look xyz (over 127).
-- The server relays it to the salon's workers only (server/Shift onLook) and keeps the list (server/Room, shared "spectators").
local Config = require(script.Parent:WaitForChild("Config"))

local Spectate = {}

Spectate.BYTES = 16
Spectate.RANGE = 24 -- studs from the watched chair: the watch camera stays in its box, plus a flip on its way to the next chair
Spectate.RATE = 10 -- packets a second

function Spectate.encode(chair: number, pos: Vector3, look: Vector3): buffer
	local b = buffer.create(Spectate.BYTES)
	buffer.writeu8(b, 0, chair)
	buffer.writef32(b, 1, pos.X)
	buffer.writef32(b, 5, pos.Y)
	buffer.writef32(b, 9, pos.Z)
	for i, v in { look.X, look.Y, look.Z } do
		buffer.writei8(b, 12 + i, math.clamp(math.round(v * 127), -127, 127))
	end
	return b
end

-- Untrusted on both ends: nil unless it is a chair here, a finite spot near it and a direction.
function Spectate.decode(b): (number?, Vector3?, Vector3?)
	if typeof(b) ~= "buffer" or buffer.len(b) ~= Spectate.BYTES then
		return nil
	end
	local chair = buffer.readu8(b, 0)
	local seat = Config.CHAIRS[chair]
	if not seat then
		return nil
	end
	local pos = Vector3.new(buffer.readf32(b, 1), buffer.readf32(b, 5), buffer.readf32(b, 9))
	local look = Vector3.new(buffer.readi8(b, 13), buffer.readi8(b, 14), buffer.readi8(b, 15)) / 127
	local far = (pos - seat.Position).Magnitude
	if far ~= far or far > Spectate.RANGE or look.Magnitude < 0.5 then -- (NaN fails every comparison but ~=)
		return nil
	end
	return chair, pos, look.Unit
end

-- Who is watching a salon: whoever sees it and does not work there (a stylist looking at their own from the spectator's seat
-- is nobody's spectator). viewers = {Player}, present = {[Player] = true}. Sorted user ids.
function Spectate.list(viewers, present): { number }
	local ids = {}
	for _, p in viewers do
		if not present[p] then
			table.insert(ids, p.UserId)
		end
	end
	table.sort(ids)
	return ids
end

function Spectate.selfTest()
	local seat = Config.CHAIRS[1].Position
	local chair, pos, look = Spectate.decode(Spectate.encode(1, seat + Vector3.new(3, 4, -5), Vector3.new(0, -0.6, 0.8)))
	assert(chair == 1 and (pos - (seat + Vector3.new(3, 4, -5))).Magnitude < 1e-3 and math.abs(look.Y + 0.6) < 0.02, "round trip")
	assert(Spectate.decode(Spectate.encode(1, seat + Vector3.new(0, 0, Spectate.RANGE + 1), Vector3.new(0, 0, 1))) == nil, "too far")
	assert(Spectate.decode(Spectate.encode(#Config.CHAIRS + 1, seat, Vector3.new(0, 0, 1))) == nil, "no such chair")
	assert(Spectate.decode(Spectate.encode(0, seat, Vector3.new(0, 0, 1))) == nil, "chair 0")
	assert(Spectate.decode(Spectate.encode(1, seat, Vector3.zero)) == nil, "no direction")
	assert(Spectate.decode(Spectate.encode(1, Vector3.new(0 / 0, 0, 0), Vector3.new(0, 0, 1))) == nil, "NaN")
	assert(Spectate.decode(Spectate.encode(1, Vector3.new(math.huge, 0, 0), Vector3.new(0, 0, 1))) == nil, "inf")
	assert(Spectate.decode(buffer.create(Spectate.BYTES + 1)) == nil and Spectate.decode("x") == nil and Spectate.decode(nil) == nil, "shape")
	local a, b, c = { UserId = 3 }, { UserId = 1 }, { UserId = 2 }
	assert(#Spectate.list({}, {}) == 0, "nobody")
	assert(table.concat(Spectate.list({ a, b, c }, { [b] = true }), ",") == "2,3", "workers and peekers are not spectators")
	assert(#Spectate.list({ a }, { [a] = true }) == 0, "peeking at your own")
	return true
end

return Spectate
