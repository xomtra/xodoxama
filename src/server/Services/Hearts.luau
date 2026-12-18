--!strict
-- Hearts: a playful "lives" counter for the map characters. Šumák bites one off, Bručilka bonks them
-- back to full. Running out only sends you back to your base with full hearts: no coins, monsters or
-- progress are ever lost. Hearts are not saved (they reset when you join).
local Hearts = {}

Hearts.MAX = 3

export type Reason = "bite" | "empty" | "heal"

local hearts: { [Player]: number } = {}
local listeners: { (Player, number, Reason) -> () } = {}

local function emit(player: Player, value: number, reason: Reason)
	for _, listener in listeners do
		task.spawn(listener, player, value, reason)
	end
end

function Hearts.get(player: Player): number
	return hearts[player] or Hearts.MAX
end

-- Takes one heart. Returns true when the player just ran out (hearts are refilled right away; the
-- caller sends the player home).
function Hearts.take(player: Player): boolean
	local left = Hearts.get(player) - 1
	if left <= 0 then
		hearts[player] = Hearts.MAX
		emit(player, Hearts.MAX, "empty")
		return true
	end
	hearts[player] = left
	emit(player, left, "bite")
	return false
end

function Hearts.fill(player: Player)
	hearts[player] = Hearts.MAX
	emit(player, Hearts.MAX, "heal")
end

function Hearts.forget(player: Player)
	hearts[player] = nil
end

function Hearts.onChanged(listener: (Player, number, Reason) -> ())
	table.insert(listeners, listener)
end

return Hearts
