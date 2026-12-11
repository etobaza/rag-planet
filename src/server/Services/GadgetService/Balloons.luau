--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Balloons = {}
local config = Config.Balloon
local stringColor = Color3.fromRGB(232, 228, 220)
local light = PhysicalProperties.new(0.05, 0.3, 0.5)

local function pop(context: Context, balloon: Types.Balloon, gentle: boolean)
	local index = table.find(context.Balloons, balloon)
	if not index then
		return
	end
	table.remove(context.Balloons, index)
	local part = balloon.Part
	if part.Parent then
		local color = part.Color
		context.Fx(
			Gadgets.Fx.Pop,
			nil,
			part.Position,
			Vector3.new(color.R, color.G, color.B) * (if gentle then -1 else 1),
			nil
		)
	end
	part:Destroy()
	balloon.Tie:Destroy()
end

local function weight(model: Model?, part: BasePart): number
	local mass = if model then Ragdoll.Mass(model) else part.AssemblyMass
	return mass * workspace.Gravity
end

function Balloons.Hit(
	context: Context,
	player: Player?,
	tool: Types.Tool,
	part: BasePart,
	point: Vector3,
	_direction: Vector3
)
	if player and not Query.Timer(context, player, "Balloon", tool.Cooldown * 0.7) then
		return
	end
	local model = context.Services.NpcService:Find(part)
	if not model and not Query.Loose(context, part) then
		return
	end
	local mine: { Types.Balloon } = {}
	for _, balloon in context.Balloons do
		if balloon.Owner == player then
			table.insert(mine, balloon)
		end
	end
	if #mine >= tool.Limit then
		pop(context, mine[1], false)
	end
	if #context.Balloons >= config.Global then
		pop(context, context.Balloons[1], false)
	end
	local count = #context.Balloons
	local color = config.Colors[count % #config.Colors + 1]
	local balloon =
		Query.Part(context, "Balloon", Vector3.one * config.Size, color, Enum.Material.SmoothPlastic)
	balloon.Shape = Enum.PartType.Ball
	balloon.Reflectance = 0.12
	balloon.Anchored = false
	balloon.CanCollide = true
	balloon.CanQuery = true
	balloon.CustomPhysicalProperties = light
	balloon.Position = point + Vector3.new(0, config.String + config.Size * 0.5, 0)
	local knot = Query.Attach(balloon, "Knot", Vector3.new(0, -config.Size * 0.5, 0))
	local tie = Query.Attach(part, "BalloonTie", part.CFrame:PointToObjectSpace(point))
	local line = Instance.new("RopeConstraint")
	line.Attachment0 = knot
	line.Attachment1 = tie
	line.Length = config.String
	line.Visible = true
	line.Color = BrickColor.new(stringColor)
	line.Thickness = 0.04
	line.Parent = balloon
	local center = Query.Attach(balloon, "Center", Vector3.zero)
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = center
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	force.LineDirection = Vector3.yAxis
	force.LineVelocity = config.Rise
	force.MaxForce = config.Lift * weight(model, part)
	force.Parent = balloon
	balloon:SetAttribute("Gadget", "Balloon")
	balloon:SetAttribute("Health", 1)
	balloon:SetAttribute("Born", workspace:GetServerTimeNow())
	balloon.Parent = context.Folder
	tie.Destroying:Once(function()
		if balloon.Parent then
			balloon:Destroy()
		end
	end)
	local record: Types.Balloon = {
		Owner = player,
		Part = balloon,
		Force = force,
		Model = model,
		Lift = force.MaxForce,
		Born = os.clock(),
		Tie = tie,
	}
	table.insert(context.Balloons, record)
	balloon:GetAttributeChangedSignal("Health"):Connect(function()
		pop(context, record, false)
	end)
	if model then
		local on = 0
		for _, other in context.Balloons do
			if other.Model == model then
				on += 1
			end
		end
		if on >= config.Limp then
			context.Services.NpcService:Ragdoll(model)
		end
		if player and on == config.Limp then
			context.Services.ProgressService:Stunt(player, "BalloonLift", 1)
		end
	end
end

function Balloons.Step(context: Context, _dt: number, now: number)
	local ceiling = Site.Floor + config.PopHeight
	for index = #context.Balloons, 1, -1 do
		local balloon = context.Balloons[index]
		local part = balloon.Part
		local model = balloon.Model
		if not part.Parent or (model and not model.Parent) then
			pop(context, balloon, true)
			continue
		end
		if part.Position.Y > ceiling then
			pop(context, balloon, false)
			continue
		end
		local age = now - balloon.Born
		local lasting = Tools.ByKey.Balloon.Lasting
		if age > lasting + config.Deflate then
			pop(context, balloon, true)
		elseif age > lasting then
			local left = 1 - (age - lasting) / config.Deflate
			balloon.Force.MaxForce = balloon.Lift * left
			part:SetAttribute("Air", math.round(left * 20) / 20)
		end
	end
end

function Balloons.Left(context: Context, player: Player)
	for index = #context.Balloons, 1, -1 do
		local balloon = context.Balloons[index]
		if balloon.Owner == player then
			pop(context, balloon, true)
		end
	end
end

function Balloons.Clear(context: Context)
	for _, balloon in context.Balloons do
		balloon.Part:Destroy()
	end
	table.clear(context.Balloons)
end

return Balloons
