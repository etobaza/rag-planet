--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Store = require(ReplicatedStorage.Config.Store)

export type Grant = (player: Player, services: { [string]: any }) -> boolean

local Products: { [number]: Grant } = {}

for id, name in Store.NameById do
	Products[id] = function(player: Player, services: { [string]: any }): boolean
		return services.ProgressService:Grant(player, name)
	end
end

return Products
