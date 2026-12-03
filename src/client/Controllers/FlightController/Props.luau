--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.StreetProps)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Layout = require(ReplicatedStorage.World.CityLayout)
local PropHits = require(ReplicatedStorage.World.PropHits)
local Ledger = require(ReplicatedStorage.World.PropLedger)
local Knock = require(script.Parent.Kit.Knock)
local Collapse = require(script.Parent.Collapse)
local Colliders = require(script.Parent.Colliders)
local Downed = require(script.Parent.Downed)
local Dressing = require(script.Parent.Dressing)
local Effects = require(script.Parent.Effects)
local Pace = require(script.Parent.Pace)
local Solids = require(script.Parent.Solids)

type Rig = { Root: Part, Blocks: { Part }, Joints: { Weld } }
type Piece = {
	Id: number,
	Parts: { MeshPart },
	Offsets: { CFrame },
	Rig: Rig,
	Root: Part,
	Seen: CFrame,
	Frozen: boolean,
	Kicked: number,
}
type Gush = { Frame: CFrame, Until: number }
type Held = {
	Id: number,
	Field: Knock.Field,
	Index: number,
	Parts: { MeshPart },
	Velocity: Vector3,
	East: number,
	South: number,
	Until: number,
}
type Wave = { City: number, East: number, South: number, At: Vector3, Until: number }
export type State = {
	Root: Folder,
	Dressing: Dressing.State,
	Footing: Colliders.State,
	Debris: Collapse.Pool,
	Play: (key: string, at: Vector3, volume: number) -> (),
	Rebake: (east: number, south: number) -> (),
	Settled: (east: number, south: number) -> boolean,
	Claim: (id: number, velocity: Vector3) -> (),
	Returning: { [number]: boolean },
	Here: Vector3?,
	Made: number,
	Grouped: boolean?,
	Checked: number,
	FlushBy: number,
	Fields: { [number]: Knock.Field },
	Stored: number,
	Pieces: { Piece },
	Held: { Held },
	Waves: { Wave },
	Idle: { Rig },
	Predicted: { [number]: number },
	Queued: { [number]: boolean },
	Queue: { number },
	Gushes: { Gush },
	Wet: boolean,
	Last: Vector3?,
	Eye: Vector3,
	Afoot: boolean,
	Clock: number,
	Moved: { BasePart },
	Frames: { CFrame },
	Dirty: { number },
	FlushAt: number,
}

local Props = {}
local s, cell, limit = Planet.SurfaceScale, Planet.Cell, Planet.CityRadius
local base = Planet.RenderHeight
local parked = CFrame.new(0, -4200, 0)
local flat = Vector3.new(1, 0, 1)
local upward = Vector3.yAxis
local keep, heard, launchCap, extras = 48, 700, 150, 2
local fixed = Config.Classes.Fixed
local tints: { [string]: Color3 } = {
	Stone = Color3.fromRGB(176, 172, 164),
	Wood = Color3.fromRGB(122, 96, 66),
}

function Props.Create(
	parent: Instance,
	dressing: Dressing.State,
	footing: Colliders.State,
	debris: Collapse.Pool,
	play: (key: string, at: Vector3, volume: number) -> (),
	rebake: (east: number, south: number) -> (),
	settled: (east: number, south: number) -> boolean,
	claim: (id: number, velocity: Vector3) -> ()
): State
	local root = Instance.new("Folder")
	root.Name = "StreetProps"
	root.Parent = parent
	return {
		Root = root,
		Dressing = dressing,
		Footing = footing,
		Debris = debris,
		Play = play,
		Rebake = rebake,
		Settled = settled,
		Claim = claim,
		Returning = {},
		Here = nil,
		Made = 0,
		Grouped = nil,
		Checked = 0,
		FlushBy = 0,
		Fields = {},
		Stored = 0,
		Pieces = {},
		Held = {},
		Waves = {},
		Idle = {},
		Predicted = {},
		Queued = {},
		Queue = {},
		Gushes = {},
		Wet = false,
		Last = nil,
		Eye = Vector3.zero,
		Afoot = false,
		Clock = 0,
		Moved = {},
		Frames = {},
		Dirty = {},
		FlushAt = 0,
	}
end

