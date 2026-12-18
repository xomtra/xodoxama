--!strict
-- Client entry point. The client only shows things and asks the server; it never decides outcomes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monsters = require(ReplicatedStorage:WaitForChild("Shared").Config.Monsters)
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local hatched = remotes:WaitForChild("Hatched") :: RemoteEvent
hatched.OnClientEvent:Connect(function(monsterId: string, slot: number)
	local def = Monsters[monsterId]
	if def then
		print(`Hatched {def.displayName} ({def.rarity}) in slot {slot}`)
	end
end)

local battleUpdate = remotes:WaitForChild("BattleUpdate") :: RemoteEvent
battleUpdate.OnClientEvent:Connect(
	function(_teams, tick: number, finished: boolean, winner: string?, mySide: string)
		if finished then
			print(if winner == nil then "Draw!" elseif winner == mySide then "You win!" else "You lose!")
		elseif tick % 10 == 0 then
			print(`Battle tick {tick}`)
		end
	end
)

-- TODO(prototype): shop UI with odds per egg, arena queue buttons (Duel / Squad), team picker, Roar button.
