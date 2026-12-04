--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Events = require(ReplicatedStorage.Config.Events)
local Progress = require(ReplicatedStorage.Config.Progress)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Tools = require(ReplicatedStorage.Sandbox.Tools)

local Unlocks = {}

local names: { [string]: { [string]: string } } = { Title = {}, Skin = {}, Event = {} }
for _, title in Progress.Titles do
	names.Title[title.Key] = title.Name
end
for _, skin in Progress.Skins do
	names.Skin[skin.Key] = skin.Name
end
for key, event in Events.ByKey do
	names.Event[key] = event.Name
end

function Unlocks.Name(kind: "Title" | "Skin" | "Event", key: string): string
	return names[kind][key] or key
end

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
		return `Title: {Unlocks.Name("Title", reward.Title)}`
	elseif reward and reward.Skin then
		return `Skin: {Unlocks.Name("Skin", reward.Skin)}`
	elseif reward and reward.Event then
		return `Event: {Unlocks.Name("Event", reward.Event)}`
	end
	return "Milestone"
end

return Unlocks
