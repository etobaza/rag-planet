--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalSenses = require(ReplicatedStorage.Config.AnimalSenses)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Act = require(script.Parent.Act)
local Types = require(script.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context

export type React = {
	Name: string,
	Row: AnimalSenses.Reaction,
	Move: string,
	Strength: number,
	Point: Vector3,
	Source: Instance?,
	Player: Player?,
	Goal: Vector3,
	Arrived: boolean,
	Struck: boolean,
}

local Moves = {}
local flat = Vector3.new(1, 0, 1)
local locomotion =
	{ Away = true, Shelter = true, Stalk = true, Approach = true, Chase = true, Lunge = true, Ram = true }
Moves.Vertical = table.freeze({ Surface = true, Rear = true, Sink = true })

local function speed(animal: Animal, name: string?): number
	local spec = animal.Spec
	local listed = if name then spec.Numbers[name] else nil
	if type(listed) == "number" then
		return listed
	elseif name == "Attack" then
		return spec.Attack
	elseif name == "Run" then
		return spec.Attack * 0.7
	elseif name == "Walk" then
		return spec.Patrol * 0.6
	end
	return spec.Patrol
end

local function edge(animal: Animal, target: Vector3, inset: number): Vector3
	local pen = animal.Pen
	if pen.Radius then
		local offset = (target - pen.Center) * flat
		local limit = math.max(1, pen.Radius - inset)
		if offset.Magnitude > limit then
			local point = pen.Center + offset.Unit * limit
			return Vector3.new(point.X, target.Y, point.Z)
		end
		return target
	end
	local point = pen.CFrame:PointToObjectSpace(target)
	local half = pen.Size / 2
	local x = math.clamp(point.X, -half.X + inset, half.X - inset)
	local z = math.clamp(point.Z, -half.Z + inset, half.Z - inset)
	return pen.CFrame:PointToWorldSpace(Vector3.new(x, point.Y, z))
end

local function far(context: Context, animal: Animal, from: Vector3): Vector3
	local best, gap = animal.Position, -math.huge
	local perches: { Vector3 }? = animal.Data.Perches
	if perches then
		for _, perch in perches do
			local score = ((perch - from) * flat).Magnitude
				- ((perch - animal.Position) * flat).Magnitude * 0.5
			if score > gap then
				best, gap = perch, score
			end
		end
	end
	for _ = 1, 4 do
		local spot = Act.Spot(context, animal, nil, 4)
		local score = ((spot - from) * flat).Magnitude - ((spot - animal.Position) * flat).Magnitude * 0.5
		if score > gap then
			best, gap = spot, score
		end
	end
	return best
end

local function look(animal: Animal, point: Vector3)
	local current = animal.Look
	if not current or (current - point).Magnitude > 2 then
		Act.Look(animal, point)
	end
end

local function scare(context: Context, position: Vector3, radius: number)
	local npcs = context.Services.NpcService
	if npcs and npcs.Scare then
		npcs:Scare(position, radius, 3)
	end
end

function Moves.Where(react: React): Vector3
	local source = react.Source
	if source and source.Parent then
		if source:IsA("BasePart") then
			return source.Position
		elseif source:IsA("Model") and source.PrimaryPart then
			return source.PrimaryPart.Position
		end
	end
	return react.Point
end

function Moves.Begin(context: Context, animal: Animal, react: React, rooted: boolean)
	local move = react.Row.Move
	local data = animal.Data
	if locomotion[move] and (rooted or data.Free) then
		move = "Face"
	elseif locomotion[move] and data.Perched then
		data.Perched = nil
		data.Floor = animal.Pen.Floor
	end
	react.Move = move
	if move == "Away" or move == "Shelter" then
		react.Goal = far(context, animal, react.Point)
	end
	look(animal, react.Point)
	local row = react.Row
	if row.Scare and move ~= "Lunge" and move ~= "Ram" then
		scare(context, animal.Position, row.Scare)
	end
end

local function hurl(context: Context, animal: Animal, target: Vector3)
	local hand = Act.Point(animal, Vector3.new(0, 4.5, -2))
	local landing = edge(animal, target, -3)
	local toward = (landing - hand) * flat
	Act.Fx(context, Wire.Dust, hand, if toward.Magnitude > 0.1 then toward.Unit else Vector3.yAxis, 5)
	Act.Fx(context, Wire.Thud, landing, Vector3.yAxis, 6)
	scare(context, landing, 12)
end

local function impact(context: Context, animal: Animal, react: React)
	react.Struck = true
	local front = animal.Position + Act.Forward(animal) * (animal.Spec.Reach + 2)
	Act.Fx(context, Wire.Dust, Vector3.new(front.X, animal.Pen.Floor, front.Z), Vector3.yAxis, 8)
	Act.Fx(context, Wire.Thud, front, Act.Forward(animal), 8)
	scare(context, front, react.Row.Scare or 22)
end

local function stand(context: Context, animal: Animal, react: React, target: Vector3, dt: number)
	local move = react.Move
	Act.Halt(animal, dt, if move == "Jump" or move == "Brake" then 60 else 25)
	if move ~= "Hold" then
		Act.Turn(animal, target, dt)
	end
	if move == "Rear" then
		Act.Height(animal, animal.Pen.Floor, dt, 6)
	elseif move == "Throw" and not react.Struck and Act.Elapsed(context, animal) >= 0.5 then
		react.Struck = true
		hurl(context, animal, target)
	end
end

local function approach(context: Context, animal: Animal, react: React, target: Vector3, dt: number)
	local row = react.Row
	if react.Arrived then
		Act.Halt(animal, dt, 25)
		Act.Turn(animal, target, dt)
		return
	end
	local goal = edge(animal, target, 2)
	local distance = Act.Approach(animal, goal, speed(animal, row.Speed), dt)
	local snout = -animal.Spec.Mouth.Z * animal.Spec.Scale
	if distance < snout + 2.5 and row.Arrive then
		react.Arrived = true
		local hold = row.Hold or { 2, 3 }
		Act.Enter(context, animal, row.Arrive, Act.Range(context, hold[1], hold[2]))
	end
end

local function charge(context: Context, animal: Animal, react: React, target: Vector3, dt: number)
	local goal = edge(animal, target, 2)
	local accel = animal.Spec.Numbers.Accel
	Act.Go(animal, goal, speed(animal, react.Row.Speed), dt, if type(accel) == "number" then accel else 60)
	local close = ((goal - animal.Position) * flat).Magnitude < animal.Spec.Reach + 1
	if react.Move == "Lunge" then
		if not react.Struck and (close or Act.Elapsed(context, animal) >= 0.45) then
			impact(context, animal, react)
		end
	elseif close and not react.Struck then
		impact(context, animal, react)
		animal.Until = context.Now
	end
end

function Moves.Step(context: Context, animal: Animal, react: React, dt: number)
	local move = react.Move
	local target = Moves.Where(react)
	if move == "Away" or move == "Shelter" then
		Act.Go(animal, react.Goal, speed(animal, react.Row.Speed), dt)
		if ((react.Goal - animal.Position) * flat).Magnitude < 1.5 then
			Act.Turn(animal, react.Point, dt)
		end
	elseif move == "Stalk" then
		local goal = edge(animal, target, 3)
		if ((goal - animal.Position) * flat).Magnitude > 3 then
			Act.Go(animal, goal, speed(animal, react.Row.Speed), dt)
		else
			Act.Halt(animal, dt, 20)
			Act.Turn(animal, target, dt)
		end
	elseif move == "Approach" then
		approach(context, animal, react, target, dt)
	elseif move == "Chase" then
		Act.Go(animal, edge(animal, target, 2), speed(animal, react.Row.Speed), dt)
	elseif move == "Lunge" or move == "Ram" then
		charge(context, animal, react, target, dt)
	elseif move == "Surface" then
		Act.Approach(animal, edge(animal, target, 4), speed(animal, react.Row.Speed) * 0.6, dt)
		Act.Height(animal, animal.Pen.Top - 1.2, dt, 5)
	elseif move == "Sink" then
		Act.Halt(animal, dt, 30)
		Act.Height(animal, animal.Pen.Floor - 1.6, dt, 8)
	else
		stand(context, animal, react, target, dt)
	end
	look(animal, target)
end

return Moves
