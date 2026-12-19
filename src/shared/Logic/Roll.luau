--!strict
-- A "roller" (Kočka, the cat) puffs herself up into a giant ball, rolls along the ground and
-- flattens whoever is in the way (MD 2026-12-19: "ta kocka by se mohla nafouknout do obri koule,
-- rozkulit se a prevalcovat postavu"). Pure numbers, so it runs under Lune too; the server moves the
-- ball (server/Services/Wanderers.luau) and Squashing.luau lays players flat. Cartoon only, nothing lost.
local Roll = {}

Roll.START_SIZE = 3 -- studs: the ball starts about as wide as the cat's tummy

export type Timing = {
	inflateSeconds: number,
	rollDistance: number,
	rollSpeed: number,
	deflateSeconds: number,
}

-- Seconds from puffing up to being a cat again.
function Roll.duration(t: Timing): number
	return t.inflateSeconds + t.rollDistance / t.rollSpeed + t.deflateSeconds
end

-- `since` seconds after the cat started puffing up: how big the ball is (0 = not there, 1 = full
-- size), how far it has rolled (studs) and whether it is rolling right now (only then it flattens).
function Roll.phase(since: number, t: Timing): (number, number, boolean)
	if since <= 0 then
		return 0, 0, false
	end
	if since < t.inflateSeconds then
		local u = since / t.inflateSeconds
		return u * u * (3 - 2 * u), 0, false -- smoothly: starts slow, swells, settles
	end
	local rolled = (since - t.inflateSeconds) * t.rollSpeed
	if rolled < t.rollDistance then
		return 1, rolled, true
	end
	local after = since - t.inflateSeconds - t.rollDistance / t.rollSpeed
	if after < t.deflateSeconds then
		local u = after / t.deflateSeconds
		return 1 - u * u * (3 - 2 * u), t.rollDistance, false
	end
	return 0, t.rollDistance, false
end

-- Ball diameter for a growth `grow` (0..1) toward the full `size`.
function Roll.size(grow: number, size: number): number
	return Roll.START_SIZE + (size - Roll.START_SIZE) * math.clamp(grow, 0, 1)
end

Roll.HIDE_CAT = 0.35 -- once the ball has grown this far (0..1) it covers the cat, so she is hidden

-- Height of the ball's centre above the ground: it swells out of the cat's tummy (`tummy` studs up)
-- and sinks to rest on the ground as it grows.
function Roll.centerHeight(grow: number, size: number, tummy: number): number
	local g = math.clamp(grow, 0, 1)
	return tummy + (Roll.size(g, size) / 2 - tummy) * g
end

-- How far the ball has turned (radians) after rolling `distance` studs: it rolls, it doesn't slide.
function Roll.spin(distance: number, diameter: number): number
	return distance / math.max(diameter / 2, 0.1)
end

return Roll
