--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Act = require(script.Parent.Parent.Act)
local Common = require(script.Parent.Parent.Common)
local Hold = require(script.Parent.Parent.Hold)
local Strike = require(script.Parent.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

local Snake = {}
local squeezes = {
	{ "LeftUpperArm", "RightUpperArm" },
	{ "UpperTorso" },
	{ "LeftLowerArm", "RightLowerArm" },
	{ "LowerTorso" },
	{ "UpperTorso" },
	{ "LeftUpperLeg", "RightUpperLeg" },
}

local function under(context: Context, animal: Animal)
	local pen = animal.Pen
	animal.Goal = Act.Spot(context, animal, animal.Spec.Numbers.Roam, 3)
	animal.Position = Vector3.new(animal.Position.X, pen.Floor - 1.6, animal.Position.Z)
	Act.Look(animal, nil)
	Act.Enter(context, animal, "Under", Act.Range(context, 3, 6))
end

local function rise(context: Context, animal: Animal, at: Vector3)
	animal.Data.Coil = Vector3.new(at.X, animal.Pen.Floor, at.Z)
	Act.Fx(
		context,
		Wire.Dust,
		Vector3.new(animal.Position.X, animal.Pen.Floor, animal.Position.Z),
		Vector3.yAxis,
		8
	)
	Act.Seen(context, animal.Position, 50)
	Act.Enter(context, animal, "Rise", 0.8)
end

local function watch(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local pen = animal.Pen
	Act.Go(animal, animal.Goal or animal.Position, 2, dt)
	Act.Height(animal, pen.Floor - 1.6, dt, 6)
	if Act.Done(context, animal) then
		animal.Goal = Act.Spot(context, animal, n.Roam, 3)
		animal.Until = context.Now + Act.Range(context, 3, 6)
	end
	if not Common.Think(context, animal) then
		return
	end
	local prey = Act.Prey(context, animal, n.Notice)
	if prey then
		animal.Target = prey
		Act.Enter(context, animal, "Track", animal.Spec.GiveUp)
		return
	end
	local walker = Act.Walker(context, animal, animal.Spec.StrikeRange)
	if walker then
		animal.Player = walker
		animal.Target = nil
		rise(context, animal, walker.Position)
	end
end

local function track(context: Context, animal: Animal, dt: number)
	local prey = Act.Fresh(context, animal, animal.Target)
	if not prey or Act.Done(context, animal) then
		Act.Ignore(context, animal, if animal.Target then animal.Target.Model else nil)
		under(context, animal)
		return
	end
	animal.Target = prey
	local distance = Act.Go(animal, prey.Position, animal.Spec.Patrol, dt)
	if distance < 5 then
		rise(context, animal, prey.Position)
	end
end

local function strikeAt(context: Context, animal: Animal, point: Vector3, dt: number)
	local n = animal.Spec.Numbers
	local elapsed = Act.Elapsed(context, animal)
	local coil = animal.Data.Coil or animal.Position
	local away = (animal.Position - point) * Vector3.new(1, 0, 1)
	local back = if away.Magnitude > 0.1 then away.Unit else -Act.Forward(animal)
	local rest = coil + back * 4 + Vector3.new(0, n.Rise, 0)
	Act.Turn(animal, point, dt, 8)
	local reach = if elapsed < 0.2
		then elapsed / 0.2
		elseif elapsed < 0.45 then 1 - (elapsed - 0.2) / 0.25
		else 0
	local target = rest:Lerp(point, math.clamp(reach, 0, 1) * 0.85)
	animal.Position = animal.Position:Lerp(target, math.min(1, dt * 14))
	animal.Speed = 0
end

local function attack(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	local walker = animal.Player
	local prey = if walker then nil else Act.Fresh(context, animal, animal.Target)
	local point = if walker then walker.Root.Position elseif prey then prey.Position else nil
	if not point then
		Act.Enter(context, animal, "Sink", 1)
		return
	end
	Act.Look(animal, point)
	if state == "Rise" or state == "Look" then
		local coil = animal.Data.Coil or animal.Position
		local away = (animal.Position - point) * Vector3.new(1, 0, 1)
		local back = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local rest = coil + back * 4 + Vector3.new(0, n.Rise, 0)
		animal.Position = animal.Position:Lerp(rest, math.min(1, dt * (if state == "Rise" then 5 else 3)))
		Act.Turn(animal, point, dt, 4)
		if Act.Done(context, animal) then
			if state == "Rise" then
				Act.Enter(context, animal, "Look", n.Look)
			else
				animal.Data.Strikes = context.Random:NextInteger(1, n.Strikes)
				Act.Enter(context, animal, "Strike", 0.6)
			end
		end
		return
	end
	strikeAt(context, animal, point, dt)
	if animal.Step == 0 and Act.Elapsed(context, animal) >= 0.2 then
		animal.Step = 1
		local direction = (point - animal.Position).Unit
		if walker then
			Strike.Hit(context, animal, walker, "Strike", animal.Position)
		elseif prey then
			Act.Hit(context, prey.Torso, Body.Sharp, n.StrikeDamage, direction * n.StrikeImpulse)
			Act.Fx(context, Wire.Goo, prey.Position, -direction, 2)
		end
	end
	if not Act.Done(context, animal) then
		return
	end
	animal.Data.Strikes -= 1
	if walker then
		animal.Player = nil
		Act.Enter(context, animal, "Sink", 1)
	elseif animal.Data.Strikes > 0 then
		Act.Enter(context, animal, "Strike", 0.6)
	elseif
		prey
		and Hold.Catch(
			context,
			animal,
			prey.Model,
			Vector3.new(0, -2.4, 1.6),
			nil,
			context.Feeders[prey.Model]
		)
	then
		animal.Data.Coil = Vector3.new(prey.Position.X, animal.Pen.Floor, prey.Position.Z)
		Act.Caption(prey.Model, "Snake! Coiled up!")
		Act.Enter(context, animal, "Wrap", n.Coil / n.CoilSpeed)
	else
		Act.Enter(context, animal, "Sink", 1)
	end
end

local function squeeze(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	local hold = animal.Hold
	local coil = animal.Data.Coil or animal.Position
	local lift = if state == "Wrap"
		then 0
		elseif state == "Lift" then Act.Elapsed(context, animal) / n.Lift * 3
		else 3
	local top = coil + Vector3.new(0, 4.8 + math.min(lift, 3), 0)
	animal.Position = animal.Position:Lerp(top, math.min(1, dt * 6))
	animal.Yaw += dt * 0.6
	animal.Speed = 0
	if not hold then
		Act.Enter(context, animal, "Rest", Act.Range(context, n.RestMin, n.RestMax))
		return
	end
	if state == "Wrap" then
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Lift", n.Lift)
		end
	elseif state == "Lift" then
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Squeeze")
		end
	elseif state == "Squeeze" then
		if Act.Every(context, animal, n.Squeeze, n.Squeeze) then
			local index = animal.Step
			local group = squeezes[index]
			if group then
				local power = 32 + (index - 1) * 4
				for _, name in group do
					local part = Act.Part(hold.Model, name)
					if part then
						Act.Hit(context, part, Body.Crush, power, Vector3.zero)
					end
				end
				Act.Fx(context, Wire.Thud, hold.Torso.Position, Vector3.yAxis, 10 + index * 2)
			else
				local pelvis = Act.Part(hold.Model, "LowerTorso")
				if pelvis then
					Act.Hit(context, pelvis, Body.Crush, 70, Vector3.zero)
				end
				for _, name in { "LeftUpperLeg", "RightUpperLeg" } do
					local thigh = Act.Part(hold.Model, name)
					if thigh then
						Act.Hit(context, thigh, Body.Crush, 52, Vector3.zero)
						if context.Random:NextNumber() < 0.5 then
							Common.Tear(context, hold.Model, { name }, Vector3.new(0, 10, 0))
						end
					end
				end
				Act.Enter(context, animal, "Burst", n.Burst)
			end
		end
	elseif state == "Burst" then
		if Act.Done(context, animal) then
			animal.Data.Leftover = hold.Model
			Hold.Finale(context, animal, false)
			Hold.Release(context, animal, nil)
			Act.Enter(context, animal, "Swallow", n.Swallow)
		end
	end
end

function Snake.Start(context: Context, animal: Animal)
	under(context, animal)
end

function Snake.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	local n = animal.Spec.Numbers
	if state == "Under" then
		watch(context, animal, dt)
	elseif state == "Track" then
		track(context, animal, dt)
	elseif state == "Rise" or state == "Look" or state == "Strike" then
		attack(context, animal, dt)
	elseif state == "Wrap" or state == "Lift" or state == "Squeeze" or state == "Burst" then
		squeeze(context, animal, dt)
	elseif state == "Swallow" then
		animal.Position =
			animal.Position:Lerp((animal.Data.Coil or animal.Position) + Vector3.new(0, 1.2, 0), dt * 2)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Rest", Act.Range(context, n.RestMin, n.RestMax))
		end
	elseif state == "Rest" then
		Act.Height(animal, animal.Pen.Floor + 0.6, dt, 3)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Sink", 1)
		end
	else
		Act.Height(animal, animal.Pen.Floor - 1.6, dt, 8)
		if Act.Done(context, animal) then
			local leftover: Model? = animal.Data.Leftover
			animal.Data.Leftover = nil
			local npcs = context.Services.NpcService
			local body = leftover and npcs:Body(leftover)
			if leftover and leftover.Parent and npcs.Remove and not (body and body.Immortal) then
				npcs:Remove(leftover)
			end
			under(context, animal)
		end
	end
end

function Snake.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Enter(context, animal, "Sink", 1)
end

return Snake
