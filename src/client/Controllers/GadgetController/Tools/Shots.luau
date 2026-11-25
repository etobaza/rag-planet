--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Common = require(script.Parent.Common)
local Effects = require(script.Parent.Parent.Effects)
local Out = require(script.Parent.Parent.Out)
local Types = require(script.Parent.Parent.Types)
local Visuals = require(script.Parent.Parent.Visuals)

type State = Types.State
type Context = Common.Context

local Shots = {}
local push = Config.Push

local function rocketJump(state: State, context: Context, muzzle: Vector3, direction: Vector3)
	if direction.Y > push.SelfPitch then
		return
	end
	local character = context.Character()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Model, state.Folder }
	local ground = workspace:Raycast(muzzle, direction * push.SelfReach, params)
	if not ground then
		return
	end
	local closeness = 1 - ground.Distance / push.SelfReach
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local back = if flat.Magnitude > 0.01 then -flat.Unit * push.SelfBack else Vector3.zero
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(
		velocity.X + back.X,
		math.max(velocity.Y, 0) + push.SelfUp * (0.45 + 0.55 * closeness),
		velocity.Z + back.Z
	)
	Out.Burst(state, "Dust", ground.Position, Vector3.yAxis, 14, 1.4)
	context.Feedback.Shake(0.35)
end

local function portal(state: State, context: Context, tool: Types.Tool, slot: number)
	if not Common.Ready(state, tool.Cooldown) then
		return
	end
	local muzzle, direction = Common.Aim(context, tool.Range)
	Packets.ToolFire:Fire(tool.Id, muzzle, direction, if slot == 1 then 1 else 0)
	local color = Config.Portal.Colors[slot]
	local part = Visuals.Ball(state, color, Vector3.one * 0.8, Enum.PartType.Ball, Enum.Material.Neon)
	Visuals.Fly(state, part, muzzle, direction * 320, 0, tool.Range / 320, 0)
	Out.Sound(state, "Gadget", "PortalShoot", muzzle, 1, if slot == 1 then 1 else 0.85)
	context.Feedback.Kick(tool.Weight * 0.5)
end

function Shots.Use(state: State, context: Context, tool: Types.Tool, down: boolean)
	if not down then
		return
	end
	local key = tool.Key
	if key == "PortalGun" then
		portal(state, context, tool, 1)
		return
	end
	if not Common.Ready(state, tool.Cooldown) then
		return
	end
	local muzzle, direction, point = Common.Aim(context, tool.Range)
	if key == "Banana" then
		Packets.ToolFire:Fire(tool.Id, muzzle, direction, 1)
		local flat = Vector3.new(direction.X, 0, direction.Z)
		local landing = if flat.Magnitude > 0.05 then muzzle + flat.Unit * 5 - Vector3.yAxis * 3 else point
		Effects.Shot(state, key, muzzle, landing)
		Out.Sound(state, "Gadget", "Throw", muzzle)
		return
	end
	Packets.ToolFire:Fire(tool.Id, muzzle, direction, 1)
	context.Feedback.Kick(tool.Weight)
	if key == "Lightning" then
		Out.Burst(state, "ArcSparks", muzzle, direction, 10)
		Out.Sound(state, "Element", "Charge", muzzle)
		Visuals.Flash(state, 0.08, 0.12)
	elseif key == "PushGun" then
		Effects.Push(state, muzzle, direction)
		rocketJump(state, context, muzzle, direction)
	elseif key == "BlackHole" then
		Effects.Shot(state, key, muzzle, direction * tool.Speed)
		Out.Sound(state, "Gadget", "VoidShoot", muzzle)
		context.Feedback.Shake(0.25)
	elseif key == "SwapRay" then
		local ray = Visuals.Ray(state, key)
		Visuals.Aim(ray, muzzle, point, state.Now)
		task.delay(0.12, function()
			Visuals.Free(state, ray)
		end)
		Out.Sound(state, "Gadget", "SwapZap", muzzle)
	elseif Gadgets.Darts[key] then
		Effects.Shot(state, key, muzzle, direction * tool.Speed)
		Out.Sound(state, "Gadget", "Dart", muzzle)
	end
end

function Shots.Alt(state: State, context: Context, tool: Types.Tool, down: boolean)
	if down and tool.Key == "PortalGun" then
		portal(state, context, tool, 2)
	end
end

return Shots
