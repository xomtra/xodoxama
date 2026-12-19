--!strict
-- Client side of Stínožrout's spit (server/Services/Spitting.luau). Everyone near the landing sees a
-- burst of goo; a player who got splashed also sees green blobs splat over their screen and slowly
-- drip away. Cartoon only, nothing is lost.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Splat = {}

local GOO = Color3.fromRGB(120, 220, 60)
local GOO_DARK = Color3.fromRGB(70, 160, 30)
local SCREEN_SECONDS = 2.8

local rng = Random.new()

local function burst(at: Vector3, radius: number, soundId: string)
	local holder = Instance.new("Part")
	holder.Name = "SplatBurst"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
	holder.Parent = Workspace
	local p = Instance.new("ParticleEmitter")
	p.Color = ColorSequence.new(GOO, GOO_DARK)
	p.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	p.Lifetime = NumberRange.new(0.5, 0.9)
	p.Speed = NumberRange.new(radius * 1.5, radius * 3)
	p.SpreadAngle = Vector2.new(70, 70)
	p.EmissionDirection = Enum.NormalId.Top
	p.Acceleration = Vector3.new(0, -60, 0)
	p.Enabled = false
	p.Parent = holder
	p:Emit(45)
	if soundId ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = 1
		s.RollOffMaxDistance = 90
		s.Parent = holder
		s:Play()
	end
	Debris:AddItem(holder, 3)
end

-- Green blobs over the screen that pop in, then slide down and fade.
local function gooOnScreen()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Goo"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = playerGui
	for i = 1, 9 do
		local size = rng:NextNumber(0.16, 0.34)
		local blob = Instance.new("Frame")
		blob.AnchorPoint = Vector2.new(0.5, 0.5)
		blob.Position = UDim2.fromScale(rng:NextNumber(0.1, 0.9), rng:NextNumber(0.1, 0.75))
		blob.Size = UDim2.fromScale(0, 0)
		blob.BackgroundColor3 = if i % 3 == 0 then GOO_DARK else GOO
		blob.BackgroundTransparency = 0.15
		blob.BorderSizePixel = 0
		blob.Rotation = rng:NextNumber(0, 360)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = blob
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = rng:NextNumber(0.8, 1.3)
		aspect.Parent = blob
		blob.Parent = gui
		local delay = rng:NextNumber(0, 0.12)
		task.delay(delay, function()
			TweenService:Create(blob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {
				Size = UDim2.fromScale(size, size),
			}):Play()
			local drip = TweenInfo.new(SCREEN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(blob, drip, {
				Position = blob.Position + UDim2.fromScale(0, rng:NextNumber(0.15, 0.35)),
				BackgroundTransparency = 1,
			}):Play()
		end)
	end
	Debris:AddItem(gui, SCREEN_SECONDS + 0.5)
end

local function onSplat(at: Vector3, radius: number, slimed: { Player }, soundId: string)
	if typeof(at) ~= "Vector3" or typeof(radius) ~= "number" or typeof(slimed) ~= "table" then
		return
	end
	burst(at, radius, if typeof(soundId) == "string" then soundId else "")
	if table.find(slimed, Players.LocalPlayer) then
		gooOnScreen()
	end
end

function Splat.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local splat = remotes:WaitForChild("Splat") :: RemoteEvent
	splat.OnClientEvent:Connect(onSplat)
end

return Splat
