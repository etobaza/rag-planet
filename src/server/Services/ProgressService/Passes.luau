--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Store = require(ReplicatedStorage.Config.Store)
local Loadout = require(script.Parent.Loadout)
local Settings = require(script.Parent.Settings)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Passes = {}

local attempts = 3
local retrySeconds = 2
local keyById: { [number]: string } = {}
for key, id in Store.Setup.Passes do
	if id > 0 then
		keyById[id] = key
	end
end

function Passes.Apply(context: Context, player: Player)
	local session = context.Sessions[player]
	local data = context.Services.DataService:GetData(player)
	if not session or not data then
		return
	end
	local owned: Types.Set = table.clone(session.Owned)
	for key in data.Gifting.Passes do
		owned[key] = true
	end
	if GameConfig.UnlockAll then
		for _, pass in Store.Passes do
			owned[pass.Key] = true
		end
	end
	session.Passes = Ladder.Expand(owned)
	session.Perks = Ladder.Perks(session.Passes)
	player:SetAttribute("Passes", Ladder.Mask(session.Passes))
	Settings.Gold(context, player)
	Loadout.Changed(context, player)
end

function Passes.Load(context: Context, player: Player)
	local session = context.Sessions[player]
	if not session then
		return
	end
	local pending = table.clone(keyById)
	for attempt = 1, attempts do
		for id, key in pending do
			local ok, owns =
				pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
			if ok then
				pending[id] = nil
				if owns then
					session.Owned[key] = true
				end
			end
		end
		if context.Sessions[player] ~= session then
			return
		end
		Passes.Apply(context, player)
		if next(pending) == nil then
			return
		end
		task.wait(retrySeconds * attempt)
	end
end

function Passes.Bought(context: Context, player: Player, id: number, purchased: boolean)
	local key = keyById[id]
	local session = context.Sessions[player]
	if not purchased or not key or not session then
		return
	end
	session.Owned[key] = true
	Passes.Apply(context, player)
end

function Passes.Ids(): { [number]: string }
	return keyById
end

return Passes
