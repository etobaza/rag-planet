--!strict

local GeometryService = game:GetService("GeometryService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fracture = require(ReplicatedStorage.Sandbox.Fracture)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Types = require(script.Parent.Parent.Types)
local Materials = require(script.Parent.Materials)
local Pieces = require(script.Parent.Pieces)
local PropTypes = require(script.Parent.Types)
local Support = require(script.Parent.Support)
local Rubble = require(script.Parent.Parent.Parent.Parent.Utils.Rubble)

type State = PropTypes.State
type Chunk = PropTypes.Chunk
type Section = PropTypes.Section
type Structure = PropTypes.Structure

local Structures = {}

local kinds = Materials.Kinds
local regrowSeconds = 120
local regrowRange = 60
local bodySpeed = 24
local bodyMass = 14
local crashShare = 0.009
local crashRehit = 0.3
local waveSeconds = 0.1
local throwMin, throwMax = 5, 70
local blastBase, blastPer, blastMax, blastLift, blastSpin = 22, 0.55, 120, 0.42, 11
local blastMass, blastLight, blastThrough, blastBack = 7, 1.15, 1.1, 0.3
local towerTip = 0.55
local splitWait, splitCuts, splitReserve, splitBig = 0.5, 8, 2, 2.4
local chipThick, chipShare, splitTouch, parted = 0.12, 0.03, 0.06, 0.4
local biteBase, bitePer = 0.5, 0.3
local splits: { [string]: number } = { Wood = 5, Brick = 5, Concrete = 6, Stone = 5, Glass = 12, Ice = 9 }
local blunt = { [kinds.Blunt] = true, [kinds.Crush] = true, [kinds.Fall] = true }
local density: { [string]: number } = { Wood = 0.4, Brick = 0.45, Concrete = 0.6, Stone = 0.9, Glass = 0.5 }
local feel: { [string]: { number } } = {
	Wood = { 0.7, 0.6, 0.12 },
	Brick = { 1.9, 0.7, 0.03 },
	Concrete = { 2.4, 0.75, 0.03 },
	Stone = { 2.7, 0.85, 0.02 },
	Glass = { 2.4, 0.4, 0.05 },
}

local function playerFrom(value: any): Player?
	return if type(value) == "number" then Players:GetPlayerByUserId(value) else nil
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude

local function spin(random: Random, size: number): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * size
end

local function sync(structure: Structure)
	local sum = 0
	for index, chunk in structure.Chunks do
		if structure.Held[index] then
			sum += chunk.Health
		end
	end
	structure.Health = math.round(sum)
	if structure.Model.Parent then
		structure.Model:SetAttribute("Health", structure.Health)
	end
end

local function open(structure: Structure, section: Section?)
	if not section or section.Open then
		return
	end
	section.Open = true
	Pieces.Hide(section.Parts)
	for _, chunk in section.Chunks do
		if structure.Held[chunk.Index] then
			Pieces.Restore({ chunk.Saved })
		end
	end
end

local function send(
	structure: Structure,
	members: { Chunk },
	velocity: Vector3,
	turn: Vector3,
	burst: boolean
)
	local model = structure.Model
	local indices: { number } = {}
	for _, chunk in members do
		Pieces.Hide({ chunk.Saved })
		local material = Materials.Get(chunk.Material)
		if material.Brittle then
			Rubble.Send(
				model,
				{ chunk.Index },
				velocity,
				Vector3.zero,
				Rubble.Shards(math.min(5, material.Shards))
			)
		elseif burst and material.Shards > 0 then
			Rubble.Send(model, { chunk.Index }, velocity, turn, Rubble.Shards(material.Shards))
		else
			table.insert(indices, chunk.Index)
		end
	end
	local flags = (if #indices > 1 then Rubble.Split else 0) + (if structure.Tower then Rubble.Sticky else 0)
	Rubble.Send(model, indices, velocity, turn, flags)
end

local function clear(state: State, structure: Structure): boolean
	local at = structure.Model:GetPivot().Position
	for _, player in Players:GetPlayers() do
		local root = Crowd.Root(player)
		if root and (root.Position - at).Magnitude < regrowRange then
			return false
		end
	end
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, row in structure.Rows do
		low, high = low:Min(row.Low), high:Max(row.High)
	end
	local models =
		Crowd.Query(state.Context, structure.Space * CFrame.new((low + high) / 2), high - low, false)
	return #models == 0
end

local function regrow(state: State)
	if state.RebuildJob then
		return
	end
	state.RebuildJob = Jobs.Every(state.Context, "Props Rebuild", 15, function()
		local now = os.clock()
		local pending = false
		for _, structure in state.Structures do
			local brokenAt = structure.BrokenAt
			if brokenAt then
				pending = true
				if now - brokenAt >= regrowSeconds and clear(state, structure) then
					Structures.Rebuild(state, structure)
				end
			end
		end
		if not pending then
			state.RebuildJob = nil
		end
		return pending
	end)
end

local function crumble(state: State, chunk: Chunk, velocity: Vector3, turn: Vector3?)
	local structure = chunk.Owner
	structure.Held[chunk.Index] = nil
	chunk.Health = 0
	open(structure, chunk.Section)
	local direction = if velocity.Magnitude > 0.05 then velocity.Unit else Vector3.yAxis
	Crowd.Fx(state.Context, Wire.Break, chunk.Part.Position, direction, Materials.Break(chunk.Material))
	send(structure, { chunk }, velocity, turn or spin(state.Context.Random, 9), true)
	structure.BrokenAt = structure.BrokenAt or os.clock()
	regrow(state)
end

local function hurt(state: State, chunk: Chunk, dealt: number, velocity: Vector3, turn: Vector3?): boolean
	if dealt <= 0 or not chunk.Owner.Held[chunk.Index] then
		return false
	end
	chunk.Health -= dealt
	if chunk.Health <= 0 then
		crumble(state, chunk, velocity, turn)
		return true
	end
	return false
end

local function thrown(chunk: Chunk, direction: Vector3, power: number): Vector3
	local speed = math.clamp(power / math.max(chunk.Mass, 0.2) * 0.5, throwMin, throwMax)
	return (direction + Vector3.new(0, 0.2, 0)) * speed
end

local function crush(state: State, structure: Structure, at: CFrame, size: Vector3, by: Player?)
	local context = state.Context
	local models, players = Crowd.Query(context, at, size + Vector3.new(2, 3, 2), true)
	for index, model in models do
		if index > 8 then
			break
		end
		Crowd.Hurt(context, model, nil, kinds.Crush, 32, Vector3.zero, by)
		context.Services.NpcService:Ragdoll(model)
		Crowd.Caption(model, "Buried under the rubble!")
		Crowd.Say(context, model, "Hurt")
	end
	for _, player in players do
		Crowd.Knock(context, player, Vector3.new(0, -14, 0), "Crate")
	end
	Crowd.Shake(context, at.Position, if structure.Tower then 0.4 else 0.25)
	Crowd.Fx(context, Wire.Dust, at.Position, Vector3.yAxis, 30)
end

local function fall(state: State, structure: Structure, list: { Chunk }, velocity: Vector3, by: Player?)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, chunk in list do
		local row = structure.Rows[chunk.Index]
		low, high = low:Min(row.Low), high:Max(row.High)
	end
	local size = high - low
	local centre = structure.Space * CFrame.new((low + high) / 2)
	ground.FilterDescendantsInstances = { structure.Model }
	local hit = workspace:Raycast(centre.Position, Vector3.new(0, -200, 0), ground)
	local height = if hit then math.max(0, centre.Position.Y - size.Y / 2 - hit.Position.Y) else 0
	local gravity = workspace.Gravity
	local rise = math.max(velocity.Y, 0)
	local seconds = (rise + math.sqrt(rise * rise + 2 * gravity * height)) / gravity + 0.1
	local landing = centre + Vector3.new(velocity.X * seconds, -height, velocity.Z * seconds)
	local token = structure.Token
	task.delay(seconds, function()
		if structure.Token == token then
			crush(state, structure, landing, size, by)
		end
	end)
end

local function drop(
	state: State,
	structure: Structure,
	members: { number },
	velocity: Vector3,
	turn: Vector3,
	by: Player?
)
	local chunks = structure.Chunks
	local count: { [Section]: number } = {}
	for _, index in members do
		local section = chunks[index].Section
		if section then
			count[section] = (count[section] or 0) + 1
		end
	end
	local whole = false
	for section, total in count do
		if section.Main and not section.Open and total == #section.Chunks then
			section.Open = true
			Pieces.Hide(section.Parts)
			whole = true
		end
	end
	local list: { Chunk } = {}
	for _, index in members do
		structure.Held[index] = nil
		table.insert(list, chunks[index])
	end
	for _, chunk in list do
		open(structure, chunk.Section)
	end
	if #list == 0 then
		return
	end
	send(structure, list, velocity, turn, false)
	if whole or #list >= 4 then
		fall(state, structure, list, velocity, by)
	end
	structure.BrokenAt = structure.BrokenAt or os.clock()
	regrow(state)
end

local function volumeOf(structure: Structure, members: { number }): number
	local sum = 0
	for _, index in members do
		sum += Support.Volume(structure.Rows[index])
	end
	return sum
end

local function collapsed(state: State, structure: Structure, members: { number })
	if volumeOf(structure, members) < Support.Big then
		return
	end
	local at = structure.Chunks[members[1]].Part.Position
	Crowd.Fx(state.Context, Wire.Dust, at, Vector3.yAxis, 24)
	Crowd.Seen(state.Context, at, "Blast", 60, nil)
end

local function topple(state: State, structure: Structure, by: Player?): boolean
	local rows, held = structure.Rows, structure.Held
	local course, dx, dz = Support.Collapse(rows, held, Support.Keep)
	if not course then
		return false
	end
	local top = 0
	local groups: { [string]: { number } } = {}
	local names: { string } = {}
	for index, row in rows do
		if row.Course == course then
			top = math.max(top, row.High.Y)
		elseif held[index] and row.Course > course then
			local section = structure.Chunks[index].Section
			local key = if section then section.Name else tostring(row.Course)
			if not groups[key] then
				groups[key] = {}
				table.insert(names, key)
			end
			table.insert(groups[key], index)
		end
	end
	if #names == 0 then
		return false
	end
	local random = state.Context.Random
	local space = structure.Space
	local pivot = space:PointToWorldSpace(Vector3.new(0, top, 0))
	local missing = space:VectorToWorldSpace(Vector3.new(dx, 0, dz))
	local axis = if missing.Magnitude > 0.5
		then Vector3.new(0, 1, 0):Cross(missing.Unit) * towerTip
		else Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * towerTip * 0.25
	for _, name in names do
		local members = groups[name]
		local weighted, mass = Vector3.zero, 0
		for _, index in members do
			local chunk = structure.Chunks[index]
			weighted += chunk.Part.Position * chunk.Mass
			mass += chunk.Mass
		end
		local centre = weighted / math.max(mass, 1e-3)
		drop(state, structure, members, axis:Cross(centre - pivot), axis, by)
	end
	Crowd.Fx(state.Context, Wire.Dust, pivot, Vector3.yAxis, 30)
	Crowd.Shake(state.Context, pivot, 0.2)
	Crowd.Seen(state.Context, pivot, "Blast", 80, nil)
	return true
end

local function waves(state: State, structure: Structure, by: Player?)
	if structure.Collapse then
		return
	end
	local token = structure.Token
	structure.Collapse = Jobs.Every(state.Context, "Props Collapse", waveSeconds, function(): boolean
		if token ~= structure.Token then
			structure.Collapse = nil
			return false
		end
		local active = structure.Tower and topple(state, structure, by)
		local loose = Support.Unsupported(structure.Rows, structure.Held, structure.Order)
		local random = state.Context.Random
		for _, index in loose do
			local chunk = structure.Chunks[index]
			structure.Held[index] = nil
			open(structure, chunk.Section)
			local nudge = Vector3.new(random:NextNumber(-1.5, 1.5), 0, random:NextNumber(-1.5, 1.5))
			send(structure, { chunk }, nudge, spin(random, 2), false)
		end
		if #loose > 0 then
			collapsed(state, structure, loose)
			sync(structure)
		end
		active = active or #loose > 0
		if not active then
			structure.Collapse = nil
		end
		return active
	end)
end

local function settle(state: State, structure: Structure, direction: Vector3, by: Player?)
	if not structure.Glue then
		waves(state, structure, by)
		return
	end
	local fallen = Support.Closure(structure.Rows, structure.Held, structure.Order)
	if #fallen == 0 then
		return
	end
	local random = state.Context.Random
	for _, group in Support.Clusters(structure.Rows, fallen) do
		drop(state, structure, group, direction * 2 + spin(random, 1), spin(random, 1.8), by)
	end
	collapsed(state, structure, fallen)
end

local function crash(state: State, structure: Structure, other: BasePart)
	if other.Anchored then
		return
	end
	local velocity = other.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	if speed < bodySpeed then
		return
	end
	local root = other.AssemblyRootPart or other
	local now = os.clock()
	if now - (structure.Crash[root] or 0) < crashRehit then
		return
	end
	for key, at in structure.Crash do
		if now - at >= crashRehit then
			structure.Crash[key] = nil
		end
	end
	structure.Crash[root] = now
	local victim = Crowd.Victim(other)
	local body = victim ~= nil or Crowd.Npc(other) ~= nil
	local mass = if body then bodyMass else math.min(other.AssemblyMass, 400)
	local budget = crashShare * mass * speed * speed
	local keep = if body then 1.25 else 0.85
	local space = structure.Space
	local from = space:PointToObjectSpace(other.Position)
	local ahead = from + space:VectorToObjectSpace(velocity * 0.12)
	local pad = Vector3.new(3, 3.5, 3)
	local low, high = from:Min(ahead) - pad, from:Max(ahead) + pad
	local hits: { number } = {}
	for index, row in structure.Rows do
		if
			structure.Held[index]
			and row.Low.X <= high.X
			and low.X <= row.High.X
			and row.Low.Y <= high.Y
			and low.Y <= row.High.Y
			and row.Low.Z <= high.Z
			and low.Z <= row.High.Z
		then
			table.insert(hits, index)
		end
	end
	local function distance(index: number): number
		local row = structure.Rows[index]
		return ((row.Low + row.High) / 2 - from).Magnitude
	end
	table.sort(hits, function(a: number, b: number): boolean
		return distance(a) < distance(b)
	end)
	local random = state.Context.Random
	local used, broke = 0, 0
	for _, index in hits do
		if used >= budget then
			break
		end
		local chunk = structure.Chunks[index]
		local take = math.max(Materials.Multiplier(chunk.Material, kinds.Blunt), 0.05)
		local spend = math.min(chunk.Health / take, budget - used)
		used += spend
		local away = chunk.Part.Position - other.Position
		local spread = (if away.Magnitude > 0.05 then away.Unit else Vector3.zero) * 0.25
			+ Vector3.new(0, 0.25, 0)
		local fling = velocity * keep * random:NextNumber(0.7, 1.1) + spread * speed
		if hurt(state, chunk, spend * take, fling, nil) then
			broke += 1
		end
	end
	if broke > 0 then
		settle(state, structure, velocity.Unit, victim)
		sync(structure)
		if broke >= 3 then
			Crowd.Shake(state.Context, other.Position, 0.25)
			Crowd.Seen(state.Context, other.Position, "Blast", 50, nil)
		end
	end
end

local function watch(state: State, structure: Structure, part: BasePart)
	part.CanTouch = true
	table.insert(
		structure.Connections,
		part.Touched:Connect(function(other: BasePart)
			crash(state, structure, other)
		end)
	)
end

local function biteOf(weight: number?): number
	return biteBase + (weight or 1) * bitePer
end

local function adopt(state: State, structure: Structure, parent: Chunk, part: BasePart, held: boolean): Chunk
	local index = #structure.Chunks + 1
	local saved = parent.Saved
	part.Name = parent.Name
	part.Anchored = true
	part.CanCollide = saved.CanCollide
	part.CanQuery = saved.CanQuery
	part.CanTouch = saved.CanTouch
	part.CastShadow = parent.Part.CastShadow
	part.CollisionGroup = saved.Group
	part.CustomPhysicalProperties = parent.Part.CustomPhysicalProperties
	part.Transparency = saved.Transparency
	part.Parent = structure.Model
	Rubble.Mark(part, index)
	local low, high = Pieces.Bounds(part, structure.Space)
	local size = high - low
	local chunk: Chunk = {
		Index = index,
		Name = parent.Name,
		Kind = parent.Kind,
		Section = parent.Section,
		Part = part,
		Saved = Pieces.Snapshot(part),
		Material = parent.Material,
		Max = parent.Max,
		Health = parent.Max * parted,
		Mass = size.X * size.Y * size.Z * (density[parent.Material] or 0.5),
		Owner = structure,
		Cuts = parent.Cuts + 1,
	}
	structure.Chunks[index] = chunk
	structure.Rows[index] = {
		Kind = parent.Kind,
		Low = low,
		High = high,
		Under = {},
		Course = structure.Rows[parent.Index].Course,
	}
	local section = parent.Section
	if section then
		table.insert(section.Chunks, chunk)
	end
	state.ChunkByPart[part] = chunk
	if held then
		structure.Held[index] = true
		part:SetAttribute("Breakable", chunk.Max)
		watch(state, structure, part)
	end
	return chunk
end

local function swap(
	state: State,
	chunk: Chunk,
	pieces: { BasePart },
	sites: { [BasePart]: number },
	distances: { number },
	bite: number,
	velocity: Vector3,
	point: Vector3,
	by: Player?
)
	local structure = chunk.Owner
	local size = chunk.Part.Size
	local volume = size.X * size.Y * size.Z
	open(structure, chunk.Section)
	structure.Held[chunk.Index] = nil
	chunk.Health = 0
	Pieces.Hide({ chunk.Saved })
	local fresh: { number } = {}
	local flying: { Chunk } = {}
	for _, piece in pieces do
		local extent = piece.Size
		local site = sites[piece]
		local tiny = math.min(extent.X, extent.Y, extent.Z) < chipThick
			or extent.X * extent.Y * extent.Z < volume * chipShare
		local near = site == 1 or (site ~= nil and (distances[site] or math.huge) <= bite)
		local adopted = adopt(state, structure, chunk, piece, not (tiny or near))
		if tiny or near then
			table.insert(flying, adopted)
		else
			table.insert(fresh, adopted.Index)
		end
	end
	Support.Carve(structure.Rows, chunk.Index, fresh, splitTouch)
	structure.Order = Support.Order(structure.Rows)
	local random = state.Context.Random
	for _, piece in flying do
		local away = piece.Part.Position - point
		local push = if away.Magnitude > 0.05 then away.Unit * 4 else Vector3.zero
		send(structure, { piece }, velocity + push + spin(random, 2), spin(random, 9), false)
	end
	local direction = if velocity.Magnitude > 0.05 then velocity.Unit else Vector3.yAxis
	Crowd.Fx(state.Context, Wire.Break, point, -direction, Materials.Break(chunk.Material))
	structure.BrokenAt = structure.BrokenAt or os.clock()
	regrow(state)
	settle(state, structure, direction, by)
	sync(structure)
end

local function fragments(result: any): ({ BasePart }, { [BasePart]: number })
	local pieces: { BasePart } = {}
	local sites: { [BasePart]: number } = {}
	if type(result) ~= "table" then
		return pieces, sites
	end
	for _, entry in result do
		local item = if typeof(entry) == "Instance" then entry else entry.Instance
		if typeof(item) == "Instance" and item:IsA("BasePart") then
			table.insert(pieces, item)
			if typeof(entry) ~= "Instance" then
				sites[item] = entry.Index
			end
		end
	end
	return pieces, sites
end

local function refine(
	state: State,
	chunk: Chunk,
	point: Vector3,
	bite: number,
	velocity: Vector3,
	by: Player?
): boolean
	local structure = chunk.Owner
	local least = splits[chunk.Material] or 0
	local part = chunk.Part
	local size = part.Size
	local middle = size.X
		+ size.Y
		+ size.Z
		- math.min(size.X, size.Y, size.Z)
		- math.max(size.X, size.Y, size.Z)
	if
		least <= 0
		or chunk.Cuts >= splitCuts - splitReserve
		or structure.Pending[chunk.Index]
		or middle < splitBig * bite
		or Materials.Take(state.Split, os.clock(), 1) < 1
	then
		return false
	end
	local home = part.CFrame
	local hit = home:PointToObjectSpace(point)
	local sites, distances = Fracture.Sites(
		Fracture.Seed(structure.Name, chunk.Index, hit),
		size,
		hit,
		Fracture.Count(size, least)
	)
	local world: { Vector3 } = {}
	for index, site in sites do
		world[index] = home:PointToWorldSpace(site)
	end
	local template = part:Clone()
	template:ClearAllChildren()
	template.Transparency = chunk.Saved.Transparency
	structure.Pending[chunk.Index] = true
	local token, asked = structure.Token, os.clock()
	task.spawn(function()
		local ok, result = pcall(
			GeometryService.FragmentAsync,
			GeometryService,
			template,
			world,
			{ SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Box }
		)
		template:Destroy()
		structure.Pending[chunk.Index] = nil
		local pieces, siteOf = fragments(if ok then result else nil)
		local current = structure.Token == token and structure.Held[chunk.Index] == true
		if #pieces >= 2 and current and os.clock() - asked <= splitWait then
			swap(state, chunk, pieces, siteOf, distances, bite, velocity, point, by)
			return
		end
		for _, piece in pieces do
			piece:Destroy()
		end
		if current then
			crumble(state, chunk, velocity, nil)
			settle(state, structure, if velocity.Magnitude > 0.05 then velocity.Unit else Vector3.yAxis, by)
			sync(structure)
		end
	end)
	return true
end

local function warm(structure: Structure)
	for index = 1, structure.Base do
		local part = structure.Chunks[index].Part
		if not splits[structure.Chunks[index].Material] or structure.Model.Parent == nil then
			continue
		end
		local template = part:Clone()
		template:ClearAllChildren()
		local home, size = template.CFrame, template.Size
		local ok, result = pcall(
			GeometryService.FragmentAsync,
			GeometryService,
			template,
			{ home:PointToWorldSpace(size * 0.25), home:PointToWorldSpace(-size * 0.25) },
			{ SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Box }
		)
		template:Destroy()
		for _, piece in (fragments(if ok then result else nil)) do
			piece:Destroy()
		end
		task.wait(0.05)
	end
end

local function splash(
	state: State,
	chunk: Chunk,
	point: Vector3,
	kind: number,
	amount: number,
	direction: Vector3
)
	local structure = chunk.Owner
	local reach = math.clamp(amount / 40, 0.35, 2.1)
	local here = structure.Space:PointToObjectSpace(point)
	for index, other in structure.Chunks do
		if other == chunk or not structure.Held[index] then
			continue
		end
		local row = structure.Rows[index]
		local distance = Support.BoxDistance(here, row.Low, row.High)
		if distance < reach then
			local share = 1 - distance / reach
			local away = other.Part.Position - point
			local push = if away.Magnitude > 0.05 then (direction + away.Unit * 0.5).Unit else direction
			hurt(
				state,
				other,
				Materials.Damage(other.Material, kind, amount * share),
				thrown(other, push, amount * 2 * share),
				nil
			)
		end
	end
end

local function chip(state: State, chunk: Chunk, point: Vector3?, direction: Vector3)
	if Materials.Take(state.Carve, os.clock(), 1) > 0 then
		Crowd.Fx(
			state.Context,
			Wire.Break,
			point or chunk.Part.Position,
			-direction,
			Materials.Get(chunk.Material).Code
		)
	end
end

function Structures.Hit(
	state: State,
	chunk: Chunk,
	kind: number?,
	amount: number,
	point: Vector3?,
	push: Vector3?,
	by: Player?,
	weight: number?
)
	local structure = chunk.Owner
	if not structure.Held[chunk.Index] or amount <= 0 or structure.Pending[chunk.Index] then
		return
	end
	local dealt = Materials.Damage(chunk.Material, kind, amount)
	if dealt <= 0 then
		return
	end
	local position = chunk.Part.Position
	local direction = if push and push.Magnitude > 0.05
		then push.Unit
		elseif point and (position - point).Magnitude > 0.05 then (position - point).Unit
		else structure.Space.LookVector
	local velocity = thrown(chunk, direction, amount * 2)
	if
		point
		and kind
		and blunt[kind]
		and chunk.Health - dealt <= 0
		and refine(state, chunk, point, biteOf(weight), velocity, by)
	then
		splash(state, chunk, point, kind, amount, direction)
		sync(structure)
		return
	end
	local broke = hurt(state, chunk, dealt, velocity, nil)
	if point and kind and blunt[kind] then
		splash(state, chunk, point, kind, amount, direction)
	end
	if not broke then
		chip(state, chunk, point, direction)
	end
	settle(state, structure, direction, by)
	sync(structure)
end

function Structures.Blast(
	state: State,
	center: Vector3,
	radius: number,
	damage: number,
	kind: number,
	by: Player?
)
	local random = state.Context.Random
	for _, structure in state.Structures do
		local space = structure.Space
		local here = space:PointToObjectSpace(center)
		local thin = structure.Thin
		local middle = space.Position
		local broke = 0
		for index, chunk in structure.Chunks do
			if not structure.Held[index] then
				continue
			end
			local row = structure.Rows[index]
			local share = Support.BlastShare(Support.BoxDistance(here, row.Low, row.High), radius)
			if share <= 0 then
				continue
			end
			local away = chunk.Part.Position - center
			local direction = if away.Magnitude > 0.05 then away.Unit else Vector3.yAxis
			if thin then
				local side = if (middle - center):Dot(thin) >= 0 then 1 else -1
				if random:NextNumber() < blastBack then
					side = -side
				end
				direction = (direction + thin * side * blastThrough).Unit
			end
			local weight = math.min((blastMass / math.max(chunk.Mass, 1e-3)) ^ (1 / 3), blastLight)
			local speed = math.min((blastBase + damage * blastPer) * share, blastMax)
				* weight
				* random:NextNumber(0.75, 1.15)
			local velocity = (direction + Vector3.new(0, blastLift, 0)).Unit * speed
			local dealt = Materials.Damage(chunk.Material, kind, damage * share)
			if hurt(state, chunk, dealt, velocity, spin(random, blastSpin * share)) then
				broke += 1
			end
		end
		if broke > 0 then
			settle(state, structure, Vector3.zero, by)
			sync(structure)
			if broke >= 6 then
				Crowd.Seen(state.Context, middle, "Blast", 70, nil)
			end
		end
	end
end

local function physical(part: BasePart, material: string)
	local values = feel[material]
	if values then
		part.CustomPhysicalProperties = PhysicalProperties.new(values[1], values[2], values[3], 1, 1)
	end
end

local function materialOf(part: BasePart): string
	local tagged = part:GetAttribute("Material")
	return if type(tagged) == "string" then tagged else Materials.FromEnum(part.Material.Name)
end

local function chunkParts(source: Instance): { BasePart }
	local list: { BasePart } = {}
	for _, child in source:GetChildren() do
		if child:IsA("BasePart") then
			local section, kind = Support.Parse(child.Name)
			if section and Support.Known(kind) then
				table.insert(list, child)
			end
		end
	end
	table.sort(list, function(a: BasePart, b: BasePart): boolean
		return a.Name < b.Name
	end)
	return list
end

local function nearest(structure: Structure, list: { Chunk }, point: Vector3?): Chunk?
	local here = if point then structure.Space:PointToObjectSpace(point) else Vector3.zero
	local best, distance = nil, math.huge
	for _, chunk in list do
		if structure.Held[chunk.Index] then
			local row = structure.Rows[chunk.Index]
			local gap = if point then Support.BoxDistance(here, row.Low, row.High) else row.Low.Y
			if gap < distance then
				best, distance = chunk, gap
			end
		end
	end
	return best
end

local function sections(structure: Structure, model: Model)
	local boxes: { [string]: { BasePart } } = {}
	for _, child in model:GetChildren() do
		local owner = child:GetAttribute("Owner")
		if child:IsA("BasePart") and type(owner) == "string" then
			local list = boxes[owner] or {}
			boxes[owner] = list
			table.insert(list, child)
		end
	end
	for name, section in structure.Sections do
		local main = model:FindFirstChild(name)
		if main and main:IsA("BasePart") then
			section.Main = main
			section.Open = false
			table.insert(section.Parts, Pieces.Snapshot(main))
			local owned: { BasePart } = boxes[name] or {}
			for _, box in owned do
				physical(box, materialOf(main))
				table.insert(section.Parts, Pieces.Snapshot(box))
			end
		end
	end
end

local function build(structure: Structure, parts: { BasePart })
	local space = structure.Space
	for index, part in parts do
		local sectionName, kind = Support.Parse(part.Name)
		local name = sectionName :: string
		local section = structure.Sections[name]
		if not section then
			section = { Name = name, Main = nil, Parts = {}, Chunks = {}, Open = true, Owner = structure }
			structure.Sections[name] = section
		end
		part.Parent = structure.Model
		part.Anchored = true
		local material = materialOf(part)
		physical(part, material)
		local low, high = Pieces.Bounds(part, space)
		local size = high - low
		local max = Materials.Get(material).Health * Support.Health(kind)
		local chunk: Chunk = {
			Index = index,
			Name = part.Name,
			Kind = kind,
			Section = section,
			Part = part,
			Saved = Pieces.Snapshot(part),
			Material = material,
			Max = max,
			Health = max,
			Mass = size.X * size.Y * size.Z * (density[material] or 0.5),
			Owner = structure,
			Cuts = 0,
		}
		table.insert(section.Chunks, chunk)
		table.insert(structure.Chunks, chunk)
		table.insert(structure.Rows, { Kind = kind, Low = low, High = high, Under = {}, Course = 0 })
		structure.Held[index] = true
	end
end

local function thinAxis(structure: Structure): Vector3?
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, row in structure.Rows do
		low, high = low:Min(row.Low), high:Max(row.High)
	end
	local size = high - low
	if size.Z <= size.X * 0.25 then
		return structure.Space.LookVector
	elseif size.X <= size.Z * 0.25 then
		return structure.Space.RightVector
	end
	return nil
end

function Structures.Build(state: State, zone: Types.Zone, model: Model, source: Instance): Structure?
	local parts = chunkParts(source)
	if #parts == 0 then
		return nil
	end
	local root = model.PrimaryPart
	local structure: Structure = {
		Name = zone.Name,
		Kind = zone.Model or zone.Name,
		Model = model,
		Space = if root then root.CFrame else model:GetPivot(),
		Chunks = {},
		Rows = {},
		Order = {},
		Held = {},
		Sections = {},
		Glue = false,
		Tower = false,
		Thin = nil,
		Health = 0,
		BrokenAt = nil,
		Token = 0,
		Crash = {},
		Collapse = nil,
		Connections = {},
		Base = #parts,
		Pending = {},
	}
	build(structure, parts)
	sections(structure, model)
	Support.Link(structure.Rows)
	structure.Order = Support.Order(structure.Rows)
	structure.Tower = Support.Courses(structure.Rows, structure.Order) >= 4
	structure.Glue = Support.Glued(structure.Rows)
	structure.Thin = thinAxis(structure)
	for _, chunk in structure.Chunks do
		watch(state, structure, chunk.Part)
		Rubble.Mark(chunk.Part, chunk.Index)
		chunk.Saved = Pieces.Snapshot(chunk.Part)
		state.ChunkByPart[chunk.Part] = chunk
		chunk.Part:SetAttribute("Breakable", chunk.Max)
	end
	for _, section in structure.Sections do
		for _, saved in section.Parts do
			state.SectionByPart[saved.Part] = section
			if saved.Part ~= section.Main then
				saved.Part:SetAttribute("Breakable", true)
				saved.CanTouch = true
				watch(state, structure, saved.Part)
			end
		end
		if section.Main then
			for _, chunk in section.Chunks do
				Pieces.Hide({ chunk.Saved })
			end
		end
	end
	sync(structure)
	table.insert(
		structure.Connections,
		model:GetAttributeChangedSignal("Health"):Connect(function()
			local value = model:GetAttribute("Health")
			if type(value) ~= "number" or structure.Health - value <= 0.5 then
				return
			end
			local delta = structure.Health - value
			structure.Health = value
			local target = nearest(structure, structure.Chunks, nil)
			if target then
				local kind = model:GetAttribute("HitKind")
				local by = playerFrom(model:GetAttribute("HitBy"))
				Structures.Hit(
					state,
					target,
					if type(kind) == "number" then kind else nil,
					delta,
					nil,
					nil,
					by
				)
			end
		end)
	)
	table.insert(state.Structures, structure)
	task.spawn(warm, structure)
	return structure
end

function Structures.Find(state: State, part: BasePart, point: Vector3?): (Chunk?, boolean)
	local chunk = state.ChunkByPart[part]
	if chunk then
		return if chunk.Owner.Held[chunk.Index] then chunk else nil, true
	end
	local section = state.SectionByPart[part]
	if section then
		return nearest(section.Owner, section.Chunks, point), true
	end
	return nil, false
end

function Structures.Rebuild(state: State, structure: Structure)
	structure.Token += 1
	Jobs.Stop(structure.Collapse)
	structure.Collapse = nil
	table.clear(structure.Crash)
	table.clear(structure.Pending)
	for index = #structure.Chunks, structure.Base + 1, -1 do
		local chunk = structure.Chunks[index]
		state.ChunkByPart[chunk.Part] = nil
		local section = chunk.Section
		local at = section and table.find(section.Chunks, chunk)
		if section and at then
			table.remove(section.Chunks, at)
		end
		chunk.Part:Destroy()
		structure.Chunks[index] = nil
		structure.Rows[index] = nil
		structure.Held[index] = nil
	end
	for _, section in structure.Sections do
		if section.Main then
			Pieces.Restore(section.Parts)
			section.Open = false
		end
	end
	for index, chunk in structure.Chunks do
		Pieces.Restore({ chunk.Saved })
		chunk.Health = chunk.Max
		structure.Held[index] = true
		local section = chunk.Section
		if section and section.Main then
			Pieces.Hide({ chunk.Saved })
		end
	end
	Support.Link(structure.Rows)
	structure.Order = Support.Order(structure.Rows)
	structure.BrokenAt = nil
	structure.Model:SetAttribute("Build", structure.Token)
	sync(structure)
end

function Structures.Stop(state: State, structure: Structure)
	structure.Token += 1
	Jobs.Stop(structure.Collapse)
	structure.Collapse = nil
	for _, chunk in structure.Chunks do
		state.ChunkByPart[chunk.Part] = nil
	end
	for _, section in structure.Sections do
		for _, saved in section.Parts do
			state.SectionByPart[saved.Part] = nil
		end
	end
	for _, connection in structure.Connections do
		connection:Disconnect()
	end
	table.clear(structure.Connections)
	local index = table.find(state.Structures, structure)
	if index then
		table.remove(state.Structures, index)
	end
end

return Structures
