--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local ToolArt = require(ReplicatedStorage.Sandbox.ToolArt)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Folders = require(script.Parent.Parent.Parent.Utils.SandboxFolders)
local SoundVariant = require(script.Parent.Parent.Parent.Utils.SoundVariant)
local Hits = require(script.Parent.Hits)
local Types = require(script.Parent.Types)

export type Charge = {
	Tool: Tools.Tool,
	Owner: Player?,
	Model: Model,
	Handle: BasePart,
	Host: BasePart?,
	Armed: boolean,
	Live: boolean,
}

local Charges = {}
local list: { Charge } = {}
local byPart: { [BasePart]: Charge } = {}
local globalLimit = 60
local chainShare: { [string]: number } =
	{ C4 = 0.6, StickyBomb = 0.6, TNT = 0.7, Mine = 0.7, Fireworks = 0.3 }
local shootable: { [string]: boolean } = { TNT = true, Mine = true, StickyBomb = true, Fireworks = true }
local blink: { [string]: { number } } = {
	C4 = { 1 / 0.9, 0.16 },
	Mine = { 1 / 1.6, 0.16 },
	StickyBomb = { 5, 0.08 },
}
local lamp = Color3.fromRGB(255, 40, 30)
local random = Random.new()

local function sound(parent: Instance, category: string, key: string, looped: boolean): Sound?
	local root = SoundService:FindFirstChild("Sfx")
	local group = root and root:FindFirstChild(category)
	local source = group and group:FindFirstChild(key)
	if source and source:IsA("Sound") then
		local copy = SoundVariant.Clone(source)
		copy.Looped = looped
		copy.RollOffMaxDistance = math.min(copy.RollOffMaxDistance, 120)
		copy.Parent = parent
		copy:Play()
		return copy
	end
	return nil
end

local function hurry(charge: Charge, particles: ParticleEmitter?, hiss: Sound?, left: number)
	if hiss then
		TweenService:Create(hiss, TweenInfo.new(left, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			PlaybackSpeed = hiss.PlaybackSpeed * 1.6,
		}):Play()
	end
	if particles and left > 1.2 then
		task.delay(left - 1.2, function()
			if charge.Live then
				particles.Rate *= 3
			end
		end)
	end
end

local function emitter(
	handle: BasePart,
	color: Color3,
	rate: number,
	life: number,
	speed: number,
	size: number
)
	local nozzle = Instance.new("Attachment")
	nozzle.Name = "Lamp"
	nozzle.Position = Vector3.new(0, handle.Size.Y * 0.5 + 0.1, 0)
	nozzle.Parent = handle
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(color)
	particles.LightEmission = 1
	particles.LightInfluence = 0
	particles.Rate = rate
	particles.Lifetime = NumberRange.new(life)
	particles.Speed = NumberRange.new(speed)
	particles.Size = NumberSequence.new(size)
	particles.LockedToPart = speed == 0
	particles.SpreadAngle = Vector2.new(25, 25)
	particles.Parent = nozzle
	return particles
end

local function release(charge: Charge)
	charge.Live = false
	for part, owner in byPart do
		if owner == charge then
			byPart[part] = nil
		end
	end
	local index = table.find(list, charge)
	if index then
		table.remove(list, index)
	end
	charge.Model:Destroy()
end

Charges.Release = release

