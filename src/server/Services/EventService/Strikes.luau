--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Forces = require(script.Parent.Forces)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Event = Types.Event
type Drop = EventPlan.Drop

local up = Vector3.yAxis

local function landed(event: Event, t: number, previous: number, visit: (Drop) -> ())
	for _, drop in event.Store.Drops :: { Drop } do
		if Seeded.Crossed(previous, t, drop.Time) then
			visit(drop)
		end
	end
end

local function away(from: Vector3, to: Vector3): Vector3
	local offset = (to - from) * Vector3.new(1, 0, 1)
	return if offset.Magnitude > 0.1 then offset.Unit else Vector3.xAxis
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

local Airstrike: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Drops = EventPlan.Bombs(event.Frame)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 0.8, 8)
		landed(event, t, previous, function(drop)
			local scale = 0.85 + 0.3 * drop.Size
			Forces.Blast(context, event, drop.Point, tune.BlastRadius * scale, tune.Power * scale, Body.Blast)
		end)
	end,
}

local MeteorRain: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Drops =
			EventPlan.Drops(event.Frame, tune.Count, tune.From, tune.To, event.Def.Radius, 101)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 1, 8)
		landed(event, t, previous, function(drop)
			local size = 1 + 2 * drop.Size
			local radius = tune.BaseRadius + 3 * size
			local point = drop.Point
			Forces.Blast(context, event, point, radius, tune.Power + 18 * size, Body.Blast)
			for _, body in Forces.Bodies(context, point, radius * 0.6) do
				Forces.Strike(context, event, body, Body.Fire, 8)
			end
		end)
	end,
}

local FireStorm: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Drops =
			EventPlan.Drops(event.Frame, tune.Count, tune.From, tune.To, event.Def.Radius, 111)
		event.Store.BurnAt = 0
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 1, 10)
		landed(event, t, previous, function(drop)
			Forces.Blast(context, event, drop.Point, tune.BlastRadius, tune.Power, Body.Fire)
		end)
		if t < event.Store.BurnAt then
			return
		end
		event.Store.BurnAt = t + 0.5
		for _, drop in event.Store.Drops :: { Drop } do
			if t >= drop.Time and t < drop.Time + tune.Patch then
				for _, body in Forces.Bodies(context, drop.Point, tune.PatchRadius, true) do
					Forces.Strike(context, event, body, Body.Fire, 5)
				end
			end
		end
	end,
}

local SharkRain: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Drops =
			EventPlan.Drops(event.Frame, tune.Count, tune.From, tune.To, event.Def.Radius, 121)
		event.Store.BiteAt = 0
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 1, 8)
		landed(event, t, previous, function(drop)
			local point = drop.Point
			local direct = Forces.Nearest(context, point, 4, true)
			if direct then
				Forces.Hit(context, event, direct, Body.Sharp, 200, up * 20)
			end
			Forces.Blast(context, event, point, tune.BlastRadius, tune.Power, Body.Blunt)
		end)
		if t < event.Store.BiteAt then
			return
		end
		event.Store.BiteAt = t + 0.6
		for _, drop in event.Store.Drops :: { Drop } do
			if t >= drop.Time and t < drop.Time + 4.2 then
				local point = drop.Point
				for _, body in Forces.Bodies(context, point, 7, true) do
					Forces.Hit(
						context,
						event,
						body,
						Body.Sharp,
						14,
						away(point, body.Position) * 12 + up * 10
					)
					context.Services.FxService:Emit(Wire.Goo, body.Position, up, 4)
				end
			end
		end
	end,
}

