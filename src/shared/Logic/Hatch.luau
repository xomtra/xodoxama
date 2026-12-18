--!strict
-- Weighted random pick. The random source is injected so tests are deterministic.
local Types = require("../Types")

local Hatch = {}

export type RandomSource = { NextNumber: (self: any) -> number }

-- Returns monster ids sorted for a stable order (important for reproducible picks).
local function sortedIds(weights: { [string]: number }): { string }
	local ids = {}
	for id in weights do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

function Hatch.odds(egg: Types.EggDef): { [string]: number }
	local total = 0
	for _, w in egg.weights do
		total += w
	end
	local result = {}
	for id, w in egg.weights do
		result[id] = w / total
	end
	return result
end

function Hatch.pick(egg: Types.EggDef, rng: RandomSource): string
	local ids = sortedIds(egg.weights)
	local total = 0
	for _, id in ids do
		local w = egg.weights[id]
		assert(w > 0, "egg weights must be positive")
		total += w
	end
	local roll = rng:NextNumber() * total
	local acc = 0
	for _, id in ids do
		acc += egg.weights[id]
		if roll < acc then
			return id
		end
	end
	return ids[#ids]
end

return Hatch
