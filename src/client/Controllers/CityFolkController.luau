--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Config.CityFolk)
local Planet = require(ReplicatedStorage.Config.Planet)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Packets = require(ReplicatedStorage.Packets)
local Toss = require(ReplicatedStorage.Sandbox.Toss)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local TowerBetween = require(ReplicatedStorage.Utils.TowerBetween)
local Pace = require(script.Parent.FlightController.Pace)
local Streets = require(script.Parent.FlightController.Streets)

type Flight = {
	Motion: Toss.Motion,
	Parts: { BasePart },
	Offsets: { CFrame },
	Groups: { number },
	Pivots: { Vector3 },
	Swings: { CFrame },
	Phase: number,
}
type Blow = { Limb: number, Count: number, Point: Vector3, Direction: Vector3 }
type Limb = { Socket: string, Holder: string, Axis: Vector3, Sign: number }

local CityFolkController = { Name = "CityFolkController" }
local connections: { RBXScriptConnection } = {}
local watched: { [Model]: RBXScriptConnection } = {}
local flights: { [Model]: Flight } = {}
local moved: { BasePart } = {}
local frames: { CFrame } = {}
local controllers: { [string]: any } = {}
local blows: { [Streets.Walker]: Blow } = {}
local flushing = false
local ramAt = 0
local s = Planet.SurfaceScale
local level = Vector3.new(1, 0, 1)
local knock = Vehicles.Knock
local causes = Config.Causes
local alive = false
local limbs: { Limb } = {
	{ Socket = "RagdollLeftShoulder1", Holder = "LeftUpperArm", Axis = Vector3.zAxis, Sign = 1 },
	{ Socket = "RagdollRightShoulder1", Holder = "RightUpperArm", Axis = Vector3.zAxis, Sign = -1 },
	{ Socket = "RagdollLeftHip1", Holder = "LeftUpperLeg", Axis = Vector3.xAxis, Sign = 1 },
	{ Socket = "RagdollRightHip1", Holder = "RightUpperLeg", Axis = Vector3.xAxis, Sign = -1 },
}
local members: { [string]: number } = {
	LeftUpperArm = 1,
	LeftLowerArm = 1,
	LeftHand = 1,
	RightUpperArm = 2,
	RightLowerArm = 2,
	RightHand = 2,
	LeftUpperLeg = 3,
	LeftLowerLeg = 3,
	LeftFoot = 3,
	RightUpperLeg = 4,
	RightLowerLeg = 4,
	RightFoot = 4,
}

