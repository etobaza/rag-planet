--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalSenses = require(ReplicatedStorage.Config.AnimalSenses)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Act = require(script.Parent.Act)
local Types = require(script.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context
type Pen = Types.Pen
type Push = (kind: string, position: Vector3, loud: number, source: Instance?, player: Player?) -> ()

type Seen = {
	Health: number,
	Ragdoll: boolean,
	Grounded: boolean,
	Again: { [string]: number },
	Gaze: { [any]: number },
}

type Ride = { Speed: number, Again: { [string]: number } }

type Happening = {
	Kind: string,
	Every: { number },
	Loud: number,
	Center: Vector3,
	Radius: number,
	Start: number,
	Stop: number,
	Next: number,
}

local Watch = {}
local survey = AnimalSenses.Survey
local again = survey.Again
local flat = Vector3.new(1, 0, 1)
local seen: { [Player]: Seen } = setmetatable({}, { __mode = "k" }) :: any
local rides: { [Model]: Ride } = setmetatable({}, { __mode = "k" }) :: any
local penAgain: { [Pen]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local happenings: { Happening } = {}

function Watch.Extent(pen: Pen): number
	return if pen.Radius then pen.Radius else math.max(pen.Size.X, pen.Size.Z) / 2
end

local function near(context: Context, position: Vector3, pad: number): boolean
	for _, pen in context.Pens do
		if pen.Awake then
			local reach = Watch.Extent(pen) + pad
			local offset = pen.Center - position
			if offset:Dot(offset) < reach * reach then
				return true
			end
		end
	end
	return false
end

local function ready(book: { [string]: number }, kind: string, now: number, wait: number?): boolean
	if now < (book[kind] or 0) then
		return false
	end
	book[kind] = now + (wait or again[kind] or 2)
	return true
end

local function toolClass(character: Model): (string?, string?)
	local id = character:GetAttribute("Tool")
	local tool = if type(id) == "number" and id ~= 0 then Tools.Get(id) else nil
	if not tool then
		return nil, nil
	end
	local lists = AnimalSenses.Tools
	local class = if lists.Food[tool.Key]
		then "Food"
		elseif lists.Play[tool.Key] then "Play"
		elseif lists.Scary[tool.Key] then "Scary"
		elseif lists.Light[tool.Key] then "Light"
		else lists.Families[tool.Family]
	return class, tool.Key
end

local function red(character: Model, key: string?): boolean
	if key == "Cape" or character:GetAttribute("Cape") then
		return true
	end
	local torso = character:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		local color = torso.Color
		return color.R > 0.6 and color.G < 0.3 and color.B < 0.3
	end
	return false
end

local function gaze(
	context: Context,
	push: Push,
	player: Player,
	root: BasePart,
	record: Seen,
	class: string?
)
	local position = root.Position
	local facing = root.CFrame.LookVector
	local stare, point = survey.Stare, survey.Point
	local pointing = class == "Scary" or class == "Light"
	local still = (root.AssemblyLinearVelocity * flat).Magnitude < stare.Still
	local now = context.Now
	for _, pen in context.Pens do
		if not pen.Awake then
			continue
		end
		for _, animal: Animal in pen.Animals do
			local offset = animal.Position - position
			local distance = offset.Magnitude
			if distance > point.Range or distance < 1 then
				record.Gaze[animal] = nil
				continue
			end
			local dot = facing:Dot(offset / distance)
			local held = record.Gaze[animal] or 0
			if pointing and dot > point.Cone then
				held += survey.Watch
				if held >= point.Seconds and ready(record.Again, "Point", now) then
					push(if class == "Light" then "Light" else "Point", position, 1, root, player)
					held = 0
				end
			elseif still and distance < stare.Range and dot > stare.Cone then
				held += survey.Watch
				if held >= stare.Seconds and ready(record.Again, "Stare", now) then
					push("Stare", position, 1, root, player)
					held = 0
				end
			else
				held = 0
			end
			if held > 0 then
				record.Gaze[animal] = held
			else
				record.Gaze[animal] = nil
			end
		end
	end
end

local function insidePen(context: Context, position: Vector3): boolean
	for _, pen in context.Pens do
		if pen.Awake and Act.Inside(pen, position, 0) then
			return true
		end
	end
	return false
end

local function body(
	context: Context,
	push: Push,
	player: Player,
	character: Model,
	root: BasePart,
	record: Seen
)
	local now = context.Now
	local position = root.Position
	local velocity = root.AssemblyLinearVelocity
	local speed = (velocity * flat).Magnitude
	local book = record.Again
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local ragdoll = character:GetAttribute("Ragdoll") == true
	if ragdoll and not record.Ragdoll then
		push("Ragdoll", position, 1, root, player)
	end
	record.Ragdoll = ragdoll
	if humanoid then
		if record.Health - humanoid.Health >= survey.Hurt then
			push("Hurt", position, 1, root, player)
		end
		record.Health = humanoid.Health
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		if record.Grounded and velocity.Y > survey.Jump and ready(book, "Jump", now) then
			push("Jump", position, 1, root, player)
		end
		record.Grounded = grounded
	end
	if player:GetAttribute("Flying") == true then
		local low = near(context, position, survey.Fly.Height)
		if low and velocity.Magnitude > survey.Fly.Speed and ready(book, "Fly", now) then
			push("Fly", position, 1, root, player)
		end
	elseif speed > survey.Run then
		if ready(book, "Run", now) then
			push("Run", position, 1, root, player)
		end
	elseif speed >= survey.Sneak[1] and speed <= survey.Sneak[2] then
		if ready(book, "Sneak", now) then
			push("Sneak", position, 1, root, player)
		end
	elseif speed > survey.Approach and ready(book, "Approach", now) then
		push("Approach", position, 1, root, player)
	end
	if insidePen(context, position) and ready(book, "Touch", now) then
		push("Touch", position, 1, root, player)
	end
end

function Watch.Players(context: Context, push: Push)
	local now = context.Now
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if not character or not root or not near(context, root.Position, survey.Notice) then
			continue
		end
		local record = seen[player]
		if not record then
			record = { Health = 0, Ragdoll = false, Grounded = true, Again = {}, Gaze = {} }
			seen[player] = record
		end
		body(context, push, player, character, root, record)
		local class, key = toolClass(character)
		if class and ready(record.Again, class, now, again.Tool) then
			push(class, root.Position, 1, root, player)
		end
		if red(character, key) and ready(record.Again, "Red", now) then
			push("Red", root.Position, 1, root, player)
		end
		gaze(context, push, player, root, record, class)
	end
end

function Watch.Owners(context: Context, push: Push)
	local owner = survey.Owner
	local now = context.Now
	for _, animal in context.Animals do
		local bond: Player? = animal.Data.Bond
		if not bond or not animal.Pen.Awake then
			continue
		end
		local character = bond.Character
		local root = character and character.PrimaryPart
		if not root or bond.Parent == nil then
			continue
		end
		local distance = ((root.Position - animal.Position) * flat).Magnitude
		local data = animal.Data
		if distance > owner.Away then
			data.AwaySince = data.AwaySince or now
		elseif distance < owner.Near and data.AwaySince then
			if now - data.AwaySince >= owner.Gone then
				push("Back", root.Position, 1, root, bond)
			end
			data.AwaySince = nil
		end
	end
end

function Watch.Dummies(context: Context, push: Push)
	local now = context.Now
	for _, pen in context.Pens do
		if not pen.Awake or #pen.Animals == 0 then
			continue
		end
		local book = penAgain[pen]
		if not book then
			book = {}
			penAgain[pen] = book
		end
		local reach = Watch.Extent(pen) + survey.Fence
		local count, sum = 0, Vector3.zero
		local lone: Types.Prey? = nil
		for _, prey in context.Prey do
			local offset = prey.Position - pen.Center
			if prey.Down or offset:Dot(offset) > reach * reach then
				continue
			end
			count += 1
			sum += prey.Position
			lone = prey
			local model = prey.Model
			local speed = (prey.Velocity * flat).Magnitude
			if model:GetAttribute("Mode") == "Flee" and ready(book, "Scream", now) then
				push("Scream", prey.Position, 1, prey.Torso, nil)
			elseif speed > 3 and ready(book, "Dummy", now) then
				push("Dummy", prey.Position, 1, prey.Torso, nil)
			end
			if model:GetAttribute("Cape") and ready(book, "Red", now) then
				push("Red", prey.Position, 1, prey.Torso, nil)
			end
		end
		if count >= survey.Crowd and ready(book, "Crowd", now) then
			push("Crowd", sum / count, math.min(1.4, count / survey.Crowd), nil, nil)
		elseif count == 1 and lone and (lone.Velocity * flat).Magnitude < 2 and ready(book, "Lone", now) then
			push("Lone", lone.Position, 1, lone.Torso, nil)
		end
	end
end

function Watch.Vehicles(context: Context, push: Push, folder: Instance?, dt: number)
	if not folder then
		return
	end
	local now = context.Now
	for _, model in folder:GetChildren() do
		local chassis = if model:IsA("Model") then model.PrimaryPart else nil
		if not chassis or not near(context, chassis.Position, AnimalSenses.Kinds.Siren.Reach) then
			continue
		end
		local ride = rides[model :: Model]
		local speed = chassis.AssemblyLinearVelocity.Magnitude
		if not ride then
			ride = { Speed = speed, Again = {} }
			rides[model :: Model] = ride
		end
		local drop = ride.Speed - speed
		local gain = -drop / math.max(dt, 0.05)
		ride.Speed = speed
		local position = chassis.Position
		local book = ride.Again
		if model:GetAttribute("Siren") and ready(book, "Siren", now) then
			push("Siren", position, 1, model, nil)
		end
		if drop > survey.Crash and ready(book, "Crash", now, 1) then
			push("Crash", position, math.clamp(drop / survey.Crash, 0.5, 1.3), model, nil)
		elseif gain > survey.Rev and model:GetAttribute("Driver") and ready(book, "Rev", now) then
			push("Rev", position, 1, model, nil)
		end
		local bike = survey.Bike
		if model:GetAttribute("Kind") == "Bicycle" then
			if speed >= bike[1] and speed <= bike[2] and ready(book, "Bike", now) then
				push("Bike", position, 1, model, nil)
			end
		elseif speed > survey.Engine and ready(book, "Engine", now) then
			push("Engine", position, math.clamp(speed / 40, 0.5, 1.2), model, nil)
		end
	end
end

function Watch.Begin(
	context: Context,
	key: string,
	center: Vector3,
	radius: number,
	lead: number,
	length: number
)
	local list = AnimalSenses.Events[key]
	if not list then
		return
	end
	local start = context.Now + lead
	for _, happening in list do
		table.insert(happenings, {
			Kind = happening.Kind,
			Every = happening.Every,
			Loud = happening.Loud,
			Center = center,
			Radius = radius,
			Start = start,
			Stop = start + length,
			Next = start,
		})
	end
end

function Watch.Ambient(context: Context, push: Push)
	local now = context.Now
	for index = #happenings, 1, -1 do
		local happening = happenings[index]
		if now >= happening.Stop then
			table.remove(happenings, index)
		elseif now >= happening.Next then
			happening.Next = now + Act.Range(context, happening.Every[1], happening.Every[2])
			local spread = happening.Radius * 0.5
			local offset =
				Vector3.new(Act.Range(context, -spread, spread), 0, Act.Range(context, -spread, spread))
			push(happening.Kind, happening.Center + offset, happening.Loud, nil, nil)
		end
	end
end

function Watch.Forget(player: Player)
	seen[player] = nil
end

return Watch
