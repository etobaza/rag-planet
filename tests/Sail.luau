--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame

local Boats = require("../src/shared/Config/Boats")
local Sail = require("../src/shared/Sandbox/Sail")
local Vehicles = require("../src/shared/Config/Vehicles")

local gravity = 196.2
local step = 1 / 240

local function fail(message: string)
	error(`[defect] Sandbox/Sail.luau: {message}`, 0)
end

type Sim = {
	Kind: string,
	Row: Vehicles.Row,
	Spec: Boats.Hull,
	State: Sail.State,
	Mass: number,
	Inertia: Vector3,
	Offset: Vector3,
	Points: { Vector3 },
	Prop: Vector3,
	Position: Vector3,
	Rotation: CFrame,
	Velocity: Vector3,
	Spin: Vector3,
	Force: Vector3,
	Torque: Vector3,
	Clock: number,
	Wall: number?,
	Wrecked: boolean,
}

local function new(kind: string, lift: number, factor: number): Sim
	local row = Vehicles.Rows[kind]
	local spec = Boats.Hulls[row.Hull :: string]
	local mass = row.Mass
	local length, beam, depth = spec.Length, spec.Beam, spec.Depth
	local chassis = Vector3.new(0, row.Chassis[4], 0)
	local points = {}
	for _, point in spec.Points do
		table.insert(points, Vector3.new(point[1], point[2], point[3]) - chassis)
	end
	local keel = -(spec.Draft + spec.Points[1][2])
	return {
		Kind = kind,
		Row = row,
		Spec = spec,
		State = Sail.New(),
		Mass = mass,
		Inertia = Vector3.new(
			mass * (length * length + depth * depth) / 12,
			mass * (length * length + beam * beam) / 12,
			mass * (beam * beam + depth * depth) / 12
		) * factor,
		Offset = Vector3.new(0, -0.4, 0),
		Points = points,
		Prop = Vector3.new(spec.Prop[1], spec.Prop[2], spec.Prop[3]) - chassis,
		Position = Vector3.new(0, keel + row.Chassis[4] - 0.4 + lift, 0),
		Rotation = CFrame.new(),
		Velocity = Vector3.zero,
		Spin = Vector3.zero,
		Force = Vector3.zero,
		Torque = Vector3.zero,
		Clock = 0,
		Wall = nil,
		Wrecked = false,
	}
end

local function frame(sim: Sim): CFrame
	return CFrame.new(sim.Position) * sim.Rotation * CFrame.new(-sim.Offset)
end

local function keel(sim: Sim): number
	return frame(sim):PointToWorldSpace(Vector3.new(0, -sim.Row.Chassis[4], 0)).Y
end

local function pitch(sim: Sim): number
	return math.deg(math.asin(math.clamp(frame(sim).LookVector.Y, -1, 1)))
end

local function roll(sim: Sim): number
	return math.deg(math.asin(math.clamp(-frame(sim).RightVector.Y, -1, 1)))
end

local function forward(sim: Sim): number
	local look = frame(sim).LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.1 then sim.Velocity:Dot(flat.Unit) else 0
end

local function wall(sim: Sim): (Vector3, Vector3)
	local limit = sim.Wall
	if not limit then
		return Vector3.zero, Vector3.zero
	end
	local size = sim.Row.Chassis
	local here = frame(sim)
	local force, torque = Vector3.zero, Vector3.zero
	local stiff = sim.Mass * 2000
	local damping = 2 * math.sqrt(stiff * sim.Mass) * 0.6
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local at =
					here:PointToWorldSpace(Vector3.new(x * size[1] / 2, y * size[2] / 2, z * size[3] / 2))
				local depth = limit - at.Z
				if depth > 0 then
					local offset = at - sim.Position
					local speed = (sim.Velocity + sim.Spin:Cross(offset)).Z
					local push = Vector3.new(0, 0, math.max(0, stiff * depth - damping * speed))
					force += push
					torque += offset:Cross(push)
				end
			end
		end
	end
	return force, torque
