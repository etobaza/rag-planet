--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Chase = require(ReplicatedStorage.Law.Chase)
local Config = require(ReplicatedStorage.Config.Law)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)

type Ride = {
	Model: Model,
	Rig: Drive.Rig,
	Row: Vehicles.Row,
	Fast: Vehicles.Row,
	Path: Pursuit.Path?,
	Text: string?,
	Travelled: number,
	Cruise: number,
	Slow: number,
	Veer: number,
	Clear: boolean,
	SenseAt: number,
	Stuck: number,
	BackUntil: number,
	Upside: number,
	Parked: boolean,
}
export type State = {
	Controllers: { [string]: any },
	Rides: { [Model]: Ride },
	ScanAt: number,
	RamAt: number,
	Params: RaycastParams,
}

local Chauffeur = {}
local tuning = Config.Chase
local hunt = Config.Hunt
local quarry: Chase.Quarry = { X = 0, Z = 0, VelocityX = 0, VelocityZ = 0, HeadX = 0, HeadZ = 1 }
local input: Drive.Input = { Throttle = 0, Steer = 0, Brake = false }
local ignored = { "Npcs", "Zones", "Law", "Charges" }

function Chauffeur.New(controllers: { [string]: any }): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	return { Controllers = controllers, Rides = {}, ScanAt = 0, RamAt = 0, Params = params }
end

local function park(ride: Ride)
	if not ride.Parked then
		ride.Parked = true
		Drive.Park(ride.Rig, ride.Row)
	end
end

local function bind(state: State, model: Model)
	local kind = model:GetAttribute("Kind")
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	local rig = if row then Drive.Bind(model) else nil
	if row and rig and #rig.Wheels == #row.Wheels then
		local fast = table.clone(row)
		fast.Top, fast.Accel = row.Top * hunt.Boost, row.Accel * hunt.Surge
		state.Rides[model] = {
			Model = model,
			Rig = rig,
			Row = row,
			Fast = fast,
			Path = nil,
			Text = nil,
			Travelled = 0,
			Cruise = row.Top * 0.7,
			Slow = 1,
			Veer = 0,
			Clear = false,
			SenseAt = 0,
			Stuck = 0,
			BackUntil = 0,
			Upside = 0,
			Parked = false,
		}
		local launch, at = model:GetAttribute("Launch"), model:GetAttribute("LaunchAt")
		if
			type(launch) == "number"
			and type(at) == "number"
			and workspace:GetServerTimeNow() - at < hunt.Fresh
		then
			local velocity = rig.Chassis.CFrame.LookVector * launch
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") and not item.Anchored then
					item.AssemblyLinearVelocity = velocity
				end
			end
		end
	end
end

local function scan(state: State)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Vehicles")
	local me = Players.LocalPlayer.UserId
	for model, ride in state.Rides do
		if model.Parent ~= folder or model:GetAttribute("Chauffeur") ~= me then
			if model.Parent then
				park(ride)
			end
			state.Rides[model] = nil
		end
	end
	if not sandbox or not folder then
		return
	end
	local exclude: { Instance } = {}
	for _, name in ignored do
		local item = sandbox:FindFirstChild(name)
		if item then
			table.insert(exclude, item)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	state.Params.FilterDescendantsInstances = exclude
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("Chauffeur") == me and not state.Rides[model] then
			bind(state, model)
		end
	end
end

local function span(hit: RaycastResult?, reach: number, skip: Instance?): number
	if not hit or (skip and hit.Instance:IsDescendantOf(skip)) then
		return reach
	end
	return hit.Distance
end

local function prey(model: Model): (BasePart?, Model?)
	local id = model:GetAttribute("Hunt")
	local player = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return root, if seat then seat:FindFirstAncestorOfClass("Model") else nil
end

local function sighted(state: State, frame: CFrame, root: BasePart, craft: Model?): boolean
	local from = frame.Position + Vector3.yAxis * 2
	local hit = workspace:Raycast(from, root.Position - from, state.Params)
	return hit == nil or (craft ~= nil and hit.Instance:IsDescendantOf(craft))
end

local function sense(state: State, ride: Ride, frame: CFrame, speed: number, skip: Instance?)
	local chassis = ride.Rig.Chassis
	local half = chassis.Size.X / 2
	local reach = math.clamp(math.abs(speed) * tuning.Ahead + 10, 12, 70)
	local nose = frame * CFrame.new(0, 1, -chassis.Size.Z / 2)
	local look = frame.LookVector * reach
	local params = state.Params
	params:AddToFilter(ride.Model)
	local left = workspace:Raycast(nose * Vector3.new(-half, 0, 0), look, params)
	local right = workspace:Raycast(nose * Vector3.new(half, 0, 0), look, params)
	local a, b = span(left, reach, skip), span(right, reach, skip)
	local near = math.min(a, b)
	ride.Slow = if near < reach then math.clamp((near - 5) / (reach - 5), 0.12, 1) else 1
	ride.Veer = if near >= reach or math.abs(a - b) < 0.5 then 0 elseif a > b then -0.6 else 0.6
end

