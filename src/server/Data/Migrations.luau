--!strict
-- Forward-only migrations of the player profile (MOST ch. 9).
-- Each entry migrates from version N-1 to N. Never edit or remove a released migration.
local Migrations = {}

Migrations.CURRENT_VERSION = 1

local steps: { [number]: (any) -> any } = {
	-- [2] = function(old) ... return new end,
}

function Migrations.default(startingCoins: number): any
	return {
		schemaVersion = Migrations.CURRENT_VERSION,
		coins = startingCoins,
		monsters = {},
		stats = { hatched = 0, wins = 0, losses = 0 },
	}
end

export type Result = "ok" | "newer_than_code" | "invalid"

-- Returns the migrated profile, or a refusal. Data written by a newer server version is never
-- loaded by older code, otherwise an old server could overwrite newer data.
function Migrations.migrate(data: any): (Result, any)
	if type(data) ~= "table" or type(data.schemaVersion) ~= "number" then
		return "invalid", nil
	end
	if data.schemaVersion > Migrations.CURRENT_VERSION then
		return "newer_than_code", nil
	end
	local current = data
	for version = current.schemaVersion + 1, Migrations.CURRENT_VERSION do
		local step = steps[version]
		assert(step, `missing migration to version {version}`)
		current = step(current)
		current.schemaVersion = version
	end
	return "ok", current
end

return Migrations
