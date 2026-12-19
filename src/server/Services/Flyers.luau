--!strict
-- Server side of the flying creatures (Config/Creatures `carrier`, so far Můra). Like the walkers
-- (Wanderers.luau) the server only moves an invisible, anchored "Root" box; every client builds the
-- mesh itself and glues it on (client/Creatures.luau). A flyer glides over the map, swoops down on a
-- player outside the safe zones, grabs them in its claws, carries them off and sets them down gently
-- somewhere else. Cartoon only: nothing is lost, and a running player outruns the swoop (Moderate 9+).
--
-- The held player's own client keeps their character under the claws (client/Carried.luau), because
-- each player's client owns their character's physics; the server only says when to hold and let go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Meshes = require(Shared.Visuals.Creatures.Meshes)
local Net = require(script.Parent.Parent.Net)
local World = require(script.Parent.World)
local Roam = require(script.Parent.Roam)

local Flyers = {}

local WANDER_RADIUS = 150
local CLIMB_SPEED = 12 -- studs per second up or down
local SWOOP_DIVE_SPEED = 20
local MAX_CARRY_SECONDS = 15
local HOLD_BELOW_CLAWS = 3 -- the held player's root hangs this far under the claws
local STAND_HEIGHT = 3 -- a standing player's root is about this high above the ground
local SWOOP_FROM = 25 -- studs away the dive starts
local CLOSE_IN = 8 -- studs: this close she stops turning and slides over the player

-- Server -> client only: (creature model, player, holding: boolean). true = the claws closed on the
-- player, false = set down. The held player's client moves their character; everybody hears a grunt.
local carryEvent = Net.event("Carry")

type Phase = "cruise" | "swoop" | "carry" | "land"

type Flyer = {
	model: Model,
	root: BasePart,
	carrier: CreatureConfig.Carrier,
	speed: number,
	position: Vector3, -- Y is the root's height
	facing: Vector3,
	target: Vector3,
	phase: Phase,
	prey: Player?,
	dropAt: Vector3?,
	carryStarted: number,
	lastGrab: { [Player]: number },
	bank: number,
	pitch: number,
	flap: number,
}

local function moveToward(current: number, wanted: number, maxStep: number): number
	if math.abs(wanted - current) <= maxStep then
		return wanted
	end
	return current + math.sign(wanted - current) * maxStep
end

-- Closest player in sight who is outside the safe zones and not just carried.
local function findPrey(f: Flyer, zones: { Roam.Zone }, now: number): Player?
	local best, bestDistance = nil, f.carrier.sightRange
	for _, p in Players:GetPlayers() do
		local r = Roam.rootOf(p)
		if
			r
			and not Roam.inZone(zones, r.Position)
			and now - (f.lastGrab[p] or -math.huge) > f.carrier.cooldownSeconds
		then
			local d = (Roam.flat(r.Position) - Roam.flat(f.position)).Magnitude
			if d < bestDistance then
				best, bestDistance = p, d
			end
		end
	end
	return best
end

-- A spot outside the safe zones, at least carryDistance away from where the player was grabbed.
local function dropPoint(from: Vector3, zones: { Roam.Zone }, rng: Random, carryDistance: number): Vector3
	local best = Roam.randomTarget(zones, rng, WANDER_RADIUS)
	for _ = 1, 10 do
		if (Roam.flat(best) - Roam.flat(from)).Magnitude >= carryDistance then
			break
		end
		best = Roam.randomTarget(zones, rng, WANDER_RADIUS)
	end
	return best
end

local function release(f: Flyer)
	local victim = f.prey
	f.prey = nil
	f.dropAt = nil
	f.phase = "cruise"
	if victim then
		carryEvent:FireAllClients(f.model, victim, false)
	end
end