local function righten(ride: Ride, frame: CFrame, dt: number)
	local chassis = ride.Rig.Chassis
	if frame.UpVector.Y > 0.3 or chassis.AssemblyLinearVelocity.Magnitude > 6 then
		ride.Upside = 0
		return
	end
	ride.Upside += dt
	if ride.Upside < Vehicles.Timing.Flip then
		return
	end
	ride.Upside = 0
	local flat = frame.LookVector * Vector3.new(1, 0, 1)
	ride.Model:PivotTo(
		CFrame.lookAlong(
			frame.Position + Vector3.new(0, 4, 0),
			if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		)
	)
end

local function steer(state: State, ride: Ride, dt: number, now: number)
	local model = ride.Model
	local text = model:GetAttribute("Path")
	if text ~= ride.Text then
		ride.Text = if type(text) == "string" then text else nil
		ride.Path = if type(text) == "string" then Pursuit.Path(Pursuit.Decode(text)) else nil
		ride.Travelled = 0
		local cruise = model:GetAttribute("Cruise")
		ride.Cruise = if type(cruise) == "number" then math.min(cruise, ride.Row.Top) else ride.Cruise
	end
	local path = ride.Path
	local root, craft = prey(model)
	if (not path and not root) or model:GetAttribute("Wrecked") == true then
		park(ride)
		return
	end
	ride.Parked = false
	local frame = ride.Rig.Chassis.CFrame
	local look = frame.LookVector
	local size = math.sqrt(look.X * look.X + look.Z * look.Z)
	righten(ride, frame, dt)
	if size < 0.2 then
		return
	end
	local speed = Drive.Forward(ride.Rig)
	if now >= ride.SenseAt then
		ride.SenseAt = now + tuning.Sense
		sense(state, ride, frame, speed, craft)
		ride.Clear = root ~= nil
			and ((root.Position - frame.Position) * Vector3.new(1, 0, 1)).Magnitude < hunt.Direct
			and sighted(state, frame, root, craft)
	end
	local row = if root then ride.Fast else ride.Row
	if root then
		local base = ride.Row.Top
		local pace = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local behind = ((root.Position - frame.Position) * Vector3.new(1, 0, 1)).Magnitude > hunt.Near
		row.Top = if behind
			then math.clamp(pace * hunt.Rubber, base * hunt.Boost, base * hunt.Cap)
			else base * hunt.Boost
	end
	local throttle, turn, brake
	local pinned = false
	if root and (ride.Clear or not path) then
		local velocity = root.AssemblyLinearVelocity
		pinned = velocity.Magnitude < hunt.Slow and (root.Position - frame.Position).Magnitude < hunt.Box
		local facing = (if craft and craft.PrimaryPart then craft.PrimaryPart else root).CFrame.LookVector
		local flat = math.sqrt(facing.X * facing.X + facing.Z * facing.Z)
		quarry.X, quarry.Z = root.Position.X, root.Position.Z
		quarry.VelocityX, quarry.VelocityZ = velocity.X, velocity.Z
		if flat > 0.2 then
			quarry.HeadX, quarry.HeadZ = facing.X / flat, facing.Z / flat
		end
		local role = model:GetAttribute("Role")
		throttle, turn, brake = Chase.Hunt(
			if type(role) == "number" then role else 1,
			frame.X,
			frame.Z,
			look.X / size,
			look.Z / size,
			speed,
			quarry,
			row.Top * ride.Slow,
			tuning,
			hunt
		)
	elseif path then
		ride.Travelled = Pursuit.Locate(path, frame.X, frame.Z, ride.Travelled)
		throttle, turn, brake = Chase.Steer(
			path,
			ride.Travelled,
			frame.X,
			frame.Z,
			look.X / size,
			look.Z / size,
			speed,
			(if root then row.Top else ride.Cruise) * ride.Slow,
			tuning
		)
	else
		return
	end
	turn = math.clamp(turn + ride.Veer, -1, 1)
	if now < ride.BackUntil then
		throttle, turn, brake = -0.8, -turn, false
	elseif not pinned and throttle > 0.1 and math.abs(speed) < 2 then
		ride.Stuck += dt
		if ride.Stuck > tuning.Stuck then
			ride.Stuck = 0
			ride.BackUntil = now + tuning.Back
		end
	else
		ride.Stuck = 0
	end
	input.Throttle, input.Steer, input.Brake = throttle, turn, brake
	Drive.Apply(ride.Rig, row, input, dt)
end

function Chauffeur.Step(state: State, dt: number, now: number)
	if now >= state.ScanAt then
		state.ScanAt = now + 0.25
		scan(state)
	end
	if next(state.Rides) == nil then
		return
	end
	local ram = now >= state.RamAt
	if ram then
		state.RamAt = now + 0.1
	end
	local traffic = state.Controllers.TrafficController
	for _, ride in state.Rides do
		steer(state, ride, dt, now)
		if ram and traffic and not ride.Parked then
			traffic:Ram(ride.Rig.Chassis)
		end
	end
end

function Chauffeur.Destroy(state: State)
	for _, ride in state.Rides do
		if ride.Model.Parent then
			park(ride)
		end
	end
	table.clear(state.Rides)
end

return Chauffeur
