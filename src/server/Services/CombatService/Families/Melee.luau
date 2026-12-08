--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Hits = require(script.Parent.Parent.Hits)
local Stuck = require(script.Parent.Parent.Stuck)
local Types = require(script.Parent.Parent.Types)

type Swing = { Tool: number, At: number, Charge: number, Bodies: number, Seen: { [Instance]: boolean } }
type Dig = { Model: Model, Scoops: number, At: number }

local Melee = {}
local swings: { [Types.Fighter]: Swing } = setmetatable({} :: any, { __mode = "k" })
local ticks: { [Types.Fighter]: number } = setmetatable({} :: any, { __mode = "k" })
local digs: { [Types.Fighter]: Dig } = setmetatable({} :: any, { __mode = "k" })
local nearby = OverlapParams.new()
nearby.FilterType = Enum.RaycastFilterType.Include
nearby.MaxParts = 64
nearby.CollisionGroup = Ragdoll.HitGroup

local function rootOf(fighter: Types.Fighter): BasePart?
	local character = fighter.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function slackOf(fighter: Types.Fighter): number
	return math.min(fighter.Player:GetNetworkPing() * 2, 0.5)
end

local function window(tool: Tools.Tool): number
	if tool.Key == "Slam" then
		return tool.Windup + tool.Active + tool.Recovery + 0.5
	end
	return tool.Active + 0.3
end

local function nearest(origin: Vector3, direction: Vector3, reach: number): Model?
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Npcs")
	if not folder then
		return nil
	end
	nearby.FilterDescendantsInstances = { folder }
	local best, gap = nil, math.huge
	for _, part in workspace:GetPartBoundsInRadius(origin + direction * reach * 0.5, reach * 0.5 + 2, nearby) do
		local model = part.Parent
		local distance = (part.Position - origin).Magnitude
		if model and model:IsA("Model") and distance < gap then
			best, gap = model, distance
		end
	end
	return best
end

local function strike(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3,
	charge: number,
	root: BasePart
)
	local npcs = context.Services.NpcService
	local model: Model? = npcs:Find(part)
	local scaleDamage, scaleKnock = Combat.Scale(tool, charge)
	local amount = tool.Damage * scaleDamage
	local limb = Body.Parts[part.Name]
	if tool.Edge > 0 and limb and limb ~= "Torso" and limb ~= "Head" then
		amount *= 1 + tool.Edge * 0.5
	end
	local mode = model and model:GetAttribute("Mode")
	local downed = mode == "Down" or mode == "Dead" or mode == "Held"
	local push, impulse =
		Combat.Swing(tool, part.Name, direction, scaleKnock, root.AssemblyLinearVelocity, downed)
	local body = if model then npcs:Body(model) else nil
	local state = if body and limb then body.Limbs[limb] else nil
	local wounds = if state and limb ~= "Head" and limb ~= "Torso" then state.Wounds else nil
	Hits.Apply(context, part, tool.Kind, amount, point, push, impulse, fighter.Player, true, tool)
	if model and amount > 0 then
		context.Services.ProgressService:Melee(
			fighter.Player,
			tool,
			wounds ~= nil and state ~= nil and state.Wounds > wounds
		)
	end
	if model and tool.Knockout > 0 and body and body.Alive then
		body.Daze = math.max(body.Daze, tool.Knockout)
		npcs:Ragdoll(model)
	end
end

function Melee.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local power, _, alt = Combat.Unpack(charge)
	if alt then
		Melee.Alt(context, fighter, tool, origin, direction)
		return
	end
	if tool.Key == "Mop" then
		local flat = Vector3.new(direction.X, 0, direction.Z)
		local spot = origin
			+ (if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero) * 3
			- Vector3.new(0, 2.8, 0)
		context.Services.FxService:Emit(Wire.Wipe, spot, Vector3.yAxis, 3, fighter.Player)
	end
	swings[fighter] = {
		Tool = tool.Id,
		At = os.clock(),
		Charge = if tool.Hold > 0 then math.clamp(power, 0, 1) else 0,
		Bodies = 0,
		Seen = {},
	}
end

function Melee.Hit(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3
)
	local root = rootOf(fighter)
	if not root then
		return
	end
	local now = os.clock()
	local slack = slackOf(fighter)
	local charge = 0
	local owner: Instance = context.Services.NpcService:Find(part) or Hits.Victim(part) or part
	local swing = swings[fighter]
	if tool.Key == "Chainsaw" then
		if now - (ticks[fighter] or 0) < 0.07 then
			return
		end
		ticks[fighter] = now
	elseif not swing or swing.Tool ~= tool.Id or now - swing.At > window(tool) + slack then
		return
	elseif swing.Seen[owner] or swing.Bodies >= Combat.Bodies(tool) then
		return
	else
		charge = swing.Charge
	end
	local reach = tool.Range
		+ charge
		+ 3
		+ part.Size.Magnitude * 0.5
		+ root.AssemblyLinearVelocity.Magnitude * slack
	if (root.Position - point).Magnitude > reach then
		return
	end
	if swing and tool.Key ~= "Chainsaw" then
		swing.Seen[owner] = true
		swing.Bodies += 1
	end
	strike(context, fighter, tool, part, point, direction, charge, root)
end

function Melee.Alt(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3
)
	local root = rootOf(fighter)
	if not root then
		return
	end
	local model = nearest(root.Position, direction, tool.Range + 2)
	if not model then
		return
	end
	local npcs = context.Services.NpcService
	local progress = context.Services.ProgressService
	if tool.Key == "Crowbar" then
		if Stuck.Pry(context, model, fighter.Player) then
			progress:Stunt(fighter.Player, "Pull", 1)
		end
	elseif tool.Key == "Shovel" then
		local body = npcs:Body(model)
		if not body or body.Alive then
			return
		end
		local previous = digs[fighter]
		local dig: Dig = if previous
				and previous.Model == model
				and os.clock() - previous.At <= 6
			then previous
			else { Model = model, Scoops = 0, At = 0 }
		digs[fighter] = dig
		dig.Scoops += 1
		dig.At = os.clock()
		local torso = model:FindFirstChild("UpperTorso") or model.PrimaryPart
		local spot = if torso and torso:IsA("BasePart") then torso.Position else origin
		context.Services.FxService:Emit(Wire.Dig, spot, Vector3.yAxis, dig.Scoops, nil)
		if dig.Scoops >= 3 then
			digs[fighter] = nil
			if npcs.Bury and npcs:Bury(model, fighter.Player) then
				progress:Stunt(fighter.Player, "Grave", 1)
			end
		end
	end
end

return Melee
