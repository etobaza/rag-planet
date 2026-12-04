--!strict

local Config = require("../Config/Clouds")
local Seeded = require("../Sandbox/Seeded")

local Clouds = {}

local span = 16384

function Clouds.Level(altitude: number, current: number): number
	local level = 0
	for index, floor in Config.Levels do
		local edge = if current >= index then floor - Config.LevelSlack else floor + Config.LevelSlack
		if altitude >= edge then
			level = index
		end
	end
	return level
end

function Clouds.Cell(level: number): number
	return Config.Cell * 2 ^ level
end

function Clouds.Key(level: number, i: number, j: number): number
	return (level * span * 2 + i + span) * span * 2 + j + span
end

function Clouds.Sample(level: number, i: number, j: number): (boolean, number, number, number, number, number)
	local index = (i + span) * span * 2 + j + span
	local channel = level * 8
	local clump =
		math.noise(i * Config.Clump + level * 17.3, j * Config.Clump - level * 9.1, Config.Seed * 0.01)
	local dense = math.clamp(0.5 + clump * 1.3, 0, 1)
	if Seeded.Unit(Config.Seed, index, channel) >= Config.Cover * (0.25 + 1.5 * dense) then
		return false, 0, 0, 0, 0, 0
	end
	local cell = Clouds.Cell(level)
	local x = (i + 0.5 + (Seeded.Unit(Config.Seed, index, channel + 1) - 0.5) * 0.7) * cell
	local z = (j + 0.5 + (Seeded.Unit(Config.Seed, index, channel + 2) - 0.5) * 0.7) * cell
	local grown = Seeded.Unit(Config.Seed, index, channel + 3) ^ 1.6
	local radius = (Config.Radius[1] + (Config.Radius[2] - Config.Radius[1]) * grown) * 2 ^ level
	local base = Config.Base + (Seeded.Unit(Config.Seed, index, channel + 4) - 0.5) * 2 * Config.BaseSway
	local tall = Config.Height[1]
		+ (Config.Height[2] - Config.Height[1]) * Seeded.Unit(Config.Seed, index, channel + 5)
	local height = math.min(radius * tall * 0.75 ^ level, Config.Top - base)
	return true, x, z, base, radius, height
end

return table.freeze(Clouds)
