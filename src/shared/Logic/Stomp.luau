--!strict
-- A "stomper" (Pes, the dog) jumps up and stomps a player flat as a pancake (MD 2026-12-19: "pejsek
-- na postavu dupne a zadupne ji na placku"). Pure numbers, so it runs under Lune too;
-- server/Services/Squashing.luau flattens the player and client/Bonk.luau throws the dust.
-- Cartoon only (Moderate 9+): the player lies flat on the ground for a moment, then pops back up.
-- Nothing is lost.
local Stomp = {}

Stomp.CROUCH = 0.6 -- studs the creature sinks before it jumps
Stomp.LEAN_BACK = 0.25 -- radians it leans back in the air (+ = face up)
Stomp.LEAN_IN = 0.2 -- radians it leans forward when it lands
Stomp.FALL_SECONDS = 0.18
Stomp.RECOVER_SECONDS = 0.7

-- Height above its normal stance and lean, `since` seconds after the creature started its jump:
-- a quick crouch, up into the air during the windup, a fast fall (landing at the end of it), a moment
-- squatting on the spot, then upright again.
function Stomp.hop(since: number, windupSeconds: number, height: number): (number, number)
	if since <= 0 then
		return 0, 0
	elseif since < windupSeconds then
		local u = since / windupSeconds
		if u < 0.25 then
			return -Stomp.CROUCH * (u / 0.25), 0
		end
		local up = (u - 0.25) / 0.75
		return height * (1 - (1 - up) * (1 - up)), Stomp.LEAN_BACK * up -- ease out at the top
	end
	local after = since - windupSeconds
	if after < Stomp.FALL_SECONDS then
		local u = after / Stomp.FALL_SECONDS
		return height * (1 - u * u), Stomp.LEAN_BACK + (-Stomp.LEAN_IN - Stomp.LEAN_BACK) * u
	end
	after -= Stomp.FALL_SECONDS
	if after < Stomp.RECOVER_SECONDS then
		local u = after / Stomp.RECOVER_SECONDS
		return -Stomp.CROUCH * (1 - u), -Stomp.LEAN_IN * (1 - u)
	end
	return 0, 0
end

-- Seconds from the start of the jump until the creature lands.
function Stomp.impactAfter(windupSeconds: number): number
	return windupSeconds + Stomp.FALL_SECONDS
end

-- Is a player (offset dx, dy, dz of their root from where the feet land) stomped? Flat distance
-- counts; a player high in the air (jumping, or carried off) is missed.
function Stomp.squashed(dx: number, dy: number, dz: number, radius: number): boolean
	return math.sqrt(dx * dx + dz * dz) <= radius and dy >= -2 and dy <= 6
end

return Stomp
