--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Lifecycle = require(ReplicatedStorage.Lifecycle)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)

local GameService: Lifecycle.System = { Name = "GameService" }
local pingLimit = RateLimit.new(5, 1)
local playerRemoving: RBXScriptConnection? = nil

function GameService.Init(_self: Lifecycle.System, _services: { [string]: any }) end

function GameService.Start(_self: Lifecycle.System)
	Packets.Ping.OnServerInvoke = function(player: Player)
		if not pingLimit:Allow(player) then
			return 0
		end
		return workspace:GetServerTimeNow()
	end
	playerRemoving = Players.PlayerRemoving:Connect(function(player: Player)
		pingLimit:Remove(player)
	end)
	print(`[{GameConfig.Name}] At your service, sir.`)
end

function GameService.Destroy(_self: Lifecycle.System)
	Packets.Ping.OnServerInvoke = nil
	if playerRemoving then
		playerRemoving:Disconnect()
		playerRemoving = nil
	end
end

return GameService
