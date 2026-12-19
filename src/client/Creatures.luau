--!strict
-- Client side of the roaming creatures: builds each creature's smooth mesh locally from the
-- generated data (Shared.Visuals.Creatures) with an EditableMesh and keeps it glued to the
-- server-moved invisible root. Meshes made at runtime don't replicate, so every client builds its own.
-- Arms and legs swing as the creature walks (client/CreatureRig.luau).
-- Needs "Allow Mesh / Image APIs" on in Game Settings > Security; without it (or on a device
-- out of mesh memory) a simple dark blob with the glowing parts is shown instead.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local CreatureRig = require(script.Parent.CreatureRig)
local CatBall = require(script.Parent.CatBall)
local Gait = require(Shared.Logic.Gait)
local Roll = require(Shared.Logic.Roll)
local MeshTypes = require(Shared.Visuals.Creatures.MeshTypes)
local Meshes = require(Shared.Visuals.Creatures.Meshes)

local Version = require(Shared.Version)

local Creatures = {}

-- Small status line at the bottom of the screen: build number and how each creature was built.
-- A prototype aid for finding why creatures show up as blobs in the published game.
local status: { [string]: string } = {}
local statusLabel: TextLabel? = nil

local function showStatus()
	local parts = { `build {Version.BUILD}` }
	for _, c in CreatureConfig do
		local s = status[c.id]
		if s then
			table.insert(parts, `{c.name}: {s}`)
		end
	end
	if statusLabel then
		statusLabel.Text = table.concat(parts, " · ")
	end
end

local function makeStatusLabel()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CreatureStatus"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -4)
	label.Size = UDim2.fromOffset(600, 36)
	label.BackgroundTransparency = 0.4
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.TextColor3 = Color3.fromRGB(255, 120, 120)
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	statusLabel = label
	showStatus()
end

-- Toilet flush by Pro Sound Effects, licensed for use on Roblox (Creator Store asset 9126104501).
local FLUSH_SOUND = "rbxassetid://9126104501"
local MOUTH_OPEN_SECONDS = 2
local FOLLOW_RATE = 10 -- how fast a creature's look catches up with its server position (1/s)
local SNAP_DISTANCE = 30 -- studs: farther than this, jump there at once

type Mouth = { part: BasePart, eater: CreatureConfig.Eater, flush: Sound }
local mouths: { [Model]: Mouth } = {}

local function numbers(text: string): { number }
	local out = {}
	for token in string.gmatch(text, "%S+") do
		table.insert(out, tonumber(token) :: number)
	end
	return out
end

-- Why the last mesh fell back to a blob; shown under the blob while we test (prototype only).
local lastFailure = ""

local function buildMesh(data: MeshTypes.MeshData, gait: string?): (MeshPart?, CreatureRig.Rig?)
	-- Throws (not just returns nil) when "Allow Mesh / Image APIs" is off, so guard it too.
	local created, editable = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not created or not editable then
		lastFailure = if created then "no mesh memory left" else tostring(editable)
		warn("Creature mesh unavailable, showing a simple shape:", lastFailure)
		return nil, nil
	end
	local rig: CreatureRig.Rig? = nil
	local ok, result = pcall(function(): MeshPart
		local v = numbers(data.verts)
		local colorIndex = numbers(data.colors)
		local t = numbers(data.tris)
		local ids: { number } = {}
		local base: { Vector3 } = {}
		for i = 1, #v, 3 do
			local p = Vector3.new(v[i], v[i + 1], v[i + 2]) / 100
			table.insert(ids, editable:AddVertex(p))
			table.insert(base, p)
		end
		local colorIds: { [number]: number } = {}
		for i, color in data.palette do
			colorIds[i - 1] = editable:AddColor(color, 1)
		end
		for i = 1, #t, 3 do
			local a, b, c = t[i] + 1, t[i + 1] + 1, t[i + 2] + 1
			-- A degenerate triangle left over from decimation must not cost the whole body.
			pcall(function()
				local face = editable:AddTriangle(ids[a], ids[b], ids[c])
				editable:SetFaceColors(face, {
					colorIds[colorIndex[a]],
					colorIds[colorIndex[b]],
					colorIds[colorIndex[c]],
				})
			end)
		end
		local prepared = CreatureRig.prepare(data, editable, ids, base)
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(editable))
		part.Size = data.size
		rig = CreatureRig.attach(prepared, part, gait)
		return part
	end)
	if not ok then
		lastFailure = tostring(result)
		warn("Creature mesh failed, showing a simple shape instead:", lastFailure)
		editable:Destroy()
		return nil, nil
	end
	return result, rig
end

local function blob(data: MeshTypes.MeshData): BasePart
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Block
	part.Size = data.size * Vector3.new(0.7, 1, 0.7)
	part.Color = data.palette[1] or Color3.fromRGB(30, 30, 30)
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Sphere
	shape.Parent = part
	return part
