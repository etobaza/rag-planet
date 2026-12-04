--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local CloudConfig = require(ReplicatedStorage.Config.Clouds)
local Trove = require(ReplicatedStorage.Packages.Trove)
local SkyLight = require(script.Parent.SkyLight)
local Atmosphere = {}
local morning, brightness, saturation = 8.6, 2, 0.1

function Atmosphere.Create(cleanup: typeof(Trove.new())): (alt: number, murk: number, vapor: number) -> ()
	local clock, ambient, outdoor, shine =
		Lighting.ClockTime, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness
	local prior = Lighting:FindFirstChildOfClass("Atmosphere")
	if prior then
		prior.Parent = nil
	end
	local exposure = Lighting.ExposureCompensation
	local oldEffects: { PostEffect } = {}
	for _, obj in Lighting:GetChildren() do
		if obj:IsA("PostEffect") and obj.Enabled then
			obj.Enabled = false
			table.insert(oldEffects, obj)
		end
	end
	Lighting.ClockTime = morning
	local sky = SkyLight.Create(cleanup, Lighting:GetSunDirection())
	local air = Instance.new("Atmosphere")
	air.Name = "FlightAir"
	air.Offset = 0.08
	air.Parent = Lighting
	cleanup:Add(air)
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SunlitEdges"
	bloom.Size, bloom.Threshold, bloom.Intensity = 24, 1.65, 0.15
	bloom.Parent = Lighting
	cleanup:Add(bloom)
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FlightGrade"
	grade.Parent = Lighting
	cleanup:Add(grade)
	cleanup:Add(function()
		Lighting.ClockTime, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness =
			clock, ambient, outdoor, shine
		Lighting.ExposureCompensation = exposure
		if prior then
			prior.Parent = Lighting
		end
		for _, effect in oldEffects do
			effect.Enabled = true
		end
	end)
	local last, wet, thick, damp = -2, false, 0, 0
	local pall = Color3.fromRGB(196, 186, 170)
	local fog = CloudConfig.Fog
	local white, whiteDusk = CloudConfig.Colors.Vapor, CloudConfig.Colors.VaporDusk
	local vaporDay = Color3.fromRGB(white[1], white[2], white[3])
	local vaporDusk = Color3.fromRGB(whiteDusk[1], whiteDusk[2], whiteDusk[3])
	return function(alt: number, murk: number, vapor: number)
		local t = math.clamp(math.log(math.max(1000, alt) / 1000) / math.log(190), 0, 1)
		local submerged = alt < Planet.SeaLevel - 0.5
		local haze = math.round(math.min(murk, 1) * 20) / 20
		local cloud = math.round(math.clamp(vapor, 0, 1) * 20) / 20
		if math.abs(last - t) < 0.007 and wet == submerged and thick == haze and damp == cloud then
			return
		end
		last, wet, thick, damp = t, submerged, haze, cloud
		sky(t > 0.78)
		Lighting.ClockTime = morning - 5.3 * t
		Lighting.Ambient = Color3.fromRGB(84, 90, 102):Lerp(Color3.fromRGB(66, 70, 88), t)
		Lighting.OutdoorAmbient = Color3.fromRGB(122, 128, 138):Lerp(Color3.fromRGB(90, 95, 106), t)
		Lighting.Brightness = brightness - t * 0.5
		Lighting.ExposureCompensation = -0.22
		air.Color = if wet
			then Color3.fromRGB(57, 145, 155)
			else Color3.fromRGB(212, 222, 234)
				:Lerp(pall, haze * 0.8)
				:Lerp(vaporDay:Lerp(vaporDusk, CloudConfig.Dusk * t), cloud)
		air.Decay = if wet then Color3.fromRGB(18, 54, 75) else Color3.fromRGB(128, 152, 186)
		local density, veil = 0.16 * (1 - t) + haze * 0.2, 1.14 * (1 - t) + haze * 2
		air.Density = if wet then 0.54 else density + (math.max(density, fog.Density) - density) * cloud
		air.Haze = if wet then 4 else veil + (math.max(veil, fog.Haze) - veil) * cloud
		air.Glare = 0.15 * (1 - t)
		grade.TintColor = if wet
			then Color3.fromRGB(112, 194, 196)
			else Color3.fromRGB(255, 248, 240):Lerp(Color3.new(1, 1, 1), t):Lerp(pall, haze * 0.3)
		grade.Contrast = 0.08
		grade.Brightness = if wet then 0 else fog.Lift * cloud
		grade.Saturation = saturation - haze * 0.28
	end
end

return Atmosphere
