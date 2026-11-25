--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Packets = require(ReplicatedStorage.Packets)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Build = require(script.Parent.Build)
local Impacts = require(script.Parent.Impacts)
local Lanes = require(script.Parent.Lanes)
local Seating = require(script.Parent.Seating)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Context = Types.Context

local Ai = {}

local rider = Vehicles.Rider
local chairs = Vehicles.Chair
local upright = { Idle = true, Wander = true, Watch = true, Flee = true, Chase = true }
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 24
local random = Random.new()

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function steerTo(vehicle: Vehicle, target: Vector3): number
	local frame = vehicle.Chassis.CFrame
	local direction = target - frame.Position
	local angle = math.atan2(direction:Dot(frame.RightVector), direction:Dot(frame.LookVector))
	return math.clamp(angle / math.rad(30), -1, 1)
end

local function cruise(vehicle: Vehicle, speed: number): number
	return math.clamp((speed - Drive.Forward(vehicle.Rig)) * 0.5, -1, 1)
end

local function bell(vehicle: Vehicle, now: number)
	local state = vehicle.Rider
	if not state or now - state.BellAt < rider.BellGap then
		return
	end
	state.BellAt = now
	local at = vehicle.Chassis.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and (root.Position - at).Magnitude < 160 then
			Packets.VehicleCue:FireClient(player, Impacts.Cue.Bell, vehicle.Model, at, Vector3.zero)
		end
	end
end

local function obstacles(context: Context, vehicle: Vehicle): (number, number, boolean)
	local frame = vehicle.Chassis.CFrame
	local at = frame.Position
	local shift, slow, stop = 0, 1, false
	for _, character in context.Characters do
		local root = character.PrimaryPart
		if not root then
			continue
		end
		local offset = root.Position - at
		local ahead = offset:Dot(frame.LookVector)
		local lateral = offset:Dot(frame.RightVector)
		if ahead > 0 and ahead < rider.Avoid and math.abs(lateral) < rider.Pass then
			shift = if lateral > 0 then -(rider.Pass - lateral) else rider.Pass + lateral
			slow = math.min(slow, 0.55)
			if ahead < 6 and math.abs(lateral) < 2.5 then
				stop = true
			end
		end
	end
	local npcs = context.Npcs
	if npcs then
		overlap.FilterDescendantsInstances = { npcs }
		local center = frame * CFrame.new(0, 1.5, -rider.BrakeDistance / 2 - 2)
		local found = workspace:GetPartBoundsInBox(center, Vector3.new(5, 5, rider.BrakeDistance), overlap)
		for _, part in found do
			local model = context.Services.NpcService:Find(part)
			if model and not vehicle.Npcs[model] then
				slow = math.min(slow, 0.35)
				stop = stop or (part.Position - at):Dot(frame.LookVector) < 7
				break
			end
		end
	end
	return shift, slow, stop
end

function Ai.Wipeout(context: Context, vehicle: Vehicle, now: number)
	local state = vehicle.Rider
	if state and state.CrashedAt == 0 then
		state.CrashedAt = now
	end
	local velocity = vehicle.Chassis.AssemblyLinearVelocity
	for model in table.clone(vehicle.Npcs) do
		Impacts.Say(model, "Crash")
		Seating.Release(context, vehicle, model, velocity * 0.9 + Vector3.yAxis * 14)
	end
	if vehicle.Rig.Align then
		vehicle.Rig.Align.Enabled = false
	end
	Drive.Park(vehicle.Rig, vehicle.Row)
end

local function lanePose(context: Context, lane: number, fraction: number): CFrame
	local path = context.Lanes[lane]
	local x, z, index = Lanes.At(path, fraction)
	local ax, az = Lanes.Ahead(path, index, 6)
	local from, to = Site.World(x, z, 0), Site.World(ax, az, 0)
	local heading = (to - from) * Vector3.new(1, 0, 1)
	return CFrame.lookAlong(from, if heading.Magnitude > 0.1 then heading.Unit else Vector3.zAxis)
end

