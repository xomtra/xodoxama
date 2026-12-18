--!strict
-- Server entry point for the Kaiju Egg prototype. No monetization in the prototype (ADR-001).
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.Config.Game)
local Monsters = require(Shared.Config.Monsters)
local Eggs = require(Shared.Config.Eggs)
local Hatch = require(Shared.Logic.Hatch)
local Income = require(Shared.Logic.Income)
local Rewards = require(Shared.Logic.Rewards)

local PlayerData = require(script.Parent.Data.PlayerData)
local Net = require(script.Parent.Net)
local Bases = require(script.Parent.Services.Bases)
local Arena = require(script.Parent.Services.Arena)

local rng = Random.new()

local hatching: { [Player]: { [number]: { eggId: string, readyAt: number } } } = {}
local lastPairReward: { [string]: number } = {}

local hatched = Net.event("Hatched") -- server -> client notifications only

local function freeSlot(player: Player, profile: any): number?
	local used = {}
	for _, m in profile.monsters do
		used[m.slot] = true
	end
	for slot, _ in hatching[player] or {} do
		used[slot] = true
	end
	for slot = 1, GameConfig.SLOTS_PER_BASE do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

local function setupLeaderstats(player: Player, profile: any)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local cps = Instance.new("IntValue")
	cps.Name = "Coins/s"
	cps.Value = Income.perSecond(profile, Monsters)
	cps.Parent = stats
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = profile.coins
	coins.Parent = stats
	stats.Parent = player
end

local function refreshStats(player: Player)
	local profile = PlayerData.get(player.UserId)
	local stats = player:FindFirstChild("leaderstats")
	if profile and stats then
		(stats:FindFirstChild("Coins") :: IntValue).Value = math.floor(profile.coins);
		(stats:FindFirstChild("Coins/s") :: IntValue).Value = Income.perSecond(profile, Monsters)
	end
end

Players.PlayerAdded:Connect(function(player)
	local result, profile = PlayerData.load(player.UserId)
	if result ~= "ok" then
		local message = if result == "newer_than_code"
			then "This server runs an older version. Please rejoin."
			elseif
				result == "locked"
			then "Your data is still open on another server. Please try again in a minute."
			else "We could not load your data. Please try again later."
		player:Kick(message)
		return
	end
	if not Bases.assign(player) then
		PlayerData.save(player.UserId, true)
		player:Kick("This server is full. Please join another one.")
		return
	end
	hatching[player] = {}
	setupLeaderstats(player, profile)
end)

Players.PlayerRemoving:Connect(function(player)
	Arena.forfeit(player)
	PlayerData.save(player.UserId, true)
	Bases.release(player)
	Net.forget(player)
	hatching[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		PlayerData.save(player.UserId, true)
	end
end)

-- Buy an egg with Coins (earned in game only) and start hatching it in a free slot.
Net.on("BuyEgg", 0.5, function(eggId)
	return Net.isKey(eggId, Eggs)
end, function(player, eggId)
	local profile = PlayerData.get(player.UserId)
	local egg = Eggs[eggId]
	if not profile or profile.coins < egg.price then
		return
	end
	local slot = freeSlot(player, profile)
	if not slot then
		return
	end
	profile.coins -= egg.price
	hatching[player][slot] = { eggId = eggId, readyAt = os.time() + egg.hatchSeconds }
	refreshStats(player)
end)

-- Arena: queue for a duel (1 monster) or squad (3 monsters) from your own base slots.
Net.on("JoinArena", 1, function(mode, slots)
	if not Net.isKey(mode, GameConfig.TEAM_SIZE) or type(slots) ~= "table" then
		return false
	end
	if #slots ~= GameConfig.TEAM_SIZE[mode] then
		return false
	end
	local seen = {}
	for _, slot in slots do
		if not Net.isSlot(slot, GameConfig.SLOTS_PER_BASE) or seen[slot] then
			return false
		end
		seen[slot] = true
	end
	return true
end, function(player, mode, slots)
	local profile = PlayerData.get(player.UserId)
	if not profile then
		return
	end
	local team = {}
	for _, slot in slots do
		for _, m in profile.monsters do
			if m.slot == slot then
				table.insert(team, m.monsterId)
			end
		end
	end
	if #team ~= #slots then
		return -- a slot was empty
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

Arena.onFinished(function(winner: Player?, loser: Player?, isDraw: boolean)
	if not winner or not loser then
		return -- forfeit: no rewards, so leaving a lost fight cannot be used to farm
	end
	local key = Rewards.pairKey(winner.UserId, loser.UserId)
	local now = os.time()
	local winCoins, lossCoins = Rewards.forResult(lastPairReward[key], now, isDraw, GameConfig)
	if winCoins + lossCoins > 0 then
		lastPairReward[key] = now
	end
	local wp, lp = PlayerData.get(winner.UserId), PlayerData.get(loser.UserId)
	if wp and not isDraw then
		wp.coins += winCoins
		wp.stats.wins += 1
	end
	if lp and not isDraw then
		lp.coins += lossCoins
		lp.stats.losses += 1
	end
	refreshStats(winner)
	refreshStats(loser)
end)

-- One tick per second: income and hatching.
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.time()
		for _, player in Players:GetPlayers() do
			local profile = PlayerData.get(player.UserId)
			if profile and hatching[player] then
				profile.coins += Income.perSecond(profile, Monsters)
				for slot, entry in hatching[player] do
					if now >= entry.readyAt then
						hatching[player][slot] = nil
						local monsterId = Hatch.pick(Eggs[entry.eggId], rng)
						table.insert(
							profile.monsters,
							{ uid = HttpService:GenerateGUID(false), monsterId = monsterId, slot = slot }
						)
						profile.stats.hatched += 1
						hatched:FireClient(player, monsterId, slot)
					end
				end
				refreshStats(player)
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
