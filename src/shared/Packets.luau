--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packet = require(ReplicatedStorage.Packages.Packet)

local Packets = {
	Ping = Packet("Ping"):Response(Packet.NumberF64),
	FlightInput = Packet("FlightInput", Packet.Vector3F32, Packet.Boolean8, Packet.Boolean8),
	FlightAction = Packet("FlightAction", Packet.NumberU8),
	DistrictSync = Packet("DistrictSync", Packet.NumberU8),
	ShockFront = Packet("ShockFront", Packet.NumberU8, Packet.Vector3F32, Packet.NumberF32),
	NearbyPilot = Packet(
		"NearbyPilot",
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.Vector3F32,
		Packet.NumberF32
	),
	FlightState = Packet(
		"FlightState",
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.NumberF64,
		Packet.Vector3F32,
		Packet.NumberF32,
		Packet.NumberU8,
		Packet.NumberF64,
		Packet.NumberF32
	),
	CityImpacts = Packet(
		"CityImpacts",
		Packet.NumberU8,
		Packet.NumberF64,
		Packet.BufferLong,
		Packet.Boolean8
	),
}

return Packets
