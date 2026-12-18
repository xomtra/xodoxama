--!strict
-- Minimal describe/it/expect for pure-logic tests under Lune (no Roblox engine, no secrets).
-- Engine tests (DataStore, Remotes) run later with Jest-Lua via Open Cloud Luau Execution.
local TestKit = {}

local failures = 0
local passed = 0
local prefix = ""

function TestKit.describe(name: string, body: () -> ())
	local old = prefix
	prefix = prefix .. name .. " > "
	body()
	prefix = old
end

function TestKit.it(name: string, body: () -> ())
	local ok, err = pcall(body)
	if ok then
		passed += 1
	else
		failures += 1
		print(`FAIL {prefix}{name}\n    {err}`)
	end
end

function TestKit.expect(actual: any)
	return {
		toBe = function(expected: any)
			if actual ~= expected then
				error(`expected {tostring(expected)}, got {tostring(actual)}`, 2)
			end
		end,
		toBeNear = function(expected: number, tolerance: number)
			if math.abs(actual - expected) > tolerance then
				error(`expected {expected} ± {tolerance}, got {actual}`, 2)
			end
		end,
	}
end

function TestKit.summary(): number
	print(`{passed} passed, {failures} failed`)
	return failures
end

return TestKit
