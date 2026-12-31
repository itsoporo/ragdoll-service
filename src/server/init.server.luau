-- Floppy Salon server entry: no default characters, run the salons. (Each client builds the one it is in: client/World.luau.)
local Players = game:GetService("Players")

Players.CharacterAutoLoads = false

require(script.Shift).start()
require(script.NosePlugs).start()
require(script.Lobby).start()
require(script.Admin).start()
