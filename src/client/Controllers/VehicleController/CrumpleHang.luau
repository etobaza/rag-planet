--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Crumple)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)

type Dent = Crumple.Dent

export type Hinge = {
	Part: BasePart,
	Anchor: BasePart,
	Weld: WeldConstraint?,
	Motor: Motor6D?,
	Role: string,
	Rest: CFrame,
	Low: Vector3,
	High: Vector3,
	Joint: Weld?,
	Bent: boolean,
}

local CrumpleHang = {}

local tune = Config.Hang
local lever = Config.Lever
local still = math.rad(0.4)

local function role(name: string): string?
	if name == "Hood" then
		return "Hood"
	elseif name == "BumperF" or name == "BumperR" then
		return "Bumper"
	elseif name == "Tailgate" or name == "Trunk" then
		return "Lid"
	elseif string.match(name, "^Door%a*[LR]$") or string.match(name, "^Gate[LR]$") then
		return "Door"
	end
	return nil
end

function CrumpleHang.Bounds(rest: CFrame, size: Vector3): (Vector3, Vector3)
	local half = size / 2
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, corner in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local point = rest * (half * Vector3.new(corner, y, z))
				low, high = low:Min(point), high:Max(point)
			end
		end
	end
	return low, high
end

local function hinge(part: BasePart, anchor: BasePart, frame: BasePart, name: string): Hinge
	local rest = anchor.CFrame:ToObjectSpace(part.CFrame)
	local low, high = CrumpleHang.Bounds(frame.CFrame:ToObjectSpace(part.CFrame), part.Size)
	return {
		Part = part,
		Anchor = anchor,
		Role = name,
		Rest = rest,
		Low = low,
		High = high,
		Bent = false,
	}
end

function CrumpleHang.Find(model: Model, frame: BasePart): { Hinge }
	local found = {}
	for _, item in model:GetDescendants() do
		if item:IsA("WeldConstraint") and item.Enabled then
			local anchor, part = item.Part0, item.Part1
			if not anchor or not part then
				continue
			end
			local name = if part.Name == "WheelMesh" then "Wheel" else role(part.Name)
			if name and (anchor == frame or name == "Wheel") then
				local made = hinge(part, anchor, frame, name)
				made.Weld = item
				table.insert(found, made)
			end
		elseif item:IsA("Motor6D") and item.Name == "ForkJoint" and item.Part1 and item.Part0 then
			local made = hinge(item.Part1, item.Part0, frame, "Fork")
			made.Motor, made.Rest = item, item.C0
			table.insert(found, made)
		end
	end
	return found
end

local function about(pivot: Vector3, axis: Vector3, angle: number): CFrame
	return CFrame.new(pivot) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-pivot)
end

local function swing(dents: { Dent }, at: Vector3, limit: number, gain: number): number
	return math.rad(math.min(limit, Crumple.Depth(dents, at) * lever * gain))
end

local function hood(item: Hinge, dents: { Dent }): (CFrame, number)
	local low, high = item.Low, item.High
	local middle = (low + high) / 2
	local pivot = Vector3.new(middle.X, high.Y, high.Z)
	local lift = swing(dents, Vector3.new(middle.X, high.Y, low.Z), tune.Hood, 1)
	local left = Crumple.Depth(dents, Vector3.new(low.X, high.Y, low.Z))
	local right = Crumple.Depth(dents, Vector3.new(high.X, high.Y, low.Z))
	local skew = math.rad(math.clamp((right - left) * lever * 0.5, -tune.Skew, tune.Skew))
	return about(pivot, Vector3.xAxis, lift) * about(pivot, Vector3.yAxis, skew),
		math.max(lift, math.abs(skew))
end

