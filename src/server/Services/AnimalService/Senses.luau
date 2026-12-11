--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalSenses = require(ReplicatedStorage.Config.AnimalSenses)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Folders = require(script.Parent.Parent.Parent.Utils.SandboxFolders)
local Act = require(script.Parent.Act)
local Moves = require(script.Parent.Moves)
local Temper = require(script.Parent.Temper)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

type Animal = Types.Animal
type Context = Types.Context
type Pen = Types.Pen
type React = Moves.React

type Stimulus = {
	Kind: string,
	Position: Vector3,
	Loud: number,
	Source: Instance?,
	Player: Player?,
}

local Senses = { Muted = false }
local kinds = AnimalSenses.Kinds
local reactions = AnimalSenses.Reactions
local tempers = AnimalSenses.Tempers
local survey = AnimalSenses.Survey
local focusRow = survey.Focus
local heard: { [Pen]: { Stimulus } } = setmetatable({}, { __mode = "k" }) :: any
local wires: { [number]: AnimalSenses.Cue } = {}
for name, row in AnimalSenses.Wires :: { [string]: AnimalSenses.Cue } do
	wires[(Wire :: any)[name]] = row
end
local context: Context = nil :: any
local watchAt, vehicleAt, ambientAt, moodAt = 0, 0, 0, 0
local vehicles: Instance? = nil

local function enqueue(queue: { Stimulus }, stimulus: Stimulus)
	local weakest, low = nil, math.huge
	for index, entry in queue do
		local same = (stimulus.Source ~= nil and entry.Source == stimulus.Source)
			or (entry.Position - stimulus.Position).Magnitude < survey.Merge
		if entry.Kind == stimulus.Kind and same then
			if stimulus.Loud > entry.Loud then
				entry.Loud, entry.Position = stimulus.Loud, stimulus.Position
			end
			return
		end
		if entry.Loud < low then
			weakest, low = index, entry.Loud
		end
	end
	if #queue < survey.Queue then
		table.insert(queue, stimulus)
	elseif weakest and stimulus.Loud > low then
		queue[weakest] = stimulus
	end
end

function Senses.Push(kind: string, position: Vector3, loud: number, source: Instance?, player: Player?)
	local sense = kinds[kind]
	if not sense or not context or loud <= 0 then
		return
	end
	for _, pen in context.Pens do
		if not pen.Awake or #pen.Animals == 0 then
			continue
		end
		local reach = sense.Reach + Watch.Extent(pen)
		local offset = pen.Center - position
		if offset:Dot(offset) > reach * reach then
			continue
		end
		local queue = heard[pen]
		if not queue then
			queue = {}
			heard[pen] = queue
		end
		enqueue(queue, { Kind = kind, Position = position, Loud = loud, Source = source, Player = player })
	end
end

local function mindOf(animal: Animal): Temper.Mind
	local mind = animal.Data.Mind
	if not mind then
		mind = Temper.New(context.Now)
		animal.Data.Mind = mind
	end
	return mind
end

local function quantise(point: Vector3): Vector3
	return Vector3.new(math.round(point.X * 2) / 2, math.round(point.Y * 2) / 2, math.round(point.Z * 2) / 2)
end

local function syncFocus(animal: Animal, mind: Temper.Mind)
	local focus = mind.Focus
	local sent: Vector3? = animal.Data.FocusSent
	if focus == sent then
		return
	end
	if focus and sent and (focus - sent).Magnitude < focusRow.Move then
		return
	end
	animal.Data.FocusSent = focus
	animal.Anchor:SetAttribute("Focus", if focus then quantise(focus) else nil)
end

local function calm(animal: Animal, profile: AnimalSenses.Temper): boolean
	return profile.States[animal.State] == true
		and not animal.Hold
		and not animal.Leaving
		and not animal.Data.Frozen
		and (not animal.Data.Free or animal.Spec.Pet)
end

local function voice(animal: Animal, name: string)
	local row = AnimalSenses.Voices[name]
	if row then
		Senses.Push(row.Kind, animal.Position, row.Amount, animal.Anchor, nil)
	end
end

local function begin(
	animal: Animal,
	name: string,
	strength: number,
	point: Vector3,
	source: Instance?,
	player: Player?
)
	local row = reactions[name]
	local profile = tempers[animal.Kind]
	local react: React = {
		Name = name,
		Row = row,
		Move = row.Move,
		Strength = strength,
		Point = point,
		Source = source,
		Player = player,
		Goal = animal.Position,
		Arrived = false,
		Struck = false,
	}
	animal.Data.React = react
	Act.Enter(context, animal, row.State or name, Act.Range(context, row.Seconds[1], row.Seconds[2]))
	Moves.Begin(context, animal, react, profile.Rooted)
	if row.Seen then
		local npcs = context.Services.NpcService
		if npcs and npcs.Incident then
			npcs:Incident(animal.Position, row.Seen, 4)
		end
	end
	if row.Splash then
		Act.Splash(context, animal, animal.Position, 8)
	end
	voice(animal, name)
