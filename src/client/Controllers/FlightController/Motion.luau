--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Planet = require(ReplicatedStorage.Config.Planet)

local Motion = {}

local maxLead = 0.5

function Motion.Create()
	return {
		Visual = Flight.Spawn(),
		Velocity = Vector3.zero,
		Direction = Vector3.zero,
		Error = Vector3.zero,
		Power = 0,
		Boost = false,
		Limit = nil :: number?,
		Course = 0,
		Stamp = 0,
		Received = 0,
	}
end

type Track = typeof(Motion.Create())

function Motion.Receive(
	track: Track,
	lat: number,
	lon: number,
	alt: number,
	velocity: Vector3,
	tumble: number,
	course: number,
	stamp: number,
	power: number
)
	if stamp <= track.Stamp then
		return
	end
	local lead = math.clamp(
		math.max(workspace:GetServerTimeNow() - stamp, Players.LocalPlayer:GetNetworkPing()),
		0,
		maxLead
	)
	local target = { Latitude = lat, Longitude = lon, Altitude = alt, Velocity = velocity, Tumble = tumble }
	if tumble <= 0 and (course == 0 or track.Direction.Magnitude > 0.05) then
		local boosting = track.Boost
		local charge = power
		local remaining = lead
		while remaining > 1e-4 do
			local dt = math.min(Planet.PhysicsStep, remaining)
			charge = Flight.Charge(charge, boosting, dt, track.Limit)
			target.Velocity =
				Flight.Brake(target.Altitude, Flight.Thrust(target, track.Direction, charge, dt))
			Flight.Advance(target, target.Velocity, dt)
			remaining -= dt
		end
	else
		Flight.Advance(target, velocity, lead)
	end
	local visual = track.Visual
	if track.Stamp == 0 then
		visual.Latitude, visual.Longitude, visual.Altitude =
			target.Latitude, target.Longitude, target.Altitude
		visual.Velocity = velocity
	end
	local east, north = Geodesy.Relative(
		visual.Latitude,
		visual.Longitude,
		target.Latitude,
		target.Longitude,
		Planet.Radius + visual.Altitude
	)
	track.Error = Vector3.new(east, target.Altitude - visual.Altitude, -north)
	if east * east + north * north > Planet.WrapRadius ^ 2 then
		visual.Latitude, visual.Longitude, visual.Altitude =
			target.Latitude, target.Longitude, target.Altitude
		track.Error = Vector3.zero
	end
	if tumble > 0 and visual.Tumble == 0 then
		visual.Velocity = velocity
	end
	visual.Tumble = tumble
	track.Velocity, track.Course = velocity, course
	track.Received, track.Stamp = os.clock(), stamp
	if course == 0 and tumble <= 0 then
		track.Power = track.Power + (Flight.Charge(power, track.Boost, lead, track.Limit) - track.Power) * 0.5
	else
		track.Power = power
	end
end

function Motion.Step(track: Track, direction: Vector3, boost: boolean, limit: number?, dt: number)
	local visual = track.Visual
	if track.Stamp == 0 or os.clock() - track.Received > 0.8 then
		return
	end
	local manual = visual.Tumble <= 0 and (track.Course == 0 or direction.Magnitude > 0.05)
	track.Direction = direction
	track.Boost, track.Limit = manual and boost and direction.Magnitude > 0.05, limit
	track.Power = Flight.Charge(track.Power, track.Boost, dt, limit)
	if manual then
		visual.Velocity = Flight.Brake(visual.Altitude, Flight.Thrust(visual, direction, track.Power, dt))
	else
		visual.Velocity = visual.Velocity:Lerp(track.Velocity, 1 - math.exp(-dt * 18))
	end
	local correction = track.Error * (1 - math.exp(-dt * 7))
	track.Error -= correction
	if dt > 0 then
		Flight.Advance(visual, visual.Velocity + correction / dt, dt)
	end
end

return Motion
