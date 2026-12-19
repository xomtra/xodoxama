--!strict
-- The dog (a "stomper", Config/Creatures) lands on a player and stomps them flat as a pancake
-- (MD 2026-12-19: "pejsek na postavu dupne a zadupne ji na placku"), and the cat's giant ball rolls
-- them flat ("prevalcovat postavu"). The player's character is hidden
-- for a moment and a flat picture of their own avatar lies on the ground in its place; then they pop
-- back up with a little hop. They can't walk or jump while flat. Nothing is lost (Moderate 9+).
-- Everything here is ordinary server parts and the player's own character, so it works even when
-- the dog is only shown as an egg (EditableMesh not available).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Stomp = require(Shared.Logic.Stomp)
local Roam = require(script.Parent.Roam)
local Smashing = require(script.Parent.Smashing)

local Squashing = {}

local PANCAKE_SIZE = 7 -- studs: a bit wider and longer than a standing player is tall, so it looks squashed
local WAS = "TransparencyBeforeFlat"

-- Each new stomp gets a token, so an older one ending does not pop up a newer one early.
local flatToken: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(player)
	flatToken[player] = nil
end)

local function setHidden(character: Model, hidden: boolean)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			local was = d:GetAttribute(WAS)
			if hidden then
				if was == nil then
					d:SetAttribute(WAS, d.Transparency)
				end
				d.Transparency = 1
			elseif typeof(was) == "number" then
				d.Transparency = was
				d:SetAttribute(WAS, nil)
			end
		end
	end
end

-- A flat picture of the player's own avatar lying on the ground, head away from the dog.
local function pancake(
	player: Player,
	at: Vector3,
	away: Vector3,
	parent: Instance,
	seconds: number
): BasePart
	local p = Instance.new("Part")
	p.Name = "Pancake"
	p.Size = Vector3.new(PANCAKE_SIZE, 0.1, PANCAKE_SIZE)
	p.CFrame = CFrame.lookAt(at + Vector3.new(0, 0.1, 0), at + Vector3.new(0, 0.1, 0) + away)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	local picture = Instance.new("Decal")
	picture.Face = Enum.NormalId.Top
	picture.Texture = `rbxthumb://type=Avatar&id={player.UserId}&w=420&h=420`
	picture.Parent = p
	p.Parent = parent
	Debris:AddItem(p, seconds + 1)
	return p
end

local function flatten(player: Player, seconds: number, away: Vector3, parent: Instance)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local token = (flatToken[player] or 0) + 1
	flatToken[player] = token
	if character:GetAttribute("Pegged") == nil then
		-- A slimed player (Spitting.luau) walks slowly for now; remember their normal speed instead.
		local normal = humanoid:GetAttribute("WalkSpeedBeforeSlime")
		humanoid:SetAttribute(
			"WalkSpeedBeforeFlat",
			if typeof(normal) == "number" then normal else humanoid.WalkSpeed
		)
		humanoid:SetAttribute("JumpPowerBeforeFlat", humanoid.JumpPower)
		humanoid:SetAttribute("JumpHeightBeforeFlat", humanoid.JumpHeight)
	end
	character:SetAttribute("Pegged", true) -- Roam.rootOf skips them, so nobody else grabs them meanwhile
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	setHidden(character, true)
	local ground = Roam.groundY(root.Position, parent)
	local flat = pancake(player, Vector3.new(root.Position.X, ground, root.Position.Z), away, parent, seconds)
	task.delay(seconds, function()
		flat:Destroy()
		if flatToken[player] ~= token then
			return -- stomped again since, the newer stomp lets them up
		end
		flatToken[player] = nil
		if player.Character ~= character or not humanoid.Parent then
			return -- respawned meanwhile: the new character is free anyway
		end
		setHidden(character, false)
		character:SetAttribute("Pegged", nil)
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.new(0, 30, 0) -- boing, back on their feet
		local function restore(attr: string): number?
			local before = humanoid:GetAttribute(attr)
			humanoid:SetAttribute(attr, nil)
			return if typeof(before) == "number" then before else nil
		end
		humanoid.WalkSpeed = restore("WalkSpeedBeforeFlat") or 16
		humanoid.JumpPower = restore("JumpPowerBeforeFlat") or 50
		humanoid.JumpHeight = restore("JumpHeightBeforeFlat") or 7.2
	end)
end

-- The dog's feet land at `at` (on the ground), facing `facing`. Squashes everyone there outside the
-- safe zones and tells every client to throw dust and shake. `parent` holds the pancakes.
function Squashing.stomp(stomper: CreatureConfig.Stomper, at: Vector3, facing: Vector3, parent: Instance)
	local zones = Roam.safeZones()
	local squashed: { Player } = {}
	for _, player in Players:GetPlayers() do
		local root = Roam.rootOf(player)
		if root and not Roam.inZone(zones, root.Position) then
			local d = root.Position - at
			if Stomp.squashed(d.X, d.Y, d.Z, stomper.hitRadius) then
				table.insert(squashed, player)
				flatten(player, stomper.flatSeconds, facing, parent)
			end
		end
	end
	-- The same dust, shake, deep echoing sound and big word as Hromotluk's club.
	Smashing.announce(at, stomper.hitRadius, squashed, stomper.stompSound or "", "PLACK!")
end

-- The cat's giant ball (a "roller", Config/Creatures) rolls over the ground; its bottom is at `at`.
-- Squashes everyone within `radius` (flat) who isn't in `already` yet and adds them there, so one
-- roll flattens each player once. Tells the clients only when somebody got flattened.
function Squashing.rollOver(
	at: Vector3,
	radius: number,
	facing: Vector3,
	seconds: number,
	already: { [Player]: boolean },
	parent: Instance
)
	local zones = Roam.safeZones()
	local squashed: { Player } = {}
	for _, player in Players:GetPlayers() do
		local root = Roam.rootOf(player)
		if root and not already[player] and not Roam.inZone(zones, root.Position) then
			local d = root.Position - at
			if Stomp.squashed(d.X, d.Y, d.Z, radius) then
				already[player] = true
				table.insert(squashed, player)
				flatten(player, seconds, facing, parent)
			end
		end
	end
	if #squashed > 0 then
		Smashing.announce(at, radius, squashed, "", "PLACK!")
	end
end

return Squashing
