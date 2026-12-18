--!strict
-- Builds the prototype map from plain Parts when the place does not have one yet, so the game is
-- playable straight from `rojo serve` into an empty Baseplate place. A map built in Studio later
-- (saved as .rbxm, see docs/art.md) wins: anything already present in Workspace is left alone.
--
-- Workspace.Bases: Models "Base1".."BaseN" with "Anchor", "Slot1".."Slot8" and a "Sign" part.
-- Workspace.Arena: Models "Pit1".."PitN" with "PadA", "PadB", "ViewA", "ViewB" and props tagged
-- "Breakable" (decoration that falls apart during a fight and is restored afterwards).
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local World = {}

type Props = { [string]: any }

local function part(parent: Instance, props: Props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

-- A vertical disc: Roblox cylinders run along X, so rotate them to stand upright.
local function disc(
	parent: Instance,
	name: string,
	position: Vector3,
	diameter: number,
	height: number,
	color: Color3
)
	return part(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
	})
end

function World.label(adornee: BasePart, text: string, offsetY: number, size: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromScale(size * 2, size * 0.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 250
	gui.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = adornee
	return label
end

local function buildGround()
	if Workspace:FindFirstChild("Baseplate") or Workspace:FindFirstChild("Ground") then
		return
	end
	part(Workspace, {
		Name = "Ground",
		Size = Vector3.new(512, 4, 512),
		CFrame = CFrame.new(0, -2, 0),
		Color = Color3.fromRGB(110, 170, 85),
		Material = Enum.Material.Grass,
	})
end

local BASE_COLORS = {
	Color3.fromRGB(230, 120, 110),
	Color3.fromRGB(120, 170, 235),
	Color3.fromRGB(240, 200, 90),
	Color3.fromRGB(160, 120, 220),
	Color3.fromRGB(110, 200, 160),
	Color3.fromRGB(240, 150, 200),
}

local function buildBases(count: number, slots: number)
	local folder = Instance.new("Folder")
	folder.Name = "Bases"
	for i = 1, count do
		local angle = (i - 0.5) / count * math.pi * 2
		local center = Vector3.new(math.cos(angle) * 120, 0, math.sin(angle) * 120)
		-- Front (-Z of the frame) faces the arena in the middle.
		local frame = CFrame.lookAt(center, Vector3.zero)
		local model = Instance.new("Model")
		model.Name = `Base{i}`
		local color = BASE_COLORS[(i - 1) % #BASE_COLORS + 1]
		local anchor = part(model, {
			Name = "Anchor",
			Size = Vector3.new(40, 1, 30),
			CFrame = frame * CFrame.new(0, 0.5, 0),
			Color = color,
			Material = Enum.Material.WoodPlanks,
		})
		model.PrimaryPart = anchor
		for s = 1, slots do
			local row = if s <= slots / 2 then 0 else 1
			local col = (s - 1) % (slots / 2)
			local offset = CFrame.new((col - (slots / 4 - 0.5)) * 9, 1.25, row * 9 - 2)
			local pos = (frame * offset).Position
			disc(model, `Slot{s}`, pos, 7, 0.5, Color3.fromRGB(245, 240, 225))
		end
		local sign = part(model, {
			Name = "Sign",
			Size = Vector3.new(14, 4, 1),
			CFrame = frame * CFrame.new(0, 6, 13),
			Color = Color3.fromRGB(90, 60, 40),
			Material = Enum.Material.Wood,
		})
		World.label(sign, "Volná základna", 4, 10)
		part(model, {
			Name = "Spawn",
			Size = Vector3.new(6, 1, 6),
			CFrame = frame * CFrame.new(0, 0.6, -11),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		})
		model.Parent = folder
	end
	folder.Parent = Workspace
end

local PROP_COLORS = {
	Color3.fromRGB(200, 170, 120),
	Color3.fromRGB(170, 140, 100),
	Color3.fromRGB(150, 150, 160),
}

local function buildPit(parent: Instance, name: string, center: Vector3, title: string)
	local model = Instance.new("Model")
	model.Name = name
	local floor = disc(model, "Floor", center + Vector3.new(0, 0.5, 0), 56, 1, Color3.fromRGB(215, 190, 140))
	floor.Material = Enum.Material.Sand
	model.PrimaryPart = floor
	disc(model, "Ring", center + Vector3.new(0, 0.55, 0), 30, 1, Color3.fromRGB(190, 160, 110)).Material =
		Enum.Material.Sand
	part(model, {
		Name = "PadA",
		Size = Vector3.new(6, 0.4, 6),
		CFrame = CFrame.new(center + Vector3.new(-9, 1.2, 0)),
		Color = Color3.fromRGB(90, 150, 240),
		Material = Enum.Material.Neon,
		Transparency = 0.4,
	})
	part(model, {
		Name = "PadB",
		Size = Vector3.new(6, 0.4, 6),
		CFrame = CFrame.new(center + Vector3.new(9, 1.2, 0)),
		Color = Color3.fromRGB(240, 100, 90),
		Material = Enum.Material.Neon,
		Transparency = 0.4,
	})
	for _, stand in { { "ViewA", -24 }, { "ViewB", 24 } } :: { { any } } do
		local x: number = stand[2]
		part(model, {
			Name = stand[1],
			Size = Vector3.new(8, 3, 8),
			CFrame = CFrame.new(center + Vector3.new(x, 1.5, -18)),
			Color = Color3.fromRGB(120, 100, 80),
			Material = Enum.Material.Wood,
		})
	end
	-- Breakable props: little towers of crates around the ring. Decoration only (never affect results).
	local count = 12
	for i = 1, count do
		local angle = i / count * math.pi * 2
		local base = center + Vector3.new(math.cos(angle) * 24, 1, math.sin(angle) * 24)
		for level = 0, 2 do
			local crate = part(model, {
				Name = "Crate",
				Size = Vector3.new(3, 3, 3),
				CFrame = CFrame.new(base + Vector3.new(0, 1.5 + level * 3, 0)) * CFrame.Angles(0, angle, 0),
				Color = PROP_COLORS[(i + level) % #PROP_COLORS + 1],
				Material = Enum.Material.Wood,
			})
			CollectionService:AddTag(crate, "Breakable")
		end
	end
	local sign = part(model, {
		Name = "Sign",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(center + Vector3.new(0, 14, 0)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	World.label(sign, title, 0, 12).Name = "Text"
	model.Parent = parent
end

local function buildArena()
	local folder = Instance.new("Folder")
	folder.Name = "Arena"
	buildPit(folder, "Pit1", Vector3.new(-34, 0, 0), "Aréna 1")
	buildPit(folder, "Pit2", Vector3.new(34, 0, 0), "Aréna 2")
	folder.Parent = Workspace
end

function World.ensure(baseCount: number, slotsPerBase: number)
	buildGround()
	if not Workspace:FindFirstChild("Bases") then
		buildBases(baseCount, slotsPerBase)
	end
	if not Workspace:FindFirstChild("Arena") then
		buildArena()
	end
end

return World
