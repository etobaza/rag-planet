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

local Spider = {}
local sag = 4

local function webHeight(animal: Animal, position: Vector3): number
	local pen = animal.Pen
	local offset = pen.CFrame:PointToObjectSpace(position)
	local half = pen.Size / 2
	local u = math.clamp(offset.X / math.max(1, half.X), -1, 1)
	local v = math.clamp(offset.Z / math.max(1, half.Z), -1, 1)
	local rim = (pen.Web or Vector3.new(0, pen.Top - sag, 0)).Y + sag
	return rim - sag * (1 - math.min(1, u * u + v * v)) - 0.4
end

local function climbSpeed(context: Context, animal: Animal): number
	local n = animal.Spec.Numbers
	for _, player in context.Walkers do
		if (player.Position - animal.Position).Magnitude < 60 then
			return n.Climb
		end
	end
	return n.Unseen
end

local function onWeb(context: Context, animal: Animal)
	animal.Goal = Act.Spot(context, animal, nil, 8)
	Act.Enter(context, animal, "Web", Act.Range(context, 3, 7))
end

local function hangPoint(context: Context, animal: Animal): CFrame
	local spot = Act.Spot(context, animal, nil, 10)
	local y = webHeight(animal, spot) - 3.4
	return CFrame.new(spot.X, y, spot.Z) * CFrame.Angles(0, context.Random:NextNumber(0, math.pi * 2), 0)
end

local function drinkable(context: Context, animal: Animal): Types.Hold?
	local data = animal.Data
	if context.Now < (data.DrinkAt or 0) then
		return nil
	end
	for _, hold in Hold.Cocoons(context, animal) do
		if hold.Model:GetAttribute("Alive") ~= false then
			return hold
		end
	end
	return nil
end

local function web(context: Context, animal: Animal, dt: number)
	local goal = animal.Goal or animal.Position
	Act.Go(animal, goal, animal.Spec.Patrol, dt)
	Act.Height(animal, webHeight(animal, animal.Position), dt, 12)
	if not Common.Think(context, animal) then
		return
	end
	Hold.Cocoons(context, animal)
	local n = animal.Spec.Numbers
	local prey =
		Act.Prey(context, animal, n.Seek, Vector3.new(animal.Position.X, animal.Pen.Floor, animal.Position.Z))
	if prey then
		animal.Target = prey
		Act.Look(animal, prey.Position)
		Act.Seen(context, prey.Position, 50)
		Act.Enter(context, animal, "Notice", n.Notice)
		return
	end
	local cocoon = drinkable(context, animal)
	if cocoon then
		animal.Data.Drinking = cocoon
		Act.Enter(context, animal, "Approach", 12)
		return
	end
	if Common.Strike(context, animal, nil, n.Seek * 0.4) then
		return
	end
	if Act.Done(context, animal) then
		onWeb(context, animal)
	end
end

