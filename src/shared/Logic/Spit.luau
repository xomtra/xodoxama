--!strict
-- A "spitter" (Stínožrout) rears back and lobs a giant glob of goo at a player (MD 2026-12-19:
-- "aby stínožrout plival na moji postavu obří plivance"). Pure numbers, so it runs under Lune too;
-- server/Services/Wanderers.luau moves the glob and client/Splat.luau shows the goo on screen.
-- Cartoon only (Moderate 9+): a hit player is slowed and slimed for a moment, nothing is lost.
local Spit = {}

Spit.REAR_BACK = 0.35 -- radians the creature leans back while winding up (+ = face up)
Spit.LUNGE = 0.2 -- radians it snaps forward when it spits
Spit.RECOVER_SECONDS = 0.6

-- Seconds the glob is in the air: slow enough to see it coming and step aside.
function Spit.flightTime(distance: number, speed: number, minSeconds: number, maxSeconds: number): number
	return math.clamp(distance / speed, minSeconds, maxSeconds)
end

-- Extra height of the glob above the straight line from mouth to target, at progress t (0..1).
-- A parabola that is 0 at both ends and `apex` in the middle.
function Spit.lift(t: number, apex: number): number
	local u = math.clamp(t, 0, 1)
	return 4 * apex * u * (1 - u)
end

-- How far the creature leans, `since` seconds after it started winding up: slowly back, a quick
-- snap forward at the spit, then settle upright.
function Spit.pitch(since: number, windupSeconds: number): number
	if since <= 0 then
		return 0
	elseif since < windupSeconds then
		local u = since / windupSeconds
		return Spit.REAR_BACK * u * u -- ease in, like drawing breath
	end
	local after = since - windupSeconds
	if after < 0.12 then
		return Spit.REAR_BACK + (-Spit.LUNGE - Spit.REAR_BACK) * (after / 0.12)
	elseif after < 0.12 + Spit.RECOVER_SECONDS then
		local u = (after - 0.12) / Spit.RECOVER_SECONDS
		return -Spit.LUNGE * (1 - u)
	end
	return 0
end

-- Is a player (offset dx, dy, dz from where the glob landed) inside the splash?
-- Flat distance counts, plus a little height so a jumping player still gets splashed.
function Spit.splashed(dx: number, dy: number, dz: number, radius: number): boolean
	return math.sqrt(dx * dx + dz * dz) <= radius and math.abs(dy) <= radius
end

return Spit
