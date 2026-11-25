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

local Bull = {}
local horns = Vector3.new(0, 6.6, -7)

local function wrap(angle: number): number
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

local function graze(context: Context, animal: Animal)
	animal.Target = nil
	Act.Look(animal, nil)
	animal.Goal = Act.Spot(context, animal, animal.Spec.Numbers.Roam, 6)
	Act.Enter(context, animal, "Graze", Act.Range(context, 5, 10))
end

local function dust(context: Context, animal: Animal, amount: number)
	local at = Act.Point(animal, Vector3.new(0, 0, -3))
	Act.Fx(context, Wire.Dust, Vector3.new(at.X, animal.Pen.Floor + 0.3, at.Z), Vector3.yAxis, amount)
end

local function contact(context: Context, animal: Animal, prey: Types.Prey)
	local n = animal.Spec.Numbers
	local act = Act.Pick(context, animal, { "Gore", "Ram", "Trample" })
	local forward = Act.Forward(animal)
	Act.Fx(context, Wire.Thud, prey.Position, forward, 30)
	if act == "Gore" then
		Act.Hit(context, prey.Torso, Body.Bullet, n.GoreDamage, Vector3.zero)
		if Hold.Catch(context, animal, prey.Model, horns, nil, context.Feeders[prey.Model]) then
			Act.Caption(prey.Model, "Gored by the bull!")
			Act.Enter(context, animal, "Carry", n.ShakeEvery * n.Shakes + 0.4)
			return
		end
	elseif act == "Ram" then
		Act.Hit(
			context,
			prey.Torso,
			Body.Blunt,
			n.RamDamage,
			forward * animal.Speed * 0.9 + Vector3.yAxis * n.RamUp
		)
		Act.Caption(prey.Model, "Rammed by the bull!")
	else
		Act.Hit(context, prey.Torso, Body.Blunt, n.TrampleDamage, forward * 8 - Vector3.yAxis * 6)
		Act.Caption(prey.Model, "Trampled!")
		Act.Ignore(context, animal, prey.Model)
		animal.Data.Trample = context.Now
		return
	end
	Act.Ignore(context, animal, prey.Model)
	Act.Enter(context, animal, "Skid", n.Skid)
end

