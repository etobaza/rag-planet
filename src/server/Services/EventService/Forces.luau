--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BodyKinds = require(ReplicatedStorage.Sandbox.Body)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Event = Types.Event
type Body = Types.Body

export type Walker = { Player: Player, Root: BasePart, Position: Vector3 }

local Forces = {}

local torsos: { [Model]: BasePart } = setmetatable({}, { __mode = "k" }) :: any
local masses: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local snapshot: { Body } = {}
local knocked: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local throwLimit = 62
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 300

local function torso(model: Model): BasePart?
	local cached = torsos[model]
	if cached and cached.Parent == model then
		return cached
	end
	local found = model:FindFirstChild("UpperTorso") or model.PrimaryPart
	if found and found:IsA("BasePart") then
		torsos[model] = found
		return found
	end
	return nil
end

local function mass(model: Model): number
	local cached = masses[model]
	if not cached then
		cached = Ragdoll.Mass(model)
		masses[model] = cached
	end
	return cached
end

function Forces.Refresh(context: Context)
	table.clear(snapshot)
	for _, model in context.Services.NpcService:Each() do
		local part = torso(model)
		if part then
			table.insert(snapshot, { Model = model, Part = part, Position = part.Position })
		end
	end
end

function Forces.Bodies(_context: Context, center: Vector3, radius: number, flat: boolean?): { Body }
	local list: { Body } = {}
	for _, body in snapshot do
		local offset = body.Position - center
		local distance = if flat then Vector2.new(offset.X, offset.Z).Magnitude else offset.Magnitude
		if distance <= radius and body.Model.Parent then
			table.insert(list, body)
		end
	end
	return list
end

function Forces.Nearest(context: Context, point: Vector3, reach: number, flat: boolean?): Body?
	local best, gap = nil, reach
	for _, body in Forces.Bodies(context, point, reach, flat) do
		local offset = body.Position - point
		local distance = if flat then Vector2.new(offset.X, offset.Z).Magnitude else offset.Magnitude
		if distance <= gap then
			best, gap = body, distance
		end
	end
	return best
end

function Forces.Walkers(center: Vector3, radius: number): { Walker }
	local list: { Walker } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and player:GetAttribute("Walking") == true then
			local position = root.Position
			if (position - center).Magnitude <= radius then
				table.insert(list, { Player = player, Root = root, Position = position })
			end
		end
	end
	return list
end

function Forces.Contain(position: Vector3, velocity: Vector3): Vector3
	if not Site.Inside(position, 0) then
		return velocity
	end
	local rise = math.max(velocity.Y, 6)
	local flight = 2 * rise / Sandbox.Gravity
	local landing = position + Vector3.new(velocity.X, 0, velocity.Z) * flight
	local offset = Site.Local(landing)
	local halfX, halfZ = Site.Size.X / 2 - 12, Site.Size.Y / 2 - 12
	local x, z = velocity.X, velocity.Z
	if math.abs(offset.X) > halfX and math.sign(offset.X) == math.sign(x) then
		x = -x
	end
	if math.abs(offset.Z) > halfZ and math.sign(offset.Z) == math.sign(z) then
		z = -z
	end
	return Vector3.new(x, velocity.Y, z)
end

function Forces.Hit(
	context: Context,
	event: Event,
	body: Body,
	kind: number,
	amount: number,
	velocity: Vector3
)
	local safe = Forces.Contain(body.Position, velocity)
	context.Services.NpcService:Hit(body.Part, kind, amount, body.Position, safe * 40, event.Owner)
end

function Forces.Strike(context: Context, event: Event, body: Body, kind: number, amount: number)
	context.Services.NpcService:Hit(body.Part, kind, amount, body.Position, Vector3.zero, event.Owner)
end

function Forces.Push(context: Context, event: Event, body: Body, velocity: Vector3)
	local safe = Forces.Contain(body.Position, velocity)
	context.Services.NpcService:Push(body.Model, body.Part, safe * mass(body.Model), event.Owner)
end

function Forces.Steer(context: Context, event: Event, body: Body, target: Vector3, blend: number)
	local change = (target - body.Part.AssemblyLinearVelocity) * blend
	context.Services.NpcService:Push(body.Model, body.Part, change * mass(body.Model), event.Owner)
end

function Forces.Topple(context: Context, body: Body)
	context.Services.NpcService:Ragdoll(body.Model)
end

function Forces.Knock(context: Context, walker: Walker, velocity: Vector3, seconds: number)
	local now = os.clock()
	if now - (knocked[walker.Player] or 0) < 0.6 then
		return
	end
	knocked[walker.Player] = now
	context.Services.CombatService:Topple(walker.Player, seconds)
	local character = walker.Player.Character
	if character then
		local safe = Forces.Contain(walker.Position, velocity)
		Packets.SandboxPush:FireClient(walker.Player, walker.Root, safe * Ragdoll.Mass(character))
	end
end

