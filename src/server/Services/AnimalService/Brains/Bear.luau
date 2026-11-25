--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Act = require(script.Parent.Parent.Act)
local Common = require(script.Parent.Parent.Common)
local Hold = require(script.Parent.Parent.Hold)
local Types = require(script.Parent.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

local Bear = {}

local function patrol(context: Context, animal: Animal)
	animal.Goal = Act.Spot(context, animal, animal.Spec.Numbers.Roam, 6)
	Act.Enter(context, animal, "Patrol", Act.Range(context, 4, 9))
end

local function lost(context: Context, animal: Animal): Types.Prey?
	local prey = Act.Fresh(context, animal, animal.Target)
	if not prey then
		animal.Target = nil
		Act.Look(animal, nil)
		Act.Enter(context, animal, "Rest", 1.5)
		return nil
	end
	animal.Target = prey
	Act.Look(animal, prey.Position)
	return prey
end

local function rake(context: Context, animal: Animal, prey: Types.Prey)
	local n = animal.Spec.Numbers
	if (prey.Position - animal.Position).Magnitude > n.RakeReach + 4 then
		return
	end
	local side = Act.Root(animal).RightVector * (if animal.Data.Rakes % 2 == 0 then 1 else -1)
	Act.Hit(context, prey.Torso, Body.Blunt, n.RakeDamage, side * n.RakeSwipe * 0.35 + Vector3.yAxis * 10)
	Act.Fx(context, Wire.Gush, prey.Position, side, 2)
	Act.Fx(
		context,
		Wire.Dust,
		Vector3.new(prey.Position.X, animal.Pen.Floor, prey.Position.Z),
		Vector3.yAxis,
		4
	)
	Act.Caption(prey.Model, "Mauled by the bear!")
end

local function attack(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	local prey = lost(context, animal)
	if not prey then
		return
	end
	local elapsed = Act.Elapsed(context, animal)
	if state == "Charge" then
		Act.Go(animal, prey.Position, animal.Spec.Attack, dt, 40)
		Common.Charge(context, animal)
		if (prey.Position - animal.Position).Magnitude < n.RakeReach + 1 then
			Act.Enter(context, animal, "Rear", n.Rear)
		elseif Act.Done(context, animal) then
			Act.Ignore(context, animal, prey.Model)
			patrol(context, animal)
		end
	elseif state == "Rear" then
		Act.Halt(animal, dt, 40)
		Act.Turn(animal, prey.Position, dt)
		if Act.Done(context, animal) then
			animal.Data.Rakes = 0
			animal.Data.Limit = context.Random:NextInteger(1, n.Rakes)
			Act.Enter(context, animal, "Rake", 0.9)
		end
	elseif state == "Rake" then
		Act.Halt(animal, dt, 30)
		Act.Turn(animal, prey.Position, dt)
		if animal.Step == 0 and elapsed >= 0.45 then
			animal.Step = 1
			rake(context, animal, prey)
		end
		if Act.Done(context, animal) then
			animal.Data.Rakes += 1
			if animal.Data.Rakes < animal.Data.Limit then
				Act.Enter(context, animal, "Rake", 0.9)
			else
				animal.Data.Pounces = context.Random:NextInteger(1, n.Pounces)
				Act.Enter(context, animal, "Pounce", 0.8)
			end
		end
	elseif state == "Pounce" then
		if elapsed < 0.45 then
			Act.Go(animal, prey.Position, animal.Spec.Attack, dt, 80)
		else
			Act.Halt(animal, dt, 60)
		end
		if animal.Step == 0 and elapsed >= 0.5 then
			animal.Step = 1
			Act.Hit(context, prey.Torso, Body.Blunt, n.PounceDamage, -Vector3.yAxis * 6)
			Act.Fx(context, Wire.Dust, prey.Position, Vector3.yAxis, 5)
		end
		if Act.Done(context, animal) then
			animal.Data.Pounces -= 1
			if animal.Data.Pounces > 0 then
				Act.Enter(context, animal, "Pounce", 0.8)
			else
				Act.Enter(context, animal, "Bite", n.Bite)
			end
		end
	elseif state == "Bite" then
		Act.Go(animal, prey.Position, 8, dt)
		if elapsed >= n.Bite * 0.5 and not animal.Hold then
			local near = (Act.Mouth(animal) - prey.Position).Magnitude < animal.Spec.Reach
			if
				not near or not Hold.Catch(context, animal, prey.Model, nil, nil, context.Feeders[prey.Model])
			then
				Act.Enter(context, animal, "Charge", animal.Spec.GiveUp)
				return
			end
			Act.Fx(context, Wire.Gush, prey.Position, Vector3.yAxis, 3)
			Act.Enter(context, animal, "DragDown", n.DragDown)
		end
	end
end

function Bear.Start(context: Context, animal: Animal)
	patrol(context, animal)
end

function Bear.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	if state == "Patrol" then
		Act.Go(animal, animal.Goal or animal.Position, animal.Spec.Patrol, dt)
		if Common.Think(context, animal) then
			local prey = Act.Prey(context, animal)
			if prey then
				animal.Target = prey
				Act.Seen(context, animal.Position, 60)
				Act.Enter(context, animal, "Charge", animal.Spec.GiveUp)
				return
			end
			Common.Strike(context, animal)
		end
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Idle", Act.Range(context, 2, 5))
		end
	elseif state == "DragDown" then
		Act.Halt(animal, dt, 20)
		local hold = animal.Hold
		if hold then
			local t = Act.Elapsed(context, animal) / animal.Spec.Numbers.DragDown
			hold.Tug = Vector3.new(0, -2.5 * math.sin(math.min(t, 1) * math.pi), 0) - Act.Forward(animal) * t
		end
		if Act.Done(context, animal) then
			if hold then
				hold.Tug = Vector3.zero
			end
			Act.Enter(context, animal, "Meal")
		end
	elseif state == "Meal" then
		Act.Halt(animal, dt, 20)
		Common.Meal(context, animal, true, "Rest", 3)
	elseif
		state == "Charge"
		or state == "Rear"
		or state == "Rake"
		or state == "Pounce"
		or state == "Bite"
	then
		attack(context, animal, dt)
	else
		Act.Halt(animal, dt, 20)
		if Common.Think(context, animal) and Common.Strike(context, animal) then
			return
		end
		if Act.Done(context, animal) then
			Act.Look(animal, nil)
			patrol(context, animal)
		end
	end
end

function Bear.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Look(animal, nil)
	Act.Enter(context, animal, "Rest", 2)
end

return Bear
