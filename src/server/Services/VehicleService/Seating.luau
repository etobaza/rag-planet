--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Water = require(ReplicatedStorage.World.Water)
local Impacts = require(script.Parent.Impacts)
local Marine = require(script.Parent.Marine)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context
type Occupant = Types.Occupant

local Seating = {}

Seating.RiderGroup = "VehicleRider"
Seating.ClearGroup = "VehicleClear"

local downModes = { Down = true, Dead = true }
local fall = { Side = 4, Lift = 2, Clear = 0.5 }
local saved: { [BasePart]: string } = {}
local playerOccupants: { [BasePart]: Model } = {}
local playerSeats: { [Model]: BasePart } = {}

local function humanoidOf(model: Model): Humanoid?
	return model:FindFirstChildOfClass("Humanoid")
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function group(model: Model, on: boolean)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			if on then
				if saved[item] == nil then
					saved[item] = item.CollisionGroup
				end
				item.CollisionGroup = Seating.RiderGroup
			else
				local previous = saved[item]
				if previous then
					item.CollisionGroup = previous
					saved[item] = nil
				end
			end
		end
	end
end

function Seating.PlayerCollision(seat: BasePart, humanoid: Humanoid?)
	local character = humanoid and humanoid.Parent
	local player = if character and character:IsA("Model")
		then Players:GetPlayerFromCharacter(character)
		else nil
	local occupant = if player then player.Character else nil
	local previous = playerOccupants[seat]
	if previous == occupant then
		return
	end
	if previous and playerSeats[previous] == seat then
		playerSeats[previous] = nil
		group(previous, false)
	end
	if occupant then
		playerOccupants[seat] = occupant
		playerSeats[occupant] = seat
		group(occupant, true)
	else
		playerOccupants[seat] = nil
	end
	seat:SetAttribute("Rider", if player then player.UserId else nil)
end

local function clearWeld(seat: BasePart)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
end

local exitRay = RaycastParams.new()
exitRay.FilterType = Enum.RaycastFilterType.Exclude
exitRay.RespectCanCollide = true
local exitOverlap = OverlapParams.new()
exitOverlap.FilterType = Enum.RaycastFilterType.Exclude
exitOverlap.RespectCanCollide = true
local exitBody = Vector3.new(3.2, 4.6, 2.4)

local function standing(character: Model?): number
	local humanoid = character and humanoidOf(character)
	local root = character and rootOf(character)
	return if humanoid and root then humanoid.HipHeight + root.Size.Y / 2 else 3
end

function Seating.Exit(vehicle: Vehicle, seat: BasePart, character: Model?): CFrame
	local box, size = vehicle.Model:GetBoundingBox()
	local flat = box.LookVector * Vector3.new(1, 0, 1)
	local look = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local relative = box:PointToObjectSpace(seat.Position)
	local side = if relative.X > 0 then 1 else -1
	local wide, long = size.X / 2 + 2, size.Z / 2 + 2.2
	local z = math.clamp(relative.Z, -size.Z / 2 + 1, size.Z / 2 - 1)
	local lift = standing(character)
	local top = box.Position.Y + size.Y / 2 + 2
	local hull = vehicle.Row.Hull ~= nil
	exitRay.FilterDescendantsInstances = if character then { vehicle.Model, character } else { vehicle.Model }
	exitOverlap.FilterDescendantsInstances = if character then { character } else {}
	for _, spot in
		{
			Vector3.new(side * wide, 0, z),
			Vector3.new(-side * wide, 0, z),
			Vector3.new(0, 0, long),
			Vector3.new(0, 0, -long),
		}
	do
		local point = box * spot
		local floor =
			workspace:Raycast(Vector3.new(point.X, top, point.Z), Vector3.new(0, -(size.Y + 14), 0), exitRay)
		if floor and floor.Normal.Y > 0.6 and not (hull and floor.Position.Y < Water.Level) then
			local at = floor.Position + Vector3.new(0, lift, 0)
			local frame = CFrame.lookAlong(at, look)
			local probe = frame * CFrame.new(0, exitBody.Y / 2 + 0.35 - lift, 0)
			if #workspace:GetPartBoundsInBox(probe, exitBody, exitOverlap) == 0 then
				return frame
			end
		end
	end
	local pontoon = if hull then Marine.Exit(box.Position) else nil
	if pontoon then
		return CFrame.lookAlong(pontoon + Vector3.new(0, lift, 0), look)
	end
	if hull then
		local chassis = vehicle.Chassis
		local along = math.clamp(
			chassis.CFrame:PointToObjectSpace(seat.Position).Z,
			-chassis.Size.Z / 3,
			chassis.Size.Z / 3
		)
		local deck = chassis.CFrame:PointToWorldSpace(Vector3.new(0, chassis.Size.Y / 2, along))
		return CFrame.lookAlong(deck + Vector3.new(0, lift, 0), look)
	end
	return CFrame.lookAlong(Vector3.new(box.Position.X, top + lift, box.Position.Z), look)
