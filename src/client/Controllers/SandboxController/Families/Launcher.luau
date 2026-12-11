--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

local state = { Drawing = false, At = 0, Next = 0, Full = false }
local sight: Strike.Sight = { Aiming = false, Zoom = 0, Scoped = false }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.CollisionGroup = Ragdoll.HitGroup

local function hooked(context: Types.Context): boolean
	local character = context.Character()
	local hand = character and character:FindFirstChild("RightHand")
	local grip = hand and hand:FindFirstChild("HarpoonLine")
	local sandbox = workspace:FindFirstChild("Sandbox")
	local lines = sandbox and sandbox:FindFirstChild("Lines")
	if not grip or not lines then
		return false
	end
	for _, rope in lines:GetChildren() do
		if rope:IsA("RopeConstraint") and rope.Attachment0 == grip then
			return true
		end
	end
	return false
end

local function fire(context: Types.Context, tool: Tools.Tool, draw: number)
	local root = Strike.Root(context)
	if not root then
		return
	end
	local character = context.Character()
	params.FilterDescendantsInstances = if character then { character } else {}
	local eye, aim = context.Aim()
	local muzzle = context.Muzzle()
	local direction = Strike.Aimed(params, tool.Range, muzzle, eye, aim, context)
	local speed = if tool.Key == "Rocket"
		then tool.Speed * 0.65
		elseif tool.Hold > 0 then tool.Speed * (0.35 + 0.65 * draw)
		else tool.Speed
	Packets.ToolFire:Fire(tool.Id, muzzle, direction, Combat.Pack(draw, 0, false))
	Strike.Act(context, "Shot")
	local fx = Strike.Fx(context)
	if fx then
		local traffic = context.Controllers.TrafficController
		fx:Projectile(
			tool.Key,
			muzzle,
			direction * speed,
			if tool.Key == "Rocket" and traffic
				then function(from: Vector3, to: Vector3): Vector3?
					return traffic:Intercept(from, to)
				end
				else nil
		)
		fx:Muzzle(muzzle, direction, tool.Key)
	end
	local feedback = context.Feedback
	feedback.Kick(math.max(tool.Recoil * 0.55, tool.Kick * 0.5))
	if tool.Key == "Rocket" then
		local flat = Vector3.new(direction.X, 0, direction.Z)
		if flat.Magnitude > 0.05 then
			root:ApplyImpulse(-flat.Unit * 12 * root.AssemblyMass)
		end
		Strike.Effect(context, Wire.Smoke, muzzle - direction * 4, -direction, 8)
		feedback.Kick(tool.Kick)
		feedback.Shake(0.35)
		feedback.Haptic("Heavy")
	elseif tool.Recoil >= 5 then
		feedback.Shake(0.05 + tool.Recoil * 0.01)
		feedback.Haptic("Medium")
	end
	if tool.Reload > 0 then
		task.delay(0.25, Strike.Sound, context, "Gun/Reload", root, 0.6)
	end
	state.Next = os.clock() + tool.Cooldown
end

local Launcher = {}

function Launcher.Equip(context: Types.Context, tool: Tools.Tool)
	state.Drawing, state.Full = false, false
	Strike.Unsight(sight)
	Strike.Speed(context, Tools.SpeedFactor(tool))
end

function Launcher.Unequip(context: Types.Context, _tool: Tools.Tool)
	state.Drawing = false
	Strike.Unsight(sight)
	Strike.Speed(context, 1)
end

function Launcher.Use(context: Types.Context, tool: Tools.Tool, down: boolean)
	local now = os.clock()
	if tool.Hold > 0 then
		if down and now >= state.Next and not state.Drawing then
			state.Drawing, state.At, state.Full = true, now, false
			Strike.Sound(context, "Gun/Draw", Strike.Root(context), 0.6)
			Strike.Speed(context, 0.7 * Tools.SpeedFactor(tool))
		elseif not down and state.Drawing then
			state.Drawing = false
			fire(context, tool, math.clamp((now - state.At) / tool.Hold, 0, 1))
			Strike.Speed(context, Tools.SpeedFactor(tool))
		end
		return
	end
	if not down or now < state.Next then
		return
	end
	if tool.Key == "Harpoon" and hooked(context) then
		local root = Strike.Root(context)
		local _, aim = context.Aim()
		if root then
			Packets.ToolFire:Fire(tool.Id, root.Position, aim, Combat.Pack(1, 0, false))
			Strike.Sound(context, "Gun/Reel", root, 0.8)
			state.Next = now + tool.Cooldown
		end
		return
	end
	fire(context, tool, 1)
end

function Launcher.Alt(context: Types.Context, tool: Tools.Tool, down: boolean)
	if tool.Key == "Harpoon" and down and hooked(context) then
		local root = Strike.Root(context)
		local _, aim = context.Aim()
		if root then
			Packets.ToolFire:Fire(tool.Id, root.Position, aim, Combat.Pack(0, 0, true))
			Strike.Sound(context, "Gun/Snap", root, 0.8)
		end
		return
	end
	sight.Aiming = down
end

function Launcher.Step(context: Types.Context, tool: Tools.Tool, dt: number)
	Strike.Step(context)
	Strike.Zoom(sight, tool, dt)
	if state.Drawing and not state.Full and os.clock() - state.At >= tool.Hold then
		state.Full = true
		context.Feedback.Kick(0.3)
		Strike.Sound(context, "Gun/Creak", Strike.Root(context), 0.5)
	end
end

return Launcher
