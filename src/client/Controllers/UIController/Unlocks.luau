--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Progress = require(ReplicatedStorage.Config.Progress)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Tools = require(ReplicatedStorage.Sandbox.Tools)

local Unlocks = {}

function Unlocks.Goal(row: Ladder.Row?): string
	if not row then
		return "Every unlock earned"
	end
	if row.Tool then
		local tool = Tools.ByKey[row.Tool]
		return if tool then tool.Name else row.Tool
	end
	local milestone = row.Milestone and Progress.Milestones[row.Milestone]
	local reward = milestone and milestone.Reward
	if reward and reward.Title then
		return `Title: {reward.Title}`
	elseif reward and reward.Skin then
		return `Skin: {reward.Skin}`
	elseif reward and reward.Event then
		return `Event: {reward.Event}`
	end
	return "Milestone"
end

return Unlocks
