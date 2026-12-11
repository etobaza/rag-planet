--!strict

local Layout = require("../src/shared/World/CityLayout")
local Config = require("../src/shared/Config/StreetProps")
local Ledger = require("../src/shared/World/PropLedger")
local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")
local Mesh = require("../src/client/Controllers/FlightController/Kit/Mesh")
local Knock = require("../src/client/Controllers/FlightController/Kit/Knock")

local seed, radius, size = 11, 48, 96

local function fail(message: string)
	error(`[defect] FlightController/Kit/Knock.luau: {message}`, 0)
end

for _, module in Catalog do
	if module.Socket ~= "Street" then
		continue
	end
	local name = module.Name
	local prop = Config.Props[name]
	if not prop then
		error(`[defect] Config/StreetProps.luau: street module {name} has no entry in Props`, 0)
	end
	if not Config.Classes[prop.Class] or not Config.Sounds[prop.Break] then
		error(`[defect] Config/StreetProps.luau: {name} names an unknown class or break kind`, 0)
	end
	local blocks = Knock.Blocks(name)
	local result = Mesh.Build(module)
	if #blocks == 0 or #blocks > 18 then
		fail(`{name} needs one to three collider blocks, found {#blocks / 6}`)
	end
	for at = 1, #blocks, 6 do
		for axis = 0, 2 do
			local low, high = blocks[at + axis], blocks[at + axis + 3]
			if high - low < 0.119 then
				fail(`{name} has a collider block thinner than 12 cm`)
			end
			if low < result.Low[axis + 1] - 0.3 or high > result.High[axis + 1] + 0.3 then
				fail(`{name} has a collider block outside its mesh`)
			end
		end
	end
end
for name in Config.Props do
	local found = false
	for _, module in Catalog do
		found = found or (module.Name == name and module.Socket == "Street")
	end
	if not found then
		error(`[defect] Config/StreetProps.luau: {name} is not a street module`, 0)
	end
end

local Vehicles = require("../src/shared/Config/Vehicles")

local function falls(class: string, weight: string, speed: number): boolean
	return Config.Classes[class].Tough * Config.Strict <= speed * Config.Weights[weight]
end

local function rule(holds: boolean, message: string)
	if not holds then
		error(`[defect] Config/StreetProps.luau: {message}`, 0)
	end
end

rule(falls("Loose", "Walker", 16) and not falls("Light", "Walker", 30), "a walker knocks loose props only")
rule(not falls("Light", "Bicycle", 40), "a bicycle must not fell a sign")
rule(not falls("Light", "Scooter", 38), "a scooter must not fell a sign")
rule(falls("Pole", "Car", 40) and not falls("Pole", "Car", 20), "a car fells a pole only at speed")
rule(falls("Heavy", "Car", 60) and not falls("Heavy", "Car", 30), "heavy props need a fast car")
rule(falls("Heavy", "Tank", 40), "a rolling tank fells heavy props")
rule(falls("Heavy", "Pilot", Config.PilotSpeed), "a low pilot fells everything it reaches")
rule(Config.Lenient < 1 and Config.Strict > 1, "the server must be more lenient than the predicting client")
for name in Vehicles.Rows do
	rule(Config.Weights[name] ~= nil, `vehicle {name} has no weight`)
end

local PropHits = require("../src/shared/World/PropHits")

for speed = 10, 160, 10 do
	local long = Vehicles.Rows.Car.Chassis[3] / 2
	local lead = PropHits.Lead(speed, long)
	rule(
		lead >= long + speed / 15 + 2,
		`at {speed} studs/s the knock reach must stay ahead of the bumper for two slow frames`
	)
	rule(
		PropHits.Cut(speed, Config.Classes.Heavy.Slow) < Vehicles.Rows.Car.CrashSpeed,
		"a knocked prop must not count as a crash"
	)
	rule(
		PropHits.Granted(speed, speed * 0.85) >= speed,
		"a claim made just before the knock slowed the car must be granted"
	)
	rule(
		PropHits.Granted(speed * 3 + 40, speed) < speed * 1.5 + 10,
		"a claim far above the observed speed must be cut down"
	)
