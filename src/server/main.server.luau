--!strict
-- Server entry point for the Kaiju Egg prototype. No monetization in the prototype (ADR-001).
-- The server decides everything; clients only get snapshots ("State", "BattleUpdate") and short
-- notices ("Notify"). Every client request goes through Net with a validator and a rate limit.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.Game)
local Monsters = require(Shared.Config.Monsters)
local Eggs = require(Shared.Config.Eggs)
local Hatch = require(Shared.Logic.Hatch)
local Income = require(Shared.Logic.Income)
local Rewards = require(Shared.Logic.Rewards)
local Text = require(Shared.Text)

local PlayerData = require(script.Parent.Data.PlayerData)
local Net = require(script.Parent.Net)
local World = require(script.Parent.Services.World)
local Scenery = require(script.Parent.Services.Scenery)
local Bases = require(script.Parent.Services.Bases)
local Arena = require(script.Parent.Services.Arena)
local Wanderers = require(script.Parent.Services.Wanderers)
local Flyers = require(script.Parent.Services.Flyers)
local Hearts = require(script.Parent.Services.Hearts)

World.ensure(GameConfig.BASE_COUNT, GameConfig.SLOTS_PER_BASE)
-- The landscape around (Čerčany) is only a backdrop; build it alongside, never hold up the game.
task.spawn(Scenery.ensure)
-- Šumák and Bručilka are out of the game for now (MD 2026-12-18); their code stays for later.
Wanderers.start()
Flyers.start()

local rng = Random.new()

type Hatching = { eggId: string, readyAt: number }
local hatching: { [Player]: { [number]: Hatching } } = {}
local lastPairReward: { [string]: number } = {}

-- Server -> client only.
local hatched = Net.event("Hatched")
local stateEvent = Net.event("State")
local notify = Net.event("Notify")

local function tell(player: Player, message: string, kind: string?)
	if player.Parent then
		notify:FireClient(player, message, kind or "info")
	end
end

local function usedSlots(player: Player, profile: any): { [number]: boolean }
	local used = {}
	for _, m in profile.monsters do
		used[m.slot] = true
	end
	for slot in hatching[player] or {} do
		used[slot] = true
	end
	return used
end

local function freeSlot(player: Player, profile: any): number?
	local used = usedSlots(player, profile)
	for slot = 1, GameConfig.SLOTS_PER_BASE do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

local function setupLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Mince", "Mince/s", "Výhry" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
end

-- Push the player's whole (small) state: leaderboard values and the client snapshot.
local function sync(player: Player)
	local profile = PlayerData.get(player.UserId)
	if not profile or not player.Parent then
		return
	end
	local cps = Income.perSecond(profile, Monsters)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Mince") :: IntValue).Value = math.floor(profile.coins);
		(stats:FindFirstChild("Mince/s") :: IntValue).Value = cps;
		(stats:FindFirstChild("Výhry") :: IntValue).Value = profile.stats.wins
	end
	local monsters = {}
	for _, m in profile.monsters do
		table.insert(monsters, { slot = m.slot, monsterId = m.monsterId })
	end
	local eggs = {}
	local now = os.time()
	for slot, entry in hatching[player] or {} do
		table.insert(eggs, { slot = slot, eggId = entry.eggId, readyIn = math.max(0, entry.readyAt - now) })
	end
	stateEvent:FireClient(player, {
		coins = math.floor(profile.coins),
		coinsPerSecond = cps,
		wins = profile.stats.wins,
		hearts = Hearts.get(player),
		maxHearts = Hearts.MAX,
		losses = profile.stats.losses,
		monsters = monsters,
		hatching = eggs,
		slots = GameConfig.SLOTS_PER_BASE,
	})
end

local function showBase(player: Player, profile: any)
	for _, m in profile.monsters do
		local def = Monsters[m.monsterId]
		if def then
			Bases.showMonster(player, m.slot, m.monsterId, `{def.displayName} +{def.coinsPerSecond}/s`)
		end
	end
end

local function spawnAtBase(player: Player, character: Model)
	local at = Bases.spawnCFrame(player)
	if at then
		character:WaitForChild("HumanoidRootPart", 5)
		character:PivotTo(at)
	end
end

