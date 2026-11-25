--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local ToolArt = require(ReplicatedStorage.Sandbox.ToolArt)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Lob = require(script.Parent.Lob)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

type Loop = {
	Model: Model,
	Root: BasePart,
	Origin: Vector3,
	Forward: Vector3,
	Right: Vector3,
	Distance: number,
	Width: number,
	Duration: number,
	Born: number,
	Shooter: Model?,
}

local state = { Holding = false, At = 0, Next = 0, Beeped = 0 }
local loops: { Loop } = {}
local idle: { Model } = {}
local spinner: RBXScriptConnection? = nil
local maxLoops = 6

local function park(loop: Loop)
	loop.Model.Parent = nil
	if #idle < 3 then
		table.insert(idle, loop.Model)
	else
		loop.Model:Destroy()
	end
end

local function spin()
	debug.profilebegin("Sandbox Boomerang step")
	local now = os.clock()
	for index = #loops, 1, -1 do
		local loop = loops[index]
		local t = (now - loop.Born) / loop.Duration
		local shooter = loop.Shooter
		local root = shooter and shooter.PrimaryPart
		local home = if root then root.Position + Vector3.new(0, 1.2, 0) else loop.Origin
		if t >= 1 or loop.Model.Parent == nil then
			park(loop)
			table.remove(loops, index)
		else
			local at =
				Combat.Boomerang(loop.Origin, loop.Forward, loop.Right, loop.Distance, loop.Width, t, home)
			loop.Root.CFrame = CFrame.new(at) * CFrame.Angles(0, now * 25, 0)
		end
	end
	if #loops == 0 and spinner then
		spinner:Disconnect()
		spinner = nil
	end
	debug.profileend()
end

local function launch(
	tool: Tools.Tool,
	origin: Vector3,
	forward: Vector3,
	distance: number,
	shooter: Model?,
	skip: number
)
	if #loops >= maxLoops then
		park(table.remove(loops, 1) :: Loop)
	end
	local model = table.remove(idle) or ToolArt.Shot(tool.Key, tool.Grip)
	local root = ToolArt.Anchor(model)
	local width, length = Combat.Loop(distance, tool.Range)
	local right = forward:Cross(Vector3.yAxis)
	model.Parent = workspace.CurrentCamera
	table.insert(loops, {
		Model = model,
		Root = root,
		Origin = origin,
		Forward = forward,
		Right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis,
		Distance = distance,
		Width = width,
		Duration = length / tool.Speed,
		Born = os.clock() - skip,
		Shooter = shooter,
	})
	if not spinner then
		spinner = RunService.Heartbeat:Connect(spin)
	end
end

local function boomerang(context: Types.Context, tool: Tools.Tool)
	local origin = Lob.Origin(context)
	local _, aim = context.Aim()
	local goal = Lob.Target(context, tool)
	local distance = math.clamp((goal - origin).Magnitude, 12, tool.Range)
	Packets.ToolFire:Fire(tool.Id, origin, aim, Combat.Pack(distance / tool.Range, 0, false))
	local forward = Combat.Heading(aim)
	launch(tool, origin, forward, distance, context.Character(), 0)
	Strike.Play(context, "Throw", 1.1, 0.05)
	Strike.Sound(context, "Hit/Throw", origin, 0.6, 1.1)
end

local function release(context: Types.Context, tool: Tools.Tool)
	state.Holding = false
	local now = os.clock()
	state.Next = now + tool.Cooldown
	if tool.Key == "Boomerang" then
		boomerang(context, tool)
		return
	end
	local cook = if tool.Key == "Grenade" then math.clamp((now - state.At) / tool.Fuse, 0, 1) else 0
	Lob.Throw(context, tool, cook, 1)
end

local Throw = {}

function Throw.Equip(context: Types.Context, tool: Tools.Tool)
	state.Holding = false
	Strike.Hold(context, tool, true)
	Strike.Speed(context, Tools.SpeedFactor(tool))
end

function Throw.Unequip(context: Types.Context, tool: Tools.Tool)
	state.Holding = false
	Lob.Hide()
	Strike.Hold(context, tool, false)
	Strike.Speed(context, 1)
end

function Throw.Use(context: Types.Context, tool: Tools.Tool, down: boolean)
	local now = os.clock()
	if down then
		if now < state.Next or state.Holding then
			return
		end
		state.Holding, state.At, state.Beeped = true, now, now
		if tool.Key == "Grenade" then
			Strike.Sound(context, "Gadget/Pin", Strike.Root(context), 0.8)
		end
	elseif state.Holding then
		release(context, tool)
	end
end

function Throw.Alt(context: Types.Context, tool: Tools.Tool, down: boolean)
	if not down or tool.Key ~= "Bottle" or os.clock() < state.Next then
		return
	end
	state.Next = os.clock() + tool.Cooldown
	state.Holding = false
	Lob.Hide()
	Lob.Alt(context, tool)
	local origin = Lob.Origin(context)
	local _, aim = context.Aim()
	Strike.Play(context, "SwingOneHand", 1.2, 0.05)
	Strike.Sound(context, "Hit/Glass", origin, 0.9)
	Strike.Effect(context, Wire.Shatter, origin + aim * 3, -aim, 10)
end

function Throw.Step(context: Types.Context, tool: Tools.Tool, _dt: number)
	Strike.Step(context)
	Lob.Reveal()
	if not state.Holding then
		return
	end
	local now = os.clock()
	if tool.Key == "Grenade" then
		local remaining = tool.Fuse - (now - state.At)
		if remaining <= 0 then
			release(context, tool)
			return
		end
		if now - state.Beeped >= Combat.Beep(remaining) then
			state.Beeped = now
			Strike.Sound(
				context,
				"Gadget/Beep",
				Strike.Root(context),
				0.6,
				1 + 0.6 * (1 - remaining / tool.Fuse)
			)
		end
	end
	if now - state.At >= 0.09 and tool.Key ~= "Boomerang" then
		Lob.Preview(context, tool, Lob.Origin(context))
	end
end

function Throw.Replay(
	_context: Types.Context,
	tool: Tools.Tool,
	shooter: Model?,
	origin: Vector3,
	velocity: Vector3,
	skip: number
)
	if tool.Key ~= "Boomerang" or velocity.Magnitude < 1 then
		return
	end
	launch(tool, origin, velocity.Unit, velocity.Magnitude, shooter, skip)
end

return Throw
