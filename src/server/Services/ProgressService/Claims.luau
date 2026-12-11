--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Calendar = require(ReplicatedStorage.Progress.Calendar)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Progress = require(ReplicatedStorage.Config.Progress)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Loadout = require(script.Parent.Loadout)
local Rewards = require(script.Parent.Rewards)
local Session = require(script.Parent.Session)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Handler = (context: Context, player: Player, value: number) -> number

local results = Progress.Results
local cheapEvents: { string } = {}
for _, event in Progress.Events do
	if event.Tier == 1 then
		table.insert(cheapEvents, event.Key)
	end
end

local function data(context: Context, player: Player): any
	return context.Services.DataService:GetData(player)
end

local function index(value: number, max: number): number?
	return if value % 1 == 0 and value >= 1 and value <= max then value else nil
end

local function claimDaily(context: Context, player: Player, value: number): number
	local tier = index(value, Daily.Tiers)
	local saved = data(context, player)
	if not tier then
		return results.Invalid
	end
	local tests = saved.Daily
	local test = Daily.ById[tests.Ids[tier]]
	if not test then
		return results.Invalid
	elseif tests.Claimed[tier] then
		return results.Claimed
	elseif (tests.Progress[tier] or 0) < test.Goal then
		return results.NotYet
	end
	context.Services.DataService:Set(player, { "Daily", "Claimed", tier } :: Types.Path, true)
	local reward: Progress.Reward = { Kos = Progress.TestRewards[tier] }
	if tier == Daily.Tiers and Daily.HardBonus(tests.Day) then
		reward.Event, reward.Count = cheapEvents[tests.Day % #cheapEvents + 1], 1
	end
	Rewards.Apply(context, player, reward)
	return results.Ok
end

local function claimCalendar(context: Context, player: Player, _value: number): number
	local calendar = data(context, player).Calendar
	local day = Daily.Day(os.time())
	if not Calendar.Ready(calendar.Last, day) then
		return results.Claimed
	end
	local streak = Calendar.Streak(calendar.Streak, calendar.Last, day)
	local reward = Calendar.Resolve(Calendar.Reward(calendar.Days), Rewards.Owner(context, player))
	reward.Kos = (reward.Kos or 0) + Calendar.Bonus(streak)
	context.Services.DataService
		:GetReplica(player)
		:SetValues({ "Calendar" }, { Days = calendar.Days + 1, Last = day, Streak = streak })
	Rewards.Apply(context, player, reward)
	return results.Ok
end

local function claimGift(context: Context, player: Player, value: number): number
	local slot = index(value, #Progress.Gifts)
	if not slot then
		return results.Invalid
	end
	Session.Fold(context, player)
	local gifts = data(context, player).Gifts
	if gifts.Claimed[slot] then
		return results.Claimed
	elseif not Daily.GiftReady(gifts.Seconds, slot) then
		return results.NotYet
	end
	context.Services.DataService:Set(player, { "Gifts", "Claimed", slot } :: Types.Path, true)
	Rewards.Apply(context, player, Progress.Gifts[slot].Reward)
	return results.Ok
end

local function reroll(context: Context, player: Player, value: number): number
	local tier = index(value, Daily.Tiers)
	if not tier then
		return results.Invalid
	end
	local tests = data(context, player).Daily
	if tests.Claimed[tier] then
		return results.Claimed
	elseif tests.Rerolls >= Progress.RerollsPerDay then
		return results.NoRerolls
	end
	local id = Daily.Reroll(tests.Day, tier, tests.Ids[tier], function(key: string): boolean
		return Loadout.Permanent(context, player, key)
	end)
	if not id then
		return results.Invalid
	end
	local dataService = context.Services.DataService
	dataService:Set(player, { "Daily", "Ids", tier } :: Types.Path, id)
	dataService:Set(player, { "Daily", "Progress", tier } :: Types.Path, 0)
	dataService:Set(player, { "Daily", "Rerolls" }, tests.Rerolls + 1)
	return results.Ok
end

local function group(context: Context, player: Player, _value: number): number
	if Progress.GroupId <= 0 then
		return results.NoGroup
	elseif data(context, player).Gifts.Group then
		return results.Claimed
	end
	local ok, member = pcall(player.IsInGroupAsync, player, Progress.GroupId)
	local saved = data(context, player)
	if not saved then
		return results.Loading
	elseif not ok or not member then
		return results.NotInGroup
	elseif saved.Gifts.Group then
		return results.Claimed
	end
	context.Services.DataService:Set(player, { "Gifts", "Group" }, true)
	if Loadout.Permanent(context, player, "Bat") then
		Rewards.Apply(context, player, { Any = 2 })
	else
		Rewards.Unlock(context, player, "Bat")
	end
	return results.Ok
end

local function step(context: Context, player: Player, value: number): number
	local onboarding = data(context, player).Onboarding
	if value ~= onboarding.Step + 1 or value > Progress.OnboardingSteps then
		return results.Invalid
	end
	context.Services.DataService:Set(player, { "Onboarding", "Step" }, value)
	return results.Ok
end

local function seen(context: Context, player: Player, value: number): number
	local tool = Tools.Get(value)
	if not tool or not data(context, player).Tools.Fresh[tool.Key] then
		return results.Invalid
	end
	context.Services.DataService:Set(player, { "Tools", "Fresh", tool.Key }, nil)
	return results.Ok
end

local function giftTo(context: Context, player: Player, value: number): number
	local session = context.Sessions[player]
	if value == 0 then
		session.GiftTo = 0
		return results.Ok
	end
	local target = Players:GetPlayerByUserId(value)
	if target == player then
		return results.Self
	elseif not target or not context.Services.DataService:GetData(target) then
		return results.Offline
	end
	session.GiftTo, session.GiftAt = value, os.clock()
	return results.Ok
end

local function trialPick(context: Context, player: Player, value: number): number
	local tool = Tools.Get(value)
	if not tool or Loadout.Permanent(context, player, tool.Key) then
		return results.Invalid
	end
	context.Sessions[player].TrialPick = tool.Key
	return results.Ok
end

local actions = Progress.Actions
local handlers: { [number]: Handler } = {
	[actions.Daily] = claimDaily,
	[actions.Calendar] = claimCalendar,
	[actions.Gift] = claimGift,
	[actions.Reroll] = reroll,
	[actions.Group] = group,
	[actions.Step] = step,
	[actions.Seen] = seen,
	[actions.GiftTo] = giftTo,
	[actions.TrialPick] = trialPick,
}

local Claims = {}

function Claims.Handle(context: Context, player: Player, action: number, value: number): number
	local handler = handlers[action]
	if not handler or type(value) ~= "number" or value ~= value or math.abs(value) > 2 ^ 53 then
		return results.Invalid
	end
	if not data(context, player) or not context.Sessions[player] then
		return results.Loading
	end
	Session.Roll(context, player)
	return handler(context, player, value)
end

return Claims
