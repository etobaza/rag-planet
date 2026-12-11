--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Shield = require(ReplicatedStorage.Law.Shield)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Packets = require(ReplicatedStorage.Packets)
local Types = require(script.Parent.Types)

local Hits = {}
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 400
overlap.CollisionGroup = Ragdoll.HitGroup
local blockers = RaycastParams.new()
blockers.FilterType = Enum.RaycastFilterType.Exclude
local ignored = { "Npcs", "Stuck", "Charges", "Zones" }
local ranged: { [string]: boolean } = { Gun = true, Throw = true, Launcher = true }

local function effectFor(kind: number): number
	if kind == Body.Fire then
		return Wire.Fire
	elseif kind == Body.Cold then
		return Wire.Shatter
	elseif kind == Body.Shock then
		return Wire.Zap
	elseif kind == Body.Blunt or kind == Body.Fall then
		return Wire.Thud
	end
	return Wire.Goo
end

function Hits.Victim(part: Instance): Player?
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			return player
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

local function pvp(a: Player, b: Player): boolean
	return a ~= b and a:GetAttribute("Pvp") == true and b:GetAttribute("Pvp") == true
end

local knockdowns: { [number]: { number } } = {
	[Body.Blast] = { 20, 3 },
	[Body.Bullet] = { 22, 3 },
	[Body.Fire] = { 24, 5 },
}
local knockdown = { 18, 4 }

function Hits.Player(
	context: Types.Context,
	victim: Player,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	impulse: Vector3,
	by: Player?
): boolean
	local other = by ~= nil and by ~= victim
	if victim:GetAttribute("Walking") ~= true or (other and not pvp(by :: Player, victim)) then
		return false
	end
	local character = victim.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return false
	end
	if amount > 0 and other and kind ~= Body.Blast then
		humanoid:TakeDamage(amount * 0.6)
		context.Services.FxService:Emit(
			effectFor(kind),
			point,
			-impulse.Unit,
			math.clamp(amount / 6, 1, 10),
			nil
		)
	end
	local speed = impulse.Magnitude * Sandbox.ImpulseScale
	local limits = knockdowns[kind] or knockdown
	if speed >= limits[1] or humanoid.Health <= 0 then
		context.Services.CombatService:Topple(victim, 2.5)
	end
	if speed >= limits[2] then
		Packets.SandboxPush:FireClient(victim, part, impulse * Sandbox.ImpulseScale * Ragdoll.Mass(character))
	end
	return true
end

function Hits.Prop(
	context: Types.Context,
	part: BasePart,
	point: Vector3,
	impulse: Vector3,
	amount: number,
	by: Player?,
	kind: number?,
	weight: number?
)
	local function credit(target: Instance)
		target:SetAttribute("HitBy", if by then by.UserId else nil)
		target:SetAttribute("HitKind", kind)
	end
	local vehicles = context.Services.VehicleService
	local woken = vehicles:Wake(part, by)
	if vehicles:Find(part) then
		if part:CanSetNetworkOwnership() then
			local push = impulse * Sandbox.ImpulseScale * math.min(part.AssemblyMass, Vehicles.Parts.Kick)
			local owner = part:GetNetworkOwner()
			if owner == nil then
				part:ApplyImpulseAtPosition(push, point)
			elseif owner ~= by or woken or kind == Body.Blast then
				Packets.VehiclePush:FireClient(owner, part, push, part.CFrame:PointToObjectSpace(point))
			end
		end
		vehicles:Hit(part, point, impulse, amount, by, kind)
		return
	end
	if not part:CanSetNetworkOwnership() then
		local playground = context.Services.PlaygroundService
		if
			amount > 0
			and playground
			and playground:Damage(part, kind or Body.Blunt, amount, point, impulse, by, weight)
		then
			return
		end
		local law = context.Services.LawService
		if law and law:Shot(part, point, impulse, amount, by, kind) then
			return
		end
		local breakable = part:GetAttribute("Breakable")
		if type(breakable) == "number" and amount > 0 then
			credit(part)
			part:SetAttribute("Breakable", breakable - amount)
		end
		return
	end
	local model = part:FindFirstAncestorOfClass("Model")
	local mass = part.AssemblyMass
	local push = impulse * Sandbox.ImpulseScale * math.min(mass, 60)
	local owner = part:GetNetworkOwner()
	if owner == nil then
		part:ApplyImpulseAtPosition(push, point)
	elseif owner ~= by then
		Packets.SandboxPush:FireClient(owner, part, push)
	end
	local target: Instance = model or part
	local health = target:GetAttribute("Health")
	if type(health) == "number" and amount > 0 then
		credit(target)
		target:SetAttribute("Health", health - amount)
	end
