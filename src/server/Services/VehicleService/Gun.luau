--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local CityCast = require(script.Parent.Parent.Parent.Utils.CityCast)
local Crash = require(script.Parent.Crash)
local Impacts = require(script.Parent.Impacts)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context

type Shell = {
	Position: Vector3,
	Velocity: Vector3,
	Born: number,
	By: Player?,
	Vehicle: Vehicle,
}

local Gun = {}

local gun = Vehicles.Gun
local blastScale = 40 / 14
local shells: { Shell } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local ignore: { Instance } = {}
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 30
local lifetime = gun.Range / gun.Speed + 1.5

local function cue(kind: number, vehicle: Vehicle, a: Vector3, b: Vector3, range: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and (root.Position - a).Magnitude < range then
			Packets.VehicleCue:FireClient(player, kind, vehicle.Model, a, b)
		end
	end
end

function Gun.Muzzle(vehicle: Vehicle, yaw: number, pitch: number): (Vector3, Vector3)
	local row = vehicle.Row
	local turret, barrel = row.Turret, row.Barrel
	local origin = vehicle.Chassis.CFrame * CFrame.new(0, -row.Chassis[4], 0)
	if not turret or not barrel then
		return origin.Position, origin.LookVector
	end
	local pivot = origin * CFrame.new(turret[1], turret[2], turret[3]) * CFrame.Angles(0, math.rad(yaw), 0)
	local hinge = pivot
		* CFrame.new(barrel[1] - turret[1], barrel[2] - turret[2], barrel[3] - turret[3])
		* CFrame.Angles(math.rad(pitch), 0, 0)
	local tip = hinge * CFrame.new(0, 0, -barrel[4])
	return tip.Position, tip.LookVector
end

function Gun.Aim(vehicle: Vehicle, yaw: number, pitch: number)
	if not vehicle.Row.Turret then
		return
	end
	local now = os.clock()
	local wrapped = (yaw + 180) % 360 - 180
	vehicle.Yaw =
		Crash.Aim(vehicle.Yaw, wrapped, gun.TurnRate * 1.6, math.max(now - vehicle.Aimed, 0.05) + 0.1)
	vehicle.Aimed = now
	vehicle.Pitch = math.clamp(pitch, gun.PitchMin, gun.PitchMax)
	local model = vehicle.Model
	local quantYaw, quantPitch = math.round(vehicle.Yaw * 2) / 2, math.round(vehicle.Pitch * 2) / 2
	if model:GetAttribute("Yaw") ~= quantYaw then
		model:SetAttribute("Yaw", quantYaw)
	end
	if model:GetAttribute("Pitch") ~= quantPitch then
		model:SetAttribute("Pitch", quantPitch)
	end
end

function Gun.Fire(_context: Context, vehicle: Vehicle, player: Player, yaw: number, pitch: number)
	if not vehicle.Row.Turret or vehicle.Wrecked then
		return
	end
	local now = os.clock()
	if now - vehicle.Fired < gun.Reload * 0.9 then
		return
	end
	vehicle.Fired = now
	Gun.Aim(vehicle, yaw, pitch)
	local origin, direction = Gun.Muzzle(vehicle, vehicle.Yaw, vehicle.Pitch)
	local velocity = direction * gun.Speed + vehicle.Chassis.AssemblyLinearVelocity
	table.insert(
		shells,
		{ Position = origin, Velocity = velocity, Born = now, By = player, Vehicle = vehicle }
	)
	cue(Impacts.Cue.Shot, vehicle, origin, velocity, 900)
end

local function detonate(context: Context, shell: Shell, point: Vector3, part: BasePart?)
	local combat = context.Services.CombatService
	local hits = combat.Hits
	local state = combat:Context()
	if part then
		hits.Apply(
			state,
			part,
			Body.Blast,
			gun.Direct,
			point,
			shell.Velocity.Unit,
			gun.Impulse * blastScale * 0.5,
			shell.By,
			false
		)
	end
	hits.Explode(state, point, gun.Radius, Body.Blast, gun.Power, gun.Impulse * blastScale, shell.By)
end

function Gun.Step(context: Context, dt: number)
	if #shells == 0 then
		return
	end
	local now = os.clock()
	local floor = Site.Floor - 1
	for index = #shells, 1, -1 do
		local shell = shells[index]
		local from = shell.Position
		local velocity = shell.Velocity - Vector3.new(0, gun.Gravity * dt, 0)
		local step = (shell.Velocity + velocity) * 0.5 * dt
		shell.Velocity = velocity
		ignore[1] = shell.Vehicle.Model
		params.FilterDescendantsInstances = ignore
		local result = workspace:Raycast(from, step, params)
		local struck = CityCast.Step(context.Services, from, if result then result.Position - from else step)
		if struck then
			table.remove(shells, index)
			detonate(context, shell, struck, nil)
			continue
		elseif result then
			table.remove(shells, index)
			detonate(context, shell, result.Position, result.Instance :: BasePart)
			continue
		end
		local to = from + step
		if to.Y < floor then
			table.remove(shells, index)
			detonate(context, shell, Vector3.new(to.X, floor + 0.5, to.Z), nil)
		elseif now - shell.Born > lifetime then
			table.remove(shells, index)
		else
			shell.Position = to
		end
	end
end

function Gun.Intercept(context: Context, player: Player, point: Vector3): boolean
	for index, shell in shells do
		if
			shell.By == player
			and CityCast.Near(
				point,
				shell.Position,
				shell.Velocity,
				Sandbox.Intercept[1],
				Sandbox.Intercept[2]
			)
		then
			table.remove(shells, index)
			detonate(context, shell, point, nil)
			return true
		end
	end
	return false
end

function Gun.Horn(context: Context, vehicle: Vehicle)
	local chassis = vehicle.Chassis
	local kind = if vehicle.Row.Name == "Bicycle" then Impacts.Cue.Bell else Impacts.Cue.Horn
	cue(kind, vehicle, chassis.Position, Vector3.zero, 220)
	local npcs = context.Npcs
	if not npcs then
		return
	end
	overlap.FilterDescendantsInstances = { npcs }
	local center = chassis.CFrame * CFrame.new(0, 1, -chassis.Size.Z / 2 - 14)
	local told: { [Model]: boolean } = {}
	for _, part in workspace:GetPartBoundsInBox(center, Vector3.new(18, 8, 28), overlap) do
		local model = context.Services.NpcService:Find(part)
		if model and not told[model] and model:GetAttribute("Awake") ~= false then
			told[model] = true
			Impacts.Say(model, "Startle")
		end
	end
end

function Gun.Clear()
	table.clear(shells)
end

return Gun
