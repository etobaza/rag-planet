--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Events = require(ReplicatedStorage.Config.Events)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Street = require(ReplicatedStorage.Sandbox.Street)

export type Frame = {
	Def: Events.Event,
	Seed: number,
	Start: number,
	Center: Vector3,
	Heading: number,
	Forward: Vector3,
	Right: Vector3,
	Lane: Street.Lane?,
}

export type Drop = {
	Index: number,
	Time: number,
	Point: Vector3,
	Size: number,
}

local EventPlan = {}
local tau = math.pi * 2
local margin = 40

local function flat(vector: Vector3): Vector3
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 1e-3 then level.Unit else Vector3.zAxis
end

function EventPlan.Clamp(position: Vector3, inset: number): Vector3
	local offset = Site.Local(position)
	local halfX = math.max(0, Site.Size.X / 2 - inset)
	local halfZ = math.max(0, Site.Size.Y / 2 - inset)
	return Site.World(math.clamp(offset.X, -halfX, halfX), math.clamp(offset.Z, -halfZ, halfZ), 0)
end

function EventPlan.Frame(
	def: Events.Event,
	seed: number,
	start: number,
	center: Vector3,
	heading: number
): Frame
	local forward = Vector3.new(math.sin(heading), 0, math.cos(heading))
	return {
		Def = def,
		Seed = seed,
		Start = start,
		Center = center,
		Heading = heading,
		Forward = forward,
		Right = forward:Cross(Vector3.yAxis),
		Lane = Street.Lane(center, heading),
	}
end

function EventPlan.Ground(point: Vector3): Vector3
	return Vector3.new(point.X, Street.Height(point), point.Z)
end

function EventPlan.Point(frame: Frame, ahead: number, side: number, up: number?): Vector3
	return frame.Center + frame.Forward * ahead + frame.Right * side + Vector3.new(0, up or 0, 0)
end

local function squeeze(value: number, room: number, span: number): number
	return math.clamp(value * math.min(1, room / span), -room, room)
end

function EventPlan.Inside(frame: Frame, position: Vector3): Vector3
	local lane = frame.Lane
	if not lane then
		return EventPlan.Clamp(position, margin)
	end
	local offset, span = position - frame.Center, frame.Def.Radius
	local ahead, side = offset:Dot(frame.Forward), offset:Dot(frame.Right)
	ahead = squeeze(ahead, if ahead < 0 then lane.Behind else lane.Ahead, span)
	return EventPlan.Ground(EventPlan.Point(frame, ahead, squeeze(side, lane.Half, span)))
end

function EventPlan.Fit(frame: Frame, position: Vector3): Vector3
	return if frame.Lane then EventPlan.Inside(frame, position) else position
end

function EventPlan.Drops(
	frame: Frame,
	count: number,
	from: number,
	to: number,
	radius: number,
	channel: number
): { Drop }
	local drops = table.create(count)
	local times = Seeded.Times(frame.Seed, count, from, to, channel)
	for index = 1, count do
		local x, z = Seeded.Disc(frame.Seed, index, channel + 1, radius)
		drops[index] = {
			Index = index,
			Time = times[index],
			Point = EventPlan.Inside(frame, frame.Center + Vector3.new(x, 0, z)),
			Size = Seeded.Unit(frame.Seed, index, channel + 3),
		}
	end
	return drops
end

function EventPlan.Bombs(frame: Frame): { Drop }
	local tune = frame.Def.Tune
	local count = tune.Bombs
	local drops = table.create(count)
	for index = 1, count do
		local along = (index - 1) / math.max(count - 1, 1)
		local side = Seeded.Range(frame.Seed, index, 11, -22, 22) + (index % 3 - 1) * 26
		drops[index] = {
			Index = index,
			Time = tune.From + (tune.To - tune.From) * along,
			Point = EventPlan.Inside(frame, EventPlan.Point(frame, (along - 0.5) * tune.Line, side)),
			Size = Seeded.Unit(frame.Seed, index, 12),
		}
	end
	return drops
