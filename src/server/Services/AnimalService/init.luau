--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Animals = require(ReplicatedStorage.Config.Animals)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local ModelLibrary = require(script.Parent.Parent.Utils.ModelLibrary)
local Act = require(script.Act)
local Hold = require(script.Hold)
local Pens = require(script.Pens)
local Senses = require(script.Senses)
local Strike = require(script.Strike)
local Types = require(script.Types)

type Animal = Types.Animal
type Pen = Types.Pen

local brains: { [string]: any } = {
	Shark = require(script.Brains.Shark),
	Croc = require(script.Brains.Croc),
	Bear = require(script.Brains.Bear),
	Spider = require(script.Brains.Spider),
	Snake = require(script.Brains.Snake),
	Rex = require(script.Brains.Rex),
	Gorilla = require(script.Brains.Gorilla),
	Bull = require(script.Brains.Bull),
	Dog = require(script.Brains.Dog),
	Hound = require(script.Brains.Dog),
	Bees = require(script.Brains.Bees),
	Cat = require(script.Brains.Pet),
	Pup = require(script.Brains.Pet),
}

local AnimalService = { Name = "AnimalService" }
local context: Types.Context = {
	Services = {},
	Animals = {},
	Pens = {},
	Prey = {},
	Walkers = {},
	Held = setmetatable({}, { __mode = "k" }) :: any,
	Random = Random.new(),
	Now = 0,
	Folder = nil :: any,
	Overlap = OverlapParams.new(),
	Combos = {},
	Opted = {},
	Downs = {},
	Feeders = setmetatable({}, { __mode = "k" }) :: any,
	Ray = RaycastParams.new(),
	HeadlineAt = 0,
}
local connections: { RBXScriptConnection } = {}
local signals: { any } = {}
local torsos: { [Model]: BasePart } = setmetatable({}, { __mode = "k" }) :: any
local commandLimit = RateLimit.new(8, 1)
local nextId = 0
local alive = false
local clock = 0
local preyAt, sightAt, wakeAt, phobiaAt = 0, 0, 0, 0
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local maxAnimals = 48
local anyAwake = false

local function anchorFor(kind: string, spec: Animals.Kind, pen: Pen): Part
	local part = Instance.new("Part")
	part.Name = kind
	local collider = spec.Collider
	part.Size = if collider then collider * spec.Scale else Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CollisionGroup = "Animals"
	part:SetAttribute("Kind", kind)
	part:SetAttribute("Home", pen.Home)
	part:SetAttribute("Floor", pen.Floor)
	part:SetAttribute("Top", pen.Top)
	part:SetAttribute("PenFrame", pen.CFrame)
	part:SetAttribute("PenSize", pen.Size)
	if pen.Web then
		part:SetAttribute("Web", pen.Web)
	end
	part:SetAttribute("Victim", 0)
	return part
end

local function spawn(kind: string, pen: Pen, at: Vector3?): Animal?
	local spec = Animals.Kinds[kind]
	local brain = brains[kind]
	if not spec or not brain or #context.Animals >= maxAnimals then
		return nil
	end
	nextId += 1
	local position = at or Act.Spot(context, { Pen = pen } :: any, nil, 6)
	local animal: Animal = {
		Id = nextId,
		Kind = kind,
		Spec = spec,
		Pen = pen,
		Anchor = anchorFor(kind, spec, pen),
		Position = Vector3.new(position.X, pen.Floor, position.Z),
		Yaw = context.Random:NextNumber(-math.pi, math.pi),
		Speed = 0,
		State = "",
		Act = "",
		Since = context.Now,
		Until = math.huge,
		Step = 0,
		Next = 0,
		Target = nil,
		Player = nil,
		Goal = nil,
		Look = nil,
		Hold = nil,
		Owner = nil,
		Skip = setmetatable({}, { __mode = "k" }) :: any,
		Cooldowns = setmetatable({}, { __mode = "k" }) :: any,
		Streak = 0,
		Last = "",
		Errors = 0,
		Resets = 0,
		Sent = CFrame.identity,
		Leaving = false,
		Behaviour = nil,
		Data = {},
	}
	animal.Anchor:SetAttribute("Id", animal.Id)
	if brain.Start then
		brain.Start(context, animal)
	end
	animal.Anchor.CFrame = Act.Root(animal) * CFrame.new(spec.ColliderAt * spec.Scale)
	animal.Sent = animal.Anchor.CFrame
	animal.Anchor.Parent = context.Folder
	table.insert(context.Animals, animal)
	table.insert(pen.Animals, animal)
	return animal
