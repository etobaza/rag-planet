--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local CityCast = require(script.Parent.Parent.Parent.Utils.CityCast)
local Hits = require(script.Parent.Hits)
local Types = require(script.Parent.Types)

export type Live = {
	Tool: Tools.Tool,
	Owner: Player?,
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
	Params: RaycastParams,
	Fuse: number,
	Power: number,
	Bonked: boolean,
	Solid: boolean,
	Path: ((shot: Live, dt: number) -> (Vector3, Vector3, boolean))?,
	Land: ((context: Types.Context, shot: Live, result: RaycastResult) -> boolean)?,
	Expire: ((context: Types.Context, shot: Live) -> ())?,
	Data: { [string]: any },
}

export type Options = {
	Fuse: number?,
	Power: number?,
	Solid: boolean?,
	Path: ((shot: Live, dt: number) -> (Vector3, Vector3, boolean))?,
	Land: ((context: Types.Context, shot: Live, result: RaycastResult) -> boolean)?,
	Expire: ((context: Types.Context, shot: Live) -> ())?,
	Data: { [string]: any }?,
	Ignore: { Instance }?,
}

local Projectiles = {}
local live: { Live } = {}
local limit = 120
local perOwner = 16
local lifetime = 8
local thrust = 160

local function exclusions(owner: Player?, ignore: { Instance }?): { Instance }
	local list = if ignore then table.clone(ignore) else {}
	if owner and owner.Character then
		table.insert(list, owner.Character)
	end
	return list
end

local function evictOldest(owner: Player?)
	local count, oldest = 0, nil
	for index, shot in live do
		if shot.Owner == owner then
			count += 1
			oldest = oldest or index
		end
	end
	if count >= perOwner and oldest then
		table.remove(live, oldest)
	end
end

function Projectiles.Launch(
	context: Types.Context,
	owner: Player?,
	tool: Tools.Tool,
	origin: Vector3,
	velocity: Vector3,
	options: Options?
): Live?
	evictOldest(owner)
	if #live >= limit then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = exclusions(owner, options and options.Ignore)
	params.CollisionGroup = Ragdoll.HitGroup
	local shot: Live = {
		Tool = tool,
		Owner = owner,
		Position = origin,
		Velocity = velocity,
		Age = 0,
		Params = params,
		Fuse = if options and options.Fuse
			then options.Fuse
			elseif tool.Fuse > 0 then tool.Fuse
			else math.huge,
		Power = if options and options.Power then options.Power else 1,
		Bonked = false,
		Solid = options ~= nil and options.Solid == true,
		Path = options and options.Path,
		Land = options and options.Land,
		Expire = options and options.Expire,
		Data = options and options.Data or {},
	}
	table.insert(live, shot)
	local _ = context
	return shot
end

function Projectiles.Blast(context: Types.Context, shot: Live, at: Vector3)
	local tool = shot.Tool
	Hits.Explode(
		context,
		at,
		tool.Radius,
		tool.Kind,
		tool.Damage,
		tool.Impulse,
		shot.Owner,
		if tool.Fling > 0 then tool.Fling else nil,
		tool
	)
end

local function land(context: Types.Context, shot: Live, result: RaycastResult): boolean
	local tool = shot.Tool
	if tool.Radius > 0 and tool.Kind == Body.Blast then
		Projectiles.Blast(context, shot, result.Position)
		return false
	end
	local part = result.Instance
	if part:IsA("BasePart") then
		Hits.Apply(
			context,
			part,
			tool.Kind,
			tool.Damage,
			result.Position,
			shot.Velocity.Unit,
			tool.Impulse,
			shot.Owner,
			false,
			tool
		)
		if tool.Kind == Body.Fire then
			Hits.Explode(context, result.Position, 10, Body.Fire, tool.Damage * 0.5, 0, shot.Owner)
		end
	else
		context.Services.FxService:Emit(Wire.Dust, result.Position, result.Normal, 2, nil)
	end
	return false
end

local function bounce(context: Types.Context, shot: Live, result: RaycastResult, velocity: Vector3)
	local normal = result.Normal
	shot.Position = result.Position + normal * 0.6
	shot.Velocity = (velocity - 1.6 * velocity:Dot(normal) * normal) * 0.45
	local part = result.Instance
	if not shot.Bonked and part:IsA("BasePart") and context.Services.NpcService:Find(part) then
		shot.Bonked = true
		Hits.Apply(context, part, Body.Blunt, 2, result.Position, velocity.Unit, 0, shot.Owner, false)
	end
end

local function advance(shot: Live, dt: number): (Vector3, Vector3, boolean)
	local path = shot.Path
	if path then
		return path(shot, dt)
	end
	local velocity = shot.Velocity
	if shot.Tool.Key == "Rocket" then
		local speed = velocity.Magnitude
		if speed < shot.Tool.Speed then
			velocity = velocity.Unit * math.min(shot.Tool.Speed, speed + thrust * dt)
		end
		return shot.Position + velocity * dt, velocity, false
	end
	local to, after = Ballistics.Step(shot.Position, velocity, dt, shot.Tool.Key)
	return to, after, false
end

local function finish(context: Types.Context, index: number, shot: Live)
	table.remove(live, index)
	local expire = shot.Expire
	if expire then
		expire(context, shot)
	elseif shot.Fuse < math.huge and shot.Tool.Radius > 0 then
		Projectiles.Blast(context, shot, shot.Position)
	end
end

function Projectiles.Step(context: Types.Context, dt: number)
	debug.profilebegin("Sandbox Projectiles Step")
	for index = #live, 1, -1 do
		local shot = live[index]
		shot.Age += dt
		local from = shot.Position
		local to, velocity, done = advance(shot, dt)
		local delta = to - from
		local result = if delta.Magnitude > 1e-3 then workspace:Raycast(from, delta, shot.Params) else nil
		local struck = if shot.Solid
			then CityCast.Step(context.Services, from, if result then result.Position - from else delta)
			else nil
		if struck then
			shot.Position, shot.Velocity = struck, velocity
			finish(context, index, shot)
			continue
		elseif result then
			shot.Velocity = velocity
			local handler: (Types.Context, Live, RaycastResult) -> boolean = shot.Land or land
			if shot.Fuse < math.huge and shot.Land == nil then
				bounce(context, shot, result, velocity)
			elseif handler(context, shot, result) then
				shot.Position = result.Position + delta.Unit * 0.05
			else
				table.remove(live, index)
				continue
			end
		else
			shot.Position, shot.Velocity = to, velocity
		end
		if done or shot.Age >= shot.Fuse or shot.Age > lifetime then
			finish(context, index, shot)
		end
	end
	debug.profileend()
end

function Projectiles.Intercept(context: Types.Context, owner: Player, point: Vector3): boolean
	for index, shot in live do
		if
			shot.Solid
			and shot.Owner == owner
			and CityCast.Near(point, shot.Position, shot.Velocity, Sandbox.Intercept[1], Sandbox.Intercept[2])
		then
			shot.Position = point
			finish(context, index, shot)
			return true
		end
	end
	return false
end

function Projectiles.Count(owner: Player?): number
	local count = 0
	for _, shot in live do
		if shot.Owner == owner then
			count += 1
		end
	end
	return count
end

function Projectiles.Cancel(predicate: (shot: Live) -> boolean)
	for index = #live, 1, -1 do
		if predicate(live[index]) then
			table.remove(live, index)
		end
	end
end

function Projectiles.Clear()
	table.clear(live)
end

return Projectiles
