--!strict
-- Arena battle rules. Pure and deterministic: the same teams and the same inputs always give the
-- same result. There is no chance involved and nothing is wagered (ADR-001: no betting mechanics).
local Types = require("../Types")

local Battle = {}

export type Fighter = { monsterId: string, health: number, attack: number }
export type Side = "A" | "B"
export type State = {
	teams: { [Side]: { Fighter } },
	tick: number,
	roarReadyAt: { [Side]: number },
	roarActive: { [Side]: boolean },
	finished: boolean,
	winner: Side?,
}
export type Config = { BATTLE_MAX_TICKS: number, ROAR_COOLDOWN_TICKS: number }

local function other(side: Side): Side
	return if side == "A" then "B" else "A"
end

function Battle.newState(
	teamA: { string },
	teamB: { string },
	monsters: { [string]: Types.MonsterDef }
): State
	local function build(ids: { string }): { Fighter }
		local team = {}
		for _, id in ids do
			local def = monsters[id]
			assert(def, `unknown monster {id}`)
			table.insert(team, { monsterId = id, health = def.maxHealth, attack = def.attack })
		end
		return team
	end
	return {
		teams = { A = build(teamA), B = build(teamB) },
		tick = 0,
		roarReadyAt = { A = 0, B = 0 },
		roarActive = { A = false, B = false },
		finished = false,
		winner = nil,
	}
end

local function firstAlive(team: { Fighter }): Fighter?
	for _, f in team do
		if f.health > 0 then
			return f
		end
	end
	return nil
end

local function totalHealth(team: { Fighter }): number
	local sum = 0
	for _, f in team do
		sum += math.max(f.health, 0)
	end
	return sum
end

-- Player ability. Returns false if it is on cooldown or the battle is over (request refused).
function Battle.roar(state: State, side: Side, config: Config): boolean
	if state.finished or state.tick < state.roarReadyAt[side] then
		return false
	end
	state.roarActive[side] = true
	state.roarReadyAt[side] = state.tick + config.ROAR_COOLDOWN_TICKS
	return true
end

-- One simultaneous exchange: every living fighter hits the first living enemy.
function Battle.step(state: State, config: Config)
	if state.finished then
		return
	end
	state.tick += 1
	local damage: { [Side]: number } = { A = 0, B = 0 }
	for _, side: Side in { "A", "B" } :: { Side } do
		local multiplier = if state.roarActive[side] then 2 else 1
		for _, f in state.teams[side] do
			if f.health > 0 then
				damage[side] += f.attack * multiplier
			end
		end
		state.roarActive[side] = false
	end
	for _, side: Side in { "A", "B" } :: { Side } do
		local remaining = damage[other(side)]
		while remaining > 0 do
			local target = firstAlive(state.teams[side])
			if not target then
				break
			end
			local dealt = math.min(remaining, target.health)
			target.health -= dealt
			remaining -= dealt
		end
	end
	local aliveA = firstAlive(state.teams.A) ~= nil
	local aliveB = firstAlive(state.teams.B) ~= nil
	if not aliveA or not aliveB or state.tick >= config.BATTLE_MAX_TICKS then
		state.finished = true
		if aliveA and not aliveB then
			state.winner = "A"
		elseif aliveB and not aliveA then
			state.winner = "B"
		else
			local hA, hB = totalHealth(state.teams.A), totalHealth(state.teams.B)
			state.winner = if hA > hB then "A" elseif hB > hA then "B" else nil -- nil = draw
		end
	end
end

return Battle