end

local function retire(animal: Animal)
	if animal.Leaving then
		return
	end
	animal.Leaving = true
	local brain = brains[animal.Kind]
	if animal.Hold then
		Hold.Release(context, animal, nil)
	end
	Hold.Drop(context, animal)
	if brain and brain.Stop then
		brain.Stop(context, animal)
	end
	animal.Anchor:SetAttribute("Leaving", true)
	local index = table.find(context.Animals, animal)
	if index then
		table.remove(context.Animals, index)
	end
	local list = animal.Pen.Animals
	local at = table.find(list, animal)
	if at then
		table.remove(list, at)
	end
	task.delay(Animals.Fade, function()
		animal.Anchor:Destroy()
	end)
end

local function addPen(pen: Pen, count: number)
	table.insert(context.Pens, pen)
	for _ = 1, count do
		spawn(pen.Kind, pen, nil)
	end
end

local function hasPen(name: string): boolean
	for _, pen in context.Pens do
		if pen.Name == name then
			return true
		end
	end
	return false
end

local function spots(): { [string]: { CFrame } }
	local playground = context.Services.PlaygroundService
	local found: { [string]: { CFrame } } = {}
	if playground and playground.Spots then
		for _, kind in { "Web", "Den", "Kennel", "KennelGate", "KennelNap", "Seat", "Watch", "Wander" } do
			found[kind] = playground:Spots(kind)
		end
	end
	return found
end

local function discover(): number
	local playground = context.Services.PlaygroundService
	if not playground or not playground.Areas then
		return 0
	end
	local added = 0
	local found = spots()
	for _, area in playground:Areas("Animal") do
		local plan = Pens.Plan(area.Name)
		if plan and not hasPen(area.Name) then
			addPen(Pens.Box(area.Name, plan, area.CFrame, area.Size, found), plan.Count)
			added += 1
		end
	end
	return added
end

local function fallbacks()
	local found = spots()
	local wander: { CFrame } = found.Wander or {}
	local wanted: { { Name: string, Radius: number } } =
		{ { Name = "Bear", Radius = 24 }, { Name = "Bull", Radius = 22 } }
	if not hasPen("Pen") and not hasPen("Gorilla") then
		table.insert(wanted, { Name = "Gorilla", Radius = 16 })
	end
	for _, entry in wanted do
		if hasPen(entry.Name) then
			continue
		end
		local spot = Pens.Spare(context.Pens, wander, entry.Radius + 10)
		if spot then
			addPen(Pens.Circle(entry.Name, entry.Name, spot, entry.Radius), 1)
		end
	end
end

local function petPen()
	local spawnAt = Site.Spawn().Position
	local home = Vector3.new(spawnAt.X + 24, Site.Floor, spawnAt.Z + 30)
	local radius = Animals.Pets.Home * 3
	local pen = Pens.Circle("Pets", "Cat", home, radius)
	local perches = {}
	local found = spots()
	for _, kind in { "Seat", "Watch" } do
		local list: { CFrame } = found[kind] or {}
		for _, spot in list do
			if (spot.Position - home).Magnitude < radius then
				table.insert(perches, spot.Position + Vector3.new(0, 0.2, 0))
			end
		end
	end
	table.insert(context.Pens, pen)
	for _, kind in { "Cat", "Pup" } do
		local pet = spawn(
			kind,
			pen,
			home + Vector3.new(context.Random:NextNumber(-6, 6), 0, context.Random:NextNumber(-6, 6))
		)
		if pet then
			pet.Data.Perches = perches
		end
	end
end

local function setup()
	local deadline = os.clock() + 180
	local quiet = 0
	local settled = false
	while alive and os.clock() < deadline do
		Hold.Groups()
		local added = discover()
		quiet = if added > 0 then 0 else quiet + 1
		if not settled and (quiet >= 15 or os.clock() > deadline - 120) then
			settled = true
			fallbacks()
			petPen()
		end
		task.wait(2)
	end
