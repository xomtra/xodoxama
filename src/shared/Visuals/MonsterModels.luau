--!strict
-- Monster and egg looks built from primitive parts (no uploaded assets, nothing to moderate).
-- Cartoon style for a Moderate (9+) game: round shapes, big eyes, no blood. Placeholder until the
-- low-poly models from Blender exist (docs/art.md); the builder interface stays the same.
--
-- Every model has an anchored, invisible "Root" part as PrimaryPart. All other parts are unanchored and
-- welded to it, so moving or tweening the Root moves the whole model.

local MonsterModels = {}

type PartSpec = {
	name: string?,
	shape: ("Ball" | "Block" | "Cylinder" | "Wedge")?,
	size: Vector3,
	offset: CFrame, -- relative to the Root, in studs at scale 1
	color: Color3,
	material: Enum.Material?,
	stretch: Vector3?, -- non-uniform ellipsoid via a sphere SpecialMesh
}

local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(25, 25, 30)

local function makeRoot(name: string, scale: number): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(2, 2, 2) * scale
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Anchored = true
	root.Parent = model
	model.PrimaryPart = root
	return model, root
end

local function addPart(model: Model, root: BasePart, spec: PartSpec, scale: number): BasePart
	local part: BasePart
	if spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		-- Stretched parts are blocks: the sphere mesh draws an ellipsoid of the full part size.
		if spec.shape == "Cylinder" then
			p.Shape = Enum.PartType.Cylinder
		elseif spec.shape == "Block" or spec.stretch then
			p.Shape = Enum.PartType.Block
		else
			p.Shape = Enum.PartType.Ball
		end
		part = p
	end
	part.Name = spec.name or "Part"
	part.Size = spec.size * scale
	part.Color = spec.color
	part.Material = spec.material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	local offset = spec.offset
	part.CFrame = root.CFrame * (offset.Rotation + offset.Position * scale)
	if spec.stretch then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = spec.stretch
		mesh.Parent = part
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
	return part
end

