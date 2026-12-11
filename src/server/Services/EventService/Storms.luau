--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Forces = require(script.Parent.Forces)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Event = Types.Event

local up = Vector3.yAxis

local function flatten(vector: Vector3): (Vector3, number)
	local level = Vector3.new(vector.X, 0, vector.Z)
	local length = level.Magnitude
	return if length > 0.05 then level / length else Vector3.xAxis, length
end

local function scareOnce(
	context: Context,
	event: Event,
	t: number,
	previous: number,
	at: number,
	seconds: number
)
	if Seeded.Crossed(previous, t, at) then
		Forces.Scare(context, event, event.Frame.Center, event.Def.Radius + 60, seconds)
	end
end

local function every(event: Event, key: string, t: number, interval: number): boolean
	if t < (event.Store[key] or 0) then
		return false
	end
	event.Store[key] = t + interval
	return true
end

local function fling(context: Context, event: Event, body: Types.Body, radial: Vector3, tangent: Vector3)
	local tune = event.Def.Tune
	local angle = context.Random:NextNumber(-0.6, 0.6)
	local direction = (radial * math.cos(angle) + tangent * math.sin(angle)).Unit
	local speed = context.Random:NextNumber(tune.FlingMin, tune.FlingMax)
	Forces.Hit(context, event, body, Body.Blunt, 6, direction * speed + up * 24)
	event.Store.Flung[body.Model] = os.clock() + 3
	event.Store.Caught[body.Model] = nil
end

local function vortex(context: Context, event: Event, body: Types.Body, base: Vector3, strength: number)
	local tune = event.Def.Tune
	local radial, distance = flatten(body.Position - base)
	local tangent = up:Cross(radial)
	if distance < tune.Width * 0.45 then
		Forces.Topple(context, body)
		local caught = event.Store.Caught[body.Model]
		local now = os.clock()
		if not caught then
			caught = now
			event.Store.Caught[body.Model] = now
		end
		local height = body.Position.Y - base.Y
		if height > tune.Height * 0.7 or now - caught > context.Random:NextNumber(1.8, 3.4) then
			fling(context, event, body, radial, tangent)
			return
		end
		local target = tangent * 55 * strength - radial * 12 * strength + up * tune.Lift * strength
		Forces.Steer(context, event, body, target, 0.4)
	else
		if distance < tune.Width * 0.7 then
			Forces.Topple(context, body)
		end
		Forces.Steer(context, event, body, (tangent * 25 - radial * 18) * strength, 0.2)
	end
end

local Tornado: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Flung = {}
		event.Store.Caught = {}
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, tune.Form, 10)
		local strength = EventPlan.Funnel(event.Frame, t)
		if strength < 0.1 then
			return
		end
		local base = EventPlan.Tornado(event.Frame, t)
		local now = os.clock()
		for _, body in Forces.Bodies(context, base, tune.Width, true) do
			if (event.Store.Flung[body.Model] or 0) < now then
				vortex(context, event, body, base, strength)
			end
		end
		for _, walker in Forces.Walkers(base, tune.Width * 0.5) do
			local radial = flatten(walker.Position - base)
			Forces.Knock(context, walker, up:Cross(radial) * 50 + up * 40, 3)
		end
		if every(event, "PropsAt", t, 0.25) then
			for _, part in Forces.Props(context, base, tune.Width * 0.6) do
				local radial = flatten(part.Position - base)
				Forces.Shove(context, event, part, up:Cross(radial) * 40 + up * 30)
			end
			Forces.Litter(context, base, tune.Width * 0.35, event.Frame.Right * 40 * strength + up * 30)
		end
		if every(event, "WreckAt", t, 1.5) then
			Forces.Wreck(context, base, tune.Width * 0.5, 30 * strength, 45)
		end
	end,
}

