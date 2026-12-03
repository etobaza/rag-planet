--!strict

local Layout = require("../src/shared/World/CityLayout")
local Roads = require("../src/shared/World/Roads")

local seed, radius, size = 11, 48, 96
local map = Roads.New(seed, radius, size)
local lanes, dead, signals, signs = 0, 0, 0, 0

local function fail(message: string)
	error(`[defect] World/Roads.luau: {message}`, 0)
end

for a = -radius, radius do
	for b = -radius, radius do
		for axis = 0, 1 do
			local class = Roads.Class(map, axis, a, b)
			local raw = if axis == 0
				then Layout.Parallel(a, b, seed, radius)
				else Layout.Meridian(a, b, seed, radius)
			if (class > 0) ~= (raw >= Layout.Street) then
				fail(`segment {axis}/{a}/{b} has class {class} for layout class {raw}`)
			end
			for index, lane in Roads.Lanes(class, axis, a, b) do
				local leg = Roads.Stretch(map, axis, a, b, index)
				if math.abs(lane.Offset) > Layout.Half[class + 1] - 0.9 then
					fail(`lane {index} of class {class} leaves the carriageway`)
				end
				if leg.Length < 30 or leg.Length > size then
					fail(`lane leg {axis}/{a}/{b} is {leg.Length} m long`)
				end
				local x0, z0, hx, hz = Roads.Point(leg, 0)
				local x1, z1 = Roads.Point(leg, leg.Length)
				local travelled = (x1 - x0) * hx + (z1 - z0) * hz
				if math.abs(travelled - leg.Length) > 0.01 then
					fail(`lane leg {axis}/{a}/{b} does not run along its heading`)
				end
				if lane.Kind ~= Roads.Drive then
					continue
				end
				lanes += 1
				local exits = Roads.Exits(map, leg.I, leg.K, axis, lane.Dir, Roads.Drive)
				if #exits == 0 then
					dead += 1
				end
				for _, exit in exits do
					local pick = Roads.Pick(
						map,
						exit.Axis,
						exit.A,
						exit.B,
						exit.Dir,
						Roads.Drive,
						exit.Turn,
						leg.Offset
					)
					if pick == 0 then
						fail(`exit from {axis}/{a}/{b} has no lane`)
					end
					local joint = Roads.Join(map, leg, exit, pick)
					local onward = Roads.Stretch(map, exit.Axis, exit.A, exit.B, pick)
					if math.abs(joint.X1 - onward.X0) > 0.01 or math.abs(joint.Z1 - onward.Z0) > 0.01 then
						fail(`turn from {axis}/{a}/{b} does not meet its exit lane`)
					end
					if joint.Length > 80 then
						fail(`turn from {axis}/{a}/{b} is {joint.Length} m long`)
					end
					local _, _, tx, tz = Roads.Point(joint, joint.Length)
					local want = if exit.Axis == 0 then tx * exit.Dir else tz * exit.Dir
					if joint.Length > 1 and want < 0.9 then
						fail(`turn from {axis}/{a}/{b} ends off its exit heading`)
					end
				end
			end
		end
	end
end

for i = -radius, radius do
	for k = -radius, radius do
		local node = Roads.Node(map, i, k)
		if node.Control == Roads.Signal then
			signals += 1
			local go = 0
			for second = 0, 29 do
				local along, across = Roads.Phase(node, 0, second), Roads.Phase(node, 1, second)
				if along ~= Roads.Stop and across ~= Roads.Stop then
					fail(`signal {i}/{k} lets both streets move at second {second}`)
				end
				go += if along == Roads.Go or across == Roads.Go then 1 else 0
			end
			if go < 20 then
				fail(`signal {i}/{k} is green for only {go} s of its cycle`)
			end
		elseif node.Control == Roads.Sign then
			signs += 1
		end
	end
end

if lanes < 5000 or dead > lanes * 0.03 then
	fail(`{dead} of {lanes} driving lanes lead nowhere`)
end
if signals < 200 or signs < 200 then
	fail(`expected signals and signs, found {signals} and {signs}`)
end

local leg, at = Roads.Nearest(map, 0, 0, Roads.Drive)
assert(leg and at >= 0, "Nearest finds a lane in the city centre")
print(`roads: {lanes} driving lanes, {dead} dead ends, {signals} signals, {signs} stop junctions`)
