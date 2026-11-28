--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Act = require(script.Parent.Parent.Act)
local Common = require(script.Parent.Parent.Common)
local Hold = require(script.Parent.Parent.Hold)
local KennelRoute = require(script.Parent.Parent.KennelRoute)
local Types = require(script.Parent.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

local Dog = {}
local flat = Vector3.new(1, 0, 1)

local function guard(animal: Animal): boolean
	return animal.Kind == "Dog"
end

local function ownerRoot(animal: Animal): BasePart?
	local owner = animal.Owner
	local character = owner and owner.Parent and owner.Character
	local root = character and character.PrimaryPart
	if not root or not owner or owner:GetAttribute("Walking") ~= true then
		return nil
	end
	return root
end

local function go(
	animal: Animal,
	target: Vector3,
	speed: number,
	dt: number,
	accel: number?
): (number, boolean)
	if not guard(animal) then
		return Act.Go(animal, target, speed, dt, accel), true
	end
	local point = KennelRoute.Goal(animal.Pen, animal.Position, target)
	Act.Go(animal, point, if point == target then speed else math.min(speed, 12), dt, accel)
	Act.Height(animal, if point == animal.Pen.Home then point.Y else animal.Pen.Floor, dt, 12)
	return ((target - animal.Position) * flat).Magnitude, point == target
end

local function faceDoor(animal: Animal, dt: number): number
	local door = animal.Pen.KennelDoor
	return if door then Act.Turn(animal, animal.Position + door.LookVector * 4, dt) else 0
end

local function idle(context: Context, animal: Animal)
	animal.Target = nil
	Act.Look(animal, nil)
	if guard(animal) then
		if ownerRoot(animal) and context.Now < (animal.Data.OutUntil or 0) then
			Act.Enter(context, animal, "Heel")
		else
			animal.Owner = nil
			animal.Anchor:SetAttribute("Owner", 0)
			Act.Enter(context, animal, "Return")
		end
		return
	end
	animal.Goal = Act.Spot(context, animal, nil, 3)
	Act.Enter(context, animal, "Patrol", Act.Range(context, 3, 7))
end

local function penned(context: Context, animal: Animal, model: Model): boolean
	for _, pen in context.Pens do
		if pen ~= animal.Pen and pen.Inside[model] then
			return true
		end
	end
	return false
end

local function find(context: Context, animal: Animal): Types.Prey?
	local range = animal.Spec.Numbers.Range
	if not guard(animal) then
		return Act.Prey(context, animal)
	end
	local best: Types.Prey? = nil
	local gap = range or 120
	for _, prey in context.Prey do
		local skip = animal.Skip[prey.Model]
		if
			(skip and skip > context.Now)
			or context.Held[prey.Model]
			or penned(context, animal, prey.Model)
		then
			continue
		end
		local distance = (prey.Position - animal.Position).Magnitude
		if distance < gap then
			best, gap = prey, distance
		end
	end
	return best
end

local function seek(context: Context, animal: Animal, prey: Types.Prey)
	animal.Target = prey
	Act.Look(animal, prey.Position)
	Act.Enter(context, animal, "Bark", animal.Spec.Numbers.Bark)
end

local function heel(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local root = ownerRoot(animal)
	if not root or context.Now >= (animal.Data.OutUntil or 0) then
		idle(context, animal)
		return
	end
	local behind = root.Position - root.CFrame.LookVector * n.Gap
	local distance = ((behind - animal.Position) * flat).Magnitude
	local speed = if distance > n.RunAt
		then n.Run
		elseif distance > 10 then n.Trot
		elseif distance > 2 then n.Walk
		else 0
	if speed > 0 then
		go(animal, behind, speed, dt)
	else
		Act.Halt(animal, dt, 20)
		Act.Turn(animal, root.Position, dt)
	end
	if context.Now < (animal.Data.RecallUntil or 0) then
		return
	end
	if Common.Think(context, animal) then
		local target: Model? = animal.Data.Sent
		if target then
			animal.Data.Sent = nil
			for _, prey in context.Prey do
				if prey.Model == target then
					seek(context, animal, prey)
					return
				end
			end
		end
		local prey = find(context, animal)
		if prey then
			seek(context, animal, prey)
		end
	end
end

local function fetchHome(animal: Animal): Vector3
	local door = animal.Pen.KennelDoor
	return if door then door.Position + door.LookVector * 2.5 else animal.Pen.Home
end

local function chase(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local target = animal.Target
	local owner = target and context.Held[target.Model]
	if
		owner
		and owner ~= animal
		and (owner.Kind == "Dog" or owner.Kind == "Hound")
		and owner.State == "Drag"
	then
		owner.Data.Helper = animal
		Act.Enter(context, animal, "Tug", 6)
		return
	end
	local prey = Act.Fresh(context, animal, target)
	if guard(animal) and not prey and target then
		for _, current in context.Prey do
			if current.Model == target.Model and not context.Held[current.Model] then
				prey = current
			end
		end
	end
	if not prey then
		idle(context, animal)
		return
	end
	animal.Target = prey
	Act.Look(animal, prey.Position)
	local state = animal.State
	if state == "Bark" then
		Act.Halt(animal, dt, 30)
		Act.Turn(animal, prey.Position, dt)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Seek", n.Seek)
		end
	elseif state == "Seek" then
		local _, clear = go(animal, prey.Position, animal.Spec.Attack, dt, 60)
		if not guard(animal) then
			Act.Height(animal, animal.Pen.Floor, dt, 30)
		end
		Common.Sweep(context, animal, 25)
		if clear and (Act.Mouth(animal) - prey.Position).Magnitude < animal.Spec.Reach + 1 then
			Act.Enter(context, animal, "Lunge", n.Lunge)
		elseif Act.Done(context, animal) then
			Act.Ignore(context, animal, prey.Model)
			idle(context, animal)
		end
	elseif state == "Lunge" then
		local _, clear = go(animal, prey.Position, animal.Spec.Attack * 0.6, dt, 60)
		if Act.Done(context, animal) then
			if
				guard(animal)
				and (not clear or (Act.Mouth(animal) - prey.Position).Magnitude > animal.Spec.Reach + 1)
			then
				idle(context, animal)
				return
			end
			Act.Hit(context, prey.Torso, Body.Sharp, n.BiteDamage, Act.Forward(animal) * 4)
			if Hold.Catch(context, animal, prey.Model, nil, nil, context.Feeders[prey.Model]) then
				Act.Caption(prey.Model, if guard(animal) then "Get him, boy!" else "Dragged to the den!")
				Act.Enter(context, animal, "Drag", n.PullSeconds)
			else
				idle(context, animal)
			end
		end
	end
end

local function maul(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local hold = animal.Hold
	local state = animal.State
	if not hold then
		idle(context, animal)
		return
	end
	if state == "Drag" then
		local home = fetchHome(animal)
		local helper: Animal? = animal.Data.Helper
		local distance = go(animal, home, n.Pull, dt)
		if helper and helper.State == "Tug" then
			local side = math.sin(Act.Elapsed(context, animal) * 5)
			hold.Tug = (helper.Position - animal.Position) * flat * 0.12 * side
		else
			hold.Tug = Vector3.zero
		end
		if distance < 5 or Act.Done(context, animal) then
			if distance < 5 and guard(animal) then
				local owner = animal.Owner
				local progress = context.Services.ProgressService
				if owner and progress then
					progress:Stunt(owner, "DogFetch", 1)
				end
			end
			hold.Tug = Vector3.zero
			Act.Enter(context, animal, "Worry", n.Worry)
		end
	elseif state == "Worry" then
		Act.Halt(animal, dt, 20)
		hold.Tug = Act.Root(animal).RightVector * math.sin(Act.Elapsed(context, animal) * 22) * 1.6
		if Act.Every(context, animal, 0.5) then
			Act.Hit(context, hold.Torso, Body.Sharp, 2, Vector3.zero)
			Act.Fx(context, Wire.Goo, hold.Torso.Position, Vector3.yAxis, 1)
		end
		if Act.Done(context, animal) then
			hold.Tug = Vector3.zero
			Act.Enter(context, animal, "Gnaw", n.Gnaw)
		end
	elseif state == "Gnaw" then
		Act.Halt(animal, dt, 20)
		hold.Tug = Vector3.new(0, -1.5, 0)
		if Act.Every(context, animal, 1) then
			Act.Hit(context, hold.Torso, Body.Sharp, 3, Vector3.zero)
		end
		if Act.Done(context, animal) then
			local model = Hold.Release(context, animal, nil)
			Act.Ignore(context, animal, model)
			idle(context, animal)
		end
	end
end

function Dog.Start(context: Context, animal: Animal)
	if guard(animal) then
		animal.Position = animal.Pen.Home
		faceDoor(animal, math.pi)
		Act.Enter(context, animal, "Home")
	else
		idle(context, animal)
	end
end

function Dog.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	if state == "Home" then
		Act.Halt(animal, dt, 20)
		if Common.Think(context, animal) then
			Common.Strike(context, animal)
		end
	elseif state == "Return" then
		local home = animal.Pen.Home
		if ((animal.Position - home) * flat).Magnitude > 0.65 then
			go(animal, home, animal.Spec.Numbers.Trot or animal.Spec.Patrol, dt)
		else
			Act.Halt(animal, dt, 42)
			Act.Height(animal, home.Y, dt, 12)
			if animal.Speed < 0.1 and math.abs(faceDoor(animal, dt)) < 0.18 then
				animal.Data.Free = nil
				Act.Enter(context, animal, "Home")
			end
		end
	elseif state == "Greet" then
		Act.Halt(animal, dt, 30)
		local root = ownerRoot(animal)
		if root then
			Act.Turn(animal, root.Position, dt)
		end
		if Act.Done(context, animal) then
			idle(context, animal)
		end
	elseif state == "Heel" then
		heel(context, animal, dt)
	elseif state == "Patrol" then
		Act.Go(animal, animal.Goal or animal.Position, animal.Spec.Patrol * 0.5, dt)
		if Common.Think(context, animal) then
			local prey = find(context, animal)
			if prey then
				seek(context, animal, prey)
				return
			end
			Common.Strike(context, animal)
		end
		if animal.State == "Patrol" and Act.Done(context, animal) then
			Act.Enter(context, animal, "Sit", Act.Range(context, 3, 8))
		end
	elseif state == "Bark" or state == "Seek" or state == "Lunge" then
		chase(context, animal, dt)
	elseif state == "Drag" or state == "Worry" or state == "Gnaw" then
		maul(context, animal, dt)
	elseif state == "Tug" then
		local target = animal.Target
		local owner = target and context.Held[target.Model]
		if not owner or owner.State ~= "Drag" or Act.Done(context, animal) or not target then
			idle(context, animal)
			return
		end
		local away = (target.Torso.Position - owner.Position) * flat
		local pull = target.Torso.Position + (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 2
		Act.Go(animal, pull, 4, dt)
		Act.Look(animal, target.Torso.Position)
	else
		Act.Halt(animal, dt, 20)
		if Act.Done(context, animal) then
			idle(context, animal)
		end
	end
end

function Dog.Release(context: Context, animal: Animal, _rescued: boolean)
	idle(context, animal)
end

function Dog.Whistle(context: Context, animal: Animal, player: Player)
	animal.Owner = player
	animal.Data.Free = true
	animal.Data.OutUntil = context.Now + (animal.Spec.Numbers.Out or 90)
	animal.Anchor:SetAttribute("Owner", player.UserId)
	if animal.State == "Home" or animal.State == "Return" then
		Act.Enter(context, animal, "Greet", 0.48)
	end
end

function Dog.Send(context: Context, animal: Animal, model: Model?)
	animal.Data.OutUntil = context.Now + (animal.Spec.Numbers.Out or 90)
	if not model then
		local target = animal.Target
		Act.Ignore(context, animal, if target then target.Model else nil)
		animal.Data.Sent = nil
		animal.Data.RecallUntil = context.Now + 5
		if animal.Hold then
			Hold.Release(context, animal, nil)
		end
		idle(context, animal)
		return
	end
	animal.Data.RecallUntil = nil
	animal.Data.Sent = model
	if animal.State ~= "Heel" then
		if animal.Hold then
			Hold.Release(context, animal, nil)
		end
		Act.Enter(context, animal, "Heel")
	end
end

return Dog
