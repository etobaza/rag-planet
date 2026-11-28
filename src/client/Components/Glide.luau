--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Component = require(ReplicatedStorage.Packages.Component)
local Glide = require(ReplicatedStorage.Utils.Glide)

type Ram = {
	Part: BasePart,
	Anchor: Vector3,
	Stroke: Vector3,
	Frame: CFrame,
	Size: Vector3,
}

type Rig = {
	Instance: Instance,
	Track: Glide.Track?,
	Ends: number,
	Pivot: CFrame,
	Axis: Vector3,
	Turn: boolean,
	Offset: CFrame,
	Lerp: boolean,
	Grow: Vector3?,
	Size: Vector3,
	Ram: Ram?,
	Changed: RBXScriptConnection?,
}

local reach = 450
local grace = 1
local bindName = "GlidePose"

local function attribute<T>(target: Instance, name: string, kind: string, default: T): T
	local value = target:GetAttribute(name)
	return if typeof(value) == kind then value :: any else default
end

local function readRam(target: Instance): Ram?
	local link = target:FindFirstChild("GlideRam")
	local part = if link and link:IsA("ObjectValue") then link.Value else nil
	if not link or not part or not part:IsA("BasePart") then
		return nil
	end
	return {
		Part = part,
		Anchor = attribute(link, "Anchor", "Vector3", Vector3.zero),
		Stroke = attribute(link, "Stroke", "Vector3", Vector3.zero),
		Frame = attribute(link, "Frame", "CFrame", CFrame.identity),
		Size = attribute(link, "Size", "Vector3", part.Size),
	}
end

local function alignRam(ram: Ram, c0: CFrame)
	local frame = ram.Frame
	local finish = frame * (c0 * ram.Stroke)
	local delta = finish - ram.Anchor
	if delta.Magnitude < 1e-3 then
		return
	end
	ram.Part.Size = Vector3.new(ram.Size.X, delta.Magnitude, ram.Size.Z)
	ram.Part.CFrame = CFrame.fromMatrix(ram.Anchor:Lerp(finish, 0.5), frame.RightVector, delta.Unit)
end

local function place(rig: Rig, value: number): CFrame
	if rig.Lerp then
		return rig.Pivot:Lerp(rig.Offset, value)
	end
	local move = if rig.Turn
		then CFrame.fromAxisAngle(rig.Axis, math.rad(value))
		else CFrame.new(rig.Axis * value)
	return rig.Pivot * move * rig.Offset
end

local function pose(rig: Rig, value: number)
	local placed = place(rig, value)
	local target = rig.Instance
	if target:IsA("JointInstance") then
		target.C0 = placed
		local ram = rig.Ram
		if ram then
			alignRam(ram, placed)
		end
	elseif target:IsA("BasePart") then
		local grow = rig.Grow
		if grow then
			target.Size = rig.Size + grow * value
		end
		target.CFrame = placed
	end
end

local function position(rig: Rig): Vector3?
	local target = rig.Instance
	if target:IsA("BasePart") then
		return target.Position
	elseif target:IsA("JointInstance") then
		local part = target.Part0
		return if part then part.Position else nil
	end
	return nil
end

return function(_controllers: { [string]: any })
	local GlideComponent = Component.new({ Tag = Glide.Tag }) :: any
	local active: { [Rig]: boolean } = {}
	local physics: RBXScriptConnection? = nil

	local function step()
		local now = workspace:GetServerTimeNow()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else nil
		for rig in active do
			local track = rig.Track
			if not track or not rig.Instance.Parent then
				active[rig] = nil
				continue
			end
			local value, finished = Glide.Sample(track, now)
			if finished and now > rig.Ends + grace then
				active[rig] = nil
				pose(rig, value)
				continue
			end
			local at = position(rig)
			if finished or not eye or not at or (at - eye).Magnitude < reach then
				pose(rig, value)
			end
		end
		if not next(active) and physics then
			physics:Disconnect()
			physics = nil
			RunService:UnbindFromRenderStep(bindName)
		end
	end

	local function wake(rig: Rig)
		active[rig] = true
		if not physics then
			physics = RunService.PreSimulation:Connect(step)
			RunService:BindToRenderStep(bindName, Enum.RenderPriority.First.Value, step)
		end
	end

	local function refresh(rig: Rig)
		local target = rig.Instance
		local track = Glide.Decode(target:GetAttribute(Glide.Attribute))
		if not track then
			return
		end
		rig.Track = track
		rig.Ends = track.Start + Glide.Length(track)
		rig.Pivot = attribute(target, "GlidePivot", "CFrame", CFrame.identity)
		rig.Axis = attribute(target, "GlideAxis", "Vector3", Vector3.yAxis)
		rig.Turn = attribute(target, "GlideTurn", "boolean", false)
		rig.Offset = attribute(target, "GlideOffset", "CFrame", CFrame.identity)
		rig.Lerp = attribute(target, "GlideLerp", "boolean", false)
		local grow = target:GetAttribute("GlideGrow")
		rig.Grow = if typeof(grow) == "Vector3" then grow else nil
		rig.Size = attribute(target, "GlideSize", "Vector3", Vector3.zero)
		rig.Ram = readRam(target)
		local now = workspace:GetServerTimeNow()
		pose(rig, (Glide.Sample(track, now)))
		if now <= rig.Ends + grace then
			wake(rig)
		end
	end

	function GlideComponent.Start(self: Rig)
		self.Changed = self.Instance:GetAttributeChangedSignal(Glide.Attribute):Connect(function()
			refresh(self)
		end)
		refresh(self)
	end

	function GlideComponent.Stop(self: Rig)
		active[self] = nil
		if self.Changed then
			self.Changed:Disconnect()
			self.Changed = nil
		end
	end

	return GlideComponent
end
