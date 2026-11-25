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

local Rex = {}
local lifted = Vector3.new(0, 12.5, -15.5)

local function roam(context: Context, animal: Animal)
	animal.Goal = Act.Spot(context, animal, nil, 14)
	animal.Target = nil
	Act.Look(animal, nil)
	Act.Enter(context, animal, "Roam", Act.Range(context, 6, 12))
end

local function spot(context: Context, animal: Animal): boolean
	local prey = Act.Prey(context, animal, animal.Spec.View + 30)
	if not prey then
		return false
	end
	local offset = (prey.Position - animal.Position) * Vector3.new(1, 0, 1)
	local ahead = offset.Magnitude < 1 or offset.Unit:Dot(Act.Forward(animal)) > -0.2
	if offset.Magnitude > animal.Spec.View + 20 and not ahead then
		return false
	end
	animal.Target = prey
	Act.Look(animal, prey.Position)
	Act.Enter(context, animal, "Spot", 0.6)
	return true
end

local function choose(context: Context, animal: Animal)
	local act = Act.Pick(context, animal, { "Bite", "Shake", "Roar" })
	if act == "Roar" then
		Act.Scare(context, animal.Position, 80, 4)
		Act.Enter(context, animal, "Roar", animal.Spec.Numbers.Roar)
	else
		Act.Enter(context, animal, act, if act == "Bite" then 1.2 else animal.Spec.Numbers.ShakeEnd)
	end
end

local function hunt(context: Context, animal: Animal, dt: number)
	local prey = Act.Fresh(context, animal, animal.Target)
	if not prey then
		roam(context, animal)
		return
	end
	animal.Target = prey
	Act.Look(animal, prey.Position)
	local state = animal.State
	if state == "Spot" then
		Act.Halt(animal, dt, 20)
		Act.Turn(animal, prey.Position, dt)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Creep", animal.Spec.GiveUp)
		end
		return
	end
	if state == "Roar" then
		Act.Halt(animal, dt, 20)
		Act.Turn(animal, prey.Position, dt)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Creep", animal.Spec.GiveUp)
		end
		return
	end
	local distance = (Act.Mouth(animal) - prey.Position).Magnitude
	local speed = if distance > 22 then animal.Spec.Attack * 0.45 else animal.Spec.Attack
	Act.Go(animal, prey.Position, speed, dt, 18)
	Common.Charge(context, animal)
	Common.Sweep(context, animal, 200)
	if distance < animal.Spec.Reach then
		choose(context, animal)
	elseif Act.Done(context, animal) then
		Act.Ignore(context, animal, prey.Model)
		roam(context, animal)
	end
end

local function grab(context: Context, animal: Animal): boolean
	local prey = Act.Fresh(context, animal, animal.Target)
	if not prey or (Act.Mouth(animal) - prey.Position).Magnitude > animal.Spec.Reach + 3 then
		return false
	end
	if not Hold.Catch(context, animal, prey.Model, nil, nil, context.Feeders[prey.Model]) then
		return false
	end
	Act.Fx(context, Wire.Gush, prey.Position, Vector3.yAxis, 4)
	Act.Caption(prey.Model, "Chomped by the T-rex!")
	return true
end

local function bite(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local elapsed = Act.Elapsed(context, animal)
	Act.Halt(animal, dt, 30)
	if animal.Step == 0 and elapsed >= n.BiteClose then
		animal.Step = 1
		if not grab(context, animal) then
			Act.Enter(context, animal, "Creep", animal.Spec.GiveUp)
			return
		end
	end
	local hold = animal.Hold
	if hold and elapsed >= n.BiteLift then
		hold.Socket = lifted
	end
	if Act.Done(context, animal) then
		Act.Enter(context, animal, if hold then "Meal" else "Creep", animal.Spec.GiveUp)
	end
end

local function shake(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local elapsed = Act.Elapsed(context, animal)
	Act.Halt(animal, dt, 30)
	if animal.Step == 0 and elapsed >= n.BiteClose then
		animal.Step = 1
		if not grab(context, animal) then
			Act.Enter(context, animal, "Creep", animal.Spec.GiveUp)
			return
		end
	end
	local hold = animal.Hold
	if not hold then
		return
	end
	hold.Socket = lifted
	hold.Tug = Act.Root(animal).RightVector * math.sin(elapsed * 17) * 3.5
	if animal.Step == 1 and elapsed >= 1 then
		animal.Step = 2
		Act.Hit(context, hold.Torso, Body.Blunt, n.ShakeDamage, Vector3.zero)
	elseif animal.Step == 2 and elapsed >= 1.4 then
		animal.Step = 3
		Common.Tear(context, hold.Model, { "LeftUpperArm", "RightUpperArm" }, Vector3.new(0, 30, 0))
	elseif animal.Step == 3 and elapsed >= 2 then
		animal.Step = 4
		Common.Tear(context, hold.Model, { "RightUpperLeg", "LeftUpperLeg" }, Vector3.new(0, 30, 0))
	end
	if Act.Done(context, animal) then
		hold.Tug = Vector3.zero
		local throw = Act.Forward(animal) * n.ThrowForward + Vector3.yAxis * n.ThrowUp
		local model = Hold.Release(context, animal, throw)
		if model then
			Act.Caption(model, "Thrown by the T-rex!")
			Act.Ignore(context, animal, model)
		end
		Act.Enter(context, animal, "Rest", n.Rest)
	end
end

function Rex.Start(context: Context, animal: Animal)
	roam(context, animal)
end

function Rex.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	if state == "Roam" then
		Act.Go(animal, animal.Goal or animal.Position, animal.Spec.Patrol, dt, 10)
		Common.Sweep(context, animal, 200)
		if Common.Think(context, animal) and not spot(context, animal) then
			Common.Strike(context, animal)
		end
		if animal.State == "Roam" and Act.Done(context, animal) then
			Act.Enter(context, animal, "Idle", Act.Range(context, 2, 4))
		end
	elseif state == "Spot" or state == "Creep" or state == "Roar" then
		hunt(context, animal, dt)
	elseif state == "Bite" then
		bite(context, animal, dt)
	elseif state == "Shake" then
		shake(context, animal, dt)
	elseif state == "Meal" then
		Act.Halt(animal, dt, 30)
		Common.Meal(context, animal, true, "Rest", animal.Spec.Numbers.Rest + 1)
	else
		Act.Halt(animal, dt, 20)
		if Act.Done(context, animal) then
			roam(context, animal)
		elseif state == "Idle" and Common.Think(context, animal) then
			if not spot(context, animal) then
				Common.Strike(context, animal)
			end
		end
	end
end

function Rex.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Enter(context, animal, "Rest", 1.5)
end

return Rex
