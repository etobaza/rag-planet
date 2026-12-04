--!strict

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Directory = require(ReplicatedStorage.Multiplayer.Directory)
local Requests = require(script.Parent.Parent.Parent.Requests)
local Types = require(script.Parent.Parent.Parent.Types)

export type State = {
	Context: Types.Context,
	Code: () -> string?,
	Flags: () -> number,
	Count: () -> number,
	Region: () -> string,
	Busy: () -> boolean,
	Has: (name: string) -> boolean,
	Run: (action: Requests.MultiplayerAction, flags: number?, code: string?) -> (),
}

local State = {}

local settleSeconds = 5

function State.Attribute(instance: Instance, name: string): () -> any
	local value = Vide.source(instance:GetAttribute(name))
	Vide.cleanup(instance:GetAttributeChangedSignal(name):Connect(function()
		value(instance:GetAttribute(name))
	end))
	return function()
		return value()
	end
end

local function playerCount(): () -> number
	local count = Vide.source(#Players:GetPlayers())
	local function recount()
		count(#Players:GetPlayers())
	end
	Vide.cleanup(Players.PlayerAdded:Connect(recount))
	Vide.cleanup(Players.PlayerRemoving:Connect(function()
		task.defer(recount)
	end))
	return function()
		return count()
	end
end

local function localRegion(): () -> string
	local region = Vide.source("")
	local thread = task.spawn(function()
		local ok, place = pcall(function()
			return LocalizationService:GetCountryRegionForPlayerAsync(Players.LocalPlayer)
		end)
		if ok and type(place) == "string" then
			region(place)
		end
	end)
	Vide.cleanup(function()
		if coroutine.status(thread) == "suspended" then
			task.cancel(thread)
		end
	end)
	return function()
		return region()
	end
end

function State.new(context: Types.Context): State
	local ui = context.Controllers.UIController
	local code = State.Attribute(workspace, "MultiplayerCode")
	local flags = State.Attribute(workspace, "MultiplayerFlags")
	local busy = Vide.source(false)
	local function currentFlags(): number
		local value = flags()
		return if type(value) == "number" then value else 0
	end
	return {
		Context = context,
		Code = function()
			local value = code()
			return if type(value) == "string" then value else nil
		end,
		Flags = currentFlags,
		Count = playerCount(),
		Region = localRegion(),
		Busy = function()
			return busy()
		end,
		Has = function(name: string): boolean
			return Directory.Has(currentFlags(), name)
		end,
		Run = function(action: Requests.MultiplayerAction, chosen: number?, typed: string?)
			if Vide.untrack(busy) then
				return
			end
			busy(true)
			task.spawn(function()
				local ok, text = Requests.Multiplayer(action, chosen, typed)
				ui:Toast(text, if ok then "Good" else "Bad")
				task.delay(if ok then settleSeconds else 0, function()
					busy(false)
				end)
			end)
		end,
	}
end

function State.Seats(count: number): string
	return `{count}/{Multiplayer.MaxPlayers}`
end

return State