end

function Seating.Stand(model: Model, ground: Vector3, look: Vector3): CFrame
	return CFrame.lookAlong(ground + Vector3.new(0, standing(model), 0), look)
end

function Seating.Seats(vehicle: Vehicle): { BasePart }
	local list: { BasePart } = { vehicle.DriverSeat }
	for _, seat in vehicle.Seats do
		table.insert(list, seat)
	end
	return list
end

local function taken(vehicle: Vehicle, seat: BasePart): boolean
	if seat:IsA("Seat") and seat.Occupant then
		return true
	elseif seat:IsA("VehicleSeat") and seat.Occupant then
		return true
	end
	for _, occupant in vehicle.Npcs do
		if occupant.Seat == seat then
			return true
		end
	end
	return false
end

function Seating.Free(vehicle: Vehicle, includeDriver: boolean, near: Vector3?, reach: number?): BasePart?
	local best: BasePart? = nil
	local bestGap = reach or math.huge
	for index, seat in Seating.Seats(vehicle) do
		if index == 1 and not includeDriver then
			continue
		end
		if taken(vehicle, seat) then
			continue
		end
		local gap = if near then (seat.Position - near).Magnitude else 0
		if gap < bestGap then
			best, bestGap = seat, gap
		end
	end
	return best
end

local function sitOn(seat: BasePart, humanoid: Humanoid)
	if seat:IsA("VehicleSeat") or seat:IsA("Seat") then
		(seat :: any):Sit(humanoid)
	end
end

function Seating.Player(_vehicle: Vehicle, player: Player, seat: BasePart): boolean
	local character = player.Character
	local humanoid = character and humanoidOf(character)
	if not character or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return false
	end
	if character:GetAttribute("Ragdoll") == true or player:GetAttribute("Walking") ~= true then
		return false
	end
	sitOn(seat, humanoid)
	return true
end

function Seating.Unseat(vehicle: Vehicle, player: Player, impulse: Vector3?)
	local character = player.Character
	local humanoid = character and humanoidOf(character)
	local seat = humanoid and humanoid.SeatPart
	if not character or not humanoid or not seat or not seat:IsDescendantOf(vehicle.Model) then
		return
	end
	clearWeld(seat)
	humanoid.Sit = false
	if impulse then
		return
	end
	local spot = Seating.Exit(vehicle, seat, character)
	character:PivotTo(spot)
	local chassis = vehicle.Chassis
	local onboard = chassis.CFrame:ToObjectSpace(spot)
	local half = chassis.Size / 2
	if vehicle.Row.Hull and math.abs(onboard.X) <= half.X and math.abs(onboard.Z) <= half.Z then
		Packets.VehicleCue:FireClient(
			player,
			Impacts.Cue.Deck,
			vehicle.Model,
			onboard.Position,
			onboard.LookVector
		)
		return
	end
	Packets.VehicleCue:FireClient(player, Impacts.Cue.Exit, vehicle.Model, spot.Position, spot.LookVector)
end

local function hold(occupant: Occupant)
	if occupant.Hold then
		return
	end
	local root = rootOf(occupant.Model)
	if not root then
		return
	end
	clearWeld(occupant.Seat)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "VehicleHold"
	weld.Part0 = occupant.Seat
	weld.Part1 = root
	weld.Parent = occupant.Seat
	occupant.Hold = weld
end

local function sit(occupant: Occupant)
	local humanoid = humanoidOf(occupant.Model)
	if not humanoid then
		return
	end
	if occupant.Hold then
		occupant.Hold:Destroy()
		occupant.Hold = nil
	end
	sitOn(occupant.Seat, humanoid)
end

function Seating.Release(context: Context, vehicle: Vehicle, model: Model, launch: Vector3?, spot: CFrame?)
	local occupant = vehicle.Npcs[model]
	if not occupant then
		return
	end
	vehicle.Npcs[model] = nil
	for _, connection in occupant.Connections do
		connection:Disconnect()
	end
	if occupant.Hold then
		occupant.Hold:Destroy()
	end
	if occupant.Seat:FindFirstChild("SeatWeld") then
		clearWeld(occupant.Seat)
	end
	local humanoid = humanoidOf(model)
	if humanoid then
		humanoid.Sit = false
	end
	model:SetAttribute("Riding", nil)
	Seating.Prompts(vehicle)
	local npcs = context.Services.NpcService
	if not model.Parent then
		npcs:Ride(model, nil)
		return
	end
	local root = rootOf(model)
	if spot then
		model:PivotTo(spot)
	end
	if launch and root then
		npcs:Ride(model, Seating.ClearGroup)
		npcs:Ragdoll(model)
		npcs:Push(model, root, launch * Ragdoll.Mass(model), vehicle.Driver)
		task.delay(fall.Clear, function()
			if model:GetAttribute("Riding") == nil then
				npcs:Ride(model, nil)
			end
		end)
		return
	end
	npcs:Ride(model, nil)
	if occupant.Mode ~= "Down" and occupant.Mode ~= "Dead" then
		model:PivotTo(Seating.Exit(vehicle, occupant.Seat, model))
	end
