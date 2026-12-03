--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.StreetProps)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local PropHits = require(ReplicatedStorage.World.PropHits)

export type Sweep = (
	from: Vector3,
	to: Vector3,
	half: number,
	velocity: Vector3,
	weight: number,
	low: number?
) -> ()
export type Context = {
	Services: { [string]: any },
	Vehicles: Folder,
	Last: { [Instance]: Vector3 },
	Peak: { [Instance]: number },
	Seen: { [Instance]: boolean },
	Trail: { Vector3 },
	Sweep: Sweep,
}

local Movers = {}
local weights = Config.Weights
local flat = Vector3.new(1, 0, 1)

local function rootOf(model: Instance?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function shape(model: Instance): (number, number, number)
	local kind = model:GetAttribute("Kind")
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	if row then
		return row.Chassis[1] / 2 + 0.6, row.Chassis[3] / 2, weights[kind :: string] or weights.Car
	end
	return 4, 8, weights.Car
end

local function note(context: Context, key: Instance, speed: number)
	context.Seen[key] = true
	context.Peak[key] = PropHits.Peak(context.Peak[key] or 0, speed)
end

local function track(
	context: Context,
	key: Instance,
	position: Vector3,
	velocity: Vector3,
	half: number,
	long: number,
	weight: number
)
	local level = velocity * flat
	local speed = level.Magnitude
	local previous = context.Last[key] or position
	context.Last[key] = position
	if ((position - previous) * flat).Magnitude > math.max(60, speed * 0.6) then
		previous = position
	end
	context.Sweep(previous, position + level.Unit * PropHits.Lead(speed, long), half, velocity, weight)
end

local function vehicles(context: Context)
	for _, model in context.Vehicles:GetChildren() do
		local chassis = if model:IsA("Model") then model.PrimaryPart else nil
		if not chassis or chassis.Anchored then
			continue
		end
		local velocity = chassis.AssemblyLinearVelocity
		local speed = (velocity * flat).Magnitude
		note(context, model, speed)
		if speed < Config.MoverSpeed or model:GetAttribute("Driver") ~= nil then
			context.Last[model] = nil
			continue
		end
		local half, long, weight = shape(model)
		track(context, model, chassis.Position, velocity, half, long, weight)
	end
end

local function walkers(context: Context)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player.Character)
		if root and player:GetAttribute("Walking") == true then
			note(context, player, (root.AssemblyLinearVelocity * flat).Magnitude)
		end
	end
end

local function trailed(trail: { Vector3 }, position: Vector3, velocity: Vector3, dt: number): Vector3
	local back = position - velocity * dt
	local best, gap = back, velocity.Magnitude * 0.25
	for _, earlier in trail do
		local off = (earlier - back).Magnitude
		if off < gap then
			best, gap = earlier, off
		end
	end
	return best
end

local function pilots(context: Context, dt: number)
	local flight = context.Services.FlightService
	if not flight then
		return
	end
	local trail = context.Trail
	local now: { Vector3 } = {}
	for _, pilot in flight:Pilots() do
		local position: Vector3, velocity: Vector3 = pilot.Position, pilot.Velocity
		table.insert(now, position)
		if
			position.Y - Planet.RenderHeight > Config.PilotHeight
			or velocity.Magnitude < Config.PilotSpeed
		then
			continue
		end
		context.Sweep(
			trailed(trail, position, velocity, dt),
			position + velocity * Config.Lookahead,
			Config.PilotReach,
			velocity,
			weights.Pilot,
			position.Y - Config.PilotReach
		)
	end
	context.Trail = now
end

function Movers.Fast(context: Context, dt: number)
	table.clear(context.Seen)
	vehicles(context)
	walkers(context)
	pilots(context, dt)
	for key in context.Peak do
		if not context.Seen[key] then
			context.Peak[key], context.Last[key] = nil, nil
		end
	end
end

function Movers.Player(context: Context, player: Player): (Vector3?, number, number, number)
	local character = player.Character
	local root = rootOf(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or player:GetAttribute("Walking") ~= true then
		return nil, 0, 0, 0
	end
	local seat = humanoid.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model")
	local chassis = model and model.PrimaryPart
	if model and chassis and model.Parent == context.Vehicles then
		local _, long, weight = shape(model)
		local speed = (chassis.AssemblyLinearVelocity * flat).Magnitude
		return chassis.Position, math.max(speed, context.Peak[model] or 0), long, weight
	end
	local speed = (root.AssemblyLinearVelocity * flat).Magnitude
	return root.Position, math.max(speed, context.Peak[player] or 0), 1, weights.Walker
end

function Movers.Bodies(context: Context)
	local npcs = context.Services.NpcService
	if not npcs then
		return
	end
	for _, model in npcs:Each() do
		local root = rootOf(model)
		if not root or root.Anchored or model:GetAttribute("Riding") ~= nil then
			continue
		end
		local velocity = root.AssemblyLinearVelocity
		if velocity.Magnitude >= Config.BodySpeed then
			context.Sweep(
				root.Position,
				root.Position + velocity * flat * Config.BodyPoll,
				2,
				velocity,
				weights.Body
			)
		end
	end
end

return Movers