end

function EventPlan.Sky(frame: Frame): Vector3
	local tilt = Seeded.Range(frame.Seed, 0, 5, 0.35, 0.7)
	local spin = Seeded.Range(frame.Seed, 0, 6, -0.6, 0.6)
	local across = frame.Forward * math.cos(spin) + frame.Right * math.sin(spin)
	return (Vector3.yAxis + across * tilt).Unit
end

function EventPlan.Tornado(frame: Frame, t: number): Vector3
	local x, z = Seeded.Wander(frame.Seed, t, frame.Def.Radius * 0.6, 0.14)
	local approach = 1 - Seeded.Smooth(t / 12)
	return EventPlan.Inside(frame, frame.Center + frame.Forward * 90 * approach + Vector3.new(x, 0, z))
end

function EventPlan.Hole(frame: Frame): Vector3
	local tune = frame.Def.Tune
	return EventPlan.Inside(frame, EventPlan.Point(frame, tune.Ahead, 0)) + Vector3.new(0, tune.Height, 0)
end

function EventPlan.GroundZero(frame: Frame): Vector3
	return EventPlan.Inside(frame, EventPlan.Point(frame, frame.Def.Tune.Ahead, 0))
end

function EventPlan.Ring(frame: Frame, t: number): number
	local tune = frame.Def.Tune
	return math.max(0, t - tune.Detonate) * tune.Ring
end

function EventPlan.Front(frame: Frame, t: number): number
	local tune = frame.Def.Tune
	return tune.Start - tune.Speed * math.max(0, t - 1)
end

local function edge(frame: Frame, index: number, channel: number): Vector3
	local angle = Seeded.Range(frame.Seed, index, channel, -1.1, 1.1)
	local direction = frame.Forward * math.cos(angle) + frame.Right * math.sin(angle)
	return EventPlan.Inside(frame, frame.Center + direction * (frame.Def.Radius + 60))
end

function EventPlan.Roam(frame: Frame, index: number, t: number): Vector3
	local def = frame.Def
	local tune = def.Tune
	local seed = Seeded.Mix(frame.Seed, index, 21)
	local x, z = Seeded.Wander(seed, t, def.Radius * 0.7, tune.Pace or 0.4)
	local roam = EventPlan.Inside(frame, frame.Center + Vector3.new(x, 0, z))
	local gate = edge(frame, index, 22)
	local enter = Seeded.Smooth((t - Seeded.Range(frame.Seed, index, 23, 0, 1.5)) / 3.5)
	local leave = Seeded.Smooth((t - def.Length + 3.5) / 3)
	local spot = gate:Lerp(roam, enter)
	return spot:Lerp(gate, leave)
end

function EventPlan.Narrow(frame: Frame): number
	local lane = frame.Lane
	return if lane then math.min(1, lane.Half / (frame.Def.Tune.Spread / 2 + 8)) else 1
end

function EventPlan.Charge(frame: Frame, index: number, t: number): Vector3
	local tune = frame.Def.Tune
	local columns = 8
	local row = (index - 1) // columns
	local column = (index - 1) % columns
	local lane = (column / (columns - 1) - 0.5) * tune.Spread + Seeded.Range(frame.Seed, index, 31, -5, 5)
	local wobble = math.sin(t * 1.7 + Seeded.Range(frame.Seed, index, 32, 0, tau)) * 2.5
	local ahead = 250 + row * 11 + Seeded.Range(frame.Seed, index, 33, -4, 4) - tune.Speed * t
	return EventPlan.Point(frame, ahead, (lane + wobble) * EventPlan.Narrow(frame))
end

function EventPlan.Pool(frame: Frame, pool: number): Vector3
	local x, z = Seeded.Disc(frame.Seed, pool, 41, frame.Def.Radius * 0.55)
	return EventPlan.Inside(frame, frame.Center + frame.Forward * 30 + Vector3.new(x, 0, z))
