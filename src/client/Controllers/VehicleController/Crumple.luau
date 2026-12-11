--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Config.Crumple)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)
local Pace = require(script.Parent.Parent.FlightController.Pace)
local CrumpleFx = require(script.Parent.CrumpleFx)
local CrumpleHang = require(script.Parent.CrumpleHang)
local CrumpleMesh = require(script.Parent.CrumpleMesh)

type Dent = Crumple.Dent

type Panel = {
	Part: MeshPart,
	Key: string,
	Rest: CFrame,
	Low: Vector3,
	High: Vector3,
	Linked: CrumpleMesh.Linked?,
}

type Guess = { Dent: Dent, At: number }

type Car = {
	Model: Model,
	Frame: BasePart,
	Bend: boolean,
	Dents: { Dent },
	Served: { Dent },
	Guesses: { Guess },
	Active: Guess?,
	Span: number,
	Jolt: Crumple.Jolt,
	Velocity: Vector3?,
	Spin: Vector3?,
	Crash: number?,
	Give: number,
	Cell: Crumple.Cell?,
	Panels: { Panel },
	Hinges: { CrumpleHang.Hinge },
	Full: boolean,
	Dirty: boolean,
	Failed: boolean,
	Connection: RBXScriptConnection,
}

local CrumpleController = {}

