--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Shield = require(ReplicatedStorage.Law.Shield)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

type Hit = { Part: BasePart, Point: Vector3 }

local state = {
	Firing = false,
	Next = 0,
	Spin = 0,
	StopSpin = nil :: (() -> ())?,
}
local sight: Strike.Sight = { Aiming = false, Zoom = 0, Scoped = false }
local random = Random.new()
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.CollisionGroup = Ragdoll.HitGroup
local thick = RaycastParams.new()
thick.FilterType = Enum.RaycastFilterType.Include
local base: { Instance } = {}
local single: { Instance } = {}
local bodies: { Hit } = {}
local castBudget = 64
local segments = 8
local cycles: { [string]: string } = { Shotgun = "Gun/Pump", Sniper = "Gun/Bolt", HandCannon = "Gun/Cock" }

local function reset(context: Types.Context)
	table.clear(base)
	local character = context.Character()
	if character then
		table.insert(base, character)
	end
	local sandbox = workspace:FindFirstChild("Sandbox")
	local zones = sandbox and sandbox:FindFirstChild("Zones")
	if zones then
		table.insert(base, zones)
	end
	params.FilterDescendantsInstances = base
end

local function target(part: BasePart): boolean
	if Strike.Body(part) or Strike.Loose(part) then
		return true
	end
	local parent = part.Parent
	return parent ~= nil and (parent:GetAttribute("Charge") ~= nil or part:GetAttribute("Breakable") ~= nil)
end

local function trace(tool: Tools.Tool, origin: Vector3, direction: Vector3, budget: number): (Vector3, number)
	local pen = tool.Pierce
	local from = origin
	local remaining = tool.Range
	local used = 0
	local passed = 0
	local limit = Combat.Pierced(tool.Pierce)
	for _ = 1, segments do
		if used >= budget or remaining <= 0 then
			break
		end
		used += 1
		local result = workspace:Raycast(from, direction * remaining, params)
		if not result then
			return from + direction * remaining, used
		end
		local part = result.Instance
		remaining -= result.Distance
		if target(part) then
			table.insert(bodies, { Part = part, Point = result.Position })
			passed += 1
			pen -= Combat.BodyCost
			local body = Strike.Body(part)
			if pen <= 0 or passed >= limit or not body then
				return result.Position, used
			end
			params:AddToFilter(body)
			from = result.Position
		else
			single[1] = part
			thick.FilterDescendantsInstances = single
			used += 1
			local exit = workspace:Raycast(
				result.Position + direction * Combat.WallLimit,
				-direction * Combat.WallLimit,
				thick
			)
			local depth = if exit then Combat.WallLimit - exit.Distance else math.huge
			local cost = depth * (Combat.Materials[result.Material.Name] or 20)
			if depth > Combat.WallLimit or cost > pen then
				table.insert(bodies, { Part = part, Point = result.Position })
				return result.Position, used
			end
			pen -= cost
			from = result.Position + direction * (depth + 0.05)
			remaining -= depth
		end
	end
	return from, used
end

local function through(
	context: Types.Context,
	tool: Tools.Tool,
	muzzle: Vector3,
	ray: Vector3,
	finish: Vector3
): (Vector3, boolean)
	local spot = Strike.Folk(context, tool, muzzle, ray, (finish - muzzle).Magnitude, 0)
	if not spot then
		return finish, false
	elseif tool.Pierce <= Combat.BodyCost then
		table.clear(bodies)
		return spot, true
	end
	return finish, true
end

local function cars(
	context: Types.Context,
	tool: Tools.Tool,
	muzzle: Vector3,
	ray: Vector3,
	finish: Vector3
): (Vector3, boolean)
	local traffic = context.Controllers.TrafficController
	if not traffic then
		return finish, false
	end
	local point, driver = traffic:Strike(muzzle, ray, (finish - muzzle).Magnitude, tool.Damage)
	if not point then
		return finish, false
	end
	local depth = (point - muzzle).Magnitude
	for index = #bodies, 1, -1 do
		if (bodies[index].Point - muzzle).Magnitude > depth then
			table.remove(bodies, index)
		end
	end
	Strike.Effect(context, if driver then Wire.Goo else Wire.Spark, point, -ray, 4)
	return point, driver
end