local BlackHole: Types.Handler = {
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		local hole = EventPlan.Hole(event.Frame)
		local radius = event.Def.Radius
		scareOnce(context, event, t, previous, 0.5, 12)
		if Seeded.Crossed(previous, t, tune.Burst) then
			Forces.Blast(context, event, hole, radius, tune.BurstPower, Body.Blast)
			return
		end
		if t < tune.Grow * 0.5 or t >= tune.Burst then
			return
		end
		for _, body in Forces.Bodies(context, hole, radius) do
			Forces.Topple(context, body)
			local offset = hole - body.Position
			local distance = offset.Magnitude
			local toward = if distance > 0.1 then offset / distance else up
			local tangent = up:Cross(toward)
			tangent = if tangent.Magnitude > 0.05 then tangent.Unit else Vector3.xAxis
			local share = 1 - distance / radius
			local target = if distance < 9
				then tangent * 35 + toward * 6
				else toward * (tune.Pull * share + 25) + tangent * tune.Spin * share
			Forces.Steer(context, event, body, target, 0.3)
		end
		for _, walker in Forces.Walkers(hole, radius * 0.6) do
			Forces.Knock(context, walker, (hole - walker.Position).Unit * 40, 2.5)
		end
		if every(event, "PropsAt", t, 0.5) then
			for _, part in Forces.Props(context, hole, radius) do
				Forces.Shove(context, event, part, (hole - part.Position).Unit * 30)
			end
			Forces.Litter(context, hole, radius * 0.35, up * 45)
		end
	end,
}

local ZeroGravity: Types.Handler = {
	Gravity = function(event, t)
		return EventPlan.Gravity(event.Frame, t)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		if not Seeded.Crossed(previous, t, tune.Fall + tune.Ease * 0.5) then
			return
		end
		for _, body in Forces.Bodies(context, event.Frame.Center, event.Def.Radius) do
			Forces.Topple(context, body)
			local drift = Vector3.new(context.Random:NextNumber(-4, 4), 0, context.Random:NextNumber(-4, 4))
			Forces.Push(context, event, body, up * context.Random:NextNumber(6, 14) + drift)
		end
		for _, part in Forces.Props(context, event.Frame.Center, 160) do
			Forces.Shove(context, event, part, up * context.Random:NextNumber(5, 10))
		end
	end,
}

local function wavePass(context: Context, event: Event, t: number, previous: number)
	local tune = event.Def.Tune
	local frame = event.Frame
	local front, last = EventPlan.Front(frame, t), EventPlan.Front(frame, previous)
	local push = -frame.Forward * tune.Out + up * tune.Up
	local hit: { [Model]: boolean } = event.Store.Hit
	for _, body in Forces.Bodies(context, frame.Center, event.Def.Radius + 40, true) do
		local offset = body.Position - frame.Center
		local along = offset:Dot(frame.Forward)
		if
			not hit[body.Model]
			and along <= last + 6
			and along > front - 3
			and math.abs(offset:Dot(frame.Right)) < 280
		then
			hit[body.Model] = true
			Forces.Topple(context, body)
			Forces.Extinguish(context, body)
			Forces.Hit(context, event, body, Body.Blunt, 4, push)
		end
	end
	for _, walker in Forces.Walkers(frame.Center, event.Def.Radius + 40) do
		local along = (walker.Position - frame.Center):Dot(frame.Forward)
		if along <= last + 6 and along > front - 3 then
			Forces.Knock(context, walker, push, 2.5)
		end
	end
end

local function floodStreet(context: Context, event: Event, t: number, front: number)
	local frame = event.Frame
	for side = -1, 1 do
		local point = EventPlan.Point(frame, front, side * 34)
		Forces.Litter(context, point, 22, -frame.Forward * 30 + up * 6)
	end
	if every(event, "WreckAt", t, 1) then
		Forces.Wreck(context, EventPlan.Point(frame, front + 24, 0), 70, 30, 40)
	end
end

