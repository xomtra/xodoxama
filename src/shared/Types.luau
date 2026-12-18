--!strict
-- Shared types. No Roblox services here, so these modules also run under Lune in tests.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type MonsterDef = {
	id: string,
	displayName: string,
	rarity: Rarity,
	coinsPerSecond: number,
	maxHealth: number,
	attack: number,
}

export type EggDef = {
	id: string,
	displayName: string,
	price: number, -- in Coins; Coins are earned in game and are NEVER sold for Robux (ADR-001)
	hatchSeconds: number,
	weights: { [string]: number }, -- monster id -> relative weight
}

export type OwnedMonster = {
	uid: string,
	monsterId: string,
	slot: number,
}

export type PlayerProfile = {
	schemaVersion: number,
	coins: number,
	monsters: { OwnedMonster },
	stats: {
		hatched: number,
		wins: number,
		losses: number,
	},
}

return {}