local function onPlayerAdded(player: Player)
	local result, profile = PlayerData.load(player.UserId)
	if result ~= "ok" then
		local message = if result == "newer_than_code"
			then "Tento server běží na starší verzi hry. Připoj se prosím znovu."
			elseif
				result == "locked"
			then "Tvoje data jsou ještě otevřená na jiném serveru. Zkus to za minutu."
			else "Nepodařilo se načíst tvoje data. Zkus to prosím později."
		player:Kick(message)
		return
	end
	if not Bases.assign(player) then
		PlayerData.save(player.UserId, true)
		player:Kick("Tento server je plný. Připoj se prosím na jiný.")
		return
	end
	hatching[player] = {}
	setupLeaderstats(player)
	showBase(player, profile)
	player.CharacterAdded:Connect(function(character)
		spawnAtBase(player, character)
	end)
	if player.Character then
		task.spawn(spawnAtBase, player, player.Character)
	end
	sync(player)
	tell(player, "Vítej! Kup si v obchodě vejce a vylíhni své první monstrum.", "info")
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Arena.forfeit(player)
	-- Eggs still hatching are refunded, so leaving never costs coins (hatch state is not saved).
	local profile = PlayerData.get(player.UserId)
	if profile then
		for _, entry in hatching[player] or {} do
			profile.coins += Eggs[entry.eggId].price
		end
	end
	PlayerData.save(player.UserId, true)
	Bases.release(player)
	Net.forget(player)
	Hearts.forget(player)
	hatching[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		local profile = PlayerData.get(player.UserId)
		if profile then
			for _, entry in hatching[player] or {} do
				profile.coins += Eggs[entry.eggId].price
			end
			hatching[player] = {}
		end
		PlayerData.save(player.UserId, true)
	end
end)

-- Buy an egg with Coins (earned in game only, never sold for Robux) and hatch it in a free slot.
Net.on("BuyEgg", 0.5, function(eggId)
	return Net.isKey(eggId, Eggs)
end, function(player, eggId)
	local profile = PlayerData.get(player.UserId)
	local egg = Eggs[eggId]
	if not profile or not hatching[player] then
		return
	end
	if profile.coins < egg.price then
		tell(player, Text.notEnoughCoins(egg.price - math.floor(profile.coins)), "warn")
		return
	end
	local slot = freeSlot(player, profile)
	if not slot then
		tell(player, "Základna je plná. Pusť nějaké monstrum na svobodu, ať máš místo.", "warn")
		return
	end
	profile.coins -= egg.price
	hatching[player][slot] = { eggId = eggId, readyAt = os.time() + egg.hatchSeconds }
	Bases.showEgg(player, slot, eggId, Text.duration(egg.hatchSeconds))
	tell(player, `{egg.displayName} se líhne na podstavci {slot}.`, "info")
	sync(player)
end)

-- Arena: queue with monsters from your own base slots (1 for duel and training, 3 for squad).
Net.on("JoinArena", 1, function(mode, slots)
	return Net.isTeamRequest(mode, slots, GameConfig.TEAM_SIZE, GameConfig.SLOTS_PER_BASE)
end, function(player, mode, slots)
	local profile = PlayerData.get(player.UserId)
	if not profile then
		return
	end
	local team = {}
	for _, slot in slots do
		for _, m in profile.monsters do
			if m.slot == slot and Monsters[m.monsterId] then
				table.insert(team, m.monsterId)
			end
		end
	end
	if #team ~= #slots then
		tell(player, "Na vybraném podstavci není žádné monstrum.", "warn")
		return
	end
	Arena.enqueue(player, mode, team)
end)

Net.on("LeaveArenaQueue", 1, function()
	return true
end, function(player)
	Arena.dequeue(player)
end)

Net.on("Roar", 0.2, function()
	return true
end, function(player)
	Arena.roar(player)
end)

-- Let a monster go to free its slot. Nothing is paid back, so it cannot be used to make coins.
Net.on("ReleaseMonster", 0.5, function(slot)
	return Net.isSlot(slot, GameConfig.SLOTS_PER_BASE)
end, function(player, slot)
	local profile = PlayerData.get(player.UserId)
	if not profile then
		return
	end
	if Arena.isBusy(player) then
		tell(player, "Během souboje nebo čekání na soupeře nejde monstrum pustit.", "warn")
		return
	end
	for i, m in profile.monsters do
		if m.slot == slot then
			table.remove(profile.monsters, i)
			Bases.clearSlot(player, slot)
			local def = Monsters[m.monsterId]
			tell(player, `{if def then def.displayName else "Monstrum"} běží na svobodu. Pa pa!`, "info")
			sync(player)
			return
		end
	end
end)

