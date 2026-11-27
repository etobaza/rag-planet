--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Shape = require(script.Parent.Parent.Shape)
local Sfx = require(script.Parent.Parent.Sfx)
local Types = require(script.Parent.Parent.Types)
local Debris = require(script.Parent.Debris)
local Materials = require(script.Parent.Materials)
local Pieces = require(script.Parent.Pieces)
local PropTypes = require(script.Parent.Types)
local Standins = require(script.Parent.Standins)

type State = PropTypes.State
type Item = PropTypes.Loose

type Kind = {
	Kit: string,
	Material: string,
	Explosive: boolean,
	Patient: boolean,
	Health: number?,
	Spots: (zone: Types.Zone, random: Random) -> { CFrame },
}

local Loose = {}

local blastRadius = 28
local blastDamage = 62
local blastSpeed = 135
local blastCap = 62
local watchRange = 45
local fragmentKit = "ExplosiveBarrelFragments"
local fragmentLife = 4

local function single(_zone: Types.Zone, random: Random): { CFrame }
	return { CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0) }
end

local kinds: { [string]: Kind } = {
	Crate = {
		Kit = "Crate",
		Material = "Wood",
		Explosive = false,
		Patient = false,
		Health = nil,
		Spots = single,
	},
	CrateStack = {
		Kit = "Crate",
		Material = "Wood",
		Explosive = false,
		Patient = false,
		Health = nil,
		Spots = function(_zone, random)
			local spots = {}
			for x = -1, 1, 2 do
				for z = -1, 1, 2 do
					table.insert(spots, CFrame.new(x * 2.1, 0, z * 2.1))
				end
			end
			table.insert(spots, CFrame.new(0, 4.02, 0) * CFrame.Angles(0, random:NextNumber(-0.4, 0.4), 0))
			return spots
		end,
	},
	Pallets = {
		Kit = "Pallet",
		Material = "Wood",
		Explosive = false,
		Patient = true,
		Health = nil,
		Spots = function(_zone, random)
			local spots = {}
			for level = 0, 4 do
				table.insert(
					spots,
					CFrame.new(0, level * 0.72, 0) * CFrame.Angles(0, random:NextNumber(-0.1, 0.1), 0)
				)
			end
			return spots
		end,
	},
	Barrel = {
		Kit = "Barrel",
		Material = "Metal",
		Explosive = false,
		Patient = false,
		Health = nil,
		Spots = single,
	},
	Cones = {
		Kit = "Cone",
		Material = "Rubber",
		Explosive = false,
		Patient = true,
		Health = 0,
		Spots = function(zone, _random)
			local spots = {}
			local along = if zone.W >= zone.D then Vector3.xAxis else Vector3.zAxis
			local length = math.max(zone.W, zone.D)
			for index = 0, 4 do
				table.insert(spots, CFrame.new(along * (-length / 2 + length * (index + 0.5) / 5)))
			end
			return spots
		end,
	},
	ExplosiveBarrel = {
		Kit = "ExplosiveBarrel",
		Material = "Metal",
		Explosive = true,
		Patient = false,
		Health = 20,
		Spots = single,
	},
	ExplosiveBarrels = {
		Kit = "ExplosiveBarrel",
		Material = "Metal",
		Explosive = true,
		Patient = false,
		Health = 20,
		Spots = function(_zone, random)
			local spots = {}
			for column = 0, 3 do
				for row = -1, 1, 2 do
					local jitter = Vector3.new(random:NextNumber(-0.6, 0.6), 0, random:NextNumber(-0.6, 0.6))
					table.insert(spots, CFrame.new(Vector3.new(-7.5 + column * 5, 0, row * 3.5) + jitter))
				end
			end
			return spots
		end,
	},
}

local function playerFrom(value: any): Player?
	return if type(value) == "number" then Players:GetPlayerByUserId(value) else nil
end

local function assemble(model: Model): (BasePart, { PropTypes.Saved }, { BasePart })
	local root = model.PrimaryPart
	local main: BasePart? = nil
	local biggest = -1
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= root and child:GetAttribute("Owner") == nil then
			local volume = child.Size.X * child.Size.Y * child.Size.Z
			if volume > biggest then
				main, biggest = child, volume
			end
		end
	end
	local core = assert(main, `{model.Name} has no prop part`)
	local saved: { PropTypes.Saved } = {}
	local hits: { BasePart } = {}
	for _, child in model:GetChildren() do
		if not child:IsA("BasePart") or child == root then
			continue
		end
		if child ~= core and child:GetAttribute("Owner") == nil then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "PropWeld"
			weld.Part0 = core
			weld.Part1 = child
			weld.Parent = child
			child.Massless = true
		end
		if child.CanQuery then
			child.CanTouch = true
			table.insert(hits, child)
		end
	end
	core.Anchored = false
	table.insert(saved, Pieces.Snapshot(core))
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= root and child ~= core then
			child.Anchored = false
			table.insert(saved, Pieces.Snapshot(child))
		end
	end
	return core, saved, hits
