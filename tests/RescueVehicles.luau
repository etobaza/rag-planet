--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Color3 = roblox.Color3
env.CFrame = roblox.CFrame

local Kit = require("../src/shared/Rescue/Kit")
local Rescue = require("../src/shared/Config/Rescue")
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

local function inside(entry: Kit.Entry, mark: Vector3?): boolean
	if not mark then
		return false
	end
	local offset, half = mark - entry.Center, entry.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local padded: { [string]: boolean } = {}
for _, pad in Vehicles.Pads do
	padded[pad.Kind] = true
end

for _, kind in Vehicles.Rescue do
	local row, entry = Vehicles.Rows[kind], Kit[kind]
	if not row or row.Name ~= kind or row.Library ~= "Rescue" then
		fail(`{kind} needs a row from the Rescue library`)
	end
	if padded[kind] or table.find(Vehicles.Kinds, kind) or table.find(Vehicles.Law, kind) then
		fail(`{kind} is a rescue vehicle and stays off the pads and law lists`)
	end
	if not entry or entry.Kind ~= "vehicle" then
		fail(`{kind} is not a vehicle in the Rescue kit`)
	end
	local wheels, seats, engine, feet = entry.Wheels, entry.Seats, entry.Engine, entry.Feet
	if not wheels or not seats or not engine or not feet or not entry.Radius or not entry.Width then
		fail(`{kind} lacks wheel, seat, engine or feet marks in the Rescue kit`)
		return
	end
	if not near(row.Radius, entry.Radius) or not near(row.Width, entry.Width) then
		fail(`{kind} wheel size differs from the Rescue kit`)
	end
	if #row.Wheels ~= #wheels then
		fail(`{kind} has {#row.Wheels} wheels, the Rescue kit {#wheels}`)
	end
	for index, wheel in wheels do
		local spec = row.Wheels[index]
		if not near(spec[1], wheel.X) or not near(spec[2], wheel.Z) or not near(row.Radius, wheel.Y) then
			fail(`{kind} wheel {index} differs from the Rescue kit`)
		end
	end
	if #row.Seats ~= #seats then
		fail(`{kind} has {#row.Seats} seats, the Rescue kit {#seats}`)
	end
	for index, seat in seats do
		if not same(row.Seats[index], seat) then
			fail(`{kind} seat {index} differs from the Rescue kit`)
		end
	end
	if row.Seats[1][1] >= 0 or row.Seats[1][3] ~= row.Seats[2][3] then
		fail(`{kind} driver sits front left with a passenger beside`)
	end
	if not same(row.Engine, engine) or not row.FootOffset or not same(row.FootOffset, feet) then
		fail(`{kind} engine or foot offset differs from the Rescue kit`)
	end
	if not inside(entry, entry.Stretcher) or not inside(entry, entry.Bench) then
		fail(`{kind} needs Stretcher and Bench marks inside its model`)
	end
	local parts: { [string]: Kit.Part } = {}
	for _, part in entry.Parts do
		parts[part.Name] = part
	end
	for _, name in { "Body", "Wheel", "GlassFront", "Steering", "LightRed", "LightBlue" } do
		if not parts[`{kind}_{name}`] then
			fail(`{kind} kit has no {kind}_{name} mesh`)
		end
	end
	for _, name in row.Panels do
		if not parts[`{kind}_{name}`] then
			fail(`{kind} panel {name} has no mesh in the Rescue kit`)
		end
	end
	local chassis = row.Chassis
	if chassis[1] > entry.Size.X or chassis[3] > entry.Size.Z then
		fail(`{kind} chassis is larger than its model`)
	end
end

local sent = Vehicles.Rows[Rescue.Vehicle]
if not table.find(Vehicles.Rescue, Rescue.Vehicle) or not sent then
	fail(`Config/Rescue.luau sends {Rescue.Vehicle}, which is not a rescue vehicle`)
elseif #sent.Seats < 2 + Rescue.Dispatch.Patients then
	fail(`{Rescue.Vehicle} seats a driver, a medic and {Rescue.Dispatch.Patients} patients`)
end

for _, list in { Rescue.Gear.Crew, Rescue.Gear.Staff } do
	for _, name in list do
		local entry = Kit[name]
		if not entry or entry.Kind ~= "gear" or not entry.Mount or not entry.Offset then
			fail(`Config/Rescue.luau wears {name}, which is not mounted gear in the Rescue kit`)
		end
	end
end

local stretcher = Kit[Rescue.Gear.Stretcher]
if
	not stretcher
	or not inside(stretcher, stretcher.Head)
	or not inside(stretcher, stretcher.Hips)
	or not inside(stretcher, stretcher.GripHead)
	or not inside(stretcher, stretcher.GripFoot)
then
	fail(`Config/Rescue.luau stretcher needs Head, Hips and grip marks inside the Rescue kit model`)
end
