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

local Gorilla = {}
local hands = Vector3.new(0, 4.2, -3.6)
local limbs = { "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "Head" }

local function calm(context: Context, animal: Animal)
	local n = animal.Spec.Numbers
	animal.Target = nil
	Act.Look(animal, nil)
	animal.Goal = Act.Spot(context, animal, n.Roam, 4)
	Act.Enter(context, animal, "Calm", Act.Range(context, n.WanderMin, n.WanderMax))
	animal.Data.GruntAt = animal.Data.GruntAt or context.Now + Act.Range(context, n.GruntMin, n.GruntMax)
end

local function fence(animal: Animal, from: Vector3): Vector3
	local pen = animal.Pen
	if pen.Radius then
		local out = (from - pen.Center) * Vector3.new(1, 0, 1)
		return if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
	end
	local inner = pen.CFrame:PointToObjectSpace(from)
	local half = pen.Size / 2
	local frame = pen.CFrame
	local best, gap = frame.RightVector, half.X - inner.X
	if half.X + inner.X < gap then
		best, gap = -frame.RightVector, half.X + inner.X
	end
	if half.Z - inner.Z < gap then
		best, gap = -frame.LookVector, half.Z - inner.Z
	end
	if half.Z + inner.Z < gap then
		best = frame.LookVector
	end
	return best
end

local function style(context: Context, animal: Animal)
	local choice = Act.Pick(context, animal, { "Swat", "Rip", "Slam", "Pound", "Throw" })
	local seconds = if choice == "Slam"
		then animal.Spec.Numbers.Slams * animal.Spec.Numbers.SlamEvery + 0.4
		elseif choice == "Pound" then 2.1
		elseif choice == "Throw" then 1.1
		else 1
	Act.Enter(context, animal, choice, seconds)
end

local function hit(context: Context, model: Model, damage: number, velocity: Vector3)
	local torso = Common.Torso(model)
	if torso then
		Act.Hit(context, torso, Body.Blunt, damage, velocity)
	end
end

local function swat(context: Context, animal: Animal)
	local n = animal.Spec.Numbers
	local model = Hold.Release(context, animal, nil)
	if model then
		local air = 2 * n.SwatUp / workspace.Gravity
		local push = Act.Forward(animal) * n.SwatFlat / air + Vector3.yAxis * n.SwatUp
		hit(context, model, n.SwatDamage, push)
		Act.Caption(model, "Swatted by the gorilla!")
	end
end

local function rip(context: Context, animal: Animal)
	local n = animal.Spec.Numbers
	local hold = animal.Hold
	if not hold then
		return
	end
	local side = Act.Root(animal).RightVector * n.RipSide + Vector3.yAxis * n.RipUp
	if not Common.Tear(context, hold.Model, limbs, side) then
		hit(context, hold.Model, n.RipDamage, side)
	end
	Act.Caption(hold.Model, "Limb ripped off!")
	Act.Fx(context, Wire.Gush, hold.Torso.Position, Vector3.yAxis, 5)
end

local function throw(context: Context, animal: Animal)
	local n = animal.Spec.Numbers
	local out = fence(animal, animal.Position)
	local up = math.sqrt(2 * workspace.Gravity * (n.ThrowClear + 4))
	local air = 2 * up / workspace.Gravity
	local model = Hold.Release(context, animal, out * (n.ThrowDistance + 10) / air + Vector3.yAxis * up)
	if model then
		Act.Caption(model, "Over the fence!")
		Act.Ignore(context, animal, model)
	end
end

local function rampage(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	local hold = animal.Hold
	local elapsed = Act.Elapsed(context, animal)
	Act.Halt(animal, dt, 30)
	if state == "Swat" and animal.Step == 0 and elapsed >= 0.45 then
		animal.Step = 1
		swat(context, animal)
	elseif state == "Rip" and animal.Step == 0 and elapsed >= 0.5 then
		animal.Step = 1
		rip(context, animal)
		Hold.Release(context, animal, Vector3.yAxis * 6)
	elseif state == "Slam" and hold then
		local slam = math.floor(elapsed / n.SlamEvery)
		hold.Tug = Act.Root(animal).RightVector * (if slam % 2 == 0 then 3.5 else -3.5)
			- Vector3.yAxis * 3 * math.abs(math.sin(elapsed / n.SlamEvery * math.pi))
		if slam > animal.Step and slam <= n.Slams then
			animal.Step = slam
			hit(context, hold.Model, n.SlamPower * 0.35, Vector3.zero)
			Act.Fx(
				context,
				Wire.Dust,
				Vector3.new(hold.Torso.Position.X, animal.Pen.Floor, hold.Torso.Position.Z),
				Vector3.yAxis,
				9
			)
			Act.Fx(context, Wire.Thud, hold.Torso.Position, Vector3.yAxis, 30)
		end
	elseif state == "Pound" then
		if animal.Step == 0 then
			animal.Step = 1
			animal.Data.Pounded = Hold.Release(context, animal, nil)
		elseif animal.Step == 1 and elapsed >= n.PoundAt then
			animal.Step = 2
			local model: Model? = animal.Data.Pounded
			if model then
				hit(context, model, n.PoundDamage, -Vector3.yAxis * 8)
			end
			Act.Fx(context, Wire.Dust, Act.Point(animal, Vector3.new(0, 0, -3)), Vector3.yAxis, 12)
		end
	elseif state == "Throw" and animal.Step == 0 and elapsed >= 0.6 then
		animal.Step = 1
		throw(context, animal)
	end
	if Act.Done(context, animal) then
		if animal.Hold then
			Hold.Release(context, animal, nil)
		end
		Act.Enter(context, animal, "Rest", 1.5)
	end
end

local function hurl(context: Context, animal: Animal)
	local scan = workspace:GetPartBoundsInRadius(animal.Position, 8, context.Overlap)
	local combat = context.Services.CombatService
	for _, part in scan do
		if not part.Anchored and part.AssemblyMass < 400 and combat and combat.Hits then
			local out = fence(animal, animal.Position)
			local push = (out * 30 + Vector3.yAxis * 28) * 40
			combat.Hits.Prop(combat:Context(), part, part.Position, push, 0, nil)
			Act.Enter(context, animal, "Hurl", 1)
			return
		end
	end
end

function Gorilla.Start(context: Context, animal: Animal)
	calm(context, animal)
end

function Gorilla.Think(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	if state == "Calm" or state == "Sit" then
		if state == "Calm" then
			Act.Go(animal, animal.Goal or animal.Position, animal.Spec.Patrol, dt)
		else
			Act.Halt(animal, dt, 10)
		end
		if context.Now >= (animal.Data.GruntAt or 0) then
			animal.Data.GruntAt = context.Now + Act.Range(context, n.GruntMin, n.GruntMax)
			animal.Anchor:SetAttribute("Grunt", ((animal.Anchor:GetAttribute("Grunt") :: number?) or 0) + 1)
		end
		if Common.Think(context, animal) then
			local prey = Act.Prey(context, animal, animal.Spec.View + 8)
			if prey then
				animal.Target = prey
				Act.Look(animal, prey.Position)
				Act.Seen(context, animal.Position, 50)
				Act.Enter(context, animal, "Beat", n.BeatRun)
				return
			end
			if Common.Strike(context, animal) then
				return
			end
			if context.Random:NextNumber() < 0.02 then
				hurl(context, animal)
			end
		end
		if Act.Done(context, animal) then
			if state == "Calm" then
				Act.Enter(context, animal, "Sit", Act.Range(context, 3, 7))
			else
				calm(context, animal)
			end
		end
	elseif state == "Beat" or state == "Run" then
		local prey = Act.Fresh(context, animal, animal.Target)
		if not prey then
			calm(context, animal)
			return
		end
		animal.Target = prey
		Act.Look(animal, prey.Position)
		if state == "Beat" then
			Act.Halt(animal, dt, 20)
			Act.Turn(animal, prey.Position, dt)
			if Act.Done(context, animal) then
				Act.Enter(context, animal, "Run", animal.Spec.GiveUp)
			end
			return
		end
		Act.Go(animal, prey.Position, animal.Spec.Attack, dt, 30)
		Common.Charge(context, animal)
		Common.Sweep(context, animal, 60)
		if (Act.Mouth(animal) - prey.Position).Magnitude < animal.Spec.Reach + 1 then
			if Hold.Catch(context, animal, prey.Model, hands, nil, context.Feeders[prey.Model]) then
				Act.Caption(prey.Model, "Grabbed by the gorilla!")
				Act.Enter(context, animal, "Grab", n.Grab)
			end
		elseif Act.Done(context, animal) then
			Act.Ignore(context, animal, prey.Model)
			calm(context, animal)
		end
	elseif state == "Grab" then
		Act.Halt(animal, dt, 30)
		local hold = animal.Hold
		if hold then
			hold.Tug = Vector3.yAxis * math.sin(Act.Elapsed(context, animal) * math.pi / n.Grab) * 2
		end
		if Act.Done(context, animal) then
			if hold then
				hold.Tug = Vector3.zero
				style(context, animal)
			else
				calm(context, animal)
			end
		end
	elseif state == "Swat" or state == "Rip" or state == "Slam" or state == "Pound" or state == "Throw" then
		rampage(context, animal, dt)
	else
		Act.Halt(animal, dt, 20)
		if Act.Done(context, animal) then
			calm(context, animal)
		end
	end
end

function Gorilla.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Enter(context, animal, "Rest", 1.5)
end

return Gorilla
