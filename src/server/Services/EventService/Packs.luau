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
type Locate = (frame: EventPlan.Frame, index: number, t: number) -> Vector3
type Attack = (context: Context, event: Event, body: Types.Body, position: Vector3, facing: Vector3) -> ()
type Beat = (context: Context, event: Event, position: Vector3) -> ()
type Pack = {
	Locate: Locate,
	Count: string?,
	Reach: string,
	Every: string?,
	Attack: Attack,
	Beat: number?,
	OnBeat: Beat?,
}

local up = Vector3.yAxis
local limbs = { "LeftLowerLeg", "RightLowerLeg", "LeftLowerArm", "RightLowerArm" }

local function away(from: Vector3, to: Vector3): Vector3
	local offset = (to - from) * Vector3.new(1, 0, 1)
	return if offset.Magnitude > 0.1 then offset.Unit else Vector3.xAxis
end

local function limb(body: Types.Body, index: number): Types.Body
	local part = body.Model:FindFirstChild(limbs[index % #limbs + 1])
	if part and part:IsA("BasePart") and not part:GetAttribute("Severed") then
		return { Model = body.Model, Part = part, Position = part.Position }
	end
	return body
end

local function facingOf(locate: Locate, frame: EventPlan.Frame, index: number, t: number): Vector3
	return EventPlan.Facing(function(at)
		return locate(frame, index, at)
	end, t, -frame.Forward)
end

local function run(pack: Pack, context: Context, event: Event, t: number, previous: number)
	local tune = event.Def.Tune
	local frame = event.Frame
	local ready: { [number]: number } = event.Store.Ready
	local reach = tune[pack.Reach]
	local interval = if pack.Every then tune[pack.Every] else 1
	local beats: { [number]: { number } } = event.Store.Beats
	for index = 1, tune[pack.Count or "Count"] do
		local position = pack.Locate(frame, index, t)
		local onBeat = pack.OnBeat
		if onBeat and beats[index] then
			for _, at in beats[index] do
				if Seeded.Crossed(previous, t, at + (pack.Beat or 0)) then
					onBeat(context, event, position)
				end
			end
		end
		if t < (ready[index] or 0) then
			continue
		end
		local body = Forces.Nearest(context, position, reach, true)
		if body and math.abs(body.Position.Y - position.Y) < 10 then
			ready[index] = t + interval
			pack.Attack(context, event, body, position, facingOf(pack.Locate, frame, index, t))
		end
	end
end

local function handler(pack: Pack, every: number?): Types.Handler
	return {
		Begin = function(_context, event)
			event.Store.Ready = {}
			local beats = {}
			if every then
				for index = 1, event.Def.Tune[pack.Count or "Count"] do
					beats[index] = EventPlan.Beats(event.Frame, index, every)
				end
			end
			event.Store.Beats = beats
		end,
		Step = function(context, event, t, previous)
			if Seeded.Crossed(previous, t, 0.8) then
				Forces.Scare(context, event, event.Frame.Center, event.Def.Radius + 40, 8)
			end
			run(pack, context, event, t, previous)
		end,
	}
end

local function bite(context: Context, event: Event, body: Types.Body, position: Vector3, facing: Vector3)
	local tune = event.Def.Tune
	local target = limb(body, math.floor(position.X + position.Z))
	Forces.Hit(context, event, target, Body.Sharp, tune.Damage, facing * tune.Drag + up * 4)
end

local function maul(context: Context, event: Event, body: Types.Body, position: Vector3)
	local tune = event.Def.Tune
	Forces.Topple(context, body)
	Forces.Hit(
		context,
		event,
		body,
		Body.Blunt,
		tune.Damage,
		away(position, body.Position) * tune.Out + up * tune.Up
	)
end

local function venom(context: Context, event: Event, body: Types.Body)
	local tune = event.Def.Tune
	Forces.Strike(
		context,
		event,
		limb(body, body.Model:GetAttribute("Npc") :: number? or 0),
		Body.Poison,
		tune.Venom
	)
	Forces.Strike(context, event, body, Body.Sharp, if event.Def.Key == "SpiderNest" then 6 else 2)
	context.Services.FxService:Emit(Wire.Goo, body.Position, up, 2)
end

local function pound(context: Context, event: Event, position: Vector3)
	Forces.Blast(context, event, position, event.Def.Tune.Pound, 34, Body.Blunt)
end

local function stingAll(context: Context, event: Event, t: number)
	local tune = event.Def.Tune
	for index = 1, tune.Swarms do
		local swarm = EventPlan.Swarm(event.Frame, index, t)
		for _, body in Forces.Bodies(context, swarm, tune.Reach) do
			Forces.Strike(context, event, body, Body.Poison, tune.Sting)
			Forces.Strike(context, event, body, Body.Sharp, 1)
		end
	end
end

local BeeSwarm: Types.Handler = {
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		if Seeded.Crossed(previous, t, tune.From) then
			Forces.Scare(context, event, event.Frame.Center, event.Def.Radius + 40, tune.To - tune.From)
		end
		if t < tune.From or t > tune.To or t < (event.Store.StingAt or 0) then
			return
		end
		event.Store.StingAt = t + tune.Every
		stingAll(context, event, t)
	end,
}

local function herd(context: Context, event: Event, t: number)
	local tune = event.Def.Tune
	local frame = event.Frame
	local front = 250 - tune.Speed * t
	local hitAt: { [Model]: number } = event.Store.HitAt
	local push = -frame.Forward * tune.Out + up * tune.Up
	local candidates: { Types.Body } = {}
	for _, body in Forces.Bodies(context, frame.Center, event.Def.Radius + 120, true) do
		local along = (body.Position - frame.Center):Dot(frame.Forward)
		if along > front - 8 and along < front + 70 and t >= (hitAt[body.Model] or 0) then
			table.insert(candidates, body)
		end
	end
	if #candidates == 0 then
		return
	end
	for index = 1, tune.Count do
		local bull = EventPlan.Charge(frame, index, t)
		for _, body in candidates do
			local offset = body.Position - bull
			if t >= (hitAt[body.Model] or 0) and Vector2.new(offset.X, offset.Z).Magnitude < tune.Reach then
				hitAt[body.Model] = t + 1
				Forces.Topple(context, body)
				Forces.Hit(context, event, body, Body.Blunt, tune.Damage, push)
			end
		end
	end
end

local BullRun: Types.Handler = {
	Begin = function(_context, event)
		event.Store.HitAt = {}
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		if Seeded.Crossed(previous, t, 0.8) then
			Forces.Scare(context, event, event.Frame.Center, event.Def.Radius + 60, 8)
		end
		herd(context, event, t)
		local front = 250 - tune.Speed * t
		if t >= (event.Store.TrampleAt or 0) then
			event.Store.TrampleAt = t + 0.5
			local point = EventPlan.Point(event.Frame, front + 10, 0)
			local width = tune.Spread / 2 * EventPlan.Narrow(event.Frame)
			Forces.Litter(context, point, width, -event.Frame.Forward * tune.Speed)
		end
		for _, walker in Forces.Walkers(event.Frame.Center, event.Def.Radius + 120) do
			local along = (walker.Position - event.Frame.Center):Dot(event.Frame.Forward)
			if along > front - 4 and along < front + 60 then
				for index = 1, tune.Count, 2 do
					local offset = walker.Position - EventPlan.Charge(event.Frame, index, t)
					if Vector2.new(offset.X, offset.Z).Magnitude < tune.Reach + 1 then
						Forces.Knock(context, walker, -event.Frame.Forward * 30 + up * 16, 2)
						break
					end
				end
			end
		end
	end,
}

local function croc(context: Context, event: Event, body: Types.Body, position: Vector3, facing: Vector3)
	local tune = event.Def.Tune
	bite(context, event, body, position, facing)
	local pools = tune.Pools
	local nearest, gap = EventPlan.Pool(event.Frame, 1), math.huge
	for index = 1, pools do
		local pool = EventPlan.Pool(event.Frame, index)
		local distance = (pool - position).Magnitude
		if distance < gap then
			nearest, gap = pool, distance
		end
	end
	event.Store.Drag[body.Model] = { Pool = nearest, Until = event.Store.Now + 3 }
end

local crocPack: Pack = { Locate = EventPlan.Lurk, Reach = "Strike", Every = "Every", Attack = croc }
local crocBase = handler(crocPack)

local CrocRaid: Types.Handler = {
	Begin = function(context, event)
		event.Store.Drag = {}
		if crocBase.Begin then
			crocBase.Begin(context, event)
		end
	end,
	Step = function(context, event, t, previous)
		event.Store.Now = t
		crocBase.Step(context, event, t, previous)
		for model, drag in event.Store.Drag :: { [Model]: { Pool: Vector3, Until: number } } do
			local part = model.PrimaryPart
			if t > drag.Until or not part then
				event.Store.Drag[model] = nil
				continue
			end
			local body = { Model = model, Part = part, Position = part.Position }
			Forces.Steer(context, event, body, away(part.Position, drag.Pool) * event.Def.Tune.Drag * 3, 0.3)
		end
	end,
}

local spiderPack: Pack = {
	Locate = EventPlan.Roam,
	Reach = "Reach",
	Every = "Every",
	Attack = function(context, event, body)
		venom(context, event, body)
	end,
}
local spiderBase = handler(spiderPack)

local SpiderNest: Types.Handler = {
	Begin = spiderBase.Begin,
	Step = function(context, event, t, previous)
		spiderBase.Step(context, event, t, previous)
		local nest = EventPlan.Nest(event.Frame)
		for _, body in Forces.Bodies(context, nest, event.Def.Tune.Web, true) do
			Forces.Steer(context, event, body, Vector3.zero, 0.5)
		end
	end,
}

local function trexBite(context: Context, event: Event, position: Vector3, facing: Vector3)
	local tune = event.Def.Tune
	local body = Forces.Nearest(context, position + facing * 14, 22, true)
	if body then
		Forces.Topple(context, body)
		Forces.Hit(context, event, body, Body.Sharp, tune.Chomp, up * tune.Toss + facing * 20)
		context.Services.FxService:Emit(Wire.Gush, body.Position, up, 6)
	end
end

local function trexTail(context: Context, event: Event, position: Vector3, facing: Vector3)
	local tune = event.Def.Tune
	local side = facing:Cross(up)
	for _, body in Forces.Bodies(context, position, tune.TailRadius, true) do
		if (body.Position - position):Dot(facing) < 0.3 * tune.TailRadius then
			Forces.Topple(context, body)
			Forces.Hit(context, event, body, Body.Blunt, 40, side * 60 + up * 20)
		end
	end
end

local function trexSpot(event: Event, t: number): (Vector3, Vector3)
	local frame = event.Frame
	local function spot(at: number): Vector3
		return EventPlan.Stride(frame, at, frame.Def.Tune.Walk)
	end
	return spot(t), EventPlan.Facing(spot, t, -frame.Forward)
end

local TRex: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Acts = EventPlan.Acts(event.Frame)
		event.Store.StepAt = 0
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		local acts: { [string]: { number } } = event.Store.Acts
		local position, facing = trexSpot(event, t)
		local moving = (trexSpot(event, t + 0.1) - position).Magnitude > 0.2
		if moving and t - event.Store.StepAt > 1.1 then
			event.Store.StepAt = t
			for _, body in Forces.Bodies(context, position, 14, true) do
				Forces.Topple(context, body)
				Forces.Push(context, event, body, up * 14)
			end
			Forces.Litter(context, position, 14, up * 30)
			for _, walker in Forces.Walkers(position, 14) do
				Forces.Knock(context, walker, up * 14, 1.5)
			end
		end
		for _, at in acts.Roar do
			if Seeded.Crossed(previous, t, at) then
				Forces.Scare(context, event, position, 220, 8)
			end
		end
		for _, at in acts.Chomp do
			if Seeded.Crossed(previous, t, at + 0.4) then
				trexBite(context, event, position, facing)
			end
		end
		for _, at in acts.Tail do
			if Seeded.Crossed(previous, t, at + 0.7) then
				trexTail(context, event, position, facing)
			end
		end
		for _, at in acts.Stomp do
			if Seeded.Crossed(previous, t, at + 0.45) then
				Forces.Blast(
					context,
					event,
					position + facing * 4,
					tune.StompRadius,
					tune.StompPower,
					Body.Blunt
				)
			end
		end
	end,
}

return {
	BeeSwarm = BeeSwarm,
	BullRun = BullRun,
	DogPack = handler({ Locate = EventPlan.Roam, Reach = "Reach", Every = "Every", Attack = bite }),
	BearAttack = handler({ Locate = EventPlan.Roam, Reach = "Reach", Every = "Every", Attack = maul }),
	GorillaRampage = handler({
		Locate = EventPlan.Roam,
		Reach = "Reach",
		Every = "Every",
		Attack = maul,
		Beat = 1.6,
		OnBeat = pound,
	}, 6),
	CrocRaid = CrocRaid,
	SnakeNest = handler({
		Locate = EventPlan.Slither,
		Reach = "Reach",
		Every = "Every",
		Attack = function(context, event, body)
			venom(context, event, body)
		end,
	}),
	SpiderNest = SpiderNest,
	TRex = TRex,
} :: { [string]: Types.Handler }
