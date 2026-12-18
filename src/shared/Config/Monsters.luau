--!strict
-- Original monster roster for the first playable version (3 monsters). Names and designs are our own
-- (no existing IP). Looks are built from primitive parts in Shared/Visuals/MonsterModels.
local Types = require("../Types")

local Monsters: { [string]: Types.MonsterDef } = {
	pebblo = {
		id = "pebblo",
		displayName = "Pebblo",
		rarity = "Common",
		coinsPerSecond = 1,
		maxHealth = 100,
		attack = 10,
	},
	sparkfin = {
		id = "sparkfin",
		displayName = "Sparkfin",
		rarity = "Uncommon",
		coinsPerSecond = 4,
		maxHealth = 130,
		attack = 16,
	},
	embertail = {
		id = "embertail",
		displayName = "Embertail",
		rarity = "Rare",
		coinsPerSecond = 15,
		maxHealth = 220,
		attack = 26,
	},
}

return Monsters