Arena.onFinished(function(outcome: Arena.Outcome)
	if outcome.forfeit then
		-- Leaving a fight gives no rewards to anyone, so it cannot be used to farm.
		for _, p in outcome.players do
			tell(p, "Soupeř odešel. Souboj skončil bez odměn.", "info")
		end
		return
	end
	if outcome.mode == "training" then
		local p = outcome.players[1]
		if p then
			local won = outcome.winner == p
			tell(
				p,
				if won
					then "Trénink vyhrán! Řev ve správnou chvíli rozhoduje."
					elseif outcome.isDraw then "Trénink: remíza. Zkus použít Řev!"
					else "Trénink prohrán. Zkus Řev použít dřív.",
				if won then "win" else "info"
			)
		end
		return
	end
	if outcome.isDraw then
		for _, p in outcome.players do
			tell(p, "Remíza! Tentokrát bez odměn.", "info")
		end
		return
	end
	local winner, loser = outcome.winner, outcome.loser
	if not winner or not loser then
		return
	end
	local key = Rewards.pairKey(winner.UserId, loser.UserId)
	local now = os.time()
	local winCoins, lossCoins = Rewards.forResult(lastPairReward[key], now, false, GameConfig)
	if winCoins + lossCoins > 0 then
		lastPairReward[key] = now
	end
	local wp, lp = PlayerData.get(winner.UserId), PlayerData.get(loser.UserId)
	if wp then
		wp.coins += winCoins
		wp.stats.wins += 1
	end
	if lp then
		lp.coins += lossCoins
		lp.stats.losses += 1
	end
	if winCoins > 0 then
		tell(winner, `Vyhrál jsi! +{winCoins} mincí`, "win")
		tell(loser, `Tentokrát prohra, ale dostáváš +{lossCoins} mincí za odvahu.`, "info")
	else
		tell(winner, "Vyhrál jsi! S tímto soupeřem dostaneš další odměnu až za chvíli.", "win")
		tell(loser, "Tentokrát prohra. S tímto soupeřem dostaneš další odměnu až za chvíli.", "info")
	end
	sync(winner)
	sync(loser)
end)

Hearts.onChanged(function(player: Player, hearts: number, reason: Hearts.Reason)
	if reason == "bite" then
		tell(
			player,
			`CHŇAP! Šumák ti ukousl srdíčko (zbývá {hearts}). Bručilka ti je přičaruje.`,
			"warn"
		)
	elseif reason == "empty" then
		tell(
			player,
			"CHŇAP! Došla srdíčka, Šumák tě poslal domů na základnu. Nic jsi neztratil.",
			"warn"
		)
	else
		tell(player, "BAC! Bručilka ti pálkou přičarovala srdíčka.", "win")
	end
	sync(player)
end)

-- One tick per second: income and hatching.
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.time()
		for _, player in Players:GetPlayers() do
			local profile = PlayerData.get(player.UserId)
			local eggs = hatching[player]
			if profile and eggs then
				profile.coins += Income.perSecond(profile, Monsters)
				for slot, entry in eggs do
					if now >= entry.readyAt then
						eggs[slot] = nil
						local monsterId = Hatch.pick(Eggs[entry.eggId], rng)
						table.insert(
							profile.monsters,
							{ uid = HttpService:GenerateGUID(false), monsterId = monsterId, slot = slot }
						)
						profile.stats.hatched += 1
						local def = Monsters[monsterId]
						Bases.showMonster(
							player,
							slot,
							monsterId,
							`{def.displayName} +{def.coinsPerSecond}/s`
						)
						hatched:FireClient(player, monsterId, slot)
					else
						Bases.setSlotLabel(player, slot, Text.duration(entry.readyAt - now))
					end
				end
				sync(player)
			end
		end
	end
end)

-- Autosave every 2 minutes while keeping the session lock.
task.spawn(function()
	while true do
		task.wait(120)
		for _, player in Players:GetPlayers() do
			PlayerData.save(player.UserId, false)
		end
	end
end)
