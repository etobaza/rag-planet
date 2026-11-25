--!strict

local Gait = require(script.Parent.Parent.Gait)
local Types = require(script.Parent.Parent.Types)

type View = Types.View

local Snake = {}
local angles = CFrame.Angles
local up = Vector3.yAxis
local count = 40
local spacing = 1.12
local sample = 0.5
local coiled = { Wrap = true, Lift = true, Squeeze = true, Burst = true, Swallow = true }

local function trail(view: View): { Vector3 }
	local list: { Vector3 }? = view.Extra.Trail
	if list then
		return list
	end
	local made: { Vector3 } = {}
	local head = view.Root.Position
	local back = view.Root.LookVector * -1
	for index = 1, math.ceil(count * spacing / sample) + 4 do
		made[index] = head + back * (index - 1) * sample
	end
	view.Extra.Trail = made
	return made
end

local function record(list: { Vector3 }, head: Vector3)
	if (head - list[1]).Magnitude < sample then
		return
	end
	table.insert(list, 1, head)
	list[#list] = nil
end

local function along(list: { Vector3 }, distance: number): Vector3
	local remaining = distance
	for index = 1, #list - 1 do
		local a, b = list[index], list[index + 1]
		local length = (b - a).Magnitude
		if remaining <= length then
			return if length > 1e-4 then a:Lerp(b, remaining / length) else a
		end
		remaining -= length
	end
	local last, before = list[#list], list[#list - 1]
	return last + (last - before).Unit * remaining
end

local function face(point: Vector3, target: Vector3): CFrame
	if (target - point).Magnitude < 1e-3 then
		return CFrame.new(point)
	end
	return CFrame.lookAt(point, target)
end

local function taper(index: number): number
	local share = index / count
	if share < 0.06 then
		return 0.82
	elseif share < 0.55 then
		return 1
	end
	return 1 - (share - 0.55) / 0.45 * 0.68
end

function Snake.Pose(view: View, dt: number, _now: number)
	local t = view.Elapsed
	local state = view.State
	local scale = view.Rig.Scale
	local list = trail(view)
	local head = view.Root.Position
	record(list, head)
	local jaw = 0
	local sway = 0
	if state == "Strike" then
		jaw = if t < 0.3 then 1 else 0.1
	elseif state == "Look" or state == "Rise" then
		sway = math.sin(t * 3.2) * 0.35
		jaw = 0.15 + Gait.Pulse(t, 1.4, 0.2) * 0.4
	elseif state == "Swallow" then
		jaw = 0.5 + Gait.Pulse(t, 0.7, 0.5) * 0.4
	elseif state == "Squeeze" then
		jaw = 0.2
	end
	Gait.Ease(view, "Jaw", jaw, 14, dt)
	Gait.Ease(view, "Sway", sway, 6, dt)
	view.Body = angles(0, Gait.Get(view, "Sway"), 0)
	view.Lift = 0
	Gait.Set(view, "Jaw", angles(-Gait.Get(view, "Jaw") * 0.8, 0, 0))
	local frames: { CFrame } = view.Extra.SegmentFrames or {}
	view.Extra.SegmentFrames = frames
	local sizes: { number } = view.Extra.SegmentScales or {}
	view.Extra.SegmentScales = sizes
	local victim = view.Victim
	local torso = victim and victim:FindFirstChild("UpperTorso")
	local gap = spacing * scale
	local neck = view.Root * CFrame.new(0, 0, 0.4 * scale)
	local previous = neck.Position
	if coiled[state] and torso and torso:IsA("BasePart") then
		local center = torso.Position
		local floor = view.Extra.Floor or center.Y - 2.6
		local length = if state == "Wrap" then math.min(30, t * 9.5) else 30
		local height = math.clamp(length / 30, 0.15, 1) * 4.6
		local squeeze = if state == "Squeeze" then Gait.Pulse(t, 0.72, 0.35) else 0
		local burst = if state == "Burst" then math.min(1, t / 0.7) else 0
		local radius = (1.55 - squeeze * 0.35 + burst * 0.5) * scale
		local turns = length / (radius * math.pi * 2)
		local coilCount = math.floor(length / gap)
		local top = floor + 0.5 + height
		for index = 1, count do
			local point: Vector3
			if index <= 3 then
				local entry = Vector3.new(center.X + radius, top, center.Z)
				point = previous:Lerp(entry, index / 3)
			elseif index - 3 <= coilCount then
				local k = (index - 3) / math.max(1, coilCount)
				local angle = k * turns * math.pi * 2
				point = Vector3.new(
					center.X + math.cos(angle) * radius,
					top - k * height,
					center.Z + math.sin(angle) * radius
				)
			else
				local rest = index - 3 - coilCount
				local start = Vector3.new(center.X + radius, floor + 0.5, center.Z)
				local away = list[#list] - start
				local dir = if away.Magnitude > 0.1 then (away * Vector3.new(1, 0, 1)).Unit else Vector3.xAxis
				point = start + dir * rest * gap
			end
			frames[index] = face(point, previous)
			previous = point
			local bulge = if state == "Swallow"
				then math.exp(-((index - ((t % 0.7) / 0.7) * 10) ^ 2) / 3) * 0.6
				else 0
			sizes[index] = taper(index) * (1 + bulge)
		end
		return
	end
	for index = 1, count do
		local point = along(list, index * gap)
		local lateral = if state == "Under"
				or state == "Track"
				or state == "Rest"
				or state == "Walk"
			then math.sin(index * 0.45 - os.clock() * 3) * 0.25 * scale
			else 0
		local forward = (previous - point)
		local side = if forward.Magnitude > 1e-3 then forward.Unit:Cross(up) else Vector3.xAxis
		point += side * lateral
		frames[index] = face(point, previous)
		previous = point
		sizes[index] = taper(index)
	end
end

return Snake
