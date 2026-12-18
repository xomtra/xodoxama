--!strict
return {
	SLOTS_PER_BASE = 8,
	BASE_COUNT = 6,
	STARTING_COINS = 100,
	-- Arena
	TEAM_SIZE = { duel = 1, squad = 3, training = 1 } :: { [string]: number },
	BATTLE_TICK_SECONDS = 0.8,
	BATTLE_MAX_TICKS = 75, -- 60 s, then the team with more remaining health wins
	ROAR_COOLDOWN_TICKS = 10, -- player ability: next team attack deals double damage
	WIN_COINS = 150,
	LOSS_COINS = 40,
	-- Training against a copy of your own monster: no coins, so it cannot be farmed.
	TRAINING_COINS = 0,
	-- Anti-farming: rewards for the same pair of players at most this often
	SAME_OPPONENT_REWARD_COOLDOWN_SECONDS = 600,
}