local function door(item: Hinge, dents: { Dent }): (CFrame, number)
	local low, high = item.Low, item.High
	local middle = (low + high) / 2
	local side = if middle.X < 0 then -1 else 1
	local outer = if side < 0 then low.X else high.X
	local gate = item.Part.Name:sub(1, 4) == "Gate"
	local pivot = if gate then Vector3.new(outer, middle.Y, high.Z) else Vector3.new(outer, middle.Y, low.Z)
	local free = if gate
		then Vector3.new(middle.X, middle.Y, high.Z)
		else Vector3.new(outer, middle.Y, high.Z)
	local ajar = swing(dents, (free + middle) / 2, tune.Door, 1)
	local sag = swing(dents, free, tune.Sag, 0.4)
	return about(pivot, Vector3.yAxis, side * ajar) * about(pivot, Vector3.xAxis, if gate then 0 else sag),
		ajar
end

local function bumper(item: Hinge, dents: { Dent }): (CFrame, number)
	local low, high = item.Low, item.High
	local middle = (low + high) / 2
	local left = Crumple.Depth(dents, Vector3.new(low.X, middle.Y, middle.Z))
	local right = Crumple.Depth(dents, Vector3.new(high.X, middle.Y, middle.Z))
	local droop = math.rad(math.min(tune.Bumper, math.max(left, right) * lever))
	local pivot = Vector3.new(if left >= right then high.X else low.X, middle.Y, middle.Z)
	return about(pivot, Vector3.zAxis, if left >= right then droop else -droop), droop
end

local function lid(item: Hinge, dents: { Dent }): (CFrame, number)
	local low, high = item.Low, item.High
	local middle = (low + high) / 2
	local tail = item.Part.Name == "Tailgate"
	local pivot = if tail then Vector3.new(middle.X, low.Y, high.Z) else Vector3.new(middle.X, high.Y, low.Z)
	local pop = swing(dents, Vector3.new(middle.X, high.Y, high.Z), tune.Lid, 1)
	return about(pivot, Vector3.xAxis, if tail then pop else -pop), pop
end

local roles: { [string]: (Hinge, { Dent }) -> (CFrame, number) } = {
	Hood = hood,
	Door = door,
	Bumper = bumper,
	Lid = lid,
}

local function release(item: Hinge)
	local joint, weld = item.Joint, item.Weld
	item.Joint = nil
	if joint then
		joint:Destroy()
	end
	if weld and item.Part.Parent and item.Anchor.Parent then
		item.Part.CFrame = item.Anchor.CFrame * item.Rest
		weld.Enabled = true
	end
end

local function hold(item: Hinge, offset: CFrame)
	local joint = item.Joint
	if not joint then
		local weld = item.Weld
		if weld then
			weld.Enabled = false
		end
		local made = Instance.new("Weld")
		made.Name = "CrumpleHang"
		made.Part0 = item.Anchor
		made.Part1 = item.Part
		made.C0 = offset
		made.Parent = item.Part
		item.Joint = made
		return
	end
	joint.C0 = offset
end

local function wheel(item: Hinge, dents: { Dent }, frame: BasePart)
	local motor = item.Motor
	local at = frame.CFrame:PointToObjectSpace(if motor then item.Part.Position else item.Anchor.Position)
	local tilt = swing(dents, at, tune.Wheel, 0.8)
	if motor then
		local bend = swing(dents, at, tune.Fork, 1.5)
		motor.C0 = item.Rest * CFrame.Angles(bend, 0, 0)
		item.Bent = bend > still
	elseif tilt > still then
		hold(item, CFrame.Angles(0, tilt, tilt * 0.5) * item.Rest)
	else
		release(item)
	end
end

function CrumpleHang.Apply(hinges: { Hinge }, dents: { Dent }, frame: BasePart)
	for _, item in hinges do
		if not item.Part.Parent then
			continue
		end
		local shape = roles[item.Role]
		if not shape then
			wheel(item, dents, frame)
			continue
		end
		local offset, angle = shape(item, dents)
		if angle > still then
			hold(item, offset * item.Rest)
		else
			release(item)
		end
	end
end

function CrumpleHang.Clear(hinges: { Hinge })
	for _, item in hinges do
		local motor = item.Motor
		if motor then
			if item.Bent and motor.Parent then
				motor.C0 = item.Rest
			end
			item.Bent = false
		else
			release(item)
		end
	end
end

return CrumpleHang
