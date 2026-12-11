--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lifecycle = require(ReplicatedStorage.Lifecycle)

local controllers: { Lifecycle.System } = {
	require(script.Parent.Controllers.DataController),
	require(script.Parent.Controllers.AppController),
	require(script.Parent.Controllers.FlightController),
	require(script.Parent.Controllers.AudioController),
	require(script.Parent.Controllers.FxController),
	require(script.Parent.Controllers.GadgetController),
	require(script.Parent.Controllers.NpcController),
	require(script.Parent.Controllers.AnimalController),
	require(script.Parent.Controllers.CityFolkController),
	require(script.Parent.Controllers.SandboxController),
	require(script.Parent.Controllers.PlaygroundController),
	require(script.Parent.Controllers.VehicleController),
	require(script.Parent.Controllers.TrafficController),
	require(script.Parent.Controllers.LawController),
	require(script.Parent.Controllers.RescueController),
	require(script.Parent.Controllers.EventController),
	require(script.Parent.Controllers.AmbienceController),
	require(script.Parent.Controllers.TalkController),
	require(script.Parent.Controllers.UIController),
	require(script.Parent.Controllers.ComponentController),
}

return controllers
