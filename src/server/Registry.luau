--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lifecycle = require(ReplicatedStorage.Lifecycle)

local services: { Lifecycle.System } = {
	require(script.Parent.Services.DataService),
	require(script.Parent.Services.PurchaseService),
	require(script.Parent.Services.GameService),
	require(script.Parent.Services.FlightService),
	require(script.Parent.Services.FxService),
	require(script.Parent.Services.PlaygroundService),
	require(script.Parent.Services.NpcService),
	require(script.Parent.Services.AnimalService),
	require(script.Parent.Services.CityFolkService),
	require(script.Parent.Services.StreetPropService),
	require(script.Parent.Services.ProgressService),
	require(script.Parent.Services.CombatService),
	require(script.Parent.Services.EventService),
	require(script.Parent.Services.GadgetService),
	require(script.Parent.Services.VehicleService),
	require(script.Parent.Services.TrafficService),
	require(script.Parent.Services.MarinaService),
	require(script.Parent.Services.LawService),
	require(script.Parent.Services.RescueService),
	require(script.Parent.Services.MultiplayerService),
	require(script.Parent.Services.ComponentService),
}

return services
