--!strict
-- The club of a smasher (Hromotluk) coming down: every player under it outside the safe zones is
-- bonked into the ground like a tent peg. They stick out up to the shoulders with stars spinning
-- over their head, can't walk or jump for a moment, then pop back out with a little hop. Nothing is
-- lost (Moderate 9+). Everything here is ordinary server parts and the player's own character, so it
-- works even when the creature is only shown as an egg (EditableMesh not available).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Smash = require(Shared.Logic.Smash)
local Net = require(script.Parent.Parent.Net)
local Roam = require(script.Parent.Roam)

local Smashing = {}

local DIRT = Color3.fromRGB(92, 64, 40)
local DIRT_DARK = Color3.fromRGB(52, 36, 22)
local MAX_SINK = 7 -- studs; a jumping player goes in deeper, but never out of sight

-- server -> client only: (where it landed, hit radius, { hit players }, sound id or "", word or nil)
local bonk = Net.event("Bonk")

-- Each new bonk gets a token, so an older one ending does not pull a newer one out early.
local pegToken: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(player)
	pegToken[player] = nil
end)

-- Root height above the ground when standing: R15 uses HipHeight, R6 has fixed 2-stud legs.
local function rootAbove(humanoid: Humanoid, root: BasePart): number
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		return root.Size.Y / 2 + 2
	end
	return humanoid.HipHeight + root.Size.Y / 2
end

local function hole(at: Vector3, parent: Instance, seconds: number)
	local p = Instance.new("Part")
	p.Name = "PegHole"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.2, 3.2, 3.2)
	p.CFrame = CFrame.new(at + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Ground
	p.Color = DIRT_DARK
	p.Parent = parent
	-- A ring of loose dirt around the hole.
	local ring = p:Clone()
	ring.Name = "PegDirt"
	ring.Size = Vector3.new(0.15, 4.6, 4.6)
	ring.CFrame = p.CFrame * CFrame.new(-0.03, 0, 0)
	ring.Color = DIRT
	ring.Parent = parent
	Debris:AddItem(p, seconds + 1)
	Debris:AddItem(ring, seconds + 1)
end

local function stars(head: BasePart): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Dizzy"
	gui.Size = UDim2.fromOffset(90, 40)
	gui.StudsOffset = Vector3.new(0, 1.6, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "★ ★ ★"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 230, 80)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	TweenService
		:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Rotation = 18,
		})
		:Play()
	gui.Parent = head
	return gui
end

local function peg(player: Player, smasher: CreatureConfig.Smasher, parent: Instance)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local token = (pegToken[player] or 0) + 1
	pegToken[player] = token
	local ground = Roam.groundY(root.Position, parent)
	local down = Smash.sinkBy(root.Position.Y, ground, rootAbove(humanoid, root), smasher.sinkDepth, MAX_SINK)
	if character:GetAttribute("Pegged") == nil then
		-- A slimed player (Spitting.luau) walks slowly for now; remember their normal speed instead.
		local normal = humanoid:GetAttribute("WalkSpeedBeforeSlime")
		humanoid:SetAttribute(
			"WalkSpeedBeforePeg",
			if typeof(normal) == "number" then normal else humanoid.WalkSpeed
		)
		humanoid:SetAttribute("JumpPowerBeforePeg", humanoid.JumpPower)
		humanoid:SetAttribute("JumpHeightBeforePeg", humanoid.JumpHeight)
	end
	character:SetAttribute("Pegged", true) -- Roam.rootOf skips pegged players, so nobody else grabs them
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	character:PivotTo(character:GetPivot() - Vector3.new(0, down, 0))
	hole(Vector3.new(root.Position.X, ground, root.Position.Z), parent, smasher.stuckSeconds)
	local head = character:FindFirstChild("Head")
	local dizzy = if head and head:IsA("BasePart") then stars(head) else nil
	task.delay(smasher.stuckSeconds, function()
		if dizzy then
			dizzy:Destroy()
		end
		if pegToken[player] ~= token then
			return -- bonked again since, the newer bonk lets them out
		end
		pegToken[player] = nil
		if player.Character ~= character or not humanoid.Parent then
			return -- respawned meanwhile: the new character is free anyway
		end
		character:SetAttribute("Pegged", nil)
		character:PivotTo(character:GetPivot() + Vector3.new(0, down + 0.3, 0))
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.new(0, 30, 0) -- pop out like a cork
		local function restore(attr: string): number?
			local before = humanoid:GetAttribute(attr)
			humanoid:SetAttribute(attr, nil)
			return if typeof(before) == "number" then before else nil
		end
		humanoid.WalkSpeed = restore("WalkSpeedBeforePeg") or 16
		humanoid.JumpPower = restore("JumpPowerBeforePeg") or 50
		humanoid.JumpHeight = restore("JumpHeightBeforePeg") or 7.2
	end)
end

-- The club lands at `at` (on the ground). Bonks everyone under it outside the safe zones and tells
-- every client to boom, shake and throw dust. `parent` holds the holes.
function Smashing.slam(smasher: CreatureConfig.Smasher, at: Vector3, parent: Instance)
	local zones = Roam.safeZones()
	local bonked: { Player } = {}
	for _, player in Players:GetPlayers() do
		local root = Roam.rootOf(player)
		if root and not Roam.inZone(zones, root.Position) then
			local d = root.Position - at
			if Smash.bonked(d.X, d.Y, d.Z, smasher.hitRadius) then
				table.insert(bonked, player)
				peg(player, smasher, parent)
			end
		end
	end
	Smashing.announce(at, smasher.hitRadius, bonked, smasher.bonkSound or "", nil)
end

-- Tells every client to throw dust and shake the camera at `at`; the hit players also see `word`
-- ("BONK!" when nil). Also used by the dog's stomp (Squashing.luau).
function Smashing.announce(at: Vector3, radius: number, hit: { Player }, soundId: string, word: string?)
	bonk:FireAllClients(at, radius, hit, soundId, word)
end

return Smashing