end

local function finish(animal: Animal)
	local react: React = animal.Data.React
	local after = react.Row.Then
	if after then
		begin(animal, after, react.Strength * 0.8, react.Point, react.Source, react.Player)
		return
	end
	animal.Data.React = nil
	Act.Look(animal, nil)
	local exit = tempers[animal.Kind].Exit
	Act.Enter(context, animal, exit.State, exit.Seconds)
end

local function overlay(animal: Animal, name: string)
	local anchor = animal.Anchor
	anchor:SetAttribute("React", name)
	anchor:SetAttribute("ReactAt", workspace:GetServerTimeNow())
end

function Senses.React(
	animal: Animal,
	name: string,
	strength: number,
	point: Vector3,
	source: Instance?,
	player: Player?
)
	local row = reactions[name]
	local profile = tempers[animal.Kind]
	if not row or not profile then
		return
	end
	local current: React? = animal.Data.React
	local settled = current ~= nil or calm(animal, profile)
	if row.Move == "Overlay" then
		if settled then
			overlay(animal, name)
		end
		return
	elseif row.Move == "Bees" then
		local seconds = Act.Range(context, row.Seconds[1], row.Seconds[2])
		animal.Data[if name == "Settle" then "Calm" else "Stir"] = context.Now + seconds
		overlay(animal, name)
		return
	end
	if current and strength < current.Strength + survey.Bump then
		return
	end
	if settled then
		begin(animal, name, strength, point, source, player)
	end
end

local function hear(pen: Pen, queue: { Stimulus })
	local now = context.Now
	for _, animal in pen.Animals do
		local profile = tempers[animal.Kind]
		if not profile or animal.Leaving then
			continue
		end
		local mind = mindOf(animal)
		local bond: Player? = animal.Data.Bond
		local best: Stimulus? = nil
		local act: string?, strength = nil, 0
		for _, stimulus in queue do
			if stimulus.Source == animal.Anchor then
				continue
			end
			local rule = profile.Rules[stimulus.Kind]
			if bond and stimulus.Player == bond then
				rule = profile.Rules["Owner" .. stimulus.Kind] or rule
			end
			if not rule then
				continue
			end
			local sense = kinds[stimulus.Kind]
			local distance = (stimulus.Position - animal.Position).Magnitude
			local felt = Temper.Attenuate(stimulus.Loud * sense.Loud, sense.Reach, distance)
			if felt < survey.Faint then
				continue
			end
			local chosen, power =
				Temper.Perceive(mind, profile, rule, stimulus.Kind, felt, now, survey.Gap, survey.Bump)
			if rule.Interest > 0 then
				Temper.Focus(mind, stimulus.Position, rule.Interest * felt, now, focusRow.Hold)
			end
			if chosen and power > strength then
				best, act, strength = stimulus, chosen, power
			end
		end
		syncFocus(animal, mind)
		if act and best then
			Senses.React(animal, act, strength, best.Position, best.Source, best.Player)
		end
	end
end

local function moods()
	local now = context.Now
	local moodList = AnimalSenses.Moods
	for _, animal in context.Animals do
		local mind: Temper.Mind? = animal.Data.Mind
		local profile = tempers[animal.Kind]
		if not mind or not profile or not animal.Pen.Awake then
			continue
		end
		Temper.Decay(mind, profile, now)
		local before = mind.Mood
		local mood = Temper.Mood(mind, moodList, now)
		if mood ~= before or animal.Data.Bold == nil then
			animal.Data.Bold = AnimalSenses.Bold[mood] or 1
			animal.Anchor:SetAttribute("Mood", if mood == "Calm" then nil else mood)
		end
		Temper.Unfocus(mind, now, focusRow.Hold)
		syncFocus(animal, mind)
	end
end

function Senses.Step()
	local now = context.Now
	if now >= watchAt then
		watchAt = now + survey.Watch
		Watch.Players(context, Senses.Push)
		Watch.Dummies(context, Senses.Push)
		Watch.Owners(context, Senses.Push)
	end
	if now >= vehicleAt then
		vehicleAt = now + survey.Vehicles
		Watch.Vehicles(context, Senses.Push, vehicles, survey.Vehicles)
	end
	if now >= ambientAt then
		ambientAt = now + survey.Ambient
		Watch.Ambient(context, Senses.Push)
	end
	for pen, queue in heard do
		if #queue == 0 then
			continue
		end
		heard[pen] = {}
		if pen.Awake then
			hear(pen, queue)
		end
	end
	if now >= moodAt then
		moodAt = now + survey.Moods
		moods()
	end
end