local function fieldOf(state: State, x: number, z: number, build: boolean): Knock.Field?
	if math.abs(x) > limit or math.abs(z) > limit then
		return nil
	end
	local id = (x + limit) * (2 * limit + 1) + z + limit
	local field = state.Fields[id]
	if field then
		return field
	end
	local names, spots = Dressing.Spots(state.Dressing, 1, x, z)
	if not names then
		names, spots = Colliders.Spots(state.Footing, x, z)
	end
	if names and spots then
		field = Knock.From(x, z, names, spots)
	elseif build then
		field = Knock.Field(Layout.Describe(x, z, Planet.Cities[1].Seed, limit, cell))
	else
		return nil
	end
	if state.Stored >= keep then
		table.clear(state.Fields)
		state.Stored = 0
	end
	state.Fields[id] = field
	state.Stored += 1
	return field
end

local function stale(state: State, east: number, south: number, shown: boolean)
	local dirty = state.Dirty
	if #dirty == 0 then
		state.FlushBy = state.Clock + Config.RebakeMax
	end
	if shown then
		state.FlushBy = state.Clock
	end
	state.FlushAt = math.min(state.FlushBy, state.Clock + Config.Rebake[Pace.Tier()])
	table.insert(dirty, east)
	table.insert(dirty, south)
end

