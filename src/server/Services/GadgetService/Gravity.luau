--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Images = require(ReplicatedStorage.Assets.Images)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Gravity = {}
local config = Config.Gravity
local beamColor = ColorSequence.new(Color3.fromRGB(120, 200, 255), Color3.fromRGB(60, 120, 255))

local function tether(player: Player, part: BasePart): { Instance }
	local hand = Query.Hand(player)
	if not hand then
		return {}
	end
	local from = hand:FindFirstChild("GadgetGrip")
	if not from or not from:IsA("Attachment") then
		from = Query.Attach(hand, "GadgetGrip", Vector3.new(0, -0.6, 0))
	end
	local tip = Query.Attach(part, "GravityTip", Vector3.zero)
	local line = Instance.new("Beam")
	line.Name = "GravityTether"
	line.Attachment0 = from :: Attachment
	line.Attachment1 = tip
	line.Texture = Images.Effects.LightningBeam
	line.TextureMode = Enum.TextureMode.Stretch
	line.TextureSpeed = 2.5
	line.Width0, line.Width1 = 0.5, 0.9
	line.Color = beamColor
	line.LightEmission = 1
	line.Brightness = 2
	line.Segments = 8
	line.CurveSize0 = 1.5
	line.FaceCamera = true
	line.Parent = part
	return { tip, line }
end

local function release(context: Context, player: Player)
	local hold = context.Holds[player]
	if not hold then
		return
	end
	context.Holds[player] = nil
	for _, item in hold.Visuals do
		item:Destroy()
	end
	local model = hold.Model
	if model then
		context.Services.NpcService:Release(model, player)
	else
		local part = hold.Part
		task.delay(Sandbox.OwnershipSeconds, function()
			if part.Parent and not part.Anchored and context.Holds[player] == nil then
				pcall(part.SetNetworkOwnershipAuto, part)
			end
		end)
	end
	context.Fx(Gadgets.Fx.Drop, hold.Part, hold.Part.Position, Vector3.zero, nil)
end

function Gravity.Hit(
	context: Context,
	player: Player,
	tool: Types.Tool,
	part: BasePart,
	point: Vector3,
	_direction: Vector3
)
	if context.Holds[player] or not Query.Timer(context, player, "Gravity", tool.Cooldown * 0.5) then
		return
	end
	local npcs = context.Services.NpcService
	local root = Query.Root(player)
	local model = npcs:Find(part)
	if not root or not (model or Query.Loose(context, part)) then
		return
	end
	if not Beam.Clear(context, part, root.Position + Vector3.new(0, 1.5, 0), player, model) then
		return
	end
	local held = if model then Query.Torso(context, model) or part else part
	if model then
		if not npcs:Grab(model, player) then
			context.Fx(Gadgets.Fx.Refused, part, point, Vector3.zero, nil)
			return
		end
	elseif not pcall(part.SetNetworkOwner, part, player) then
		return
	end
	context.Holds[player] = { Model = model, Part = held, Since = os.clock(), Visuals = tether(player, held) }
	context.Fx(Gadgets.Fx.Grip, held, held.Position, Vector3.new(config.Hold, 0, 0), nil)
end

function Gravity.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local hold = context.Holds[player]
	if not hold then
		context.Fx(Gadgets.Fx.Launch, player.Character, origin, direction, player)
		return
	end
	local speed = math.min(config.MaxLaunch, tool.Impulse / 40 * config.Launch)
	local part = hold.Part
	local model = hold.Model
	release(context, player)
	if model then
		context.Services.NpcService:Hit(
			part,
			Body.Blunt,
			0,
			part.Position,
			direction * speed * 40,
			player,
			true
		)
	else
		local combat = context.Services.CombatService
		combat.Hits.Prop(combat:Context(), part, part.Position, direction * speed * 40, 0, player)
	end
	context.Fx(Gadgets.Fx.Launch, player.Character, origin, direction, player)
end

function Gravity.Use(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	verb: number,
	_target: Instance?,
	_point: Vector3,
	_direction: Vector3
)
	if verb == Gadgets.Verbs.Drop then
		release(context, player)
	end
end

function Gravity.Step(context: Context, _dt: number, _now: number)
	for player, hold in context.Holds do
		local fighter = context.Services.CombatService:Fighter(player)
		local tool = fighter and fighter.Tool
		local root = Query.Root(player)
		local part = hold.Part
		local far = not root
			or (root.Position - part.Position).Magnitude > (if tool then tool.Range else 0) + config.Slack
		if not tool or tool.Key ~= "GravityGun" or not part.Parent or far then
			release(context, player)
		end
	end
end

function Gravity.Left(context: Context, player: Player)
	release(context, player)
end

function Gravity.Clear(context: Context)
	for player in context.Holds do
		release(context, player)
	end
end

return Gravity