end

local function glowPart(glow: MeshTypes.Glow): Part
	local part = Instance.new("Part")
	part.Size = glow.size
	part.Color = glow.color
	part.Material = Enum.Material.Neon
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Sphere
	shape.Parent = part
	return part
end

local function settle(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = true
end

local function attach(model: Model)
	local id = model:GetAttribute("Creature")
	local creature = nil
	for _, c in CreatureConfig do
		if c.id == id then
			creature = c
		end
	end
	local root = model:WaitForChild("Root", 10)
	if not creature or not root or not root:IsA("BasePart") then
		return
	end
	local data = Meshes[creature.mesh]
	if not data then
		return
	end
	local walkSpeed = creature.walkSpeed
	status[creature.id] = "building"
	showStatus()
	local mesh, rig = buildMesh(data, creature.gait)
	local body: BasePart = mesh or blob(data)
	status[creature.id] = if mesh then `ok, limbs: {if rig then rig.mode else "still"}` else lastFailure
	showStatus()
	if not mesh then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(360, 60)
		-- Above the blob and on top: inside the blob the text was hidden.
		gui.StudsOffsetWorldSpace = Vector3.new(0, data.size.Y / 2 + 3, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 200
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 90, 90)
		text.Text = "Creature: " .. string.sub(lastFailure, 1, 120)
		text.Parent = gui
		gui.Parent = body
	end
	body.Name = "Body"
	body.Color = if body:IsA("MeshPart") then Color3.new(1, 1, 1) else body.Color
	body.Material = Enum.Material.SmoothPlastic
	settle(body)
	-- bone: 1-based index into data.bones whose pose the part follows (nil = the whole body).
	local parts: { { part: BasePart, offset: CFrame, bone: number? } } =
		{ { part = body, offset = CFrame.identity } }
	for _, glow in data.glows do
		local g = glowPart(glow)
		settle(g)
		g.CastShadow = false
		table.insert(parts, { part = g, offset = CFrame.new(glow.offset), bone = (glow.bone or 0) + 1 })
		local light = Instance.new("PointLight")
		light.Color = glow.color
		light.Range = 6
		light.Brightness = 0.6
		light.Parent = g
	end
	local eater = creature.eater
	if eater then
		local mouth = Instance.new("Part")
		mouth.Name = "Mouth"
		mouth.Size = eater.mouthClosed
		mouth.Color = Color3.new(0, 0, 0)
		mouth.Material = Enum.Material.SmoothPlastic
		local shape = Instance.new("SpecialMesh")
		shape.MeshType = Enum.MeshType.Sphere
		shape.Parent = mouth
		settle(mouth)
		mouth.CastShadow = false
		table.insert(parts, { part = mouth, offset = CFrame.new(eater.mouthOffset) })
		local flush = Instance.new("Sound")
		flush.SoundId = FLUSH_SOUND
		flush.Volume = 1
		flush.RollOffMaxDistance = 90
		flush.Parent = mouth
		mouths[model] = { part = mouth, eater = eater, flush = flush }
	end
	-- The dog's tongue: sticks out of the mouth, pants and goes back in (Gait.tongue).
	local tongue = creature.tongue
	local tonguePart: BasePart? = nil
	local tongueShift = math.random() * Gait.TONGUE_CYCLE
	if tongue then
		local t = Instance.new("Part")
		t.Name = "Tongue"
		t.Size = Vector3.new(tongue.width, 0.15, 0.1)
		t.Color = tongue.color
		t.Material = Enum.Material.SmoothPlastic
		t.Transparency = 1
		local shape = Instance.new("SpecialMesh")
		shape.MeshType = Enum.MeshType.Sphere
		shape.Parent = t
		settle(t)
		t.CastShadow = false
		tonguePart = t
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalLook"
	if tonguePart then
		tonguePart.Parent = folder
	end
	for _, p in parts do
		p.part.Parent = folder
	end
	folder.Parent = model
	-- The cat puffs up into a giant ball (client/CatBall.luau): first she swells, then the ball
	-- covers her and she is hidden until it shrinks back.
	local ball = if creature.roller then CatBall.new(folder, creature.roller) else nil
	local swell = -1
	local lastPosition = root.Position
	-- The server moves the root in network steps (about 20 a second, never in between), so following it
	-- directly made a fast flyer judder ("pořád se to za letu klepe", MD 2026-12-19). The look eases
	-- toward the root instead and only jumps when the root teleports.
	local shown = root.CFrame
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function(dt: number)
		if not root.Parent or not folder.Parent then
			if connection then
				connection:Disconnect()
			end
			folder:Destroy()
			mouths[model] = nil
			return
		end
		local target = root.CFrame
		if (target.Position - shown.Position).Magnitude > SNAP_DISTANCE then
			shown = target
		else
			shown = shown:Lerp(target, 1 - math.exp(-dt * FOLLOW_RATE))
		end
		local cf = shown
		local poses: { CFrame } = {}
		if rig then
			local flat = (cf.Position - lastPosition) * Vector3.new(1, 0, 1)
			local camera = Workspace.CurrentCamera
			local away = if camera then (camera.CFrame.Position - cf.Position).Magnitude else 0
			rig.step(dt, flat.Magnitude, walkSpeed, away)
			poses = rig.poses
		end
		lastPosition = cf.Position
		local grow = if ball then ball.step(root, cf.Position.Y - data.size.Y / 2) else 0
		local hidden = if grow >= Roll.HIDE_CAT then 1 else 0
		if mesh then
			-- Swells up round and fat before the ball covers her.
			local k = if hidden == 1 then 0 else math.clamp(grow / Roll.HIDE_CAT, 0, 1)
			if k ~= swell then
				swell = k
				mesh.Size = data.size * Vector3.new(1 + 1.4 * k, 1 + 0.1 * k, 1 + 1.4 * k)
			end
		end
		for _, p in parts do
			local pose = if p.bone then poses[p.bone] else nil
			p.part.CFrame = if pose then cf * pose * p.offset else cf * p.offset
			p.part.LocalTransparencyModifier = hidden
		end
		if tonguePart then
			tonguePart.LocalTransparencyModifier = hidden
		end
		if tongue and tonguePart then
			local out = Gait.tongue(os.clock(), tongueShift)
			local length = tongue.length * out
			tonguePart.Transparency = if out < 0.05 then 1 else 0
			tonguePart.Size = Vector3.new(tongue.width, 0.15, math.max(length, 0.1))
			-- From the mouth, pointing forward and down; half the length out so it grows from the root.
			tonguePart.CFrame = cf
				* (poses[1] or CFrame.identity)
				* CFrame.new(tongue.offset)
				* CFrame.Angles(-tongue.droop, 0, 0)
				* CFrame.new(0, 0, -length / 2)
		end
	end)
	-- The dog barks and the cat meows now and then (Config/Creatures `voice`).
	local voice = creature.voice
	if voice and voice.sound then
		local call = Instance.new("Sound")
		call.Name = "Voice"
		call.SoundId = voice.sound
		call.Volume = voice.volume
		call.RollOffMinDistance = 10
		call.RollOffMaxDistance = 100
		call.Parent = body
		task.spawn(function()
			local rng = Random.new()
			while folder.Parent do
				task.wait(rng:NextNumber(voice.gapMin, voice.gapMax))
				if folder.Parent then
					call.PlaybackSpeed = rng:NextNumber(0.9, 1.1)
					call:Play()
				end
			end
		end)
	end