end

local function run(
	sim: Sim,
	seconds: number,
	rate: number,
	input: Sail.Input,
	surface: Sail.Surface,
	watch: ((Sim) -> ())?
)
	local every = math.max(1, math.round(1 / rate / step))
	local ticks = math.round(seconds / step)
	for tick = 1, ticks do
		if (tick - 1) % every == 0 then
			local body: Sail.Body = {
				Frame = frame(sim),
				Center = sim.Position,
				Velocity = sim.Velocity,
				Spin = sim.Spin,
				Mass = sim.Mass,
				Gravity = gravity,
			}
			sim.Force, sim.Torque = Sail.Step(
				sim.Spec,
				sim.Row,
				sim.State,
				body,
				input,
				surface,
				every * step,
				sim.Points,
				sim.Prop,
				sim.Wrecked
			)
		end
		local push, twist = wall(sim)
		sim.Velocity += ((sim.Force + push) / sim.Mass + Vector3.new(0, -gravity, 0)) * step
		local local_ = sim.Rotation:VectorToObjectSpace(sim.Torque + twist)
		local spin = sim.Rotation:VectorToObjectSpace(sim.Spin)
		spin += Vector3.new(local_.X / sim.Inertia.X, local_.Y / sim.Inertia.Y, local_.Z / sim.Inertia.Z) * step
		sim.Spin = sim.Rotation:VectorToWorldSpace(spin)
		sim.Position += sim.Velocity * step
		local angle = sim.Spin.Magnitude * step
		if angle > 1e-9 then
			sim.Rotation = CFrame.fromAxisAngle(sim.Spin.Unit, angle) * sim.Rotation
		end
		sim.Clock += step
		if watch then
			watch(sim)
		end
	end
end

local flat: Sail.Surface = function()
	return 0
end
local idle: Sail.Input = { Throttle = 0, Steer = 0, Brake = false }
local full: Sail.Input = { Throttle = 1, Steer = 0, Brake = false }
local turn: Sail.Input = { Throttle = 1, Steer = 1, Brake = false }
local back: Sail.Input = { Throttle = -1, Steer = 0, Brake = false }

local function report(label: string, values: { [string]: number })
	local keys = {}
	for key in values do
		table.insert(keys, key)
	end
	table.sort(keys)
	local parts = {}
	for _, key in keys do
		table.insert(parts, string.format("%s %.2f", key, values[key]))
	end
	print(`[sail] {label}: {table.concat(parts, ", ")}`)
end

local function rest(kind: string, rate: number, factor: number)
	local sim = new(kind, 1, factor)
	local spec = sim.Spec
	run(sim, 8, rate, idle, flat)
	local depth = -keel(sim)
	report(`{kind} rest at {rate} Hz, inertia x{factor}`, {
		keel = depth,
		pitch = pitch(sim),
		roll = roll(sim),
		heave = sim.Velocity.Y,
	})
	if math.abs(depth - (spec.Draft + spec.Points[1][2])) > 0.25 then
		fail(`{kind} rests {depth} studs deep, expected about {spec.Draft + spec.Points[1][2]}`)
	end
	if math.abs(pitch(sim)) > 1.5 or math.abs(roll(sim)) > 0.5 or math.abs(sim.Velocity.Y) > 0.05 then
		fail(`{kind} does not settle level at {rate} Hz (pitch {pitch(sim)}, roll {roll(sim)})`)
	end
end

