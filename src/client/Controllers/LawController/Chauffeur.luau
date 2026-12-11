--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Chase = require(ReplicatedStorage.Law.Chase)
local Config = require(ReplicatedStorage.Config.Law)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Sea = require(ReplicatedStorage.Law.Marine)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Yield = require(ReplicatedStorage.Law.Yield)

type Ride = {
	Model: Model,
	Rig: Drive.Rig,
	Row: Vehicles.Row,
	Fast: Vehicles.Row,
	Boat: boolean,
	Course: typeof(Config.Chase),
	Chase: typeof(Config.Hunt),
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
	Crippled: boolean,
	FlatAt: number,
	Long: number,
	Wide: number,
	Read: Yield.Reading,
	Waited: number,
	Pass: number,
	PassUntil: number,
	BackSteer: number?,
	Around: any,
	AroundX: number,
	AroundZ: number,
	AlongX: number,
	AlongZ: number,
	Berth: number,
	Depth: number,
	View: Yield.View,
	Yield: typeof(Config.Yield),
	Pinned: boolean,
}
type Entry = { Model: Model, Part: BasePart, Long: number, Wide: number, Mine: boolean }
export type State = {
	Controllers: { [string]: any },
	Rides: { [Model]: Ride },
	Fleet: { Entry },
	Others: { Yield.Other },
	Count: number,
	Total: number,
	Level: number,
	Stamp: number,
	ScanAt: number,
	RamAt: number,
	Params: RaycastParams,
}

local Chauffeur = {}
local tuning = Config.Chase
local hunt = Config.Hunt
local yield = Config.Yield
local quarry: Chase.Quarry = { X = 0, Z = 0, VelocityX = 0, VelocityZ = 0, HeadX = 0, HeadZ = 1 }
local input: Drive.Input = { Throttle = 0, Steer = 0, Brake = false }
local ignored = { "Npcs", "Zones", "Law", "Charges" }

