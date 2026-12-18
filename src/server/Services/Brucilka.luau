--!strict
-- Bručilka, a sulky forest fairy who floats around the map, swings her baseball bat all the time and
-- has a spinning poop on her head. When a player who lost hearts to Šumák comes close (or she spots
-- one nearby), she flies over and bonks them back to full hearts. Cartoon only: the bonk heals,
-- it never hurts (Moderate 9+, ADR-001).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MonsterModels = require(ReplicatedStorage:WaitForChild("Shared").Visuals.MonsterModels)
local World = require(script.Parent.World)
local Roam = require(script.Parent.Roam)
local Hearts = require(script.Parent.Hearts)

local Brucilka = {}

local SCALE = 0.85
local HOVER = 1.5
local FLOAT_SPEED = 6
local HURRY_SPEED = 13
local SIGHT_RANGE = 40
local BONK_RANGE = 6
local REST_AFTER_BONK_SECONDS = 2
local WANDER_RADIUS = 140

function Brucilka.start()
	local model, joints = MonsterModels.buildBrucilka(SCALE)
	local root = model.PrimaryPart :: BasePart
	local feet = MonsterModels.brucilkaFeet(SCALE)
	local shout = World.label(root, "", 5.5 * SCALE, 6)
	shout.TextColor3 = Color3.fromRGB(255, 127, 160)
	local nameTag = World.label(root, "Bručilka", 4.6 * SCALE, 3)
	nameTag.TextColor3 = Color3.fromRGB(200, 255, 200)
	model.Parent = Workspace
	local shoulderRest = joints.shoulder.C0
	local poopRest = joints.poop.C0

	local rng = Random.new()
	local zones = Roam.safeZones()
	local position = Vector3.new(30, 0, -80)
	local facing = Vector3.new(0, 0, 1)
	local target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
	local mode: "wander" | "hurry" | "rest" = "wander"
	local patient: Player? = nil
	local modeSince = os.clock()
	local sightTimer = 0
	local bonkUntil = 0

	local function setMode(new: "wander" | "hurry" | "rest")
		mode = new
		modeSince = os.clock()
	end

	-- Nearest player within sight who is missing hearts.
	local function findPatient(): Player?
		local best, bestDistance = nil, SIGHT_RANGE
		for _, p in Players:GetPlayers() do
			local r = Roam.rootOf(p)
			if r and Hearts.get(p) < Hearts.MAX then
				local d = (Roam.flat(r.Position) - Roam.flat(position)).Magnitude
				if d < bestDistance then
					best, bestDistance = p, d
				end
			end
		end
		return best
	end

	local function bonk(player: Player)
		Hearts.fill(player)
		shout.Text = "BAC! ❤❤❤"
		bonkUntil = os.clock() + 0.6
		setMode("rest")
		task.delay(1.5, function()
			shout.Text = ""
		end)
	end

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local speed = 0
		local goal: Vector3? = nil

		if mode == "rest" then
			if now - modeSince > REST_AFTER_BONK_SECONDS then
				target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
				setMode("wander")
			end
		elseif mode == "hurry" then
			local r = patient and Roam.rootOf(patient)
			if not patient or not r or Hearts.get(patient) >= Hearts.MAX or now - modeSince > 15 then
				patient = nil
				setMode("wander")
			else
				goal = r.Position
				speed = HURRY_SPEED
				if (Roam.flat(r.Position) - Roam.flat(position)).Magnitude < BONK_RANGE then
					bonk(patient)
					patient = nil
				end
			end
		else
			goal = target
			speed = FLOAT_SPEED
			if (Roam.flat(target) - Roam.flat(position)).Magnitude < 3 then
				target = Roam.randomTarget(zones, rng, WANDER_RADIUS)
			end
			sightTimer += dt
			if sightTimer > 0.3 then
				sightTimer = 0
				local found = findPatient()
				if found then
					patient = found
					shout.Text = "No jo, už letím…"
					task.delay(1.5, function()
						if shout.Text == "No jo, už letím…" then
							shout.Text = ""
						end
					end)
					setMode("hurry")
				end
			end
		end

		if goal then
			position, facing, speed = Roam.step(position, facing, goal, speed, dt)
		end

		-- Floating bob, a lazy tilt into the flight, the bat swinging all the time (a big swing when
		-- she bonks someone) and the poop spinning on her head.
		local y = Roam.groundY(position, model) + feet + HOVER + math.sin(now * 2.2) * 0.35
		local at = Vector3.new(position.X, y, position.Z)
		local lean = if speed > 0 then math.rad(-8) else 0
		root.CFrame = CFrame.lookAt(at, at + facing) * CFrame.Angles(lean, 0, math.sin(now * 1.3) * 0.05)
		local swing = if now < bonkUntil
			then math.rad(-110) * math.sin((bonkUntil - now) / 0.6 * math.pi)
			else math.sin(now * 5) * math.rad(45)
		joints.shoulder.C0 = shoulderRest * CFrame.Angles(swing, 0, 0)
		joints.poop.C0 = poopRest * CFrame.Angles(0, now * 3 % (math.pi * 2), 0)
	end)
end

return Brucilka
