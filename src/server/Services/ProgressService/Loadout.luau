--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Progress = require(ReplicatedStorage.Config.Progress)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Loadout = {}

local empty: Types.Set = table.freeze({})

function Loadout.OwnsKey(context: Context, player: Player, key: string, family: string): boolean
	if GameConfig.UnlockAll then
		return true
	end
	local data = context.Services.DataService:GetData(player)
	local session = context.Sessions[player]
	if not data or not session then
		return Ladder.Owns(empty, empty, key, family)
	end
	local tools = data.Tools
	return Ladder.Owns(tools.Owned, session.Passes, key, family)
		or Ladder.Trial(tools.Trials, tools.AllTrial, key)
end

function Loadout.Permanent(context: Context, player: Player, key: string): boolean
	local data = context.Services.DataService:GetData(player)
	local session = context.Sessions[player]
	local tool = Tools.ByKey[key]
	if not data or not session then
		return false
	end
	return Ladder.Owns(data.Tools.Owned, session.Passes, key, if tool then tool.Family else "")
end

function Loadout.Owns(context: Context, player: Player, id: number): boolean
	local tool = Tools.Get(id)
	return tool ~= nil and Loadout.OwnsKey(context, player, tool.Key, tool.Family)
end

local function keys(context: Context, player: Player): { string }
	local data = context.Services.DataService:GetData(player)
	local saved = data and data.Tools.Loadout
	if saved and #saved > 0 then
		return saved
	end
	local defaults = { Progress.Always }
	for _, key in Progress.StartLoadout do
		table.insert(defaults, key)
	end
	return defaults
end

function Loadout.Ids(context: Context, player: Player): { number }
	local ids = table.create(Progress.LoadoutSlots, 0)
	local hand = Tools.ByKey[Progress.Always]
	ids[1] = if hand then hand.Id else 0
	local saved = keys(context, player)
	for slot = 2, Progress.LoadoutSlots do
		local tool = Tools.ByKey[saved[slot] or ""]
		if tool and Loadout.OwnsKey(context, player, tool.Key, tool.Family) then
			ids[slot] = tool.Id
		end
	end
	return ids
end

function Loadout.Ensure(context: Context, player: Player)
	local data = context.Services.DataService:GetData(player)
	if not data or #data.Tools.Loadout > 0 then
		return
	end
	local saved = keys(context, player)
	local filled = table.create(Progress.LoadoutSlots, "")
	for slot = 1, Progress.LoadoutSlots do
		filled[slot] = saved[slot] or ""
	end
	context.Services.DataService:Set(player, { "Tools", "Loadout" }, filled)
end

function Loadout.Changed(context: Context, player: Player)
	context.LoadoutChanged:Fire(player, Loadout.Ids(context, player))
end

function Loadout.Add(context: Context, player: Player, key: string): boolean
	local data = context.Services.DataService:GetData(player)
	if not data or not Tools.ByKey[key] then
		return false
	end
	local setting = data.Settings.AutoAdd
	if setting == false then
		return false
	end
	Loadout.Ensure(context, player)
	local saved = data.Tools.Loadout
	if table.find(saved, key) then
		return false
	end
	for slot = 2, Progress.LoadoutSlots do
		local current = saved[slot]
		local tool = Tools.ByKey[current or ""]
		if current == nil or current == "" or not tool then
			context.Services.DataService:Set(player, { "Tools", "Loadout", slot } :: Types.Path, key)
			Loadout.Changed(context, player)
			return true
		end
	end
	return false
end

function Loadout.Save(context: Context, player: Player, slot: number, id: number)
	local tool = Tools.Get(id)
	local data = context.Services.DataService:GetData(player)
	if not (tool or id == 0) or not data or slot < 2 or slot > Progress.LoadoutSlots or slot % 1 ~= 0 then
		return
	end
	Loadout.Ensure(context, player)
	if not tool then
		context.Services.DataService:Set(player, { "Tools", "Loadout", slot } :: Types.Path, "")
		return
	end
	local saved = data.Tools.Loadout
	local moved = false
	for index, key in saved do
		if key == tool.Key and index ~= slot then
			context.Services.DataService:Set(player, { "Tools", "Loadout", index } :: Types.Path, "")
			moved = true
		end
	end
	context.Services.DataService:Set(player, { "Tools", "Loadout", slot } :: Types.Path, tool.Key)
	if data.Tools.Fresh[tool.Key] then
		context.Services.DataService:Set(player, { "Tools", "Fresh", tool.Key }, nil)
	end
	if moved then
		Loadout.Changed(context, player)
	end
end

return Loadout
