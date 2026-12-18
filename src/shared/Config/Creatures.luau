--!strict
-- Smooth rendered creatures that roam the map. For now they only wander around (MD 2026-12-18:
-- "ať se tam zatím jen motají, funkce jim vymyslíme pak"). Own designs, see art/creatures/.
-- Scary but stylised (Moderate 9+): no jumpscares, no gore.
-- An "eater" walks up to a nearby player, opens its mouth wide, a toilet flushes and the player
-- pops back at their base (MD 2026-12-18). Cartoon only: nothing is lost.
export type Eater = {
	mouthOffset: Vector3, -- from the mesh centre, studs
	mouthClosed: Vector3, -- black mouth ellipsoid size, closed and wide open
	mouthOpen: Vector3,
	sightRange: number,
	chaseSpeed: number,
	gulpRange: number,
	cooldownSeconds: number, -- per player
}

export type Creature = {
	id: string,
	name: string,
	mesh: string, -- module in Shared.Visuals.Creatures
	walkSpeed: number,
	sway: number, -- radians of side-to-side lean while walking
	labelColor: Color3,
	eater: Eater?,
}

local Creatures: { Creature } = {
	{
		id = "stinozrout",
		name = "Stínožrout",
		mesh = "StinozroutMesh",
		walkSpeed = 5,
		sway = 0.06,
		labelColor = Color3.fromRGB(255, 170, 60),
	},
	{
		id = "hromotluk",
		name = "Hromotluk",
		mesh = "HromotlukMesh",
		walkSpeed = 4,
		sway = 0.09,
		labelColor = Color3.fromRGB(255, 120, 60),
	},
	{
		id = "hejkal",
		name = "Hejkal",
		mesh = "HejkalMesh",
		walkSpeed = 6,
		sway = 0.05,
		labelColor = Color3.fromRGB(190, 210, 140),
		eater = {
			mouthOffset = Vector3.new(-0.1, 1.94, -0.95),
			mouthClosed = Vector3.new(0.45, 0.9, 0.12),
			mouthOpen = Vector3.new(2.4, 3.6, 0.3),
			sightRange = 30,
			chaseSpeed = 10, -- players run at 16, so you can always get away
			gulpRange = 4.5,
			cooldownSeconds = 12,
		},
	},
}

return Creatures
