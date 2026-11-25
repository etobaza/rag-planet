--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Magnet = {}
local config = Config.Magnet

local function stop(context: Context, player: Player)
	local field = context.Fields[player]
	if field then
		context.Fields[player] = nil
		field.Part:Destroy()
	end
end

function Magnet.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local field = context.Fields[player]
	if not field then
		local part = Query.Part(context, "Field", Vector3.one, Color3.new(), Enum.Material.SmoothPlastic)
		part.Transparency = 1
		part:SetAttribute("Gadget", "Field")
		part:SetAttribute("Radius", tool.Range)
		part:SetAttribute("Angle", config.HalfAngle)
		part:SetAttribute("Pull", config.Pull)
		part:SetAttribute("MaxSpeed", config.MaxSpeed)
		part:SetAttribute("Stop", config.Stop)
		part.CFrame = CFrame.lookAlong(origin, direction)
		part.Parent = context.Folder
		field = { Part = part, Seen = 0, Candidates = {}, Scanned = 0, Caught = {} }
		context.Fields[player] = field
	end
	local current = field :: Types.Field
	current.Seen = os.clock()
	local frame = CFrame.lookAlong(origin, direction)
	if
		(current.Part.Position - origin).Magnitude > 0.5
		or current.Part.CFrame.LookVector:Dot(direction) < 0.995
	then
		current.Part.CFrame = frame
	end
	Beam.Mark(context, player, origin + direction * 4)
end

local function scan(context: Context, player: Player, field: Types.Field, frame: CFrame, radius: number)
	table.clear(field.Candidates)
	local sandbox = Query.Sandbox()
	if not sandbox then
		return
	end
	local npcs = context.Services.NpcService
	local seen: { [BasePart]: boolean } = {}
	local center = frame.Position + frame.LookVector * radius * 0.5
	for _, part in Query.Near({ sandbox }, center, radius * 0.55, 96) do
		local root = part.AssemblyRootPart
		if not root or seen[root] or root.Anchored or part:IsDescendantOf(context.Folder) then
			continue
		end
		seen[root] = true
		if not Fields.Cone(frame.Position, frame.LookVector, root.Position, radius, config.HalfAngle) then
			continue
		end
		local model = npcs:Find(root)
		if model then
			npcs:Ragdoll(model)
			if not field.Caught[model] then
				field.Caught[model] = true
				context.Services.ProgressService:Stunt(player, "Magnet", 1)
			end
		end
		if Query.Owned(root) and #field.Candidates < Config.Void.Candidates then
			table.insert(field.Candidates, root)
		end
	end
end

function Magnet.Step(context: Context, dt: number, now: number)
	for player, field in context.Fields do
		if now - field.Seen > config.Idle or not field.Part.Parent then
			stop(context, player)
			continue
		end
		local frame = field.Part.CFrame
		local radius = field.Part:GetAttribute("Radius") :: number
		if now - field.Scanned >= Config.Void.Scan then
			field.Scanned = now
			scan(context, player, field, frame, radius)
		end
		local target = frame.Position + frame.LookVector * config.Stop
		for _, root in field.Candidates do
			if root.Parent and not root.Anchored then
				root.AssemblyLinearVelocity = Fields.Pull(
					target - root.Position,
					root.AssemblyLinearVelocity,
					radius,
					config.Pull,
					config.MaxSpeed,
					dt
				)
			end
		end
	end
end

function Magnet.Left(context: Context, player: Player)
	stop(context, player)
end

function Magnet.Clear(context: Context)
	for player in context.Fields do
		stop(context, player)
	end
end

return Magnet
