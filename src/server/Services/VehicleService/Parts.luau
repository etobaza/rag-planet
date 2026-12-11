--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Dents = require(script.Parent.Dents)
local Loose = require(script.Parent.Loose)
local Rubble = require(script.Parent.Parent.Parent.Utils.Rubble)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context
type Piece = Types.Piece

local Parts = {}

local tuning, blast = Vehicles.Parts, Vehicles.Blast
local random = Random.new()
local piercing: { [number]: boolean } = { [Body.Bullet] = true, [Body.Sharp] = true, [Body.Blast] = true }

local function hide(piece: Piece)
	local parts: { Instance } = piece.Part:GetDescendants()
	table.insert(parts, piece.Part)
	for _, item in parts do
		if item:IsA("BasePart") then
			table.insert(
				piece.Looks,
				{ Part = item, Transparency = item.Transparency, CanQuery = item.CanQuery }
			)
			item.Transparency = 1
			item.CanQuery = false
		end
	end
end

local function spin(): Vector3
	return Vector3.new(random:NextNumber(-6, 6), random:NextNumber(-6, 6), random:NextNumber(-6, 6))
end

local function sag(vehicle: Vehicle, wheel: BasePart, by: number)
	local spring = wheel:FindFirstChild("Spring")
	if spring and spring:IsA("SpringConstraint") then
		spring.FreeLength += vehicle.Row.Radius * (1 - tuning.FlatRadius) * by
	end
end

local function outward(vehicle: Vehicle, piece: Piece): Vector3
	local away = piece.Part.Position - vehicle.Chassis.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	return if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
end

function Parts.Of(vehicle: Vehicle, part: Instance): Piece?
	local current: Instance? = part
	while current and current ~= vehicle.Model do
		if current:IsA("BasePart") then
			local piece = vehicle.ByPart[current]
			if piece then
				return piece
			end
		end
		current = current.Parent
	end
	return nil
end

function Parts.Detach(context: Context, vehicle: Vehicle, piece: Piece, velocity: Vector3)
	if piece.Gone or piece.Kind ~= "Panel" then
		return
	end
	piece.Gone = true
	local indices = { piece.Index }
	for _, other in vehicle.Pieces do
		if other.Host == piece and not other.Gone then
			other.Gone = true
			hide(other)
			table.insert(indices, other.Index)
		end
	end
	hide(piece)
	Rubble.Send(vehicle.Model, indices, vehicle.Chassis.AssemblyLinearVelocity + velocity, spin(), 0)
	context.Services.FxService:Emit(Wire.Spark, piece.Part.Position, outward(vehicle, piece), 4)
end

function Parts.Shatter(context: Context, vehicle: Vehicle, piece: Piece, velocity: Vector3)
	if piece.Gone or (piece.Kind ~= "Pane" and piece.Kind ~= "Lamp") then
		return
	end
	piece.Gone = true
	hide(piece)
	local shards = if piece.Kind == "Pane" then tuning.Shards else 2
	Rubble.Send(
		vehicle.Model,
		{ piece.Index },
		vehicle.Chassis.AssemblyLinearVelocity + velocity,
		spin(),
		Rubble.Brief + Rubble.Shards(shards)
	)
	context.Services.FxService:Emit(
		Wire.Break,
		piece.Part.Position,
		outward(vehicle, piece),
		Wire.Debris.Glass + (if piece.Kind == "Pane" then 16 else 0)
	)
end

function Parts.Pop(context: Context, vehicle: Vehicle, piece: Piece)
	local wheel = piece.Wheel
	if piece.Gone or not wheel then
		return
	end
	piece.Gone = true
	local size = piece.Part.Size
	local thin = math.min(size.X, size.Y, size.Z)
	local flat = tuning.FlatRadius
	piece.Part.Size = Vector3.new(
		if size.X == thin then size.X else size.X * flat,
		if size.Y == thin then size.Y else size.Y * flat,
		if size.Z == thin then size.Z else size.Z * flat
	)
	sag(vehicle, wheel, -1)
	local grip = wheel.CustomPhysicalProperties
	if grip then
		wheel.CustomPhysicalProperties = PhysicalProperties.new(
			grip.Density,
			grip.Friction * tuning.FlatGrip,
			grip.Elasticity,
			grip.FrictionWeight,
			grip.ElasticityWeight
		)
	end
	local axle = wheel:FindFirstChild("Axle")
	if axle then
		axle:SetAttribute("Flat", true)
	end
	local fx = context.Services.FxService
	fx:Emit(Wire.Pop, wheel.Position, Vector3.yAxis, 2)
	fx:Emit(Wire.Dust, wheel.Position, outward(vehicle, piece), 3)
end

