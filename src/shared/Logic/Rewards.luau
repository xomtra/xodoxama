--!strict
-- Battle rewards come from the game, never from the opponent: the loser keeps everything.
-- Rewards for the same pair of players are limited so friends cannot farm coins by trading wins.
local Rewards = {}

export type Config = { WIN_COINS: number, LOSS_COINS: number, SAME_OPPONENT_REWARD_COOLDOWN_SECONDS: number }

function Rewards.pairKey(userA: number, userB: number): string
	local low, high = math.min(userA, userB), math.max(userA, userB)
	return `{low}:{high}`
end

-- Returns coins for winner and loser (0 for both if the pair was rewarded recently or it was a draw).
function Rewards.forResult(
	lastRewardAt: number?,
	now: number,
	isDraw: boolean,
	config: Config
): (number, number)
	if isDraw then
		return 0, 0
	end
	if lastRewardAt and now - lastRewardAt < config.SAME_OPPONENT_REWARD_COOLDOWN_SECONDS then
		return 0, 0
	end
	return config.WIN_COINS, config.LOSS_COINS
end

return Rewards
