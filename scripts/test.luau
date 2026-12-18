-- Runs all pure-logic specs under Lune: `lune run scripts/test`
local fs = require("@lune/fs")
local process = require("@lune/process")

local TestKit = require("../tests/TestKit")

for _, name in fs.readDir("tests") do
	if string.match(name, "%.spec%.luau$") then
		print(`# {name}`)
		require(`../tests/{string.gsub(name, "%.luau$", "")}`)
	end
end

process.exit(if TestKit.summary() == 0 then 0 else 1)
