--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Query = require(script.Parent.Query)
local Ropes = require(script.Parent.Ropes)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Lasso = {}
local config = Config.Lasso
local ropeConfig = Config.Rope
local legs = { "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftUpperLeg", "RightUpperLeg" }

local function grip(player: Player): Attachment?
	local hand = Query.Hand(player)
	if not hand then
		return nil
	end
	local existing = hand:FindFirstChild("GadgetGrip")
	if existing and existing:IsA("Attachment") then
		return existing
	end
	return Query.Attach(hand, "GadgetGrip", Vector3.new(0, -0.6, 0))
end

local function drop(context: Context, player: Player)
	local lasso = context.Lassos[player]
	if not lasso then
		return
	end
	context.Lassos[player] = nil
	local rope = lasso.Rope
	if rope then
		local tip = rope.Attachment1
		rope:Destroy()
		if tip then
			tip:Destroy()
		end
	end
	if lasso.Model then
		context.Services.NpcService:Release(lasso.Model, player)
	end
end

local function nearestPart(model: Model, at: Vector3): BasePart?
	local best, bestDistance = nil, math.huge
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" then
			local distance = (item.Position - at).Magnitude
			if table.find(legs, item.Name) then
				distance /= config.Leg
			end
			if distance < bestDistance then
				best, bestDistance = item, distance
			end
		end
	end
	return best
end

local function catch(context: Context, player: Player, lasso: Types.Lasso, model: Model)
	local npcs = context.Services.NpcService
	local from = grip(player)
	local part = nearestPart(model, lasso.Position)
	if not from or not part or not npcs:Grab(model, player) then
		drop(context, player)
		return
	end
	local tip = Query.Attach(part, "LassoLoop", Vector3.zero)
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0 = from
	rope.Attachment1 = tip
	rope.Length = math.max(config.Winch, (from.WorldPosition - tip.WorldPosition).Magnitude)
	rope.WinchEnabled = true
	rope.WinchTarget = config.Winch
	rope.WinchSpeed = config.Pull
	rope.WinchForce = Ragdoll.Mass(model) * workspace.Gravity * 4
	rope.WinchResponsiveness = 40
	rope.Visible = true
	rope.Color = BrickColor.new(ropeConfig.Color)
	rope.Thickness = ropeConfig.Thickness
	rope.Parent = context.Folder
	lasso.Rope = rope
	lasso.Model = model
	context.Fx(Gadgets.Fx.Grip, part, part.Position, Vector3.zero, nil)
	context.Services.ProgressService:Stunt(player, "Lasso", 1)
end

function Lasso.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	if context.Lassos[player] then
		drop(context, player)
		return
	end
	local power = math.max(config.MinPower, charge)
	local velocity = direction * tool.Speed * power
	context.Lassos[player] = {
		Position = origin,
		Velocity = velocity,
		Age = 0,
		Rope = nil,
		Model = nil,
		Tug = 0,
		Loop = nil,
	}
	context.Fx(Gadgets.Fx.Shot, player.Character, origin, velocity, player)
end

function Lasso.Use(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	verb: number,
	_target: Instance?,
	_point: Vector3,
	_direction: Vector3
)
	local lasso = context.Lassos[player]
	if not lasso then
		return
	end
	if verb == Gadgets.Verbs.Release then
		drop(context, player)
		return
	end
	local rope = lasso.Rope
	local root = Query.Root(player)
	local sandbox = Query.Sandbox()
	if verb ~= Gadgets.Verbs.TieOff or not rope or not root or not sandbox then
		return
	end
	local best, bestDistance = nil, config.TieReach
	for _, part in Query.Near({ sandbox }, root.Position, config.TieReach, 48) do
		local distance = (part.Position - root.Position).Magnitude
		if
			part.Anchored
			and part.Size.Y > 2
			and distance < bestDistance
			and not part:IsDescendantOf(context.Folder)
		then
			best, bestDistance = part, distance
		end
	end
	local tip = rope.Attachment1
	if not best or not tip then
		context.Fx(Gadgets.Fx.Refused, player.Character, root.Position, Vector3.zero, nil)
		return
	end
	local post = best :: BasePart
	local closest = post.CFrame:PointToObjectSpace(root.Position)
	local half = post.Size * 0.5
	local anchor = Query.Attach(
		post,
		"RopeEnd",
		Vector3.new(
			math.clamp(closest.X, -half.X, half.X),
			math.clamp(closest.Y, -half.Y, half.Y),
			math.clamp(closest.Z, -half.Z, half.Z)
		)
	)
	local model = lasso.Model
	context.Lassos[player] = nil
	rope:Destroy()
	local length = math.clamp((anchor.WorldPosition - tip.WorldPosition).Magnitude, 1, ropeConfig.MaxLength)
	Ropes.Tie(context, player, anchor, tip, length, Tools.ByKey.Rope.Limit)
	if model then
		context.Services.NpcService:Release(model, player)
	end
end

local function fly(context: Context, player: Player, lasso: Types.Lasso, dt: number, range: number)
	local from = lasso.Position
	lasso.Velocity -= Vector3.yAxis * workspace.Gravity * 0.5 * dt
	local to = from + lasso.Velocity * dt
	lasso.Position = to
	lasso.Age += dt
	local segment = to - from
	local length = segment.Magnitude
	for _, model in Query.Bodies(context) do
		local torso = Query.Torso(context, model)
		if not torso then
			continue
		end
		local offset = torso.Position - from
		local along = if length > 0 then math.clamp(offset:Dot(segment) / (length * length), 0, 1) else 0
		if (from + segment * along - torso.Position).Magnitude <= config.Catch then
			lasso.Position = from + segment * along
			catch(context, player, lasso, model)
			return
		end
	end
	local root = Query.Root(player)
	if lasso.Age > config.Life or not root or (to - root.Position).Magnitude > range then
		drop(context, player)
	end
end

function Lasso.Step(context: Context, dt: number, now: number)
	local tool = Tools.ByKey.Lasso
	for player, lasso in context.Lassos do
		local rope = lasso.Rope
		if not rope then
			fly(context, player, lasso, dt, tool.Range)
			continue
		end
		local fighter = context.Services.CombatService:Fighter(player)
		local held = fighter and fighter.Tool
		local from, tip = rope.Attachment0, rope.Attachment1
		if not held or held.Key ~= tool.Key or not from or not from.Parent or not tip or not tip.Parent then
			drop(context, player)
		elseif now >= lasso.Tug then
			lasso.Tug = now + config.Tug
			rope.WinchSpeed = if rope.WinchSpeed > (config.TugLow + config.TugHigh) / 2
				then config.TugLow
				else config.TugHigh
		end
	end
end

function Lasso.Left(context: Context, player: Player)
	drop(context, player)
end

function Lasso.Clear(context: Context)
	for player in context.Lassos do
		drop(context, player)
	end
end

return Lasso
