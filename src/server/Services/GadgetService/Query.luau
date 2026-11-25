--!strict

local Players = game:GetService("Players")
local Types = require(script.Parent.Types)

type Context = Types.Context

local Query = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
local ignore: { Instance } = {}
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 64

function Query.Bodies(context: Context): { Model }
	local now = os.clock()
	if now - context.BodiesAt > 0.2 then
		context.BodiesAt = now
		context.Bodies = context.Services.NpcService:Each()
	end
	return context.Bodies
end

function Query.Torso(context: Context, model: Model): BasePart?
	local cached = context.Torsos[model]
	if cached and cached.Parent == model then
		return cached
	end
	local found = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	if found and found:IsA("BasePart") then
		context.Torsos[model] = found
		return found
	end
	return nil
end

function Query.Root(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Query.Hand(player: Player): BasePart?
	local character = player.Character
	local hand = character
		and (character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart"))
	return if hand and hand:IsA("BasePart") then hand else nil
end

function Query.Cast(
	context: Context,
	player: Player?,
	origin: Vector3,
	direction: Vector3,
	range: number,
	radius: number?,
	extra: { Instance }?
): RaycastResult?
	table.clear(ignore)
	table.insert(ignore, context.Folder)
	local character = player and player.Character
	if character then
		table.insert(ignore, character)
	end
	if extra then
		for _, item in extra do
			table.insert(ignore, item)
		end
	end
	params.FilterDescendantsInstances = ignore
	if radius and radius > 0 then
		return workspace:Spherecast(origin, radius, direction * range, params)
	end
	return workspace:Raycast(origin, direction * range, params)
end

function Query.Near(roots: { Instance }, center: Vector3, radius: number, limit: number): { BasePart }
	overlap.FilterDescendantsInstances = roots
	overlap.MaxParts = limit
	return workspace:GetPartBoundsInRadius(center, radius, overlap)
end

function Query.Sandbox(): Instance?
	return workspace:FindFirstChild("Sandbox")
end

function Query.Loose(context: Context, part: BasePart): boolean
	if part.Anchored or part:IsDescendantOf(context.Folder) then
		return false
	end
	local sandbox = Query.Sandbox()
	return sandbox ~= nil and part:IsDescendantOf(sandbox) and context.Services.NpcService:Find(part) == nil
end

function Query.Victim(part: Instance): Player?
	local model = part:FindFirstAncestorOfClass("Model")
	return if model then Players:GetPlayerFromCharacter(model) else nil
end

function Query.Pvp(by: Player, victim: Player): boolean
	return by ~= victim and by:GetAttribute("Pvp") == true and victim:GetAttribute("Pvp") == true
end

function Query.Timer(context: Context, player: Player, key: string, seconds: number): boolean
	local timers = context.Timers[player]
	if not timers then
		timers = {}
		context.Timers[player] = timers
	end
	local now = os.clock()
	if now - (timers[key] or -math.huge) < seconds then
		return false
	end
	timers[key] = now
	return true
end

function Query.Every(context: Context, key: string, seconds: number, now: number): boolean
	if now < (context.Every[key] or 0) then
		return false
	end
	context.Every[key] = now + seconds
	return true
end

function Query.Part(
	context: Context,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = false
	part.CanTouch = false
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	local _ = context
	return part
end

function Query.Attach(part: BasePart, name: string, offset: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = offset
	attachment.Parent = part
	return attachment
end

function Query.Owner(part: BasePart): (boolean, Player?)
	if part.Anchored then
		return false, nil
	end
	local ok, owner = pcall(part.GetNetworkOwner, part)
	return ok, if ok then owner else nil
end

function Query.Owned(part: BasePart): boolean
	local simulated, owner = Query.Owner(part)
	return simulated and owner == nil
end

function Query.Kick(part: BasePart, velocity: Vector3, spin: Vector3)
	if Query.Owned(part) then
		part.AssemblyLinearVelocity += velocity
		part.AssemblyAngularVelocity += spin
	end
end

return Query
