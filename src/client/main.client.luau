--!strict
-- Client entry point. The client only shows things and asks the server; it never decides outcomes.
-- UI is built in code: coins, egg shop with odds, arena panel (team picker, training, duel, squad),
-- battle HUD with the Roar button (key R) and short notices.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monsters = require(Shared.Config.Monsters)
local Eggs = require(Shared.Config.Eggs)
local GameConfig = require(Shared.Config.Game)
local Hatch = require(Shared.Logic.Hatch)
local Text = require(Shared.Text)
local MonsterModels = require(Shared.Visuals.MonsterModels)
local UiKit = require(script.Parent.UiKit)
local Creatures = require(script.Parent.Creatures)
task.spawn(Creatures.start) -- first, so nothing below can hold it up
local Carried = require(script.Parent.Carried)
task.spawn(Carried.start)
local Splat = require(script.Parent.Splat)
task.spawn(Splat.start)
local Bonk = require(script.Parent.Bonk)
task.spawn(Bonk.start)
local Train = require(script.Parent.Train)
task.spawn(Train.start)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local function remote(name: string): RemoteEvent
	return remotes:WaitForChild(name) :: RemoteEvent
end

local player = Players.LocalPlayer
local new, label, button, panel = UiKit.new, UiKit.label, UiKit.button, UiKit.panel

type MonsterEntry = { slot: number, monsterId: string }
type ClientState = {
	coins: number,
	coinsPerSecond: number,
	wins: number,
	losses: number,
	hearts: number,
	maxHearts: number,
	monsters: { MonsterEntry },
	hatching: { { slot: number, eggId: string, readyIn: number } },
	slots: number,
}

local state: ClientState? = nil
local arenaStatus = "idle"
local selected: { number } = {} -- selected base slots, in click order
local releaseArmed: number? = nil

