--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Void = {}
local config = Config.Void
local fling = 62 * 40

local function collapse(context: Context, index: number)
	local void = table.remove(context.Voids, index)
	if not void then
		return
	end
	local part = void.Part
	if not part then
		return
	end
	local center = part.Position
	part:Destroy()
	local tool = void.Tool
	local combat = context.Services.CombatService
	local radius = tool.Radius * config.BlastRadius
	context.Fx(Gadgets.Fx.Collapse, nil, center, Vector3.new(radius, 0, 0), nil)
	combat.Hits.Explode(
		combat:Context(),
		center,
		radius,
		Body.Blast,
		tool.Damage * config.BlastPower,
		math.min(tool.Impulse, fling),
		if void.Owner.Parent then void.Owner else nil
	)
end

local function open(context: Context, void: Types.Void, at: Vector3)
	local tool = void.Tool
	local part =
		Query.Part(context, "Void", Vector3.one * config.Core, Color3.new(), Enum.Material.SmoothPlastic)
	part.Shape = Enum.PartType.Ball
	part.Transparency = 1
	part.Position = at
	local now = workspace:GetServerTimeNow()
	part:SetAttribute("Gadget", "Void")
	part:SetAttribute("Radius", tool.Radius)
	part:SetAttribute("Pull", config.Pull)
	part:SetAttribute("MaxSpeed", config.MaxSpeed)
	part:SetAttribute("Opened", now)
	part:SetAttribute("Ends", now + tool.Lasting)
	part.Parent = context.Folder
	void.Part = part
	void.Position = at
	void.Opened = os.clock()
	void.Ends = void.Opened + tool.Lasting
end

function Void.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local mine = 0
	for index = #context.Voids, 1, -1 do
		if context.Voids[index].Owner == player then
			mine += 1
			if mine >= config.PerPlayer then
				collapse(context, index)
			end
		end
	end
	if #context.Voids >= config.Limit then
		context.Fx(Gadgets.Fx.Refused, player.Character, origin, direction, nil)
		return
	end
	table.insert(context.Voids, {
		Owner = player,
		Tool = tool,
		Position = origin,
		Velocity = direction * tool.Speed,
		Travelled = 0,
		Part = nil,
		Opened = 0,
		Ends = math.huge,
		Scanned = 0,
		Candidates = {},
		Caught = {},
	})
	context.Fx(Gadgets.Fx.Shot, player.Character, origin, direction * tool.Speed, player)
end

local function scan(context: Context, void: Types.Void, center: Vector3, radius: number)
	table.clear(void.Candidates)
	local sandbox = Query.Sandbox()
	if not sandbox then
		return
	end
	local npcs = context.Services.NpcService
	local seen: { [BasePart]: boolean } = {}
	for _, part in Query.Near({ sandbox }, center, radius, 96) do
		local root = part.AssemblyRootPart
		if not root or seen[root] or root.Anchored then
			continue
		end
		seen[root] = true
		local model = npcs:Find(root)
		if model then
			npcs:Ragdoll(model)
			if not void.Caught[model] then
				void.Caught[model] = true
				context.Services.ProgressService:Stunt(void.Owner, "Singularity", 1)
			end
		end
		if Query.Owned(root) and #void.Candidates < config.Candidates then
			table.insert(void.Candidates, root)
		end
	end
end

local function fly(context: Context, void: Types.Void, dt: number)
	local step = void.Velocity * dt
	local result = Query.Cast(context, void.Owner, void.Position, step.Unit, step.Magnitude, 0.6)
	if result then
		open(context, void, result.Position + result.Normal * (config.Core * 0.5))
		return
	end
	void.Position += step
	void.Travelled += step.Magnitude
	if void.Travelled >= void.Tool.Range then
		open(context, void, void.Position)
	end
end

function Void.Step(context: Context, dt: number, now: number)
	for index = #context.Voids, 1, -1 do
		local void = context.Voids[index]
		local part = void.Part
		if not part then
			fly(context, void, dt)
			continue
		end
		if now >= void.Ends or not part.Parent then
			collapse(context, index)
			continue
		end
		local center = part.Position
		local radius = void.Tool.Radius
		if now - void.Scanned >= config.Scan then
			void.Scanned = now
			scan(context, void, center, radius)
		end
		local ramp = math.clamp((now - void.Opened) / config.Grow, 0, 1)
		for _, root in void.Candidates do
			if root.Parent and not root.Anchored then
				root.AssemblyLinearVelocity = Fields.Pull(
					center - root.Position,
					root.AssemblyLinearVelocity,
					radius,
					config.Pull * ramp,
					config.MaxSpeed,
					dt
				)
			end
		end
	end
end

function Void.Left(context: Context, player: Player)
	for index = #context.Voids, 1, -1 do
		if context.Voids[index].Owner == player then
			collapse(context, index)
		end
	end
end

function Void.Clear(context: Context)
	for index = #context.Voids, 1, -1 do
		local void = context.Voids[index]
		if void.Part then
			void.Part:Destroy()
		end
	end
	table.clear(context.Voids)
end

return Void
