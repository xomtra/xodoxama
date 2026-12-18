--!strict
-- The only way the client talks to the server. Every RemoteEvent goes through a validator and a
-- rate limit; anything that fails is dropped (fail-closed). Each remote is a row in the
-- authorization matrix (MOST ch. 7).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Validate = require("./Validate")

local Net = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage

type Validator = (...any) -> boolean
type Handler = (Player, ...any) -> ()

local lastCall: { [Player]: { [string]: number } } = {}

function Net.on(name: string, minIntervalSeconds: number, validate: Validator, handler: Handler)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	remote.OnServerEvent:Connect(function(player: Player, ...)
		local now = os.clock()
		local perPlayer = lastCall[player] or {}
		lastCall[player] = perPlayer
		if perPlayer[name] and now - perPlayer[name] < minIntervalSeconds then
			return
		end
		perPlayer[name] = now
		local ok, valid = pcall(validate, ...)
		if not ok or valid ~= true then
			return
		end
		handler(player, ...)
	end)
	return remote
end

function Net.event(name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

function Net.forget(player: Player)
	lastCall[player] = nil
end

-- Validators for common argument shapes (pure, tested in tests/Validate.spec.luau).
Net.isSlot = Validate.isSlot
Net.isKey = Validate.isKey
Net.isTeamRequest = Validate.isTeamRequest

return Net
