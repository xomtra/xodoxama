--!strict
-- Matchmaking and battle loop. Battle rules live in Shared/Logic/Battle (pure, tested).
-- Breakable arena props: parts tagged "Breakable" under Workspace.Arena fall apart during a fight and
-- are restored afterwards. They are decoration only and never affect the result.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.Game)
local Monsters = require(Shared.Config.Monsters)
local Battle = require(Shared.Logic.Battle)

local Net = require(script.Parent.Parent.Net)

local Arena = {}

type Match = { players: { A: Player, B: Player }, state: Battle.State }

local queues: { [string]: { { player: Player, team: { string } } } } = { duel = {}, squad = {} }
local matchOf: { [Player]: Match } = {}
local finishedHandlers: { (Player?, Player?, boolean) -> () } = {}
local update = Net.event("BattleUpdate") -- server -> client snapshots

local function sideOf(match: Match, player: Player): Battle.Side
	return if match.players.A == player then "A" else "B"
end

local breakables: { [BasePart]: CFrame } = {}

local function shakeArena(intensity: number)
	for _, part in CollectionService:GetTagged("Breakable") do
		if part:IsA("BasePart") and part.Anchored and math.random() < 0.05 * intensity then
			breakables[part] = part.CFrame
			part.Anchored = false
		end
	end
end

local function restoreArena()
	for part, cframe in breakables do
		part.Anchored = true
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
		part.CFrame = cframe
	end
	table.clear(breakables)
end

local function finish(match: Match, winner: Player?, loser: Player?, isDraw: boolean)
	matchOf[match.players.A] = nil
	matchOf[match.players.B] = nil
	restoreArena()
	for _, handler in finishedHandlers do
		handler(winner, loser, isDraw)
	end
end

local function run(match: Match)
	local state = match.state
	while not state.finished and matchOf[match.players.A] == match do
		task.wait(GameConfig.BATTLE_TICK_SECONDS)
		Battle.step(state, GameConfig)
		shakeArena(1)
		for _, p in { match.players.A, match.players.B } do
			if p.Parent then
				update:FireClient(p, state.teams, state.tick, state.finished, state.winner, sideOf(match, p))
			end
		end
	end
	if matchOf[match.players.A] ~= match then
		return -- ended by forfeit
	end
	local isDraw = state.winner == nil
	local winner = if state.winner == "B" then match.players.B else match.players.A
	local loser = if winner == match.players.A then match.players.B else match.players.A
	finish(match, winner, loser, isDraw)
end

function Arena.enqueue(player: Player, mode: string, team: { string })
	if matchOf[player] then
		return
	end
	Arena.dequeue(player)
	local queue = queues[mode]
	local opponent = table.remove(queue, 1)
	if not opponent or not opponent.player.Parent then
		table.insert(queue, { player = player, team = team })
		return
	end
	local match: Match = {
		players = { A = opponent.player, B = player },
		state = Battle.newState(opponent.team, team, Monsters),
	}
	matchOf[opponent.player] = match
	matchOf[player] = match
	task.spawn(run, match)
end

function Arena.dequeue(player: Player)
	for _, queue in queues do
		for i = #queue, 1, -1 do
			if queue[i].player == player then
				table.remove(queue, i)
			end
		end
	end
end

function Arena.roar(player: Player)
	local match = matchOf[player]
	if match then
		Battle.roar(match.state, sideOf(match, player), GameConfig)
	end
end

-- Leaving during a fight: the fight ends without rewards for anyone.
function Arena.forfeit(player: Player)
	Arena.dequeue(player)
	local match = matchOf[player]
	if match then
		finish(match, nil, nil, false)
	end
end

function Arena.onFinished(handler: (Player?, Player?, boolean) -> ())
	table.insert(finishedHandlers, handler)
end

return Arena
