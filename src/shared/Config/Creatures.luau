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

-- A "carrier" flies over the map, swoops down on a player outside the safe zones, grabs them in its
-- claws, flies off with them and sets them down gently somewhere else (MD 2026-12-19: "aby tam
-- létala, chytala postavu a odnesla ji"). Nothing is lost, and a running player outruns the swoop.
export type Carrier = {
	flyHeight: number, -- studs above the ground while cruising
	sightRange: number,
	swoopSpeed: number,
	grabRange: number, -- studs, horizontally from the claws
	carrySpeed: number,
	carryHeight: number,
	carryDistance: number, -- the player is set down at least this far away
	clawOffset: Vector3, -- where the claws hold the player, from the mesh centre
	cooldownSeconds: number, -- per player
	gruntSound: string?, -- grunts now and then and when it grabs; nil = silent
}

export type Creature = {
	id: string,
	name: string,
	mesh: string, -- module in Shared.Visuals.Creatures
	walkSpeed: number,
	sway: number, -- radians of side-to-side lean while walking
	labelColor: Color3,
	eater: Eater?,
	gait: string?, -- "walk" (default) or "fly": how the limbs move (Shared/Logic/Gait.luau)
	carrier: Carrier?,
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
	{
		id = "mura",
		name = "Můra",
		mesh = "MuraMesh",
		walkSpeed = 9, -- cruising speed in the air
		sway = 0,
		labelColor = Color3.fromRGB(150, 180, 255),
		gait = "fly",
		carrier = {
			flyHeight = 26,
			sightRange = 45,
			swoopSpeed = 13, -- players run at 16, so you can always get away
			grabRange = 3,
			carrySpeed = 14,
			carryHeight = 30,
			carryDistance = 70,
			clawOffset = Vector3.new(-0.5, -5.8, -3.1),
			cooldownSeconds = 25,
			-- "Pig Grunts 2 (SFX)" by Pro Sound Effects, licensed for use on Roblox (asset 9117344730).
			gruntSound = "rbxassetid://9117344730",
		},
	},
}

return Creatures
