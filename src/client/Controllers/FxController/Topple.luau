--!strict

local Rubble = require(script.Parent.Rubble)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Fall = Types.Fall

local Topple = {}

local reboundSeconds = 0.35
local rebound = math.rad(3)

function Topple.Spawn(
	context: Context,
	model: Instance,
	indices: buffer,
	pivot: Vector3,
	turn: Vector3,
	seconds: number
)
	local angle = turn.Magnitude
	if angle < 0.01 or seconds <= 0 then
		return
	end
	local parts = Rubble.Anchored(context, model, indices)
	if #parts == 0 then
		return
	end
	local rest = table.create(#parts)
	for index, part in parts do
		rest[index] = part.CFrame
	end
	table.insert(context.Rubble.Topples, {
		Parts = parts,
		Rest = rest,
		Pivot = pivot,
		Axis = turn.Unit,
		Angle = angle,
		Born = os.clock(),
		Seconds = seconds,
	})
end

local function angleAt(fall: Fall, age: number): number
	if age < fall.Seconds then
		local progress = age / fall.Seconds
		return fall.Angle * progress * progress * (0.4 + 0.6 * progress)
	end
	local settle = math.min((age - fall.Seconds) / reboundSeconds, 1)
	return fall.Angle - rebound * math.sin(math.pi * settle) * (1 - settle)
end

local function intact(fall: Fall): boolean
	for _, part in fall.Parts do
		if part.Parent == nil then
			return false
		end
	end
	return true
end

function Topple.Step(context: Context)
	local topples = context.Rubble.Topples
	if #topples == 0 then
		return
	end
	local now = os.clock()
	for index = #topples, 1, -1 do
		local fall = topples[index]
		local age = now - fall.Born
		local live = intact(fall)
		if live then
			local pivot = fall.Pivot
			local turn = CFrame.new(pivot)
				* CFrame.fromAxisAngle(fall.Axis, angleAt(fall, age))
				* CFrame.new(-pivot)
			local frames = table.create(#fall.Rest)
			for slot, rest in fall.Rest do
				frames[slot] = turn * rest
			end
			workspace:BulkMoveTo(fall.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		if not live or age >= fall.Seconds + reboundSeconds then
			topples[index] = topples[#topples]
			topples[#topples] = nil
		end
	end
end

return Topple