function Parts.Restore(vehicle: Vehicle)
	for _, piece in vehicle.Pieces do
		piece.Hp = piece.Full
		if not piece.Gone then
			continue
		end
		piece.Gone = false
		for _, look in piece.Looks do
			look.Part.Transparency = look.Transparency
			look.Part.CanQuery = look.CanQuery
		end
		table.clear(piece.Looks)
		local wheel = piece.Wheel
		if wheel and piece.Size then
			piece.Part.Size = piece.Size
			sag(vehicle, wheel, 1)
			if piece.Grip then
				wheel.CustomPhysicalProperties = piece.Grip
			end
			local axle = wheel:FindFirstChild("Axle")
			if axle then
				axle:SetAttribute("Flat", nil)
			end
		end
	end
end

function Parts.Scatter(context: Context, vehicle: Vehicle, strength: number)
	for _, piece in vehicle.Pieces do
		if piece.Gone then
			continue
		end
		local velocity = (outward(vehicle, piece) + Vector3.new(0, 0.8, 0)) * strength
		if piece.Kind == "Panel" then
			Parts.Detach(context, vehicle, piece, velocity)
		elseif piece.Kind == "Tyre" then
			Parts.Pop(context, vehicle, piece)
		else
			Parts.Shatter(context, vehicle, piece, velocity * 0.5)
		end
	end
end

function Parts.Hit(
	context: Context,
	vehicle: Vehicle,
	part: BasePart,
	point: Vector3,
	impulse: Vector3,
	amount: number,
	kind: number?
): number
	local piece = Parts.Of(vehicle, part)
	local share = 1
	if not piece or piece.Kind ~= "Tyre" then
		Dents.Hit(context, vehicle, point, impulse, amount, kind)
	end
	if piece and not piece.Gone then
		local speed = impulse.Magnitude * Sandbox.ImpulseScale
		local along = if speed > 0.01 then impulse.Unit else Vector3.zero
		local velocity = (outward(vehicle, piece) * 0.6 + along * 0.5 + Vector3.new(0, 0.6, 0))
			* math.clamp(tuning.Fling + speed, tuning.Fling, tuning.Fling * 2.5)
		if piece.Kind == "Pane" or piece.Kind == "Lamp" then
			share = 0
			if amount > 0 or speed > 4 then
				Parts.Shatter(context, vehicle, piece, along * math.min(speed + 6, 24))
			end
		elseif piece.Kind == "Tyre" then
			share = 0
			if kind and piercing[kind] then
				piece.Hp -= amount
				if piece.Hp <= 0 then
					Parts.Pop(context, vehicle, piece)
				end
			end
		else
			share = tuning.Share
			piece.Hp -= amount
			if piece.Hp <= 0 then
				Parts.Detach(context, vehicle, piece, velocity)
			end
		end
	end
	local engine = vehicle.Chassis:FindFirstChild("Engine")
	if
		engine
		and engine:IsA("Attachment")
		and (engine.WorldPosition - point).Magnitude < tuning.EngineReach
	then
		share *= tuning.Engine
	end
	return amount * tuning.Tool * share
end

function Parts.Blast(context: Context, vehicle: Vehicle, center: Vector3, radius: number, speed: number)
	Dents.Blast(context, vehicle, center, radius, speed)
	for _, piece in vehicle.Pieces do
		if piece.Gone then
			continue
		end
		local offset = piece.Part.Position - center
		local near = offset.Magnitude / radius
		local away = if offset.Magnitude > 0.05 then offset.Unit else Vector3.yAxis
		local velocity = (away + Vector3.new(0, 0.6, 0)) * blast.Throw * math.max(0.3, 1 - near)
		if
			near
			< (if piece.Kind == "Pane" then blast.Pane elseif piece.Kind == "Lamp" then blast.Lamp else 0)
		then
			Parts.Shatter(context, vehicle, piece, velocity * 0.5)
		elseif piece.Kind == "Tyre" and near < blast.Tyre then
			Parts.Pop(context, vehicle, piece)
		elseif piece.Kind == "Panel" and near < blast.Panel then
			Parts.Detach(context, vehicle, piece, velocity)
		end
	end
	local chassis = vehicle.Chassis
	local offset = chassis.Position - center
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local angle = random:NextNumber(0, math.pi * 2)
	local out = if flat.Magnitude > 0.5 then flat.Unit else Vector3.new(math.cos(angle), 0, math.sin(angle))
	local mass = chassis.AssemblyMass
	local gain = math.clamp(blast.Mass / mass, 0.2, 1.2) * blast.Scale
	local velocity = (out + Vector3.yAxis * blast.Lift).Unit * speed * gain
	local half = chassis.Size / 2
	local toward = chassis.CFrame:VectorToObjectSpace(-out)
	local point = chassis.CFrame * Vector3.new(toward.X * half.X * 0.7, -half.Y, toward.Z * half.Z * 0.7)
	Loose.Push(vehicle, velocity * mass, point)
end

return Parts
