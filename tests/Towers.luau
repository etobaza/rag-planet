--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Planet = require("../src/shared/Config/Planet")
local Towers = require("../src/shared/Law/Towers")

local function fail(message: string)
	error(`[defect] Law/Towers.luau: {message}`, 0)
end

local floor = Planet.RenderHeight
local pitch = Planet.Cell * Planet.SurfaceScale

local cellX, cellZ, box = 0, 0, nil :: { number }?
for x = -6, 6 do
	for z = -6, 6 do
		local found = Towers.Box(x, z)
		if found and not box then
			cellX, cellZ, box = x, z, found
		end
	end
end
if not box then
	error("[defect] Law/Towers.luau: no tower within six cells of the city centre", 0)
end
local x0, x1, z0, z1, top = box[1], box[2], box[3], box[4], box[5]
if x0 >= x1 or z0 >= z1 or top <= floor then
	fail("a tower box has no volume")
end
if
	math.abs((x0 + x1) / 2 - cellX * pitch) > pitch / 2
	or math.abs((z0 + z1) / 2 - cellZ * pitch) > pitch / 2
then
	fail("a tower stands outside its own cell")
end
if Towers.Box(cellX, cellZ) ~= box then
	fail("a tower box is not cached")
end
if Towers.Box(Planet.CityRadius + 1, 0) then
	fail("a tower stands outside the city")
end
local ownX, ownZ = Towers.Cell(Vector3.new((x0 + x1) / 2, floor, (z0 + z1) / 2))
if ownX ~= cellX or ownZ ~= cellZ then
	fail("the middle of a tower is not in its cell")
end

local midZ, chest = (z0 + z1) / 2, floor + 5
local west, east = Vector3.new(x0 - 20, chest, midZ), Vector3.new(x1 + 20, chest, midZ)
local inside = Vector3.new((x0 + x1) / 2, chest, midZ)
local enter = Towers.Cross(west, east, box)
if not enter or math.abs(west.X + (east.X - west.X) * enter - x0) > 1e-3 then
	fail("a shot through a tower does not stop at its near wall")
end
if Towers.Cross(Vector3.new(x0 - 20, top + 4, midZ), Vector3.new(x1 + 20, top + 4, midZ), box) then
	fail("a shot over the roof is stopped")
end
if Towers.Cross(Vector3.new(x0 - 20, chest, z0 - 3), Vector3.new(x1 + 20, chest, z0 - 3), box) then
	fail("a shot along the wall is stopped")
end
if Towers.Cross(west, Vector3.new(x0 - 2, chest, midZ), box) then
	fail("a shot that ends short of the wall is stopped")
end
if Towers.Cross(inside, east, box) or Towers.Cross(west, inside, box) then
	fail("a shot that starts or ends indoors is judged by the outer walls")
end
local slant = Towers.Cross(Vector3.new(x0 - 30, top + 30, midZ), Vector3.new(x1 + 30, floor + 1, midZ), box)
if not slant or slant <= 0 or slant >= 1 then
	fail("a shot down through the roof is not stopped")
end

local hit = Towers.Hit(west, east, nil)
if not hit or hit > (enter :: number) + 1e-9 then
	fail("the tower in the way is not found from its cell")
end
local function others(x: number, z: number): boolean
	return x ~= cellX or z ~= cellZ
end
local past = Towers.Hit(west, east, others)
if past and math.abs(past - (enter :: number)) < 1e-9 then
	fail("a ruined tower still stops a shot")
end
if Towers.Hit(west, Vector3.new(west.X + pitch * 9, chest, midZ), nil) then
	fail("a shot across the whole city is searched cell by cell")
end

if not Towers.Inside(inside, nil) or Towers.Inside(inside, others) then
	fail("the middle of a standing tower is not indoors")
end
if Towers.Inside(Vector3.new(inside.X, top + 2, inside.Z), nil) or Towers.Inside(west, nil) then
	fail("the roof or the street is indoors")
end

local found: { { number } } = {}
Towers.Near(Vector3.new(x0 - 8, floor + 3, midZ), 30, nil, found)
if not table.find(found, box) then
	fail("a tower eight studs away is not offered as cover")
end
table.clear(found)
Towers.Near(Vector3.new(x0 - 8, floor + 3, midZ), 30, others, found)
if table.find(found, box) then
	fail("a ruined tower is offered as cover")
end
table.clear(found)
Towers.Near(Vector3.new(x0 - 80, floor + 3, midZ), 30, nil, found)
if table.find(found, box) then
	fail("a tower eighty studs away is offered as cover")
end
