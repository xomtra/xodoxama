local T = require("./TestKit")
local Roll = require("../src/shared/Logic/Roll")

local timing = { inflateSeconds = 0.8, rollDistance = 40, rollSpeed = 20, deflateSeconds = 0.6 }

T.describe("Roll", function()
	T.it("puffs up, rolls the whole way, shrinks back and ends", function()
		T.expect(Roll.phase(-1, timing)).toBe(0)
		local grow, rolled, rolling = Roll.phase(0.4, timing)
		T.expect(grow > 0 and grow < 1 and rolled == 0 and not rolling).toBe(true)
		grow, rolled, rolling = Roll.phase(1.8, timing)
		T.expect(grow == 1 and rolling).toBe(true)
		T.expect(rolled).toBeNear(20, 1e-9)
		grow, rolled, rolling = Roll.phase(Roll.duration(timing) - 0.3, timing)
		T.expect(grow > 0 and grow < 1 and rolled == 40 and not rolling).toBe(true)
		grow, rolled, rolling = Roll.phase(Roll.duration(timing) + 1, timing)
		T.expect(grow == 0 and rolled == 40 and not rolling).toBe(true)
	end)
	T.it("never rolls backwards or past the end", function()
		local last = 0
		for since = 0, 4, 0.01 do
			local _, rolled = Roll.phase(since, timing)
			T.expect(rolled >= last and rolled <= 40).toBe(true)
			last = rolled
		end
	end)
	T.it("grows from the start size to the full size", function()
		T.expect(Roll.size(0, 11)).toBe(Roll.START_SIZE)
		T.expect(Roll.size(1, 11)).toBe(11)
		T.expect(Roll.size(2, 11)).toBe(11)
	end)
	T.it("turns once around after rolling its own circumference", function()
		T.expect(Roll.spin(math.pi * 10, 10)).toBeNear(2 * math.pi, 1e-9)
	end)
	T.it("swells out of the tummy and ends up resting on the ground", function()
		T.expect(Roll.centerHeight(0, 11, 3.5)).toBe(3.5)
		T.expect(Roll.centerHeight(1, 11, 3.5)).toBe(5.5)
	end)
end)
