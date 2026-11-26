--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Feet = {}
local budget = 0
local reach = NpcLook.FootReach
local cast = Vector3.new(0, -(reach * 2 + 1), 0)
local tilt = math.rad(NpcLook.FootTilt)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

function Feet.Blank(): Types.Feet
	return {
		Refresh = 0,
		LeftGround = 0,
		RightGround = 0,
		LeftNormal = Vector3.yAxis,
		RightNormal = Vector3.yAxis,
		Drop = 0,
		LeftLift = 0,
		RightLift = 0,
		LeftPitch = 0,
		LeftRoll = 0,
		RightPitch = 0,
		RightRoll = 0,
		Thigh = 0,
		Shin = 0,
		Active = false,
	}
end

function Feet.Measure(npc: Npc)
	local hip, knee, ankle = npc.Motors.LeftHip, npc.Motors.LeftKnee, npc.Motors.LeftAnkle
	local links = npc.Links
	local top, middle, bottom = hip and links[hip], knee and links[knee], ankle and links[ankle]
	if top and middle and bottom then
		npc.Feet.Thigh = (top.C1.Position - middle.C0.Position).Magnitude
		npc.Feet.Shin = (middle.C1.Position - bottom.C0.Position).Magnitude
	end
end

function Feet.Filter(list: { Instance })
	params.FilterDescendantsInstances = list
end

function Feet.Begin()
	budget = NpcLook.FootRays
end

local function probe(foot: BasePart?, floorY: number): (number, Vector3)
	if not foot then
		return 0, Vector3.yAxis
	end
	local position = foot.Position
	local origin = Vector3.new(position.X, floorY + reach + 0.5, position.Z)
	local result = workspace:Raycast(origin, cast, params)
	if not result then
		return 0, Vector3.yAxis
	end
	local delta = result.Position.Y - floorY
	return math.clamp(delta, -reach, reach), result.Normal
end

local function slope(npc: Npc, normal: Vector3): (number, number)
	local n = npc.Root.CFrame:VectorToObjectSpace(normal)
	return math.clamp(math.atan2(n.Z, n.Y), -tilt, tilt), math.clamp(math.atan2(-n.X, n.Y), -tilt, tilt)
end

function Feet.Sample(npc: Npc, now: number, planted: boolean)
	local feet = npc.Feet
	if not planted then
		feet.LeftGround, feet.RightGround = 0, 0
		feet.LeftNormal, feet.RightNormal = Vector3.yAxis, Vector3.yAxis
		return
	end
	if now < feet.Refresh or budget < 2 or feet.Thigh <= 0 then
		return
	end
	budget -= 2
	feet.Refresh = now + NpcLook.FootRefresh * (0.8 + math.random() * 0.4)
	local floorY = npc.Root.Position.Y - npc.Root.Size.Y / 2 - npc.Humanoid.HipHeight
	feet.LeftGround, feet.LeftNormal = probe(npc.Parts.LeftFoot, floorY)
	feet.RightGround, feet.RightNormal = probe(npc.Parts.RightFoot, floorY)
end

local function leg(
	npc: Npc,
	hipMotor: Types.Motor?,
	kneeMotor: Types.Motor?,
	ankleMotor: Types.Motor?,
	lift: number,
	pitch: number,
	roll: number
)
	local feet = npc.Feet
	local a, b = feet.Thigh, feet.Shin
	local length = math.max(a + b - lift, math.abs(a - b) + 0.05)
	local knee = math.pi - math.acos(math.clamp((a * a + b * b - length * length) / (2 * a * b), -1, 1))
	local hip = math.acos(math.clamp((a * a + length * length - b * b) / (2 * a * length), -1, 1))
	Joints.Add(npc, hipMotor, CFrame.Angles(hip, 0, 0))
	Joints.Add(npc, kneeMotor, CFrame.Angles(-knee, 0, 0))
	Joints.Add(npc, ankleMotor, CFrame.Angles(knee - hip + pitch, 0, roll))
end

function Feet.Apply(npc: Npc, dt: number): boolean
	local feet = npc.Feet
	if feet.Thigh <= 0 then
		return false
	end
	local drop = math.min(0, feet.LeftGround, feet.RightGround)
	local blend = 1 - math.exp(-dt * 12)
	local leftPitch, leftRoll = slope(npc, feet.LeftNormal)
	local rightPitch, rightRoll = slope(npc, feet.RightNormal)
	feet.Drop += (drop - feet.Drop) * blend
	feet.LeftLift += (feet.LeftGround - drop - feet.LeftLift) * blend
	feet.RightLift += (feet.RightGround - drop - feet.RightLift) * blend
	feet.LeftPitch += (leftPitch - feet.LeftPitch) * blend
	feet.LeftRoll += (leftRoll - feet.LeftRoll) * blend
	feet.RightPitch += (rightPitch - feet.RightPitch) * blend
	feet.RightRoll += (rightRoll - feet.RightRoll) * blend
	local size = math.abs(feet.Drop)
		+ math.abs(feet.LeftLift)
		+ math.abs(feet.RightLift)
		+ math.abs(feet.LeftPitch)
		+ math.abs(feet.LeftRoll)
		+ math.abs(feet.RightPitch)
		+ math.abs(feet.RightRoll)
	feet.Active = size > 0.02
	if not feet.Active then
		return false
	end
	Joints.Add(npc, npc.Motors.Root, CFrame.new(0, feet.Drop, 0))
	local motors = npc.Motors
	leg(npc, motors.LeftHip, motors.LeftKnee, motors.LeftAnkle, feet.LeftLift, feet.LeftPitch, feet.LeftRoll)
	leg(
		npc,
		motors.RightHip,
		motors.RightKnee,
		motors.RightAnkle,
		feet.RightLift,
		feet.RightPitch,
		feet.RightRoll
	)
	return true
end

return Feet
