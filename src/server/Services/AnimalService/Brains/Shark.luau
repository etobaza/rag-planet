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

local Shark = {}

local function cruise(animal: Animal): number
	local pen = animal.Pen
	local n = animal.Spec.Numbers
	return math.clamp(pen.Top - (pen.Top - pen.Floor) * n.Depth - 2.5, pen.Floor + 0.4, pen.Top - 5)
end

local function radius(animal: Animal): number
	local pen = animal.Pen
	local n = animal.Spec.Numbers
	local half = if pen.Radius then pen.Radius else math.min(pen.Size.X, pen.Size.Z) / 2
	return math.max(6, math.min(if pen.Radius then n.Sea else n.Circle, half - 9))
end

local function hunt(context: Context, animal: Animal): boolean
	local prey = Act.Prey(context, animal)
	if not prey then
		return false
	end
	animal.Target = prey
	Act.Enter(context, animal, "Hunt", animal.Spec.GiveUp)
	Act.Seen(context, animal.Position, 60)
	return true
end

local function patrol(context: Context, animal: Animal, dt: number)
	local data = animal.Data
	local r = radius(animal)
	data.Angle = (data.Angle or 0) + animal.Spec.Patrol / r * dt
	local angle = data.Angle + 0.35
	local goal = animal.Pen.Center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * r
	Act.Go(animal, goal, animal.Spec.Patrol, dt)
	Act.Height(animal, cruise(animal), dt, 3)
	if Common.Think(context, animal) and not hunt(context, animal) then
		Common.Strike(context, animal)
	end
end

local function strike(context: Context, animal: Animal, prey: Types.Prey)
	local n = animal.Spec.Numbers
	local choice = Act.Pick(context, animal, { "Ram", "Bite" })
	if choice == "Ram" then
		local push = Act.Forward(animal) * n.RamForward + Vector3.yAxis * n.RamUp
		Act.Hit(context, prey.Torso, Body.Blunt, n.RamDamage, push)
		Act.Fx(context, Wire.Splash, prey.Position, Vector3.yAxis, 10)
		Act.Fx(context, Wire.Splash, prey.Position + Vector3.new(0, 4, 0), Vector3.yAxis, 8)
		Act.Caption(prey.Model, "Rammed by the shark!")
		Act.Enter(context, animal, "Ram", n.RamRest)
		return
	end
	if Hold.Catch(context, animal, prey.Model, nil, nil, context.Feeders[prey.Model]) then
		Act.Fx(context, Wire.Splash, prey.Position, Vector3.yAxis, 8)
		Act.Enter(context, animal, "Bite")
	else
		Act.Enter(context, animal, "Patrol")
	end
end

function Shark.Start(context: Context, animal: Animal)
	animal.Data.Angle = context.Random:NextNumber(0, math.pi * 2)
	Act.Enter(context, animal, "Patrol")
end

function Shark.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	if state == "Patrol" then
		patrol(context, animal, dt)
	elseif state == "Hunt" then
		local prey = Act.Fresh(context, animal, animal.Target)
		if not prey or Act.Done(context, animal) then
			Act.Ignore(context, animal, if animal.Target then animal.Target.Model else nil)
			animal.Target = nil
			Act.Look(animal, nil)
			Act.Enter(context, animal, "Patrol")
			return
		end
		animal.Target = prey
		local pen = animal.Pen
		Act.Approach(animal, prey.Position, animal.Spec.Attack, dt, 60)
		Act.Height(animal, math.clamp(prey.Position.Y - 3, pen.Floor + 0.3, pen.Top - 3), dt, 14)
		Act.Look(animal, prey.Position)
		if (Act.Mouth(animal) - prey.Position).Magnitude < animal.Spec.Reach + 1.5 then
			strike(context, animal, prey)
		end
	elseif state == "Bite" then
		Act.Halt(animal, dt, 25)
		Act.Height(animal, animal.Pen.Floor + 0.5, dt, 5)
		Common.Meal(context, animal, true, "Rest", 1.5)
	else
		Act.Halt(animal, dt, 20)
		Act.Height(animal, cruise(animal), dt, 3)
		if Act.Done(context, animal) then
			Act.Look(animal, nil)
			if not hunt(context, animal) then
				Act.Enter(context, animal, "Patrol")
			end
		end
	end
end

function Shark.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Look(animal, nil)
	Act.Enter(context, animal, "Rest", 1.2)
end

function Shark.Ground(animal: Animal): number
	return cruise(animal)
end

return Shark
