--!strict
-- What a fight looks like in an arena pit: monster models on both sides with health bars, a lunge on
-- every exchange, a shockwave for Roar and props that fall apart. Purely visual: the result comes
-- only from Shared/Logic/Battle and nothing here can change it.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monsters = require(Shared.Config.Monsters)
local MonsterModels = require(Shared.Visuals.MonsterModels)
local Battle = require(Shared.Logic.Battle)

local ArenaView = {}

export type View = {
	pit: Model,
	models: { [Battle.Side]: { Model } },
	homes: { [Battle.Side]: { CFrame } },
	bars: { [Battle.Side]: { Frame } },
	broken: { [BasePart]: CFrame },
}

local function padOf(pit: Model, side: Battle.Side): BasePart
	return pit:FindFirstChild(`Pad{side}`) :: BasePart
end

local function healthBar(root: BasePart, name: string, color: Color3): Frame
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	gui.MaxDistance = 150
	gui.AlwaysOnTop = true
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.55)
	title.BackgroundTransparency = 1
	title.TextScaled = true
	title.Font = Enum.Font.FredokaOne
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.3
	title.Text = name
	title.Parent = gui
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0, 0.62)
	back.Size = UDim2.fromScale(1, 0.33)
	back.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
	back.BorderSizePixel = 0
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	corner:Clone().Parent = fill
	gui.Parent = root
	return fill
end

function ArenaView.create(pit: Model, state: Battle.State): View
	local view: View = {
		pit = pit,
		models = { A = {}, B = {} },
		homes = { A = {}, B = {} },
		bars = { A = {}, B = {} },
		broken = {},
	}
	local padA, padB = padOf(pit, "A"), padOf(pit, "B")
	for _, side: Battle.Side in { "A", "B" } :: { Battle.Side } do
		local pad = if side == "A" then padA else padB
		local enemyPad = if side == "A" then padB else padA
		local team = state.teams[side]
		for i, fighter in team do
			local spread = (i - (#team + 1) / 2) * 6
			local at = pad.Position + Vector3.new(0, 2.6, spread)
			local target = Vector3.new(enemyPad.Position.X, at.Y, at.Z)
			local model = MonsterModels.build(fighter.monsterId, 1)
			local root = model.PrimaryPart :: BasePart
			local home = CFrame.lookAt(at, target)
			root.CFrame = home
			local def = Monsters[fighter.monsterId]
			local color = if side == "A" then Color3.fromRGB(90, 160, 255) else Color3.fromRGB(255, 110, 100)
			table.insert(view.bars[side], healthBar(root, if def then def.displayName else "?", color))
			table.insert(view.models[side], model)
			table.insert(view.homes[side], home)
			model.Parent = pit
		end
	end
	return view
end

-- Animate one exchange: living fighters lunge forward, bars follow the new health, the fallen tip over.
function ArenaView.step(view: View, state: Battle.State)
	for _, side: Battle.Side in { "A", "B" } :: { Battle.Side } do
		for i, fighter in state.teams[side] do
			local model = view.models[side][i]
			local root = model and model.PrimaryPart
			if not root then
				continue
			end
			local home = view.homes[side][i]
			local def = Monsters[fighter.monsterId]
			local ratio = if def then math.clamp(fighter.health / def.maxHealth, 0, 1) else 0
			TweenService:Create(view.bars[side][i], TweenInfo.new(0.25), { Size = UDim2.fromScale(ratio, 1) })
				:Play()
			if fighter.health > 0 then
				local lunge = TweenService:Create(
					root,
					TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
					{ CFrame = home * CFrame.new(0, 0.5, -2.5) }
				)
				lunge:Play()
			elseif not model:GetAttribute("Fallen") then
				model:SetAttribute("Fallen", true)
				TweenService
					:Create(root, TweenInfo.new(0.5), { CFrame = home * CFrame.Angles(0, 0, math.rad(90)) })
					:Play()
			end
		end
	end
	-- Shake: a few crates fall off. They are put back after the fight.
	for _, item in CollectionService:GetTagged("Breakable") do
		if
			item:IsA("BasePart")
			and item:IsDescendantOf(view.pit)
			and item.Anchored
			and math.random() < 0.06
		then
			view.broken[item] = item.CFrame
			item.Anchored = false
			item.AssemblyLinearVelocity = Vector3.new(math.random(-8, 8), 12, math.random(-8, 8))
		end
	end
end

-- Roar: a quick expanding ring under the roaring team.
function ArenaView.roar(view: View, side: Battle.Side)
	local pad = padOf(view.pit, side)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 230, 80)
	ring.Size = Vector3.new(0.3, 4, 4)
	ring.CFrame = CFrame.new(pad.Position + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = view.pit
	TweenService:Create(ring, TweenInfo.new(0.6), { Size = Vector3.new(0.3, 26, 26), Transparency = 1 })
		:Play()
	Debris:AddItem(ring, 0.7)
	for _, model in view.models[side] do
		local root = model.PrimaryPart
		if root and not model:GetAttribute("Fallen") then
			local tween = TweenService:Create(
				root,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true),
				{ CFrame = root.CFrame * CFrame.new(0, 1.2, 0) }
			)
			tween:Play()
		end
	end
end

-- Winner text over the pit, then clean up and put the props back.
function ArenaView.finish(view: View, text: string, after: number, onDone: () -> ())
	local sign = view.pit:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChild("Label")
	local label = gui and gui:FindFirstChild("Text")
	local old = if label and label:IsA("TextLabel") then label.Text else nil
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
	task.delay(after, function()
		for _, team in view.models do
			for _, model in team do
				model:Destroy()
			end
		end
		for item, cframe in view.broken do
			item.Anchored = true
			item.AssemblyLinearVelocity = Vector3.zero
			item.AssemblyAngularVelocity = Vector3.zero
			item.CFrame = cframe
		end
		table.clear(view.broken)
		if label and label:IsA("TextLabel") and old then
			label.Text = old
		end
		onDone()
	end)
end

return ArenaView
