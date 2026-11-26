--!strict

local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Key = { Joint: string, Offset: CFrame }
type Gesture = { Seconds: number, In: number, Out: number, Wave: boolean, Pose: { Key } }

local Gestures = {}
local identity = CFrame.identity

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function key(joint: string, offset: CFrame): Key
	return { Joint = joint, Offset = offset }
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
			key("Root", CFrame.new(0, -0.8, 0)),
			key("Waist", turn(-20, 0, 0)),
			key("Neck", turn(12, 0, 0)),
			key("LeftHip", turn(55, 0, 0)),
			key("RightHip", turn(55, 0, 0)),
			key("LeftKnee", turn(-95, 0, 0)),
			key("RightKnee", turn(-95, 0, 0)),
			key("LeftAnkle", turn(40, 0, 0)),
			key("RightAnkle", turn(40, 0, 0)),
		},
	},
	Block = {
		Seconds = 0.6,
		In = 0.22,
		Out = 0.6,
		Wave = false,
		Pose = {
			key("Waist", turn(-6, 0, 0)),
			key("LeftShoulder", turn(35, 0, 0)),
			key("RightShoulder", turn(35, 0, 0)),
			key("LeftElbow", turn(30, 0, 0)),
			key("RightElbow", turn(30, 0, 0)),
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
			key("RightShoulder", turn(0, 0, 125)),
			key("LeftShoulder", turn(0, 0, -125)),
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
		npc.Gesture, npc.GestureAt = name, now
	end
end

function Gestures.Apply(npc: Npc, now: number)
	local gesture = gestures[npc.Gesture]
	if not gesture then
		return
	end
	local t = (now - npc.GestureAt) / gesture.Seconds
	if t >= 1 or t < 0 then
		npc.Gesture = ""
		return
	end
	local weight = math.min(smooth(t / gesture.In), smooth((1 - t) / (1 - gesture.Out)))
	if gesture.Wave then
		weight *= math.sin(t * math.pi * 2)
	end
	local scale = npc.Scale
	for _, item in gesture.Pose do
		local offset = item.Offset
		if scale ~= 1 and offset.Position.Magnitude > 0 then
			offset = offset.Rotation + offset.Position * scale
		end
		if weight >= 0 then
			Joints.Add(npc, npc.Motors[item.Joint], identity:Lerp(offset, weight))
		else
			Joints.Add(npc, npc.Motors[item.Joint], identity:Lerp(offset:Inverse(), -weight))
		end
	end
end

return Gestures