local function prune(owner: Player?, tool: Tools.Tool)
	local mine = 0
	for index = #list, 1, -1 do
		local charge = list[index]
		local holder = charge.Owner
		if holder and holder.Parent == nil then
			release(charge)
		elseif charge.Owner == owner and charge.Tool.Id == tool.Id then
			mine += 1
		end
	end
	local cap = if tool.Limit > 0 then tool.Limit else 8
	while (mine >= cap or #list >= globalLimit) and #list > 0 do
		local oldest: Charge? = nil
		for _, charge in list do
			if charge.Owner == owner and charge.Tool.Id == tool.Id then
				oldest = charge
				break
			end
		end
		release(oldest or list[1])
		mine -= 1
	end
end

function Charges.Blast(context: Types.Context, at: Vector3, tool: Tools.Tool, by: Player?)
	Hits.Explode(
		context,
		at,
		tool.Radius,
		tool.Kind,
		tool.Damage,
		tool.Impulse,
		by,
		if tool.Fling > 0 then tool.Fling else nil,
		tool
	)
	if tool.Kind == Body.Blast then
		context.Services.FxService:Emit(Wire.Ash, at, Vector3.yAxis, tool.Radius * 0.5, nil)
	end
	for _, other in table.clone(list) do
		local share = chainShare[other.Tool.Key] or 0.6
		if other.Live and (other.Handle.Position - at).Magnitude <= tool.Radius * share then
			task.delay(0.12, Charges.Detonate, context, other)
		end
	end
end

function Charges.Detonate(context: Types.Context, charge: Charge)
	if not charge.Live then
		return
	end
	local at = charge.Handle.Position
	release(charge)
	Charges.Blast(context, at, charge.Tool, charge.Owner)
end

local function fly(context: Types.Context, charge: Charge)
	if not charge.Live then
		return
	end
	local handle = charge.Handle
	local host = charge.Host
	local npc: Model? = if host then context.Services.NpcService:Find(host) else nil
	if npc then
		context.Services.NpcService:Ragdoll(npc)
	elseif host == nil or host.Anchored then
		handle.Anchored = false
		handle.Massless = false
		handle:SetNetworkOwner(nil)
	end
	local mass = if npc then Ragdoll.Mass(npc) else handle.AssemblyMass
	local nozzle = Instance.new("Attachment")
	nozzle.Parent = handle
	local force = Instance.new("VectorForce")
	force.Attachment0 = nozzle
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Parent = handle
	emitter(handle, Color3.fromRGB(255, 190, 90), 40, 0.35, 8, 0.6)
	sound(handle, "Blast", "Whistle", true)
	local axis = (handle.CFrame.UpVector + Vector3.new(0, 1.4, 0)).Unit
	for _ = 1, 16 do
		if not charge.Live or not handle.Parent then
			return
		end
		local wobble = Vector3.new(random:NextNumber(-0.35, 0.35), 0, random:NextNumber(-0.35, 0.35))
		force.Force = (axis + wobble).Unit * mass * 170 + Vector3.new(0, mass * 60, 0)
		task.wait(0.1)
	end
	if not charge.Live then
		return
	end
	local at = handle.Position
	release(charge)
	context.Services.FxService:Emit(Wire.Confetti, at, Vector3.yAxis, 24, nil)
	Hits.Explode(context, at, charge.Tool.Radius, Body.Fire, charge.Tool.Damage * 10, 0, charge.Owner)
end

local function arm(context: Types.Context, charge: Charge)
	if not charge.Live then
		return
	end
	charge.Armed = true
	local times = blink.Mine
	emitter(charge.Handle, lamp, times[1], times[2], 0, 0.7)
	local handle = charge.Handle
	handle.CanTouch = true
	handle.Touched:Connect(function(other: BasePart)
		if not charge.Live or other:IsDescendantOf(charge.Model) then
			return
		end
		if other.AssemblyMass >= 4 or other.AssemblyLinearVelocity.Magnitude >= 25 then
			sound(handle, "Gadget", "Click", false)
			context.Services.FxService:Emit(Wire.Dust, handle.Position, Vector3.yAxis, 6, nil)
			Charges.Detonate(context, charge)
		end
	end)
end

function Charges.Place(
	context: Types.Context,
	owner: Player?,
	tool: Tools.Tool,
	at: CFrame,
	host: BasePart?,
	fuse: number?
): Charge
	prune(owner, tool)
	local model = ToolArt.Shot(tool.Key, tool.Grip)
	local handle = model.PrimaryPart :: BasePart
	model:PivotTo(at)
	if host and not host.Anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = host, handle
		weld.Parent = handle
	else
		handle.Anchored = true
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanQuery = true
		end
	end
	model:SetAttribute("Charge", tool.Id)
	model:SetAttribute("Owner", if owner then owner.UserId else nil)
	model.Parent = Folders.Get("Charges")
	local charge: Charge = {
		Tool = tool,
		Owner = owner,
		Model = model,
		Handle = handle,
		Host = host,
		Armed = tool.Key == "C4",
		Live = true,
	}
	table.insert(list, charge)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			byPart[item] = charge
		end
	end
	local key = tool.Key
	local times = blink[key]
	local light: ParticleEmitter? = nil
	if times and key ~= "Mine" then
		light = emitter(handle, lamp, times[1], times[2], 0, 0.6)
		sound(handle, "Gadget", "Beep", key == "StickyBomb")
	end
	if key == "Mine" then
		model:SetAttribute("Arms", workspace:GetServerTimeNow() + tool.Fuse)
		task.delay(tool.Fuse, arm, context, charge)
	elseif key == "Fireworks" then
		emitter(handle, Color3.fromRGB(255, 170, 60), 18, 0.25, 3, 0.25)
		sound(handle, "Blast", "Fuse", true)
		task.delay(fuse or tool.Fuse, fly, context, charge)
	elseif key == "TNT" or key == "StickyBomb" then
		local left = math.max(0.05, fuse or tool.Fuse)
		model:SetAttribute("Ends", workspace:GetServerTimeNow() + left)
		local hiss: Sound? = nil
		if key == "TNT" then
			light = emitter(handle, Color3.fromRGB(255, 200, 90), 30, 0.3, 4, 0.3)
			hiss = sound(handle, "Blast", "Fuse", true)
		end
		hurry(charge, light, hiss, left)
		task.delay(left, Charges.Detonate, context, charge)
	end
	return charge
end

function Charges.DetonateAll(context: Types.Context, owner: Player, tool: Tools.Tool): number
	local mine: { Charge } = {}
	for _, charge in list do
		if charge.Owner == owner and charge.Tool.Id == tool.Id and charge.Live then
			table.insert(mine, charge)
		end
	end
	task.spawn(function()
		for _, charge in mine do
			Charges.Detonate(context, charge)
			task.wait(0.09)
		end
	end)
	return #mine
end

function Charges.Hit(context: Types.Context, part: BasePart): boolean
	local charge = byPart[part]
	if not charge or not charge.Live then
		return false
	end
	if shootable[charge.Tool.Key] then
		task.delay(0.03, Charges.Detonate, context, charge)
	end
	return true
end

function Charges.Count(owner: Player, tool: Tools.Tool): number
	local count = 0
	for _, charge in list do
		if charge.Owner == owner and charge.Tool.Id == tool.Id and charge.Live then
			count += 1
		end
	end
	return count
end

function Charges.Near(at: Vector3, radius: number): boolean
	for _, charge in list do
		if charge.Live and (charge.Handle.Position - at).Magnitude <= radius then
			return true
		end
	end
	return false
end

function Charges.Clear()
	for _, charge in table.clone(list) do
		release(charge)
	end
end

return Charges