local cars: { [Model]: Car } = {}
local queue: { Car } = {}
local easing: { [CrumpleMesh.Linked]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local hooks: CrumpleFx.Hooks? = nil
local clock, working, failures, pausedUntil, slice = 0, false, 0, 0, 0
local disabled, due = false, false
local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Include

local function rigid(name: string): boolean
	for _, prefix in Config.Rigid do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function frameOf(model: Model): BasePart?
	local found = model.PrimaryPart or model:FindFirstChild("Body", true)
	return if found and found:IsA("BasePart") then found else nil
end

local function panelsOf(model: Model, frame: BasePart): { Panel }
	local panels = {}
	for _, item in model:GetDescendants() do
		if not item:IsA("MeshPart") or item == frame or rigid(item.Name) then
			continue
		end
		local key = item.MeshContent.Uri
		if not key or key == "" then
			continue
		end
		local rest = frame.CFrame:ToObjectSpace(item.CFrame)
		local low, high = CrumpleHang.Bounds(rest, item.Size)
		table.insert(panels, { Part = item, Key = key, Rest = rest, Low = low, High = high })
	end
	return panels
end

local function cellOf(model: Model, frame: BasePart): Crumple.Cell?
	local seats = {}
	for _, item in model:GetChildren() do
		if item:IsA("Seat") or item:IsA("VehicleSeat") then
			table.insert(seats, frame.CFrame:PointToObjectSpace(item.Position))
		end
	end
	return Crumple.Cell(seats)
end

local function release(car: Car)
	for _, panel in car.Panels do
		local linked = panel.Linked
		if linked then
			panel.Linked = nil
			easing[linked] = nil
			CrumpleMesh.Restore(panel.Part, panel.Key, linked)
		end
	end
	car.Full = false
end

local function clear(car: Car)
	release(car)
	CrumpleHang.Clear(car.Hinges)
	car.Dents = {}
	car.Guesses = {}
	car.Active = nil
end

local function eye(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function apply(car: Car, fx: boolean, span: number)
	car.Span = span
	local dents = table.clone(car.Served)
	for _, guess in car.Guesses do
		Crumple.Add(dents, guess.Dent)
	end
	local active = hooks
	if fx and active then
		CrumpleFx.Play(active, car.Model, car.Frame, car.Dents, dents, eye())
	end
	car.Dents = dents
	car.Dirty = true
	due = true
	CrumpleHang.Apply(car.Hinges, dents, car.Frame)
end

local function covered(served: { Dent }, guess: Dent): boolean
	for _, dent in served do
		if
			(dent.Point - guess.Point).Magnitude < math.max(dent.Radius, guess.Radius)
			and dent.Push:Dot(guess.Push) > 0
		then
			return true
		end
	end
	return false
end

local function changed(car: Car, initial: boolean)
	local text = car.Model:GetAttribute(Config.Attribute)
	local served = Crumple.Decode(if type(text) == "string" then text else nil)
	car.Served = served
	if #served == 0 then
		clear(car)
		due = true
		return
	end
	local confirmed = false
	for index = #car.Guesses, 1, -1 do
		if covered(served, car.Guesses[index].Dent) then
			table.remove(car.Guesses, index)
			confirmed = true
		end
	end
	apply(car, not initial, if confirmed then Config.Settle else Config.Ease)
end

local function guess(car: Car, now: number)
	local frame = car.Frame
	local crash = car.Crash
	if not crash or frame.Anchored or frame.ReceiveAge ~= 0 then
		car.Velocity, car.Spin = nil, nil
		return
	end
	local velocity, spin = frame.AssemblyLinearVelocity, frame.AssemblyAngularVelocity
	local before, spun = car.Velocity, car.Spin
	car.Velocity, car.Spin = velocity, spin
	if not before or not spun then
		return
	end
	local change, twist, final = Crumple.Jolt(car.Jolt, before, velocity, spun, spin, crash, now)
	local active = car.Active
	local settled = final or (velocity - before).Magnitude < crash * Config.Threshold
	if not change or not twist or not settled or active and not final then
		return
	end
	if final then
		car.Active = nil
	end
	local cframe = frame.CFrame
	local model = car.Model
	local dent = Crumple.Impact(
		car.Jolt,
		model,
		cframe,
		cframe:VectorToObjectSpace(change),
		cframe:VectorToObjectSpace(twist),
		crash,
		car.Give
	)
	if dent then
		dent.Point = Crumple.Snap(model, cframe, dent.Point, dent.Push, cast)
	end
	if active then
		local index = table.find(car.Guesses, active)
		if index and dent then
			active.Dent = dent
		elseif index then
			table.remove(car.Guesses, index)
		end
		apply(car, false, Config.Settle)
	elseif dent then
		local made = { Dent = dent, At = now }
		table.insert(car.Guesses, made)
		car.Active = if final then nil else made
		apply(car, true, Config.Ease)
	end
end

local function expire(car: Car, now: number)
	local guesses = car.Guesses
	if #guesses == 0 or now - guesses[1].At < Config.Expire then
		return
	end
	for index = #guesses, 1, -1 do
		if now - guesses[index].At >= Config.Expire then
			table.remove(guesses, index)
		end
	end
	if #car.Served == 0 and #guesses == 0 then
		clear(car)
		due = true
	else
		apply(car, false, Config.Settle)
	end
end

local function valid(car: Car): boolean
	return cars[car.Model] == car and car.Full and car.Model.Parent ~= nil
end

local function failed(car: Car, budget: boolean)
	if budget then
		pausedUntil = os.clock() + Config.Retry
	elseif not car.Failed then
		car.Failed = true
		failures += 1
		disabled = failures >= 3
	end
	release(car)
end

local function link(car: Car, panel: Panel): boolean
	local linked, budget = CrumpleMesh.Link(panel.Part, panel.Key)
	if not valid(car) then
		if linked then
			CrumpleMesh.Restore(panel.Part, panel.Key, linked)
		end
		return false
	end
	if not linked then
		failed(car, budget)
		return false
	end
	failures = 0
	panel.Linked = linked
	return true
end

local function breathe()
	if os.clock() - slice > Config.Budget then
		task.wait()
		slice = os.clock()
	end
end

local function linkAll(car: Car, missing: { Panel }): boolean
	local pending = #missing
	for _, panel in missing do
		task.spawn(function()
			link(car, panel)
			pending -= 1
		end)
		breathe()
	end
	while pending > 0 do
		task.wait()
	end
	slice = os.clock()
	return valid(car)
end

local function holds(list: { Dent }, dent: Dent): boolean
	for _, other in list do
		if
			other == dent
			or other.Kind == dent.Kind
				and other.Radius == dent.Radius
				and other.Point == dent.Point
				and other.Push == dent.Push
		then
			return true
		end
	end
	return false
end

local function differ(old: { Dent }, new: { Dent }): { Dent }
	local out = {}
	for _, dent in new do
		if not holds(old, dent) then
			table.insert(out, dent)
		end
	end
	for _, dent in old do
		if not holds(new, dent) then
			table.insert(out, dent)
		end
	end
	return out
end

local function gap(changes: { Dent }, panel: Panel): number
	local best = math.huge
	for _, dent in changes do
		best = math.min(best, (dent.Point:Max(panel.Low):Min(panel.High) - dent.Point).Magnitude)
	end
	return best
end

local function shape(car: Car)
	local owned = hooks ~= nil and hooks.Current() == car.Model
	local missing: { Panel } = {}
	for _, panel in car.Panels do
		local shown = panel.Part.Parent ~= nil and panel.Part.Transparency < 1
		if shown and not panel.Linked and (owned or #Crumple.Near(car.Dents, panel.Low, panel.High) > 0) then
			table.insert(missing, panel)
		end
	end
	if #missing > 0 and not linkAll(car, missing) then
		return
	end
	local jobs: { { Panel: Panel, Near: { Dent }, Changes: { Dent }, Gap: number } } = {}
	for _, panel in car.Panels do
		local linked = panel.Linked
		if linked and not linked.Shed then
			local near = Crumple.Near(car.Dents, panel.Low, panel.High)
			local changes = differ(linked.Applied, near)
			if #changes > 0 then
				table.insert(
					jobs,
					{ Panel = panel, Near = near, Changes = changes, Gap = gap(changes, panel) }
				)
			end
		end
	end
	table.sort(jobs, function(a, b)
		return a.Gap < b.Gap
	end)
	for _, entry in jobs do
		local panel = entry.Panel
		local linked = panel.Linked
		if
			linked
			and CrumpleMesh.Aim(
				linked,
				panel.Rest,
				entry.Near,
				entry.Changes,
				car.Cell,
				car.Span,
				function(): boolean
					breathe()
					return valid(car) and panel.Linked == linked
				end
			)
			and #linked.Moving > 0
		then
			easing[linked] = true
		end
		breathe()
		if not valid(car) then
			return
		end
	end
end

local function work()
	slice = os.clock()
	while #queue > 0 do
		local car = table.remove(queue, 1) :: Car
		if valid(car) and car.Dirty then
			car.Dirty = false
			shape(car)
		end
	end
	working = false
end

local function schedule()
	local slots = if disabled or os.clock() < pausedUntil then 0 else Config.Slots[Pace.Tier()] or 0
	local from = eye()
	local current = hooks and hooks.Current()
	local ranked: { { Car: Car, Distance: number } } = {}
	for _, car in cars do
		local owned = car.Model == current
		if (#car.Dents > 0 or owned) and not car.Bend and not car.Failed then
			local distance = if owned then 0 else (car.Frame.Position - from).Magnitude
			table.insert(ranked, { Car = car, Distance = distance })
		elseif car.Full then
			release(car)
		end
	end
	table.sort(ranked, function(a, b)
		return a.Distance < b.Distance
	end)
	for index, entry in ranked do
		local car = entry.Car
		local reach = if car.Full then Config.Keep else Config.Range
		local wanted = index <= slots and entry.Distance <= reach
		if wanted and not car.Full then
			car.Full, car.Dirty = true, true
		elseif not wanted and car.Full then
			release(car)
		end
		if car.Full and car.Dirty and not table.find(queue, car) then
			table.insert(queue, car)
		end
	end
	if not working and #queue > 0 then
		working = true
		task.spawn(work)
	end
	CrumpleMesh.Sweep(os.clock())
end

local function track(model: Instance)
	if not model:IsA("Model") or cars[model] then
		return
	end
	local frame = frameOf(model)
	if not frame then
		return
	end
	local kind = model:GetAttribute("Kind")
	local name = if type(kind) == "string" then kind else model.Name
	local row = Vehicles.Rows[name]
	local car: Car = {
		Model = model,
		Frame = frame,
		Bend = Config.Bend[name] == true,
		Dents = {},
		Served = {},
		Guesses = {},
		Span = Config.Ease,
		Jolt = { Since = 0 },
		Crash = row and row.CrashSpeed,
		Give = Config.Give[name] or 1,
		Cell = cellOf(model, frame),
		Panels = {},
		Hinges = CrumpleHang.Find(model, frame),
		Full = false,
		Dirty = false,
		Failed = false,
		Connection = model:GetAttributeChangedSignal(Config.Attribute):Connect(function()
			local current = cars[model]
			if current then
				changed(current, false)
			end
		end),
	}
	if not car.Bend then
		car.Panels = panelsOf(model, frame)
	end
	cars[model] = car
	changed(car, true)
end

local function untrack(instance: Instance)
	local model = instance :: Model
	local car = cars[model]
	if not car then
		return
	end
	cars[model] = nil
	car.Connection:Disconnect()
	clear(car)
	local index = table.find(queue, car)
	if index then
		table.remove(queue, index)
	end
end

local function ease(now: number)
	local started = os.clock()
	for linked in easing do
		if not CrumpleMesh.Step(linked, now) then
			easing[linked] = nil
		end
		if os.clock() - started > Config.Budget then
			return
		end
	end
end

local function step(dt: number)
	debug.profilebegin("Sandbox Vehicles Crumple")
	local now = os.clock()
	for _, car in cars do
		guess(car, now)
		expire(car, now)
	end
	clock += dt
	if due or clock >= Config.Tick then
		clock, due = 0, false
		schedule()
	end
	ease(now)
	debug.profileend()
end

function CrumpleController.Start(given: CrumpleFx.Hooks)
	hooks = given
	table.insert(connections, CollectionService:GetInstanceAddedSignal(Config.Tag):Connect(track))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(Config.Tag):Connect(untrack))
	table.insert(connections, RunService.Heartbeat:Connect(step))
	for _, model in CollectionService:GetTagged(Config.Tag) do
		track(model)
	end
end

function CrumpleController.Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for model in table.clone(cars) do
		untrack(model)
	end
	table.clear(queue)
	CrumpleMesh.Sweep(math.huge)
	hooks = nil
end

return CrumpleController
