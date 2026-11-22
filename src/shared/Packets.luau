--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packet = require(ReplicatedStorage.Packages.Packet)

local Packets = {
	Ping = Packet("Ping"):Response(Packet.NumberF64),
}

return Packets
