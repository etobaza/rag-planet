--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Animals = require(ReplicatedStorage.Config.Animals)
local Packets = require(ReplicatedStorage.Packets)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Act = require(script.Parent.Act)
local Types = require(script.Parent.Types)

type Animal = Types.Animal
type Context = Types.Context
type Hold = Types.Hold

local Hold = {}
local group = "AnimalPrey"
local registered = false

function Hold.Groups()
	if registered then
		return
	end
	registered = true
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
	if not PhysicsService:IsCollisionGroupRegistered("Animals") then
		PhysicsService:RegisterCollisionGroup("Animals")
	end
	for _, other in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(group, other.name, false)
	end
	PhysicsService:CollisionGroupSetCollidable("Animals", "Animals", false)
	if PhysicsService:IsCollisionGroupRegistered("Playground") then
		PhysicsService:CollisionGroupSetCollidable("Animals", "Playground", false)
	end
end

local function grabber(context: Context, model: Model): Player?
	local combat = context.Services.CombatService
	if not combat then
		return nil
	end
	for _, player in Players:GetPlayers() do
		local fighter = combat:Fighter(player)
		if fighter and fighter.Grabbed == model then
			return player
		end
	end
	return nil
end

local function restore(hold: Hold)
	for part, previous in hold.Groups do
		if part.Parent then
			part.CollisionGroup = previous
		end
	end
	table.clear(hold.Groups)
	hold.Align:Destroy()
	hold.Turn:Destroy()
	hold.Attachment:Destroy()
	hold.Watch:Disconnect()
end

function Hold.Target(animal: Animal): CFrame
	local hold = animal.Hold :: Hold
	local root = Act.Root(animal)
	return root * CFrame.new(hold.Socket * animal.Spec.Scale) * hold.Offset + hold.Tug
end

function Hold.Place(animal: Animal)
	local hold = animal.Hold
	if not hold or hold.Freed then
		return
	end
	local target = Hold.Target(animal)
	hold.Align.Position = target.Position
	hold.Turn.CFrame = target.Rotation
end

function Hold.Catch(
	context: Context,
	animal: Animal,
	model: Model,
	socket: Vector3?,
	offset: CFrame?,
	feeder: Player?
): Hold?
	if context.Held[model] or animal.Hold then
		return nil
	end
	local torso = model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") or model:GetAttribute("Gibbed") then
		return nil
	end
	local npcs = context.Services.NpcService
	npcs:Ragdoll(model, Animals.Limp)
	model:SetAttribute("Busy", "Strapped")
	local groups: { [BasePart]: string } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			groups[part] = part.CollisionGroup
			part.CollisionGroup = group
			if not part.Anchored then
				pcall(part.SetNetworkOwner, part, nil)
			end
		end
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "AnimalHold"
	attachment.Parent = torso
	local align = Instance.new("AlignPosition")
	align.Name = "AnimalHold"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxForce = math.huge
	align.MaxVelocity = 400
	align.Responsiveness = Animals.HoldResponse
	align.Position = torso.Position
	align.Parent = torso
	local turn = Instance.new("AlignOrientation")
	turn.Name = "AnimalHold"
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.MaxTorque = math.huge
	turn.MaxAngularVelocity = 40
	turn.Responsiveness = Animals.HoldResponse * 0.7
	turn.CFrame = torso.CFrame.Rotation
	turn.Parent = torso
	local hold: Hold
	hold = {
		Model = model,
		Torso = torso,
		Attachment = attachment,
		Align = align,
		Turn = turn,
		Watch = model:GetAttributeChangedSignal("Mode"):Connect(function()
			if model:GetAttribute("Mode") == "Held" and not hold.Freed then
				hold.Freed = true
				restore(hold)
				task.defer(function()
					hold.Rescued = grabber(context, model)
				end)
			end
		end),
		Groups = groups,
		Socket = socket or animal.Spec.Mouth,
		Offset = offset or CFrame.identity,
		Rescued = nil,
		Freed = false,
		Feeder = feeder,
		Bites = 0,
		Since = context.Now,
		Cocoon = false,
		Tug = Vector3.zero,
	}
	context.Held[model] = animal
	animal.Hold = hold
	animal.Anchor:SetAttribute("Victim", model:GetAttribute("Npc") or 0)
	Hold.Place(animal)
	Act.Caption(model, `{animal.Kind} attack!`)
	Act.Say(context, model, "Scream")
	Act.Seen(context, torso.Position, 50)
	return hold
end

local function free(context: Context, animal: Animal, hold: Hold, velocity: Vector3?)
	local model = hold.Model
	if context.Held[model] == animal then
		context.Held[model] = nil
	end
	if not hold.Freed then
		hold.Freed = true
		restore(hold)
	end
	if model.Parent then
		model:SetAttribute("Busy", nil)
		model:SetAttribute("Cocoon", nil)
		if velocity then
			Act.Launch(context, model, velocity)
		end
	end
end

local function cocoons(animal: Animal): { Hold }
	local list = animal.Data.Cocoons
	if not list then
		list = {}
		animal.Data.Cocoons = list
	end
	return list
end

local function listCocoons(animal: Animal)
	local ids = {}
	for _, hold in cocoons(animal) do
		table.insert(ids, tostring(hold.Model:GetAttribute("Npc") or 0))
	end
	animal.Anchor:SetAttribute("Cocoons", table.concat(ids, ","))
end

function Hold.Release(context: Context, animal: Animal, velocity: Vector3?): Model?
	local hold = animal.Hold
	if not hold then
		return nil
	end
	animal.Hold = nil
	animal.Anchor:SetAttribute("Victim", 0)
	local launch = if hold.Freed then nil else velocity
	free(context, animal, hold, launch)
	return hold.Model
end

