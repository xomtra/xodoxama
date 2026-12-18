local T = require("./TestKit")
local Battle = require("../src/shared/Logic/Battle")
local Monsters = require("../src/shared/Config/Monsters")
local Config = require("../src/shared/Config/Game")

local function run(state)
	while not state.finished do
		Battle.step(state, Config)
	end
	return state
end

T.describe("Battle", function()
	T.it("every monster has positive health and attack", function()
		for _, def in Monsters do
			T.expect(def.maxHealth > 0 and def.attack > 0).toBe(true)
		end
	end)
	T.it("a rare monster beats a common one in a duel", function()
		local s = run(Battle.newState({ "embertail" }, { "pebblo" }, Monsters))
		T.expect(s.winner).toBe("A")
	end)
	T.it("identical teams end in a draw", function()
		local s = run(Battle.newState({ "pebblo" }, { "pebblo" }, Monsters))
		T.expect(s.winner).toBe(nil)
	end)
	T.it("is deterministic", function()
		local a = run(
			Battle.newState(
				{ "embertail", "pebblo", "pebblo" },
				{ "sparkfin", "sparkfin", "sparkfin" },
				Monsters
			)
		)
		local b = run(
			Battle.newState(
				{ "embertail", "pebblo", "pebblo" },
				{ "sparkfin", "sparkfin", "sparkfin" },
				Monsters
			)
		)
		T.expect(a.winner).toBe(b.winner)
		T.expect(a.tick).toBe(b.tick)
	end)
	T.it("well-timed roar decides an even fight", function()
		local s = Battle.newState({ "pebblo" }, { "pebblo" }, Monsters)
		T.expect(Battle.roar(s, "A", Config)).toBe(true)
		run(s)
		T.expect(s.winner).toBe("A")
	end)
	T.it("roar is refused during cooldown and after the end", function()
		local s = Battle.newState({ "pebblo" }, { "pebblo" }, Monsters)
		T.expect(Battle.roar(s, "A", Config)).toBe(true)
		Battle.step(s, Config)
		T.expect(Battle.roar(s, "A", Config)).toBe(false)
		run(s)
		T.expect(Battle.roar(s, "B", Config)).toBe(false)
	end)
	T.it("ends at the tick limit", function()
		local s = run(Battle.newState({ "embertail" }, { "embertail" }, Monsters))
		T.expect(s.tick <= Config.BATTLE_MAX_TICKS).toBe(true)
	end)
	T.it("training: a copy of your own monster is beaten with one Roar, for every monster", function()
		for id in Monsters do
			local s = Battle.newState({ id }, { id }, Monsters)
			T.expect(Battle.roar(s, "A", Config)).toBe(true)
			run(s)
			T.expect(s.winner).toBe("A")
		end
	end)
	T.it("every duel ends within the time limit (60 s)", function()
		for a in Monsters do
			for b in Monsters do
				local s = run(Battle.newState({ a }, { b }, Monsters))
				T.expect(s.tick <= Config.BATTLE_MAX_TICKS).toBe(true)
				T.expect(s.tick * Config.BATTLE_TICK_SECONDS <= 60).toBe(true)
			end
		end
	end)
	T.it("rarer monsters win duels against more common ones", function()
		local order = { "pebblo", "sparkfin", "embertail" }
		for i = 1, #order - 1 do
			local s = run(Battle.newState({ order[i + 1] }, { order[i] }, Monsters))
			T.expect(s.winner).toBe("A")
		end
	end)
end)

return nil
