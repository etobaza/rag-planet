--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Act = require(script.Parent.Act)
local Hold = require(script.Parent.Hold)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

local Common = {}

function Common.Think(context: Context, animal: Animal): boolean
	local data = animal.Data
	local at = data.ThinkAt or 0
	if context.Now < at then
		return false
	end
	data.ThinkAt = context.Now + Animals.ThinkEvery + context.Random:NextNumber(0, 0.05)
	return true
end

function Common.Strike(context: Context, animal: Animal, from: Vector3?, range: number?): boolean
	local strike = animal.Spec.Strike
	if not strike or #context.Walkers == 0 then
		return false
	end
	local data = animal.Data
	if context.Now < (data.SightAt or 0) then
		return false
	end
	data.SightAt = context.Now + Animals.SightEvery
	local origin = from or Act.Mouth(animal)
	local walker = Act.Walker(context, animal, range or animal.Spec.StrikeRange, origin)
	if not walker then
		return false
	end
	Act.Look(animal, walker.Position)
	Strike.Hit(context, animal, walker, strike, animal.Position)
	Act.Enter(context, animal, "Snap", 0.8, strike)
	return true
end

function Common.Charge(context: Context, animal: Animal)
	local data = animal.Data
	if context.Now < (data.ScareAt or 0) then
		return
	end
	data.ScareAt = context.Now + Animals.ScareEvery
	Act.Scare(context, animal.Position + Act.Forward(animal) * 10, 20, 1.5)
end

function Common.Meal(
	context: Context,
	animal: Animal,
	swallow: boolean,
	after: string,
	rest: number?
): boolean
	local meal = animal.Spec.Meal
	local hold = animal.Hold
	if not meal or not hold then
		Act.Enter(context, animal, after, rest)
		return true
	end
	if Act.Every(context, animal, meal.Every, meal.Every * 0.5) then
		if hold.Bites < meal.Bites then
			Hold.Bite(context, animal, meal.Every)
		else
			Hold.Finale(context, animal, swallow)
			if not swallow then
				Hold.Release(context, animal, nil)
			end
			Act.Enter(context, animal, after, rest)
			return true
		end
	end
	return false
end

function Common.Tear(context: Context, model: Model, names: { string }, fling: Vector3): boolean
	for _, name in names do
		local part = Act.Part(model, name)
		if part then
			Act.Hit(context, part, Body.Tear, 50, fling)
			return true
		end
	end
	return false
end

function Common.Torso(model: Model): BasePart?
	local torso = model:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso else nil
end

function Common.Sweep(context: Context, animal: Animal, power: number)
	local data = animal.Data
	if animal.Speed < 2 or context.Now < (data.SweepAt or 0) then
		return
	end
	data.SweepAt = context.Now + 0.3
	local size = animal.Spec.Collider
	local combat = context.Services.CombatService
	local hits = combat and combat.Hits
	if not size or not hits then
		return
	end
	local scale = animal.Spec.Scale
	local box = Act.Root(animal) * CFrame.new(animal.Spec.ColliderAt * scale)
	local push = Act.Forward(animal) * animal.Speed * 40
	for _, part in workspace:GetPartBoundsInBox(box, size * scale + Vector3.new(2, 0, 3), context.Overlap) do
		if not part.Anchored or part:GetAttribute("Breakable") ~= nil then
			hits.Prop(combat:Context(), part, part.Position, push, power, nil)
		end
	end
end

return Common
