--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Utils.GlideRig)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Peels = {}
local config = Config.Banana
local yellow = Color3.fromRGB(240, 206, 60)
local slideTime = 0.7

local function remove(context: Context, peel: Types.Peel)
	local index = table.find(context.Peels, peel)
	if index then
		table.remove(context.Peels, index)
	end
	peel.Part:Destroy()
end

local function slideAway(part: BasePart, direction: Vector3)
	local rig =
		GlideRig.new(part, part.CFrame, part.CFrame:VectorToObjectSpace(direction), false, CFrame.identity)
	GlideRig.Play(rig, { Glide.Ease("QuadOut", slideTime, 0, config.Slide) })
	task.delay(slideTime, function()
		if part.Parent then
			GlideRig.Apply(rig, config.Slide)
		end
	end)
end

local function spin(context: Context, model: Model, torso: BasePart, axis: Vector3)
	local simulated, owner = Query.Owner(torso)
	if simulated and owner == nil then
		torso.AssemblyAngularVelocity += axis * config.Spin
	elseif owner then
		context.Fx(Gadgets.Fx.Spin, model, torso.Position, axis * config.Spin, nil)
	end
end

local function slip(context: Context, peel: Types.Peel, model: Model, torso: BasePart, heading: Vector3)
	local forward = if heading.Magnitude > 0.1 then heading.Unit else torso.CFrame.LookVector
	forward = Vector3.new(forward.X, 0, forward.Z).Unit
	local impulse = (forward * config.Forward + Vector3.yAxis * config.Up) * 40
	local npcs = context.Services.NpcService
	npcs:Hit(torso, Body.Blunt, 0, torso.Position, impulse, if peel.Owner.Parent then peel.Owner else nil)
	npcs:Ragdoll(model)
	spin(context, model, torso, forward:Cross(Vector3.yAxis))
	context.Fx(Gadgets.Fx.Slip, model, peel.Part.Position, forward, nil)
	peel.Slid = os.clock()
	slideAway(peel.Part, forward)
end

function Peels.Fire(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.05 then
		return
	end
	local spot = origin + flat.Unit * 5
	local result = Query.Cast(context, player, spot + Vector3.new(0, 3, 0), -Vector3.yAxis, 14)
	if not result or result.Normal.Y < 0.7 then
		context.Fx(Gadgets.Fx.Refused, player.Character, origin, spot, nil)
		return
	end
	local mine: { Types.Peel } = {}
	for _, peel in context.Peels do
		if peel.Owner == player then
			table.insert(mine, peel)
		end
	end
	if #mine >= config.Limit then
		remove(context, mine[1])
	end
	if #context.Peels >= config.Limit * 2 then
		remove(context, context.Peels[1])
	end
	local part = Query.Part(context, "Peel", Vector3.new(1.1, 0.22, 1.3), yellow, Enum.Material.SmoothPlastic)
	part.CFrame = CFrame.new(result.Position + Vector3.new(0, 0.11, 0))
		* CFrame.Angles(0, math.random() * math.pi * 2, 0)
	part:SetAttribute("Gadget", "Peel")
	part.Parent = context.Folder
	local peel: Types.Peel = { Part = part, Owner = player, Born = os.clock(), Slid = 0 }
	table.insert(context.Peels, peel)
	context.Fx(Gadgets.Fx.Shot, player.Character, origin, result.Position, player)
end

local function players(context: Context, peel: Types.Peel, at: Vector3)
	local combat = context.Services.CombatService
	for _, player in Players:GetPlayers() do
		local root = Query.Root(player)
		if not root or player:GetAttribute("Walking") ~= true then
			continue
		end
		local offset = root.Position - at
		local velocity = root.AssemblyLinearVelocity
		local planar = Vector3.new(velocity.X, 0, velocity.Z)
		if
			math.abs(offset.Y) < 4
			and Vector2.new(offset.X, offset.Z).Magnitude <= config.Trip
			and planar.Magnitude > config.MinSpeed
		then
			combat:Topple(player, config.Down)
			peel.Slid = os.clock()
			slideAway(peel.Part, planar.Unit)
			return
		end
	end
end

function Peels.Step(context: Context, _dt: number, now: number)
	for index = #context.Peels, 1, -1 do
		local peel = context.Peels[index]
		if not peel.Part.Parent then
			table.remove(context.Peels, index)
			continue
		end
		if now - peel.Slid < 0.8 then
			continue
		end
		local at = peel.Part.Position
		for _, model in Query.Bodies(context) do
			local torso = Query.Torso(context, model)
			local root = model:FindFirstChild("HumanoidRootPart")
			if not torso or not root or not root:IsA("BasePart") or model:GetAttribute("Mode") == "Down" then
				continue
			end
			local offset = root.Position - at
			if math.abs(offset.Y) > 4 or Vector2.new(offset.X, offset.Z).Magnitude > config.Trip then
				continue
			end
			local velocity = root.AssemblyLinearVelocity
			local planar = Vector3.new(velocity.X, 0, velocity.Z)
			if planar.Magnitude > config.MinSpeed then
				slip(context, peel, model, torso, planar)
				break
			end
		end
		players(context, peel, at)
	end
end

function Peels.Left(context: Context, player: Player)
	for index = #context.Peels, 1, -1 do
		if context.Peels[index].Owner == player then
			remove(context, context.Peels[index])
		end
	end
end

function Peels.Clear(context: Context)
	for index = #context.Peels, 1, -1 do
		remove(context, context.Peels[index])
	end
end

return Peels
