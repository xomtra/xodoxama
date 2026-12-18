--!strict
-- Pure argument validators for RemoteEvents (no Roblox services, so they run under Lune in tests).
-- Anything a client sends is untrusted: wrong types, NaN, infinities, huge tables and duplicates are
-- rejected. See docs/remotes.md for the authorization matrix.
local Validate = {}

function Validate.isSlot(value: any, maxSlot: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= 1 and value <= maxSlot
end

function Validate.isKey(value: any, lookup: { [string]: any }): boolean
	return type(value) == "string" and #value <= 32 and lookup[value] ~= nil
end

-- A list of distinct slots whose length matches the team size of the arena mode.
function Validate.isTeamRequest(
	mode: any,
	slots: any,
	teamSize: { [string]: number },
	maxSlot: number
): boolean
	if not Validate.isKey(mode, teamSize) or type(slots) ~= "table" then
		return false
	end
	local count = 0
	for key in slots do
		count += 1
		if type(key) ~= "number" or count > maxSlot then
			return false
		end
	end
	if count ~= teamSize[mode] or #slots ~= count then
		return false
	end
	local seen = {}
	for _, slot in slots do
		if not Validate.isSlot(slot, maxSlot) or seen[slot] then
			return false
		end
		seen[slot] = true
	end
	return true
end

return Validate
