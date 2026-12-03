--!strict

local Flight = require(game:GetService("ReplicatedStorage").World.Flight)
local Focus = require(script.Parent.Focus)

export type Pilot = {
	State: Flight.State,
	Input: Vector3,
	Boost: boolean,
	BoostTime: number,
	ManualTumble: boolean,
	Recover: boolean,
	Course: number,
	LastInput: number,
	Ready: boolean,
	ShockAt: number,
	Walking: boolean,
	Focus: Focus.State,
}

return {}