local function remount(context: Context, vehicle: Vehicle, now: number)
	local state = vehicle.Rider :: Types.Rider
	local npc = state.Npc
	local npcs = context.Services.NpcService
	local mode = npc and npc:GetAttribute("Mode")
	local root = npc and rootOf(npc)
	local alive = npc ~= nil and npc.Parent ~= nil and npc:GetAttribute("Alive") ~= false
	if npc and alive and root and type(mode) == "string" and upright[mode] then
		local frame = vehicle.Chassis.CFrame
		local flat = frame.LookVector * Vector3.new(1, 0, 1)
		local pose = CFrame.lookAlong(
			Vector3.new(frame.X, Site.Floor, frame.Z),
			if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		)
		if (root.Position - frame.Position).Magnitude > 90 then
			pose = lanePose(context, state.Lane, state.Start)
		end
		Build.Place(vehicle, pose)
		Seating.Npc(context, vehicle, npc, vehicle.DriverSeat)
		state.CrashedAt = 0
	elseif not alive or now - state.CrashedAt > rider.Retry * 2.5 then
		state.Npc = nil
		Build.Place(vehicle, lanePose(context, state.Lane, state.Start))
		local spawned = npcs:Spawn(vehicle.DriverSeat.Position + Vector3.new(0, 1, 0), nil)
		if spawned then
			state.Npc = spawned
			Seating.Npc(context, vehicle, spawned, vehicle.DriverSeat)
			state.CrashedAt = 0
		else
			state.CrashedAt = now - rider.Retry * 0.8
		end
	end
	if state.CrashedAt == 0 and vehicle.Rig.Align then
		vehicle.Rig.Align.Enabled = true
	end
end

function Ai.Rider(context: Context, vehicle: Vehicle, now: number, dt: number)
	local state = vehicle.Rider
	if not state or vehicle.Wrecked or vehicle.Driver then
		return
	end
	local npc = state.Npc
	local occupant = npc and vehicle.Npcs[npc]
	if occupant and occupant.Hold then
		Ai.Wipeout(context, vehicle, now)
		return
	end
	if not occupant then
		if state.CrashedAt == 0 then
			state.CrashedAt = now
			Drive.Park(vehicle.Rig, vehicle.Row)
		end
		if now - state.CrashedAt >= rider.Retry then
			remount(context, vehicle, now)
		end
		return
	end
	local path = context.Lanes[state.Lane]
	local at = Site.Local(vehicle.Chassis.Position)
	state.Index = Lanes.Nearest(path, at.X, at.Z, state.Index, 10)
	local speed = math.abs(Drive.Forward(vehicle.Rig))
	local look = math.clamp(rider.LookNear + speed * 0.45, rider.LookNear, rider.LookFar)
	local x, z = Lanes.Ahead(path, state.Index, look)
	local shift, slow, stop = obstacles(context, vehicle)
	local target = Site.World(x, z, 0) + vehicle.Chassis.CFrame.RightVector * shift
	if slow < 1 then
		bell(vehicle, now)
	end
	Drive.Apply(vehicle.Rig, vehicle.Row, {
		Throttle = if stop then 0 else cruise(vehicle, vehicle.Row.Cruise * slow),
		Steer = steerTo(vehicle, target),
		Brake = stop,
	}, dt)
end

function Ai.Spawn(context: Context, vehicle: Vehicle)
	local state = vehicle.Rider
	if not state or state.Npc then
		return
	end
	local spawned = context.Services.NpcService:Spawn(vehicle.DriverSeat.Position + Vector3.new(0, 1, 0), nil)
	if spawned then
		state.Npc = spawned
		Seating.Npc(context, vehicle, spawned, vehicle.DriverSeat)
	else
		state.CrashedAt = os.clock() - rider.Retry + 3
	end
end

function Ai.Pose(context: Context, lane: number, fraction: number): CFrame
	return lanePose(context, lane, fraction)
end

local function legless(model: Model): boolean
	local limbs = model:GetAttribute("Limbs")
	if type(limbs) ~= "string" or #limbs < 6 then
		return false
	end
	local left, right = string.sub(limbs, 5, 5), string.sub(limbs, 6, 6)
	return (left == "b" or left == "x") and (right == "b" or right == "x")
end

function Ai.Patients(context: Context): { Model }
	local list: { Model } = {}
	for _, model in context.Services.NpcService:Each() do
		if
			model:GetAttribute("Mode") == "Down"
			and model:GetAttribute("Alive") == true
			and model:GetAttribute("Awake") == true
			and model:GetAttribute("Riding") == nil
			and model:GetAttribute("Wheelchair") == nil
			and legless(model)
		then
			table.insert(list, model)
		end
	end
	return list
end

local function helperFor(context: Context, near: Vector3): Model?
	local best, gap = nil, chairs.Fetch
	for _, model in context.Services.NpcService:Each() do
		local mode = model:GetAttribute("Mode")
		if
			type(mode) == "string"
			and upright[mode]
			and model:GetAttribute("Awake") ~= false
			and model:GetAttribute("Riding") == nil
			and model:GetAttribute("Zombie") ~= true
			and model:GetAttribute("Task") == nil
		then
			local root = rootOf(model)
			local distance = if root then (root.Position - near).Magnitude else math.huge
			if distance < gap then
				best, gap = model, distance
			end
		end
	end
	return best
end

local function dropHelper(chair: Types.Chair)
	local helper = chair.Helper
	if helper then
		helper:SetAttribute("Task", nil)
		chair.Helper = nil
	end
