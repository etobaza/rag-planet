--!strict
--!native
--!optimize 2

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Traffic)
local Planet = require(ReplicatedStorage.Config.Planet)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Fleet = require(ReplicatedStorage.Traffic.Fleet)
local Cast = require(script.Parent.Cast)
local Rigs = require(script.Parent.Rigs)

type Proto = { Part: BasePart, Offset: CFrame }
type Rig = Rigs.Rig
type Flight = { Origin: CFrame, Velocity: Vector3, Axis: Vector3, Rate: number, Age: number, Span: number }
type Basis =
	{ X: number, Z: number, HX: number, HZ: number, V: number, A: number, Spin: number, Stamp: number }
export type View = {
	Agent: Fleet.Agent,
	Key: number,
	Far: BasePart,
	Offset: CFrame,
	Rig: Rig?,
	Alpha: number,
	Goal: number,
	Shown: number,
	Flight: Flight?,
	Rest: CFrame?,
	Frame: CFrame,
	Empty: boolean,
	Charred: boolean,
	Smooth: boolean,
	Loose: boolean,
	Every: number,
	Due: number,
	Still: boolean,
	Bias: CFrame?,
	Fit: number,
	Basis: Basis,
	Mend: Vector3,
}
export type State = {
	Root: Folder,
	Protos: { [number]: Proto },
	Free: { [number]: { BasePart } },
	Templates: { [number]: Model },
	Rigs: { [number]: { Rig } },
	Building: { [number]: boolean },
	Loaded: { [number]: boolean },
	Made: number,
	Views: { [Fleet.Agent]: View },
	Fading: { View },
	Flying: { View },
	Smooth: { View },
	Wanted: { View },
	Gaps: { [View]: number },
	Held: { [number]: number },
	Worn: { [number]: number },
	Parts: { BasePart },
	Frames: { CFrame },
	Ready: boolean,
	Lods: { [number]: boolean },
	Stale: boolean,
	Body: BasePart?,
	Trim: BasePart?,
	Rise: number,
	Clones: number,
	Detail: number,
	Heads: { [number]: Vector3 },
}

local Show = {}
local s = Planet.SurfaceScale
local road = Planet.RenderHeight - 0.15 * s
local hidden = CFrame.new(0, -3000, 0)
local kinds = Config.Kinds
local gravity = 130
local charcoal = Color3.fromRGB(38, 36, 34)

function Show.New(parent: Instance): State
	local root = Instance.new("Folder")
	root.Name = "Traffic"
	root.Parent = parent
	return {
		Root = root,
		Protos = {},
		Free = {},
		Templates = {},
		Rigs = {},
		Building = {},
		Loaded = {},
		Made = 0,
		Views = {},
		Fading = {},
		Flying = {},
		Smooth = {},
		Wanted = {},
		Gaps = {},
		Held = {},
		Worn = {},
		Parts = {},
		Frames = {},
		Ready = false,
		Lods = {},
		Stale = false,
		Body = nil,
		Trim = nil,
		Rise = 0,
		Clones = 0,
		Detail = 0,
		Heads = {},
	}
end

local function forge(state: State, kind: number)
	if state.Building[kind] then
		return
	end
	local template = state.Templates[kind]
	if not template then
		local folder = ReplicatedStorage:FindFirstChild("TrafficModels")
		local found = folder and folder:FindFirstChild(kinds[kind].Model)
		if not found or not found:IsA("Model") or found:GetAttribute("Ready") ~= true then
			return
		end
		template = found
		state.Templates[kind] = found
	end
	state.Building[kind] = true
	task.spawn(function()
		if not state.Loaded[kind] then
			local rigs = ReplicatedStorage:FindFirstChild("Rigs")
			local dummy = rigs and rigs:FindFirstChild("Dummy")
			pcall(function()
				ContentProvider:PreloadAsync(if dummy then { template, dummy } else { template })
			end)
			state.Loaded[kind] = true
		end
		local made = Rigs.Build(state.Root, kind, template)
		state.Building[kind] = nil
		if not state.Root.Parent then
			return
		end
		local stock = state.Rigs[kind]
		if not stock then
			stock = {}
			state.Rigs[kind] = stock
		end
		table.insert(stock, made)
		state.Heads[kind] = made.Head
		state.Made += 1
	end)
end

