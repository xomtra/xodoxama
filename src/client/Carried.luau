--!strict
-- Client side of the flying carriers (server/Services/Flyers.luau, Config/Creatures `carrier`).
-- When a flyer grabs this player, their character hangs under its claws until the server says it
-- set them down; each player's client owns their character, so the carrying happens here.
-- Also plays the flyer's grunt now and then and when it grabs someone, if it has a sound.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)

local Carried = {}

local HOLD_BELOW_CLAWS = 3 -- same as server/Services/Flyers.luau
local GRUNT_GAP_MIN, GRUNT_GAP_MAX = 6, 14 -- seconds between grunts
local CARRY_GAP_MIN, CARRY_GAP_MAX = 1.2, 2.5 -- grunts more while carrying someone

local function carrierOf(model: Instance): CreatureConfig.Carrier?
	local id = model:GetAttribute("Creature")
	for _, c in CreatureConfig do
		if c.id == id then
			return c.carrier
		end
	end
	return nil
end

local grunts: { [Model]: Sound } = {}
local carrying: { [Model]: boolean } = {}

local function addGrunt(model: Model)
	local carrier = carrierOf(model)
	local sound = carrier and carrier.gruntSound
	local root = model:WaitForChild("Root", 10)
	if not sound or not root then
		return
	end
	local grunt = Instance.new("Sound")
	grunt.Name = "Grunt"
	grunt.SoundId = sound
	grunt.Volume = 0.8
	grunt.RollOffMaxDistance = 120
	grunt.Parent = root
	grunts[model] = grunt
	local rng = Random.new()
	task.spawn(function()
		while model.Parent do
			if carrying[model] then
				task.wait(rng:NextNumber(CARRY_GAP_MIN, CARRY_GAP_MAX))
			else
				task.wait(rng:NextNumber(GRUNT_GAP_MIN, GRUNT_GAP_MAX))
			end
			grunt.PlaybackSpeed = rng:NextNumber(0.85, 1.1)
			grunt:Play()
		end
		grunts[model] = nil
	end)
end

local holding: RBXScriptConnection? = nil

local function letGo()
	if holding then
		holding:Disconnect()
		holding = nil
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
end

local function onCarry(model: Model, victim: Player, hold: boolean)
	if typeof(model) ~= "Instance" then
		return
	end
	carrying[model] = if hold then true else nil
	local grunt = grunts[model]
	if hold and grunt then
		grunt.PlaybackSpeed = 0.8
		grunt:Play()
	end
	if victim ~= Players.LocalPlayer then
		return
	end
	letGo()
	local carrier = carrierOf(model)
	local creatureRoot = model:FindFirstChild("Root")
	local character = victim.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not hold or not carrier or not creatureRoot or not creatureRoot:IsA("BasePart") then
		return
	end
	if not root or not root:IsA("BasePart") then
		return
	end
	root.Anchored = true
	holding = RunService.RenderStepped:Connect(function()
		if not creatureRoot.Parent or not root.Parent then
			letGo()
			return
		end
		-- Hang upright under the claws, facing where the flyer flies. Follow the smoothed body this
		-- client draws (client/Creatures.luau), not the jumpier server root.
		local localLook = model:FindFirstChild("LocalLook")
		local body = localLook and localLook:FindFirstChild("Body")
		local frame = if body and body:IsA("BasePart") then body.CFrame else creatureRoot.CFrame
		local claws = frame * carrier.clawOffset
		local look = frame.LookVector * Vector3.new(1, 0, 1)
		local at = claws - Vector3.new(0, HOLD_BELOW_CLAWS, 0)
		root.CFrame = if look.Magnitude > 0.01 then CFrame.lookAt(at, at + look) else CFrame.new(at)
	end)
end

function Carried.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local carry = remotes:WaitForChild("Carry") :: RemoteEvent
	carry.OnClientEvent:Connect(onCarry)
	Players.LocalPlayer.CharacterRemoving:Connect(letGo)
	local folder = Workspace:WaitForChild("Creatures")
	local function added(child: Instance)
		if child:IsA("Model") and carrierOf(child) then
			task.spawn(addGrunt, child)
		end
	end
	for _, child in folder:GetChildren() do
		added(child)
	end
	folder.ChildAdded:Connect(added)
end

return Carried