local function sprint(kind: string, rate: number): Sim
	local sim = new(kind, 0, 1)
	local reached, airborne, longest, highest, hump = math.huge, 0, 0, -math.huge, 0
	run(sim, 20, rate, full, flat, function(item)
		if reached == math.huge and forward(item) >= item.Row.Top * 0.6 then
			reached = item.Clock
		end
		airborne = if item.State.Wet <= 0 then airborne + step else 0
		longest = math.max(longest, airborne)
		highest = math.max(highest, keel(item))
		hump = math.max(hump, pitch(item))
	end)
	local speed = forward(sim)
	report(`{kind} full throttle at {rate} Hz`, {
		top = speed,
		share = speed / sim.Row.Top,
		trim = pitch(sim),
		hump = hump,
		keel = keel(sim),
		sixty = reached,
		airborne = longest,
	})
	if speed < sim.Row.Top * 0.9 or speed > sim.Row.Top * 1.03 then
		fail(`{kind} tops out at {speed}, row top is {sim.Row.Top}`)
	end
	if pitch(sim) < 0.3 or pitch(sim) > 7 then
		fail(`{kind} runs at {pitch(sim)} degrees of trim on the plane`)
	end
	if hump > 12 or hump < pitch(sim) then
		fail(`{kind} rears {hump} degrees getting on the plane`)
	end
	if longest > 0.15 or highest > 1.5 then
		fail(`{kind} leaves the water on a flat sea ({longest} s, keel {highest})`)
	end
	return sim
end

local function carve(kind: string, rate: number, factor: number)
	local sim = new(kind, 0, factor)
	run(sim, 12, rate, full, flat)
	local before = forward(sim)
	local most, slip = 0, 0
	run(sim, 5, rate, turn, flat, function(item)
		most = math.max(most, math.abs(roll(item)))
		local look = frame(item).LookVector
		local side = Vector3.new(-look.Z, 0, look.X).Unit
		slip = math.max(slip, math.abs(item.Velocity:Dot(side)) / math.max(math.abs(forward(item)), 1))
	end)
	report(`{kind} hard turn at {rate} Hz, inertia x{factor}`, {
		entry = before,
		exit = forward(sim),
		yaw = sim.Spin.Y,
		bank = roll(sim),
		peak = most,
		slip = slip,
	})
	if sim.Spin.Y > -0.4 then
		fail(`{kind} does not turn right on full right steer (yaw rate {sim.Spin.Y})`)
	end
	if roll(sim) < 3 or most > 22 then
		fail(`{kind} banks {roll(sim)} (peak {most}) degrees in a hard turn`)
	end
	if slip > 0.3 then
		fail(`{kind} slides sideways in a turn (slip {slip})`)
	end
	if forward(sim) < before * 0.4 then
		fail(`{kind} bleeds too much speed in a turn ({before} to {forward(sim)})`)
	end
end

local function drop(kind: string, rate: number)
	local sim = new(kind, 10, 1)
	local deepest, rebound, done = math.huge, -math.huge, false
	run(sim, 6, rate, idle, flat, function(item)
		deepest = math.min(deepest, keel(item))
		if item.Clock > 0.6 then
			rebound = math.max(rebound, keel(item))
		end
		done = item.Clock > 5 and math.abs(item.Velocity.Y) < 0.2
	end)
	report(
		`{kind} drop from 10 studs at {rate} Hz`,
		{ deepest = deepest, rebound = rebound, final = keel(sim) }
	)
	if deepest < -sim.Spec.Depth - 1.5 then
		fail(`{kind} plunges to {deepest} after a 10 stud drop`)
	end
	if rebound > 1.5 then
		fail(`{kind} bounces {rebound} studs clear of the water after a drop`)
	end
	if not done then
		fail(`{kind} is still heaving 5 s after a drop`)
	end
end

local function beach(kind: string)
	local sim = new(kind, 0, 1)
	run(sim, 10, 60, full, flat)
	sim.Wall = sim.Position.Z - 60
	local rise, tilt, tip = -math.huge, 0, 0
	run(sim, 6, 60, full, flat, function(item)
		rise = math.max(rise, keel(item))
		tilt = math.max(tilt, math.abs(pitch(item)))
		tip = math.max(tip, math.abs(roll(item)))
	end)
	report(`{kind} beaching on a quay wall`, { speed = forward(sim), rise = rise, pitch = tilt, roll = tip })
	if math.abs(forward(sim)) > 6 or rise > 2.5 or tilt > 20 or tip > 10 then
		fail(`{kind} climbs or flips against a quay wall`)
	end
