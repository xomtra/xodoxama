--!strict
-- Smooth rendered creatures that roam the map. For now they only wander around (MD 2026-12-18:
-- "ať se tam zatím jen motají, funkce jim vymyslíme pak"). Own designs, see art/creatures/.
-- Scary but stylised (Moderate 9+): no jumpscares, no gore, no chasing yet.
export type Creature = {
	id: string,
	name: string,
	mesh: string, -- module in Shared.Visuals.Creatures
	walkSpeed: number,
	sway: number, -- radians of side-to-side lean while walking
	labelColor: Color3,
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
	},
}

return Creatures
