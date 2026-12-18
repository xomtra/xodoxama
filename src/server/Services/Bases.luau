--!strict
-- Assigns each player one base (plot) from Workspace.Bases. A base is a Model with an "Anchor"
-- part and "Slot1".."SlotN" parts, built in Studio and stored in git as .rbxm (see docs/art.md).
local Workspace = game:GetService("Workspace")

local Bases = {}

local owners: { [Model]: Player } = {}
local byPlayer: { [Player]: Model } = {}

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

return Bases
