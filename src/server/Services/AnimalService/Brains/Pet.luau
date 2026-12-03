--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Act = require(script.Parent.Parent.Act)
local Types = require(script.Parent.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context
type Danger = { Position: Vector3, Until: number }
type Entry = { Name: string, Weight: number }

local Pet = {}
local pets = Animals.Pets
local flat = Vector3.new(1, 0, 1)
local stepUp = 1.2

local spans: { [string]: { number } } = {
	Idle = { 3, 7 },
	LookAround = { 3, 3 },
	StandUp = { 0.8, 0.8 },
	Sit = { 8, 20 },
	Lie = { 10, 25 },
	Sleep = { 20, 45 },
	Stretch = { 2.3, 2.3 },
	Settle = { 1.4, 1.4 },
	Greet = { 1.8, 2.2 },
	Petted = { pets.Petted, pets.Petted },
	Happy = { pets.Happy, pets.Happy },
	Wait = { pets.Wait, pets.Wait },
	SitDown = { 0.9, 1.2 },
	LieDown = { 0.9, 1.2 },
	GetUp = { 0.9, 1.2 },
	Groom = { 6, 14 },
	Loaf = { 10, 30 },
	Perch = { 12, 35 },
	JumpUp = { 0.9, 0.9 },
	JumpDown = { 0.9, 0.9 },
	Bat = { 2.6, 3.4 },
	Sniff = { 3, 8 },
	Wag = { 2, 4 },
	Pant = { 4, 10 },
	RollOver = { 2.4, 2.4 },
	PlayBow = { 1.4, 1.4 },
	Romp = { 5, 8 },
	SitStay = { 12, 18 },
	Ignore = { 2, 3 },
}

local catPlan: { Entry } = {
	{ Name = "Idle", Weight = 3 },
	{ Name = "LookAround", Weight = 2 },
	{ Name = "Walk", Weight = 3 },
	{ Name = "Groom", Weight = 2 },
	{ Name = "Loaf", Weight = 2 },
	{ Name = "Sleep", Weight = 1 },
	{ Name = "Sit", Weight = 2 },
	{ Name = "Lie", Weight = 1 },
	{ Name = "Stretch", Weight = 1 },
	{ Name = "Perch", Weight = 1.5 },
	{ Name = "Bat", Weight = 1 },
	{ Name = "Meet", Weight = 0.6 },
}
local dogPlan: { Entry } = {
	{ Name = "Idle", Weight = 3 },
	{ Name = "LookAround", Weight = 2 },
	{ Name = "Walk", Weight = 3 },
	{ Name = "Trot", Weight = 1 },
	{ Name = "Sniff", Weight = 2 },
	{ Name = "Wag", Weight = 1 },
	{ Name = "Pant", Weight = 1 },
	{ Name = "Sit", Weight = 2 },
	{ Name = "Lie", Weight = 1 },
	{ Name = "Sleep", Weight = 1 },
	{ Name = "RollOver", Weight = 0.5 },
	{ Name = "PlayBow", Weight = 0.6 },
	{ Name = "Meet", Weight = 0.6 },
}
local seated = { Sit = true, SitStay = true, Loaf = true, Groom = true }
local lying = { Lie = true, Sleep = true, RollOver = true }

local function cat(animal: Animal): boolean
	return animal.Kind == "Cat"
end

local function span(context: Context, state: string): number?
	local range = spans[state]
	return if range then Act.Range(context, range[1], range[2]) else nil
end

local function go(context: Context, animal: Animal, state: string, seconds: number?)
	Act.Enter(context, animal, state, seconds or span(context, state))
end

local function settle(context: Context, animal: Animal, state: string)
	local current = animal.State
	if seated[state] and not seated[current] then
		animal.Data.After = state
		go(context, animal, "SitDown")
	elseif lying[state] and not lying[current] then
		animal.Data.After = state
		go(context, animal, "LieDown")
	else
		go(context, animal, state)
	end
end

local function stand(context: Context, animal: Animal, after: string)
	if seated[animal.State] or lying[animal.State] or animal.State == "Perch" then
		animal.Data.After = after
		if animal.State == "Perch" then
			animal.Data.Floor = animal.Pen.Floor
			animal.Data.Perched = nil
		end
		go(
			context,
			animal,
			if animal.State == "Perch" then "JumpDown" elseif lying[animal.State] then "GetUp" else "StandUp"
		)
		return
	end
	go(context, animal, after)
end

local function other(context: Context, animal: Animal): Animal?
	for _, candidate in context.Animals do
		if candidate ~= animal and candidate.Spec.Pet then
			return candidate
		end
	end
	return nil
end

local function perch(context: Context, animal: Animal): Vector3?
	local spots = animal.Data.Perches
	if not spots or #spots == 0 then
		return nil
	end
	return spots[context.Random:NextInteger(1, #spots)]
end

local function plan(context: Context, animal: Animal)
	local list: { Entry } = if cat(animal) then catPlan else dogPlan
	local total = 0
	for _, entry in list do
		total += entry.Weight
	end
	local roll = context.Random:NextNumber(0, total)
	local pick = "Idle"
	for _, entry in list do
		roll -= entry.Weight
		if roll <= 0 then
			pick = entry.Name
			break
		end
	end
	if pick == "Walk" or pick == "Trot" then
		animal.Goal = Act.Spot(context, animal, pets.Home * 1.6, 2)
		stand(context, animal, pick)
	elseif pick == "Perch" then
		local spot = perch(context, animal)
		if spot then
			animal.Goal = spot
			stand(context, animal, "ToPerch")
		else
			settle(context, animal, "Loaf")
		end
	elseif pick == "Meet" then
		local friend = other(context, animal)
		if friend then
			animal.Goal = friend.Position
			stand(context, animal, "Meet")
		else
			go(context, animal, "LookAround")
		end
	else
		settle(context, animal, pick)
	end
end

local function flee(context: Context, animal: Animal, from: Vector3)
	local away = (animal.Position - from) * flat
	local direction = if away.Magnitude > 0.1 then away.Unit else Act.Forward(animal)
	animal.Goal = animal.Position + direction * pets.Calm
	animal.Data.From = from
	go(context, animal, "Away", 8)
end

local function remember(context: Context, animal: Animal, position: Vector3)
	local list: { Danger } = animal.Data.Dangers
	for _, danger in list do
		if (danger.Position - position).Magnitude < pets.Merge then
			danger.Until = context.Now + pets.Remember
			return
		end
	end
	table.insert(list, { Position = position, Until = context.Now + pets.Remember })
	if #list > pets.Tracked then
		table.remove(list, 1)
	end
end

local function threat(context: Context, animal: Animal): Vector3?
	for _, prey in context.Prey do
		local distance = (prey.Position - animal.Position).Magnitude
		if distance < pets.Danger and prey.Velocity.Magnitude > pets.Fast then
			remember(context, animal, prey.Position)
		end
	end
	for _, walker in context.Walkers do
		if walker.Velocity.Magnitude > pets.Fast and (walker.Position - animal.Position).Magnitude < 30 then
			remember(context, animal, walker.Position)
		end
	end
	local list: { Danger } = animal.Data.Dangers
	local nearest: Vector3? = nil
	local gap = pets.Danger
	for index = #list, 1, -1 do
		local danger = list[index]
		if danger.Until < context.Now then
			table.remove(list, index)
		else
			local distance = ((danger.Position - animal.Position) * flat).Magnitude
			if distance < gap then
				nearest, gap = danger.Position, distance
			end
		end
	end
	return nearest
end

local function ownerRoot(animal: Animal): BasePart?
	local owner = animal.Owner
	local character = owner and owner.Parent and owner.Character
	return character and character.PrimaryPart or nil
end

local function come(context: Context, animal: Animal, dt: number, target: Vector3, gap: number): number
	local n = animal.Spec.Numbers
	local distance = ((target - animal.Position) * flat).Magnitude
	local data = animal.Data
	if distance > pets.RunAt then
		data.RunSince = data.RunSince or context.Now
	elseif distance < pets.TrotAt then
		data.RunSince = nil
	end
	local running = data.RunSince ~= nil and context.Now - data.RunSince < 60
	local speed = if running then n.Run else n.Trot
	if distance <= gap then
		Act.Halt(animal, dt, 20)
		Act.Turn(animal, target, dt)
	else
		Act.Go(animal, target, speed, dt)
	end
	animal.Anchor:SetAttribute("Gait", if running then "Run" elseif distance > gap then "Trot" else "")
	return distance
end

local function visit(context: Context, animal: Animal)
	local npcs = context.Services.NpcService
	if not npcs.Errand then
		return
	end
	local likes = (pets.Likes :: any)[animal.Kind] or 0.6
	for _, prey in context.Prey do
		local offset = (prey.Position - animal.Position) * flat
		local liked = (prey.Id * 7919 % 100) / 100 < likes
		if prey.Down or context.Held[prey.Model] or not liked or offset.Magnitude > pets.VisitRange then
			continue
		end
		if offset.Magnitude < 0.5 or prey.Model:GetAttribute("Busy") then
			continue
		end
		local model = prey.Model
		local spot = animal.Position + offset.Unit * 2.6
		npcs:Errand(model, spot, function(ok: boolean)
			if ok and model.Parent and animal.Anchor.Parent then
				npcs:Emote(model, "Kneel", Act.Range(context, pets.StayMin, pets.StayMax))
				npcs:Say(model, "Love", true)
				Pet.Visited(context, animal)
			end
		end)
		return
	end
end

local function ground(context: Context, animal: Animal)
	local data = animal.Data
	if data.Perched then
		return
	end
	local origin = animal.Position + Vector3.new(0, stepUp, 0)
	local hit = workspace:Raycast(origin, Vector3.new(0, -stepUp - 30, 0), context.Ray)
	data.Floor = if hit and hit.Normal.Y > 0.7 then hit.Position.Y else animal.Pen.Floor
end

local function mind(context: Context, animal: Animal)
	local data = animal.Data
	ground(context, animal)
	local danger = threat(context, animal)
	local state = animal.State
	if danger and state ~= "Away" and state ~= "Petted" then
		flee(context, animal, danger)
		return
	end
	if context.Now >= (data.VisitAt or 0) then
		data.VisitAt = context.Now + Act.Range(context, pets.VisitMin, pets.VisitMax)
		visit(context, animal)
	end
end

local function move(context: Context, animal: Animal, dt: number)
	local n = animal.Spec.Numbers
	local state = animal.State
	if state == "Walk" or state == "Trot" or state == "ToPerch" or state == "Meet" or state == "Romp" then
		local speed = if state == "Walk" then n.Walk elseif state == "Romp" then n.Run * 0.8 else n.Trot
		local goal = animal.Goal or animal.Position
		if state == "Romp" then
			local root = ownerRoot(animal)
			local center = if root then root.Position else animal.Pen.Home
			local angle = Act.Elapsed(context, animal) * 1.6
			goal = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 5
		end
		local distance = Act.Go(animal, goal, speed, dt)
		if distance < 1 then
			if state == "ToPerch" then
				animal.Data.Floor = goal.Y
				animal.Data.Perched = true
				go(context, animal, "JumpUp")
			elseif state == "Meet" then
				go(context, animal, "Greet")
			elseif state ~= "Romp" then
				go(context, animal, "Idle")
			end
		end
		return true
	elseif state == "Away" then
		local from: Vector3 = animal.Data.From or animal.Position
		Act.Go(animal, animal.Goal or animal.Position, n.Run, dt)
		if ((animal.Position - from) * flat).Magnitude >= pets.Calm then
			go(context, animal, "LookAround")
		end
		return true
	end
	return false
end

local function command(context: Context, animal: Animal, dt: number): boolean
	local state = animal.State
	local root = ownerRoot(animal)
	if state == "Come" then
		if not root or Act.Done(context, animal) then
			animal.Owner = nil
			go(context, animal, "LookAround")
			return true
		end
		if come(context, animal, dt, root.Position, pets.Follow + 1) <= pets.Follow + 1 then
			go(context, animal, "Greet")
			animal.Data.Follow = true
		end
		return true
	elseif state == "Follow" then
		if not root or Act.Done(context, animal) then
			animal.Owner = nil
			animal.Anchor:SetAttribute("Gait", "")
			animal.Goal = animal.Pen.Home
			go(context, animal, "Trot", 30)
			return true
		end
		come(context, animal, dt, root.Position - root.CFrame.LookVector * 2, pets.Follow)
		return true
	elseif state == "Petted" or state == "Greet" or state == "Bat" or state == "PlayBow" then
		Act.Halt(animal, dt, 20)
		if root then
			Act.Turn(animal, root.Position, dt)
		end
		return false
	end
	return false
end

local function finish(context: Context, animal: Animal)
	local data = animal.Data
	local state = animal.State
	local after: string? = data.After
	if
		after
		and (
			state == "SitDown"
			or state == "LieDown"
			or state == "StandUp"
			or state == "GetUp"
			or state == "JumpDown"
		)
	then
		data.After = nil
		if after == "Walk" or after == "Trot" or after == "ToPerch" or after == "Meet" or after == "Come" then
			go(context, animal, after, if after == "Come" then pets.CallWait else 20)
		else
			go(context, animal, after)
		end
		return
	end
	if state == "JumpUp" then
		go(context, animal, "Perch")
	elseif state == "Petted" then
		go(context, animal, "Happy")
	elseif state == "PlayBow" then
		go(context, animal, "Romp")
	elseif state == "Greet" and data.Follow then
		data.Follow = nil
		go(context, animal, "Follow", Act.Range(context, pets.FollowMin, pets.FollowMax))
	elseif state == "Sleep" then
		go(context, animal, "GetUp")
		data.After = "Stretch"
	elseif seated[state] or lying[state] then
		data.After = "Idle"
		go(context, animal, if lying[state] then "GetUp" else "StandUp")
	elseif state == "Perch" then
		data.After = "Idle"
		data.Floor = animal.Pen.Floor
		data.Perched = nil
		go(context, animal, "JumpDown")
	else
		plan(context, animal)
	end
end

function Pet.Start(context: Context, animal: Animal)
	animal.Data.Dangers = {}
	animal.Data.Floor = animal.Pen.Floor
	animal.Data.VisitAt = context.Now + Act.Range(context, pets.VisitMin, pets.VisitMax)
	go(context, animal, "Idle")
end

function Pet.Think(context: Context, animal: Animal, dt: number)
	local data = animal.Data
	if context.Now >= (data.MindAt or 0) then
		data.MindAt = context.Now + pets.Mind
		mind(context, animal)
	end
	if not move(context, animal, dt) and not command(context, animal, dt) then
		Act.Halt(animal, dt, 12)
	end
	if data.Free and animal.State ~= "Come" and animal.State ~= "Follow" then
		if Act.Inside(animal.Pen, animal.Position, -2) then
			data.Free = nil
		elseif animal.State ~= "Trot" and animal.State ~= "Away" then
			animal.Goal = animal.Pen.Home
			go(context, animal, "Trot", 30)
		end
	end
	local floor: number? = data.Floor
	if floor then
		Act.Height(
			animal,
			floor,
			dt,
			if animal.State == "JumpUp" or animal.State == "JumpDown" then 8 else 20
		)
	end
	if Act.Done(context, animal) and animal.State ~= "Come" and animal.State ~= "Follow" then
		finish(context, animal)
	end
end

function Pet.Command(context: Context, animal: Animal, player: Player, key: number): boolean
	local commands = Animals.Commands
	local character = player.Character
	local root = character and character.PrimaryPart
	if not root then
		return false
	end
	local distance = (root.Position - animal.Position).Magnitude
	local name = if key == commands.Pet
		then "Pet"
		elseif key == commands.Play then "Play"
		elseif key == commands.Call then "Call"
		elseif key == commands.Sit then "Sit"
		elseif key == commands.Lie then "Lie"
		else nil
	if not name or distance > (pets.Reach :: any)[name] + 4 then
		return false
	end
	if name ~= "Pet" and context.Random:NextNumber() > animal.Spec.Numbers.Obey then
		animal.Owner = player
		stand(context, animal, if cat(animal) then "Groom" else "Ignore")
		return true
	end
	animal.Owner = player
	if name == "Pet" then
		stand(context, animal, "Petted")
	elseif name == "Play" then
		stand(context, animal, if cat(animal) then "Bat" else "PlayBow")
	elseif name == "Call" then
		animal.Data.Free = true
		stand(context, animal, "Come")
		if animal.State == "Come" then
			animal.Until = context.Now + pets.CallWait
		end
	elseif name == "Sit" then
		settle(context, animal, if cat(animal) then "Sit" else "SitStay")
	elseif name == "Lie" then
		settle(context, animal, "Lie")
	end
	return true
end

function Pet.Visited(context: Context, animal: Animal)
	stand(context, animal, if context.Random:NextNumber() < 0.5 then "Greet" else "Happy")
end

return Pet
