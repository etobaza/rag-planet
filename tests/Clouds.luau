--!strict

local Config = require("../src/shared/Config/Clouds")
local Clouds = require("../src/shared/World/Clouds")

local keys: { [number]: boolean } = {}
for level = 0, #Config.Levels do
	local cell = Clouds.Cell(level)
	local grown = 2 ^ level
	local present = 0
	for i = -30, 29 do
		for j = -30, 29 do
			local key = Clouds.Key(level, i, j)
			assert(not keys[key], "every cell of every level has its own key")
			keys[key] = true
			local there, x, z, base, radius, height = Clouds.Sample(level, i, j)
			local again, x2, z2, base2, radius2, height2 = Clouds.Sample(level, i, j)
			assert(
				there == again
					and x == x2
					and z == z2
					and base == base2
					and radius == radius2
					and height == height2,
				"a cell always holds the same cloud"
			)
			if there then
				present += 1
				assert(x >= i * cell and x < (i + 1) * cell, "a cloud centre stays inside its cell on X")
				assert(z >= j * cell and z < (j + 1) * cell, "a cloud centre stays inside its cell on Z")
				assert(
					radius >= Config.Radius[1] * grown and radius <= Config.Radius[2] * grown,
					"a cloud radius stays inside its range"
				)
				assert(radius * 2 < cell, "a cloud is narrower than its cell")
				assert(math.abs(base - Config.Base) <= Config.BaseSway, "a cloud base stays near the deck")
				assert(height > 0 and base + height <= Config.Top, "a cloud top stays under the ceiling")
			end
		end
	end
	local cover = present / 3600
	assert(cover > Config.Cover * 0.5 and cover < Config.Cover * 1.5, "cover stays near the configured share")
end

local first, second = Config.Levels[1], Config.Levels[2]
assert(Clouds.Level(0, 0) == 0, "the ground uses the smallest clouds")
assert(Clouds.Level(first + Config.LevelSlack - 1, 0) == 0, "a level holds until past its slack going up")
assert(Clouds.Level(first + Config.LevelSlack, 0) == 1, "a level steps up past its slack")
assert(Clouds.Level(first - Config.LevelSlack, 1) == 1, "a level holds until past its slack going down")
assert(Clouds.Level(first - Config.LevelSlack - 1, 1) == 0, "a level steps down past its slack")
assert(Clouds.Level(second + Config.LevelSlack, 0) == 2, "a fast climb reaches the top level")
assert(Clouds.Cell(2) == Config.Cell * 4, "cells double with every level")