local function blank(state: State, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Transparency, part.CastShadow = 1, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Size = Vector3.one
	part.CFrame = parked
	if state.Grouped then
		part.CollisionGroup = Config.Group
	end
	part.Parent = state.Root
	return part
end

local function grouped(state: State): boolean
	if not state.Grouped then
		state.Grouped = PhysicsService:IsCollisionGroupRegistered(Config.Group)
	end
	return state.Grouped == true
end

local function fresh(state: State): Rig
	grouped(state)
	state.Made += 1
	local root = blank(state, "Prop")
	root.Anchored = true
	local rig: Rig = { Root = root, Blocks = {}, Joints = {} }
	for index = 1, extras do
		local block = blank(state, "PropBlock")
		block.Massless = true
		local joint = Instance.new("Weld")
		joint.Part0, joint.Part1 = root, block
		joint.Parent = root
		rig.Blocks[index], rig.Joints[index] = block, joint
	end
	return rig
end

local function retire(state: State, piece: Piece)
	Dressing.Give(state.Dressing, piece.Parts)
	local rig = piece.Rig
	local root = rig.Root
	if not root.Parent then
		state.Made -= 1
		for _, block in rig.Blocks do
			block:Destroy()
		end
		return
	end
	root.Anchored, root.CanCollide = true, false
	for _, block in rig.Blocks do
		block.CanCollide, block.Massless = false, true
	end
	root.CFrame = parked
	table.insert(state.Idle, rig)
end

local function drop(state: State, id: number)
	for index, item in state.Held do
		if item.Id == id then
			Dressing.Give(state.Dressing, item.Parts)
			table.remove(state.Held, index)
			return
		end
	end
	for index, piece in state.Pieces do
		if piece.Id == id then
			retire(state, piece)
			table.remove(state.Pieces, index)
			return
		end
	end
end

local function effects(state: State, prop: Config.Prop, class: Config.Class, at: Vector3, velocity: Vector3)
	if (at - state.Eye).Magnitude > heard then
		return
	end
	local debris = state.Debris
	local frame = CFrame.lookAlong(at + Vector3.yAxis * 3, Vector3.yAxis, Vector3.xAxis)
	local kind = prop.Break
	if kind == "Spark" then
		Collapse.Puff(debris, "Sparks", frame, 4)
		Collapse.Puff(debris, "Sparks", frame + Vector3.yAxis * 12, 3, nil, 0.12)
	elseif kind == "Glass" then
		Collapse.Puff(debris, "Glass", frame, 4)
	elseif kind == "Stone" or kind == "Wood" then
		Collapse.Puff(debris, "Chunks", frame, 3, tints[kind])
	elseif kind == "Water" and #state.Gushes < 2 then
		table.insert(state.Gushes, { Frame = frame, Until = state.Clock + Config.GushSeconds })
	elseif kind == "Plastic" and class.Mass > 5 then
		Collapse.Puff(debris, "Paper", frame, 3)
	end
	local loud = math.clamp(0.35 + class.Mass / 120 + velocity.Magnitude / 300, 0.3, 1)
	state.Play(Config.Sounds[kind], at, loud)
end

local function launch(velocity: Vector3, class: Config.Class): Vector3
	local level = velocity * flat * class.Carry
	local thrown = level
		+ Vector3.yAxis * (math.max(velocity.Y, 0) * class.Carry + level.Magnitude * Config.Lift)
	return if thrown.Magnitude > launchCap then thrown.Unit * launchCap else thrown
end

local function stand(
	state: State,
	id: number,
	name: string,
	class: Config.Class,
	origin: CFrame,
	parts: { MeshPart },
	velocity: Vector3
)
	local pieces = state.Pieces
	if #pieces >= Config.Pieces[Pace.Tier()] then
		retire(state, table.remove(pieces, 1) :: Piece)
	end
	local blocks = Knock.Blocks(name)
	local rig: Rig = table.remove(state.Idle) or fresh(state)
	local root = rig.Root
	local volume = 0
	for at = 1, #blocks, 6 do
		local low = Vector3.new(blocks[at], blocks[at + 1], blocks[at + 2])
		local high = Vector3.new(blocks[at + 3], blocks[at + 4], blocks[at + 5])
		local size = (high - low) * s
		local frame = origin * CFrame.new((low + high) / 2 * s)
		local slot = at // 6
		volume += size.X * size.Y * size.Z
		if slot == 0 then
			root.Size, root.CFrame = size, frame
		elseif rig.Blocks[slot] then
			rig.Blocks[slot].Size = size
			rig.Joints[slot].C0 = root.CFrame:ToObjectSpace(frame)
		end
	end
	local physical = PhysicalProperties.new(math.clamp(class.Mass / volume, 0.01, 100), 0.6, 0.1)
	if grouped(state) and root.CollisionGroup ~= Config.Group then
		root.CollisionGroup = Config.Group
		for _, block in rig.Blocks do
			block.CollisionGroup = Config.Group
		end
	end
	root.CustomPhysicalProperties = physical
	root.CanCollide = true
	for slot, block in rig.Blocks do
		local used = slot * 6 < #blocks
		block.CustomPhysicalProperties = physical
		block.CanCollide, block.Massless = used, not used
		if not used then
			block.Size = Vector3.one * 0.2
			rig.Joints[slot].C0 = CFrame.identity
		end
	end
	local offsets: { CFrame } = {}
	for index, part in parts do
		offsets[index] = root.CFrame:ToObjectSpace(part.CFrame)
	end
	root.Anchored = false
	local thrown = launch(velocity, class)
	local level = thrown * flat
	local random = Random.new(id)
	root.AssemblyLinearVelocity = thrown
	root.AssemblyAngularVelocity = (
		if level.Magnitude > 1 then upward:Cross(level.Unit) else random:NextUnitVector()
	)
			* Config.Spin
			* math.min(1, thrown.Magnitude / 40)
		+ random:NextUnitVector() * 0.8
	table.insert(pieces, {
		Id = id,
		Parts = parts,
		Offsets = offsets,
		Rig = rig,
		Root = root,
		Seen = root.CFrame,
		Frozen = false,
		Kicked = state.Clock + 0.5,
	})
end

local function throw(
	state: State,
	field: Knock.Field,
	id: number,
	index: number,
	parts: { MeshPart },
	velocity: Vector3
)
	local x, z = field.X, field.Z
	local at = index * 5 - 4
	local spots = field.Spots
	local name = field.Names[index]
	local prop = Config.Props[name]
	local class = if prop then Config.Classes[prop.Class] else fixed
	local cx, cz = Knock.Centre(field, index)
	local centre = Vector3.new((x * cell + cx) * s, base + spots[at + 1] * s, (z * cell + cz) * s)
	if prop then
		effects(state, prop, class, centre, velocity)
	end
	if state.Afoot and Colliders.Covers(state.Footing, x, z) then
		stand(state, id, name, class, Solids.Anchor(Solids.Origin(x, z), name, spots, at), parts, velocity)
	else
		Dressing.Fling(state.Dressing, parts, launch(velocity, class), id)
	end
end

local function apply(
	state: State,
	field: Knock.Field,
	id: number,
	index: number,
	silent: boolean,
	velocity: Vector3
)
	if index > field.Count then
		return
	end
	local x, z = field.X, field.Z
	local at = index * 5 - 4
	local east, south = x * cell + field.Spots[at], z * cell + field.Spots[at + 2]
	if not Downed.Set(id, east, south) then
		return
	end
	Colliders.Drop(state.Footing, x, z, index)
	local parts = Dressing.Take(state.Dressing, 1, x, z, index)
	local far = Knock.Far(field.Names[index])
	if far then
		stale(state, east, south, #parts > 0)
	end
	if #parts == 0 then
		return
	elseif silent then
		Dressing.Give(state.Dressing, parts)
	elseif far then
		table.insert(state.Held, {
			Id = id,
			Field = field,
			Index = index,
			Parts = parts,
			Velocity = velocity,
			East = east,
			South = south,
			Until = state.Clock + Config.RebakeWait,
		})
	else
		throw(state, field, id, index, parts, velocity)
	end
end

local function release(state: State)
	local held = state.Held
	for index = #held, 1, -1 do
		local item = held[index]
		if state.Clock >= item.Until or state.Settled(item.East, item.South) then
			table.remove(held, index)
			throw(state, item.Field, item.Id, item.Index, item.Parts, item.Velocity)
		end
	end
	local waves = state.Waves
	for index = #waves, 1, -1 do
		local wave = waves[index]
		if state.Clock >= wave.Until or state.Settled(wave.East, wave.South) then
			table.remove(waves, index)
			Dressing.Shock(state.Dressing, wave.City, wave.East, wave.South, 0, wave.At)
		end
	end
end

local function down(state: State, id: number, silent: boolean, velocity: Vector3)
	local x, z, index = Ledger.Split(id)
	if Downed.Is(id) then
		Colliders.Drop(state.Footing, x, z, index)
		if silent then
			drop(state, id)
			Dressing.Give(state.Dressing, Dressing.Take(state.Dressing, 1, x, z, index))
		end
		return
	end
	local field = fieldOf(state, x, z, false)
	if field then
		apply(state, field, id, index, silent, velocity)
	elseif state.Queued[id] == nil then
		state.Queued[id] = true
		table.insert(state.Queue, id)
	end
end

local function crowded(state: State, id: number): boolean
	local here = state.Here
	local x, z, index = Ledger.Split(id)
	local field = if here then fieldOf(state, x, z, false) else nil
	if not here or not field or index > field.Count then
		return false
	end
	local cx, cz = Knock.Centre(field, index)
	local gap = Vector3.new((x * cell + cx) * s - here.X, 0, (z * cell + cz) * s - here.Z)
	return gap.Magnitude < Config.ReturnClear
end

local function restore(state: State, id: number)
	state.Returning[id] = nil
	if not Downed.Clear(id) then
		return
	end
	drop(state, id)
	local x, z, index = Ledger.Split(id)
	local field = fieldOf(state, x, z, false)
	if field and index <= field.Count and Knock.Far(field.Names[index]) then
		local at = index * 5 - 4
		stale(state, x * cell + field.Spots[at], z * cell + field.Spots[at + 2], false)
	end
	Dressing.Refresh(state.Dressing)
	Colliders.Refresh(state.Footing)
end

local function up(state: State, id: number)
	state.Queued[id] = nil
	state.Predicted[id] = nil
	if not Downed.Is(id) then
		return
	elseif crowded(state, id) then
		state.Returning[id] = true
	else
		restore(state, id)
	end
end

function Props.Receive(state: State, kind: number, bytes: buffer)
	if kind == Ledger.Down then
		Ledger.ReadDown(bytes, function(id, silent, x, y, z)
			state.Returning[id] = nil
			if state.Predicted[id] and not silent then
				state.Predicted[id] = nil
			else
				state.Predicted[id] = nil
				down(state, id, silent, Vector3.new(x, y, z))
			end
		end)
	elseif kind == Ledger.Up then
		Ledger.ReadIds(bytes, function(id)
			up(state, id)
		end)
	end
end

function Props.Sync(state: State, bytes: buffer)
	Ledger.ReadIds(bytes, function(id)
		down(state, id, true, Vector3.zero)
	end)
end

local function settle(state: State)
	local queue = state.Queue
	local id = table.remove(queue)
	if not id or state.Queued[id] == nil then
		return
	end
	state.Queued[id] = nil
	local x, z, index = Ledger.Split(id)
	local field = fieldOf(state, x, z, true)
	if field then
		apply(state, field, id, index, true, Vector3.zero)
	end
end

type Mover = {
	Position: Vector3,
	Velocity: Vector3,
	Half: number,
	Long: number,
	Weight: number,
	Low: number?,
	Chassis: BasePart?,
	Claims: boolean,
}

local function mover(hero: Vector3, drift: Vector3, afoot: boolean): Mover?
	if not afoot then
		if hero.Y - base > Config.PilotHeight or drift.Magnitude < Config.PilotSpeed then
			return nil
		end
		return {
			Position = hero,
			Velocity = drift,
			Half = Config.PilotReach,
			Long = 0,
			Weight = Config.Weights.Pilot,
			Low = hero.Y - Config.PilotReach,
			Chassis = nil,
			Claims = false,
		}
	end
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character.PrimaryPart
	if not humanoid or not root then
		return nil
	end
	local seat = humanoid.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model")
	local chassis = model and model.PrimaryPart
	if seat and model and chassis then
		local kind = model:GetAttribute("Kind")
		local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
		return {
			Position = chassis.Position,
			Velocity = chassis.AssemblyLinearVelocity,
			Half = if row then row.Chassis[1] / 2 + 0.6 else 4,
			Long = if row then row.Chassis[3] / 2 else 8,
			Weight = Config.Weights[kind :: string] or Config.Weights.Car,
			Low = nil,
			Chassis = if seat:IsA("VehicleSeat") then chassis else nil,
			Claims = true,
		}
	end
	return {
		Position = root.Position,
		Velocity = root.AssemblyLinearVelocity,
		Half = 1.6,
		Long = 1,
		Weight = Config.Weights.Walker,
		Low = nil,
		Chassis = nil,
		Claims = true,
	}
end

local function kick(state: State, moving: Mover, level: Vector3)
	local reach = moving.Long + 4
	for _, piece in state.Pieces do
		if piece.Frozen or piece.Kicked > state.Clock then
			continue
		end
		local gap = (piece.Root.Position - moving.Position) * flat
		if gap.Magnitude < reach and gap:Dot(level) > 0 then
			piece.Kicked = state.Clock + 0.5
			piece.Root.AssemblyLinearVelocity = level * 0.6 + upward * level.Magnitude * 0.15
		end
	end
end

local function strike(state: State, moving: Mover, field: Knock.Field, index: number, speed: number): number
	local id = Ledger.Id(field.X, field.Z, index)
	local prop = Config.Props[field.Names[index]]
	local class = if prop then Config.Classes[prop.Class] else fixed
	local low = moving.Low
	local under = low ~= nil and base + field.Tall[index] * s < low
	local falls = PropHits.Falls(class.Tough, speed, moving.Weight, Config.Strict)
	if under or not falls or (Downed.Is(id) and not state.Returning[id]) then
		return 0
	end
	if state.Returning[id] then
		state.Returning[id] = nil
	else
		apply(state, field, id, index, false, moving.Velocity)
	end
	state.Predicted[id] = state.Clock + Config.Predict
	if moving.Claims then
		state.Claim(id, moving.Velocity)
	end
	return class.Slow
end

local function predict(state: State, hero: Vector3, drift: Vector3, afoot: boolean)
	local moving = mover(hero, drift, afoot)
	local last = state.Last
	state.Last = if moving then moving.Position else nil
	state.Here = if moving and afoot then moving.Position else nil
	if not moving then
		return
	end
	local position = moving.Position
	local level = moving.Velocity * flat
	local speed = level.Magnitude
	if moving.Chassis and speed > Config.KickSpeed then
		kick(state, moving, level)
	end
	if speed * moving.Weight < Config.Classes.Loose.Tough * Config.Strict then
		return
	end
	local jump = math.max(60, speed * 0.6)
	local from = if last and ((last - position) * flat).Magnitude < jump then last else position
	local to = position + level.Unit * PropHits.Lead(speed, moving.Long)
	local ax, az, bx, bz, reach = from.X / s, from.Z / s, to.X / s, to.Z / s, moving.Half / s
	local slowed = 0
	for x = math.floor((math.min(ax, bx) - reach) / cell + 0.5), math.floor((math.max(ax, bx) + reach) / cell + 0.5) do
		for z = math.floor((math.min(az, bz) - reach) / cell + 0.5), math.floor((math.max(az, bz) + reach) / cell + 0.5) do
			local field = fieldOf(state, x, z, false)
			if field then
				local ox, oz = x * cell, z * cell
				Knock.Sweep(field, ax - ox, az - oz, bx - ox, bz - oz, reach, function(index)
					slowed = math.max(slowed, strike(state, moving, field, index, speed))
				end)
			end
		end
	end
	local chassis = moving.Chassis
	if chassis and slowed > 0 then
		chassis:ApplyImpulse(-level.Unit * PropHits.Cut(speed, slowed) * chassis.AssemblyMass)
	end
end

local function settleReturns(state: State)
	state.Checked = state.Clock + 0.25
	for id in state.Returning do
		if not crowded(state, id) then
			restore(state, id)
		end
	end
end

local function pose(state: State)
	local pieces = state.Pieces
	local moved, frames = state.Moved, state.Frames
	table.clear(moved)
	table.clear(frames)
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local root = piece.Root
		if not root.Parent or root.Position.Y < base - 600 then
			retire(state, piece)
			table.remove(pieces, index)
			continue
		end
		local frame = root.CFrame
		local x, z = math.round(frame.X / s / cell), math.round(frame.Z / s / cell)
		local frozen = not (state.Afoot and Colliders.Covers(state.Footing, x, z))
		if frozen ~= piece.Frozen then
			piece.Frozen = frozen
			root.Anchored = frozen
		end
		if frame ~= piece.Seen then
			piece.Seen = frame
			for slot, part in piece.Parts do
				table.insert(moved, part)
				table.insert(frames, frame * piece.Offsets[slot])
			end
		end
	end
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function gush(state: State)
	local gushes = state.Gushes
	for slot = 1, 2 do
		local item = gushes[slot]
		if item and item.Until < state.Clock then
			table.remove(gushes, slot)
			item = gushes[slot]
		end
		Effects.Stream(state.Debris.Bank, "Gush", slot, if item then item.Frame else nil)
	end
end

function Props.Step(state: State, dt: number, afoot: boolean, hero: Vector3, drift: Vector3, eye: Vector3)
	debug.profilebegin("Perigee street props")
	state.Clock += dt
	state.Eye, state.Afoot = eye, afoot
	settle(state)
	if state.Made < Config.Pieces[Pace.Tier()] then
		table.insert(state.Idle, fresh(state))
	end
	predict(state, hero, drift, afoot)
	pose(state)
	if state.Clock >= state.Checked and next(state.Returning) then
		settleReturns(state)
	end
	for id, expires in state.Predicted do
		if expires < state.Clock then
			up(state, id)
		end
	end
	local dirty = state.Dirty
	if #dirty > 0 and state.Clock >= state.FlushAt then
		for at = 1, #dirty, 2 do
			state.Rebake(dirty[at], dirty[at + 1])
		end
		table.clear(dirty)
	end
	if #state.Held > 0 or #state.Waves > 0 then
		release(state)
	end
	if state.Wet or #state.Gushes > 0 then
		gush(state)
		state.Wet = #state.Gushes > 0
	end
	debug.profileend()
end

function Props.Shock(state: State, city: number, east: number, south: number, radius: number, at: Vector3)
	for x = math.floor((east - radius) / cell + 0.5), math.floor((east + radius) / cell + 0.5) do
		for z = math.floor((south - radius) / cell + 0.5), math.floor((south + radius) / cell + 0.5) do
			table.insert(state.Waves, {
				City = city,
				East = x * cell,
				South = z * cell,
				At = at,
				Until = state.Clock + Config.ShockWait,
			})
		end
	end
end

function Props.Count(state: State): (number, number)
	return #state.Pieces, Downed.Count
end

function Props.Destroy(state: State)
	state.Root:Destroy()
	Downed.Reset()
end

return Props
