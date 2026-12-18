--!strict
-- Player profile storage with a simple session lock, so two servers never write the same profile.
-- Data is keyed only by UserId ("Player_<UserId>") so Roblox RTBF deletion templates can match it (ADR-001).
-- Choosing a library (e.g. ProfileStore) instead of this module is an R2 decision (MOST 14.3).
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.Game)
local Migrations = require("./Migrations")

local STORE_NAME = "PlayerProfiles_v1"
local LOCK_TIMEOUT_SECONDS = 30 * 60

-- GetDataStore itself throws in an unpublished Studio place; load() then reports the error (or, in
-- Studio only, falls back to a temporary profile).
local storeOk, storeOrError = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
local function getStore(): DataStore
	if not storeOk then
		error(storeOrError)
	end
	return storeOrError
end
local sessionId = game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false)

local PlayerData = {}

local profiles: { [number]: any } = {}
-- Studio without "Enable Studio Access to API Services": play with a fresh in-memory profile that is
-- never saved, so local tests with kids work without touching any DataStore. Never used in live servers.
local memoryOnly: { [number]: boolean } = {}

local function keyFor(userId: number): string
	return `Player_{userId}`
end

export type LoadResult = "ok" | "locked" | "newer_than_code" | "invalid" | "error"

function PlayerData.load(userId: number): (LoadResult, any)
	local outcome: LoadResult = "error"
	local loaded = nil
	local ok, err = pcall(function()
		getStore():UpdateAsync(keyFor(userId), function(record)
			record = record or { lock = nil, data = Migrations.default(GameConfig.STARTING_COINS) }
			local lock = record.lock
			if lock and lock.session ~= sessionId and os.time() - lock.at < LOCK_TIMEOUT_SECONDS then
				outcome = "locked"
				return nil -- abort write
			end
			local result, data = Migrations.migrate(record.data)
			if result ~= "ok" then
				outcome = result
				return nil
			end
			record.data = data
			record.lock = { session = sessionId, at = os.time() }
			outcome = "ok"
			loaded = data
			return record
		end)
	end)
	if not ok then
		if RunService:IsStudio() then
			warn(
				`PlayerData: DataStore unavailable in Studio ({err}). Using a temporary profile that is not saved.`
			)
			local data = Migrations.default(GameConfig.STARTING_COINS)
			profiles[userId] = data
			memoryOnly[userId] = true
			return "ok", data
		end
		warn(`PlayerData.load failed for {userId}: {err}`)
		return "error", nil
	end
	if outcome == "ok" then
		profiles[userId] = loaded
	end
	return outcome, loaded
end

function PlayerData.get(userId: number): any
	return profiles[userId]
end

-- Saves only while we still hold the lock. release=true frees the lock (player left / shutdown).
function PlayerData.save(userId: number, release: boolean): boolean
	local profile = profiles[userId]
	if not profile then
		return false
	end
	if memoryOnly[userId] then
		if release then
			profiles[userId] = nil
			memoryOnly[userId] = nil
		end
		return true
	end
	local ok, err = pcall(function()
		getStore():UpdateAsync(keyFor(userId), function(record)
			if not record or not record.lock or record.lock.session ~= sessionId then
				return nil -- someone else owns the profile now; never overwrite
			end
			record.data = profile
			record.lock = if release then nil else { session = sessionId, at = os.time() }
			return record
		end)
	end)
	if not ok then
		warn(`PlayerData.save failed for {userId}: {err}`)
	end
	if release then
		profiles[userId] = nil
	end
	return ok
end

return PlayerData
