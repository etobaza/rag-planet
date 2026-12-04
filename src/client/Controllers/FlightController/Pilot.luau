--!strict

local Poses = require(script.Parent.Poses)

local Pilot = {}
local neutral = CFrame.identity
local sample: Poses.Input = {
	Local = Vector3.zero,
	Speed = 0,
	Power = 0,
	Armed = false,
	Turn = 0,
	Climb = 0,
	Land = 0,
	Tumble = false,
	Time = 0,
}

export type Rig = {
	Model: Model,
	Root: BasePart,
	Pose: Poses.Rig?,
	Trails: { Trail },
	Spin: number,
	Roll: CFrame,
}

local function trail(hand: BasePart): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-0.18, -0.15, 0), Vector3.new(0.18, -0.15, 0)
	a.Parent, b.Parent = hand, hand
	local value = Instance.new("Trail")
	value.Name = "FlightTrail"
	value.Attachment0, value.Attachment1 = a, b
	value.Color = ColorSequence.new(Color3.fromRGB(144, 235, 248), Color3.fromRGB(225, 223, 199))
	value.Transparency = NumberSequence.new(0.32, 1)
	value.Lifetime, value.LightEmission, value.Enabled = 0.27, 0.8, false
	value.Parent = hand
	return value
end

function Pilot.Bind(model: Model): Rig?
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local rig: Rig =
		{ Model = model, Root = root, Pose = Poses.Bind(model), Trails = {}, Spin = 0, Roll = neutral }
	for _, name in { "LeftHand", "RightHand" } do
		local hand = model:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			table.insert(rig.Trails, trail(hand))
		end
	end
	return rig
end

function Pilot.Copy(character: Model, parent: Instance): Rig?
	character.Archivable = true
	local model = character:Clone()
	character.Archivable = false
	if not model then
		return nil
	end
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Trail") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.Anchored = item.Name == "HumanoidRootPart"
		elseif item:IsA("Humanoid") then
			item.EvaluateStateMachine = false
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	local rig = Pilot.Bind(model)
	if not rig then
		model:Destroy()
		return nil
	end
	model.Parent = parent
	return rig
end

function Pilot.Place(rig: Rig, frame: CFrame, input: Poses.Input, dt: number)
	local blend = 1 - math.exp(-dt * 12)
	if input.Tumble then
		rig.Spin = (rig.Spin + dt * (3.4 + 1.6 * math.clamp(input.Speed / 55, 0, 1))) % (math.pi * 20)
	else
		rig.Spin = 0
	end
	local t = rig.Spin
	local roll = if input.Tumble then CFrame.Angles(t, 0.26 * math.sin(t), t * 0.6) else neutral
	rig.Roll = rig.Roll:Lerp(roll, blend)
	rig.Root.CFrame = frame * rig.Roll
end

function Pilot.Update(rig: Rig, frame: CFrame, input: Poses.Input, dt: number)
	Pilot.Place(rig, frame, input, dt)
	if rig.Pose then
		Poses.Update(rig.Pose, input, dt)
	end
end

function Pilot.Sample(
	frame: CFrame,
	velocity: Vector3,
	power: number,
	turn: number,
	armed: boolean,
	land: number,
	tumble: boolean
): Poses.Input
	sample.Local = frame:VectorToObjectSpace(velocity)
	sample.Speed, sample.Power, sample.Armed, sample.Turn = velocity.Magnitude, power, armed, turn
	sample.Climb, sample.Land, sample.Tumble, sample.Time = velocity.Y, land, tumble, os.clock()
	return sample
end

function Pilot.Plume(rig: Rig, speed: number)
	for _, plume in rig.Trails do
		plume.Enabled = speed > 75
	end
end

function Pilot.Rest(rig: Rig)
	rig.Spin, rig.Roll = 0, neutral
	if rig.Pose then
		Poses.Rest(rig.Pose)
	end
	Pilot.Plume(rig, 0)
end

return Pilot