end

function EventPlan.Lurk(frame: Frame, index: number, t: number): Vector3
	local tune = frame.Def.Tune
	local pool = EventPlan.Pool(frame, (index - 1) % tune.Pools + 1)
	local angle = Seeded.Range(frame.Seed, index, 42, 0, tau) + math.sin(t * 0.4 + index) * 0.6
	local emerge = Seeded.Range(frame.Seed, index, 43, 1.5, 4)
	local reach = tune.Inland * Seeded.Envelope(t - emerge, 2.5, frame.Def.Length - emerge - 6, 2.5)
	local surge = math.max(0, math.sin(t * 0.9 + index * 1.3)) * 5
	return pool + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (reach + surge * math.min(1, reach / 6))
end

function EventPlan.Nest(frame: Frame): Vector3
	return EventPlan.Inside(frame, EventPlan.Point(frame, 28, 0))
end

function EventPlan.Slither(frame: Frame, index: number, t: number): Vector3
	local tune = frame.Def.Tune
	local nest = EventPlan.Nest(frame)
	local leave = Seeded.Range(frame.Seed, index, 51, 0.5, 3.5)
	local active = math.max(0, t - leave)
	local seed = Seeded.Mix(frame.Seed, index, 52)
	local spread = math.min(frame.Def.Radius * 0.8, active * tune.Speed)
	local x, z = Seeded.Wander(seed, active, spread, 0.5)
	local angle = Seeded.Range(frame.Seed, index, 53, 0, tau)
	local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * spread * 0.6
	local home = Seeded.Smooth((t - frame.Def.Length + 4) / 3.5)
	return nest:Lerp(EventPlan.Inside(frame, nest + out + Vector3.new(x, 0, z) * 0.7), 1 - home)
end

function EventPlan.Swarm(frame: Frame, index: number, t: number): Vector3
	local tune = frame.Def.Tune
	local hive = EventPlan.Nest(frame) + Vector3.new(0, 6, 0)
	local seed = Seeded.Mix(frame.Seed, index, 61)
	local x, z = Seeded.Wander(seed, t, frame.Def.Radius * 0.75, tune.Pace)
	local out = Seeded.Smooth((t - tune.From) / 2.5) * (1 - Seeded.Smooth((t - tune.To) / 2))
	local bob = 4 + math.sin(t * 2.3 + index) * 1.5
	local roam = EventPlan.Inside(frame, frame.Center + Vector3.new(x, 0, z)) + Vector3.new(0, bob, 0)
	return hive:Lerp(roam, out)
end

function EventPlan.Stride(frame: Frame, t: number, walk: number): Vector3
	local length = frame.Def.Length
	local outer = EventPlan.Inside(frame, EventPlan.Point(frame, 230, 0))
	local inner = EventPlan.Inside(frame, EventPlan.Point(frame, 40, 0))
	local arrive = Seeded.Smooth(t / walk)
	local depart = Seeded.Smooth((t - length + walk * 0.8) / (walk * 0.8))
	local sway = math.sin(t * 0.5) * 18 * arrive * (1 - depart)
	return outer:Lerp(inner, arrive):Lerp(outer, depart) + frame.Right * sway
end

function EventPlan.Facing(spot: (t: number) -> Vector3, t: number, fallback: Vector3): Vector3
	local here = spot(t)
	local ahead = spot(t + 0.15) - here
	local level = Vector3.new(ahead.X, 0, ahead.Z)
	return if level.Magnitude > 0.05 then level.Unit else flat(fallback)
end

