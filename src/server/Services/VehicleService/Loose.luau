--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Build = require(script.Parent.Build)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle

local Loose = {}

local tuning = Vehicles.Loose
local random = Random.new()

local function gap(vehicle: Vehicle, player: Player): number
	local character = player.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if not body or not body:IsA("BasePart") or player:GetAttribute("Walking") ~= true then
		return math.huge
	end
	return (body.Position - vehicle.Chassis.Position).Magnitude
end

local function holderFor(vehicle: Vehicle, by: Player?): Player?
	if by and gap(vehicle, by) < Vehicles.CoastReach then
		return by
	end
	local best: Player?, least = nil, Vehicles.CoastReach
	for _, player in Players:GetPlayers() do
		local distance = gap(vehicle, player)
		if distance < least then
			best, least = player, distance
		end
	end
	return best
end

function Loose.Near(vehicle: Vehicle, by: Player?): Player?
	return holderFor(vehicle, by)
end

function Loose.Own(vehicle: Vehicle, player: Player?)
	for _, item in vehicle.Physical do
		if not item.Anchored then
			pcall(item.SetNetworkOwner, item, player)
		end
	end
end

function Loose.Holder(vehicle: Vehicle): Player?
	local chassis = vehicle.Chassis
	return if chassis:IsGrounded() then nil else chassis:GetNetworkOwner()
end

function Loose.Strayed(vehicle: Vehicle): boolean
	local holder = Loose.Holder(vehicle)
	return holder == nil or gap(vehicle, holder) >= Vehicles.CoastReach
end

function Loose.Resting(vehicle: Vehicle): boolean
	local chassis = vehicle.Chassis
	return chassis.AssemblyLinearVelocity.Magnitude < tuning.Speed
		and chassis.AssemblyAngularVelocity.Magnitude < tuning.Spin
end

function Loose.Release(vehicle: Vehicle, by: Player?): boolean
	local holder = holderFor(vehicle, by)
	if not holder then
		return false
	end
	vehicle.Woke = os.clock()
	vehicle.Loose = vehicle.Woke + tuning.Wake
	if vehicle.Frozen then
		Build.Freeze(vehicle, false)
	end
	Loose.Own(vehicle, holder)
	return true
end

function Loose.Push(vehicle: Vehicle, impulse: Vector3, point: Vector3)
	local chassis = vehicle.Chassis
	if chassis:IsGrounded() then
		return
	end
	local holder = chassis:GetNetworkOwner()
	if holder then
		Packets.VehiclePush:FireClient(holder, chassis, impulse, chassis.CFrame:PointToObjectSpace(point))
	else
		chassis:ApplyImpulseAtPosition(impulse, point)
	end
end

local function tip(vehicle: Vehicle)
	local align = vehicle.Rig.Align
	local chassis = vehicle.Chassis
	local frame = chassis.CFrame
	if not align or align.Enabled or not chassis:IsDescendantOf(workspace) or frame.UpVector.Y < 0.8 then
		return
	end
	local lean = frame.RightVector.Y
	local side = if math.abs(lean) > 0.02 then -math.sign(lean) else random:NextInteger(0, 1) * 2 - 1
	Loose.Push(
		vehicle,
		frame.RightVector * side * chassis.AssemblyMass * tuning.Tip,
		frame * Vector3.new(0, vehicle.Row.Seats[1][2], 0)
	)
end

local function stand(vehicle: Vehicle, on: boolean)
	local align, guard = vehicle.Rig.Align, vehicle.Guard
	if align then
		align.Enabled = on
	end
	if guard then
		guard.CanCollide = not on
	end
end

function Loose.Topple(vehicle: Vehicle)
	local align = vehicle.Rig.Align
	if align and align.Enabled then
		stand(vehicle, false)
		for _, delay in tuning.TipDelays do
			task.delay(delay, tip, vehicle)
		end
	end
end

function Loose.Righten(vehicle: Vehicle)
	stand(vehicle, true)
end

function Loose.Stir(list: { Vehicle }, vehicle: Vehicle, by: Player)
	local velocity = vehicle.Velocity
	local speed = velocity.Magnitude
	if speed < tuning.StirSpeed then
		return
	end
	local heading = velocity.Unit
	for _, other in list do
		if not other.Frozen then
			continue
		end
		local offset = other.Chassis.Position - vehicle.Chassis.Position
		local ahead = offset:Dot(heading)
		local room = (other.Chassis.Size.Magnitude + vehicle.Chassis.Size.Magnitude) / 2
		if
			ahead > -room
			and ahead < room + speed * tuning.StirLead
			and (offset - heading * ahead).Magnitude < room
		then
			Loose.Release(other, by)
		end
	end
end

return Loose