function Hold.Park(context: Context, animal: Animal, target: CFrame, limit: number)
	local hold = animal.Hold
	if not hold then
		return
	end
	animal.Hold = nil
	animal.Anchor:SetAttribute("Victim", 0)
	hold.Cocoon = true
	hold.Align.Position = target.Position
	hold.Turn.CFrame = target.Rotation
	local list = cocoons(animal)
	table.insert(list, hold)
	while #list > limit do
		free(context, animal, table.remove(list, 1) :: Hold, nil)
	end
	listCocoons(animal)
end

function Hold.Cocoons(context: Context, animal: Animal): { Hold }
	local list = cocoons(animal)
	local changed = false
	for index = #list, 1, -1 do
		local hold = list[index]
		if hold.Freed or not hold.Model.Parent then
			table.remove(list, index)
			changed = true
			local player = hold.Rescued
			free(context, animal, hold, nil)
			if hold.Model.Parent and hold.Freed then
				Act.Caption(hold.Model, "Ripped from the silk!")
				Act.Ignore(context, animal, hold.Model)
				local progress = context.Services.ProgressService
				if progress and player and player.Parent then
					progress:Stunt(player, "AnimalRescue", 1)
					progress:Stunt(player, "Rescue", 1)
				end
			end
		end
	end
	if changed then
		listCocoons(animal)
	end
	return list
end

function Hold.Drop(context: Context, animal: Animal)
	for _, hold in cocoons(animal) do
		free(context, animal, hold, nil)
	end
	table.clear(cocoons(animal))
	listCocoons(animal)
end

function Hold.Swallow(part: BasePart?)
	if not part or not part.Parent or not part:GetAttribute("Severed") then
		return
	end
	local pieces = part:GetConnectedParts(true)
	table.insert(pieces, part)
	for _, piece in pieces do
		if
			piece.Parent == part.Parent
			and piece.Name ~= "UpperTorso"
			and piece.Name ~= "HumanoidRootPart"
		then
			piece:SetAttribute("Consumed", true)
			piece.Anchored = true
			piece.Transparency = 1
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
		end
	end
end

function Hold.Bite(context: Context, animal: Animal, every: number): string?
	local hold = animal.Hold
	if not hold or hold.Freed then
		return nil
	end
	hold.Bites += 1
	local model = hold.Model
	local mouth = Act.Mouth(animal)
	local name = Animals.BiteOrder[hold.Bites]
	local part = name and Act.Part(model, name)
	if part then
		Act.Hit(context, part, Body.Tear, 60, Vector3.new(0, 4, 0))
		if part:GetAttribute("Severed") then
			part.Anchored = true
			part.CanCollide = false
			part.CFrame = CFrame.new(mouth) * part.CFrame.Rotation
		end
		local swallowed = part
		task.delay(every * Animals.SwallowShare, function()
			if animal.Hold == hold then
				Hold.Swallow(swallowed)
			end
		end)
	else
		Act.Hit(context, hold.Torso, Body.Sharp, 30, Vector3.zero)
	end
	local kind = if animal.Spec.Water then Wire.Splash else Wire.Gush
	Act.Fx(context, kind, mouth, Vector3.yAxis, if animal.Spec.Water then 3 else 4)
	Act.Fx(context, Wire.Goo, mouth, -Vector3.yAxis, 3)
	if hold.Bites == 1 then
		Act.Say(context, model, "Agony")
	end
	return name
end

function Hold.Finale(context: Context, animal: Animal, swallow: boolean)
	local hold = animal.Hold
	if not hold or hold.Freed then
		return
	end
	local model = hold.Model
	local mouth = Act.Mouth(animal)
	Act.Hit(context, hold.Torso, Body.Crush, 160, Vector3.zero)
	Act.Fx(context, Wire.Gush, mouth, Vector3.yAxis, math.round(4 * Animals.FinaleSpray))
	Act.Fx(context, Wire.Gibs, mouth, Vector3.yAxis, Animals.FinaleGibs)
	if animal.Spec.Water then
		Act.Fx(context, Wire.Splash, mouth, Vector3.yAxis, 8)
	else
		Act.Fx(context, Wire.Goo, Vector3.new(mouth.X, animal.Pen.Floor + 0.2, mouth.Z), Vector3.yAxis, 12)
	end
	Act.Caption(animal.Anchor, `Eaten by the {string.lower(animal.Kind)}`)
	Act.Seen(context, mouth, 70, 8)
	local feeder = hold.Feeder
	local progress = context.Services.ProgressService
	if feeder and progress and feeder.Parent then
		progress:Stunt(feeder, "Feed", 1)
	end
	if feeder and feeder.Parent and context.Now >= context.HeadlineAt then
		context.HeadlineAt = context.Now + 20
		Packets.Headline:Fire(`{feeder.DisplayName} fed a dummy to the {string.lower(animal.Kind)}.`)
	end
	if not swallow then
		return
	end
	local npcs = context.Services.NpcService
	task.delay(0.9, function()
		if animal.Hold == hold then
			Hold.Release(context, animal, nil)
		end
		if model.Parent and not hold.Rescued and npcs.Remove then
			npcs:Remove(model)
		end
	end)
end

function Hold.Rescue(context: Context, animal: Animal): boolean
	local hold = animal.Hold
	if not hold or not hold.Freed then
		return false
	end
	local model = hold.Model
	local player = hold.Rescued
	Hold.Release(context, animal, nil)
	Act.Caption(model, "Rescued!")
	Act.Say(context, model, "Saved")
	Act.Ignore(context, animal, model)
	local progress = context.Services.ProgressService
	if progress and player and player.Parent then
		progress:Stunt(player, "AnimalRescue", 1)
		progress:Stunt(player, "Rescue", 1)
	end
	return true
end

return Hold
