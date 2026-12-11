--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Shield = require(ReplicatedStorage.Law.Shield)
local Stance = require(ReplicatedStorage.Sandbox.Stance)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Arm = { A: Types.Motor, B: Types.Motor, C: Types.Motor, Limb: Stance.Limb, Reach: number }
type State = {
	Class: Stance.Class,
	Tool: Tools.Tool,
	Aimed: boolean,
	ActAt: number,
	Side: number,
	Right: Arm,
	Left: Arm,
	Center: Vector3,
	Scale: number,
	Support: CFrame,
	On: boolean,
	Weight: number,
	Yaw: number,
	Pitch: number,
	Kick: number,
	Shield: boolean,
	Guard: number,
}

local Aim = {}
local states: { [Npc]: State } = {}
local classicReach = 1.73
local yawLimit, pitchLimit = math.rad(80), math.rad(57)
local behind = math.rad(120)
local recoil: { [string]: number } = { Pistol = 9, Rifle = 5, Shoulder = 16, Cannon = 4 }
local hold = Config.Block.Hold
local strap = CFrame.new(hold[1], hold[2] + 0.13, hold[3])

local function arm(npc: Npc, side: string, pole: Vector3): Arm?
	local a, b, c = npc.Motors[side .. "Shoulder"], npc.Motors[side .. "Elbow"], npc.Motors[side .. "Wrist"]
	local lower, hand = npc.Parts[side .. "LowerArm"], npc.Parts[side .. "Hand"]
	if not a or not b or not c or not lower or not hand then
		return nil
	end
	local la, lb, lc = npc.Links[a], npc.Links[b], npc.Links[c]
	local mount = hand:FindFirstChild(side .. "GripAttachment")
	local boneA = lb.C0.Position - la.C1.Position
	local boneB = lc.C0.Position - lb.C1.Position
	local finish = if mount and mount:IsA("Attachment") then mount.CFrame else CFrame.new(lc.C1.Position)
	return {
		A = a,
		B = b,
		C = c,
		Limb = {
			A = { C0 = la.C0, C1 = la.C1 },
			B = { C0 = lb.C0, C1 = lb.C1 },
			C = { C0 = lc.C0, C1 = lc.C1 },
			Upper = boneA.Magnitude,
			Lower = boneB.Magnitude,
			BoneA = boneA,
			BoneB = boneB,
			Hinge = Vector3.xAxis,
			Pole = pole,
			End = finish,
			Radius = math.min(lower.Size.X, lower.Size.Z) * 0.45,
			Wrist = true,
		},
		Reach = (boneA.Magnitude + boneB.Magnitude) * 0.85
			+ (finish.Position - lc.C1.Position).Magnitude * 0.7,
	}
end

local function scaled(frame: CFrame, scale: number): CFrame
	return frame - frame.Position + frame.Position * scale
end

local function support(npc: Npc, class: Stance.Class, scale: number): CFrame
	local held = npc.Weapon
	local handle = held and held.PrimaryPart
	local grip = handle and handle:FindFirstChild("Grip")
	local rest = handle and handle:FindFirstChild("Support")
	if grip and rest and grip:IsA("Attachment") and rest:IsA("Attachment") then
		return CFrame.new((grip.CFrame:Inverse() * rest.CFrame).Position)
	end
	return scaled(Stance.Support(class), scale)
end

local function shielded(npc: Npc): boolean
	local gear = npc.Model:FindFirstChild("Gear")
	return gear ~= nil and gear:FindFirstChild(Shield.Part) ~= nil
end

local function build(npc: Npc): State?
	local key = npc.Model:GetAttribute("Weapon")
	local tool = if type(key) == "string" then Tools.ByKey[key] else nil
	local class: Stance.Class = Stance.Class(tool)
	if not tool or not Stance.Hold(class, 0).Right then
		return nil
	end
	local right = arm(npc, "Right", Stance.Pole)
	local left = arm(npc, "Left", Stance.Pole * Vector3.new(-1, 1, 1))
	if not right or not left then
		return nil
	end
	local scale = (right.Limb.Upper + right.Limb.Lower) / classicReach
	local state: State = {
		Class = class,
		Tool = tool,
		Aimed = Stance.Aimed(class),
		ActAt = 0,
		Side = 1,
		Right = right,
		Left = left,
		Center = (right.Limb.A.C0.Position + left.Limb.A.C0.Position) / 2,
		Scale = scale,
		Support = support(npc, class, scale),
		On = false,
		Weight = 0,
		Yaw = 0,
		Pitch = 0,
		Kick = 0,
		Shield = shielded(npc),
		Guard = 0,
	}
	return state
end

function Aim.Set(npc: Npc, on: boolean)
	local state: State? = states[npc]
	if not state and (on or shielded(npc)) then
		state = build(npc)
		if state then
			states[npc] = state
		end
	end
	if state then
		state.On = on
	end
end

function Aim.Use(npc: Npc)
	local state = states[npc] or build(npc)
	if state then
		states[npc] = state
		state.ActAt = os.clock()
		state.Side = -state.Side
	end
