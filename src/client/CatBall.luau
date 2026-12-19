--!strict
-- The cat's giant ball, drawn by every client itself so it swells and rolls smoothly (MD 2026-12-19:
-- "at se nafoukne postupne"). The server only says when and where (attributes RollAt, RollFrom,
-- RollDir, RollMax on the creature's root, server/Services/Wanderers.luau) and decides who gets
-- flattened. A white ball with her eyes, nose, ears, pink bow and tail; it hisses while she puffs up.
-- Plain parts, so it shows even when the cat herself is only an egg.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureConfig = require(Shared.Config.Creatures)
local Roll = require(Shared.Logic.Roll)

local CatBall = {}

export type CatBall = {
	-- Moves the ball for this frame. groundY: ground under the cat. Returns how far the ball has grown
	-- (0 = no ball, 1 = full size).
	step: (root: BasePart, groundY: number) -> number,
}

type Piece = { part: BasePart, offset: CFrame, size: Vector3 }

local WHITE = Color3.fromRGB(240, 240, 236)
local PINK = Color3.fromRGB(240, 70, 190)
local BLACK = Color3.fromRGB(15, 15, 15)

function CatBall.new(parent: Instance, roller: CreatureConfig.Roller): CatBall
	-- Offsets and sizes in units of the ball's radius; -Z is where she faced when she started.
	local pieces: { Piece } = {}
	local function add(shape: Enum.MeshType, color: Color3, offset: CFrame, size: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name = "CatBall"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = true
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Transparency = 1
		p.Size = Vector3.one
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = shape
		mesh.Parent = p
		p.Parent = parent
		table.insert(pieces, { part = p, offset = offset, size = size })
		return p
	end
	local sphere = Enum.MeshType.Sphere
	local main = add(sphere, WHITE, CFrame.identity, Vector3.new(2, 2, 2))
	for _, x in { -1, 1 } do
		add(sphere, BLACK, CFrame.new(0.32 * x, 0.25, -0.93), Vector3.new(0.18, 0.3, 0.08)) -- eyes
		add(
			Enum.MeshType.Wedge,
			WHITE,
			CFrame.new(0.5 * x, 0.85, -0.15) * CFrame.Angles(0, 0, -0.5 * x),
			Vector3.new(0.12, 0.5, 0.45)
		) -- ears
		add(
			sphere,
			PINK,
			CFrame.new(0.16 * x, -0.42, -0.9) * CFrame.Angles(0, 0, 0.3 * x),
			Vector3.new(0.3, 0.18, 0.1)
		) -- bow
	end
	add(sphere, PINK, CFrame.new(0, 0.02, -1), Vector3.new(0.12, 0.09, 0.06)) -- nose
	add(sphere, WHITE, CFrame.new(0, -0.2, 1.05) * CFrame.Angles(0.6, 0, 0), Vector3.new(0.16, 0.7, 0.16)) -- tail

	local hiss: Sound? = nil
	if roller.hissSound then
		local s = Instance.new("Sound")
		s.Name = "Hiss"
		s.SoundId = roller.hissSound
		s.Volume = 1
		s.RollOffMinDistance = 10
		s.RollOffMaxDistance = 100
		s.Parent = main
		hiss = s
	end

	local shown = false
	local lastRoll: number? = nil
	local function hide()
		if shown then
			shown = false
			for _, piece in pieces do
				piece.part.Transparency = 1
			end
		end
	end

	local function step(root: BasePart, groundY: number): number
		local at = root:GetAttribute("RollAt")
		local from = root:GetAttribute("RollFrom")
		local dir = root:GetAttribute("RollDir")
		local max = root:GetAttribute("RollMax")
		if
			typeof(at) ~= "number"
			or typeof(from) ~= "Vector3"
			or typeof(dir) ~= "Vector3"
			or typeof(max) ~= "number"
		then
			lastRoll = nil
			if hiss then
				hiss:Stop()
			end
			hide()
			return 0
		end
		local since = Workspace:GetServerTimeNow() - at
		if at ~= lastRoll then
			lastRoll = at
			if hiss and since < roller.inflateSeconds then
				hiss.TimePosition = 0
				hiss:Play()
			end
		end
		local grow, rolled = Roll.phase(since, roller)
		if hiss and hiss.IsPlaying and since > roller.inflateSeconds + 0.4 then
			hiss:Stop() -- full: stop hissing as she starts to roll
		end
		if grow <= 0 then
			hide()
			return 0
		end
		rolled = math.min(rolled, max)
		local flat = from + dir * rolled
		local size = Roll.size(grow, roller.ballSize)
		local radius = size / 2
		local center =
			Vector3.new(flat.X, groundY + Roll.centerHeight(grow, roller.ballSize, roller.tummy), flat.Z)
		-- Rolling forward turns the top toward the front (-Z).
		local cf = CFrame.lookAt(center, center + dir) * CFrame.Angles(-Roll.spin(rolled, size), 0, 0)
		shown = true
		for _, piece in pieces do
			piece.part.Transparency = 0
			piece.part.Size = piece.size * radius
			piece.part.CFrame = cf * CFrame.new(piece.offset.Position * radius) * piece.offset.Rotation
		end
		return grow
	end

	return { step = step }
end

return CatBall
