--!strict
-- Original monster roster for the prototype. Names and designs are our own (no existing IP).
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
	mossjaw = {
		id = "mossjaw",
		displayName = "Mossjaw",
		rarity = "Common",
		coinsPerSecond = 2,
		maxHealth = 120,
		attack = 11,
	},
	sparkfin = {
		id = "sparkfin",
		displayName = "Sparkfin",
		rarity = "Common",
		coinsPerSecond = 3,
		maxHealth = 90,
		attack = 15,
	},
	cragtoe = {
		id = "cragtoe",
		displayName = "Cragtoe",
		rarity = "Uncommon",
		coinsPerSecond = 6,
		maxHealth = 180,
		attack = 16,
	},
	boltback = {
		id = "boltback",
		displayName = "Boltback",
		rarity = "Uncommon",
		coinsPerSecond = 9,
		maxHealth = 150,
		attack = 22,
	},
	embertail = {
		id = "embertail",
		displayName = "Embertail",
		rarity = "Rare",
		coinsPerSecond = 20,
		maxHealth = 220,
		attack = 30,
	},
	glacimaw = {
		id = "glacimaw",
		displayName = "Glacimaw",
		rarity = "Rare",
		coinsPerSecond = 28,
		maxHealth = 280,
		attack = 26,
	},
	thundrake = {
		id = "thundrake",
		displayName = "Thundrake",
		rarity = "Epic",
		coinsPerSecond = 70,
		maxHealth = 380,
		attack = 42,
	},
	voidhorn = {
		id = "voidhorn",
		displayName = "Voidhorn",
		rarity = "Epic",
		coinsPerSecond = 95,
		maxHealth = 420,
		attack = 46,
	},
	solarex = {
		id = "solarex",
		displayName = "Solarex",
		rarity = "Legendary",
		coinsPerSecond = 300,
		maxHealth = 700,
		attack = 70,
	},
}

return Monsters
