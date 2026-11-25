--!strict

local Shape = require(script.Parent.Shape)
local Types = require(script.Parent.Types)
local Breakables = require(script.Breakables)
local Debris = require(script.Debris)
local Loose = require(script.Loose)
local Materials = require(script.Materials)
local PropTypes = require(script.Types)
local Standins = require(script.Standins)

type State = PropTypes.State

local Props = {}

local states: { [Types.Context]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateFor(context: Types.Context): State
	local existing = states[context]
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Debris"
	folder.Parent = context.Root
	local now = os.clock()
	local state: State = {
		Context = context,
		Folder = folder,
		Debris = {},
		Flying = 0,
		Bucket = Materials.Bucket(240, 60, now),
		Carve = Materials.Bucket(6, 3, now),
		Carves = 0,
		Breakables = {},
		Loose = {},
		Status = {},
		DebrisJob = nil,
		RegrowJob = nil,
		StatusJob = nil,
		SmokeJob = nil,
		KeeperJob = nil,
	}
	states[context] = state
	return state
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
	local breakable = Breakables.Build(state, zone, model)
	return {
		Name = zone.Name,
		Model = model,
		Reset = function()
			Breakables.Rebuild(state, breakable)
		end,
		Stop = function()
			Breakables.Stop(breakable)
			Debris.Clear(state)
		end,
	}
end

function Props.Damage(
	context: Types.Context,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3?,
	by: Player?
): boolean
	local state = states[context]
	if not state then
		return false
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

return Props
