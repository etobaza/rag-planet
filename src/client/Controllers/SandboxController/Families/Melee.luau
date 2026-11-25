--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

type Phase = "Idle" | "Windup" | "Charging" | "Active" | "Recovery" | "Saw" | "Slam"

local state = {
	Phase = "Idle" :: Phase,
	At = 0,
	Pressed = false,
	Charge = 0,
	Cues = 0,
	Count = 0,
	LastSwing = 0,
	Side = 1,
	Quick = 1,
	Bodies = 0,
	Seen = {} :: { [Instance]: boolean },
	Last = { Vector3.zero, Vector3.zero, Vector3.zero },
	Next = { Vector3.zero, Vector3.zero, Vector3.zero },
	Fresh = true,
	Forward = -Vector3.zAxis,
	Track = nil :: AnimationTrack?,
	Lock = nil :: Model?,
	Recovery = 0,
	StopSaw = nil :: (() -> ())?,
	StopHum = nil :: (() -> ())?,
	SawAt = 0,
	Trail = nil :: Trail?,
	SlamPart = nil :: BasePart?,
	SlamAlign = nil :: AlignPosition?,
	SlamHit = false,
}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
local glow: Highlight? = nil
local arcs: { [string]: number } = { Fists = 0.3, Kick = 0.45, Mop = 0.9, Chainsaw = 0 }
local cues = { 1 / 3, 1 / 2, 1 }
local blades = Color3.fromRGB(235, 240, 255)
local cyan = Color3.fromRGB(90, 236, 255)

local function clip(tool: Tools.Tool): string
	if tool.Key == "Fists" then
		return "Punch"
	elseif tool.Key == "Kick" then
		return "Kick"
	elseif tool.Grip == "Heavy" or tool.Key == "GolfClub" or tool.Key == "Shovel" or tool.Key == "Sword" then
		return "SwingTwoHand"
	end
	return "SwingOneHand"
end

local function hitSound(tool: Tools.Tool): string
	if tool.Key == "Fists" or tool.Key == "Kick" then
		return "Hit/Punch"
	elseif tool.Key == "EnergyBlade" then
		return "Hit/Plasma"
	elseif tool.Edge > 0 then
		return "Hit/Cut"
	end
	return "Hit/Blunt"
end

local function filter(context: Types.Context)
	local character = context.Character()
	params.FilterDescendantsInstances = if character then { character } else {}
end

local function frame(context: Types.Context, tool: Tools.Tool): (Vector3, Vector3)
	local root = Strike.Root(context)
	local _, aim = context.Aim()
	if not root then
		return Vector3.zero, aim
	end
	local flat = Vector3.new(aim.X, 0, aim.Z)
	if flat.Magnitude < 0.05 then
		flat = root.CFrame.LookVector
	end
	local pitch = math.clamp(aim.Y, -0.85, 0.45)
	local lift = if tool.Key == "Kick" then -0.7 else 0.9
	local forward = flat.Unit * math.sqrt(1 - pitch * pitch) + Vector3.new(0, pitch, 0)
	return root.Position + Vector3.new(0, lift, 0), forward.Unit
end

local function place(context: Types.Context, tool: Tools.Tool, t: number)
	local base, forward = frame(context, tool)
	state.Forward = forward
	local half = arcs[tool.Key] or 1.15
	local angle = state.Side * half * (1 - 2 * t)
	local direction = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(forward)
	local thrust = if tool.Key == "Fists" or tool.Key == "Kick" then 0.45 + 0.55 * t else 1
	local reach = (tool.Range + state.Charge) * thrust
	state.Next[1] = base + direction * reach * 0.45
	state.Next[2] = base + direction * reach * 0.72
	state.Next[3] = base + direction * reach
end

local function lockOn(context: Types.Context, tool: Tools.Tool): Model?
	local hit = context.Target(tool.Range + 2)
	local model = hit and Strike.Npc(hit.Instance)
	return model
end

local function flash(model: Model)
	if not glow then
		local made = Instance.new("Highlight")
		made.FillColor = cyan
		made.OutlineTransparency = 1
		made.FillTransparency = 0.55
		made.DepthMode = Enum.HighlightDepthMode.Occluded
		glow = made
	end
	local highlight = glow :: Highlight
	highlight.Adornee = model
	highlight.Parent = model
	task.delay(0.18, function()
		if highlight.Adornee == model then
			highlight.Parent = nil
			highlight.Adornee = nil
		end
	end)
end

