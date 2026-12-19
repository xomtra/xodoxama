--!strict
-- A "smasher" (Hromotluk) raises his giant club and bonks a player into the ground like a tent peg
-- (MD 2026-12-19: "hromotluk at ma v ruce obri palici a zatluce postavu do zeme jako kolik").
-- Pure numbers, so it runs under Lune too; server/Services/Smashing.luau does the bonk and
-- client/Bonk.luau the boom, dust and wobbly camera. Cartoon only (Moderate 9+): the player sticks
-- out of the ground up to the shoulders for a moment, then pops back out. Nothing is lost.
local Smash = {}

Smash.RAISE = 0.45 -- radians the creature leans back while lifting the club (+ = face up)
Smash.SLAM = 0.55 -- radians it throws itself forward when the club comes down
Smash.SLAM_SECONDS = 0.15
Smash.RECOVER_SECONDS = 0.8

-- How far the creature leans, `since` seconds after it started lifting the club: slowly back, a fast
-- slam forward (the club lands at the end of it), a moment bent over, then upright again.
function Smash.pitch(since: number, windupSeconds: number): number
	if since <= 0 then
		return 0
	elseif since < windupSeconds then
		local u = since / windupSeconds
		return Smash.RAISE * (1 - (1 - u) * (1 - u)) -- ease out, like a heavy lift
	end
	local after = since - windupSeconds
	if after < Smash.SLAM_SECONDS then
		local u = after / Smash.SLAM_SECONDS
		return Smash.RAISE + (-Smash.SLAM - Smash.RAISE) * u * u -- speeds up into the ground
	end
	after -= Smash.SLAM_SECONDS
	if after < 0.25 then
		return -Smash.SLAM -- stays bent over while the ground shakes
	elseif after < Smash.RECOVER_SECONDS then
		local u = (after - 0.25) / (Smash.RECOVER_SECONDS - 0.25)
		return -Smash.SLAM * (1 - u)
	end
	return 0
end

-- Seconds from the start of the lift until the club hits the ground.
function Smash.impactAfter(windupSeconds: number): number
	return windupSeconds + Smash.SLAM_SECONDS
end

-- Is a player (offset dx, dy, dz of their root from where the club lands) bonked? Flat distance
-- counts; a player high in the air (jumping over the club, or carried off) is missed.
function Smash.bonked(dx: number, dy: number, dz: number, radius: number): boolean
	return math.sqrt(dx * dx + dz * dz) <= radius and dy >= -2 and dy <= 6
end

-- How far down to push a player whose root is `rootAbove` studs above the ground and who should
-- stick out of it by `showAbove` studs (head and shoulders). Never pushes up, never more than
-- `maxDepth`, so a tiny avatar does not vanish.
function Smash.sinkBy(
	rootY: number,
	groundY: number,
	rootAbove: number,
	depth: number,
	maxDepth: number
): number
	-- Where the root would be if the player stood on the ground, minus the depth.
	local target = groundY + rootAbove - depth
	return math.clamp(rootY - target, 0, maxDepth)
end

return Smash
