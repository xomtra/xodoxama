local T = require("./TestKit")
local Hatch = require("../src/shared/Logic/Hatch")
local Eggs = require("../src/shared/Config/Eggs")
local Monsters = require("../src/shared/Config/Monsters")

local function fixed(value: number)
	return {
		NextNumber = function(_self)
			return value
		end,
	}
end

T.describe("Hatch", function()
	T.it("every egg only contains existing monsters with positive weights", function()
		for eggId, egg in Eggs do
			for monsterId, w in egg.weights do
				T.expect(Monsters[monsterId] ~= nil).toBe(true)
				T.expect(w > 0).toBe(true)
			end
			T.expect(eggId).toBe(egg.id)
		end
	end)

	T.it("odds of every egg sum to exactly 100 %", function()
		for _, egg in Eggs do
			local sum = 0
			for _, p in Hatch.odds(egg) do
				sum += p
			end
			T.expect(sum).toBeNear(1, 1e-9)
		end
	end)

	T.it("lowest roll picks the first id in sorted order, highest roll the last", function()
		local egg = Eggs.mud -- sorted: embertail, pebblo, sparkfin
		T.expect(Hatch.pick(egg, fixed(0))).toBe("embertail")
		T.expect(Hatch.pick(egg, fixed(0.999999))).toBe("sparkfin")
	end)

	T.it("the better egg costs more and gives rare monsters more often", function()
		T.expect(Eggs.stone.price > Eggs.mud.price).toBe(true)
		T.expect(Hatch.odds(Eggs.stone).embertail > Hatch.odds(Eggs.mud).embertail).toBe(true)
	end)

	T.it("every monster can hatch from some egg", function()
		for id in Monsters do
			local found = false
			for _, egg in Eggs do
				if egg.weights[id] then
					found = true
				end
			end
			T.expect(found).toBe(true)
		end
	end)

	T.it("observed frequencies match the weights", function()
		local egg = Eggs.mud
		local counts = {}
		local n = 20000
		local seed = 12345
		local lcg = {
			NextNumber = function(_self)
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end,
		}
		for _ = 1, n do
			local id = Hatch.pick(egg, lcg)
			counts[id] = (counts[id] or 0) + 1
		end
		for id, p in Hatch.odds(egg) do
			T.expect((counts[id] or 0) / n).toBeNear(p, 0.02)
		end
	end)
end)

return nil