end

local function refreshPrey()
	local npcs = context.Services.NpcService
	local list = context.Prey
	local count = 0
	if npcs then
		for _, model in npcs:Each() do
			if model:GetAttribute("Alive") == false or model:GetAttribute("Gibbed") then
				continue
			end
			local busy = model:GetAttribute("Busy")
			if busy and busy ~= "Hazard" and not context.Held[model] then
				continue
			end
			local torso = torsos[model]
			if not torso or torso.Parent ~= model then
				local found = model:FindFirstChild("UpperTorso")
				if not found or not found:IsA("BasePart") then
					continue
				end
				torso = found
				torsos[model] = found
			end
			local part = torso :: BasePart
			count += 1
			local entry = list[count]
			if not entry then
				entry = {
					Model = model,
					Torso = part,
					Position = part.Position,
					Velocity = Vector3.zero,
					Id = 0,
					Down = false,
				}
				list[count] = entry
			end
			local mode = model:GetAttribute("Mode")
			entry.Model, entry.Torso, entry.Position = model, part, part.Position
			entry.Velocity = part.AssemblyLinearVelocity
			entry.Id = model:GetAttribute("Npc") or 0
			entry.Down = mode == "Down" or mode == "Dead" or mode == "Held"
		end
	end
	for index = #list, count + 1, -1 do
		list[index] = nil
	end
	for _, pen in context.Pens do
		local inside = pen.Inside
		for _, prey in list do
			local now = Act.Inside(pen, prey.Position, 1)
			if now and not inside[prey.Model] then
				for _, animal in pen.Animals do
					animal.Skip[prey.Model] = nil
				end
				if pen.Awake then
					local loud = math.clamp(prey.Velocity.Magnitude / 40, 0.4, 1.2)
					Senses.Push("Land", prey.Position, loud, prey.Torso, nil)
				end
			end
			if now then
				inside[prey.Model] = true
			else
				inside[prey.Model] = nil
			end
		end
	end
	local combat = context.Services.CombatService
	if combat then
		for _, player in Players:GetPlayers() do
			local fighter = combat:Fighter(player)
			local grabbed = fighter and fighter.Grabbed
			if grabbed then
				context.Feeders[grabbed] = player
			end
		end
	end
end

local function wake()
	local roots: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			table.insert(roots, root.Position)
		end
	end
	local pens = context.Pens
	anyAwake = false
	for index = #pens, 1, -1 do
		local pen = pens[index]
		local awake = false
		for _, position in roots do
			if (position - pen.Center).Magnitude < Animals.WakeRange then
				awake = true
				break
			end
		end
		pen.Awake = awake
		anyAwake = anyAwake or awake
		if pen.Expires and context.Now >= pen.Expires then
			for _, animal in table.clone(pen.Animals) do
				retire(animal)
			end
			table.remove(pens, index)
		end
	end
end

local function swap(pen: Pen, kind: string)
	for _, animal in pen.Animals do
		if animal.Hold then
			return
		end
	end
	pen.Swapping = true
	for _, animal in table.clone(pen.Animals) do
		retire(animal)
	end
	pen.Kind = kind
	task.delay(Animals.Fade, function()
		pen.Swapping = false
		if alive then
			spawn(kind, pen, nil)
		end
	end)
end

local function phobias()
	for _, pen in context.Pens do
		local alt, phobia = pen.Alt, pen.Phobia
		if not alt or not phobia or pen.Swapping then
			continue
		end
		local afraid = false
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character.PrimaryPart
			if root and (root.Position - pen.Center).Magnitude < Animals.PhobiaRange then
				if Strike.Setting(context, player, phobia) then
					afraid = true
					break
				end
			end
		end
		local want = if afraid then alt else pen.Base
		if want ~= pen.Kind then
			swap(pen, want)
		end
	end
end