local function shoot(context: Types.Context, tool: Tools.Tool)
	local root = Strike.Root(context)
	if not root then
		return
	end
	debug.profilebegin("Sandbox Gun shoot")
	reset(context)
	local eye, aim = context.Aim()
	local muzzle = context.Muzzle()
	local blocked = workspace:Raycast(root.Position, muzzle - root.Position, params)
	if blocked then
		muzzle = root.Position + Vector3.new(0, 1.4, 0)
	end
	local direction = Strike.Aimed(params, tool.Range, muzzle, eye, aim, context)
	Packets.ToolFire:Fire(tool.Id, muzzle, direction, Combat.Pack(0, 0, sight.Aiming))
	Strike.Act(context, "Shot")
	local spread = tool.Spread * (if sight.Aiming then 0.45 else 1)
	local spin = random:NextNumber(0, math.pi * 2)
	local frame = CFrame.lookAt(Vector3.zero, direction)
	local budget = castBudget
	local fx = Strike.Fx(context)
	local confirmed = false
	for pellet = 1, tool.Pellets do
		local x, y
		if tool.Pellets > 1 then
			x, y = Combat.Pattern(pellet, tool.Pellets, spin)
		else
			local radius, angle = math.sqrt(random:NextNumber()), random:NextNumber(0, math.pi * 2)
			x, y = radius * math.cos(angle), radius * math.sin(angle)
		end
		local ray = (frame * CFrame.Angles(y * spread, x * spread, 0)).LookVector
		table.clear(bodies)
		params.FilterDescendantsInstances = base
		local finish, used = trace(tool, muzzle, ray, math.max(budget, 2))
		budget -= used
		local driver = false
		finish, driver = cars(context, tool, muzzle, ray, finish)
		local passed, struck = through(context, tool, muzzle, ray, finish)
		finish = passed
		struck = struck or driver
		if struck and not confirmed then
			confirmed = true
			Strike.Confirm(context, tool, nil, false, 0)
			Strike.Sound(context, "Hit/Bullet", passed, 0.7)
		end
		if fx then
			fx:Tracer(muzzle, finish, tool.Key)
		end
		for _, hit in bodies do
			local part = hit.Part
			local model = Strike.Npc(part)
			if model and Shield.Blocks(model, part, ray) then
				Strike.Effect(context, Wire.Spark, hit.Point, -ray, 4)
				if target(part) then
					Packets.ToolHit:Fire(tool.Id, part, hit.Point, ray)
				end
				continue
			end
			Strike.Impact(context, part, tool.Kind, tool.Damage, hit.Point, ray)
			if target(part) then
				Packets.ToolHit:Fire(tool.Id, part, hit.Point, ray)
				local force = if Strike.Npc(part) then Sandbox.BulletForce[context.BulletForce()] else 1
				Strike.Push(part, ray, tool.Impulse * force)
				if not confirmed and Strike.Body(part) then
					confirmed = true
					Strike.Confirm(context, tool, part, false, 0)
					Strike.Sound(context, "Hit/Bullet", hit.Point, 0.7)
				end
			end
		end
	end
	if fx then
		fx:Muzzle(muzzle, direction, tool.Key)
	end
	local feedback = context.Feedback
	feedback.Kick(tool.Recoil * 0.55)
	if tool.Recoil >= 5 then
		feedback.Shake(0.04 + tool.Recoil * 0.012)
		feedback.Haptic(if tool.Recoil >= 10 then "Heavy" else "Medium")
	end
	local cycle = cycles[tool.Key]
	if cycle then
		task.delay(math.min(0.2, tool.Reload * 0.3), Strike.Sound, context, cycle, root, 0.7)
	end
	params.FilterDescendantsInstances = base
	debug.profileend()
end

local function spinDown()
	if state.StopSpin then
		state.StopSpin()
		state.StopSpin = nil
	end
	state.Spin = 0
end

local Gun: Types.Family = {}

function Gun.Equip(context: Types.Context, tool: Tools.Tool)
	state.Firing = false
	Strike.Unsight(sight)
	reset(context)
	Strike.Speed(context, Tools.SpeedFactor(tool))
end

function Gun.Unequip(context: Types.Context, _tool: Tools.Tool)
	state.Firing = false
	spinDown()
	Strike.Unsight(sight)
	Strike.Speed(context, 1)
end

function Gun.Use(context: Types.Context, tool: Tools.Tool, down: boolean)
	state.Firing = down
	local now = os.clock()
	if tool.Hold > 0 then
		if down and not state.StopSpin then
			state.StopSpin = Strike.Loop(context, "Gun/Spin", Strike.Root(context))
		elseif not down then
			spinDown()
		end
		return
	end
	if down and not tool.Auto and now >= state.Next then
		state.Next = now + tool.Cooldown
		shoot(context, tool)
	end
end

function Gun.Alt(_context: Types.Context, _tool: Tools.Tool, down: boolean)
	sight.Aiming = down
end

function Gun.Step(context: Types.Context, tool: Tools.Tool, dt: number)
	Strike.Step(context)
	Strike.Zoom(sight, tool, dt)
	if not state.Firing or not tool.Auto then
		return
	end
	if tool.Hold > 0 then
		state.Spin = math.min(1, state.Spin + dt / tool.Hold)
		if state.Spin < 1 then
			return
		end
	end
	local now = os.clock()
	if state.Next < now - tool.Cooldown then
		state.Next = now
	end
	local shots = 0
	while shots < 2 and now >= state.Next do
		shots += 1
		state.Next += tool.Cooldown
		shoot(context, tool)
	end
end

return Gun
