--!strict
-- Egg tiers. Odds are shown to players in the shop even though no Robux is involved
-- (transparency for kids; required by Roblox only for paid random items).
local Types = require("../Types")

local Eggs: { [string]: Types.EggDef } = {
	mud = {
		id = "mud",
		displayName = "Bahenní vejce",
		price = 50,
		hatchSeconds = 20,
		weights = { pebblo = 70, sparkfin = 25, embertail = 5 },
	},
	stone = {
		id = "stone",
		displayName = "Kamenné vejce",
		price = 400,
		hatchSeconds = 45,
		weights = { pebblo = 20, sparkfin = 50, embertail = 30 },
	},
}

return Eggs
