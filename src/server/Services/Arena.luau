--!strict
-- Matchmaking and battle loop. Battle rules live in Shared/Logic/Battle (pure, tested); the look of a
-- fight lives in ArenaView. Modes:
--   duel     1v1 against another player, rewards paid by the game (never by the opponent)
--   squad    3v3 against another player, same rewards
--   training 1v1 against a computer copy of your own monster; no coins, teaches when to Roar
-- Each fight takes a free pit in Workspace.Arena; with all pits busy, players wait in the queue.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.Game)
local Monsters = require(Shared.Config.Monsters)
local Battle = require(Shared.Logic.Battle)

local Net = require(script.Parent.Parent.Net)
local ArenaView = require(script.Parent.ArenaView)

local Arena = {}

type Entry = { player: Player, mode: string, team: { string } }
type Match = {
	mode: string,
	players: { [Battle.Side]: Player? }, -- B is nil in training (computer opponent)
	state: Battle.State,
	pit: Model,
	view: ArenaView.View,
	over: boolean,
}
export type Outcome = {
	mode: string,
	winner: Player?,
	loser: Player?,
	isDraw: boolean,
	forfeit: boolean,
	players: { Player },
}

local queues: { [string]: { Entry } } = { duel = {}, squad = {}, training = {} }
local matchOf: { [Player]: Match } = {}
local busyPits: { [Model]: boolean } = {}
local finishedHandlers: { (Outcome) -> () } = {}

-- Server -> client only.
local update = Net.event("BattleUpdate") -- snapshot every exchange
local status = Net.event("ArenaStatus") -- "idle" | "queued" | "fighting"

local function sideOf(match: Match, player: Player): Battle.Side
	return if match.players.A == player then "A" else "B"
end

local function otherSide(side: Battle.Side): Battle.Side
	return if side == "A" then "B" else "A"
end

local function freePit(): Model?
	local folder = Workspace:FindFirstChild("Arena")
	if not folder then
		return nil
	end
	local pits = folder:GetChildren()
	table.sort(pits, function(a: Instance, b: Instance)
		return a.Name < b.Name
	end)
	for _, pit in pits do
		if
			pit:IsA("Model")
			and not busyPits[pit]
			and pit:FindFirstChild("PadA")
			and pit:FindFirstChild("PadB")
		then
			return pit
		end
	end
	return nil
end

local function humans(match: Match): { Player }
	local list = {}
	for _, side: Battle.Side in { "A", "B" } :: { Battle.Side } do
		local p = match.players[side]
		if p then
			table.insert(list, p)
		end
	end
	return list
end

-- Move the player's character to the viewing stand next to their team.
local function moveToStand(player: Player, pit: Model, side: Battle.Side)
	local stand = pit:FindFirstChild(`View{side}`)
	local character = player.Character
	if stand and stand:IsA("BasePart") and character then
		local target = pit:FindFirstChild("Floor")
		local at = stand.Position + Vector3.new(0, 5, 0)
		local lookAt = if target and target:IsA("BasePart") then target.Position else at + Vector3.zAxis
		character:PivotTo(CFrame.lookAt(at, Vector3.new(lookAt.X, at.Y, lookAt.Z)))
	end
end

local function snapshot(match: Match, player: Player)
	local side = sideOf(match, player)
	local state = match.state
	local opponent = match.players[otherSide(side)]
	update:FireClient(player, {
		mode = match.mode,
		mySide = side,
		teams = state.teams,
		tick = state.tick,
		maxTicks = GameConfig.BATTLE_MAX_TICKS,
		finished = state.finished,
		winner = state.winner,
		roarReadyIn = math.max(0, state.roarReadyAt[side] - state.tick),
		roarActive = state.roarActive[side],
		opponentName = if opponent then opponent.DisplayName else nil,
	})
end

local function resultText(match: Match): string
	local winner = match.state.winner
	if winner == nil then
		return "Remíza!"
	end
	local p = match.players[winner]
	return if p then `Vítěz: {p.DisplayName}` else "Vyhrál trenér"
end

local function finish(match: Match, outcome: Outcome)
	if match.over then
		return
	end
	match.over = true
	for _, p in outcome.players do
		if matchOf[p] == match then
			matchOf[p] = nil
		end
		if p.Parent then
			status:FireClient(p, "idle")
		end
	end
	local text = if outcome.forfeit then "Souboj skončil" else resultText(match)
	ArenaView.finish(match.view, text, 4, function()
		busyPits[match.pit] = nil
		Arena.tryStart()
	end)
	for _, handler in finishedHandlers do
		task.spawn(handler, outcome)
	end
