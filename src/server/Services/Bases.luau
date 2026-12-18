--!strict
-- Assigns each player one base (plot) from Workspace.Bases. A base is a Model with an "Anchor"
-- part and "Slot1".."SlotN" parts, built in Studio and stored in git as .rbxm (see docs/art.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local MonsterModels = require(ReplicatedStorage:WaitForChild("Shared").Visuals.MonsterModels)

local Bases = {}

local owners: { [Model]: Player } = {}
local byPlayer: { [Player]: Model } = {}
local shown: { [Model]: { [number]: Model } } = {}

local function setSign(base: Model, text: string)
	local sign = base:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChild("Label")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

function Bases.assign(player: Player): Model?
	local folder = Workspace:FindFirstChild("Bases")
	if not folder then
		warn("Workspace.Bases is missing")
		return nil
	end
	for _, base in folder:GetChildren() do
		if base:IsA("Model") and owners[base] == nil then
			owners[base] = player
			byPlayer[player] = base
			base:SetAttribute("OwnerUserId", player.UserId)
			-- DisplayName is already filtered by Roblox, so it may be shown to other players.
			setSign(base, `Základna: {player.DisplayName}`)
			return base
		end
	end
	return nil -- server full; caller kicks with a friendly message
end

function Bases.release(player: Player)
	local base = byPlayer[player]
	if base then
		owners[base] = nil
		base:SetAttribute("OwnerUserId", nil)
		setSign(base, "Volná základna")
		for _, model in shown[base] or {} do
			model:Destroy()
		end
		shown[base] = nil
	end
	byPlayer[player] = nil
end

function Bases.of(player: Player): Model?
	return byPlayer[player]
end

function Bases.ownerOf(base: Model): Player?
	return owners[base]
end

function Bases.slotPart(base: Model, slot: number): BasePart?
	local part = base:FindFirstChild(`Slot{slot}`)
	return if part and part:IsA("BasePart") then part else nil
end

function Bases.distanceTo(player: Player, part: BasePart): number
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return math.huge
	end
	return (root.Position - part.Position).Magnitude
end

-- Where the player's character appears: in front of their base, facing the arena.
function Bases.spawnCFrame(player: Player): CFrame?
	local base = byPlayer[player]
	local spawn = base and base:FindFirstChild("Spawn")
	if spawn and spawn:IsA("BasePart") then
		return spawn.CFrame + Vector3.new(0, 4, 0)
	end
	return nil
end

-- What stands on a slot: a monster (gently bobbing) or an egg (wobbling, with a countdown label).
local function place(player: Player, slot: number, model: Model, label: string?): Model?
	local base = byPlayer[player]
	local pad = base and Bases.slotPart(base, slot)
	if not base or not pad then
		model:Destroy()
		return nil
	end
	Bases.clearSlot(player, slot)
	local root = model.PrimaryPart :: BasePart
	local anchor = base.PrimaryPart or pad
	local look = anchor.CFrame.LookVector
	local at = pad.Position + Vector3.new(0, 2.8, 0)
	root.CFrame = CFrame.lookAt(at, at + look)
	model.Parent = base
	shown[base] = shown[base] or {}
	shown[base][slot] = model
	if label then
		local gui = Instance.new("BillboardGui")
		gui.Name = "Label"
		gui.Size = UDim2.fromOffset(160, 40)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
		gui.MaxDistance = 120
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0.3
		text.Text = label
		text.Parent = gui
		gui.Parent = root
	end
	return model
end

function Bases.showMonster(player: Player, slot: number, monsterId: string, label: string)
	local model = place(player, slot, MonsterModels.build(monsterId, 0.9), label)
	if model then
		local root = model.PrimaryPart :: BasePart
		TweenService:Create(
			root,
			TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CFrame = root.CFrame + Vector3.new(0, 0.6, 0) }
		):Play()
	end
end

function Bases.showEgg(player: Player, slot: number, eggId: string, label: string)
	local model = place(player, slot, MonsterModels.buildEgg(eggId, 0.9), label)
	if model then
		local root = model.PrimaryPart :: BasePart
		TweenService:Create(
			root,
			TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CFrame = root.CFrame * CFrame.Angles(0, 0, math.rad(10)) }
		):Play()
	end
end

function Bases.setSlotLabel(player: Player, slot: number, text: string)
	local base = byPlayer[player]
	local model = base and shown[base] and shown[base][slot]
	local label = model and model.PrimaryPart and model.PrimaryPart:FindFirstChild("Label")
	local textLabel = label and label:FindFirstChild("Text")
	if textLabel and textLabel:IsA("TextLabel") then
		textLabel.Text = text
	end
end

function Bases.clearSlot(player: Player, slot: number)
	local base = byPlayer[player]
	local model = base and shown[base] and shown[base][slot]
	if base and model then
		model:Destroy()
		shown[base][slot] = nil
	end
end

return Bases