local function noise(animal: Animal)
	local data = animal.Data
	if context.Now < (data.NoiseAt or 0) then
		return
	end
	if animal.Speed > survey.Dash then
		data.NoiseAt = context.Now + survey.Again.Animal
		Senses.Push("Animal", animal.Position, 1, animal.Anchor, nil)
	elseif animal.Kind == "Cat" and animal.Speed > survey.Prowl then
		data.NoiseAt = context.Now + survey.Again.Animal
		Senses.Push("Cat", animal.Position, 1, animal.Anchor, nil)
	end
end

function Senses.Think(animal: Animal, brain: any, dt: number)
	local react: React? = animal.Data.React
	if react and (animal.Hold or animal.Leaving) then
		animal.Data.React = nil
		react = nil
	end
	if react then
		Moves.Step(context, animal, react, dt)
		local ground = if brain.Ground and not Moves.Vertical[react.Move] then brain.Ground(animal) else nil
		if ground then
			Act.Height(animal, ground, dt, 12)
		end
		if Act.Done(context, animal) then
			finish(animal)
		end
	else
		local before = animal.State
		brain.Think(context, animal, dt)
		if animal.State ~= before then
			voice(animal, animal.State)
		end
	end
	noise(animal)
end

local function at(model: Instance?): Vector3?
	if model and model:IsA("Model") then
		return model:GetPivot().Position
	end
	return nil
end

local function fired(player: Player, tool: any, origin: Vector3, direction: Vector3?)
	local kind = AnimalSenses.Fired[tool.Family]
	if not kind then
		return
	end
	local character = player.Character
	local root = character and character.PrimaryPart
	Senses.Push(kind, origin, 1, root, player)
	local range = AnimalSenses.Flies[tool.Family]
	if not range or not direction then
		return
	end
	for _, pen in context.Pens do
		if pen.Awake then
			local along = math.clamp((pen.Center - origin):Dot(direction), 0, range)
			local closest = origin + direction * along
			if (pen.Center - closest).Magnitude < Watch.Extent(pen) + survey.Whiz then
				Senses.Push("Whiz", closest, 1, nil, player)
			end
		end
	end
end

local function tapped(kind: number, position: Vector3, amount: number)
	local row = wires[kind]
	if row and not Senses.Muted then
		Senses.Push(row.Kind, position, math.clamp(amount / row.Amount, 0.3, 1.5), nil, nil)
	end
end

local function stirred(kind: string, position: Vector3, loudness: number?, source: Instance?, by: Player?)
	local mapped = AnimalSenses.Stirred[kind]
	if mapped and not Senses.Muted and typeof(position) == "Vector3" then
		Senses.Push(mapped, position, math.clamp(loudness or 1, 0.2, 1.5), source, by)
	end
end

local function link(list: { any }, signal: any, callback: (...any) -> ())
	if signal and signal.Connect then
		table.insert(list, signal:Connect(callback))
	end
end

function Senses.Start(shared: Context): { any }
	context = shared
	vehicles = Folders.Get("Vehicles")
	local services = context.Services
	local list: { any } = {}
	local fx = services.FxService
	if fx and fx.Tap then
		local untap = fx:Tap(tapped)
		table.insert(list, { Disconnect = untap })
	end
	local combat = services.CombatService
	link(list, combat and combat.Fired, fired)
	local npcs = services.NpcService
	if npcs then
		link(list, npcs.Stirred, stirred)
		link(list, npcs.Knocked, function(model: Model)
			local position = at(model)
			if position then
				Senses.Push("Thud", position, 0.9, model, nil)
				Senses.Push("Scream", position, 0.6, model, nil)
			end
		end)
		link(list, npcs.Killed, function(model: Model)
			local position = at(model)
			if position then
				Senses.Push("Death", position, 1, model, nil)
			end
		end)
		link(list, npcs.Struck, function(model: Model)
			local position = at(model)
			if position then
				Senses.Push("Fight", position, 0.8, model, nil)
			end
		end)
	end
	local cars = services.VehicleService
	if cars then
		link(list, cars.Honked, function(model: Model, position: Vector3, bell: boolean)
			Senses.Push("Horn", position, if bell then 0.5 else 1, model, nil)
		end)
		link(list, cars.Struck, function(model: Model, _by: any, amount: number?)
			local position = at(model)
			if position then
				Senses.Push("Crash", position, math.clamp((amount or 30) / 60, 0.4, 1.2), model, nil)
			end
		end)
		link(list, cars.Wrecked, function(model: Model)
			local position = at(model)
			if position then
				Senses.Push("Crash", position, 1.3, model, nil)
			end
		end)
	end
	local events = services.EventService
	link(
		list,
		events and events.Began,
		function(key: string, center: Vector3, radius: number, lead: number, length: number)
			Watch.Begin(context, key, center, radius, lead, length)
		end
	)
	return list
end

function Senses.Forget(player: Player)
	Watch.Forget(player)
end

return Senses
