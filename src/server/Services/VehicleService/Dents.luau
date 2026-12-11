--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Crumple)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context

local Dents = {}

local kinds = Crumple.Kinds
local toolKinds: { [number]: number } = {
	[Body.Blunt] = kinds.Blunt,
	[Body.Crush] = kinds.Blunt,
	[Body.Fall] = kinds.Blunt,
	[Body.Blast] = kinds.Blunt,
	[Body.Sharp] = kinds.Sharp,
	[Body.Shred] = kinds.Sharp,
	[Body.Tear] = kinds.Sharp,
}
local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Include
local hard: { { Vehicle: Vehicle, At: Vector3, Time: number, Told: boolean } } = {}
local jolts: { [Vehicle]: Crumple.Jolt } = setmetatable({}, { __mode = "k" }) :: any

local function give(vehicle: Vehicle): number
	return Config.Give[vehicle.Row.Name] or 1
end

local function flush(context: Context, vehicle: Vehicle)
	if vehicle.DentsDue then
		return
	end
	vehicle.DentsDue = true
	task.delay(Config.Flush, function()
		vehicle.DentsDue = false
		if context.ByModel[vehicle.Model] == vehicle and #vehicle.Dents > 0 then
			vehicle.Model:SetAttribute(Config.Attribute, Crumple.Encode(vehicle.Dents))
		end
	end)
end

function Dents.Add(
	context: Context,
	vehicle: Vehicle,
	point: Vector3,
	push: Vector3,
	radius: number,
	kind: number,
	snap: boolean
): boolean
	if push.Magnitude < Config.MinDepth or radius <= 0 then
		return false
	end
	local at = if snap then Crumple.Snap(vehicle.Model, vehicle.Chassis.CFrame, point, push, cast) else point
	local dent = { Point = at, Push = push, Radius = radius, Kind = kind }
	if not Crumple.Add(vehicle.Dents, dent) then
		return false
	end
	flush(context, vehicle)
	return true
end

local function pileup(context: Context, vehicle: Vehicle, now: number)
	if table.find(Vehicles.Law, vehicle.Row.Name) or table.find(Vehicles.Rescue, vehicle.Row.Name) then
		return
	end
	local at = vehicle.Chassis.Position
	local others: { [Vehicle]: boolean } = {}
	local count, told = 0, false
	for index = #hard, 1, -1 do
		local entry = hard[index]
		if
			now - entry.Time > Config.Pileup.Window
			or context.ByModel[entry.Vehicle.Model] ~= entry.Vehicle
		then
			table.remove(hard, index)
		elseif entry.Vehicle ~= vehicle and (entry.At - at).Magnitude < Config.Pileup.Radius then
			told = told or entry.Told
			if not others[entry.Vehicle] then
				others[entry.Vehicle] = true
				count += 1
			end
		end
	end
	local report = count > 0 and not told
	table.insert(hard, { Vehicle = vehicle, At = at, Time = now, Told = told or report })
	local law = context.Services.LawService
	if report and law and law.Trouble then
		for _, entry in hard do
			if others[entry.Vehicle] then
				entry.Told = true
			end
		end
		law:Trouble("Pileup", at, nil, count + 1)
	end
end

function Dents.Crash(context: Context, vehicle: Vehicle, before: Vector3, now: number)
	local jolt = jolts[vehicle]
	if not jolt then
		jolt = { Since = 0 }
		jolts[vehicle] = jolt
	end
	if now < vehicle.Eased then
		jolt.From, jolt.Spun = nil, nil
		return
	end
	local row = vehicle.Row
	local spin = vehicle.Spin
	local change, twist, final =
		Crumple.Jolt(jolt, before, vehicle.Velocity, spin - vehicle.Twist, spin, row.CrashSpeed, now)
	if not final or not change or not twist then
		return
	end
	local frame = vehicle.Chassis.CFrame
	local dent = Crumple.Impact(
		jolt,
		vehicle.Model,
		frame,
		frame:VectorToObjectSpace(change),
		frame:VectorToObjectSpace(twist),
		row.CrashSpeed,
		give(vehicle)
	)
	if not dent then
		return
	end
	Dents.Add(context, vehicle, dent.Point, dent.Push, dent.Radius, kinds.Crash, true)
	if change.Magnitude >= row.CrashSpeed then
		pileup(context, vehicle, now)
	end
end

function Dents.Hit(
	context: Context,
	vehicle: Vehicle,
	point: Vector3,
	impulse: Vector3,
	amount: number,
	kind: number?
)
	local dentKind = toolKinds[kind or Body.Blunt]
	if not dentKind or amount <= 0 then
		return
	end
	local frame = vehicle.Chassis.CFrame
	local into = if impulse.Magnitude > 0.01 then impulse.Unit else (frame.Position - point).Unit
	local depth, radius = Crumple.Tool(amount, dentKind, give(vehicle))
	local spot = frame:PointToObjectSpace(point)
	Dents.Add(context, vehicle, spot, frame:VectorToObjectSpace(into) * depth, radius, dentKind, false)
end

function Dents.Blast(context: Context, vehicle: Vehicle, center: Vector3, radius: number, speed: number)
	local frame = vehicle.Chassis.CFrame
	local offset = frame.Position - center
	local near = offset.Magnitude / math.max(radius, 1)
	if near >= 1 or offset.Magnitude < 1e-3 then
		return
	end
	local depth, spread = Crumple.Blast(near, speed, give(vehicle))
	local push = frame:VectorToObjectSpace(offset.Unit)
	local size = vehicle.Model:GetExtentsSize()
	Dents.Add(context, vehicle, -push * size.Magnitude / 2, push * depth, spread, kinds.Blast, true)
end

function Dents.Ram(context: Context, vehicle: Vehicle, at: Vector3, impact: number)
	local frame = vehicle.Chassis.CFrame
	local offset = frame.Position - at
	if offset.Magnitude < 1e-3 then
		return
	end
	local depth, radius = Crumple.Ram(impact, give(vehicle))
	local push = frame:VectorToObjectSpace(offset.Unit)
	Dents.Add(context, vehicle, frame:PointToObjectSpace(at), push * depth, radius, kinds.Blunt, true)
end

function Dents.Strike(context: Context, vehicle: Vehicle, from: Vector3, speed: number): boolean
	local frame = vehicle.Chassis.CFrame
	local offset = frame.Position - from
	if offset.Magnitude < 1e-3 then
		return false
	end
	local depth, radius = Crumple.Crash(speed, vehicle.Row.CrashSpeed, give(vehicle))
	local push = frame:VectorToObjectSpace(offset.Unit)
	return Dents.Add(
		context,
		vehicle,
		frame:PointToObjectSpace(from),
		push * depth,
		radius,
		kinds.Crash,
		true
	)
end

function Dents.Clear(vehicle: Vehicle)
	table.clear(vehicle.Dents)
	vehicle.Model:SetAttribute(Config.Attribute, nil)
end

return Dents