end

local function bail(context: Context, vehicle: Vehicle, occupant: Occupant)
	local model = occupant.Model
	if vehicle.Npcs[model] ~= occupant then
		return
	end
	local mode = model:GetAttribute("Mode")
	if mode ~= "Down" and mode ~= "Dead" and model:GetAttribute("Alive") ~= false then
		Seating.Release(context, vehicle, model, nil)
		return
	end
	local spot = Seating.Exit(vehicle, occupant.Seat, model)
	local out = (spot.Position - vehicle.Chassis.Position) * Vector3.new(1, 0, 1)
	local away = if out.Magnitude > 0.1 then out.Unit else vehicle.Chassis.CFrame.RightVector
	local launch = vehicle.Chassis.AssemblyLinearVelocity + away * fall.Side + Vector3.yAxis * fall.Lift
	Seating.Release(context, vehicle, model, launch, spot)
end

local function modeChanged(context: Context, vehicle: Vehicle, occupant: Occupant)
	local mode = occupant.Model:GetAttribute("Mode")
	local text = if type(mode) == "string" then mode else ""
	occupant.Mode = text
	if text == "Held" then
		Seating.Release(context, vehicle, occupant.Model, nil)
	elseif downModes[text] then
		hold(occupant)
	else
		sit(occupant)
	end
end

function Seating.Npc(context: Context, vehicle: Vehicle, model: Model, seat: BasePart): boolean
	if vehicle.Npcs[model] or vehicle.Wrecked then
		return false
	end
	local root = rootOf(model)
	if not root then
		return false
	end
	local mode = model:GetAttribute("Mode")
	local text = if type(mode) == "string" then mode else ""
	if text == "Held" then
		return false
	end
	context.Services.NpcService:Ride(model, Seating.RiderGroup)
	local occupant: Occupant = {
		Model = model,
		Seat = seat,
		Hold = nil,
		Connections = {},
		Mode = text,
	}
	occupant.Connections = {
		model:GetAttributeChangedSignal("Mode"):Connect(function()
			modeChanged(context, vehicle, occupant)
		end),
		model:GetAttributeChangedSignal("Hit"):Connect(function()
			bail(context, vehicle, occupant)
		end),
		model:GetAttributeChangedSignal("Alive"):Connect(function()
			if model:GetAttribute("Alive") == false then
				bail(context, vehicle, occupant)
			end
		end),
	}
	vehicle.Npcs[model] = occupant
	model:SetAttribute("Riding", vehicle.Row.Name)
	if downModes[text] then
		root.CFrame = seat.CFrame * CFrame.new(0, 1.4, 0)
		hold(occupant)
	else
		sit(occupant)
	end
	Seating.Prompts(vehicle)
	return true
end

function Seating.Driver(vehicle: Vehicle): Model?
	for model, occupant in vehicle.Npcs do
		if occupant.Seat == vehicle.DriverSeat then
			return model
		end
	end
	return nil
end

function Seating.Prompts(vehicle: Vehicle)
	local npcDriver = Seating.Driver(vehicle) ~= nil
	for _, prompt in vehicle.Prompts do
		if prompt.Name == "Drive" then
			prompt.Enabled = not vehicle.Wrecked and vehicle.DriverSeat.Occupant == nil and not npcDriver
		else
			prompt.Enabled = not vehicle.Wrecked and Seating.Free(vehicle, false, nil, nil) ~= nil
		end
	end
end

function Seating.Players(vehicle: Vehicle): { Player }
	local list: { Player } = {}
	for _, seat in Seating.Seats(vehicle) do
		local occupant = if seat:IsA("VehicleSeat")
			then seat.Occupant
			elseif seat:IsA("Seat") then seat.Occupant
			else nil
		local player = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
		if player then
			table.insert(list, player)
		end
	end
	return list
end

function Seating.Count(vehicle: Vehicle): number
	local count = #Seating.Players(vehicle)
	for _ in vehicle.Npcs do
		count += 1
	end
	return count
end

function Seating.Full(vehicle: Vehicle): boolean
	return Seating.Free(vehicle, true, nil, nil) == nil
end

function Seating.Clear(context: Context, vehicle: Vehicle, launch: ((BasePart) -> Vector3)?)
	for model, occupant in table.clone(vehicle.Npcs) do
		local root = rootOf(model)
		Seating.Release(context, vehicle, model, if launch and root then launch(occupant.Seat) else nil)
	end
	for _, player in Seating.Players(vehicle) do
		local character = player.Character
		local humanoid = character and humanoidOf(character)
		local seat = humanoid and humanoid.SeatPart
		if launch and seat and character then
			Seating.Unseat(vehicle, player, Vector3.zero)
			Packets.SandboxKnock:FireClient(player, launch(seat), 0, 0, 0.4, 0.75)
		else
			Seating.Unseat(vehicle, player, nil)
		end
	end
end

return Seating
