--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Events = require(ReplicatedStorage.Config.Events)
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Grade = require(script.Parent.Grade)
local Kit = require(script.Parent.Kit)

local Weather = { ClearOnlyAttribute = "OnlyGoodWeather" }

local isStudio = RunService:IsStudio()
local kinds = { "Rain", "Storm", "Fog", "Wind", "Snow" }
local odds = { Clear = 0.55, Rain = 0.14, Wind = 0.12, Fog = 0.09, Storm = 0.05, Snow = 0.05 }
local weights: { [string]: number } = { Rain = 0, Storm = 0, Fog = 0, Wind = 0, Snow = 0 }
local timeWeights: { [string]: number } = { Morning = 0, Day = 0, Night = 0 }
local pushed: { { Serial: number, Kind: string } } = {}
local override: string? = nil
local timeOverride: string? = nil
local cloud: BasePart? = nil
local floor: BasePart? = nil
local emitters: { [string]: ParticleEmitter } = {}
local loops: { [string]: () -> () } = {}
local loopLevel: { [string]: number } = {}
local lastFlash = -1
local thunderAt = -1
local reach = 1

local function auto(serverTime: number): string
	local slot = Seeded.Slot(serverTime, Events.WeatherSlot)
	local roll = Seeded.Unit(20261125, slot, 7)
	for _, kind in Events.Weathers do
		roll -= odds[kind] or 0
		if roll < 0 then
			return kind
		end
	end
	return "Clear"
end

function Weather.Current(serverTime: number): string
	if isStudio and workspace:GetAttribute(Weather.ClearOnlyAttribute) == true then
		return "Clear"
	end
	local top = pushed[#pushed]
	if top then
		return top.Kind
	end
	return override or auto(serverTime)
end

function Weather.Push(serial: number, kind: string)
	table.insert(pushed, { Serial = serial, Kind = kind })
end

function Weather.Pop(serial: number)
	for index = #pushed, 1, -1 do
		if pushed[index].Serial == serial then
			table.remove(pushed, index)
		end
	end
end

function Weather.SetOverride(kind: string?)
	override = if kind and table.find(Events.Weathers, kind) then kind else nil
end

function Weather.SetTime(kind: string?)
	timeOverride = if kind and timeWeights[kind] ~= nil then kind else nil
end

local function rig()
	if cloud and cloud.Parent then
		return
	end
	local sky = Kit.Anchor(Vector3.new(130, 1, 130))
	local ground = Kit.Anchor(Vector3.new(70, 0.2, 70))
	cloud, floor = sky, ground
	local rain = Kit.Emitter("Sparks", sky, 0)
	rain.Color = ColorSequence.new(Color3.fromRGB(196, 214, 232))
	rain.LightEmission = 0.1
	rain.Size = NumberSequence.new(0.12)
	rain.Transparency = NumberSequence.new(0.35)
	rain.Lifetime = NumberRange.new(0.8, 0.9)
	rain.Speed = NumberRange.new(120, 140)
	rain.SpreadAngle = Vector2.new(4, 4)
	rain.Acceleration = Vector3.zero
	rain.Drag = 0
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain:SetAttribute("Preset", nil)
	emitters.Rain = rain
	local splash = Kit.Emitter("Splash", ground, 0)
	ParticleTexture.Apply(splash, Images.Water.Ripples)
	splash.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	splash.Size = NumberSequence.new(0.3, 2.2)
	splash.Transparency = NumberSequence.new(0.3, 1)
	splash.Lifetime = NumberRange.new(0.35, 0.5)
	splash.Speed = NumberRange.new(0.01, 0.01)
	splash.Acceleration = Vector3.zero
	splash.SpreadAngle = Vector2.zero
	splash:SetAttribute("Preset", nil)
	emitters.Splash = splash
	local snow = Kit.Emitter("Dust", sky, 0)
	ParticleTexture.Apply(snow, Images.Effects.Flare)
	snow.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255))
	snow.LightEmission = 0.2
	snow.Size = NumberSequence.new(0.35, 0.25)
	snow.Transparency = NumberSequence.new(0.15, 0.6)
	snow.Lifetime = NumberRange.new(7, 9)
	snow.Speed = NumberRange.new(7, 10)
	snow.SpreadAngle = Vector2.new(25, 25)
	snow.Acceleration = Vector3.new(2, 0, 1)
	snow.Drag = 0
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow:SetAttribute("Preset", nil)
	emitters.Snow = snow
	local litter = Kit.Emitter("Confetti", ground, 0)
	litter.Color = ColorSequence.new(Color3.fromRGB(214, 206, 190), Color3.fromRGB(150, 140, 120))
	litter.Speed = NumberRange.new(18, 30)
	litter.Acceleration = Vector3.new(28, 2, 6)
	litter.Lifetime = NumberRange.new(3, 5)
	litter:SetAttribute("Preset", nil)
	emitters.Litter = litter
	local dust = Kit.Emitter("Dust", ground, 0)
	dust.Speed = NumberRange.new(14, 22)
	dust.Acceleration = Vector3.new(24, 1, 5)
	dust.Transparency = NumberSequence.new(0.7, 1)
	dust.Lifetime = NumberRange.new(2.5, 3.5)
	emitters.Dust = dust
	local mist = Kit.Emitter("Smoke", ground, 0)
	mist.Color = ColorSequence.new(Color3.fromRGB(216, 218, 222))
	mist.Size = NumberSequence.new(26, 38)
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(10, 14)
	mist.Speed = NumberRange.new(1, 3)
	mist.Acceleration = Vector3.new(0.6, 0, 0.2)
	emitters.Mist = mist
