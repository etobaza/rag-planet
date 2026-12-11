--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Lines = require(ReplicatedStorage.Sandbox.Lines)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crash = require(script.Parent.Crash)
local Dents = require(script.Parent.Dents)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context

local Impacts = {}

Impacts.Cue =
	table.freeze({ Shot = 1, Horn = 2, Bell = 3, Crash = 4, Wreck = 5, Knock = 6, Exit = 7, Deck = 8 })

local knock = Vehicles.Knock
local dodge = Vehicles.Dodge
local upright = { Idle = true, Wander = true, Watch = true, Flee = true, Chase = true }
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 80
local seen: { [Model]: BasePart } = {}
local dodging: { [Model]: { Goal: Vector3, Until: number } } = {}
local dodgedAt: { [Model]: number } = {}
local random = Random.new()
local serial = 0

local function victimOf(context: Context, part: BasePart): (Model?, Player?)
	local model = context.Services.NpcService:Find(part)
	if model then
		return model, nil
	end
	local character = part:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if character and player then
		return character, player
	end
	return nil, nil
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function say(model: Model, key: string)
	serial += 1
	model:SetAttribute(
		"Line",
		Lines.Code(key, random:NextInteger(1, math.max(Lines.Count(key), 1)), nil, nil, serial)
	)
end

function Impacts.Say(model: Model, key: string)
	say(model, key)
end

function Impacts.Sample(vehicle: Vehicle): number
	local velocity = vehicle.Chassis.AssemblyLinearVelocity
	local change = (velocity - vehicle.Velocity).Magnitude
	local spin = vehicle.Chassis.AssemblyAngularVelocity
	vehicle.Velocity = velocity
	vehicle.Twist = spin - vehicle.Spin
	vehicle.Spin = spin
	vehicle.Position = vehicle.Chassis.Position
	return change
end

local function riding(model: Model): boolean
	if model:GetAttribute("Riding") ~= nil then
		return true
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.SeatPart ~= nil
end

local function hitPlayer(player: Player, kind: string, launch: Vector3)
	if player:GetAttribute("Walking") ~= true then
		return
	end
	Packets.SandboxKnock:FireClient(
		player,
		launch,
		if kind == "Down" then 0 else 1e6,
		0,
		knock.Shake,
		knock.Lag
	)
end

local function hitNpc(
	context: Context,
	model: Model,
	part: BasePart,
	kind: string,
	power: number,
	launch: Vector3,
	by: Player?
)
	local npcs = context.Services.NpcService
	if kind == "Down" then
		npcs:Ragdoll(model)
		npcs:Hit(part, Body.Blunt, power * knock.Damage, part.Position, launch * 40, by)
		local fx = context.Services.FxService
		fx:Emit(Wire.Thud, part.Position, -launch.Unit, math.min(power, 60))
		if power >= 30 then
			fx:Emit(Wire.Goo, part.Position, launch.Unit, math.clamp(power / 6, 2, 14))
		end
		if random:NextNumber() < 0.6 then
			say(model, "Flying")
		end
	else
		npcs:Push(model, part, launch * 0.5 * Ragdoll.Mass(model), by)
		if random:NextNumber() < 0.4 then
			say(model, "Startle")
		end
	end
end

local function crush(context: Context, vehicle: Vehicle, part: BasePart, speed: number, by: Player?)
	local row = vehicle.Row
	if row.Crush <= 0 then
		return
	end
	local npcs = context.Services.NpcService
	local amount = row.Crush * math.clamp(speed / 20, 0.3, 1.5)
	npcs:Hit(part, Body.Crush, amount, part.Position, Vector3.new(0, -1, 0), by)
	if
		row.Tracked
		and part.Name ~= "UpperTorso"
		and part.Name ~= "LowerTorso"
		and part.Name ~= "HumanoidRootPart"
	then
		npcs:Hit(part, Body.Sharp, 60, part.Position, Vector3.zero, by)
	end
	context.Services.FxService:Emit(Wire.Goo, part.Position, Vector3.yAxis, math.clamp(amount / 3, 2, 14))
end

