--!strict

local Shape = require(script.Parent.Shape)
local Types = require(script.Parent.Types)
local Breakables = require(script.Breakables)
local Loose = require(script.Loose)
local Materials = require(script.Materials)
local PropTypes = require(script.Types)
local Standins = require(script.Standins)
local Structures = require(script.Structures)

type State = PropTypes.State

local Props = {}

local states: { [Types.Context]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateFor(context: Types.Context): State
	local existing = states[context]
	if existing then
		return existing
	end
	local state: State = {
		Context = context,
		Carve = Materials.Bucket(6, 3, os.clock()),
		Split = Materials.Bucket(6, 3, os.clock()),
		Carves = 0,
		Breakables = {},
		PieceByPart = {},
		Structures = {},
		ChunkByPart = {},
		SectionByPart = {},
		Loose = {},
		Status = {},
		RegrowJob = nil,
		StatusJob = nil,
		SmokeJob = nil,
		RebuildJob = nil,
		KeeperJob = nil,
	}
	states[context] = state
	return state
end

local function chunksFor(context: Types.Context, name: string, model: Model): Instance
	local kit = context.Kit
	local fragments = name .. "Chunks"
	if model:GetAttribute("Kit") and kit and kit.Has(fragments) then
		local spawned = kit.Spawn(fragments, model:GetPivot(), Instance.new("Folder"))
		if spawned then
			return spawned
		end
	end
	return model
end

function Props.Build(context: Types.Context, zone: Types.Zone): Types.Machine?
	local state = stateFor(context)
	local name = zone.Model or ""
	if Loose.Supports(name) then
		return Loose.Build(state, zone)
	end
	local builder = Standins.Get(name)
	if not builder then
		warn(`[PlaygroundService] no prop builder for {name}`)
		return nil
	end
	local model = Shape.Spawn(context, name, Shape.Place(context, zone), context.Root, builder)
	model.Name = zone.Name
	local holder = chunksFor(context, name, model)
	local structure = Structures.Build(state, zone, model, holder)
	if holder ~= model then
		holder:Destroy()
	end
	if structure then
		return {
			Name = zone.Name,
			Model = model,
			Reset = function()
				Structures.Rebuild(state, structure)
			end,
			Stop = function()
				Structures.Stop(state, structure)
			end,
		}
	end
	local breakable = Breakables.Build(state, zone, model)
	return {
		Name = zone.Name,
		Model = model,
		Reset = function()
			Breakables.Rebuild(state, breakable)
		end,
		Stop = function()
			Breakables.Stop(state, breakable)
		end,
	}
end

function Props.Damage(
	context: Types.Context,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3?,
	by: Player?,
	push: Vector3?,
	weight: number?
): boolean
	local state = states[context]
	if not state then
		return false
	end
	local chunk, owned = Structures.Find(state, part, point)
	if owned then
		if chunk then
			Structures.Hit(state, chunk, kind, amount, point, push, by, weight)
		end
		return true
	end
	local piece = Breakables.Find(state, part)
	if piece then
		Breakables.Damage(state, piece, kind, amount, point, by)
		return true
	end
	for _, item in state.Loose do
		if part:IsDescendantOf(item.Model) then
			if item.Max > 0 and not item.Splintered and not item.Exploding then
				local dealt = Materials.Damage(item.Material, kind, amount)
				if item.Explosive and (kind == Materials.Kinds.Fire or kind == Materials.Kinds.Blast) then
					dealt = math.max(dealt, item.Health)
				end
				if by then
					item.Model:SetAttribute("HitBy", by.UserId)
				end
				item.Model:SetAttribute("Health", math.round(item.Health - dealt))
			end
			return true
		end
	end
	return false
end

function Props.Blast(
	context: Types.Context,
	center: Vector3,
	radius: number,
	damage: number,
	kind: number,
	by: Player?
)
	local state = states[context]
	if state then
		Structures.Blast(state, center, radius, damage, kind, by)
	end
end

function Props.Owns(context: Types.Context, part: BasePart): boolean
	local state = states[context]
	return state ~= nil and (state.ChunkByPart[part] ~= nil or state.SectionByPart[part] ~= nil)
end

return Props