local Lightning: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Drops =
			EventPlan.Drops(event.Frame, tune.Count, tune.From, tune.To, event.Def.Radius, 141)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 2, 12)
		landed(event, t, previous, function(drop)
			local point = drop.Point
			local struck: { Model } = {}
			for _, body in Forces.Bodies(context, point, tune.Reach, true) do
				Forces.Hit(
					context,
					event,
					body,
					Body.Shock,
					tune.Damage,
					away(point, body.Position) * 10 + up * 18
				)
				table.insert(struck, body.Model)
			end
			local from = point
			for _ = 1, tune.Chain do
				local best, gap = nil, tune.ChainReach
				for _, body in Forces.Bodies(context, from, tune.ChainReach) do
					local distance = (body.Position - from).Magnitude
					if distance < gap and not table.find(struck, body.Model) then
						best, gap = body, distance
					end
				end
				if not best then
					break
				end
				Forces.Strike(context, event, best, Body.Shock, tune.Damage * 0.6)
				context.Services.FxService:Emit(Wire.Zap, best.Position, up, 6)
				table.insert(struck, best.Model)
				from = best.Position
			end
			for _, walker in Forces.Walkers(point, tune.Reach) do
				Forces.Knock(context, walker, away(point, walker.Position) * 14 + up * 16, 1.5)
			end
			for _, part in Forces.Props(context, point, tune.Reach) do
				Forces.Shove(context, event, part, away(point, part.Position) * 18 + up * 20)
			end
			Forces.Wreck(context, point, tune.Reach * 1.4, tune.Damage, 14)
			Forces.Litter(context, point, tune.Reach, up * 30)
		end)
	end,
}

local Fireworks: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Drops = EventPlan.Shells(event.Frame)
	end,
	Step = function(context, event, t, previous)
		if Seeded.Crossed(previous, t, 1) then
			for _, body in Forces.Bodies(context, event.Frame.Center, event.Def.Radius) do
				Forces.Emote(context, body.Model, "Cheer", event.Def.Length - 2)
			end
		end
		landed(event, t, previous, function(drop)
			if EventPlan.Dud(event.Frame, drop.Index) then
				local point = drop.Point + event.Frame.Right * 16
				Forces.Blast(context, event, point, 10, 22, Body.Fire)
			end
		end)
	end,
}

local function nukeRing(context: Context, event: Event, t: number, previous: number)
	local tune = event.Def.Tune
	local zero = EventPlan.GroundZero(event.Frame)
	local radius = math.min(EventPlan.Ring(event.Frame, t), event.Def.Radius)
	local last = EventPlan.Ring(event.Frame, previous)
	if radius <= last or last >= event.Def.Radius then
		return
	end
	local reach = event.Def.Radius
	for _, body in Forces.Bodies(context, zero, radius, true) do
		local offset = body.Position - zero
		local distance = Vector2.new(offset.X, offset.Z).Magnitude
		if distance > last and distance > tune.CoreRadius then
			local share = distance / reach
			local out = tune.OutMax + (tune.OutMin - tune.OutMax) * share
			local velocity = away(zero, body.Position) * out + up * (18 + 34 * (1 - share))
			Forces.Hit(context, event, body, Body.Fire, 3 + 9 * (1 - share), velocity)
		end
	end
	for _, walker in Forces.Walkers(zero, radius) do
		local offset = walker.Position - zero
		if Vector2.new(offset.X, offset.Z).Magnitude > last then
			Forces.Knock(context, walker, away(zero, walker.Position) * 60 + up * 30, 3)
		end
	end
	for _, part in Forces.Props(context, zero, radius) do
		local offset = part.Position - zero
		if Vector2.new(offset.X, offset.Z).Magnitude > last then
			Forces.Shove(context, event, part, away(zero, part.Position) * 70 + up * 30)
		end
	end
end

local Nuke: Types.Handler = {
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		scareOnce(context, event, t, previous, 0.5, 10)
		if Seeded.Crossed(previous, t, tune.Detonate) then
			local zero = EventPlan.GroundZero(event.Frame)
			Forces.Blast(context, event, zero, tune.CoreRadius, tune.CoreDamage * 2.5, Body.Blast)
			for _, body in Forces.Bodies(context, zero, tune.CoreRadius) do
				Forces.Strike(context, event, body, Body.Fire, 12)
			end
			Forces.Wreck(context, zero, tune.CoreRadius * 2.5, tune.CoreDamage, 70)
			Forces.Raze(context, zero, tune.RazeRadius, tune.CoreDamage * 2.5)
			Forces.Litter(context, zero, tune.CoreRadius * 2, up * 60)
		end
		if t >= tune.Detonate then
			nukeRing(context, event, t, previous)
		end
	end,
}

return {
	Airstrike = Airstrike,
	MeteorRain = MeteorRain,
	FireStorm = FireStorm,
	SharkRain = SharkRain,
	Lightning = Lightning,
	Fireworks = Fireworks,
	Nuke = Nuke,
} :: { [string]: Types.Handler }
