--!strict

local ImpactWire = { Clear = 0, Hit = 1, Fresh = 2, Snapshot = 3, Quantum = 4 }

export type Change = {
	Kind: number,
	X: number,
	Z: number,
	Shape: { number }?,
	Remaining: number?,
	Mask: buffer?,
}

local shapeBytes = 14
local headerBytes = 3

local function size(change: Change): number
	if change.Kind == ImpactWire.Clear then
		return headerBytes
	end
	if change.Kind == ImpactWire.Snapshot then
		return headerBytes + 6 + (if change.Mask then buffer.len(change.Mask) else 0)
	end
	return headerBytes + shapeBytes
end

function ImpactWire.Quantize(value: number): number
	return math.clamp(math.round(value * ImpactWire.Quantum), -32767, 32767)
end

function ImpactWire.Encode(changes: { Change }, first: number, last: number): buffer
	local total = 0
	for index = first, last do
		total += size(changes[index])
	end
	local bytes = buffer.create(total)
	local at = 0
	for index = first, last do
		local change = changes[index]
		buffer.writeu8(bytes, at, change.Kind)
		buffer.writei8(bytes, at + 1, change.X)
		buffer.writei8(bytes, at + 2, change.Z)
		at += headerBytes
		if change.Kind == ImpactWire.Snapshot then
			local mask = change.Mask
			local length = if mask then buffer.len(mask) else 0
			buffer.writef32(bytes, at, change.Remaining or 0)
			buffer.writeu16(bytes, at + 4, length)
			if mask then
				buffer.copy(bytes, at + 6, mask, 0, length)
			end
			at += 6 + length
		elseif change.Kind ~= ImpactWire.Clear then
			local shape = assert(change.Shape, "A hit needs a shape")
			for part = 1, 6 do
				buffer.writei16(bytes, at + (part - 1) * 2, shape[part])
			end
			buffer.writeu16(bytes, at + 12, shape[7])
			at += shapeBytes
		end
	end
	return bytes
end

function ImpactWire.Decode(bytes: buffer, visit: (change: Change) -> ())
	local at, length = 0, buffer.len(bytes)
	while at + headerBytes <= length do
		local change: Change = {
			Kind = buffer.readu8(bytes, at),
			X = buffer.readi8(bytes, at + 1),
			Z = buffer.readi8(bytes, at + 2),
		}
		at += headerBytes
		if change.Kind == ImpactWire.Snapshot then
			local cells = buffer.readu16(bytes, at + 4)
			change.Remaining = buffer.readf32(bytes, at)
			if cells > 0 then
				local mask = buffer.create(cells)
				buffer.copy(mask, 0, bytes, at + 6, cells)
				change.Mask = mask
			end
			at += 6 + cells
		elseif change.Kind ~= ImpactWire.Clear then
			local shape = table.create(7)
			for part = 1, 6 do
				shape[part] = buffer.readi16(bytes, at + (part - 1) * 2) / ImpactWire.Quantum
			end
			shape[7] = buffer.readu16(bytes, at + 12) / ImpactWire.Quantum
			change.Shape = shape
			at += shapeBytes
		end
		visit(change)
	end
end

return table.freeze(ImpactWire)