function Forces.Blast(
	context: Context,
	event: Event,
	center: Vector3,
	radius: number,
	power: number,
	kind: number
)
	local combat = context.Services.CombatService
	combat.Hits.Explode(combat:Context(), center, radius, kind, power * 0.4, power * 28, event.Owner)
	if kind ~= BodyKinds.Blast then
		Forces.Wreck(context, center, radius, power * 0.4, power * 28 * Sandbox.ImpulseScale)
	end
	for _, walker in Forces.Walkers(center, radius) do
		local offset = walker.Position - center
		local falloff = math.clamp(1 - offset.Magnitude / radius, 0.2, 1)
		local away = Vector3.new(offset.X, 0, offset.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		Forces.Knock(context, walker, (away * 0.6 + Vector3.yAxis * 0.5) * power * 0.5 * falloff, 2.5)
	end
end

function Forces.Wreck(context: Context, center: Vector3, radius: number, damage: number, speed: number)
	if not Site.Inside(center, 0) then
		context.Services.TrafficService:Blast(center, radius, damage, speed, throwLimit, nil)
	end
end

function Forces.Raze(context: Context, center: Vector3, radius: number, power: number)
	if not Site.Inside(center, 0) then
		context.Services.FlightService:Blast(center, radius, power, nil)
	end
end

function Forces.Litter(context: Context, center: Vector3, radius: number, velocity: Vector3)
	if not Site.Inside(center, 0) then
		context.Services.StreetPropService:Strike(center, radius, velocity, nil)
	end
end

local function movable(context: Context, part: BasePart): BasePart?
	local root = part.AssemblyRootPart or part
	if not root.Anchored then
		return root
	elseif Site.Inside(root.Position, 0) then
		return nil
	end
	local ride: Model? = context.Services.VehicleService:Find(part)
	return ride and ride.PrimaryPart
end

function Forces.Props(context: Context, center: Vector3, radius: number): { BasePart }
	local sandbox = workspace:FindFirstChild("Sandbox")
	if not sandbox then
		return {}
	end
	overlap.FilterDescendantsInstances = { sandbox }
	local seen: { [BasePart]: boolean } = {}
	local list: { BasePart } = {}
	local npcs = sandbox:FindFirstChild("Npcs")
	for _, part in workspace:GetPartBoundsInRadius(center, radius, overlap) do
		local root = movable(context, part)
		if root and not seen[root] and not (npcs and root:IsDescendantOf(npcs)) then
			seen[root] = true
			table.insert(list, root)
			if #list >= 40 then
				break
			end
		end
	end
	return list
end

function Forces.Shove(context: Context, event: Event, part: BasePart, velocity: Vector3)
	local vehicles = context.Services.VehicleService
	local ride: Model? = if Site.Inside(part.Position, 0) then nil else vehicles:Find(part)
	if ride then
		vehicles:Wake(part, event.Owner)
		vehicles:Blast(ride, part.Position - velocity.Unit * 18, 20, 0, velocity.Magnitude, nil)
		return
	end
	local combat = context.Services.CombatService
	combat.Hits.Prop(
		combat:Context(),
		part,
		part.Position,
		Forces.Contain(part.Position, velocity) * 40,
		0,
		event.Owner
	)
end

function Forces.Emote(context: Context, model: Model, key: string, seconds: number)
	local npcs = context.Services.NpcService
	if npcs.Emote then
		npcs:Emote(model, key, seconds)
		return
	end
	model:SetAttribute("Pose", key)
	task.delay(seconds, function()
		if model:GetAttribute("Pose") == key then
			model:SetAttribute("Pose", nil)
		end
	end)
end

function Forces.Scare(context: Context, event: Event, center: Vector3, radius: number, seconds: number)
	local npcs = context.Services.NpcService
	for _, body in Forces.Bodies(context, center, radius) do
		if npcs.Scare then
			npcs:Scare(body.Model, center, seconds, event.Owner)
		else
			Forces.Emote(context, body.Model, "Cower", math.min(seconds, 2.5))
		end
	end
end

function Forces.Spawn(context: Context, event: Event, at: Vector3): Model?
	local services = context.Services
	local model = if Site.Inside(at, 0)
		then services.NpcService:Spawn(at, nil)
		else services.CityFolkService:Adopt(at)
	if model then
		table.insert(event.Spawned, model)
	end
	return model
end

function Forces.Share(event: Event, index: number): boolean
	local sites = event.Tally.Sites
	return sites[1] == event or (index - 1) % #sites == 0
end

function Forces.Tell(event: Event, count: number, final: boolean)
	for player, site in event.Tally.Viewers do
		if site == event then
			Packets.EventTally:FireClient(player, event.Def.Id, count, final)
		end
	end
end

function Forces.Retire(context: Context, event: Event)
	local npcs = context.Services.NpcService
	local spawned = event.Spawned
	if #spawned == 0 then
		return
	end
	task.delay(75, function()
		for _, model in spawned do
			if model.Parent then
				npcs:Despawn(model, nil, false)
			end
		end
	end)
end

function Forces.Extinguish(context: Context, body: Body)
	local state = context.Services.NpcService:Body(body.Model)
	if state and state.Burning > 0 then
		state.Burning = 0
	end
end

function Forces.Infected(model: Model): boolean
	return model:GetAttribute("Zombie") == true
end

function Forces.Alive(context: Context, model: Model): boolean
	local state = context.Services.NpcService:Body(model)
	return state ~= nil and state.Alive
end

return Forces
