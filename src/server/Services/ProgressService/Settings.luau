--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arms = require(ReplicatedStorage.Sandbox.Arms)
local Progress = require(ReplicatedStorage.Config.Progress)
local Loadout = require(script.Parent.Loadout)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Settings = {}

local function decode(packed: number): Color3
	return Color3.fromRGB(packed // 65536 % 256, packed // 256 % 256, packed % 256)
end

local function encode(color: Color3): number
	return math.round(color.R * 255) * 65536 + math.round(color.G * 255) * 256 + math.round(color.B * 255)
end

local function snap(packed: number, swatches: { Color3 }): number
	local color = decode(packed)
	local best, distance = swatches[1], math.huge
	for _, swatch in swatches do
		local gap = (swatch.R - color.R) ^ 2 + (swatch.G - color.G) ^ 2 + (swatch.B - color.B) ^ 2
		if gap < distance then
			best, distance = swatch, gap
		end
	end
	return encode(best)
end

local function owned(context: Context, player: Player, name: string, value: number): boolean
	if value == 0 then
		return true
	end
	local cosmetics = context.Services.DataService:GetData(player).Cosmetics
	if name == "Title" then
		local title = Progress.Titles[value]
		return title ~= nil and cosmetics.Titles[title.Key] == true
	end
	local skin = Progress.Skins[value]
	return skin ~= nil and cosmetics.Skins[skin.Key] == true
end

local function color(context: Context, player: Player, setting: Progress.Setting, value: number): number
	local session = context.Sessions[player]
	if session.Perks.CustomColors then
		return value
	elseif setting.Name == "GooColor" then
		return snap(value, Progress.GooSwatches)
	elseif setting.Name == "OutfitColor" then
		return snap(value, Progress.OutfitSwatches)
	end
	return value
end

function Settings.Clean(
	context: Context,
	player: Player,
	setting: Progress.Setting,
	value: number
): (number | boolean)?
	if setting.Kind == "Bool" then
		return if value == 1 then true elseif value == 0 then false else nil
	end
	if value ~= value or math.abs(value) == math.huge then
		return nil
	end
	if value % 1 ~= 0 and setting.Kind ~= "Number" then
		return nil
	end
	local clamped = math.clamp(value, setting.Min, setting.Max)
	if setting.Kind == "Number" then
		return math.clamp(math.round(clamped / setting.Step) * setting.Step, setting.Min, setting.Max)
	elseif setting.Kind == "Color" then
		return color(context, player, setting, clamped)
	elseif
		(setting.Name == "Title" or setting.Name == "DummySkin")
		and not owned(context, player, setting.Name, clamped)
	then
		return nil
	elseif
		setting.Name == "ArmedWith"
		and clamped > Arms.ToolOffset
		and not Loadout.Owns(context, player, clamped - Arms.ToolOffset)
	then
		return nil
	end
	return clamped
end

function Settings.Value(context: Context, player: Player, name: string): (number | boolean)?
	local setting = Progress.SettingByName[name]
	local data = context.Services.DataService:GetData(player)
	if not setting then
		return nil
	end
	local saved = data and data.Settings[name]
	if saved == nil then
		return setting.Default
	end
	return saved
end

function Settings.Gold(context: Context, player: Player)
	local session = context.Sessions[player]
	local on = session ~= nil
		and session.Perks.Gold == true
		and Settings.Value(context, player, "GoldTools") == true
	player:SetAttribute("Gold", if on then true else nil)
end

function Settings.Title(context: Context, player: Player)
	local dataService = context.Services.DataService
	local data = dataService:GetData(player)
	if not data then
		return
	end
	local index = data.Settings.Title
	if index == nil then
		for at, title in Progress.Titles do
			if data.Cosmetics.Titles[title.Key] then
				index = at
			end
		end
		if index ~= nil then
			dataService:Set(player, { "Settings", "Title" }, index)
		end
	end
	local title = if type(index) == "number" then Progress.Titles[index] else nil
	player:SetAttribute("Title", if title then title.Name else nil)
end

function Settings.Earned(context: Context, player: Player, key: string)
	local data = context.Services.DataService:GetData(player)
	if not data then
		return
	end
	local current = data.Settings.Title
	for index, title in Progress.Titles do
		if title.Key == key and (type(current) ~= "number" or current < index) then
			context.Services.DataService:Set(player, { "Settings", "Title" }, index)
		end
	end
	Settings.Title(context, player)
end

function Settings.Set(context: Context, player: Player, index: number, value: number)
	local setting = Progress.Settings[index]
	if not setting or not context.Sessions[player] or not context.Services.DataService:GetData(player) then
		return
	end
	local clean = Settings.Clean(context, player, setting, value)
	if clean == nil then
		return
	end
	context.Services.DataService:Set(player, { "Settings", setting.Name }, clean)
	if setting.Name == "GoldTools" then
		Settings.Gold(context, player)
	elseif setting.Name == "Title" then
		Settings.Title(context, player)
	end
end

return Settings
