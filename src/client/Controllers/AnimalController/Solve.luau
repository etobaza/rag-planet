--!strict

local Rigs = require(script.Parent.Rigs)
local Types = require(script.Parent.Types)

type View = Types.View

local Solve = {}
local segmentSize = Rigs.Pieces.Segment.Size

local function bees(view: View, parts: { BasePart }, frames: { CFrame }, list: { BasePart })
	local center = view.Root.Position + Vector3.new(0, 1, 0)
	local now = os.clock()
	local chasing = view.State == "Chase"
	local spread = if chasing then 3.2 else 2.4
	for index, part in list do
		local seed = index * 1.618
		local a, b, c = 1.6 + (seed % 1), 2.3 + (index % 2) * 0.4, 1.2 + (seed % 1.3)
		local r = spread + (index % 3) * 0.7
		local later = now + 0.05
		local here = center
			+ Vector3.new(
				math.sin(now * a + seed) * r,
				math.sin(now * b + seed * 2) * 1.1,
				math.cos(now * c + seed) * r
			)
		local ahead = center
			+ Vector3.new(
				math.sin(later * a + seed) * r,
				math.sin(later * b + seed * 2) * 1.1,
				math.cos(later * c + seed) * r
			)
		local direction = ahead - here
		local frame = if direction.Magnitude > 1e-3 then CFrame.lookAt(here, ahead) else CFrame.new(here)
		table.insert(parts, part)
		table.insert(frames, frame * CFrame.Angles(0, 0, math.sin(now * 55 + index) * 0.25))
	end
end

local function snake(view: View, parts: { BasePart }, frames: { CFrame }, list: { BasePart })
	local segmentFrames: { CFrame }? = view.Extra.SegmentFrames
	local scales: { number }? = view.Extra.SegmentScales
	if not segmentFrames or not scales then
		return
	end
	local sizes: { number } = view.Extra.Sizes
	local scale = view.Rig.Scale
	for index, part in list do
		local frame = segmentFrames[index]
		if frame then
			local wanted = scales[index] or 1
			if math.abs((sizes[index] or 1) - wanted) > 0.04 then
				sizes[index] = wanted
				part.Size = Vector3.new(segmentSize.X * wanted, segmentSize.Y * wanted, segmentSize.Z) * scale
			end
			table.insert(parts, part)
			table.insert(frames, frame)
		end
	end
end

local function spider(view: View, parts: { BasePart }, frames: { CFrame }, list: { BasePart })
	local legFrames: { CFrame }? = view.Extra.LegFrames
	if not legFrames then
		return
	end
	for index, part in list do
		local frame = legFrames[index]
		if frame then
			table.insert(parts, part)
			table.insert(frames, frame)
		end
	end
end

function Solve.Place(view: View, parts: { BasePart }, frames: { CFrame })
	local rig = view.Rig
	local root = view.Root * CFrame.new(0, view.Lift, 0)
	local model = view.Model
	for index, part in rig.Parts do
		table.insert(parts, part)
		table.insert(frames, root * model[index] * rig.Rest[index])
	end
end

function Solve.Write(view: View, parts: { BasePart }, frames: { CFrame })
	local rig = view.Rig
	local kind = rig.Kind
	local list: { BasePart } = view.Extra.Parts or {}
	if kind == "Bee" then
		bees(view, parts, frames, list)
		return
	end
	local model = view.Model
	local locals = view.Locals
	for index in rig.Parts do
		local parent = rig.Parents[index]
		local joint = rig.Joints[index]
		local base = if parent == 0 then view.Body else model[parent]
		model[index] = base * CFrame.new(joint) * locals[index] * CFrame.new(-joint)
	end
	Solve.Place(view, parts, frames)
	if kind == "Spider" then
		spider(view, parts, frames, list)
	elseif kind == "Snake" then
		snake(view, parts, frames, list)
	end
end

function Solve.Point(view: View, name: string, offset: Vector3): Vector3
	local index = view.Rig.Index[name]
	if not index then
		return view.Root.Position
	end
	local root = view.Root * CFrame.new(0, view.Lift, 0)
	return root * (view.Model[index] or CFrame.identity) * offset
end

return Solve
