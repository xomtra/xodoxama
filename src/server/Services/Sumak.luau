--!strict
-- Šumák, a grumpy walking TV that wanders the map and chases players. When he catches someone he
-- shouts "CHŇAP!" and the player is bumped away, tumbles over and gets back up. Purely playful: no
-- health, coins or monsters are lost, nothing gory (Moderate 9+, ADR-001). Bases and arena pits are
-- safe zones where he never bites. The knock-back itself is done by the player's own client
-- (it owns its character physics), triggered by the server-only "Bitten" event.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MonsterModels = require(ReplicatedStorage:WaitForChild("Shared").Visuals.MonsterModels)
local Net = require(script.Parent.Parent.Net)
local World = require(script.Parent.World)

local Sumak = {}

local SCALE = 1.2
local WALK_SPEED = 8
local CHASE_SPEED = 15
local SIGHT_RANGE = 45
local BITE_RANGE = 5
local CHASE_GIVE_UP_SECONDS = 10
local REST_AFTER_BITE_SECONDS = 3
local PLAYER_COOLDOWN_SECONDS = 10
local WANDER_RADIUS = 150

local bitten = Net.event("Bitten") -- server -> client only

type Zone = { center: Vector3, radius: number }

-- Bases and arena pits, where nobody gets bitten and Šumák does not go on purpose.
local function safeZones(): { Zone }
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

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inZone(zones: { Zone }, position: Vector3): boolean
	for _, zone in zones do
		if (flat(position) - flat(zone.center)).Magnitude < zone.radius then
			return true
		end
	end
	return false
end

local function randomTarget(zones: { Zone }, rng: Random): Vector3
	for _ = 1, 20 do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = 20 + rng:NextNumber() * (WANDER_RADIUS - 20)
		local point = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if not inZone(zones, point) then
			return point
		end
	end
	return Vector3.new(0, 0, 70)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

function Sumak.start()
	local model, hips = MonsterModels.buildSumak(SCALE)
	local root = model.PrimaryPart :: BasePart
	local height = MonsterModels.sumakHeight(SCALE)
	local shout = World.label(root, "", 4.5 * SCALE, 6)
	shout.TextColor3 = Color3.fromRGB(125, 255, 106)
	local nameTag = World.label(root, "Šumák", 3.2 * SCALE, 3)
	nameTag.TextColor3 = Color3.fromRGB(255, 230, 200)
	model.Parent = Workspace
	-- Leg swing goes into C0 (Motor6D.Transform is not replicated from the server).
	local restC0 = { hips[1].C0, hips[2].C0 }

	local rng = Random.new()
	local zones = safeZones()
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local position = Vector3.new(0, 0, 70)
	local facing = Vector3.new(0, 0, -1)
	local target = randomTarget(zones, rng)
	local mode: "wander" | "chase" | "rest" = "wander"
	local prey: Player? = nil
	local modeSince = os.clock()
	local lastBite: { [Player]: number } = {}
	local gait = 0

	local function groundY(at: Vector3): number
		local exclude: { Instance } = { model }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(exclude, p.Character)
			end
		end
		rayParams.FilterDescendantsInstances = exclude
		local hit = Workspace:Raycast(Vector3.new(at.X, 200, at.Z), Vector3.new(0, -400, 0), rayParams)
		return if hit then hit.Position.Y else 0
	end

	local function setMode(new: "wander" | "chase" | "rest")
		mode = new
		modeSince = os.clock()
	end

	local function findPrey(): Player?
		local best, bestDistance = nil, SIGHT_RANGE
		local now = os.clock()
		for _, p in Players:GetPlayers() do
			local r = rootOf(p)
			if
				r
				and not inZone(zones, r.Position)
				and now - (lastBite[p] or -math.huge) > PLAYER_COOLDOWN_SECONDS
			then
				local d = (flat(r.Position) - flat(position)).Magnitude
				if d < bestDistance then
					best, bestDistance = p, d
				end
			end
		end
		return best
	end

	local function bite(player: Player, r: BasePart)
		lastBite[player] = os.clock()
		shout.Text = "CHŇAP!"
		local away = flat(r.Position - position)
		local direction = if away.Magnitude > 0.1 then away.Unit else facing
		bitten:FireClient(player, direction)
		setMode("rest")
		task.delay(1.5, function()
			shout.Text = ""
		end)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastBite[player] = nil
	end)

	local sightTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local speed = 0
		local goal: Vector3? = nil

		if mode == "rest" then
			if now - modeSince > REST_AFTER_BITE_SECONDS then
				target = randomTarget(zones, rng)
				setMode("wander")
			end
		elseif mode == "chase" then
			local r = prey and rootOf(prey)
			if not prey or not r or inZone(zones, r.Position) or now - modeSince > CHASE_GIVE_UP_SECONDS then
				prey = nil
				target = randomTarget(zones, rng)
				setMode("wander")
			else
				goal = r.Position
				speed = CHASE_SPEED
				if (flat(r.Position) - flat(position)).Magnitude < BITE_RANGE then
					bite(prey, r)
					prey = nil
				end
			end
		else
			goal = target
			speed = WALK_SPEED
			if (flat(target) - flat(position)).Magnitude < 3 then
				target = randomTarget(zones, rng)
			end
			sightTimer += dt
			if sightTimer > 0.3 then
				sightTimer = 0
				local found = findPrey()
				if found then
					prey = found
					shout.Text = "GRRR!"
					task.delay(1, function()
						if shout.Text == "GRRR!" then
							shout.Text = ""
						end
					end)
					setMode("chase")
				end
			end
		end

		if goal then
			local toGoal = flat(goal) - flat(position)
			if toGoal.Magnitude > 0.5 then
				local wanted = toGoal.Unit
				facing = facing:Lerp(wanted, math.clamp(dt * 6, 0, 1))
				if facing.Magnitude < 0.01 then
					facing = wanted
				end
				facing = facing.Unit
				position += facing * math.min(speed * dt, toGoal.Magnitude)
			else
				speed = 0
			end
		end

		-- Cartoon gait: legs swing in turns, the case bobs and wobbles. Standing still: legs rest.
		local swing = 0
		if speed > 0 then
			gait += dt * speed * 1.4
			swing = math.sin(gait)
		else
			gait = 0
		end
		local bob = math.abs(swing) * 0.4 * SCALE
		local y = groundY(position) + height + bob
		local base = CFrame.lookAt(
			Vector3.new(position.X, y, position.Z),
			Vector3.new(position.X, y, position.Z) + facing
		)
		local wobble = if mode == "rest" then math.sin(now * 20) * 0.08 else swing * 0.06
		root.CFrame = base * CFrame.Angles(0, 0, wobble)
		local amplitude = if mode == "chase" then 0.7 else 0.5
		hips[1].C0 = restC0[1] * CFrame.Angles(swing * amplitude, 0, 0)
		hips[2].C0 = restC0[2] * CFrame.Angles(-swing * amplitude, 0, 0)
	end)
end

return Sumak