end

local function run(match: Match)
	local state = match.state
	task.wait(1.5) -- let both sides see the line-up
	while not state.finished and not match.over do
		task.wait(GameConfig.BATTLE_TICK_SECONDS)
		if match.over then
			return
		end
		Battle.step(state, GameConfig)
		ArenaView.step(match.view, state)
		for _, p in humans(match) do
			if p.Parent then
				snapshot(match, p)
			end
		end
	end
	if match.over then
		return
	end
	local isDraw = state.winner == nil
	local winner = if state.winner then match.players[state.winner] else nil
	local loser = if state.winner then match.players[otherSide(state.winner)] else nil
	finish(match, {
		mode = match.mode,
		winner = winner,
		loser = loser,
		isDraw = isDraw,
		forfeit = false,
		players = humans(match),
	})
end

local function start(pit: Model, mode: string, a: Entry, b: Entry?)
	-- Training: the computer copies your team exactly, so only a well-timed Roar wins it.
	local teamB = if b then b.team else table.clone(a.team)
	local state = Battle.newState(a.team, teamB, Monsters)
	local match: Match = {
		mode = mode,
		players = { A = a.player, B = if b then b.player else nil },
		state = state,
		pit = pit,
		view = ArenaView.create(pit, state),
		over = false,
	}
	busyPits[pit] = true
	for _, p in humans(match) do
		matchOf[p] = match
		status:FireClient(p, "fighting")
		moveToStand(p, pit, sideOf(match, p))
		snapshot(match, p)
	end
	task.spawn(run, match)
end

local function popLive(queue: { Entry }): Entry?
	while #queue > 0 do
		local entry = table.remove(queue, 1) :: Entry
		if entry.player.Parent == Players and not matchOf[entry.player] then
			return entry
		end
	end
	return nil
end

-- Start as many waiting fights as there are free pits. Training waits behind real duels.
function Arena.tryStart()
	while true do
		local pit = freePit()
		if not pit then
			return
		end
		local started = false
		for _, mode in { "duel", "squad" } do
			local queue = queues[mode]
			if #queue >= 2 then
				local a = popLive(queue)
				local b = popLive(queue)
				if a and b then
					start(pit, mode, a, b)
					started = true
					break
				elseif a then
					table.insert(queue, 1, a)
				end
			end
		end
		if not started then
			local t = popLive(queues.training)
			if t then
				start(pit, "training", t, nil)
				started = true
			end
		end
		if not started then
			return
		end
	end
end

function Arena.enqueue(player: Player, mode: string, team: { string })
	if matchOf[player] or not queues[mode] then
		return
	end
	Arena.dequeue(player)
	table.insert(queues[mode], { player = player, mode = mode, team = team })
	status:FireClient(player, "queued", mode)
	Arena.tryStart()
end

function Arena.dequeue(player: Player)
	local removed = false
	for _, queue in queues do
		for i = #queue, 1, -1 do
			if queue[i].player == player then
				table.remove(queue, i)
				removed = true
			end
		end
	end
	if removed and player.Parent and not matchOf[player] then
		status:FireClient(player, "idle")
	end
end

function Arena.isBusy(player: Player): boolean
	if matchOf[player] then
		return true
	end
	for _, queue in queues do
		for _, entry in queue do
			if entry.player == player then
				return true
			end
		end
	end
	return false
end

function Arena.roar(player: Player)
	local match = matchOf[player]
	if not match or match.over then
		return
	end
	local side = sideOf(match, player)
	if Battle.roar(match.state, side, GameConfig) then
		ArenaView.roar(match.view, side)
		snapshot(match, player)
	end
end

-- Leaving during a fight: the fight ends without rewards for anyone.
function Arena.forfeit(player: Player)
	Arena.dequeue(player)
	local match = matchOf[player]
	if match then
		finish(match, {
			mode = match.mode,
			winner = nil,
			loser = nil,
			isDraw = false,
			forfeit = true,
			players = humans(match),
		})
	end
end

function Arena.onFinished(handler: (Outcome) -> ())
	table.insert(finishedHandlers, handler)
end

return Arena