local function charge(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local prey = Act.Fresh(context, animal, animal.Target)
	local heading = animal.Data.Heading or animal.Yaw
	if prey then
		Act.Look(animal, prey.Position)
		Act.Turn(animal, prey.Position, dt, 1.2)
		local drift = wrap(animal.Yaw - heading)
		if math.abs(drift) > n.Steer then
			animal.Yaw = wrap(heading + math.clamp(drift, -n.Steer, n.Steer))
		end
	end
	animal.Speed = math.min(animal.Spec.Attack, animal.Speed + n.Accel * dt)
	Act.Glide(animal, dt)
	dust(context, animal, 2)
	Common.Charge(context, animal)
	Common.Sweep(context, animal, 120)
	local trample = animal.Data.Trample
	if trample then
		if context.Now - trample > 0.5 then
			animal.Data.Trample = nil
			Act.Enter(context, animal, "Skid", n.Skid)
		end
		return
	end
	if prey and (Act.Point(animal, horns) - prey.Position).Magnitude < animal.Spec.Reach + 1 then
		contact(context, animal, prey)
		return
	end
	local passed = prey and (prey.Position - animal.Position):Dot(Act.Forward(animal)) < -3
	if not prey or passed or Act.Done(context, animal) then
		Act.Enter(context, animal, "Skid", n.Skid)
	end
end

local function carry(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local hold = animal.Hold
	Act.Halt(animal, dt, n.Decel)
	if not hold then
		Act.Enter(context, animal, "Skid", n.Skid)
		return
	end
	local elapsed = Act.Elapsed(context, animal)
	hold.Tug = Act.Root(animal).RightVector * math.sin(elapsed * 14) * 2 + Vector3.yAxis * 1.5
	if Act.Every(context, animal, n.ShakeEvery, n.ShakeEvery * 0.6) then
		Act.Hit(context, hold.Torso, Body.Blunt, n.ShakeDamage, Vector3.zero)
		Act.Fx(context, Wire.Gush, hold.Torso.Position, Vector3.yAxis, 2)
	end
	if Act.Done(context, animal) then
		hold.Tug = Vector3.zero
		local model =
			Hold.Release(context, animal, Act.Forward(animal) * n.TossForward + Vector3.yAxis * n.TossUp)
		if model then
			Act.Caption(model, "Tossed by the bull!")
		end
		Act.Enter(context, animal, "Skid", n.Skid)
	end
end

function Bull.Start(context: Context, animal: Animal)
	graze(context, animal)
end

function Bull.Think(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	if state == "Graze" or state == "Eat" then
		if state == "Graze" then
			Act.Go(animal, animal.Goal or animal.Position, animal.Spec.Patrol, dt)
		else
			Act.Halt(animal, dt, 10)
		end
		if Common.Think(context, animal) then
			local prey = Act.Prey(context, animal, animal.Spec.View + 16)
			if prey then
				animal.Target = prey
				Act.Look(animal, prey.Position)
				Act.Enter(context, animal, "Face", 0.6)
				return
			end
			if Common.Strike(context, animal) then
				return
			end
		end
		if Act.Done(context, animal) then
			if state == "Graze" then
				Act.Enter(context, animal, "Eat", Act.Range(context, 3, 8))
			else
				graze(context, animal)
			end
		end
	elseif state == "Face" or state == "Paw" or state == "Bellow" then
		local prey = Act.Fresh(context, animal, animal.Target)
		if not prey then
			graze(context, animal)
			return
		end
		animal.Target = prey
		Act.Look(animal, prey.Position)
		Act.Halt(animal, dt, 20)
		Act.Turn(animal, prey.Position, dt)
		if state == "Paw" and Act.Every(context, animal, 0.45, 0.2) then
			dust(context, animal, 3)
		end
		local moved = ((prey.Position - (animal.Data.PawFrom or prey.Position)) * Vector3.new(1, 0, 1)).Magnitude
		local pawed = state == "Paw" and moved > n.PawMove
		if Act.Done(context, animal) or pawed then
			if state == "Face" then
				animal.Data.PawFrom = prey.Position
				Act.Enter(context, animal, "Paw", n.Paw)
			elseif state == "Paw" then
				Act.Enter(context, animal, "Bellow", Act.Range(context, n.BellowMin, n.BellowMax))
			else
				animal.Data.Heading = animal.Yaw
				Act.Scare(context, animal.Position, 30, 2)
				Act.Enter(context, animal, "Charge", 4)
			end
		end
	elseif state == "Charge" then
		charge(context, animal, dt)
	elseif state == "Carry" then
		carry(context, animal, dt)
	elseif state == "Skid" then
		Act.Halt(animal, dt, n.Decel)
		dust(context, animal, 3)
		if Act.Done(context, animal) then
			animal.Data.Radius = Act.Range(context, n.TurnMin, n.TurnMax)
			Act.Enter(context, animal, "Wheel", 2.2)
		end
	elseif state == "Wheel" then
		local speed = 6
		animal.Speed = speed
		animal.Yaw = wrap(animal.Yaw + speed / (animal.Data.Radius or 8) * dt)
		Act.Glide(animal, dt)
		local prey = Act.Fresh(context, animal, animal.Target)
		local facing = prey and (prey.Position - animal.Position).Unit:Dot(Act.Forward(animal)) > 0.85
		if Act.Done(context, animal) or facing then
			if prey then
				Act.Enter(context, animal, "Face", 0.6)
			else
				graze(context, animal)
			end
		end
	else
		Act.Halt(animal, dt, 20)
		if Act.Done(context, animal) then
			graze(context, animal)
		end
	end
end

function Bull.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Enter(context, animal, "Skid", animal.Spec.Numbers.Skid)
end

return Bull