end
rule(not PropHits.Falls(Config.Classes.Fixed.Tough, 1e6, 100, Config.Lenient), "fixed props never fall")
rule(
	PropHits.Peak(100, 20) == 100 * Config.PeakDecay and PropHits.Peak(10, 50) == 50,
	"peak speed decays and follows rises"
)
for _, group in { "VehicleBody", "VehicleWheel", "VehicleRider" } do
	rule(group ~= Config.Group, "the piece group must be its own group")
end

local function pass(
	x: number,
	z: number,
	east: number,
	from: number,
	to: number,
	stride: number
): { [string]: number }
	local field = Knock.Field(Layout.Describe(x, z, seed, radius, size))
	local reach, speed, scale = Config.PilotReach / 3.4, 163, 3.4
	local low = (scale - Config.PilotReach) / scale
	local fallen: { [number]: boolean } = {}
	local count: { [string]: number } = {}
	local at = from
	while at < to do
		Knock.Sweep(
			field,
			east,
			at - stride,
			east,
			at + speed * Config.Lookahead / scale,
			reach,
			function(index)
				local name = field.Names[index]
				local class = Config.Classes[Config.Props[name].Class]
				local weak = class.Tough * Config.Lenient <= speed * Config.Weights.Pilot
				if not fallen[index] and weak and field.Tall[index] >= low then
					fallen[index] = true
					count[name] = (count[name] or 0) + 1
				end
			end
		)
		at += stride
	end
	return count
end

local kerb = -852.4 / 3.4 + 3 * size
local steady = pass(-3, 8, kerb, -22.4, 60, 163 * 0.1 / 3.4)
local hitched = pass(-3, 8, kerb, -22.4, 60, 163 * 0.45 / 3.4)
local felled = 0
for name, count in steady do
	felled += count
	if hitched[name] ~= count then
		fail(
			`a low pilot along a kerb fells {count} {name} at a steady poll but {hitched[name] or 0} after a hitch`
		)
	end
end
if felled < 4 then
	fail(`a low pilot along the east kerb of cell -3/8 fells only {felled} props`)
end

local cells, props, most = 0, 0, 0
for x = -40, 40, 5 do
	for z = -44, 44, 4 do
		local cell = Layout.Describe(x, z, seed, radius, size)
		local field = Knock.Field(cell)
		cells += 1
		props += field.Count
		most = math.max(most, field.Count)
		if field.Count >= Ledger.Indices then
			fail(`cell {x}/{z} has {field.Count} props, more than a ledger id can index`)
		end
		if
			#field.Boxes ~= field.Count * 4
			or #field.Spots ~= field.Count * 5
			or #field.Tall ~= field.Count
		then
			fail(`cell {x}/{z} has a ragged field`)
		end
		for index = 1, field.Count do
			local cx, cz = Knock.Centre(field, index)
			local class = Config.Classes[Config.Props[field.Names[index]].Class]
			if class.Tough == math.huge then
				continue
			end
			if math.abs(cx) > size / 2 + 1 or math.abs(cz) > size / 2 + 1 then
				fail(`{field.Names[index]} in cell {x}/{z} has its footprint outside the cell`)
			end
			local hit, swept = false, false
			Knock.Circle(field, cx, cz, 0.2, function(other)
				hit = hit or other == index
			end)
			Knock.Sweep(field, cx - 9, cz - 0.05, cx + 9, cz + 0.05, 0.4, function(other)
				swept = swept or other == index
			end)
			local shot = Knock.Ray(field, cx, field.Tall[index] + 20, cz, 0, -60, 0)
			if not hit or not swept or not shot then
				fail(`{field.Names[index]} in cell {x}/{z} cannot be struck at its own centre`)
			end
			local refused = Knock.Ray(field, cx, field.Tall[index] + 20, cz, 0, -60, 0, function(_, other)
				return other ~= shot
			end)
			if refused == shot then
				fail(`cell {x}/{z} reports a prop the ray was told to skip`)
			end
		end
		local missed = true
		Knock.Circle(field, size * 3, size * 3, 4, function()
			missed = false
		end)
		if not missed then
			fail(`cell {x}/{z} reports a hit far outside the cell`)
		end
	end
end
print(`Knock fields passed for {cells} cells and {props} props (largest cell {most})`)
