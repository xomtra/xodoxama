--!strict
-- Server side of the roaming creatures (Config/Creatures). The server only moves an invisible,
-- anchored "Root" box per creature; every client builds the smooth mesh itself and glues it to the
-- root (client/Creatures.luau), because meshes made at runtime don't replicate. They avoid bases
-- and arena pits. An "eater" (Hejkal) walks up to a nearby player, opens its mouth, a toilet
-- flushes and the player pops back at their base. A "spitter" (Stínožrout) walks toward a player,
-- rears back and lobs a giant glob of goo at them (Spitting.luau). A "smasher" (Hromotluk) walks
-- toward a player, lifts his giant club and bonks them into the ground like a peg (Smashing.luau).
-- A "stomper" (Pes, the dog) walks toward a player, jumps up and stomps them flat as a pancake
-- (Squashing.luau). A "roller" (Kočka, the cat) puffs up into a giant ball and rolls players flat.
-- Cartoon only: nothing is lost (Moderate 9+).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Spit = require(Shared.Logic.Spit)
local Smash = require(Shared.Logic.Smash)
local Stomp = require(Shared.Logic.Stomp)
local Roll = require(Shared.Logic.Roll)
local Meshes = require(Shared.Visuals.Creatures.Meshes)
local Net = require(script.Parent.Parent.Net)
local World = require(script.Parent.World)
local Roam = require(script.Parent.Roam)
local Bases = require(script.Parent.Bases)
local Spitting = require(script.Parent.Spitting)
local Smashing = require(script.Parent.Smashing)
local Squashing = require(script.Parent.Squashing)

local Wanderers = {}

local WANDER_RADIUS = 150
local PAUSE_MIN, PAUSE_MAX = 1, 5
local GULP_SECONDS = 2.2 -- creature stands still with its mouth open
local SEND_HOME_AFTER = 1 -- seconds into the gulp

local gulp = Net.event("Gulp") -- server -> client only: (creature model, eaten player)

type Walker = {
	model: Model,
	root: BasePart,
	halfHeight: number,
	speed: number,
	sway: number,
	eater: CreatureConfig.Eater?,
	position: Vector3,
	facing: Vector3,
	target: Vector3,
	pausedUntil: number,
	gait: number,
	prey: Player?,
	lastGulp: { [Player]: number },
	spitter: CreatureConfig.Spitter?,
	smasher: CreatureConfig.Smasher?,
	stomper: CreatureConfig.Stomper?,
	roller: CreatureConfig.Roller?,
	ball: Ball?,
	rollFrom: Vector3, -- where the current roll started (flat)
	rollDir: Vector3,
	rollMax: number, -- studs: stops before a safe zone
	rolled: { [Player]: boolean }, -- flattened by the current roll already
	windupAt: number, -- when the current spit or club lift started (-inf = none)
	nextSpit: number, -- no spit or smash before this time
}

-- The cat's giant ball: ordinary server parts (a white ball with her face, ears, bow and tail), so
-- everyone sees it even when the creature itself is shown as an egg. Offsets and sizes are in units of
-- the ball's radius; -Z is where she faces before she starts rolling.
type BallPart = { part: BasePart, offset: CFrame, size: Vector3 }
type Ball = { parts: { BallPart }, shown: boolean }

local WHITE = Color3.fromRGB(240, 240, 236)
local PINK = Color3.fromRGB(240, 70, 190)
local BLACK = Color3.fromRGB(15, 15, 15)

