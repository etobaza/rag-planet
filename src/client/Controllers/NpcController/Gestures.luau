--!strict

local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Key = { Joint: string, Offset: CFrame, Absolute: boolean? }
type Gesture = { Seconds: number, In: number, Out: number, Wave: boolean, Pose: { Key } }

local Gestures = {}
local identity = CFrame.identity

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function key(joint: string, offset: CFrame, absolute: boolean?): Key
	return { Joint = joint, Offset = offset, Absolute = absolute }
end

local gestures: { [string]: Gesture } = {
	DodgeLeft = {
		Seconds = 0.55,
		In = 0.3,
		Out = 0.55,
		Wave = false,
		Pose = {
			key("Root", CFrame.new(-0.9, 0, 0)),
			key("Waist", turn(0, 0, 18)),
			key("Neck", turn(0, 0, -8)),
		},
	},
	DodgeRight = {
		Seconds = 0.55,
		In = 0.3,
		Out = 0.55,
		Wave = false,
		Pose = {
			key("Root", CFrame.new(0.9, 0, 0)),
			key("Waist", turn(0, 0, -18)),
			key("Neck", turn(0, 0, 8)),
		},
	},
	DodgeBack = {
		Seconds = 0.6,
		In = 0.3,
		Out = 0.55,
		Wave = false,
		Pose = {
			key("Root", CFrame.new(0, 0, 0.7)),
			key("Waist", turn(26, 0, 0)),
			key("Neck", turn(-12, 0, 0)),
		},
	},
	Duck = {
		Seconds = 0.7,
		In = 0.28,
		Out = 0.6,
		Wave = false,
		Pose = {
			key("Waist", turn(-20, 0, 0)),
			key("Neck", turn(12, 0, 0)),
		},
	},
	Block = {
		Seconds = 0.6,
		In = 0.22,
		Out = 0.6,
		Wave = false,
		Pose = {
			key("Waist", turn(-6, 0, 0)),
			key("LeftShoulder", turn(21, -56, -15), true),
			key("RightShoulder", turn(16, 63, 13), true),
			key("LeftElbow", turn(122, 0, 0), true),
			key("RightElbow", turn(127, 0, 0), true),
		},
	},
	Wince = {
		Seconds = 0.6,
		In = 0.25,
		Out = 0.5,
		Wave = false,
		Pose = { key("Waist", turn(8, 0, 0)), key("Neck", turn(10, 6, 0)) },
	},
	LookAround = {
		Seconds = 2.8,
		In = 0.15,
		Out = 0.85,
		Wave = true,
		Pose = { key("Neck", turn(0, 42, 0)), key("Waist", turn(0, 12, 0)) },
	},
	Stretch = {
		Seconds = 2.6,
		In = 0.35,
		Out = 0.7,
		Wave = false,
		Pose = {
			key("Waist", turn(12, 0, 0)),
			key("Neck", turn(10, 0, 0)),
			key("RightShoulder", turn(6, 0, 136), true),
			key("LeftShoulder", turn(9, 0, -132), true),
			key("RightElbow", turn(16, 0, 0), true),
			key("LeftElbow", turn(22, 0, 0), true),
		},
	},
	Salute = {
		Seconds = 2.2,
		In = 0.22,
		Out = 0.74,
		Wave = false,
		Pose = {
			key("RightShoulder", turn(15, 46, 67), true),
			key("RightElbow", turn(142, 0, 0), true),
			key("RightWrist", turn(-7, 8, -12), true),
			key("Neck", turn(3, 0, 0)),
		},
	},
	Bow = {
		Seconds = 2.3,
		In = 0.34,
		Out = 0.61,
		Wave = false,
		Pose = {
			key("Waist", turn(-36, 0, 0), true),
			key("Neck", turn(-10, 0, 0), true),
			key("RightShoulder", turn(26, 0, -6), true),
			key("LeftShoulder", turn(26, 0, 6), true),
			key("RightElbow", turn(9, 0, 0), true),
			key("LeftElbow", turn(9, 0, 0), true),
		},
	},
	Flex = {
		Seconds = 2.4,
		In = 0.26,
		Out = 0.70,
		Wave = false,
		Pose = {
			key("RightShoulder", turn(89, 0, 48), true),
			key("LeftShoulder", turn(86, 0, -48), true),
			key("RightElbow", turn(99, 0, 0), true),
			key("LeftElbow", turn(103, 0, 0), true),
			key("Waist", turn(5, 0, 0)),
		},
	},
}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