-- Two cartoon eyes facing -Z (the model's front, matching CFrame.lookAt).
local function addEyes(
	model: Model,
	root: BasePart,
	scale: number,
	y: number,
	z: number,
	spread: number,
	size: number
)
	for _, side in { -1, 1 } do
		addPart(model, root, {
			name = "Eye",
			size = Vector3.one * size,
			offset = CFrame.new(spread * side, y, z),
			color = WHITE,
		}, scale)
		addPart(model, root, {
			name = "Pupil",
			size = Vector3.one * size * 0.5,
			offset = CFrame.new(spread * side, y, z - size * 0.35),
			color = BLACK,
		}, scale)
	end
end

local builders: { [string]: (Model, BasePart, number) -> () } = {}

-- Pebblo: a round grey rock pup with mossy spots and stubby legs.
builders.pebblo = function(model, root, s)
	local grey = Color3.fromRGB(140, 140, 150)
	addPart(model, root, {
		name = "Body",
		size = Vector3.new(3, 2.6, 3.2),
		offset = CFrame.new(0, 0.3, 0),
		color = grey,
		material = Enum.Material.Slate,
		stretch = Vector3.new(1, 1, 1),
	}, s)
	for _, xz in { { -0.9, -0.9 }, { 0.9, -0.9 }, { -0.9, 0.9 }, { 0.9, 0.9 } } do
		addPart(model, root, {
			name = "Leg",
			shape = "Block",
			size = Vector3.new(0.7, 0.8, 0.7),
			offset = CFrame.new(xz[1], -1.05, xz[2]),
			color = Color3.fromRGB(110, 110, 120),
		}, s)
	end
	for _, xz in { { -0.6, 0.2 }, { 0.5, 0.7 }, { 0.1, -0.3 } } do
		addPart(model, root, {
			name = "Moss",
			size = Vector3.one * 0.7,
			offset = CFrame.new(xz[1], 1.45, xz[2]),
			color = Color3.fromRGB(95, 170, 80),
			material = Enum.Material.Grass,
		}, s)
	end
	addEyes(model, root, s, 0.6, -1.35, 0.6, 0.7)
end

-- Sparkfin: a teal fish-lizard with a yellow electric fin and a long tail.
builders.sparkfin = function(model, root, s)
	local teal = Color3.fromRGB(40, 170, 190)
	addPart(model, root, {
		name = "Body",
		size = Vector3.new(2.4, 2.2, 3.8),
		offset = CFrame.new(0, 0.2, 0),
		color = teal,
		stretch = Vector3.new(1, 1, 1),
	}, s)
	addPart(model, root, {
		name = "Head",
		size = Vector3.new(2, 1.8, 1.8),
		offset = CFrame.new(0, 0.8, -1.8),
		color = teal,
		stretch = Vector3.new(1, 1, 1),
	}, s)
	for i, z in { -0.9, 0.1, 1.1 } do
		addPart(model, root, {
			name = "Fin",
			shape = "Wedge",
			size = Vector3.new(0.25, 1.2 - i * 0.2, 1),
			offset = CFrame.new(0, 1.7 - i * 0.1, z),
			color = Color3.fromRGB(255, 215, 40),
			material = Enum.Material.Neon,
		}, s)
	end
	addPart(model, root, {
		name = "Tail",
		shape = "Wedge",
		size = Vector3.new(0.5, 0.8, 2),
		offset = CFrame.new(0, 0, 2.6) * CFrame.Angles(0, math.pi, 0),
		color = teal,
	}, s)
	for _, x in { -0.7, 0.7 } do
		addPart(model, root, {
			name = "Leg",
			shape = "Block",
			size = Vector3.new(0.5, 0.8, 0.5),
			offset = CFrame.new(x, -0.9, -0.6),
			color = Color3.fromRGB(30, 130, 150),
		}, s)
	end
	addEyes(model, root, s, 1.1, -2.55, 0.5, 0.6)
end

-- Embertail: an orange fire lizard with small horns and a glowing tail flame.
builders.embertail = function(model, root, s)
	local orange = Color3.fromRGB(235, 110, 40)
	addPart(model, root, {
		name = "Body",
		size = Vector3.new(3, 2.8, 4),
		offset = CFrame.new(0, 0.4, 0),
		color = orange,
		stretch = Vector3.new(1, 1, 1),
	}, s)
	addPart(model, root, {
		name = "Belly",
		size = Vector3.new(2.2, 2, 2.6),
		offset = CFrame.new(0, 0.1, -0.5),
		color = Color3.fromRGB(255, 205, 120),
		stretch = Vector3.new(1, 1, 1),
	}, s)
	addPart(model, root, {
		name = "Head",
		size = Vector3.new(2.4, 2.2, 2.2),
		offset = CFrame.new(0, 1.5, -2),
		color = orange,
		stretch = Vector3.new(1, 1, 1),
	}, s)
	for _, x in { -0.6, 0.6 } do
		addPart(model, root, {
			name = "Horn",
			shape = "Wedge",
			size = Vector3.new(0.3, 0.8, 0.5),
			offset = CFrame.new(x, 2.75, -1.8),
			color = Color3.fromRGB(250, 240, 220),
		}, s)
		addPart(model, root, {
			name = "Leg",
			shape = "Block",
			size = Vector3.new(0.8, 1, 0.8),
			offset = CFrame.new(x * 1.5, -1, 0),
			color = Color3.fromRGB(200, 85, 30),
		}, s)
	end
	addPart(model, root, {
		name = "Tail",
		shape = "Block",
		size = Vector3.new(0.7, 0.7, 2.4),
		offset = CFrame.new(0, 0.2, 2.8),
		color = orange,
	}, s)
	local flame = addPart(model, root, {
		name = "Flame",
		size = Vector3.one * 1.1,
		offset = CFrame.new(0, 0.5, 4.1),
		color = Color3.fromRGB(255, 200, 60),
		material = Enum.Material.Neon,
	}, s)
	local fire = Instance.new("Fire")
	fire.Size = 3 * s
	fire.Heat = 4
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 60)
	light.Range = 8 * s
	light.Parent = flame
	addEyes(model, root, s, 1.8, -3, 0.6, 0.65)
end

function MonsterModels.has(monsterId: string): boolean
	return builders[monsterId] ~= nil
end

-- Builds the monster at the given scale (1 = about 4 studs long). Unknown ids get a plain "?" blob.
function MonsterModels.build(monsterId: string, scale: number?): Model
	local s = scale or 1
	local model, root = makeRoot(monsterId, s)
	local builder = builders[monsterId]
	if builder then
		builder(model, root, s)
	else
		addPart(model, root, {
			size = Vector3.new(2, 2, 2),
			offset = CFrame.new(),
			color = Color3.fromRGB(200, 200, 200),
		}, s)
	end
	return model
end

local EGG_COLORS: { [string]: { Color3 } } = {
	mud = { Color3.fromRGB(130, 90, 55), Color3.fromRGB(95, 65, 40) },
	stone = { Color3.fromRGB(165, 165, 175), Color3.fromRGB(100, 105, 120) },
}

-- Builds an egg with spots. Hatching wobble is done by tweening the Root.
function MonsterModels.buildEgg(eggId: string, scale: number?): Model
	local s = scale or 1
	local model, root = makeRoot(`{eggId}Egg`, s)
	local colors = EGG_COLORS[eggId] or EGG_COLORS.mud
	addPart(model, root, {
		name = "Shell",
		size = Vector3.new(2.4, 3.2, 2.4),
		offset = CFrame.new(0, 0, 0),
		color = colors[1],
		stretch = Vector3.new(1, 1, 1),
	}, s)
	for _, spot in { { 0.9, 0.5, -0.6 }, { -0.8, -0.3, -0.75 }, { 0.1, 1.0, -0.9 }, { -0.5, 0.2, 0.95 } } do
		addPart(model, root, {
			name = "Spot",
			size = Vector3.one * 0.6,
			offset = CFrame.new(spot[1], spot[2], spot[3]),
			color = colors[2],
		}, s)
	end
	return model
end

return MonsterModels
