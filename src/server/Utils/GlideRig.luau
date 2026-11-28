--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Glide = require(ReplicatedStorage.Utils.Glide)

export type Rig = {
	Target: Instance,
	Pivot: CFrame,
	Axis: Vector3,
	Turn: boolean,
	Offset: CFrame,
	Lerp: boolean,
	Grow: Vector3?,
	Size: Vector3,
	Track: Glide.Track?,
	Serial: number,
}

type Group = {
	Primary: BasePart,
	Parts: { BasePart },
	Rest: { CFrame },
	Axis: Vector3,
	Pivot: CFrame,
}

local GlideRig = {}

function GlideRig.new(
	target: BasePart | JointInstance,
	pivot: CFrame,
	axis: Vector3,
	turn: boolean,
	offset: CFrame
): Rig
	target:SetAttribute("GlidePivot", pivot)
	target:SetAttribute("GlideAxis", axis)
	target:SetAttribute("GlideTurn", turn)
	target:SetAttribute("GlideOffset", offset)
	target:SetAttribute("GlideLerp", nil)
	target:SetAttribute("GlideGrow", nil)
	CollectionService:AddTag(target, Glide.Tag)
	return {
		Target = target,
		Pivot = pivot,
		Axis = axis,
		Turn = turn,
		Offset = offset,
		Lerp = false,
		Grow = nil,
		Size = if target:IsA("BasePart") then target.Size else Vector3.zero,
		Track = nil,
		Serial = 0,
	}
end

function GlideRig.Joint(joint: JointInstance, axis: Vector3, turn: boolean): Rig
	return GlideRig.new(joint, joint.C0, axis, turn, CFrame.identity)
end

function GlideRig.Group(group: Group, turn: boolean): Rig
	local primary = group.Primary
	for _, part in group.Parts do
		if part ~= primary then
			part.Anchored = false
		end
	end
	local pivot = group.Pivot
	return GlideRig.new(
		primary,
		pivot,
		pivot:VectorToObjectSpace(group.Axis),
		turn,
		pivot:ToObjectSpace(group.Rest[1])
	)
end

function GlideRig.Between(part: BasePart, from: CFrame, to: CFrame): Rig
	local rig = GlideRig.new(part, from, Vector3.zero, false, to)
	rig.Lerp = true
	part:SetAttribute("GlideLerp", true)
	return rig
end

function GlideRig.Grow(rig: Rig, grow: Vector3)
	rig.Grow = grow
	rig.Target:SetAttribute("GlideGrow", grow)
	rig.Target:SetAttribute("GlideSize", rig.Size)
end

function GlideRig.Ram(rig: Rig, ram: BasePart, anchor: Vector3, stroke: Vector3, frame: CFrame)
	local link = Instance.new("ObjectValue")
	link.Name = "GlideRam"
	link.Value = ram
	link:SetAttribute("Anchor", anchor)
	link:SetAttribute("Stroke", stroke)
	link:SetAttribute("Frame", frame)
	link:SetAttribute("Size", ram.Size)
	link.Parent = rig.Target
end

function GlideRig.Pose(rig: Rig, value: number): CFrame
	if rig.Lerp then
		return rig.Pivot:Lerp(rig.Offset, value)
	end
	local move = if rig.Turn
		then CFrame.fromAxisAngle(rig.Axis, math.rad(value))
		else CFrame.new(rig.Axis * value)
	return rig.Pivot * move * rig.Offset
end

function GlideRig.Apply(rig: Rig, value: number)
	local target = rig.Target
	local pose = GlideRig.Pose(rig, value)
	if target:IsA("JointInstance") then
		target.C0 = pose
	elseif target:IsA("BasePart") then
		local grow = rig.Grow
		if grow then
			target.Size = rig.Size + grow * value
		end
		target.CFrame = pose
	end
end

function GlideRig.Value(rig: Rig): number
	local track = rig.Track
	return if track then (Glide.Sample(track, workspace:GetServerTimeNow())) else 0
end

function GlideRig.Rate(rig: Rig): number
	local track = rig.Track
	return if track then Glide.Rate(track, workspace:GetServerTimeNow()) else 0
end

function GlideRig.Play(rig: Rig, segments: { Glide.Segment }, sync: number?): number
	rig.Serial += 1
	local track = { Start = workspace:GetServerTimeNow(), Segments = segments }
	rig.Track = track
	rig.Target:SetAttribute(Glide.Attribute, Glide.Encode(track))
	if sync then
		local serial = rig.Serial
		task.spawn(function()
			while rig.Serial == serial and rig.Target.Parent do
				local value, finished = Glide.Sample(track, workspace:GetServerTimeNow())
				GlideRig.Apply(rig, value)
				if finished then
					break
				end
				task.wait(sync)
			end
		end)
	end
	return Glide.Length(track)
end

function GlideRig.Spin(rig: Rig, rate: number, acceleration: number?)
	local from = GlideRig.Value(rig) % 360
	local current = GlideRig.Rate(rig)
	local target = math.deg(rate)
	local segments: { Glide.Segment } = {}
	if acceleration and acceleration > 0 and current ~= target then
		local ramp = math.abs(target - current) / math.deg(acceleration)
		local reached = from + (current + target) / 2 * ramp
		table.insert(segments, Glide.Fall(ramp, from, reached, current))
		from = reached
	end
	table.insert(segments, if target == 0 then Glide.Hold(0, from) else Glide.Spin(from, target))
	GlideRig.Play(rig, segments)
end

function GlideRig.Release(rig: Rig)
	rig.Serial += 1
	local target = rig.Target
	CollectionService:RemoveTag(target, Glide.Tag)
	for _, name in
		{
			Glide.Attribute,
			"GlidePivot",
			"GlideAxis",
			"GlideTurn",
			"GlideOffset",
			"GlideLerp",
			"GlideGrow",
			"GlideSize",
		}
	do
		target:SetAttribute(name, nil)
	end
end

function GlideRig.Snap(rig: Rig, value: number)
	GlideRig.Play(rig, { Glide.Hold(0, value) })
	GlideRig.Apply(rig, value)
end

return GlideRig