end

local function watched(item: Item): boolean
	local at = item.Main.Position
	local home = item.Parts[1].CFrame.Position
	for _, player in Players:GetPlayers() do
		local root = Crowd.Root(player)
		if root then
			for _, spot in { at, home } do
				local offset = spot - root.Position
				local distance = offset.Magnitude
				if
					distance < 8 or (distance < watchRange and root.CFrame.LookVector:Dot(offset.Unit) > 0.3)
				then
					return true
				end
			end
		end
	end
	return false
end

local function setHealth(item: Item, value: number)
	item.Health = value
	if item.Max > 0 and item.Model.Parent then
		item.Model:SetAttribute("Health", math.round(value))
	end
end

function Loose.Home(item: Item)
	Pieces.Restore(item.Parts)
	item.Splintered, item.Exploding = false, false
	item.BrokenAt = nil
	setHealth(item, item.Max)
end

local function keeper(state: State)
	if state.KeeperJob then
		return
	end
	state.KeeperJob = Jobs.Every(state.Context, "Props Keeper", 5, function()
		local now = os.clock()
		local pending = false
		for _, item in state.Loose do
			if item.Exploding then
				pending = true
				continue
			end
			local away = item.Splintered or (item.Main.Position - item.Parts[1].CFrame.Position).Magnitude > 3
			if not away then
				item.BrokenAt = nil
				continue
			end
			pending = true
			local since = item.BrokenAt or now
			item.BrokenAt = since
			local wait = if item.Splintered then 20 elseif item.Patient then 10 else 60
			if now - since >= wait and not watched(item) then
				Loose.Home(item)
			end
		end
		if not pending then
			state.KeeperJob = nil
		end
		return pending
	end)
end

local function splinter(state: State, item: Item)
	if item.Splintered then
		return
	end
	item.Splintered = true
	item.BrokenAt = os.clock()
	local at = item.Main.Position
	Crowd.Fx(state.Context, Wire.Break, at, Vector3.yAxis, Materials.Break(item.Material))
	Pieces.Hide(item.Parts)
	keeper(state)
end

local function clearFragments(item: Item)
	local fragments = item.Fragments
	if fragments then
		fragments:Destroy()
		item.Fragments = nil
	end
end

local function burst(state: State, item: Item, token: number, origin: CFrame, velocity: Vector3)
	local kit = state.Context.Kit
	if token ~= item.Token or not item.Exploding or not kit or not Debris.Room(state) then
		return
	end
	local fragments: Model? = kit.Spawn(fragmentKit, origin, state.Folder)
	if not fragments then
		return
	end
	if
		token ~= item.Token
		or not item.Exploding
		or not item.Model.Parent
		or Materials.Take(state.Bucket, os.clock(), 5) < 5
	then
		fragments:Destroy()
		return
	end
	clearFragments(item)
	item.Fragments = fragments
	local random = state.Context.Random
	local root = fragments.PrimaryPart
	for _, part in fragments:GetChildren() do
		if not part:IsA("BasePart") or part == root then
			continue
		end
		part.CollisionGroup = "SandboxDebris"
		part.CanTouch = false
		part.Anchored = false
		part:SetNetworkOwner(nil)
		local offset = origin:PointToObjectSpace(part.Position)
		local radial = origin:VectorToWorldSpace(Vector3.new(offset.X, 0, offset.Z))
		local lid = part.Name == "Lid"
		local lateral = if lid or radial.Magnitude < 0.01 then origin.RightVector else radial.Unit
		part.AssemblyLinearVelocity = velocity * 0.3
			+ lateral * (if lid then 5 else random:NextNumber(15, 23))
			+ Vector3.yAxis * (if lid then 30 else random:NextNumber(13, 24))
		part.AssemblyAngularVelocity =
			Vector3.new(random:NextNumber(-7, 7), random:NextNumber(-6, 6), random:NextNumber(-7, 7))
	end
	task.delay(fragmentLife, function()
		if item.Fragments == fragments then
			clearFragments(item)
		end
	end)
end

