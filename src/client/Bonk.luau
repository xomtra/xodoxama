--!strict
-- Client side of Hromotluk's club (server/Services/Smashing.luau). Everyone near the spot hears a
-- deep hollow boom, like whacking an empty barrel (MD 2026-12-19: "at to duni jako kdyz se mladi do
-- prazdneho barelu"), sees a ring of dust and feels the ground shake. A bonked player also sees a big
-- "BONK!" pop up. Cartoon only, nothing is lost.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bonk = {}

local DUST = Color3.fromRGB(150, 120, 90)
local DUST_DARK = Color3.fromRGB(100, 78, 56)
local SHAKE_DISTANCE = 60 -- studs; farther away the ground does not shake

-- A short, heavy impact played lower and with a long metallic echo and reverb, so it booms and rings
-- like a big empty barrel.
local function boom(holder: BasePart, soundId: string)
	if soundId == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = 1.6
	s.PlaybackSpeed = 0.55 -- deeper
	s.RollOffMinDistance = 15
	s.RollOffMaxDistance = 160
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = 8 -- more boom
	eq.MidGain = 2
	eq.HighGain = -6
	eq.Priority = 3
	eq.Parent = s
	local echo = Instance.new("EchoSoundEffect")
	echo.Delay = 0.09 -- tight repeats ring like the inside of a drum
	echo.Feedback = 0.55
	echo.DryLevel = 0
	echo.WetLevel = -4
	echo.Priority = 2
	echo.Parent = s
	local reverb = Instance.new("ReverbSoundEffect")
	reverb.DecayTime = 1.8
	reverb.Density = 0.6
	reverb.Diffusion = 0.4
	reverb.DryLevel = 0
	reverb.WetLevel = -2
	reverb.Priority = 1
	reverb.Parent = s
	s.Parent = holder
	s:Play()
end

local function dust(at: Vector3, radius: number, soundId: string)
	local holder = Instance.new("Part")
	holder.Name = "BonkDust"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = CFrame.new(at + Vector3.new(0, 0.5, 0))
	holder.Parent = Workspace
	local p = Instance.new("ParticleEmitter")
	p.Color = ColorSequence.new(DUST, DUST_DARK)
	p.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 3),
	})
	p.Transparency = NumberSequence.new(0.2, 1)
	p.Lifetime = NumberRange.new(0.6, 1.1)
	p.Speed = NumberRange.new(radius * 2, radius * 3.5)
	p.SpreadAngle = Vector2.new(80, 10)
	p.EmissionDirection = Enum.NormalId.Top
	p.Drag = 4
	p.Acceleration = Vector3.new(0, 4, 0)
	p.Enabled = false
	p.Parent = holder
	p:Emit(40)
	-- A flat shockwave ring that spreads over the ground.
	local ring = Instance.new("Part")
	ring.Name = "BonkRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 1, 1)
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = DUST
	ring.Transparency = 0.3
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, radius * 4, radius * 4),
		Transparency = 1,
	}):Play()
	boom(holder, soundId)
	Debris:AddItem(holder, 6)
	Debris:AddItem(ring, 0.6)
end

-- Wobble the camera for a moment, stronger the closer you are.
local function shake(strength: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local h = humanoid :: Humanoid
	local started = os.clock()
	local duration = 0.45
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t >= duration or not h.Parent then
			connection:Disconnect()
			h.CameraOffset = Vector3.zero
			return
		end
		local k = strength * (1 - t / duration)
		h.CameraOffset = Vector3.new(math.sin(t * 70) * k, math.sin(t * 53 + 1) * k, 0)
	end)
end

local function bonkText(word: string)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Bonk"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.3)
	label.Size = UDim2.fromScale(0, 0)
	label.BackgroundTransparency = 1
	label.Text = word
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 220, 70)
	label.TextStrokeColor3 = Color3.fromRGB(90, 50, 20)
	label.TextStrokeTransparency = 0
	label.Rotation = -8
	label.Parent = gui
	gui.Parent = playerGui
	TweenService:Create(label, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
		Size = UDim2.fromScale(0.5, 0.18),
	}):Play()
	task.delay(1.2, function()
		TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
	end)
	Debris:AddItem(gui, 2)
end

-- word: what the hit player sees pop up ("BONK!" for Hromotluk's club, "PLACK!" for the dog's stomp).
local function onBonk(at: Vector3, radius: number, bonked: { Player }, soundId: string, word: string?)
	if typeof(at) ~= "Vector3" or typeof(radius) ~= "number" or typeof(bonked) ~= "table" then
		return
	end
	dust(at, radius, if typeof(soundId) == "string" then soundId else "")
	local me = table.find(bonked, Players.LocalPlayer) ~= nil
	if me then
		bonkText(if typeof(word) == "string" and #word > 0 and #word <= 12 then word else "BONK!")
		shake(0.6)
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local d = (root.Position - at).Magnitude
		if d < SHAKE_DISTANCE then
			shake(0.4 * (1 - d / SHAKE_DISTANCE))
		end
	end
end

function Bonk.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local bonk = remotes:WaitForChild("Bonk") :: RemoteEvent
	bonk.OnClientEvent:Connect(onBonk)
end

return Bonk
