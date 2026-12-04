--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Types = require(script.Parent.Types)

local Travel = {}

local results = Multiplayer.Results
local failures: { [Enum.TeleportResult]: number } = {
	[Enum.TeleportResult.GameFull] = results.Full,
	[Enum.TeleportResult.GameNotFound] = results.NotFound,
	[Enum.TeleportResult.GameEnded] = results.NotFound,
	[Enum.TeleportResult.Unauthorized] = results.NotFound,
	[Enum.TeleportResult.Flooded] = results.Flooded,
}

local function attempt(travel: Types.Travel, player: Player, trip: Types.Trip)
	local ok, problem = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, trip.Options)
	end)
	if not ok and travel.Trips[player] == trip then
		warn(`[MultiplayerService] Teleport failed: {problem}`)
		Travel.Failed(travel, player, Enum.TeleportResult.Failure)
	end
end

function Travel.Busy(travel: Types.Travel, player: Player): boolean
	local trip = travel.Trips[player]
	return trip ~= nil and os.clock() < trip.Until
end

function Travel.Start(travel: Types.Travel, player: Player, options: TeleportOptions)
	local trip: Types.Trip = { Options = options, Tries = 1, Until = os.clock() + Multiplayer.TravelSeconds }
	travel.Trips[player] = trip
	task.spawn(attempt, travel, player, trip)
end

function Travel.Failed(travel: Types.Travel, player: Player, result: Enum.TeleportResult)
	local trip = travel.Trips[player]
	if not trip then
		return
	end
	local flooded = result == Enum.TeleportResult.Flooded
	if (result ~= Enum.TeleportResult.Failure and not flooded) or trip.Tries >= Multiplayer.TeleportTries then
		travel.Trips[player] = nil
		travel.Notify(player, failures[result] or results.Failed)
		return
	end
	trip.Tries += 1
	trip.Until = os.clock() + Multiplayer.TravelSeconds
	task.delay(if flooded then Multiplayer.FloodSeconds else Multiplayer.RetrySeconds, function()
		if travel.Trips[player] == trip and player.Parent then
			attempt(travel, player, trip)
		end
	end)
end

function Travel.Forget(travel: Types.Travel, player: Player)
	travel.Trips[player] = nil
end

return Travel