local function strike(
	context: Types.Context,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3
)
	local root = Strike.Root(context)
	Packets.ToolHit:Fire(tool.Id, part, point, direction)
	local damageScale, knockScale = Combat.Scale(tool, state.Charge)
	local body = Strike.Npc(part)
	local mode = body and body:GetAttribute("Mode")
	local downed = mode == "Down" or mode == "Dead" or mode == "Held"
	local push, impulse = Combat.Swing(
		tool,
		part.Name,
		direction,
		knockScale,
		if root then root.AssemblyLinearVelocity else Vector3.zero,
		downed
	)
	Strike.Push(part, push, impulse)
	Strike.Impact(context, part, tool.Kind, tool.Damage * damageScale, point, direction)
	Strike.Sound(context, hitSound(tool), point, 0.7 + 0.05 * tool.Weight, 1.15 - 0.03 * tool.Weight)
	Strike.Confirm(context, tool, part, true, state.Charge)
	if tool.Key == "EnergyBlade" and body then
		flash(body)
	end
end

local function clang(context: Types.Context, tool: Tools.Tool, result: RaycastResult)
	local material = result.Instance.Material
	local metal = material == Enum.Material.Metal
		or material == Enum.Material.DiamondPlate
		or material == Enum.Material.CorrodedMetal
	Strike.Sound(context, if metal then "Hit/Clang" else "Hit/Wall", result.Position, 0.8)
	Strike.Effect(context, if metal then Wire.Spark else Wire.Dust, result.Position, result.Normal, 3)
	local feedback = context.Feedback
	feedback.Stop(0.06)
	feedback.Kick(tool.Kick)
	feedback.Shake(0.06)
	feedback.Haptic("Light")
	local track = state.Track
	if track then
		track:AdjustSpeed(-1)
		task.delay(0.14, function()
			if state.Track == track then
				track:Stop(0.1)
			end
		end)
	end
	local trail = state.Trail
	if trail then
		trail.Enabled = false
	end
	state.Phase, state.At, state.Recovery = "Recovery", os.clock(), tool.Recovery * 0.5
end

local function contact(
	context: Types.Context,
	tool: Tools.Tool,
	result: RaycastResult,
	motion: Vector3
): boolean
	local part = result.Instance
	local body = Strike.Body(part)
	if body or not part.Anchored then
		local owner: Instance = body or part.AssemblyRootPart or part
		if state.Seen[owner] or state.Bodies >= Combat.Bodies(tool) then
			return false
		end
		state.Seen[owner] = true
		state.Bodies += 1
		params:AddToFilter(owner)
		local direction = motion + state.Forward
		strike(
			context,
			tool,
			part,
			result.Position,
			if direction.Magnitude > 0.01 then direction.Unit else state.Forward
		)
		return false
	end
	if state.Bodies == 0 and math.abs(result.Normal.Y) < 0.6 then
		clang(context, tool, result)
		return true
	end
	return false
end

local function sweep(context: Types.Context, tool: Tools.Tool, t: number)
	place(context, tool, t)
	local last, nextPoints = state.Last, state.Next
	if state.Fresh then
		state.Fresh = false
		local base = frame(context, tool)
		local result = workspace:Raycast(base, nextPoints[3] - base, params)
		if result and contact(context, tool, result, Vector3.zero) then
			return
		end
	else
		for index = 1, 3 do
			local delta = nextPoints[index] - last[index]
			if delta.Magnitude > 0.01 then
				local result = workspace:Raycast(last[index], delta, params)
				if result and contact(context, tool, result, delta.Unit) then
					return
				end
			end
		end
	end
	for index = 1, 3 do
		last[index] = nextPoints[index]
	end
end

local function assist(context: Types.Context, tool: Tools.Tool)
	local model = state.Lock
	local root = Strike.Root(context)
	if not model or not root or model.Parent == nil or state.Seen[model] then
		return
	end
	local tip = state.Next[3]
	local best, gap = nil, math.huge
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			local distance = (item.Position - tip).Magnitude
			if distance < gap then
				best, gap = item, distance
			end
		end
	end
	if best and (best.Position - root.Position).Magnitude <= tool.Range + state.Charge + 2 then
		state.Seen[model] = true
		state.Bodies += 1
		strike(context, tool, best, best.Position, state.Forward)
	end
end

