--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context
type Occupant = Types.Occupant

local Seating = {}

Seating.RiderGroup = "VehicleRider"

local downModes = { Down = true, Dead = true }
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

function Seating.Exit(vehicle: Vehicle, seat: BasePart): CFrame
	local chassis = vehicle.Chassis
	local relative = chassis.CFrame:PointToObjectSpace(seat.Position)
	local side = if relative.X > 0 then 1 else -1
	local width = chassis.Size.X / 2 + 2.6
	local at = chassis.CFrame * Vector3.new(side * width, 0, relative.Z)
	local flat = chassis.CFrame.LookVector * Vector3.new(1, 0, 1)
	local look = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	return CFrame.lookAlong(Vector3.new(at.X, chassis.Position.Y - chassis.Size.Y / 2 + 3.2, at.Z), look)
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
	character:PivotTo(Seating.Exit(vehicle, seat))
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

function Seating.Release(context: Context, vehicle: Vehicle, model: Model, launch: Vector3?)
	local occupant = vehicle.Npcs[model]
	if not occupant then
		return
	end
	vehicle.Npcs[model] = nil
	occupant.Connection:Disconnect()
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
	group(model, false)
	model:SetAttribute("Riding", nil)
	Seating.Prompts(vehicle)
	if not model.Parent then
		return
	end
	local root = rootOf(model)
	if launch and root then
		local npcs = context.Services.NpcService
		npcs:Ragdoll(model)
		npcs:Push(model, root, launch * Ragdoll.Mass(model), vehicle.Driver)
	elseif occupant.Mode ~= "Down" and occupant.Mode ~= "Dead" then
		model:PivotTo(Seating.Exit(vehicle, occupant.Seat))
	end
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
	group(model, true)
	local occupant: Occupant = {
		Model = model,
		Seat = seat,
		Hold = nil,
		Connection = nil :: any,
		Mode = text,
	}
	occupant.Connection = model:GetAttributeChangedSignal("Mode"):Connect(function()
		modeChanged(context, vehicle, occupant)
	end)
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

function Seating.Prompts(vehicle: Vehicle)
	local npcDriver = false
	for _, occupant in vehicle.Npcs do
		if occupant.Seat == vehicle.DriverSeat then
			npcDriver = true
		end
	end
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
