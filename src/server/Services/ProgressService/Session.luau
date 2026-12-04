--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Daily = require(ReplicatedStorage.Progress.Daily)
local Progress = require(ReplicatedStorage.Config.Progress)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Loadout = require(script.Parent.Loadout)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Session = {}

function Session.New(player: Player): Types.Session
	return {
		Player = player,
		Owned = {},
		Passes = {},
		Perks = {},
		Folded = os.clock(),
		Pending = 0,
		Flushing = false,
		Expiry = nil,
		GiftTo = 0,
		GiftAt = 0,
		TrialPick = nil,
		EventAt = -math.huge,
		Pushed = {},
		PushAt = os.clock() + Progress.Boards.Push * (0.5 + math.random() * 0.5),
		DueAt = -math.huge,
		FlingDue = false,
		RecordDue = false,
	}
end

function Session.Roll(context: Context, player: Player)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	local replica = dataService:GetReplica(player)
	if not data or not replica then
		return
	end
	local now = os.time()
	local day = Daily.Day(now)
	if data.Daily.Day ~= day then
		replica:SetValues({ "Daily" }, {
			Day = day,
			Ids = Daily.Roll(day, function(key: string): boolean
				return Loadout.Permanent(context, player, key)
			end),
			Progress = { 0, 0, 0 },
			Claimed = { false, false, false },
			Rerolls = 0,
		})
	end
	if data.Gifts.Day ~= day then
		replica:SetValues(
			{ "Gifts" },
			{ Day = day, Seconds = 0, Claimed = { false, false, false, false, false } }
		)
	end
	if data.Ads.Day ~= day then
		replica:SetValues({ "Ads" }, { Day = day, Trials = 0, Events = 0 })
	end
	local week = Daily.Week(now)
	if data.Stunts.Week ~= week then
		replica:SetValues({ "Stunts" }, { Week = week, WeekFling = 0 })
	end
end

local function burn(context: Context, player: Player, elapsed: number): boolean
	local dataService = context.Services.DataService
	local tools = dataService:GetData(player).Tools
	local expired = false
	for key, left in tools.Trials do
		local remaining = left - elapsed
		expired = expired or remaining <= 0
		dataService:Set(player, { "Tools", "Trials", key }, if remaining > 0 then remaining else nil)
	end
	if tools.AllTrial > 0 then
		local remaining = math.max(tools.AllTrial - elapsed, 0)
		expired = expired or remaining == 0
		dataService:Set(player, { "Tools", "AllTrial" }, remaining)
	end
	return expired
end

local function nextExpiry(context: Context, player: Player): number?
	local tools = context.Services.DataService:GetData(player).Tools
	local soonest: number? = if tools.AllTrial > 0 then tools.AllTrial else nil
	for _, left in tools.Trials do
		if soonest == nil or left < soonest then
			soonest = left
		end
	end
	return soonest
end

function Session.Fold(context: Context, player: Player)
	local session = context.Sessions[player]
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not session or not data then
		return
	end
	Session.Roll(context, player)
	local elapsed = math.floor(math.max(os.clock() - session.Folded, 0))
	session.Folded += elapsed
	if elapsed <= 0 then
		return
	end
	dataService:Set(player, { "Stats", "PlaySeconds" }, data.Stats.PlaySeconds + elapsed)
	dataService:Set(player, { "Gifts", "Seconds" }, data.Gifts.Seconds + elapsed)
	if burn(context, player, elapsed) then
		Loadout.Changed(context, player)
	end
	Session.Schedule(context, player)
end

function Session.Schedule(context: Context, player: Player)
	local session = context.Sessions[player]
	if not session then
		return
	end
	if session.Expiry then
		task.cancel(session.Expiry)
		session.Expiry = nil
	end
	local remaining = nextExpiry(context, player)
	if remaining then
		session.Expiry = task.delay(remaining + 0.1, function()
			session.Expiry = nil
			Session.Fold(context, player)
		end)
	end
end

function Session.Trial(context: Context, player: Player, key: string?, seconds: number)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data or seconds <= 0 then
		return
	end
	Session.Fold(context, player)
	if key then
		dataService:Set(player, { "Tools", "Trials", key }, (data.Tools.Trials[key] or 0) + seconds)
		if Tools.ByKey[key] then
			Loadout.Add(context, player, key)
		end
	else
		dataService:Set(player, { "Tools", "AllTrial" }, data.Tools.AllTrial + seconds)
	end
	Loadout.Changed(context, player)
	Session.Schedule(context, player)
end

function Session.Release(context: Context, player: Player, data: any)
	local session = context.Sessions[player]
	if not session then
		return
	end
	if session.Expiry then
		task.cancel(session.Expiry)
		session.Expiry = nil
	end
	local elapsed = math.max(os.clock() - session.Folded, 0)
	session.Folded = os.clock()
	data.Stats.PlaySeconds = math.round(data.Stats.PlaySeconds + elapsed)
	data.Gifts.Seconds = math.round(data.Gifts.Seconds + elapsed)
	for key, left in data.Tools.Trials do
		data.Tools.Trials[key] = if left - elapsed > 0.05 then math.round(left - elapsed) else nil
	end
	if data.Tools.AllTrial > 0 then
		data.Tools.AllTrial = math.max(math.round(data.Tools.AllTrial - elapsed), 0)
	end
end

return Session