end

local function acting(state: State, now: number): Stance.Pose?
	if state.ActAt <= 0 then
		return nil
	end
	local tool = state.Tool
	local kind: Stance.Kind = Stance.Kind(tool)
	local windup, active, recovery = Stance.Timing(tool, kind)
	local phase: Stance.Phase, t = Stance.Phase(windup, active, recovery, now - state.ActAt)
	if phase == "Done" then
		state.ActAt = 0
		return nil
	end
	return Stance.Act(kind, Stance.Style(tool), state.Side, phase, t, Stance.Hold(state.Class, 0))
end

function Aim.Shot(npc: Npc)
	local state = states[npc]
	if state then
		state.Kick = math.min(state.Kick + (recoil[state.Class :: string] or 6), 18)
	end
end

function Aim.Clear(npc: Npc)
	states[npc] = nil
end

local function ease(value: number, goal: number, rate: number, dt: number): number
	return value + (goal - value) * (1 - math.exp(-rate * dt))
end

local function pose(npc: Npc, limb: Arm, ta: CFrame, tb: CFrame, tc: CFrame, weight: number)
	Joints.Pose(npc, limb.A, ta, weight)
	Joints.Pose(npc, limb.B, tb, weight)
	Joints.Pose(npc, limb.C, tc, weight)
end

function Aim.Apply(npc: Npc, dt: number)
	local state = states[npc]
	if not state then
		return
	end
	local target = npc.Look.Target
	local torso = npc.Torso.CFrame
	local wantYaw, wantPitch = state.Yaw, state.Pitch
	local free = npc.Awake
		and npc.Rise == 0
		and npc.Gesture == ""
		and npc.ActionTrack == nil
		and npc.PoseTrack == nil
	if state.Shield then
		state.Guard = ease(state.Guard, if free and shielded(npc) then 1 else 0, 9, dt)
		if state.Guard > 0.004 then
			local left = state.Left
			local ga, gb, gc = Stance.Transforms(left.Limb, strap, 0, math.rad(20), nil, nil)
			pose(npc, left, ga, gb, gc, state.Guard)
		end
	end
	local act = if free then acting(state, os.clock()) else nil
	local sighted = target ~= nil and target.Parent ~= nil
	local able = free and npc.Weapon ~= nil and (act ~= nil or (state.On and (sighted or not state.Aimed)))
	if able and sighted and target then
		local offset =
			torso:VectorToObjectSpace(target.Position - Vector3.yAxis - torso:PointToWorldSpace(state.Center))
		local yaw = math.atan2(-offset.X, -offset.Z)
		able = act ~= nil or not state.Aimed or math.abs(yaw) < behind
		wantYaw = math.clamp(yaw, -yawLimit, yawLimit)
		wantPitch = math.clamp(
			math.atan2(offset.Y, math.sqrt(offset.X * offset.X + offset.Z * offset.Z)),
			-pitchLimit,
			pitchLimit
		)
	end
	state.Weight = ease(state.Weight, if able then 1 else 0, 9, dt)
	state.Kick = ease(state.Kick, 0, 11, dt)
	if able and not sighted then
		wantYaw, wantPitch = 0, 0
	end
	if state.Weight < 0.004 then
		state.Weight = 0
		if not state.On and not state.Shield and state.ActAt <= 0 then
			states[npc] = nil
		end
		return
	end
	state.Yaw = ease(state.Yaw, wantYaw, 12, dt)
	state.Pitch = ease(state.Pitch, wantPitch, 12, dt)
	local class: Stance.Class = state.Class
	local scale, center = state.Scale, state.Center
	local grip = if act then act.Right else Stance.Hold(class, if state.Aimed or state.On then 1 else 0).Right
	if not grip then
		return
	end
	local turn = CFrame.Angles(0, state.Yaw, 0)
	local place = CFrame.new(center) * turn * CFrame.Angles(Stance.Lift(state.Pitch), 0, 0)
	local point = turn * CFrame.Angles(state.Pitch, 0, 0)
	local kick = math.rad(state.Kick)
	local goal = CFrame.new(place * (grip.Position * scale))
		* point
		* grip.Rotation
		* CFrame.new(0, kick * 0.12, kick * 0.6)
		* CFrame.Angles(kick * 0.7, 0, 0)
	local right, left = state.Right, state.Left
	local pull, limit, roll = Stance.Wrist(class, nil)
	local ta, tb, tc = Stance.Transforms(right.Limb, goal, pull, limit, nil, roll)
	pose(npc, right, ta, tb, tc, state.Weight)
	if Stance.TwoHanded(class) and not state.Shield then
		local hand = Stance.Reached(right.Limb, ta, tb, tc)
		local reach = Stance.Slide(left.Limb.A.C0.Position, hand, state.Support, left.Reach)
		local assist, bend, twist = Stance.Assist(class)
		local la, lb, lc = Stance.Transforms(left.Limb, reach, assist, bend, nil, twist)
		pose(npc, left, la, lb, lc, state.Weight)
	end
end

return table.freeze(Aim)
