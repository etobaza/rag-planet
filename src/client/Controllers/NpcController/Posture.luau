--!strict

local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Motor = Types.Motor

local Posture = {}
local lap: { [string]: CFrame } = {
	LeftShoulder = CFrame.Angles(math.rad(12), math.rad(-30), math.rad(21)),
	RightShoulder = CFrame.Angles(math.rad(12), math.rad(29), math.rad(-19)),
	LeftElbow = CFrame.Angles(math.rad(47), 0, 0),
	RightElbow = CFrame.Angles(math.rad(48), 0, 0),
	LeftWrist = CFrame.Angles(math.rad(6), 0, math.rad(-5)),
	RightWrist = CFrame.Angles(math.rad(6), 0, math.rad(5)),
}

local function frames(npc: Npc, motor: Motor, parent: CFrame): (CFrame, CFrame)
	local link = npc.Links[motor]
	local joint = parent * link.C0 * Joints.Current(npc, motor)
	return joint * link.C1:Inverse(), joint
end

local function bottom(frame: CFrame, size: Vector3): number
	return frame.Y
		- (
				math.abs(frame.RightVector.Y) * size.X
				+ math.abs(frame.UpVector.Y) * size.Y
				+ math.abs(frame.LookVector.Y) * size.Z
			)
			/ 2
end

local function keepFootUp(npc: Npc, pelvis: CFrame, side: string, floorY: number, weight: number)
	local hip, knee, ankle =
		npc.Motors[side .. "Hip"], npc.Motors[side .. "Knee"], npc.Motors[side .. "Ankle"]
	if not hip or not knee or not ankle then
		return
	end
	local thigh, hipJoint = frames(npc, hip, pelvis)
	local shin = frames(npc, knee, thigh)
	local foot, ankleJoint = frames(npc, ankle, shin)
	local lift = floorY - bottom(foot, npc.Links[ankle].Part1.Size)
	if lift <= 0 then
		return
	end
	local reach = ankleJoint.Position - hipJoint.Position
	local axis = reach:Cross(Vector3.yAxis)
	if axis.Magnitude < 0.02 then
		return
	end
	local pitch = math.atan2(reach.Y, axis.Magnitude)
	local raised = math.asin(math.clamp((reach.Y + lift) / reach.Magnitude, -1, 1))
	local angle = math.clamp(raised - pitch, 0, math.rad(30) * weight)
	local direction = axis.Unit
	Joints.Add(npc, hip, CFrame.fromAxisAngle(hipJoint:VectorToObjectSpace(direction), angle))
	Joints.Add(npc, ankle, CFrame.fromAxisAngle(ankleJoint:VectorToObjectSpace(direction), -angle))
end

local function ground(npc: Npc, pelvis: CFrame, joint: CFrame, weight: number): CFrame
	local root = npc.Motors.Root
	local floorY = npc.Root.Position.Y - npc.Root.Size.Y / 2 - npc.Humanoid.HipHeight
	local seat = bottom(pelvis, npc.Links[root].Part1.Size)
	local offset = Vector3.yAxis * ((floorY - seat) * weight)
	Joints.Add(npc, root, CFrame.new(joint:VectorToObjectSpace(offset)))
	pelvis += offset
	keepFootUp(npc, pelvis, "Left", floorY, weight)
	keepFootUp(npc, pelvis, "Right", floorY, weight)
	for name, pose in lap do
		Joints.Pose(npc, npc.Motors[name], pose, weight)
	end
	return pelvis
end

local function level(npc: Npc, motor: Motor, parent: CFrame, pitchScale: number, weight: number): CFrame
	local link = npc.Links[motor]
	local current = Joints.Current(npc, motor)
	local mount = parent * link.C0
	local body = mount * current * link.C1:Inverse()
	local pitch, yaw, roll = body:ToOrientation()
	local rotation = CFrame.fromOrientation(pitch * pitchScale, yaw, roll * 0.6)
	local target = mount.Rotation:ToObjectSpace(rotation * link.C1.Rotation) + current.Position
	Joints.Pose(npc, motor, target, weight)
	return frames(npc, motor, parent)
end

local function actionShare(npc: Npc): number
	local action, previous = npc.ActionTrack, npc.PostureAction
	local used = if action then action.WeightCurrent else 0
	if previous and previous ~= action and previous.WeightCurrent > 0.001 then
		used += previous.WeightCurrent
	else
		npc.PostureAction = action
	end
	return math.clamp(1 - used, 0, 1)
end

local function weight(track: AnimationTrack?): number
	return if track then track.WeightCurrent else 0
end

function Posture.Crawl(npc: Npc)
	if npc.Mode ~= "Crawl" then
		return
	end
	local root, waist, neck = npc.Motors.Root, npc.Motors.Waist, npc.Motors.Neck
	if not root or not waist or not neck then
		return
	end
	local pelvis, joint = frames(npc, root, npc.Root.CFrame)
	local chest = frames(npc, waist, pelvis)
	local head = frames(npc, neck, chest)
	local lowest = math.min(
		bottom(pelvis, npc.Links[root].Part1.Size),
		bottom(chest, npc.Links[waist].Part1.Size),
		bottom(head, npc.Links[neck].Part1.Size)
	)
	local floor = npc.Root.Position.Y - npc.Root.Size.Y / 2 - npc.Humanoid.HipHeight
	if lowest < floor then
		Joints.Add(npc, root, CFrame.new(joint:VectorToObjectSpace(Vector3.yAxis * (floor - lowest))))
	end
end

function Posture.Apply(npc: Npc)
	local sit = weight(npc.Tracks.PoseSitGround)
	local surrender = math.min(1, weight(npc.Tracks.PoseHandsUp) + weight(npc.Tracks.PoseBeg))
	local root = npc.Motors.Root
	if not root or sit + surrender <= 0.001 then
		npc.PostureAction = nil
		return
	end
	local share = actionShare(npc)
	if share <= 0 then
		return
	end
	local pelvis, joint = frames(npc, root, npc.Root.CFrame)
	if sit > 0.001 then
		pelvis = ground(npc, pelvis, joint, sit * share)
	end
	local waist, neck = npc.Motors.Waist, npc.Motors.Neck
	if waist and neck then
		local torso = if surrender > 0.001
			then level(npc, waist, pelvis, 0.46, surrender * share)
			else frames(npc, waist, pelvis)
		level(npc, neck, torso, 0.12, math.min(1, sit + surrender) * share)
	end
end

return Posture
