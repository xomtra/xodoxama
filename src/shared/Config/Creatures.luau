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

-- A "spitter" walks toward a player outside the safe zones, rears back and lobs a giant glob of
-- goo at the spot where they stood (MD 2026-12-19: "aby stínožrout plival na moji postavu obří
-- plivance"). Whoever is splashed is slimed and slowed for a moment. Nothing is lost, and a moving
-- player can step aside, because the glob flies where they were, not where they are going.
export type Spitter = {
	mouthOffset: Vector3, -- from the mesh centre, studs
	sightRange: number,
	spitRange: number, -- stops and spits from this far
	chaseSpeed: number,
	windupSeconds: number, -- rears back this long before the glob flies
	globSize: number, -- diameter, studs (a player is about 5 tall)
	globSpeed: number, -- studs per second along the ground
	arcHeight: number, -- studs above the straight line at the top of the lob
	splashRadius: number,
	slowSeconds: number,
	slowWalkSpeed: number, -- players normally run at 16
	cooldownSeconds: number, -- per player
	restSeconds: number, -- between any two spits
	splatSound: string?, -- nil = silent until we have a checked sound id
}

-- A "smasher" walks toward a player outside the safe zones, lifts its giant club and bonks them into
-- the ground like a tent peg, with a hollow boom like hitting an empty barrel (MD 2026-12-19:
-- "hromotluk at ma v ruce obri palici a zatluce postavu do zeme jako kolik", "at to duni jako kdyz se
-- mladi do prazdneho barelu"). The player sticks out up to the shoulders for a moment, then pops
-- out. Nothing is lost, and a player who keeps running gets away: the club lands where they stood.
export type Smasher = {
	sightRange: number,
	smashRange: number, -- stops and lifts the club this close (flat studs)
	chaseSpeed: number,
	windupSeconds: number, -- lifts the club this long before it comes down
	reach: number, -- the club lands this far in front of the creature's centre
	hitRadius: number, -- players this close to where the club lands are bonked
	sinkDepth: number, -- studs a standing player goes into the ground (a player is about 5 tall)
	stuckSeconds: number,
	cooldownSeconds: number, -- per player
	restSeconds: number, -- between any two smashes
	bonkSound: string?, -- nil = silent
}

-- A "stomper" (Pes, the dog) walks toward a player outside the safe zones, jumps up and stomps them
-- flat as a pancake (MD 2026-12-19: "pejsek na postavu dupne a zadupne ji na placku"). The player
-- lies flat on the ground for a moment, then pops back up. Nothing is lost, and a player who keeps
-- running gets away: the feet land where they stood.
export type Stomper = {
	sightRange: number,
	stompRange: number, -- stops and jumps this close (flat studs)
	chaseSpeed: number,
	windupSeconds: number, -- crouches and jumps up this long before landing
	hopHeight: number, -- studs into the air
	reach: number, -- the feet land this far in front of the creature's centre
	hitRadius: number, -- players this close to where the feet land are squashed
	flatSeconds: number,
	cooldownSeconds: number, -- per player
	restSeconds: number, -- between any two stomps
	-- Plays when the feet land, deep and echoing like Hromotluk's boom (client/Bonk.luau): a giant
	-- fart (MD 2026-12-19: "pes kdyz dupne, at se ozve obri prdnuti"). nil = silent.
	stompSound: string?,
}

-- A "roller" (Kočka, the cat) sees a player outside the safe zones, puffs herself up into a giant
-- ball and rolls straight at where they stand, flattening everyone in the way like a pancake
-- (MD 2026-12-19: "ta kocka by se mohla nafouknout do obri koule, rozkulit se a prevalcovat postavu").
-- The ball rolls in a straight line, so a player can step aside. It stops before a safe zone.
-- Nothing is lost. Timing in Shared/Logic/Roll.luau.
export type Roller = {
	sightRange: number,
	rollRange: number, -- puffs up when a player is this close (flat studs)
	chaseSpeed: number,
	inflateSeconds: number,
	ballSize: number, -- diameter, studs (a player is about 5 tall)
	rollSpeed: number, -- studs per second (players run at 16)
	rollDistance: number,
	deflateSeconds: number,
	flatSeconds: number,
	cooldownSeconds: number, -- per player
	restSeconds: number, -- between any two rolls
	tummy: number, -- studs above the ground where the ball swells out of her
	hissSound: string?, -- plays while she puffs up (MD 2026-12-19: "at syci"); nil = silent
}

-- A sound the creature makes now and then while it roams: the dog barks, the cat meows
-- (MD 2026-12-19: "pejsek bude stekat a kocka mnoukat"). Played on every client near it.
export type Voice = {
	sound: string?, -- nil = silent until we have a checked sound id
	gapMin: number, -- seconds between two calls
	gapMax: number,
	volume: number,
}

-- A tongue that sticks out of the mouth, pants and goes back in (MD 2026-12-19: "pes at vyplazuje a
-- zatahuje jazyk"). Timing in Shared/Logic/Gait.tongue.
export type Tongue = {
	offset: Vector3, -- root of the tongue in the mouth, from the mesh centre, studs
	length: number, -- studs all the way out
	width: number,
	droop: number, -- radians it points down from straight ahead
	color: Color3,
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
	spitter: Spitter?,
	smasher: Smasher?,
	stomper: Stomper?,
	roller: Roller?,
	voice: Voice?,
	tongue: Tongue?,
}

local Creatures: { Creature } = {
	{
		id = "pes",
		name = "Pes",
		mesh = "PesMesh", -- MD's own drawing (art/creatures/pes.py)
		walkSpeed = 6,
		sway = 0.05,
		labelColor = Color3.fromRGB(230, 150, 80),
		stomper = {
			sightRange = 40,
			stompRange = 6,
			chaseSpeed = 9, -- players run at 16, so you can always get away
			windupSeconds = 0.7,
			hopHeight = 5,
			reach = 3,
			hitRadius = 5,
			flatSeconds = 3,
			cooldownSeconds = 10,
			restSeconds = 3,
			-- "explosive fart - comedic" (Creator Store asset 103966646816159, public sound effect).
			-- Pro Sound Effects has no plain fart. Picked by its name, not heard yet.
			stompSound = "rbxassetid://103966646816159",
		},
		voice = {
			-- "Coyotes Gruff Barking 13 (SFX)" by Pro Sound Effects, licensed for use on Roblox (Creator
			-- Store asset 9113956187). Picked by its name and tags (Dog, Bark), not heard yet.
			sound = "rbxassetid://9113956187",
			gapMin = 4,
			gapMax = 10,
			volume = 0.9,
		},
		tongue = {
			offset = Vector3.new(0.08, 2.65, -1.45), -- under the snout
			length = 1.2,
			width = 0.45,
			droop = 0.7,
			color = Color3.fromRGB(240, 110, 140),
		},
	},
	{
		id = "kocka",
		name = "Kočka",
		mesh = "KockaMesh", -- MD's own drawing (art/creatures/kocka.py)
		walkSpeed = 5,
		sway = 0.04,
		labelColor = Color3.fromRGB(255, 160, 220),
		roller = {
			sightRange = 45,
			rollRange = 24,
			chaseSpeed = 8, -- players run at 16, so you can always get away
			inflateSeconds = 1.5, -- slow and smooth (MD 2026-12-19: "pekne plynule")
			ballSize = 11,
			rollSpeed = 20,
			rollDistance = 40,
			deflateSeconds = 0.6,
			flatSeconds = 3,
			cooldownSeconds = 12,
			restSeconds = 4,
			tummy = 3.5,
			-- "Air Fingers Short Swooshing Bursts Sucking 2 (SFX)" by Pro Sound Effects, licensed for use on
			-- Roblox (asset 9113067659): a hissing build-up that swells. Picked by its description, not heard yet.
			hissSound = "rbxassetid://9113067659",
		},
		voice = {
			-- "cat-meow short" (Creator Store asset 134699420140804, public sound effect). Pro Sound
			-- Effects has no cat meow on Roblox. Picked by its name, not heard yet.
			sound = "rbxassetid://134699420140804",
			gapMin = 5,
			gapMax = 12,
			volume = 0.8,
		},
	},
	{
		id = "stinozrout",
		name = "Stínožrout",
		mesh = "StinozroutMesh",
		walkSpeed = 5,
		sway = 0.06,
		labelColor = Color3.fromRGB(255, 170, 60),
		spitter = {
			mouthOffset = Vector3.new(0.15, 2.2, -3.3), -- tip of the snout
			sightRange = 45,
			spitRange = 28,
			chaseSpeed = 7, -- players run at 16, so you can always get away
			windupSeconds = 0.8,
			globSize = 6,
			globSpeed = 30,
			arcHeight = 9,
			splashRadius = 7,
			slowSeconds = 3,
			slowWalkSpeed = 7,
			cooldownSeconds = 8,
			restSeconds = 3,
			splatSound = nil,
		},
	},
	{
		id = "hromotluk",
		name = "Hromotluk",
		mesh = "HromotlukMesh",
		walkSpeed = 4,
		sway = 0.09,
		labelColor = Color3.fromRGB(255, 120, 60),
		smasher = {
			sightRange = 40,
			smashRange = 7,
			chaseSpeed = 8, -- players run at 16, so you can always get away
			windupSeconds = 0.9,
			reach = 5,
			hitRadius = 5.5,
			sinkDepth = 3.3,
			stuckSeconds = 3,
			cooldownSeconds = 10,
			restSeconds = 3,
			-- "Metal Impact 3 (SFX)" by Pro Sound Effects, licensed for use on Roblox (Creator Store asset
			-- 9116669896). Played lower and with echo on the client so it booms like an empty barrel.
			bonkSound = "rbxassetid://9116669896",
		},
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
