--!strict

local Materials = require("../src/server/Services/PlaygroundService/Props/Materials")

local kinds = Materials.Kinds
local expected = {
	Glass = { 6, 9, true },
	Ice = { 35, 8, true },
	Wood = { 30, 3, false },
	Brick = { 55, 4, false },
	Concrete = { 70, 3, false },
	Stone = { 75, 3, false },
	Metal = { 60, 0, false },
	Plastic = { 60, 0, false },
	Rubber = { 60, 0, false },
	Leaves = { 1, 0, true },
}
for name, row in expected do
	local entry = Materials.Get(name)
	assert(entry.Health == row[1], `{name} health {entry.Health}`)
	assert(entry.Shards == row[2], `{name} shards {entry.Shards}`)
	assert(entry.Brittle == row[3], `{name} brittle flag`)
end
assert(Materials.Get("Wood").Burns, "Wood must burn")
assert(not Materials.Get("Stone").Burns, "Stone must not burn")

assert(Materials.Multiplier("Wood", kinds.Sharp) == 1.6, "Wood takes 1.6x from cuts")
assert(Materials.Multiplier("Glass", kinds.Scald) == 1.5, "Glass takes 1.5x from scalding")
assert(Materials.Multiplier("Plastic", kinds.Bullet) == 0.1, "Plastic takes 0.1x from piercing")
assert(Materials.Multiplier("Stone", kinds.Blunt) == 0.9, "Stone blunt multiplier")
assert(Materials.Multiplier("Wood", nil) == 1, "Unknown kind is neutral")
assert(Materials.Multiplier("Concrete", kinds.Poison) == 0, "Poison does not hurt objects")
assert(Materials.Multiplier("Ice", kinds.Water) == 0.5, "Water melts ice")
assert(Materials.Damage("Wood", kinds.Sharp, 10) == 16, "Damage applies the multiplier")
assert(Materials.Damage("Brick", kinds.Gas, 50) == 0, "Gas never damages bricks")

assert(Materials.FromEnum("WoodPlanks") == "Wood", "WoodPlanks maps to wood")
assert(Materials.FromEnum("Slate") == "Stone", "Slate maps to stone")
assert(Materials.FromEnum("Grass") == "Leaves", "Grass crowns map to leaves")
assert(Materials.FromEnum("Unobtainium") == "Plastic", "Unknown materials default to plastic")

assert(Materials.PieceHealth("Brick", 25.6) == 55, "Small pieces keep the base health")
assert(Materials.PieceHealth("Stone", 100000) == 300, "Big pieces cap at 4x")
local mid = Materials.PieceHealth("Concrete", 240)
assert(mid > 70 and mid < 280, "Mid pieces scale between the bounds")

assert(Materials.Impact(23, 14) == 0, "Impacts under 24 studs/s do nothing")
assert(Materials.Impact(60, 14) > 40, "A thrown dummy at 60 studs/s breaks a crate")
assert(Materials.Impact(60, 1000) == Materials.Impact(60, 56), "Impact mass factor is capped")

local glass = Materials.Break("Glass")
assert(glass % 16 == 5 and glass // 16 == 9, "Glass break encodes code 5 and 9 shards")
assert(Materials.Break("Stone", 40) // 16 == 15, "Shard count is capped at 15")
assert(Materials.Break("Leaves") <= 255, "Break amount fits a byte")

local bucket = Materials.Bucket(240, 60, 0)
assert(Materials.Take(bucket, 0, 100) == 60, "Burst caps a frame at 60")
assert(Materials.Take(bucket, 0, 10) == 0, "An empty bucket grants nothing")
assert(Materials.Take(bucket, 0.1, 100) == 24, "The bucket refills at 240/s")
assert(Materials.Take(bucket, 10, 1000) == 60, "Refill never exceeds the burst")