local Tsunami: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Hit = {}
	end,
	Step = function(context, event, t, previous)
		local frame = event.Frame
		scareOnce(context, event, t, previous, 1, 10)
		if t > 1 then
			wavePass(context, event, t, previous)
		end
		if not every(event, "FloodAt", t, 0.5) then
			return
		end
		local front = EventPlan.Front(frame, t)
		local flooded = t > 2 and t < event.Def.Length - 3
		for _, body in Forces.Bodies(context, frame.Center, event.Def.Radius + 40, true) do
			if flooded and (body.Position - frame.Center):Dot(frame.Forward) > front then
				Forces.Extinguish(context, body)
				Forces.Push(context, event, body, -frame.Forward * 4 + up * 3)
			end
		end
		for _, part in Forces.Props(context, EventPlan.Point(frame, front, 0), 40) do
			Forces.Shove(context, event, part, -frame.Forward * 40 + up * 10)
		end
		if t > 1 and front > -event.Def.Tune.Finish then
			floodStreet(context, event, t, front)
		end
	end,
}

local function quakeBounce(context: Context, event: Event, strength: number)
	local tune = event.Def.Tune
	local random = context.Random
	for _, body in Forces.Bodies(context, event.Frame.Center, event.Def.Radius, true) do
		if random:NextNumber() < 0.3 * strength then
			Forces.Topple(context, body)
		end
		local jitter = Vector3.new(random:NextNumber(-6, 6), 0, random:NextNumber(-6, 6)) * strength
		Forces.Push(context, event, body, up * tune.Bounce * strength * random:NextNumber(0.4, 1) + jitter)
	end
	for _, part in Forces.Props(context, event.Frame.Center, 140) do
		Forces.Shove(context, event, part, up * tune.Bounce * 0.8 * strength * random:NextNumber(0.5, 1))
	end
end

local Earthquake: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Cracks = EventPlan.Cracks(event.Frame)
		event.Store.Jolts = EventPlan.Jolts(event.Frame)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, tune.From, 12)
		local strength = EventPlan.Quake(event.Frame, t)
		if strength > 0.05 and every(event, "BounceAt", t, 0.25) then
			quakeBounce(context, event, strength)
		end
		for _, at in event.Store.Jolts :: { number } do
			if Seeded.Crossed(previous, t, at) then
				for _, body in Forces.Bodies(context, event.Frame.Center, event.Def.Radius, true) do
					Forces.Topple(context, body)
					Forces.Push(context, event, body, up * tune.JoltUp * context.Random:NextNumber(0.7, 1))
				end
				for _, walker in Forces.Walkers(event.Frame.Center, event.Def.Radius) do
					Forces.Knock(context, walker, up * 20, 2)
				end
				Forces.Wreck(context, event.Frame.Center, 110, 24, 16)
				Forces.Litter(context, event.Frame.Center, 90, up * tune.JoltUp)
			end
		end
		for _, crack in event.Store.Cracks :: { EventPlan.Drop } do
			if Seeded.Crossed(previous, t, crack.Time) then
				for _, body in Forces.Bodies(context, crack.Point, 12, true) do
					Forces.Hit(context, event, body, Body.Blunt, 6, up * 30)
				end
			end
		end
	end,
}

local FlashFreeze: Types.Handler = {
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 0.5, 6)
		local radius = math.min(EventPlan.Freeze(event.Frame, t), event.Def.Radius)
		local last = EventPlan.Freeze(event.Frame, previous)
		if radius <= last or last >= event.Def.Radius then
			return
		end
		local center = event.Frame.Center
		for _, body in Forces.Bodies(context, center, radius, true) do
			local offset = body.Position - center
			if Vector2.new(offset.X, offset.Z).Magnitude > last then
				Forces.Strike(context, event, body, Body.Cold, tune.Cold)
			end
		end
		for _, walker in Forces.Walkers(center, radius) do
			local offset = walker.Position - center
			if Vector2.new(offset.X, offset.Z).Magnitude > last then
				Forces.Knock(context, walker, up * 6, 2)
			end
		end
	end,
}

return {
	Tornado = Tornado,
	BlackHole = BlackHole,
	ZeroGravity = ZeroGravity,
	Tsunami = Tsunami,
	Earthquake = Earthquake,
	FlashFreeze = FlashFreeze,
} :: { [string]: Types.Handler }
