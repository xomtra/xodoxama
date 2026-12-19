--!strict
-- Walk cycle of the roaming creatures: how far each arm and leg swings at a given moment.
-- Pure numbers, so it runs under Lune too; client/CreatureRig.luau turns them into bone poses.
-- swing: radians around the creature's side axis, + = forward (toward -Z, the face).
-- flail: radians outward, away from the body (arms only): the "waving arms" (MD 2026-12-19).
local Gait = {}

export type Joint = { swing: number, flail: number }
export type Pose = { [string]: Joint }

Gait.LEG_SWING = 0.55
Gait.KNEE_BEND = 0.7
Gait.ARM_SWING = 0.7
Gait.ARM_FLAIL = 0.3
Gait.ELBOW_REST = 0.3
Gait.ELBOW_BEND = 0.4
Gait.IDLE_ARM = 0.12

local SIDES = { { name = "L", sign = 1 }, { name = "R", sign = -1 } }

-- phase: walk cycle angle (radians, grows with distance walked); walk: 0 standing, 1 normal
-- walking pace, a bit more when chasing; t: seconds, for the idle sway that never stops.
function Gait.pose(phase: number, walk: number, t: number): Pose
	local pose: Pose = {}
	for _, side in SIDES do
		local s = side.sign
		local stride = math.sin(phase) * s -- +1: this leg is fully forward
		local idle = Gait.IDLE_ARM * math.sin(t * 1.7 + (if s > 0 then 0 else 1.3))
		pose["upperLeg" .. side.name] = { swing = Gait.LEG_SWING * walk * stride, flail = 0 }
		-- The knee bends (shin goes back) while the leg is carried forward.
		pose["lowerLeg" .. side.name] =
			{ swing = -Gait.KNEE_BEND * walk * math.max(0, -math.cos(phase) * s), flail = 0 }
		-- Arms go against the legs and fling out to the side at the ends of the swing.
		pose["upperArm" .. side.name] = {
			swing = -Gait.ARM_SWING * walk * stride + idle,
			flail = Gait.ARM_FLAIL * walk * math.abs(stride) + 0.08 * math.sin(t * 2.3 + s),
		}
		pose["lowerArm" .. side.name] =
			{ swing = Gait.ELBOW_REST + Gait.ELBOW_BEND * walk * math.max(0, -stride), flail = 0 }
	end
	return pose
end

Gait.WING_BEAT = 0.55
Gait.MANE_RIPPLE = 0.18
Gait.LEG_DANGLE = 0.22

-- Flight of a flyer (Můra, MD 2026-12-19: "aby se za letu hýbal"): the strands spread to the sides
-- beat slowly like wings (flail + = up), the mane over the back ripples a moment later and the
-- dangling legs sway. t: seconds; effort: 0 hovering .. 1 cruising, a bit more when swooping
-- (beats faster and wider). beat: wing-beat angle from Gait.flyBeat, which must be summed up step by
-- step: multiplying the whole elapsed time by a changing rate made the wings jump back and forth
-- ("moc rychle se chvěje", MD 2026-12-19).
function Gait.fly(beat: number, t: number, effort: number): Pose
	local pose: Pose = {}
	for _, side in SIDES do
		local lag = if side.sign > 0 then 0 else 1.1
		pose["wing" .. side.name] = {
			swing = 0.1 * math.sin(beat - 0.6),
			flail = Gait.WING_BEAT * (0.6 + 0.4 * effort) * math.sin(beat),
		}
		pose["mane" .. side.name] = { swing = Gait.MANE_RIPPLE * math.sin(beat - 1.2 + lag * 0.3), flail = 0 }
		pose["upperLeg" .. side.name] = { swing = Gait.LEG_DANGLE * math.sin(t * 1.6 + lag), flail = 0 }
		pose["lowerLeg" .. side.name] = { swing = -0.15 - 0.12 * math.sin(t * 1.6 + 0.8 + lag), flail = 0 }
	end
	return pose
end

-- Advance the wing-beat angle by one frame: faster beats when hurrying.
function Gait.flyBeat(beat: number, dt: number, effort: number): number
	return (beat + dt * (3 + 2 * math.clamp(effort, 0, 1.3))) % (2 * math.pi)
end

-- How much walking to show for a ground speed, given the creature's normal walk speed.
function Gait.walkAmount(speed: number, walkSpeed: number): number
	if walkSpeed <= 0 then
		return 0
	end
	return math.clamp(speed / walkSpeed, 0, 1.3)
end

-- Full cycles per stud walked: one cycle is two steps, about as long as the creature is tall.
function Gait.advance(phase: number, distance: number, height: number): number
	return (phase + distance / math.max(height, 1) * 2 * math.pi) % (2 * math.pi)
end

return Gait
