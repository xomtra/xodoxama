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
local Roam = require(script.Parent.Roam)
local Hearts = require(script.Parent.Hearts)
local Bases = require(script.Parent.Bases)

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
	local zones = Roam.safeZones()

	local position = Vector3.new(0, 0, 70)
	local facing = Vector3.new(0, 0, -1)
	local target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
	local mode: "wander" | "chase" | "rest" = "wander"
	local prey: Player? = nil
	local modeSince = os.clock()
	local lastBite: { [Player]: number } = {}
	local gait = 0

	local function setMode(new: "wander" | "chase" | "rest")
		mode = new
		modeSince = os.clock()
	end

	local function findPrey(): Player?
		local best, bestDistance = nil, SIGHT_RANGE
		local now = os.clock()
		for _, p in Players:GetPlayers() do
			local r = Roam.rootOf(p)
			if
				r
				and not Roam.inZone(zones, r.Position)
				and now - (lastBite[p] or -math.huge) > PLAYER_COOLDOWN_SECONDS
			then
				local d = (Roam.flat(r.Position) - Roam.flat(position)).Magnitude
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
		local away = Roam.flat(r.Position - position)
		local direction = if away.Magnitude > 0.1 then away.Unit else facing
		bitten:FireClient(player, direction)
		-- Out of hearts: Šumák "sends you home" (refilled, nothing lost).
		if Hearts.take(player) then
			task.delay(1.2, function()
				local home = Bases.spawnCFrame(player)
				if home and player.Character then
					player.Character:PivotTo(home)
				end
			end)
		end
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
				target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
				setMode("wander")
			end
		elseif mode == "chase" then
			local r = prey and Roam.rootOf(prey)
			if
				not prey
				or not r
				or Roam.inZone(zones, r.Position)
				or now - modeSince > CHASE_GIVE_UP_SECONDS
			then
				prey = nil
				target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
				setMode("wander")
			else
				goal = r.Position
				speed = CHASE_SPEED
				if (Roam.flat(r.Position) - Roam.flat(position)).Magnitude < BITE_RANGE then
					bite(prey, r)
					prey = nil
				end
			end
		else
			goal = target
			speed = WALK_SPEED
			if (Roam.flat(target) - Roam.flat(position)).Magnitude < 3 then
				target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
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
			position, facing, speed = Roam.step(position, facing, goal, speed, dt)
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
		local y = Roam.groundY(position, model) + height + bob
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
