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

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
local Support = require("../src/server/Services/PlaygroundService/Props/Support")

local section, kind = Support.Parse("Front_Board12")
assert(section == "Front" and kind == "Board", "chunk names split into section and kind")
local legacy, piece = Support.Parse("Piece3")
assert(legacy == nil and piece == "Piece", "legacy pieces have no section")

local function row(kindName: string, low: { number }, high: { number }): Support.Row
	return {
		Kind = kindName,
		Low = Vector3.new(low[1], low[2], low[3]),
		High = Vector3.new(high[1], high[2], high[3]),
		Under = {},
		Course = 0,
	}
end

local function heldAll(rows: { Support.Row }): { [number]: boolean }
	local held = {}
	for index in rows do
		held[index] = true
	end
	return held
end

local shed = {
	row("Post", { -5, 0.4, -0.4 }, { -4.2, 7.5, 0.4 }),
	row("Post", { 4.2, 0.4, -0.4 }, { 5, 7.5, 0.4 }),
	row("Plate", { -5, 7.5, -0.4 }, { 5, 8.1, 0.1 }),
	row("Rafter", { -5, 8.1, -3 }, { -4.6, 11, 0 }),
	row("Shingle", { -5.5, 11, -3.5 }, { 0, 11.3, 0 }),
	row("Board", { -4.2, 0.4, 0.1 }, { -2.6, 8.1, 0.4 }),
	row("Board", { -2.6, 5.8, 0.1 }, { -1, 8.1, 0.4 }),
}
Support.Link(shed)
local order = Support.Order(shed)
assert(Support.Glued(shed), "a timber frame falls in glued clusters")
assert(#shed[3].Under == 2, "the plate rests on both posts")
local held = heldAll(shed)
assert(#Support.Closure(shed, held, order) == 0, "an intact frame stands")
held[1] = nil
local fallen = Support.Closure(shed, held, order)
table.sort(fallen)
assert(
	table.concat(fallen, ",") == "3,4,5,7",
	`losing a post drops plate, rafter, roof and the hung board: {table.concat(fallen, ",")}`
)
assert(held[6], "a board on the ground keeps standing")
assert(#Support.Clusters(shed, fallen) == 1, "the roof and the board nailed to the plate fall together")

local wall = {
	row("Brick", { 0, 0, 0 }, { 4, 2, 1.6 }),
	row("Brick", { 2, 2, 0 }, { 6, 4, 1.6 }),
	row("Brick", { 4, 4, 0 }, { 8, 6, 1.6 }),
	row("Brick", { 6, 6, 0 }, { 10, 8, 1.6 }),
}
Support.Link(wall)
local wallOrder = Support.Order(wall)
assert(not Support.Glued(wall), "masonry crumbles brick by brick")
local loose = Support.Unsupported(wall, heldAll(wall), wallOrder)
assert(#loose == 1 and loose[1] == 4, "a brick may overhang two single supports, not three")
local wallHeld = heldAll(wall)
wallHeld[1] = nil
assert(
	#Support.Closure(wall, wallHeld, wallOrder) == 3,
	"the whole stair of bricks falls without its footing"
)

local tower: { Support.Row } = {}
for course = 0, 3 do
	for side = 0, 3 do
		local x = if side % 2 == 0 then (side - 1) * 4 else 0
		local z = if side % 2 == 1 then (side - 2) * 4 else 0
		table.insert(tower, row("Stone", { x - 2, course * 4, z - 2 }, { x + 2, course * 4 + 4, z + 2 }))
	end
end
Support.Link(tower)
local towerOrder = Support.Order(tower)
assert(Support.Courses(tower, towerOrder) == 4, "stones are grouped into courses")
local towerHeld = heldAll(tower)
assert(Support.Collapse(tower, towerHeld, Support.Keep) == nil, "a whole tower stands")
towerHeld[1], towerHeld[2] = nil, nil
local course, dx = Support.Collapse(tower, towerHeld, Support.Keep)
assert(course == 1 and dx < 0, "a tower missing half its base tips toward the gap")

assert(Support.BlastShare(1, 10) == 1, "the blast core takes full damage")
assert(Support.BlastShare(10, 10) == 0, "nothing beyond the radius")
assert(Support.BoxDistance(Vector3.new(5, 0, 0), Vector3.zero, Vector3.one) == 4, "distance to a box")

local carved = {
	row("Brick", { 0, 0, 0 }, { 4, 2, 1.6 }),
	row("Brick", { 0, 2, 0 }, { 4, 4, 1.6 }),
	row("Brick", { 0, 4, 0 }, { 4, 6, 1.6 }),
	row("Brick", { 0, 2, 0 }, { 2, 3, 1.6 }),
	row("Brick", { 0, 3, 0 }, { 2, 4, 1.6 }),
	row("Brick", { 2, 2, 0 }, { 4, 4, 1.6 }),
	row("Brick", { 9, 9, 0 }, { 10, 10, 1.6 }),
}
Support.Link(carved)
carved[4].Under, carved[5].Under, carved[6].Under, carved[7].Under = {}, {}, {}, {}
local carvedHeld = heldAll(carved)
carvedHeld[2] = nil
Support.Carve(carved, 2, { 4, 5, 6, 7 }, 0.06)
local carvedOrder = Support.Order(carved)
assert(table.find(carved[4].Under, 1), "a fragment touching the old support keeps it")
assert(table.find(carved[5].Under, 4), "an upper fragment rests on the fragment below")
assert(
	table.find(carved[3].Under, 5) or table.find(carved[3].Under, 6),
	"the brick above moves onto the fragments"
)
local carvedLoose = Support.Unsupported(carved, carvedHeld, carvedOrder)
assert(#carvedLoose == 1 and carvedLoose[1] == 7, "a fragment touching nothing falls")

local Fracture = require("../src/shared/Sandbox/Fracture")
local size = Vector3.new(4, 2, 1.6)
local hit = Vector3.new(1.5, 0.5, -0.8)
local seed = Fracture.Seed("Wall", 3, hit)
local sites, distances = Fracture.Sites(seed, size, hit, 6)
local again = Fracture.Sites(seed, size, hit, 6)
assert(#sites >= 2 and #sites <= 6, "fracture sites are capped by the count")
assert(distances[1] == 0, "the first site sits on the hit")
for index, site in sites do
	assert(site == again[index], "fracture sites are deterministic for one seed")
	assert(math.abs(site.X) <= 1.85 and math.abs(site.Y) <= 0.93, "fracture sites stay inside the piece")
end
assert(Fracture.Count(Vector3.new(4, 2, 1.6), 5) == 5, "small pieces use the material minimum")
assert(Fracture.Count(Vector3.new(28, 12, 1.6), 6) == 30, "large slabs cap at the most")