function Flyers.start()
	local rng = Random.new()
	local zones = Roam.safeZones()
	local folder = Workspace:FindFirstChild("Creatures") or Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = Workspace
	local flyers: { Flyer } = {}

	for _, creature in CreatureConfig do
		local carrier = creature.carrier
		if not carrier then
			continue
		end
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
		start = Vector3.new(start.X, Roam.groundY(start, folder) + carrier.flyHeight, start.Z)
		root.CFrame = CFrame.new(start)
		model.Parent = folder
		table.insert(flyers, {
			model = model,
			root = root,
			carrier = carrier,
			speed = creature.walkSpeed,
			position = start,
			facing = Vector3.new(0, 0, -1),
			target = Roam.randomTarget(zones, rng, WANDER_RADIUS),
			phase = "cruise" :: Phase,
			prey = nil,
			dropAt = nil,
			carryStarted = 0,
			lastGrab = {},
			bank = 0,
			pitch = 0,
			flap = rng:NextNumber() * 10,
		})
	end

	Players.PlayerRemoving:Connect(function(player)
		for _, f in flyers do
			f.lastGrab[player] = nil
			if f.prey == player then
				release(f)
			end
		end
	end)

	local sightTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		sightTimer += dt
		local look = sightTimer > 0.3
		if look then
			sightTimer = 0
		end
		for _, f in flyers do
			local c = f.carrier
			local ground = Roam.groundY(f.position, folder)
			local wantedY = ground + c.flyHeight
			local climb = CLIMB_SPEED
			local before = f.facing
			local preyRoot = f.prey and Roam.rootOf(f.prey)

			if f.phase == "cruise" then
				if look then
					local prey = findPrey(f, zones, now)
					if prey then
						f.prey = prey
						f.phase = "swoop"
					end
				end
				local speed
				f.position, f.facing, speed = Roam.step(f.position, f.facing, f.target, f.speed, dt)
				if speed == 0 then
					f.target = Roam.randomTarget(zones, rng, WANDER_RADIUS) -- flyers never stop
				end
			elseif f.phase == "swoop" then
				if not preyRoot or Roam.inZone(zones, preyRoot.Position) then
					f.prey = nil
					f.phase = "cruise"
				else
					local claws = f.root.CFrame * c.clawOffset
					local distance = (Roam.flat(preyRoot.Position) - Roam.flat(claws)).Magnitude
					if distance > c.sightRange * 1.5 then
						f.prey = nil -- got away
						f.phase = "cruise"
					else
						-- Head for the player and dive as it gets close, so the claws end up just over them.
						local grabY = preyRoot.Position.Y + HOLD_BELOW_CLAWS - c.clawOffset.Y
						local t = math.clamp((distance - c.grabRange) / SWOOP_FROM, 0, 1)
						wantedY = grabY + (wantedY - grabY) * t
						climb = SWOOP_DIVE_SPEED
						local aim = preyRoot.Position - (claws - f.position) * Vector3.new(1, 0, 1)
						local toAim = Roam.flat(aim - f.position)
						if toAim.Magnitude < CLOSE_IN then
							-- Close: slide over the player without turning. Turning swings the claws
							-- round, which moved the aim again and made her shake back and forth.
							if toAim.Magnitude > 0.01 then
								f.position += toAim.Unit * math.min(c.swoopSpeed * dt, toAim.Magnitude)
							end
						else
							f.position, f.facing = Roam.step(f.position, f.facing, aim, c.swoopSpeed, dt)
						end
						local clawsY = claws.Y
						if
							distance <= c.grabRange
							and math.abs(clawsY - (preyRoot.Position.Y + HOLD_BELOW_CLAWS)) < 3
						then
							local victim = f.prey :: Player
							f.lastGrab[victim] = now
							f.phase = "carry"
							f.carryStarted = now
							f.dropAt = dropPoint(f.position, zones, rng, c.carryDistance)
							carryEvent:FireAllClients(f.model, victim, true)
						end
					end
				end
			elseif f.phase == "carry" or f.phase == "land" then
				local dropAt = f.dropAt
				if not preyRoot or not dropAt then
					release(f)
				elseif f.phase == "carry" then
					wantedY = ground + c.carryHeight
					local speed
					f.position, f.facing, speed = Roam.step(f.position, f.facing, dropAt, c.carrySpeed, dt)
					if speed == 0 or now - f.carryStarted > MAX_CARRY_SECONDS then
						f.phase = "land"
					end
				else
					-- Sink until the held player's feet are on the ground, then let go.
					wantedY = ground + STAND_HEIGHT + HOLD_BELOW_CLAWS - c.clawOffset.Y
					if math.abs(f.position.Y - wantedY) < 0.3 then
						release(f)
						f.target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
					end
				end
			end

			-- Height, then a gentle bob, a bank into turns and the nose down while diving.
			local y = moveToward(f.position.Y, wantedY, climb * dt)
			local vertical = if dt > 0 then (y - f.position.Y) / dt else 0
			f.position = Vector3.new(f.position.X, y, f.position.Z)
			local turn = before:Cross(f.facing).Y / math.max(dt, 1e-3)
			f.bank += (math.clamp(turn * 0.35, -0.45, 0.45) - f.bank) * math.min(1, dt * 3)
			f.pitch += (math.clamp(vertical * 0.03, -0.35, 0.25) - f.pitch) * math.min(1, dt * 3)
			f.flap += dt
			local at = f.position + Vector3.new(0, math.sin(f.flap * 2.2) * 0.5, 0)
			f.root.CFrame = CFrame.lookAt(at, at + f.facing) * CFrame.Angles(f.pitch, 0, f.bank)
		end
	end)
end

return Flyers
