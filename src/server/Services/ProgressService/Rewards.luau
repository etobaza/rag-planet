--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Calendar = require(ReplicatedStorage.Progress.Calendar)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Progress = require(ReplicatedStorage.Config.Progress)
local Loadout = require(script.Parent.Loadout)
local Session = require(script.Parent.Session)
local Settings = require(script.Parent.Settings)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Rewards = {}

function Rewards.Unlock(context: Context, player: Player, key: string)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data or data.Tools.Owned[key] then
		return
	end
	dataService:Set(player, { "Tools", "Owned", key }, true)
	dataService:Set(player, { "Tools", "Fresh", key }, true)
	Loadout.Add(context, player, key)
end

function Rewards.Charge(context: Context, player: Player, event: string, count: number)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data or not Progress.EventByKey[event] or count <= 0 then
		return
	end
	dataService:Set(player, { "Events", "Charges", event }, (data.Events.Charges[event] or 0) + count)
end

local function grantMilestone(context: Context, player: Player, index: number)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	local milestone = Progress.Milestones[index]
	local key = tostring(milestone.Kos)
	if not data or data.Milestones[key] then
		return
	end
	dataService:Set(player, { "Milestones", key }, true)
	Rewards.Apply(context, player, milestone.Reward)
end

function Rewards.AddKos(context: Context, player: Player, amount: number)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data or amount <= 0 or amount % 1 ~= 0 then
		return
	end
	local old = data.Kos
	dataService:Set(player, { "Kos" }, old + amount)
	for _, row in Ladder.Crossed(old, old + amount) do
		if row.Tool then
			Rewards.Unlock(context, player, row.Tool)
		elseif row.Milestone then
			grantMilestone(context, player, row.Milestone)
		end
	end
end

function Rewards.Reconcile(context: Context, player: Player)
	local data = context.Services.DataService:GetData(player)
	if not data then
		return
	end
	for _, row in Ladder.Crossed(-1, data.Kos) do
		if row.Tool and not data.Tools.Owned[row.Tool] then
			context.Services.DataService:Set(player, { "Tools", "Owned", row.Tool }, true)
		elseif row.Milestone then
			grantMilestone(context, player, row.Milestone)
		end
	end
end

local function trialKey(context: Context, player: Player, band: { number }): string?
	return Ladder.Strongest(band, function(key: string): boolean
		return Loadout.Permanent(context, player, key)
	end)
end

local function grantTrial(context: Context, player: Player, reward: Progress.Reward): boolean
	local band = reward.TrialBand
	local key = if band then trialKey(context, player, band) else reward.Tool
	if band and not key then
		return false
	end
	Session.Trial(context, player, key, reward.Trial or 0)
	return true
end

local function grantStrongEvent(context: Context, player: Player): boolean
	local session = context.Sessions[player]
	if not session or session.Perks.Events then
		return false
	end
	Rewards.Charge(context, player, Daily.Strong(Daily.Day(os.time())), 1)
	return true
end

local function grantCosmetics(context: Context, player: Player, reward: Progress.Reward)
	local dataService = context.Services.DataService
	if reward.Title then
		dataService:Set(player, { "Cosmetics", "Titles", reward.Title }, true)
		Settings.Earned(context, player, reward.Title)
	end
	if reward.Skin then
		dataService:Set(player, { "Cosmetics", "Skins", reward.Skin }, true)
	end
end

function Rewards.Owner(context: Context, player: Player): Calendar.Owner
	local dataService = context.Services.DataService
	return {
		Tool = function(key: string): boolean
			return Loadout.Permanent(context, player, key)
		end,
		Title = function(key: string): boolean
			local data = dataService:GetData(player)
			return data ~= nil and data.Cosmetics.Titles[key] == true
		end,
		Skin = function(key: string): boolean
			local data = dataService:GetData(player)
			return data ~= nil and data.Cosmetics.Skins[key] == true
		end,
		Unlimited = function(event: string): boolean
			local session = context.Sessions[player]
			return session ~= nil and Ladder.Unlimited(session.Perks, event)
		end,
	}
end

function Rewards.Apply(context: Context, player: Player, reward: Progress.Reward)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data then
		return
	end
	grantCosmetics(context, player, reward)
	if reward.Event then
		Rewards.Charge(context, player, reward.Event, reward.Count or 1)
	end
	if reward.Any then
		dataService:Set(player, { "Events", "Any" }, data.Events.Any + reward.Any)
	end
	if reward.Tool and not reward.Trial then
		Rewards.Unlock(context, player, reward.Tool)
	end
	local fallback = false
	if reward.Trial then
		fallback = not grantTrial(context, player, reward)
	end
	if reward.StrongEvent then
		fallback = fallback or not grantStrongEvent(context, player)
	end
	if reward.TrialAll then
		Session.Trial(context, player, nil, reward.TrialAll)
	end
	local kos = (reward.Kos or 0) + if fallback then reward.Fallback or 0 else 0
	if kos > 0 then
		Rewards.AddKos(context, player, kos)
	end
end

return Rewards
