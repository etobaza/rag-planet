--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Progress = require(ReplicatedStorage.Config.Progress)
local FeatLadder = require(ReplicatedStorage.Progress.FeatLadder)
local Flight = require(ReplicatedStorage.World.Flight)
local Types = require(script.Parent.Types)

export type State = {
	Ladder: FeatLadder.State,
	Sink: FeatLadder.Sink,
}

local rules = Progress.FeatRules

local Feats = {}

local function surface(pilot: Types.Pilot, altitude: number): number
	local floor = Flight.Floor(pilot.State)
	if floor <= Planet.SeaFloor then
		local height = altitude - Planet.SeaLevel
		return if height >= -rules.LowDepth and height <= rules.LowHeight
			then FeatLadder.Sea
			else FeatLadder.None
	end
	return if altitude - floor <= rules.LowHeight then FeatLadder.Ground else FeatLadder.None
end

function Feats.New(services: { [string]: any }): State
	return {
		Ladder = FeatLadder.New(),
		Sink = {
			Feat = function(player: Player, name: string, chain: number)
				services.ProgressService:Feat(player, name, chain)
			end,
			Record = function(player: Player, stunt: string, value: number)
				services.ProgressService:Stunt(player, stunt, value)
			end,
		},
	}
end

function Feats.Step(player: Player, pilot: Types.Pilot, dt: number)
	local feats: State = pilot.Feats
	local velocity = pilot.State.Velocity
	local altitude = pilot.State.Altitude
	local power = pilot.Power
	local cap = Flight.DashSpeed(altitude, power) * rules.SpeedSlack + rules.SpeedMargin
	local speed = math.min(velocity.Magnitude, cap)
	local low = if altitude < rules.LowCeiling and speed >= rules.LowSpeed
		then surface(pilot, altitude)
		else FeatLadder.None
	FeatLadder.Step(
		feats.Ladder,
		feats.Sink,
		player,
		os.clock(),
		dt,
		speed / Flight.Mach,
		power,
		low,
		altitude,
		math.min(-velocity.Y, speed)
	)
end

function Feats.Smash(player: Player, pilot: Types.Pilot, crushed: number)
	local feats: State = pilot.Feats
	FeatLadder.Smash(feats.Ladder, feats.Sink, player, os.clock(), crushed)
end

function Feats.Landed(player: Player, pilot: Types.Pilot, speed: number)
	local feats: State = pilot.Feats
	FeatLadder.Land(feats.Ladder, feats.Sink, player, os.clock(), speed)
end

return Feats
