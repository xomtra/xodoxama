--!strict
-- Layout of the landscape around the play area, loosely after Čerčany: the Sázava winding past in a
-- wooded valley, the highest hill Čerčanský chlum with spruce forest on it, a little village with
-- red roofs across the river and the railway crossing the Sázava on a stone bridge.
-- Pure numbers only (no Instances), so the layout is testable under Lune; Services/Scenery.luau
-- turns it into Terrain and Parts. Everything stays outside PLAY_RADIUS, where bases and arenas are.
local Scenery = {}

Scenery.PLAY_RADIUS = 300 -- the 512x512 ground reaches 256 from the middle (362 in the corners)
Scenery.EXTENT = 1400 -- terrain reaches this far from the middle in every direction
Scenery.GROUND_Y = -0.6 -- terrain grass top, a little under the ground part so they do not flicker

-- Sázava: runs west-east north of the play area.
Scenery.RIVER_Z = -440
Scenery.RIVER_SWING = 55
Scenery.RIVER_WIDTH = 46
Scenery.RIVER_DEPTH = 7

-- Railway: runs north-south east of the play area and crosses the river on a bridge.
Scenery.RAIL_X = 400

function Scenery.riverZ(x: number): number
	return Scenery.RIVER_Z + Scenery.RIVER_SWING * math.sin(x / 190) + 18 * math.sin(x / 67 + 1)
end

export type Point = { x: number, z: number }

-- Points along the middle of the river, every `step` studs, from one edge of the land to the other.
function Scenery.riverPath(step: number): { Point }
	local points = {}
	local x = -Scenery.EXTENT
	while x <= Scenery.EXTENT do
		table.insert(points, { x = x, z = Scenery.riverZ(x) })
		x += step
	end
	return points
end

-- Small seeded random generator (no Roblox `Random`, so the layout is the same under Lune and in
-- the game, and the preview render matches what players see).
export type Rng = {
	next: (self: Rng) -> number,
	int: (self: Rng, lo: number, hi: number) -> number,
	state: number,
}

function Scenery.rng(seed: number): Rng
	local r = { state = seed % 2147483647 }
	if r.state <= 0 then
		r.state += 2147483646
	end
	function r.next(self: any): number
		self.state = (self.state * 48271) % 2147483647
		return (self.state - 1) / 2147483646
	end
	function r.int(self: any, lo: number, hi: number): number
		return lo + math.floor(self:next() * (hi - lo + 1))
	end
	return (r :: any) :: Rng
end

export type Hill = { name: string, x: number, z: number, radius: number, height: number, forest: string }

-- A hill is the cap of a big buried ball: `height` above the ground, `radius` is the ball radius.
Scenery.HILLS = {
	-- Čerčanský chlum, the highest hill around, behind the play area to the south-east.
	{ name = "Chlum", x = 600, z = 650, radius = 420, height = 175, forest = "spruce" },
	-- The rest overlap into a wooded ridge on every side, so the horizon is hills all round.
	{ name = "SouthEast", x = 1150, z = 420, radius = 360, height = 115, forest = "spruce" },
	{ name = "East", x = 1060, z = -60, radius = 360, height = 95, forest = "mixed" },
	{ name = "FarEast", x = 1150, z = -840, radius = 360, height = 110, forest = "mixed" },
	{ name = "NorthEast", x = 620, z = -980, radius = 360, height = 105, forest = "mixed" },
	{ name = "North", x = 120, z = -1120, radius = 400, height = 125, forest = "spruce" },
	{ name = "NorthWest", x = -480, z = -1060, radius = 380, height = 115, forest = "mixed" },
	{ name = "FarNorthWest", x = -1050, z = -760, radius = 380, height = 120, forest = "spruce" },
	{ name = "West", x = -1100, z = -40, radius = 360, height = 95, forest = "mixed" },
	{ name = "FarWest", x = -1080, z = 420, radius = 360, height = 105, forest = "mixed" },
	{ name = "SouthWest", x = -660, z = 820, radius = 380, height = 110, forest = "mixed" },
	{ name = "South", x = -60, z = 1100, radius = 400, height = 120, forest = "spruce" },
} :: { Hill }

-- Distance from the hill centre at which the hill meets flat ground.
function Scenery.footprint(hill: Hill): number
	local below = hill.radius - hill.height
	return math.sqrt(hill.radius * hill.radius - below * below)
end

-- Ground height at (x, z): flat ground, or the top of whichever hill is highest there.
function Scenery.heightAt(x: number, z: number): number
	local y = Scenery.GROUND_Y
	for _, hill in Scenery.HILLS do
		local dx, dz = x - hill.x, z - hill.z
		local d2 = dx * dx + dz * dz
		if d2 < hill.radius * hill.radius then
			local top = Scenery.GROUND_Y
				+ hill.height
				- hill.radius
				+ math.sqrt(hill.radius * hill.radius - d2)
			y = math.max(y, top)
		end
	end
	return y
end

-- Smooth made-up noise in -1..1 (sums of sines), the same everywhere the layout is used.
function Scenery.wobble(x: number, z: number): number
	return (math.sin(x / 53 + math.cos(z / 71)) + math.sin(z / 47 + math.cos(x / 89) * 2)) / 2
end

-- Upper slopes are dark forest floor, so even between the trees the hills read as woods.
-- The edge wanders with `wobble`, so it does not look like a contour line.
function Scenery.isForestFloor(x: number, z: number, y: number): boolean
	return y - Scenery.GROUND_Y > 22 + 14 * Scenery.wobble(x, z)