local function hunt(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	local prey = Act.Fresh(context, animal, animal.Target)
	if not prey then
		animal.Target = nil
		Act.Look(animal, nil)
		Act.Enter(context, animal, "Climb")
		return
	end
	animal.Target = prey
	Act.Look(animal, prey.Position)
	if state == "Notice" then
		Act.Halt(animal, dt, 20)
		Act.Turn(animal, prey.Position, dt)
		if Act.Done(context, animal) then
			Act.Enter(context, animal, "Descend")
		end
	elseif state == "Descend" then
		Act.Halt(animal, dt, 40)
		Act.Height(animal, animal.Pen.Floor, dt, climbSpeed(context, animal) * 1.6)
		if animal.Position.Y <= animal.Pen.Floor + 0.05 then
			Act.Enter(context, animal, "Run", animal.Spec.GiveUp)
		end
	elseif state == "Run" then
		Act.Go(animal, prey.Position, n.Free, dt, 40)
		Act.Height(animal, animal.Pen.Floor, dt, 10)
		if (Act.Mouth(animal) - prey.Position).Magnitude < animal.Spec.Reach + 2.5 then
			Act.Enter(context, animal, "Lunge", n.Lunge)
		elseif Act.Done(context, animal) then
			Act.Ignore(context, animal, prey.Model)
			Act.Enter(context, animal, "Climb")
		end
	elseif state == "Lunge" then
		Act.Go(animal, prey.Position, n.Free * 1.4, dt, 80)
		if Act.Done(context, animal) then
			if (Act.Mouth(animal) - prey.Position).Magnitude > animal.Spec.Reach + 3 then
				Act.Enter(context, animal, "Run", animal.Spec.GiveUp)
				return
			end
			Act.Hit(context, prey.Torso, Body.Bullet, n.FangDamage, Vector3.zero)
			Act.Fx(context, Wire.Goo, prey.Position, Vector3.yAxis, 2)
			if Hold.Catch(context, animal, prey.Model, nil, nil, context.Feeders[prey.Model]) then
				Act.Caption(prey.Model, "Caught by the spider!")
				Act.Enter(context, animal, "Wrap", n.Wrap)
			else
				Act.Enter(context, animal, "Climb")
			end
		end
	end
end

local function carry(context: Context, animal: Animal, dt: number)
	local state = animal.State
	local hold = animal.Hold
	if state == "Wrap" then
		Act.Halt(animal, dt, 30)
		if hold then
			hold.Offset = CFrame.Angles(0, Act.Elapsed(context, animal) * 7, 0)
			hold.Socket = Vector3.new(0, 1.2, -3.2)
		end
		if Act.Done(context, animal) then
			if hold then
				hold.Offset = CFrame.identity
				hold.Socket = Vector3.new(0, -2.6, 1.2)
				hold.Model:SetAttribute("Cocoon", animal.Id)
			end
			Act.Enter(context, animal, "Haul")
		end
	elseif state == "Haul" then
		Act.Halt(animal, dt, 30)
		local top = webHeight(animal, animal.Position)
		Act.Height(animal, top, dt, climbSpeed(context, animal))
		if animal.Position.Y >= top - 0.05 then
			if hold then
				Hold.Park(context, animal, hangPoint(context, animal), animal.Spec.Numbers.Cocoons)
			end
			animal.Data.DrinkAt = context.Now + animal.Spec.Numbers.Drink
			onWeb(context, animal)
		end
	elseif state == "Climb" then
		Act.Halt(animal, dt, 30)
		local top = webHeight(animal, animal.Position)
		Act.Height(animal, top, dt, climbSpeed(context, animal))
		if animal.Position.Y >= top - 0.05 then
			onWeb(context, animal)
		end
	end
end

local function drink(context: Context, animal: Animal, dt: number)
	local cocoon: Types.Hold? = animal.Data.Drinking
	if not cocoon or cocoon.Freed or not cocoon.Model.Parent then
		animal.Data.Drinking = nil
		onWeb(context, animal)
		return
	end
	local spot = cocoon.Align.Position
	if animal.State == "Approach" then
		local distance = Act.Go(animal, spot, animal.Spec.Patrol, dt)
		Act.Height(animal, webHeight(animal, animal.Position), dt, 12)
		if distance < 2.5 then
			Act.Enter(context, animal, "Drink")
		elseif Act.Done(context, animal) then
			onWeb(context, animal)
		end
		return
	end
	Act.Halt(animal, dt, 20)
	local meal = animal.Spec.Meal
	if meal and Act.Every(context, animal, meal.Every, meal.Every * 0.5) then
		Act.Hit(context, cocoon.Torso, Body.Bullet, animal.Spec.Numbers.DrinkDamage, Vector3.zero)
		Act.Fx(context, Wire.Goo, cocoon.Torso.Position, -Vector3.yAxis, 1)
		if animal.Step >= meal.Bites then
			Act.Caption(cocoon.Model, "Drained by the spider")
			local feeder = cocoon.Feeder
			local progress = context.Services.ProgressService
			if feeder and progress and feeder.Parent then
				progress:Stunt(feeder, "Feed", 1)
			end
			animal.Data.Drinking = nil
			animal.Data.DrinkAt = context.Now + animal.Spec.Numbers.Drink
			onWeb(context, animal)
		end
	end
end

function Spider.Start(context: Context, animal: Animal)
	animal.Position = Vector3.new(animal.Position.X, webHeight(animal, animal.Position), animal.Position.Z)
	animal.Data.DrinkAt = context.Now + animal.Spec.Numbers.Drink
	onWeb(context, animal)
end

function Spider.Think(context: Context, animal: Animal, dt: number)
	local state = animal.State
	if state == "Web" then
		web(context, animal, dt)
	elseif state == "Notice" or state == "Descend" or state == "Run" or state == "Lunge" then
		hunt(context, animal, dt)
	elseif state == "Wrap" or state == "Haul" or state == "Climb" then
		carry(context, animal, dt)
	elseif state == "Approach" or state == "Drink" then
		drink(context, animal, dt)
	else
		Act.Halt(animal, dt, 20)
		if Act.Done(context, animal) then
			Act.Look(animal, nil)
			Act.Enter(context, animal, if animal.Position.Y < animal.Pen.Floor + 1 then "Climb" else "Web", 4)
		end
	end
end

function Spider.Release(context: Context, animal: Animal, _rescued: boolean)
	Act.Look(animal, nil)
	Act.Enter(context, animal, "Climb")
end

function Spider.Stop(context: Context, animal: Animal)
	Hold.Drop(context, animal)
end

function Spider.Ground(animal: Animal): number?
	local height = webHeight(animal, animal.Position)
	return if math.abs(animal.Position.Y - height) < 2 then height else nil
end

return Spider