local function clamp(animal: Animal)
	if animal.Data.Free then
		local offset = Site.Local(animal.Position)
		local half = Site.Size / 2 - Vector2.new(4, 4)
		local x = math.clamp(offset.X, -half.X, half.X)
		local z = math.clamp(offset.Z, -half.Y, half.Y)
		animal.Position = Vector3.new(Site.Center.X + x, animal.Position.Y, Site.Center.Z + z)
		return
	end
	local collider = animal.Spec.Collider
	local inset = if collider then math.min(collider.Z, collider.X * 2) * 0.35 * animal.Spec.Scale else 1.5
	Act.Clamp(animal, inset)
end

local function think(animal: Animal, dt: number)
	local brain = brains[animal.Kind]
	if animal.Data.Frozen or not brain then
		return
	end
	local hold = animal.Hold
	if hold and hold.Freed then
		Hold.Rescue(context, animal)
		if brain.Release then
			brain.Release(context, animal, true)
		end
	elseif hold and not hold.Model.Parent then
		Hold.Release(context, animal, nil)
		if brain.Release then
			brain.Release(context, animal, false)
		end
	end
	local ok, problem = pcall(Senses.Think :: any, animal, brain, dt)
	if ok then
		animal.Errors = 0
	else
		animal.Errors += 1
		if animal.Errors == 1 then
			warn(`[AnimalService] {animal.Kind} {animal.Id}: {problem}`)
		end
		if animal.Errors >= 3 then
			animal.Errors = 0
			animal.Resets += 1
			animal.Data.React = nil
			Hold.Release(context, animal, nil)
			animal.Position = animal.Pen.Home
			if animal.Resets >= 5 then
				animal.Data.Frozen = true
			elseif brain.Start then
				pcall(brain.Start, context, animal)
			end
		end
	end
	clamp(animal)
	Hold.Place(animal)
end

local function commit(animal: Animal)
	local spec = animal.Spec
	local frame = Act.Root(animal) * CFrame.new(spec.ColliderAt * spec.Scale)
	local sent = animal.Sent
	if
		(frame.Position - sent.Position).Magnitude > 0.03
		or frame.LookVector:Dot(sent.LookVector) < 0.99999
	then
		animal.Sent = frame
		table.insert(moveParts, animal.Anchor)
		table.insert(moveFrames, frame)
	end
end

local function step(dt: number)
	clock += dt
	if clock < Animals.Tick then
		for _, animal in context.Animals do
			if animal.Hold and animal.Speed ~= 0 then
				Hold.Place(animal, clock)
			end
		end
		return
	end
	local elapsed = math.min(clock, 0.25)
	clock = 0
	debug.profilebegin("Sandbox Animals Step")
	context.Now = os.clock()
	if context.Now >= wakeAt then
		wakeAt = context.Now + Animals.SleepCheck
		wake()
	end
	local busy = anyAwake or next(context.Held) ~= nil
	if busy and context.Now >= preyAt then
		preyAt = context.Now + Animals.ThinkEvery
		refreshPrey()
	end
	if busy and context.Now >= sightAt then
		sightAt = context.Now + Animals.SightEvery
		Strike.Collect(context)
	end
	if context.Now >= phobiaAt then
		phobiaAt = context.Now + Animals.PhobiaEvery
		phobias()
	end
	if anyAwake then
		Senses.Step()
	end
	Senses.Muted = true
	for _, animal in context.Animals do
		if animal.Pen.Awake or animal.Hold or animal.Data.Free then
			think(animal, elapsed)
			commit(animal)
		end
	end
	Senses.Muted = false
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
	debug.profileend()
end

local function find(anchor: Instance): Animal?
	for _, animal in context.Animals do
		if animal.Anchor == anchor then
			return animal
		end
	end
	return nil
end

local function command(player: Player, anchor: Instance, key: number, target: Instance)
	if not commandLimit:Allow(player) or typeof(anchor) ~= "Instance" or typeof(key) ~= "number" then
		return
	end
	local animal = find(anchor)
	if not animal or animal.Leaving then
		return
	end
	context.Now = os.clock()
	local commands = Animals.Commands
	if animal.Spec.Pet then
		animal.Data.Bond = player
		brains[animal.Kind].Command(context, animal, player, key)
		return
	end
	if animal.Kind ~= "Dog" or animal.Owner ~= player then
		return
	end
	if key == commands.Recall then
		brains.Dog.Send(context, animal, nil)
	elseif key == commands.Send and typeof(target) == "Instance" then
		local model = context.Services.NpcService:Find(target)
		local character = player.Character
		local root = character and character.PrimaryPart
		if
			model
			and root
			and (root.Position - model:GetPivot().Position).Magnitude < animal.Spec.Numbers.Range
		then
			brains.Dog.Send(context, animal, model)
		end
	end
