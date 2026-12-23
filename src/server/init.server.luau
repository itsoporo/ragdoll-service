-- Floppy Salon server entry: no default characters, build the salon, run the shift.
local Players = game:GetService("Players")

Players.CharacterAutoLoads = false

require(script.World).build()
require(script.Shift).start()
