--!strict
-- Server side of the roaming creatures (Config/Creatures). The server only moves an invisible,
-- anchored "Root" box per creature; every client builds the smooth mesh itself and glues it to the
-- root (client/Creatures.luau), because meshes made at runtime don't replicate. They avoid bases
-- and arena pits and only wander for now.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Meshes = require(Shared.Visuals.Creatures.Meshes)
local World = require(script.Parent.World)
local Roam = require(script.Parent.Roam)

local Wanderers = {}

local WANDER_RADIUS = 150
local PAUSE_MIN, PAUSE_MAX = 1, 5

type Walker = {
	root: BasePart,
	halfHeight: number,
	speed: number,
	sway: number,
	position: Vector3,
	facing: Vector3,
	target: Vector3,
	pausedUntil: number,
	gait: number,
}

function Wanderers.start()
	local rng = Random.new()
	local zones = Roam.safeZones()
	local folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = Workspace
	local walkers: { Walker } = {}

	for _, creature in CreatureConfig do
		local data = Meshes[creature.mesh]
		assert(data, "missing mesh " .. creature.mesh)
		local model = Instance.new("Model")
		model.Name = creature.id
		model:SetAttribute("Creature", creature.id)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local root = Instance.new("Part")
		root.Name = "Root"
		root.Size = data.size
		root.Anchored = true
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		root.Transparency = 1
		root.Parent = model
		model.PrimaryPart = root
		local tag = World.label(root, creature.name, data.size.Y / 2 + 1.5, 3)
		tag.TextColor3 = creature.labelColor
		local start = Roam.randomTarget(zones, rng, WANDER_RADIUS)
		root.CFrame = CFrame.new(start)
		model.Parent = folder
		table.insert(walkers, {
			root = root,
			halfHeight = data.size.Y / 2,
			speed = creature.walkSpeed,
			sway = creature.sway,
			position = start,
			facing = Vector3.new(0, 0, -1),
			target = Roam.randomTarget(zones, rng, WANDER_RADIUS),
			pausedUntil = 0,
			gait = 0,
		})
	end

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, w in walkers do
			local speed = 0
			if now >= w.pausedUntil then
				w.position, w.facing, speed = Roam.step(w.position, w.facing, w.target, w.speed, dt)
				if speed == 0 then
					-- Arrived: stand and look around for a moment, then pick a new spot.
					w.pausedUntil = now + rng:NextNumber(PAUSE_MIN, PAUSE_MAX)
					w.target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
				end
			end
			-- Heavy, lurching walk: lean side to side and bob; breathe slowly while standing.
			local lean, bob = 0, 0
			if speed > 0 then
				w.gait += dt * speed * 0.9
				lean = math.sin(w.gait) * w.sway
				bob = math.abs(math.sin(w.gait)) * 0.3
			else
				bob = math.sin(now * 1.5) * 0.08
			end
			local y = Roam.groundY(w.position, folder) + w.halfHeight + bob
			local at = Vector3.new(w.position.X, y, w.position.Z)
			w.root.CFrame = CFrame.lookAt(at, at + w.facing) * CFrame.Angles(0, 0, lean)
		end
	end)
end

return Wanderers
