--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Packets = require(ReplicatedStorage.Packets)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Forces = require(script.Parent.Forces)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Event = Types.Event
type Drop = EventPlan.Drop

local up = Vector3.yAxis

local function ground(point: Vector3): Vector3
	return Vector3.new(point.X, Site.Floor, point.Z)
end

local function every(event: Event, key: string, t: number, interval: number): boolean
	if t < (event.Store[key] or 0) then
		return false
	end
	event.Store[key] = t + interval
	return true
end

local Disco: Types.Handler = {
	Step = function(context, event, t)
		local tune = event.Def.Tune
		local finish = tune.From + tune.Dance
		if t < tune.From or t >= finish or not every(event, "DanceAt", t, 2) then
			return
		end
		local dancing: { [Model]: boolean } = event.Store.Dancing or {}
		event.Store.Dancing = dancing
		for _, body in Forces.Bodies(context, event.Frame.Center, event.Def.Radius) do
			if not dancing[body.Model] and Forces.Alive(context, body.Model) then
				dancing[body.Model] = true
				Forces.Emote(context, body.Model, "Dance", finish - t)
			end
		end
	end,
}

local function drop(context: Context, event: Event, at: Vector3): Model?
	local model = Forces.Spawn(context, event, at)
	if model then
		context.Services.NpcService:Ragdoll(model)
	end
	return model
end

local DummyRain: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Drops =
			EventPlan.Drops(event.Frame, tune.Count, tune.From, tune.To, event.Def.Radius, 161)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		for _, item in event.Store.Drops :: { Drop } do
			if Seeded.Crossed(previous, t, item.Time) then
				drop(context, event, ground(item.Point) + up * tune.Height)
			end
		end
	end,
	Finish = Forces.Retire,
}

local MiniDummies: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Times = Seeded.Times(event.Frame.Seed, tune.Count, tune.Open, tune.Open + tune.Spill, 181)
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		local nest = ground(EventPlan.Nest(event.Frame))
		if Seeded.Crossed(previous, t, tune.Open) then
			Forces.Blast(context, event, nest, 12, 20, Body.Blunt)
		end
		for index, at in event.Store.Times :: { number } do
			if Seeded.Crossed(previous, t, at) then
				local model = Forces.Spawn(context, event, nest + up * 4)
				if model then
					context.Services.NpcService:Resize(model, tune.Scale)
					local angle = Seeded.Range(event.Frame.Seed, index, 182, 0, math.pi * 2)
					local part = model:FindFirstChild("UpperTorso") or model.PrimaryPart
					if part and part:IsA("BasePart") then
						local velocity = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 25 + up * 25
						Forces.Push(
							context,
							event,
							{ Model = model, Part = part, Position = part.Position },
							velocity
						)
					end
				end
			end
		end
	end,
	Finish = Forces.Retire,
}

local function giantSpot(event: Event, t: number): (Vector3, Vector3)
	local frame = event.Frame
	local function spot(at: number): Vector3
		return EventPlan.Stride(frame, at, frame.Def.Tune.Walk)
	end
	return spot(t), EventPlan.Facing(spot, t, -frame.Forward)
end

local function giantThrow(context: Context, event: Event, position: Vector3, facing: Vector3, index: number)
	local tune = event.Def.Tune
	local body = Forces.Nearest(context, position + facing * 10, 45, true)
	if not body then
		return
	end
	local angle = Seeded.Range(event.Frame.Seed, index, 191, -0.7, 0.7)
	local direction = CFrame.fromAxisAngle(up, angle):VectorToWorldSpace(facing)
	Forces.Topple(context, body)
	Forces.Hit(context, event, body, Body.Blunt, 10, direction * tune.ThrowOut + up * tune.ThrowUp)
end

local GiantDummy: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Acts = EventPlan.Acts(event.Frame)
		event.Store.StepAt = 0
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		local acts: { [string]: { number } } = event.Store.Acts
		local position, facing = giantSpot(event, t)
		local moving = (giantSpot(event, t + 0.1) - position).Magnitude > 0.2
		if Seeded.Crossed(previous, t, 1) then
			Forces.Scare(context, event, event.Frame.Center, event.Def.Radius + 60, 10)
		end
		if moving and t - event.Store.StepAt > 0.85 then
			event.Store.StepAt = t
			for _, body in Forces.Bodies(context, position, 14, true) do
				Forces.Topple(context, body)
				Forces.Push(context, event, body, up * 16)
			end
		end
		for _, at in acts.Stomp do
			if Seeded.Crossed(previous, t, at + 0.55) then
				Forces.Blast(
					context,
					event,
					position + facing * 7,
					tune.StompRadius,
					tune.StompPower,
					Body.Blunt
				)
			end
		end
		for index, at in acts.Throw do
			if Seeded.Crossed(previous, t, at + 0.6) then
				giantThrow(context, event, position, facing, index)
			end
		end
		for _, at in acts.Sweep do
			if Seeded.Crossed(previous, t, at + 0.5) then
				local side = facing:Cross(up)
				for _, body in Forces.Bodies(context, position, 40, true) do
					if (body.Position - position):Dot(facing) > 0 then
						Forces.Topple(context, body)
						Forces.Hit(context, event, body, Body.Blunt, 18, side * 50 + up * 22)
					end
				end
			end
		end
	end,
}

