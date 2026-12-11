--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Charges = require(script.Parent.Parent.Charges)
local Hits = require(script.Parent.Parent.Hits)
local Projectiles = require(script.Parent.Parent.Projectiles)
local Shots = require(script.Parent.Parent.Shots)
local Types = require(script.Parent.Parent.Types)
local Zones = require(script.Parent.Parent.Zones)

type Live = Projectiles.Live

local Throw = {}

function Throw.Splash(context: Types.Context, shot: Live, result: RaycastResult): boolean
	local tool = shot.Tool
	local ignore: { Instance } = {}
	local sandbox = workspace:FindFirstChild("Sandbox")
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	if npcs then
		table.insert(ignore, npcs)
	end
	local owner = shot.Owner
	if owner and owner.Character then
		table.insert(ignore, owner.Character)
	end
	local at = Shots.Ground(result.Position, ignore)
	local part = result.Instance
	if tool.Key == "FireJar" then
		context.Services.FxService:Emit(Wire.Shatter, result.Position, result.Normal, 7, nil)
		if part:IsA("BasePart") then
			Hits.Apply(context, part, Body.Fire, 6, result.Position, shot.Velocity.Unit, 0, shot.Owner, false)
		end
		Zones.Open(
			context,
			at + Vector3.new(0, 0.08, 0),
			tool.Radius,
			Body.Fire,
			tool.Damage,
			tool.Lasting,
			shot.Owner
		)
	else
		context.Services.FxService:Emit(Wire.Shatter, result.Position, result.Normal, 5, nil)
		Zones.Open(
			context,
			at + Vector3.new(0, 1.6, 0),
			tool.Radius,
			Body.Poison,
			tool.Damage,
			tool.Lasting,
			shot.Owner
		)
	end
	return false
end

local function boomerang(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	power: number
)
	local forward, right = Combat.Heading(direction)
	local distance = math.clamp(power * tool.Range, 12, tool.Range)
	local width, length = Combat.Loop(distance, tool.Range)
	local duration = length / tool.Speed
	local player = fighter.Player
	local function home(): Vector3
		local character = player.Character
		local root = character and character.PrimaryPart
		return if root then root.Position + Vector3.new(0, 1.2, 0) else origin
	end
	Projectiles.Launch(context, player, tool, origin, forward * tool.Speed, {
		Power = power,
		Path = function(shot: Live, dt: number): (Vector3, Vector3, boolean)
			local t = math.min(shot.Age / duration, 1)
			local at = Combat.Boomerang(origin, forward, right, distance, width, t, home())
			return at, (at - shot.Position) / math.max(dt, 1e-3), t >= 1
		end,
		Land = function(landing: Types.Context, shot: Live, result: RaycastResult): boolean
			local part = result.Instance
			if not part:IsA("BasePart") then
				return false
			end
			local model, isBody = Shots.Body(landing, part)
			if not isBody then
				landing.Services.FxService:Emit(Wire.Thud, result.Position, result.Normal, 3, nil)
				return false
			end
			local blocked = Hits.Blocked(landing, part, shot.Velocity, tool)
			Hits.Apply(
				landing,
				part,
				tool.Kind,
				tool.Damage,
				result.Position,
				shot.Velocity.Unit,
				tool.Impulse,
				player,
				false,
				tool
			)
			if not blocked then
				Shots.Knockout(landing, model, tool.Knockout)
			end
			if model then
				shot.Params:AddToFilter(model)
			end
			return true
		end,
		Expire = function() end,
	})
	Shots.Relay(player, tool, origin, forward * distance)
end

local function smash(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3
)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = if fighter.Player.Character then { fighter.Player.Character } else {}
	overlap.MaxParts = 24
	overlap.CollisionGroup = Ragdoll.HitGroup
	local at = origin + direction * 3
	context.Services.FxService:Emit(Wire.Shatter, at, -direction, 10, nil)
	for _, part in workspace:GetPartBoundsInRadius(at, 3, overlap) do
		local model, isBody = Shots.Body(context, part)
		if isBody then
			Hits.Apply(
				context,
				part,
				Body.Sharp,
				tool.Damage * 0.6,
				part.Position,
				direction,
				tool.Impulse * 0.5,
				fighter.Player,
				false
			)
			Shots.Knockout(context, model, 1)
			return
		end
	end
end

function Throw.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local power, extra, alt = Combat.Unpack(charge)
	local player = fighter.Player
	if alt then
		if tool.Key == "Bottle" then
			smash(context, fighter, tool, origin, direction)
		end
		return
	end
	if tool.Key == "Boomerang" then
		boomerang(context, fighter, tool, origin, direction, power)
		return
	end
	local limit = Combat.LaunchLimit(tool.Speed, tool.Lob, tool.Range, Ballistics.Fall(tool.Key))
	local velocity = direction * power * limit
	local options: Projectiles.Options = { Power = 1 }
	if tool.Key == "Grenade" then
		local left = tool.Fuse * (1 - extra)
		if left <= 0.05 then
			Charges.Blast(context, origin, tool, player)
			return
		end
		options.Fuse = left
		options.Expire = function(expiring: Types.Context, shot: Live)
			Charges.Blast(expiring, shot.Position, tool, player)
		end
	elseif tool.Key == "FireJar" or tool.Key == "PoisonSplash" then
		options.Land = Throw.Splash
	elseif tool.Sticks then
		options.Land = Shots.Pierce
	else
		options.Land = Shots.Blunt
	end
	Projectiles.Launch(context, player, tool, origin, velocity, options)
	Shots.Relay(player, tool, origin, velocity)
end

return Throw
