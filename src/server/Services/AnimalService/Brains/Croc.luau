--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Act = require(script.Parent.Parent.Act)
local Common = require(script.Parent.Parent.Common)
local Hold = require(script.Parent.Parent.Hold)
local Types = require(script.Parent.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

local Croc = {}

local function surface(animal: Animal): number
	local pen = animal.Pen
	return math.max(pen.Floor + 0.3, pen.Top - 1.6 - animal.Spec.Numbers.Float)
end

local function float(context: Context, animal: Animal)
	animal.Goal = Act.Spot(context, animal, nil, 5)
	Act.Enter(context, animal, "Float", animal.Spec.Numbers.Bask + Act.Range(context, -2, 3))
end

local function slot(animal: Animal): number
	return animal.Id * 2.1
end

local function holder(context: Context, model: Model): Animal?
	local owner = context.Held[model]
	return if owner and owner.Kind == "Croc" then owner else nil
end

local function hunt(context: Context, animal: Animal): boolean
	local prey = Act.Prey(context, animal)
	if not prey then
		return false
	end
	animal.Target = prey
	Act.Seen(context, prey.Position, 50)
	Act.Enter(context, animal, "Hunt", animal.Spec.GiveUp)
	return true
end

local function chase(context: Context, animal: Animal, dt: number)
	local target = animal.Target
	local owner = target and holder(context, target.Model)
	if owner and owner ~= animal and owner.State == "Tug" then
		owner.Data.Helper = animal
		Act.Enter(context, animal, "Assist", 12)
		return
	end
	local prey = Act.Fresh(context, animal, target)
	if not prey or Act.Done(context, animal) then
		Act.Ignore(context, animal, if animal.Target then animal.Target.Model else nil)
		animal.Target = nil
		Act.Look(animal, nil)
		float(context, animal)
		return
	end
	animal.Target = prey
	local n = animal.Spec.Numbers
	local distance = ((prey.Position - animal.Position) * Vector3.new(1, 0, 1)).Magnitude
	if distance > n.Slot + 3 then
		local angle = slot(animal)
		Act.Go(
			animal,
			prey.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * n.Slot,
			animal.Spec.Attack,
			dt,
			40
		)
	else
		Act.Approach(animal, prey.Position, animal.Spec.Attack, dt, 40)
	end
	Act.Height(animal, surface(animal), dt, 4)
	Act.Look(animal, prey.Position)
	if (Act.Mouth(animal) - prey.Position).Magnitude < n.Snap then
		animal.Speed = n.Surge + animal.Speed * 0.3
		Act.Fx(context, Wire.Splash, Act.Mouth(animal), Vector3.yAxis, 6)
		Act.Enter(context, animal, "Lunge", 0.45)
	end
end

local function lunge(context: Context, animal: Animal, dt: number)
	local target = animal.Target
	local prey = Act.Fresh(context, animal, target)
	if prey then
		Act.Turn(animal, prey.Position, dt, animal.Spec.Turn * 3)
	end
	Act.Glide(animal, dt)
	local near = prey and (Act.Mouth(animal) - prey.Position).Magnitude < animal.Spec.Reach + 1.5
	if near and prey and Hold.Catch(context, animal, prey.Model, nil, nil, context.Feeders[prey.Model]) then
		animal.Speed *= 0.3
		Act.Fx(context, Wire.Splash, prey.Position, Vector3.yAxis, 10)
		animal.Data.Helper = nil
		Act.Enter(context, animal, "Tug")
		return
	end
	if not Act.Done(context, animal) then
		return
	end
	local owner = target and holder(context, target.Model)
	if owner and owner ~= animal and (owner.Position - animal.Position).Magnitude < 26 then
		owner.Data.Helper = animal
		Act.Enter(context, animal, "Assist", 12)
		return
	end
	if not prey then
		float(context, animal)
		return
	end
	Act.Enter(context, animal, "Hunt", animal.Spec.GiveUp)
end

local function tug(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local hold = animal.Hold
	if not hold then
		float(context, animal)
		return
	end
	Act.Halt(animal, dt, 20)
	Act.Height(animal, surface(animal), dt, 3)
	hold.Tug *= 0.82
	local elapsed = Act.Elapsed(context, animal)
	if elapsed < n.TugStart then
		return
	end
	if Act.Every(context, animal, n.TugEvery, n.TugStart) then
		local helper: Animal? = animal.Data.Helper
		local side = Act.Root(animal).RightVector * (if animal.Step % 2 == 0 then 1 else -1)
		if helper and helper.State == "Assist" and animal.Step % 2 == 1 then
			local toward = (helper.Position - animal.Position) * Vector3.new(1, 0, 1)
			side = if toward.Magnitude > 0.1 then toward.Unit else side
		end
		hold.Tug = side * n.TugSide + Vector3.yAxis * n.TugUp
		Act.Fx(context, Wire.Splash, hold.Torso.Position, Vector3.yAxis, 7)
		if animal.Step >= n.Tugs then
			Act.Enter(context, animal, "PullDown", n.PullDown)
		end
	end
end

local function stage(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local hold = animal.Hold
	local state = animal.State
	if hold then
		hold.Tug *= 0.8
	end
	if state == "PullDown" then
		Act.Halt(animal, dt, 20)
		Act.Height(animal, animal.Pen.Floor + 0.4, dt, 6)
		if Act.Done(context, animal) then
			Act.Fx(context, Wire.Splash, Act.Mouth(animal), Vector3.yAxis, 5)
			Act.Enter(context, animal, "Roll", n.Roll)
		end
	elseif state == "Roll" then
		Act.Halt(animal, dt, 20)
		if hold then
			hold.Offset = CFrame.Angles(0, 0, Act.Elapsed(context, animal) * 9)
		end
		if Act.Done(context, animal) then
			if hold then
				hold.Offset = CFrame.identity
			end
			animal.Goal = animal.Position + Act.Forward(animal) * n.DragDistance
			Act.Enter(context, animal, "Drag", n.DragDistance / n.DragSpeed)
		end
	elseif state == "Drag" then
		Act.Go(animal, animal.Goal or animal.Position, n.DragSpeed, dt)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Meal")
		end
	elseif state == "Meal" then
		Act.Halt(animal, dt, 20)
		Common.Meal(context, animal, true, "Rest", 2)
	end
end

function Croc.Start(context: Context, animal: Animal)
	float(context, animal)
end

function Croc.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	if state == "Float" or state == "Bask" then
		if state == "Float" then
			Act.Go(animal, animal.Goal or animal.Position, animal.Spec.Patrol, dt)
		else
			Act.Halt(animal, dt, 6)
		end
		Act.Height(animal, surface(animal), dt, 2)
		if Act.Done(context, animal) then
			if state == "Float" then
				Act.Enter(context, animal, "Bask", animal.Spec.Numbers.Bask)
			else
				float(context, animal)
			end
		elseif Common.Think(context, animal) and not hunt(context, animal) then
			Common.Strike(context, animal)
		end
	elseif state == "Hunt" then
		chase(context, animal, dt)
	elseif state == "Lunge" then
		lunge(context, animal, dt)
	elseif state == "Tug" then
		tug(context, animal, dt)
	elseif state == "Assist" then
		local victim = animal.Target
		local owner = victim and context.Held[victim.Model]
		local torso = victim and victim.Torso
		if not owner or owner.State ~= "Tug" or not torso or Act.Done(context, animal) then
			Act.Ignore(context, animal, if victim then victim.Model else nil)
			float(context, animal)
			return
		end
		Act.Go(animal, torso.Position, 6, dt)
		Act.Look(animal, torso.Position)
	elseif state == "PullDown" or state == "Roll" or state == "Drag" or state == "Meal" then
		stage(context, animal, dt)
	else
		Act.Halt(animal, dt, 12)
		Act.Height(animal, surface(animal), dt, 3)
		if Act.Done(context, animal) then
			Act.Look(animal, nil)
			float(context, animal)
		end
	end
end

function Croc.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Look(animal, nil)
	Act.Enter(context, animal, "Rest", 1.5)
end

function Croc.Ground(animal: Animal): number
	return surface(animal)
end

return Croc
