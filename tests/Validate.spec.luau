-- Negative tests for the RemoteEvent validators (authorization matrix, docs/remotes.md).
local T = require("./TestKit")
local Validate = require("../src/server/Validate")
local Config = require("../src/shared/Config/Game")
local Eggs = require("../src/shared/Config/Eggs")

local MAX = Config.SLOTS_PER_BASE
local SIZES = Config.TEAM_SIZE

T.describe("Validate", function()
	T.it("accepts valid slots and rejects the rest", function()
		T.expect(Validate.isSlot(1, MAX)).toBe(true)
		T.expect(Validate.isSlot(MAX, MAX)).toBe(true)
		for _, bad in { 0, MAX + 1, -1, 1.5, 0 / 0, math.huge, -math.huge, "1", true, {}, nil } do
			T.expect(Validate.isSlot(bad, MAX)).toBe(false)
		end
	end)
	T.it("accepts only known egg ids", function()
		T.expect(Validate.isKey("mud", Eggs)).toBe(true)
		for _, bad in { "golden", "", 1, {}, nil, string.rep("m", 100), "__index" } do
			T.expect(Validate.isKey(bad, Eggs)).toBe(false)
		end
	end)
	T.it("accepts team requests of the right size", function()
		T.expect(Validate.isTeamRequest("duel", { 1 }, SIZES, MAX)).toBe(true)
		T.expect(Validate.isTeamRequest("training", { 8 }, SIZES, MAX)).toBe(true)
		T.expect(Validate.isTeamRequest("squad", { 1, 2, 3 }, SIZES, MAX)).toBe(true)
	end)
	T.it("rejects bad team requests", function()
		local cases = {
			{ "duel", {} },
			{ "duel", { 1, 2 } },
			{ "squad", { 1, 2 } },
			{ "squad", { 1, 1, 2 } }, -- duplicate slot
			{ "squad", { 1, 2, 0 / 0 } },
			{ "duel", { 9 } },
			{ "duel", { x = 1 } },
			{ "duel", { [1] = 1, x = 2 } },
			{ "duel", { [2] = 1 } }, -- sparse
			{ "duel", "1" },
			{ "ranked", { 1 } },
			{ nil, { 1 } },
			{ "duel", nil },
		}
		for _, case in cases do
			T.expect(Validate.isTeamRequest(case[1], case[2], SIZES, MAX)).toBe(false)
		end
	end)
	T.it("rejects huge tables without walking all of them", function()
		local big = {}
		for i = 1, 100000 do
			big[i] = 1
		end
		T.expect(Validate.isTeamRequest("duel", big, SIZES, MAX)).toBe(false)
	end)
end)

return nil
