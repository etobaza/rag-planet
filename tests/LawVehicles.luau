--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Color3 = roblox.Color3
env.CFrame = roblox.CFrame

local Kit = require("../src/shared/Law/Kit")
local Law = require("../src/shared/Config/Law")
local Vehicles = require("../src/shared/Config/Vehicles")

local function fail(message: string)
	error(`[defect] Config/Vehicles.luau: {message}`, 0)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 0.011
end

local function same(values: { number }, mark: Vector3): boolean
	return near(values[1], mark.X) and near(values[2], mark.Y) and near(values[3], mark.Z)
end

local listed: { [string]: boolean } = {}
for _, kind in Vehicles.Law do
	listed[kind] = true
	local row, entry = Vehicles.Rows[kind], Kit[kind]
	if row and row.Hull then
		if row.Name ~= kind or row.Library ~= "Boats" or #row.Wheels > 0 or #row.Seats < 2 then
			fail(`{kind} is a hull and needs a wheel-less Boats row with a helm and crew seats`)
		end
		continue
	end
	if not row or row.Name ~= kind or row.Library ~= "Law" then
		fail(`{kind} needs a row from the Law library`)
	end
	if not entry or entry.Kind ~= "vehicle" then
		fail(`{kind} is not a vehicle in the Law kit`)
	end
	local wheels, seats, engine, feet = entry.Wheels, entry.Seats, entry.Engine, entry.Feet
	if not wheels or not seats or not engine or not feet or not entry.Radius or not entry.Width then
		fail(`{kind} lacks wheel, seat, engine or feet marks in the Law kit`)
		return
	end
	if not near(row.Radius, entry.Radius) or not near(row.Width, entry.Width) then
		fail(`{kind} wheel size differs from the Law kit`)
	end
	if #row.Wheels ~= #wheels then
		fail(`{kind} has {#row.Wheels} wheels, the Law kit {#wheels}`)
	end
	for index, wheel in wheels do
		local spec = row.Wheels[index]
		if not near(spec[1], wheel.X) or not near(spec[2], wheel.Z) or not near(row.Radius, wheel.Y) then
			fail(`{kind} wheel {index} differs from the Law kit`)
		end
	end
	if #row.Seats ~= #seats then
		fail(`{kind} has {#row.Seats} seats, the Law kit {#seats}`)
	end
	for index, seat in seats do
		if not same(row.Seats[index], seat) then
			fail(`{kind} seat {index} differs from the Law kit`)
		end
	end
	if row.Seats[1][1] >= 0 or row.Seats[1][3] ~= row.Seats[2][3] then
		fail(`{kind} driver sits front left with a passenger beside`)
	end
	if not same(row.Engine, engine) or not row.FootOffset or not same(row.FootOffset, feet) then
		fail(`{kind} engine or foot offset differs from the Law kit`)
	end
	local parts: { [string]: Kit.Part } = {}
	for _, part in entry.Parts do
		parts[part.Name] = part
	end
	for _, name in { "Body", "Wheel", "GlassFront", "Steering" } do
		if not parts[`{kind}_{name}`] then
			fail(`{kind} kit has no {kind}_{name} mesh`)
		end
	end
	for _, name in row.Panels do
		if not parts[`{kind}_{name}`] then
			fail(`{kind} panel {name} has no mesh in the Law kit`)
		end
	end
	local chassis = row.Chassis
	if chassis[1] > entry.Size.X or chassis[3] > entry.Size.Z then
		fail(`{kind} chassis is larger than its model`)
	end
end

for name, fleet in Law.Fleet do
	local row = Vehicles.Rows[fleet.Model]
	if not listed[fleet.Model] or not row or row.Hull then
		fail(`fleet {name} uses {fleet.Model}, which is not a law road vehicle`)
	elseif #fleet.Crew < 1 or #fleet.Crew > #row.Seats then
		fail(`fleet {name} seats {#fleet.Crew} in a {fleet.Model} with {#row.Seats} seats`)
	end
end

for name, fleet in Law.Marine.Fleet do
	local row = Vehicles.Rows[fleet.Model]
	if not listed[fleet.Model] or not row or not row.Hull then
		fail(`boat fleet {name} uses {fleet.Model}, which is not a law boat`)
	elseif #fleet.Crew < 1 or #fleet.Crew > #row.Seats then
		fail(`boat fleet {name} seats {#fleet.Crew} in a {fleet.Model} with {#row.Seats} seats`)
	end
end