end

local function safeAttach(model: Model)
	local ok, err = pcall(attach, model)
	if not ok then
		warn("Creature", model.Name, "could not be shown:", err)
		status[model.Name] = "error " .. tostring(err)
		showStatus()
	end
end

-- Mouth opens wide, the toilet flushes, the mouth closes again. The eaten player gets a short
-- shrink-into-the-mouth effect on their own screen; the server then sends them home.
local function onGulp(model: Model, victim: Player)
	local mouth = typeof(model) == "Instance" and mouths[model]
	if not mouth then
		return
	end
	local open = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(mouth.part, open, { Size = mouth.eater.mouthOpen }):Play()
	if victim == Players.LocalPlayer then
		-- The eaten player is sent home a second later, far from Hejkal, where his positional
		-- flush can't be heard any more. They hear the whole flush in their ears instead.
		SoundService:PlayLocalSound(mouth.flush)
	else
		mouth.flush.TimePosition = 0
		mouth.flush:Play() -- the whole flush plays (MD wants it to finish, not cut halfway)
	end
	task.delay(MOUTH_OPEN_SECONDS, function()
		TweenService:Create(mouth.part, TweenInfo.new(0.4), { Size = mouth.eater.mouthClosed }):Play()
	end)
	if victim == Players.LocalPlayer then
		local character = victim.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			-- Get sucked toward the mouth; the server's teleport home ends it.
			root.Anchored = true
			local into = CFrame.new(mouth.part.Position) * root.CFrame.Rotation
			TweenService:Create(root, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = into,
			}):Play()
			task.delay(0.85, function()
				root.Anchored = false
			end)
		end
	end
end

function Creatures.start()
	makeStatusLabel()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local gulp = remotes:WaitForChild("Gulp") :: RemoteEvent
	gulp.OnClientEvent:Connect(onGulp)
	local folder = Workspace:WaitForChild("Creatures")
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			task.spawn(safeAttach, child)
		end
	end
	folder.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			task.spawn(safeAttach, child)
		end
	end)
end

return Creatures