end

function Scenery.nearRiver(x: number, z: number, margin: number): boolean
	return math.abs(z - Scenery.riverZ(x)) < Scenery.RIVER_WIDTH / 2 + margin
end

function Scenery.nearRail(x: number, margin: number): boolean
	return math.abs(x - Scenery.RAIL_X) < margin
end

export type House = {
	x: number,
	z: number,
	yaw: number,
	width: number,
	depth: number,
	wall: number,
	roof: number,
}

-- The village on the far bank of the river.
function Scenery.houses(seed: number): { House }
	local rng = Scenery.rng(seed)
	local list = {}
	local x = -560
	while x < 260 do
		local rows = if rng:next() < 0.5 then 1 else 2
		for row = 1, rows do
			local z = Scenery.riverZ(x) - Scenery.RIVER_WIDTH / 2 - 40 - (row - 1) * 46 - rng:next() * 12
			table.insert(list, {
				x = x + rng:next() * 10,
				z = z,
				yaw = (rng:next() - 0.5) * 0.4,
				width = 18 + rng:int(0, 8),
				depth = 14 + rng:int(0, 6),
				wall = rng:int(1, 4),
				roof = rng:int(1, 3),
			})
		end
		x += 38 + rng:next() * 30
	end
	return list
end

export type Tree = { x: number, z: number, kind: string, scale: number }

local function free(x: number, z: number, houses: { House }): boolean
	if math.sqrt(x * x + z * z) < Scenery.PLAY_RADIUS + 20 then
		return false
	end
	if math.abs(x) > Scenery.EXTENT - 20 or math.abs(z) > Scenery.EXTENT - 20 then
		return false
	end
	if Scenery.nearRiver(x, z, 6) or Scenery.nearRail(x, 14) then
		return false
	end
	for _, h in houses do
		if math.abs(x - h.x) < h.width and math.abs(z - h.z) < h.width then
			return false
		end
	end
	return true
end

-- Forests on the hills, willows along the river banks and a few odd trees in the meadows.
function Scenery.trees(seed: number, houses: { House }): { Tree }
	local rng = Scenery.rng(seed)
	local list = {}
	local function add(x: number, z: number, kind: string, scale: number)
		if free(x, z, houses) then
			table.insert(list, { x = x, z = z, kind = kind, scale = scale })
		end
	end
	for _, hill in Scenery.HILLS do
		local reach = Scenery.footprint(hill)
		local count = math.floor(reach * reach / 1300)
		for _ = 1, count do
			local angle = rng:next() * math.pi * 2
			local d = math.sqrt(rng:next()) * reach * 0.95
			local kind = if hill.forest == "spruce" or rng:next() < 0.45 then "spruce" else "leafy"
			add(hill.x + math.cos(angle) * d, hill.z + math.sin(angle) * d, kind, 1.2 + rng:next() * 0.8)
		end
	end
	local x = -Scenery.EXTENT
	while x < Scenery.EXTENT do
		for _, side in { -1, 1 } do
			if rng:next() < 0.55 then
				local z = Scenery.riverZ(x) + side * (Scenery.RIVER_WIDTH / 2 + 10 + rng:next() * 8)
				add(x, z, "willow", 0.8 + rng:next() * 0.4)
			end
		end
		x += 26
	end
	for _ = 1, 60 do
		local angle = rng:next() * math.pi * 2
		local d = Scenery.PLAY_RADIUS + 40 + rng:next() * 500
		add(math.cos(angle) * d, math.sin(angle) * d, "leafy", 0.9 + rng:next() * 0.5)
	end
	return list
end

-- Where the railway runs under a hill: the hill is carved out to TUNNEL_HEIGHT along the track,
-- which leaves a roof where the hill is taller (a tunnel) and an open cutting where it is lower.
Scenery.TUNNEL_HEIGHT = 24
Scenery.TUNNEL_WIDTH = 22

export type Tunnel = { zFrom: number, zTo: number }

-- Stretches of track with enough hill above for a roof; the stone portals go at both ends.
function Scenery.tunnels(): { Tunnel }
	local list = {}
	local roof = Scenery.GROUND_Y + Scenery.TUNNEL_HEIGHT + 6
	local start: number? = nil
	local z = -Scenery.EXTENT
	while z <= Scenery.EXTENT do
		local covered = Scenery.heightAt(Scenery.RAIL_X, z) > roof
		if covered and start == nil then
			start = z
		elseif not covered and start ~= nil then
			table.insert(list, { zFrom = start, zTo = z - 2 })
			start = nil
		end
		z += 2
	end
	if start ~= nil then
		table.insert(list, { zFrom = start, zTo = Scenery.EXTENT })
	end
	return list
end

-- Train timing: one trip from one end of the line to the other, then a pause.
Scenery.TRAIN_SPEED = 45 -- studs per second
Scenery.TRAIN_PAUSE = 25 -- seconds between trips

-- Where the front of the train is `t` seconds into the cycle (nil while it waits off the map).
-- It alternates direction: north to south, then south to north.
function Scenery.trainZ(t: number): (number?, number)
	local length = Scenery.EXTENT * 2
	local trip = length / Scenery.TRAIN_SPEED
	local cycle = trip + Scenery.TRAIN_PAUSE
	local n = math.floor(t / cycle)
	local into = t - n * cycle
	local dir = if n % 2 == 0 then 1 else -1
	if into > trip then
		return nil, dir
	end
	return -dir * Scenery.EXTENT + dir * into * Scenery.TRAIN_SPEED, dir
end

return Scenery