end

local function detail(tool: Tools.Tool, part: BasePart, point: Vector3, direction: Vector3): Body.Detail
	local half = part.Size / 2
	local here = part.CFrame:PointToObjectSpace(point)
	local towards = part.CFrame:VectorToObjectSpace(direction)
	return {
		X = math.clamp(here.X / half.X, -1, 1),
		Y = math.clamp(here.Y / half.Y, -1, 1),
		Z = math.clamp(here.Z / half.Z, -1, 1),
		DX = towards.X,
		DY = towards.Y,
		DZ = towards.Z,
		Edge = if tool.Edge > 0 then tool.Edge else nil,
		Pen = if tool.Pierce > 0 then tool.Pierce else nil,
		Item = if tool.Sticks then tool.Key else nil,
		Shred = if tool.Shred > 0 then true else nil,
	}
end

function Hits.Blocked(context: Types.Context, part: BasePart, direction: Vector3, tool: Tools.Tool?): boolean
	if not tool or not ranged[tool.Family] then
		return false
	end
	local model = context.Services.NpcService:Find(part)
	return model ~= nil and Shield.Blocks(model, part, direction)
end

function Hits.Apply(
	context: Types.Context,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	direction: Vector3,
	impulse: number,
	by: Player?,
	predicted: boolean,
	tool: Tools.Tool?
): boolean
	local push = direction.Unit * impulse
	local services = context.Services
	if Hits.Blocked(context, part, direction, tool) then
		services.FxService:Emit(Wire.Spark, point, -direction.Unit, 4, if predicted then by else nil)
		local model = services.NpcService:Find(part)
		if model then
			services.LawService:Blocked(model, point, -direction.Unit)
		end
		return true
	end
	local info = if tool then detail(tool, part, point, direction.Unit) else nil
	if services.NpcService:Hit(part, kind, amount, point, push, by, predicted, info) then
		local model = by and services.NpcService:Find(part)
		if by and model then
			services.ProgressService:Launched(
				by,
				model,
				impulse * Sandbox.ImpulseScale,
				if tool then tool.Key else nil
			)
		end
		if amount > 0 then
			local effect = effectFor(kind)
			local splash = if kind == Body.Bullet then 3 elseif kind == Body.Sharp then 5 else amount / 5
			services.FxService:Emit(
				effect,
				point,
				-direction.Unit,
				math.clamp(splash, 1, 14),
				if predicted then by else nil
			)
		end
		return true
	end
	local victim = Hits.Victim(part)
	if victim then
		return Hits.Player(context, victim, part, kind, amount, point, push, by)
	end
	if part:IsDescendantOf(workspace) then
		Hits.Prop(context, part, point, push, amount, by, kind, if tool then tool.Weight else nil)
		if amount > 0 then
			services.FxService:Emit(
				if kind == Body.Bullet then Wire.Spark else Wire.Dust,
				point,
				-direction.Unit,
				2,
				if predicted then by else nil
			)
		end
		return true
	end
	return false
end

type Group = { Npc: Model?, Victim: Player?, Parts: { BasePart }, Near: BasePart, Distance: number }

local function grouped(
	context: Types.Context,
	center: Vector3,
	radius: number,
	by: Player?
): { [Instance]: Group }
	local npcs, vehicles = context.Services.NpcService, context.Services.VehicleService
	local groups: { [Instance]: Group } = {}
	for _, part in workspace:GetPartBoundsInRadius(center, radius, overlap) do
		vehicles:Wake(part, by)
		local npc: Model? = npcs:Find(part)
		local victim = if npc then nil else Hits.Victim(part)
		local owner: Instance = npc
			or (if victim then victim.Character else nil)
			or part.AssemblyRootPart
			or part
		local distance = (part.Position - center).Magnitude
		local group = groups[owner]
		if not group then
			groups[owner] = { Npc = npc, Victim = victim, Parts = { part }, Near = part, Distance = distance }
		else
			table.insert(group.Parts, part)
			if distance < group.Distance then
				group.Near, group.Distance = part, distance
			end
		end
	end
	return groups
end

