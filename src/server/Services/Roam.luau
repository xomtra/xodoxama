--!strict
-- Shared helpers for characters that wander the map (Šumák, Bručilka): safe zones, random targets and
-- the ground height under a point.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Roam = {}

export type Zone = { center: Vector3, radius: number }

-- Bases and arena pits: nobody gets bitten there, and wanderers do not head there on purpose.
function Roam.safeZones(): { Zone }
	local zones = {}
	local bases = Workspace:FindFirstChild("Bases")
	for _, base in if bases then bases:GetChildren() else {} do
		local anchor = base:FindFirstChild("Anchor")
		if anchor and anchor:IsA("BasePart") then
			table.insert(zones, { center = anchor.Position, radius = 24 })
		end
	end
	local arena = Workspace:FindFirstChild("Arena")
	for _, pit in if arena then arena:GetChildren() else {} do
		local floor = pit:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			table.insert(zones, { center = floor.Position, radius = 32 })
		end
	end
	return zones
end

function Roam.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Roam.inZone(zones: { Zone }, position: Vector3): boolean
	for _, zone in zones do
		if (Roam.flat(position) - Roam.flat(zone.center)).Magnitude < zone.radius then
			return true
		end
	end
	return false
end

function Roam.randomTarget(zones: { Zone }, rng: Random, radius: number): Vector3
	for _ = 1, 20 do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = 20 + rng:NextNumber() * (radius - 20)
		local point = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if not Roam.inZone(zones, point) then
			return point
		end
	end
	return Vector3.new(0, 0, 70)
end

-- Root part of a living player character, or nil. A player stuck in the ground after Hromotluk's
-- club (Smashing.luau) counts as nil too, so no creature grabs, eats or bonks them meanwhile.
function Roam.rootOf(player: Player): BasePart?
	local character = player.Character
	if character and character:GetAttribute("Pegged") then
		return nil
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

-- Height of the ground under a point, ignoring the wanderer itself and all player characters.
function Roam.groundY(at: Vector3, ignore: Instance): number
	local exclude: { Instance } = { ignore }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local hit = Workspace:Raycast(Vector3.new(at.X, 200, at.Z), Vector3.new(0, -400, 0), params)
	return if hit then hit.Position.Y else 0
end

-- Smoothly turn `facing` toward `goal` and step `position` there at `speed`. Returns the new
-- position, facing and the speed actually used (0 when already there).
function Roam.step(
	position: Vector3,
	facing: Vector3,
	goal: Vector3,
	speed: number,
	dt: number
): (Vector3, Vector3, number)
	local toGoal = Roam.flat(goal) - Roam.flat(position)
	if toGoal.Magnitude <= 0.5 then
		return position, facing, 0
	end
	local wanted = toGoal.Unit
	local turned = facing:Lerp(wanted, math.clamp(dt * 6, 0, 1))
	turned = if turned.Magnitude < 0.01 then wanted else turned.Unit
	return position + turned * math.min(speed * dt, toGoal.Magnitude), turned, speed
end

return Roam
