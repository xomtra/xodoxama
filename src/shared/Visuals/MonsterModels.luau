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
	weldTo: BasePart?, -- weld to this part instead of the Root (for parts that move with a limb)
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
	weld.Part0 = spec.weldTo or root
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

-- Šumák: a grumpy walking TV (our own design, see navrhy/postavy in the project files). Not a hatchable
-- monster: one of him wanders the map and chases players (Server/Services/Sumak). The legs hang on
-- Motor6D hips so the server can swing them; the returned hips are { left, right }.
function MonsterModels.buildSumak(scale: number?): (Model, { Motor6D })
	local s = scale or 1
	local model, root = makeRoot("Sumak", s)
	local case = Color3.fromRGB(221, 90, 51)
	local glow = Color3.fromRGB(125, 255, 106)
	local screenColor = Color3.fromRGB(22, 60, 51)
	local metal = Color3.fromRGB(138, 150, 166)
	local front = -1.62 -- front face of the case (-Z is the front)
	addPart(model, root, {
		name = "Case",
		shape = "Block",
		size = Vector3.new(4.4, 3.6, 3.2),
		offset = CFrame.new(),
		color = case,
	}, s)
	addPart(model, root, {
		name = "Bezel",
		shape = "Block",
		size = Vector3.new(3.8, 3, 0.1),
		offset = CFrame.new(0, 0, front - 0.03),
		color = Color3.fromRGB(29, 43, 42),
	}, s)
	addPart(model, root, {
		name = "Screen",
		shape = "Block",
		size = Vector3.new(3.5, 2.7, 0.1),
		offset = CFrame.new(0, 0, front - 0.08),
		color = screenColor,
		material = Enum.Material.Glass,
	}, s)
	local faceZ = front - 0.16
	local function glowBlock(name: string, size: Vector3, offset: CFrame, color: Color3?)
		addPart(model, root, {
			name = name,
			shape = "Block",
			size = Vector3.new(size.X, size.Y, 0.06),
			offset = CFrame.new(0, 0, faceZ) * offset,
			color = color or glow,
			material = if color then Enum.Material.SmoothPlastic else Enum.Material.Neon,
		}, s)
	end
	-- Furious face: heavy brows meeting in the middle, squinting eyes, a deep frown with two fangs.
	for _, side in { -1, 1 } do
		glowBlock(
			"Brow",
			Vector3.new(1.3, 0.28, 0),
			CFrame.new(0.72 * side, 0.68, 0) * CFrame.Angles(0, 0, math.rad(-24 * side))
		)
		glowBlock(
			"Eye",
			Vector3.new(0.9, 0.36, 0),
			CFrame.new(0.75 * side, 0.12, 0) * CFrame.Angles(0, 0, math.rad(-10 * side))
		)
		glowBlock(
			"Pupil",
			Vector3.new(0.2, 0.2, 0),
			CFrame.new(0.5 * side, 0.1, -0.02),
			Color3.fromRGB(13, 34, 29)
		)
		glowBlock(
			"Frown",
			Vector3.new(0.9, 0.18, 0),
			CFrame.new(0.85 * side, -0.85, 0) * CFrame.Angles(0, 0, math.rad(28 * side))
		)
		glowBlock("Fang", Vector3.new(0.14, 0.24, 0), CFrame.new(0.38 * side, -0.78, 0))
	end
	glowBlock("Frown", Vector3.new(0.75, 0.18, 0), CFrame.new(0, -0.6, 0))
	-- Side panel (+X): one big dial and a speaker grill.
	addPart(model, root, {
		name = "Dial",
		shape = "Cylinder",
		size = Vector3.new(0.25, 0.9, 0.9),
		offset = CFrame.new(2.25, 0.9, -0.3),
		color = Color3.fromRGB(255, 210, 60),
	}, s)
	for i = 0, 3 do
		addPart(model, root, {
			name = "Grill",
			shape = "Block",
			size = Vector3.new(0.06, 0.12, 1.6),
			offset = CFrame.new(2.22, -0.2 - i * 0.35, 0.2),
			color = Color3.fromRGB(125, 47, 26),
		}, s)
	end
	-- One springy antenna with a glowing bulb.
	addPart(model, root, {
		name = "Antenna",
		shape = "Cylinder",
		size = Vector3.new(2.4, 0.18, 0.18),
		offset = CFrame.new(0.5, 3, 0.4) * CFrame.Angles(0, 0, math.rad(80)),
		color = metal,
	}, s)
	for i = 0, 2 do
		addPart(model, root, {
			name = "Coil",
			shape = "Cylinder",
			size = Vector3.new(0.14, 0.5, 0.5),
			offset = CFrame.new(0.44, 2.2 + i * 0.22, 0.4) * CFrame.Angles(0, 0, math.rad(90)),
			color = metal,
		}, s)
	end
	local bulb = addPart(model, root, {
		name = "Bulb",
		size = Vector3.one * 0.7,
		offset = CFrame.new(0.7, 4.25, 0.4),
		color = Color3.fromRGB(255, 210, 60),
		material = Enum.Material.Neon,
	}, s)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 120)
	light.Range = 10 * s
	light.Parent = bulb
	-- Two thin metal legs with round rubber feet, hanging on hips under the case.
	local hips = {}
	local legLength = 2.4
	for _, side in { -1, 1 } do
		local hipLocal = CFrame.new(1.1 * side, -1.8, 0)
		local leg = addPart(model, root, {
			name = "Leg",
			shape = "Cylinder",
			size = Vector3.new(legLength, 0.25, 0.25),
			offset = hipLocal * CFrame.new(0, -legLength / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
			color = metal,
		}, s)
		addPart(model, root, {
			name = "Foot",
			shape = "Cylinder",
			size = Vector3.new(0.35, 1.3, 1.3),
			offset = hipLocal * CFrame.new(0, -legLength, -0.15) * CFrame.Angles(0, 0, math.pi / 2),
			color = Color3.fromRGB(58, 63, 74),
			weldTo = leg,
		}, s)
		-- Replace the leg's weld with a hip joint the server can rotate.
		local weld = leg:FindFirstChildOfClass("WeldConstraint")
		if weld then
			weld:Destroy()
		end
		local hipWorld = root.CFrame * (hipLocal.Rotation + hipLocal.Position * s)
		local hip = Instance.new("Motor6D")
		hip.Name = "Hip"
		hip.Part0 = root
		hip.Part1 = leg
		hip.C0 = root.CFrame:Inverse() * hipWorld
		hip.C1 = leg.CFrame:Inverse() * hipWorld
		hip.Parent = root
		table.insert(hips, hip)
	end
	return model, hips
end

-- Turns a part's weld to the Root into a joint the server can move. C0 and C1 meet at `pivotLocal`
-- (in Root space, unscaled), so rotating C0 turns the part around that point.
local function jointAt(
	root: BasePart,
	part: BasePart,
	pivotLocal: CFrame,
	scale: number,
	name: string
): Motor6D
	local weld = part:FindFirstChildOfClass("WeldConstraint")
	if weld then
		weld:Destroy()
	end
	local pivotWorld = root.CFrame * (pivotLocal.Rotation + pivotLocal.Position * scale)
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = root
	joint.Part1 = part
	joint.C0 = root.CFrame:Inverse() * pivotWorld
	joint.C1 = part.CFrame:Inverse() * pivotWorld
	joint.Parent = root
	return joint
end

export type BrucilkaJoints = { shoulder: Motor6D, poop: Motor6D }

-- Bručilka: a sulky, cross-eyed forest fairy with her tongue out, PET bottles instead of wings, a
-- baseball bat and a swirly poop on her head (our own design, see navrhy/postavy in the project
-- files). The bat arm hangs on a shoulder joint and the poop on its own joint so the server can swing
-- and spin them.
function MonsterModels.buildBrucilka(scale: number?): (Model, BrucilkaJoints)
	local s = scale or 1
	local model, root = makeRoot("Brucilka", s)
	local skin = Color3.fromRGB(242, 196, 155)
	local green = Color3.fromRGB(76, 175, 80)
	local hair = Color3.fromRGB(139, 74, 43)
	local poopColor = Color3.fromRGB(138, 90, 43)
	local function add(spec: PartSpec): BasePart
		return addPart(model, root, spec, s)
	end
	-- Dress of leaves and body
	add({
		name = "Dress",
		shape = "Cylinder",
		size = Vector3.new(2, 2.3, 2.3),
		offset = CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color = green,
	})
	for i = 0, 5 do
		local angle = i / 6 * math.pi * 2
		add({
			name = "Leaf",
			shape = "Wedge",
			size = Vector3.new(0.7, 0.8, 0.5),
			offset = CFrame.Angles(0, angle, 0) * CFrame.new(0, -1.9, -1) * CFrame.Angles(math.pi, 0, 0),
			color = Color3.fromRGB(61, 143, 64),
		})
	end
	add({
		name = "Torso",
		shape = "Block",
		size = Vector3.new(1.3, 1.3, 0.9),
		offset = CFrame.new(0, 0.9, 0),
		color = green,
	})
	add({
		name = "Belt",
		shape = "Block",
		size = Vector3.new(1.4, 0.18, 1),
		offset = CFrame.new(0, 0.3, 0),
		color = Color3.fromRGB(255, 180, 100),
	})
	-- Head, hair
	add({ name = "Head", size = Vector3.one * 2, offset = CFrame.new(0, 2.5, 0), color = skin })
	add({ name = "Hair", size = Vector3.one * 2.15, offset = CFrame.new(0, 2.65, 0.18), color = hair })
	add({
		name = "LongHair",
		shape = "Block",
		size = Vector3.new(2, 2.4, 0.6),
		offset = CFrame.new(0, 1.6, 0.65),
		color = hair,
	})
	-- Sulky, cross-eyed face with the tongue out (front is -Z)
	for _, side in { -1, 1 } do
		add({
			name = "Eye",
			size = Vector3.one * 0.55,
			offset = CFrame.new(0.38 * side, 2.55, -0.82),
			color = WHITE,
		})
		add({
			name = "Pupil",
			size = Vector3.one * 0.26,
			offset = CFrame.new(0.25 * side, 2.52, -1.05),
			color = BLACK,
		})
		add({
			name = "Brow",
			shape = "Block",
			size = Vector3.new(0.6, 0.11, 0.1),
			offset = CFrame.new(0.38 * side, 2.95, -0.9) * CFrame.Angles(0, 0, math.rad(-18 * side)),
			color = Color3.fromRGB(90, 53, 32),
		})
		add({
			name = "Lid",
			shape = "Block",
			size = Vector3.new(0.55, 0.14, 0.2),
			offset = CFrame.new(0.38 * side, 2.74, -0.95),
			color = Color3.fromRGB(232, 176, 143),
		})
		add({
			name = "Blush",
			size = Vector3.one * 0.3,
			offset = CFrame.new(0.62 * side, 2.2, -0.72),
			color = Color3.fromRGB(255, 154, 168),
		})
	end
	add({
		name = "Nose",
		size = Vector3.one * 0.25,
		offset = CFrame.new(0, 2.3, -1),
		color = Color3.fromRGB(238, 169, 136),
	})
	add({
		name = "Mouth",
		shape = "Block",
		size = Vector3.new(0.45, 0.14, 0.1),
		offset = CFrame.new(0, 2.02, -0.95),
		color = Color3.fromRGB(122, 46, 42),
	})
	add({
		name = "Tongue",
		shape = "Block",
		size = Vector3.new(0.3, 1, 0.08),
		offset = CFrame.new(0, 1.55, -1.02) * CFrame.Angles(math.rad(-12), 0, 0),
		color = Color3.fromRGB(255, 127, 147),
	})
	-- Swirly poop on the head, on its own joint so it can spin
	local poopBase = add({
		name = "Poop",
		shape = "Cylinder",
		size = Vector3.new(0.4, 1.6, 1.6),
		offset = CFrame.new(0, 3.5, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color = poopColor,
	})
	for i, d in { 1.2, 0.8 } do
		add({
			name = "Poop",
			shape = "Cylinder",
			size = Vector3.new(0.38, d, d),
			offset = CFrame.new(0, 3.5 + i * 0.34, 0) * CFrame.Angles(0, 0, math.pi / 2),
			color = Color3.fromRGB(155 + i * 8, 101 + i * 6, 51),
			weldTo = poopBase,
		})
	end
	add({
		name = "PoopTip",
		shape = "Wedge",
		size = Vector3.new(0.3, 0.45, 0.4),
		offset = CFrame.new(0.05, 4.4, 0),
		color = Color3.fromRGB(176, 122, 64),
		weldTo = poopBase,
	})
	local poop = jointAt(root, poopBase, CFrame.new(0, 3.5, 0), s, "PoopSpin")
	-- PET bottles instead of wings
	local back = Vector3.new(0, 1, 0.5)
	for _, dir in
		{
			Vector3.new(1, 0.6, 0.5),
			Vector3.new(-1, 0.6, 0.5),
			Vector3.new(1, -0.5, 0.5),
			Vector3.new(-1, -0.5, 0.5),
		}
	do
		local d = dir.Unit
		local center = back + d * 1.4
		local frame = CFrame.lookAt(center, center + d) * CFrame.Angles(0, math.pi / 2, 0)
		local bottle = add({
			name = "Bottle",
			shape = "Cylinder",
			size = Vector3.new(2, 0.75, 0.75),
			offset = frame,
			color = Color3.fromRGB(170, 220, 255),
			material = Enum.Material.Glass,
		})
		bottle.Transparency = 0.35
		add({
			name = "Label",
			shape = "Cylinder",
			size = Vector3.new(0.35, 0.78, 0.78),
			offset = frame,
			color = WHITE,
		})
		add({
			name = "Cap",
			shape = "Cylinder",
			size = Vector3.new(0.2, 0.35, 0.35),
			offset = frame * CFrame.new(1.1, 0, 0),
			color = Color3.fromRGB(47, 127, 216),
		})
	end
	-- Legs, feet, left arm
	for _, side in { -1, 1 } do
		add({
			name = "Leg",
			shape = "Cylinder",
			size = Vector3.new(1.4, 0.35, 0.35),
			offset = CFrame.new(0.3 * side, -2.2, 0) * CFrame.Angles(0, 0, math.pi / 2),
			color = skin,
		})
		add({
			name = "Foot",
			size = Vector3.one * 0.5,
			offset = CFrame.new(0.3 * side, -2.95, -0.1),
			color = green,
		})
	end
	add({
		name = "ArmL",
		shape = "Cylinder",
		size = Vector3.new(1.4, 0.32, 0.32),
		offset = CFrame.new(-0.95, 0.75, 0) * CFrame.Angles(0, 0, math.rad(70)),
		color = skin,
	})
	-- Right arm with the baseball bat, on a shoulder joint for swinging
	local shoulderLocal = CFrame.new(0.8, 1.35, 0)
	local arm = add({
		name = "ArmR",
		shape = "Cylinder",
		size = Vector3.new(1.3, 0.32, 0.32),
		offset = shoulderLocal * CFrame.new(0.2, -0.3, -0.45) * CFrame.Angles(0, math.rad(60), math.rad(-30)),
		color = skin,
	})
	local hand = shoulderLocal * CFrame.new(0.4, -0.55, -0.95)
	add({
		name = "BatHandle",
		shape = "Cylinder",
		size = Vector3.new(1.4, 0.22, 0.22),
		offset = hand * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(217, 163, 92),
		weldTo = arm,
	})
	add({
		name = "BatGrip",
		shape = "Cylinder",
		size = Vector3.new(0.4, 0.26, 0.26),
		offset = hand * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(232, 76, 61),
		weldTo = arm,
	})
	add({
		name = "BatBarrel",
		shape = "Cylinder",
		size = Vector3.new(1.6, 0.48, 0.48),
		offset = hand * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color = Color3.fromRGB(217, 163, 92),
		weldTo = arm,
	})
	local shoulder = jointAt(root, arm, shoulderLocal, s, "Shoulder")
	return model, { shoulder = shoulder, poop = poop }
end

-- Distance from Bručilka's Root down to the soles of her feet.
function MonsterModels.brucilkaFeet(scale: number?): number
	return 3.2 * (scale or 1)
end

-- Height of the Root above the ground at the given scale (feet touch the ground).
function MonsterModels.sumakHeight(scale: number?): number
	return (1.8 + 2.4 + 0.17) * (scale or 1)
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