function EventPlan.Shells(frame: Frame): { Drop }
	local tune = frame.Def.Tune
	local shells = EventPlan.Drops(frame, tune.Shells, tune.From, tune.To, frame.Def.Radius, 71)
	for index = 1, tune.Finale do
		local x, z = Seeded.Disc(frame.Seed, index, 75, frame.Def.Radius * 0.6)
		table.insert(shells, {
			Index = #shells + 1,
			Time = tune.To + 1 + Seeded.Range(frame.Seed, index, 76, 0, 1.6),
			Point = EventPlan.Inside(frame, frame.Center + Vector3.new(x, 0, z)),
			Size = 0.6 + Seeded.Unit(frame.Seed, index, 77) * 0.4,
		})
	end
	return shells
end

function EventPlan.Dud(frame: Frame, shell: number): boolean
	local tune = frame.Def.Tune
	return shell <= tune.Shells and shell % math.max(1, tune.Shells // tune.Duds) == 0
end

function EventPlan.Cracks(frame: Frame): { Drop }
	local tune = frame.Def.Tune
	local cracks = table.create(tune.Cracks)
	for index = 1, tune.Cracks do
		local angle = tau * (index - 1) / tune.Cracks + Seeded.Range(frame.Seed, index, 81, -0.2, 0.2)
		local reach = Seeded.Range(frame.Seed, index, 82, 30, frame.Def.Radius * 0.55)
		cracks[index] = {
			Index = index,
			Time = tune.From + Seeded.Range(frame.Seed, index, 83, 0, 3),
			Point = EventPlan.Fit(
				frame,
				frame.Center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
			),
			Size = Seeded.Range(frame.Seed, index, 84, 0.6, 1),
		}
	end
	return cracks
end

function EventPlan.Jolts(frame: Frame): { number }
	local tune = frame.Def.Tune
	return Seeded.Times(frame.Seed, tune.Jolts, tune.From + 1, tune.To - 1, 91)
end

function EventPlan.Beats(frame: Frame, index: number, every: number): { number }
	local count = math.max(1, math.floor(frame.Def.Length / every))
	return Seeded.Times(Seeded.Mix(frame.Seed, index, 95), count, 3, frame.Def.Length - 4, 96)
end

function EventPlan.Acts(frame: Frame): { [string]: { number } }
	local walk = frame.Def.Tune.Walk
	if frame.Def.Key == "GiantDummy" then
		return {
			Stomp = { walk + 0.8, walk + 6.8 },
			Throw = { walk + 2.4, walk + 4.2 },
			Sweep = { walk + 5.8 },
		}
	end
	return {
		Roar = { walk + 0.8, walk + 11 },
		Chomp = { walk + 3, walk + 7.5 },
		Tail = { walk + 5.5 },
		Stomp = { walk + 9.5 },
	}
end

function EventPlan.Busy(times: { number }, t: number, length: number): number
	for _, at in times do
		if t >= at and t < at + length then
			return (t - at) / length
		end
	end
	return -1
end

function EventPlan.Height(frame: Frame, index: number): number
	local tune = frame.Def.Tune
	return Seeded.Range(frame.Seed, index, 131, tune.LowHeight, tune.HighHeight)
end

function EventPlan.Gravity(frame: Frame, t: number): number
	local tune = frame.Def.Tune
	local down = Seeded.Smooth((t - tune.Fall) / tune.Ease)
	local up = Seeded.Smooth((t - tune.Float) / tune.Return)
	return 1 - (1 - tune.Floor) * down * (1 - up)
end

function EventPlan.Funnel(frame: Frame, t: number): number
	local tune = frame.Def.Tune
	return Seeded.Envelope(t - tune.Form, 2.5, tune.Calm - tune.Form - 2.5, 3)
end

function EventPlan.Quake(frame: Frame, t: number): number
	local tune = frame.Def.Tune
	return Seeded.Envelope(t - tune.From, 1.5, tune.To - tune.From - 3, 1.5)
end

function EventPlan.Freeze(frame: Frame, t: number): number
	local tune = frame.Def.Tune
	return math.max(0, (t - tune.Wave) / tune.Spread) * frame.Def.Radius
end

return table.freeze(EventPlan)