local function makeBall(model: Model): Ball
	local folder = Instance.new("Folder")
	folder.Name = "Ball"
	local parts: { BallPart } = {}
	local function add(shape: Enum.MeshType, color: Color3, offset: CFrame, size: Vector3)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Transparency = 1
		p.Size = Vector3.one
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = shape
		mesh.Parent = p
		p.Parent = folder
		table.insert(parts, { part = p, offset = offset, size = size })
	end
	local sphere = Enum.MeshType.Sphere
	add(sphere, WHITE, CFrame.identity, Vector3.new(2, 2, 2))
	for _, x in { -1, 1 } do
		add(sphere, BLACK, CFrame.new(0.32 * x, 0.25, -0.93), Vector3.new(0.18, 0.3, 0.08)) -- eyes
		add(
			Enum.MeshType.Wedge,
			WHITE,
			CFrame.new(0.5 * x, 0.85, -0.15) * CFrame.Angles(0, 0, -0.5 * x),
			Vector3.new(0.12, 0.5, 0.45)
		) -- ears
		add(
			sphere,
			PINK,
			CFrame.new(0.16 * x, -0.42, -0.9) * CFrame.Angles(0, 0, 0.3 * x),
			Vector3.new(0.3, 0.18, 0.1)
		) -- bow
	end
	add(sphere, PINK, CFrame.new(0, 0.02, -1), Vector3.new(0.12, 0.09, 0.06)) -- nose
	add(sphere, WHITE, CFrame.new(0, -0.2, 1.05) * CFrame.Angles(0.6, 0, 0), Vector3.new(0.16, 0.7, 0.16)) -- tail
	folder.Parent = model
	return { parts = parts, shown = false }
end

-- Puts the ball at `center` with radius `radius`, turned by `spin` (radians rolled forward) and facing
-- `facing`. Hides it when radius is 0.
local function placeBall(ball: Ball, center: Vector3, radius: number, facing: Vector3, spin: number)
	local show = radius > 0.05
	if not show and not ball.shown then
		return
	end
	ball.shown = show
	local cf = CFrame.lookAt(center, center + facing) * CFrame.Angles(-spin, 0, 0)
	for _, b in ball.parts do
		b.part.Transparency = if show then 0 else 1
		if show then
			b.part.Size = b.size * radius
			b.part.CFrame = cf * CFrame.new(b.offset.Position * radius) * b.offset.Rotation
		end
	end
end

-- How far the cat can roll from `from` along `dir` before she would roll into a base or the arena.
local function freeRun(zones: { Roam.Zone }, from: Vector3, dir: Vector3, distance: number): number
	local step = 2
	local d = 0
	while d + step <= distance do
		if Roam.inZone(zones, from + dir * (d + step)) then
			return d
		end
		d += step
	end
	return distance
end