end

local function push(
	vehicle: Vehicle,
	chair: Types.Chair,
	target: Vector3,
	stopAt: number,
	dt: number
): boolean
	local frame = vehicle.Chassis.CFrame
	local gap = ((target - frame.Position) * Vector3.new(1, 0, 1)).Magnitude
	local helper = chair.Helper
	local helped = false
	if helper then
		local root = rootOf(helper)
		local humanoid = helper:FindFirstChildOfClass("Humanoid")
		local mode = helper:GetAttribute("Mode")
		if not root or not humanoid or not helper.Parent or type(mode) ~= "string" or not upright[mode] then
			dropHelper(chair)
		else
			local handle = (frame * CFrame.new(0, 0, 2.6)).Position
			humanoid.WalkSpeed = chairs.Helper + 2
			humanoid:MoveTo(handle)
			helped = (root.Position - handle).Magnitude < 4
		end
	end
	local speed = if gap <= stopAt then 0 elseif helped then chairs.Helper else chairs.Self
	Drive.Apply(vehicle.Rig, vehicle.Row, {
		Throttle = cruise(vehicle, speed),
		Steer = if gap <= stopAt then 0 else steerTo(vehicle, target),
		Brake = gap <= stopAt,
	}, dt)
	return gap <= stopAt
end

local function nearestPlayer(at: Vector3, range: number): Vector3?
	local best, gap = nil, range
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			local distance = (root.Position - at).Magnitude
			if distance < gap then
				best, gap = root.Position, distance
			end
		end
	end
	return best
end

local function setState(chair: Types.Chair, state: "Parked" | "Fetch" | "Carry" | "Return", now: number)
	chair.State = state
	chair.Since = now
end

function Ai.Chair(context: Context, vehicle: Vehicle, now: number, dt: number, patients: { Model })
	local chair = vehicle.Chair
	if not chair or vehicle.Driver or vehicle.Wrecked then
		return
	end
	local at = vehicle.Chassis.Position
	if chair.State == "Parked" then
		local seated = next(vehicle.Npcs)
		if seated then
			chair.Patient = seated
			setState(chair, "Carry", now)
			return
		end
		local best, gap = nil, chairs.Fetch
		for _, model in patients do
			local root = rootOf(model)
			local distance = if root then (root.Position - at).Magnitude else math.huge
			if distance < gap and model:GetAttribute("Wheelchair") == nil then
				best, gap = model, distance
			end
		end
		if best then
			best:SetAttribute("Wheelchair", vehicle.Id)
			chair.Patient = best
			chair.Helper = helperFor(context, at)
			if chair.Helper then
				chair.Helper:SetAttribute("Task", "Push")
			end
			setState(chair, "Fetch", now)
		end
	elseif chair.State == "Fetch" then
		local patient = chair.Patient
		local root = patient and rootOf(patient)
		if not patient or not root or patient:GetAttribute("Mode") ~= "Down" or now - chair.Since > 60 then
			if patient then
				patient:SetAttribute("Wheelchair", nil)
			end
			chair.Patient = nil
			setState(chair, "Return", now)
			return
		end
		if push(vehicle, chair, root.Position, 3.5, dt) then
			Seating.Npc(context, vehicle, patient, vehicle.DriverSeat)
			Impacts.Say(patient, "Thanks")
			setState(chair, "Carry", now)
		end
	elseif chair.State == "Carry" then
		local patient = chair.Patient
		local occupant = patient and vehicle.Npcs[patient]
		if not patient or not occupant then
			if patient then
				patient:SetAttribute("Wheelchair", nil)
			end
			chair.Patient = nil
			setState(chair, "Return", now)
			return
		end
		if occupant.Hold == nil then
			chair.Away += dt
			if chair.Away >= chairs.Release then
				chair.Away = 0
				patient:SetAttribute("Wheelchair", nil)
				Seating.Release(context, vehicle, patient, nil)
				chair.Patient = nil
				setState(chair, "Return", now)
			end
			return
		end
		chair.Away = 0
		local goal = nearestPlayer(at, chairs.Seek)
		if goal then
			push(vehicle, chair, goal, chairs.Stop, dt)
			if random:NextNumber() < 0.04 then
				Impacts.Say(patient, "SeekMedic")
			end
		else
			push(vehicle, chair, at, 1e9, dt)
		end
	elseif chair.State == "Return" then
		dropHelper(chair)
		if push(vehicle, chair, vehicle.Home.Position, 3, dt) or now - chair.Since > 90 then
			Build.Place(vehicle, vehicle.Home)
			Drive.Park(vehicle.Rig, vehicle.Row)
			setState(chair, "Parked", now)
		end
	end
end

return Ai
