--!strict
-- A little red and cream railcar that rumbles along the railway behind the play area (server built
-- the track in Services/Scenery.luau), over the Sázava bridge and into the tunnel under Čerčanský
-- chlum. Only scenery: it runs on each client, on server time so every player sees it at the same
-- place, and nobody can bump into it.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Layout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Logic.Scenery)

local Train = {}

local CAR_LENGTH = 30
local GAP = 1.5
local CARS = 2
local RED = Color3.fromRGB(200, 45, 40)
local CREAM = Color3.fromRGB(240, 230, 200)

local function piece(parent: Instance, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Offset", offset)
	p.Parent = parent
	return p
end

-- One car, laid out around its own centre at rail height; front is -Z.
local function car(parent: Instance, index: number)
	local model = Instance.new("Model")
	model.Name = `Car{index}`
	local root = piece(model, Vector3.new(9, 4.5, CAR_LENGTH), CFrame.new(0, 3.6, 0), RED)
	root.Name = "Body"
	model.PrimaryPart = root
	piece(model, Vector3.new(9.02, 3.8, CAR_LENGTH - 0.6), CFrame.new(0, 7.8, 0), CREAM)
	piece(
		model,
		Vector3.new(8.4, 1.2, CAR_LENGTH - 0.4),
		CFrame.new(0, 10.3, 0),
		Color3.fromRGB(150, 150, 150),
		Enum.Material.Metal
	)
	for w = -3, 3 do
		for _, side in { -1, 1 } do
			piece(
				model,
				Vector3.new(0.2, 2.4, 2.6),
				CFrame.new(side * 4.55, 8, w * 3.8),
				Color3.fromRGB(60, 80, 105),
				Enum.Material.Glass
			)
		end
	end
	for _, z in { -CAR_LENGTH / 2 + 4, CAR_LENGTH / 2 - 4 } do
		piece(
			model,
			Vector3.new(7, 1.6, 5),
			CFrame.new(0, 1.2, z),
			Color3.fromRGB(40, 40, 40),
			Enum.Material.Metal
		)
	end
	-- Driver's windows and a headlamp at both ends, so it looks right whichever way it goes.
	for _, side in { -1, 1 } do
		local z = side * (CAR_LENGTH / 2 + 0.05)
		piece(
			model,
			Vector3.new(7, 2.6, 0.2),
			CFrame.new(0, 8, z),
			Color3.fromRGB(60, 80, 105),
			Enum.Material.Glass
		)
		piece(
			model,
			Vector3.new(1.2, 1.2, 0.3),
			CFrame.new(0, 4.5, z),
			Color3.fromRGB(255, 245, 200),
			Enum.Material.Neon
		)
	end
	model.Parent = parent
	return model
end

function Train.start()
	local holder = Instance.new("Folder")
	holder.Name = "Train"
	holder.Parent = Workspace
	local cars = {}
	for i = 1, CARS do
		cars[i] = car(holder, i)
	end
	local railY = Layout.GROUND_Y + 1.6
	local hidden = CFrame.new(Layout.RAIL_X, -500, 0)
	local function place(model: Model, at: CFrame)
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				p.CFrame = at * (p:GetAttribute("Offset") :: CFrame)
			end
		end
	end
	local wasHidden = false
	RunService.Heartbeat:Connect(function()
		local front, dir = Layout.trainZ(Workspace:GetServerTimeNow())
		if front == nil then
			if not wasHidden then
				for _, m in cars do
					place(m, hidden)
				end
				wasHidden = true
			end
			return
		end
		wasHidden = false
		local facing = CFrame.Angles(0, if dir > 0 then math.pi else 0, 0)
		for i, m in cars do
			local z = front - dir * (CAR_LENGTH / 2 + (i - 1) * (CAR_LENGTH + GAP))
			place(m, CFrame.new(Layout.RAIL_X, railY, z) * facing)
		end
	end)
end

return Train
