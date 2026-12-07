--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)

type Blast = {
	At: number,
	Center: Vector3,
	Radius: number,
	Kind: number,
	Damage: number,
	Impulse: number,
	By: Player?,
	Cap: number,
}
export type Blow = { Cause: number, Limb: number, Count: number, Point: Vector3, Direction: Vector3 }

local Strikes = {}
local blasts: { Blast } = {}

local function finite(value: any): boolean
	return typeof(value) == "Vector3" and value == value and value.Magnitude < 1e7
end

function Strikes.Read(cause: any, limb: any, count: any, point: any, direction: any): Blow?
	if
		type(cause) ~= "number"
		or type(limb) ~= "number"
		or type(count) ~= "number"
		or not Config.Limbs[limb]
		or not finite(point)
		or not finite(direction)
		or direction.Magnitude < 0.01
	then
		return nil
	end
	return {
		Cause = cause,
		Limb = limb,
		Count = math.clamp(count, 1, 12),
		Point = point,
		Direction = direction.Unit,
	}
end

function Strikes.Blast(
	center: Vector3,
	radius: number,
	kind: number,
	damage: number,
	impulse: number,
	by: Player?,
	cap: number?
)
	if #blasts >= Config.BlastKept then
		table.remove(blasts, 1)
	end
	table.insert(blasts, {
		At = os.clock(),
		Center = center,
		Radius = radius,
		Kind = kind,
		Damage = damage,
		Impulse = impulse,
		By = by,
		Cap = cap or 62,
	})
end

local function recent(point: Vector3, at: Vector3): Blast?
	local now = os.clock()
	for index = #blasts, 1, -1 do
		local blast = blasts[index]
		if
			now - blast.At < Config.BlastSeconds
			and (blast.Center - point).Magnitude < 2
			and (blast.Center - at).Magnitude < blast.Radius + 4
		then
			return blast
		end
	end
	return nil
end

local function burst(services: { [string]: any }, part: BasePart, point: Vector3)
	local blast = recent(point, part.Position)
	if not blast then
		return
	end
	local away = part.Position - blast.Center
	local gap = math.min(away.Magnitude, blast.Radius * 0.95)
	local amount = Combat.BlastDamage(blast.Damage, gap, blast.Radius, false)
	local fling = Combat.BlastSpeed(blast.Impulse * Sandbox.ImpulseScale, gap, blast.Radius, blast.Cap)
	local direction = ((if away.Magnitude > 0.05 then away.Unit else Vector3.yAxis) + Vector3.yAxis * 0.45).Unit
	local kind = if amount < 20 then Body.Blunt else blast.Kind
	services.NpcService:Hit(
		part,
		kind,
		amount,
		part.Position,
		direction * fling / Sandbox.ImpulseScale,
		blast.By,
		false
	)
end

local function ram(
	services: { [string]: any },
	player: Player,
	model: Model,
	part: BasePart,
	direction: Vector3
)
	local vehicle = services.VehicleService:Occupied(player)
	local chassis = vehicle and vehicle.PrimaryPart
	local kind = vehicle and vehicle:GetAttribute("Kind")
	if not chassis or type(kind) ~= "string" then
		return
	end
	local velocity = chassis.AssemblyLinearVelocity
	local reach = chassis.Size.Magnitude / 2 + 8 + velocity.Magnitude * Config.StrikeLag
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if (chassis.Position - part.Position).Magnitude > reach or flat.Magnitude < 0.05 then
		return
	end
	local impact = math.max(velocity:Dot(flat.Unit), velocity.Magnitude * 0.7)
	services.VehicleService:Strike(model, kind, flat.Unit, impact, player)
end

function Strikes.Land(services: { [string]: any }, player: Player, model: Model, blow: Blow)
	local found = model:FindFirstChild(Config.Limbs[blow.Limb]) or model.PrimaryPart
	if not found or not found:IsA("BasePart") then
		return
	elseif blow.Cause == Config.Causes.Vehicle then
		ram(services, player, model, found, blow.Direction)
	elseif blow.Cause == Config.Causes.Blast then
		burst(services, found, blow.Point)
	else
		services.CombatService:Land(player, found, blow.Point, blow.Direction, blow.Count)
	end
end

function Strikes.Clear()
	table.clear(blasts)
end

return Strikes
