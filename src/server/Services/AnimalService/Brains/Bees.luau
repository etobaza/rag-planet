--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Act = require(script.Parent.Parent.Act)
local Common = require(script.Parent.Parent.Common)
local Strike = require(script.Parent.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

local Bees = {}

local function sting(context: Context, animal: Animal)
	local n = animal.Spec.Numbers
	local reach = animal.Spec.Reach
	for _, prey in context.Prey do
		if (prey.Position - animal.Position).Magnitude < reach and not context.Held[prey.Model] then
			Act.Hit(context, prey.Torso, Body.Poison, n.Poison, Vector3.zero)
			Act.Hit(context, prey.Torso, Body.Sharp, n.Pierce, Vector3.zero)
		end
	end
	for _, walker in context.Walkers do
		local ready = animal.Cooldowns[walker.Player]
		if (walker.Position - animal.Position).Magnitude < reach and not (ready and ready > context.Now) then
			Strike.Hit(context, animal, walker, "Sting", animal.Position)
		end
	end
end

local function nearest(context: Context, animal: Animal): Vector3?
	local data = animal.Data
	if context.Now < (data.Calm or 0) then
		return nil
	end
	local best: Vector3? = nil
	local gap = if context.Now < (data.Stir or 0) then 60 else 40
	for _, prey in context.Prey do
		local distance = (prey.Position - animal.Position).Magnitude
		if distance < gap and Act.Inside(animal.Pen, prey.Position, 10) then
			best, gap = prey.Position, distance
		end
	end
	for _, walker in context.Walkers do
		local distance = (walker.Position - animal.Position).Magnitude
		if distance < gap then
			best, gap = walker.Position, distance
		end
	end
	return best
end

function Bees.Start(context: Context, animal: Animal)
	Act.Enter(context, animal, "Swarm", 2)
end

function Bees.Think(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local data = animal.Data
	if Common.Think(context, animal) then
		data.Chase = nearest(context, animal)
		local state = if data.Chase then "Chase" else "Swarm"
		if state ~= animal.State then
			Act.Enter(context, animal, state)
		end
	end
	local chase: Vector3? = data.Chase
	local wobble = Vector3.new(math.sin(context.Now * 1.7), 0, math.cos(context.Now * 1.3)) * 3
	if chase then
		Act.Go(animal, chase + wobble, animal.Spec.Attack, dt, 40)
		Act.Height(animal, chase.Y + 1, dt, 10)
	else
		local home = animal.Pen.Home
		local angle = context.Now * 0.6 + animal.Id
		Act.Go(animal, home + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 8, animal.Spec.Patrol, dt)
		Act.Height(animal, animal.Pen.Floor + n.Height + math.sin(context.Now * 2) * 1.5, dt, 6)
	end
	if Act.Every(context, animal, n.Every, n.Every) and context.Now >= (data.Calm or 0) then
		sting(context, animal)
	end
end

return Bees
