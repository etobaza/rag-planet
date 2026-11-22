--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Flight = require(ReplicatedStorage.World.Flight)
local Planet = require(ReplicatedStorage.Config.Planet)

assert(RunService:IsStudio() and RunService:IsRunning(), "Run in the Studio command bar during Play")

local function percentile(samples: { number }, fraction: number): number
	table.sort(samples)
	return samples[math.ceil(#samples * fraction)]
end

if RunService:IsServer() then
	local Impacts = require(game:GetService("ServerScriptService").Services.FlightService.Impacts)
	local Geodesy = require(ReplicatedStorage.World.Geodesy)
	local city = Planet.Cities[2]
	local damage = Impacts.New()
	local state = Flight.Spawn()
	local samples: { number } = {}
	local hits = 0
	for z = -18, 18 do
		state.Latitude, state.Longitude =
			Geodesy.Offset(city.Latitude, city.Longitude, -21 * Planet.Cell, -z * Planet.Cell, Planet.Radius)
		state.Altitude, state.Tumble, state.Velocity = 22, 1, Vector3.new(4200, 0, 0)
		local start = os.clock()
		local _, crushed = Impacts.Sweep(state, 0.84, damage)
		Impacts.Flush(damage)
		table.insert(samples, (os.clock() - start) * 1000)
		hits += crushed
		if z % 5 == 0 then
			task.wait()
		end
	end
	return {
		Sweeps = #samples,
		TowersHit = hits,
		P95Milliseconds = percentile(samples, 0.95),
		ActiveRuins = damage.Count,
	}
end

local actions = ReplicatedStorage.FlightInputs
local packets = require(ReplicatedStorage.Packets)
local camera = assert(workspace.CurrentCamera, "Flight camera is unavailable")
local samples: { number } = {}
local altitude, speed, peak, distance = 0, 0, 0, 0
local inputAt: number? = nil
local firstVisual: number? = nil
local firstReply: number? = nil
local startY = 0
local flying = false
local flight = packets.FlightState.OnClientEvent:Connect(
	function(_lat: number, _lon: number, y: number, velocity: Vector3)
		altitude, speed = y, velocity.Magnitude
		if flying then
			peak = math.max(peak, speed)
		end
		if inputAt and not firstReply and velocity.Y > 4 then
			firstReply = (os.clock() - inputAt) * 1000
		end
	end
)
local frame = RunService.PreRender:Connect(function(dt: number)
	if inputAt and not firstVisual and camera.Focus.Position.Y > startY + 0.3 then
		firstVisual = (os.clock() - inputAt) * 1000
	end
	if flying then
		table.insert(samples, dt * 1000)
		distance += speed * dt
	end
end)
local function release()
	actions.Move:Fire(Vector2.zero)
	actions.Lift:Fire(0)
	actions.Boost:Fire(false)
end
local ok, message = pcall(function()
	release()
	task.wait(1.5)
	assert(
		altitude > 0 and altitude < 650 and speed < 2,
		"Start a fresh Play session and hover above Hudson Reach"
	)
	startY, inputAt = camera.Focus.Position.Y, os.clock()
	actions.Lift:Fire(1)
	actions.Boost:Fire(true)
	local deadline = os.clock() + 4
	repeat
		task.wait(0.04)
	until altitude > 680 or os.clock() > deadline
	assert(altitude > 680, "Pilot did not clear the skyline")
	release()
	task.wait(1.3)
	flying = true
	actions.Move:Fire(Vector2.xAxis)
	actions.Boost:Fire(true)
	task.wait(5.5)
end)
release()
flight:Disconnect()
frame:Disconnect()
assert(ok, tostring(message))
return {
	Frames = #samples,
	PeakMetersPerSecond = peak,
	PathMeters = distance,
	P95Milliseconds = percentile(samples, 0.95),
	P99Milliseconds = percentile(samples, 0.99),
	FirstVisualMilliseconds = firstVisual,
	FirstServerReplyMilliseconds = firstReply,
}