function Loose.Detonate(state: State, item: Item, by: Player?, delay: number)
	if item.Exploding or item.Splintered then
		return
	end
	item.Exploding = true
	item.Token += 1
	local token = item.Token
	local context = state.Context
	if delay >= 0.1 then
		Sfx.Play(context, item.Main, "Blast", "Fuse", 0.6)
	end
	task.delay(delay, function()
		if token ~= item.Token or not item.Main.Parent then
			return
		end
		local center = item.Main.Position
		local origin = item.Main.CFrame * item.Origin
		local velocity = item.Main.AssemblyLinearVelocity
		Pieces.Hide(item.Parts)
		local combat = context.Services.CombatService
		combat.Hits.Explode(
			combat:Context(),
			center,
			blastRadius,
			Materials.Kinds.Blast,
			blastDamage,
			blastSpeed / Sandbox.ImpulseScale,
			by,
			blastCap
		)
		Crowd.Fx(context, Wire.Smoke, center, Vector3.yAxis, 14)
		Crowd.Shake(context, center, 0.55)
		Crowd.Seen(context, center, "Blast", 90, nil)
		task.defer(burst, state, item, token, origin, velocity)
		if by then
			context.Stunt(by, "Barrel")
		end
		for _, other in state.Loose do
			if
				other ~= item
				and other.Explosive
				and not other.Exploding
				and not other.Splintered
				and (other.Main.Position - center).Magnitude <= blastRadius
			then
				Loose.Detonate(state, other, by, context.Random:NextNumber(0.1, 0.25))
			end
		end
		task.delay(1, function()
			if token == item.Token then
				Loose.Home(item)
			end
		end)
	end)
end

local function damaged(state: State, item: Item, value: number, by: Player?)
	if item.Max <= 0 or item.Splintered or item.Exploding then
		return
	end
	item.Health = value
	if value > 0 then
		keeper(state)
		return
	end
	if item.Explosive then
		Loose.Detonate(state, item, by, state.Context.Random:NextNumber(0.06, 0.18))
	else
		splinter(state, item)
	end
end

local function impact(state: State, item: Item, other: BasePart)
	local now = os.clock()
	if now - item.Touched < 0.25 or item.Splintered or item.Exploding then
		return
	end
	item.Touched = now
	keeper(state)
	local speed = (other.AssemblyLinearVelocity - item.Main.AssemblyLinearVelocity).Magnitude
	if item.Max <= 0 or speed < 24 or (item.Explosive and speed < 60) then
		return
	end
	local body = Crowd.Npc(other) ~= nil or Crowd.Victim(other) ~= nil
	local mass = if body then 14 else math.max(other.AssemblyMass, item.Main.AssemblyMass)
	local damage = Materials.Damage(item.Material, Materials.Kinds.Blunt, Materials.Impact(speed, mass))
	if damage > 0 then
		setHealth(item, item.Health - damage)
		damaged(state, item, item.Health, nil)
	end
end

local function build(state: State, zone: Types.Zone, kind: Kind, offset: CFrame, index: number): Item
	local context = state.Context
	local builder = Standins.Get(kind.Kit)
	local place = Shape.Place(context, zone) * offset
	local model = Shape.Spawn(context, kind.Kit, place, context.Root, function(made: Model)
		if builder then
			builder(made)
		end
	end)
	model.Name = zone.Name .. "_" .. index
	local main, saved, hits = assemble(model)
	local max = kind.Health or Materials.PieceHealth(kind.Material, main.Size.X * main.Size.Y * main.Size.Z)
	local item: Item = {
		Name = model.Name,
		Kind = zone.Model or zone.Name,
		Model = model,
		Main = main,
		Parts = saved,
		Material = kind.Material,
		Max = max,
		Health = max,
		Explosive = kind.Explosive,
		Exploding = false,
		Fragments = nil,
		Origin = main.CFrame:ToObjectSpace(model:GetPivot()),
		Splintered = false,
		BrokenAt = nil,
		Patient = kind.Patient,
		Token = 0,
		Touched = 0,
		Connections = {},
	}
	setHealth(item, max)
	if kind.Explosive then
		model:SetAttribute("Explosive", true)
	end
	table.insert(
		item.Connections,
		model:GetAttributeChangedSignal("Health"):Connect(function()
			local value = model:GetAttribute("Health")
			if type(value) == "number" and math.abs(value - item.Health) > 0.01 then
				damaged(state, item, value, playerFrom(model:GetAttribute("HitBy")))
			end
		end)
	)
	for _, hit in hits do
		table.insert(
			item.Connections,
			hit.Touched:Connect(function(other: BasePart)
				impact(state, item, other)
			end)
		)
	end
	table.insert(state.Loose, item)
	return item
end

function Loose.Supports(name: string): boolean
	return kinds[name] ~= nil
end

function Loose.Build(state: State, zone: Types.Zone): Types.Machine?
	local kind = kinds[zone.Model or ""]
	if not kind then
		return nil
	end
	local items: { Item } = {}
	for index, offset in kind.Spots(zone, state.Context.Random) do
		table.insert(items, build(state, zone, kind, offset, index))
	end
	return {
		Name = zone.Name,
		Model = if items[1] then items[1].Model else nil,
		Reset = function()
			for _, item in items do
				item.Token += 1
				clearFragments(item)
				Loose.Home(item)
			end
		end,
		Stop = function()
			for _, item in items do
				item.Token += 1
				clearFragments(item)
				for _, connection in item.Connections do
					connection:Disconnect()
				end
				table.clear(item.Connections)
			end
		end,
	}
end

return Loose
