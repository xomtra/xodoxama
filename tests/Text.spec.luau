local T = require("./TestKit")
local Text = require("../src/shared/Text")
local Monsters = require("../src/shared/Config/Monsters")

T.describe("Text", function()
	T.it("formats durations", function()
		T.expect(Text.duration(20)).toBe("0:20")
		T.expect(Text.duration(75)).toBe("1:15")
		T.expect(Text.duration(-3)).toBe("0:00")
	end)
	T.it("formats odds with a Czech decimal comma", function()
		T.expect(Text.percent(0.7)).toBe("70 %")
		T.expect(Text.percent(0.055)).toBe("5,5 %")
		T.expect(Text.percent(1)).toBe("100 %")
	end)
	T.it("uses the right Czech plural for coins", function()
		T.expect(Text.coins(1)).toBe("1 mince")
		T.expect(Text.coins(3)).toBe("3 mince")
		T.expect(Text.coins(50)).toBe("50 mincí")
	end)
	T.it("every monster rarity has a Czech name", function()
		for _, def in Monsters do
			T.expect(Text.rarity(def.rarity) ~= def.rarity).toBe(true)
		end
	end)
end)

return nil
