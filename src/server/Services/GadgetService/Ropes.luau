--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Ropes = {}
local config = Config.Rope

local function remove(context: Context, rope: Types.Rope, snapped: boolean)
	local index = table.find(context.Ropes, rope)
	if not index then
		return
	end
	table.remove(context.Ropes, index)
	local constraint = rope.Constraint
	local a, b = constraint.Attachment0, constraint.Attachment1
	if snapped and a and b then
		context.Fx(Gadgets.Fx.Snap, nil, a.WorldPosition, b.WorldPosition, nil)
	end
	constraint:Destroy()
	if a then
		a:Destroy()
	end
	if b then
		b:Destroy()
	end
end

function Ropes.Valid(context: Context, part: BasePart): boolean
	if part:IsDescendantOf(context.Folder) or not part:IsDescendantOf(workspace) or Query.Victim(part) then
		return false
	end
	if not part.Anchored then
		return context.Services.NpcService:Find(part) ~= nil or Query.Loose(context, part)
	end
	return Site.Inside(part.Position, 40) or part == workspace.Terrain
end

function Ropes.Tie(
	context: Context,
	owner: Player,
	a: Attachment,
	b: Attachment,
	length: number,
	limit: number
): Types.Rope
	local mine: { Types.Rope } = {}
	for _, rope in context.Ropes do
		if rope.Owner == owner then
			table.insert(mine, rope)
		end
	end
	if #mine >= limit then
		remove(context, mine[1], false)
	end
	if #context.Ropes >= config.Global then
		remove(context, context.Ropes[1], false)
	end
	local constraint = Instance.new("RopeConstraint")
	constraint.Attachment0 = a
	constraint.Attachment1 = b
	constraint.Length = length
	constraint.Visible = true
	constraint.Color = BrickColor.new(config.Color)
	constraint.Thickness = config.Thickness
	constraint:SetAttribute("Gadget", "Rope")
	constraint.Parent = context.Folder
	local rope: Types.Rope = {
		Owner = owner,
		Constraint = constraint,
		A = a.Parent :: BasePart,
		B = b.Parent :: BasePart,
		Length = length,
		Born = os.clock(),
	}
	table.insert(context.Ropes, rope)
	return rope
end

function Ropes.Hit(
	context: Context,
	player: Player,
	tool: Types.Tool,
	part: BasePart,
	point: Vector3,
	_direction: Vector3
)
	if not Query.Timer(context, player, "Rope", tool.Cooldown * 0.7) or not Ropes.Valid(context, part) then
		return
	end
	local pending = context.Pending[player]
	local now = os.clock()
	if not pending or now - pending.At > config.Pending or not pending.Part.Parent then
		context.Pending[player] = { Part = part, Offset = part.CFrame:PointToObjectSpace(point), At = now }
		return
	end
	context.Pending[player] = nil
	local first = pending.Part
	local from = first.CFrame:PointToWorldSpace(pending.Offset)
	local distance = (point - from).Magnitude
	local same = first.AssemblyRootPart == part.AssemblyRootPart and not first.Anchored
	if distance > config.MaxLength or same or (first.Anchored and part.Anchored) then
		context.Fx(Gadgets.Fx.Refused, part, point, from, nil)
		return
	end
	local a = Query.Attach(first, "RopeEnd", pending.Offset)
	local b = Query.Attach(part, "RopeEnd", part.CFrame:PointToObjectSpace(point))
	Ropes.Tie(context, player, a, b, math.max(1, distance * config.Slack), tool.Limit)
end

function Ropes.Use(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	verb: number,
	target: Instance?,
	_point: Vector3,
	_direction: Vector3
)
	if verb == Gadgets.Verbs.Cancel then
		context.Pending[player] = nil
		return
	end
	if verb ~= Gadgets.Verbs.Untie then
		return
	end
	context.Pending[player] = nil
	local holder: Instance? = if target then context.Services.NpcService:Find(target) or target else nil
	local newest: Types.Rope? = nil
	for index = #context.Ropes, 1, -1 do
		local rope = context.Ropes[index]
		if rope.Owner ~= player then
			continue
		end
		newest = newest or rope
		if
			holder
			and (
				rope.A:IsDescendantOf(holder)
				or rope.B:IsDescendantOf(holder)
				or rope.A == holder
				or rope.B == holder
			)
		then
			remove(context, rope, false)
			return
		end
	end
	if newest then
		remove(context, newest, false)
	end
end

function Ropes.Step(context: Context, _dt: number, _now: number)
	for index = #context.Ropes, 1, -1 do
		local rope = context.Ropes[index]
		local constraint = rope.Constraint
		local a, b = constraint.Attachment0, constraint.Attachment1
		if not a or not b or not a.Parent or not b.Parent or not constraint.Parent then
			remove(context, rope, false)
			continue
		end
		local distance = (a.WorldPosition - b.WorldPosition).Magnitude
		if distance > rope.Length * config.Tear then
			remove(context, rope, true)
			continue
		end
		if distance >= rope.Length * 0.98 then
			local speed =
				math.max(rope.A.AssemblyLinearVelocity.Magnitude, rope.B.AssemblyLinearVelocity.Magnitude)
			if speed > config.Snap then
				remove(context, rope, true)
			end
		end
	end
end

function Ropes.Left(context: Context, player: Player)
	context.Pending[player] = nil
	for index = #context.Ropes, 1, -1 do
		if context.Ropes[index].Owner == player then
			remove(context, context.Ropes[index], false)
		end
	end
end

function Ropes.Clear(context: Context)
	for index = #context.Ropes, 1, -1 do
		remove(context, context.Ropes[index], false)
	end
	table.clear(context.Pending)
end

return Ropes