end

local function chop(kind: string)
	local sim = new(kind, 0, 1)
	run(sim, 10, 60, full, flat)
	local start = sim.Clock
	local marks: { Sail.Mark } = {}
	for index = 0, 8 do
		table.insert(marks, {
			X = 30 + index * 5,
			Z = sim.Position.Z - 140 - index * 6,
			At = start - 0.8,
			Height = Boats.Wake.Height,
		})
	end
	local surface: Sail.Surface = function(x, z)
		return Sail.Chop(marks, x, z, sim.Clock)
	end
	local high, tilt, wet = -math.huge, 0, math.huge
	run(sim, 3, 60, full, surface, function(item)
		high = math.max(high, keel(item))
		tilt = math.max(tilt, math.abs(pitch(item)))
		wet = math.min(wet, item.State.Wet)
	end)
	report(`{kind} crossing a wake`, { keel = high, pitch = tilt, wet = wet })
	if high > 2 or tilt > 12 then
		fail(`{kind} is thrown by a wake (keel {high}, pitch {tilt})`)
	end
end

local function swell(kind: string)
	local sim = new(kind, 0, 1)
	local surface: Sail.Surface = function(x, z)
		return Sail.Swell(x, z, sim.Clock)
	end
	run(sim, 4, 60, idle, surface)
	local low, high, tip = math.huge, -math.huge, 0
	run(sim, 8, 60, idle, surface, function(item)
		low, high = math.min(low, keel(item)), math.max(high, keel(item))
		tip = math.max(tip, math.abs(roll(item)))
	end)
	report(`{kind} bobbing on the swell`, { heave = high - low, roll = tip })
	if high - low > 0.9 or high - low < 0.05 or tip > 3 then
		fail(`{kind} rides the swell badly (heave {high - low}, roll {tip})`)
	end
end

local function reverse(kind: string)
	local sim = new(kind, 0, 1)
	run(sim, 8, 60, back, flat)
	report(`{kind} reverse`, { speed = forward(sim) })
	if forward(sim) > -sim.Row.Reverse * 0.5 or forward(sim) < -sim.Row.Reverse * 1.05 then
		fail(`{kind} reverses at {forward(sim)}, row reverse is {sim.Row.Reverse}`)
	end
end

local function wreck(kind: string)
	local sim = new(kind, 0, 1)
	sim.Wrecked = true
	run(sim, sim.Spec.Sink + 4, 60, full, flat)
	report(`{kind} wrecked`, { keel = keel(sim), speed = forward(sim) })
	if keel(sim) > -sim.Spec.Depth * 2 then
		fail(`{kind} does not sink once wrecked (keel {keel(sim)})`)
	end
end

for _, kind in { "Speedboat", "PatrolBoat" } do
	local row = Vehicles.Rows[kind]
	if not row.Hull or not Boats.Hulls[row.Hull] or row.Library ~= "Boats" or #row.Wheels ~= 0 then
		fail(`{kind} must be a hull row in the Boats library`)
	end
	rest(kind, 60, 1)
	rest(kind, 20, 1)
	rest(kind, 30, 0.7)
	rest(kind, 30, 1.5)
	sprint(kind, 60)
	sprint(kind, 20)
	carve(kind, 60, 1)
	carve(kind, 20, 1)
	carve(kind, 30, 0.7)
	carve(kind, 30, 1.5)
	drop(kind, 60)
	drop(kind, 20)
	beach(kind)
	chop(kind)
	swell(kind)
	reverse(kind)
	wreck(kind)
end
