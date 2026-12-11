--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Charges = require(script.Parent.Charges)
local Hits = require(script.Parent.Hits)
local Projectiles = require(script.Parent.Projectiles)
local Stuck = require(script.Parent.Stuck)
local Types = require(script.Parent.Types)

type Live = Projectiles.Live

local Shots = {}

function Shots.Relay(owner: Player, tool: Tools.Tool, origin: Vector3, velocity: Vector3)
	local character = owner.Character
	if not character then
		return
	end
	local stamp = workspace:GetServerTimeNow()
	for _, other in Players:GetPlayers() do
		local seen = other.Character and other.Character.PrimaryPart
		if other ~= owner and seen and (seen.Position - origin).Magnitude <= Sandbox.FxRange then
			Packets.SandboxShot:FireClient(other, tool.Id, character, origin, velocity, stamp)
		end
	end
end

function Shots.Body(context: Types.Context, part: BasePart): (Model?, boolean)
	local model = context.Services.NpcService:Find(part)
	if model then
		return model, true
	end
	local victim = Hits.Victim(part)
	return if victim then victim.Character else nil, victim ~= nil
end

function Shots.Knockout(context: Types.Context, model: Model?, seconds: number)
	if not model or seconds <= 0 then
		return
	end
	local npcs = context.Services.NpcService
	local body = npcs:Body(model)
	if body and body.Alive then
		body.Daze = math.max(body.Daze, seconds)
		npcs:Ragdoll(model)
	end
end

function Shots.Pierce(context: Types.Context, shot: Live, result: RaycastResult): boolean
	local tool = shot.Tool
	local part = result.Instance
	if not part:IsA("BasePart") or Charges.Hit(context, part) then
		return false
	end
	local direction = shot.Velocity.Unit
	local model, isBody = Shots.Body(context, part)
	if not isBody then
		Hits.Apply(
			context,
			part,
			tool.Kind,
			0,
			result.Position,
			direction,
			tool.Impulse * 0.5,
			shot.Owner,
			false
		)
		context.Services.FxService:Emit(Wire.Dust, result.Position, result.Normal, 2, nil)
		return false
	end
	local scale = if tool.Hold > 0 then 0.5 + 0.5 * shot.Power else 1
	local blocked = Hits.Blocked(context, part, direction, tool)
	Hits.Apply(
		context,
		part,
		tool.Kind,
		tool.Damage * scale,
		result.Position,
		direction,
		tool.Impulse * scale,
		shot.Owner,
		false,
		tool
	)
	if blocked then
		return false
	end
	if tool.Sticks and context.Services.NpcService:Find(part) then
		local pinned = Stuck.Lodge(context, tool, part, result.Position, direction, shot.Power)
		if pinned and shot.Owner and (tool.Key == "Bow" or tool.Key == "Crossbow") then
			context.Services.ProgressService:Stunt(shot.Owner, "BowPin", 1)
		end
	end
	local passed = (shot.Data.Passed or 0) + 1
	shot.Data.Passed = passed
	if tool.Pierce >= 60 and passed < Combat.Pierced(tool.Pierce) and model then
		shot.Params:AddToFilter(model)
		return true
	end
	return false
end

function Shots.Blunt(context: Types.Context, shot: Live, result: RaycastResult): boolean
	local tool = shot.Tool
	local part = result.Instance
	if not part:IsA("BasePart") or Charges.Hit(context, part) then
		return false
	end
	local direction = shot.Velocity.Unit
	local model, isBody = Shots.Body(context, part)
	local speed = math.clamp(shot.Velocity.Magnitude / math.max(tool.Speed, 1), 0.4, 1.2)
	local amount = if isBody then tool.Damage * speed else 0
	local push = (direction + Vector3.yAxis * 0.25).Unit
	local blocked = Hits.Blocked(context, part, push, tool)
	Hits.Apply(
		context,
		part,
		tool.Kind,
		amount,
		result.Position,
		push,
		tool.Impulse * speed,
		shot.Owner,
		false,
		tool
	)
	if isBody and not blocked then
		Shots.Knockout(context, model, tool.Knockout)
	end
	if tool.Key == "Bottle" then
		context.Services.FxService:Emit(Wire.Shatter, result.Position, result.Normal, 10, nil)
	elseif tool.Key == "Brick" and not isBody and part.Anchored then
		context.Services.FxService:Emit(
			Wire.Break,
			result.Position,
			result.Normal,
			Wire.Debris.Brick + 16 * 3,
			nil
		)
	end
	return false
end

function Shots.Ground(at: Vector3, ignore: { Instance }): (Vector3, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	if hit then
		return hit.Position, hit.Normal
	end
	return at, Vector3.yAxis
end

return Shots