local function rig(state: State, kind: number): Rig?
	local stock = state.Rigs[kind]
	local ready = stock and table.remove(stock)
	if not ready then
		forge(state, kind)
	end
	return ready
end

local function far(state: State, key: number): BasePart?
	local stock = state.Free[key]
	local part = stock and table.remove(stock)
	if part then
		return part
	end
	local proto = state.Protos[key]
	if not proto or state.Clones <= 0 then
		return nil
	end
	state.Clones -= 1
	local copy = proto.Part:Clone()
	copy.CFrame = hidden
	copy.Parent = state.Root
	return copy
end

local function veil(part: BasePart, alpha: number)
	part.Transparency = alpha
	local trim = part:FindFirstChild("Trim")
	if trim and trim:IsA("BasePart") then
		trim.Transparency = alpha
	end
end

local function plain(source: BasePart, name: string): BasePart
	local copy = source:Clone()
	copy.Name = name
	copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow =
		true, false, false, false, false
	copy.Material = Enum.Material.SmoothPlastic
	copy.Color = Color3.new(1, 1, 1)
	return copy
end

local function adopt(state: State, index: number): boolean
	if state.Lods[index] then
		return true
	end
	local kind = kinds[index]
	local name = `{kind.Model}Lod`
	local folder = ReplicatedStorage:FindFirstChild("TrafficModels")
	local model = folder and folder:FindFirstChild(name)
	local body = model and model:FindFirstChild(`{name}_Body`, true)
	local trim = model and model:FindFirstChild(`{name}_Trim`, true)
	if not model or model:GetAttribute("Ready") ~= true or not body or not trim then
		return false
	end
	if not body:IsA("BasePart") or not trim:IsA("BasePart") then
		return false
	end
	local wheels = Vehicles.Rows[kind.Model].Wheels
	local gap = body.CFrame:ToObjectSpace(trim.CFrame)
	local rest = Vector3.new(0, trim.Size.Y / 2, (wheels[1][2] + wheels[#wheels][2]) / 2)
	local offset = CFrame.new(rest - gap.Position)
	if index == 1 then
		state.Body, state.Trim, state.Rise = plain(body, "LodBody"), plain(trim, "LodTrim"), offset.Y
	end
	for paint, rgb in kind.Paints do
		local key = index * 16 + paint
		local proto = plain(body, `{kind.Name}Lod{paint}`)
		proto.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		local fixed = plain(trim, "Trim")
		fixed.Anchored, fixed.Massless = false, true
		fixed.CFrame = proto.CFrame * gap
		local weld = Instance.new("Weld")
		weld.Part0 = proto
		weld.Part1 = fixed
		weld.C0 = gap
		weld.Parent = fixed
		fixed.Parent = proto
		local old = state.Protos[key]
		state.Protos[key] = { Part = proto, Offset = offset }
		if old then
			old.Part:Destroy()
		end
		local spares = state.Free[key]
		if spares then
			for _, spare in spares do
				spare:Destroy()
			end
		end
		state.Free[key] = {}
	end
	state.Lods[index] = true
	state.Stale = next(state.Views) ~= nil
	return true
end

function Show.Adopt(state: State): boolean
	return adopt(state, 1)
end

function Show.Bake(state: State)
	for index, kind in kinds do
		if adopt(state, index) then
			continue
		end
		for paint, color in kind.Paints do
			local boxes = if kind.Model == "Car"
				then Cast.Sedan(color)
				elseif kind.Model == "Bicycle" then Cast.Bicycle(color)
				else Cast.Scooter(color)
			local part, offset = Cast.Bake(`{kind.Name}{paint}`, boxes)
			state.Protos[index * 16 + paint] = { Part = part, Offset = offset }
			task.wait()
		end
	end
	state.Ready = true
end

local function shift(state: State, part: BasePart, frame: CFrame)
	table.insert(state.Parts, part)
	table.insert(state.Frames, frame)
end

function Show.Pose(agent: Fleet.Agent): CFrame
	return CFrame.lookAlong(Vector3.new(agent.X * s, road, agent.Z * s), Vector3.new(agent.HX, 0, agent.HZ))
end

function Show.Bind(state: State, agent: Fleet.Agent, instant: boolean): View?
	local key = agent.Kind * 16 + agent.Paint
	local part = far(state, key)
	if not part then
		return nil
	end
	local view: View = {
		Agent = agent,
		Key = key,
		Far = part,
		Offset = state.Protos[key].Offset,
		Rig = nil,
		Alpha = if instant then 0 else 1,
		Goal = 0,
		Shown = -1,
		Flight = nil,
		Rest = nil,
		Frame = Show.Pose(agent),
		Empty = false,
		Charred = false,
		Smooth = false,
		Loose = false,
		Every = 0,
		Due = 0,
		Still = false,
		Bias = nil,
		Fit = 0,
		Basis = { X = 0, Z = 0, HX = 0, HZ = 1, V = 0, A = 0, Spin = 0, Stamp = -1 },
		Mend = Vector3.zero,
	}
	state.Views[agent] = view
	if not instant then
		table.insert(state.Fading, view)
	end
	veil(part, view.Alpha)
	view.Shown = view.Alpha
	shift(state, part, view.Frame * view.Offset)
	return view
end

local function renew(state: State, limit: number)
	for _, view in state.Views do
		local proto = state.Protos[view.Key]
		if view.Far.Name == proto.Part.Name then
			continue
		end
		if limit == 0 then
			return
		end
		limit -= 1
		local fresh = proto.Part:Clone()
		veil(fresh, view.Alpha)
		fresh.CFrame = hidden
		fresh.Parent = state.Root
		view.Far:Destroy()
		view.Far, view.Offset, view.Shown = fresh, proto.Offset, view.Alpha
		shift(state, fresh, if view.Rig then hidden else view.Frame * view.Offset)
	end
	state.Stale = false
end

local function strip(state: State, view: View)
	local held = view.Rig
	if not held then
		return
	end
	view.Rig = nil
	state.Detail -= 1
	state.Worn[held.Kind] = (state.Worn[held.Kind] or 1) - 1
	if view.Loose then
		view.Loose = false
		view.Frame = held.Shell.CFrame * held.Lift:Inverse()
		held.Shell.Anchored = true
	end
	Rigs.Calm(held)
	shift(state, held.Shell, hidden)
	local stock = state.Rigs[held.Kind]
	if not stock then
		stock = {}
		state.Rigs[held.Kind] = stock
	end
	table.insert(stock, held)
end

function Show.Release(state: State, view: View)
	strip(state, view)
	shift(state, view.Far, hidden)
	local stock = state.Free[view.Key]
	if not stock then
		stock = {}
		state.Free[view.Key] = stock
	end
	local proto = state.Protos[view.Key]
	if proto and proto.Part.Name == view.Far.Name then
		if view.Charred then
			view.Far.Color = proto.Part.Color
		end
		table.insert(stock, view.Far)
	else
		view.Far:Destroy()
	end
	state.Views[view.Agent] = nil
	for _, list in { state.Fading, state.Flying, state.Smooth } do
		local at = table.find(list, view)
		if at then
			list[at] = list[#list]
			list[#list] = nil
		end
	end
end

function Show.Wake(view: View, velocity: Vector3): boolean
	local held = view.Rig
	if not held or view.Loose or view.Flight or view.Rest then
		return false
	end
	view.Loose = true
	local shell = held.Shell
	shell.CFrame = view.Frame * held.Lift
	shell.Anchored = false
	shell.AssemblyLinearVelocity = velocity
	shell.AssemblyAngularVelocity = Vector3.zero
	return true
end

function Show.Drift(view: View): (CFrame, Vector3, Vector3)
	local held = view.Rig
	if not held or not view.Loose then
		return view.Frame, Vector3.zero, Vector3.zero
	end
	local shell = held.Shell
	return shell.CFrame * held.Lift:Inverse(), shell.AssemblyLinearVelocity, shell.AssemblyAngularVelocity
end

function Show.Calm(view: View)
	local held = view.Rig
	if held and view.Loose then
		view.Loose = false
		view.Frame = held.Shell.CFrame * held.Lift:Inverse()
		held.Shell.Anchored = true
		view.Still, view.Due = false, 0
		local bias = Show.Pose(view.Agent):ToObjectSpace(view.Frame)
		local _, yaw = bias:ToOrientation()
		view.Bias = CFrame.new(bias.X, 0, bias.Z) * CFrame.Angles(0, yaw, 0)
		view.Fit = 1
	end
end

function Show.Park(view: View)
	local held = view.Rig
	if held and view.Loose then
		view.Frame = held.Shell.CFrame * held.Lift:Inverse()
		held.Shell.Anchored = true
		view.Loose = false
		view.Rest = view.Frame
	end
end

function Show.Fade(state: State, view: View, goal: number)
	strip(state, view)
	shift(state, view.Far, view.Frame * view.Offset)
	view.Goal = goal
	if not table.find(state.Fading, view) then
		table.insert(state.Fading, view)
	end
end

function Show.Fling(state: State, view: View, from: Vector3, power: number)
	if view.Flight or view.Rest then
		return
	end
	Show.Calm(view)
	local frame = view.Frame
	local away = (frame.Position - from) * Vector3.new(1, 0, 1)
	local push = (if away.Magnitude > 0.5 then away.Unit else frame.LookVector) * power
	local rise = 30 + power * 0.35
	local span = 2 * rise / gravity
	local turns = if power > 60 then 2 else 1
	view.Flight = {
		Origin = frame,
		Velocity = push + Vector3.yAxis * rise,
		Axis = frame.LookVector,
		Rate = turns * math.pi / span,
		Age = 0,
		Span = span,
	}
	table.insert(state.Flying, view)
end

local function lane(view: View, frame: CFrame, run: number): CFrame
	local bias = view.Bias
	if not bias then
		return frame
	end
	local fit = view.Fit * math.exp(-run / Config.Ram.Rejoin)
	view.Fit = fit
	if fit < 0.02 then
		view.Bias = nil
		return frame
	end
	local _, yaw = bias:ToOrientation()
	local steer = math.atan(bias.X * fit / Config.Ram.Rejoin)
	return frame * CFrame.new(bias.X * fit, 0, bias.Z * fit) * CFrame.Angles(0, yaw * fit + steer, 0)
end

local function place(state: State, view: View, frame: CFrame)
	view.Frame = frame
	local held = view.Rig
	if held then
		shift(state, held.Shell, frame * held.Lift)
	else
		shift(state, view.Far, frame * view.Offset)
	end
end

local function dress(state: State, view: View): boolean
	local agent = view.Agent
	local held = rig(state, agent.Kind)
	if not held then
		return false
	end
	if view.Charred then
		Rigs.Char(held, charcoal)
	else
		Rigs.Paint(held, agent.Paint)
	end
	Rigs.Vacate(held, view.Empty)
	view.Rig = held
	state.Detail += 1
	state.Worn[agent.Kind] = (state.Worn[agent.Kind] or 0) + 1
	shift(state, view.Far, hidden)
	place(state, view, view.Frame)
	return true
end

local function slab(from: number, along: number, half: number, low: number, high: number): (number, number)
	if math.abs(along) < 1e-6 then
		return if math.abs(from) > half then math.huge else low, high
	end
	local enter, leave = (-half - from) / along, (half - from) / along
	if enter > leave then
		enter, leave = leave, enter
	end
	return math.max(low, enter), math.min(high, leave)
end

local riderHalf = Vector3.new(Config.Ram.Rider[1], Config.Ram.Rider[2], Config.Ram.Rider[3])
local riderSlump = Vector3.new(Config.Ram.Slump[1], Config.Ram.Slump[2], Config.Ram.Slump[3])

local function pierce(
	frame: CFrame,
	half: Vector3,
	origin: Vector3,
	direction: Vector3,
	reach: number
): number?
	local from, along = frame:PointToObjectSpace(origin), frame:VectorToObjectSpace(direction)
	local low, high = slab(from.X, along.X, half.X, 0, reach)
	low, high = slab(from.Y, along.Y, half.Y, low, high)
	low, high = slab(from.Z, along.Z, half.Z, low, high)
	return if low <= high then low else nil
end

local function bounds(view: View): (CFrame, Vector3)
	local held = view.Rig
	if held then
		return view.Frame * held.Lift, held.Shell.Size / 2
	end
	return view.Frame * view.Offset, view.Far.Size / 2
end

local function touch(state: State, view: View, origin: Vector3, direction: Vector3, reach: number): number?
	local frame, half = bounds(view)
	local at = pierce(frame, half, origin, direction, reach)
	local kind = view.Agent.Kind
	local head = state.Heads[kind]
	if not kinds[kind].Rider or not head then
		return at
	end
	local body = pierce(view.Frame * CFrame.new(head - riderSlump), riderHalf, origin, direction, reach)
	return if body and at then math.min(body, at) else body or at
end

local function driven(state: State, view: View, origin: Vector3, direction: Vector3, reach: number): boolean
	local kind = view.Agent.Kind
	local seat = state.Heads[kind]
	if kinds[kind].Rider then
		return true
	elseif not seat then
		return false
	end
	local head = view.Frame * seat
	local near = origin + direction * math.clamp((head - origin):Dot(direction), 0, reach)
	return (near - head).Magnitude < Config.Ram.Head
end

function Show.Struck(view: View): boolean
	return view.Loose or view.Flight ~= nil or view.Rest ~= nil or view.Goal ~= 0
end

function Show.Trace(
	state: State,
	origin: Vector3,
	direction: Vector3,
	reach: number
): (View?, boolean, number)
	local best: View? = nil
	local limit = reach
	for _, view in state.Views do
		local offset = view.Frame.Position - origin
		local along = offset:Dot(direction)
		if
			along < -Config.Ram.Girth
			or along > limit + Config.Ram.Girth
			or (offset - direction * along).Magnitude > Config.Ram.Girth
			or Show.Struck(view)
		then
			continue
		end
		local at = touch(state, view, origin, direction, limit)
		if at then
			best, limit = view, at
		end
	end
	return best, best ~= nil and driven(state, best, origin, direction, reach), limit
end

function Show.Char(view: View)
	view.Charred = true
	view.Far.Color = charcoal
	if view.Rig then
		Rigs.Char(view.Rig, charcoal)
	end
end

function Show.Vacate(view: View)
	view.Empty = true
	if view.Rig then
		Rigs.Vacate(view.Rig, true)
	end
end

local function cadence(seen: boolean, keep: boolean, gap: number, near: number, wide: number): number
	if not seen then
		return Config.BlindRate
	elseif keep then
		return Config.RigRate
	end
	return if gap < near then 0 elseif gap < wide then Config.MidRate else Config.FarRate
end

function Show.Detail(
	state: State,
	eye: CFrame,
	lead: Vector3,
	reach: number,
	limit: number,
	near: number,
	wide: number
)
	local wanted, gaps = state.Wanted, state.Gaps
	table.clear(wanted)
	table.clear(gaps)
	local origin, look = eye.Position, eye.LookVector
	local fluid = state.Smooth
	local held = state.Held
	table.clear(fluid)
	table.clear(held)
	for agent, view in state.Views do
		local offset = Vector3.new(agent.X * s, road, agent.Z * s) - origin
		local gap = offset.Magnitude
		local keep = view.Rig ~= nil
		if keep and (view.Loose or view.Rest) and view.Goal == 0 then
			view.Smooth = false
			continue
		end
		local moving = not view.Flight and not view.Rest and view.Goal == 0
		local solid = moving and view.Alpha <= 0
		local seen = moving and (keep or gap < 70 or offset:Dot(look) > gap * 0.45)
		if moving then
			if seen and not view.Smooth then
				view.Still, view.Due = false, 0
			end
			view.Every = cadence(seen, keep, gap, near, wide)
			table.insert(fluid, view)
		end
		view.Smooth = seen
		if solid and gap < reach * (if keep then 1.15 else 1) then
			local rank = math.min(gap, (offset - lead).Magnitude)
			if gap > 45 and offset:Dot(look) < gap * 0.5 then
				rank *= Config.DetailAside
			end
			gaps[view] = if keep then rank * Config.DetailHold else rank
			held[agent.Kind] = (held[agent.Kind] or 0) + 1
			table.insert(wanted, view)
		elseif keep then
			strip(state, view)
			view.Still, view.Due = false, 0
		end
	end
	table.sort(wanted, function(a, b)
		return gaps[a] < gaps[b]
	end)
	for index, view in wanted do
		if index > limit then
			if view.Rig then
				strip(state, view)
				view.Still, view.Due = false, 0
			end
		elseif not view.Rig and dress(state, view) and not view.Smooth then
			view.Smooth, view.Every, view.Still, view.Due = true, 0, false, 0
		end
		local worn = view.Rig
		if worn then
			Rigs.Lights(worn, view.Agent, os.clock())
		end
	end
	for kind in kinds do
		local spare = state.Rigs[kind]
		local ready = if spare then #spare else 0
		local need = math.min(limit, (held[kind] or 0) + 1)
		if ready + (state.Worn[kind] or 0) < need then
			forge(state, kind)
		end
	end
	for index in kinds do
		adopt(state, index)
	end
	if state.Stale then
		renew(state, 4)
	end
end

local function predict(basis: Basis, clock: number): (number, number, number, number)
	local v = basis.V
	local t = math.min(clock - basis.Stamp, 0.2)
	if basis.A < 0 then
		t = math.min(t, v / -basis.A)
	end
	local run, turn = math.max(0, v * t + basis.A * t * t * 0.5), basis.Spin * t
	local hx, hz = basis.HX, basis.HZ
	return basis.X + hx * run, basis.Z + hz * run, hx - hz * turn, hz + hx * turn
end

local function mend(view: View, agent: Fleet.Agent, clock: number, x: number, z: number): Vector3
	local basis = view.Basis
	if basis.Stamp == agent.Stamp then
		return view.Mend
	end
	local gap = Vector3.zero
	if basis.Stamp >= 0 then
		local ox, oz = predict(basis, clock)
		gap = view.Mend + Vector3.new(ox - x, 0, oz - z)
		if gap.Magnitude > Config.Mend.Limit then
			gap = Vector3.zero
		end
	end
	basis.X, basis.Z, basis.HX, basis.HZ = agent.X, agent.Z, agent.HX, agent.HZ
	basis.V, basis.A, basis.Spin, basis.Stamp = agent.V, agent.A, agent.Spin, agent.Stamp
	return gap
end

function Show.Step(state: State, dt: number, clock: number)
	for _, view in state.Smooth do
		local agent = view.Agent
		if clock < view.Due or view.Loose or view.Flight or view.Rest or agent.Mood == Fleet.Gone then
			continue
		end
		view.Due = clock + view.Every
		local v = agent.V
		if v > 0.02 then
			local x, z, hx, hz = predict(agent, clock)
			local held = view.Rig
			local span = math.max(dt, view.Every)
			if held then
				Rigs.Roll(held, agent, span, s)
			end
			view.Still = false
			local offset = mend(view, agent, clock, x, z) * math.exp(-span / Config.Mend.Time)
			view.Mend = offset
			local frame = CFrame.lookAlong(
				Vector3.new((x + offset.X) * s, road, (z + offset.Z) * s),
				Vector3.new(hx, 0, hz)
			)
			place(state, view, lane(view, frame, v * span * s))
		elseif not view.Still then
			view.Still = true
			view.Mend = Vector3.zero
			place(state, view, lane(view, Show.Pose(agent), 0))
		end
	end
	local flying = state.Flying
	for index = #flying, 1, -1 do
		local view = flying[index]
		local flight = view.Flight :: Flight
		flight.Age += dt
		local t = math.min(flight.Age, flight.Span)
		local at = flight.Origin.Position + flight.Velocity * t - Vector3.yAxis * (gravity / 2 * t * t)
		local frame = CFrame.new(at)
			* CFrame.fromAxisAngle(flight.Axis, flight.Rate * t)
			* flight.Origin.Rotation
		if flight.Age >= flight.Span then
			local turned = math.round(flight.Rate * flight.Span / math.pi) % 2 == 1
			frame = CFrame.new(at.X, road + (if turned then 5.4 else 0), at.Z)
				* CFrame.fromAxisAngle(flight.Axis, if turned then math.pi else 0)
				* flight.Origin.Rotation
			view.Flight, view.Rest = nil, frame
			flying[index] = flying[#flying]
			flying[#flying] = nil
		end
		place(state, view, frame)
	end
	local fading = state.Fading
	local step = dt / Config.Fade
	for index = #fading, 1, -1 do
		local view = fading[index]
		view.Alpha += math.clamp(view.Goal - view.Alpha, -step, step)
		if math.abs(view.Alpha - view.Shown) > 0.06 or view.Alpha == view.Goal then
			view.Shown = view.Alpha
			veil(view.Far, view.Alpha)
		end
		if view.Alpha == view.Goal then
			fading[index] = fading[#fading]
			fading[#fading] = nil
		end
	end
	if #state.Parts > 0 then
		workspace:BulkMoveTo(state.Parts, state.Frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(state.Parts)
		table.clear(state.Frames)
	end
end

function Show.Count(state: State): (number, number, number)
	local count = 0
	for _ in state.Views do
		count += 1
	end
	return count, state.Detail, state.Made
end

function Show.Destroy(state: State)
	state.Root:Destroy()
	for _, proto in state.Protos do
		proto.Part:Destroy()
	end
end

return Show