function Chauffeur.New(controllers: { [string]: any }): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return {
		Controllers = controllers,
		Rides = {},
		Fleet = {},
		Others = {},
		Count = 0,
		Total = 0,
		Level = 0,
		Stamp = 0,
		ScanAt = 0,
		RamAt = 0,
		Params = params,
	}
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
		local boat = rig.Hull ~= nil
		local half = rig.Chassis.Size / 2
		state.Rides[model] = {
			Model = model,
			Rig = rig,
			Row = row,
			Fast = fast,
			Boat = boat,
			Course = if boat then Sea.Course else tuning,
			Chase = if boat then Sea.Hunt else hunt,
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
			Crippled = false,
			FlatAt = 0,
			Long = half.Z,
			Wide = half.X,
			Read = Yield.Reading(),
			Waited = 0,
			Pass = 0,
			PassUntil = 0,
			BackSteer = nil,
			Around = nil,
			AroundX = 0,
			AroundZ = 0,
			AlongX = 0,
			AlongZ = 1,
			Berth = 0,
			Depth = 0,
			View = Yield.View(),
			Yield = if boat then Sea.Yield else yield,
			Pinned = false,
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
	table.insert(exclude, folder)
	local cars = workspace:FindFirstChild("Traffic")
	if cars then
		table.insert(exclude, cars)
	end
	state.Params.FilterDescendantsInstances = exclude
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local driven = seat and seat:FindFirstAncestorOfClass("Model")
	table.clear(state.Fleet)
	for _, model in folder:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		if model:GetAttribute("Chauffeur") == me and not state.Rides[model] then
			bind(state, model)
		end
		local part = model.PrimaryPart
		if part then
			local half = part.Size / 2
			table.insert(state.Fleet, {
				Model = model,
				Part = part,
				Long = half.Z,
				Wide = half.X,
				Mine = model == driven or model:GetAttribute("Chauffeur") == me,
			})
		end
	end
end

local function snapshot(state: State)
	local late = math.min(Players.LocalPlayer:GetNetworkPing() * 2 + yield.Lag, yield.LagMax)
	local count = 0
	for _, entry in state.Fleet do
		local part = entry.Part
		if not part.Parent then
			continue
		end
		count += 1
		local other = state.Others[count]
		if not other then
			other = Yield.Other()
			state.Others[count] = other
		end
		local frame, velocity = part.CFrame, part.AssemblyLinearVelocity
		local look = frame.LookVector
		local flat = math.sqrt(look.X * look.X + look.Z * look.Z)
		local lead = if entry.Mine then 0 else late
		other.Key = entry.Model
		other.X, other.Y, other.Z = frame.X + velocity.X * lead, frame.Y, frame.Z + velocity.Z * lead
		other.HeadX, other.HeadZ =
			if flat > 0.2 then look.X / flat else 0, if flat > 0.2 then look.Z / flat else 1
		other.VelocityX, other.VelocityZ = velocity.X, velocity.Z
		other.Long, other.Wide = entry.Long, entry.Wide
	end
	state.Count = count
end

local filling: State? = nil

local function ambient(
	key: any,
	x: number,
	z: number,
	hx: number,
	hz: number,
	speed: number,
	long: number,
	wide: number
)
	local state = filling
	if not state then
		return
	end
	local count = state.Total + 1
	state.Total = count
	local other = state.Others[count]
	if not other then
		other = Yield.Other()
		state.Others[count] = other
	end
	other.Key, other.X, other.Y, other.Z, other.HeadX, other.HeadZ = key, x, state.Level, z, hx, hz
	other.VelocityX, other.VelocityZ, other.Long, other.Wide = hx * speed, hz * speed, long, wide
end

local function mingle(
	state: State,
	ride: Ride,
	frame: CFrame,
	hx: number,
	hz: number,
	speed: number,
	craft: Model?,
	want: number,
	patience: number,
	now: number
)
	if state.Stamp ~= now then
		state.Stamp = now
		snapshot(state)
	end
	local tune, course = ride.Yield, ride.Course
	state.Total, state.Level = state.Count, frame.Y
	local traffic = state.Controllers.TrafficController
	if traffic and not ride.Boat then
		filling = state
		traffic:Near(frame.X, frame.Z, tune.Reach + (math.max(speed, 0) + 60) * tune.Time, ambient)
		filling = nil
	end
	local view = ride.View
	view.Key, view.Quarry, view.Long, view.Wide = ride.Model, craft, ride.Long, ride.Wide
	view.X, view.Y, view.Z, view.HeadX, view.HeadZ = frame.X, frame.Y, frame.Z, hx, hz
	view.Speed, view.Want = speed, want
	view.Gap = if patience <= tune.Hurry then tune.Tight else tune.Gap
	Yield.Passing(ride, view, now)
	Yield.Read(ride.Read, view, ride, state.Others, state.Total, tune)
	Yield.Decide(ride, ride.Read, view, patience, now, course.Sense, course.Back, tune)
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

local function flats(craft: Model): boolean
	for _, item in craft:GetDescendants() do
		if item:IsA("CylindricalConstraint") and item:GetAttribute("Flat") then
			return true
		end
	end
	return false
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

local function perceive(
	state: State,
	ride: Ride,
	frame: CFrame,
	hx: number,
	hz: number,
	speed: number,
	root: BasePart?,
	craft: Model?,
	now: number
)
	local path, tune = ride.Path, ride.Yield
	sense(state, ride, frame, speed, craft)
	local settled = root == nil and path ~= nil and path.Length - ride.Travelled < tune.Settle
	local patience = if settled or ride.Pinned then math.huge elseif root then tune.Hurry else tune.Patience
	mingle(
		state,
		ride,
		frame,
		hx,
		hz,
		speed,
		craft,
		if root then ride.Fast.Top else ride.Cruise,
		patience,
		now
	)
	ride.Clear = root ~= nil
		and ((root.Position - frame.Position) * Vector3.new(1, 0, 1)).Magnitude < ride.Chase.Direct
		and sighted(state, frame, root, craft)
	if now >= ride.FlatAt then
		ride.FlatAt = now + 1
		ride.Crippled = craft ~= nil and flats(craft)
	end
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
	local course, chase = ride.Course, ride.Chase
	local frame = ride.Rig.Chassis.CFrame
	local look = frame.LookVector
	local size = math.sqrt(look.X * look.X + look.Z * look.Z)
	if not ride.Boat then
		righten(ride, frame, dt)
	end
	if size < 0.2 then
		return
	end
	local speed = Drive.Forward(ride.Rig)
	if now >= ride.SenseAt then
		ride.SenseAt = now + course.Sense
		perceive(state, ride, frame, look.X / size, look.Z / size, speed, root, craft, now)
	end
	local row = if root then ride.Fast else ride.Row
	if root then
		local base = ride.Row.Top
		local pace = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local behind = ((root.Position - frame.Position) * Vector3.new(1, 0, 1)).Magnitude > chase.Near
		row.Top = if behind
			then math.clamp(pace * chase.Rubber, base * chase.Boost, base * chase.Cap)
			else base * chase.Boost
	end
	local read, tune = ride.Read, ride.Yield
	local limit = if ride.Pass ~= 0
			and not root
			and read.Halted
			and read.Gap < tune.Room * 2
		then math.min(read.Cap, tune.Crawl)
		else read.Cap
	local throttle, turn, brake
	local pinned = false
	if root and (ride.Clear or not path) then
		local velocity = root.AssemblyLinearVelocity
		pinned = velocity.Magnitude < (if ride.Crippled then chase.Flat.Slow else chase.Slow)
			and (root.Position - frame.Position).Magnitude < chase.Box
		local facing = (if craft and craft.PrimaryPart then craft.PrimaryPart else root).CFrame.LookVector
		local flat = math.sqrt(facing.X * facing.X + facing.Z * facing.Z)
		quarry.X, quarry.Z = root.Position.X, root.Position.Z
		quarry.VelocityX, quarry.VelocityZ = velocity.X, velocity.Z
		if flat > 0.2 then
			quarry.HeadX, quarry.HeadZ = facing.X / flat, facing.Z / flat
		end
		local top = math.min(row.Top * ride.Slow, limit)
		if ride.Pass ~= 0 then
			local ax, az = Yield.Aim(ride, tune)
			throttle, turn, brake =
				Chase.Toward(ax, az, frame.X, frame.Z, look.X / size, look.Z / size, speed, top, course)
		else
			local role = model:GetAttribute("Role")
			throttle, turn, brake = Chase.Hunt(
				if type(role) == "number" then role else 1,
				frame.X,
				frame.Z,
				look.X / size,
				look.Z / size,
				speed,
				quarry,
				top,
				course,
				chase,
				ride.Crippled
			)
		end
	elseif path then
		ride.Travelled = Pursuit.Locate(path, frame.X, frame.Z, ride.Travelled)
		local shift = 0
		if ride.Pass ~= 0 then
			local px, pz, phx, phz = Pursuit.Sample(path, ride.Travelled)
			shift = Yield.Shift(ride, px, pz, phx, phz, course.Lane, tune)
		end
		throttle, turn, brake = Chase.Steer(
			path,
			ride.Travelled,
			frame.X,
			frame.Z,
			look.X / size,
			look.Z / size,
			speed,
			math.min((if root then row.Top else ride.Cruise) * ride.Slow, limit),
			course,
			shift
		)
	else
		return
	end
	ride.Pinned = pinned
	turn = math.clamp(turn + ride.Veer + read.Push, -1, 1)
	if now < ride.BackUntil and not read.Rear then
		throttle, turn, brake = -0.8, ride.BackSteer or -turn, false
	elseif not pinned and throttle > 0.1 and math.abs(speed) < 2 then
		ride.Stuck += dt
		if ride.Stuck > course.Stuck then
			ride.Stuck = 0
			ride.BackUntil, ride.BackSteer = now + course.Back, nil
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
		if ram and traffic and not ride.Parked and not ride.Boat then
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
