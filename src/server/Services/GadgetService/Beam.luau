--!strict

local Players = game:GetService("Players")
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Beam = {}

function Beam.Mark(context: Context, player: Player, point: Vector3)
	local character = player.Character
	if not character then
		return
	end
	context.Beams[player] = os.clock()
	local last = character:GetAttribute("Beam")
	if typeof(last) ~= "Vector3" or (last - point).Magnitude > 0.3 then
		character:SetAttribute("Beam", point)
	end
end

function Beam.Step(context: Context, _dt: number, now: number)
	for player, at in context.Beams do
		if now - at > 0.3 then
			context.Beams[player] = nil
			local character = player.Character
			if character then
				character:SetAttribute("Beam", nil)
			end
		end
	end
end

function Beam.Apply(
	context: Context,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	direction: Vector3,
	impulse: number,
	by: Player
): boolean
	local combat = context.Services.CombatService
	return combat.Hits.Apply(combat:Context(), part, kind, amount, point, direction, impulse, by, false)
end

function Beam.Clear(
	context: Context,
	part: BasePart,
	origin: Vector3,
	player: Player,
	model: Instance?
): boolean
	local offset = part.Position - origin
	local result = Query.Cast(context, player, origin, offset.Unit, offset.Magnitude)
	if not result then
		return true
	end
	local hit = result.Instance
	return hit == part or (model ~= nil and hit:IsDescendantOf(model))
end

function Beam.Cone(
	context: Context,
	player: Player,
	origin: Vector3,
	direction: Vector3,
	range: number,
	halfAngle: number,
	limit: number,
	visit: (part: BasePart, distance: number) -> ()
)
	local cos = math.cos(halfAngle)
	local count = 0
	for _, model in Query.Bodies(context) do
		local torso = Query.Torso(context, model)
		if not torso then
			continue
		end
		local offset = torso.Position - origin
		local distance = offset.Magnitude
		if distance > range or (distance > 1 and offset:Dot(direction) / distance < cos) then
			continue
		end
		if Beam.Clear(context, torso, origin, player, model) then
			visit(torso, distance)
			count += 1
			if count >= limit then
				return
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local root = Query.Root(other)
		if not root or not Query.Pvp(player, other) then
			continue
		end
		local offset = root.Position - origin
		local distance = offset.Magnitude
		if distance <= range and distance > 1 and offset:Dot(direction) / distance >= cos then
			visit(root, distance)
		end
	end
end

function Beam.First(
	context: Context,
	player: Player,
	origin: Vector3,
	direction: Vector3,
	range: number,
	radius: number
): (RaycastResult?, Model?)
	local result = Query.Cast(context, player, origin, direction, range, radius)
	if not result then
		return nil, nil
	end
	return result, context.Services.NpcService:Find(result.Instance)
end

return Beam