local function infect(context: Context, model: Model)
	local npcs = context.Services.NpcService
	if npcs:Treat(model, "Zombie", nil, nil) then
		local part = model.PrimaryPart
		if part then
			context.Services.FxService:Emit(Wire.Goo, part.Position, up, 6)
		end
	end
end

local function rise(context: Context, event: Event)
	local tune = event.Def.Tune
	local npcs = context.Services.NpcService
	local living: { Types.Body }, dead: { Types.Body } = {}, {}
	for _, body in Forces.Bodies(context, event.Frame.Center, event.Def.Radius) do
		if Forces.Infected(body.Model) then
			continue
		end
		table.insert(if Forces.Alive(context, body.Model) then living else dead, body)
	end
	local center = event.Frame.Center
	table.sort(living, function(a, b)
		return (a.Position - center).Magnitude < (b.Position - center).Magnitude
	end)
	for index = 1, math.min(tune.Infected, #living) do
		infect(context, living[index].Model)
		context.Services.FxService:Emit(Wire.Dust, living[index].Position, up, 8)
	end
	for index = 1, math.min(tune.Corpses, #dead) do
		local model = dead[index].Model
		if npcs:Treat(model, "Revive", nil, nil) then
			infect(context, model)
			context.Services.FxService:Emit(Wire.Dust, dead[index].Position, up, 10)
		end
	end
end

local function spread(context: Context, event: Event)
	local tune = event.Def.Tune
	local bodies = Forces.Bodies(context, event.Frame.Center, event.Def.Radius * 1.5)
	for _, zombie in bodies do
		if not Forces.Infected(zombie.Model) or event.Store.Infections >= 24 then
			continue
		end
		for _, victim in bodies do
			local close = (victim.Position - zombie.Position).Magnitude < tune.Spread
			if close and not Forces.Infected(victim.Model) and Forces.Alive(context, victim.Model) then
				if context.Random:NextNumber() < tune.Chance then
					event.Store.Infections += 1
					infect(context, victim.Model)
				end
			end
		end
	end
end

local ZombieOutbreak: Types.Handler = {
	Begin = function(_context, event)
		event.Store.Infections = 0
	end,
	Step = function(context, event, t, previous)
		local tune = event.Def.Tune
		if Seeded.Crossed(previous, t, 1) then
			Forces.Scare(context, event, event.Frame.Center, event.Def.Radius, 8)
		end
		if Seeded.Crossed(previous, t, tune.Rise) then
			rise(context, event)
		end
		if t > tune.Rise and every(event, "SpreadAt", t, 0.5) then
			spread(context, event)
		end
	end,
}

local function grabbed(context: Context, model: Model): boolean
	local combat = context.Services.CombatService
	for _, fighter in combat:Context().Fighters do
		if fighter.Grabbed == model then
			return true
		end
	end
	return false
end

local Rescue: Types.Handler = {
	Begin = function(_context, event)
		local tune = event.Def.Tune
		event.Store.Drops =
			EventPlan.Drops(event.Frame, tune.Count, tune.From, tune.To, event.Def.Radius, 171)
		event.Store.Falling = {}
		event.Score = 0
	end,
	Step = function(context, event, t, previous)
		for _, item in event.Store.Drops :: { Drop } do
			if Seeded.Crossed(previous, t, item.Time) then
				local model =
					drop(context, event, ground(item.Point) + up * EventPlan.Height(event.Frame, item.Index))
				if model then
					event.Store.Falling[model] = true
				end
			end
		end
		for model in event.Store.Falling :: { [Model]: boolean } do
			local part = model.PrimaryPart
			local saved = part ~= nil and model.Parent ~= nil and grabbed(context, model)
			if saved then
				event.Score = (event.Score or 0) + 1
				Packets.EventTally:Fire(event.Def.Id, event.Score :: number, false)
			end
			if saved or not part or not model.Parent or part.Position.Y < Site.Floor + 5 then
				event.Store.Falling[model] = nil
			end
		end
	end,
	Finish = Forces.Retire,
}

return {
	Disco = Disco,
	DummyRain = DummyRain,
	MiniDummies = MiniDummies,
	GiantDummy = GiantDummy,
	ZombieOutbreak = ZombieOutbreak,
	Rescue = Rescue,
} :: { [string]: Types.Handler }
