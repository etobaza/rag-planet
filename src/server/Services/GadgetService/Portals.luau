--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Portals = {}
local config = Config.Portal
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.MaxParts = 32

local function close(context: Context, player: Player, slot: number)
	local pair = context.Portals[player]
	local portal = pair and pair[slot]
	if pair and portal then
		pair[slot] = nil
		portal.Part:Destroy()
	end
end

function Portals.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local slot = if charge > 0.5 then 1 else 2
	local result = Query.Cast(context, player, origin, direction, tool.Range)
	local surface = result and result.Instance
	if
		not result
		or not surface
		or not (surface :: BasePart).Anchored
		or context.Services.NpcService:Find(surface)
	then
		context.Fx(Gadgets.Fx.Refused, player.Character, origin, direction, nil)
		return
	end
	local frame = Fields.Face(result.Position + result.Normal * 0.06, result.Normal, direction)
	close(context, player, slot)
	local part = Query.Part(
		context,
		"Portal",
		Vector3.new(config.Size.X, config.Size.Y, 0.2),
		config.Colors[slot],
		Enum.Material.Neon
	)
	part.Transparency = 1
	part.CFrame = frame
	part:SetAttribute("Gadget", "Portal")
	part:SetAttribute("Slot", slot)
	part:SetAttribute("Owner", player.UserId)
	part:SetAttribute("Opened", workspace:GetServerTimeNow())
	part.Parent = context.Folder
	local pair = context.Portals[player]
	if not pair then
		pair = {}
		context.Portals[player] = pair
	end
	(pair :: { [number]: Types.Portal })[slot] = { Part = part, Frame = frame }
end

local function pass(
	context: Context,
	player: Player,
	enter: CFrame,
	exit: CFrame,
	root: BasePart,
	now: number
)
	local npcs = context.Services.NpcService
	local model = npcs:Find(root)
	local velocity = root.AssemblyLinearVelocity
	local carried = Fields.Carry(enter, exit, velocity, config.Exit * 2)
	if model then
		context.Services.ProgressService:Stunt(player, "Portal", 1)
		local pivot = model:GetPivot()
		model:PivotTo(Fields.Through(enter, exit, pivot, config.Exit))
		for _, item in model:GetChildren() do
			if item:IsA("BasePart") and not item.Anchored then
				item.AssemblyLinearVelocity =
					Fields.Carry(enter, exit, item.AssemblyLinearVelocity, config.Exit * 2)
				context.Crossed[item] = now
			end
		end
	else
		root.CFrame = Fields.Through(enter, exit, root.CFrame, config.Exit)
		root.AssemblyLinearVelocity = carried
	end
	context.Crossed[root] = now
	context.Fx(Gadgets.Fx.Pass, nil, exit.Position, exit.LookVector, nil)
end

local function scan(
	context: Context,
	player: Player,
	sandbox: Instance,
	enter: CFrame,
	exit: CFrame,
	now: number
)
	overlap.FilterDescendantsInstances = { sandbox }
	local box = enter * CFrame.new(0, 0, -config.Depth * 0.5)
	local size = Vector3.new(config.Size.X, config.Size.Y, config.Depth + 1)
	for _, part in workspace:GetPartBoundsInBox(box, size, overlap) do
		local root = part.AssemblyRootPart
		if not root or root.Anchored or part:IsDescendantOf(context.Folder) then
			continue
		end
		if now - (context.Crossed[root] or 0) < config.Cooldown or not Query.Owned(root) then
			continue
		end
		if Fields.Entering(enter, config.Size, config.Depth, root.Position, root.AssemblyLinearVelocity) then
			pass(context, player, enter, exit, root, now)
		end
	end
end

function Portals.Step(context: Context, _dt: number, now: number)
	local sandbox = Query.Sandbox()
	if not sandbox then
		return
	end
	for player, pair in context.Portals do
		local a, b = pair[1], pair[2]
		if a and b then
			scan(context, player, sandbox, a.Frame, b.Frame, now)
			scan(context, player, sandbox, b.Frame, a.Frame, now)
		end
	end
	for part, at in context.Crossed do
		if now - at > 2 then
			context.Crossed[part] = nil
		end
	end
end

function Portals.Left(context: Context, player: Player)
	close(context, player, 1)
	close(context, player, 2)
	context.Portals[player] = nil
end

function Portals.Clear(context: Context)
	for player in context.Portals do
		close(context, player, 1)
		close(context, player, 2)
	end
	table.clear(context.Portals)
end

return Portals
