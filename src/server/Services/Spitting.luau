--!strict
-- The glob a spitter (Stínožrout) lobs at a player: a big wobbly ball of green goo that flies in an
-- arc to where the player stood, bursts into a puddle and slimes everyone it splashes. Slimed
-- players glow green and walk slowly for a moment, then everything is back to normal. Nothing is
-- lost (Moderate 9+). The glob is an ordinary server part, so it works even when the creature is
-- only shown as an egg (EditableMesh not available).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Spit = require(Shared.Logic.Spit)
local Net = require(script.Parent.Parent.Net)
local Roam = require(script.Parent.Roam)

local Spitting = {}

local GOO = Color3.fromRGB(120, 220, 60)
local GOO_DARK = Color3.fromRGB(70, 160, 30)
local PUDDLE_SECONDS = 6

-- server -> client only: (landing position, splash radius, { slimed players }, sound id or "")
local splat = Net.event("Splat")

-- Each new slime gets a token, so an older one ending does not cut a newer one short.
local slimeToken: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(player)
	slimeToken[player] = nil
end)

local function slime(player: Player, spitter: CreatureConfig.Spitter)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	local token = (slimeToken[player] or 0) + 1
	slimeToken[player] = token
	if humanoid:GetAttribute("WalkSpeedBeforeSlime") == nil then
		humanoid:SetAttribute("WalkSpeedBeforeSlime", humanoid.WalkSpeed)
	end
	humanoid.WalkSpeed = math.min(humanoid.WalkSpeed, spitter.slowWalkSpeed)
	local glow = character:FindFirstChild("Slime")
	if not glow then
		local h = Instance.new("Highlight")
		h.Name = "Slime"
		h.FillColor = GOO
		h.FillTransparency = 0.45
		h.OutlineColor = GOO_DARK
		h.OutlineTransparency = 0.2
		h.Parent = character
	end
	task.delay(spitter.slowSeconds, function()
		if slimeToken[player] ~= token then
			return -- slimed again since, the newer slime ends it
		end
		slimeToken[player] = nil
		local before = humanoid:GetAttribute("WalkSpeedBeforeSlime")
		if typeof(before) == "number" and humanoid.Parent then
			humanoid.WalkSpeed = before
		end
		humanoid:SetAttribute("WalkSpeedBeforeSlime", nil)
		local h = character:FindFirstChild("Slime")
		if h then
			h:Destroy()
		end
	end)
end

local function puddle(at: Vector3, radius: number, parent: Instance)
	local p = Instance.new("Part")
	p.Name = "GooPuddle"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.25, radius * 1.6, radius * 1.6)
	p.CFrame = CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Glass
	p.Color = GOO
	p.Transparency = 0.25
	p.Parent = parent
	TweenService:Create(p, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
		Size = Vector3.new(0.25, radius * 2, radius * 2),
	}):Play()
	TweenService:Create(p, TweenInfo.new(PUDDLE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, PUDDLE_SECONDS + 0.2)
end

local function makeGlob(size: number): BasePart
	local glob = Instance.new("Part")
	glob.Name = "Spit"
	glob.Shape = Enum.PartType.Ball
	glob.Size = Vector3.one * size * 0.3
	glob.Anchored = true
	glob.CanCollide = false
	glob.CanQuery = false
	glob.CanTouch = false
	glob.Material = Enum.Material.Glass
	glob.Color = GOO
	glob.Transparency = 0.15
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, size * 0.15, 0)
	a0.Parent = glob
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -size * 0.15, 0)
	a1.Parent = glob
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.35
	trail.Color = ColorSequence.new(GOO, GOO_DARK)
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.Parent = glob
	local drips = Instance.new("ParticleEmitter")
	drips.Color = ColorSequence.new(GOO)
	drips.Size = NumberSequence.new(0.6, 0.1)
	drips.Lifetime = NumberRange.new(0.4, 0.7)
	drips.Rate = 25
	drips.Speed = NumberRange.new(1, 3)
	drips.Acceleration = Vector3.new(0, -40, 0)
	drips.SpreadAngle = Vector2.new(180, 180)
	drips.Parent = glob
	return glob
end

-- Lob a glob from `from` to `to` (both world positions; `to` is on the ground). `parent` holds the
-- glob and the puddle.
function Spitting.lob(spitter: CreatureConfig.Spitter, from: Vector3, to: Vector3, parent: Instance)
	local glob = makeGlob(spitter.globSize)
	glob.CFrame = CFrame.new(from)
	glob.Parent = parent
	TweenService:Create(glob, TweenInfo.new(0.2, Enum.EasingStyle.Back), {
		Size = Vector3.one * spitter.globSize,
	}):Play()
	local distance = (Roam.flat(to) - Roam.flat(from)).Magnitude
	local duration = Spit.flightTime(distance, spitter.globSpeed, 0.6, 1.6)
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / duration
		if t < 1 then
			local at = from:Lerp(to, t) + Vector3.new(0, Spit.lift(t, spitter.arcHeight), 0)
			-- Wobble like jelly while flying.
			local wobble = 1 + math.sin(t * 25) * 0.08
			glob.CFrame = CFrame.new(at) * CFrame.Angles(t * 6, t * 4, 0)
			glob.Size = Vector3.new(spitter.globSize * wobble, spitter.globSize / wobble, spitter.globSize)
			return
		end
		connection:Disconnect()
		glob:Destroy()
		local zones = Roam.safeZones()
		local slimed: { Player } = {}
		for _, player in Players:GetPlayers() do
			local root = Roam.rootOf(player)
			if root and not Roam.inZone(zones, root.Position) then
				local d = root.Position - to
				if Spit.splashed(d.X, d.Y, d.Z, spitter.splashRadius) then
					table.insert(slimed, player)
					slime(player, spitter)
				end
			end
		end
		puddle(to, spitter.splashRadius, parent)
		splat:FireAllClients(to, spitter.splashRadius, slimed, spitter.splatSound or "")
	end)
end

return Spitting
