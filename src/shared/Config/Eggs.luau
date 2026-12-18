--!strict
-- Egg tiers. Odds are shown to players in the shop even though no Robux is involved
-- (transparency for kids; required by Roblox only for paid random items).
local Types = require("../Types")

local Eggs: { [string]: Types.EggDef } = {
	mud = {
		id = "mud",
		displayName = "Mud Egg",
		price = 50,
		hatchSeconds = 20,
		weights = { pebblo = 50, mossjaw = 30, sparkfin = 15, cragtoe = 5 },
	},
	stone = {
		id = "stone",
		displayName = "Stone Egg",
		price = 600,
		hatchSeconds = 60,
		weights = { sparkfin = 30, cragtoe = 30, boltback = 25, embertail = 12, glacimaw = 3 },
	},
	storm = {
		id = "storm",
		displayName = "Storm Egg",
		price = 8000,
		hatchSeconds = 180,
		weights = { embertail = 35, glacimaw = 30, thundrake = 22, voidhorn = 11, solarex = 2 },
	},
}

return Eggs
