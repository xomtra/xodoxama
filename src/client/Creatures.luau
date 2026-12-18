--!strict
-- Client side of the roaming creatures: builds each creature's smooth mesh locally from the
-- generated data (Shared.Visuals.Creatures) with an EditableMesh and keeps it glued to the
-- server-moved invisible root. Meshes made at runtime don't replicate, so every client builds its own.
-- Needs "Allow Mesh / Image APIs" on in Game Settings > Security; without it (or on a device
-- out of mesh memory) a simple dark blob with the glowing parts is shown instead.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local MeshTypes = require(Shared.Visuals.Creatures.MeshTypes)
local Meshes = require(Shared.Visuals.Creatures.Meshes)

local Creatures = {}

local function numbers(text: string): { number }
	local out = {}
	for token in string.gmatch(text, "%S+") do
		table.insert(out, tonumber(token) :: number)
	end
	return out
end

local function buildMesh(data: MeshTypes.MeshData): MeshPart?
	-- Throws (not just returns nil) when "Allow Mesh / Image APIs" is off, so guard it too.
	local created, editable = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not created or not editable then
		warn("Creature mesh unavailable (is Allow Mesh / Image APIs on?), showing a simple shape:", editable)
		return nil
	end
	local ok, result = pcall(function(): MeshPart
		local v = numbers(data.verts)
		local colorIndex = numbers(data.colors)
		local t = numbers(data.tris)
		local ids: { number } = {}
		for i = 1, #v, 3 do
			table.insert(ids, editable:AddVertex(Vector3.new(v[i], v[i + 1], v[i + 2]) / 100))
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
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(editable))
		part.Size = data.size
		return part
	end)
	if not ok then
		warn("Creature mesh failed, showing a simple shape instead:", result)
		editable:Destroy()
		return nil
	end
	return result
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
	local body: BasePart = buildMesh(data) or blob(data)
	body.Name = "Body"
	body.Color = if body:IsA("MeshPart") then Color3.new(1, 1, 1) else body.Color
	body.Material = Enum.Material.SmoothPlastic
	settle(body)
	local parts: { { part: BasePart, offset: CFrame } } = { { part = body, offset = CFrame.identity } }
	for _, glow in data.glows do
		local g = glowPart(glow)
		settle(g)
		g.CastShadow = false
		table.insert(parts, { part = g, offset = CFrame.new(glow.offset) })
		local light = Instance.new("PointLight")
		light.Color = glow.color
		light.Range = 6
		light.Brightness = 0.6
		light.Parent = g
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalLook"
	for _, p in parts do
		p.part.Parent = folder
	end
	folder.Parent = model

	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		if not root.Parent or not folder.Parent then
			if connection then
				connection:Disconnect()
			end
			folder:Destroy()
			return
		end
		local cf = root.CFrame
		for _, p in parts do
			p.part.CFrame = cf * p.offset
		end
	end)
end

local function safeAttach(model: Model)
	local ok, err = pcall(attach, model)
	if not ok then
		warn("Creature", model.Name, "could not be shown:", err)
	end
end

function Creatures.start()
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