local function capture(model: Model, motion: Toss.Motion): Flight?
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local base = torso.CFrame
	local flight: Flight = {
		Motion = motion,
		Parts = {},
		Offsets = {},
		Groups = {},
		Pivots = table.create(#limbs, Vector3.zero),
		Swings = table.create(#limbs, CFrame.identity),
		Phase = (model:GetAttribute("Npc") :: number? or 0) * 1.7,
	}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(flight.Parts, item)
			table.insert(flight.Offsets, base:ToObjectSpace(item.CFrame))
			table.insert(flight.Groups, if item.Parent == model then members[item.Name] or 0 else 0)
		end
	end
	for index, limb in limbs do
		local holder = model:FindFirstChild(limb.Holder)
		local socket = holder and holder:FindFirstChild(limb.Socket)
		if socket and socket:IsA("Attachment") then
			flight.Pivots[index] = base:PointToObjectSpace(socket.WorldPosition)
		elseif holder and holder:IsA("BasePart") then
			flight.Pivots[index] =
				base:PointToObjectSpace((holder.CFrame * CFrame.new(0, holder.Size.Y / 2, 0)).Position)
		end
	end
	return flight
end

local function refresh(model: Model)
	local motion = Toss.Read(model)
	local flight = if motion then capture(model, motion) else nil
	if flight then
		flights[model] = flight
	else
		flights[model] = nil
	end
end

local function track(child: Instance)
	if not child:IsA("Model") or watched[child] then
		return
	end
	watched[child] = child:GetAttributeChangedSignal("ArcTime"):Connect(function()
		refresh(child)
	end)
	refresh(child)
end

local function untrack(child: Instance)
	if not child:IsA("Model") then
		return
	end
	local connection = watched[child]
	if connection then
		connection:Disconnect()
		watched[child] = nil
	end
	flights[child] = nil
end

local function step()
	if not next(flights) then
		return
	end
	debug.profilebegin("Sandbox CityFolk arcs")
	local now = workspace:GetServerTimeNow()
	table.clear(moved)
	table.clear(frames)
	for _, flight in flights do
		local motion = flight.Motion
		local t = math.max(0, now - motion.Start)
		local base = Toss.Frame(motion, t)
		local flailing = motion.Fall > 0
		if flailing then
			for index, limb in limbs do
				local pivot = flight.Pivots[index]
				local swing = math.sin(t * 9 + flight.Phase + index * 1.3) * 0.85 * limb.Sign
				flight.Swings[index] = CFrame.new(pivot)
					* CFrame.fromAxisAngle(limb.Axis, swing)
					* CFrame.new(-pivot)
			end
		end
		for index, part in flight.Parts do
			local group = flight.Groups[index]
			table.insert(moved, part)
			table.insert(
				frames,
				if flailing and group > 0
					then base * flight.Swings[group] * flight.Offsets[index]
					else base * flight.Offsets[index]
			)
		end
	end
	workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	debug.profileend()
end

local function crowd(): Streets.Traffic?
	local flight = controllers.FlightController
	return if flight then flight:Folk() else nil
end

local function limbAt(walker: Streets.Walker, point: Vector3): number
	local offset = point - walker.Position
	local height = offset.Y
	if height >= 4.05 then
		return 1
	elseif height >= 2.5 then
		return 2
	elseif height >= 1.9 then
		return 3
	end
	local right = walker.Heading:Cross(Vector3.yAxis):Dot(offset) > 0
	return (if height >= 1.1 then 4 else 6) + (if right then 1 else 0)
end

local function flush()
	flushing = false
	local traffic = crowd()
	for walker, blow in blows do
		if traffic then
			Streets.Strike(traffic, walker, causes.Tool, blow.Limb, blow.Count, blow.Point, blow.Direction)
		end
	end
	table.clear(blows)
end

local function splash(kind: number, at: Vector3, direction: Vector3, amount: number)
	local fx = controllers.FxController
	if fx then
		fx:Play(kind, at, direction, amount)
	end
end

local function ram()
	local now = os.clock()
	if now < ramAt then
		return
	end
	ramAt = now + Config.RamTick
	local vehicles = controllers.VehicleController
	local model = if vehicles and vehicles:IsDriving() then vehicles:Vehicle() else nil
	local chassis = model and model.PrimaryPart
	local row = if vehicles then Vehicles.Rows[vehicles:Kind()] else nil
	local velocity = if chassis then chassis.AssemblyLinearVelocity else Vector3.zero
	local traffic = if velocity.Magnitude * (if row then row.Ram else 0) > knock.Stumble then crowd() else nil
	if not chassis or not row or not traffic then
		return
	end
	local half = chassis.Size / 2 + Vector3.new(Config.WalkerGirth, 3, Config.WalkerGirth)
	local walker = Streets.Box(traffic, chassis.CFrame * CFrame.new(0, 1.5, 0), half)
	if not walker then
		return
	end
	local offset = (walker.Position - chassis.Position) * level
	local direction = if offset.Magnitude > 0.1 then offset.Unit else chassis.CFrame.LookVector
	local impact = velocity:Dot(direction)
	local power = impact * row.Ram
	if power < knock.Stumble then
		return
	end
	local point = walker.Position + Vector3.yAxis * 2.5
	Streets.Strike(traffic, walker, causes.Vehicle, 2, 1, point, direction)
	Streets.Alarm(traffic, point)
	splash(Wire.Thud, point, -direction, math.min(power, 60))
	if power >= knock.Down then
		Streets.Fell(traffic, walker, direction * impact * knock.Launch + Vector3.yAxis * impact * knock.Lift)
	end
end

local function topple(walker: Streets.Walker, at: Vector3, radius: number, speed: number, real: boolean)
	local traffic = crowd()
	local chest = walker.Position + Vector3.yAxis * 2.5
	if not traffic or not Streets.Upright(walker) or TowerBetween(at + Vector3.yAxis * 2, chest) then
		return
	end
	local away = chest - at
	local direction = ((if away.Magnitude > 0.05 then away.Unit else Vector3.yAxis) + Vector3.yAxis * 0.45).Unit
	if real then
		Streets.Strike(traffic, walker, causes.Blast, 2, 1, at, direction)
	end
	Streets.Fell(traffic, walker, direction * speed * (1.2 - math.min(away.Magnitude / radius, 1)))
end

local function blast(at: Vector3, radius: number, speed: number, real: number)
	local traffic = crowd()
	if not traffic then
		return
	end
	local room = Config.Fallers[Pace.Tier()] - Streets.Falling(traffic)
	for index, walker in Streets.Ring(traffic, at, radius) do
		if index > room then
			break
		end
		task.delay(index * Config.BlastStagger, topple, walker, at, radius, speed, index <= real)
	end
	Streets.Alarm(traffic, at)
end

function CityFolkController.Alarm(_self: any, at: Vector3)
	local traffic = crowd()
	if traffic then
		Streets.Alarm(traffic, at)
	end
end

function CityFolkController.Sweep(_self: any, at: Vector3, radius: number, speed: number): boolean
	local traffic = crowd()
	if not traffic or #Streets.Ring(traffic, at, radius) == 0 then
		return false
	end
	blast(at, radius, speed, 0)
	return true
end

function CityFolkController.Strike(
	_self: any,
	origin: Vector3,
	direction: Vector3,
	reach: number,
	width: number,
	seen: { [any]: boolean }?
): Vector3?
	local traffic = crowd()
	if not traffic or direction.Magnitude < 0.01 then
		return nil
	end
	local unit = direction.Unit
	local walker, far = Streets.Ray(traffic, origin, unit, reach, width)
	local point = origin + unit * far
	if not walker or (seen and seen[walker]) or TowerBetween(origin, point) then
		return nil
	elseif seen then
		seen[walker] = true
	end
	local blow = blows[walker]
	if blow then
		blow.Count += 1
	else
		blows[walker] = { Limb = limbAt(walker, point), Count = 1, Point = point, Direction = unit }
		Streets.Alarm(traffic, point)
	end
	if not flushing then
		flushing = true
		task.defer(flush)
	end
	return point
end

function CityFolkController.Aim(_self: any, origin: Vector3, direction: Vector3, reach: number): number
	local traffic = crowd()
	if not traffic then
		return reach
	end
	local _, far = Streets.Ray(traffic, origin, direction, reach, 0)
	return far
end

function CityFolkController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function CityFolkController.Start(_self: any)
	alive = true
	table.insert(connections, RunService.PreRender:Connect(step))
	table.insert(connections, RunService.Heartbeat:Connect(ram))
	table.insert(
		connections,
		Packets.SandboxFx.OnClientEvent:Connect(function(bytes: buffer)
			Wire.Decode(bytes, function(kind: number, at: Vector3, _direction: Vector3, radius: number)
				if kind == Wire.Blast then
					blast(at, radius, Config.BlastFling, Config.BlastFolk)
				end
			end)
		end) :: any
	)
	table.insert(
		connections,
		Packets.ShockFront.OnClientEvent:Connect(function(_city: number, at: Vector3, radius: number)
			local reach = math.sqrt(math.max(0, radius ^ 2 - at.Y ^ 2)) * 0.8
			if reach > 8 then
				local centre = Vector3.new(at.X * s, Planet.RenderHeight, at.Z * s)
				blast(centre, reach * s, Config.ShockFling, 0)
			end
		end) :: any
	)
	task.spawn(function()
		local root = workspace:WaitForChild("Sandbox", 60)
		local folder = root and root:WaitForChild("Npcs", 60)
		if not folder or not alive then
			return
		end
		table.insert(connections, folder.ChildAdded:Connect(track))
		table.insert(connections, folder.ChildRemoved:Connect(untrack))
		for _, child in folder:GetChildren() do
			track(child)
		end
	end)
end

function CityFolkController.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in watched do
		connection:Disconnect()
	end
	table.clear(watched)
	table.clear(flights)
	table.clear(blows)
end

return CityFolkController
