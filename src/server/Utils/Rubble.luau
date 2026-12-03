--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)

type Group = { Indices: { number }, Velocity: Vector3, Spin: Vector3, Flags: number }

local Rubble = {
	Split = 1,
	Sticky = 2,
	Brief = 4,
	Shatter = 8,
}

local speedCap = 120
local scale = 100
local limit = 32767
local queued: { [Instance]: { Group } } = {}
local pending = false

local function writeVector(bytes: buffer, at: number, value: Vector3): number
	buffer.writei16(bytes, at, math.clamp(math.round(value.X * scale), -limit, limit))
	buffer.writei16(bytes, at + 2, math.clamp(math.round(value.Y * scale), -limit, limit))
	buffer.writei16(bytes, at + 4, math.clamp(math.round(value.Z * scale), -limit, limit))
	return at + 6
end

local function encode(groups: { Group }): buffer
	local size = 0
	for _, group in groups do
		size += 14 + #group.Indices * 2
	end
	local bytes = buffer.create(size)
	local at = 0
	for _, group in groups do
		buffer.writeu8(bytes, at, group.Flags)
		buffer.writeu8(bytes, at + 1, #group.Indices)
		at += 2
		for _, index in group.Indices do
			buffer.writeu16(bytes, at, index)
			at += 2
		end
		at = writeVector(bytes, at, group.Velocity)
		at = writeVector(bytes, at, group.Spin)
	end
	return bytes
end

local function flush()
	pending = false
	local batch = queued
	queued = {}
	for model, groups in batch do
		if model.Parent then
			Packets.SandboxRubble:Fire(model, encode(groups))
		end
	end
end

function Rubble.Send(model: Instance, indices: { number }, velocity: Vector3, spin: Vector3, flags: number)
	if #indices == 0 then
		return
	end
	assert(#indices <= 255, "a rubble group holds at most 255 parts")
	local groups = queued[model]
	if not groups then
		groups = {}
		queued[model] = groups
	end
	local speed = velocity.Magnitude
	table.insert(groups, {
		Indices = indices,
		Velocity = if speed > speedCap then velocity.Unit * speedCap else velocity,
		Spin = spin,
		Flags = flags,
	})
	if not pending then
		pending = true
		task.defer(flush)
	end
end

function Rubble.Shards(count: number): number
	return Rubble.Shatter + 16 * math.clamp(count, 0, 15)
end

function Rubble.Topple(model: Instance, indices: { number }, pivot: Vector3, turn: Vector3, seconds: number)
	local bytes = buffer.create(#indices * 2)
	for offset, index in indices do
		buffer.writeu16(bytes, (offset - 1) * 2, index)
	end
	Packets.SandboxTopple:Fire(model, bytes, pivot, turn, seconds)
end

local function keepAlpha(part: BasePart)
	if part.Transparency > 0 then
		part:SetAttribute("Alpha", part.Transparency)
	end
end

function Rubble.Mark(part: BasePart, index: number)
	assert(index >= 1 and index <= 65535, "rubble indices are 16-bit")
	part:SetAttribute("Chunk", index)
	keepAlpha(part)
	for _, item in part:GetDescendants() do
		if item:IsA("BasePart") then
			keepAlpha(item)
		end
	end
end

return Rubble