local function blocked(center: Vector3, group: Group): boolean
	local offset = group.Near.Position - center
	if offset.Magnitude < 0.5 then
		return false
	end
	local hit = workspace:Raycast(center, offset, blockers)
	return hit ~= nil and hit.Instance.AssemblyRootPart ~= group.Near.AssemblyRootPart
end

local function limbsOf(
	context: Types.Context,
	group: Group,
	center: Vector3,
	radius: number,
	power: number,
	kind: number,
	by: Player?,
	shade: number
)
	local torn: { [string]: boolean } = { [Body.Parts[group.Near.Name] or "Torso"] = true }
	local extra = 0
	for _, part in group.Parts do
		if extra >= 3 then
			break
		end
		local limb = Body.Parts[part.Name]
		if part ~= group.Near and limb and not torn[limb] then
			local amount = Combat.BlastDamage(power, (part.Position - center).Magnitude, radius, false)
				* shade
			if amount >= 18 then
				torn[limb] = true
				extra += 1
				context.Services.NpcService:Hit(part, kind, amount, part.Position, Vector3.zero, by, false)
			end
		end
	end
end

function Hits.Explode(
	context: Types.Context,
	center: Vector3,
	radius: number,
	kind: number,
	damage: number,
	impulse: number,
	by: Player?,
	cap: number?,
	tool: Tools.Tool?
)
	debug.profilebegin("Sandbox Combat Explode")
	local services = context.Services
	services.FxService:Emit(
		if kind == Body.Fire then Wire.Fire else Wire.Blast,
		center,
		Vector3.yAxis,
		radius,
		nil
	)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local roots: { Instance } = { sandbox or workspace }
	local bodies: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(roots, player.Character)
			table.insert(bodies, player.Character)
		end
	end
	if sandbox then
		for _, name in ignored do
			local folder = sandbox:FindFirstChild(name)
			if folder then
				table.insert(bodies, folder)
			end
		end
	end
	overlap.FilterDescendantsInstances = roots
	blockers.FilterDescendantsInstances = bodies
	local limit = cap or 62
	local speed = impulse * Sandbox.ImpulseScale
	local playground = services.PlaygroundService
	if playground then
		playground:Blast(center, radius, damage, kind, by)
	end
	services.CityFolkService:Blast(center, radius, kind, damage, impulse, by, cap)
	local vehicles = services.VehicleService
	local rocked: { [Model]: boolean } = {}
	for _, group in grouped(context, center, radius, by) do
		local shade = if blocked(center, group) then 0.3 else 1
		local near = group.Near
		local amount = Combat.BlastDamage(damage, group.Distance, radius, false) * shade
		local fling = Combat.BlastSpeed(speed, group.Distance, radius, limit) * shade
		local away = near.Position - center
		local direction = (if away.Magnitude > 0.05 then away.Unit else Vector3.yAxis)
			+ Vector3.new(0, 0.45, 0)
		local push = direction.Unit * fling / Sandbox.ImpulseScale
		if group.Npc then
			local body = services.NpcService:Body(group.Npc)
			if body and body.Alive and amount < 20 then
				local flat = Vector3.new(push.X, 0, push.Z)
				services.NpcService:Hit(near, Body.Blunt, amount, near.Position, flat, by, false)
			else
				services.NpcService:Hit(near, kind, amount, near.Position, push, by, false)
				limbsOf(context, group, center, radius, damage, kind, by, shade)
			end
			if by and tool then
				services.ProgressService:Launched(by, group.Npc, fling, tool.Key)
			end
		elseif group.Victim then
			Hits.Player(context, group.Victim, near, kind, amount, near.Position, push, by)
		else
			local ride: Model? = vehicles:Find(near)
			if ride then
				if not rocked[ride] then
					rocked[ride] = true
					vehicles:Blast(ride, center, radius, amount, fling, by)
				end
				continue
			end
			for _, part in group.Parts do
				if playground and playground:Structural(part) then
					continue
				end
				if part.Anchored or part == near then
					Hits.Prop(
						context,
						part,
						part.Position,
						if part.Anchored then Vector3.zero else push,
						amount,
						by,
						kind
					)
				end
			end
		end
	end
	if kind == Body.Blast then
		services.FlightService:Blast(center, radius, damage, by)
		services.TrafficService:Blast(center, radius, damage, speed, limit, by)
	end
	services.StreetPropService:Blast(center, radius, by)
	debug.profileend()
end

return Hits
