--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lifecycle = require(ReplicatedStorage.Lifecycle)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)

local SocialService: Lifecycle.System = { Name = "SocialService" }
local pvpLimit = RateLimit.new(2, 2)
local connections: { any } = {}

local function setPvp(player: Player, enabled: boolean)
	if not pvpLimit:Allow(player) or typeof(enabled) ~= "boolean" then
		return
	end
	player:SetAttribute("Pvp", enabled)
end

function SocialService.Init(_self: Lifecycle.System, _registry: { [string]: any }) end

function SocialService.Start(_self: Lifecycle.System)
	table.insert(connections, Packets.SetPvp.OnServerEvent:Connect(setPvp))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			pvpLimit:Remove(player)
		end)
	)
end

function SocialService.Destroy(_self: Lifecycle.System)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

return SocialService
