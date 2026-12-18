local T = require("./TestKit")
local Hearts = require("../src/server/Services/Hearts")

local player = {} :: any

T.describe("Hearts", function()
	T.it("players start with full hearts", function()
		T.expect(Hearts.get(player)).toBe(Hearts.MAX)
	end)
	T.it("a bite takes one heart and the last one sends you home with full hearts", function()
		for i = 1, Hearts.MAX - 1 do
			T.expect(Hearts.take(player)).toBe(false)
			T.expect(Hearts.get(player)).toBe(Hearts.MAX - i)
		end
		T.expect(Hearts.take(player)).toBe(true)
		T.expect(Hearts.get(player)).toBe(Hearts.MAX)
	end)
	T.it("Bručilka fills hearts back up", function()
		Hearts.take(player)
		Hearts.fill(player)
		T.expect(Hearts.get(player)).toBe(Hearts.MAX)
		Hearts.forget(player)
	end)
end)

return nil