local function sendHome(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local home = Bases.spawnCFrame(player)
	if home then
		character:PivotTo(home)
	else
		character:PivotTo(CFrame.new(0, 10, 0))
	end
end

-- Closest player in sight who is outside safe zones and not just eaten (or spat at, or bonked).
local function findPrey(w: Walker, zones: { Roam.Zone }, now: number): Player?
	local hunter = w.eater or w.spitter or w.smasher or w.stomper or w.roller
	if not hunter then
		return nil
	end
	local best, bestDistance = nil, hunter.sightRange
	for _, p in Players:GetPlayers() do
		local r = Roam.rootOf(p)
		if
			r
			and not Roam.inZone(zones, r.Position)
			and now - (w.lastGulp[p] or -math.huge) > hunter.cooldownSeconds
		then
			local d = (Roam.flat(r.Position) - Roam.flat(w.position)).Magnitude
			if d < bestDistance then
				best, bestDistance = p, d
			end
		end
	end
	return best
end

function Wanderers.start()
	local rng = Random.new()
	local zones = Roam.safeZones()
	local folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = Workspace
	local walkers: { Walker } = {}

	for _, creature in CreatureConfig do
		if creature.carrier then
			continue -- flyers move in Flyers.luau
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
		root.CFrame = CFrame.new(start)
		model.Parent = folder
		table.insert(walkers, {
			model = model,
			root = root,
			halfHeight = data.size.Y / 2,
			speed = creature.walkSpeed,
			sway = creature.sway,
			eater = creature.eater,
			position = start,
			facing = Vector3.new(0, 0, -1),
			target = Roam.randomTarget(zones, rng, WANDER_RADIUS),
			pausedUntil = 0,
			gait = 0,
			prey = nil,
			lastGulp = {},
			spitter = creature.spitter,
			smasher = creature.smasher,
			stomper = creature.stomper,
			roller = creature.roller,
			ball = if creature.roller then makeBall(model) else nil,
			rollFrom = start,
			rollDir = Vector3.new(0, 0, -1),
			rollMax = 0,
			rolled = {},
			windupAt = -math.huge,
			nextSpit = 0,
		})
	end

	Players.PlayerRemoving:Connect(function(player)
		for _, w in walkers do
			w.lastGulp[player] = nil
			if w.prey == player then
				w.prey = nil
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
		for _, w in walkers do
			local speed = 0
			local eater = w.eater
			local spitter = w.spitter
			local smasher = w.smasher
			local stomper = w.stomper
			local roller = w.roller
			-- Spitters, smashers, stompers and rollers all chase a player, stop at a distance, wind up
			-- and strike.
			local striker = spitter or smasher or stomper or roller
			local strikeRange = if spitter
				then spitter.spitRange
				elseif smasher then smasher.smashRange
				elseif stomper then stomper.stompRange
				elseif roller then roller.rollRange
				else 0
			if striker and now >= w.pausedUntil and now >= w.nextSpit then
				if look and not w.prey then
					w.prey = findPrey(w, zones, now)
				end
				local preyRoot = w.prey and Roam.rootOf(w.prey)
				if w.prey and preyRoot and not Roam.inZone(zones, preyRoot.Position) then
					local victim = w.prey :: Player
					local distance = (Roam.flat(preyRoot.Position) - Roam.flat(w.position)).Magnitude
					if distance > striker.sightRange * 1.5 then
						w.prey = nil -- got away
					elseif distance <= strikeRange and smasher then
						-- Stop, face the player, lift the club, then slam it down in front. It lands
						-- where they stood; a player who keeps running gets away.
						w.prey = nil
						w.lastGulp[victim] = now
						w.windupAt = now
						w.pausedUntil = now
							+ Smash.impactAfter(smasher.windupSeconds)
							+ Smash.RECOVER_SECONDS
							+ 0.3
						w.nextSpit = now + smasher.restSeconds
						local toward = Roam.flat(preyRoot.Position - w.position)
						if toward.Magnitude > 0.1 then
							w.facing = toward.Unit
						end
						task.delay(Smash.impactAfter(smasher.windupSeconds), function()
							local spot = w.position + w.facing * smasher.reach
							Smashing.slam(
								smasher,
								Vector3.new(spot.X, Roam.groundY(spot, folder), spot.Z),
								folder
							)
						end)
					elseif distance <= strikeRange and roller then
						-- Puff up into a ball where she stands, then roll straight at where the player is
						-- now. A player who steps aside is missed.
						w.prey = nil
						w.lastGulp[victim] = now
						w.windupAt = now
						w.pausedUntil = now + Roll.duration(roller) + 0.3
						w.nextSpit = now + Roll.duration(roller) + roller.restSeconds
						local toward = Roam.flat(preyRoot.Position - w.position)
						if toward.Magnitude > 0.1 then
							w.facing = toward.Unit
						end
						w.rollFrom = w.position
						w.rollDir = w.facing
						w.rollMax = freeRun(zones, w.position, w.facing, roller.rollDistance)
						w.rolled = {}
						w.root:SetAttribute("Rolling", true) -- the clients hide the cat while she is a ball
					elseif distance <= strikeRange and stomper then
						-- Stop, face the player, crouch and jump, then land on the spot in front. The feet
						-- land where they stood; a player who keeps running gets away.
						w.prey = nil
						w.lastGulp[victim] = now
						w.windupAt = now
						w.pausedUntil = now
							+ Stomp.impactAfter(stomper.windupSeconds)
							+ Stomp.RECOVER_SECONDS
							+ 0.3
						w.nextSpit = now + stomper.restSeconds
						local toward = Roam.flat(preyRoot.Position - w.position)
						if toward.Magnitude > 0.1 then
							w.facing = toward.Unit
						end
						task.delay(Stomp.impactAfter(stomper.windupSeconds), function()
							local spot = w.position + w.facing * stomper.reach
							Squashing.stomp(
								stomper,
								Vector3.new(spot.X, Roam.groundY(spot, folder), spot.Z),
								w.facing,
								folder
							)
						end)
					elseif distance <= strikeRange and spitter then
						-- Stop, face the player, rear back, then spit at where they stand right now.
						-- The glob flies there; a player who keeps moving can dodge it.
						w.prey = nil
						w.lastGulp[victim] = now
						w.windupAt = now
						w.pausedUntil = now + spitter.windupSeconds + Spit.RECOVER_SECONDS + 0.3
						w.nextSpit = now + spitter.restSeconds
						local toward = Roam.flat(preyRoot.Position - w.position)
						if toward.Magnitude > 0.1 then
							w.facing = toward.Unit
						end
						local lastSeen = preyRoot.Position
						task.delay(spitter.windupSeconds, function()
							-- Aim where the player stands when the glob leaves the mouth.
							local root = Roam.rootOf(victim)
							local aim = if root then root.Position else lastSeen
							local ground = Vector3.new(aim.X, Roam.groundY(aim, folder), aim.Z)
							local centre = w.root.Position
							local mouth = CFrame.lookAt(centre, centre + w.facing) * spitter.mouthOffset
							Spitting.lob(spitter, mouth, ground, folder)
						end)
					else
						w.position, w.facing, speed =
							Roam.step(w.position, w.facing, preyRoot.Position, striker.chaseSpeed, dt)
					end
				else
					w.prey = nil
				end
			end
			if now >= w.pausedUntil and not (striker and w.prey) then
				if eater and look and not w.prey then
					w.prey = findPrey(w, zones, now)
				end
				local preyRoot = w.prey and Roam.rootOf(w.prey)
				if eater and w.prey and preyRoot and not Roam.inZone(zones, preyRoot.Position) then
					local victim = w.prey :: Player
					local distance = (Roam.flat(preyRoot.Position) - Roam.flat(w.position)).Magnitude
					if distance > eater.sightRange * 1.5 then
						w.prey = nil -- got away
					elseif distance <= eater.gulpRange then
						-- Gulp: face the player, stand still with the mouth open, send them home.
						w.prey = nil
						w.lastGulp[victim] = now
						w.pausedUntil = now + GULP_SECONDS
						local toward = Roam.flat(preyRoot.Position - w.position)
						if toward.Magnitude > 0.1 then
							w.facing = toward.Unit
						end
						gulp:FireAllClients(w.model, victim)
						task.delay(SEND_HOME_AFTER, sendHome, victim)
					else
						w.position, w.facing, speed =
							Roam.step(w.position, w.facing, preyRoot.Position, eater.chaseSpeed, dt)
					end
				else
					w.prey = nil
					w.position, w.facing, speed = Roam.step(w.position, w.facing, w.target, w.speed, dt)
					if speed == 0 then
						-- Arrived: stand and look around for a moment, then pick a new spot.
						w.pausedUntil = now + rng:NextNumber(PAUSE_MIN, PAUSE_MAX)
						w.target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
					end
				end
			end
			-- The cat's ball: puff up, roll, shrink back (Shared/Logic/Roll.luau).
			local ball = w.ball
			if roller and ball then
				local since = now - w.windupAt
				if since >= 0 and since <= Roll.duration(roller) + 0.1 then
					local grow, rolled, rolling = Roll.phase(since, roller)
					rolled = math.min(rolled, w.rollMax)
					w.position = w.rollFrom + w.rollDir * rolled
					local ground = Roam.groundY(w.position, folder)
					local size = Roll.size(grow, roller.ballSize)
					local radius = if grow > 0 then size / 2 else 0
					local bottom = Vector3.new(w.position.X, ground, w.position.Z)
					placeBall(
						ball,
						bottom + Vector3.new(0, radius, 0),
						radius,
						w.rollDir,
						Roll.spin(rolled, size)
					)
					if rolling and rolled < w.rollMax then
						Squashing.rollOver(
							bottom,
							radius + 1,
							w.rollDir,
							roller.flatSeconds,
							w.rolled,
							folder
						)
					end
				elseif ball.shown or w.root:GetAttribute("Rolling") then
					placeBall(ball, w.position, 0, w.facing, 0)
					w.root:SetAttribute("Rolling", nil)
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
			local hop = 0
			local pitch = if spitter
				then Spit.pitch(now - w.windupAt, spitter.windupSeconds)
				elseif smasher then Smash.pitch(now - w.windupAt, smasher.windupSeconds)
				else 0
			if stomper then
				hop, pitch = Stomp.hop(now - w.windupAt, stomper.windupSeconds, stomper.hopHeight)
			end
			local y = Roam.groundY(w.position, folder) + w.halfHeight + bob + hop
			local at = Vector3.new(w.position.X, y, w.position.Z)
			w.root.CFrame = CFrame.lookAt(at, at + w.facing) * CFrame.Angles(pitch, 0, lean)
		end
	end)
end

return Wanderers
