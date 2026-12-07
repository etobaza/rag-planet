--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.CityFolk)
local Planet = require(ReplicatedStorage.Config.Planet)

return function(player: Player, root: BasePart): boolean
	return player:GetAttribute("Flying") == true
		and (
			root.Position.Y - Planet.RenderHeight > Config.FlyHeight
			or root.AssemblyLinearVelocity.Magnitude > Config.FlySpeed
		)
end