function Gestures.Has(name: string): boolean
	return gestures[name] ~= nil
end

function Gestures.Start(npc: Npc, name: string, now: number)
	if gestures[name] then
		local current = gestures[npc.Gesture]
		if current and now < npc.GestureAt + current.Seconds then
			npc.PreviousGesture, npc.PreviousGestureAt = npc.Gesture, npc.GestureAt
		else
			npc.PreviousGesture, npc.PreviousGestureAt = nil, nil
		end
		npc.Gesture, npc.GestureAt = name, now
	end
end

local function crouch(npc: Npc, weight: number)
	local thigh, shin = npc.Feet.Thigh, npc.Feet.Shin
	if thigh <= 0 or shin <= 0 or weight <= 0 then
		return
	end
	local knee = math.rad(95)
	local hip = math.atan2(shin * math.sin(knee), thigh + shin * math.cos(knee))
	local ankle = knee - hip
	local drop = thigh * (1 - math.cos(hip * weight)) + shin * (1 - math.cos(ankle * weight))
	local motors = npc.Motors
	local root = motors.Root
	if root then
		local pose = Joints.Current(npc, root)
		Joints.Add(npc, root, CFrame.new(pose:VectorToObjectSpace(Vector3.yAxis * (-drop - pose.Y * weight))))
	end
	local bend, fold, level = CFrame.Angles(hip, 0, 0), CFrame.Angles(-knee, 0, 0), CFrame.Angles(ankle, 0, 0)
	Joints.Pose(npc, motors.LeftHip, bend, weight)
	Joints.Pose(npc, motors.RightHip, bend, weight)
	Joints.Pose(npc, motors.LeftKnee, fold, weight)
	Joints.Pose(npc, motors.RightKnee, fold, weight)
	Joints.Pose(npc, motors.LeftAnkle, level, weight)
	Joints.Pose(npc, motors.RightAnkle, level, weight)
end

local function applyPose(npc: Npc, gesture: Gesture, t: number, strength: number)
	local weight = math.min(smooth(t / gesture.In), smooth((1 - t) / (1 - gesture.Out))) * strength
	if gesture.Wave then
		weight *= math.sin(t * math.pi * 2)
	elseif gesture == gestures.Duck then
		crouch(npc, weight)
	end
	local scale = npc.Scale
	for _, item in gesture.Pose do
		local offset = item.Offset
		if scale ~= 1 and offset.Position.Magnitude > 0 then
			offset = offset.Rotation + offset.Position * scale
		end
		if item.Absolute then
			Joints.Pose(npc, npc.Motors[item.Joint], offset, weight)
		elseif weight >= 0 then
			Joints.Add(npc, npc.Motors[item.Joint], identity:Lerp(offset, weight))
		else
			Joints.Add(npc, npc.Motors[item.Joint], identity:Lerp(offset:Inverse(), -weight))
		end
	end
end

function Gestures.Apply(npc: Npc, now: number)
	local gesture = gestures[npc.Gesture]
	if not gesture then
		return
	end
	local elapsed = now - npc.GestureAt
	local t = elapsed / gesture.Seconds
	if t >= 1 or t < 0 then
		npc.Gesture, npc.PreviousGesture, npc.PreviousGestureAt = "", nil, nil
		return
	end
	local previousAt = npc.PreviousGestureAt
	local previous = npc.PreviousGesture and gestures[npc.PreviousGesture]
	if previous and previousAt then
		local fade = smooth(elapsed / 0.16)
		if fade < 1 then
			applyPose(npc, previous, (now - previousAt) / previous.Seconds, 1 - fade)
		else
			npc.PreviousGesture, npc.PreviousGestureAt = nil, nil
		end
	end
	applyPose(npc, gesture, t, 1)
end

return Gestures
