--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Common = require(script.Parent.Common)
local Out = require(script.Parent.Parent.Out)
local Types = require(script.Parent.Parent.Types)
local Visuals = require(script.Parent.Parent.Visuals)

type State = Types.State
type Context = Common.Context

local Gravity = {}
local config = Config.Gravity

local function release(state: State)
	local grip = state.Grip
	state.Reaching = nil
	if not grip then
		return
	end
	state.Grip = nil
	grip.Align:Destroy()
	grip.Turn:Destroy()
	grip.Attachment:Destroy()
	Visuals.Free(state, grip.Ray)
	Out.Stop(state, grip.Sound)
end

local function body(part: BasePart): { BasePart }
	local model = Common.Body(part)
	local parts: { BasePart } = {}
	if model then
		for _, item in model:GetChildren() do
			if item:IsA("BasePart") and not item.Anchored then
				table.insert(parts, item)
			end
		end
	else
		table.insert(parts, part)
	end
	return parts
end

function Gravity.Confirm(state: State, part: BasePart)
	local reaching = state.Reaching
	if not reaching or (reaching ~= part and Common.Body(reaching) ~= Common.Body(part)) then
		return
	end
	state.Reaching = nil
	release(state)
	local attachment = Instance.new("Attachment")
	attachment.Name = "GravityHold"
	attachment.Parent = part
	local mass = 0
	for _, item in body(part) do
		mass += item.Mass
	end
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxForce = mass * workspace.Gravity * 6
	align.MaxVelocity = 160
	align.Responsiveness = 28
	align.Position = part.Position
	align.Parent = part
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.MaxTorque = mass * 400
	turn.Responsiveness = 6
	turn.CFrame = part.CFrame.Rotation
	turn.Parent = part
	state.Grip = {
		Part = part,
		Align = align,
		Turn = turn,
		Attachment = attachment,
		Ray = Visuals.Ray(state, "GravityGun"),
		Since = state.Now,
		Sound = Out.Loop(state, "Gadget", "GravityHum", state.Nozzle),
	}
	local tether = part:FindFirstChild("GravityTether")
	if tether and tether:IsA("Beam") then
		tether.Enabled = false
	end
	Out.Sound(state, "Gadget", "GravityGrab", part)
end

function Gravity.Dropped(state: State, part: Instance?)
	local grip = state.Grip
	if grip and part and (grip.Part == part or Common.Body(grip.Part) == Common.Body(part)) then
		release(state)
	end
end

function Gravity.Use(state: State, context: Context, tool: Types.Tool, down: boolean)
	if not down then
		return
	end
	local grip = state.Grip
	if grip then
		local muzzle, direction = Common.Aim(context, tool.Range)
		local speed = math.min(config.MaxLaunch, tool.Impulse / 40 * config.Launch)
		for _, item in body(grip.Part) do
			if item.ReceiveAge == 0 then
				item.AssemblyLinearVelocity = direction * speed
			end
		end
		release(state)
		Packets.ToolFire:Fire(tool.Id, muzzle, direction, 1)
		Out.Burst(state, "Dust", muzzle + direction * 2, direction, 10, 1.2)
		Out.Sound(state, "Gadget", "GravityLaunch", muzzle)
		context.Feedback.Kick(tool.Weight)
		context.Feedback.Shake(0.3)
		return
	end
	if not Common.Ready(state, tool.Cooldown * 0.5) then
		return
	end
	local muzzle, direction, _point, hit = Common.Aim(context, tool.Range)
	if not hit or not (Common.Body(hit.Instance) or Common.Loose(hit.Instance)) then
		Packets.ToolFire:Fire(tool.Id, muzzle, direction, 0)
		Out.Burst(state, "Dust", muzzle + direction * 2, direction, 6, 0.8)
		Out.Sound(state, "Gadget", "GravityDry", muzzle)
		return
	end
	state.Reaching = hit.Instance
	Packets.ToolHit:Fire(tool.Id, hit.Instance, hit.Position, direction)
	Out.Sound(state, "Gadget", "GravityReach", muzzle)
end

function Gravity.Alt(state: State, _context: Context, tool: Types.Tool, down: boolean)
	if down and state.Grip then
		release(state)
		Packets.GadgetUse:Fire(tool.Id, Gadgets.Verbs.Drop, nil :: any, Vector3.zero, Vector3.zero)
		Out.Sound(state, "Gadget", "GravityDrop", state.Nozzle)
	end
end

function Gravity.Step(state: State, context: Context, tool: Types.Tool, _dt: number)
	local grip = state.Grip
	if not grip then
		return
	end
	local part = grip.Part
	if not part.Parent or (state.Now - grip.Since > 1 and part.ReceiveAge > 0.5) then
		release(state)
		return
	end
	local muzzle, direction = Common.Aim(context, tool.Range)
	Common.Point(state, muzzle, direction)
	grip.Align.Position = muzzle + direction * config.Hold
	Visuals.Aim(grip.Ray, muzzle, part.Position, state.Now)
end

function Gravity.Unequip(state: State, _context: Context, _tool: Types.Tool)
	release(state)
end

return Gravity