local gui = new("ScreenGui", {
	Name = "KaijuUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Coins card (top left)
local coinsCard = panel({
	Parent = gui,
	Position = UDim2.fromOffset(16, 60),
	Size = UDim2.fromOffset(230, 124),
})
UiKit.padding(10).Parent = coinsCard
local coinsLabel = label({
	Parent = coinsCard,
	Size = UDim2.fromScale(1, 0.4),
	Text = "🪙 …",
	TextColor3 = UiKit.ACCENT,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local incomeLabel = label({
	Parent = coinsCard,
	Position = UDim2.fromScale(0, 0.42),
	Size = UDim2.fromScale(1, 0.28),
	Text = "",
	TextColor3 = UiKit.MUTED,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local heartsLabel = label({
	Parent = coinsCard,
	Position = UDim2.fromScale(0, 0.72),
	Size = UDim2.fromScale(1, 0.28),
	Text = "",
	TextColor3 = Color3.fromRGB(255, 110, 140),
	TextXAlignment = Enum.TextXAlignment.Left,
	Visible = false, -- nothing takes or gives hearts while Šumák and Bručilka are out of the game
})

-- Notices (top centre)
local notices = new("Frame", {
	Parent = gui,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 70),
	Size = UDim2.fromOffset(520, 200),
}, { UiKit.list(Enum.FillDirection.Vertical, 6) })

local NOTICE_COLORS =
	{ info = UiKit.CARD, warn = Color3.fromRGB(150, 90, 40), win = Color3.fromRGB(40, 130, 70) }

local function notice(message: string, kind: string)
	local card = panel({
		Parent = notices,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = NOTICE_COLORS[kind] or UiKit.CARD,
	})
	UiKit.padding(8).Parent = card
	local text = label({ Parent = card, Size = UDim2.fromScale(1, 1), Text = message })
	task.delay(4, function()
		TweenService:Create(card, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(text, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		task.wait(0.45)
		card:Destroy()
	end)
	local cards = {}
	for _, child in notices:GetChildren() do
		if child:IsA("Frame") then
			table.insert(cards, child)
		end
	end
	if #cards > 4 then
		cards[1]:Destroy()
	end
end

-- Panels
local shopPanel = panel({
	Parent = gui,
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromOffset(640, 400),
})
local arenaPanel = panel({
	Parent = gui,
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromOffset(680, 440),
})

local function closeButton(parent: Frame)
	button({
		Parent = parent,
		Text = "✕",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = UiKit.CARD,
		TextColor3 = UiKit.TEXT,
	}, function()
		parent.Visible = false
	end)
end

-- Shop: one card per egg, with price, hatch time and the exact odds.
label({
	Parent = shopPanel,
	Text = "Obchod s vejci",
	Position = UDim2.fromOffset(20, 12),
	Size = UDim2.new(1, -80, 0, 40),
})
closeButton(shopPanel)
local shopRow = new("Frame", {
	Parent = shopPanel,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(20, 64),
	Size = UDim2.new(1, -40, 1, -84),
}, { UiKit.list(Enum.FillDirection.Horizontal, 16) })

local eggIds = {}
for id in Eggs do
	table.insert(eggIds, id)
end
table.sort(eggIds, function(a, b)
	return Eggs[a].price < Eggs[b].price
end)

local buyButtons: { [string]: TextButton } = {}
for order, eggId in eggIds do
	local egg = Eggs[eggId]
	local card = panel({
		Parent = shopRow,
		LayoutOrder = order,
		BackgroundColor3 = UiKit.CARD,
		Size = UDim2.new(0.5, -8, 1, 0),
	})
	UiKit.padding(10).Parent = card
	local preview = UiKit.viewport(MonsterModels.buildEgg(eggId, 1), { Size = UDim2.new(0.4, 0, 0, 90) })
	preview.Parent = card
	label({
		Parent = card,
		Text = egg.displayName,
		Position = UDim2.fromScale(0.42, 0),
		Size = UDim2.new(0.58, 0, 0, 34),
	})
	label({
		Parent = card,
		Text = `Líhne se {Text.duration(egg.hatchSeconds)}`,
		TextColor3 = UiKit.MUTED,
		Position = UDim2.new(0.42, 0, 0, 40),
		Size = UDim2.new(0.58, 0, 0, 24),
	})
	-- Odds, rarest last. Shown in full so kids (and parents) can see what is in the egg.
	local odds = Hatch.odds(egg)
	local ids = {}
	for id in odds do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return odds[a] > odds[b]
	end)
	local oddsBox = new("Frame", {
		Parent = card,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 100),
		Size = UDim2.new(1, 0, 0, 120),
	}, { UiKit.list(Enum.FillDirection.Vertical, 4) })
	label({
		Parent = oddsBox,
		LayoutOrder = 0,
		Text = "Co se může vylíhnout:",
		TextColor3 = UiKit.MUTED,
		Size = UDim2.new(1, 0, 0, 22),
	})
	for i, id in ids do
		local def = Monsters[id]
		label({
			Parent = oddsBox,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = `{def.displayName} ({Text.rarity(def.rarity)}): {Text.percent(odds[id])}`,
		})
	end
	buyButtons[eggId] = button({
		Parent = card,
		Text = `Koupit za {Text.coins(egg.price)}`,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 44),
	}, function()
		remote("BuyEgg"):FireServer(eggId)
	end)
end

-- Arena panel: pick monsters from your base, then choose a mode.
label({
	Parent = arenaPanel,
	Text = "Aréna",
	Position = UDim2.fromOffset(20, 12),
	Size = UDim2.new(1, -80, 0, 40),
})
closeButton(arenaPanel)
label({
	Parent = arenaPanel,
	Text = "Vyber monstrum (pro tým 3v3 vyber tři). Poražený o nic nepřijde.",
	TextColor3 = UiKit.MUTED,
	Position = UDim2.fromOffset(20, 54),
	Size = UDim2.new(1, -40, 0, 24),
})
local slotGrid = new("Frame", {
	Parent = arenaPanel,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(20, 88),
	Size = UDim2.new(1, -40, 0, 200),
}, {
	new("UIGridLayout", {
		CellSize = UDim2.new(0.25, -8, 0.5, -8),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local statusLabel = label({
	Parent = arenaPanel,
	Text = "",
	Position = UDim2.fromOffset(20, 296),
	Size = UDim2.new(1, -40, 0, 28),
	TextColor3 = UiKit.ACCENT,
})
local modeRow = new("Frame", {
	Parent = arenaPanel,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(20, 334),
	Size = UDim2.new(1, -40, 0, 46),
}, { UiKit.list(Enum.FillDirection.Horizontal, 10) })
local releaseButton: TextButton
local cancelButton: TextButton
local modeButtons: { [string]: TextButton } = {}

local function joinArena(mode: string)
	local need = GameConfig.TEAM_SIZE[mode]
	if #selected ~= need then
		notice(if need == 1 then "Vyber jedno monstrum." else `Vyber {need} monstra.`, "warn")
		return
	end
	remote("JoinArena"):FireServer(mode, table.clone(selected))
end

for order, info in { { "training", "Trénink" }, { "duel", "Souboj 1v1" }, { "squad", "Tým 3v3" } } do
	local mode, title = info[1], info[2]
	modeButtons[mode] = button({
		Parent = modeRow,
		LayoutOrder = order,
		Text = title,
		Size = UDim2.new(0.25, -8, 1, 0),
		BackgroundColor3 = if mode == "training" then UiKit.GOOD else UiKit.ACCENT,
	}, function()
		joinArena(mode)
	end)
end
releaseButton = button({
	Parent = modeRow,
	LayoutOrder = 4,
	Text = "Pustit na svobodu",
	Size = UDim2.new(0.25, -8, 1, 0),
	BackgroundColor3 = UiKit.CARD,
	TextColor3 = UiKit.TEXT,
}, function()
	if #selected ~= 1 then
		notice("Vyber jedno monstrum, které chceš pustit.", "warn")
		return
	end
	if releaseArmed ~= selected[1] then
		releaseArmed = selected[1]
		releaseButton.Text = "Opravdu? Klikni znovu"
		return
	end
	remote("ReleaseMonster"):FireServer(selected[1])
	releaseArmed = nil
	table.clear(selected)
end)
cancelButton = button({
	Parent = arenaPanel,
	Visible = false,
	Text = "Přestat čekat",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.fromOffset(220, 40),
	BackgroundColor3 = UiKit.CARD,
	TextColor3 = UiKit.TEXT,
}, function()
	remote("LeaveArenaQueue"):FireServer()
end)

local function renderArena()
	for _, child in slotGrid:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local current = state
	if not current then
		return
	end
	local bySlot: { [number]: string } = {}
	for _, m in current.monsters do
		bySlot[m.slot] = m.monsterId
	end
	-- Drop selections of slots that are now empty.
	for i = #selected, 1, -1 do
		if not bySlot[selected[i]] then
			table.remove(selected, i)
		end
	end
	if releaseArmed and releaseArmed ~= selected[1] then
		releaseArmed = nil
	end
	releaseButton.Text = if releaseArmed then "Opravdu? Klikni znovu" else "Pustit na svobodu"
	for slot = 1, current.slots do
		local monsterId = bySlot[slot]
		local def = monsterId and Monsters[monsterId]
		local index = table.find(selected, slot)
		local cell = button({
			Parent = slotGrid,
			LayoutOrder = slot,
			Text = if def
				then `{slot}. {def.displayName}\n{Text.rarity(def.rarity)} · ❤ {def.maxHealth} · ⚔ {def.attack}`
				else `{slot}. prázdný`,
			BackgroundColor3 = if index then UiKit.BLUE elseif def then UiKit.CARD else UiKit.BG,
			TextColor3 = if def then UiKit.TEXT else UiKit.MUTED,
			AutoButtonColor = def ~= nil,
		}, function()
			if not def then
				return
			end
			local at = table.find(selected, slot)
			if at then
				table.remove(selected, at)
			else
				table.insert(selected, slot)
				if #selected > 3 then
					table.remove(selected, 1)
				end
			end
			renderArena()
		end)
		cell.Name = `Slot{slot}`
	end
	local waiting = arenaStatus ~= "idle"
	for mode, b in modeButtons do
		b.Visible = not waiting
		b.AutoButtonColor = #selected == GameConfig.TEAM_SIZE[mode]
		b.BackgroundTransparency = if #selected == GameConfig.TEAM_SIZE[mode] then 0 else 0.5
	end
	releaseButton.Visible = not waiting
	cancelButton.Visible = arenaStatus == "queued"
	statusLabel.Text = if arenaStatus == "queued"
		then "Čekáš na soupeře… (druhý hráč musí vybrat stejný režim)"
		elseif arenaStatus == "fighting" then "Probíhá souboj!"
		else ""
end

-- Bottom buttons
local dock = new("Frame", {
	Parent = gui,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -16),
	Size = UDim2.fromOffset(380, 64),
}, { UiKit.list(Enum.FillDirection.Horizontal, 12) })
button({ Parent = dock, LayoutOrder = 1, Text = "🥚 Vejce", Size = UDim2.fromOffset(180, 64) }, function()
	arenaPanel.Visible = false
	shopPanel.Visible = not shopPanel.Visible
end)
button({
	Parent = dock,
	LayoutOrder = 2,
	Text = "⚔️ Aréna",
	Size = UDim2.fromOffset(180, 64),
	BackgroundColor3 = UiKit.BLUE,
}, function()
	shopPanel.Visible = false
	arenaPanel.Visible = not arenaPanel.Visible
	renderArena()
end)

-- Battle HUD
local hud = panel({
	Parent = gui,
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(600, 164),
})
UiKit.padding(10).Parent = hud
local hudTitle = label({ Parent = hud, Size = UDim2.new(1, 0, 0, 28), Text = "" })
local function teamColumn(x: number): Frame
	return new("Frame", {
		Parent = hud,
		BackgroundTransparency = 1,
		Position = UDim2.new(x, 0, 0, 34),
		Size = UDim2.new(0.48, 0, 1, -34),
	}, { UiKit.list(Enum.FillDirection.Vertical, 4) })
end
local myColumn = teamColumn(0)
local theirColumn = teamColumn(0.52)

local roarButton = button({
	Parent = gui,
	Visible = false,
	Text = "ŘEV! (R)",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(260, 90),
	BackgroundColor3 = Color3.fromRGB(255, 120, 60),
	TextColor3 = Color3.new(1, 1, 1),
}, function()
	remote("Roar"):FireServer()
end)
new("UIStroke", { Parent = roarButton, Thickness = 3, Color = Color3.new(1, 1, 1) })

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.R and roarButton.Visible then
		remote("Roar"):FireServer()
	end
end)

local function fighterRow(parent: Frame, fighter: any, color: Color3, order: number)
	local def = Monsters[fighter.monsterId]
	local row = new(
		"Frame",
		{ Parent = parent, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30) }
	)
	label({
		Parent = row,
		Size = UDim2.fromScale(0.42, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = if def then def.displayName else "?",
	})
	local back = new("Frame", {
		Parent = row,
		Position = UDim2.fromScale(0.44, 0.2),
		Size = UDim2.fromScale(0.56, 0.6),
		BackgroundColor3 = Color3.fromRGB(25, 25, 30),
		BorderSizePixel = 0,
	}, { UiKit.corner(8) })
	local ratio = if def then math.clamp(fighter.health / def.maxHealth, 0, 1) else 0
	new("Frame", {
		Parent = back,
		Size = UDim2.fromScale(ratio, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, { UiKit.corner(8) })
end

local function renderBattle(snapshot: any)
	for _, column in { myColumn, theirColumn } do
		for _, child in column:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end
	local mySide = snapshot.mySide
	local theirSide = if mySide == "A" then "B" else "A"
	for i, f in snapshot.teams[mySide] do
		fighterRow(myColumn, f, UiKit.BLUE, i)
	end
	for i, f in snapshot.teams[theirSide] do
		fighterRow(theirColumn, f, UiKit.RED, i)
	end
	local opponent = snapshot.opponentName or "Trenér"
	local secondsLeft = math.ceil((snapshot.maxTicks - snapshot.tick) * GameConfig.BATTLE_TICK_SECONDS)
	hudTitle.Text = `Ty vs. {opponent} · {Text.duration(secondsLeft)}`
	if snapshot.finished then
		roarButton.Visible = false
		hudTitle.Text = if snapshot.winner == nil
			then "Remíza!"
			elseif snapshot.winner == mySide then "Vyhrál jsi!"
			else "Prohra. Příště to vyjde!"
		task.delay(3, function()
			if arenaStatus ~= "fighting" then
				hud.Visible = false
			end
		end)
		return
	end
	hud.Visible = true
	roarButton.Visible = true
	if snapshot.roarActive then
		roarButton.Text = "ŘEV připraven!"
		roarButton.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
	elseif snapshot.roarReadyIn > 0 then
		roarButton.Text =
			`Nabíjí se… {math.ceil(snapshot.roarReadyIn * GameConfig.BATTLE_TICK_SECONDS)} s`
		roarButton.BackgroundColor3 = Color3.fromRGB(110, 100, 110)
	else
		roarButton.Text = "ŘEV! (R)"
		roarButton.BackgroundColor3 = Color3.fromRGB(255, 120, 60)
	end
end

-- Hatch reveal: a big spinning preview of the new monster.
local function reveal(monsterId: string)
	local def = Monsters[monsterId]
	if not def then
		return
	end
	local card = panel({
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(320, 330),
	})
	UiKit.padding(12).Parent = card
	label({ Parent = card, Size = UDim2.new(1, 0, 0, 30), Text = "Vylíhlo se!", TextColor3 = UiKit.ACCENT })
	UiKit.viewport(
		MonsterModels.build(monsterId, 1),
		{ Parent = card, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 200) }
	)
	label({
		Parent = card,
		Position = UDim2.fromOffset(0, 240),
		Size = UDim2.new(1, 0, 0, 32),
		Text = def.displayName,
	})
	label({
		Parent = card,
		Position = UDim2.fromOffset(0, 274),
		Size = UDim2.new(1, 0, 0, 26),
		TextColor3 = UiKit.MUTED,
		Text = `{Text.rarity(def.rarity)} · +{def.coinsPerSecond} mincí/s`,
	})
	task.delay(3.5, function()
		card:Destroy()
	end)
end

-- Server -> client events
remote("State").OnClientEvent:Connect(function(snapshot: ClientState)
	state = snapshot
	coinsLabel.Text = `🪙 {snapshot.coins}`
	incomeLabel.Text = `+{snapshot.coinsPerSecond} za sekundu · výhry {snapshot.wins}`
	heartsLabel.Text = string.rep("❤", snapshot.hearts)
		.. string.rep("♡", snapshot.maxHearts - snapshot.hearts)
	for eggId, b in buyButtons do
		local affordable = snapshot.coins >= Eggs[eggId].price
		b.BackgroundTransparency = if affordable then 0 else 0.5
	end
	if arenaPanel.Visible then
		renderArena()
	end
end)

remote("Notify").OnClientEvent:Connect(function(message: string, kind: string)
	notice(message, kind)
end)

remote("Hatched").OnClientEvent:Connect(function(monsterId: string)
	reveal(monsterId)
end)

remote("ArenaStatus").OnClientEvent:Connect(function(newStatus: string)
	arenaStatus = newStatus
	if newStatus == "fighting" then
		arenaPanel.Visible = false
		shopPanel.Visible = false
	elseif newStatus == "idle" then
		roarButton.Visible = false
	end
	renderArena()
end)

remote("BattleUpdate").OnClientEvent:Connect(function(snapshot: any)
	renderBattle(snapshot)
end)

-- Šumák caught us: a cartoon bump and tumble, nothing is lost. The server only says which way;
-- the client moves its own character because it owns the character's physics.
remote("Bitten").OnClientEvent:Connect(function(direction: Vector3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or typeof(direction) ~= "Vector3" then
		return
	end
	local away = if direction.Magnitude > 0.01 then direction.Unit else Vector3.zAxis
	humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
	root.AssemblyLinearVelocity = away * 45 + Vector3.new(0, 35, 0)
	task.delay(1.5, function()
		if humanoid.Parent then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end)
