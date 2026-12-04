--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ambience = require(ReplicatedStorage.Config.Ambience)
local Planet = require(ReplicatedStorage.Config.Planet)
local Soundscape = require(ReplicatedStorage.World.Soundscape)
local Beds = require(script.Beds)
local Emitters = require(script.Emitters)
local Rush = require(script.Rush)

local AmbienceController = { Name = "AmbienceController" }

local controllers: { [string]: any } = {}
local beds = Beds.Create()
local emitters = Emitters.Create()
local rush = Rush.Create()
local place: Soundscape.Place = { Urban = 0, Busy = 0, Industrial = 0, Shore = 0, Nature = 0 }
local climate: Soundscape.Climate =
	{ Rain = 0, Storm = 0, Fog = 0, Wind = 0, Snow = 0, Morning = 0, Day = 0, Night = 0 }
local goals: Soundscape.Levels = {}
local sampled: Vector3? = nil
local lowMode = false
local settings: { Disconnect: (any) -> () }? = nil
local ticker: thread? = nil
local rusher: thread? = nil

local function step(dt: number, now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	debug.profilebegin("Ambience Step")
	local audio = controllers.AudioController
	local eye = camera.CFrame.Position
	if not sampled or (eye - sampled).Magnitude > Ambience.Move then
		sampled = eye
		Soundscape.Place(eye.X / Planet.SurfaceScale, eye.Z / Planet.SurfaceScale, place)
		Emitters.Aim(emitters, eye)
	end
	local tier = if lowMode then 2 else 1
	controllers.EventController:Climate(climate)
	Soundscape.Levels(climate, place, eye.Y - Planet.RenderHeight, goals)
	Beds.Step(beds, audio, goals, dt, now, Ambience.BedVoices[tier])
	Emitters.Step(emitters, audio, eye, dt, now, Ambience.EmitterVoices[tier])
	debug.profileend()
end

local function run()
	local last = os.clock()
	while true do
		task.wait(Ambience.Tick)
		local now = os.clock()
		step(math.min(now - last, 1), now)
		last = now
	end
end

local function flow()
	local last, busy = os.clock(), false
	while true do
		task.wait(if busy then Ambience.Rush.Tick else Ambience.Rush.Idle)
		local now = os.clock()
		local _, _, altitude, velocity = controllers.FlightController:GetFocus()
		busy = Rush.Step(
			rush,
			controllers.AudioController,
			velocity.Magnitude,
			altitude,
			math.min(now - last, 1)
		)
		last = now
	end
end

function AmbienceController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function AmbienceController.Start(_self: any)
	settings = controllers.DataController:Observe({ "Settings" }, function(saved: any)
		lowMode = type(saved) == "table" and saved.LowMode == true
	end)
	ticker = task.spawn(run)
	rusher = task.spawn(flow)
end

function AmbienceController.Destroy(_self: any)
	if ticker and coroutine.status(ticker) ~= "dead" then
		task.cancel(ticker)
	end
	ticker = nil
	if rusher and coroutine.status(rusher) ~= "dead" then
		task.cancel(rusher)
	end
	rusher = nil
	if settings then
		settings:Disconnect()
		settings = nil
	end
	local audio = controllers.AudioController
	Beds.Clear(beds, audio)
	Emitters.Clear(emitters, audio)
	Rush.Clear(rush, audio)
	sampled = nil
end

return AmbienceController
