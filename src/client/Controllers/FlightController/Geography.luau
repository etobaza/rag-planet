--!strict

local Coastline = require(game:GetService("ReplicatedStorage").World.Coastline)
local Geography = { Land = Coastline.Land }

function Geography.Sample(lat: number, lon: number): (Color3, boolean, number)
	local ripple = math.noise(lon * 0.12, lat * 0.15, 7)
	local land = Geography.Land(lat + ripple * 1.3, lon + ripple)
	local biome = math.noise(lon * 0.046, lat * 0.066, 2)
	local color = Color3.fromRGB(13, 57, 107)
		:Lerp(Color3.fromRGB(24, 122, 155), math.clamp(0.25 + biome, 0, 1))
	if land then
		local arid = math.clamp(1 - math.abs(math.abs(lat) - 24) / 16 + biome * 1.3, 0, 1)
		color = Color3.fromRGB(44, 99, 77):Lerp(Color3.fromRGB(203, 165, 106), arid):Lerp(
			Color3.fromRGB(148, 162, 139),
			math.clamp(math.abs(lat) / 90 - 0.34 + ripple * 0.4, 0, 0.8)
		)
	end
	if math.abs(lat) > 68 + biome * 13 and land then
		color = Color3.fromRGB(205, 230, 233)
	end
	local curl = math.noise(lon * 0.035, lat * 0.045, 13)
	local cloud = math.clamp(
		(math.noise(lon * 0.075 + curl * 2, lat * 0.18 + curl * 4, 11) + curl * 0.45 - 0.075) * 2.5,
		0,
		0.92
	)
	return color:Lerp(Color3.fromRGB(233, 243, 246), cloud), land, cloud
end

return Geography
