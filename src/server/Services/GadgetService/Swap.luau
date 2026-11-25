--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Swap = {}
local config = Config.Swap

local function upright(frame: CFrame, lift: number): CFrame
	local look = frame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.zAxis
	end
	return CFrame.lookAlong(frame.Position + Vector3.new(0, lift, 0), flat.Unit)
end

function Swap.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local character = player.Character
	local root = Query.Root(player)
	if not character or not root or not Query.Timer(context, player, "Swap", config.Cooldown * 0.9) then
		return
	end
	local result, model = Beam.First(context, player, origin, direction, tool.Range, config.Radius)
	local finish = if result then result.Position else origin + direction * tool.Range
	if not model or model:GetAttribute("Mode") == "Held" or player:GetAttribute("Walking") ~= true then
		context.Fx(Gadgets.Fx.Refused, character, origin, finish, nil)
		return
	end
	local target = model :: Model
	local mine = character:GetPivot()
	local theirs = target:GetPivot()
	local velocity = root.AssemblyLinearVelocity
	local npcRoot = target:FindFirstChild("HumanoidRootPart")
	character:PivotTo(upright(theirs, 0.5))
	root.AssemblyLinearVelocity = Vector3.zero
	target:PivotTo(mine)
	context.Fx(Gadgets.Fx.Swap, character, mine.Position, theirs.Position, nil)
	if not npcRoot or not npcRoot:IsA("BasePart") then
		return
	end
	local hanging = npcRoot :: BasePart
	hanging.Anchored = true
	task.delay(config.Hang, function()
		if not hanging.Parent then
			return
		end
		hanging.Anchored = false
		local npcs = context.Services.NpcService
		npcs:Ragdoll(target)
		if velocity.Magnitude > 1 then
			npcs:Push(target, hanging, velocity * Ragdoll.Mass(target), player, false)
		end
	end)
end

return Swap