end

local function unrig()
	for name, emitter in emitters do
		if emitter:GetAttribute("Preset") ~= nil then
			Kit.Release(emitter)
		else
			emitter:Destroy()
		end
		emitters[name] = nil
	end
	Kit.Free(cloud)
	Kit.Free(floor)
	cloud, floor = nil, nil
end

local function approach(value: number, goal: number, step: number): number
	if value < goal then
		return math.min(goal, value + step)
	end
	return math.max(goal, value - step)
end

local function loop(name: string, key: string, level: number)
	local current = loopLevel[name] or 0
	if level > 0.05 and current <= 0.05 then
		loops[name] = Kit.Loop(key, nil, level)
	elseif level <= 0.05 and current > 0.05 then
		local stop = loops[name]
		if stop then
			stop()
		end
		loops[name] = nil
	end
	loopLevel[name] = level
end

local function storm(serverTime: number, strength: number)
	if strength < 0.45 then
		return
	end
	local slot, progress = Seeded.Slot(serverTime, 28)
	local at = Seeded.Range(3, slot, 9, 0.1, 0.9)
	if slot ~= lastFlash and progress >= at then
		lastFlash = slot
		Grade.Flash(Color3.fromRGB(210, 222, 255), 0.55 * strength * reach, 3)
		local camera = Kit.Camera()
		local angle = Seeded.Range(3, slot, 10, 0, math.pi * 2)
		local spot = camera
			+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * Seeded.Range(3, slot, 11, 300, 700)
		Kit.Bolt(Vector3.new(spot.X, Site.Floor + 600, spot.Z), Vector3.new(spot.X, Site.Floor, spot.Z), 0.35)
		thunderAt = os.clock() + Seeded.Range(3, slot, 12, 0.8, 2.6)
	end
	if thunderAt > 0 and os.clock() >= thunderAt then
		thunderAt = -1
		Kit.Play("Event/Thunder", nil, 0.7 * strength)
	end
end

local function place(camera: Vector3, windAngle: number)
	local sky, ground = cloud :: BasePart, floor :: BasePart
	Kit.Move(sky, CFrame.new(camera.X, camera.Y + 55, camera.Z))
	local level = math.min(camera.Y - 4, Site.Floor + 0.3)
	Kit.Move(ground, CFrame.new(camera.X, level, camera.Z) * CFrame.Angles(0, windAngle, 0))
end

local function rates(scale: number)
	emitters.Rain.Rate = 900 * math.min(1, weights.Rain + weights.Storm * 1.3) * scale
	emitters.Splash.Rate = 70 * math.min(1, weights.Rain + weights.Storm) * scale
	emitters.Snow.Rate = 260 * weights.Snow * scale
	emitters.Litter.Rate = 5 * math.min(1, weights.Wind + weights.Storm * 0.5) * scale
	emitters.Dust.Rate = 7 * weights.Wind * scale
	emitters.Mist.Rate = 2.5 * (weights.Fog + weights.Snow * 0.4) * scale
end

function Weather.Step(dt: number, serverTime: number): boolean
	debug.profilebegin("Sandbox Events Weather")
	local camera = Kit.Camera()
	local height = camera.Y - Site.Floor
	reach = math.clamp(1 - (height - 300) / 1500, 0, 1)
	local target = Weather.Current(serverTime)
	local active = false
	for _, kind in kinds do
		weights[kind] = approach(weights[kind], if kind == target then 1 else 0, dt / 8)
		Grade.Set("Weather" .. kind, Grade.Moods[kind], weights[kind], 1)
		active = active or weights[kind] > 0
	end
	local hour = timeOverride
	for name, value in timeWeights do
		timeWeights[name] = approach(value, if name == hour then 1 else 0, dt / 6)
		Grade.Set("Time" .. name, Grade.Moods[name], timeWeights[name], 0)
		active = active or timeWeights[name] > 0
	end
	local visible = active and reach > 0.05
	if visible then
		rig()
		place(camera, 0.3)
		rates(Kit.Scale() * reach)
		storm(serverTime, weights.Storm)
	elseif cloud then
		unrig()
	end
	loop("Rain", "Ambience/Rain", (weights.Rain * 0.8 + weights.Storm) * reach)
	loop("Wind", "Ambience/Wind", (weights.Wind + weights.Storm * 0.5 + weights.Snow * 0.3) * reach)
	debug.profileend()
	return active or target ~= "Clear" or hour ~= nil
end

function Weather.Reach(): number
	return reach
end

function Weather.Clear()
	unrig()
	for name, stop in loops do
		stop()
		loops[name] = nil
	end
	table.clear(loopLevel)
	table.clear(pushed)
	for kind in weights do
		weights[kind] = 0
	end
	for kind in timeWeights do
		timeWeights[kind] = 0
	end
end

return Weather
