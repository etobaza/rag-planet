--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Ladder = require(ReplicatedStorage.Progress.Ladder)

return function(): () -> Ladder.Set
	local passes = Vide.source({} :: Ladder.Set)
	local player = Players.LocalPlayer
	if player then
		local function read()
			local mask = player:GetAttribute("Passes")
			passes(Ladder.Unmask(if type(mask) == "number" then mask else 0))
		end
		read()
		Vide.cleanup(player:GetAttributeChangedSignal("Passes"):Connect(read))
	end
	return passes
end