local function ensureTrail(context: Types.Context, tool: Tools.Tool): Trail?
	local held = Strike.Held(context)
	local handle = held and held.PrimaryPart
	if not handle then
		return nil
	end
	local existing = handle:FindFirstChild("SwingTrail")
	if existing and existing:IsA("Trail") then
		return existing
	end
	local grip, tip = handle:FindFirstChild("Grip"), handle:FindFirstChild("Tip")
	if not grip or not tip or not grip:IsA("Attachment") or not tip:IsA("Attachment") then
		return nil
	end
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0, trail.Attachment1 = grip, tip
	trail.Lifetime = Combat.Trail(tool)
	trail.Color = ColorSequence.new(if tool.Key == "EnergyBlade" then cyan else blades)
	trail.Transparency = NumberSequence.new(if tool.Edge > 0 then 0.35 else 0.6, 1)
	trail.LightEmission = if tool.Key == "EnergyBlade" then 1 elseif tool.Edge > 0 then 0.5 else 0.1
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = handle
	return trail
end

local function release(context: Types.Context, tool: Tools.Tool)
	local now = os.clock()
	local root = Strike.Root(context)
	state.Phase, state.At, state.Fresh = "Active", now, true
	state.LastSwing = now
	local track = state.Track
	if track then
		track:AdjustSpeed(1 / state.Quick)
	end
	local _, forward = frame(context, tool)
	if root then
		Packets.ToolFire:Fire(tool.Id, root.Position, forward, Combat.Pack(state.Charge, 0, false))
		local lock = state.Lock
		local target = lock and lock.PrimaryPart
		if target and (target.Position - root.Position).Magnitude > tool.Range * 0.6 then
			local flat = Vector3.new(forward.X, 0, forward.Z)
			if flat.Magnitude > 0.05 then
				root.AssemblyLinearVelocity += flat.Unit * 6
			end
		end
		if tool.Key == "Kick" then
			local humanoid = root.Parent and (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.FloorMaterial == Enum.Material.Air then
				Strike.Sound(context, "Hit/Whoosh", root, 1, 0.9)
			end
		end
	end
	Strike.Sound(
		context,
		"Hit/Swing",
		root,
		0.5 + 0.05 * tool.Weight,
		1.2 - 0.04 * tool.Weight + 0.2 * state.Charge
	)
	if tool.Key == "Mop" and root then
		local flat = Vector3.new(forward.X, 0, forward.Z)
		local spot = root.Position + (if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero) * 3
		Strike.Effect(context, Wire.Wipe, spot - Vector3.new(0, 2.8, 0), Vector3.yAxis, 3)
	end
	state.Trail = ensureTrail(context, tool)
	if state.Trail then
		state.Trail.Enabled = true
	end
	Strike.Speed(context, Tools.SpeedFactor(tool))
end

local function begin(context: Types.Context, tool: Tools.Tool)
	local now = os.clock()
	if now - state.LastSwing > 0.55 then
		state.Count, state.Side = 0, -1
	end
	state.Count += 1
	state.Side = -state.Side
	state.Quick = if state.Count % 2 == 0 then 0.88 else 1
	state.Phase, state.At = "Windup", now
	state.Charge, state.Cues, state.Bodies = 0, 0, 0
	table.clear(state.Seen)
	filter(context)
	state.Lock = lockOn(context, tool)
	local track = Strike.Play(context, clip(tool), 1 / state.Quick, 0.05)
	if track and tool.Hold > 0 then
		track.TimePosition = 0
	end
	state.Track = track
	if tool.Weight >= 4 then
		context.Feedback.Kick(-tool.Weight * 0.22)
	end
	if tool.Windup >= 0.2 then
		Strike.Speed(context, 0)
	end
end

local function charging(context: Types.Context, tool: Tools.Tool, now: number)
	local held = now - state.At
	state.Charge = Combat.Curve(held, tool.Hold)
	local fraction = held / tool.Hold
	local cue = cues[state.Cues + 1]
	if cue and fraction >= cue then
		state.Cues += 1
		Strike.Sound(context, "Hit/Charge", Strike.Root(context), 0.6, 0.85 + 0.2 * state.Cues)
		if state.Cues == 3 then
			context.Feedback.Kick(0.3)
		end
	end
	if not state.Pressed or held >= Combat.ChargeLimit then
		release(context, tool)
	end
end

local function saw(context: Types.Context, tool: Tools.Tool, now: number)
	if now - state.SawAt < 0.1 then
		return
	end
	state.SawAt = now
	local base, forward = frame(context, tool)
	local result = workspace:Spherecast(base, 0.8, forward * tool.Range, params)
	if not result then
		return
	end
	local part = result.Instance
	if Strike.Body(part) or not part.Anchored then
		Packets.ToolHit:Fire(tool.Id, part, result.Position, forward)
		Strike.Push(part, forward, tool.Impulse)
		Strike.Effect(context, Wire.Goo, result.Position, -forward, 6)
		context.Feedback.Shake(0.06)
		context.Feedback.Haptic("Light")
		context.Feedback.Marker(false)
	else
		Strike.Effect(context, Wire.Spark, result.Position, result.Normal, 4)
		context.Feedback.Kick(2.2)
	end
end

local function slamEnd()
	local align = state.SlamAlign
	if align then
		local attachment = align.Attachment0
		align:Destroy()
		if attachment then
			attachment:Destroy()
		end
	end
	if state.SlamPart then
		Packets.GrabEnd:Fire(Vector3.new(0, -30, 0))
	end
	state.SlamAlign, state.SlamPart = nil, nil
end

local function slamStep(context: Types.Context, tool: Tools.Tool, now: number)
	local part, align = state.SlamPart, state.SlamAlign
	local root = Strike.Root(context)
	if not part or not align or not root or part.Parent == nil then
		if now - state.At > 0.6 then
			slamEnd()
			state.Phase, state.At, state.Recovery = "Recovery", now, 0.2
		end
		return
	end
	local t = now - state.At
	local _, forward = frame(context, tool)
	local flat = Vector3.new(forward.X, 0, forward.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
	local overhead = root.Position + Vector3.new(0, 5.2 * 1.35, 0)
	local front = root.Position + flat * 3.2 - Vector3.new(0, 2.4, 0)
	if t < 0.82 then
		local lift = math.clamp((t - 0.32) / 0.5, 0, 1)
		local eased = lift * lift * (3 - 2 * lift)
		align.Position = (root.Position + flat * 2.5):Lerp(overhead, eased)
	elseif t < 0.95 then
		align.Position = overhead
	elseif t < 1.15 then
		local drop = (t - 0.95) / 0.2
		align.Position = overhead:Lerp(front, drop * drop)
	elseif not state.SlamHit then
		state.SlamHit = true
		Packets.ToolHit:Fire(tool.Id, part, part.Position, Vector3.new(0, -1, 0))
		Strike.Push(part, Vector3.new(0, -1, 0), tool.Impulse)
		Strike.Effect(context, Wire.Thud, part.Position, Vector3.yAxis, 40)
		Strike.Sound(context, "Hit/Slam", part.Position, 1, 0.9)
		Strike.Confirm(context, tool, part, true, 0)
		slamEnd()
		state.Phase, state.At, state.Recovery = "Recovery", now, tool.Recovery
	end
end

local function slam(context: Types.Context, tool: Tools.Tool)
	local hit = context.Target(tool.Range)
	local model = hit and Strike.Npc(hit.Instance)
	local root = Strike.Root(context)
	if not hit or not model or not root then
		return
	end
	local torso = model:FindFirstChild("UpperTorso")
	local part: BasePart = if torso and torso:IsA("BasePart") then torso else hit.Instance :: BasePart
	state.Phase, state.At, state.SlamHit = "Slam", os.clock(), false
	Strike.Play(context, "Carry", 1, 0.1)
	task.spawn(function()
		local granted = Packets.GrabStart:Fire(part, part.Position)
		if not granted or state.Phase ~= "Slam" then
			return
		end
		local _, forward = frame(context, tool)
		Packets.ToolFire:Fire(tool.Id, root.Position, forward, Combat.Pack(0, 0, false))
		local attachment = Instance.new("Attachment")
		attachment.Name = "SlamGrip"
		attachment.Parent = part
		local align = Instance.new("AlignPosition")
		align.Mode = Enum.PositionAlignmentMode.OneAttachment
		align.Attachment0 = attachment
		align.MaxForce = 1e6
		align.Responsiveness = 60
		align.Position = part.Position
		align.Parent = part
		state.SlamPart, state.SlamAlign = part, align
		task.delay(0.95 - (os.clock() - state.At), function()
			if state.SlamAlign == align then
				Strike.Play(context, "Throw", 1.2, 0.05)
			end
		end)
	end)
end

local Melee: Types.Family = {}

function Melee.Equip(context: Types.Context, tool: Tools.Tool)
	state.Phase, state.Pressed = "Idle", false
	filter(context)
	if tool.Key == "EnergyBlade" then
		Strike.Sound(context, "Gadget/BladeOn", Strike.Root(context), 0.8)
		state.StopHum = Strike.Loop(context, "Gadget/BladeHum", Strike.Root(context))
	end
	Strike.Hold(context, tool, true)
	Strike.Speed(context, Tools.SpeedFactor(tool))
end

function Melee.Unequip(context: Types.Context, tool: Tools.Tool)
	state.Pressed = false
	if state.StopSaw then
		state.StopSaw()
		state.StopSaw = nil
	end
	if state.StopHum then
		state.StopHum()
		state.StopHum = nil
	end
	if state.Phase == "Slam" then
		slamEnd()
	end
	local track = state.Track
	if track then
		track:Stop(0.1)
	end
	if state.Trail then
		state.Trail.Enabled = false
	end
	state.Phase, state.Track, state.Trail, state.Lock = "Idle", nil, nil, nil
	Strike.Hold(context, tool, false)
	Strike.Speed(context, 1)
end

function Melee.Use(context: Types.Context, tool: Tools.Tool, down: boolean)
	state.Pressed = down
	if tool.Key == "Chainsaw" then
		if down and state.Phase == "Idle" then
			state.Phase = "Saw"
			Strike.Sound(context, "Gadget/ChainsawStart", Strike.Root(context))
			state.StopSaw = Strike.Loop(context, "Gadget/Chainsaw", Strike.Root(context))
		elseif not down and state.Phase == "Saw" then
			state.Phase = "Idle"
			if state.StopSaw then
				state.StopSaw()
				state.StopSaw = nil
			end
		end
		return
	end
	if not down or state.Phase ~= "Idle" then
		return
	end
	if tool.Key == "Slam" then
		slam(context, tool)
	else
		begin(context, tool)
	end
end

function Melee.Alt(context: Types.Context, tool: Tools.Tool, down: boolean)
	if not down or state.Phase ~= "Idle" or (tool.Key ~= "Crowbar" and tool.Key ~= "Shovel") then
		return
	end
	local root = Strike.Root(context)
	if not root then
		return
	end
	local _, forward = frame(context, tool)
	Packets.ToolFire:Fire(tool.Id, root.Position, forward, Combat.Pack(0, 0, true))
	local aimed = if tool.Key == "Crowbar" then context.Target(tool.Range + 2) else nil
	local fx = Strike.Fx(context)
	if aimed and fx and aimed.Instance:IsA("BasePart") and Strike.Npc(aimed.Instance) then
		fx:Unstick(aimed.Instance)
	end
	Strike.Play(context, if tool.Key == "Shovel" then "SwingTwoHand" else "SwingOneHand", 0.7, 0.1)
	Strike.Sound(
		context,
		if tool.Key == "Shovel" then "World/Dig" else "Hit/Pry",
		root.Position + forward * 3
	)
	state.Phase, state.At, state.Recovery = "Recovery", os.clock(), tool.Cooldown
end

function Melee.Step(context: Types.Context, tool: Tools.Tool, _dt: number)
	debug.profilebegin("Sandbox Melee step")
	Strike.Step(context)
	local now = os.clock()
	local phase = state.Phase
	if phase == "Windup" then
		if now - state.At >= tool.Windup * state.Quick then
			if state.Pressed and tool.Hold > 0 then
				state.Phase, state.At = "Charging", now
				if state.Track then
					state.Track:AdjustSpeed(0)
				end
				Strike.Speed(context, 0.6 * Tools.SpeedFactor(tool))
			else
				release(context, tool)
			end
		end
	elseif phase == "Charging" then
		charging(context, tool, now)
	elseif phase == "Active" then
		local t = math.min((now - state.At) / math.max(tool.Active * state.Quick, 1 / 60), 1)
		sweep(context, tool, t)
		if state.Phase == "Active" and t >= 0.5 and state.Bodies == 0 then
			assist(context, tool)
		end
		if state.Phase == "Active" and t >= 1 then
			state.Phase, state.At, state.Recovery = "Recovery", now, tool.Recovery * state.Quick
			if state.Trail then
				state.Trail.Enabled = false
			end
		end
	elseif phase == "Recovery" then
		if now - state.At >= state.Recovery then
			state.Phase = "Idle"
			if state.Pressed and tool.Auto and tool.Hold <= 0 then
				begin(context, tool)
			end
		end
	elseif phase == "Saw" then
		saw(context, tool, now)
	elseif phase == "Slam" then
		slamStep(context, tool, now)
	end
	debug.profileend()
end

return Melee
