--!strict
local Types = require("../Types")

local Income = {}

function Income.perSecond(profile: Types.PlayerProfile, monsters: { [string]: Types.MonsterDef }): number
	local sum = 0
	for _, owned in profile.monsters do
		local def = monsters[owned.monsterId]
		if def then
			sum += def.coinsPerSecond
		end
	end
	return sum
end

return Income