end

local function whistle(player: Player)
	context.Now = os.clock()
	for _, animal in context.Animals do
		if animal.Kind == "Dog" and not animal.Leaving then
			brains.Dog.Whistle(context, animal, player)
		end
	end
end

function AnimalService.KennelGateNeeded(_self: any): boolean
	for _, animal in context.Animals do
		if animal.Pen.Name == "Dog" and animal.Kind == "Dog" and animal.Data.Free and not animal.Leaving then
			return true
		end
	end
	return false
end

local function gate(_player: Player?, _model: Instance?)
	for _, pen in context.Pens do
		if pen.Base == "Rex" then
			pen.Open = true
			task.delay(120, function()
				pen.Open = false
			end)
		end
	end
end

function AnimalService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
end

function AnimalService.Start(_self: any)
	alive = true
	Hold.Groups()
	context.Folder = Folders.Get("Animals")
	context.Overlap.FilterType = Enum.RaycastFilterType.Include
	context.Overlap.FilterDescendantsInstances = { Folders.Get("Playground") }
	context.Overlap.MaxParts = 24
	context.Ray.FilterType = Enum.RaycastFilterType.Exclude
	context.Ray.FilterDescendantsInstances = { context.Folder, Folders.Get("Npcs") }
	table.insert(connections, RunService.Heartbeat:Connect(step))
	table.insert(signals, Packets.AnimalCommand.OnServerEvent:Connect(command))
	for _, connection in Senses.Start(context) do
		table.insert(signals, connection)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			commandLimit:Remove(player)
			Strike.Forget(context, player)
			Senses.Forget(player)
		end)
	)
	local playground = context.Services.PlaygroundService
	if playground then
		if playground.Kennel then
			table.insert(signals, playground.Kennel:Connect(whistle))
		end
		if playground.Gate then
			table.insert(signals, playground.Gate:Connect(gate))
		end
	end
	task.spawn(function()
		ModelLibrary.Replicate("Animals", "AnimalModels")
	end)
	task.spawn(setup)
end

function AnimalService.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in signals do
		connection:Disconnect()
	end
	table.clear(signals)
	for _, animal in table.clone(context.Animals) do
		retire(animal)
	end
	table.clear(context.Pens)
end

function AnimalService.Pen(_self: any, kind: string, cframe: CFrame, size: Vector3, count: number?): boolean
	local plan = Pens.Plan(kind)
	if not plan or hasPen(kind) then
		return false
	end
	addPen(Pens.Box(kind, plan, cframe, size, spots()), count or plan.Count)
	return true
end

function AnimalService.Summon(
	_self: any,
	kind: string,
	cframe: CFrame,
	seconds: number,
	radius: number?
): Instance?
	if not Animals.Kinds[kind] then
		return nil
	end
	context.Now = os.clock()
	local pen = Pens.Circle("Summon", kind, cframe.Position, radius or 40)
	pen.Expires = context.Now + math.clamp(seconds, 1, 600)
	table.insert(context.Pens, pen)
	local animal = spawn(kind, pen, cframe.Position)
	if not animal then
		local index = table.find(context.Pens, pen)
		if index then
			table.remove(context.Pens, index)
		end
		return nil
	end
	local look = cframe.LookVector
	animal.Yaw = math.atan2(-look.X, -look.Z)
	return animal.Anchor
end

function AnimalService.Dismiss(_self: any, anchor: Instance)
	local animal = find(anchor)
	if animal then
		retire(animal)
	end
end

function AnimalService.Holding(_self: any, model: Model): boolean
	return context.Held[model] ~= nil
end

function AnimalService.Sense(
	_self: any,
	kind: string,
	position: Vector3,
	loudness: number?,
	source: Instance?
)
	if typeof(position) == "Vector3" then
		Senses.Push(kind, position, loudness or 1, source, nil)
	end
end

return AnimalService