function Impacts.Ram(context: Context, vehicle: Vehicle, now: number)
	local chassis = vehicle.Chassis
	local velocity = chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	if speed < 4 then
		return
	end
	local driver = vehicle.Driver
	local by = driver or vehicle.LastDriver
	local lead = if driver then math.clamp(driver:GetNetworkPing(), 0, 0.25) else 0
	local frame = chassis.CFrame
	local size = chassis.Size
	overlap.FilterDescendantsInstances = context.Targets
	local box = Vector3.new(size.X + 1.5, size.Y + 5, size.Z + 1.5)
	local center = frame * CFrame.new(0, 1.5, 0) + velocity * lead
	table.clear(seen)
	for _, part in workspace:GetPartBoundsInBox(center, box, overlap) do
		local model = victimOf(context, part)
		if model and not seen[model] and not vehicle.Npcs[model] and not riding(model) then
			seen[model] = part
		end
	end
	local row = vehicle.Row
	for model, part in seen do
		local last = vehicle.Contacts[model]
		if last and now - last < knock.Gap then
			continue
		end
		local root = rootOf(model) or part
		local offset = root.Position - frame.Position
		local relative = frame:PointToObjectSpace(root.Position)
		local under = math.abs(relative.X) < size.X / 2
			and math.abs(relative.Z) < size.Z / 2
			and relative.Y < size.Y / 2 + 1
		local player = Players:GetPlayerFromCharacter(model)
		local lying = model:GetAttribute("Mode") == "Down" or model:GetAttribute("Mode") == "Dead"
		if under and lying and not player then
			vehicle.Contacts[model] = now
			crush(context, vehicle, part, speed, by)
			continue
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local direction = if flat.Magnitude > 0.1 then flat.Unit else velocity.Unit
		local impact = (velocity - root.AssemblyLinearVelocity):Dot(direction)
		local kind, power = Crash.Ram(impact, row.Ram, knock.Down, knock.Stumble)
		if kind == "None" then
			continue
		end
		vehicle.Contacts[model] = now
		Dents.Ram(context, vehicle, root.Position, impact)
		local launch = direction * impact * knock.Launch + Vector3.yAxis * impact * knock.Lift
		if player then
			hitPlayer(player, kind, launch)
		else
			hitNpc(context, model, part, kind, power, launch, by)
		end
	end
	for model, at in vehicle.Contacts do
		if now - at > 5 or not model.Parent then
			vehicle.Contacts[model] = nil
		end
	end
end

function Impacts.Strike(
	context: Context,
	model: Model,
	direction: Vector3,
	impact: number,
	ram: number,
	by: Player?
): boolean
	local part = rootOf(model)
	if not part or riding(model) then
		return false
	end
	local kind, power = Crash.Ram(impact, ram, knock.Down, knock.Stumble)
	if kind == "None" then
		return false
	end
	local launch = direction * impact * knock.Launch + Vector3.yAxis * impact * knock.Lift
	hitNpc(context, model, part, kind, power, launch, by)
	return true
end

local function sidestep(model: Model, goal: Vector3, now: number)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	humanoid.WalkSpeed = 16
	humanoid:MoveTo(goal)
	dodging[model] = { Goal = goal, Until = now + dodge.Seconds }
	dodgedAt[model] = now
	model:SetAttribute("Dodge", workspace:GetServerTimeNow() + dodge.Seconds)
end

function Impacts.Dodge(context: Context, vehicle: Vehicle, now: number)
	local npcFolder = context.Npcs
	if not npcFolder then
		return
	end
	local chassis = vehicle.Chassis
	local velocity = chassis.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local speed = velocity.Magnitude
	if speed < dodge.Speed then
		return
	end
	local heading = velocity / speed
	local size = chassis.Size
	local length = speed * dodge.Horizon + size.Z
	local center = chassis.Position + heading * (length / 2)
	overlap.FilterDescendantsInstances = { npcFolder }
	table.clear(seen)
	for _, part in
		workspace:GetPartBoundsInBox(
			CFrame.lookAlong(center, heading),
			Vector3.new(size.X + 6, 10, length),
			overlap
		)
	do
		local model = context.Services.NpcService:Find(part)
		if model and not seen[model] then
			seen[model] = part
		end
	end
	local side = Vector3.new(-heading.Z, 0, heading.X)
	for model in seen do
		local mode = model:GetAttribute("Mode")
		if
			type(mode) ~= "string"
			or not upright[mode]
			or model:GetAttribute("Awake") == false
			or riding(model)
		then
			continue
		end
		local last = dodgedAt[model]
		if last and now - last < dodge.Gap then
			continue
		end
		local root = rootOf(model)
		if not root then
			continue
		end
		local lateral = (root.Position - chassis.Position):Dot(side)
		local sign = if math.abs(lateral) < 0.5
			then (if random:NextNumber() < 0.5 then -1 else 1)
			else math.sign(lateral)
		sidestep(model, root.Position + side * sign * dodge.Step, now)
		if random:NextNumber() < 0.5 then
			say(model, if random:NextNumber() < 0.5 then "Duck" else "Startle")
		end
	end
end

function Impacts.Steer(now: number)
	for model, entry in dodging do
		if now > entry.Until or not model.Parent then
			dodging[model] = nil
			continue
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and model:GetAttribute("Mode") ~= "Down" then
			humanoid:MoveTo(entry.Goal)
		end
	end
	for model, at in dodgedAt do
		if now - at > 10 then
			dodgedAt[model] = nil
		end
	end
end

return Impacts
